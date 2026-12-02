-- 线材单价从多长度档位（元/条）统一为按米单价（元/米，length_mm = 0）
-- 目标：仅保留每款线材原有 1 米（length_mm = 1000）含税单价并原地转为 length_mm = 0, unit = '元/米'，清理其余多档行。
--
-- 执行前备份（建议在生产/测试库变更前执行）：
--   select count(*), kind, unit from public.material_prices group by kind, unit order by kind, unit;
--   create table if not exists public.material_prices_backup_20261202 as table public.material_prices;
--
-- 回退方案（若需紧急回退至迁移前数据与约束）：
--   1. 先恢复原约束（删掉 material_prices_kind_length_unit_check，恢复 check ((kind = 'wire' and length_mm > 0 and unit = '元/条') or (kind <> 'wire' and length_mm = 0 and unit = '元/个'))）；
--   2. 从 public.material_prices_backup_20261202 还原被清理的非 1000mm 线材行，并将 1000mm 行恢复为 length_mm = 1000, unit = '元/条'。

begin;

do $$
declare
  missing_wires text;
  constraint_name text;
begin
  -- 安全校验：若存在旧的“元/条”线材既没有 1000mm 基准价，也没有已迁移的 0mm 元/米 记录，则中止事务避免静默丢价
  select string_agg(distinct w.name, ', ' order by w.name)
  into missing_wires
  from public.material_prices w
  where w.kind = 'wire'
    and w.unit = '元/条'
    and not exists (
      select 1
      from public.material_prices m
      where m.kind = 'wire'
        and m.resource_id = w.resource_id
        and m.specification = w.specification
        and (
          (m.length_mm = 1000 and m.unit = '元/条')
          or (m.length_mm = 0 and m.unit = '元/米')
        )
    );

  if missing_wires is not null then
    raise exception '以下线材缺少 1 米（1000mm）基准价格，已中止迁移：%', missing_wires;
  end if;

  -- 删除所有涉及 unit 的旧 CHECK 约束及目标具名约束，保持幂等
  for constraint_name in
    select conname
    from pg_constraint
    where conrelid = 'public.material_prices'::regclass
      and contype = 'c'
      and (conname = 'material_prices_kind_length_unit_check' or pg_get_constraintdef(oid) ilike '%unit%')
  loop
    execute format('alter table public.material_prices drop constraint %I', constraint_name);
  end loop;
end $$;

delete from public.material_prices
where kind = 'wire'
  and unit = '元/条'
  and length_mm <> 1000;

update public.material_prices
set length_mm = 0,
    unit = '元/米'
where kind = 'wire'
  and length_mm = 1000
  and unit = '元/条';

alter table public.material_prices
  add constraint material_prices_kind_length_unit_check
  check (
    (kind = 'wire' and length_mm = 0 and unit = '元/米')
    or (kind <> 'wire' and length_mm = 0 and unit = '元/个')
  );

comment on column public.material_prices.length_mm is '保留列（统一为 0）：连接器、外模、内模按元/个计价，线材统一按元/米计价（由原 1000mm 基准价迁移而来）。';

commit;
