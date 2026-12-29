# AI 拆图报价服务（Gemini / GPT 手动选择）

该服务为 `/ai-quote` 管理员和工程师提供异步图纸分析。每个任务处理一个产品，接受 PDF / JPG / PNG（最多 5 份，合计最多 20 MiB、6 页），可附加不超过 2000 字的文字说明。PDF 在服务器按最高 180 DPI、长边最多 3200 像素渲染，经配置的中转站交给本次选定的模型分析。输入同时包含补充说明、数量和工程审核规则。

服务通过 Supabase 登录令牌确认用户 ID 和角色。提交时读取系统报价参数及当前用户有权访问的物料采购价。精确型号唯一命中标 A，名称或强规格唯一命中标 B，缺价、歧义或查库失败时按所选模式回退为 C 级 AI 类比估价或待采购询价。米与件类采购单位分别匹配，克和毫升项目走回退流程。BOM 模式也带出已匹配的采购价。疑点和缺价会锁定售价与订单总价。

用户可查看、下载、取消、修订及删除本人的任务。完成后可在页面修订数量、成品长度、材料、工序和工程疑点。服务保留报价参数快照，使用当前扩展工价并重新生成含公式和原图的 Excel，保存修订次数。补齐缺价并确认全部疑点后，可计算售价与订单总价。旧任务缺少参数快照时使用当前系统报价参数，缺少持久化图页时生成其余工作表。

任务信息、结构化结果及非标扩展工价保存在本地 SQLite。扩展工价由管理员或工程师在页面维护，首次启动载入 20 项默认值，保存空表后重启仍保留空配置。保存后对新任务与在线修订生效。每位用户保留最近 50 条已结束任务，删除或清理历史时一并删除工作簿和对应图页。请只上传获准外发的资料。

## 渠道和请求约定

