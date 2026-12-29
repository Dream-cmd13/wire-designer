# `crm-ai` 项目模块对接纯 BOM 拆解服务指南

本文档面向 `crm-ai` 后端、前端与运维负责人，提供将 `crm-ai` 项目流程接入线束设计器内部纯 BOM 拆解接口 `POST /api/internal/bom` 的完整契约、数据边界、权限防越权方案、联调示例与上线前检查表。

> 重要约束：本文档不包含任何真实密钥、令牌、内网 IP 或生产主机信息；所有示例均使用占位符。

---

## 1. 接入架构、隔离与数据留存边界

```text
浏览器（crm-ai 前端）
  └─▶ crm-ai Flask 后端（校验登录态 + 校验项目归属权 + 注入内部凭证并转发）
        └─▶ HTTPS POST https://<designer-domain>/api/internal/bom
              ├─ Header: X-Internal-Token: <AI_QUOTE_INTERNAL_TOKEN>
              ├─ Header: X-Caller-Id: crm-ai
              └─ 仅放行无查询参数的 POST 请求
```

### 1.1 安全与隔离约定
- **严禁将 `X-Internal-Token` 下发给浏览器或写入任何前端环境变量**；所有调用必须经 `crm-ai` Flask 后端中转。
- **调用方级隔离**：线束设计器按 `X-Caller-Id`（允许 `1..64` 位 ASCII 字母、数字、`_`、`.`、`-`，默认 `crm-ai`）将任务与项目严格隔离在 `internal:<caller_id>` 命名空间下；内部调用方配额（`AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS`）与登录用户的报价配额独立计数。
- **跨项目防越权（必须由 `crm-ai` 后端兜底）**：`crm-ai` 内所有登录用户在设计器侧共享同一个 `X-Caller-Id: crm-ai`。`get-project`、`get-job`、`get-page`、`list-revisions`、`revise-job`、`cancel-*`、`delete-*` 等操作仅凭 `projectId` / `jobId` 索引，**设计器侧不感知 `crm-ai` 的单个终端用户权限**。因此 `crm-ai` 后端在转发任何带 `projectId` 或 `jobId` 的请求前，**必须校验该远端 ID 归属于当前登录用户有权访问的 `crm-ai` 项目**（详见第 7 节）。

### 1.2 纯 BOM 纯度与数据留存边界
- **纯 BOM 强校验**：内部接口不读取 Supabase、物料采购价、公开行情或扩展工价，不生成/不存储静态 `.xlsx` 或 `.json` 文件，响应体不包含任何价格、工价、工作簿或 `runMetrics` 字段。
- **任务与渲染图页留存**：
  - 内部调用方的单图与整套项目**永久不自动裁剪**（区别于登录用户的 50 条自动裁剪上限）。
  - 渲染后的图页 `pages/<job_id>/page-*.png` 用于在线回看、失败重试与修订校验；主动调用 `delete-job` / `delete-project` 时会物理清理对应任务记录、修订快照、BOM 缓存索引与 `pages/<job_id>/` 目录。
- **上传原件留存与归档（重要）**：
  - 单图提交与项目子图上传时，服务端会同步捕获原始上传文件（PDF / JPG / PNG）并按 SHA-256 去重留存于 `<data_dir>/originals/`，在本地 `ai_quote_pdf_archives` 记录追溯元数据（`source = "internal_bom"`、`ref_code = externalProjectNo`、`uploader_role = "internal:<caller_id>"`）。
  - 若服务端启用了远端归档桥接（配置 `PDF_ARCHIVE_SECRET`），原件会异步同步至远端原件归档存储。
  - **调用 `delete-job` / `delete-project` 不会删除 `originals/` 原件留存与归档追溯记录**；且 `/api/internal/bom` 当前不开放原件下载/归档管理接口（仅线束设计器管理员通过登录态管理台追溯）。

---

## 2. 服务端环境变量与生产部署约定

### 2.1 线束设计器服务端环境变量
```dotenv
# 必填：至少 16 个可见非空白 ASCII 字符的随机令牌
AI_QUOTE_INTERNAL_TOKEN=<random-ascii-token-min-16-chars>
# 可选：内部通道最大并发活动任务/项目数（默认 4）
AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS=4
# 可选：启用私有 BOM 结果缓存的内部调用方白名单（逗号分隔，默认不开启）
AI_QUOTE_BOM_CACHE_CALLERS=crm-ai
```

