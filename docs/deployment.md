# 宝塔一键部署

3D 模型新增静态引擎资源和保留数据的迁移：发布前按 [3D 模型实施与验收记录](model-preview-validation.md) 准备 `20261104_model_preview.sql`、备份与真实云端验收。`npm run build` 自动准备 `dist/model-engine/`，部署时需连同 Worker chunk 一起包含；WASM 返回 `application/wasm`，`.mjs` 返回 JavaScript MIME。不要通过重置数据库安装此功能。

当前生产站点的 Nginx MIME 表缺少 `.mjs` / `.wasm`。已在 `/www/server/panel/vhost/nginx/designer.wltlink.com.conf` 增加以下站点专用配置；迁移站点时需一并安装。修改前备份配置，执行 `nginx -t` 通过后再重载，配置检查失败则恢复备份：

```nginx
location ^~ /model-engine/ {
    types {
        application/javascript mjs js;
        application/wasm wasm;
        text/plain md;
    }
    try_files $uri =404;
}
```

## 三维模型发布记录（2026-11-04）

- 根据本轮明确授权，将提交 `6f9cc0b` 发布到 `https://designer.wltlink.com`；执行 Supabase 项目 `wioaznspvchiogdxvtun` 的 `supabase/updates/20261104_model_preview.sql`。
- 执行前备份 public/auth/storage 数据库结构与数据、对象清单及 57 个 Storage 实际文件（12,306,233 字节）。备份位于本机受限目录 `.tmp/model-release/2026-11-04T08-03-28-417Z/`，不入 Git。数据库备份已恢复到独立本地 PostgreSQL，并演练迁移两次；统一 UTC 后核对原有 47 张表的行数及内容哈希相同。远程迁移在事务内再次核对后提交，原有桶和对象未变。
- 模型桶私有、上限 20 MiB，模型表 RLS 及 5 条策略就绪；匿名 REST 读取模型返回 401，文件服务状态 RPC 返回 200。未上传真实模型至 Storage，也未执行真实账号保存/刷新/跨账号端到端验收。
- `npm run deploy` 的全仓 ESLint、1054 项测试、前端/服务端/云函数类型检查与构建通过。发布包 SHA256 为 `0b35b55710bccdd3d1b0d1888773f4cb81a5a88cff21530c7cbfb6a80b5000c4`；旧站点备份为 `/www/wwwroot/designer.wltlink.com/.deploy-backup-20261104081240521`。
- Nginx 站点配置备份为 `/www/server/panel/vhost/nginx/designer.wltlink.com.conf.model-engine-before-20261104081518`，配置检查与重载成功。公网首页、模型路由、主脚本、模型页面、Worker、OCCT JS/WASM 和许可证均为 200，已核对内容 SHA256 与发布构建相同，MIME 正确。
- 线上前端的 6 个浏览器场景已验证通过，Auth/Storage 写入仍使用本地拦截。真实外部 STEP 仅在浏览器内解析：5848 个三角形、1 个网格、近似 AABB `19.60 × 19.60 × 24.00 mm`，本轮约 6.1 秒。双实体 STEP 首轮因默认 5 秒测试等待不足失败，调整临时线上验收等待为 65 秒后单项通过；未修改产品超时或正式测试。20 次替换前后活跃 GPU buffer 同为 4。

回退前端使用上述旧站点备份，并保留模型表、桶及文件；Nginx 配置可用独立备份恢复后检查重载，不通过整库回灌或删除新表回退功能。

## 日常使用

> **2026-12-15 迁站更新**：`https://designer.wltlink.com` 已正式迁移至新服务器并启用受限 SSH 自动化发布流程。仓库内的 [`scripts/deploy.mjs`](../scripts/deploy.mjs) 现仅用于**本地全量门禁打包**（`npm run deploy:check`，默认限制 Vitest 并发数为 4 防止 Windows 并行超时）和**发布包本地校验**（`--verify-only`）；旧服务器远端上传路径（`npm run deploy` 及不带 `--verify-only` 的 `deploy:publish`）已硬拦截禁用，避免误推旧机。

在 Windows PowerShell 中进入项目目录：

```powershell
cd D:\wire-harness-designer
# 从已提交的版本预先完成全量检查、构建和打包
npm run deploy:check
$releaseId = Read-Host '输入上一步输出的发布 ID'
npm run deploy:publish -- $releaseId --verify-only
# 确认提交已推送到对应 origin 分支，并完成本次需要的 SQL 和云函数步骤后，使用本机受限发布工具推送至新服务器
```

