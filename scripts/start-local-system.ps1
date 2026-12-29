param(
    [switch]$CheckOnly,
    [switch]$NoBrowser,
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'

function Read-DotEnv {
    param([string]$Path, [string[]]$AllowedKeys)

    $entries = @{}
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        foreach ($line in Get-Content -LiteralPath $Path -Encoding UTF8) {
            if ($line -cmatch '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$' -and $Matches[1] -cin $AllowedKeys) {
                $key = $Matches[1]
                $value = $Matches[2].Trim()
                if ($value.Length -ge 2 -and ($value[0] -eq '"' -or $value[0] -eq "'") -and $value[0] -eq $value[$value.Length - 1]) {
                    $value = $value.Substring(1, $value.Length - 2).Trim()
                }
                if ($value.Length -gt 0) {
                    $entries[$key] = $value
                }
            }
        }
    }
    return $entries
}

function Show-ChannelStatus {
    param([string]$Name, [string]$Prefix, [hashtable]$Config, [switch]$CheckAuth)

    $suffixes = @('ENDPOINT', 'MODEL', 'API_KEY')
    if ($CheckAuth) {
        $suffixes += 'AUTH'
    }
    $missing = @($suffixes | ForEach-Object { "${Prefix}_$_" } | Where-Object { -not $Config[$_] })
    if ($missing.Count -gt 0) {
        Write-Host ("{0} 渠道缺失 {1}" -f $Name, ($missing -join ', ')) -ForegroundColor Yellow
        return $false
    }

    $endpoint = $null
    if (-not [uri]::TryCreate($Config["${Prefix}_ENDPOINT"], [UriKind]::Absolute, [ref]$endpoint) -or
        $endpoint.Scheme -notin @('http', 'https') -or -not $endpoint.Host) {
        Write-Host ("{0} 渠道配置无效 {1}_ENDPOINT" -f $Name, $Prefix) -ForegroundColor Yellow
        return $false
    }
    if ($CheckAuth -and $Config["${Prefix}_AUTH"] -notin @('bearer', 'x-api-key')) {
        Write-Host ("{0} 渠道配置无效 {1}_AUTH" -f $Name, $Prefix) -ForegroundColor Yellow
        return $false
    }

    $details = 'endpoint: {0}{1} | model: {2}' -f $endpoint.Authority, $endpoint.AbsolutePath, $Config["${Prefix}_MODEL"]
    if ($CheckAuth) {
        $details += ' | auth: ' + $Config["${Prefix}_AUTH"]
    }
    foreach ($key in @('AI_QUOTE_GEMINI_API_KEY', 'AI_QUOTE_GPT_API_KEY', 'AI_QUOTE_INTERNAL_TOKEN', 'SUPABASE_PUBLISHABLE_KEY')) {
        if ($Config[$key]) {
            $details = $details.Replace($Config[$key], '[已脱敏]')
        }
    }
    Write-Host ("{0} 渠道已配置 | {1} | API Key: 已配置" -f $Name, $details)
    return $true
}

function Get-LocalHttpStatus {
    param($Client, [string]$Method, [string]$Url, [int]$TimeoutMs = 1000)

    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), $Url)
    $timeout = [System.Threading.CancellationTokenSource]::new($TimeoutMs)
    try {
        $response = $Client.SendAsync($request, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead, $timeout.Token).GetAwaiter().GetResult()
        try {
            return [int]$response.StatusCode
        } finally {
            $response.Dispose()
        }
    } catch [System.Net.Http.HttpRequestException], [System.OperationCanceledException] {
        return 0
    } finally {
        $timeout.Dispose()
        $request.Dispose()
    }
}

function Start-LocalConsole {
    param([string]$Title, [string]$CommandLine, [string]$ProjectRoot, [string[]]$PrivateKeys, [hashtable]$Config)

    # cmd 的 start 创建独立控制台。配置只通过后端的子进程环境传递。
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $env:ComSpec
    $startInfo.Arguments = '/d /v:off /c start "{0}" {1}' -f $Title, $CommandLine
    $startInfo.WorkingDirectory = $ProjectRoot
    $startInfo.UseShellExecute = $false
    foreach ($key in $PrivateKeys) {
        $startInfo.EnvironmentVariables.Remove($key)
    }
    foreach ($key in $Config.Keys) {
        $startInfo.EnvironmentVariables[$key] = $Config[$key]
    }

    $process = [System.Diagnostics.Process]::Start($startInfo)
    try {
        $process.WaitForExit()
        if ($process.ExitCode -ne 0) {
            throw "无法创建服务窗口 $Title（退出码 $($process.ExitCode)）。"
        }
    } finally {
        $process.Dispose()
    }
}