`POST /api/ai-quote` 使用登录用户的 Bearer 令牌和 multipart 表单。在 `drawings`、`quantity`、`notes`、`mode` 之外，必须提交唯一的 `modelKey`，并可附带可选字段 `reasoningEffort`（支持 `none`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`，缺省为 `high`）。`gemini` 使用与 Claude Code 相同的 Anthropic Messages 图文协议（通过 `thinking.type="adaptive"` 与 `output_config.effort` 传递推理强度），`gpt` 使用 Codex 对应的 Responses 协议（通过 `reasoning.effort` 传递推理强度）。两者均走一次 SSE 流式请求（兼容常规 JSON 响应），避免长推理耗时触发中转站网关超时，共用本地 `Drawing` 校验与报价逻辑。页面和工作簿标注请求的模型 ID 与推理强度，无法由此推断中转站内部最终使用的上游模型。

服务不会自动读取或切换 CC Switch。配置时核对供应商实际请求地址和模型映射，列表中的官网、余额与分组名称不足以确定这些参数。Messages 的地址通常以 `/v1/messages` 结尾，Responses 通常以 `/v1/responses` 结尾。填写经确认的完整 HTTPS 地址，服务不再拼接路径。Gemini 通过 `ANTHROPIC_AUTH_TOKEN` 方式接入的渠道选择 `bearer`，需要 `x-api-key` 请求头的渠道选择 `x-api-key`。

所有浏览器请求均使用无查询参数的 `POST /api/ai-quote`（上传图纸用 multipart 表单，其余操作通过 JSON Body 中的 `action` 区分，完全兼容仅放行无参 `POST` 的 Nginx 配置）和 Bearer 令牌，响应使用 `Cache-Control: private, no-store`（后端同时保留 `GET` / `DELETE` 与查询参数兼容调用）。

| 请求（均为 `POST /api/ai-quote`） | 响应 |
| --- | --- |
| multipart 表单（无 `action`） | 校验并渲染图纸后返回 `202` 与任务详情。坏文件、加密 PDF 或超页返回 `422`。渠道配置缺失返回 `503`，达到配额返回 `429`。 |
| JSON `{ "action": "list", "limit": 20 }` | 返回 `{ "jobs": [...] }`。默认 20 条，最多 50 条。 |
| JSON `{ "action": "get", "jobId": "..." }` | 返回任务详情，含 `notes`、`error` 和 `result`。完成后提供结构化 `result`。 |
| JSON `{ "action": "download", "jobId": "..." }` | 下载已完成任务的二进制 XLSX 附件。 |
| JSON `{ "action": "get-page", "jobId": "...", "pageIndex": 0 }` | 获取任务或子图的渲染图页 PNG（`image/png`，`pageIndex` 从 0 开始）。 |
| JSON `{ "action": "list-revisions", "jobId": "..." }` | 获取任务或子图的修订前快照历史（`v0..vN-1`）与 `currentRevision`。 |
| JSON `{ "action": "list-pdf-archives", ... }` | 检索原件追溯记录（支持 `limit`、`source`、`jobId`、`projectId`、`refCode`、`query`、`status`；管理员可查全员，普通工程师仅查本人）。 |
| JSON `{ "action": "download-original", "archiveId": "..." }` | 按真实 `mime_type` 下载保留的原始图纸文件（PDF / JPG / PNG 等）。 |
| JSON `{ "action": "retry-pdf-archives", "archiveId"?: "..." }` | 仅管理员可调用，手动重置并补传 `pending`/`failed` 原件至远端归档桥接服务。 |
| JSON `{ "action": "cancel", "jobId": "..." }` | 返回更新后的任务详情。 |
| JSON `{ "action": "revise", "jobId": "...", ... }` | 提交产品名称、数量、长度、物料、工序和待确认疑点，返回更新后的任务详情。仅已完成任务可修订。 |
| JSON `{ "action": "list-extended-rates" }` | 返回当前工序、标准及后段工序名、默认基线数量。 |
| JSON `{ "action": "save-extended-rates", "rates": [...] }` | 保存整张扩展工价表。每行包含 `name`、`unit`、`rate`、`note`。重名、与系统工序同名或非法单价返回 `400`。 |
| JSON `{ "action": "reset-extended-rates" }` | 恢复默认扩展工价并返回保存后的工序。 |
| JSON `{ "action": "delete", "jobId": "..." }` | 删除已结束任务，返回 `{ "deleted": true }`。进行中返回 `409`。 |

找不到任务或工作簿时返回 `404`。任务状态为 `queued`、`running`、`completed`、`failed`、`cancelled`。阶段为 `queued`、`analyzing`、`building`、`completed`、`failed`、`cancelled`。时间字段为 UTC ISO 8601。创建时同步校验并渲染图纸，整个图纸渲染过程（PDF/图片渲染、页面证据提取与局部图发布）经过进程锁。线程池并发执行模型识别与工作簿生成。历史记录支持刷新页面后继续查询。取消会结束本地任务和结果接收，已经送达中转站的请求仍可能计费。服务每个模型阶段按所选渠道发起一次逻辑调用，遇可重试 HTTP 状态（408/429/502/503/504/524）、传输超时或可重试断流且剩余预算充足时最多自动重试一次；HTTP 200 内的 SSE 限流/超时不自动重试。手动重提前应核对用量记录，业务结果须由工程师复核。

可选字段 `analysisDepth` 接受 `deep`（默认）与 `fast`。深度模式依次排队、识别图纸（`analyzing`）、搜证（`researching`）、反方复核（`auditing`）和生成 Excel（`building`）。快速模式只调用一次模型，跳过公开行情与反方复核。深度模式的 `criticModelKey` 可选 `same`（默认）、`gemini` 或 `gpt`。复核渠道配置缺失时提交返回 `503`。

两种模式均使用调用方的 Bearer 令牌与现有 RLS 读取实时采购库和历史成品成本。实时库未命中时，历史实单同单位、同型号或同规格且价格一致的记录标为 A。深度估价模式对尚未达到 A 级的主材查询公开行情。反方仅能采信同一物料搜索结果中的安全 HTTPS 链接，阻断问题自动加入待确认清单。任务结果记录证据等级、C 级成本占比、搜证状态和反方结论。在线修订会重算分级，并保留反方记录。Excel 的价格来源说明页可查看来源和复核台账。

联网搜索配置为服务端环境变量 `AI_QUOTE_SEARCH_PROVIDER`（`tavily`、`serper`、`bocha` 或 `brave`）、`AI_QUOTE_SEARCH_API_KEY` 和可选的 `AI_QUOTE_SEARCH_ENDPOINT`（完整 HTTPS API 地址）。缺少配置或上游报错时降级，拆图和复核继续。搜索仅发送物料规范、品牌及料号组成的关键词。旧任务启动时通过 SQLite 新增列保留原记录。

## 内部纯 BOM 联动 API

业务后端使用无查询参数的 `POST /api/internal/bom`（完整对接指南与 `crm-ai` 落地方案见 [`docs/crm-ai-bom-integration.md`](../../docs/crm-ai-bom-integration.md)）。每次发送 `X-Internal-Token`，值与服务端 `AI_QUOTE_INTERNAL_TOKEN` 一致。服务端配置去除首尾空白后须为至少 16 个可见、非空白的 ASCII 字符。可选 `X-Caller-Id` 默认 `crm-ai`，允许 1 至 64 个 ASCII 字母、数字、下划线、点或连字符。任务和项目按调用方 ID 隔离（`internal:<caller_id>`），调用方后端应固定使用自己的 ID，且内部调用方任务与项目**永久不自动裁剪**。该接口使用服务端令牌，处理过程无需 Supabase、采购价格、行情或 Excel；但上传的原始图纸仍会按全格式原件留存策略持久化至 `originals/`（`source = "internal_bom"`），且不随 `delete-job` / `delete-project` 删除。

### 单图

用 `multipart/form-data` 上传 `drawings`（同名字段可重复，支持 PDF / JPG / PNG，1 至 5 份文件、合计最多 20 MiB 和 6 页）。可提供 `notes`（最多 2000 字）、`externalProjectNo`（1～100 字符，无控制字符）、`bypassCache`（`"true"` / `"false"`，默认 `"false"`）及以下选项。提交返回 `202` 和任务详情，从响应的 `id` 获取后续操作所需的 `jobId`。

| 字段 | 允许值与默认行为 |
| --- | --- |
| `modelKey` | 默认 `auto`，优先 GPT，未配置时使用 Gemini；也可指定 `gemini` 或 `gpt`。 |
| `analysisDepth` | 默认 `smart`（初版拆图 + 本地规则核验，按风险动态决定是否触发反方复核）；`deep` 强制视觉复核；`fast` 仅拆图。 |
| `criticModelKey` | 默认 `auto`，默认与主渠道相同（即 GPT 主提 + GPT 独立反方复核）；也可指定 `same`、`gemini` 或 `gpt`（选 Gemini 复核时推理强度上限为 `medium`）。 |
| `reasoningEffort` | 默认 `high`，支持 `none`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`。 |

