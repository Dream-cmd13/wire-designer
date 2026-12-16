# AI 拆图报价 — 项目级批量拆图与统一 Excel 输出融合实施方案

> 文档状态：已确认融合版（合并 `plan.md` 工程架构与 `spec.md` 业务/Excel 精化设计）  
> 入口：`/ai-quote` · 验收参考样本：七轴臂线束项目（LRS-X，8 份单页 PDF）  
> 核心目标：一次项目上传最多 **30 张子图**，默认**整套模式为主**，默认推理强度 **`high`**，后端全自动两阶段流水线（逐图提取 → 按总需求统一查价 → 反方复核），交付**一份 7 页单价联动 Excel**，并支持**整套汇总 BOM 同料一键改价**、**子图「计入 / 仅参考」切换**、**逐图在线修订重算**与**单图失败重试**。

---

## 1. 业务目标与核心规则

1. **项目级批量输入（上限 30 张子图）**
   - 在 `/ai-quote` 增加「单品拆图 / 项目批量」模式切换，保留现有单品模式完全可用。
   - 支持多选文件、拖拽文件、以及选择整个文件夹导入；默认 1 份文件 = 1 个子产品，也支持将同一产品的图纸、实物照、询价截图合并至同一子图分组（单子图沿用 ≤5 份文件、≤6 页、≤20 MB 限制）。
   - 内部为每个子图分配稳定标识（`itemKey`，如 `P01`、`P02`...），**保留客户原始图号展示而不篡改**；上传时自动从文件名解析默认图号与品名（如 `6252141200449+Pitch到Roll电源&通讯线Ⅱ.pdf`）。
   - 上传带 `clientItemId` 幂等防重，避免网络抖动重传产生重复子图。

2. **默认整套模式为主 + 子图装机状态（计入 / 仅参考）**
   - **整套模式（`set`，默认）**：输入整套订单套数（如 `100` 套），每张子图默认 `每套根数 qtyPerSet = 1`（支持逐图调整，例如左右对称件填 `2`），订单根数 = `qtyPerSet × setQuantity`。
   - **各图独立数量模式（`independent`）**：逐图填写订单根数，汇总仅展示各款单价与整单总价，不展示整套单价。
   - **装机状态（`included: true | false`，即「计入 / 仅参考」）**：针对七轴臂 `0453` vs `0454` 这类同位置互替/备选图纸，允许在上传前及完成后一键切换任意子图为「仅参考」：
     - 「仅参考」子图保留原图和单图明细，不计入整套汇总 BOM 和整套报价，其缺价不阻断整套报价；切换状态后仅本地重算并重出 Excel，不重跑 AI。

3. **推理强度默认值统一升级为 `high`**
   - 单品拆图与项目批量前后端默认 `reasoningEffort` 均设为 `high`：
     - `src/lib/aiQuote.ts`: `DEFAULT_AI_QUOTE_REASONING_EFFORT = 'high'`，下拉标签更新为 `high: '高 (high · 默认)'`、`medium: '中 (medium)'`；
     - `server/ai_quote/pipeline.py`: `DEFAULT_REASONING_EFFORT = 'high'`。

4. **报价计算顺序与完整报价锁定（Gate）**
   - 沿用现有单品四舍五入与计价顺序（`Decimal` 精确核算）：
     - `单根成本 C = M × (1 + 材料损耗率) + P × (1 + 加工损耗率)`
     - `单根含税含运售价 U = ROUND(C ÷ (1 - 利润率) × (1 + 运费率), 2)`
     - 整套模式：`单套小计 = ROUND(U × 每套根数, 2)`，`整套含税单价 = Σ(计入产品的单套小计)`，`订单总价 = ROUND(整套含税单价 × 订单套数, 2) + 附加一次费用`
     - 独立模式：`订单总价 = Σ(ROUND(U × 订单根数, 2)) + 附加一次费用`
   - **完整报价锁定**：只有当所有「计入」子图均拆解成功、非客供物料价格与工序工价齐全、且无未消解阻断项时，才显示正式整套单价与订单总价；任一条件未满足（含留空采购价模式 `bom`）时，仍可下载带缺项标注的内部复核稿，完整套价与订单总价留空/标 `待核价`，仅展示已核价参考小计。