> **生产宿主机运维红线（务必核对）**：
> 1. **环境文件属主与权限**：若由 systemd 直接 `EnvironmentFile=` 加载，可用 `root:root 0600`；但当前生产宿主机（`/etc/ai-drawing-quote/env`）由非 root 运行用户（`aiq-runtime`）经独立启动器读取，**必须保持 `root:aiq-runtime`、`0640`**。严禁对该文件执行 `chmod 600` 或直接 `sed -i`（会导致属主/权限变化并在重启时直接报 `PermissionError`）。
> 2. **启动器白名单同步**：生产环境通过独立启动器（如 `/opt/ai-drawing-quote/launch.py`）的 `ALLOWED_ENV` 白名单加载变量；新增上述三个变量时必须同步加入启动器白名单并重启服务，否则会被静默过滤导致 `/api/internal/bom` 返回 `503` 或缓存不生效。
> 3. **严禁新增 systemd drop-in**：若部署门禁校验主 unit 哈希并要求 `DropInPaths` 为空，切勿新增 `*.service.d/`。

### 2.2 `crm-ai` 后端环境变量
```dotenv
HARNESS_BOM_BASE_URL=https://<designer-domain>
HARNESS_BOM_INTERNAL_TOKEN=<与线束设计器 AI_QUOTE_INTERNAL_TOKEN 一致>
HARNESS_BOM_CALLER_ID=crm-ai
```