后续操作使用 `Content-Type: application/json`（严禁携带未知字段）。

| JSON 请求 | 响应 |
| --- | --- |
| `{"action":"list-jobs","limit":20,"externalProjectNo":"..."}` | `{"jobs":[...]}`（支持按 `externalProjectNo` 精确筛选；传入空串返 `400`） |
| `{"action":"get-job","jobId":"..."}` | 独立单图任务详情（不可查项目子图，子图须走 `get-project`），包含实际模型和复核渠道、状态、阶段、错误、`externalProjectNo` 及 `result`。 |
| `{"action":"get-page","jobId":"...","pageIndex":0}` | 单图或子图渲染图页 PNG（`image/png`；单图解析中尚无图页时返回 `409`）。 |
| `{"action":"list-revisions","jobId":"..."}` | 单图或子图修订前快照历史（`v0..vN-1`）与 `currentRevision`（满足纯 BOM 校验）。 |
| `{"action":"revise-job","jobId":"...","expectedRevision":0,...}` | 提交修订后的纯 BOM 内容（单图省略 `projectId`，子图必填 `projectId`），重跑本地规则并失效缓存；单图返回任务详情，子图返回更新后的项目详情。 |
| `{"action":"cancel-job","jobId":"..."}` | 更新后的任务详情。 |
| `{"action":"delete-job","jobId":"..."}` | `{"deleted":true}`，同时清理 `pages/<job_id>/`、缓存与修订快照（保留 `originals/` 原件）。请先取消或等待活动任务结束。 |