---

## 2. 系统架构与两阶段全自动流水线

### 2.1 分步提交协议（零运维修改，100% 兼容线上 Nginx 21 MB 限制）
线上 Nginx 仅放行无查询参数的 `POST /api/ai-quote` 且 `client_max_body_size 21m`。批量项目通过以下 3 步提交，每次上传仅 1 个子图（≤20 MB），无需修改 Nginx 与 Vite 代理守卫：
1. `POST /api/ai-quote`（JSON `action: "create-project"`）→ 创建 `draft` 项目壳，返回 `projectId`。
2. `POST /api/ai-quote`（`multipart/form-data`，附 `projectId`、`clientItemId`、`itemOrder`、`partNo`、`title`、`qtyPerSet`、`quantity`、`included`、`notes` + `drawings[]`）→ 逐子图上传并渲染图页（超过 30 张返回 `400`）。
3. `POST /api/ai-quote`（JSON `action: "start-project"`）→ 校验 `1 <= itemCount <= 30` 与用户并发配额后入队执行。

### 2.2 后台全自动两阶段流水线（无需人工中途暂停）
```mermaid
flowchart LR
    S0["创建项目并逐组上传\n(可预设每套根数与计入/参考)"]
    S1["阶段1：受控并发视觉提取\n(每项目最多2~3图并发)\n+ 共享内部库/历史库快照匹配"]
    S2["阶段2：汇总计入子图总需求\n按订单总采购量一次性去重联网查价\n+ 受控并发反方复核"]
    S3["阶段3：跨图同料置信度对齐\n+ build_batch_workbook\n生成7页单价联动Excel"]
    S0 --> S1 --> S2 --> S3
```

- **用户并发配额**：1 个活跃项目整体占 1 个用户活跃配额（不按子图数卡死 `AI_QUOTE_MAX_USER_ACTIVE_JOBS=2`）。
- **项目内并发控制**：新增环境变量 `AI_QUOTE_PROJECT_MAX_CONCURRENCY`（默认 `2`，上限 `3`），避免同时请求打爆上游模型 429 限流。
- **按总需求查价**：在 `deep` + `estimate` 模式下，阶段 1 完成后汇总所有「计入」且拆解成功子图的合并物料需求（如 8 图 × 2 × 100 套 = 1,600 个连接器），按归一化 `(category, spec, brand, unit)` 去重并传入**全项目合并订单采购量**执行联网查价，然后分发结果给各子图做反方复核。
- **失败隔离与可恢复**：
  - 子图渲染页持久保存在 `pages/{job_id}/page-*.png`（失败子图保留图页，仅在项目删除时清理），支持随时「重试此图」或「重试全部失败项」而无需重新上传文件；
  - 若所有子图均成功但仅 Excel 编译失败，支持 `rebuild-project-workbook` 仅重导 Excel 而不重跑 AI；
  - 服务重启恢复时，保留已完成子图结果，将中断项目置为 `partial_failed`（或 `failed`），重启后可一键重试未完成项。

---

## 3. SQLite 数据模型（增量保留迁移，严禁清库）

在 `server/ai_quote/jobs.py` 的 `JobStore.initialize()` 中幂等建表与追加列，**完整保留现有单图历史、扩展工价与工作簿**。

