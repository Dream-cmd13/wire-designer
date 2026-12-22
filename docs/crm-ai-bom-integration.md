# `crm-ai` 项目模块对接纯 BOM 拆解服务指南

本文档面向 `crm-ai` 后端与前端负责人，说明如何将 `crm-ai` 项目流程接入线束设计器提供的内部纯 BOM 拆解接口 `POST /api/internal/bom`，包括图页回看、修订对比、按外部项目编号关联及安全部署边界。

> 重要约束：本文档不包含任何真实密钥、令牌、内网 IP 或生产主机信息；所有示例均使用占位符。

---

## 1. 接入架构与安全边界

```text
浏览器（crm-ai 前端）
  └─▶ crm-ai Flask 后端（校验登录态 + 项目权限 + 转发请求）
        └─▶ HTTPS POST https://<designer-domain>/api/internal/bom
              ├─ Header: X-Internal-Token: <AI_QUOTE_INTERNAL_TOKEN>
              ├─ Header: X-Caller-Id: crm-ai
              └─ 仅放行无查询参数的 POST 请求
```

- **严禁将 `X-Internal-Token` 下发给浏览器或写入任何前端环境变量**；所有调用必须经 `crm-ai` Flask 后端中转。
- 服务端按 `X-Caller-Id` 严格隔离任务与项目数据（`internal:<caller_id>`），**内部调用方的单图与整套项目均永久不自动裁剪**，仅在主动调用 `delete-job` / `delete-project` 时物理清理记录、修订快照与图页。
- 内部接口只保留渲染后的图页 `pages/<job_id>/page-*.png`（用于在线回看、失败重试和复核），**不保留原始上传 PDF/原图二进制**，且**不生成/不存储静态 `.xlsx` 或 `.json` 文件**，不读取 Supabase、采购价格、行情或工价。

---

## 2. 服务端环境变量与生产 Nginx 建议

### 线束设计器服务端环境变量（私有环境文件，权限 `0600`）
```dotenv
AI_QUOTE_INTERNAL_TOKEN=<至少16个可见非空白ASCII字符的随机令牌>
AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS=4
# 可选：为指定内部调用方启用 BOM 解析结果缓存（多个调用方用逗号分隔）
AI_QUOTE_BOM_CACHE_CALLERS=crm-ai
```

### `crm-ai` 后端环境变量
```dotenv
HARNESS_BOM_BASE_URL=https://<designer-domain>
HARNESS_BOM_INTERNAL_TOKEN=<与线束设计器 AI_QUOTE_INTERNAL_TOKEN 一致>
HARNESS_BOM_CALLER_ID=crm-ai
```