任务状态包括 `queued`、`running`、`completed`、`failed` 和 `cancelled`。完成时读取 `result.bomItems`、`techRequirements`、`questions`、`auditFindings`、`manualReview`、`routing` 和 `audit`。物料包含规格、单位、净用量、含余量用量和来源。复核出现可降级错误时，`audit.status` 为 `failed`，仍返回初版 BOM。时间为 UTC ISO 8601。

### 整套项目

1. 用 JSON 创建项目，示例为 `{"action":"create-project","name":"控制柜线束","quantityMode":"set","setQuantity":10,"externalProjectNo":"XM261222A3F2"}`。项目可带 `notes`、`externalProjectNo` 和单图表格中的四个模型选项。创建返回 `201` 和项目详情，使用其中的 `id` 作为 `projectId`。
2. 对 1 至 30 张子图分别发送 multipart。每次附 `projectId` 和该张子图的 `drawings`，可带 `partNo`、`title`、`notes`、`qtyPerSet`（默认 1）、`quantity`（默认 100）、`included`（默认 `true`），子图自动继承父项目 `externalProjectNo`（表单不可重复传该字段）。省略 `itemOrder` 时按上传顺序递增。可指定 `clientItemId` 作为项目内的幂等 ID，省略时由服务端生成。新上传返回 `201`，使用同一 ID 重复上传返回 `200` 和已有子图。
3. 发送 `start-project` 后用 `get-project` 轮询。项目并发拆图、复核并生成汇总，最终状态包括 `completed`、`partial_failed`、`failed`，取消后为 `cancelled`。完成的子图可在部分失败时继续用于汇总，失败子图可重试。

| JSON 请求 | 响应 |
| --- | --- |
| `{"action":"list-projects","limit":20,"externalProjectNo":"..."}` | `{"projects":[...]}`（支持按 `externalProjectNo` 精确筛选；传入空串返 `400`） |
| `{"action":"get-project","projectId":"..."}` | 项目详情、状态、子图和汇总。 |
| `{"action":"remove-project-item","projectId":"...","jobId":"..."}` | 更新后的项目信息（仅草稿状态可移除）。 |
| `{"action":"start-project","projectId":"..."}` | `202` 和项目详情（可选 `reasoningEffort`、`bypassCache`）。 |
| `{"action":"retry-project-item","projectId":"...","jobId":"..."}` | `202`，重跑指定失败/已取消子图（自动跳过缓存；若显式传 `bypassCache: false` 返回 `400`）。 |
| `{"action":"retry-project-failed","projectId":"..."}` | `202`，重跑全部失败/已取消子图（自动跳过缓存；若显式传 `bypassCache: false` 返回 `400`）。 |
| `{"action":"cancel-project","projectId":"..."}` | 更新后的项目详情。 |
| `{"action":"delete-project","projectId":"..."}` | `{"deleted":true}`，同时清理子图图页、缓存与修订快照（保留 `originals/` 原件）。 |

启动和重试时可提供 `reasoningEffort`。项目详情在 `items` 返回子图，并在 `aggregatedBom` 及 `summary.aggregatedBom` 提供汇总物料。汇总按规范化规格、单位和客供标记合并，仅计入 `included=true` 且已完成的子图。被排除的子图仍可在 `items` 查看。`set` 模式以 `qtyPerSet` 计算单套 `setNetQty`、`setCutQty`，乘 `setQuantity` 得 `orderNetQty`、`orderCutQty`。`independent` 模式以各子图的 `quantity` 计算订单量，单套数量字段为 `null`。每行包含物料编码、分组键、子图和料号列表以及 `breakdown` 用量明细。汇总还包含工程疑点、复核发现和总体结论。