### 3.1 新增表：`ai_quote_projects`
```sql
CREATE TABLE IF NOT EXISTS ai_quote_projects (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    name TEXT NOT NULL,
    quantity_mode TEXT NOT NULL DEFAULT 'set',     -- 'set' | 'independent'
    set_quantity INTEGER NOT NULL DEFAULT 100,     -- 1..1000000
    notes TEXT NOT NULL DEFAULT '',
    mode TEXT NOT NULL,                            -- 'estimate' | 'bom'
    model_key TEXT NOT NULL,                       -- 'gemini' | 'gpt'
    model_label TEXT NOT NULL,
    reasoning_effort TEXT NOT NULL,                -- 默认 'high'
    analysis_depth TEXT NOT NULL DEFAULT 'deep',   -- 'deep' | 'fast'
    critic_model_key TEXT NOT NULL DEFAULT 'same',
    critic_model_label TEXT,
    status TEXT NOT NULL,                          -- 'draft' | 'queued' | 'running' | 'completed' | 'partial_failed' | 'failed' | 'cancelled'
    stage TEXT NOT NULL DEFAULT 'draft',           -- 'draft' | 'queued' | 'extracting' | 'researching' | 'auditing' | 'building' | 'completed' | 'partial_failed' | 'failed' | 'cancelled'
    item_count INTEGER NOT NULL DEFAULT 0,
    completed_count INTEGER NOT NULL DEFAULT 0,
    failed_count INTEGER NOT NULL DEFAULT 0,
    error TEXT,
    summary_json TEXT,
    workbook_name TEXT,                            -- 'project-{id}.xlsx'
    settings_json TEXT,
    revision_count INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    started_at TEXT,
    finished_at TEXT,
    updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_ai_quote_projects_user_created
ON ai_quote_projects (user_id, created_at DESC);
```

### 3.2 扩展表：`ai_quote_jobs`（幂等 `ALTER TABLE ADD COLUMN`）
- `project_id TEXT`（默认 `NULL`，独立单图为 `NULL`）
- `item_order INTEGER NOT NULL DEFAULT 0`
- `part_no TEXT`（客户图号原文）
- `qty_per_set INTEGER NOT NULL DEFAULT 1`（整套模式每套根数，≥1）
- `included INTEGER NOT NULL DEFAULT 1`（1=计入，0=仅参考）
- `client_item_id TEXT`（前端子图分组幂等键，联合 `project_id` 防重复上传）

索引：
- `CREATE INDEX IF NOT EXISTS idx_ai_quote_jobs_project_order ON ai_quote_jobs (project_id, item_order ASC)`
- `CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_quote_jobs_project_client_item ON ai_quote_jobs (project_id, client_item_id) WHERE project_id IS NOT NULL AND client_item_id IS NOT NULL`

---

## 4. 后端 API 契约（统一无查询参数 `POST /api/ai-quote`）

所有新增操作均校验登录态、角色（`engineer` / `admin`）与 `user_id` 归属隔离。

| 操作 | 请求形式 | 关键参数 | 返回与行为 |
|---|---|---|---|
| 创建项目 | JSON `action: "create-project"` | `name`, `quantityMode` (`set`/`independent`), `setQuantity`, `mode`, `modelKey`, `reasoningEffort` (默认 `high`), `analysisDepth`, `criticModelKey`, `notes` | `201`，返回 `ProjectDetail` |
| 上传子图 | `multipart/form-data`（含 `projectId`） | `drawings[]`, `projectId`, `clientItemId`, `itemOrder`, `partNo?`, `title?`, `qtyPerSet?`, `quantity?`, `included?`, `notes?` | `201`（重复 `clientItemId` 幂等返回已有项 `200`）；超过 30 张返回 `400` |
| 移除草稿子图 | JSON `action: "remove-project-item"` | `projectId`, `jobId` | `200`，仅 `draft` 状态允许 |
| 启动项目 | JSON `action: "start-project"` | `projectId` | `202`，进入两阶段流水线执行 |
| 项目列表 | JSON `action: "list-projects"` | `limit?` (1..50, 默认 20) | `200`, `{ projects: ProjectSummary[] }` |
| 项目详情 | JSON `action: "get-project"` | `projectId` | `200`, `ProjectDetail`（含 `items[]`、`summary`、`aggregatedBom[]`） |
| 重试单子图 | JSON `action: "retry-project-item"` | `projectId`, `jobId`, `reasoningEffort?` | `202`，仅重跑该失败/取消子图；全部就绪后自动重算项目与 Excel |
| 重试全部失败项 | JSON `action: "retry-project-failed"` | `projectId`, `reasoningEffort?` | `202` |
| 仅重导 Excel | JSON `action: "rebuild-project-workbook"` | `projectId` | `200`，不重跑 AI，直接重新编译校验整套 Excel |
| 同料一键改价 & 装机/数量修订 | JSON `action: "revise-project-prices"` | `projectId`, `expectedRevision`, `updates?`（按 `materialKey` 批量改单价/客供状态/备注）, `setQuantity?`, `quantityMode?`, `itemSettings?`（调整子图 `included` / `qtyPerSet` / `quantity`） | `200`，原子回写所有匹配子图与项目状态、递增版本、重算并原子替换整套 Excel，返回最新 `ProjectDetail` |
| 取消项目 | JSON `action: "cancel-project"` | `projectId` | `200`，通知活跃子图取消，保留已完成子图 |
| 删除项目 | JSON `action: "delete-project"` | `projectId` | `200`（运行中返回 `409`），级联清理记录、图页与工作簿 |
| 下载整套 Excel | JSON `action: "download-project"` | `projectId` | `200` xlsx 二进制流，文件名 `<项目名>_<套数>套_内部复核_v<修订>.xlsx` |
| 单图在线修订（复用） | JSON `action: "revise"` | 原单图修订参数 | `200`；当 `jobId` 归属某 `project_id` 时，**自动重算并原子替换所属项目的整套 Excel 与汇总数据** |