### 生产 Nginx 精确路由建议（仅放行 POST + 无查询参数 + IP 白名单）
```nginx
location = /api/internal/bom {
    # 按实际出口 IP 收窄白名单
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

---

## 3. `externalProjectNo` 关联约定（1 对多）

- 字段名：`externalProjectNo`（例如 `XM261222A3F2`，直接对应 `crm-ai` 的 `Project.projectNo`）。
- 规则：
  - 可选、可空；若传入非空字符串，去除首尾空白后长度须在 `1..100` 之间，且不能包含控制字符（`\x00-\x1f` / `\x7f`），否则返回 `400`。
  - 允许同一 `externalProjectNo` 对应多个 BOM 整套项目或单图任务（**1 对多**）。
  - 整套项目创建（`create-project`）时保存 `externalProjectNo`，后续上传到该项目的子图自动继承父项目的 `external_project_no`（子图上传表单**不要**重复传递 `externalProjectNo`）。
  - 单图上传（multipart 表单，无 `projectId`）支持直接附带表单字段 `externalProjectNo`。
  - `list-projects` 与 `list-jobs` 支持传入 `"externalProjectNo": "XM261222A3F2"` 精确筛选；若显式传入空字符串 `""` 或纯空白字符串（如 `"   "`），服务端返回 `400`（不筛选时请省略该字段或传 `null`）。
  - `externalProjectNo` 仅保存在外层任务/项目信封字段中，不写入 `result_json`，不影响纯 BOM 结构与缓存键。

---

## 4. 推荐整套项目全生命周期流程

1. **创建项目**：`POST /api/internal/bom`（JSON）`action="create-project"`，传入 `name`、`quantityMode`（`set` / `independent`）、`setQuantity`、`externalProjectNo` 等；获得 `projectId`。
2. **逐张上传子图**（1～30 张）：`POST /api/internal/bom`（`multipart/form-data`），携带 `projectId`、`drawings`（每张子图 1～5 份 PDF/JPG/PNG，合计 ≤20 MiB / ≤6 页）、可选 `clientItemId`（幂等）、`partNo`、`title`、`qtyPerSet`、`quantity`、`included`、`notes`。
3. **启动拆解**：JSON `action="start-project"`，`projectId`；返回 `202`。
4. **轮询状态**：JSON `action="get-project"`，`projectId`；直到 `status` 进入 `completed` / `partial_failed` / `failed` / `cancelled`。
5. **失败重试（可选）**：`retry-project-item` 或 `retry-project-failed`（重试必须传 `bypassCache: true`）。
6. **人工修订（可选）**：`revise-job`（传入 `jobId`、`projectId`、`expectedRevision`、`title`、`lengthMm`、`bomItems`、`questions`、`techRequirements`）。
7. **图页回看与版本对比（新增）**：
   - `get-page`：按 `jobId` 与 0 基 `pageIndex` 读取渲染图页 PNG（同时支持单图任务与项目子图）。
   - `list-revisions`：按 `jobId` 读取修订前快照历史（`v0..vN-1`）与当前版本号 `currentRevision`，结合当前 `result` 即可在前端展示 `v0 vs vN` 或任意两版 Diff。
8. **主动删除（按需）**：`delete-project` 或 `delete-job`（仅终态可删，活动态返回 `409`）。

---

## 5. 新增只读接口契约

### 5.1 读取渲染图页 `get-page`
- 请求：`POST /api/internal/bom`（`Content-Type: application/json`）
  ```json
  { "action": "get-page", "jobId": "<32位十六进制任务或子图ID>", "pageIndex": 0 }
  ```
- 约束：
  - `pageIndex` 必须为严格整数（布尔值返回 `400`），范围 `0 <= pageIndex < pageCount`。
  - 同时支持单图 BOM 任务与项目子图。
  - 跨调用方访问或任务不存在返回 `404`；单图任务解析中（`queued`/`running`）尚无落盘图页时返回 `409`；旧版历史单图无磁盘图页返回 `404`；越界页码返回 `404`。
- 成功响应：`200 OK`，`Content-Type: image/png`，`Cache-Control: private, no-store`，响应体为 PNG 二进制流。

### 5.2 读取修订历史 `list-revisions`
- 请求：`POST /api/internal/bom`（`Content-Type: application/json`）
  ```json
  { "action": "list-revisions", "jobId": "<32位十六进制任务或子图ID>" }
  ```
- 成功响应：`200 OK`，`Content-Type: application/json`
  ```json
  {
    "jobId": "<32位任务ID>",
    "currentRevision": 2,
    "revisions": [
      {
        "revision": 0,
        "revisedAt": "2026-12-22T08:00:00.000+00:00",
        "result": { "title": "...", "bomItems": [...], "questions": [...], "techRequirements": [...] }
      },
      {
        "revision": 1,
        "revisedAt": "2026-12-22T08:15:00.000+00:00",
        "result": { "title": "...", "bomItems": [...], "questions": [...], "techRequirements": [...] }
      }
    ]
  }
  ```
- 说明：`revisions` 按 `revision ASC` 返回修订前快照（`v0..vN-1`），全部通过纯 BOM 白名单校验；与当前任务详情的 `result`（`vN`）合并即可得到完整版本序列。

---

## 6. 面向 `crm-ai` 现有架构的落地清单

1. **后端代理蓝图**（如在 `flask_bom` 或 `flask_file` 中新增受鉴权保护的转发路由）：
   - 复用 `file_auth_service` 或现有项目成员/角色鉴权，校验当前登录用户有权访问目标 `Project.projectNo`。
   - 转发请求时自动注入 `X-Internal-Token`、`X-Caller-Id=crm-ai`，并将 `Project.projectNo` 作为 `externalProjectNo` 透传到 `create-project` / 单图上传 / `list-projects` / `list-jobs`。
   - 图页代理路由透传 PNG 字节流并保持 `Cache-Control: private, no-store`。
2. **数据关联（Supabase 建议）**：
   - 建议新增轻量关联表（例如 `project_bom_batches`），保存 `id`、`project_no`、`external_kind`（`project` / `job`）、`remote_id`（`projectId` / `jobId`）、`label`、`created_by`、`created_at`，用于记录权限校验、排序与备注，避免前端每次全量拉取。
   - 若暂不建表，也可直接用 `list-projects` / `list-jobs` 传入 `externalProjectNo: project.projectNo` 实时查询，但仍必须在 `crm-ai` Flask 侧先校验项目归属权。
3. **前端接入要点**：
   - 项目详情页增加「BOM 拆解」标签页，支持发起整套项目/单图拆解、展示批次列表（支持同项目多批次）。
   - 子图与单图详情页复用原图预览弹窗（调用后端代理的 `get-page`）和版本对比弹窗（调用后端代理的 `list-revisions`）。
   - 注意：`crm-ai` 后端转发时应设置与上游一致的超时（建议读取超时 60s，上传超时 120s），并对非 JSON 响应（`get-page` 的 PNG 二进制）单独流式转发。

---

## 7. 联调示例（无真实密钥）

### 7.1 `curl` 示例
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

# 2) 按项目号查询项目列表
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{
    "action": "list-projects",
    "externalProjectNo": "XM261222A3F2",
    "limit": 20
  }'

# 3) 获取第 1 页渲染图页（pageIndex 从 0 开始）
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{ "action": "get-page", "jobId": "<32位ID>", "pageIndex": 0 }' \
  --output page-1.png

# 4) 获取修订历史
curl -sS -X POST "https://<designer-domain>/api/internal/bom" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Token: <YOUR_INTERNAL_TOKEN>" \
  -H "X-Caller-Id: crm-ai" \
  -d '{ "action": "list-revisions", "jobId": "<32位ID>" }'
```