### 服务端配置

在服务端私有环境文件配置 `AI_QUOTE_INTERNAL_TOKEN`。可选 `AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS` 默认 4，控制内部活动工作负载，并与工程师报价配额分别计数；可选 `AI_QUOTE_BOM_CACHE_CALLERS`（逗号分隔调用方 ID，如 `crm-ai`）为指定内部调用方启用纯 BOM 结果缓存。两个通道共享执行线程池。SQLite 在既有任务和项目表增量加入 `job_kind`，历史报价沿用 `quote` 类型；内部任务使用 `bom`。进程重启时，遗留的排队或运行记录会标为失败，保留已有结果，项目可重试失败子图。

配置缺失或主模型渠道不可用返回 `503`，令牌缺失或不匹配返回 `401`，非法调用方 ID、查询参数或请求字段返回 `400`。找不到当前调用方的任务或项目返回 `404`，状态冲突返回 `409`，请求体超限返回 `413`，无法渲染的图纸返回 `422`，配额不足返回 `429`。响应禁用缓存。独立启动器使用环境变量白名单时，应将上述三个变量（`AI_QUOTE_INTERNAL_TOKEN`、`AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS`、`AI_QUOTE_BOM_CACHE_CALLERS`）加入白名单。

Nginx 可在给业务后端使用的 HTTPS 站点添加精确路由。网络访问范围按部署环境限制。

```nginx
location = /api/internal/bom {
    if ($request_method != POST) { return 405; }
    if ($args != "") { return 400; }
    client_max_body_size 21m;
    proxy_connect_timeout 5s;
    proxy_send_timeout 360s;
    proxy_read_timeout 360s;
    proxy_pass http://127.0.0.1:5199;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Internal-Token $http_x_internal_token;
    proxy_set_header X-Caller-Id $http_x_caller_id;
}
```

## 云服务器配置

1. 在已部署的 HTTPS 站点同源反向代理 `/api/ai-quote` 到 `127.0.0.1:5199`。仅开放 HTTPS 给浏览器；不要将 Flask/Waitress 端口对公网监听。
2. 在服务器克隆与线上前端相同的应用提交，并从项目根目录使用独立虚拟环境安装：

   ```bash
   python3 -m venv /opt/wire-harness-designer/venv
   /opt/wire-harness-designer/venv/bin/pip install -r /opt/wire-harness-designer/server/ai_quote/requirements.txt
   ```

3. 以专用、无登录 shell 的 Linux 服务用户运行：

   ```bash
   cd /opt/wire-harness-designer
   exec /opt/wire-harness-designer/venv/bin/python -m waitress --host=127.0.0.1 --port=5199 --threads=4 server.ai_quote.app:app
   ```

   建议用 systemd 托管，配置 `Restart=on-failure`、`NoNewPrivileges=true`、`PrivateTmp=true`、`ProtectSystem=strict`、`StateDirectory=wire-harness-ai-quote`、`StateDirectoryMode=0700`、`MemoryMax` 和 `TimeoutStopSec`。每个数据目录由一个服务进程使用，进程内部使用线程池。首次打开任务存储时会把上次进程残留的排队或运行任务标为失败，并保留已完成的结果。需要 Python 3.11+、SQLite 3.35+ 和仓库内 `.agents/skills/harness-bom-quote` 完整目录。若云服务器与前端不在同一主机，代理应通过受保护的内网连接到服务。