- 原有 `action: "list"` 仅返回 `project_id IS NULL` 的独立单图历史，确保不向旧单图列表泄露项目子图。

---

## 5. Excel 批量引擎设计（单价自上而下联动、零循环引用）

在 `.agents/skills/harness-bom-quote/scripts/build_quote_excel.py` 升级 `build_batch_workbook`、`build_images_sheet` 与 `verify_workbook`（保持原有 CLI `--spec` 调用兼容）：

### 5.1 稳定关联键（彻底规避 `*`/`?` 通配符与 255 字符陷阱）
- **产品稳定键**：每张子图分配 `itemKey`（如 `P01`, `P02`, ...），`整套报价汇总`、`单图明细BOM`、`单图工艺明细` 均以 `A` 列存 `itemKey`，`B` 列保留客户原始图号 `partNo`，所有跨表 `SUMIFS`/`MATCH` 一律按 `itemKey` 匹配。
- **物料稳定键**：对「计入」子图的物料按归一化 `(spec, unit, customerSupplied)` 归并并分配简洁唯一编码 `materialCode`（如 `M01`, `M02`, ...），彻底避免规格字符串中的 `*`（如 `17AWG*1C`）干扰 Excel `MATCH`/`SUMIFS`。

### 5.2 7 页工作簿结构与无环公式流向
1. **`整套报价汇总`（Sheet 1）**：
   - 顶部全局参数行：订单套数（或独立总根数）、材料损耗率、加工损耗率、目标毛利率、运费率、附加一次费用；若存在缺价/阻断项，第 2 行高亮提示。
   - 逐项明细列：`产品ID (P01)`、`客户图号`、`产品名称`、`装机状态(计入/仅参考)`、`每套根数(或订单根数)`、`订单总根数`、`单根材料费 M`、`材料损耗`、`单根加工费 P`、`加工损耗`、`单根含税成本 C`、`单根含税售价 S`、`运费`、`单根最终含税单价 U`、`单套小计`（整套模式）、`订单总价`、`核价说明`。
   - `单根材料费 M` 与 `单根加工费 P` 通过 `SUMIFS` 按 `A` 列 `itemKey` 从 `单图明细BOM` / `单图工艺明细` 汇总。
   - **完整报价锁定**：当 `holdQuote=True`（含任意「计入」子图缺价/待核价工序/阻断疑点/失败项或 `blank_for_procurement`）时，整套合计行的「整套含税单价」与「订单总价」显示 `"待核价"`，仅展示已核价材料/加工小计并标明缺项原因。
