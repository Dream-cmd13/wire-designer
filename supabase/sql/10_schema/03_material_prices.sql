create table public.material_prices (
  id uuid primary key default gen_random_uuid(),
  resource_id uuid not null references public.catalog_items(id) on delete cascade,
  kind text not null check (kind in ('connector', 'wire', 'outer-mold', 'inner-mold')),
  name text not null check (length(btrim(name)) between 1 and 200),
  specification text not null check (length(specification) between 1 and 1000 and jsonb_typeof(specification::jsonb) = 'array'),
  length_mm bigint not null check (length_mm between 0 and 9007199254740991),
  unit text not null,
  tax_included_price numeric not null check (tax_included_price >= 0 and tax_included_price < 1000000000 and scale(tax_included_price) <= 6),
  source_name text not null check (length(btrim(source_name)) between 1 and 255),
  copper_price_range text check (copper_price_range is null or length(btrim(copper_price_range)) between 1 and 100),
  quote_date date,
  moq_note text check (moq_note is null or length(btrim(moq_note)) between 1 and 200),
  updated_at timestamptz not null default now(),
  constraint material_prices_kind_length_unit_check check (
    (kind = 'wire' and length_mm = 0 and unit = '元/米')
    or (kind <> 'wire' and length_mm = 0 and unit = '元/个')
  ),
  unique (kind, resource_id, specification, length_mm, unit)
);

comment on column public.material_prices.length_mm is '保留列（统一为 0）：连接器、外模、内模按元/个计价，线材统一按元/米计价（由原 1000mm 基准价迁移而来）。';
comment on column public.material_prices.copper_price_range is '可选：报价对应的铜价区间（如 96001-98000）。';
comment on column public.material_prices.quote_date is '可选：报价日期。';
comment on column public.material_prices.moq_note is '可选：起订量或报价备注（如 MOQ3000米）。';

create function public.validate_material_price() returns trigger
language plpgsql set search_path = '' as $$
begin
  if not exists (select 1 from public.catalog_items where id = new.resource_id
    and kind = case when new.kind in ('outer-mold', 'inner-mold') then 'overmold' else new.kind end) then
    raise exception 'Price material does not match catalog kind';
  end if;
  new.updated_at := now();
  return new;
end;
$$;
create trigger material_price_validate before insert or update on public.material_prices
for each row execute function public.validate_material_price();

create index if not exists idx_material_prices_resource_id
  on public.material_prices(resource_id);

alter table public.material_prices enable row level security;
revoke all on public.material_prices from anon, authenticated;
grant select, insert, update on public.material_prices to authenticated;
grant all on public.material_prices to service_role;
create policy "shared prices read" on public.material_prices for select to authenticated using (true);
create policy "shared prices insert" on public.material_prices for insert to authenticated with check (true);
create policy "shared prices update" on public.material_prices for update to authenticated using (true) with check (true);