4. 服务端环境文件保留在仓库之外（由 systemd 直接 `EnvironmentFile=` 加载时可用 `root:root`、`chmod 600`；若由非 root 运行用户的独立启动器读取，则须设为 `root:<服务运行组>`、`chmod 640`，避免 `sed -i` / `chmod 600` 导致运行用户报 `PermissionError`），只定义：

   ```dotenv
   AI_QUOTE_GEMINI_ENDPOINT=https://relay.example.invalid/v1/messages
   AI_QUOTE_GEMINI_MODEL=该分组支持的Gemini模型ID
   AI_QUOTE_GEMINI_API_KEY=Gemini渠道业务密钥
   AI_QUOTE_GEMINI_AUTH=bearer
   AI_QUOTE_GPT_ENDPOINT=https://relay.example.invalid/v1/responses
   AI_QUOTE_GPT_MODEL=该分组支持的GPT模型ID
   AI_QUOTE_GPT_API_KEY=GPT渠道业务密钥
   SUPABASE_URL=https://项目.supabase.co
   SUPABASE_PUBLISHABLE_KEY=Supabase publishable key
   # 持久化数据目录（CentOS 7 / systemd 219 不支持 StateDirectory=，生产环境必须显式配置）
   AI_QUOTE_DATA_DIR=/var/lib/wire-harness-ai-quote
   # 可选：公开行情搜索（支持 tavily / serper / bocha / brave）
   AI_QUOTE_SEARCH_PROVIDER=serper
   AI_QUOTE_SEARCH_API_KEY=搜索服务业务密钥
   # AI_QUOTE_SEARCH_ENDPOINT=https://google.serper.dev/search
   # 可选：全格式原件远端归档桥接（同步至海外 Supabase pdf-archive Edge Function / Google Drive）
   # PDF_ARCHIVE_SECRET=与 Edge Function 一致的归档密钥（通过请求头 x-pdf-archive-secret 鉴权）
   # PDF_ARCHIVE_ENDPOINT=https://项目.supabase.co/functions/v1/pdf-archive/upload（留空时自动由 SUPABASE_URL 派生）
   ```

   示例地址不可用，请替换为已确认的服务地址。旧版 `OPENAI_API_KEY` 和 `AI_QUOTE_MODEL` 不再用于报价。严禁将凭据写入仓库、Vite 环境变量、systemd unit 文本、客户端代码或日志。运行身份**不能**读取 Supabase `service_role` / secret key，也不能更改 RLS。若线上通过独立启动器白名单加载环境文件，新增环境变量（如 `AI_QUOTE_DATA_DIR`、`AI_QUOTE_SEARCH_*`、`PDF_ARCHIVE_SECRET`、`PDF_ARCHIVE_ENDPOINT`）时须同步更新启动器的变量白名单并重启服务，否则会被静默过滤；若部署门禁校验主 unit 哈希并禁止 systemd `DropInPaths`，则必须通过环境文件加启动器白名单注入，不要新增 `.service.d/` drop-in。

   宿主机运维排查兼容性说明：当前生产宿主机为 **CentOS 7（systemd 219，系统默认 `python3` 为 Python 3.6.8）**，业务服务运行在独立 Python 3.12 运行时中；编写宿主机排查命令时避免使用 `systemctl show --value`（改用 `systemctl show <unit> -p <属性> | cut -d= -f2`）以及 Python 3.8+ 语法。systemd 219 **不支持 `StateDirectory=`**（systemd 235+ 才支持），在开启 `PrivateTmp=yes` 且代码目录只读的正式环境上，必须预先创建持久化目录（如 `/var/lib/wire-harness-ai-quote`，属主为服务运行用户、权限 `0700`）并显式配置 `AI_QUOTE_DATA_DIR`，否则会静默降级写入进程私有 `/tmp/wire-harness-ai-quote`，导致每次重启或发版清空历史任务、工作簿和自定义扩展工价。

   数据存储边界与状态目录：服务对远程 Supabase **只读不写**，仅凭调用方 Bearer 令牌读取 `/auth/v1/user`、RPC `current_app_role`，以及 `pricing_settings`、`catalog_items`、`material_prices`、`finished_harness_cost_analyses` 四张表，不向远程库写入任务历史或上传图纸/Excel。所有任务与项目状态保存在本地状态目录（依次读取 `AI_QUOTE_DATA_DIR`、systemd 提供的 `STATE_DIRECTORY`、本地 `server/ai_quote/.data`；不可写时记录告警并降级至系统临时目录下的 `wire-harness-ai-quote`）。状态目录包含 `jobs.db`（WAL，含 `ai_quote_jobs`、`ai_quote_projects`、`ai_quote_extended_rates`、`ai_quote_kv`、`ai_bom_result_cache`、`ai_bom_revisions`、`ai_quote_revisions`、`ai_quote_pdf_archives` 八张表）、`workbooks/`（单图与整套项目 Excel）、`pages/`（单图报价、单图 BOM 与整套项目子图统一持久化的渲染 PNG 图页；登录用户单图保留最近 50 条并同步裁剪图页与修订快照，内部 `internal:*` 任务永久不自动清理，仅主动删除时清理）、`originals/`（全格式原件留存目录，保存 PDF / JPG / PNG 等上传原件并按 SHA-256 + 规范扩展名去重，不随任务删除或 50 条历史裁剪清除，配置 `PDF_ARCHIVE_SECRET` 后后台异步同步至远端归档桥接且服务启动时自动补传未超上限的 `pending`/`failed` 记录）、`pending/`（渲染期间临时目录，首次登录后请求接口时懒加载建库）以及 `logs/`（脱敏 JSONL 结构化运行日志与实例假名盐 `.actor-salt`，不写入任何业务图纸、BOM、`externalProjectNo`、备注或凭据）。进程重启恢复时会保留已完成结果：遗留活动任务标为 `failed`，活动项目按已完成子图情况标为 `partial_failed` 或 `failed`（若纯 BOM 项目全部子图均已完成则补齐汇总并转为 `completed`）。旧版 SQLite 启动时补齐新增字段并保留原记录。并发线程数由 `AI_QUOTE_MAX_CONCURRENT_JOBS` 控制，默认 4，范围 1 至 8；项目内子图并发由 `AI_QUOTE_PROJECT_MAX_CONCURRENCY` 控制，默认 2，范围 1 至 16；在途模型请求许可由 `AI_QUOTE_MAX_UPSTREAM_INFLIGHT` 控制，默认 6，范围 1 至 24。活动任务配额包括正在接收并渲染、排队和运行的任务，`AI_QUOTE_MAX_USER_ACTIVE_JOBS` 和 `AI_QUOTE_MAX_ACTIVE_JOBS` 分别默认 2 和 8。