### 7.2 Python `httpx` 示例
```python
import httpx

BASE_URL = "https://<designer-domain>/api/internal/bom"
HEADERS = {
    "X-Internal-Token": "<YOUR_INTERNAL_TOKEN>",
    "X-Caller-Id": "crm-ai",
}

with httpx.Client(timeout=60.0) as client:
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

    # 拉取渲染图页 PNG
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

## 8. 常见错误码

| HTTP | 含义 | 处理建议 |
| --- | --- | --- |
| `400` | 非法参数、`externalProjectNo` 超长或含控制字符、非整数 `pageIndex`、含查询参数 | 检查请求字段类型与长度 |
| `401` | `X-Internal-Token` 缺失或不匹配 | 核对服务端与调用方令牌配置 |
| `404` | 任务/项目不存在、跨调用方访问、页码越界或旧任务无磁盘图页 | 核对 ID、调用方与 `pageCount` |
| `409` | 状态冲突（如活动任务不可删、草稿外不可传子图、修订版本冲突） | 刷新状态或先取消任务 |
| `413` | 上传总大小超过 20 MiB | 压缩或拆分子图 |
| `422` | 图纸损坏、加密 PDF 或超过 6 页 | 提醒用户转换/拆分图纸 |
| `429` | 达到 `AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS` 配额 | 退避重试或排队等待 |
| `503` | 内部令牌或上游模型渠道未配置 | 检查服务端私有环境文件 |
