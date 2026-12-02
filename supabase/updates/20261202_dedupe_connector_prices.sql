-- Remove the 12 duplicate connector price rows created due to jsonb::text whitespace difference vs compact JSON text.
-- Preserves all original 12 price rows (and all 318 newly added connector price rows).
begin;

delete from public.material_prices mp
where mp.kind = 'connector'
  and mp.source_name = 'wanlian_shop M8/M12连接器导入（最低售价×0.8）'
  and exists (
    select 1
    from public.material_prices orig
    where orig.kind = mp.kind
      and orig.resource_id = mp.resource_id
      and orig.specification::jsonb = mp.specification::jsonb
      and orig.length_mm = mp.length_mm
      and orig.unit = mp.unit
      and orig.id <> mp.id
      and orig.source_name <> 'wanlian_shop M8/M12连接器导入（最低售价×0.8）'
  );

commit;
