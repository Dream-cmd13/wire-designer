-- 增量迁移：为 material_prices 新增报价元数据列（铜价区间、报价日期、MOQ/备注）。
-- 纯增量只读/可空列扩展，不修改、不删除任何既有价格数据或审计记录。
--
-- 执行前备份（建议在生产/测试库变更前执行）：
--   select count(*), kind, unit from public.material_prices group by kind, unit order by kind, unit;
--   create table if not exists public.material_prices_backup_20261202_meta as table public.material_prices;
--
-- 回退方案（若需撤销新增列，仅在确认无新写入依赖后执行）：
--   alter table public.material_prices
--     drop column if exists copper_price_range,
--     drop column if exists quote_date,
--     drop column if exists moq_note;

begin;

alter table public.material_prices
  add column if not exists copper_price_range text
    check (copper_price_range is null or length(btrim(copper_price_range)) between 1 and 100),
  add column if not exists quote_date date,
  add column if not exists moq_note text
    check (moq_note is null or length(btrim(moq_note)) between 1 and 200);

comment on column public.material_prices.copper_price_range is '可选：报价对应的铜价区间（如 96001-98000）。';
comment on column public.material_prices.quote_date is '可选：报价日期。';
comment on column public.material_prices.moq_note is '可选：起订量或报价备注（如 MOQ3000米）。';

commit;
