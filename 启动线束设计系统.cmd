@echo off
setlocal
pushd "%~dp0" || exit /b 1
where.exe pwsh.exe >nul 2>&1
if errorlevel 1 (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start-local-system.ps1" %*
) else (
    pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start-local-system.ps1" %*
)
set "launcher_exit_code=%errorlevel%"
popd
exit /b %launcher_exit_code%