`deploy:check` 和 `--verify-only` 均在本地运行。存在未提交的受跟踪改动、未跟踪的构建输入或额外的忽略版 `public` 文件时，`deploy:check` 产出的包仅供本地验证。未跟踪的 `docs/` Markdown 文件可保留。`npm run lint` 已启用 `.tmp/eslintcache` 增量缓存（冷启动约 55～60 秒，命中缓存二次运行约 3～4 秒），不会影响干净工作区判定。

`npm run build` 仍包含 `tsc -b` 和 Vite 构建。部署预检在 `typecheck` 阶段完成应用类型检查，再调用 `build:frontend` 生成 Vite 产物，省去第二次 `tsc -b`。

### 2026-12-15 迁站与 AI 拆图报价发布记录

- **站点迁移与定时任务交接**：`https://designer.wltlink.com` 已完成从旧宝塔到新纯静态站点的迁移并切换正式域名 DNS（共用原有 Supabase 正式数据库，全程未迁库、未清空数据）。新站已完整保留 SPA 路由、3D 模型（`/model-engine/`）与 DWG（`/libredwg/`）WASM MIME、公开询价代理（`/api/quote-request/{prepare,upload,finalize}` 限流与日志告警）以及 AI 拆图反向代理；旧站 `designer-quote-request.timer` 定时清理任务已停用并交接至新站运行（避免双跑），旧宝塔站点短期保留作热回退兜底。
- **网关契约**：线上 Nginx 对 `/api/ai-quote` 仅放行**无查询参数的 `POST`** 请求（非 `POST` 返回 `405`，携带 `?` 参数返回 `400`）。浏览器端上传图纸使用 multipart `POST /api/ai-quote`，列表/详情/下载/取消/删除/修订/扩展工价维护统一使用无查询参数 JSON `POST /api/ai-quote`（`{"action": "..."}`）。本地 `vite.config.ts` 的 `guardAiQuoteDevProxy` 插件已镜像上述限制，开发期即可提前暴露违规请求。
- **发布基线**：已先后完成 SHUAI API 双模型与 7 档推理强度（默认 `high`）、AI 拆图报价 P0（异步任务、细粒度渲染锁、本地 SQLite 历史与等待体验）与 P1（物料库查价、页面在线修订重算、非标扩展工价维护）至 `https://designer.wltlink.com`（线上生效提交 `dev@b4bbba5`），公网抽检首页、`/ai-quote`、`/request-quote` 均返回 `200`，无查询参数 `POST /api/ai-quote` 返回 `401`，公开询价空请求返回 `400`，服务错误计数为 `0`。后续工作流优化提交 `dev@b574b0e` 补齐了 ESLint 缓存与本地代理守卫。
- **运维备注**：若宿主机 systemd 单元启用了只读文件系统且尚未配置 `StateDirectory=wire-harness-ai-quote`，AI 拆图服务会自动降级至系统临时目录运行；建议由管理员在 systemd 单元补充该配置以跨宿主机重启持久保留历史记录与自定义扩展工价。
- **宿主机环境与 AI 服务变量排查备注（2026-12-16 更新）**：
  - 生产宿主机为 **CentOS 7（`systemd 219`，系统自带 `python3` 为 Python 3.6.8）**，给宿主机编写排查命令时禁止使用 `systemctl show --value`（改用 `systemctl show <unit> -p <属性> | cut -d= -f2`），宿主机侧诊断脚本须兼容 Python 3.6 语法（不使用 `:=` 等 3.8+ 特性）；
  - AI 拆图服务运行在独立 Python 3.12 运行时中，并由启动器按环境变量白名单加载 `/etc/ai-drawing-quote/env`（因此业务变量不会直接出现在 `/proc/<PID>/environ`）；后续若新增环境变量，须同时写入环境文件与启动器白名单并重启服务（`AI_QUOTE_SEARCH_PROVIDER` / `AI_QUOTE_SEARCH_API_KEY` / `AI_QUOTE_SEARCH_ENDPOINT` 已于 2026-12-16 加入白名单并验证通过）。