## 结构化观测日志与只读诊断

服务端每次 HTTP 响应均附带 16 位十六进制 `X-Request-Id` 响应头（仅用于链路追踪，不修改业务 JSON 结构），并在后台单写线程向 `<状态目录>/logs/events.jsonl` 写入脱敏 JSON Lines 事件，同时将净化后的 WARNING/ERROR 镜像至 stderr（供 systemd journal 采集）。日志模块零新增必填环境变量，开箱复用已有状态目录；如需微调，可按需配置以下可选变量：

- `AI_QUOTE_LOG_DIR`：自定义绝对日志目录（需独立于 `workbooks/`、`pages/`、`pending/`、`originals/`；主体假名盐仍保存在 `<状态目录>/logs/.actor-salt`）。
- `AI_QUOTE_LOG_MAX_BYTES`：单卷最大字节数，默认 `10485760`（10 MiB），范围 `4096`–`16777216`。
- `AI_QUOTE_LOG_BACKUPS`：轮转保留份数，默认 `5`，范围 `1`–`10`（默认总容量 ≤60 MiB）。
- `AI_QUOTE_LOG_STDERR`：是否向 stderr 镜像净化后的 WARNING/ERROR（`1` 开启，默认；`0` 关闭）。

排查线上或本地问题时，可使用只读诊断 CLI（严禁直接写或打开活动 WAL 库；仅 `--snapshot-db` 接受另行备份的静态离线副本）：

