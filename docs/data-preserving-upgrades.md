# 数据保留升级说明

本文件记录现有库从旧结构升级到当前版本的迁移要求。所有迁移均可重复执行，只新增列、函数、触发器或收紧权限，不修改既有业务行；禁止清库、删表重建或重置数据库。全新环境初始化见 [SQL 执行说明](../supabase/sql/README.md#全新环境初始化)。

## 通用要求

- 执行前确认准确的 Supabase 项目标识、数据库连接信息与维护时间窗，并记录当前前端、函数与迁移版本。
- 备份受影响表（结构与数据）、权限/函数/触发器定义，以及 Storage 对象清单；数据库备份不能代替来源文件备份。
- 记录受影响表的行数、主键集、稳定字段/业务 JSON 哈希（新增 revision 等列不计入原数据哈希）。
- 在隔离实例完成一次恢复演练：样本项目能打开、图纸能导出、来源文件能读取。
- 每一步执行后立即核对；发现差异时通过事务回滚或按备份恢复，不通过整库覆盖维护窗口之后的用户数据。

## 迁移清单

### 202612081400_clean_and_complete_dp_ds_df_lp_connectors.sql

- 前置条件：`20261208_import_dp_ds_df_lp_connectors.sql` 已安装。
- 影响范围：在不修改既有 330 款 M8/M12 连接器及原价的前提下，先校验无项目/图纸引用并清理首轮混入的 1 条无外壳半成品（`dp2110-s7-zt`），将首轮已导入的 169 条 `DS`/`DF` 连接器补齐 `"shielded": true`，并按统一清洗规则（剔除未上架、缺最低售价、非连接器防尘盖/螺母/成品线束、半成品主体及误挂非本系列 `SF2010S12` 共 11 条）增量补导剩余 694 款合规 `DP/DS/DF/LP` 连接器及采购价（`最低售价 × 0.8`，`DP` 设 `false`、`DS`/`DF` 设 `true`、`LP` 按源属性）；完成后总连接器达到 `1,461` 条（`M8/M12` 330 + `DP` 806 + `DS` 160 + `DF` 159 + `LP` 6），自动报价白名单仍仅限 `M8/M12`。
- 备份：`public.suppliers`、`public.catalog_items`（`kind = 'connector'`）、`public.material_prices`（`kind = 'connector'`）全量记录及计数（`backups/connectors-backup-202612081400.json`）。
- 校验：原有 330 款 M8/M12 连接器与价格完整不变；`dp2110-s7-zt` 已删除；连接器与连接器价格总数均达到 `1,461` 条且按 `(resource_id, specification)` 一一匹配无重复；`1,131` 条 `DP/DS/DF/LP` 全部具有布尔型 `shielded`。
- 回退：确认无项目/图纸引用后执行 `backups/202612081400_rollback_dp_ds_df_lp_cleanup.sql`，仅删除本批补导的 694 条 `catalog_items`（级联删除对应价格）并将首轮 169 条 `DS`/`DF` 移回未维护 `shielded` 状态；如需还原 `dp2110-s7-zt` 从 `backups/connectors-backup-202612081400.json` 恢复。

### 20261208_import_dp_ds_df_lp_connectors.sql

- 前置条件：`10_schema/02_catalog.sql`、`10_schema/03_material_prices.sql`、`10_schema/04_suppliers.sql` 及 `20261202_import_m8_m12_connectors.sql` 已安装。
- 影响范围：幂等补齐供应商 `禾丰电子 (A500)`、`英茂 (A551)`、`慈溪市迅连通连接器厂 (G50145_LS)`，按 `wanlian_shop` 上架且有最低售价的焊线式电缆端连接器（`DP` 266、`DS` 79、`DF` 90、`LP` 3，排除面板插座、螺钉压接款、LP24 成品线束、DSY/DWF 边界款及误挂在 DF20 类目下的 `SF2010S12`）增量写入 `public.catalog_items` 与 `public.material_prices`（采购价按 `最低售价 × 0.8` 写入，共净新增 438 条，总连接器达到 768 条）；`DP` `shielded` 设为 `false`，`LP` 按商城原属性写入，`DS`/`DF` 暂不写入 `shielded` 待工程师确认；完整保留既有 330 款连接器的 UUID、名称、图片绑定与原价记录；不放开自动报价白名单（仍仅限 M8/M12）。
- 备份：`public.suppliers`、`public.catalog_items`（`kind = 'connector'`）、`public.material_prices`（`kind = 'connector'`）全量记录及计数（`backups/connectors-backup-20261208.json`）。
- 校验：原有 25 家供应商、330 款连接器与价格完整不变；供应商总数达到 28 家，连接器与连接器价格总数均达到 768 条且按 `(resource_id, specification)` 一一匹配无重复；新增 438 条满足 `DP:266 / DS:79 / DF:90 / LP:3`。
- 回退：确认无项目/图纸引用后执行 `backups/20261208_rollback_dp_ds_df_lp_connectors.sql`，仅按本批次精确 `code` 与 UUID 删除新增的 438 条 `catalog_items`（对应 `material_prices` 级联删除）及无人引用的 `A500`/`A551`/`G50145_LS` 供应商，保留既有 330 款连接器及全部业务数据。

### 20261202_import_m8_m12_connectors.sql / 20261202_dedupe_connector_prices.sql

- 前置条件：`10_schema/02_catalog.sql`、`10_schema/03_material_prices.sql`、`10_schema/04_suppliers.sql` 及基础连接器种子已安装。
- 影响范围：幂等补齐供应商 `嘉艺 (A580)`，按 `wanlian_shop` 上架完整连接器（`M12XXX-07/08`、`M08XXX-07/08`，排除缺价与 `-ZT` 等半成品主体）增量写入 `public.catalog_items`（共 330 条，净新增 318 条）与 `public.material_prices`（采购价按 `最低售价 × 0.8` 写入），并去重清理因 `jsonb::text` 空格差异产生的重复价格行，完整保留既有 12 款连接器的 UUID、名称、图片绑定与原价记录。
- 备份：`public.suppliers`、`public.catalog_items`（`kind = 'connector'`）、`public.material_prices`（`kind = 'connector'`）全量记录及计数（`backups/connectors-backup-20261202.json`）。
- 校验：原有 12 款连接器与价格完整不变；连接器与连接器价格总数均达到 330 条且按 `(resource_id, specification)` 一一匹配；无 `-zt/-lm/-fsq/-dz` 等半成品记录；`shielded` 为布尔值且塑胶款为 `false`。
- 回退：仅删除不在备份中的新增 `code`（对应 `material_prices` 级联删除）及新增供应商 `A580`，保留原有 12 款连接器、价格及全部既有业务数据。

### 20261012_material_price_edit.sql

- 前置条件：`10_schema/07_pricing_permissions.sql` 已安装（角色与定价函数存在）。
- 影响范围：新增 `save_material_prices(jsonb)` 函数；不改数据。
- 备份：`material_prices`、`pricing_audit` 行数与内容。
- 校验：函数可创建；既有价格行数、金额、更新时间、审计记录不变；工程师/管理员可保存，业务员被拒。
- 回退：撤销函数执行权限并回退前端；不得删除价格或审计数据。

### 20261012_material_price_updater.sql

- 前置条件：价格表存在。
- 影响范围：`material_prices` 新增 `updated_by`、`updated_by_name` 列与身份触发器。
- 备份：价格表与审计表。
- 校验：原单价、更新时间、审计记录不变；新列对既有行为 null；页面编辑与导入会写入更新人。
- 回退：回退前端展示即可，保留新增列与已记录数据。

### 20261012_finishing_labor_rates.sql

- 前置条件：`pricing_settings` 存在且已有人工工价档位。
- 影响范围：更新 `save_pricing_settings` 校验规则；仅在缺少 `finishingLaborRates` 时初始化五档价格并递增版本。
- 备份：`pricing_settings`（含 `settings`、`version`）。
- 校验：既有已编辑档位不被覆盖；重复执行不重复递增；随后必须重新构建并部署 `quote` 函数与前端。
- 回退：按备份恢复 `pricing_settings.settings`/`version`，并回退函数/前端到同一版本。

### 20261012_outer_strip_rate.sql / 20261012_tinning_labor_rates.sql

- 前置条件：对应业务变更已确认。
- 影响范围：仅调整工价配置或校验规则。
- 备份：`pricing_settings`。
- 校验：既有价格档位与版本语义符合变更说明。
- 回退：按备份恢复设置。

### 20261013_initial_password_accounts.sql / 20261013_password_change_required.sql

- 前置条件：业务表与安全策略就绪；已安排 `account-password`、`quote` 云函数与前端同批发布。
- 影响范围：账号元数据（强制改密标记、密码版本）；`auth.users` 密码并发保护触发器；所有已启用 RLS 表新增 restrictive `password_change_gate` 策略；受限视图与 RPC 增加改密门禁。
- 备份：相关表定义与数据、`auth.users` 的 `raw_app_meta_data`（受控环境内操作，禁止输出账号敏感内容）。
- 校验：现有账号可登录；改密前业务被阻断、改密后恢复；无法通过 RPC 或直接读绕过门禁；既有业务数据行数与内容不变。
- 回退：不能放宽权限绕过门禁；如需回退函数版本，必须先证明不会导致未改密账号获得访问能力。

### 20261013_overmold_pvc_only.sql

- 前置条件：现有外模目录记录均符合黑色 PVC 45P。
- 影响范围：仅替换 `catalog_items_overmold_spec_check` 约束。
- 备份：保存原约束定义（`pg_get_constraintdef`）。
- 校验：外模记录、目录 ID、图片绑定与关联关系不变；不符合约束时脚本中止且无变更。
- 回退：按原定义恢复约束，无需恢复数据。

### 20261014_document_revision.sql（项目与图纸版本控制）

- 前置条件：已完成后端迁移并在同一维护窗口发布新前端；旧前端在权限收紧后会明确保存失败，不做无保护写入。
- 影响范围：
  - `projects`、`drawings` 新增 `revision integer not null default 1`，既有行自动为 1；触发器在成功更新时递增。
  - 新增 RPC：`save_project_document`、`update_project_metadata`、`delete_project_document`、`save_drawing_document`、`delete_drawing_document`；全部校验身份、owner、工程师/管理员角色与强制改密状态，固定 `search_path`，撤销 PUBLIC/anon 执行权限。
  - 撤销 authenticated 对两张表的直接 INSERT/UPDATE/DELETE，只保留 SELECT 与原 RLS。
- 备份：`projects`、`drawings` 全量数据与行数、主键集、`config`/`document` JSON 哈希、owner；记录原表权限与策略定义。
- 校验：
  - 迁移前后行数、主键、业务 JSON 哈希、owner 完全一致，`revision` 均为 1；重复执行迁移无变化。
  - 两会话并发：先写入者 revision 递增，持旧版本的写入被拒绝且数据库保留新内容。
  - 删除后旧版本保存返回“文档不存在”，不复活记录；跨账号访问被拒且不泄露存在性。
  - 业务员与强制改密账号调用写入 RPC 返回 Forbidden；直接表写返回权限错误。
- 回退边界：迁移失败由事务回滚。上线后不能回退为旧版无条件写入前端：应暂停编辑、保留本地草稿，再部署带新写入契约的已验证版本；禁止临时恢复直接表写权限作为兜底。

## 发布顺序（现有库）

1. 在维护窗口前从目标提交运行 `npm run deploy:check`，保留发布 ID，并按本次变更完成生产依赖审计。
2. 在隔离环境演练保留数据迁移、函数部署与新前端，验证旧客户端被安全拒绝。
3. 经授权在目标库执行本次发布所需的未安装迁移，逐项核对数据与权限。
4. `npm run quote:build` 后按变更范围部署 `quote`、`account-password` 等云函数；未变更的函数不无故重发。
5. 通过 `npm run deploy:publish -- <发布ID>` 发布预检产物，提示旧页面刷新，验证登录、一次保存、一次冲突与报价。
6. 成本同步等维护脚本在单独授权后运行：先预览（完整校验 + 来源哈希 + 计划新增/更新清单），再 `--commit` 单事务写入。导入脚本只在来源对象已确认存在时更新 `source_excel_path/url`；需要刷新种子引用时使用 `--export-sql --verify-storage`，未确认的对象保持既有定位。

## 迁移预览与执行记录

`20261120_dwg_asset_parent.sql` 随 DWG 写回方案永久搁置，保留为历史实现。全新环境和现有库的迁移清单均须排除该文件。现有 DWG 私有图库使用基础迁移 `20261118_dwg_preview.sql`。[DWG 私有保存说明](../supabase/sql/README.md)

在当前 PowerShell 进程中设置 `SUPABASE_DB_HOST`、`SUPABASE_DB_PORT`、`SUPABASE_DB_USER`、`SUPABASE_DB_NAME` 和 `SUPABASE_DB_PASSWORD`。端口默认 `5432`，选择直连或支持事务的会话连接。远程连接校验 TLS 证书，可通过 `SUPABASE_DB_CA_CERT` 提供 CA 文件路径。

```powershell
$migrations = @('YYYYMMDD_feature.sql')
npm run supabase:migrate -- @migrations
$confirmation = Read-Host '核对目标库和 SQL 哈希后输入迁移确认码'
npm run supabase:migrate -- --apply $confirmation @migrations
```

- 只填写本次待迁的 `supabase/updates/` 文件名，脚本按版本顺序执行。直接运行 `npm run supabase:migrate` 会跳过数据库步骤。用旧方式手工执行过的历史文件应继续以原核验记录为准。
- 预览开启只读事务。确认码绑定目标连接、文件哈希和数据库中的执行记录。若迁移内容或状态已变化，重新核对并生成预览。
- 文件须由 `BEGIN` / `COMMIT` 包裹，正文须支持在事务内执行。脚本为整批迁移加事务锁，在同一事务中更新数据库与 `wire_release.sql_migrations`。任何一项失败都会回滚整批。锁等待上限为 5 秒，每个迁移文件的执行上限为 60 秒。
- 迁移前安排备份和隔离演练，迁移后仍按具体功能核对数据、权限和业务行为。已通过此工具执行的文件应保持原内容，变更用新文件追加。

## 远程执行授权

以上远程数据库写入、迁移、函数部署、成本同步与前端发布均需要单独授权。未获授权时可以完成并交付：可审查的 SQL/脚本、隔离环境验证结果与待执行清单。