- **全格式原件留存归档与 Google Drive 异地备份上线记录（2026-12-23 / 2026-12-29）**：
  - 已完成提交 `dev@6cc3fa3` 的全链路部署：Supabase 执行 `supabase/updates/20261223_pdf_archives.sql`、部署 `quote-request`（v5）与 `pdf-archive`（v1）Edge Functions 并配置 `PDF_ARCHIVE_SECRET` + `GDRIVE_*` OAuth Secrets，线上前端与 AI 拆图后端均更新至 `6cc3fa3` 并通过 `ApiCheck`（`verified=api`）、`WebCheck`（`verified=web`）及 `backfill` 实测（历史 `.pdf` 与 `.dwg` 询价原件已成功归档至 Google Drive `wire-harness-pdf-archive/2026/11/`）。
  - **环境文件权限与白名单硬红线**：宿主机 `/etc/ai-drawing-quote/env` 由 `ai-drawing-quote.service` 的非 root 运行用户（`aiq-runtime`）经启动器读取，必须保持 **`root:aiq-runtime`、`0640`** 权限——修改该文件时若使用 `sed -i` 或 `chmod 600` 导致属主/权限变为 `root:root 600`，服务重启会直接报 `PermissionError: '/etc/ai-drawing-quote/env'`。`PDF_ARCHIVE_SECRET` 与 `PDF_ARCHIVE_ENDPOINT` 已于 2026-12-29 加入 `/opt/ai-drawing-quote/launch.py` 的 `ALLOWED_ENV` 白名单并验证通过；严禁新增 `/etc/systemd/system/ai-drawing-quote.service.d/` drop-in（会破坏 `UNIT_HASH` 与空 `DropInPaths` 门禁）。

## 旧服务器历史连接配置（2026-12-15 迁站前归档，已停用远端发布）

| 配置 | 值 |
| --- | --- |
| SSH | `root@8.135.107.54:22` |
| Nginx 站点根目录 | `/www/wwwroot/designer.wltlink.com/dist` |
| 网站 | `https://designer.wltlink.com` |
| 默认私钥 | `%USERPROFILE%\.ssh\designer_deploy` |
| ED25519 主机指纹 | `SHA256:06BI4UJaX4VD2exZ+ebvSyJR00iw1OOeke+eOSHmQMU` |

迁移服务器或站点目录时，更新 [`scripts/deploy.mjs`](../scripts/deploy.mjs) 中的 `host` 和 `base`。如果域名也发生变化，同步更新 [`scripts/deploy-remote.sh`](../scripts/deploy-remote.sh) 健康检查中的 `--resolve` 主机名和 HTTPS 请求地址。运行 `npx vitest run tests/deploy.test.ts` 检查发布与回滚流程；该测试模拟 HTTP 响应，切换站点前还需在目标服务器核对新域名的证书和首页响应。私钥路径可用 `$env:DEPLOY_SSH_KEY` 覆盖。

宝塔面板端口 9527 不参与部署。脚本要求本机具有 Node/npm、OpenSSH（ssh/scp）、tar；部署回归测试在 Windows 使用 `C:/Program Files/Git/bin/bash.exe`，需安装 Git for Windows。服务器使用 Bash、tar、sha256sum、flock、curl、cmp 及现有 www 用户。

部署使用密钥认证、严格主机身份检查，不自动接受新主机、不回退到密码。换电脑后先核对服务器指纹并手动连接一次。私钥和密码不可写入仓库；自定义密钥路径：

```powershell
$env:DEPLOY_SSH_KEY = "$env:USERPROFILE\.ssh\designer_deploy"
ssh -i $env:DEPLOY_SSH_KEY -o IdentitiesOnly=yes -p 22 root@8.135.107.54 "echo SSH_OK"
```

加密私钥需先载入本机 ssh-agent，否则自动部署会因 BatchMode 拒绝交互而停止。

## 发布流程与保留策略

1. 预检运行全仓 ESLint、Vitest、应用与服务端 TypeScript 检查、Deno 云函数检查和生产构建。各阶段输出实际耗时。
2. `.tmp/deploy/<发布ID>/` 保存 `dist.tar.gz` 和 `release.json`。清单记录 Git 分支与提交、构建环境指纹和包的 SHA256。正式发布前从该目录重算 SHA256，校验远端 Git 分支后直接上传该包。
3. SSH 检查目标目录后上传压缩包。服务器持有 `flock` 锁，避免两个发布同时切换文件。
4. 校验压缩包 SHA256 和路径，拒绝链接及 `.well-known` 内容。复制现有 dist 到临时目录后覆盖新产物，因此原 `.well-known`、其他站点文件及旧哈希静态资源继续保留。
5. 将旧 dist 移到 `.deploy-backup-<版本号>`，新目录改名为 dist。两次改名之间存在极短访问空窗；此方案不是零停机原子切换。
6. 通过本机 Nginx HTTPS 请求首页，核对响应内容与新 index.html 完全一致。失败时自动恢复旧目录，失败版本保存在 `.deploy-failed-<版本号>`。