2. **`整套汇总BOM`（Sheet 2 · 唯一物料单价维护入口）**：
   - 列：`序号`、`物料键 (M01)`、`物料类别`、`规格型号/描述`、`指定品牌`、`颜色/线芯`、`单位`、`单套净量合计`、`单套下料合计`、`订单总采购量`、`含税采购单价(输入)`、`单套材料费小计`、`适用图号`、`数据来源渠道`、`来源置信度`、`行情区间与定价依据`、`采购核对`。
   - 数量通过 `SUMIFS` 自下而上从 `单图明细BOM` 汇总（按 `物料键` 且仅计入状态为「计入」的行）；**单价列为唯一手填/可改价输入单元格**。
3. **`单图明细BOM`（Sheet 3）**：
   - 保留原图标注、单根净量、单根下料量，通过 `INDEX/MATCH` 按 `产品ID` 引用 `整套报价汇总` 的有效数量算出「单套下料量 / 订单下料量」（纯数量单向链）；
   - 「计入」产品的单价列通过 `INDEX/MATCH` 按 `物料键` **自上而下引用 `整套汇总BOM` 的采购单价**，再计算「单根材料费」（纯金额单向链，零循环引用）；「仅参考」产品保留自身参考单价且有效计入数量为 `0`。
4. **`单图工艺明细`（Sheet 4）**：按 `产品ID` 列出工序、点数、工价、工费，供 Sheet 1 `SUMIFS` 汇总。
5. **`待工程确认疑点清单`（Sheet 5）**：汇总全项目工程疑点与反方阻断项，标注所属图号、严重度与处理状态。
6. **`价格数据来源说明`（Sheet 6）**：去重物料与工序的 A/B/C 置信度审计 + `SUMIF` 实时 C 级成本占比风险警示。
7. **`原始图纸汇总`（Sheet 7）**：嵌入全部子图原图；当总页数 **> 8 页**时自动转为长边 ≤2000px、quality=82 的高质量 JPEG 嵌入，防止大项目 `.xlsx` 体积膨胀。

### 5.3 `verify_workbook` 批量分支补齐
- 支持 `report=False` 静默校验；
- 校验 7 页结构、公式无误、`SUMIFS` / `INDEX/MATCH` 关键公式存在、置信度标签合规、嵌入图片数量与尺寸合法、`holdQuote` 锁定语义正确；
- 返回结构化 `Decimal` 精确核算结果供后端落库与前端展示：
  `{ unitPrice, totalPrice, totalWithExtra, totalMaterialCost, totalLaborCost, hasHoldItems, drawings: [...] }`（锁定时 `unitPrice` / `totalPrice` 为 `None`，避免前端展示误导总价）。

---

## 6. 前端 `/ai-quote` 交互设计

1. **左侧资料栏**：
   - 顶部增加「单品拆图｜项目批量」分段切换（默认单品或记住用户当前切换；推理强度默认选中 `高 (high · 默认)`）。
   - **项目批量表单**：
     - 项目名称（选文件夹时自动预填文件夹名）、计价方式（默认「整套模式」+ 订单套数默认 100；可切换「各图独立数量」）；
     - 拖拽/多选文件/选择文件夹（`webkitdirectory`）导入，最多 **30 张子图**；
     - 可编辑子图列表：默认 1 文件 = 1 子图，自动提取图号/品名，支持调整每套根数（或独立数量）、切换「计入 / 仅参考」、追加同产品多文件附件（最多 5 文件/6 页/20 MB）、填写单图备注、删减与调序；
     - 提交时展示分步上传进度（`正在上传图纸 3/8…`），失败可断点续传或放弃。
   - **左侧历史栏**：提供 `全部 / 项目 / 单品` 筛选，项目占一行（显示 `项目 · 8 图`、状态、套数、模型、耗时、修订次数与删除二次确认）。
