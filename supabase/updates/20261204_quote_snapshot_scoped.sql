-- Scope quote_snapshot to requested catalog item IDs and overmold codes when provided,
-- and index material_prices(resource_id) for instant lookup without altering existing rows.

begin;

create index if not exists idx_material_prices_resource_id
  on public.material_prices(resource_id);

drop function if exists public.quote_snapshot(uuid);
drop function if exists public.quote_snapshot(uuid, uuid[], text[]);

create function public.quote_snapshot(
  actor_id uuid,
  item_ids uuid[] default null,
  overmold_codes text[] default null
) returns jsonb
language sql stable security definer set search_path = '' as $$
  with matched_catalog as (
    select c.*
    from public.catalog_items c
    where
      (
        item_ids is null and overmold_codes is null
        and c.kind in ('connector', 'wire', 'overmold')
      )
      or (
        (item_ids is not null and c.kind in ('connector', 'wire') and c.id = any(item_ids))
        or (overmold_codes is not null and c.kind = 'overmold' and c.code = any(overmold_codes))
      )
  )
  select jsonb_build_object(
    'role', coalesce((select role from public.user_roles where user_id = actor_id), 'sales'),
    'catalog', (select coalesce(jsonb_agg(to_jsonb(c)), '[]') from matched_catalog c),
    'prices', (
      select coalesce(jsonb_agg(to_jsonb(p)), '[]')
      from public.material_prices p
      where
        (item_ids is null and overmold_codes is null)
        or p.resource_id in (select id from matched_catalog)
    ),
    'settings', (select settings || jsonb_build_object('version', version) from public.pricing_settings where id = 1)
  )
$$;

revoke all on function public.quote_snapshot(uuid, uuid[], text[]) from public, anon, authenticated;
grant execute on function public.quote_snapshot(uuid, uuid[], text[]) to service_role;

commit;