检查失败立即终止，不跳过门禁。脚本不修改 Nginx、不删除现有压缩包、dist-1 或数据库。前端首页检查不能替代登录、报价等业务验收。SSH 断线、服务器断电或进程被强制终止时，不保证自动回滚，需检查 dist 和备份目录后恢复。

备份、上传包、响应文件和失败临时目录暂不自动清理。每次发布需要容纳旧站点副本和新压缩包；旧静态资源也会累计。空间不足时停止发布，确认备份已不再需要后由维护者精准清理，不使用通配符删除整个站点。

## 手动回滚

先确认没有部署正在运行，并选定确实存在的 `.deploy-backup-<版本号>`。在服务器执行下列脚本，将版本号替换为实际值；当前版本会保留，不删除文件：

```bash
(
  set -eu
  cd /www/wwwroot/designer.wltlink.com
  exec 9> .deploy.lock
  flock -n 9
  backup='.deploy-backup-替换为实际版本号'
  saved=".deploy-manual-$(date +%Y%m%d%H%M%S)"
  test -f "$backup/index.html"
  test -d dist
  test ! -e "$saved"
  mv dist "$saved"
  if ! mv "$backup" dist; then
    mv "$saved" dist
    exit 1
  fi
  curl --fail --silent --show-error --max-time 30 \
    --resolve designer.wltlink.com:443:127.0.0.1 https://designer.wltlink.com/ >/dev/null
)
```

如 dist 因异常中断而不存在，不执行上述两目录交换；由维护者核实版本后将备份目录恢复为 dist。回滚后再次检查登录和相关业务。

## Supabase 发布边界

本命令只发布前端，不执行 SQL、数据迁移或 Supabase Edge Function 发布。前端 deploy 成功不代表后端已升级；涉及数据结构、权限或报价协议变化时，必须按 [数据保留升级说明](data-preserving-upgrades.md) 与 [SQL 执行说明](../supabase/sql/README.md) 完成备份、迁移核对与函数部署，再发布前端。

- 项目与图纸版本控制（`supabase/updates/20261014_document_revision.sql`）必须与新前端在同一维护窗口发布；旧页面在权限收紧后会保存失败并保留本地草稿，需提示用户刷新。
- 部署 `quote` 函数前必须先运行 `npm run quote:build` 生成最新 `engine.js`，再由已授权的部署人员执行 `supabase functions deploy quote`；未变更的函数不无故重发。
- 成本同步脚本只允许在单独授权下执行，先预览再 `--commit`；禁止把远程迁移或同步动作混入前端部署命令。发布前备份相关数据并确认恢复方案，不可只更新前端而遗漏配套变更。

## 验证记录

2026-10-12：SSH 密钥连接及服务器工具、Nginx 根目录已核实。部署回归测试使用本地临时站点，覆盖发布成功、保留 `.well-known` 和旧资源、SHA256 错误、拒绝覆盖验证目录、健康检查失败恢复旧版本。测试模拟 curl、chown、flock，真实执行文件复制、解压和目录切换；锁竞争及线上故障回滚尚未实测。

本地 `npm run deploy:check` 已通过：ESLint 0 错误、0 告警，106 个测试文件 / 895 项测试通过，TypeScript 和 Vite 生产构建通过，压缩包与 SHA256 已生成。Vite 提示部分分包超过 500 kB，属于构建体积提示，本次未调整业务分包。

随后执行 `npm run deploy` 完成首次线上发布，重复通过上述门禁，上传、SHA256 校验、备份和站点切换成功。公网首页返回 HTTP 200，内容与本地构建一致；`.well-known` 与旧版本逐文件比对一致。备份目录为 `/www/wwwroot/designer.wltlink.com/.deploy-backup-20261012062756016`（版本号使用 UTC 时间）。本次未更新数据库或 Supabase 函数，也未执行线上登录、报价等业务验收。