2. **右侧项目工作区**：
   - **运行中 / 部分失败视图**：顶部项目总进度条 +「取消项目」/「重试全部失败项」按钮；下方子图状态表（图号、状态、当前阶段、耗时、失败原因、失败项可点「重试此图」、成功项可提前预览）。
   - **项目复核视图（4 个 Tab + 吸顶操作栏「下载整套 Excel」「宽屏复核」）**：
     - **整套总览**：整套单价/订单总价（存在缺项时明确锁定提示并展示已核小计）、项目级 A/B/C 证据与风控看板、逐图成本/单价对比表（支持直接切换子图「计入 / 仅参考」与调整每套根数并重算、点击行直达子图明细）。
     - **整套汇总 BOM（含「同料一键改价」）**：展示跨图合并物料、适用图号、单套用量、订单总采购量、当前单价与来源徽章；进入批量改价态后可就地修改单价/切换客供，预览影响图数，点击「保存并同步重算整套 Excel」一键回写全项目。
     - **逐图明细与修订**：顶部子图切换条，直接复用现有单图 `Review` 与 `RevisionEditor`；保存修订后后端自动重算整套 Excel 并同步刷新项目视图。
     - **全项目疑点与反方挑刺**：集中展示全部子图疑点与阻断项，支持按图号/严重度筛选，一键跳转对应子图修订。

---

## 7. 改动文件范围与不改边界

**改动文件：**
- `.agents/skills/harness-bom-quote/scripts/build_quote_excel.py`
- `server/ai_quote/app.py`、`jobs.py`、`pipeline.py`、`web_search.py`、`test_quote.py`
- `src/lib/aiQuote.ts`、`src/pages/AiQuotePage.tsx`（可拆分轻量项目批量子组件到 `src/components/aiQuote/`）
- `src/lib/__tests__/aiQuote.test.tsx`

**不改边界：**
- 严禁清空或删表重建 `jobs.db`，保留全部既有单图数据、扩展工价和工作簿；
- 不改 Supabase 表结构，不执行远程库 DDL/写入；
- 不改线上 Nginx 网关契约与 `vite.config.ts` 无查询参数 `POST /api/ai-quote` 限制；
- 不修改现有单品拆图 4 页 Excel 结构与主流程（仅默认 `reasoningEffort` 升为 `high`）；
- 画布与 Excel 严禁出现第三方/占位公司名；不提交任何样本图纸文件。

---

## 8. 量化验收用例与质量门禁

### 8.1 后端自动化黄金测试集（基于七轴臂 8 图计算假设）
每根默认含 `XT30(2+2)-F.G.B` 2 PCS、`503948051` 4 PCS，100 套净用量验证：
1. **8 款全部计入（每款 1 根/套）**：订单总根数 `800`，连接器 `1,600 PCS`，端子 `3,200 PCS`。
2. **仅 0454 切为「仅参考」（其余 7 款计入）**：订单总根数 `700`，连接器 `1,400 PCS`，端子 `2,800 PCS`；0454 缺价不阻断整套报价且保留明细与原图。
3. **8 款计入且其中 1 款每套 2 根**：订单总根数 `900`，连接器 `1,800 PCS`，端子 `3,600 PCS`。
4. **独立数量 + 同料一键改价**：0449 订 20 根、0450 订 30 根、其余「仅参考」→ 连接器 100 个、端子 200 个，不显示套价；连接器由 1 元改为 2 元后，两款单根材料费各增 2 元、订单材料费增 100 元（零费率下总价精准增 100 元），Excel 中 `单图明细BOM` 单价公式引用 `整套汇总BOM` 且无循环引用。
5. **容错与权限**：上传 `clientItemId` 幂等防重；第 31 个子图拒绝（`400`）；模拟 1 图失败其余 7 图保留且锁定整套总价，单图重试补齐后自动出完整报价；跨用户隔离（`404`）；单品回归与默认 `reasoningEffort = "high"` 校验通过。

### 8.2 强制验证命令与通过标准
```powershell
python -m pytest server/ai_quote/test_quote.py -v
npx eslint src/pages/AiQuotePage.tsx src/lib/aiQuote.ts src/lib/__tests__/aiQuote.test.tsx src/components/aiQuote/
npx tsc -b
npm test
```
- 全部单测 0 失败；ESLint 0 错误 0 告警；`tsc -b` 0 错误；单品与批量 Excel 均通过 `verify_workbook` 自检。