### 2.3 生产 Nginx 精确路由建议（仅放行无参 POST + 建议 IP 白名单）
```nginx
location = /api/internal/bom {
    # 生产环境按 crm-ai 服务器实际出口 IP 收窄白名单
    # allow <crm-ai-server-egress-ip>;
    # deny all;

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

> **响应头说明**：服务端所有响应均强制返回 `Cache-Control: private, no-store` 与 16 位十六进制 `X-Request-Id`。`crm-ai` 后端应在错误日志中记录 `X-Request-Id`，以便双方跨系统按请求号快速检索诊断日志（`python -B -m server.ai_quote.diag trace --request <id>`）。

---

## 3. `externalProjectNo` 关联约定（1 对多）

- 字段名：`externalProjectNo`（如 `XM261222A3F2`，对应 `crm-ai` 的 `Project.projectNo` / `crm_project.project_no`）。
- 校验规则：
  - 创建/上传场景（`create-project`、单图 multipart 上传）：可选、可空；若传入空白字符串视为 `null`；若传入非空字符串，去首尾空白后长度须在 `1..100` 之间且不含控制字符（`\x00-\x1f` / `\x7f`），否则返回 `400`。
  - 筛选场景（`list-projects`、`list-jobs`）：支持传入 `"externalProjectNo": "XM261222A3F2"` 精确筛选；**若显式传入空字符串 `""` 或纯空白字符串（如 `"   "`），服务端返回 `400`**（不筛选时请省略该字段或传 `null`）。
- 继承与隔离：
  - 允许同一 `externalProjectNo` 对应多个 BOM 整套项目或单图任务（**1 对多**）。
  - 整套项目创建时保存 `externalProjectNo`，后续上传到该项目的子图自动继承父项目的 `external_project_no`；**子图上传表单禁止传递 `externalProjectNo`**（服务端会按未知字段返回 `400`）。
  - `externalProjectNo` 仅保存在任务/项目外层信封字段中，不写入 `result`，不影响纯 BOM 结构与缓存键。
- **`crm-ai` 侧空编号兜底**：`crm-ai` 前端类型中 `Project.projectNo` 为可选字段（历史项目可能为空）。发起拆解或按项目号筛选前，请先确认当前项目已有非空 `projectNo`（若为空应先补齐编号或禁止关联查询，切勿将 `""` 直接传给列表接口）。

---

## 4. 通用请求规则与模型选项

### 4.1 严格参数校验规则（联调防踩坑）
- **仅支持无查询参数的 `POST /api/internal/bom`**（非 `POST` 返回 `405`，带 `?a=1` 返回 `400`）。
- **严禁未知字段与重复字段**：无论 multipart 表单还是 JSON Body，传入任何白名单之外的字段或重复表单键均直接返回 `400`（例如单图上传不能传 `quantity`，子图上传不能传 `externalProjectNo`，`revise-job` 单图修订不能显式传 `"projectId": null`）。
- **严格类型校验**：`limit`、`pageIndex`、`setQuantity`、`expectedRevision` 等整数字段拒绝布尔值（`true`/`false` 会返回 `400`）；JSON 中的 `bypassCache` 必须为严格布尔值（`0`/`1` 返回 `400`）；单图 multipart 中的 `bypassCache` 仅接受小写字符串 `"true"` 或 `"false"`（`"True"`/`"1"`/`""` 返回 `400`）。

### 4.2 公共模型与分析深度选项（单图上传与 `create-project` 共用）

| 字段 | 允许值 | 默认值 | 说明 |
| --- | --- | --- | --- |
| `modelKey` | `auto` / `gemini` / `gpt` | `auto` | `auto` 优先使用 GPT，未配置时回退 Gemini。 |
| `analysisDepth` | `smart` / `deep` / `fast` | `smart` | `smart`（推荐）：初版拆图 + 本地规则核验，无风险时自动跳过反方复核（`audit.status="auto_passed"`），命中图形风险/缺矢量表/复杂要求/有补充说明或规则异常时自动升级视觉复核；`deep`：始终执行反方视觉复核；`fast`：仅初版拆图，跳过复核（`audit.status="skipped"`）。 |
| `criticModelKey` | `auto` / `same` / `gemini` / `gpt` | `auto` | `auto` 与 `same` 均使用与主渠道相同的模型做独立反方复核；若指定 `gemini` 复核，其推理强度上限自动封顶为 `medium`；`fast` 模式下忽略复核渠道。 |
| `reasoningEffort` | `none` / `minimal` / `low` / `medium` / `high` / `xhigh` / `max` | `high` | 控制模型推理强度；建议常规业务保持默认 `high`。 |

---

## 5. 全量接口契约（2 类上传 + 16 个 JSON Action）

### 5.1 单图纯 BOM（1 类上传 + 7 个 JSON Action）

#### A. 单图上传提交（`multipart/form-data`）
- **文件字段**：`drawings`（可重复，1～5 份 PDF / JPG / PNG，单文件非空，合计 ≤20 MiB 且渲染总页数 ≤6 页）。
- **允许表单字段**：`notes`（≤2000 字）、`modelKey`、`analysisDepth`、`criticModelKey`、`reasoningEffort`、`bypassCache`（`"true"` / `"false"`，默认 `"false"`）、`externalProjectNo`。
- **成功响应**：`202 Accepted`，返回单图任务详情对象（含 `id`，即后续使用的 `jobId`）。

#### B. 单图与通用任务 JSON Action（`Content-Type: application/json`）

| `action` | 请求体允许字段（除 `action` 外） | 成功状态码与响应 | 关键约束与注意事项 |
| --- | --- | --- | --- |
| `list-jobs` | `limit?`（整数 `1..50`，默认 `20`）、`externalProjectNo?`（非空字符串或 `null`） | `200`：`{"jobs": [JobSummary, ...]}` | 仅返回独立单图任务（不含项目子图），按创建时间倒序；**列表项不含 `notes`/`error`/`result`**；不支持分页游标。 |
| `get-job` | `jobId`（必填） | `200`：`JobDetail` | **仅用于独立单图任务**；若传入项目子图 `jobId` 会返回 `404`（项目子图须通过 `get-project` 的 `items` 读取）。 |
| `get-page` | `jobId`（必填，32 位小写十六进制）、`pageIndex`（必填，严格整数 `0 <= pageIndex < pageCount`） | `200`：`image/png` 二进制流 | **同时支持单图任务与项目子图**。跨调用方/不存在/越界/旧任务无图页返回 `404`；单图任务解析中（`queued`/`running`）尚无落盘图页返回 `409`。 |
| `list-revisions` | `jobId`（必填，32 位小写十六进制） | `200`：`{"jobId", "currentRevision", "revisions": [...]}` | **同时支持单图任务与项目子图**。按 `revision ASC` 返回修订前快照（`v0..vN-1`），合并当前 `result`（`vN`）即可展示任意两版 Diff。 |
| `revise-job` | 见 5.3 节详细 Schema | `200`：单图返回更新后的 `JobDetail`；项目子图返回更新后的 `ProjectDetail` | 仅 `completed` 状态可修订，采用乐观锁 `expectedRevision`（版本冲突返回 `409`）；修订后自动重跑本地规则并失效对应缓存。 |
| `cancel-job` | `jobId`（必填） | `200`：`JobDetail` | 仅支持独立单图任务（项目子图返回 `404`）；已终态任务幂等返回当前详情。 |
| `delete-job` | `jobId`（必填） | `200`：`{"deleted": true}` | 仅支持已终态（非 `queued`/`running`）独立单图任务，活动态返回 `409`；同步清理修订快照、缓存与 `pages/<job_id>/`（**保留 `originals/` 原件**）。 |

---

### 5.2 整套项目纯 BOM（1 类上传 + 9 个 JSON Action）

#### A. 推荐全生命周期流程
1. `create-project`（JSON）创建草稿项目，获取 `id`（作为 `projectId`）。
2. 逐张调用子图上传（`multipart/form-data`，带 `projectId`），上传 1～30 张子图。
3. （可选）草稿阶段可通过 `remove-project-item` 移除误传子图。
4. `start-project`（JSON）启动整套项目异步并发拆解与汇总，返回 `202`。
5. 轮询 `get-project`（JSON）直至 `status` 进入 `completed` / `partial_failed` / `failed` / `cancelled`。
6. （可选）存在失败或已取消子图时，调用 `retry-project-item` 或 `retry-project-failed` 重跑。
7. （可选）拆解完成后，调用 `get-page` 查看原图、`revise-job`（带 `projectId`）人工修订子图并自动重算项目汇总、`list-revisions` 对比修订历史。
8. （按需）对非活动项目调用 `delete-project` 清理记录、修订快照与图页。

#### B. 上传项目子图（`multipart/form-data`）
- **触发条件**：表单包含 `projectId`。
- **文件字段**：`drawings`（可重复，1～5 份 PDF / JPG / PNG，合计 ≤20 MiB / ≤6 页）。
- **允许表单字段**：
  - `projectId`（必填）：草稿项目 ID（非 `draft` 状态返回 `409`，超过 30 张返回 `400`）。
  - `clientItemId`（可选，长度 `1..100`）：项目内幂等键，省略时由服务端生成；**首次上传返回 `201`，同一 `clientItemId` 重复上传返回 `200` 和已有子图对象**。
  - `itemOrder`（可选，整数字符串 `1..1000000`）：省略时按当前最大顺序 `+1` 自动递增；显式指定已占用顺序返回 `409`。
  - `partNo` / `title`（可选，长度 `1..512`）：省略时按首份文件名以 `+` 拆分推导（如 `X01+控制线束.pdf` → `partNo="X01"`, `title="控制线束"`；无 `+` 时两者均取文件主名）。
  - `qtyPerSet`（可选，整数字符串 `1..1000000`，默认 `"1"`）：`set` 模式下单套用量。
  - `quantity`（可选，整数字符串 `1..1000000`，默认 `"100"`）：`independent` 模式下订单量。
  - `included`（可选，`"true"`/`"false"`/`"1"`/`"0"`，默认 `"true"`）：是否计入整套汇总（排除的子图仍保留在 `items` 中）。
  - `notes`（可选，≤2000 字）：单张子图补充说明（拆图时会与项目级 `notes` 合并）。
- **禁止字段**：不可传 `externalProjectNo`（自动继承父项目）及模型参数（自动继承父项目）。

#### C. 整套项目 JSON Action（`Content-Type: application/json`）

| `action` | 请求体允许字段（除 `action` 外） | 成功状态码与响应 | 关键约束与注意事项 |
| --- | --- | --- | --- |
| `create-project` | `name`（必填，`1..160` 字）、`quantityMode?`（`"set"`/`"independent"`，默认 `"set"`）、`setQuantity?`（严格整数 `1..1000000`，默认 `100`）、`notes?`（≤2000 字）、`modelKey?`、`analysisDepth?`、`criticModelKey?`、`reasoningEffort?`、`externalProjectNo?` | `201`：`ProjectDetail`（含空 `items: []`） | 创建后状态为 `draft`；不允许传 `mode`。 |
| `list-projects` | `limit?`（整数 `1..50`，默认 `20`）、`externalProjectNo?`（非空字符串或 `null`） | `200`：`{"projects": [ProjectSummary, ...]}` | 按创建时间倒序；**列表项不含 `items`/`notes`/`summary`/`aggregatedBom`**。 |
| `get-project` | `projectId`（必填） | `200`：`ProjectDetail` | 返回 `items[]`（含各子图 `result`）、`notes`、`summary`、`aggregatedBom`（运行中 `summary` 为 `null`、`aggregatedBom` 为 `[]`）。 |
| `remove-project-item` | `projectId`（必填）、`jobId`（必填） | `200`：`ProjectDetail` | 仅 `draft` 状态项目允许移除子图（非草稿返回 `409`）。 |
| `start-project` | `projectId`（必填）、`reasoningEffort?`、`bypassCache?`（严格布尔，默认 `false`） | `202`：`ProjectDetail` | 仅 `draft` 项目可启动（至少 1 张子图，否则 `400`）；若已在运行（`queued`/`running`）则幂等返回当前项目；其他非草稿状态返回 `409`。 |
| `retry-project-item` | `projectId`（必填）、`jobId`（必填）、`reasoningEffort?`、`bypassCache?`（可省略；若传入必须为 `true`，传 `false` 返回 `400`） | `202`：`ProjectDetail` | 仅当项目为 `failed` / `partial_failed` / `cancelled` 且目标子图为 `failed` / `cancelled` 时可重跑，自动强制跳过缓存。 |
| `retry-project-failed` | `projectId`（必填）、`reasoningEffort?`、`bypassCache?`（可省略；若传入必须为 `true`，传 `false` 返回 `400`） | `202`：`ProjectDetail` | 重跑项目内全部 `failed` / `cancelled` 子图，自动强制跳过缓存。 |
| `cancel-project` | `projectId`（必填） | `200`：`ProjectDetail` | 可取消 `draft`/`queued`/`running` 项目；运行中取消会为已完成子图补算汇总；已终态项目幂等返回当前详情。 |
| `delete-project` | `projectId`（必填） | `200`：`{"deleted": true}` | 仅非活动状态（且后台 worker 已退出）可删，否则 `409`；同步清理全部子图记录、修订快照、缓存与 `pages/`（**保留 `originals/` 原件**）。 |

---

### 5.3 重点接口契约详情

#### 5.3.1 人工修订 `revise-job`
- **请求体**（`Content-Type: application/json`）：
  ```json
  {
    "action": "revise-job",
    "jobId": "<32位任务或子图ID>",
    "projectId": "<仅项目子图修订时填写；单图修订必须省略本字段，严禁传 null>",
    "expectedRevision": 0,
    "title": "控制柜主线束",
    "lengthMm": 1200,
    "bomItems": [
      {
        "previousIndex": 0,
        "category": "线材",
        "spec": "UL1007 18AWG",
        "brand": "图纸未标注",
        "colorOrCode": "红色",
        "unit": "M",
        "netQty": 1.2,
        "cutQty": 1.3,
        "customerSupplied": false,
        "note": "人工复核确认",
        "drawingQty": "1200mm",
        "sourceTag": "图纸BOM"
      }
    ],
    "questions": [],
    "techRequirements": ["导通测试 100%"]
  }
  ```
- **严格校验约束（违背任一条返回 `400`）**：
  1. `bomItems` 须为 `1..100` 行，且**至少有一行 `cutQty > 0`**；`questions` 与 `techRequirements` 各最多 50 条；`lengthMm` 为正整数 `1..1000000` 或 `null`。
  2. 每行 `previousIndex` 为原 BOM 行索引（`0..99`）或 `null`（新增行），**同一次提交中非空 `previousIndex` 不得重复**。
  3. 数量与单位约束：`0 <= netQty <= cutQty <= 100000`；`unit` 仅限 `"M"` / `"PCS"` / `"SET"` / `"G"` / `"ML"`；`unit` 为 `"PCS"` 或 `"SET"` 时 `netQty` 与 `cutQty` 必须为整数。
  4. 来源标记一致性：
     - `sourceTag == "客供"` 当且仅当 `customerSupplied == true`，且客供件要求 `netQty > 0`；
     - `sourceTag == "备选"` 当且仅当 `cutQty == 0`；
     - 其余允许 `"图纸BOM"` / `"隐含辅料"`。
  5. 状态与版本锁：仅 `status == "completed"` 可修订（项目子图还要求父项目处于 `completed` 或 `partial_failed` 且无活动 worker），且 `expectedRevision` 必须等于当前 `revisionCount`，否则返回 `409`。
- **响应行为**：修订不重新调用反方模型，但会基于本地保存的图页证据重跑规则引擎、写入修订前快照至 `ai_bom_revisions`、`revisionCount + 1` 并失效缓存；项目子图修订还会原子重算项目汇总并将项目 `revisionCount + 1`，返回更新后的完整 `ProjectDetail`。

#### 5.3.2 读取渲染图页 `get-page`
- 请求：`{ "action": "get-page", "jobId": "<32位ID>", "pageIndex": 0 }`
- 成功：`200 OK`，`Content-Type: image/png`，`Cache-Control: private, no-store`，响应体为 PNG 二进制流。
- 失败：非整数 `pageIndex` 或超出全局上限返回 `400`；跨调用方/任务不存在/越界页码/旧历史记录无图页返回 `404`；单图任务解析中（`queued`/`running`）尚无落盘图页返回 `409`。

#### 5.3.3 读取修订历史 `list-revisions`
- 请求：`{ "action": "list-revisions", "jobId": "<32位ID>" }`
- 成功响应：`200 OK`，`Content-Type: application/json`
  ```json
  {
    "jobId": "<32位任务ID>",
    "currentRevision": 2,
    "revisions": [
      {
        "revision": 0,
        "revisedAt": "2026-12-22T08:00:00.000+00:00",
        "result": { "title": "...", "lengthMm": 1200, "bomItems": [], "questions": [], "techRequirements": [] }
      },
      {
        "revision": 1,
        "revisedAt": "2026-12-22T08:15:00.000+00:00",
        "result": { "title": "...", "lengthMm": 1200, "bomItems": [], "questions": [], "techRequirements": [] }
      }
    ]
  }
  ```

---

## 6. 核心响应结构与状态机参考

### 6.1 任务与项目状态/阶段枚举
- **单图任务 `status`**：`queued` → `running` → `completed` / `failed` / `cancelled`
- **单图任务 `stage`**：`queued` → `analyzing` →（可选 `auditing`）→ `building` → `completed` / `failed` / `cancelled`
- **整套项目 `status`**：`draft` → `queued` → `running` → `completed` / `partial_failed` / `failed` / `cancelled`
- **时间格式**：所有时间字段（`createdAt` / `startedAt` / `finishedAt` / `updatedAt` / `revisedAt`）均为 UTC ISO 8601。
- **服务重启恢复语义**：服务进程重启时，遗留的 `queued`/`running` 任务会被自动标为 `failed`，已完成子图结果保留；项目按已完成子图比例转为 `partial_failed`、`failed` 或 `completed`（全完成时自动补齐汇总），失败子图可直接重试。

### 6.2 关键数据结构字段速查
- **`JobDetail`（单图 `get-job` / 提交 / 修订返回）**：
  - 信封：`id`、`title`、`pageCount`、`fileNames`、`modelKey`、`modelLabel`、`analysisDepth`、`criticModelKey`、`criticModelLabel`、`reasoningEffort`、`status`、`stage`、`failedStage`、`revisionCount`、`externalProjectNo`、`notes`、`error`、`createdAt`、`startedAt`、`finishedAt`、`updatedAt`。
  - `result`（完成后非空）：
    - `title`、`lengthMm`、`notes`、`manualReview`、`questions[]`、`techRequirements[]`
    - `bomItems[]`：每行含 `category`、`spec`、`brand`、`colorOrCode`、`unit`、`netQty`、`cutQty`、`customerSupplied`、`note`、`drawingQty`、`sourceTag`、`style`、`sourceIndex`、`originalSpec`、`isMainMaterial`、`auditStatus`（`not_reviewed`/`pass`/`needs_review`）、`auditSeverity`（`null`/`warning`/`blocker`）
    - `auditFindings[]`：每条含 `origin`、`ruleId`、`severity`（`blocker`/`warning`/`info`）、`targetType`（`drawing`/`material`）、`targetIndex`、`category`、`issue`、`evidence`、`suggestion`、`suggestedQty`
    - `audit`：`{ "status": "completed" | "auto_passed" | "skipped" | "failed", "overallVerdict": "pass" | "needs_review" | "high_risk", "summary": string | null }`（反方复核出现可降级错误时 `audit.status="failed"`，仍返回初版 BOM）
    - `routing`：`{ "requestedDepth", "requestedEffort", "extractionEffort", "criticEffort", "criticExecuted", "escalationReasons", "pageQuality", "fastPath", "cacheHit" }`
- **`ProjectDetail`（`get-project` 返回）**：
  - 信封：`id`、`name`、`status`、`stage`、`error`、`quantityMode`、`setQuantity`、`modelKey`、`modelLabel`、`analysisDepth`、`criticModelKey`、`criticModelLabel`、`reasoningEffort`、`itemCount`、`completedCount`、`failedCount`、`revisionCount`、`externalProjectNo`、`notes`、时间戳。
  - `items[]`：子图列表，每项在 `JobDetail` 基础上附加 `projectId`、`partNo`、`itemKey`（如 `P01`）、`itemOrder`、`qtyPerSet`、`quantity`、`included`、`clientItemId`。
  - `aggregatedBom[]`（及 `summary.aggregatedBom`）：按规范化规格、单位与客供标记归并，仅统计 `included=true` 且 `status="completed"` 的子图。每行含 `materialCode`（如 `M01`）、`materialKey`、`category`、`spec`、`brand`、`colorOrCode`、`unit`、`customerSupplied`、`sourceTag`、`style`、`setNetQty`、`setCutQty`（`independent` 模式下两者为 `null`）、`orderNetQty`、`orderCutQty`、`auditStatus`、`auditSeverity`、`riskNotes[]`、`itemCount`、`jobIds[]`、`partNos[]`、`breakdown[]`。
  - `summary`：汇总 `aggregatedBom`、`questions[]`、`auditFindings[]`、`manualReview`、`overallVerdict`、`itemCount`、`completedCount`、`failedCount`、`includedCount`、`materialCount`、`criticCount`、`criticFailureCount`。

---

## 7. 面向 `crm-ai` 现有架构的落地清单

1. **Flask 后端代理层（贴合 `crm-ai` 当前结构）**：
   - 在 `crm-ai` 的 `flask/` 下新增独立蓝图或服务模块（例如 `flask/services/bom_proxy_service.py` 并在 `flask/app.py` 注册 `/api/bom/*` 路由），复用现有 `services/file_auth_service.py`（`FileAuthService`）校验登录态与当前用户对目标 `crm_project` 的访问权限。
   - 转发请求时由后端统一注入 `X-Internal-Token`、`X-Caller-Id=crm-ai`，并将当前项目经校验的非空 `crm_project.project_no` 作为 `externalProjectNo` 透传到 `create-project` / 单图上传 / `list-projects` / `list-jobs`。
   - **强制归属权校验（防 IDOR）**：对所有携带 `projectId` 或 `jobId` 的操作（`get-project`、`get-job`、`get-page`、`list-revisions`、`revise-job`、`start-project`、`retry-*`、`cancel-*`、`delete-*`、`remove-project-item`、子图上传），必须先校验该 ID 绑定在当前用户有权访问的 `project_no` 下，拒绝未归属或跨项目访问。
   - **超时与流式转发**：普通 JSON 控制接口读取超时建议 `60s`；multipart 上传接口因服务端需同步渲染最多 6 页 PDF 并经过进程渲染锁，建议上传/读取超时设为 `120s`；`get-page` 响应为 `image/png` 二进制流，须透传字节流与 `Content-Type: image/png`、`Cache-Control: private, no-store`，避免按 JSON 解析。
   - **日志脱敏与排障**：严禁在日志中打印 `X-Internal-Token` 或图纸内容，但建议记录上游响应状态码与 `X-Request-Id`。

2. **数据关联（强烈建议在 `crm-ai` Supabase 建轻量关联表）**：
   - 建议新增 `project_bom_batches` 表，保存 `id`、`project_no`、`external_kind`（`project` / `job`）、`remote_id`（`projectId` / `jobId`）、`label`、`created_by`、`created_at`（并对 `project_no` 建索引），用于：
     - O(1) 校验 `remote_id` 归属权，彻底封堵跨项目 IDOR；
     - 解决上游 `list-projects` / `list-jobs` 单次最多返回 50 条且无分页游标的限制；
     - 记录发起人、批次备注与自定义排序。
   - 若联调初期暂未建表，每次透传 `get-project`/`get-job` 前仍必须先校验响应中的 `externalProjectNo` 与当前用户有权限的 `project_no` 匹配（`get-page`/`list-revisions`/`revise-job` 在无映射表时须先查父任务/项目确认 `externalProjectNo` 后再放行，否则存在越权风险）。

3. **前端接入要点**：
   - 项目详情页新增「BOM 拆解」标签页：进入前校验 `project.projectNo` 非空；支持整套项目（多子图批次）与单图拆解。
   - 轮询策略：任务/项目活动期间建议每 `2~3s` 轮询一次 `get-project` / `get-job`，进入终态后停止轮询；项目内单张子图详情直接读取 `get-project` 返回的 `items[]`，不要再对子图调 `get-job`。
   - 原图预览与修订对比：通过 `crm-ai` 后端代理的 `get-page` 展示图页（带登录态请求转 Blob URL，并在卸载时 `URL.revokeObjectURL` 释放），通过 `list-revisions` + 当前 `result` 渲染版本对比。

---

## 8. 联调示例（无真实密钥）

### 8.1 `curl` 示例
```bash
# 1) 创建关联 crm-ai 项目号的整套 BOM 项目
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{
    "action": "create-project",
    "name": "控制柜线束批次1",
    "quantityMode": "set",
    "setQuantity": 10,
    "externalProjectNo": "XM261222A3F2",
    "analysisDepth": "smart"
  }'

# 2) 上传项目子图（不要传 externalProjectNo，自动继承父项目）
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -F "projectId=<PROJECT_ID>" \
  -F "clientItemId=item-001" \
  -F "partNo=W01" \
  -F "title=主控线束" \
  -F "qtyPerSet=2" \
  -F "drawings=@W01.pdf;type=application/pdf"

# 3) 启动项目拆解
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{ "action": "start-project", "projectId": "<PROJECT_ID>" }'

# 4) 按项目号查询项目列表
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{
    "action": "list-projects",
    "externalProjectNo": "XM261222A3F2",
    "limit": 20
  }'

# 5) 获取第 1 页渲染图页（pageIndex 从 0 开始，支持单图和子图）
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{ "action": "get-page", "jobId": "<32位ID>", "pageIndex": 0 }' \
  --output page-1.png

# 6) 获取修订历史
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{ "action": "list-revisions", "jobId": "<32位ID>" }'
```

### 8.2 Python `httpx` 示例
```python
import httpx

BASE_URL = "https://<designer-domain>/api/internal/bom"
HEADERS = {
    "X-Internal-Token": "<YOUR_INTERNAL_TOKEN>",
    "X-Caller-Id": "crm-ai",
}

with httpx.Client(timeout=httpx.Timeout(60.0, write=120.0, read=120.0)) as client:
    # 单图上传并关联外部项目号
    with open("drawing.pdf", "rb") as fh:
        resp = client.post(
            BASE_URL,
            headers=HEADERS,
            files={"drawings": ("drawing.pdf", fh, "application/pdf")},
            data={"externalProjectNo": "XM261222A3F2", "analysisDepth": "smart"},
        )
    resp.raise_for_status()
    job_id = resp.json()["id"]

    # 按外部项目号查询单图列表
    jobs_resp = client.post(
        BASE_URL,
        headers=HEADERS,
        json={"action": "list-jobs", "externalProjectNo": "XM261222A3F2", "limit": 20},
    )
    jobs_resp.raise_for_status()

    # 拉取渲染图页 PNG（单图解析完成后可用；解析中会返回 409）
    page_resp = client.post(
        BASE_URL,
        headers=HEADERS,
        json={"action": "get-page", "jobId": job_id, "pageIndex": 0},
    )
    page_resp.raise_for_status()
    with open("page-1.png", "wb") as out:
        out.write(page_resp.content)

    # 拉取修订历史快照
    rev_resp = client.post(
        BASE_URL,
        headers=HEADERS,
        json={"action": "list-revisions", "jobId": job_id},
    )
    rev_resp.raise_for_status()
    revisions = rev_resp.json()
```

---

## 9. 常见错误码

| HTTP | 含义 | 处理建议 |
| --- | --- | --- |
| `400` | 未知或重复字段、`externalProjectNo` 超长/含控制字符/筛选为空串、非整数 `pageIndex`/`limit`、非布尔 `bypassCache`、含查询参数、修订行违反规则、项目超 30 张或无子图启动 | 对照第 4～5 节核对字段白名单与类型 |
| `401` | `X-Internal-Token` 缺失或不匹配 | 核对双方令牌配置与白名单加载是否生效 |
| `404` | 任务/项目不存在、跨调用方访问、用 `get-job` 查项目子图、页码越界或旧任务无磁盘图页 | 核对 ID、调用方、`pageCount`，子图改走 `get-project` |
| `405` | 使用了非 `POST` 方法 | 统一使用无查询参数 `POST` |
| `409` | 状态冲突（活动任务/项目不可删、非草稿不可传/删子图、`itemOrder` 冲突、`expectedRevision` 版本冲突、单图解析中调用 `get-page`、项目无失败子图可重试） | 刷新最新状态或先取消任务后再操作 |
| `413` | 上传总大小超过 20 MiB（Nginx 侧上限 21m） | 压缩图纸或拆分为多张子图 |
| `422` | 图纸损坏、加密 PDF 或总页数超过 6 页 | 提醒用户转换/拆分图纸 |
| `429` | 达到 `AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS` 配额 | 退避重试或排队等待 |
| `502` | 上游模型返回无效结构或瞬态异常 | 稍后重试或切换模型/分析深度 |
| `503` | `AI_QUOTE_INTERNAL_TOKEN` 未生效或上游模型渠道未配置 | 检查服务端私有环境文件与启动器白名单 |

---

## 10. 上线前联调验收检查表（Preflight Checklist）

- [ ] **设计器侧环境与白名单**：确认生产 `/etc/ai-drawing-quote/env` 已配置 `AI_QUOTE_INTERNAL_TOKEN`（及可选 `AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS`、`AI_QUOTE_BOM_CACHE_CALLERS`），文件属主/权限仍为 `root:aiq-runtime 0640`，且启动器白名单已放行上述变量并已重启生效。
- [ ] **设计器侧 Nginx 路由**：确认站点 Nginx 已配置 `location = /api/internal/bom`（仅放行无参 `POST`、`client_max_body_size 21m`、建议限制 `crm-ai` 出口 IP），无令牌探活 `POST /api/internal/bom` 返回 `401`（而非 `404` 或 `503`）。
- [ ] **`crm-ai` 侧防越权校验**：确认已对所有带 `projectId`/`jobId` 的代理接口实施项目归属权校验，使用账号 B 尝试访问账号 A 项目的 `jobId`/`get-page` 返回 `403`/`404`。
- [ ] **全链路回归验证**：使用测试项目编号跑通 `create-project` → 上传子图（含 `clientItemId` 幂等重传返回 `200`）→ `start-project` → 轮询 `get-project` → `get-page`（PNG 二进制）→ `revise-job` → `list-revisions` → `delete-project`，并核实响应头均含 `X-Request-Id` 与 `Cache-Control: private, no-store`。