function Invoke-LocalSystem {
    $projectRoot = Split-Path -Parent $PSScriptRoot
    $versions = @{}
    $commands = @{}
    foreach ($name in @('node.exe', 'npm.cmd', 'python.exe')) {
        $command = Get-Command -Name $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $command) {
            throw "找不到 $name。请确认该命令已加入 PATH。"
        }
        $commands[$name] = $command.Source
        try {
            $versions[$name] = & $command.Source --version
            $versionReady = $LASTEXITCODE -eq 0
        } catch {
            $versionReady = $false
        }
        if (-not $versionReady) {
            throw "无法取得 $name 的版本。请检查安装和 PATH。"
        }
    }
    Write-Host ("Node.js {0} | npm {1} | {2}" -f $versions['node.exe'], $versions['npm.cmd'], $versions['python.exe'])
    $python = $commands['python.exe']

    try {
        & $python -B -c 'import flask, httpx, openpyxl, PIL, pydantic, fitz, waitress' 2>&1 | Out-Null
        $dependenciesReady = $LASTEXITCODE -eq 0
    } catch {
        $dependenciesReady = $false
    }
    if (-not $dependenciesReady) {
        throw 'Python 报价依赖缺失或无法导入。请在项目根目录运行 python -m pip install -r server/ai_quote/requirements.txt'
    }

    $basePath = Join-Path $projectRoot '.env'
    $privatePath = Join-Path $projectRoot '.env.ai-quote.local'
    if (-not (Test-Path -LiteralPath $privatePath -PathType Leaf)) {
        try {
            [System.IO.File]::Copy((Join-Path $PSScriptRoot 'ai-quote.env.example'), $privatePath)
            Write-Host '已创建 .env.ai-quote.local。请在该文件中填写模型配置。' -ForegroundColor Yellow
        } catch [System.IO.IOException] {
            if (-not (Test-Path -LiteralPath $privatePath -PathType Leaf)) { throw }
        }
    }

    $privateKeys = @(
        'AI_QUOTE_GEMINI_ENDPOINT', 'AI_QUOTE_GEMINI_MODEL', 'AI_QUOTE_GEMINI_API_KEY', 'AI_QUOTE_GEMINI_AUTH',
        'AI_QUOTE_GPT_ENDPOINT', 'AI_QUOTE_GPT_MODEL', 'AI_QUOTE_GPT_API_KEY',
        'AI_QUOTE_SEARCH_PROVIDER', 'AI_QUOTE_SEARCH_API_KEY', 'AI_QUOTE_SEARCH_ENDPOINT',
        'AI_QUOTE_INTERNAL_TOKEN', 'AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS', 'AI_QUOTE_BOM_CACHE_CALLERS',
        'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY'
    )
    $base = Read-DotEnv -Path $basePath -AllowedKeys @('VITE_SUPABASE_URL', 'VITE_SUPABASE_PUBLISHABLE_KEY')
    $local = Read-DotEnv -Path $privatePath -AllowedKeys $privateKeys
    $config = @{ AI_QUOTE_GEMINI_AUTH = 'bearer' }
    foreach ($key in @('SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY')) {
        if ($local.ContainsKey($key)) {
            $supabaseStatus = '已配置（已在 .env.ai-quote.local 覆盖）'
        } elseif ($base.ContainsKey("VITE_$key")) {
            $config[$key] = $base["VITE_$key"]
            $supabaseStatus = '已配置（自动复用 .env）'
        } else {
            $supabaseStatus = '缺失'
        }
        Write-Host "Supabase $key $supabaseStatus"
    }
    foreach ($key in $local.Keys) {
        $config[$key] = $local[$key]
    }

    $geminiReady = Show-ChannelStatus -Name Gemini -Prefix AI_QUOTE_GEMINI -Config $config -CheckAuth
    $gptReady = Show-ChannelStatus -Name GPT -Prefix AI_QUOTE_GPT -Config $config
    $searchProvider = ([string]$config.AI_QUOTE_SEARCH_PROVIDER).Trim().ToLowerInvariant()
    if ($searchProvider -in @('tavily', 'serper', 'bocha', 'brave') -and
        -not [string]::IsNullOrWhiteSpace($config.AI_QUOTE_SEARCH_API_KEY)) {
        Write-Host "联网搜索：已提供 $searchProvider 配置，后端将校验地址。"
    } else {
        Write-Host '联网搜索：未配置有效的服务商和密钥，拆图时将跳过。'
    }
    $internalToken = ([string]$config.AI_QUOTE_INTERNAL_TOKEN).Trim()
    if ($internalToken.Length -ge 16 -and $internalToken -match '^[!-~]+$') {
        Write-Host '内部纯 BOM 联动：AI_QUOTE_INTERNAL_TOKEN 已配置（已脱敏）。'
    } else {
        Write-Host '内部纯 BOM 联动：未配置有效的 AI_QUOTE_INTERNAL_TOKEN（/api/internal/bom 将返回 503，不影响 /ai-bom 登录页）。'
    }
    if (-not ($geminiReady -and $gptReady)) {
        Write-Host '提示：请在 .env.ai-quote.local 填入对应渠道配置后，关闭 5199 后端窗口并重新双击本脚本；当前仍继续启动以便访问页面或测试已配好的渠道' -ForegroundColor Yellow
    }
    if ($CheckOnly) {
        Write-Host '本地依赖与配置检查完成。' -ForegroundColor Green
        return
    }

    Add-Type -AssemblyName System.Net.Http
    $handler = [System.Net.Http.HttpClientHandler]::new()
    $handler.UseProxy = $false
    $handler.AllowAutoRedirect = $false
    $client = [System.Net.Http.HttpClient]::new($handler)
    $backend = 'http://127.0.0.1:5199/api/ai-quote'
    $frontend = 'http://localhost:5173'
    $page = "$frontend/ai-quote"
    $proxy = "$frontend/api/ai-quote"
    try {
        if ((Get-LocalHttpStatus $client POST $backend) -eq 401) {
            Write-Host 'Python 报价后端 (5199) 已在运行，直接复用（若刚修改 .env.ai-quote.local，请先关闭旧后端窗口再重启）'
        } else {
            $pythonCommand = '"{0}" -B -m waitress --host=127.0.0.1 --port=5199 --threads=4 server.ai_quote.app:app' -f $python
            Start-LocalConsole -Title '线束设计系统 - AI 报价后端 (5199)' -CommandLine $pythonCommand -ProjectRoot $projectRoot -PrivateKeys $privateKeys -Config $config
        }
        if ((Get-LocalHttpStatus $client GET "$frontend/") -eq 200 -or
            (Get-LocalHttpStatus $client GET 'http://127.0.0.1:5173/') -eq 200) {
            Write-Host '前端开发服务 (5173) 已在运行，直接复用。'
        } else {
            $npmCommand = '"%ComSpec%" /d /v:off /c npm.cmd run dev -- --host localhost --port 5173 --strictPort'
            Start-LocalConsole -Title '线束设计系统 - 前端开发服务 (5173)' -CommandLine $npmCommand -ProjectRoot $projectRoot -PrivateKeys $privateKeys -Config @{}
        }

        $elapsed = [System.Diagnostics.Stopwatch]::StartNew()
        do {
            $pollStart = $elapsed.ElapsedMilliseconds
            $backendStatus = Get-LocalHttpStatus $client POST $backend 300
            $pageStatus = Get-LocalHttpStatus $client GET $page 300
            $proxyStatus = Get-LocalHttpStatus $client POST $proxy 300
            if ($backendStatus -eq 401 -and $pageStatus -eq 200 -and $proxyStatus -eq 401) {
                Write-Host "连通性验证成功（后端 401、页面 200、前端代理 401）。访问 $page" -ForegroundColor Green
                if (-not $NoBrowser) {
                    Start-Process $page
                }
                return
            }
            $sleepMs = [Math]::Min(1000 - ($elapsed.ElapsedMilliseconds - $pollStart), 30000 - $elapsed.ElapsedMilliseconds)
            if ($sleepMs -gt 0) {
                Start-Sleep -Milliseconds $sleepMs
            }
        } while ($elapsed.ElapsedMilliseconds -lt 30000)

        throw "连通性验证超时。后端 $backendStatus（预期 401），页面 $pageStatus（预期 200），前端代理 $proxyStatus（预期 401）。状态 0 表示未收到 HTTP 响应，请查看对应的服务窗口。"
    } finally {
        $client.Dispose()
    }
}

$exitCode = 0
try {
    Invoke-LocalSystem
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    $exitCode = 1
} finally {
    if (-not $NoPause) {
        [void](Read-Host '按 Enter 键退出')
    }
}
exit $exitCode