```bash
# 本地开发（仓库根目录）
python -B -m server.ai_quote.diag summary --since 24h
python -B -m server.ai_quote.diag errors --since 24h --limit 20 --format text
python -B -m server.ai_quote.diag trace --request <16位追踪码>
python -B -m server.ai_quote.diag trace --job <32位任务ID>
python -B -m server.ai_quote.diag trace --project <32位项目ID> --since 7d
python -B -m server.ai_quote.diag health

# 云服务器宿主机（使用业务 Python 3.12 虚拟环境显式指定持久化目录）
/opt/wire-harness-designer/venv/bin/python -B -m server.ai_quote.diag summary --data-dir /var/lib/wire-harness-ai-quote --since 24h
/opt/wire-harness-designer/venv/bin/python -B -m server.ai_quote.diag health --data-dir /var/lib/wire-harness-ai-quote
```

5. Nginx 代理示例（位于现有 HTTPS `server` 中）：

   ```nginx
   location = /api/ai-quote {
       if ($request_method != POST) { return 405; }
       if ($args != "") { return 400; }
       client_max_body_size 21m;
       proxy_connect_timeout 5s;
       proxy_send_timeout 360s;
       proxy_read_timeout 360s;
       proxy_pass http://127.0.0.1:5199;
       proxy_set_header Host $host;
       proxy_set_header X-Forwarded-Proto $scheme;
   }
   ```

   生产 Nginx 仅放行无查询参数的 `POST /api/ai-quote`（非 `POST` 返回 `405`，携带 `?` 查询字符串返回 `400`），浏览器端所有上传与任务/工价操作均通过无查询参数 `POST`（multipart 表单或 JSON Body `action`）完成。前端开发模式由 `vite.config.ts` 的 `guardAiQuoteDevProxy` 插件镜像同一限制并精确代理 `^/api/ai-quote$` 到 `localhost:5199`，便于在开发期提前暴露网关不兼容问题。上线后可用登录的工程师或管理员账号验证提交、轮询、修订、扩展工价维护与工作簿下载。

## 本地开发与一键启动

Windows 开发机可直接双击项目根目录的 [`启动线束设计系统.cmd`](../../启动线束设计系统.cmd)（底层执行 [`scripts/start-local-system.ps1`](../../scripts/start-local-system.ps1)）：

1. 首次运行会自动检查 Node.js、npm、Python 与 `server/ai_quote/requirements.txt` 依赖，并从 [`scripts/ai-quote.env.example`](../../scripts/ai-quote.env.example) 在项目根目录生成受 `.gitignore` 忽略的 `.env.ai-quote.local`；
2. `.env.ai-quote.local` 仅保存 AI 拆图服务所需的运行变量（与线上服务端独立环境文件一一对应，避免与根目录 `.env` 中高权限 Supabase 管理密钥混放）；留空 `SUPABASE_URL` / `SUPABASE_PUBLISHABLE_KEY` 时会自动复用根目录 `.env` 的公开 `VITE_SUPABASE_*` 配置；
3. 脚本会将该配置仅注入本地 `5199` 后端子进程（不写入系统环境变量、不向前端进程透传），依次拉起 `127.0.0.1:5199` 与 `localhost:5173`，完成后端/页面/代理三项连通性检查后自动打开 `http://localhost:5173/ai-quote`；也支持传入 `-CheckOnly -NoPause` 做只读依赖与脱敏配置核验。

## 首轮模型验证

先取得获准外发的历史线束图纸和人工确认版 BOM、工艺与实际询价记录，建立固定的脱敏对照集。统计物料及用量、关键规格、工序、图文冲突和工程疑点的识别准确率，以及耗时和费用。记录模型 ID、日期、页码和人工修订。运行 `python -B -m unittest server.ai_quote.test_quote` 使用模拟 API 响应验证权限、流程和 Excel，不能替代模型实测。

按[第一阶段验收表](../../docs/ai-quote-shuaiapi-phase-1.md)在取得外发与计费授权后，分别使用两条渠道处理相同的单页和多页样本。核对模型标记、图片页数、工价与报价拦截，确认失败时没有额外请求。不要把样本图、凭据或原始模型响应提交到仓库。
