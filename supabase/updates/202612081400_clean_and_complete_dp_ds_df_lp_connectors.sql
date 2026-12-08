begin;

-- 1. 校验必需供应商、无项目/图纸引用半成品、首轮 DS/DF 与待补导 code 均无冲突。
do $validate_cleanup_and_batch$
begin
  if (select count(*) from public.suppliers where supplier_no in ('A523', 'A500', 'A551', 'G50145_LS')) <> 4 then
    raise exception 'Required supplier numbers are missing';
  end if;

  if exists (
    with target(item_id) as (select unnest(array[
'57d95f66-434c-574a-8408-78788f97e10b'::uuid
    ]))
    select 1 from public.projects p cross join target where p.config::text like '%' || target.item_id::text || '%'
    union all
    select 1 from public.drawings d cross join target where d.document::text like '%' || target.item_id::text || '%'
  ) then
    raise exception 'Semi-finished connectors to delete are referenced by projects or drawings';
  end if;

  if exists (
    select 1 from public.catalog_items
    where kind = 'connector' and code in (
E'dp1112-p2',
  E'dp1112-p3',
  E'dp1112-p4',
  E'dp1112-p5',
  E'dp1112-p5-5',
  E'dp1112-s2',
  E'dp1112-s3',
  E'dp1112-s4',
  E'dp1112-s5',
  E'dp1310-p2-2',
  E'dp1310-p3-2',
  E'dp1310-p4b',
  E'dp1310-s2-2',
  E'dp1310-s3-2',
  E'dp1311-p2-2',
  E'dp1311-p3-2',
  E'dp1311-s2-2',
  E'dp1311-s3-2',
  E'dp1312-p2',
  E'dp1312-p2-2',
  E'dp1312-p2s-bk',
  E'dp1312-p3',
  E'dp1312-p3-2',
  E'dp1312-p4',
  E'dp1312-p4s-bk',
  E'dp1312-p5',
  E'dp1312-p6',
  E'dp1312-p6-bk',
  E'dp1312-p7',
  E'dp1312-p9',
  E'dp1312-s2',
  E'dp1312-s2-2',
  E'dp1312-s2-bk',
  E'dp1312-s3',
  E'dp1312-s3-2',
  E'dp1312-s4',
  E'dp1312-s4b',
  E'dp1312-s5',
  E'dp1312-s6',
  E'dp1312-s6-bk',
  E'dp1312-s7',
  E'dp1312-s7-7',
  E'dp1312-s9',
  E'dp1312-s9-bk',
  E'dp1315-p2-2',
  E'dp1315-p3-2',
  E'dp1315-p9',
  E'dp1315-s2-2',
  E'dp1315-s3-2',
  E'dp1710-p2-2',
  E'dp1710-p2b-2',
  E'dp1710-p3-2',
  E'dp1710-p3b-2',
  E'dp1710-p4-2',
  E'dp1710-p4b-2',
  E'dp1710-p5-2',
  E'dp1710-s2-2',
  E'dp1710-s2b-2',
  E'dp1710-s3b-2',
  E'dp1710-s4b-2',
  E'dp1710-s5-2',
  E'dp1711-p2b-2',
  E'dp1711-p3b-2',
  E'dp1711-p4b-2',
  E'dp1711-p5-2',
  E'dp1711-s2-2',
  E'dp1711-s2b-2',
  E'dp1711-s3b-2',
  E'dp1711-s4-2',
  E'dp1711-s4b-2',
  E'dp1711-s5-2',
  E'dp1712-p10',
  E'dp1712-p2',
  E'dp1712-p2-2',
  E'dp1712-p2b-2',
  E'dp1712-p3',
  E'dp1712-p3b-2',
  E'dp1712-p4',
  E'dp1712-p4b-2',
  E'dp1712-p5',
  E'dp1712-p5-2',
  E'dp1712-p6',
  E'dp1712-p7',
  E'dp1712-p9',
  E'dp1712-s10',
  E'dp1712-s2',
  E'dp1712-s2-2',
  E'dp1712-s2b-2',
  E'dp1712-s3',
  E'dp1712-s3-2',
  E'dp1712-s3b-2',
  E'dp1712-s4',
  E'dp1712-s4-2',
  E'dp1712-s4b-2',
  E'dp1712-s5',
  E'dp1712-s5-2',
  E'dp1712-s6',
  E'dp1712-s7',
  E'dp1712-s7-bk',
  E'dp1712-s9',
  E'dp1713-p10',
  E'dp1713-p2',
  E'dp1713-p2b-2',
  E'dp1713-p3',
  E'dp1713-p3b-2',
  E'dp1713-p4',
  E'dp1713-p4b-2',
  E'dp1713-p5',
  E'dp1713-p5-2',
  E'dp1713-p6',
  E'dp1713-p7',
  E'dp1713-p9',
  E'dp1713-s10',
  E'dp1713-s2',
  E'dp1713-s2b-2',
  E'dp1713-s3',
  E'dp1713-s3b',
  E'dp1713-s3b-2',
  E'dp1713-s4',
  E'dp1713-s4b-2',
  E'dp1713-s5',
  E'dp1713-s5-2',
  E'dp1713-s5-a',
  E'dp1713-s6',
  E'dp1713-s7',
  E'dp1713-s9',
  E'dp1714-p10',
  E'dp1714-p2',
  E'dp1714-p2b-2',
  E'dp1714-p3',
  E'dp1714-p3b-2',
  E'dp1714-p4',
  E'dp1714-p4b-2',
  E'dp1714-p5',
  E'dp1714-p5-2',
  E'dp1714-p6',
  E'dp1714-p7',
  E'dp1714-p9',
  E'dp1714-s10',
  E'dp1714-s2',
  E'dp1714-s2b-2',
  E'dp1714-s2b-bk',
  E'dp1714-s3',
  E'dp1714-s3b-2',
  E'dp1714-s3b-bk',
  E'dp1714-s4',
  E'dp1714-s4b-2',
  E'dp1714-s5',
  E'dp1714-s5-2',
  E'dp1714-s6',
  E'dp1714-s7',
  E'dp1714-s9',
  E'dp1716-p2b-2',
  E'dp1716-p3b-2',
  E'dp1716-p4-2',
  E'dp1716-p4b-2',
  E'dp1716-p5-2',
  E'dp1716-s2b-2',
  E'dp1716-s3b-2',
  E'dp1716-s4b-2',
  E'dp1716-s5-2',
  E'dp2110-p12-5',
  E'dp2110-p12-6',
  E'dp2110-p2-2',
  E'dp2110-p2-2-bk',
  E'dp2110-p3-2',
  E'dp2110-p4-2',
  E'dp2110-p5-2',
  E'dp2110-p7-2',
  E'dp2110-p9-2',
  E'dp2110-s2-2',
  E'dp2110-s3-2',
  E'dp2110-s4-2',
  E'dp2110-s5-2',
  E'dp2110-s7-2',
  E'dp2110-s9-2',
  E'dp2111-p2-2',
  E'dp2111-p3-2',
  E'dp2111-p4-2',
  E'dp2111-p5-2',
  E'dp2111-p7-2',
  E'dp2111-p9-2',
  E'dp2111-s2-2',
  E'dp2111-s2-2-bk',
  E'dp2111-s3-2',
  E'dp2111-s4-2',
  E'dp2111-s5-2',
  E'dp2111-s7-2',
  E'dp2111-s7-2-sr',
  E'dp2111-s9-2',
  E'dp2112-p12',
  E'dp2112-p2',
  E'dp2112-p2-2',
  E'dp2112-p3',
  E'dp2112-p3-2',
  E'dp2112-p4',
  E'dp2112-p4-2',
  E'dp2112-p5',
  E'dp2112-p5-2',
  E'dp2112-p5b',
  E'dp2112-p5c',
  E'dp2112-p7',
  E'dp2112-p7-2',
  E'dp2112-p8',
  E'dp2112-p9',
  E'dp2112-p9-2',
  E'dp2112-s12',
  E'dp2112-s12-6',
  E'dp2112-s15',
  E'dp2112-s2',
  E'dp2112-s2-2',
  E'dp2112-s2-2-bk',
  E'dp2112-s3',
  E'dp2112-s3-2',
  E'dp2112-s4',
  E'dp2112-s4-2',
  E'dp2112-s5',
  E'dp2112-s5-2',
  E'dp2112-s5b',
  E'dp2112-s5c',
  E'dp2112-s6b-bk',
  E'dp2112-s7',
  E'dp2112-s7-2',
  E'dp2112-s8',
  E'dp2112-s9',
  E'dp2112-s9-2',
  E'dp2113-p12',
  E'dp2113-p2',
  E'dp2113-p2-2',
  E'dp2113-p3',
  E'dp2113-p3-2',
  E'dp2113-p4',
  E'dp2113-p4-2',
  E'dp2113-p4-bk',
  E'dp2113-p5',
  E'dp2113-p5-2',
  E'dp2113-p5b',
  E'dp2113-p5c',
  E'dp2113-p7',
  E'dp2113-p7-2',
  E'dp2113-p8',
  E'dp2113-p9',
  E'dp2113-p9-2',
  E'dp2113-s12',
  E'dp2113-s15',
  E'dp2113-s2',
  E'dp2113-s2-2',
  E'dp2113-s2-2-bk',
  E'dp2113-s3',
  E'dp2113-s3-2',
  E'dp2113-s4',
  E'dp2113-s4-2',
  E'dp2113-s5',
  E'dp2113-s5-2',
  E'dp2113-s5b',
  E'dp2113-s5c',
  E'dp2113-s7',
  E'dp2113-s7-2',
  E'dp2113-s8',
  E'dp2113-s9',
  E'dp2113-s9-2',
  E'dp2114-p2',
  E'dp2114-p2-2',
  E'dp2114-p3',
  E'dp2114-p3-2',
  E'dp2114-p3-bk',
  E'dp2114-p4',
  E'dp2114-p4-2',
  E'dp2114-p5',
  E'dp2114-p5-2',
  E'dp2114-p5b',
  E'dp2114-p5c',
  E'dp2114-p7',
  E'dp2114-p7-2',
  E'dp2114-p8',
  E'dp2114-p9',
  E'dp2114-p9-2',
  E'dp2114-s2',
  E'dp2114-s2-2',
  E'dp2114-s2-2-bk',
  E'dp2114-s2-bk',
  E'dp2114-s3',
  E'dp2114-s3-2',
  E'dp2114-s4',
  E'dp2114-s4-2',
  E'dp2114-s4-5',
  E'dp2114-s4-6',
  E'dp2114-s4-bk',
  E'dp2114-s5',
  E'dp2114-s5-2',
  E'dp2114-s5-5',
  E'dp2114-s5-6',
  E'dp2114-s5b',
  E'dp2114-s5c',
  E'dp2114-s6',
  E'dp2114-s6b',
  E'dp2114-s7',
  E'dp2114-s7-2',
  E'dp2114-s8',
  E'dp2114-s9-2',
  E'dp2115-s12-5',
  E'dp2115-s6b-5',
  E'dp2116-p2-2',
  E'dp2116-p3-2',
  E'dp2116-p4-2',
  E'dp2116-p5-2',
  E'dp2116-p7-2',
  E'dp2116-p9-2',
  E'dp2116-s2-2',
  E'dp2116-s3-2',
  E'dp2116-s4-2',
  E'dp2116-s5-2',
  E'dp2116-s7-2',
  E'dp2116-s9-2',
  E'dp2110-p7-2-sr',
  E'dp2910-p10-2',
  E'dp2910-p12-2',
  E'dp2910-p12-2-sr',
  E'dp2910-p2-2',
  E'dp2910-p3-2',
  E'dp2910-p4-2',
  E'dp2910-p4-2-sr',
  E'dp2910-p5-2',
  E'dp2910-p6-2',
  E'dp2910-p7-2',
  E'dp2910-p7-5',
  E'dp2910-p7-5-2',
  E'dp2910-p7-6-2',
  E'dp2910-p8-2',
  E'dp2910-p9-2',
  E'dp2910-s10-2',
  E'dp2910-s12-2',
  E'dp2910-s2-2',
  E'dp2910-s3-2',
  E'dp2910-s4-2',
  E'dp2910-s5-2',
  E'dp2910-s6-2',
  E'dp2910-s7-2',
  E'dp2910-s7-5',
  E'dp2910-s7-5-2',
  E'dp2910-s7-6-2',
  E'dp2910-s8-2',
  E'dp2910-s9-2',
  E'dp2911-p10-2',
  E'dp2911-p12-2',
  E'dp2911-p2-2',
  E'dp2911-p3-2',
  E'dp2911-p4-2',
  E'dp2911-p5-2',
  E'dp2911-p6-2',
  E'dp2911-p7-2',
  E'dp2911-p8-2',
  E'dp2911-p9-2',
  E'dp2911-s10-2',
  E'dp2911-s12-2',
  E'dp2911-s12-2-sr',
  E'dp2911-s2-2',
  E'dp2911-s3-2',
  E'dp2911-s4-2',
  E'dp2911-s4-2-sr',
  E'dp2911-s5-2',
  E'dp2911-s6-2',
  E'dp2911-s7-2',
  E'dp2911-s8-2',
  E'dp2911-s9-2',
  E'dp2912-p10',
  E'dp2912-p10-2',
  E'dp2912-p10b',
  E'dp2912-p12',
  E'dp2912-p12-2',
  E'dp2912-p16',
  E'dp2912-p17',
  E'dp2912-p2',
  E'dp2912-p2-2',
  E'dp2912-p20',
  E'dp2912-p24',
  E'dp2912-p26',
  E'dp2912-p3',
  E'dp2912-p3-2',
  E'dp2912-p35',
  E'dp2912-p4',
  E'dp2912-p4-2',
  E'dp2912-p5-2',
  E'dp2912-p6-2',
  E'dp2912-p7',
  E'dp2912-p7-2',
  E'dp2912-p7-5',
  E'dp2912-p8',
  E'dp2912-p8-2',
  E'dp2912-p9',
  E'dp2912-p9-2',
  E'dp2912-s10',
  E'dp2912-s10-2',
  E'dp2912-s10b',
  E'dp2912-s12',
  E'dp2912-s12-2',
  E'dp2912-s16',
  E'dp2912-s17',
  E'dp2912-s2',
  E'dp2912-s2-2',
  E'dp2912-s20',
  E'dp2912-s24',
  E'dp2912-s26',
  E'dp2912-s3',
  E'dp2912-s3-2',
  E'dp2912-s35',
  E'dp2912-s4',
  E'dp2912-s4-2',
  E'dp2912-s4-2-1',
  E'dp2912-s5-2',
  E'dp2912-s6-2',
  E'dp2912-s7',
  E'dp2912-s7-2',
  E'dp2912-s7-5',
  E'dp2912-s8',
  E'dp2912-s8-2',
  E'dp2912-s9',
  E'dp2912-s9-2',
  E'dp2913-p10',
  E'dp2913-p10-2',
  E'dp2913-p10b',
  E'dp2913-p12',
  E'dp2913-p12-2',
  E'dp2913-p16',
  E'dp2913-p17',
  E'dp2913-p2',
  E'dp2913-p2-2',
  E'dp2913-p20',
  E'dp2913-p24',
  E'dp2913-p26',
  E'dp2913-p3',
  E'dp2913-p3-2',
  E'dp2913-p35',
  E'dp2913-p4',
  E'dp2913-p4-2',
  E'dp2913-p5-2',
  E'dp2913-p6-2',
  E'dp2913-p7',
  E'dp2913-p7-2',
  E'dp2913-p8',
  E'dp2913-p8-2',
  E'dp2913-p9',
  E'dp2913-p9-2',
  E'dp2913-s10',
  E'dp2913-s10-2',
  E'dp2913-s10b',
  E'dp2913-s12',
  E'dp2913-s12-2',
  E'dp2913-s16',
  E'dp2913-s17',
  E'dp2913-s2',
  E'dp2913-s2-2',
  E'dp2913-s20',
  E'dp2913-s24',
  E'dp2913-s26',
  E'dp2913-s3',
  E'dp2913-s3-2',
  E'dp2913-s35',
  E'dp2913-s4',
  E'dp2913-s4-2',
  E'dp2913-s5-2',
  E'dp2913-s6-2',
  E'dp2913-s7',
  E'dp2913-s7-2',
  E'dp2913-s8',
  E'dp2913-s8-2',
  E'dp2913-s9',
  E'dp2913-s9-2',
  E'dp2914-p10',
  E'dp2914-p10-2',
  E'dp2914-p10b',
  E'dp2914-p12',
  E'dp2914-p12-2',
  E'dp2914-p16',
  E'dp2914-p17',
  E'dp2914-p2',
  E'dp2914-p2-2',
  E'dp2914-p20',
  E'dp2914-p24',
  E'dp2914-p26',
  E'dp2914-p3',
  E'dp2914-p3-2',
  E'dp2914-p35',
  E'dp2914-p4',
  E'dp2914-p4-2',
  E'dp2914-p5-2',
  E'dp2914-p6-2',
  E'dp2914-p7',
  E'dp2914-p7-2',
  E'dp2914-p8',
  E'dp2914-p8-2',
  E'dp2914-p9',
  E'dp2914-p9-2',
  E'dp2914-s10',
  E'dp2914-s10-2',
  E'dp2914-s10b',
  E'dp2914-s12',
  E'dp2914-s12-2',
  E'dp2914-s16',
  E'dp2914-s17',
  E'dp2914-s2',
  E'dp2914-s2-2',
  E'dp2914-s20',
  E'dp2914-s24',
  E'dp2914-s26',
  E'dp2914-s3',
  E'dp2914-s3-2',
  E'dp2914-s35',
  E'dp2914-s4',
  E'dp2914-s4-2',
  E'dp2914-s4-bk',
  E'dp2914-s5-2',
  E'dp2914-s6-2',
  E'dp2914-s7',
  E'dp2914-s7-2',
  E'dp2914-s8',
  E'dp2914-s8-2',
  E'dp2914-s8b',
  E'dp2914-s9',
  E'dp2914-s9-2',
  E'dp2916-p10-2',
  E'dp2916-p12-2',
  E'dp2916-p2-2',
  E'dp2916-p3-2',
  E'dp2916-p4-2',
  E'dp2916-p4-2-1',
  E'dp2916-p5-2',
  E'dp2916-p6-2',
  E'dp2916-p7-2',
  E'dp2916-p8-2',
  E'dp2916-p9-2',
  E'dp2916-s10-2',
  E'dp2916-s12-2',
  E'dp2916-s2-2',
  E'dp2916-s3-2',
  E'dp2916-s4-2',
  E'dp2916-s5-2',
  E'dp2916-s6-2',
  E'dp2916-s7-2',
  E'dp2916-s8-2',
  E'dp2916-s9-2',
  E'ds16j10z',
  E'ds16j2z',
  E'ds16j2z-1',
  E'ds16j3z',
  E'ds16j4z',
  E'ds16j4z-1',
  E'ds16j5z',
  E'ds16j5z-1',
  E'ds16j7z',
  E'ds16j7z-1',
  E'ds16j9z',
  E'ds16j9z-1',
  E'ds16k10z',
  E'ds16k2z',
  E'ds16k3z',
  E'ds16k4z',
  E'ds16k4zm',
  E'ds16k5z',
  E'ds16k7z',
  E'ds16k9z',
  E'ds20j12z',
  E'ds20j15z',
  E'ds20j2z',
  E'ds20j3z',
  E'ds20j4z',
  E'ds20j5z',
  E'ds20j6z',
  E'ds20j7z',
  E'ds20j8z',
  E'ds20j9z',
  E'ds20k12z',
  E'ds20k15z',
  E'ds20k15zm',
  E'ds20k2z',
  E'ds20k3z',
  E'ds20k4z',
  E'ds20k5z',
  E'ds20k6z',
  E'ds20k7z',
  E'ds20k8z',
  E'ds20k9z',
  E'ds24j10z',
  E'ds24j12z',
  E'ds24j19z',
  E'ds24j2z',
  E'ds24j3z',
  E'ds24j4z',
  E'ds24j9z',
  E'ds24k10z',
  E'ds24k12z',
  E'ds24k19z',
  E'ds24k2z',
  E'ds24k3z',
  E'ds24k4z',
  E'ds24k9z',
  E'ds28j10z',
  E'ds28j12z',
  E'ds28j16z',
  E'ds28j17z',
  E'ds28j20z',
  E'ds28j24z',
  E'ds28j26z',
  E'ds28j2z',
  E'ds28j3z',
  E'ds28j4z',
  E'ds28j7z',
  E'ds28j8z',
  E'ds28j9z',
  E'ds28k10z',
  E'ds28k12z',
  E'ds28k16z',
  E'ds28k17z',
  E'ds28k20z',
  E'ds28k24z',
  E'ds28k26z',
  E'ds28k2z',
  E'ds28k3z',
  E'ds28k4z',
  E'ds28k7z',
  E'ds28k8z',
  E'ds28k9z',
  E'df10j212',
  E'df10k212',
  E'df10k312',
  E'df12j212',
  E'df12j312',
  E'df12j313',
  E'df12j412',
  E'df12j413',
  E'df12j415',
  E'df12j512',
  E'df12j513',
  E'df12j612',
  E'df12j613',
  E'df12j712',
  E'df12j713',
  E'df12j912',
  E'df12j913',
  E'df12k212',
  E'df12k213',
  E'df12k312',
  E'df12k313',
  E'df12k412',
  E'df12k413',
  E'df12k512',
  E'df12k513',
  E'df12k612',
  E'df12k613',
  E'df12k712',
  E'df12k713',
  E'df12k912',
  E'df12k913',
  E'df16j412',
  E'df16k1012',
  E'df16k1013',
  E'df16k213',
  E'df16k2b13',
  E'df16k313',
  E'df16k3b13',
  E'df16k412',
  E'df16k412-a',
  E'df16k413',
  E'df16k413-a',
  E'df16k513',
  E'df16k712',
  E'df16k713',
  E'df16k912',
  E'df16k913',
  E'df20j1212',
  E'df20j1213',
  E'df20j513',
  E'df20k1212',
  E'df20k1213',
  E'df20k1512',
  E'df20k312',
  E'df20k412',
  E'df20k413',
  E'df20k512',
  E'df20k513',
  E'df20k612',
  E'df28j1812',
  E'df28j1813',
  E'df28j412',
  E'df28j413',
  E'df28k1812',
  E'df28k1813',
  E'df28k2413',
  E'df28k412',
  E'df28k413',
  E'df8j412',
  E'lp12-s0413-03-401',
  E'lp12-s0813-03-401',
  E'lp16-s0912-03-101'
    ) and id not in (
'831e73c4-73b8-5ac5-9a4f-722d5c4718cf'::uuid,
  'c20e9b64-e128-5010-a912-f2b143346e7c'::uuid,
  'f9db584e-0e47-5019-977c-54276951fa57'::uuid,
  '76e1888a-5ef7-5b3c-bee5-813233c6a201'::uuid,
  '3da78763-7c29-52b8-b1a8-95828b34d313'::uuid,
  '9abde6df-db80-579a-9dfd-f8345523d509'::uuid,
  '3891412b-5f1f-5cfe-bebb-f0f91002f360'::uuid,
  'a389cdb3-c2b8-5fea-88c3-85d64b902a40'::uuid,
  '761c86c5-8720-558e-a3e8-e355bac9e418'::uuid,
  'fbecaeb5-7992-5385-b115-6e2ad959aec8'::uuid,
  'e807c3f1-7a7c-550c-b840-3cecb20dc024'::uuid,
  'c7b4567c-5564-57bb-bf83-d70daa8e9bf4'::uuid,
  'c735b747-6359-5259-b612-d0b21fbcdbc8'::uuid,
  '2ce0ce94-c9c7-5894-abec-3e2a3aa28abf'::uuid,
  '643d422d-4b67-5c6a-9772-12ab701c5b77'::uuid,
  '0161205f-1eff-5338-a78d-0bafb309765c'::uuid,
  'f5784819-ba5c-5b45-8c40-cface64fe61f'::uuid,
  '58dbb95e-8468-54c0-9c61-3a6f0a7d6ad7'::uuid,
  '109d69d3-beb8-5cc5-bdef-75898d88a915'::uuid,
  'd7ae4c7d-a028-53cb-aa66-62b79310c0f8'::uuid,
  'fadbc8b2-265e-515c-8d65-eaca800bb00e'::uuid,
  'b2217e69-dadf-5dd2-92b0-c4eff690ddc9'::uuid,
  '83c3f703-0a1f-509f-845f-215d759d881d'::uuid,
  'e5402fe3-4602-585c-aa1d-406b6b896cac'::uuid,
  '8c9a8d57-8ce8-56c3-b698-81d04ae4af92'::uuid,
  'ad2fbd8d-3098-5861-819f-56c3522b0aac'::uuid,
  '78f964b1-1a05-5492-abbf-7774c7c1a19d'::uuid,
  '27ce773c-c8f8-5c6c-9e76-36e064b1e952'::uuid,
  'd8d7f6ee-ac45-5df1-a039-3b55e58c58fd'::uuid,
  '204a08e9-7e7f-5276-a3b0-546b69ebe83e'::uuid,
  '27eb9d92-0935-51d6-8360-07459ce7072a'::uuid,
  'ddc06dcf-5009-5b8b-8e17-f9fb1cb08525'::uuid,
  '25f47033-3127-5140-8bcf-498f652327b8'::uuid,
  '634ae44d-b37f-5a20-a3a0-458f6db9642d'::uuid,
  '36cb71a5-d804-5fdf-84a8-66096df2c5aa'::uuid,
  'ca04a96a-f4bd-5c38-ac17-413fec9d048c'::uuid,
  'fbe89b18-408b-5e45-9b4d-070b8ceecb13'::uuid,
  '89ba7df0-7362-5124-b9fd-6d40339525fd'::uuid,
  '93f4304b-25d2-5a46-bac0-e882625630dc'::uuid,
  '773e3fd5-39cc-59bc-aa9b-217884def9f7'::uuid,
  'e1fa888b-8f51-598b-8e34-9637ee2b2c2f'::uuid,
  '9cd874f4-5b95-56a5-aaff-4e5017b2dd3e'::uuid,
  '4f4c2a38-e679-501a-a97b-8e5047dd1fcc'::uuid,
  '3ff1399a-be69-5f92-9c53-2c69214339de'::uuid,
  '75112277-946f-5d22-8e73-3143a4ccd1ce'::uuid,
  '586db49a-4d37-5cb8-85a8-8af5c1c56c2b'::uuid,
  '7443781c-7eef-569b-a4b5-3197db815641'::uuid,
  '32463ff1-ecab-5b62-a597-fe5758e124f0'::uuid,
  'c569505c-165e-5b30-b39f-fecfaea38d5a'::uuid,
  '5d77392b-b36f-5b16-a1f7-2cd4fd23a383'::uuid,
  'f4ab065c-3914-5dc4-89d0-dd94a7d6f28c'::uuid,
  '8c4b7abf-5457-5db9-863d-53e701b2b484'::uuid,
  '4172666f-e7d0-575a-abe9-07ca58286ad7'::uuid,
  'c745980c-a880-55a6-9bf6-bef72a6ebc2c'::uuid,
  '525621bb-b98a-5f6d-a7f0-293e9916357c'::uuid,
  'f0946157-e8a6-5c8a-8f09-a63253cca6c8'::uuid,
  '7209cfb2-fa48-5bc2-89f7-c8f3fd071501'::uuid,
  '3cf7dad7-e0e8-5abc-b69d-724df61d82e3'::uuid,
  '183a851a-07fe-5c3c-8fca-d522d33ba659'::uuid,
  'eb897641-ee38-535b-b3f3-90a2eba6ae41'::uuid,
  '357f6611-3c18-53fe-8ebf-8bcbe9f9a63a'::uuid,
  'c9ea3782-0c64-50ad-8529-64472c14bca4'::uuid,
  '544db167-456f-59d3-b991-855c6d37d6f9'::uuid,
  'c0a95ba6-1386-5793-8406-f807a74fd4f1'::uuid,
  '8b0456e3-868f-5e35-8bfb-2538fab1d24a'::uuid,
  '975c09f3-0dd0-5349-80e2-ee10faaf3fb3'::uuid,
  '8c50f6f9-ad85-596b-9af2-67f3e5e98d90'::uuid,
  '169420de-fa0e-54bc-8e23-386dfb9b5ddc'::uuid,
  '31a606f1-5565-533d-aa29-5d3b3505f403'::uuid,
  'e431aa22-b2b6-518e-b3e9-560fa129b338'::uuid,
  'c830fb1d-ddee-5747-bd3b-9a4bbd101dd9'::uuid,
  '24fb8b31-f63d-5f9d-95cd-54b7472b0501'::uuid,
  '24c81676-3e56-5362-bb2e-3347361f6371'::uuid,
  '7e23c4e7-4386-5bbc-9f8b-2e1227d00de0'::uuid,
  'b8713f67-e0fa-5602-bf8c-b374002c5298'::uuid,
  'e84284f6-d041-56cb-8ad0-746f7d695360'::uuid,
  '475ed0da-ebdf-53b3-9b83-b016e2c084a9'::uuid,
  '55cca473-dff0-5e28-a2e2-74080b500a23'::uuid,
  'a13ba841-95ae-5f28-afa9-39b57a35bd6a'::uuid,
  'eccf839b-393e-58e7-8614-80ba5290664b'::uuid,
  'e41ba013-7e4c-5a13-a37d-786e0b829db5'::uuid,
  'a51cfa90-7634-5880-8ace-da2990861d46'::uuid,
  'd951c8a1-88b2-504f-9530-1b69c4c0ed43'::uuid,
  'd81e207f-82e6-5af2-9dec-3cee6ffeec7f'::uuid,
  '18a07aa3-5f63-55a1-8de9-8a4005360280'::uuid,
  'cf85d844-cc0f-5bb6-9cb4-618b7a441adc'::uuid,
  '0d38b8e9-35cb-50c7-b40b-9d6e94a53cde'::uuid,
  'ee324366-1a9e-5cf0-b735-d5e7c933add5'::uuid,
  '3ff3921f-234e-5007-82b5-26c89c443759'::uuid,
  '62e54e9b-d07b-5a56-89ba-444a8c164581'::uuid,
  'bbb30ad6-fa92-5856-a538-2ba407733fb9'::uuid,
  '2c1c1ffa-d199-5031-996b-abd47f040586'::uuid,
  '8eb3d4d0-4ee0-595f-9b01-d68b3eb6da06'::uuid,
  'f5e26d34-a69d-5c57-bf1b-a01d389d1d93'::uuid,
  '5e9cc5bc-7c3f-5e88-aa85-a2ead93f8b8f'::uuid,
  '0b74c0da-aaaa-582b-a15e-ad1a38cfd24f'::uuid,
  'df478106-2028-5a47-a804-bc7f75d7ff2e'::uuid,
  '24922b48-1d23-5a39-bc64-ec2cbcbeeba6'::uuid,
  '17f33eba-a999-5436-b16c-890070a9d5a9'::uuid,
  '4ae77b19-d545-5386-968e-4d045c60fd66'::uuid,
  '808d58c8-e8b0-524b-821f-6ad01dd7cc6e'::uuid,
  'cad56dae-1161-5813-a23d-8fd0c516db73'::uuid,
  '51c99d5f-c636-5e63-ad8e-a8072e965909'::uuid,
  'a00a36df-a200-52fc-a724-3dcff9b27088'::uuid,
  '7b9f50ec-be39-5696-b9aa-c6c803ceefbc'::uuid,
  '3a358f69-4315-52c2-beed-c759b7c6be71'::uuid,
  'ef3e5c0b-f6f7-5d95-aa6f-b9eeb8dd44c4'::uuid,
  'a7b2ccd3-6e72-5c13-b99f-e3539957b42a'::uuid,
  'a0bbaccd-088c-538a-877e-88cc37d39f5c'::uuid,
  '1edd7bdc-a8d5-5471-ad00-0acb013c29bf'::uuid,
  '57e06f3a-63c4-5fb9-b9a4-3e79f6e12fb2'::uuid,
  '55be9836-6000-5c97-b25a-bcb62f804c29'::uuid,
  '711b3609-2058-585d-b054-669d01421036'::uuid,
  'f2f542ac-3abe-54cb-84c3-8c4c8088fa52'::uuid,
  'dd6ca748-dab9-5366-9204-7841668d653b'::uuid,
  'dc96b3e2-80c9-5876-87ac-0d78a834173f'::uuid,
  '972dc818-2443-5d8b-8419-fe2d85c29b0a'::uuid,
  '314ab4fe-fd49-550c-be71-f674bf4e2a6d'::uuid,
  '41ed93a8-d817-5e43-a891-9f03c26aba7a'::uuid,
  'aaebf018-38f8-57d4-91af-6e86d5b08ece'::uuid,
  '48355b8e-77fb-5676-8dee-8768113953c7'::uuid,
  '98b6f5ff-7787-5679-862e-cefcf56472d9'::uuid,
  'aa1c7a3a-b295-5e82-a5e0-0cbcefd1b64b'::uuid,
  '969fc5df-934f-5390-8a1b-0e2ca31e16d2'::uuid,
  'e31ed1c8-149d-5734-8dec-2c3994730ca5'::uuid,
  '58c96407-c946-525d-a441-fec4bd0526cd'::uuid,
  '807a3b6b-7a3d-5c6d-8bc1-26123d950be6'::uuid,
  'a5eb614c-96f1-5d62-87ad-5536d84e0297'::uuid,
  'c31286f8-7508-50f7-a195-63db17436db1'::uuid,
  '521a2560-1bc5-50d7-bc51-8aaf2125ff65'::uuid,
  '462dc1cd-0ffc-5d3f-afd1-a6a8fb2cbcf0'::uuid,
  '65d3cd85-e4a2-5a25-b2c4-fa14e12d2010'::uuid,
  '0bf3548a-456c-538c-bd51-caee6aeb392e'::uuid,
  '3208c323-4504-59d9-a458-c373c251f589'::uuid,
  'a567e0d5-2f8c-5797-9318-54d2b02f0c29'::uuid,
  '691ec45b-bbaa-522d-9203-c757948c9579'::uuid,
  'e752f3cb-8464-566f-a0d1-18ee1642d693'::uuid,
  '911db1fd-5037-506d-9d29-f6b073e5fe80'::uuid,
  '3bca9401-65a6-5e6f-b553-7195e865e3ee'::uuid,
  'c515c985-525f-5d81-82ea-c2e8d034163c'::uuid,
  'ebf17c2e-cfa2-55d5-b722-b34553078cea'::uuid,
  'ea494f0a-0e4e-5281-b721-7edb66a16828'::uuid,
  'b4b4e8f4-c1ea-58b9-a47b-8396f1a4e2a6'::uuid,
  'e813e0ba-d816-5b68-8b7e-21ee8bfd9a70'::uuid,
  '3ac0c504-9339-5837-93a7-180d61a5b338'::uuid,
  '0db92a76-4c23-5e31-88f8-23bdc3481527'::uuid,
  '1572f173-479e-5b33-8215-9f1af42c232c'::uuid,
  'bca2995e-035f-5974-8790-59b1732a2018'::uuid,
  '0a50978f-52b2-5ebe-9891-ebfb0ae979aa'::uuid,
  '3a9986ae-4a4d-59a7-9b5b-0821f18ff306'::uuid,
  '471dc0fa-435c-5c0f-9d7d-8b1260388220'::uuid,
  'dd6eda6a-89bf-50f1-8cce-dcf006b0432e'::uuid,
  '9d1b8ae3-fc5a-5db8-b573-a7dbaa0d0a80'::uuid,
  '1b950020-60a9-5bbe-a4f6-6d28e8191be6'::uuid,
  'ee1e9272-ba52-57fb-8c8a-d801253e8363'::uuid,
  'dc8ac5de-a259-5adf-a7f3-17e290900b2c'::uuid,
  'ef643cfd-ddc2-5345-b253-ea18ff40d3eb'::uuid,
  'ea7f23b3-a63a-568a-aa20-fc062630abe1'::uuid,
  '7d226c4c-c707-5aad-8192-e47f9042ad4e'::uuid,
  '24180792-da0f-5484-8885-40e8d680aaf1'::uuid,
  'dc74a8cc-9620-5f13-849d-5bde99dae44c'::uuid,
  '8ee2a14a-df13-5852-b44d-aa28d16ba641'::uuid,
  '134e2773-bc9d-54b6-bf06-aef80b735c25'::uuid,
  'c9e39241-061f-53dd-a303-41bb0efbde54'::uuid,
  '01df22b1-e673-5aa2-9ca0-af86f7021ba0'::uuid,
  'ba193c57-cf7e-52ff-b0e9-27060616feb5'::uuid,
  'b529003c-d9c0-56f2-b2be-2444ef4fdfbd'::uuid,
  '8127ad2d-71f6-5812-aeab-1cfe03157c8a'::uuid,
  '406c9380-f615-5f8d-9efd-1bdf05ebce79'::uuid,
  '977fcec8-0c30-5d97-93de-27a5a374f622'::uuid,
  '3f875c4e-d7b2-5cfd-bbda-5d8f196246b4'::uuid,
  '4f07e253-5818-5da6-862e-a3d9dc088f8d'::uuid,
  '3d8e3e11-6022-597a-92b9-01bbac8c477f'::uuid,
  '1af3ab42-336e-5239-b1a4-0e65864cf7cf'::uuid,
  '81cc947c-3dc6-56df-bec0-fb8e8661164b'::uuid,
  '0c59ba7d-e2be-5530-b0b9-f0d902159b79'::uuid,
  '0856cd9a-b86b-5ef7-9716-cb5000516dd9'::uuid,
  '82a0a493-c678-5c18-835e-b6c40d3460e1'::uuid,
  '522f6eab-e06f-5e18-ac0b-4ed29df5cc01'::uuid,
  'f6c5b623-94a6-56b8-b34e-d3b49f487cc2'::uuid,
  '435ba479-19ca-5430-9d5e-63d0366c5f94'::uuid,
  '4dad45f7-8c43-51af-8186-8e6c4edd1e09'::uuid,
  '314ee13f-00d4-500f-b091-21c8266c0d97'::uuid,
  '88199e6e-401d-5f5e-b05f-b98e6db0d1c7'::uuid,
  '6316cec9-5785-51e3-8fde-12f45f599447'::uuid,
  'dce70a3b-8df0-5d10-a3cf-5c9988cb063f'::uuid,
  '9625abb0-758f-548b-9ce3-0fad3bf159c8'::uuid,
  'c7541456-61f9-5868-b23e-59d7297ca980'::uuid,
  '0c3aae6f-3ae2-5e55-8336-4d59b0044815'::uuid,
  '282fb253-b4f8-5295-b99c-4c5024a8b9ac'::uuid,
  'd3ee4b06-c4cf-5a5a-9c7c-fa82f314f9db'::uuid,
  '321dcf21-4641-5b2c-8b01-e54f9d6b9cd8'::uuid,
  '4dbcb141-c5f4-5f87-91bb-367f35f23f84'::uuid,
  '7a17266d-077d-564c-a547-f15537ffce93'::uuid,
  'efa53e5f-f93e-5135-b70a-a50e9f33e047'::uuid,
  '3e6a1ea3-e327-58e6-bb2c-34af18ff2bbd'::uuid,
  '2a24d9d6-8562-575f-9e41-8512d1e334bc'::uuid,
  'b8dda72c-d0cf-50d6-a9e8-c5dfd1be835f'::uuid,
  'db54b5ca-3939-5239-9982-9afe328e5d04'::uuid,
  '63482a2a-6756-5a39-9fcd-4fdeeee6a610'::uuid,
  '52e93c3a-7d2a-5a06-beba-c5e319ecb0bc'::uuid,
  'fcc68bdb-3a2d-5226-ab7f-6deabf1067a4'::uuid,
  '4673551c-a0a4-5395-906f-0e9148b98374'::uuid,
  '498010bd-dc68-584b-ae19-379ab6b5af42'::uuid,
  '81edb8d8-6294-54bf-b6ca-fd8582d0f384'::uuid,
  '001d3697-aa4f-5a40-938a-4f1f55717e8b'::uuid,
  '7d0c5e31-48da-5e60-afb4-860d58ecf6b7'::uuid,
  '09441d78-6b26-5303-8de7-549dc0faaa3c'::uuid,
  '9f41578c-bae5-5178-b3bf-863b4e572e21'::uuid,
  '9b3837dd-38b6-541f-bd4f-ef1d7400eef0'::uuid,
  '4ead9f26-ff30-5df5-96a4-141eeab08a90'::uuid,
  'e22564ad-8491-5a9c-8ff3-7827eaaa96fa'::uuid,
  '592d9da0-1d81-58a7-8f8f-de3c2f5f8eb9'::uuid,
  '217a8b7c-92d8-5ed2-9cd2-f5141dc79551'::uuid,
  'e4cdbe26-de7d-5887-a6f6-822adfa5a4cc'::uuid,
  '7e09f6c3-8a31-5caa-b01d-ec6b4becad8a'::uuid,
  'd3103b03-bbb0-5a91-a1f8-84c02fb48afd'::uuid,
  'd76e1259-a6ae-580a-bd95-b1b00017961f'::uuid,
  '851185f6-d6c1-5f39-ae32-0b1f315a5a10'::uuid,
  'd326ee1a-723e-5f0b-b909-1404abacc5b3'::uuid,
  'a584c622-62c5-54d6-a5b6-88e4dea33bc1'::uuid,
  '01a83422-baee-59ce-af8d-697489a7aa6b'::uuid,
  '88ffaafb-e389-56dc-8856-febf47b30ead'::uuid,
  'd3ffd454-dedb-5e75-adbe-2198817640c2'::uuid,
  '1dd683ce-4dff-51fa-8748-230b9d98ad17'::uuid,
  '55ced04d-4f6a-59ae-817f-3b8fa67475c7'::uuid,
  '9e212de9-40a8-552a-b423-d60a463e5f81'::uuid,
  'a1c49d4b-a7b6-5d92-9b1f-6ae23e0e0964'::uuid,
  'bd04ddfe-f259-5be6-a6a9-1bb1bed4988a'::uuid,
  'ddcb219c-71c9-5d2d-bcbd-a5e926c32446'::uuid,
  'dea5125d-c7f1-5990-9be6-8b5ac0456fe8'::uuid,
  '877b0197-3ec3-59c8-b102-1a35656445b2'::uuid,
  'f9ddd32f-5db6-5779-b6c0-c2d0c4ff26ab'::uuid,
  'f99b4c61-8272-52a6-ae23-9ee377e25b79'::uuid,
  '487e216a-a649-5933-9e13-4ebd1e01f133'::uuid,
  '6a318a93-dc53-5676-bb67-c412ec8f832e'::uuid,
  '798cbce7-4dac-518e-a36d-c9ae14cf2d4d'::uuid,
  'ec031c95-0803-518e-91e4-2c7f1091132b'::uuid,
  '5f70bb6b-7c66-588e-a594-d8058665b2ea'::uuid,
  '6c4ecc59-156c-5173-ab5b-9b5c37ce48e1'::uuid,
  '90b5b727-083c-5b20-a51a-de903b7e0fb4'::uuid,
  '27c5ab20-45ff-5559-926f-054985c1923d'::uuid,
  '28f05484-4f9f-5b31-ad7e-a5e0d050eb76'::uuid,
  '2da4189d-9263-54fe-9910-55c672ec2475'::uuid,
  '64670f2c-a819-533b-a58f-00e0e6e9075c'::uuid,
  'db05abdb-cb7f-53c9-98e7-82e4331cf808'::uuid,
  '1dc12c3b-0ec5-54f9-9697-54778338efbc'::uuid,
  '0ec5b140-207c-5b4a-af0f-1458f8969142'::uuid,
  '5f6458bf-5d07-52cc-be24-d1def106f698'::uuid,
  '3946ed54-6319-5f12-926d-8115cacc6595'::uuid,
  '9b7070f3-4594-545a-a660-09b9ac876b4c'::uuid,
  '5c998b91-7ae7-5a02-98a1-6442390d454e'::uuid,
  'fdcc9836-dd76-5f0d-9c33-ba0e93d0cd5b'::uuid,
  '62beae53-0be9-5ab5-b29f-a19513e26caa'::uuid,
  '9391acb3-946e-507f-a927-916607e94456'::uuid,
  'e147edd1-09ca-52fc-8a24-0e87dfd85a30'::uuid,
  '2ed0f5c8-ab86-55fa-a813-9006aa89f04d'::uuid,
  'bb603af3-0ed5-5bf0-91db-77646ab27ab0'::uuid,
  'e0435b2f-9e8c-56e3-be13-adbea1756f26'::uuid,
  'acb215e5-c16e-5e31-9344-c04f955ce5c4'::uuid,
  '057878c0-b392-5f0d-ac2d-292dbbc2c7d7'::uuid,
  '12d668f2-230f-5f14-8fe5-652979796a96'::uuid,
  '982eea88-53be-5e9f-bc9d-7789990ed2d8'::uuid,
  'be679010-d732-56f0-a147-750eddeac814'::uuid,
  'c3adbfa3-38f5-5512-af8e-07f06dc52ccf'::uuid,
  '5fce8d3d-513c-5340-9c7d-786decd1a24e'::uuid,
  '1070bfb5-da73-5c1c-a267-688a20a50e6a'::uuid,
  '62a44fbb-d075-5d04-ad13-c2c915724c16'::uuid,
  '48fdfc4f-3b2e-5875-9f85-932c6add37c8'::uuid,
  '43faf06b-7ef4-5457-b39e-6b5b9866c925'::uuid,
  '96358ebe-434a-5f47-9c4d-dd4699b87a86'::uuid,
  '0f24d6ae-9303-52c8-bdcd-4002a1a9fc28'::uuid,
  'ac4326e3-a706-50f1-ab34-17ceb4215334'::uuid,
  '1181de6c-2c27-5675-9b80-495392d4a8ef'::uuid,
  '3d8fab5b-6099-597c-9676-9664d763c6a2'::uuid,
  '5033baf3-0aed-5e8d-83cb-f9cbe4ece262'::uuid,
  'd6e55bd2-ca94-52df-aad8-8a5b711d2a00'::uuid,
  '0d693b96-abe0-56be-9cab-fd9e4c91db02'::uuid,
  'c8dd1e2f-b241-52f9-ace3-6ec4d5cda7e6'::uuid,
  'f8627727-c6bf-5246-8749-6135f30be601'::uuid,
  'abbed649-02e6-53d4-bef5-ae68efdeb16c'::uuid,
  '74c86d65-a5a4-5719-b215-938385a047f9'::uuid,
  'ad70f776-e684-5cef-957d-f611707516a9'::uuid,
  'af076e88-37fb-5482-a230-54713043b10e'::uuid,
  'c5139bf7-ed5b-57c5-8381-1b242956d6d7'::uuid,
  '63004405-719f-51c0-a363-ec9781c99e6f'::uuid,
  'd035e59c-5d19-52d3-aa86-c0f078440e90'::uuid,
  '128e6364-86fe-5608-80c5-b24e37d0cbf9'::uuid,
  'c9c5c517-7d77-5263-9d22-f7acfc9fb93b'::uuid,
  '5a906dfb-704f-58e6-a84d-5f3dce212db2'::uuid,
  '6121898b-5ffa-596a-990e-69b70f02d6c2'::uuid,
  '4d3339bb-3b07-5bdd-9d35-9cf537eeec8d'::uuid,
  '203f2fd1-7f2d-53c8-8b86-9612a396388d'::uuid,
  '56c7167f-f9ad-542f-a5e4-d71c48b38cbd'::uuid,
  'f20f8d89-7f23-5322-bacd-e8d9c8d949c4'::uuid,
  '0ed18862-72a5-5d51-aeee-c8c38f67a9fb'::uuid,
  '546fdb40-eb45-56d4-8c22-62ed39f8f760'::uuid,
  '2b73ee63-18d4-5896-96df-2045b7d929c5'::uuid,
  '3dd2fb57-14c7-5ad9-a540-0b78a013af36'::uuid,
  '9f0ed957-9f25-561a-af45-a571c7971d2b'::uuid,
  '9f499d63-eefa-5ca4-b193-c675910e8715'::uuid,
  '0a3f7f34-f04f-5706-95a5-b3bf1545f18f'::uuid,
  '30cca868-1114-5a4a-851e-6edce78d7586'::uuid,
  '00b92980-204a-588f-8186-b6c36366cea5'::uuid,
  'c0f1c70f-d8fb-5961-824b-1aba853d9a53'::uuid,
  '4ed5d956-e658-55f3-a799-1dc60f4d540b'::uuid,
  '14a348eb-732b-54b6-95cf-e2c4440131ae'::uuid,
  '5db565fe-2650-52fb-af4e-4d21cc4ba2ad'::uuid,
  '7ecfb0ce-2acc-5620-8874-9ef41122cb0d'::uuid,
  '3ba5944f-7381-5e21-a2de-e62f5c449964'::uuid,
  '21932c35-4ffd-51e8-a69b-6291e6db0cdb'::uuid,
  'deb01234-8ae7-5d51-9a57-31f706bd6030'::uuid,
  '256f3a8d-a464-5b74-8b91-0b6bdc1a412d'::uuid,
  'd9e63a06-e959-5ef1-a8b4-02c7e9f800bc'::uuid,
  '47599e70-ea1b-5e96-9ba5-cad8e6f0b510'::uuid,
  'a8198698-c69f-597c-a0d3-83e082622855'::uuid,
  '36c95514-cdf7-5028-97d0-8aada2a0e610'::uuid,
  'bced3502-ccd1-526b-83b7-317a5f830935'::uuid,
  '1aad5307-3148-57b4-893a-80cbeb0c5f10'::uuid,
  'd2dc4aac-0597-5686-a87c-feac7b87d94b'::uuid,
  'd6ac0106-e190-58cf-a889-28f60544db6c'::uuid,
  '6914c7d2-e3d6-584b-b696-bb09e70e5b55'::uuid,
  'fb3136f1-5df3-5480-b74c-aaf3449d4c7c'::uuid,
  '5d5f04b4-01c5-59f6-8d5c-793b9d9ab6a2'::uuid,
  '31cf2995-7a5b-5050-9fba-bd32839d4f4e'::uuid,
  'e49e724f-e20b-5c3d-b0f7-89fdc5925a92'::uuid,
  'bf12b06c-5673-5e29-abed-af07753702e6'::uuid,
  '84254321-9720-5b11-b6a2-71c1fe39b12a'::uuid,
  '9adb85b4-a307-59b1-9802-acf5b802b46c'::uuid,
  '8e07de6a-3254-5791-a1bb-28f4b0af4a61'::uuid,
  '38f5a69b-36d6-529c-91b7-2d1f6388a1fd'::uuid,
  '821aca06-b06a-564c-bdb3-b742da4a3651'::uuid,
  'bd5f8072-a459-5580-b5a5-7388c7663d33'::uuid,
  '3d57fb15-6b91-5792-859e-c8ccb685f6e4'::uuid,
  '2d8715a7-a63d-5853-bb80-064e4f306bf8'::uuid,
  'a5001405-99f5-5f83-8139-d3b65cf59af5'::uuid,
  'aeb616ab-4880-5014-a364-323f0613f665'::uuid,
  '05a4fce6-39e4-5411-84aa-b6e85fb2ba8b'::uuid,
  '9ec64e4a-6053-5fa2-9a59-dcb48aea1ae2'::uuid,
  'aa2ebfcb-8446-5f6d-b322-e8dde7e39b00'::uuid,
  'a46a83bf-040c-5398-a8b1-a7b1b15ffa5d'::uuid,
  '1ce07e4d-b2a4-55a9-9fc4-9560f7a6e638'::uuid,
  'bf6bf6c9-6bed-515f-998f-47be7110b055'::uuid,
  '7fcbac31-0c5c-5447-8e19-48ebedbb17f1'::uuid,
  'd1aef781-fbcb-50c9-bec0-9e7c34f118cb'::uuid,
  '79a8b945-544a-5952-a069-2e59ba2cb18e'::uuid,
  'b1de3195-a098-52b6-87fd-24fef67528f8'::uuid,
  'a189b4c0-6186-5811-af83-639c71909593'::uuid,
  '4322fea8-3ef5-589a-9662-1c6cb1adf23a'::uuid,
  'cfd6b6cc-ae39-5efe-b2aa-89184ff5f665'::uuid,
  '89729fbc-aad8-5ddc-8119-f9bae5015a4e'::uuid,
  '983842e4-6447-5b4f-a7df-19b6a1f0e0ba'::uuid,
  'ef6dc698-3658-518a-800c-c25c3286a447'::uuid,
  'f67c9fab-4488-5ffb-85e1-a08980cf4540'::uuid,
  '48bf39f5-5baa-54bf-ada7-7ebda61cb912'::uuid,
  '4046033b-1453-5494-8f6c-676105641c6b'::uuid,
  '7c9cc457-fb81-54fa-8078-d435598513ac'::uuid,
  'd4840772-cd00-5072-ac33-94b34260f81d'::uuid,
  'f4a7d7fc-ff48-575e-b863-408c16aade93'::uuid,
  '8b2fada6-1273-5d34-95be-5b1eea72983b'::uuid,
  'a4bcb76a-3174-5753-a335-017caeece5cf'::uuid,
  '7f5cd0b0-b300-5f05-87b3-83bde282de5b'::uuid,
  'fadea376-abb4-56b5-b024-6d3097aea392'::uuid,
  '60c42590-11cb-55d2-8fb0-695ba594ebe6'::uuid,
  'a9ade2bd-eefd-5e8f-8ba7-67b1a5872b56'::uuid,
  'd00bcf24-0544-5c1e-be46-d39d381ead78'::uuid,
  '6a298c62-eedf-54a3-86b3-3efbdba44752'::uuid,
  'cf82b0fb-6cb2-53df-9322-2a9dab6ce642'::uuid,
  '02892181-b137-59b7-a332-f2c632b124d3'::uuid,
  'e8362adc-73d2-530b-a8ac-3eceae4d5829'::uuid,
  'f2fb46d9-80c6-5ad6-8d4f-194ed648b3dc'::uuid,
  '248c8cfe-120a-5999-b885-61f3be65c7ca'::uuid,
  '2f10a618-2513-5522-a3e6-bdd2c9fa5c91'::uuid,
  '56098920-4c08-5cee-89e7-734b86e96f2b'::uuid,
  '49866ff6-177e-5bfc-89fc-ee92b35dd350'::uuid,
  '4fe3bdfc-039e-5c23-ae7b-674c282354d5'::uuid,
  '637fec9c-2f59-545e-8b97-0aca0a6b5e7b'::uuid,
  '46d4802d-dddc-585b-bb6c-68dd94721127'::uuid,
  '87ea6942-46a0-504f-86ce-7d5699189857'::uuid,
  '59570214-1201-507f-95fe-eb5c2e8e82bd'::uuid,
  'fa3c5588-5c55-5d1a-985c-d9c070b0a547'::uuid,
  '7ea7fad3-12cb-5844-815a-13967fa689d2'::uuid,
  '302fe1a5-d2ce-59b1-bc2b-3388a1fb2703'::uuid,
  '3111f8e3-bbcc-5e1f-90f5-1b9cb9ad904a'::uuid,
  '52f42f95-ab43-5780-abb5-837901f97fee'::uuid,
  '8d82b29e-5861-5111-b79a-e55e62e88dc9'::uuid,
  '64216e3b-6908-55d8-9ddc-494a7b61a846'::uuid,
  'dedf3495-4b9e-5008-853c-0cccc0302d46'::uuid,
  '2bafdb1e-5f8a-5844-bde4-949446dab350'::uuid,
  '3bd1f3f5-651b-5028-8ea2-4909cfa53df7'::uuid,
  'bdf22ea6-5e9e-5238-83b3-023e3331f91e'::uuid,
  'f42e7ab3-e803-5a72-b652-82e7c4c0e6a1'::uuid,
  '98cd6c7d-42ae-55a4-8ef4-cbfa44f2a136'::uuid,
  'd08e2a66-8260-5185-981d-965e14f4af3d'::uuid,
  'be9e2e6b-1303-5ad9-958a-e73307349068'::uuid,
  '0d54eb17-fb23-5bcd-9153-93edc32c0b19'::uuid,
  'a7145d94-bb4a-55b7-8fad-1dfbf873368c'::uuid,
  '29345db9-fa8f-58f1-948d-968b036672cf'::uuid,
  '14d06f98-f38a-575c-ac4b-ead9a86ec9f7'::uuid,
  '70b70e29-7d78-501c-bd99-10e8e58c78a7'::uuid,
  '9baac2b7-fbf3-5048-836a-1ce849c3e940'::uuid,
  'fb47a7ef-1013-5a22-9f3e-b9dd50219c95'::uuid,
  '815f4c78-2b97-5e67-9882-7a2d843bed67'::uuid,
  'e8570e6e-5220-574e-a597-f0636c662c09'::uuid,
  '6a6a0731-2739-54e8-a3d4-85e565113a74'::uuid,
  'f01ead2b-fad6-5eb5-8d9c-cdfc12fcee88'::uuid,
  '0ffc6c03-3fc8-557b-b431-d7c5e9829ad8'::uuid,
  'bb7db6bb-5a27-5767-bb48-6a463492ff33'::uuid,
  'bdd0fb6f-64da-571c-be8e-b16b2de12ae3'::uuid,
  '17da6aa3-e927-5688-9015-7abfd79ce009'::uuid,
  '8395fb78-daa0-5cec-870e-5b344733d272'::uuid,
  '402f9d14-406a-5b81-8b24-ba72cf7eae8b'::uuid,
  '31110c50-b13e-575a-865d-821fda7352c4'::uuid,
  '65fb2810-94ca-5c55-81c7-336322023b82'::uuid,
  'af730409-58a4-5f5f-ae54-1c5d6e9e325b'::uuid,
  '5caa526b-50c3-572e-b03c-d22946606f3f'::uuid,
  '5be96748-ab2a-52cc-abe1-4c4bf7b76c63'::uuid,
  '417c3a5f-92dc-5bf0-beff-46557be7329e'::uuid,
  'b9933281-f57b-575c-8d51-858c5f6edc0d'::uuid,
  '0752667c-6b77-5251-9dbd-68d39b9ad3f4'::uuid,
  '2f74cf97-22c0-5b00-b1b7-466628f0b68a'::uuid,
  'e26c58e8-b8e6-5dfd-981b-fd752365f1dd'::uuid,
  '1a66a2a3-877a-583f-aabc-9c5f5933f9d3'::uuid,
  'c949f3bb-387f-509c-ba84-566c36278f78'::uuid,
  'e86c1d58-951c-5715-ade7-7c5a2e81ddc3'::uuid,
  '59ee16d3-6b4c-543e-a9bb-f1a9ba356f81'::uuid,
  'fa53727d-f649-570f-baf1-3f9e74f2a33b'::uuid,
  '167f9a35-7e78-5d1e-9399-e865ce988ae4'::uuid,
  '60185581-65de-55d0-964e-1530839401b5'::uuid,
  '720f5bc5-6779-58fa-a5e9-857cc11fca47'::uuid,
  '916df6ee-ca0f-5c99-9a47-701ac6cb7412'::uuid,
  '263b8905-a393-5910-9ff8-778102b8af26'::uuid,
  'bb97d35c-373c-599c-bcbc-798573f132d8'::uuid,
  'cb757b16-01b2-52f5-8d5a-7649e2e0c94d'::uuid,
  'b2584cf9-3c0a-5db0-b4e1-b135edb3be79'::uuid,
  'bea765cb-ce8d-5b79-8fd8-fbd13a5892ea'::uuid,
  '9bea829d-fbee-5f59-b4d3-f63afb75ecb6'::uuid,
  '771ef68e-f23f-5fdb-a0ad-e25d3ae2c53e'::uuid,
  '111cf67e-a14c-522d-931f-d779d9194eea'::uuid,
  '1872d9a6-0927-589c-9a40-a75cc3d10d2e'::uuid,
  '645a2f6d-9d85-50ed-9955-581a80d63c42'::uuid,
  '94448b30-c7db-518a-a565-fa7f008b5870'::uuid,
  'd00a9ea0-8ac1-51ed-9473-97bdf7ec6574'::uuid,
  '5ff21862-f0ed-5123-a33e-cc67a31ac984'::uuid,
  '85a8ab30-b242-534d-80c3-ff8f9ab0e14f'::uuid,
  'd6598701-a69f-5008-81cc-5ca072dc8566'::uuid,
  '581d45a4-e22b-543e-b254-47c5b770f6a4'::uuid,
  'dfd2da63-5eaf-5818-af98-7f56613b653b'::uuid,
  'a76178e4-d238-5722-88df-ed81af5c4786'::uuid,
  '48aa6cb9-077d-5e3d-9d4d-7116deb46d5e'::uuid,
  'd19094ac-4e9f-5d06-838f-094b857c68fa'::uuid,
  '7a33876f-de0c-5f24-8704-e88a5a0a0f1f'::uuid,
  '4a110112-9552-5d4a-bc2d-240af3a9880a'::uuid,
  'b1090e3a-1fa6-5d5e-bc8a-94357ccae807'::uuid,
  'f3eabf16-f4b3-51aa-8b93-3537a818f72e'::uuid,
  'b3150424-b811-5dba-aa19-ee681299ea85'::uuid,
  '0499bb3f-0fbc-5011-b3ba-48ca9d38b938'::uuid,
  'ecda94dd-0258-595b-ad2a-3adc84d21596'::uuid,
  '19732a83-a0eb-5c6c-a654-49dc8e62e5ce'::uuid,
  'b901ac55-fc28-5941-8dde-7a6ca217b331'::uuid,
  '5c282f5a-4949-5b32-83c2-dd9c788c510a'::uuid,
  '12d0e114-d022-532f-887b-ffb98c2dd599'::uuid,
  '355fd446-20da-5d19-bacd-a60aee2287e5'::uuid,
  'c5542b6c-c16e-5f4d-9f22-60eb804af576'::uuid,
  '2a82fee4-579a-5f4f-afc9-b32a9e533592'::uuid,
  '543a55ec-bb21-52ff-91a8-37783fb99480'::uuid,
  '82305748-7c23-5c9e-906c-75371401474a'::uuid,
  'df23fc69-9f1f-5d1f-ba10-a51d10e24ae2'::uuid,
  '2b897af2-ad9e-5d64-8e79-4471cd10ce48'::uuid,
  'b4bfbb44-eb3c-55c2-8167-3e64f28bfe74'::uuid,
  '2956b04c-4609-543c-b298-2089d8f60e9e'::uuid,
  'eb271bd4-3e8b-5121-8538-836468510c12'::uuid,
  '432ca9e5-5e86-5079-96bf-5cc3305d8add'::uuid,
  '391fda43-a136-574f-a1b9-f4440ed078f9'::uuid,
  'e9ee3582-d48e-5b6e-8f79-6c6e69c3e58d'::uuid,
  '502f34d9-f16b-5106-ab11-ee626b7cd1be'::uuid,
  '77746f7b-22e4-56bc-9838-c47c974fdd70'::uuid,
  '1433a94c-f1c0-55dc-b697-809450287558'::uuid,
  '6750799c-d999-5d57-be72-5dbce8a83415'::uuid,
  '53fdfcb0-c968-5aea-bd38-ae01bcf9a528'::uuid,
  '75a3678b-52c0-54b1-8533-e24e3b3fd2b9'::uuid,
  '8d41b272-30a5-5d53-be06-bd6442a33671'::uuid,
  '582b1edb-7280-5d6e-9d09-c4330c7b41e7'::uuid,
  '34a640ac-84e5-508e-916e-fcc7d6685510'::uuid,
  'a6dfa790-1551-5ec3-98f3-5a092d6da262'::uuid,
  '9e763c28-a1da-5d0a-927e-0aac9fbf56a7'::uuid,
  '2c8f5124-35ee-5afa-9d1c-e1cc82eea8ff'::uuid,
  'b785c478-40ce-5755-998d-07c2f15d5f00'::uuid,
  'c492380b-4403-53b4-a3a3-236b16dc4e5c'::uuid,
  '676cae6d-3e56-5c42-8fe5-94f358a47102'::uuid,
  '87d4a1e9-49f1-5bf8-881d-66907b281e9a'::uuid,
  '3f8de85c-4846-578b-a05f-6dd7096ef95e'::uuid,
  'fd7d1ea5-1627-5008-bf8f-f13b408df5b1'::uuid,
  '59e2dffe-3020-52c1-a8c6-28795bde5910'::uuid,
  '7019a5c6-8a15-5a72-a05f-6d12c6b79f45'::uuid,
  '12f159cb-f28b-5eb2-9af0-e99df44b24a0'::uuid,
  'eff52e65-f568-5698-8ee7-d2d2a0fcc8b2'::uuid,
  '6275b06d-fa66-5c56-a9fd-342b64775c92'::uuid,
  '1bb9e523-9621-56b4-bfa7-7c77fabb4571'::uuid,
  '4d37b5d9-8dfa-5c95-8969-02645bf1ec7c'::uuid,
  '6d71b0e9-c6ec-51ce-8206-b9ea292043f2'::uuid,
  'e4100c69-81ea-53a2-b380-7efd8f30a529'::uuid,
  'c1a703e6-8431-564a-81c6-0fc7bed74a81'::uuid,
  '6b787ed7-5065-5398-885d-aec41dadb7f8'::uuid,
  'b5b85e07-ec53-5bec-a30a-cb5e56a25e8e'::uuid,
  'dfca1311-5fae-5b6d-bb67-8e2d6b2c59bd'::uuid,
  '02ee3574-e24a-5b40-8fc7-5b3ae43df140'::uuid,
  '7537ada0-8034-59c1-bfc1-878a8ac9af66'::uuid,
  '28bd8eaa-826b-57fd-844a-da31d52cde80'::uuid,
  'd4ca6e30-8d2f-526d-b5c5-3e29c03e1678'::uuid,
  '420ffae6-7afa-5ec2-9e7a-f4cd9e61b6ac'::uuid,
  '9c3f0db9-62a6-55a6-b4db-099740461975'::uuid,
  '427cec06-2eca-52f0-8b88-d12554c71520'::uuid,
  '8f2fa7b4-bc03-506a-bac1-c9623f05d5c4'::uuid,
  '287fe42c-be50-5cc9-a2cf-a2ce45075075'::uuid,
  '4139b85a-d214-5119-9781-e18ef8de65fa'::uuid,
  '116ce869-0999-5889-81b8-c13441c0675f'::uuid,
  '936d1e13-a008-5688-85b0-7e5e02bdbc57'::uuid,
  '3b3abfeb-3b92-5f94-be12-52b2fe7cd49b'::uuid,
  '2d94c287-88ce-537d-9207-159dcdeb1655'::uuid,
  'c9f303cc-d8ed-53cc-a8a7-5b7b4ec29929'::uuid,
  'f802e4df-9580-561f-bab0-6e159340177a'::uuid,
  '6a61e9cf-f795-5ac9-9f55-56d2ef524ffe'::uuid,
  '0c75910d-439c-5870-877b-9173f65c1a61'::uuid,
  'becde21e-3473-5fc8-91c7-33ee7d2e6b75'::uuid,
  'bc2a7007-e92a-50d5-a04f-8a3c267b1a8c'::uuid,
  '2ffd9571-bf1a-5e17-a5c4-7aca43cf3a6f'::uuid,
  '6bd25004-cad1-572a-9bcc-b2b5c59b6a2b'::uuid,
  '09218829-e6ff-5a51-a6db-6056858c93c5'::uuid,
  '1a7d0aaa-6b85-5141-982b-c90b7e2fa8fa'::uuid,
  'e5b19806-2b87-5089-92b7-e99bf0978e35'::uuid,
  '4bb6c504-09ab-55c4-abd6-2021ed8b587a'::uuid,
  'ae32a554-3d49-554b-9b03-d90ced6bebc4'::uuid,
  '8b377ea3-46cb-5134-8b68-866cbf362a9a'::uuid,
  '49cc42f9-12c3-57d7-955d-e68f49568b62'::uuid,
  '7daeacc6-2a1b-5ad5-be08-3f9806b23128'::uuid,
  '74aab53c-5fe1-5483-bd18-cf2ada84d77e'::uuid,
  'e612b558-90eb-5fcf-863e-2f8791ca8044'::uuid,
  '4c77f74f-b17b-544c-9eee-ec0514ca7b99'::uuid,
  '8eef6520-e003-50c6-b0d6-8e33879b39aa'::uuid,
  'c624580d-5536-5735-bbc2-224408d1342c'::uuid,
  '955a6e61-0728-59eb-ac17-18518b63e157'::uuid,
  'cde7ddba-e1e7-54e2-85b0-8365030ad7f7'::uuid,
  'c37db77e-bc87-5c31-b71a-de415fc2488e'::uuid,
  '231c121c-c03e-5d5d-8f0f-fe9f30eda807'::uuid,
  '639e7c34-832e-530d-81f6-d95c505243c1'::uuid,
  '921f37d0-e5cd-516b-a1d3-a9d8456e7b9d'::uuid,
  '98b8f1eb-33e1-50ef-9a68-4179f2a05a18'::uuid,
  'bc2a921e-a44e-5ed6-ad7c-0dcc8ecf7a65'::uuid,
  'df5e9235-3324-598e-bbfb-d75965d13125'::uuid,
  'ad636cef-4d91-54d0-ba45-f50be21278a8'::uuid,
  '4c60b1e4-76f9-5816-977c-716006a157e8'::uuid,
  '532ef710-f51b-51be-b55f-0ba4670f1d73'::uuid,
  'ffb42665-b897-593c-8f5b-89b16a336b5c'::uuid,
  '81f7d2a8-59a8-56f2-8c84-c6f115c0d347'::uuid,
  'e975a43e-eba4-59f4-bd86-502170371805'::uuid,
  '44de4c07-e648-5593-ba62-96264fb1f44b'::uuid,
  'ef844ae0-f8bf-53ff-96fe-80ca94ec97a5'::uuid,
  'a5757832-86d6-563c-81d5-283832e974f9'::uuid,
  'a03e47c5-a423-54f2-82a8-07515ee8d1e5'::uuid,
  'a193442e-9cc1-5f53-85f0-38684cbc6a3a'::uuid,
  'd8db10dd-5a12-5459-afcb-f4a016922965'::uuid,
  '7779e789-c7b7-5a23-8fa8-a4f3b1136572'::uuid,
  '36aeb473-7ac1-502a-9ed3-309bf48e9264'::uuid,
  '59b94db1-167f-522c-9b82-28218bd7e63c'::uuid,
  '177e6195-f465-5402-be85-f66f281d7681'::uuid,
  '29879280-a8fd-55d9-9b7e-5e3bd1ca5fb0'::uuid,
  '59854aec-e96a-57aa-ab1a-84db62940978'::uuid,
  '76903a76-d672-545f-9135-2be739d66f03'::uuid,
  '45b9da56-7b5b-53d3-b84f-de5d4c255608'::uuid,
  '3c4572f4-5792-59fe-97c7-081bf1c7e1db'::uuid,
  '05f635df-38c1-556e-a6a2-c085cbd9a87e'::uuid,
  '36ebed40-b918-517b-a7fa-2eec9ab20f5c'::uuid,
  'eeefce89-88a8-5b57-b4f8-793210dce6b6'::uuid,
  '89535b20-0125-527f-a769-c1f18134770d'::uuid,
  '7743edea-330b-5069-ba8d-e3648b92945a'::uuid,
  '8d21198c-0b3d-5ad1-abf9-96c55f6081a9'::uuid,
  'f049ab0b-010d-5673-abf9-cca9e24dbbe6'::uuid,
  '658d74cc-1643-53f0-8a78-d938a79e8003'::uuid,
  '8a82e038-8d4e-5ab8-b284-5e10937909b8'::uuid,
  '164a2dd3-1703-51ae-870a-3bf82f4bf074'::uuid,
  '177ad3f6-a97a-593c-af61-d2d12599e29d'::uuid,
  '181474cb-dd26-5cc7-b8c9-8956f06bf20f'::uuid,
  '158c3500-c320-588c-80c0-48de686ba20d'::uuid,
  '52bce8ae-6f41-58a9-872d-ee3ef911df45'::uuid,
  '1d78c9b8-bae1-50f7-8f6b-a38fd39017c7'::uuid,
  'c82eddf7-f52d-5d99-8a81-f6f59e3156e4'::uuid,
  '0ab88244-a8e7-59a9-8f2f-5ddab3d8cc95'::uuid,
  '07e3a9ca-0460-5ca5-bf81-9fe222f1c6d0'::uuid,
  'a7623edb-ed5c-53aa-8f74-0d65ccc11ade'::uuid,
  '170b273a-d322-5adf-b04d-6854b44bc706'::uuid,
  '54d706a4-104d-57b4-9c19-6584832aff46'::uuid,
  'eca83b2a-9eb3-5fd3-9835-42d0c277f4ac'::uuid,
  '959cf49e-5211-577e-87e5-c9e655bd2cc4'::uuid,
  '4829954a-9a4e-59c3-bda3-05e503b4527e'::uuid,
  '13fb6cd0-96ef-5683-9231-fe77e498aba3'::uuid,
  '3b5df38b-d063-54d5-a7bb-6ab8db634c3f'::uuid,
  '3f34caa4-aa8d-5d01-85dd-c23dfbce30d7'::uuid,
  '90538976-175a-5682-b8ed-616d818c3503'::uuid,
  'c7d0883e-48e5-5614-992d-31ea7fb8ed10'::uuid,
  'a08638f2-76a5-5bd4-9234-6ce0be846847'::uuid,
  '2eed8a9b-9e8b-5ca7-8c5b-e29fa3992ea8'::uuid,
  '50368318-4186-5c83-902b-a52c9f541824'::uuid,
  '788ccd6d-0597-5ab7-869d-5e79eb4df755'::uuid,
  '43522090-7779-5efd-a069-c3de21951018'::uuid,
  '93559f1a-ae10-5e28-ac01-57f5064b9733'::uuid,
  '893f204c-734f-558b-9e81-18d982e89baa'::uuid,
  '35ce8cf9-278d-5db1-8b38-a3fd20cec0c2'::uuid,
  '06671ff1-8754-58db-b3fc-afe035c45642'::uuid,
  'bda3bbf5-6a58-5242-acf0-46cd5c5711fe'::uuid,
  'df63307e-034f-5116-92c5-4009e42c87f6'::uuid,
  '5b706918-8bfc-5828-9235-0a337b8468ae'::uuid,
  '59e3056a-69f2-5eb0-be71-d193fd55b0d3'::uuid,
  'cdf937a6-2cb6-55fb-8115-c8730c2ae8db'::uuid,
  '218f3eff-c31b-5f08-b064-944db58e56ca'::uuid,
  'bf8e9e10-6cad-500f-8c29-c57e7ad0badc'::uuid,
  '1b33a5b2-046d-5f19-8a2c-dba6ff6bd49e'::uuid,
  '9f48c24c-8b89-57cc-9978-c15507115f0a'::uuid,
  'c562d647-7adf-5f9b-b7d7-151c0f38f29c'::uuid,
  '14dcf30f-1661-533e-a3ac-78a793f74fa1'::uuid,
  '5e1f7ab5-2c86-545c-806f-ccb87b49af21'::uuid,
  '8b1362a6-5a52-5e70-a2eb-5e9a198a09dc'::uuid,
  '3c4eea06-9eed-5cbd-a894-c52994a245f8'::uuid,
  '71eb6f02-ddb3-554a-ba05-f4ab81b483a7'::uuid,
  'aa6b5c4b-c915-5917-90c8-83e98e1c21f2'::uuid,
  '4dc452b9-9f7f-5369-a97b-c29bd577a3dd'::uuid,
  '0073c6b8-f4fd-59e4-a939-c9d0eba432a7'::uuid,
  '4df7e733-2cfc-5d90-af44-6766cce542d7'::uuid,
  '10c2b6ae-0b92-594c-9daa-02d05f944a45'::uuid,
  '8844edda-16a8-57c0-8221-11b287646ace'::uuid,
  'cfd82a50-001f-56f5-ba58-ce05d3048f01'::uuid,
  'e2a7c78a-5442-5ef8-994c-5ed559759798'::uuid,
  '23874a70-bdd4-5658-b987-bc3369cb8149'::uuid,
  '4970cec0-ea00-5320-97a4-3e53bab85ed3'::uuid,
  'f5377af8-2236-529f-b2c0-9ace07f5c7e0'::uuid,
  'ff01e445-607e-5948-9417-4ef68977d301'::uuid,
  '2661c888-2d45-5112-8317-3fcfc7e6a4d1'::uuid,
  '76ff2b48-9c55-5955-a408-a36b7256880c'::uuid,
  'b742adc4-6fbc-5511-8438-bc3386c17a3d'::uuid,
  '1b1e30a2-2f9a-52e3-be9d-8f34e567aa11'::uuid,
  '2ccf6e07-f9a9-56fc-b849-ef885cf5e309'::uuid,
  '3e3eb45b-d446-5d8e-981e-85248cfae7e9'::uuid,
  '870f85db-c09d-5beb-924b-c24d5afe8757'::uuid,
  '1714e6da-0fac-5159-b4ef-e552ca103d23'::uuid,
  'ea7c1cc9-d0fa-5533-bcd3-0c3bb49d235b'::uuid,
  '9875c71e-3ae7-56ef-8f06-b7ac57266e12'::uuid,
  '334f096c-3a9d-52ad-8db1-41d95dbd01b8'::uuid,
  'dfc92a32-a0eb-5b30-931e-fad4ad4064c9'::uuid,
  'd4969272-f903-5d14-b7b4-6f5ea88375c4'::uuid,
  '2eae56a5-9394-5dd9-836d-c4a1f7038898'::uuid,
  '53a7febf-8560-5126-b688-fcad78ca2ab6'::uuid,
  '5172e133-0e1d-578c-a5a1-7f6c84328abe'::uuid,
  '6284f64d-b47c-5c09-ab40-e2ee091125f2'::uuid,
  '95e52ffa-8708-5945-92e5-7c1cb80d7595'::uuid,
  '29d58891-1e09-5278-9b22-5658f7cf4fc8'::uuid,
  '91f92725-b92e-5896-97d5-5b6314f332cf'::uuid,
  'f906b18a-f4eb-5f0d-b590-6f6116a24a5a'::uuid,
  'c792ad28-e1ab-5b86-b26b-e9fb2bb334f6'::uuid,
  '56876d39-3250-558a-9fd0-66a1b49b7365'::uuid,
  'f08d0697-c5d8-50d4-99f6-2fdbec94ff50'::uuid,
  '79ab7065-e0ab-55dd-8de2-1e6722502291'::uuid,
  '61db5b90-4bd7-5a07-a030-2efa73d173a5'::uuid,
  '55bef4bf-612b-5611-a9b5-1c8339536cf7'::uuid,
  'edb59e49-2203-5911-9d9a-4b74f669e3ef'::uuid,
  '8b21966d-ba33-512e-9d54-a5122cafd805'::uuid,
  'e25126f6-32c4-5e3a-b862-3ede18913fc5'::uuid,
  'ff910dfd-0e3e-5ba2-aa63-1a3f1ab98f23'::uuid,
  '1569b0bd-53ce-513d-bc0b-7b1f6086c7f9'::uuid,
  '87039a88-0b55-59c2-a42e-2a105501ce0a'::uuid,
  '6460a0cd-4470-5385-a08e-6d6385900af7'::uuid,
  '46119aeb-7658-5a81-b0bd-1d23a9a72dbd'::uuid,
  '9ede1411-208c-5b7c-a134-777d893597cd'::uuid,
  'a29421dc-d091-583c-a452-d1e63954a761'::uuid,
  'dd911751-8bca-5494-831b-f5be823a7930'::uuid,
  'b6d3729e-316b-5cc4-b057-f73c8ec0c748'::uuid,
  'a0342b80-14a4-5102-98e0-41454abc168e'::uuid,
  'fe9f8ce7-7348-5409-a7cd-acf467650b6e'::uuid,
  'bfce41a9-d1f4-5287-aa01-51420562bd0d'::uuid,
  '542039be-64b9-5945-aa3b-2df1d3073879'::uuid,
  '05ae2ffe-091b-5dac-bc9d-ecb45617aa20'::uuid,
  'a581c3fc-cbff-57cf-8ee0-f65f5be73207'::uuid,
  'b1860ead-9e86-5066-818d-e0b5d92e8c35'::uuid,
  '26668ae5-4b9c-5721-824f-fb3684b278e5'::uuid,
  '8454ada7-140b-51dd-86af-749033a43d8b'::uuid,
  '190ac6c5-b803-579e-be58-c275d0f5136a'::uuid,
  '454d1a48-3368-5c61-be60-c3a827beeee9'::uuid,
  '3fb597b4-ec94-5095-b009-e9dfe505fe1b'::uuid,
  '1a89c2ff-e541-5d39-9f7e-b5f6877d0e6c'::uuid,
  '23dfc273-ae27-5502-84a5-9c0ced82c0d4'::uuid,
  '0f4a847c-e256-519b-88f2-28cff63c919e'::uuid,
  '0dfb027a-07d8-57b3-9bd4-73ad8144c47c'::uuid,
  'ec682fd9-55d7-5aae-b45c-7e34d9d0c8a3'::uuid,
  '1e52fef3-c08a-5d33-b20c-4a83a215a3b8'::uuid,
  '0b80e819-004b-52a5-9b7d-3462f34686f7'::uuid
    )
  ) then
    raise exception 'A supplement connector code already belongs to a different catalog item';
  end if;
end;
$validate_cleanup_and_batch$;

-- 2. 清理首轮误导入的无外壳半成品（material_prices 由外键级联删除）。
delete from public.catalog_items
where kind = 'connector'
  and code in (
  E'dp2110-s7-zt'
  )
  and id in (
  '57d95f66-434c-574a-8408-78788f97e10b'::uuid
  );

-- 3. 为首轮已导入的 169 条 DS/DF 连接器补齐屏蔽属性（shielded = true）。
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '338df1c5-6ac9-5c3a-9b0b-489cd16efeaa'::uuid and code = E'ds16j10tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '92ead67a-3644-5d6c-ae3f-e38e6c23c71d'::uuid and code = E'ds16j2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'bdcf0a57-6d50-538a-80a7-f8914b77e529'::uuid and code = E'ds16j3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '24430ed0-5a10-5519-8aaa-94f9ec0a95db'::uuid and code = E'ds16j4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '65536d82-47e7-5bb7-92c1-0966471f83b8'::uuid and code = E'ds16j5tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'b24c001f-e444-5bf0-afe0-a20ae90698f0'::uuid and code = E'ds16j7tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '92996fec-bdb7-543a-a741-c5d4eceedd51'::uuid and code = E'ds16j9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0c5de795-0580-5578-9094-46b37e5bb3d4'::uuid and code = E'ds16k10tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '1e5fb2ba-4f62-5184-a782-64642b5a4f84'::uuid and code = E'ds16k2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'd6395c46-7a5a-5a28-a36e-621a7d184d78'::uuid and code = E'ds16k3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'bdc50718-6593-5d83-8ba4-fa13fb2f8697'::uuid and code = E'ds16k4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '557a2aa9-cb61-5f34-9260-40248142102c'::uuid and code = E'ds16k5tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '151afe5c-3bcc-5c46-8680-66577878aa8f'::uuid and code = E'ds16k7tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '9e76e5e5-cb44-53e8-be92-d5d6d9847108'::uuid and code = E'ds16k9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '7f8550b8-5152-5663-be4a-7238f67a53a4'::uuid and code = E'ds16k9zq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'b1ea856c-d7be-5b86-9a90-36f715b4b5e6'::uuid and code = E'ds20j12tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5c8d9f22-043f-5c2a-bc2a-5e17c270e320'::uuid and code = E'ds20j15tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a487071e-87ac-531c-b5bc-84e1cc5ea979'::uuid and code = E'ds20j2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '302d6d31-0565-5f00-b596-d80014e97370'::uuid and code = E'ds20j3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6ef36125-134d-5168-918d-8c4fac362e0e'::uuid and code = E'ds20j4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'dffc8038-662a-5a6a-8d91-915d25826f64'::uuid and code = E'ds20j4zq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '66fbe098-3cd7-52b5-bb7e-1b1e526da5f1'::uuid and code = E'ds20j5tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '840394ca-ff96-54e1-86df-c80a2dcb8190'::uuid and code = E'ds20j6tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '20eb6a12-7dca-5f8f-aa44-f54bfad08f40'::uuid and code = E'ds20j6ts' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a0ac9ce4-b886-5f59-a604-7991f1766e17'::uuid and code = E'ds20j7tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'e9df1047-7d6e-5b2d-baa3-c41d94587030'::uuid and code = E'ds20j8tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5362e9db-1a05-51d0-8a1b-eee9c1497d44'::uuid and code = E'ds20j9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '51349ac9-0836-5d3f-accd-13f2f5f26f90'::uuid and code = E'ds20k12tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'e344e410-664c-58f8-a818-2849c2ff6b5c'::uuid and code = E'ds20k15tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '582f622a-706c-52ca-a330-74ded935286e'::uuid and code = E'ds20k2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6c0426ff-dee8-5b05-b8a1-bebe2120de36'::uuid and code = E'ds20k3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'e2a1e134-c75d-5109-bf55-9772870f6317'::uuid and code = E'ds20k4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'abfc1bcf-0b81-504c-8cd5-bf2f97a6f283'::uuid and code = E'ds20k4zq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '4d28df1f-6cce-51aa-ba3f-ac35186fc603'::uuid and code = E'ds20k5tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '317f6964-188d-5fde-80fa-705edc29859a'::uuid and code = E'ds20k6tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '81cf803f-676d-5599-b953-91dc0b20e3d4'::uuid and code = E'ds20k6zqb' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '98bf174a-f638-54c7-8d1b-51626ac20c47'::uuid and code = E'ds20k7tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5bcecf09-2fa1-5ec9-a92e-e06d77895bef'::uuid and code = E'ds20k8tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '79bebdb3-79c0-50f6-bb0c-398810cf69ac'::uuid and code = E'ds20k9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '8a7ee65d-c603-5b86-b99c-1447a1d3fbb6'::uuid and code = E'ds24j10tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'adeb0938-bacc-55c1-86dd-3b2cbbb761bc'::uuid and code = E'ds24j12tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'fd19fb72-c2d4-5072-9a1a-1286e530db83'::uuid and code = E'ds24j19tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '478df8b1-7942-57ee-8a2d-0def03b9ce80'::uuid and code = E'ds24j2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '7eb1fce7-d640-50c2-8106-a3bb231f86b3'::uuid and code = E'ds24j3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ca75499f-176c-520d-adfe-1e083f696b9e'::uuid and code = E'ds24j4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c2b43f96-2f8d-56b4-b4a1-5e40e474c169'::uuid and code = E'ds24j9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '1f0e48f2-9d66-5268-b298-a423445cccfd'::uuid and code = E'ds24k10tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '7f160d2c-4c33-5c75-aeb5-08123e5dc077'::uuid and code = E'ds24k12tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '11abdf6a-16b7-5872-8930-48f5682a1156'::uuid and code = E'ds24k19tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'f826839d-9caf-55af-addb-92b95d58dc20'::uuid and code = E'ds24k2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '49f11cd6-91e8-5c83-9812-9616f453f79c'::uuid and code = E'ds24k3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0669a419-ee6a-5d53-a23a-fc8c9cbe3546'::uuid and code = E'ds24k4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'f098c550-e6c1-5bbd-8734-402fa6dccdb0'::uuid and code = E'ds24k9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '60f6bfe6-b607-5695-b275-58cfc354bbbb'::uuid and code = E'ds28j10tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c5dc80cd-c585-5204-9cbd-92af66b1a1f0'::uuid and code = E'ds28j12tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'f7e8ace5-d88f-5a3b-b84d-1910d888a382'::uuid and code = E'ds28j16tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'aacb7917-4ddf-5b32-8790-2ee37d5be45b'::uuid and code = E'ds28j17tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a4fcf99c-cd8f-582d-a4b6-7b773ebb7c86'::uuid and code = E'ds28j20tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '435fd017-c88f-5c69-888c-595d12fd7878'::uuid and code = E'ds28j24tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6258db46-0d8f-5d41-969d-cce3aec3e976'::uuid and code = E'ds28j26tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '04ba19ce-8c5e-5953-b2a9-cf1e2b7a7c80'::uuid and code = E'ds28j2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ac92e3e4-d06c-51c7-ad78-c4e213e2432b'::uuid and code = E'ds28j3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'beb070d9-f62c-5134-8334-191bf379f9d0'::uuid and code = E'ds28j4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '7603640b-9e83-56ff-b898-53b4fefbae65'::uuid and code = E'ds28j7tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ad79458a-b948-583a-b107-fef27488c7b2'::uuid and code = E'ds28j8tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6e0dbef6-d86e-5d4d-a638-e9775304d632'::uuid and code = E'ds28j9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6ade9778-6037-58f1-bcec-dd29ae6ccc8d'::uuid and code = E'ds28k10tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'f6c5c31f-305a-52d1-bc7b-0566e23769c0'::uuid and code = E'ds28k12tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a8b129ff-676d-5985-b76c-89301c4fffe6'::uuid and code = E'ds28k16tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c936e5bb-e140-5eac-b3f7-9e78987d7853'::uuid and code = E'ds28k17tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c99390bc-43ef-595c-974f-08bd9ff31ca7'::uuid and code = E'ds28k20tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'e1187eaa-da3f-5952-9acf-0b0137b7618e'::uuid and code = E'ds28k24tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ff086b30-6d47-52f9-aa8b-1f149e6b6580'::uuid and code = E'ds28k26tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '58430d7a-3d7c-5a54-9d70-32c63fa3ee94'::uuid and code = E'ds28k2tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '856f6cd6-5363-50e6-8fb3-00c5043f458a'::uuid and code = E'ds28k3tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '3c9fcc76-0d91-5311-8380-572d3c966e0a'::uuid and code = E'ds28k4tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0f081dbe-7d79-534e-8810-6904f0b33cba'::uuid and code = E'ds28k7tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '4388bc81-f96f-5355-a09f-ed99aff0a99c'::uuid and code = E'ds28k8tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '45544cc3-5e41-5b2d-adb0-3ba7a7a10301'::uuid and code = E'ds28k9tq' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6f561ef8-4fb9-5036-850e-4ce9123c2a2b'::uuid and code = E'df10j210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'dbdaff09-f107-567e-b523-30ef19bb948c'::uuid and code = E'df10j211' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0704346f-ff79-50e2-8dcc-d210ef3b152e'::uuid and code = E'df10j310' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'f3ab2718-4a59-52cd-8bac-e90f68ba0982'::uuid and code = E'df10j410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '4eeec497-6f72-59f2-bab2-7fb9b498b9ae'::uuid and code = E'df10j510' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0c14fc9c-2e4f-5e55-ad48-b06652998129'::uuid and code = E'df10k210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6df53d2f-ffa3-522f-b3b9-7b9cead5734c'::uuid and code = E'df10k211' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a7a8512b-84de-5bda-a2a2-d800b2e469ac'::uuid and code = E'df10k311' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '222359dd-6b72-575a-9e7a-bb63664c634a'::uuid and code = E'df10k411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'bd0af31d-74ff-5a70-8b23-8bf66003e4e9'::uuid and code = E'df10k511' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'b0a78f95-b2c1-5bb5-951b-82c94bfeac23'::uuid and code = E'df12j210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '45412e07-a94d-5cac-9cdd-ce86c7744199'::uuid and code = E'df12j211' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c87d73b6-91bd-563a-b80a-06b12e730ced'::uuid and code = E'df12j310' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '7964fe2a-daec-55d9-a182-f7b64c004b99'::uuid and code = E'df12j311' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '2004617d-5415-5e90-b93f-9947495a50d1'::uuid and code = E'df12j410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '324e2f5f-f651-5b35-a59d-88bc2ca0f0ad'::uuid and code = E'df12j410s' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'acd14eb6-102e-5f80-8947-531de7e70bbd'::uuid and code = E'df12j411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'cad2f61d-0b82-5746-9b45-563550c58d75'::uuid and code = E'df12j510' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5e915713-3956-501b-9aab-ae2fbde181c8'::uuid and code = E'df12j511' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c50fc269-ceba-5b66-bfb3-318a6008b079'::uuid and code = E'df12j610' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6feaec0a-ef65-5c2f-ad70-f5254f61ecf6'::uuid and code = E'df12j611' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '038ae631-427a-5420-90cf-fb9834f391e8'::uuid and code = E'df12j710' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5e80240c-9807-5097-ac32-338fc9935317'::uuid and code = E'df12j711' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '7e7f7450-9fb8-5f24-8835-828a8d902653'::uuid and code = E'df12j910' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '17ceaedf-d38e-5152-b908-6ceb260fe2cb'::uuid and code = E'df12j911' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '6e285d1a-6e8a-5843-b40c-b94212d22116'::uuid and code = E'df12k210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'f09235e8-4aca-53af-8225-aeaf62396769'::uuid and code = E'df12k211' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '4865b99f-aee1-531b-a633-273ac38fd308'::uuid and code = E'df12k310' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5793ee87-3c36-5916-8734-1020990e1c8e'::uuid and code = E'df12k311' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0308fdbe-1768-5d05-8c1d-87ca8e421564'::uuid and code = E'df12k410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0544bb80-d26d-5cda-bd12-b1365050246d'::uuid and code = E'df12k411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '36616595-4872-5e52-8e36-45bf14a37ff7'::uuid and code = E'df12k411s' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'e5513eea-3f8c-5e45-a463-81dd908d571b'::uuid and code = E'df12k510' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5a7dd5ed-1bb4-54d1-8cec-1579903adff6'::uuid and code = E'df12k510s' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'b20194e3-bacd-5f96-8e4c-a6ee9c0c5653'::uuid and code = E'df12k511' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '928a2b80-afd3-581f-875e-1f8fafca92d1'::uuid and code = E'df12k610' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'b9401abf-5cea-5f22-b312-35e2259c88cd'::uuid and code = E'df12k611' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ceb74afe-356a-55d7-97f7-24cbf9acdf7b'::uuid and code = E'df12k710' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ea038685-6b52-5c40-8404-9b44bf001b5f'::uuid and code = E'df12k711' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '49a0e275-bffb-5ba2-bdc4-c5b008b1a11c'::uuid and code = E'df12k910' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '85c6f0dc-81cb-57a4-9ee2-9d3284ec1630'::uuid and code = E'df12k911' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'd234fe96-79e1-5c36-bb08-bb859409f1a3'::uuid and code = E'df16j1010' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ce1148a8-e89a-5cc3-8025-245553cc4a09'::uuid and code = E'df16j210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '225b40d7-badf-524b-97b9-9a06f71bbc5c'::uuid and code = E'df16j2b10' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '183e2b0a-8395-56a4-b87c-c81bc68559d3'::uuid and code = E'df16j310' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '2ae37adb-85c6-5141-9daf-d3609369d580'::uuid and code = E'df16j3b10' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5bd84912-75de-516a-858f-a1ae6ac2cfbe'::uuid and code = E'df16j410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'e04b5c11-e72a-53e3-9b44-86aed286bd1c'::uuid and code = E'df16j410-a' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'aa36737e-5cb7-532e-a63c-0f1a3f048a34'::uuid and code = E'df16j411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '2c6cd58c-8788-5c33-b4be-7574b7a02b86'::uuid and code = E'df16j4b10' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ceca3faa-f4df-5f16-8644-fc564bb2624e'::uuid and code = E'df16j510' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '21ef8dbb-1eff-5176-bb4d-466fc95109de'::uuid and code = E'df16j710' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'bc6f78e9-e7fe-5454-932b-d1856edbdf1f'::uuid and code = E'df16j910' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '5ce94bef-a967-5447-9ec0-548051044229'::uuid and code = E'df16k1011' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'e802e19f-6eea-5792-9192-d8f3895b0efd'::uuid and code = E'df16k410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a5c1527d-7399-5e37-9f7e-262a23e27104'::uuid and code = E'df16k411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'fb28f2a5-8137-5071-baf7-b1466158a8b1'::uuid and code = E'df16k411-a' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '21805b53-9d95-531f-ae2a-75f1517e5eae'::uuid and code = E'df16k4b10' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '9b4f0044-e497-5fd7-887b-d45fb53a19c1'::uuid and code = E'df16k4b10s' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '47784edc-fa6a-5df1-be87-cc0c16f0ac48'::uuid and code = E'df16k911' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '86dc0a88-8790-5b45-b123-1338a0033962'::uuid and code = E'df20j1210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '41bbd899-b987-527c-987c-c17e059b5729'::uuid and code = E'df20j1211' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a14334ab-018d-527a-8715-63a332eeb071'::uuid and code = E'df20j1510' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '543bf93d-dd3b-5071-9050-76ca07f1da9f'::uuid and code = E'df20j210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'df86df7e-1359-575d-aeec-c69d5b939b02'::uuid and code = E'df20j310' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a769557d-17e8-5c4c-a195-0f8e1c257e90'::uuid and code = E'df20j410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '511b4f63-d063-52bc-8a54-21bfcae9c21e'::uuid and code = E'df20j510' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '046dd8c3-c7b9-55a8-86ae-6112e8c28407'::uuid and code = E'df20j610' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c692212d-edbb-5954-8954-b15dc508673e'::uuid and code = E'df20j6b10' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'eb657b15-9eeb-502b-a6fb-c79661d65a34'::uuid and code = E'df20j710' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '85dd81a0-4514-535f-955a-684eefa81342'::uuid and code = E'df20j810' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '11598c0d-e13d-55a2-bb7b-bdce94960116'::uuid and code = E'df20j910' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '79f444a7-e844-5b1e-95f1-af5a1521c9fb'::uuid and code = E'df20k1210' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '8f6026a9-091c-580c-80b6-aea682647218'::uuid and code = E'df20k1211' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a4e2f639-1602-5703-a2b4-7e3cba8190d9'::uuid and code = E'df20k1511' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'dd782b2b-2a91-5af7-990d-b6ecac5fa1a0'::uuid and code = E'df20k410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '94a1c652-1c24-53d9-b5a3-a8def81d5acc'::uuid and code = E'df20k411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'ca5a3e48-3dfd-5867-aa31-1a232ee85d96'::uuid and code = E'df20k510' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'dd9b74f9-55a9-5b34-b45d-1434489e326e'::uuid and code = E'df20k610' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'f2e45198-b872-5f8f-89b8-41a83295d331'::uuid and code = E'df20k6b11' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'dac12315-a712-5219-8f5a-ed16ac78900a'::uuid and code = E'df28j1810' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '0b01a3fc-91c9-5bcd-ba3c-e1384546addb'::uuid and code = E'df28j1811' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '2ab53d87-15bc-5b96-a7de-9268ce1b6239'::uuid and code = E'df28j2410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'd18249c9-69d0-5534-8f7e-fdc9ddab9cc7'::uuid and code = E'df28j410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '92a5b766-d398-54ab-a5f8-f5cc5cbff1c4'::uuid and code = E'df28j411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = '3167cc63-726c-59c7-8f4c-98e8de166daa'::uuid and code = E'df28k1810' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c569f9ae-4e3a-5e6e-b106-38393e23d3cb'::uuid and code = E'df28k1811' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c2b9cd81-3d13-55d2-9c89-54944b6c0ee6'::uuid and code = E'df28k410' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'c5482148-aa9e-5768-93b9-0d5d4879427e'::uuid and code = E'df28k411' and (spec->'shielded' is distinct from 'true'::jsonb);
update public.catalog_items set spec = spec || '{"shielded":true}'::jsonb where kind = 'connector' and id = 'a1b96dbd-b1f3-54e2-b069-c3652b675463'::uuid and code = E'df8k410' and (spec->'shielded' is distinct from 'true'::jsonb);

-- 4. 增量补导剩余 694 款合规 DP/DS/DF/LP 连接器及采购价（最低售价×0.8）。
insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('831e73c4-73b8-5ac5-9a4f-722d5c4718cf'::uuid, 'connector', E'dp1112-p2', E'DP11系列 航空插座 2芯后螺母公插座 焊线式', E'DP1112/P2', '圆形连接器', E'DP1112/PX', null, '{}'::jsonb, 10000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 2芯后螺母公插座 焊线式', E'["DP1112/P2","DP11",2,"male"]', 0, '元/个', 2.896, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-p2' and c.id = '831e73c4-73b8-5ac5-9a4f-722d5c4718cf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c20e9b64-e128-5010-a912-f2b143346e7c'::uuid, 'connector', E'dp1112-p3', E'DP11系列 航空插座 3芯后螺母公插座 焊线式', E'DP1112/P3', '圆形连接器', E'DP1112/PX', null, '{}'::jsonb, 10010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 3芯后螺母公插座 焊线式', E'["DP1112/P3","DP11",3,"male"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-p3' and c.id = 'c20e9b64-e128-5010-a912-f2b143346e7c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f9db584e-0e47-5019-977c-54276951fa57'::uuid, 'connector', E'dp1112-p4', E'DP11系列 航空插座 4芯后螺母公插座 焊线式', E'DP1112/P4', '圆形连接器', E'DP1112/PX', null, '{}'::jsonb, 10020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 4芯后螺母公插座 焊线式', E'["DP1112/P4","DP11",4,"male"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-p4' and c.id = 'f9db584e-0e47-5019-977c-54276951fa57'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('76e1888a-5ef7-5b3c-bee5-813233c6a201'::uuid, 'connector', E'dp1112-p5', E'DP11系列 航空插座 5芯后螺母公插座 焊线式', E'DP1112/P5', '圆形连接器', E'DP1112/PX', null, '{}'::jsonb, 10030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 5芯后螺母公插座 焊线式', E'["DP1112/P5","DP11",5,"male"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-p5' and c.id = '76e1888a-5ef7-5b3c-bee5-813233c6a201'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3da78763-7c29-52b8-b1a8-95828b34d313'::uuid, 'connector', E'dp1112-p5-5', E'DP11系列 航空插座 5芯后螺母公插座 焊线式 定制款 锈红色防水圈10.8*2.4', E'DP1112/P5-5', '圆形连接器', E'DP1112/P5-5', null, '{}'::jsonb, 10040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 5芯后螺母公插座 焊线式 定制款 锈红色防水圈10.8*2.4', E'["DP1112/P5-5","DP11",5,"male"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-p5-5' and c.id = '3da78763-7c29-52b8-b1a8-95828b34d313'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9abde6df-db80-579a-9dfd-f8345523d509'::uuid, 'connector', E'dp1112-s2', E'DP11系列 航空插座 2芯后螺母母插座 焊线式', E'DP1112/S2', '圆形连接器', E'DP1112/SX', null, '{}'::jsonb, 10050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 2芯后螺母母插座 焊线式', E'["DP1112/S2","DP11",2,"female"]', 0, '元/个', 2.896, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-s2' and c.id = '9abde6df-db80-579a-9dfd-f8345523d509'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3891412b-5f1f-5cfe-bebb-f0f91002f360'::uuid, 'connector', E'dp1112-s3', E'DP11系列 航空插座 3芯后螺母母插座 焊线式', E'DP1112/S3', '圆形连接器', E'DP1112/SX', null, '{}'::jsonb, 10060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 3芯后螺母母插座 焊线式', E'["DP1112/S3","DP11",3,"female"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-s3' and c.id = '3891412b-5f1f-5cfe-bebb-f0f91002f360'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a389cdb3-c2b8-5fea-88c3-85d64b902a40'::uuid, 'connector', E'dp1112-s4', E'DP11系列 航空插座 4芯后螺母母插座 焊线式', E'DP1112/S4', '圆形连接器', E'DP1112/SX', null, '{}'::jsonb, 10070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 4芯后螺母母插座 焊线式', E'["DP1112/S4","DP11",4,"female"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-s4' and c.id = 'a389cdb3-c2b8-5fea-88c3-85d64b902a40'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('761c86c5-8720-558e-a3e8-e355bac9e418'::uuid, 'connector', E'dp1112-s5', E'DP11系列 航空插座 5芯后螺母母插座 焊线式', E'DP1112/S5', '圆形连接器', E'DP1112/SX', null, '{}'::jsonb, 10080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 5芯后螺母母插座 焊线式', E'["DP1112/S5","DP11",5,"female"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1112-s5' and c.id = '761c86c5-8720-558e-a3e8-e355bac9e418'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fbecaeb5-7992-5385-b115-6e2ad959aec8'::uuid, 'connector', E'dp1310-p2-2', E'DP13系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径4-6.5mm', E'DP1310/P2-2', '圆形连接器', E'DP1310/PX-2', null, '{}'::jsonb, 10090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径4-6.5mm', E'["DP1310/P2-2","DP13",2,"male"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p2-2' and c.id = 'fbecaeb5-7992-5385-b115-6e2ad959aec8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e807c3f1-7a7c-550c-b840-3cecb20dc024'::uuid, 'connector', E'dp1310-p3-2', E'DP13系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径4-6.5mm', E'DP1310/P3-2', '圆形连接器', E'DP1310/PX-2', null, '{}'::jsonb, 10100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径4-6.5mm', E'["DP1310/P3-2","DP13",3,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p3-2' and c.id = 'e807c3f1-7a7c-550c-b840-3cecb20dc024'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c7b4567c-5564-57bb-bf83-d70daa8e9bf4'::uuid, 'connector', E'dp1310-p4b', E'DP13系列 航空插头 4芯电缆公插头 定制款接触件直径1.6mm 电缆直径4-6.5mm 电流13A', E'DP1310/P4B', '圆形连接器', E'DP1310/P4B', null, '{}'::jsonb, 10110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 4芯电缆公插头 定制款接触件直径1.6mm 电缆直径4-6.5mm 电流13A', E'["DP1310/P4B","DP13",4,"male"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p4b' and c.id = 'c7b4567c-5564-57bb-bf83-d70daa8e9bf4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c735b747-6359-5259-b612-d0b21fbcdbc8'::uuid, 'connector', E'dp1310-s2-2', E'DP13系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径4-6.5mm', E'DP1310/S2-2', '圆形连接器', E'DP1310/SX-2', null, '{}'::jsonb, 10120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径4-6.5mm', E'["DP1310/S2-2","DP13",2,"female"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s2-2' and c.id = 'c735b747-6359-5259-b612-d0b21fbcdbc8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2ce0ce94-c9c7-5894-abec-3e2a3aa28abf'::uuid, 'connector', E'dp1310-s3-2', E'DP13系列 航空插头 3芯直式电缆母插头 螺钉压接 电缆直径4-6.5mm', E'DP1310/S3-2', '圆形连接器', E'DP1310/SX-2', null, '{}'::jsonb, 10130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 3芯直式电缆母插头 螺钉压接 电缆直径4-6.5mm', E'["DP1310/S3-2","DP13",3,"female"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s3-2' and c.id = '2ce0ce94-c9c7-5894-abec-3e2a3aa28abf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('643d422d-4b67-5c6a-9772-12ab701c5b77'::uuid, 'connector', E'dp1311-p2-2', E'DP13系列 航空插座 2芯电缆对接公插座 螺钉压接 电缆直径4-6.5mm', E'DP1311/P2-2', '圆形连接器', E'DP1311/PX-2', null, '{}'::jsonb, 10140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯电缆对接公插座 螺钉压接 电缆直径4-6.5mm', E'["DP1311/P2-2","DP13",2,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p2-2' and c.id = '643d422d-4b67-5c6a-9772-12ab701c5b77'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0161205f-1eff-5338-a78d-0bafb309765c'::uuid, 'connector', E'dp1311-p3-2', E'DP13系列 航空插座 3芯电缆对接公插座 螺钉压接 电缆直径4-6.5mm', E'DP1311/P3-2', '圆形连接器', E'DP1311/PX-2', null, '{}'::jsonb, 10150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯电缆对接公插座 螺钉压接 电缆直径4-6.5mm', E'["DP1311/P3-2","DP13",3,"male"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p3-2' and c.id = '0161205f-1eff-5338-a78d-0bafb309765c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f5784819-ba5c-5b45-8c40-cface64fe61f'::uuid, 'connector', E'dp1311-s2-2', E'DP13系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径4-6.5mm', E'DP1311/S2-2', '圆形连接器', E'DP1311/SX-2', null, '{}'::jsonb, 10160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径4-6.5mm', E'["DP1311/S2-2","DP13",2,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s2-2' and c.id = 'f5784819-ba5c-5b45-8c40-cface64fe61f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('58dbb95e-8468-54c0-9c61-3a6f0a7d6ad7'::uuid, 'connector', E'dp1311-s3-2', E'DP13系列 航空插座 3芯电缆对接母插座 螺钉压接 电缆直径4-6.5mm', E'DP1311/S3-2', '圆形连接器', E'DP1311/SX-2', null, '{}'::jsonb, 10170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯电缆对接母插座 螺钉压接 电缆直径4-6.5mm', E'["DP1311/S3-2","DP13",3,"female"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s3-2' and c.id = '58dbb95e-8468-54c0-9c61-3a6f0a7d6ad7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('109d69d3-beb8-5cc5-bdef-75898d88a915'::uuid, 'connector', E'dp1312-p2', E'DP13系列 航空插座 2芯后螺母公插座 焊线式', E'DP1312/P2', '圆形连接器', E'DP1312/PX', null, '{}'::jsonb, 10180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯后螺母公插座 焊线式', E'["DP1312/P2","DP13",2,"male"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p2' and c.id = '109d69d3-beb8-5cc5-bdef-75898d88a915'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d7ae4c7d-a028-53cb-aa66-62b79310c0f8'::uuid, 'connector', E'dp1312-p2-2', E'DP13系列 航空插座 2芯后螺母公插座 螺钉压接', E'DP1312/P2-2', '圆形连接器', E'DP1312/PX-2', null, '{}'::jsonb, 10190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯后螺母公插座 螺钉压接', E'["DP1312/P2-2","DP13",2,"male"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p2-2' and c.id = 'd7ae4c7d-a028-53cb-aa66-62b79310c0f8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fadbc8b2-265e-515c-8d65-eaca800bb00e'::uuid, 'connector', E'dp1312-p2s-bk', E'DP13系列 航空插座 2芯后螺母公插座 全黑色 焊线式 定制款', E'DP1312/P2S-BK', '圆形连接器', E'DP1312/PXS-BK', null, '{}'::jsonb, 10200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯后螺母公插座 全黑色 焊线式 定制款', E'["DP1312/P2S-BK","DP13",2,"male"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p2s-bk' and c.id = 'fadbc8b2-265e-515c-8d65-eaca800bb00e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b2217e69-dadf-5dd2-92b0-c4eff690ddc9'::uuid, 'connector', E'dp1312-p3', E'DP13系列 航空插座 3芯后螺母公插座 焊线式', E'DP1312/P3', '圆形连接器', E'DP1312/PX', null, '{}'::jsonb, 10210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯后螺母公插座 焊线式', E'["DP1312/P3","DP13",3,"male"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p3' and c.id = 'b2217e69-dadf-5dd2-92b0-c4eff690ddc9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('83c3f703-0a1f-509f-845f-215d759d881d'::uuid, 'connector', E'dp1312-p3-2', E'DP13系列 航空插座 3芯后螺母公插座 螺钉压接', E'DP1312/P3-2', '圆形连接器', E'DP1312/PX-2', null, '{}'::jsonb, 10220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯后螺母公插座 螺钉压接', E'["DP1312/P3-2","DP13",3,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p3-2' and c.id = '83c3f703-0a1f-509f-845f-215d759d881d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e5402fe3-4602-585c-aa1d-406b6b896cac'::uuid, 'connector', E'dp1312-p4', E'DP13系列 航空插座 4芯后螺母公插座 焊线式', E'DP1312/P4', '圆形连接器', E'DP1312/PX', null, '{}'::jsonb, 10230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯后螺母公插座 焊线式', E'["DP1312/P4","DP13",4,"male"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p4' and c.id = 'e5402fe3-4602-585c-aa1d-406b6b896cac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8c9a8d57-8ce8-56c3-b698-81d04ae4af92'::uuid, 'connector', E'dp1312-p4s-bk', E'DP13系列 航空插座 4芯后螺母公插座 全黑色 焊线式 定制款', E'DP1312/P4S-BK', '圆形连接器', E'DP1312/PXS-BK', null, '{}'::jsonb, 10240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯后螺母公插座 全黑色 焊线式 定制款', E'["DP1312/P4S-BK","DP13",4,"male"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p4s-bk' and c.id = '8c9a8d57-8ce8-56c3-b698-81d04ae4af92'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ad2fbd8d-3098-5861-819f-56c3522b0aac'::uuid, 'connector', E'dp1312-p5', E'DP13系列 航空插座 5芯后螺母公插座 焊线式', E'DP1312/P5', '圆形连接器', E'DP1312/PX', null, '{}'::jsonb, 10250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 5芯后螺母公插座 焊线式', E'["DP1312/P5","DP13",5,"male"]', 0, '元/个', 3.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p5' and c.id = 'ad2fbd8d-3098-5861-819f-56c3522b0aac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('78f964b1-1a05-5492-abbf-7774c7c1a19d'::uuid, 'connector', E'dp1312-p6', E'DP13系列 航空插座 6芯后螺母公插座 焊线式', E'DP1312/P6', '圆形连接器', E'DP1312/PX', null, '{}'::jsonb, 10260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 6芯后螺母公插座 焊线式', E'["DP1312/P6","DP13",6,"male"]', 0, '元/个', 3.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p6' and c.id = '78f964b1-1a05-5492-abbf-7774c7c1a19d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('27ce773c-c8f8-5c6c-9e76-36e064b1e952'::uuid, 'connector', E'dp1312-p6-bk', E'DP13系列 航空插座 6芯后螺母公插座 全黑色 焊线式', E'DP1312/P6-BK', '圆形连接器', E'DP1312/PX-BK', null, '{}'::jsonb, 10270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 6芯后螺母公插座 全黑色 焊线式', E'["DP1312/P6-BK","DP13",6,"male"]', 0, '元/个', 3.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p6-bk' and c.id = '27ce773c-c8f8-5c6c-9e76-36e064b1e952'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d8d7f6ee-ac45-5df1-a039-3b55e58c58fd'::uuid, 'connector', E'dp1312-p7', E'DP13系列 航空插座 7芯后螺母公插座 焊线式', E'DP1312/P7', '圆形连接器', E'DP1312/PX', null, '{}'::jsonb, 10280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 7芯后螺母公插座 焊线式', E'["DP1312/P7","DP13",7,"male"]', 0, '元/个', 3.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p7' and c.id = 'd8d7f6ee-ac45-5df1-a039-3b55e58c58fd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('204a08e9-7e7f-5276-a3b0-546b69ebe83e'::uuid, 'connector', E'dp1312-p9', E'DP13系列 航空插座 9芯后螺母公插座 焊线式', E'DP1312/P9', '圆形连接器', E'DP1312/PX', null, '{}'::jsonb, 10290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 9芯后螺母公插座 焊线式', E'["DP1312/P9","DP13",9,"male"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-p9' and c.id = '204a08e9-7e7f-5276-a3b0-546b69ebe83e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('27eb9d92-0935-51d6-8360-07459ce7072a'::uuid, 'connector', E'dp1312-s2', E'DP13系列 航空插座 2芯后螺母母插座 焊线式', E'DP1312/S2', '圆形连接器', E'DP1312/SX', null, '{}'::jsonb, 10300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯后螺母母插座 焊线式', E'["DP1312/S2","DP13",2,"female"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s2' and c.id = '27eb9d92-0935-51d6-8360-07459ce7072a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ddc06dcf-5009-5b8b-8e17-f9fb1cb08525'::uuid, 'connector', E'dp1312-s2-2', E'DP13系列 航空插座 2芯后螺母母插座 螺钉压接', E'DP1312/S2-2', '圆形连接器', E'DP1312/SX-2', null, '{}'::jsonb, 10310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯后螺母母插座 螺钉压接', E'["DP1312/S2-2","DP13",2,"female"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s2-2' and c.id = 'ddc06dcf-5009-5b8b-8e17-f9fb1cb08525'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('25f47033-3127-5140-8bcf-498f652327b8'::uuid, 'connector', E'dp1312-s2-bk', E'DP13系列 航空插座 2芯后螺母母插座 黑色 焊线式', E'DP1312/S2-BK', '圆形连接器', E'DP1312/SX-BK', null, '{}'::jsonb, 10320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯后螺母母插座 黑色 焊线式', E'["DP1312/S2-BK","DP13",2,"female"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s2-bk' and c.id = '25f47033-3127-5140-8bcf-498f652327b8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('634ae44d-b37f-5a20-a3a0-458f6db9642d'::uuid, 'connector', E'dp1312-s3', E'DP13系列 航空插座 3芯后螺母母插座 焊线式', E'DP1312/S3', '圆形连接器', E'DP1312/SX', null, '{}'::jsonb, 10330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯后螺母母插座 焊线式', E'["DP1312/S3","DP13",3,"female"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s3' and c.id = '634ae44d-b37f-5a20-a3a0-458f6db9642d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('36cb71a5-d804-5fdf-84a8-66096df2c5aa'::uuid, 'connector', E'dp1312-s3-2', E'DP13系列 航空插座 3芯后螺母母插座 螺钉压接', E'DP1312/S3-2', '圆形连接器', E'DP1312/SX-2', null, '{}'::jsonb, 10340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯后螺母母插座 螺钉压接', E'["DP1312/S3-2","DP13",3,"female"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s3-2' and c.id = '36cb71a5-d804-5fdf-84a8-66096df2c5aa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ca04a96a-f4bd-5c38-ac17-413fec9d048c'::uuid, 'connector', E'dp1312-s4', E'DP13系列 航空插座 4芯后螺母母插座 焊线式', E'DP1312/S4', '圆形连接器', E'DP1312/SX', null, '{}'::jsonb, 10350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯后螺母母插座 焊线式', E'["DP1312/S4","DP13",4,"female"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s4' and c.id = 'ca04a96a-f4bd-5c38-ac17-413fec9d048c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fbe89b18-408b-5e45-9b4d-070b8ceecb13'::uuid, 'connector', E'dp1312-s4b', E'DP13系列 航空插座 4芯后螺母母插座 焊线式 定制款接触件直径1.6mm 电流13A', E'DP1312/S4B', '圆形连接器', E'DP1312/S4B', null, '{}'::jsonb, 10360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":4,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯后螺母母插座 焊线式 定制款接触件直径1.6mm 电流13A', E'["DP1312/S4B","DP13",4,"female"]', 0, '元/个', 3.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s4b' and c.id = 'fbe89b18-408b-5e45-9b4d-070b8ceecb13'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('89ba7df0-7362-5124-b9fd-6d40339525fd'::uuid, 'connector', E'dp1312-s5', E'DP13系列 航空插座 5芯后螺母母插座 焊线式', E'DP1312/S5', '圆形连接器', E'DP1312/SX', null, '{}'::jsonb, 10370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 5芯后螺母母插座 焊线式', E'["DP1312/S5","DP13",5,"female"]', 0, '元/个', 3.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s5' and c.id = '89ba7df0-7362-5124-b9fd-6d40339525fd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('93f4304b-25d2-5a46-bac0-e882625630dc'::uuid, 'connector', E'dp1312-s6', E'DP13系列 航空插座 6芯后螺母母插座 焊线式', E'DP1312/S6', '圆形连接器', E'DP1312/SX', null, '{}'::jsonb, 10380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 6芯后螺母母插座 焊线式', E'["DP1312/S6","DP13",6,"female"]', 0, '元/个', 3.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s6' and c.id = '93f4304b-25d2-5a46-bac0-e882625630dc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('773e3fd5-39cc-59bc-aa9b-217884def9f7'::uuid, 'connector', E'dp1312-s6-bk', E'DP1312/S6 全黑色6芯后螺母母插座 焊线式 灌胶', E'DP1312/S6-BK', '圆形连接器', E'DP1312/S6-BK', null, '{}'::jsonb, 10390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":6,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP1312/S6 全黑色6芯后螺母母插座 焊线式 灌胶', E'["DP1312/S6-BK","DP13",6,"female"]', 0, '元/个', 4.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s6-bk' and c.id = '773e3fd5-39cc-59bc-aa9b-217884def9f7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e1fa888b-8f51-598b-8e34-9637ee2b2c2f'::uuid, 'connector', E'dp1312-s7', E'DP13系列 航空插座 7芯后螺母母插座 焊线式', E'DP1312/S7', '圆形连接器', E'DP1312/SX', null, '{}'::jsonb, 10400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 7芯后螺母母插座 焊线式', E'["DP1312/S7","DP13",7,"female"]', 0, '元/个', 3.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s7' and c.id = 'e1fa888b-8f51-598b-8e34-9637ee2b2c2f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9cd874f4-5b95-56a5-aaff-4e5017b2dd3e'::uuid, 'connector', E'dp1312-s7-7', E'DP13系列 航空插座 7芯后螺母母插座 焊线式 焊线式 中心针加长定制款', E'DP1312/S7-7', '圆形连接器', E'DP1312/S7-7', null, '{}'::jsonb, 10410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 7芯后螺母母插座 焊线式 焊线式 中心针加长定制款', E'["DP1312/S7-7","DP13",7,"female"]', 0, '元/个', 3.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s7-7' and c.id = '9cd874f4-5b95-56a5-aaff-4e5017b2dd3e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4f4c2a38-e679-501a-a97b-8e5047dd1fcc'::uuid, 'connector', E'dp1312-s9', E'DP13系列 航空插座 9芯后螺母母插座 焊线式', E'DP1312/S9', '圆形连接器', E'DP1312/SX', null, '{}'::jsonb, 10420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 9芯后螺母母插座 焊线式', E'["DP1312/S9","DP13",9,"female"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s9' and c.id = '4f4c2a38-e679-501a-a97b-8e5047dd1fcc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3ff1399a-be69-5f92-9c53-2c69214339de'::uuid, 'connector', E'dp1312-s9-bk', E'DP13系列 航空插座 9芯黑色后螺母母插座 焊线式', E'DP1312/S9-BK', '圆形连接器', E'DP1312/S9-BK', null, '{}'::jsonb, 10430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 9芯黑色后螺母母插座 焊线式', E'["DP1312/S9-BK","DP13",9,"female"]', 0, '元/个', 4.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s9-bk' and c.id = '3ff1399a-be69-5f92-9c53-2c69214339de'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('75112277-946f-5d22-8e73-3143a4ccd1ce'::uuid, 'connector', E'dp1315-p2-2', E'DP13系列 航空插座 2芯前螺母公插座 螺钉压接', E'DP1315/P2-2', '圆形连接器', E'DP1315/PX-2', null, '{}'::jsonb, 10440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯前螺母公插座 螺钉压接', E'["DP1315/P2-2","DP13",2,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1315-p2-2' and c.id = '75112277-946f-5d22-8e73-3143a4ccd1ce'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('586db49a-4d37-5cb8-85a8-8af5c1c56c2b'::uuid, 'connector', E'dp1315-p3-2', E'DP13系列 航空插座 3芯前螺母公插座 螺钉压接', E'DP1315/P3-2', '圆形连接器', E'DP1315/PX-2', null, '{}'::jsonb, 10450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯前螺母公插座 螺钉压接', E'["DP1315/P3-2","DP13",3,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1315-p3-2' and c.id = '586db49a-4d37-5cb8-85a8-8af5c1c56c2b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7443781c-7eef-569b-a4b5-3197db815641'::uuid, 'connector', E'dp1315-p9', E'DP13系列 航空插座 9芯前螺母公插座 焊线式', E'DP1315/P9', '圆形连接器', E'DP1315/PX', null, '{}'::jsonb, 10460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 9芯前螺母公插座 焊线式', E'["DP1315/P9","DP13",9,"male"]', 0, '元/个', 4.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1315-p9' and c.id = '7443781c-7eef-569b-a4b5-3197db815641'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('32463ff1-ecab-5b62-a597-fe5758e124f0'::uuid, 'connector', E'dp1315-s2-2', E'DP13系列 航空插座 2芯前螺母母插座 螺钉压接', E'DP1315/S2-2', '圆形连接器', E'DP1315/SX-2', null, '{}'::jsonb, 10470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯前螺母母插座 螺钉压接', E'["DP1315/S2-2","DP13",2,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1315-s2-2' and c.id = '32463ff1-ecab-5b62-a597-fe5758e124f0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c569505c-165e-5b30-b39f-fecfaea38d5a'::uuid, 'connector', E'dp1315-s3-2', E'DP13系列 航空插座 3芯前螺母母插座 螺钉压接', E'DP1315/S3-2', '圆形连接器', E'DP1315/SX-2', null, '{}'::jsonb, 10480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯前螺母母插座 螺钉压接', E'["DP1315/S3-2","DP13",3,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1315-s3-2' and c.id = 'c569505c-165e-5b30-b39f-fecfaea38d5a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5d77392b-b36f-5b16-a1f7-2cd4fd23a383'::uuid, 'connector', E'dp1710-p2-2', E'DP17系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1710/P2-2', '圆形连接器', E'DP1710/PX-2', null, '{}'::jsonb, 10490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1710/P2-2","DP17",2,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p2-2' and c.id = '5d77392b-b36f-5b16-a1f7-2cd4fd23a383'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f4ab065c-3914-5dc4-89d0-dd94a7d6f28c'::uuid, 'connector', E'dp1710-p2b-2', E'DP17系列 航空插头 2B芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1710/P2B-2', '圆形连接器', E'DP1710/PX-2', null, '{}'::jsonb, 10500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2B芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1710/P2B-2","DP17",2,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p2b-2' and c.id = 'f4ab065c-3914-5dc4-89d0-dd94a7d6f28c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8c4b7abf-5457-5db9-863d-53e701b2b484'::uuid, 'connector', E'dp1710-p3-2', E'DP17系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1710/P3-2', '圆形连接器', E'DP1710/PX-2', null, '{}'::jsonb, 10510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1710/P3-2","DP17",3,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p3-2' and c.id = '8c4b7abf-5457-5db9-863d-53e701b2b484'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4172666f-e7d0-575a-abe9-07ca58286ad7'::uuid, 'connector', E'dp1710-p3b-2', E'DP17系列 航空插头3B芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1710/P3B-2', '圆形连接器', E'DP1710/PX-2', null, '{}'::jsonb, 10520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头3B芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1710/P3B-2","DP17",3,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p3b-2' and c.id = '4172666f-e7d0-575a-abe9-07ca58286ad7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c745980c-a880-55a6-9bf6-bef72a6ebc2c'::uuid, 'connector', E'dp1710-p4-2', E'DP17系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1710/P4-2', '圆形连接器', E'DP1710/PX-2', null, '{}'::jsonb, 10530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1710/P4-2","DP17",4,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p4-2' and c.id = 'c745980c-a880-55a6-9bf6-bef72a6ebc2c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('525621bb-b98a-5f6d-a7f0-293e9916357c'::uuid, 'connector', E'dp1710-p4b-2', E'DP17系列 航空插头4B芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1710/P4B-2', '圆形连接器', E'DP1710/PX-2', null, '{}'::jsonb, 10540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头4B芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1710/P4B-2","DP17",4,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p4b-2' and c.id = '525621bb-b98a-5f6d-a7f0-293e9916357c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f0946157-e8a6-5c8a-8f09-a63253cca6c8'::uuid, 'connector', E'dp1710-p5-2', E'DP17系列 航空插头 5芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1710/P5-2', '圆形连接器', E'DP1710/PX-2', null, '{}'::jsonb, 10550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯直式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1710/P5-2","DP17",5,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p5-2' and c.id = 'f0946157-e8a6-5c8a-8f09-a63253cca6c8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7209cfb2-fa48-5bc2-89f7-c8f3fd071501'::uuid, 'connector', E'dp1710-s2-2', E'DP17系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1710/S2-2', '圆形连接器', E'DP1710/SX-2', null, '{}'::jsonb, 10560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1710/S2-2","DP17",2,"female"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s2-2' and c.id = '7209cfb2-fa48-5bc2-89f7-c8f3fd071501'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3cf7dad7-e0e8-5abc-b69d-724df61d82e3'::uuid, 'connector', E'dp1710-s2b-2', E'DP17系列 航空插头 2B芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1710/S2B-2', '圆形连接器', E'DP1710/SX-2', null, '{}'::jsonb, 10570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2B芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1710/S2B-2","DP17",2,"female"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s2b-2' and c.id = '3cf7dad7-e0e8-5abc-b69d-724df61d82e3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('183a851a-07fe-5c3c-8fca-d522d33ba659'::uuid, 'connector', E'dp1710-s3b-2', E'DP17系列 航空插头 3B芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1710/S3B-2', '圆形连接器', E'DP1710/SX-2', null, '{}'::jsonb, 10580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3B芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1710/S3B-2","DP17",3,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s3b-2' and c.id = '183a851a-07fe-5c3c-8fca-d522d33ba659'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eb897641-ee38-535b-b3f3-90a2eba6ae41'::uuid, 'connector', E'dp1710-s4b-2', E'DP17系列 航空插头 4B芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1710/S4B-2', '圆形连接器', E'DP1710/SX-2', null, '{}'::jsonb, 10590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4B芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1710/S4B-2","DP17",4,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s4b-2' and c.id = 'eb897641-ee38-535b-b3f3-90a2eba6ae41'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('357f6611-3c18-53fe-8ebf-8bcbe9f9a63a'::uuid, 'connector', E'dp1710-s5-2', E'DP17系列 航空插头 5芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1710/S5-2', '圆形连接器', E'DP1710/SX-2', null, '{}'::jsonb, 10600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯直式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1710/S5-2","DP17",5,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s5-2' and c.id = '357f6611-3c18-53fe-8ebf-8bcbe9f9a63a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c9ea3782-0c64-50ad-8529-64472c14bca4'::uuid, 'connector', E'dp1711-p2b-2', E'DP17系列 航空插座 2芯(2B)电缆对接公插座 螺钉压接 电缆直径6-10mm', E'DP1711/P2B-2', '圆形连接器', E'DP1711/PX-2', null, '{}'::jsonb, 10610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)电缆对接公插座 螺钉压接 电缆直径6-10mm', E'["DP1711/P2B-2","DP17",2,"male"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p2b-2' and c.id = 'c9ea3782-0c64-50ad-8529-64472c14bca4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('544db167-456f-59d3-b991-855c6d37d6f9'::uuid, 'connector', E'dp1711-p3b-2', E'DP17系列 航空插座 3芯(3B)电缆对接公插座 螺钉压接 电缆直径6-10mm', E'DP1711/P3B-2', '圆形连接器', E'DP1711/PX-2', null, '{}'::jsonb, 10620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)电缆对接公插座 螺钉压接 电缆直径6-10mm', E'["DP1711/P3B-2","DP17",3,"male"]', 0, '元/个', 7.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p3b-2' and c.id = '544db167-456f-59d3-b991-855c6d37d6f9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c0a95ba6-1386-5793-8406-f807a74fd4f1'::uuid, 'connector', E'dp1711-p4b-2', E'DP17系列 航空插座 4芯(4B)电缆对接公插座 螺钉压接 电缆直径6-10mm', E'DP1711/P4B-2', '圆形连接器', E'DP1711/PX-2', null, '{}'::jsonb, 10630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)电缆对接公插座 螺钉压接 电缆直径6-10mm', E'["DP1711/P4B-2","DP17",4,"male"]', 0, '元/个', 6.896, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p4b-2' and c.id = 'c0a95ba6-1386-5793-8406-f807a74fd4f1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8b0456e3-868f-5e35-8bfb-2538fab1d24a'::uuid, 'connector', E'dp1711-p5-2', E'DP17系列 航空插座 5芯电缆对接公插座 螺钉压接 电缆直径6-10mm', E'DP1711/P5-2', '圆形连接器', E'DP1711/PX-2', null, '{}'::jsonb, 10640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯电缆对接公插座 螺钉压接 电缆直径6-10mm', E'["DP1711/P5-2","DP17",5,"male"]', 0, '元/个', 7.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p5-2' and c.id = '8b0456e3-868f-5e35-8bfb-2538fab1d24a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('975c09f3-0dd0-5349-80e2-ee10faaf3fb3'::uuid, 'connector', E'dp1711-s2-2', E'DP17系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径6-10mm', E'DP1711/S2-2', '圆形连接器', E'DP1711/SX-2', null, '{}'::jsonb, 10650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径6-10mm', E'["DP1711/S2-2","DP17",2,"female"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s2-2' and c.id = '975c09f3-0dd0-5349-80e2-ee10faaf3fb3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8c50f6f9-ad85-596b-9af2-67f3e5e98d90'::uuid, 'connector', E'dp1711-s2b-2', E'DP17系列 航空插座 2芯(2B)电缆对接母插座 螺钉压接 电缆直径6-10mm', E'DP1711/S2B-2', '圆形连接器', E'DP1711/SX-2', null, '{}'::jsonb, 10660, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)电缆对接母插座 螺钉压接 电缆直径6-10mm', E'["DP1711/S2B-2","DP17",2,"female"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s2b-2' and c.id = '8c50f6f9-ad85-596b-9af2-67f3e5e98d90'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('169420de-fa0e-54bc-8e23-386dfb9b5ddc'::uuid, 'connector', E'dp1711-s3b-2', E'DP17系列 航空插座 3芯(3B)电缆对接母插座 螺钉压接 电缆直径6-10mm', E'DP1711/S3B-2', '圆形连接器', E'DP1711/SX-2', null, '{}'::jsonb, 10670, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)电缆对接母插座 螺钉压接 电缆直径6-10mm', E'["DP1711/S3B-2","DP17",3,"female"]', 0, '元/个', 7.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s3b-2' and c.id = '169420de-fa0e-54bc-8e23-386dfb9b5ddc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('31a606f1-5565-533d-aa29-5d3b3505f403'::uuid, 'connector', E'dp1711-s4-2', E'DP17系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径6-10mm', E'DP1711/S4-2', '圆形连接器', E'DP1711/SX-2', null, '{}'::jsonb, 10680, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径6-10mm', E'["DP1711/S4-2","DP17",4,"female"]', 0, '元/个', 6.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s4-2' and c.id = '31a606f1-5565-533d-aa29-5d3b3505f403'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e431aa22-b2b6-518e-b3e9-560fa129b338'::uuid, 'connector', E'dp1711-s4b-2', E'DP17系列 航空插座 4芯(4B)电缆对接母插座 螺钉压接 电缆直径6-10mm', E'DP1711/S4B-2', '圆形连接器', E'DP1711/SX-2', null, '{}'::jsonb, 10690, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)电缆对接母插座 螺钉压接 电缆直径6-10mm', E'["DP1711/S4B-2","DP17",4,"female"]', 0, '元/个', 6.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s4b-2' and c.id = 'e431aa22-b2b6-518e-b3e9-560fa129b338'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c830fb1d-ddee-5747-bd3b-9a4bbd101dd9'::uuid, 'connector', E'dp1711-s5-2', E'DP17系列 航空插座 5芯电缆对接母插座 螺钉压接 电缆直径6-10mm', E'DP1711/S5-2', '圆形连接器', E'DP1711/SX-2', null, '{}'::jsonb, 10700, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯电缆对接母插座 螺钉压接 电缆直径6-10mm', E'["DP1711/S5-2","DP17",5,"female"]', 0, '元/个', 7.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s5-2' and c.id = 'c830fb1d-ddee-5747-bd3b-9a4bbd101dd9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('24fb8b31-f63d-5f9d-95cd-54b7472b0501'::uuid, 'connector', E'dp1712-p10', E'DP17系列 航空插座 10芯后螺母公插座 焊线式', E'DP1712/P10', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10710, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯后螺母公插座 焊线式', E'["DP1712/P10","DP17",10,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p10' and c.id = '24fb8b31-f63d-5f9d-95cd-54b7472b0501'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('24c81676-3e56-5362-bb2e-3347361f6371'::uuid, 'connector', E'dp1712-p2', E'DP17系列 航空插座 2芯后螺母公插座 焊线式', E'DP1712/P2', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10720, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯后螺母公插座 焊线式', E'["DP1712/P2","DP17",2,"male"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p2' and c.id = '24c81676-3e56-5362-bb2e-3347361f6371'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7e23c4e7-4386-5bbc-9f8b-2e1227d00de0'::uuid, 'connector', E'dp1712-p2-2', E'DP17系列 航空插座 2芯后锁螺母公插座 螺钉压接', E'DP1712/P2-2', '圆形连接器', E'DP1712/PX-2', null, '{}'::jsonb, 10730, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯后锁螺母公插座 螺钉压接', E'["DP1712/P2-2","DP17",2,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p2-2' and c.id = '7e23c4e7-4386-5bbc-9f8b-2e1227d00de0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b8713f67-e0fa-5602-bf8c-b374002c5298'::uuid, 'connector', E'dp1712-p2b-2', E'DP17系列 航空插座 2芯(2B)后螺母公插座 螺钉压接', E'DP1712/P2B-2', '圆形连接器', E'DP1712/PX-2', null, '{}'::jsonb, 10740, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)后螺母公插座 螺钉压接', E'["DP1712/P2B-2","DP17",2,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p2b-2' and c.id = 'b8713f67-e0fa-5602-bf8c-b374002c5298'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e84284f6-d041-56cb-8ad0-746f7d695360'::uuid, 'connector', E'dp1712-p3', E'DP17系列 航空插座 3芯后螺母公插座 焊线式', E'DP1712/P3', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10750, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯后螺母公插座 焊线式', E'["DP1712/P3","DP17",3,"male"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p3' and c.id = 'e84284f6-d041-56cb-8ad0-746f7d695360'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('475ed0da-ebdf-53b3-9b83-b016e2c084a9'::uuid, 'connector', E'dp1712-p3b-2', E'DP17系列 航空插座 3芯(3B)后螺母公插座 螺钉压接', E'DP1712/P3B-2', '圆形连接器', E'DP1712/PX-2', null, '{}'::jsonb, 10760, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)后螺母公插座 螺钉压接', E'["DP1712/P3B-2","DP17",3,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p3b-2' and c.id = '475ed0da-ebdf-53b3-9b83-b016e2c084a9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('55cca473-dff0-5e28-a2e2-74080b500a23'::uuid, 'connector', E'dp1712-p4', E'DP17系列 航空插座 4芯后螺母公插座 焊线式', E'DP1712/P4', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10770, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯后螺母公插座 焊线式', E'["DP1712/P4","DP17",4,"male"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p4' and c.id = '55cca473-dff0-5e28-a2e2-74080b500a23'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a13ba841-95ae-5f28-afa9-39b57a35bd6a'::uuid, 'connector', E'dp1712-p4b-2', E'DP17系列 航空插座 4芯(4B)后螺母公插座 螺钉压接', E'DP1712/P4B-2', '圆形连接器', E'DP1712/PX-2', null, '{}'::jsonb, 10780, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)后螺母公插座 螺钉压接', E'["DP1712/P4B-2","DP17",4,"male"]', 0, '元/个', 5.32, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p4b-2' and c.id = 'a13ba841-95ae-5f28-afa9-39b57a35bd6a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eccf839b-393e-58e7-8614-80ba5290664b'::uuid, 'connector', E'dp1712-p5', E'DP17系列 航空插座 5芯后螺母公插座 焊线式', E'DP1712/P5', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10790, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯后螺母公插座 焊线式', E'["DP1712/P5","DP17",5,"male"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p5' and c.id = 'eccf839b-393e-58e7-8614-80ba5290664b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e41ba013-7e4c-5a13-a37d-786e0b829db5'::uuid, 'connector', E'dp1712-p5-2', E'DP17系列 航空插座 5芯后螺母公插座 螺钉压接', E'DP1712/P5-2', '圆形连接器', E'DP1712/PX-2', null, '{}'::jsonb, 10800, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯后螺母公插座 螺钉压接', E'["DP1712/P5-2","DP17",5,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p5-2' and c.id = 'e41ba013-7e4c-5a13-a37d-786e0b829db5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a51cfa90-7634-5880-8ace-da2990861d46'::uuid, 'connector', E'dp1712-p6', E'DP17系列 航空插座 6芯后螺母公插座 焊线式', E'DP1712/P6', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10810, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 6芯后螺母公插座 焊线式', E'["DP1712/P6","DP17",6,"male"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p6' and c.id = 'a51cfa90-7634-5880-8ace-da2990861d46'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d951c8a1-88b2-504f-9530-1b69c4c0ed43'::uuid, 'connector', E'dp1712-p7', E'DP17系列 航空插座 7芯后螺母公插座 焊线式', E'DP1712/P7', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10820, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯后螺母公插座 焊线式', E'["DP1712/P7","DP17",7,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p7' and c.id = 'd951c8a1-88b2-504f-9530-1b69c4c0ed43'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d81e207f-82e6-5af2-9dec-3cee6ffeec7f'::uuid, 'connector', E'dp1712-p9', E'DP17系列 航空插座 9芯后螺母公插座 焊线式', E'DP1712/P9', '圆形连接器', E'DP1712/PX', null, '{}'::jsonb, 10830, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯后螺母公插座 焊线式', E'["DP1712/P9","DP17",9,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-p9' and c.id = 'd81e207f-82e6-5af2-9dec-3cee6ffeec7f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('18a07aa3-5f63-55a1-8de9-8a4005360280'::uuid, 'connector', E'dp1712-s10', E'DP17系列 航空插座 10芯后螺母母插座 焊线式', E'DP1712/S10', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10840, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯后螺母母插座 焊线式', E'["DP1712/S10","DP17",10,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s10' and c.id = '18a07aa3-5f63-55a1-8de9-8a4005360280'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cf85d844-cc0f-5bb6-9cb4-618b7a441adc'::uuid, 'connector', E'dp1712-s2', E'DP17系列 航空插座 2芯后螺母母插座 焊线式', E'DP1712/S2', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10850, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯后螺母母插座 焊线式', E'["DP1712/S2","DP17",2,"female"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s2' and c.id = 'cf85d844-cc0f-5bb6-9cb4-618b7a441adc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0d38b8e9-35cb-50c7-b40b-9d6e94a53cde'::uuid, 'connector', E'dp1712-s2-2', E'DP17系列 航空插座 2芯后锁螺母母插座 螺钉压接', E'DP1712/S2-2', '圆形连接器', E'DP1712/SX-2', null, '{}'::jsonb, 10860, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯后锁螺母母插座 螺钉压接', E'["DP1712/S2-2","DP17",2,"female"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s2-2' and c.id = '0d38b8e9-35cb-50c7-b40b-9d6e94a53cde'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ee324366-1a9e-5cf0-b735-d5e7c933add5'::uuid, 'connector', E'dp1712-s2b-2', E'DP17系列 航空插座 2芯(2B)后螺母母插座 螺钉压接', E'DP1712/S2B-2', '圆形连接器', E'DP1712/SX-2', null, '{}'::jsonb, 10870, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)后螺母母插座 螺钉压接', E'["DP1712/S2B-2","DP17",2,"female"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s2b-2' and c.id = 'ee324366-1a9e-5cf0-b735-d5e7c933add5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3ff3921f-234e-5007-82b5-26c89c443759'::uuid, 'connector', E'dp1712-s3', E'DP17系列 航空插座 3芯后螺母母插座 焊线式', E'DP1712/S3', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10880, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯后螺母母插座 焊线式', E'["DP1712/S3","DP17",3,"female"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s3' and c.id = '3ff3921f-234e-5007-82b5-26c89c443759'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('62e54e9b-d07b-5a56-89ba-444a8c164581'::uuid, 'connector', E'dp1712-s3-2', E'DP17系列 航空插座 3芯后锁螺母母插座 螺钉压接', E'DP1712/S3-2', '圆形连接器', E'DP1712/SX-2', null, '{}'::jsonb, 10890, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯后锁螺母母插座 螺钉压接', E'["DP1712/S3-2","DP17",3,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s3-2' and c.id = '62e54e9b-d07b-5a56-89ba-444a8c164581'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bbb30ad6-fa92-5856-a538-2ba407733fb9'::uuid, 'connector', E'dp1712-s3b-2', E'DP17系列 航空插座 3芯(3B)后螺母母插座 螺钉压接', E'DP1712/S3B-2', '圆形连接器', E'DP1712/SX-2', null, '{}'::jsonb, 10900, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)后螺母母插座 螺钉压接', E'["DP1712/S3B-2","DP17",3,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s3b-2' and c.id = 'bbb30ad6-fa92-5856-a538-2ba407733fb9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2c1c1ffa-d199-5031-996b-abd47f040586'::uuid, 'connector', E'dp1712-s4', E'DP17系列 航空插座 4芯后螺母母插座 焊线式', E'DP1712/S4', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10910, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯后螺母母插座 焊线式', E'["DP1712/S4","DP17",4,"female"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s4' and c.id = '2c1c1ffa-d199-5031-996b-abd47f040586'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8eb3d4d0-4ee0-595f-9b01-d68b3eb6da06'::uuid, 'connector', E'dp1712-s4-2', E'DP17系列 航空插座 4芯后锁螺母母插座 螺钉压接', E'DP1712/S4-2', '圆形连接器', E'DP1712/SX-2', null, '{}'::jsonb, 10920, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯后锁螺母母插座 螺钉压接', E'["DP1712/S4-2","DP17",4,"female"]', 0, '元/个', 5.32, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s4-2' and c.id = '8eb3d4d0-4ee0-595f-9b01-d68b3eb6da06'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f5e26d34-a69d-5c57-bf1b-a01d389d1d93'::uuid, 'connector', E'dp1712-s4b-2', E'DP17系列 航空插座 4芯(4B)后螺母母插座 螺钉压接', E'DP1712/S4B-2', '圆形连接器', E'DP1712/SX-2', null, '{}'::jsonb, 10930, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)后螺母母插座 螺钉压接', E'["DP1712/S4B-2","DP17",4,"female"]', 0, '元/个', 5.32, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s4b-2' and c.id = 'f5e26d34-a69d-5c57-bf1b-a01d389d1d93'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5e9cc5bc-7c3f-5e88-aa85-a2ead93f8b8f'::uuid, 'connector', E'dp1712-s5', E'DP17系列 航空插座 5芯后螺母母插座 焊线式', E'DP1712/S5', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10940, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯后螺母母插座 焊线式', E'["DP1712/S5","DP17",5,"female"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s5' and c.id = '5e9cc5bc-7c3f-5e88-aa85-a2ead93f8b8f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0b74c0da-aaaa-582b-a15e-ad1a38cfd24f'::uuid, 'connector', E'dp1712-s5-2', E'DP17系列 航空插座 5芯后螺母母插座 螺钉压接', E'DP1712/S5-2', '圆形连接器', E'DP1712/SX-2', null, '{}'::jsonb, 10950, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯后螺母母插座 螺钉压接', E'["DP1712/S5-2","DP17",5,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s5-2' and c.id = '0b74c0da-aaaa-582b-a15e-ad1a38cfd24f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('df478106-2028-5a47-a804-bc7f75d7ff2e'::uuid, 'connector', E'dp1712-s6', E'DP17系列 航空插座 7芯后螺母母插座 焊线式', E'DP1712/S6', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10960, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯后螺母母插座 焊线式', E'["DP1712/S6","DP17",6,"female"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s6' and c.id = 'df478106-2028-5a47-a804-bc7f75d7ff2e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('24922b48-1d23-5a39-bc64-ec2cbcbeeba6'::uuid, 'connector', E'dp1712-s7', E'DP17系列 航空插座 7芯后螺母母插座 焊线式', E'DP1712/S7', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10970, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯后螺母母插座 焊线式', E'["DP1712/S7","DP17",7,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s7' and c.id = '24922b48-1d23-5a39-bc64-ec2cbcbeeba6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('17f33eba-a999-5436-b16c-890070a9d5a9'::uuid, 'connector', E'dp1712-s7-bk', E'DP17系列 航空插座 7芯后螺母母插座 全黑色 焊线式', E'DP1712/S7-BK', '圆形连接器', E'DP1712/SX-BK', null, '{}'::jsonb, 10980, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯后螺母母插座 全黑色 焊线式', E'["DP1712/S7-BK","DP17",7,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s7-bk' and c.id = '17f33eba-a999-5436-b16c-890070a9d5a9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4ae77b19-d545-5386-968e-4d045c60fd66'::uuid, 'connector', E'dp1712-s9', E'DP17系列 航空插座 9芯后螺母母插座 焊线式', E'DP1712/S9', '圆形连接器', E'DP1712/SX', null, '{}'::jsonb, 10990, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯后螺母母插座 焊线式', E'["DP1712/S9","DP17",9,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1712-s9' and c.id = '4ae77b19-d545-5386-968e-4d045c60fd66'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('808d58c8-e8b0-524b-821f-6ad01dd7cc6e'::uuid, 'connector', E'dp1713-p10', E'DP17系列 航空插座 10芯两孔法兰公插座 焊线式', E'DP1713/P10', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯两孔法兰公插座 焊线式', E'["DP1713/P10","DP17",10,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p10' and c.id = '808d58c8-e8b0-524b-821f-6ad01dd7cc6e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cad56dae-1161-5813-a23d-8fd0c516db73'::uuid, 'connector', E'dp1713-p2', E'DP17系列 航空插座 2芯两孔法兰公插座 焊线式', E'DP1713/P2', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯两孔法兰公插座 焊线式', E'["DP1713/P2","DP17",2,"male"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p2' and c.id = 'cad56dae-1161-5813-a23d-8fd0c516db73'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('51c99d5f-c636-5e63-ad8e-a8072e965909'::uuid, 'connector', E'dp1713-p2b-2', E'DP17系列 航空插座 2芯(2B)两孔法兰公插座 螺钉压接', E'DP1713/P2B-2', '圆形连接器', E'DP1713/PX-2', null, '{}'::jsonb, 11020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)两孔法兰公插座 螺钉压接', E'["DP1713/P2B-2","DP17",2,"male"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p2b-2' and c.id = '51c99d5f-c636-5e63-ad8e-a8072e965909'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a00a36df-a200-52fc-a724-3dcff9b27088'::uuid, 'connector', E'dp1713-p3', E'DP17系列 航空插座 3芯两孔法兰公插座 焊线式', E'DP1713/P3', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯两孔法兰公插座 焊线式', E'["DP1713/P3","DP17",3,"male"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p3' and c.id = 'a00a36df-a200-52fc-a724-3dcff9b27088'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7b9f50ec-be39-5696-b9aa-c6c803ceefbc'::uuid, 'connector', E'dp1713-p3b-2', E'DP17系列 航空插座 3芯(3B)两孔法兰公插座 螺钉压接', E'DP1713/P3B-2', '圆形连接器', E'DP1713/PX-2', null, '{}'::jsonb, 11040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)两孔法兰公插座 螺钉压接', E'["DP1713/P3B-2","DP17",3,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p3b-2' and c.id = '7b9f50ec-be39-5696-b9aa-c6c803ceefbc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3a358f69-4315-52c2-beed-c759b7c6be71'::uuid, 'connector', E'dp1713-p4', E'DP17系列 航空插座 4芯两孔法兰公插座 焊线式', E'DP1713/P4', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯两孔法兰公插座 焊线式', E'["DP1713/P4","DP17",4,"male"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p4' and c.id = '3a358f69-4315-52c2-beed-c759b7c6be71'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ef3e5c0b-f6f7-5d95-aa6f-b9eeb8dd44c4'::uuid, 'connector', E'dp1713-p4b-2', E'DP17系列 航空插座 4芯(4B)两孔法兰公插座 螺钉压接', E'DP1713/P4B-2', '圆形连接器', E'DP1713/PX-2', null, '{}'::jsonb, 11060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)两孔法兰公插座 螺钉压接', E'["DP1713/P4B-2","DP17",4,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p4b-2' and c.id = 'ef3e5c0b-f6f7-5d95-aa6f-b9eeb8dd44c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a7b2ccd3-6e72-5c13-b99f-e3539957b42a'::uuid, 'connector', E'dp1713-p5', E'DP17系列 航空插座 5芯两孔法兰公插座 焊线式', E'DP1713/P5', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯两孔法兰公插座 焊线式', E'["DP1713/P5","DP17",5,"male"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p5' and c.id = 'a7b2ccd3-6e72-5c13-b99f-e3539957b42a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a0bbaccd-088c-538a-877e-88cc37d39f5c'::uuid, 'connector', E'dp1713-p5-2', E'DP17系列 航空插座 5芯两孔法兰公插座 螺钉压接', E'DP1713/P5-2', '圆形连接器', E'DP1713/PX-2', null, '{}'::jsonb, 11080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯两孔法兰公插座 螺钉压接', E'["DP1713/P5-2","DP17",5,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p5-2' and c.id = 'a0bbaccd-088c-538a-877e-88cc37d39f5c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1edd7bdc-a8d5-5471-ad00-0acb013c29bf'::uuid, 'connector', E'dp1713-p6', E'DP17系列 航空插座 6芯两孔法兰公插座 焊线式', E'DP1713/P6', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 6芯两孔法兰公插座 焊线式', E'["DP1713/P6","DP17",6,"male"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p6' and c.id = '1edd7bdc-a8d5-5471-ad00-0acb013c29bf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('57e06f3a-63c4-5fb9-b9a4-3e79f6e12fb2'::uuid, 'connector', E'dp1713-p7', E'DP17系列 航空插座 7芯两孔法兰公插座 焊线式', E'DP1713/P7', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯两孔法兰公插座 焊线式', E'["DP1713/P7","DP17",7,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p7' and c.id = '57e06f3a-63c4-5fb9-b9a4-3e79f6e12fb2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('55be9836-6000-5c97-b25a-bcb62f804c29'::uuid, 'connector', E'dp1713-p9', E'DP17系列 航空插座 9芯两孔法兰公插座 焊线式', E'DP1713/P9', '圆形连接器', E'DP1713/PX', null, '{}'::jsonb, 11110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯两孔法兰公插座 焊线式', E'["DP1713/P9","DP17",9,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-p9' and c.id = '55be9836-6000-5c97-b25a-bcb62f804c29'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('711b3609-2058-585d-b054-669d01421036'::uuid, 'connector', E'dp1713-s10', E'DP17系列 航空插座 10芯两孔法兰母插座 焊线式', E'DP1713/S10', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯两孔法兰母插座 焊线式', E'["DP1713/S10","DP17",10,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s10' and c.id = '711b3609-2058-585d-b054-669d01421036'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f2f542ac-3abe-54cb-84c3-8c4c8088fa52'::uuid, 'connector', E'dp1713-s2', E'DP17系列 航空插座 2芯两孔法兰母插座 焊线式', E'DP1713/S2', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯两孔法兰母插座 焊线式', E'["DP1713/S2","DP17",2,"female"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s2' and c.id = 'f2f542ac-3abe-54cb-84c3-8c4c8088fa52'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd6ca748-dab9-5366-9204-7841668d653b'::uuid, 'connector', E'dp1713-s2b-2', E'DP17系列 航空插座 2芯(2B)两孔法兰母插座 螺钉压接', E'DP1713/S2B-2', '圆形连接器', E'DP1713/SX-2', null, '{}'::jsonb, 11140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)两孔法兰母插座 螺钉压接', E'["DP1713/S2B-2","DP17",2,"female"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s2b-2' and c.id = 'dd6ca748-dab9-5366-9204-7841668d653b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dc96b3e2-80c9-5876-87ac-0d78a834173f'::uuid, 'connector', E'dp1713-s3', E'DP17系列 航空插座 3芯两孔法兰母插座 焊线式', E'DP1713/S3', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯两孔法兰母插座 焊线式', E'["DP1713/S3","DP17",3,"female"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s3' and c.id = 'dc96b3e2-80c9-5876-87ac-0d78a834173f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('972dc818-2443-5d8b-8419-fe2d85c29b0a'::uuid, 'connector', E'dp1713-s3b', E'DP17系列 航空插座 3B芯两孔法兰母插座 焊线式', E'DP1713/S3B', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3B芯两孔法兰母插座 焊线式', E'["DP1713/S3B","DP17",3,"female"]', 0, '元/个', 4.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s3b' and c.id = '972dc818-2443-5d8b-8419-fe2d85c29b0a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('314ab4fe-fd49-550c-be71-f674bf4e2a6d'::uuid, 'connector', E'dp1713-s3b-2', E'DP17系列 航空插座 3芯(3B)两孔法兰母插座 螺钉压接', E'DP1713/S3B-2', '圆形连接器', E'DP1713/SX-2', null, '{}'::jsonb, 11170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)两孔法兰母插座 螺钉压接', E'["DP1713/S3B-2","DP17",3,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s3b-2' and c.id = '314ab4fe-fd49-550c-be71-f674bf4e2a6d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('41ed93a8-d817-5e43-a891-9f03c26aba7a'::uuid, 'connector', E'dp1713-s4', E'DP17系列 航空插座 4芯两孔法兰母插座 焊线式', E'DP1713/S4', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯两孔法兰母插座 焊线式', E'["DP1713/S4","DP17",4,"female"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s4' and c.id = '41ed93a8-d817-5e43-a891-9f03c26aba7a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aaebf018-38f8-57d4-91af-6e86d5b08ece'::uuid, 'connector', E'dp1713-s4b-2', E'DP17系列 航空插座 4芯(4B)两孔法兰母插座 螺钉压接', E'DP1713/S4B-2', '圆形连接器', E'DP1713/SX-2', null, '{}'::jsonb, 11190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)两孔法兰母插座 螺钉压接', E'["DP1713/S4B-2","DP17",4,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s4b-2' and c.id = 'aaebf018-38f8-57d4-91af-6e86d5b08ece'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('48355b8e-77fb-5676-8dee-8768113953c7'::uuid, 'connector', E'dp1713-s5', E'DP17系列 航空插座 5芯两孔法兰母插座 焊线式', E'DP1713/S5', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯两孔法兰母插座 焊线式', E'["DP1713/S5","DP17",5,"female"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s5' and c.id = '48355b8e-77fb-5676-8dee-8768113953c7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('98b6f5ff-7787-5679-862e-cefcf56472d9'::uuid, 'connector', E'dp1713-s5-2', E'DP17系列 航空插座 5芯两孔法兰母插座 螺钉压接', E'DP1713/S5-2', '圆形连接器', E'DP1713/SX-2', null, '{}'::jsonb, 11210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯两孔法兰母插座 螺钉压接', E'["DP1713/S5-2","DP17",5,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s5-2' and c.id = '98b6f5ff-7787-5679-862e-cefcf56472d9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aa1c7a3a-b295-5e82-a5e0-0cbcefd1b64b'::uuid, 'connector', E'dp1713-s5-a', E'DP17系列 航空插座 5芯 后螺母母插座 焊线式 焊杯口都朝外', E'DP1713/S5-A', '圆形连接器', E'DP1713/SX-A', null, '{}'::jsonb, 11220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯 后螺母母插座 焊线式 焊杯口都朝外', E'["DP1713/S5-A","DP17",5,"female"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s5-a' and c.id = 'aa1c7a3a-b295-5e82-a5e0-0cbcefd1b64b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('969fc5df-934f-5390-8a1b-0e2ca31e16d2'::uuid, 'connector', E'dp1713-s6', E'DP17系列 航空插座 6芯两孔法兰母插座 焊线式', E'DP1713/S6', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 6芯两孔法兰母插座 焊线式', E'["DP1713/S6","DP17",6,"female"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s6' and c.id = '969fc5df-934f-5390-8a1b-0e2ca31e16d2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e31ed1c8-149d-5734-8dec-2c3994730ca5'::uuid, 'connector', E'dp1713-s7', E'DP17系列 航空插座 7芯两孔法兰母插座 焊线式', E'DP1713/S7', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯两孔法兰母插座 焊线式', E'["DP1713/S7","DP17",7,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s7' and c.id = 'e31ed1c8-149d-5734-8dec-2c3994730ca5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('58c96407-c946-525d-a441-fec4bd0526cd'::uuid, 'connector', E'dp1713-s9', E'DP17系列 航空插座 9芯两孔法兰母插座 焊线式', E'DP1713/S9', '圆形连接器', E'DP1713/SX', null, '{}'::jsonb, 11250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯两孔法兰母插座 焊线式', E'["DP1713/S9","DP17",9,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1713-s9' and c.id = '58c96407-c946-525d-a441-fec4bd0526cd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('807a3b6b-7a3d-5c6d-8bc1-26123d950be6'::uuid, 'connector', E'dp1714-p10', E'DP17系列 航空插座 10芯方形法兰公插座 焊线式', E'DP1714/P10', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯方形法兰公插座 焊线式', E'["DP1714/P10","DP17",10,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p10' and c.id = '807a3b6b-7a3d-5c6d-8bc1-26123d950be6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a5eb614c-96f1-5d62-87ad-5536d84e0297'::uuid, 'connector', E'dp1714-p2', E'DP17系列 航空插座 2芯方形法兰公插座 焊线式', E'DP1714/P2', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯方形法兰公插座 焊线式', E'["DP1714/P2","DP17",2,"male"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p2' and c.id = 'a5eb614c-96f1-5d62-87ad-5536d84e0297'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c31286f8-7508-50f7-a195-63db17436db1'::uuid, 'connector', E'dp1714-p2b-2', E'DP17系列 航空插座 2芯(2B)方形法兰公插座 螺钉压接', E'DP1714/P2B-2', '圆形连接器', E'DP1714/PX-2', null, '{}'::jsonb, 11280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)方形法兰公插座 螺钉压接', E'["DP1714/P2B-2","DP17",2,"male"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p2b-2' and c.id = 'c31286f8-7508-50f7-a195-63db17436db1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('521a2560-1bc5-50d7-bc51-8aaf2125ff65'::uuid, 'connector', E'dp1714-p3', E'DP17系列 航空插座 3芯方形法兰公插座 焊线式', E'DP1714/P3', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯方形法兰公插座 焊线式', E'["DP1714/P3","DP17",3,"male"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p3' and c.id = '521a2560-1bc5-50d7-bc51-8aaf2125ff65'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('462dc1cd-0ffc-5d3f-afd1-a6a8fb2cbcf0'::uuid, 'connector', E'dp1714-p3b-2', E'DP17系列 航空插座 3芯(3B)方形法兰公插座 螺钉压接', E'DP1714/P3B-2', '圆形连接器', E'DP1714/PX-2', null, '{}'::jsonb, 11300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)方形法兰公插座 螺钉压接', E'["DP1714/P3B-2","DP17",3,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p3b-2' and c.id = '462dc1cd-0ffc-5d3f-afd1-a6a8fb2cbcf0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('65d3cd85-e4a2-5a25-b2c4-fa14e12d2010'::uuid, 'connector', E'dp1714-p4', E'DP17系列 航空插座 4芯方形法兰公插座 焊线式', E'DP1714/P4', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯方形法兰公插座 焊线式', E'["DP1714/P4","DP17",4,"male"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p4' and c.id = '65d3cd85-e4a2-5a25-b2c4-fa14e12d2010'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0bf3548a-456c-538c-bd51-caee6aeb392e'::uuid, 'connector', E'dp1714-p4b-2', E'DP17系列 航空插座 4芯(4B)方形法兰公插座 螺钉压接', E'DP1714/P4B-2', '圆形连接器', E'DP1714/PX-2', null, '{}'::jsonb, 11320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)方形法兰公插座 螺钉压接', E'["DP1714/P4B-2","DP17",4,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p4b-2' and c.id = '0bf3548a-456c-538c-bd51-caee6aeb392e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3208c323-4504-59d9-a458-c373c251f589'::uuid, 'connector', E'dp1714-p5', E'DP17系列 航空插座 5芯方形法兰公插座 焊线式', E'DP1714/P5', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯方形法兰公插座 焊线式', E'["DP1714/P5","DP17",5,"male"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p5' and c.id = '3208c323-4504-59d9-a458-c373c251f589'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a567e0d5-2f8c-5797-9318-54d2b02f0c29'::uuid, 'connector', E'dp1714-p5-2', E'DP17系列 航空插座 5芯方形法兰公插座 螺钉压接', E'DP1714/P5-2', '圆形连接器', E'DP1714/PX-2', null, '{}'::jsonb, 11340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯方形法兰公插座 螺钉压接', E'["DP1714/P5-2","DP17",5,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p5-2' and c.id = 'a567e0d5-2f8c-5797-9318-54d2b02f0c29'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('691ec45b-bbaa-522d-9203-c757948c9579'::uuid, 'connector', E'dp1714-p6', E'DP17系列 航空插座 6芯方形法兰公插座 焊线式', E'DP1714/P6', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 6芯方形法兰公插座 焊线式', E'["DP1714/P6","DP17",6,"male"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p6' and c.id = '691ec45b-bbaa-522d-9203-c757948c9579'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e752f3cb-8464-566f-a0d1-18ee1642d693'::uuid, 'connector', E'dp1714-p7', E'DP17系列 航空插座 7芯方形法兰公插座 焊线式', E'DP1714/P7', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯方形法兰公插座 焊线式', E'["DP1714/P7","DP17",7,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p7' and c.id = 'e752f3cb-8464-566f-a0d1-18ee1642d693'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('911db1fd-5037-506d-9d29-f6b073e5fe80'::uuid, 'connector', E'dp1714-p9', E'DP17系列 航空插座 9芯方形法兰公插座 焊线式', E'DP1714/P9', '圆形连接器', E'DP1714/PX', null, '{}'::jsonb, 11370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯方形法兰公插座 焊线式', E'["DP1714/P9","DP17",9,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-p9' and c.id = '911db1fd-5037-506d-9d29-f6b073e5fe80'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3bca9401-65a6-5e6f-b553-7195e865e3ee'::uuid, 'connector', E'dp1714-s10', E'DP17系列 航空插座 10芯方形法兰母插座 焊线式', E'DP1714/S10', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯方形法兰母插座 焊线式', E'["DP1714/S10","DP17",10,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s10' and c.id = '3bca9401-65a6-5e6f-b553-7195e865e3ee'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c515c985-525f-5d81-82ea-c2e8d034163c'::uuid, 'connector', E'dp1714-s2', E'DP17系列 航空插座 2芯方形法兰母插座 焊线式', E'DP1714/S2', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯方形法兰母插座 焊线式', E'["DP1714/S2","DP17",2,"female"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s2' and c.id = 'c515c985-525f-5d81-82ea-c2e8d034163c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ebf17c2e-cfa2-55d5-b722-b34553078cea'::uuid, 'connector', E'dp1714-s2b-2', E'DP17系列 航空插座 2芯(2B)方形法兰母插座 螺钉压接', E'DP1714/S2B-2', '圆形连接器', E'DP1714/SX-2', null, '{}'::jsonb, 11400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯(2B)方形法兰母插座 螺钉压接', E'["DP1714/S2B-2","DP17",2,"female"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s2b-2' and c.id = 'ebf17c2e-cfa2-55d5-b722-b34553078cea'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ea494f0a-0e4e-5281-b721-7edb66a16828'::uuid, 'connector', E'dp1714-s2b-bk', E'DP17系列 航空插座 2B芯方形法兰母插座 黑色 焊线式', E'DP1714/S2B-BK', '圆形连接器', E'DP1714/SX-BK', null, '{}'::jsonb, 11410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2B芯方形法兰母插座 黑色 焊线式', E'["DP1714/S2B-BK","DP17",2,"female"]', 0, '元/个', 4.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s2b-bk' and c.id = 'ea494f0a-0e4e-5281-b721-7edb66a16828'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b4b4e8f4-c1ea-58b9-a47b-8396f1a4e2a6'::uuid, 'connector', E'dp1714-s3', E'DP17系列 航空插座 3芯方形法兰母插座 焊线式', E'DP1714/S3', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯方形法兰母插座 焊线式', E'["DP1714/S3","DP17",3,"female"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s3' and c.id = 'b4b4e8f4-c1ea-58b9-a47b-8396f1a4e2a6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e813e0ba-d816-5b68-8b7e-21ee8bfd9a70'::uuid, 'connector', E'dp1714-s3b-2', E'DP17系列 航空插座 3芯(3B)方形法兰母插座 螺钉压接', E'DP1714/S3B-2', '圆形连接器', E'DP1714/SX-2', null, '{}'::jsonb, 11430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯(3B)方形法兰母插座 螺钉压接', E'["DP1714/S3B-2","DP17",3,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s3b-2' and c.id = 'e813e0ba-d816-5b68-8b7e-21ee8bfd9a70'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3ac0c504-9339-5837-93a7-180d61a5b338'::uuid, 'connector', E'dp1714-s3b-bk', E'DP17系列 航空插座 3芯方形法兰母插座 黑色 焊线式', E'DP1714/S3B-BK', '圆形连接器', E'DP1714/SX-BK', null, '{}'::jsonb, 11440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯方形法兰母插座 黑色 焊线式', E'["DP1714/S3B-BK","DP17",3,"female"]', 0, '元/个', 4.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s3b-bk' and c.id = '3ac0c504-9339-5837-93a7-180d61a5b338'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0db92a76-4c23-5e31-88f8-23bdc3481527'::uuid, 'connector', E'dp1714-s4', E'DP17系列 航空插座 4芯方形法兰母插座 焊线式', E'DP1714/S4', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯方形法兰母插座 焊线式', E'["DP1714/S4","DP17",4,"female"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s4' and c.id = '0db92a76-4c23-5e31-88f8-23bdc3481527'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1572f173-479e-5b33-8215-9f1af42c232c'::uuid, 'connector', E'dp1714-s4b-2', E'DP17系列 航空插座 4芯(4B)方形法兰母插座 螺钉压接', E'DP1714/S4B-2', '圆形连接器', E'DP1714/SX-2', null, '{}'::jsonb, 11460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯(4B)方形法兰母插座 螺钉压接', E'["DP1714/S4B-2","DP17",4,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s4b-2' and c.id = '1572f173-479e-5b33-8215-9f1af42c232c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bca2995e-035f-5974-8790-59b1732a2018'::uuid, 'connector', E'dp1714-s5', E'DP17系列 航空插座 5芯方形法兰母插座 焊线式', E'DP1714/S5', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯方形法兰母插座 焊线式', E'["DP1714/S5","DP17",5,"female"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s5' and c.id = 'bca2995e-035f-5974-8790-59b1732a2018'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0a50978f-52b2-5ebe-9891-ebfb0ae979aa'::uuid, 'connector', E'dp1714-s5-2', E'DP17系列 航空插座 5芯方形法兰母插座 螺钉压接', E'DP1714/S5-2', '圆形连接器', E'DP1714/SX-2', null, '{}'::jsonb, 11480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯方形法兰母插座 螺钉压接', E'["DP1714/S5-2","DP17",5,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s5-2' and c.id = '0a50978f-52b2-5ebe-9891-ebfb0ae979aa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3a9986ae-4a4d-59a7-9b5b-0821f18ff306'::uuid, 'connector', E'dp1714-s6', E'DP17系列 航空插座 6芯方形法兰母插座 焊线式', E'DP1714/S6', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 6芯方形法兰母插座 焊线式', E'["DP1714/S6","DP17",6,"female"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s6' and c.id = '3a9986ae-4a4d-59a7-9b5b-0821f18ff306'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('471dc0fa-435c-5c0f-9d7d-8b1260388220'::uuid, 'connector', E'dp1714-s7', E'DP17系列 航空插座 7芯方形法兰母插座 焊线式', E'DP1714/S7', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯方形法兰母插座 焊线式', E'["DP1714/S7","DP17",7,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s7' and c.id = '471dc0fa-435c-5c0f-9d7d-8b1260388220'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd6eda6a-89bf-50f1-8cce-dcf006b0432e'::uuid, 'connector', E'dp1714-s9', E'DP17系列 航空插座 9芯方形法兰母插座 焊线式', E'DP1714/S9', '圆形连接器', E'DP1714/SX', null, '{}'::jsonb, 11510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯方形法兰母插座 焊线式', E'["DP1714/S9","DP17",9,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1714-s9' and c.id = 'dd6eda6a-89bf-50f1-8cce-dcf006b0432e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9d1b8ae3-fc5a-5db8-b573-a7dbaa0d0a80'::uuid, 'connector', E'dp1716-p2b-2', E'DP17系列 航空插头 2芯(2B)弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1716/P2B-2', '圆形连接器', E'DP1716/PX-2', null, '{}'::jsonb, 11520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯(2B)弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1716/P2B-2","DP17",2,"male"]', 0, '元/个', 7.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p2b-2' and c.id = '9d1b8ae3-fc5a-5db8-b573-a7dbaa0d0a80'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1b950020-60a9-5bbe-a4f6-6d28e8191be6'::uuid, 'connector', E'dp1716-p3b-2', E'DP17系列 航空插头 3芯(3B)弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1716/P3B-2', '圆形连接器', E'DP1716/PX-2', null, '{}'::jsonb, 11530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯(3B)弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1716/P3B-2","DP17",3,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p3b-2' and c.id = '1b950020-60a9-5bbe-a4f6-6d28e8191be6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ee1e9272-ba52-57fb-8c8a-d801253e8363'::uuid, 'connector', E'dp1716-p4-2', E'DP17系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1716/P4-2', '圆形连接器', E'DP1716/PX-2', null, '{}'::jsonb, 11540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1716/P4-2","DP17",4,"male"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p4-2' and c.id = 'ee1e9272-ba52-57fb-8c8a-d801253e8363'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dc8ac5de-a259-5adf-a7f3-17e290900b2c'::uuid, 'connector', E'dp1716-p4b-2', E'DP17系列 航空插头 4芯(4B)弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1716/P4B-2', '圆形连接器', E'DP1716/PX-2', null, '{}'::jsonb, 11550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯(4B)弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1716/P4B-2","DP17",4,"male"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p4b-2' and c.id = 'dc8ac5de-a259-5adf-a7f3-17e290900b2c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ef643cfd-ddc2-5345-b253-ea18ff40d3eb'::uuid, 'connector', E'dp1716-p5-2', E'DP17系列 航空插头 5芯弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'DP1716/P5-2', '圆形连接器', E'DP1716/PX-2', null, '{}'::jsonb, 11560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯弯式电缆公插头 螺钉压接 电缆直径6-10mm', E'["DP1716/P5-2","DP17",5,"male"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p5-2' and c.id = 'ef643cfd-ddc2-5345-b253-ea18ff40d3eb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ea7f23b3-a63a-568a-aa20-fc062630abe1'::uuid, 'connector', E'dp1716-s2b-2', E'DP17系列 航空插头 2芯(2B)弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1716/S2B-2', '圆形连接器', E'DP1716/SX-2', null, '{}'::jsonb, 11570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯(2B)弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1716/S2B-2","DP17",2,"female"]', 0, '元/个', 7.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s2b-2' and c.id = 'ea7f23b3-a63a-568a-aa20-fc062630abe1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7d226c4c-c707-5aad-8192-e47f9042ad4e'::uuid, 'connector', E'dp1716-s3b-2', E'DP17系列 航空插头 3芯(3B)弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1716/S3B-2', '圆形连接器', E'DP1716/SX-2', null, '{}'::jsonb, 11580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯(3B)弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1716/S3B-2","DP17",3,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s3b-2' and c.id = '7d226c4c-c707-5aad-8192-e47f9042ad4e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('24180792-da0f-5484-8885-40e8d680aaf1'::uuid, 'connector', E'dp1716-s4b-2', E'DP17系列 航空插头 4芯(4B)弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1716/S4B-2', '圆形连接器', E'DP1716/SX-2', null, '{}'::jsonb, 11590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯(4B)弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1716/S4B-2","DP17",4,"female"]', 0, '元/个', 8.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s4b-2' and c.id = '24180792-da0f-5484-8885-40e8d680aaf1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dc74a8cc-9620-5f13-849d-5bde99dae44c'::uuid, 'connector', E'dp1716-s5-2', E'DP17系列 航空插头 5芯弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'DP1716/S5-2', '圆形连接器', E'DP1716/SX-2', null, '{}'::jsonb, 11600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯弯式电缆母插头 螺钉压接 电缆直径6-10mm', E'["DP1716/S5-2","DP17",5,"female"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s5-2' and c.id = 'dc74a8cc-9620-5f13-849d-5bde99dae44c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8ee2a14a-df13-5852-b44d-aa28d16ba641'::uuid, 'connector', E'dp2110-p12-5', E'DP2110/P12 定制款(插头主体换成弯头的内塞直筒) 冷压式', E'DP2110/P12-5', '圆形连接器', E'DP2110/P12-5', null, '{}'::jsonb, 11610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":12,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP2110/P12 定制款(插头主体换成弯头的内塞直筒) 冷压式', E'["DP2110/P12-5","DP21",12,"male"]', 0, '元/个', 6.08, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p12-5' and c.id = '8ee2a14a-df13-5852-b44d-aa28d16ba641'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('134e2773-bc9d-54b6-bf06-aef80b735c25'::uuid, 'connector', E'dp2110-p12-6', E'DP2110/P12 定制款(插头主体换成弯头的内塞直筒)', E'DP2110/P12-6', '圆形连接器', E'DP2110/P12-6', null, '{}'::jsonb, 11620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":12,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP2110/P12 定制款(插头主体换成弯头的内塞直筒)', E'["DP2110/P12-6","DP21",12,"male"]', 0, '元/个', 6.3, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p12-6' and c.id = '134e2773-bc9d-54b6-bf06-aef80b735c25'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c9e39241-061f-53dd-a303-41bb0efbde54'::uuid, 'connector', E'dp2110-p2-2', E'DP21系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2110/P2-2', '圆形连接器', E'DP2110/PX-2', null, '{}'::jsonb, 11630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2110/P2-2","DP21",2,"male"]', 0, '元/个', 5.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p2-2' and c.id = 'c9e39241-061f-53dd-a303-41bb0efbde54'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('01df22b1-e673-5aa2-9ca0-af86f7021ba0'::uuid, 'connector', E'dp2110-p2-2-bk', E'DP21系列 航空插头 2芯直式电缆公插头 全黑色 螺钉压接 电缆直径7-12mm', E'DP2110/P2-2-BK', '圆形连接器', E'DP2110/P2-2-BK', null, '{}'::jsonb, 11640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯直式电缆公插头 全黑色 螺钉压接 电缆直径7-12mm', E'["DP2110/P2-2-BK","DP21",2,"male"]', 0, '元/个', 5.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p2-2-bk' and c.id = '01df22b1-e673-5aa2-9ca0-af86f7021ba0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ba193c57-cf7e-52ff-b0e9-27060616feb5'::uuid, 'connector', E'dp2110-p3-2', E'DP21系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2110/P3-2', '圆形连接器', E'DP2110/PX-2', null, '{}'::jsonb, 11650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2110/P3-2","DP21",3,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p3-2' and c.id = 'ba193c57-cf7e-52ff-b0e9-27060616feb5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b529003c-d9c0-56f2-b2be-2444ef4fdfbd'::uuid, 'connector', E'dp2110-p4-2', E'DP21系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2110/P4-2', '圆形连接器', E'DP2110/PX-2', null, '{}'::jsonb, 11660, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2110/P4-2","DP21",4,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p4-2' and c.id = 'b529003c-d9c0-56f2-b2be-2444ef4fdfbd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8127ad2d-71f6-5812-aeab-1cfe03157c8a'::uuid, 'connector', E'dp2110-p5-2', E'DP21系列 航空插头 5芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2110/P5-2', '圆形连接器', E'DP2110/PX-2', null, '{}'::jsonb, 11670, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2110/P5-2","DP21",5,"male"]', 0, '元/个', 6.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p5-2' and c.id = '8127ad2d-71f6-5812-aeab-1cfe03157c8a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('406c9380-f615-5f8d-9efd-1bdf05ebce79'::uuid, 'connector', E'dp2110-p7-2', E'DP21系列 航空插头 7芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2110/P7-2', '圆形连接器', E'DP2110/PX-2', null, '{}'::jsonb, 11680, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2110/P7-2","DP21",7,"male"]', 0, '元/个', 9.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p7-2' and c.id = '406c9380-f615-5f8d-9efd-1bdf05ebce79'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('977fcec8-0c30-5d97-93de-27a5a374f622'::uuid, 'connector', E'dp2110-p9-2', E'DP21系列 航空插头 9芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2110/P9-2', '圆形连接器', E'DP2110/PX-2', null, '{}'::jsonb, 11690, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 9芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2110/P9-2","DP21",9,"male"]', 0, '元/个', 10.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p9-2' and c.id = '977fcec8-0c30-5d97-93de-27a5a374f622'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3f875c4e-d7b2-5cfd-bbda-5d8f196246b4'::uuid, 'connector', E'dp2110-s2-2', E'DP21系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2110/S2-2', '圆形连接器', E'DP2110/SX-2', null, '{}'::jsonb, 11700, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2110/S2-2","DP21",2,"female"]', 0, '元/个', 5.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s2-2' and c.id = '3f875c4e-d7b2-5cfd-bbda-5d8f196246b4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4f07e253-5818-5da6-862e-a3d9dc088f8d'::uuid, 'connector', E'dp2110-s3-2', E'DP21系列 航空插头 3芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2110/S3-2', '圆形连接器', E'DP2110/SX-2', null, '{}'::jsonb, 11710, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2110/S3-2","DP21",3,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s3-2' and c.id = '4f07e253-5818-5da6-862e-a3d9dc088f8d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3d8e3e11-6022-597a-92b9-01bbac8c477f'::uuid, 'connector', E'dp2110-s4-2', E'DP21系列 航空插头 4芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2110/S4-2', '圆形连接器', E'DP2110/SX-2', null, '{}'::jsonb, 11720, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2110/S4-2","DP21",4,"female"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s4-2' and c.id = '3d8e3e11-6022-597a-92b9-01bbac8c477f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1af3ab42-336e-5239-b1a4-0e65864cf7cf'::uuid, 'connector', E'dp2110-s5-2', E'DP21系列 航空插头 5芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2110/S5-2', '圆形连接器', E'DP2110/SX-2', null, '{}'::jsonb, 11730, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2110/S5-2","DP21",5,"female"]', 0, '元/个', 6.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s5-2' and c.id = '1af3ab42-336e-5239-b1a4-0e65864cf7cf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('81cc947c-3dc6-56df-bec0-fb8e8661164b'::uuid, 'connector', E'dp2110-s7-2', E'DP21系列 航空插头 7芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2110/S7-2', '圆形连接器', E'DP2110/SX-2', null, '{}'::jsonb, 11740, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2110/S7-2","DP21",7,"female"]', 0, '元/个', 9.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s7-2' and c.id = '81cc947c-3dc6-56df-bec0-fb8e8661164b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0c59ba7d-e2be-5530-b0b9-f0d902159b79'::uuid, 'connector', E'dp2110-s9-2', E'DP21系列 航空插头 9芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2110/S9-2', '圆形连接器', E'DP2110/SX-2', null, '{}'::jsonb, 11750, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 9芯直式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2110/S9-2","DP21",9,"female"]', 0, '元/个', 10.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s9-2' and c.id = '0c59ba7d-e2be-5530-b0b9-f0d902159b79'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0856cd9a-b86b-5ef7-9716-cb5000516dd9'::uuid, 'connector', E'dp2111-p2-2', E'DP21系列 航空插座 2芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'DP2111/P2-2', '圆形连接器', E'DP2111/PX-2', null, '{}'::jsonb, 11760, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'["DP2111/P2-2","DP21",2,"male"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p2-2' and c.id = '0856cd9a-b86b-5ef7-9716-cb5000516dd9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('82a0a493-c678-5c18-835e-b6c40d3460e1'::uuid, 'connector', E'dp2111-p3-2', E'DP21系列 航空插座 3芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'DP2111/P3-2', '圆形连接器', E'DP2111/PX-2', null, '{}'::jsonb, 11770, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'["DP2111/P3-2","DP21",3,"male"]', 0, '元/个', 7, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p3-2' and c.id = '82a0a493-c678-5c18-835e-b6c40d3460e1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('522f6eab-e06f-5e18-ac0b-4ed29df5cc01'::uuid, 'connector', E'dp2111-p4-2', E'DP21系列 航空插座 4芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'DP2111/P4-2', '圆形连接器', E'DP2111/PX-2', null, '{}'::jsonb, 11780, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'["DP2111/P4-2","DP21",4,"male"]', 0, '元/个', 7.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p4-2' and c.id = '522f6eab-e06f-5e18-ac0b-4ed29df5cc01'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f6c5b623-94a6-56b8-b34e-d3b49f487cc2'::uuid, 'connector', E'dp2111-p5-2', E'DP21系列 航空插座 5芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'DP2111/P5-2', '圆形连接器', E'DP2111/PX-2', null, '{}'::jsonb, 11790, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'["DP2111/P5-2","DP21",5,"male"]', 0, '元/个', 7.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p5-2' and c.id = 'f6c5b623-94a6-56b8-b34e-d3b49f487cc2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('435ba479-19ca-5430-9d5e-63d0366c5f94'::uuid, 'connector', E'dp2111-p7-2', E'DP21系列 航空插座 7芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'DP2111/P7-2', '圆形连接器', E'DP2111/PX-2', null, '{}'::jsonb, 11800, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'["DP2111/P7-2","DP21",7,"male"]', 0, '元/个', 10.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p7-2' and c.id = '435ba479-19ca-5430-9d5e-63d0366c5f94'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4dad45f7-8c43-51af-8186-8e6c4edd1e09'::uuid, 'connector', E'dp2111-p9-2', E'DP21系列 航空插座 9芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'DP2111/P9-2', '圆形连接器', E'DP2111/PX-2', null, '{}'::jsonb, 11810, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯电缆对接公插座 螺钉压接 电缆直径7-12mm', E'["DP2111/P9-2","DP21",9,"male"]', 0, '元/个', 11.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p9-2' and c.id = '4dad45f7-8c43-51af-8186-8e6c4edd1e09'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('314ee13f-00d4-500f-b091-21c8266c0d97'::uuid, 'connector', E'dp2111-s2-2', E'DP21系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'DP2111/S2-2', '圆形连接器', E'DP2111/SX-2', null, '{}'::jsonb, 11820, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'["DP2111/S2-2","DP21",2,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s2-2' and c.id = '314ee13f-00d4-500f-b091-21c8266c0d97'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('88199e6e-401d-5f5e-b05f-b98e6db0d1c7'::uuid, 'connector', E'dp2111-s2-2-bk', E'DP21系列 航空插座 2芯电缆对接母插座 全黑色 螺钉压接 电缆直径7-12mm', E'DP2111/S2-2-BK', '圆形连接器', E'DP2111/S2-2-BK', null, '{}'::jsonb, 11830, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯电缆对接母插座 全黑色 螺钉压接 电缆直径7-12mm', E'["DP2111/S2-2-BK","DP21",2,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s2-2-bk' and c.id = '88199e6e-401d-5f5e-b05f-b98e6db0d1c7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6316cec9-5785-51e3-8fde-12f45f599447'::uuid, 'connector', E'dp2111-s3-2', E'DP21系列 航空插座 3芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'DP2111/S3-2', '圆形连接器', E'DP2111/SX-2', null, '{}'::jsonb, 11840, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'["DP2111/S3-2","DP21",3,"female"]', 0, '元/个', 7, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s3-2' and c.id = '6316cec9-5785-51e3-8fde-12f45f599447'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dce70a3b-8df0-5d10-a3cf-5c9988cb063f'::uuid, 'connector', E'dp2111-s4-2', E'DP21系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'DP2111/S4-2', '圆形连接器', E'DP2111/SX-2', null, '{}'::jsonb, 11850, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'["DP2111/S4-2","DP21",4,"female"]', 0, '元/个', 7, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s4-2' and c.id = 'dce70a3b-8df0-5d10-a3cf-5c9988cb063f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9625abb0-758f-548b-9ce3-0fad3bf159c8'::uuid, 'connector', E'dp2111-s5-2', E'DP21系列 航空插座 5芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'DP2111/S5-2', '圆形连接器', E'DP2111/SX-2', null, '{}'::jsonb, 11860, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'["DP2111/S5-2","DP21",5,"female"]', 0, '元/个', 7.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s5-2' and c.id = '9625abb0-758f-548b-9ce3-0fad3bf159c8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c7541456-61f9-5868-b23e-59d7297ca980'::uuid, 'connector', E'dp2111-s7-2', E'DP21系列 航空插座 7芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'DP2111/S7-2', '圆形连接器', E'DP2111/SX-2', null, '{}'::jsonb, 11870, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'["DP2111/S7-2","DP21",7,"female"]', 0, '元/个', 10.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s7-2' and c.id = 'c7541456-61f9-5868-b23e-59d7297ca980'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0c3aae6f-3ae2-5e55-8336-4d59b0044815'::uuid, 'connector', E'dp2111-s7-2-sr', E'DP21系列 航空插座 7芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'DP2111/S7-2-SR', '圆形连接器', E'DP2111/SX-2-SR', null, '{}'::jsonb, 11880, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'["DP2111/S7-2-SR","DP21",7,"female"]', 0, '元/个', 10.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s7-2-sr' and c.id = '0c3aae6f-3ae2-5e55-8336-4d59b0044815'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('282fb253-b4f8-5295-b99c-4c5024a8b9ac'::uuid, 'connector', E'dp2111-s9-2', E'DP21系列 航空插座 9芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'DP2111/S9-2', '圆形连接器', E'DP2111/SX-2', null, '{}'::jsonb, 11890, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯电缆对接母插座 螺钉压接 电缆直径7-12mm', E'["DP2111/S9-2","DP21",9,"female"]', 0, '元/个', 11.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s9-2' and c.id = '282fb253-b4f8-5295-b99c-4c5024a8b9ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d3ee4b06-c4cf-5a5a-9c7c-fa82f314f9db'::uuid, 'connector', E'dp2112-p12', E'DP21系列 航空插座 12芯后螺母公插座 焊线式', E'DP2112/P12', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 11900, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯后螺母公插座 焊线式', E'["DP2112/P12","DP21",12,"male"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p12' and c.id = 'd3ee4b06-c4cf-5a5a-9c7c-fa82f314f9db'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('321dcf21-4641-5b2c-8b01-e54f9d6b9cd8'::uuid, 'connector', E'dp2112-p2', E'DP21系列 航空插座 2芯后螺母公插座 焊线式', E'DP2112/P2', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 11910, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯后螺母公插座 焊线式', E'["DP2112/P2","DP21",2,"male"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p2' and c.id = '321dcf21-4641-5b2c-8b01-e54f9d6b9cd8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4dbcb141-c5f4-5f87-91bb-367f35f23f84'::uuid, 'connector', E'dp2112-p2-2', E'DP21系列 航空插座 2芯后螺母公插座 螺钉压接', E'DP2112/P2-2', '圆形连接器', E'DP2112/PX-2', null, '{}'::jsonb, 11920, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯后螺母公插座 螺钉压接', E'["DP2112/P2-2","DP21",2,"male"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p2-2' and c.id = '4dbcb141-c5f4-5f87-91bb-367f35f23f84'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7a17266d-077d-564c-a547-f15537ffce93'::uuid, 'connector', E'dp2112-p3', E'DP21系列 航空插座 3芯后螺母公插座 焊线式', E'DP2112/P3', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 11930, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯后螺母公插座 焊线式', E'["DP2112/P3","DP21",3,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p3' and c.id = '7a17266d-077d-564c-a547-f15537ffce93'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('efa53e5f-f93e-5135-b70a-a50e9f33e047'::uuid, 'connector', E'dp2112-p3-2', E'DP21系列 航空插座 3芯后螺母公插座 螺钉压接', E'DP2112/P3-2', '圆形连接器', E'DP2112/PX-2', null, '{}'::jsonb, 11940, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯后螺母公插座 螺钉压接', E'["DP2112/P3-2","DP21",3,"male"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p3-2' and c.id = 'efa53e5f-f93e-5135-b70a-a50e9f33e047'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3e6a1ea3-e327-58e6-bb2c-34af18ff2bbd'::uuid, 'connector', E'dp2112-p4', E'DP21系列 航空插座 4芯后螺母公插座 焊线式', E'DP2112/P4', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 11950, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯后螺母公插座 焊线式', E'["DP2112/P4","DP21",4,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p4' and c.id = '3e6a1ea3-e327-58e6-bb2c-34af18ff2bbd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2a24d9d6-8562-575f-9e41-8512d1e334bc'::uuid, 'connector', E'dp2112-p4-2', E'DP21系列 航空插座 4芯后螺母公插座 螺钉压接', E'DP2112/P4-2', '圆形连接器', E'DP2112/PX-2', null, '{}'::jsonb, 11960, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯后螺母公插座 螺钉压接', E'["DP2112/P4-2","DP21",4,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p4-2' and c.id = '2a24d9d6-8562-575f-9e41-8512d1e334bc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b8dda72c-d0cf-50d6-a9e8-c5dfd1be835f'::uuid, 'connector', E'dp2112-p5', E'DP21系列 航空插座 5芯后螺母公插座 焊线式', E'DP2112/P5', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 11970, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯后螺母公插座 焊线式', E'["DP2112/P5","DP21",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p5' and c.id = 'b8dda72c-d0cf-50d6-a9e8-c5dfd1be835f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('db54b5ca-3939-5239-9982-9afe328e5d04'::uuid, 'connector', E'dp2112-p5-2', E'DP21系列 航空插座 5芯后螺母公插座 螺钉压接', E'DP2112/P5-2', '圆形连接器', E'DP2112/PX-2', null, '{}'::jsonb, 11980, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯后螺母公插座 螺钉压接', E'["DP2112/P5-2","DP21",5,"male"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p5-2' and c.id = 'db54b5ca-3939-5239-9982-9afe328e5d04'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('63482a2a-6756-5a39-9fcd-4fdeeee6a610'::uuid, 'connector', E'dp2112-p5b', E'DP21系列 航空插座 5B芯(2大+3小针)后螺母公插座 焊线式', E'DP2112/P5B', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 11990, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)后螺母公插座 焊线式', E'["DP2112/P5B","DP21",5,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p5b' and c.id = '63482a2a-6756-5a39-9fcd-4fdeeee6a610'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('52e93c3a-7d2a-5a06-beba-c5e319ecb0bc'::uuid, 'connector', E'dp2112-p5c', E'DP21系列 航空插座 5C芯后螺母公插座 焊线式', E'DP2112/P5C', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 12000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5C芯后螺母公插座 焊线式', E'["DP2112/P5C","DP21",5,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p5c' and c.id = '52e93c3a-7d2a-5a06-beba-c5e319ecb0bc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fcc68bdb-3a2d-5226-ab7f-6deabf1067a4'::uuid, 'connector', E'dp2112-p7', E'DP21系列 航空插座 7芯后螺母公插座 焊线式', E'DP2112/P7', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 12010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯后螺母公插座 焊线式', E'["DP2112/P7","DP21",7,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p7' and c.id = 'fcc68bdb-3a2d-5226-ab7f-6deabf1067a4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4673551c-a0a4-5395-906f-0e9148b98374'::uuid, 'connector', E'dp2112-p7-2', E'DP21系列 航空插座 7芯后螺母公插座 螺钉压接', E'DP2112/P7-2', '圆形连接器', E'DP2112/PX-2', null, '{}'::jsonb, 12020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯后螺母公插座 螺钉压接', E'["DP2112/P7-2","DP21",7,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p7-2' and c.id = '4673551c-a0a4-5395-906f-0e9148b98374'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('498010bd-dc68-584b-ae19-379ab6b5af42'::uuid, 'connector', E'dp2112-p8', E'DP21系列 航空插座 8芯 后螺母公插座 焊线式', E'DP2112/P8', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 12030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 后螺母公插座 焊线式', E'["DP2112/P8","DP21",8,"male"]', 0, '元/个', 6.3, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p8' and c.id = '498010bd-dc68-584b-ae19-379ab6b5af42'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('81edb8d8-6294-54bf-b6ca-fd8582d0f384'::uuid, 'connector', E'dp2112-p9', E'DP21系列 航空插座 9芯后螺母公插座 焊线式', E'DP2112/P9', '圆形连接器', E'DP2112/PX', null, '{}'::jsonb, 12040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯后螺母公插座 焊线式', E'["DP2112/P9","DP21",9,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p9' and c.id = '81edb8d8-6294-54bf-b6ca-fd8582d0f384'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('001d3697-aa4f-5a40-938a-4f1f55717e8b'::uuid, 'connector', E'dp2112-p9-2', E'DP21系列 航空插座 9芯后螺母公插座 螺钉压接', E'DP2112/P9-2', '圆形连接器', E'DP2112/PX-2', null, '{}'::jsonb, 12050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯后螺母公插座 螺钉压接', E'["DP2112/P9-2","DP21",9,"male"]', 0, '元/个', 10.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-p9-2' and c.id = '001d3697-aa4f-5a40-938a-4f1f55717e8b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7d0c5e31-48da-5e60-afb4-860d58ecf6b7'::uuid, 'connector', E'dp2112-s12', E'DP21系列 航空插座 12芯后螺母母插座 焊线式', E'DP2112/S12', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯后螺母母插座 焊线式', E'["DP2112/S12","DP21",12,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s12' and c.id = '7d0c5e31-48da-5e60-afb4-860d58ecf6b7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('09441d78-6b26-5303-8de7-549dc0faaa3c'::uuid, 'connector', E'dp2112-s12-6', E'DP2112/S12 后螺母插座 焊线式(带防尘盖)', E'DP2112/S12-6', '圆形连接器', E'DP2112/S12-6', null, '{}'::jsonb, 12070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":12,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP2112/S12 后螺母插座 焊线式(带防尘盖)', E'["DP2112/S12-6","DP21",12,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s12-6' and c.id = '09441d78-6b26-5303-8de7-549dc0faaa3c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9f41578c-bae5-5178-b3bf-863b4e572e21'::uuid, 'connector', E'dp2112-s15', E'DP21系列 航空插座 15芯后螺母母插座 焊线式', E'DP2112/S15', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":15,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 15芯后螺母母插座 焊线式', E'["DP2112/S15","DP21",15,"female"]', 0, '元/个', 7.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s15' and c.id = '9f41578c-bae5-5178-b3bf-863b4e572e21'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9b3837dd-38b6-541f-bd4f-ef1d7400eef0'::uuid, 'connector', E'dp2112-s2', E'DP21系列 航空插座 2芯后螺母母插座 焊线式', E'DP2112/S2', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯后螺母母插座 焊线式', E'["DP2112/S2","DP21",2,"female"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s2' and c.id = '9b3837dd-38b6-541f-bd4f-ef1d7400eef0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4ead9f26-ff30-5df5-96a4-141eeab08a90'::uuid, 'connector', E'dp2112-s2-2', E'DP21系列 航空插座 2芯后螺母母插座 螺钉压接', E'DP2112/S2-2', '圆形连接器', E'DP2112/SX-2', null, '{}'::jsonb, 12100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯后螺母母插座 螺钉压接', E'["DP2112/S2-2","DP21",2,"female"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s2-2' and c.id = '4ead9f26-ff30-5df5-96a4-141eeab08a90'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e22564ad-8491-5a9c-8ff3-7827eaaa96fa'::uuid, 'connector', E'dp2112-s2-2-bk', E'DP21系列 航空插座 2芯后螺母母插座 全黑色 螺钉压接', E'DP2112/S2-2-BK', '圆形连接器', E'DP2112/S2-2-BK', null, '{}'::jsonb, 12110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯后螺母母插座 全黑色 螺钉压接', E'["DP2112/S2-2-BK","DP21",2,"female"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s2-2-bk' and c.id = 'e22564ad-8491-5a9c-8ff3-7827eaaa96fa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('592d9da0-1d81-58a7-8f8f-de3c2f5f8eb9'::uuid, 'connector', E'dp2112-s3', E'DP21系列 航空插座 3芯后螺母母插座 焊线式', E'DP2112/S3', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯后螺母母插座 焊线式', E'["DP2112/S3","DP21",3,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s3' and c.id = '592d9da0-1d81-58a7-8f8f-de3c2f5f8eb9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('217a8b7c-92d8-5ed2-9cd2-f5141dc79551'::uuid, 'connector', E'dp2112-s3-2', E'DP21系列 航空插座 3芯后螺母母插座 螺钉压接', E'DP2112/S3-2', '圆形连接器', E'DP2112/SX-2', null, '{}'::jsonb, 12130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯后螺母母插座 螺钉压接', E'["DP2112/S3-2","DP21",3,"female"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s3-2' and c.id = '217a8b7c-92d8-5ed2-9cd2-f5141dc79551'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e4cdbe26-de7d-5887-a6f6-822adfa5a4cc'::uuid, 'connector', E'dp2112-s4', E'DP21系列 航空插座 4芯后螺母母插座 焊线式', E'DP2112/S4', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯后螺母母插座 焊线式', E'["DP2112/S4","DP21",4,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s4' and c.id = 'e4cdbe26-de7d-5887-a6f6-822adfa5a4cc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7e09f6c3-8a31-5caa-b01d-ec6b4becad8a'::uuid, 'connector', E'dp2112-s4-2', E'DP21系列 航空插座 4芯后螺母母插座 螺钉压接', E'DP2112/S4-2', '圆形连接器', E'DP2112/SX-2', null, '{}'::jsonb, 12150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯后螺母母插座 螺钉压接', E'["DP2112/S4-2","DP21",4,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s4-2' and c.id = '7e09f6c3-8a31-5caa-b01d-ec6b4becad8a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d3103b03-bbb0-5a91-a1f8-84c02fb48afd'::uuid, 'connector', E'dp2112-s5', E'DP21系列 航空插座 5芯后螺母母插座 焊线式', E'DP2112/S5', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯后螺母母插座 焊线式', E'["DP2112/S5","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s5' and c.id = 'd3103b03-bbb0-5a91-a1f8-84c02fb48afd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d76e1259-a6ae-580a-bd95-b1b00017961f'::uuid, 'connector', E'dp2112-s5-2', E'DP21系列 航空插座 5芯后螺母母插座 螺钉压接', E'DP2112/S5-2', '圆形连接器', E'DP2112/SX-2', null, '{}'::jsonb, 12170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯后螺母母插座 螺钉压接', E'["DP2112/S5-2","DP21",5,"female"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s5-2' and c.id = 'd76e1259-a6ae-580a-bd95-b1b00017961f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('851185f6-d6c1-5f39-ae32-0b1f315a5a10'::uuid, 'connector', E'dp2112-s5b', E'DP21系列 航空插座 5B芯(2大+3小针)后螺母母插座 焊线式', E'DP2112/S5B', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)后螺母母插座 焊线式', E'["DP2112/S5B","DP21",5,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s5b' and c.id = '851185f6-d6c1-5f39-ae32-0b1f315a5a10'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d326ee1a-723e-5f0b-b909-1404abacc5b3'::uuid, 'connector', E'dp2112-s5c', E'DP21系列 航空插座 5C芯后螺母母插座 焊线式', E'DP2112/S5C', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5C芯后螺母母插座 焊线式', E'["DP2112/S5C","DP21",5,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s5c' and c.id = 'd326ee1a-723e-5f0b-b909-1404abacc5b3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a584c622-62c5-54d6-a5b6-88e4dea33bc1'::uuid, 'connector', E'dp2112-s6b-bk', E'DP21系列 航空插座 6B芯(2大+4小针)黑色后螺母母插座 焊线式', E'DP2112/S6B-BK', '圆形连接器', E'DP2112/S6B-BK', null, '{}'::jsonb, 12200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 6B芯(2大+4小针)黑色后螺母母插座 焊线式', E'["DP2112/S6B-BK","DP21",6,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s6b-bk' and c.id = 'a584c622-62c5-54d6-a5b6-88e4dea33bc1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('01a83422-baee-59ce-af8d-697489a7aa6b'::uuid, 'connector', E'dp2112-s7', E'DP21系列 航空插座 7芯后螺母母插座 焊线式', E'DP2112/S7', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯后螺母母插座 焊线式', E'["DP2112/S7","DP21",7,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s7' and c.id = '01a83422-baee-59ce-af8d-697489a7aa6b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('88ffaafb-e389-56dc-8856-febf47b30ead'::uuid, 'connector', E'dp2112-s7-2', E'DP21系列 航空插座 7芯后螺母母插座 螺钉压接', E'DP2112/S7-2', '圆形连接器', E'DP2112/SX-2', null, '{}'::jsonb, 12220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯后螺母母插座 螺钉压接', E'["DP2112/S7-2","DP21",7,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s7-2' and c.id = '88ffaafb-e389-56dc-8856-febf47b30ead'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d3ffd454-dedb-5e75-adbe-2198817640c2'::uuid, 'connector', E'dp2112-s8', E'DP21系列 航空插座 8芯 后螺母母插座 焊线式', E'DP2112/S8', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 后螺母母插座 焊线式', E'["DP2112/S8","DP21",8,"female"]', 0, '元/个', 6.3, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s8' and c.id = 'd3ffd454-dedb-5e75-adbe-2198817640c2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1dd683ce-4dff-51fa-8748-230b9d98ad17'::uuid, 'connector', E'dp2112-s9', E'DP21系列 航空插座 9芯后螺母母插座 焊线式', E'DP2112/S9', '圆形连接器', E'DP2112/SX', null, '{}'::jsonb, 12240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯后螺母母插座 焊线式', E'["DP2112/S9","DP21",9,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s9' and c.id = '1dd683ce-4dff-51fa-8748-230b9d98ad17'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('55ced04d-4f6a-59ae-817f-3b8fa67475c7'::uuid, 'connector', E'dp2112-s9-2', E'DP21系列 航空插座 9芯后螺母母插座 螺钉压接', E'DP2112/S9-2', '圆形连接器', E'DP2112/SX-2', null, '{}'::jsonb, 12250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯后螺母母插座 螺钉压接', E'["DP2112/S9-2","DP21",9,"female"]', 0, '元/个', 10.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2112-s9-2' and c.id = '55ced04d-4f6a-59ae-817f-3b8fa67475c7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9e212de9-40a8-552a-b423-d60a463e5f81'::uuid, 'connector', E'dp2113-p12', E'DP21系列 航空插座 12芯两孔法兰公插座 焊线式', E'DP2113/P12', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯两孔法兰公插座 焊线式', E'["DP2113/P12","DP21",12,"male"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p12' and c.id = '9e212de9-40a8-552a-b423-d60a463e5f81'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a1c49d4b-a7b6-5d92-9b1f-6ae23e0e0964'::uuid, 'connector', E'dp2113-p2', E'DP21系列 航空插座 2芯两孔法兰公插座 焊线式', E'DP2113/P2', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯两孔法兰公插座 焊线式', E'["DP2113/P2","DP21",2,"male"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p2' and c.id = 'a1c49d4b-a7b6-5d92-9b1f-6ae23e0e0964'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bd04ddfe-f259-5be6-a6a9-1bb1bed4988a'::uuid, 'connector', E'dp2113-p2-2', E'DP21系列 航空插座 2芯两孔法兰公插座 螺钉压接', E'DP2113/P2-2', '圆形连接器', E'DP2113/PX-2', null, '{}'::jsonb, 12280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯两孔法兰公插座 螺钉压接', E'["DP2113/P2-2","DP21",2,"male"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p2-2' and c.id = 'bd04ddfe-f259-5be6-a6a9-1bb1bed4988a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ddcb219c-71c9-5d2d-bcbd-a5e926c32446'::uuid, 'connector', E'dp2113-p3', E'DP21系列 航空插座 3芯两孔法兰公插座 焊线式', E'DP2113/P3', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯两孔法兰公插座 焊线式', E'["DP2113/P3","DP21",3,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p3' and c.id = 'ddcb219c-71c9-5d2d-bcbd-a5e926c32446'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dea5125d-c7f1-5990-9be6-8b5ac0456fe8'::uuid, 'connector', E'dp2113-p3-2', E'DP21系列 航空插座 3芯两孔法兰公插座 螺钉压接', E'DP2113/P3-2', '圆形连接器', E'DP2113/PX-2', null, '{}'::jsonb, 12300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯两孔法兰公插座 螺钉压接', E'["DP2113/P3-2","DP21",3,"male"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p3-2' and c.id = 'dea5125d-c7f1-5990-9be6-8b5ac0456fe8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('877b0197-3ec3-59c8-b102-1a35656445b2'::uuid, 'connector', E'dp2113-p4', E'DP21系列 航空插座 4芯两孔法兰公插座 焊线式', E'DP2113/P4', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯两孔法兰公插座 焊线式', E'["DP2113/P4","DP21",4,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p4' and c.id = '877b0197-3ec3-59c8-b102-1a35656445b2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f9ddd32f-5db6-5779-b6c0-c2d0c4ff26ab'::uuid, 'connector', E'dp2113-p4-2', E'DP21系列 航空插座 4芯两孔法兰公插座 螺钉压接', E'DP2113/P4-2', '圆形连接器', E'DP2113/PX-2', null, '{}'::jsonb, 12320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯两孔法兰公插座 螺钉压接', E'["DP2113/P4-2","DP21",4,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p4-2' and c.id = 'f9ddd32f-5db6-5779-b6c0-c2d0c4ff26ab'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f99b4c61-8272-52a6-ae23-9ee377e25b79'::uuid, 'connector', E'dp2113-p4-bk', E'DP21系列 航空插座 4芯 两孔法兰公插座 全黑色 焊线式', E'DP2113/P4-BK', '圆形连接器', E'DP2113/PX-BK', null, '{}'::jsonb, 12330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯 两孔法兰公插座 全黑色 焊线式', E'["DP2113/P4-BK","DP21",4,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p4-bk' and c.id = 'f99b4c61-8272-52a6-ae23-9ee377e25b79'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('487e216a-a649-5933-9e13-4ebd1e01f133'::uuid, 'connector', E'dp2113-p5', E'DP21系列 航空插座 5芯两孔法兰公插座 焊线式', E'DP2113/P5', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯两孔法兰公插座 焊线式', E'["DP2113/P5","DP21",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p5' and c.id = '487e216a-a649-5933-9e13-4ebd1e01f133'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6a318a93-dc53-5676-bb67-c412ec8f832e'::uuid, 'connector', E'dp2113-p5-2', E'DP21系列 航空插座 5芯两孔法兰公插座 螺钉压接', E'DP2113/P5-2', '圆形连接器', E'DP2113/PX-2', null, '{}'::jsonb, 12350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯两孔法兰公插座 螺钉压接', E'["DP2113/P5-2","DP21",5,"male"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p5-2' and c.id = '6a318a93-dc53-5676-bb67-c412ec8f832e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('798cbce7-4dac-518e-a36d-c9ae14cf2d4d'::uuid, 'connector', E'dp2113-p5b', E'DP21系列 航空插座 5B芯(2大+3小针)两孔法兰公插座 焊线式', E'DP2113/P5B', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)两孔法兰公插座 焊线式', E'["DP2113/P5B","DP21",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p5b' and c.id = '798cbce7-4dac-518e-a36d-c9ae14cf2d4d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ec031c95-0803-518e-91e4-2c7f1091132b'::uuid, 'connector', E'dp2113-p5c', E'DP21系列 航空插座 5芯两孔法兰公插座 焊线式', E'DP2113/P5C', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯两孔法兰公插座 焊线式', E'["DP2113/P5C","DP21",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p5c' and c.id = 'ec031c95-0803-518e-91e4-2c7f1091132b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5f70bb6b-7c66-588e-a594-d8058665b2ea'::uuid, 'connector', E'dp2113-p7', E'DP21系列 航空插座 7芯两孔法兰公插座 焊线式', E'DP2113/P7', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯两孔法兰公插座 焊线式', E'["DP2113/P7","DP21",7,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p7' and c.id = '5f70bb6b-7c66-588e-a594-d8058665b2ea'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6c4ecc59-156c-5173-ab5b-9b5c37ce48e1'::uuid, 'connector', E'dp2113-p7-2', E'DP21系列 航空插座 7芯两孔法兰公插座 螺钉压接', E'DP2113/P7-2', '圆形连接器', E'DP2113/PX-2', null, '{}'::jsonb, 12390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯两孔法兰公插座 螺钉压接', E'["DP2113/P7-2","DP21",7,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p7-2' and c.id = '6c4ecc59-156c-5173-ab5b-9b5c37ce48e1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('90b5b727-083c-5b20-a51a-de903b7e0fb4'::uuid, 'connector', E'dp2113-p8', E'DP21系列 航空插座 8芯 两孔法兰公插座 焊线式', E'DP2113/P8', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 两孔法兰公插座 焊线式', E'["DP2113/P8","DP21",8,"male"]', 0, '元/个', 6.3, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p8' and c.id = '90b5b727-083c-5b20-a51a-de903b7e0fb4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('27c5ab20-45ff-5559-926f-054985c1923d'::uuid, 'connector', E'dp2113-p9', E'DP21系列 航空插座 9芯两孔法兰公插座 焊线式', E'DP2113/P9', '圆形连接器', E'DP2113/PX', null, '{}'::jsonb, 12410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯两孔法兰公插座 焊线式', E'["DP2113/P9","DP21",9,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p9' and c.id = '27c5ab20-45ff-5559-926f-054985c1923d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('28f05484-4f9f-5b31-ad7e-a5e0d050eb76'::uuid, 'connector', E'dp2113-p9-2', E'DP21系列 航空插座 9芯两孔法兰公插座 螺钉压接', E'DP2113/P9-2', '圆形连接器', E'DP2113/PX-2', null, '{}'::jsonb, 12420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯两孔法兰公插座 螺钉压接', E'["DP2113/P9-2","DP21",9,"male"]', 0, '元/个', 10.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-p9-2' and c.id = '28f05484-4f9f-5b31-ad7e-a5e0d050eb76'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2da4189d-9263-54fe-9910-55c672ec2475'::uuid, 'connector', E'dp2113-s12', E'DP21系列 航空插座 12芯两孔法兰母插座 焊线式', E'DP2113/S12', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯两孔法兰母插座 焊线式', E'["DP2113/S12","DP21",12,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s12' and c.id = '2da4189d-9263-54fe-9910-55c672ec2475'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('64670f2c-a819-533b-a58f-00e0e6e9075c'::uuid, 'connector', E'dp2113-s15', E'DP21系列 航空插座 15芯 两孔法兰母插座 焊线式', E'DP2113/S15', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":15,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 15芯 两孔法兰母插座 焊线式', E'["DP2113/S15","DP21",15,"female"]', 0, '元/个', 7.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s15' and c.id = '64670f2c-a819-533b-a58f-00e0e6e9075c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('db05abdb-cb7f-53c9-98e7-82e4331cf808'::uuid, 'connector', E'dp2113-s2', E'DP21系列 航空插座 2芯两孔法兰母插座 焊线式', E'DP2113/S2', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯两孔法兰母插座 焊线式', E'["DP2113/S2","DP21",2,"female"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s2' and c.id = 'db05abdb-cb7f-53c9-98e7-82e4331cf808'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1dc12c3b-0ec5-54f9-9697-54778338efbc'::uuid, 'connector', E'dp2113-s2-2', E'DP21系列 航空插座 2芯两孔法兰母插座 螺钉压接', E'DP2113/S2-2', '圆形连接器', E'DP2113/SX-2', null, '{}'::jsonb, 12460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯两孔法兰母插座 螺钉压接', E'["DP2113/S2-2","DP21",2,"female"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s2-2' and c.id = '1dc12c3b-0ec5-54f9-9697-54778338efbc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0ec5b140-207c-5b4a-af0f-1458f8969142'::uuid, 'connector', E'dp2113-s2-2-bk', E'DP21系列 航空插座 2芯两孔法兰母插座 全黑色 螺钉压接', E'DP2113/S2-2-BK', '圆形连接器', E'DP2113/S2-2-BK', null, '{}'::jsonb, 12470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯两孔法兰母插座 全黑色 螺钉压接', E'["DP2113/S2-2-BK","DP21",2,"female"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s2-2-bk' and c.id = '0ec5b140-207c-5b4a-af0f-1458f8969142'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5f6458bf-5d07-52cc-be24-d1def106f698'::uuid, 'connector', E'dp2113-s3', E'DP21系列 航空插座 3芯两孔法兰母插座 焊线式', E'DP2113/S3', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯两孔法兰母插座 焊线式', E'["DP2113/S3","DP21",3,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s3' and c.id = '5f6458bf-5d07-52cc-be24-d1def106f698'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3946ed54-6319-5f12-926d-8115cacc6595'::uuid, 'connector', E'dp2113-s3-2', E'DP21系列 航空插座 3芯两孔法兰母插座 螺钉压接', E'DP2113/S3-2', '圆形连接器', E'DP2113/SX-2', null, '{}'::jsonb, 12490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯两孔法兰母插座 螺钉压接', E'["DP2113/S3-2","DP21",3,"female"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s3-2' and c.id = '3946ed54-6319-5f12-926d-8115cacc6595'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9b7070f3-4594-545a-a660-09b9ac876b4c'::uuid, 'connector', E'dp2113-s4', E'DP21系列 航空插座 4芯两孔法兰母插座 焊线式', E'DP2113/S4', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯两孔法兰母插座 焊线式', E'["DP2113/S4","DP21",4,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s4' and c.id = '9b7070f3-4594-545a-a660-09b9ac876b4c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5c998b91-7ae7-5a02-98a1-6442390d454e'::uuid, 'connector', E'dp2113-s4-2', E'DP21系列 航空插座 4芯两孔法兰母插座 螺钉压接', E'DP2113/S4-2', '圆形连接器', E'DP2113/SX-2', null, '{}'::jsonb, 12510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯两孔法兰母插座 螺钉压接', E'["DP2113/S4-2","DP21",4,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s4-2' and c.id = '5c998b91-7ae7-5a02-98a1-6442390d454e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fdcc9836-dd76-5f0d-9c33-ba0e93d0cd5b'::uuid, 'connector', E'dp2113-s5', E'DP21系列 航空插座 5芯两孔法兰母插座 焊线式', E'DP2113/S5', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯两孔法兰母插座 焊线式', E'["DP2113/S5","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s5' and c.id = 'fdcc9836-dd76-5f0d-9c33-ba0e93d0cd5b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('62beae53-0be9-5ab5-b29f-a19513e26caa'::uuid, 'connector', E'dp2113-s5-2', E'DP21系列 航空插座 5芯两孔法兰母插座 螺钉压接', E'DP2113/S5-2', '圆形连接器', E'DP2113/SX-2', null, '{}'::jsonb, 12530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯两孔法兰母插座 螺钉压接', E'["DP2113/S5-2","DP21",5,"female"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s5-2' and c.id = '62beae53-0be9-5ab5-b29f-a19513e26caa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9391acb3-946e-507f-a927-916607e94456'::uuid, 'connector', E'dp2113-s5b', E'DP21系列 航空插座 5B芯(2大+3小针)两孔法兰母插座 焊线式', E'DP2113/S5B', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)两孔法兰母插座 焊线式', E'["DP2113/S5B","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s5b' and c.id = '9391acb3-946e-507f-a927-916607e94456'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e147edd1-09ca-52fc-8a24-0e87dfd85a30'::uuid, 'connector', E'dp2113-s5c', E'DP21系列 航空插座 5C芯两孔法兰母插座 焊线式', E'DP2113/S5C', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5C芯两孔法兰母插座 焊线式', E'["DP2113/S5C","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s5c' and c.id = 'e147edd1-09ca-52fc-8a24-0e87dfd85a30'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2ed0f5c8-ab86-55fa-a813-9006aa89f04d'::uuid, 'connector', E'dp2113-s7', E'DP21系列 航空插座 7芯两孔法兰母插座 焊线式', E'DP2113/S7', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯两孔法兰母插座 焊线式', E'["DP2113/S7","DP21",7,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s7' and c.id = '2ed0f5c8-ab86-55fa-a813-9006aa89f04d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bb603af3-0ed5-5bf0-91db-77646ab27ab0'::uuid, 'connector', E'dp2113-s7-2', E'DP21系列 航空插座 7芯两孔法兰母插座 螺钉压接', E'DP2113/S7-2', '圆形连接器', E'DP2113/SX-2', null, '{}'::jsonb, 12570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯两孔法兰母插座 螺钉压接', E'["DP2113/S7-2","DP21",7,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s7-2' and c.id = 'bb603af3-0ed5-5bf0-91db-77646ab27ab0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e0435b2f-9e8c-56e3-be13-adbea1756f26'::uuid, 'connector', E'dp2113-s8', E'DP21系列 航空插座 8芯 两孔法兰母插座 焊线式', E'DP2113/S8', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 两孔法兰母插座 焊线式', E'["DP2113/S8","DP21",8,"female"]', 0, '元/个', 6.3, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s8' and c.id = 'e0435b2f-9e8c-56e3-be13-adbea1756f26'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('acb215e5-c16e-5e31-9344-c04f955ce5c4'::uuid, 'connector', E'dp2113-s9', E'DP21系列 航空插座 9芯两孔法兰母插座 焊线式', E'DP2113/S9', '圆形连接器', E'DP2113/SX', null, '{}'::jsonb, 12590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯两孔法兰母插座 焊线式', E'["DP2113/S9","DP21",9,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s9' and c.id = 'acb215e5-c16e-5e31-9344-c04f955ce5c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('057878c0-b392-5f0d-ac2d-292dbbc2c7d7'::uuid, 'connector', E'dp2113-s9-2', E'DP21系列 航空插座 9芯两孔法兰母插座 螺钉压接', E'DP2113/S9-2', '圆形连接器', E'DP2113/SX-2', null, '{}'::jsonb, 12600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯两孔法兰母插座 螺钉压接', E'["DP2113/S9-2","DP21",9,"female"]', 0, '元/个', 10.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2113-s9-2' and c.id = '057878c0-b392-5f0d-ac2d-292dbbc2c7d7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('12d668f2-230f-5f14-8fe5-652979796a96'::uuid, 'connector', E'dp2114-p2', E'DP21系列 航空插座 2芯方形法兰公插座 焊线式', E'DP2114/P2', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯方形法兰公插座 焊线式', E'["DP2114/P2","DP21",2,"male"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p2' and c.id = '12d668f2-230f-5f14-8fe5-652979796a96'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('982eea88-53be-5e9f-bc9d-7789990ed2d8'::uuid, 'connector', E'dp2114-p2-2', E'DP21系列 航空插座 2芯方形法兰公插座 螺钉压接', E'DP2114/P2-2', '圆形连接器', E'DP2114/PX-2', null, '{}'::jsonb, 12620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯方形法兰公插座 螺钉压接', E'["DP2114/P2-2","DP21",2,"male"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p2-2' and c.id = '982eea88-53be-5e9f-bc9d-7789990ed2d8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('be679010-d732-56f0-a147-750eddeac814'::uuid, 'connector', E'dp2114-p3', E'DP21系列 航空插座 3芯方形法兰公插座 焊线式', E'DP2114/P3', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯方形法兰公插座 焊线式', E'["DP2114/P3","DP21",3,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p3' and c.id = 'be679010-d732-56f0-a147-750eddeac814'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c3adbfa3-38f5-5512-af8e-07f06dc52ccf'::uuid, 'connector', E'dp2114-p3-2', E'DP21系列 航空插座 3芯方形法兰公插座 螺钉压接', E'DP2114/P3-2', '圆形连接器', E'DP2114/PX-2', null, '{}'::jsonb, 12640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯方形法兰公插座 螺钉压接', E'["DP2114/P3-2","DP21",3,"male"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p3-2' and c.id = 'c3adbfa3-38f5-5512-af8e-07f06dc52ccf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5fce8d3d-513c-5340-9c7d-786decd1a24e'::uuid, 'connector', E'dp2114-p3-bk', E'DP21系列 航空插座 3芯方形法兰公插座(黑色外壳) 焊线式', E'DP2114/P3-BK', '圆形连接器', E'DP2114/PX-BK', null, '{}'::jsonb, 12650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯方形法兰公插座(黑色外壳) 焊线式', E'["DP2114/P3-BK","DP21",3,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p3-bk' and c.id = '5fce8d3d-513c-5340-9c7d-786decd1a24e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1070bfb5-da73-5c1c-a267-688a20a50e6a'::uuid, 'connector', E'dp2114-p4', E'DP21系列 航空插座 4芯方形法兰公插座 焊线式', E'DP2114/P4', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12660, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯方形法兰公插座 焊线式', E'["DP2114/P4","DP21",4,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p4' and c.id = '1070bfb5-da73-5c1c-a267-688a20a50e6a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('62a44fbb-d075-5d04-ad13-c2c915724c16'::uuid, 'connector', E'dp2114-p4-2', E'DP21系列 航空插座 4芯方形法兰公插座 螺钉压接', E'DP2114/P4-2', '圆形连接器', E'DP2114/PX-2', null, '{}'::jsonb, 12670, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯方形法兰公插座 螺钉压接', E'["DP2114/P4-2","DP21",4,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p4-2' and c.id = '62a44fbb-d075-5d04-ad13-c2c915724c16'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('48fdfc4f-3b2e-5875-9f85-932c6add37c8'::uuid, 'connector', E'dp2114-p5', E'DP21系列 航空插座 5芯方形法兰公插座 焊线式', E'DP2114/P5', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12680, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯方形法兰公插座 焊线式', E'["DP2114/P5","DP21",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p5' and c.id = '48fdfc4f-3b2e-5875-9f85-932c6add37c8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('43faf06b-7ef4-5457-b39e-6b5b9866c925'::uuid, 'connector', E'dp2114-p5-2', E'DP21系列 航空插座 5芯方形法兰公插座 螺钉压接', E'DP2114/P5-2', '圆形连接器', E'DP2114/PX-2', null, '{}'::jsonb, 12690, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯方形法兰公插座 螺钉压接', E'["DP2114/P5-2","DP21",5,"male"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p5-2' and c.id = '43faf06b-7ef4-5457-b39e-6b5b9866c925'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('96358ebe-434a-5f47-9c4d-dd4699b87a86'::uuid, 'connector', E'dp2114-p5b', E'DP21系列 航空插座 5B芯(2大+3小针)方形法兰公插座 焊线式', E'DP2114/P5B', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12700, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)方形法兰公插座 焊线式', E'["DP2114/P5B","DP21",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p5b' and c.id = '96358ebe-434a-5f47-9c4d-dd4699b87a86'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0f24d6ae-9303-52c8-bdcd-4002a1a9fc28'::uuid, 'connector', E'dp2114-p5c', E'DP21系列 航空插座 5C芯方形法兰公插座 焊线式', E'DP2114/P5C', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12710, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5C芯方形法兰公插座 焊线式', E'["DP2114/P5C","DP21",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p5c' and c.id = '0f24d6ae-9303-52c8-bdcd-4002a1a9fc28'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ac4326e3-a706-50f1-ab34-17ceb4215334'::uuid, 'connector', E'dp2114-p7', E'DP21系列 航空插座 7芯方形法兰公插座 焊线式', E'DP2114/P7', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12720, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯方形法兰公插座 焊线式', E'["DP2114/P7","DP21",7,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p7' and c.id = 'ac4326e3-a706-50f1-ab34-17ceb4215334'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1181de6c-2c27-5675-9b80-495392d4a8ef'::uuid, 'connector', E'dp2114-p7-2', E'DP21系列 航空插座 7芯方形法兰公插座 螺钉压接', E'DP2114/P7-2', '圆形连接器', E'DP2114/PX-2', null, '{}'::jsonb, 12730, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯方形法兰公插座 螺钉压接', E'["DP2114/P7-2","DP21",7,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p7-2' and c.id = '1181de6c-2c27-5675-9b80-495392d4a8ef'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3d8fab5b-6099-597c-9676-9664d763c6a2'::uuid, 'connector', E'dp2114-p8', E'DP21系列 航空插座 8芯 方形法兰公插座 焊线式', E'DP2114/P8', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12740, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 方形法兰公插座 焊线式', E'["DP2114/P8","DP21",8,"male"]', 0, '元/个', 6.3, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p8' and c.id = '3d8fab5b-6099-597c-9676-9664d763c6a2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5033baf3-0aed-5e8d-83cb-f9cbe4ece262'::uuid, 'connector', E'dp2114-p9', E'DP21系列 航空插座 9芯方形法兰公插座 焊线式', E'DP2114/P9', '圆形连接器', E'DP2114/PX', null, '{}'::jsonb, 12750, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯方形法兰公插座 焊线式', E'["DP2114/P9","DP21",9,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p9' and c.id = '5033baf3-0aed-5e8d-83cb-f9cbe4ece262'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d6e55bd2-ca94-52df-aad8-8a5b711d2a00'::uuid, 'connector', E'dp2114-p9-2', E'DP21系列 航空插座 9芯方形法兰公插座 螺钉压接', E'DP2114/P9-2', '圆形连接器', E'DP2114/PX-2', null, '{}'::jsonb, 12760, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯方形法兰公插座 螺钉压接', E'["DP2114/P9-2","DP21",9,"male"]', 0, '元/个', 10.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-p9-2' and c.id = 'd6e55bd2-ca94-52df-aad8-8a5b711d2a00'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0d693b96-abe0-56be-9cab-fd9e4c91db02'::uuid, 'connector', E'dp2114-s2', E'DP21系列 航空插座 2芯方形法兰母插座 焊线式', E'DP2114/S2', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12770, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯方形法兰母插座 焊线式', E'["DP2114/S2","DP21",2,"female"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s2' and c.id = '0d693b96-abe0-56be-9cab-fd9e4c91db02'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c8dd1e2f-b241-52f9-ace3-6ec4d5cda7e6'::uuid, 'connector', E'dp2114-s2-2', E'DP21系列 航空插座 2芯方形法兰母插座 螺钉压接', E'DP2114/S2-2', '圆形连接器', E'DP2114/SX-2', null, '{}'::jsonb, 12780, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯方形法兰母插座 螺钉压接', E'["DP2114/S2-2","DP21",2,"female"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s2-2' and c.id = 'c8dd1e2f-b241-52f9-ace3-6ec4d5cda7e6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f8627727-c6bf-5246-8749-6135f30be601'::uuid, 'connector', E'dp2114-s2-2-bk', E'DP21系列 航空插座 2芯方形法兰母插座 全黑色 螺钉压接', E'DP2114/S2-2-BK', '圆形连接器', E'DP2114/S2-2-BK', null, '{}'::jsonb, 12790, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯方形法兰母插座 全黑色 螺钉压接', E'["DP2114/S2-2-BK","DP21",2,"female"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s2-2-bk' and c.id = 'f8627727-c6bf-5246-8749-6135f30be601'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('abbed649-02e6-53d4-bef5-ae68efdeb16c'::uuid, 'connector', E'dp2114-s2-bk', E'DP21系列 航空插座 2芯方形法兰母插座(黑色外壳) 焊线式', E'DP2114/S2-BK', '圆形连接器', E'DP2114/SX-BK', null, '{}'::jsonb, 12800, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯方形法兰母插座(黑色外壳) 焊线式', E'["DP2114/S2-BK","DP21",2,"female"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s2-bk' and c.id = 'abbed649-02e6-53d4-bef5-ae68efdeb16c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('74c86d65-a5a4-5719-b215-938385a047f9'::uuid, 'connector', E'dp2114-s3', E'DP21系列 航空插座 3芯方形法兰母插座 焊线式', E'DP2114/S3', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12810, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯方形法兰母插座 焊线式', E'["DP2114/S3","DP21",3,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s3' and c.id = '74c86d65-a5a4-5719-b215-938385a047f9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ad70f776-e684-5cef-957d-f611707516a9'::uuid, 'connector', E'dp2114-s3-2', E'DP21系列 航空插座 3芯方形法兰母插座 螺钉压接', E'DP2114/S3-2', '圆形连接器', E'DP2114/SX-2', null, '{}'::jsonb, 12820, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯方形法兰母插座 螺钉压接', E'["DP2114/S3-2","DP21",3,"female"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s3-2' and c.id = 'ad70f776-e684-5cef-957d-f611707516a9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('af076e88-37fb-5482-a230-54713043b10e'::uuid, 'connector', E'dp2114-s4', E'DP21系列 航空插座 4芯方形法兰母插座 焊线式', E'DP2114/S4', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12830, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯方形法兰母插座 焊线式', E'["DP2114/S4","DP21",4,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s4' and c.id = 'af076e88-37fb-5482-a230-54713043b10e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c5139bf7-ed5b-57c5-8381-1b242956d6d7'::uuid, 'connector', E'dp2114-s4-2', E'DP21系列 航空插座 4芯方形法兰母插座 螺钉压接', E'DP2114/S4-2', '圆形连接器', E'DP2114/SX-2', null, '{}'::jsonb, 12840, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯方形法兰母插座 螺钉压接', E'["DP2114/S4-2","DP21",4,"female"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s4-2' and c.id = 'c5139bf7-ed5b-57c5-8381-1b242956d6d7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('63004405-719f-51c0-a363-ec9781c99e6f'::uuid, 'connector', E'dp2114-s4-5', E'DP21系列 航空插座 4芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少', E'DP2114/S4-5', '圆形连接器', E'DP2114/S4-5', null, '{}'::jsonb, 12850, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少', E'["DP2114/S4-5","DP21",4,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s4-5' and c.id = '63004405-719f-51c0-a363-ec9781c99e6f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d035e59c-5d19-52d3-aa86-c0f078440e90'::uuid, 'connector', E'dp2114-s4-6', E'DP21系列 航空插座 4芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少 尾部点胶', E'DP2114/S4-6', '圆形连接器', E'DP2114/S4-6', null, '{}'::jsonb, 12860, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少 尾部点胶', E'["DP2114/S4-6","DP21",4,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s4-6' and c.id = 'd035e59c-5d19-52d3-aa86-c0f078440e90'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('128e6364-86fe-5608-80c5-b24e37d0cbf9'::uuid, 'connector', E'dp2114-s4-bk', E'DP21系列 航空插座 4芯方形法兰母插座(黑色外壳) 焊线式', E'DP2114/S4-BK', '圆形连接器', E'DP2114/SX-BK', null, '{}'::jsonb, 12870, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯方形法兰母插座(黑色外壳) 焊线式', E'["DP2114/S4-BK","DP21",4,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s4-bk' and c.id = '128e6364-86fe-5608-80c5-b24e37d0cbf9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c9c5c517-7d77-5263-9d22-f7acfc9fb93b'::uuid, 'connector', E'dp2114-s5', E'DP21系列 航空插座 5芯方形法兰母插座 焊线式', E'DP2114/S5', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12880, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯方形法兰母插座 焊线式', E'["DP2114/S5","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s5' and c.id = 'c9c5c517-7d77-5263-9d22-f7acfc9fb93b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5a906dfb-704f-58e6-a84d-5f3dce212db2'::uuid, 'connector', E'dp2114-s5-2', E'DP21系列 航空插座 5芯方形法兰母插座 螺钉压接', E'DP2114/S5-2', '圆形连接器', E'DP2114/SX-2', null, '{}'::jsonb, 12890, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯方形法兰母插座 螺钉压接', E'["DP2114/S5-2","DP21",5,"female"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s5-2' and c.id = '5a906dfb-704f-58e6-a84d-5f3dce212db2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6121898b-5ffa-596a-990e-69b70f02d6c2'::uuid, 'connector', E'dp2114-s5-5', E'DP21系列 航空插座 5芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少', E'DP2114/S5-5', '圆形连接器', E'DP2114/S5-5', null, '{}'::jsonb, 12900, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少', E'["DP2114/S5-5","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s5-5' and c.id = '6121898b-5ffa-596a-990e-69b70f02d6c2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4d3339bb-3b07-5bdd-9d35-9cf537eeec8d'::uuid, 'connector', E'dp2114-s5-6', E'DP21系列 航空插座 5芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少 尾部点胶', E'DP2114/S5-6', '圆形连接器', E'DP2114/S5-6', null, '{}'::jsonb, 12910, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯方形法兰母插座 焊线式 取消螺帽 针与塑胶的缝隙减少 尾部点胶', E'["DP2114/S5-6","DP21",5,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s5-6' and c.id = '4d3339bb-3b07-5bdd-9d35-9cf537eeec8d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('203f2fd1-7f2d-53c8-8b86-9612a396388d'::uuid, 'connector', E'dp2114-s5b', E'DP21系列 航空插座 5B芯(2大+3小针)方形法兰母插座 焊线式', E'DP2114/S5B', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12920, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)方形法兰母插座 焊线式', E'["DP2114/S5B","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s5b' and c.id = '203f2fd1-7f2d-53c8-8b86-9612a396388d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('56c7167f-f9ad-542f-a5e4-d71c48b38cbd'::uuid, 'connector', E'dp2114-s5c', E'DP21系列 航空插座 5C芯方形法兰母插座 焊线式', E'DP2114/S5C', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12930, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5C芯方形法兰母插座 焊线式', E'["DP2114/S5C","DP21",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s5c' and c.id = '56c7167f-f9ad-542f-a5e4-d71c48b38cbd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f20f8d89-7f23-5322-bacd-e8d9c8d949c4'::uuid, 'connector', E'dp2114-s6', E'DP21系列 航空插座 6芯(4大2小针) 方形法兰母插座 焊线式', E'DP2114/S6', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12940, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 6芯(4大2小针) 方形法兰母插座 焊线式', E'["DP2114/S6","DP21",6,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s6' and c.id = 'f20f8d89-7f23-5322-bacd-e8d9c8d949c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0ed18862-72a5-5d51-aeee-c8c38f67a9fb'::uuid, 'connector', E'dp2114-s6b', E'DP21系列 航空插座 6B芯(2大4小针) 方形法兰母插座 焊线式', E'DP2114/S6B', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12950, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 6B芯(2大4小针) 方形法兰母插座 焊线式', E'["DP2114/S6B","DP21",6,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s6b' and c.id = '0ed18862-72a5-5d51-aeee-c8c38f67a9fb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('546fdb40-eb45-56d4-8c22-62ed39f8f760'::uuid, 'connector', E'dp2114-s7', E'DP21系列 航空插座 7芯方形法兰母插座 焊线式', E'DP2114/S7', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12960, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯方形法兰母插座 焊线式', E'["DP2114/S7","DP21",7,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s7' and c.id = '546fdb40-eb45-56d4-8c22-62ed39f8f760'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2b73ee63-18d4-5896-96df-2045b7d929c5'::uuid, 'connector', E'dp2114-s7-2', E'DP21系列 航空插座 7芯方形法兰母插座 螺钉压接', E'DP2114/S7-2', '圆形连接器', E'DP2114/SX-2', null, '{}'::jsonb, 12970, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯方形法兰母插座 螺钉压接', E'["DP2114/S7-2","DP21",7,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s7-2' and c.id = '2b73ee63-18d4-5896-96df-2045b7d929c5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3dd2fb57-14c7-5ad9-a540-0b78a013af36'::uuid, 'connector', E'dp2114-s8', E'DP21系列 航空插座 8芯 方形法兰母插座 焊线式', E'DP2114/S8', '圆形连接器', E'DP2114/SX', null, '{}'::jsonb, 12980, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 方形法兰母插座 焊线式', E'["DP2114/S8","DP21",8,"female"]', 0, '元/个', 6.3, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s8' and c.id = '3dd2fb57-14c7-5ad9-a540-0b78a013af36'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9f0ed957-9f25-561a-af45-a571c7971d2b'::uuid, 'connector', E'dp2114-s9-2', E'DP21系列 航空插座 9芯方形法兰母插座 螺钉压接', E'DP2114/S9-2', '圆形连接器', E'DP2114/SX-2', null, '{}'::jsonb, 12990, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯方形法兰母插座 螺钉压接', E'["DP2114/S9-2","DP21",9,"female"]', 0, '元/个', 10.096, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2114-s9-2' and c.id = '9f0ed957-9f25-561a-af45-a571c7971d2b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9f499d63-eefa-5ca4-b193-c675910e8715'::uuid, 'connector', E'dp2115-s12-5', E'DP2115/S12 航空插座 前螺母插座(不含防尘盖)冷压式', E'DP2115/S12-5', '圆形连接器', E'DP2115/S12-5', null, '{}'::jsonb, 13000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":12,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP2115/S12 航空插座 前螺母插座(不含防尘盖)冷压式', E'["DP2115/S12-5","DP21",12,"female"]', 0, '元/个', 6.16, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2115-s12-5' and c.id = '9f499d63-eefa-5ca4-b193-c675910e8715'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0a3f7f34-f04f-5706-95a5-b3bf1545f18f'::uuid, 'connector', E'dp2115-s6b-5', E'DP21系列 航空插座 6B芯(2大+4小针) 前螺母母插座 PCB式 定制款', E'DP2115/S6B-5', '圆形连接器', E'DP2115/S6B-5', null, '{}'::jsonb, 13010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 6B芯(2大+4小针) 前螺母母插座 PCB式 定制款', E'["DP2115/S6B-5","DP21",6,"female"]', 0, '元/个', 6.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2115-s6b-5' and c.id = '0a3f7f34-f04f-5706-95a5-b3bf1545f18f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('30cca868-1114-5a4a-851e-6edce78d7586'::uuid, 'connector', E'dp2116-p2-2', E'DP21系列 航空插头 2芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2116/P2-2', '圆形连接器', E'DP2116/PX-2', null, '{}'::jsonb, 13020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2116/P2-2","DP21",2,"male"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p2-2' and c.id = '30cca868-1114-5a4a-851e-6edce78d7586'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('00b92980-204a-588f-8186-b6c36366cea5'::uuid, 'connector', E'dp2116-p3-2', E'DP21系列 航空插头 3芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2116/P3-2', '圆形连接器', E'DP2116/PX-2', null, '{}'::jsonb, 13030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2116/P3-2","DP21",3,"male"]', 0, '元/个', 8.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p3-2' and c.id = '00b92980-204a-588f-8186-b6c36366cea5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c0f1c70f-d8fb-5961-824b-1aba853d9a53'::uuid, 'connector', E'dp2116-p4-2', E'DP21系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2116/P4-2', '圆形连接器', E'DP2116/PX-2', null, '{}'::jsonb, 13040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2116/P4-2","DP21",4,"male"]', 0, '元/个', 8.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p4-2' and c.id = 'c0f1c70f-d8fb-5961-824b-1aba853d9a53'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4ed5d956-e658-55f3-a799-1dc60f4d540b'::uuid, 'connector', E'dp2116-p5-2', E'DP21系列 航空插头 5芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2116/P5-2', '圆形连接器', E'DP2116/PX-2', null, '{}'::jsonb, 13050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2116/P5-2","DP21",5,"male"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p5-2' and c.id = '4ed5d956-e658-55f3-a799-1dc60f4d540b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('14a348eb-732b-54b6-95cf-e2c4440131ae'::uuid, 'connector', E'dp2116-p7-2', E'DP21系列 航空插头 7芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2116/P7-2', '圆形连接器', E'DP2116/PX-2', null, '{}'::jsonb, 13060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2116/P7-2","DP21",7,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p7-2' and c.id = '14a348eb-732b-54b6-95cf-e2c4440131ae'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5db565fe-2650-52fb-af4e-4d21cc4ba2ad'::uuid, 'connector', E'dp2116-p9-2', E'DP21系列 航空插头 9芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2116/P9-2', '圆形连接器', E'DP2116/PX-2', null, '{}'::jsonb, 13070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 9芯弯式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2116/P9-2","DP21",9,"male"]', 0, '元/个', 12.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p9-2' and c.id = '5db565fe-2650-52fb-af4e-4d21cc4ba2ad'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7ecfb0ce-2acc-5620-8874-9ef41122cb0d'::uuid, 'connector', E'dp2116-s2-2', E'DP21系列 航空插头 2芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2116/S2-2', '圆形连接器', E'DP2116/SX-2', null, '{}'::jsonb, 13080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2116/S2-2","DP21",2,"female"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s2-2' and c.id = '7ecfb0ce-2acc-5620-8874-9ef41122cb0d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3ba5944f-7381-5e21-a2de-e62f5c449964'::uuid, 'connector', E'dp2116-s3-2', E'DP21系列 航空插头 3芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2116/S3-2', '圆形连接器', E'DP2116/SX-2', null, '{}'::jsonb, 13090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2116/S3-2","DP21",3,"female"]', 0, '元/个', 8.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s3-2' and c.id = '3ba5944f-7381-5e21-a2de-e62f5c449964'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('21932c35-4ffd-51e8-a69b-6291e6db0cdb'::uuid, 'connector', E'dp2116-s4-2', E'DP21系列 航空插头 4芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2116/S4-2', '圆形连接器', E'DP2116/SX-2', null, '{}'::jsonb, 13100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2116/S4-2","DP21",4,"female"]', 0, '元/个', 8.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s4-2' and c.id = '21932c35-4ffd-51e8-a69b-6291e6db0cdb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('deb01234-8ae7-5d51-9a57-31f706bd6030'::uuid, 'connector', E'dp2116-s5-2', E'DP21系列 航空插头 5芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2116/S5-2', '圆形连接器', E'DP2116/SX-2', null, '{}'::jsonb, 13110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2116/S5-2","DP21",5,"female"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s5-2' and c.id = 'deb01234-8ae7-5d51-9a57-31f706bd6030'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('256f3a8d-a464-5b74-8b91-0b6bdc1a412d'::uuid, 'connector', E'dp2116-s7-2', E'DP21系列 航空插头 7芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2116/S7-2', '圆形连接器', E'DP2116/SX-2', null, '{}'::jsonb, 13120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2116/S7-2","DP21",7,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s7-2' and c.id = '256f3a8d-a464-5b74-8b91-0b6bdc1a412d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d9e63a06-e959-5ef1-a8b4-02c7e9f800bc'::uuid, 'connector', E'dp2116-s9-2', E'DP21系列 航空插头 9芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'DP2116/S9-2', '圆形连接器', E'DP2116/SX-2', null, '{}'::jsonb, 13130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 9芯弯式电缆母插头 螺钉压接 电缆直径7-12mm', E'["DP2116/S9-2","DP21",9,"female"]', 0, '元/个', 12.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s9-2' and c.id = 'd9e63a06-e959-5ef1-a8b4-02c7e9f800bc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('47599e70-ea1b-5e96-9ba5-cad8e6f0b510'::uuid, 'connector', E'dp2110-p7-2-sr', E'DP21系列 航空插头 7芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'DP2110/P7-2-SR', '圆形连接器', E'DP2110/PX-2-SR', null, '{}'::jsonb, 13140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯直式电缆公插头 螺钉压接 电缆直径7-12mm', E'["DP2110/P7-2-SR","DP29",7,"male"]', 0, '元/个', 9.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p7-2-sr' and c.id = '47599e70-ea1b-5e96-9ba5-cad8e6f0b510'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a8198698-c69f-597c-a0d3-83e082622855'::uuid, 'connector', E'dp2910-p10-2', E'DP29系列 航空插头 10芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P10-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P10-2","DP29",10,"male"]', 0, '元/个', 14.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p10-2' and c.id = 'a8198698-c69f-597c-a0d3-83e082622855'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('36c95514-cdf7-5028-97d0-8aada2a0e610'::uuid, 'connector', E'dp2910-p12-2', E'DP29系列 航空插头 12芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P12-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 12芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P12-2","DP29",12,"male"]', 0, '元/个', 16.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p12-2' and c.id = '36c95514-cdf7-5028-97d0-8aada2a0e610'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bced3502-ccd1-526b-83b7-317a5f830935'::uuid, 'connector', E'dp2910-p12-2-sr', E'DP29系列 航空插头 12芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P12-2-SR', '圆形连接器', E'DP2910/PX-2-SR', null, '{}'::jsonb, 13170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 12芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P12-2-SR","DP29",12,"male"]', 0, '元/个', 16.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p12-2-sr' and c.id = 'bced3502-ccd1-526b-83b7-317a5f830935'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1aad5307-3148-57b4-893a-80cbeb0c5f10'::uuid, 'connector', E'dp2910-p2-2', E'DP29系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P2-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 2芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P2-2","DP29",2,"male"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p2-2' and c.id = '1aad5307-3148-57b4-893a-80cbeb0c5f10'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d2dc4aac-0597-5686-a87c-feac7b87d94b'::uuid, 'connector', E'dp2910-p3-2', E'DP29系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P3-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 3芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P3-2","DP29",3,"male"]', 0, '元/个', 10.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p3-2' and c.id = 'd2dc4aac-0597-5686-a87c-feac7b87d94b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d6ac0106-e190-58cf-a889-28f60544db6c'::uuid, 'connector', E'dp2910-p4-2', E'DP29系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P4-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P4-2","DP29",4,"male"]', 0, '元/个', 11, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p4-2' and c.id = 'd6ac0106-e190-58cf-a889-28f60544db6c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6914c7d2-e3d6-584b-b696-bb09e70e5b55'::uuid, 'connector', E'dp2910-p4-2-sr', E'DP29系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P4-2-SR', '圆形连接器', E'DP2910/PX-2-SR', null, '{}'::jsonb, 13210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P4-2-SR","DP29",4,"male"]', 0, '元/个', 11, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p4-2-sr' and c.id = '6914c7d2-e3d6-584b-b696-bb09e70e5b55'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fb3136f1-5df3-5480-b74c-aaf3449d4c7c'::uuid, 'connector', E'dp2910-p5-2', E'DP29系列 航空插头 5芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P5-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 5芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P5-2","DP29",5,"male"]', 0, '元/个', 11, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p5-2' and c.id = 'fb3136f1-5df3-5480-b74c-aaf3449d4c7c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5d5f04b4-01c5-59f6-8d5c-793b9d9ab6a2'::uuid, 'connector', E'dp2910-p6-2', E'DP29系列 航空插头 6芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P6-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 6芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P6-2","DP29",6,"male"]', 0, '元/个', 11.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p6-2' and c.id = '5d5f04b4-01c5-59f6-8d5c-793b9d9ab6a2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('31cf2995-7a5b-5050-9fba-bd32839d4f4e'::uuid, 'connector', E'dp2910-p7-2', E'DP29系列 航空插头 7芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P7-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 7芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P7-2","DP29",7,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p7-2' and c.id = '31cf2995-7a5b-5050-9fba-bd32839d4f4e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e49e724f-e20b-5c3d-b0f7-89fdc5925a92'::uuid, 'connector', E'dp2910-p7-5', E'DP29系列 7芯直式电缆公插头 螺接式带AD25波纹管快插结构 定制款', E'DP2910/P7-5', '圆形连接器', E'DP2910/P7-5', null, '{}'::jsonb, 13250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆公插头 螺接式带AD25波纹管快插结构 定制款', E'["DP2910/P7-5","DP29",7,"male"]', 0, '元/个', 11.088, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p7-5' and c.id = 'e49e724f-e20b-5c3d-b0f7-89fdc5925a92'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bf12b06c-5673-5e29-abed-af07753702e6'::uuid, 'connector', E'dp2910-p7-5-2', E'DP29系列 7芯直式电缆公插头 螺接式不带波纹管快插结构 定制款', E'DP2910/P7-5-2', '圆形连接器', E'DP2910/P7-5-2', null, '{}'::jsonb, 13260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆公插头 螺接式不带波纹管快插结构 定制款', E'["DP2910/P7-5-2","DP29",7,"male"]', 0, '元/个', 16.28, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p7-5-2' and c.id = 'bf12b06c-5673-5e29-abed-af07753702e6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('84254321-9720-5b11-b6a2-71c1fe39b12a'::uuid, 'connector', E'dp2910-p7-6-2', E'DP29系列 7芯直式电缆公插头 螺接式带AD25波纹管快插结构 定制款', E'DP2910/P7-6-2', '圆形连接器', E'DP2910/P7-6-2', null, '{}'::jsonb, 13270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆公插头 螺接式带AD25波纹管快插结构 定制款', E'["DP2910/P7-6-2","DP29",7,"male"]', 0, '元/个', 18.168, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p7-6-2' and c.id = '84254321-9720-5b11-b6a2-71c1fe39b12a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9adb85b4-a307-59b1-9802-acf5b802b46c'::uuid, 'connector', E'dp2910-p8-2', E'DP29系列 航空插头 8芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P8-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 8芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P8-2","DP29",8,"male"]', 0, '元/个', 12.896, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p8-2' and c.id = '9adb85b4-a307-59b1-9802-acf5b802b46c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8e07de6a-3254-5791-a1bb-28f4b0af4a61'::uuid, 'connector', E'dp2910-p9-2', E'DP29系列 航空插头 9芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2910/P9-2', '圆形连接器', E'DP2910/PX-2', null, '{}'::jsonb, 13290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 9芯直式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2910/P9-2","DP29",9,"male"]', 0, '元/个', 13.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p9-2' and c.id = '8e07de6a-3254-5791-a1bb-28f4b0af4a61'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('38f5a69b-36d6-529c-91b7-2d1f6388a1fd'::uuid, 'connector', E'dp2910-s10-2', E'DP29系列 航空插头 10芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S10-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S10-2","DP29",10,"female"]', 0, '元/个', 14.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s10-2' and c.id = '38f5a69b-36d6-529c-91b7-2d1f6388a1fd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('821aca06-b06a-564c-bdb3-b742da4a3651'::uuid, 'connector', E'dp2910-s12-2', E'DP29系列 航空插头 12芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S12-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 12芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S12-2","DP29",12,"female"]', 0, '元/个', 16.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s12-2' and c.id = '821aca06-b06a-564c-bdb3-b742da4a3651'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bd5f8072-a459-5580-b5a5-7388c7663d33'::uuid, 'connector', E'dp2910-s2-2', E'DP29系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S2-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 2芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S2-2","DP29",2,"female"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s2-2' and c.id = 'bd5f8072-a459-5580-b5a5-7388c7663d33'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3d57fb15-6b91-5792-859e-c8ccb685f6e4'::uuid, 'connector', E'dp2910-s3-2', E'DP29系列 航空插头 3芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S3-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 3芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S3-2","DP29",3,"female"]', 0, '元/个', 10.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s3-2' and c.id = '3d57fb15-6b91-5792-859e-c8ccb685f6e4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2d8715a7-a63d-5853-bb80-064e4f306bf8'::uuid, 'connector', E'dp2910-s4-2', E'DP29系列 航空插头 4芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S4-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S4-2","DP29",4,"female"]', 0, '元/个', 11, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s4-2' and c.id = '2d8715a7-a63d-5853-bb80-064e4f306bf8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a5001405-99f5-5f83-8139-d3b65cf59af5'::uuid, 'connector', E'dp2910-s5-2', E'DP29系列 航空插头 5芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S5-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 5芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S5-2","DP29",5,"female"]', 0, '元/个', 11, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s5-2' and c.id = 'a5001405-99f5-5f83-8139-d3b65cf59af5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aeb616ab-4880-5014-a364-323f0613f665'::uuid, 'connector', E'dp2910-s6-2', E'DP29系列 航空插头 6芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S6-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 6芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S6-2","DP29",6,"female"]', 0, '元/个', 11.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s6-2' and c.id = 'aeb616ab-4880-5014-a364-323f0613f665'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('05a4fce6-39e4-5411-84aa-b6e85fb2ba8b'::uuid, 'connector', E'dp2910-s7-2', E'DP29系列 航空插头 7芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S7-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 7芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S7-2","DP29",7,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s7-2' and c.id = '05a4fce6-39e4-5411-84aa-b6e85fb2ba8b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9ec64e4a-6053-5fa2-9a59-dcb48aea1ae2'::uuid, 'connector', E'dp2910-s7-5', E'DP29系列 7芯直式电缆公插头 螺接式带AD25波纹管快插结构 定制款', E'DP2910/S7-5', '圆形连接器', E'DP2910/S7-5', null, '{}'::jsonb, 13380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆公插头 螺接式带AD25波纹管快插结构 定制款', E'["DP2910/S7-5","DP29",7,"male"]', 0, '元/个', 11.088, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s7-5' and c.id = '9ec64e4a-6053-5fa2-9a59-dcb48aea1ae2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aa2ebfcb-8446-5f6d-b322-e8dde7e39b00'::uuid, 'connector', E'dp2910-s7-5-2', E'DP29系列 7芯直式电缆母插头 螺接式不带波纹管快插结构 定制款', E'DP2910/S7-5-2', '圆形连接器', E'DP2910/S7-5-2', null, '{}'::jsonb, 13390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆母插头 螺接式不带波纹管快插结构 定制款', E'["DP2910/S7-5-2","DP29",7,"female"]', 0, '元/个', 16.28, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s7-5-2' and c.id = 'aa2ebfcb-8446-5f6d-b322-e8dde7e39b00'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a46a83bf-040c-5398-a8b1-a7b1b15ffa5d'::uuid, 'connector', E'dp2910-s7-6-2', E'DP29系列 7芯直式电缆母插头 螺接式带AD25波纹管快插结构 定制款', E'DP2910/S7-6-2', '圆形连接器', E'DP2910/S7-6-2', null, '{}'::jsonb, 13400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆母插头 螺接式带AD25波纹管快插结构 定制款', E'["DP2910/S7-6-2","DP29",7,"female"]', 0, '元/个', 18.168, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s7-6-2' and c.id = 'a46a83bf-040c-5398-a8b1-a7b1b15ffa5d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1ce07e4d-b2a4-55a9-9fc4-9560f7a6e638'::uuid, 'connector', E'dp2910-s8-2', E'DP29系列 航空插头 8芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S8-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 8芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S8-2","DP29",8,"female"]', 0, '元/个', 12.896, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s8-2' and c.id = '1ce07e4d-b2a4-55a9-9fc4-9560f7a6e638'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bf6bf6c9-6bed-515f-998f-47be7110b055'::uuid, 'connector', E'dp2910-s9-2', E'DP29系列 航空插头 9芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2910/S9-2', '圆形连接器', E'DP2910/SX-2', null, '{}'::jsonb, 13420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 9芯直式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2910/S9-2","DP29",9,"female"]', 0, '元/个', 13.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s9-2' and c.id = 'bf6bf6c9-6bed-515f-998f-47be7110b055'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7fcbac31-0c5c-5447-8e19-48ebedbb17f1'::uuid, 'connector', E'dp2911-p10-2', E'DP29系列 航空插座 10芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P10-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P10-2","DP29",10,"male"]', 0, '元/个', 15.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p10-2' and c.id = '7fcbac31-0c5c-5447-8e19-48ebedbb17f1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d1aef781-fbcb-50c9-bec0-9e7c34f118cb'::uuid, 'connector', E'dp2911-p12-2', E'DP29系列 航空插座 12芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P12-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P12-2","DP29",12,"male"]', 0, '元/个', 17, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p12-2' and c.id = 'd1aef781-fbcb-50c9-bec0-9e7c34f118cb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('79a8b945-544a-5952-a069-2e59ba2cb18e'::uuid, 'connector', E'dp2911-p2-2', E'DP29系列 航空插座 2芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P2-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P2-2","DP29",2,"male"]', 0, '元/个', 10, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p2-2' and c.id = '79a8b945-544a-5952-a069-2e59ba2cb18e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b1de3195-a098-52b6-87fd-24fef67528f8'::uuid, 'connector', E'dp2911-p3-2', E'DP29系列 航空插座 3芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P3-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P3-2","DP29",3,"male"]', 0, '元/个', 10.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p3-2' and c.id = 'b1de3195-a098-52b6-87fd-24fef67528f8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a189b4c0-6186-5811-af83-639c71909593'::uuid, 'connector', E'dp2911-p4-2', E'DP29系列 航空插座 4芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P4-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P4-2","DP29",4,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p4-2' and c.id = 'a189b4c0-6186-5811-af83-639c71909593'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4322fea8-3ef5-589a-9662-1c6cb1adf23a'::uuid, 'connector', E'dp2911-p5-2', E'DP29系列 航空插座 5芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P5-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P5-2","DP29",5,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p5-2' and c.id = '4322fea8-3ef5-589a-9662-1c6cb1adf23a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cfd6b6cc-ae39-5efe-b2aa-89184ff5f665'::uuid, 'connector', E'dp2911-p6-2', E'DP29系列 航空插座 6芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P6-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P6-2","DP29",6,"male"]', 0, '元/个', 12, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p6-2' and c.id = 'cfd6b6cc-ae39-5efe-b2aa-89184ff5f665'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('89729fbc-aad8-5ddc-8119-f9bae5015a4e'::uuid, 'connector', E'dp2911-p7-2', E'DP29系列 航空插座 7芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P7-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P7-2","DP29",7,"male"]', 0, '元/个', 12.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p7-2' and c.id = '89729fbc-aad8-5ddc-8119-f9bae5015a4e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('983842e4-6447-5b4f-a7df-19b6a1f0e0ba'::uuid, 'connector', E'dp2911-p8-2', E'DP29系列 航空插座 8芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P8-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P8-2","DP29",8,"male"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p8-2' and c.id = '983842e4-6447-5b4f-a7df-19b6a1f0e0ba'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ef6dc698-3658-518a-800c-c25c3286a447'::uuid, 'connector', E'dp2911-p9-2', E'DP29系列 航空插座 9芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'DP2911/P9-2', '圆形连接器', E'DP2911/PX-2', null, '{}'::jsonb, 13520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯电缆对接公插座 螺钉压接 电缆直径13-16mm', E'["DP2911/P9-2","DP29",9,"male"]', 0, '元/个', 13.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p9-2' and c.id = 'ef6dc698-3658-518a-800c-c25c3286a447'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f67c9fab-4488-5ffb-85e1-a08980cf4540'::uuid, 'connector', E'dp2911-s10-2', E'DP29系列 航空插座 10芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S10-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S10-2","DP29",10,"female"]', 0, '元/个', 15.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s10-2' and c.id = 'f67c9fab-4488-5ffb-85e1-a08980cf4540'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('48bf39f5-5baa-54bf-ada7-7ebda61cb912'::uuid, 'connector', E'dp2911-s12-2', E'DP29系列 航空插座 12芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S12-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S12-2","DP29",12,"female"]', 0, '元/个', 17, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s12-2' and c.id = '48bf39f5-5baa-54bf-ada7-7ebda61cb912'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4046033b-1453-5494-8f6c-676105641c6b'::uuid, 'connector', E'dp2911-s12-2-sr', E'DP29系列 航空插座 12芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S12-2-SR', '圆形连接器', E'DP2911/SX-2-SR', null, '{}'::jsonb, 13550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S12-2-SR","DP29",12,"female"]', 0, '元/个', 17, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s12-2-sr' and c.id = '4046033b-1453-5494-8f6c-676105641c6b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7c9cc457-fb81-54fa-8078-d435598513ac'::uuid, 'connector', E'dp2911-s2-2', E'DP29系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S2-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S2-2","DP29",2,"female"]', 0, '元/个', 10, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s2-2' and c.id = '7c9cc457-fb81-54fa-8078-d435598513ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d4840772-cd00-5072-ac33-94b34260f81d'::uuid, 'connector', E'dp2911-s3-2', E'DP29系列 航空插座 3芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S3-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S3-2","DP29",3,"female"]', 0, '元/个', 10.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s3-2' and c.id = 'd4840772-cd00-5072-ac33-94b34260f81d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f4a7d7fc-ff48-575e-b863-408c16aade93'::uuid, 'connector', E'dp2911-s4-2', E'DP29系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S4-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S4-2","DP29",4,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s4-2' and c.id = 'f4a7d7fc-ff48-575e-b863-408c16aade93'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8b2fada6-1273-5d34-95be-5b1eea72983b'::uuid, 'connector', E'dp2911-s4-2-sr', E'DP29系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S4-2-SR', '圆形连接器', E'DP2911/SX-2-SR', null, '{}'::jsonb, 13590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S4-2-SR","DP29",4,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s4-2-sr' and c.id = '8b2fada6-1273-5d34-95be-5b1eea72983b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a4bcb76a-3174-5753-a335-017caeece5cf'::uuid, 'connector', E'dp2911-s5-2', E'DP29系列 航空插座 5芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S5-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S5-2","DP29",5,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s5-2' and c.id = 'a4bcb76a-3174-5753-a335-017caeece5cf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7f5cd0b0-b300-5f05-87b3-83bde282de5b'::uuid, 'connector', E'dp2911-s6-2', E'DP29系列 航空插座 6芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S6-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S6-2","DP29",6,"female"]', 0, '元/个', 12, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s6-2' and c.id = '7f5cd0b0-b300-5f05-87b3-83bde282de5b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fadea376-abb4-56b5-b024-6d3097aea392'::uuid, 'connector', E'dp2911-s7-2', E'DP29系列 航空插座 7芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S7-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S7-2","DP29",7,"female"]', 0, '元/个', 12.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s7-2' and c.id = 'fadea376-abb4-56b5-b024-6d3097aea392'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('60c42590-11cb-55d2-8fb0-695ba594ebe6'::uuid, 'connector', E'dp2911-s8-2', E'DP29系列 航空插座 8芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S8-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S8-2","DP29",8,"female"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s8-2' and c.id = '60c42590-11cb-55d2-8fb0-695ba594ebe6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a9ade2bd-eefd-5e8f-8ba7-67b1a5872b56'::uuid, 'connector', E'dp2911-s9-2', E'DP29系列 航空插座 9芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'DP2911/S9-2', '圆形连接器', E'DP2911/SX-2', null, '{}'::jsonb, 13640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯电缆对接母插座 螺钉压接 电缆直径13-16mm', E'["DP2911/S9-2","DP29",9,"female"]', 0, '元/个', 13.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s9-2' and c.id = 'a9ade2bd-eefd-5e8f-8ba7-67b1a5872b56'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d00bcf24-0544-5c1e-be46-d39d381ead78'::uuid, 'connector', E'dp2912-p10', E'DP29系列 航空插座 10芯后螺母公插座 焊线式', E'DP2912/P10', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯后螺母公插座 焊线式', E'["DP2912/P10","DP29",10,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p10' and c.id = 'd00bcf24-0544-5c1e-be46-d39d381ead78'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6a298c62-eedf-54a3-86b3-3efbdba44752'::uuid, 'connector', E'dp2912-p10-2', E'DP29系列 航空插座 10芯后螺母公插座 螺钉压接', E'DP2912/P10-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13660, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯后螺母公插座 螺钉压接', E'["DP2912/P10-2","DP29",10,"male"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p10-2' and c.id = '6a298c62-eedf-54a3-86b3-3efbdba44752'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cf82b0fb-6cb2-53df-9322-2a9dab6ce642'::uuid, 'connector', E'dp2912-p10b', E'DP29系列 航空插座 10B芯后螺母公插座 焊线式', E'DP2912/P10B', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13670, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯后螺母公插座 焊线式', E'["DP2912/P10B","DP29",10,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p10b' and c.id = 'cf82b0fb-6cb2-53df-9322-2a9dab6ce642'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('02892181-b137-59b7-a332-f2c632b124d3'::uuid, 'connector', E'dp2912-p12', E'DP29系列 航空插座 12芯后螺母公插座 焊线式', E'DP2912/P12', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13680, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯后螺母公插座 焊线式', E'["DP2912/P12","DP29",12,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p12' and c.id = '02892181-b137-59b7-a332-f2c632b124d3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e8362adc-73d2-530b-a8ac-3eceae4d5829'::uuid, 'connector', E'dp2912-p12-2', E'DP29系列 航空插座 12芯后螺母公插座 螺钉压接', E'DP2912/P12-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13690, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯后螺母公插座 螺钉压接', E'["DP2912/P12-2","DP29",12,"male"]', 0, '元/个', 15.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p12-2' and c.id = 'e8362adc-73d2-530b-a8ac-3eceae4d5829'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f2fb46d9-80c6-5ad6-8d4f-194ed648b3dc'::uuid, 'connector', E'dp2912-p16', E'DP29系列 航空插座 16芯后螺母公插座 焊线式', E'DP2912/P16', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13700, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯后螺母公插座 焊线式', E'["DP2912/P16","DP29",16,"male"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p16' and c.id = 'f2fb46d9-80c6-5ad6-8d4f-194ed648b3dc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('248c8cfe-120a-5999-b885-61f3be65c7ca'::uuid, 'connector', E'dp2912-p17', E'DP29系列 航空插座 17芯后螺母公插座 焊线式', E'DP2912/P17', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13710, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯后螺母公插座 焊线式', E'["DP2912/P17","DP29",17,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p17' and c.id = '248c8cfe-120a-5999-b885-61f3be65c7ca'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2f10a618-2513-5522-a3e6-bdd2c9fa5c91'::uuid, 'connector', E'dp2912-p2', E'DP29系列 航空插座 2芯后螺母公插座 焊线式', E'DP2912/P2', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13720, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯后螺母公插座 焊线式', E'["DP2912/P2","DP29",2,"male"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p2' and c.id = '2f10a618-2513-5522-a3e6-bdd2c9fa5c91'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('56098920-4c08-5cee-89e7-734b86e96f2b'::uuid, 'connector', E'dp2912-p2-2', E'DP29系列 航空插座 2芯后螺母公插座 螺钉压接', E'DP2912/P2-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13730, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯后螺母公插座 螺钉压接', E'["DP2912/P2-2","DP29",2,"male"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p2-2' and c.id = '56098920-4c08-5cee-89e7-734b86e96f2b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('49866ff6-177e-5bfc-89fc-ee92b35dd350'::uuid, 'connector', E'dp2912-p20', E'DP29系列 航空插座 20芯后螺母公插座 焊线式', E'DP2912/P20', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13740, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯后螺母公插座 焊线式', E'["DP2912/P20","DP29",20,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p20' and c.id = '49866ff6-177e-5bfc-89fc-ee92b35dd350'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4fe3bdfc-039e-5c23-ae7b-674c282354d5'::uuid, 'connector', E'dp2912-p24', E'DP29系列 航空插座 24芯后螺母公插座 焊线式', E'DP2912/P24', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13750, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯后螺母公插座 焊线式', E'["DP2912/P24","DP29",24,"male"]', 0, '元/个', 11.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p24' and c.id = '4fe3bdfc-039e-5c23-ae7b-674c282354d5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('637fec9c-2f59-545e-8b97-0aca0a6b5e7b'::uuid, 'connector', E'dp2912-p26', E'DP29系列 航空插座 26芯后螺母公插座 焊线式', E'DP2912/P26', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13760, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯后螺母公插座 焊线式', E'["DP2912/P26","DP29",26,"male"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p26' and c.id = '637fec9c-2f59-545e-8b97-0aca0a6b5e7b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('46d4802d-dddc-585b-bb6c-68dd94721127'::uuid, 'connector', E'dp2912-p3', E'DP29系列 航空插座 3芯后螺母公插座 焊线式', E'DP2912/P3', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13770, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯后螺母公插座 焊线式', E'["DP2912/P3","DP29",3,"male"]', 0, '元/个', 8.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p3' and c.id = '46d4802d-dddc-585b-bb6c-68dd94721127'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('87ea6942-46a0-504f-86ce-7d5699189857'::uuid, 'connector', E'dp2912-p3-2', E'DP29系列 航空插座 3芯后螺母公插座 螺钉压接', E'DP2912/P3-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13780, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯后螺母公插座 螺钉压接', E'["DP2912/P3-2","DP29",3,"male"]', 0, '元/个', 9.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p3-2' and c.id = '87ea6942-46a0-504f-86ce-7d5699189857'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('59570214-1201-507f-95fe-eb5c2e8e82bd'::uuid, 'connector', E'dp2912-p35', E'DP29系列 航空插座 35芯后螺母公插座 焊线式', E'DP2912/P35', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13790, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯后螺母公插座 焊线式', E'["DP2912/P35","DP29",35,"male"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p35' and c.id = '59570214-1201-507f-95fe-eb5c2e8e82bd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fa3c5588-5c55-5d1a-985c-d9c070b0a547'::uuid, 'connector', E'dp2912-p4', E'DP29系列 航空插座 4芯后螺母公插座 焊线式', E'DP2912/P4', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13800, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯后螺母公插座 焊线式', E'["DP2912/P4","DP29",4,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p4' and c.id = 'fa3c5588-5c55-5d1a-985c-d9c070b0a547'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7ea7fad3-12cb-5844-815a-13967fa689d2'::uuid, 'connector', E'dp2912-p4-2', E'DP29系列 航空插座 4芯后螺母公插座 螺钉压接', E'DP2912/P4-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13810, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯后螺母公插座 螺钉压接', E'["DP2912/P4-2","DP29",4,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p4-2' and c.id = '7ea7fad3-12cb-5844-815a-13967fa689d2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('302fe1a5-d2ce-59b1-bc2b-3388a1fb2703'::uuid, 'connector', E'dp2912-p5-2', E'DP29系列 航空插座 5芯后螺母公插座 螺钉压接', E'DP2912/P5-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13820, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯后螺母公插座 螺钉压接', E'["DP2912/P5-2","DP29",5,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p5-2' and c.id = '302fe1a5-d2ce-59b1-bc2b-3388a1fb2703'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3111f8e3-bbcc-5e1f-90f5-1b9cb9ad904a'::uuid, 'connector', E'dp2912-p6-2', E'DP29系列 航空插座 6芯后螺母公插座 螺钉压接', E'DP2912/P6-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13830, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯后螺母公插座 螺钉压接', E'["DP2912/P6-2","DP29",6,"male"]', 0, '元/个', 11.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p6-2' and c.id = '3111f8e3-bbcc-5e1f-90f5-1b9cb9ad904a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('52f42f95-ab43-5780-abb5-837901f97fee'::uuid, 'connector', E'dp2912-p7', E'DP29系列 航空插座 7芯后螺母公插座 焊线式', E'DP2912/P7', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13840, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯后螺母公插座 焊线式', E'["DP2912/P7","DP29",7,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p7' and c.id = '52f42f95-ab43-5780-abb5-837901f97fee'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8d82b29e-5861-5111-b79a-e55e62e88dc9'::uuid, 'connector', E'dp2912-p7-2', E'DP29系列 航空插座 7芯后螺母公插座 螺钉压接', E'DP2912/P7-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13850, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯后螺母公插座 螺钉压接', E'["DP2912/P7-2","DP29",7,"male"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p7-2' and c.id = '8d82b29e-5861-5111-b79a-e55e62e88dc9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('64216e3b-6908-55d8-9ddc-494a7b61a846'::uuid, 'connector', E'dp2912-p7-5', E'DP29系列 航空插座 7芯后螺母公插座 焊线式 焊接式插针处不灌胶 定制款', E'DP2912/P7-5', '圆形连接器', E'DP2912/P7-5', null, '{}'::jsonb, 13860, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯后螺母公插座 焊线式 焊接式插针处不灌胶 定制款', E'["DP2912/P7-5","DP29",7,"male"]', 0, '元/个', 10.112, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p7-5' and c.id = '64216e3b-6908-55d8-9ddc-494a7b61a846'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dedf3495-4b9e-5008-853c-0cccc0302d46'::uuid, 'connector', E'dp2912-p8', E'DP29系列 航空插座 8芯后螺母公插座 焊线式', E'DP2912/P8', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13870, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯后螺母公插座 焊线式', E'["DP2912/P8","DP29",8,"male"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p8' and c.id = 'dedf3495-4b9e-5008-853c-0cccc0302d46'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2bafdb1e-5f8a-5844-bde4-949446dab350'::uuid, 'connector', E'dp2912-p8-2', E'DP29系列 航空插座 8芯后螺母公插座 螺钉压接', E'DP2912/P8-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13880, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯后螺母公插座 螺钉压接', E'["DP2912/P8-2","DP29",8,"male"]', 0, '元/个', 12.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p8-2' and c.id = '2bafdb1e-5f8a-5844-bde4-949446dab350'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3bd1f3f5-651b-5028-8ea2-4909cfa53df7'::uuid, 'connector', E'dp2912-p9', E'DP29系列 航空插座 9芯(4大+5小针)后螺母公插座 焊线式', E'DP2912/P9', '圆形连接器', E'DP2912/PX', null, '{}'::jsonb, 13890, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针)后螺母公插座 焊线式', E'["DP2912/P9","DP29",9,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p9' and c.id = '3bd1f3f5-651b-5028-8ea2-4909cfa53df7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bdf22ea6-5e9e-5238-83b3-023e3331f91e'::uuid, 'connector', E'dp2912-p9-2', E'DP29系列 航空插座 9芯后螺母公插座 螺钉压接', E'DP2912/P9-2', '圆形连接器', E'DP2912/PX-2', null, '{}'::jsonb, 13900, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯后螺母公插座 螺钉压接', E'["DP2912/P9-2","DP29",9,"male"]', 0, '元/个', 12.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-p9-2' and c.id = 'bdf22ea6-5e9e-5238-83b3-023e3331f91e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f42e7ab3-e803-5a72-b652-82e7c4c0e6a1'::uuid, 'connector', E'dp2912-s10', E'DP29系列 航空插座 10芯后螺母母插座 焊线式', E'DP2912/S10', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 13910, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯后螺母母插座 焊线式', E'["DP2912/S10","DP29",10,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s10' and c.id = 'f42e7ab3-e803-5a72-b652-82e7c4c0e6a1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('98cd6c7d-42ae-55a4-8ef4-cbfa44f2a136'::uuid, 'connector', E'dp2912-s10-2', E'DP29系列 航空插座 10芯后螺母母插座 螺钉压接', E'DP2912/S10-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 13920, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯后螺母母插座 螺钉压接', E'["DP2912/S10-2","DP29",10,"female"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s10-2' and c.id = '98cd6c7d-42ae-55a4-8ef4-cbfa44f2a136'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d08e2a66-8260-5185-981d-965e14f4af3d'::uuid, 'connector', E'dp2912-s10b', E'DP29系列 航空插座 10B芯后螺母母插座 焊线式', E'DP2912/S10B', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 13930, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯后螺母母插座 焊线式', E'["DP2912/S10B","DP29",10,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s10b' and c.id = 'd08e2a66-8260-5185-981d-965e14f4af3d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('be9e2e6b-1303-5ad9-958a-e73307349068'::uuid, 'connector', E'dp2912-s12', E'DP29系列 航空插座 12芯后螺母母插座 焊线式', E'DP2912/S12', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 13940, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯后螺母母插座 焊线式', E'["DP2912/S12","DP29",12,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s12' and c.id = 'be9e2e6b-1303-5ad9-958a-e73307349068'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0d54eb17-fb23-5bcd-9153-93edc32c0b19'::uuid, 'connector', E'dp2912-s12-2', E'DP29系列 航空插座 12芯后螺母母插座 螺钉压接', E'DP2912/S12-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 13950, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯后螺母母插座 螺钉压接', E'["DP2912/S12-2","DP29",12,"female"]', 0, '元/个', 15.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s12-2' and c.id = '0d54eb17-fb23-5bcd-9153-93edc32c0b19'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a7145d94-bb4a-55b7-8fad-1dfbf873368c'::uuid, 'connector', E'dp2912-s16', E'DP29系列 航空插座 16芯后螺母母插座 焊线式', E'DP2912/S16', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 13960, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯后螺母母插座 焊线式', E'["DP2912/S16","DP29",16,"female"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s16' and c.id = 'a7145d94-bb4a-55b7-8fad-1dfbf873368c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('29345db9-fa8f-58f1-948d-968b036672cf'::uuid, 'connector', E'dp2912-s17', E'DP29系列 航空插座 17芯后螺母母插座 焊线式', E'DP2912/S17', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 13970, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯后螺母母插座 焊线式', E'["DP2912/S17","DP29",17,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s17' and c.id = '29345db9-fa8f-58f1-948d-968b036672cf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('14d06f98-f38a-575c-ac4b-ead9a86ec9f7'::uuid, 'connector', E'dp2912-s2', E'DP29系列 航空插座 2芯后螺母母插座 焊线式', E'DP2912/S2', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 13980, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯后螺母母插座 焊线式', E'["DP2912/S2","DP29",2,"female"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s2' and c.id = '14d06f98-f38a-575c-ac4b-ead9a86ec9f7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('70b70e29-7d78-501c-bd99-10e8e58c78a7'::uuid, 'connector', E'dp2912-s2-2', E'DP29系列 航空插座 2芯后螺母母插座 螺钉压接', E'DP2912/S2-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 13990, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯后螺母母插座 螺钉压接', E'["DP2912/S2-2","DP29",2,"female"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s2-2' and c.id = '70b70e29-7d78-501c-bd99-10e8e58c78a7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9baac2b7-fbf3-5048-836a-1ce849c3e940'::uuid, 'connector', E'dp2912-s20', E'DP29系列 航空插座 20芯后螺母母插座 焊线式', E'DP2912/S20', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯后螺母母插座 焊线式', E'["DP2912/S20","DP29",20,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s20' and c.id = '9baac2b7-fbf3-5048-836a-1ce849c3e940'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fb47a7ef-1013-5a22-9f3e-b9dd50219c95'::uuid, 'connector', E'dp2912-s24', E'DP29系列 航空插座 24芯后螺母母插座 焊线式', E'DP2912/S24', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯后螺母母插座 焊线式', E'["DP2912/S24","DP29",24,"female"]', 0, '元/个', 11.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s24' and c.id = 'fb47a7ef-1013-5a22-9f3e-b9dd50219c95'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('815f4c78-2b97-5e67-9882-7a2d843bed67'::uuid, 'connector', E'dp2912-s26', E'DP29系列 航空插座 26芯后螺母母插座 焊线式', E'DP2912/S26', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯后螺母母插座 焊线式', E'["DP2912/S26","DP29",26,"female"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s26' and c.id = '815f4c78-2b97-5e67-9882-7a2d843bed67'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e8570e6e-5220-574e-a597-f0636c662c09'::uuid, 'connector', E'dp2912-s3', E'DP29系列 航空插座 3芯后螺母母插座 焊线式', E'DP2912/S3', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯后螺母母插座 焊线式', E'["DP2912/S3","DP29",3,"female"]', 0, '元/个', 8.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s3' and c.id = 'e8570e6e-5220-574e-a597-f0636c662c09'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6a6a0731-2739-54e8-a3d4-85e565113a74'::uuid, 'connector', E'dp2912-s3-2', E'DP29系列 航空插座 3芯后螺母母插座 螺钉压接', E'DP2912/S3-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 14040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯后螺母母插座 螺钉压接', E'["DP2912/S3-2","DP29",3,"female"]', 0, '元/个', 9.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s3-2' and c.id = '6a6a0731-2739-54e8-a3d4-85e565113a74'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f01ead2b-fad6-5eb5-8d9c-cdfc12fcee88'::uuid, 'connector', E'dp2912-s35', E'DP29系列 航空插座 35芯后螺母母插座 焊线式', E'DP2912/S35', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯后螺母母插座 焊线式', E'["DP2912/S35","DP29",35,"female"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s35' and c.id = 'f01ead2b-fad6-5eb5-8d9c-cdfc12fcee88'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0ffc6c03-3fc8-557b-b431-d7c5e9829ad8'::uuid, 'connector', E'dp2912-s4', E'DP29系列 航空插座 4芯后螺母母插座 焊线式', E'DP2912/S4', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯后螺母母插座 焊线式', E'["DP2912/S4","DP29",4,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s4' and c.id = '0ffc6c03-3fc8-557b-b431-d7c5e9829ad8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bb7db6bb-5a27-5767-bb48-6a463492ff33'::uuid, 'connector', E'dp2912-s4-2', E'DP29系列 航空插座 4芯后螺母母插座 螺钉压接', E'DP2912/S4-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 14070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯后螺母母插座 螺钉压接', E'["DP2912/S4-2","DP29",4,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s4-2' and c.id = 'bb7db6bb-5a27-5767-bb48-6a463492ff33'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bdd0fb6f-64da-571c-be8e-b16b2de12ae3'::uuid, 'connector', E'dp2912-s4-2-1', E'DP29系列 航空插座 4芯后螺母母插座 螺钉压接 带丝印款', E'DP2912/S4-2-1', '圆形连接器', E'DP2912/S4-2-1', null, '{}'::jsonb, 14080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯后螺母母插座 螺钉压接 带丝印款', E'["DP2912/S4-2-1","DP29",4,"female"]', 0, '元/个', 10.608, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s4-2-1' and c.id = 'bdd0fb6f-64da-571c-be8e-b16b2de12ae3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('17da6aa3-e927-5688-9015-7abfd79ce009'::uuid, 'connector', E'dp2912-s5-2', E'DP29系列 航空插座 5芯后螺母母插座 螺钉压接', E'DP2912/S5-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 14090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯后螺母母插座 螺钉压接', E'["DP2912/S5-2","DP29",5,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s5-2' and c.id = '17da6aa3-e927-5688-9015-7abfd79ce009'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8395fb78-daa0-5cec-870e-5b344733d272'::uuid, 'connector', E'dp2912-s6-2', E'DP29系列 航空插座 6芯后螺母母插座 螺钉压接', E'DP2912/S6-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 14100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯后螺母母插座 螺钉压接', E'["DP2912/S6-2","DP29",6,"female"]', 0, '元/个', 11.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s6-2' and c.id = '8395fb78-daa0-5cec-870e-5b344733d272'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('402f9d14-406a-5b81-8b24-ba72cf7eae8b'::uuid, 'connector', E'dp2912-s7', E'DP29系列 航空插座 7芯后螺母母插座 焊线式', E'DP2912/S7', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯后螺母母插座 焊线式', E'["DP2912/S7","DP29",7,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s7' and c.id = '402f9d14-406a-5b81-8b24-ba72cf7eae8b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('31110c50-b13e-575a-865d-821fda7352c4'::uuid, 'connector', E'dp2912-s7-2', E'DP29系列 航空插座 7芯后螺母母插座 螺钉压接', E'DP2912/S7-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 14120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯后螺母母插座 螺钉压接', E'["DP2912/S7-2","DP29",7,"female"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s7-2' and c.id = '31110c50-b13e-575a-865d-821fda7352c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('65fb2810-94ca-5c55-81c7-336322023b82'::uuid, 'connector', E'dp2912-s7-5', E'DP29系列 航空插座 7芯后螺母母插座 焊线式 焊接式插针处不灌胶 定制款', E'DP2912/S7-5', '圆形连接器', E'DP2912/S7-5', null, '{}'::jsonb, 14130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯后螺母母插座 焊线式 焊接式插针处不灌胶 定制款', E'["DP2912/S7-5","DP29",7,"female"]', 0, '元/个', 10.112, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s7-5' and c.id = '65fb2810-94ca-5c55-81c7-336322023b82'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('af730409-58a4-5f5f-ae54-1c5d6e9e325b'::uuid, 'connector', E'dp2912-s8', E'DP29系列 航空插座 8芯后螺母母插座 焊线式', E'DP2912/S8', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯后螺母母插座 焊线式', E'["DP2912/S8","DP29",8,"female"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s8' and c.id = 'af730409-58a4-5f5f-ae54-1c5d6e9e325b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5caa526b-50c3-572e-b03c-d22946606f3f'::uuid, 'connector', E'dp2912-s8-2', E'DP29系列 航空插座 8芯后螺母母插座 螺钉压接', E'DP2912/S8-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 14150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯后螺母母插座 螺钉压接', E'["DP2912/S8-2","DP29",8,"female"]', 0, '元/个', 12.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s8-2' and c.id = '5caa526b-50c3-572e-b03c-d22946606f3f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5be96748-ab2a-52cc-abe1-4c4bf7b76c63'::uuid, 'connector', E'dp2912-s9', E'DP29系列 航空插座 9芯(4大+5小针)后螺母母插座 焊线式', E'DP2912/S9', '圆形连接器', E'DP2912/SX', null, '{}'::jsonb, 14160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针)后螺母母插座 焊线式', E'["DP2912/S9","DP29",9,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s9' and c.id = '5be96748-ab2a-52cc-abe1-4c4bf7b76c63'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('417c3a5f-92dc-5bf0-beff-46557be7329e'::uuid, 'connector', E'dp2912-s9-2', E'DP29系列 航空插座 9芯后螺母母插座 螺钉压接', E'DP2912/S9-2', '圆形连接器', E'DP2912/SX-2', null, '{}'::jsonb, 14170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯后螺母母插座 螺钉压接', E'["DP2912/S9-2","DP29",9,"female"]', 0, '元/个', 12.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2912-s9-2' and c.id = '417c3a5f-92dc-5bf0-beff-46557be7329e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b9933281-f57b-575c-8d51-858c5f6edc0d'::uuid, 'connector', E'dp2913-p10', E'DP29系列 航空插座 10芯 两孔法兰公插座 焊线式', E'DP2913/P10', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯 两孔法兰公插座 焊线式', E'["DP2913/P10","DP29",10,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p10' and c.id = 'b9933281-f57b-575c-8d51-858c5f6edc0d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0752667c-6b77-5251-9dbd-68d39b9ad3f4'::uuid, 'connector', E'dp2913-p10-2', E'DP29系列 航空插座 10芯两孔法兰公插座 螺钉压接', E'DP2913/P10-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯两孔法兰公插座 螺钉压接', E'["DP2913/P10-2","DP29",10,"male"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p10-2' and c.id = '0752667c-6b77-5251-9dbd-68d39b9ad3f4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2f74cf97-22c0-5b00-b1b7-466628f0b68a'::uuid, 'connector', E'dp2913-p10b', E'DP29系列 航空插座 10B芯 两孔法兰公插座 焊线式', E'DP2913/P10B', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯 两孔法兰公插座 焊线式', E'["DP2913/P10B","DP29",10,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p10b' and c.id = '2f74cf97-22c0-5b00-b1b7-466628f0b68a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e26c58e8-b8e6-5dfd-981b-fd752365f1dd'::uuid, 'connector', E'dp2913-p12', E'DP29系列 航空插座 12芯 两孔法兰公插座 焊线式', E'DP2913/P12', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯 两孔法兰公插座 焊线式', E'["DP2913/P12","DP29",12,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p12' and c.id = 'e26c58e8-b8e6-5dfd-981b-fd752365f1dd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1a66a2a3-877a-583f-aabc-9c5f5933f9d3'::uuid, 'connector', E'dp2913-p12-2', E'DP29系列 航空插座 12芯两孔法兰公插座 螺钉压接', E'DP2913/P12-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯两孔法兰公插座 螺钉压接', E'["DP2913/P12-2","DP29",12,"male"]', 0, '元/个', 15.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p12-2' and c.id = '1a66a2a3-877a-583f-aabc-9c5f5933f9d3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c949f3bb-387f-509c-ba84-566c36278f78'::uuid, 'connector', E'dp2913-p16', E'DP29系列 航空插座 16芯 两孔法兰公插座 焊线式', E'DP2913/P16', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯 两孔法兰公插座 焊线式', E'["DP2913/P16","DP29",16,"male"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p16' and c.id = 'c949f3bb-387f-509c-ba84-566c36278f78'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e86c1d58-951c-5715-ade7-7c5a2e81ddc3'::uuid, 'connector', E'dp2913-p17', E'DP29系列 航空插座 17芯 两孔法兰公插座 焊线式', E'DP2913/P17', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯 两孔法兰公插座 焊线式', E'["DP2913/P17","DP29",17,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p17' and c.id = 'e86c1d58-951c-5715-ade7-7c5a2e81ddc3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('59ee16d3-6b4c-543e-a9bb-f1a9ba356f81'::uuid, 'connector', E'dp2913-p2', E'DP29系列 航空插座 2芯 两孔法兰公插座 焊线式', E'DP2913/P2', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯 两孔法兰公插座 焊线式', E'["DP2913/P2","DP29",2,"male"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p2' and c.id = '59ee16d3-6b4c-543e-a9bb-f1a9ba356f81'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fa53727d-f649-570f-baf1-3f9e74f2a33b'::uuid, 'connector', E'dp2913-p2-2', E'DP29系列 航空插座 2芯两孔法兰公插座 螺钉压接', E'DP2913/P2-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯两孔法兰公插座 螺钉压接', E'["DP2913/P2-2","DP29",2,"male"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p2-2' and c.id = 'fa53727d-f649-570f-baf1-3f9e74f2a33b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('167f9a35-7e78-5d1e-9399-e865ce988ae4'::uuid, 'connector', E'dp2913-p20', E'DP29系列 航空插座 20芯 两孔法兰公插座 焊线式', E'DP2913/P20', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯 两孔法兰公插座 焊线式', E'["DP2913/P20","DP29",20,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p20' and c.id = '167f9a35-7e78-5d1e-9399-e865ce988ae4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('60185581-65de-55d0-964e-1530839401b5'::uuid, 'connector', E'dp2913-p24', E'DP29系列 航空插座 24芯 两孔法兰公插座 焊线式', E'DP2913/P24', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯 两孔法兰公插座 焊线式', E'["DP2913/P24","DP29",24,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p24' and c.id = '60185581-65de-55d0-964e-1530839401b5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('720f5bc5-6779-58fa-a5e9-857cc11fca47'::uuid, 'connector', E'dp2913-p26', E'DP29系列 航空插座 26芯 两孔法兰公插座 焊线式', E'DP2913/P26', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯 两孔法兰公插座 焊线式', E'["DP2913/P26","DP29",26,"male"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p26' and c.id = '720f5bc5-6779-58fa-a5e9-857cc11fca47'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('916df6ee-ca0f-5c99-9a47-701ac6cb7412'::uuid, 'connector', E'dp2913-p3', E'DP29系列 航空插座 3芯 两孔法兰公插座 焊线式', E'DP2913/P3', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯 两孔法兰公插座 焊线式', E'["DP2913/P3","DP29",3,"male"]', 0, '元/个', 8.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p3' and c.id = '916df6ee-ca0f-5c99-9a47-701ac6cb7412'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('263b8905-a393-5910-9ff8-778102b8af26'::uuid, 'connector', E'dp2913-p3-2', E'DP29系列 航空插座 3芯两孔法兰公插座 螺钉压接', E'DP2913/P3-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯两孔法兰公插座 螺钉压接', E'["DP2913/P3-2","DP29",3,"male"]', 0, '元/个', 9.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p3-2' and c.id = '263b8905-a393-5910-9ff8-778102b8af26'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bb97d35c-373c-599c-bcbc-798573f132d8'::uuid, 'connector', E'dp2913-p35', E'DP29系列 航空插座 35芯两孔法兰公插座 焊线式', E'DP2913/P35', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯两孔法兰公插座 焊线式', E'["DP2913/P35","DP29",35,"male"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p35' and c.id = 'bb97d35c-373c-599c-bcbc-798573f132d8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cb757b16-01b2-52f5-8d5a-7649e2e0c94d'::uuid, 'connector', E'dp2913-p4', E'DP29系列 航空插座 4芯 两孔法兰公插座 焊线式', E'DP2913/P4', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯 两孔法兰公插座 焊线式', E'["DP2913/P4","DP29",4,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p4' and c.id = 'cb757b16-01b2-52f5-8d5a-7649e2e0c94d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b2584cf9-3c0a-5db0-b4e1-b135edb3be79'::uuid, 'connector', E'dp2913-p4-2', E'DP29系列 航空插座 4芯两孔法兰公插座 螺钉压接', E'DP2913/P4-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯两孔法兰公插座 螺钉压接', E'["DP2913/P4-2","DP29",4,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p4-2' and c.id = 'b2584cf9-3c0a-5db0-b4e1-b135edb3be79'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bea765cb-ce8d-5b79-8fd8-fbd13a5892ea'::uuid, 'connector', E'dp2913-p5-2', E'DP29系列 航空插座 5芯两孔法兰公插座 螺钉压接', E'DP2913/P5-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯两孔法兰公插座 螺钉压接', E'["DP2913/P5-2","DP29",5,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p5-2' and c.id = 'bea765cb-ce8d-5b79-8fd8-fbd13a5892ea'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9bea829d-fbee-5f59-b4d3-f63afb75ecb6'::uuid, 'connector', E'dp2913-p6-2', E'DP29系列 航空插座 6芯两孔法兰公插座 螺钉压接', E'DP2913/P6-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯两孔法兰公插座 螺钉压接', E'["DP2913/P6-2","DP29",6,"male"]', 0, '元/个', 11.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p6-2' and c.id = '9bea829d-fbee-5f59-b4d3-f63afb75ecb6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('771ef68e-f23f-5fdb-a0ad-e25d3ae2c53e'::uuid, 'connector', E'dp2913-p7', E'DP29系列 航空插座 7芯 两孔法兰公插座 焊线式', E'DP2913/P7', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯 两孔法兰公插座 焊线式', E'["DP2913/P7","DP29",7,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p7' and c.id = '771ef68e-f23f-5fdb-a0ad-e25d3ae2c53e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('111cf67e-a14c-522d-931f-d779d9194eea'::uuid, 'connector', E'dp2913-p7-2', E'DP29系列 航空插座 7芯两孔法兰公插座 螺钉压接', E'DP2913/P7-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯两孔法兰公插座 螺钉压接', E'["DP2913/P7-2","DP29",7,"male"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p7-2' and c.id = '111cf67e-a14c-522d-931f-d779d9194eea'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1872d9a6-0927-589c-9a40-a75cc3d10d2e'::uuid, 'connector', E'dp2913-p8', E'DP29系列 航空插座 8芯 两孔法兰公插座 焊线式', E'DP2913/P8', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯 两孔法兰公插座 焊线式', E'["DP2913/P8","DP29",8,"male"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p8' and c.id = '1872d9a6-0927-589c-9a40-a75cc3d10d2e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('645a2f6d-9d85-50ed-9955-581a80d63c42'::uuid, 'connector', E'dp2913-p8-2', E'DP29系列 航空插座 8芯两孔法兰公插座 螺钉压接', E'DP2913/P8-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯两孔法兰公插座 螺钉压接', E'["DP2913/P8-2","DP29",8,"male"]', 0, '元/个', 12.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p8-2' and c.id = '645a2f6d-9d85-50ed-9955-581a80d63c42'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('94448b30-c7db-518a-a565-fa7f008b5870'::uuid, 'connector', E'dp2913-p9', E'DP29系列 航空插座 9芯(4大+5小针) 两孔法兰公插座 焊线式', E'DP2913/P9', '圆形连接器', E'DP2913/PX', null, '{}'::jsonb, 14410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针) 两孔法兰公插座 焊线式', E'["DP2913/P9","DP29",9,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p9' and c.id = '94448b30-c7db-518a-a565-fa7f008b5870'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d00a9ea0-8ac1-51ed-9473-97bdf7ec6574'::uuid, 'connector', E'dp2913-p9-2', E'DP29系列 航空插座 9芯两孔法兰公插座 螺钉压接', E'DP2913/P9-2', '圆形连接器', E'DP2913/PX-2', null, '{}'::jsonb, 14420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯两孔法兰公插座 螺钉压接', E'["DP2913/P9-2","DP29",9,"male"]', 0, '元/个', 12.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-p9-2' and c.id = 'd00a9ea0-8ac1-51ed-9473-97bdf7ec6574'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5ff21862-f0ed-5123-a33e-cc67a31ac984'::uuid, 'connector', E'dp2913-s10', E'DP29系列 航空插座 10芯 两孔法兰母插座 焊线式', E'DP2913/S10', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯 两孔法兰母插座 焊线式', E'["DP2913/S10","DP29",10,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s10' and c.id = '5ff21862-f0ed-5123-a33e-cc67a31ac984'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('85a8ab30-b242-534d-80c3-ff8f9ab0e14f'::uuid, 'connector', E'dp2913-s10-2', E'DP29系列 航空插座 10芯两孔法兰母插座 螺钉压接', E'DP2913/S10-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯两孔法兰母插座 螺钉压接', E'["DP2913/S10-2","DP29",10,"female"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s10-2' and c.id = '85a8ab30-b242-534d-80c3-ff8f9ab0e14f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d6598701-a69f-5008-81cc-5ca072dc8566'::uuid, 'connector', E'dp2913-s10b', E'DP29系列 航空插座 10B芯 两孔法兰母插座 焊线式', E'DP2913/S10B', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯 两孔法兰母插座 焊线式', E'["DP2913/S10B","DP29",10,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s10b' and c.id = 'd6598701-a69f-5008-81cc-5ca072dc8566'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('581d45a4-e22b-543e-b254-47c5b770f6a4'::uuid, 'connector', E'dp2913-s12', E'DP29系列 航空插座 12芯 两孔法兰母插座 焊线式', E'DP2913/S12', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯 两孔法兰母插座 焊线式', E'["DP2913/S12","DP29",12,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s12' and c.id = '581d45a4-e22b-543e-b254-47c5b770f6a4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dfd2da63-5eaf-5818-af98-7f56613b653b'::uuid, 'connector', E'dp2913-s12-2', E'DP29系列 航空插座 12芯两孔法兰母插座 螺钉压接', E'DP2913/S12-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯两孔法兰母插座 螺钉压接', E'["DP2913/S12-2","DP29",12,"female"]', 0, '元/个', 15.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s12-2' and c.id = 'dfd2da63-5eaf-5818-af98-7f56613b653b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a76178e4-d238-5722-88df-ed81af5c4786'::uuid, 'connector', E'dp2913-s16', E'DP29系列 航空插座 16芯 两孔法兰母插座 焊线式', E'DP2913/S16', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯 两孔法兰母插座 焊线式', E'["DP2913/S16","DP29",16,"female"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s16' and c.id = 'a76178e4-d238-5722-88df-ed81af5c4786'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('48aa6cb9-077d-5e3d-9d4d-7116deb46d5e'::uuid, 'connector', E'dp2913-s17', E'DP29系列 航空插座 17芯 两孔法兰母插座 焊线式', E'DP2913/S17', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯 两孔法兰母插座 焊线式', E'["DP2913/S17","DP29",17,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s17' and c.id = '48aa6cb9-077d-5e3d-9d4d-7116deb46d5e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d19094ac-4e9f-5d06-838f-094b857c68fa'::uuid, 'connector', E'dp2913-s2', E'DP29系列 航空插座 2芯 两孔法兰母插座 焊线式', E'DP2913/S2', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯 两孔法兰母插座 焊线式', E'["DP2913/S2","DP29",2,"female"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s2' and c.id = 'd19094ac-4e9f-5d06-838f-094b857c68fa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7a33876f-de0c-5f24-8704-e88a5a0a0f1f'::uuid, 'connector', E'dp2913-s2-2', E'DP29系列 航空插座 2芯两孔法兰母插座 螺钉压接', E'DP2913/S2-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯两孔法兰母插座 螺钉压接', E'["DP2913/S2-2","DP29",2,"female"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s2-2' and c.id = '7a33876f-de0c-5f24-8704-e88a5a0a0f1f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4a110112-9552-5d4a-bc2d-240af3a9880a'::uuid, 'connector', E'dp2913-s20', E'DP29系列 航空插座 20芯 两孔法兰母插座 焊线式', E'DP2913/S20', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯 两孔法兰母插座 焊线式', E'["DP2913/S20","DP29",20,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s20' and c.id = '4a110112-9552-5d4a-bc2d-240af3a9880a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b1090e3a-1fa6-5d5e-bc8a-94357ccae807'::uuid, 'connector', E'dp2913-s24', E'DP29系列 航空插座 24芯 两孔法兰母插座 焊线式', E'DP2913/S24', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯 两孔法兰母插座 焊线式', E'["DP2913/S24","DP29",24,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s24' and c.id = 'b1090e3a-1fa6-5d5e-bc8a-94357ccae807'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f3eabf16-f4b3-51aa-8b93-3537a818f72e'::uuid, 'connector', E'dp2913-s26', E'DP29系列 航空插座 26芯 两孔法兰母插座 焊线式', E'DP2913/S26', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯 两孔法兰母插座 焊线式', E'["DP2913/S26","DP29",26,"female"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s26' and c.id = 'f3eabf16-f4b3-51aa-8b93-3537a818f72e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b3150424-b811-5dba-aa19-ee681299ea85'::uuid, 'connector', E'dp2913-s3', E'DP29系列 航空插座 3芯 两孔法兰母插座 焊线式', E'DP2913/S3', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯 两孔法兰母插座 焊线式', E'["DP2913/S3","DP29",3,"female"]', 0, '元/个', 8.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s3' and c.id = 'b3150424-b811-5dba-aa19-ee681299ea85'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0499bb3f-0fbc-5011-b3ba-48ca9d38b938'::uuid, 'connector', E'dp2913-s3-2', E'DP29系列 航空插座 3芯两孔法兰母插座 螺钉压接', E'DP2913/S3-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯两孔法兰母插座 螺钉压接', E'["DP2913/S3-2","DP29",3,"female"]', 0, '元/个', 9.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s3-2' and c.id = '0499bb3f-0fbc-5011-b3ba-48ca9d38b938'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ecda94dd-0258-595b-ad2a-3adc84d21596'::uuid, 'connector', E'dp2913-s35', E'DP29系列 航空插座 35芯两孔法兰母插座 焊线式', E'DP2913/S35', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯两孔法兰母插座 焊线式', E'["DP2913/S35","DP29",35,"female"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s35' and c.id = 'ecda94dd-0258-595b-ad2a-3adc84d21596'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('19732a83-a0eb-5c6c-a654-49dc8e62e5ce'::uuid, 'connector', E'dp2913-s4', E'DP29系列 航空插座 4芯 两孔法兰母插座 焊线式', E'DP2913/S4', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯 两孔法兰母插座 焊线式', E'["DP2913/S4","DP29",4,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s4' and c.id = '19732a83-a0eb-5c6c-a654-49dc8e62e5ce'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b901ac55-fc28-5941-8dde-7a6ca217b331'::uuid, 'connector', E'dp2913-s4-2', E'DP29系列 航空插座 4芯两孔法兰母插座 螺钉压接', E'DP2913/S4-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯两孔法兰母插座 螺钉压接', E'["DP2913/S4-2","DP29",4,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s4-2' and c.id = 'b901ac55-fc28-5941-8dde-7a6ca217b331'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5c282f5a-4949-5b32-83c2-dd9c788c510a'::uuid, 'connector', E'dp2913-s5-2', E'DP29系列 航空插座 5芯两孔法兰母插座 螺钉压接', E'DP2913/S5-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯两孔法兰母插座 螺钉压接', E'["DP2913/S5-2","DP29",5,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s5-2' and c.id = '5c282f5a-4949-5b32-83c2-dd9c788c510a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('12d0e114-d022-532f-887b-ffb98c2dd599'::uuid, 'connector', E'dp2913-s6-2', E'DP29系列 航空插座 6芯两孔法兰母插座 螺钉压接', E'DP2913/S6-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯两孔法兰母插座 螺钉压接', E'["DP2913/S6-2","DP29",6,"female"]', 0, '元/个', 11.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s6-2' and c.id = '12d0e114-d022-532f-887b-ffb98c2dd599'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('355fd446-20da-5d19-bacd-a60aee2287e5'::uuid, 'connector', E'dp2913-s7', E'DP29系列 航空插座 7芯 两孔法兰母插座 焊线式', E'DP2913/S7', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯 两孔法兰母插座 焊线式', E'["DP2913/S7","DP29",7,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s7' and c.id = '355fd446-20da-5d19-bacd-a60aee2287e5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c5542b6c-c16e-5f4d-9f22-60eb804af576'::uuid, 'connector', E'dp2913-s7-2', E'DP29系列 航空插座 7芯两孔法兰母插座 螺钉压接', E'DP2913/S7-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯两孔法兰母插座 螺钉压接', E'["DP2913/S7-2","DP29",7,"female"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s7-2' and c.id = 'c5542b6c-c16e-5f4d-9f22-60eb804af576'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2a82fee4-579a-5f4f-afc9-b32a9e533592'::uuid, 'connector', E'dp2913-s8', E'DP29系列 航空插座 8芯 两孔法兰母插座 焊线式', E'DP2913/S8', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯 两孔法兰母插座 焊线式', E'["DP2913/S8","DP29",8,"female"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s8' and c.id = '2a82fee4-579a-5f4f-afc9-b32a9e533592'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('543a55ec-bb21-52ff-91a8-37783fb99480'::uuid, 'connector', E'dp2913-s8-2', E'DP29系列 航空插座 8芯两孔法兰母插座 螺钉压接', E'DP2913/S8-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯两孔法兰母插座 螺钉压接', E'["DP2913/S8-2","DP29",8,"female"]', 0, '元/个', 12.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s8-2' and c.id = '543a55ec-bb21-52ff-91a8-37783fb99480'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('82305748-7c23-5c9e-906c-75371401474a'::uuid, 'connector', E'dp2913-s9', E'DP29系列 航空插座 9芯(4大+5小针) 两孔法兰母插座 焊线式', E'DP2913/S9', '圆形连接器', E'DP2913/SX', null, '{}'::jsonb, 14660, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针) 两孔法兰母插座 焊线式', E'["DP2913/S9","DP29",9,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s9' and c.id = '82305748-7c23-5c9e-906c-75371401474a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('df23fc69-9f1f-5d1f-ba10-a51d10e24ae2'::uuid, 'connector', E'dp2913-s9-2', E'DP29系列 航空插座 9芯两孔法兰母插座 螺钉压接', E'DP2913/S9-2', '圆形连接器', E'DP2913/SX-2', null, '{}'::jsonb, 14670, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯两孔法兰母插座 螺钉压接', E'["DP2913/S9-2","DP29",9,"female"]', 0, '元/个', 12.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2913-s9-2' and c.id = 'df23fc69-9f1f-5d1f-ba10-a51d10e24ae2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2b897af2-ad9e-5d64-8e79-4471cd10ce48'::uuid, 'connector', E'dp2914-p10', E'DP29系列 航空插座 10芯 方形法兰公插座 焊线式', E'DP2914/P10', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14680, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯 方形法兰公插座 焊线式', E'["DP2914/P10","DP29",10,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p10' and c.id = '2b897af2-ad9e-5d64-8e79-4471cd10ce48'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b4bfbb44-eb3c-55c2-8167-3e64f28bfe74'::uuid, 'connector', E'dp2914-p10-2', E'DP29系列 航空插座 10芯方形法兰公插座 螺钉压接', E'DP2914/P10-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14690, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯方形法兰公插座 螺钉压接', E'["DP2914/P10-2","DP29",10,"male"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p10-2' and c.id = 'b4bfbb44-eb3c-55c2-8167-3e64f28bfe74'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2956b04c-4609-543c-b298-2089d8f60e9e'::uuid, 'connector', E'dp2914-p10b', E'DP29系列 航空插座 10B芯 方形法兰公插座 焊线式', E'DP2914/P10B', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14700, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯 方形法兰公插座 焊线式', E'["DP2914/P10B","DP29",10,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p10b' and c.id = '2956b04c-4609-543c-b298-2089d8f60e9e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eb271bd4-3e8b-5121-8538-836468510c12'::uuid, 'connector', E'dp2914-p12', E'DP29系列 航空插座 12芯 方形法兰公插座 焊线式', E'DP2914/P12', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14710, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯 方形法兰公插座 焊线式', E'["DP2914/P12","DP29",12,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p12' and c.id = 'eb271bd4-3e8b-5121-8538-836468510c12'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('432ca9e5-5e86-5079-96bf-5cc3305d8add'::uuid, 'connector', E'dp2914-p12-2', E'DP29系列 航空插座 12芯方形法兰公插座 螺钉压接', E'DP2914/P12-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14720, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯方形法兰公插座 螺钉压接', E'["DP2914/P12-2","DP29",12,"male"]', 0, '元/个', 15.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p12-2' and c.id = '432ca9e5-5e86-5079-96bf-5cc3305d8add'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('391fda43-a136-574f-a1b9-f4440ed078f9'::uuid, 'connector', E'dp2914-p16', E'DP29系列 航空插座 16芯 方形法兰公插座 焊线式', E'DP2914/P16', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14730, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯 方形法兰公插座 焊线式', E'["DP2914/P16","DP29",16,"male"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p16' and c.id = '391fda43-a136-574f-a1b9-f4440ed078f9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e9ee3582-d48e-5b6e-8f79-6c6e69c3e58d'::uuid, 'connector', E'dp2914-p17', E'DP29系列 航空插座 17芯 方形法兰公插座 焊线式', E'DP2914/P17', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14740, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯 方形法兰公插座 焊线式', E'["DP2914/P17","DP29",17,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p17' and c.id = 'e9ee3582-d48e-5b6e-8f79-6c6e69c3e58d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('502f34d9-f16b-5106-ab11-ee626b7cd1be'::uuid, 'connector', E'dp2914-p2', E'DP29系列 航空插座 2芯 方形法兰公插座 焊线式', E'DP2914/P2', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14750, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯 方形法兰公插座 焊线式', E'["DP2914/P2","DP29",2,"male"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p2' and c.id = '502f34d9-f16b-5106-ab11-ee626b7cd1be'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('77746f7b-22e4-56bc-9838-c47c974fdd70'::uuid, 'connector', E'dp2914-p2-2', E'DP29系列 航空插座 2芯方形法兰公插座 螺钉压接', E'DP2914/P2-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14760, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯方形法兰公插座 螺钉压接', E'["DP2914/P2-2","DP29",2,"male"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p2-2' and c.id = '77746f7b-22e4-56bc-9838-c47c974fdd70'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1433a94c-f1c0-55dc-b697-809450287558'::uuid, 'connector', E'dp2914-p20', E'DP29系列 航空插座 20芯 方形法兰公插座 焊线式', E'DP2914/P20', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14770, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯 方形法兰公插座 焊线式', E'["DP2914/P20","DP29",20,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p20' and c.id = '1433a94c-f1c0-55dc-b697-809450287558'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6750799c-d999-5d57-be72-5dbce8a83415'::uuid, 'connector', E'dp2914-p24', E'DP29系列 航空插座 24芯 方形法兰公插座 焊线式', E'DP2914/P24', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14780, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯 方形法兰公插座 焊线式', E'["DP2914/P24","DP29",24,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p24' and c.id = '6750799c-d999-5d57-be72-5dbce8a83415'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('53fdfcb0-c968-5aea-bd38-ae01bcf9a528'::uuid, 'connector', E'dp2914-p26', E'DP29系列 航空插座 26芯 方形法兰公插座 焊线式', E'DP2914/P26', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14790, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯 方形法兰公插座 焊线式', E'["DP2914/P26","DP29",26,"male"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p26' and c.id = '53fdfcb0-c968-5aea-bd38-ae01bcf9a528'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('75a3678b-52c0-54b1-8533-e24e3b3fd2b9'::uuid, 'connector', E'dp2914-p3', E'DP29系列 航空插座 3芯 方形法兰公插座 焊线式', E'DP2914/P3', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14800, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯 方形法兰公插座 焊线式', E'["DP2914/P3","DP29",3,"male"]', 0, '元/个', 8.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p3' and c.id = '75a3678b-52c0-54b1-8533-e24e3b3fd2b9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8d41b272-30a5-5d53-be06-bd6442a33671'::uuid, 'connector', E'dp2914-p3-2', E'DP29系列 航空插座 3芯方形法兰公插座 螺钉压接', E'DP2914/P3-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14810, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯方形法兰公插座 螺钉压接', E'["DP2914/P3-2","DP29",3,"male"]', 0, '元/个', 9.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p3-2' and c.id = '8d41b272-30a5-5d53-be06-bd6442a33671'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('582b1edb-7280-5d6e-9d09-c4330c7b41e7'::uuid, 'connector', E'dp2914-p35', E'DP29系列 航空插座 35芯方形法兰公插座 焊线式', E'DP2914/P35', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14820, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯方形法兰公插座 焊线式', E'["DP2914/P35","DP29",35,"male"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p35' and c.id = '582b1edb-7280-5d6e-9d09-c4330c7b41e7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('34a640ac-84e5-508e-916e-fcc7d6685510'::uuid, 'connector', E'dp2914-p4', E'DP29系列 航空插座 4芯 方形法兰公插座 焊线式', E'DP2914/P4', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14830, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯 方形法兰公插座 焊线式', E'["DP2914/P4","DP29",4,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p4' and c.id = '34a640ac-84e5-508e-916e-fcc7d6685510'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a6dfa790-1551-5ec3-98f3-5a092d6da262'::uuid, 'connector', E'dp2914-p4-2', E'DP29系列 航空插座 4芯方形法兰公插座 螺钉压接', E'DP2914/P4-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14840, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯方形法兰公插座 螺钉压接', E'["DP2914/P4-2","DP29",4,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p4-2' and c.id = 'a6dfa790-1551-5ec3-98f3-5a092d6da262'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9e763c28-a1da-5d0a-927e-0aac9fbf56a7'::uuid, 'connector', E'dp2914-p5-2', E'DP29系列 航空插座 5芯方形法兰公插座 螺钉压接', E'DP2914/P5-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14850, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯方形法兰公插座 螺钉压接', E'["DP2914/P5-2","DP29",5,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p5-2' and c.id = '9e763c28-a1da-5d0a-927e-0aac9fbf56a7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2c8f5124-35ee-5afa-9d1c-e1cc82eea8ff'::uuid, 'connector', E'dp2914-p6-2', E'DP29系列 航空插座 6芯方形法兰公插座 螺钉压接', E'DP2914/P6-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14860, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯方形法兰公插座 螺钉压接', E'["DP2914/P6-2","DP29",6,"male"]', 0, '元/个', 11.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p6-2' and c.id = '2c8f5124-35ee-5afa-9d1c-e1cc82eea8ff'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b785c478-40ce-5755-998d-07c2f15d5f00'::uuid, 'connector', E'dp2914-p7', E'DP29系列 航空插座 7芯 方形法兰公插座 焊线式', E'DP2914/P7', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14870, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯 方形法兰公插座 焊线式', E'["DP2914/P7","DP29",7,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p7' and c.id = 'b785c478-40ce-5755-998d-07c2f15d5f00'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c492380b-4403-53b4-a3a3-236b16dc4e5c'::uuid, 'connector', E'dp2914-p7-2', E'DP29系列 航空插座 7芯方形法兰公插座 螺钉压接', E'DP2914/P7-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14880, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯方形法兰公插座 螺钉压接', E'["DP2914/P7-2","DP29",7,"male"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p7-2' and c.id = 'c492380b-4403-53b4-a3a3-236b16dc4e5c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('676cae6d-3e56-5c42-8fe5-94f358a47102'::uuid, 'connector', E'dp2914-p8', E'DP29系列 航空插座 8芯 方形法兰公插座 焊线式', E'DP2914/P8', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14890, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯 方形法兰公插座 焊线式', E'["DP2914/P8","DP29",8,"male"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p8' and c.id = '676cae6d-3e56-5c42-8fe5-94f358a47102'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('87d4a1e9-49f1-5bf8-881d-66907b281e9a'::uuid, 'connector', E'dp2914-p8-2', E'DP29系列 航空插座 8芯方形法兰公插座 螺钉压接', E'DP2914/P8-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14900, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯方形法兰公插座 螺钉压接', E'["DP2914/P8-2","DP29",8,"male"]', 0, '元/个', 12.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p8-2' and c.id = '87d4a1e9-49f1-5bf8-881d-66907b281e9a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3f8de85c-4846-578b-a05f-6dd7096ef95e'::uuid, 'connector', E'dp2914-p9', E'DP29系列 航空插座 9芯(4大+5小针)方形法兰公插座 焊线式', E'DP2914/P9', '圆形连接器', E'DP2914/PX', null, '{}'::jsonb, 14910, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针)方形法兰公插座 焊线式', E'["DP2914/P9","DP29",9,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p9' and c.id = '3f8de85c-4846-578b-a05f-6dd7096ef95e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fd7d1ea5-1627-5008-bf8f-f13b408df5b1'::uuid, 'connector', E'dp2914-p9-2', E'DP29系列 航空插座 9芯方形法兰公插座 螺钉压接', E'DP2914/P9-2', '圆形连接器', E'DP2914/PX-2', null, '{}'::jsonb, 14920, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯方形法兰公插座 螺钉压接', E'["DP2914/P9-2","DP29",9,"male"]', 0, '元/个', 12.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-p9-2' and c.id = 'fd7d1ea5-1627-5008-bf8f-f13b408df5b1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('59e2dffe-3020-52c1-a8c6-28795bde5910'::uuid, 'connector', E'dp2914-s10', E'DP29系列 航空插座 10芯 方形法兰母插座 焊线式', E'DP2914/S10', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 14930, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯 方形法兰母插座 焊线式', E'["DP2914/S10","DP29",10,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s10' and c.id = '59e2dffe-3020-52c1-a8c6-28795bde5910'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7019a5c6-8a15-5a72-a05f-6d12c6b79f45'::uuid, 'connector', E'dp2914-s10-2', E'DP29系列 航空插座 10芯方形法兰母插座 螺钉压接', E'DP2914/S10-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 14940, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯方形法兰母插座 螺钉压接', E'["DP2914/S10-2","DP29",10,"female"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s10-2' and c.id = '7019a5c6-8a15-5a72-a05f-6d12c6b79f45'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('12f159cb-f28b-5eb2-9af0-e99df44b24a0'::uuid, 'connector', E'dp2914-s10b', E'DP29系列 航空插座 10B芯 方形法兰母插座 焊线式', E'DP2914/S10B', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 14950, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯 方形法兰母插座 焊线式', E'["DP2914/S10B","DP29",10,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s10b' and c.id = '12f159cb-f28b-5eb2-9af0-e99df44b24a0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eff52e65-f568-5698-8ee7-d2d2a0fcc8b2'::uuid, 'connector', E'dp2914-s12', E'DP29系列 航空插座 12芯 方形法兰母插座 焊线式', E'DP2914/S12', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 14960, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯 方形法兰母插座 焊线式', E'["DP2914/S12","DP29",12,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s12' and c.id = 'eff52e65-f568-5698-8ee7-d2d2a0fcc8b2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6275b06d-fa66-5c56-a9fd-342b64775c92'::uuid, 'connector', E'dp2914-s12-2', E'DP29系列 航空插座 12芯方形法兰母插座 螺钉压接', E'DP2914/S12-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 14970, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯方形法兰母插座 螺钉压接', E'["DP2914/S12-2","DP29",12,"female"]', 0, '元/个', 15.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s12-2' and c.id = '6275b06d-fa66-5c56-a9fd-342b64775c92'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1bb9e523-9621-56b4-bfa7-7c77fabb4571'::uuid, 'connector', E'dp2914-s16', E'DP29系列 航空插座 16芯 方形法兰母插座 焊线式', E'DP2914/S16', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 14980, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯 方形法兰母插座 焊线式', E'["DP2914/S16","DP29",16,"female"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s16' and c.id = '1bb9e523-9621-56b4-bfa7-7c77fabb4571'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4d37b5d9-8dfa-5c95-8969-02645bf1ec7c'::uuid, 'connector', E'dp2914-s17', E'DP29系列 航空插座 17芯 方形法兰母插座 焊线式', E'DP2914/S17', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 14990, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯 方形法兰母插座 焊线式', E'["DP2914/S17","DP29",17,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s17' and c.id = '4d37b5d9-8dfa-5c95-8969-02645bf1ec7c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6d71b0e9-c6ec-51ce-8206-b9ea292043f2'::uuid, 'connector', E'dp2914-s2', E'DP29系列 航空插座 2芯 方形法兰母插座 焊线式', E'DP2914/S2', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯 方形法兰母插座 焊线式', E'["DP2914/S2","DP29",2,"female"]', 0, '元/个', 8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s2' and c.id = '6d71b0e9-c6ec-51ce-8206-b9ea292043f2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e4100c69-81ea-53a2-b380-7efd8f30a529'::uuid, 'connector', E'dp2914-s2-2', E'DP29系列 航空插座 2芯方形法兰母插座 螺钉压接', E'DP2914/S2-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯方形法兰母插座 螺钉压接', E'["DP2914/S2-2","DP29",2,"female"]', 0, '元/个', 8.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s2-2' and c.id = 'e4100c69-81ea-53a2-b380-7efd8f30a529'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c1a703e6-8431-564a-81c6-0fc7bed74a81'::uuid, 'connector', E'dp2914-s20', E'DP29系列 航空插座 20芯 方形法兰母插座 焊线式', E'DP2914/S20', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯 方形法兰母插座 焊线式', E'["DP2914/S20","DP29",20,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s20' and c.id = 'c1a703e6-8431-564a-81c6-0fc7bed74a81'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6b787ed7-5065-5398-885d-aec41dadb7f8'::uuid, 'connector', E'dp2914-s24', E'DP29系列 航空插座 24芯 方形法兰母插座 焊线式', E'DP2914/S24', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯 方形法兰母插座 焊线式', E'["DP2914/S24","DP29",24,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s24' and c.id = '6b787ed7-5065-5398-885d-aec41dadb7f8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b5b85e07-ec53-5bec-a30a-cb5e56a25e8e'::uuid, 'connector', E'dp2914-s26', E'DP29系列 航空插座 26芯 方形法兰母插座 焊线式', E'DP2914/S26', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯 方形法兰母插座 焊线式', E'["DP2914/S26","DP29",26,"female"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s26' and c.id = 'b5b85e07-ec53-5bec-a30a-cb5e56a25e8e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dfca1311-5fae-5b6d-bb67-8e2d6b2c59bd'::uuid, 'connector', E'dp2914-s3', E'DP29系列 航空插座 3芯 方形法兰母插座 焊线式', E'DP2914/S3', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯 方形法兰母插座 焊线式', E'["DP2914/S3","DP29",3,"female"]', 0, '元/个', 8.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s3' and c.id = 'dfca1311-5fae-5b6d-bb67-8e2d6b2c59bd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('02ee3574-e24a-5b40-8fc7-5b3ae43df140'::uuid, 'connector', E'dp2914-s3-2', E'DP29系列 航空插座 3芯方形法兰母插座 螺钉压接', E'DP2914/S3-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯方形法兰母插座 螺钉压接', E'["DP2914/S3-2","DP29",3,"female"]', 0, '元/个', 9.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s3-2' and c.id = '02ee3574-e24a-5b40-8fc7-5b3ae43df140'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7537ada0-8034-59c1-bfc1-878a8ac9af66'::uuid, 'connector', E'dp2914-s35', E'DP29系列 航空插座 35芯方形法兰母插座 焊线式', E'DP2914/S35', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯方形法兰母插座 焊线式', E'["DP2914/S35","DP29",35,"female"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s35' and c.id = '7537ada0-8034-59c1-bfc1-878a8ac9af66'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('28bd8eaa-826b-57fd-844a-da31d52cde80'::uuid, 'connector', E'dp2914-s4', E'DP29系列 航空插座 4芯 方形法兰母插座 焊线式', E'DP2914/S4', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯 方形法兰母插座 焊线式', E'["DP2914/S4","DP29",4,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s4' and c.id = '28bd8eaa-826b-57fd-844a-da31d52cde80'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d4ca6e30-8d2f-526d-b5c5-3e29c03e1678'::uuid, 'connector', E'dp2914-s4-2', E'DP29系列 航空插座 4芯方形法兰母插座 螺钉压接', E'DP2914/S4-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯方形法兰母插座 螺钉压接', E'["DP2914/S4-2","DP29",4,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s4-2' and c.id = 'd4ca6e30-8d2f-526d-b5c5-3e29c03e1678'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('420ffae6-7afa-5ec2-9e7a-f4cd9e61b6ac'::uuid, 'connector', E'dp2914-s4-bk', E'DP29系列 航空插座 4芯 方形法兰母插座 黑色 焊线式', E'DP2914/S4-BK', '圆形连接器', E'DP2914/SX-BK', null, '{}'::jsonb, 15100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯 方形法兰母插座 黑色 焊线式', E'["DP2914/S4-BK","DP29",4,"female"]', 0, '元/个', 8.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s4-bk' and c.id = '420ffae6-7afa-5ec2-9e7a-f4cd9e61b6ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9c3f0db9-62a6-55a6-b4db-099740461975'::uuid, 'connector', E'dp2914-s5-2', E'DP29系列 航空插座 5芯方形法兰母插座 螺钉压接', E'DP2914/S5-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯方形法兰母插座 螺钉压接', E'["DP2914/S5-2","DP29",5,"female"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s5-2' and c.id = '9c3f0db9-62a6-55a6-b4db-099740461975'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('427cec06-2eca-52f0-8b88-d12554c71520'::uuid, 'connector', E'dp2914-s6-2', E'DP29系列 航空插座 6芯方形法兰母插座 螺钉压接', E'DP2914/S6-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 6芯方形法兰母插座 螺钉压接', E'["DP2914/S6-2","DP29",6,"female"]', 0, '元/个', 11.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s6-2' and c.id = '427cec06-2eca-52f0-8b88-d12554c71520'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8f2fa7b4-bc03-506a-bac1-c9623f05d5c4'::uuid, 'connector', E'dp2914-s7', E'DP29系列 航空插座 7芯 方形法兰母插座 焊线式', E'DP2914/S7', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯 方形法兰母插座 焊线式', E'["DP2914/S7","DP29",7,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s7' and c.id = '8f2fa7b4-bc03-506a-bac1-c9623f05d5c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('287fe42c-be50-5cc9-a2cf-a2ce45075075'::uuid, 'connector', E'dp2914-s7-2', E'DP29系列 航空插座 7芯方形法兰母插座 螺钉压接', E'DP2914/S7-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯方形法兰母插座 螺钉压接', E'["DP2914/S7-2","DP29",7,"female"]', 0, '元/个', 11.296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s7-2' and c.id = '287fe42c-be50-5cc9-a2cf-a2ce45075075'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4139b85a-d214-5119-9781-e18ef8de65fa'::uuid, 'connector', E'dp2914-s8', E'DP29系列 航空插座 8芯 方形法兰母插座 焊线式', E'DP2914/S8', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯 方形法兰母插座 焊线式', E'["DP2914/S8","DP29",8,"female"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s8' and c.id = '4139b85a-d214-5119-9781-e18ef8de65fa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('116ce869-0999-5889-81b8-c13441c0675f'::uuid, 'connector', E'dp2914-s8-2', E'DP29系列 航空插座 8芯方形法兰母插座 螺钉压接', E'DP2914/S8-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯方形法兰母插座 螺钉压接', E'["DP2914/S8-2","DP29",8,"female"]', 0, '元/个', 12.4, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s8-2' and c.id = '116ce869-0999-5889-81b8-c13441c0675f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('936d1e13-a008-5688-85b0-7e5e02bdbc57'::uuid, 'connector', E'dp2914-s8b', E'DP29系列 航空插座 8B芯 (2大6小针)方形法兰母插座 焊线式', E'DP2914/S8B', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8B芯 (2大6小针)方形法兰母插座 焊线式', E'["DP2914/S8B","DP29",8,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s8b' and c.id = '936d1e13-a008-5688-85b0-7e5e02bdbc57'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3b3abfeb-3b92-5f94-be12-52b2fe7cd49b'::uuid, 'connector', E'dp2914-s9', E'DP29系列 航空插座 9芯(4大+5小针)方形法兰母插座 焊线式', E'DP2914/S9', '圆形连接器', E'DP2914/SX', null, '{}'::jsonb, 15180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针)方形法兰母插座 焊线式', E'["DP2914/S9","DP29",9,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s9' and c.id = '3b3abfeb-3b92-5f94-be12-52b2fe7cd49b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2d94c287-88ce-537d-9207-159dcdeb1655'::uuid, 'connector', E'dp2914-s9-2', E'DP29系列 航空插座 9芯方形法兰母插座 螺钉压接', E'DP2914/S9-2', '圆形连接器', E'DP2914/SX-2', null, '{}'::jsonb, 15190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯方形法兰母插座 螺钉压接', E'["DP2914/S9-2","DP29",9,"female"]', 0, '元/个', 12.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2914-s9-2' and c.id = '2d94c287-88ce-537d-9207-159dcdeb1655'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c9f303cc-d8ed-53cc-a8a7-5b7b4ec29929'::uuid, 'connector', E'dp2916-p10-2', E'DP29系列 航空插头 10芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P10-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P10-2","DP29",10,"male"]', 0, '元/个', 16.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p10-2' and c.id = 'c9f303cc-d8ed-53cc-a8a7-5b7b4ec29929'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f802e4df-9580-561f-bab0-6e159340177a'::uuid, 'connector', E'dp2916-p12-2', E'DP29系列 航空插头 12芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P12-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 12芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P12-2","DP29",12,"male"]', 0, '元/个', 18.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p12-2' and c.id = 'f802e4df-9580-561f-bab0-6e159340177a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6a61e9cf-f795-5ac9-9f55-56d2ef524ffe'::uuid, 'connector', E'dp2916-p2-2', E'DP29系列 航空插头 2芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P2-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 2芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P2-2","DP29",2,"male"]', 0, '元/个', 11.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p2-2' and c.id = '6a61e9cf-f795-5ac9-9f55-56d2ef524ffe'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0c75910d-439c-5870-877b-9173f65c1a61'::uuid, 'connector', E'dp2916-p3-2', E'DP29系列 航空插头 3芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P3-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 3芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P3-2","DP29",3,"male"]', 0, '元/个', 12.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p3-2' and c.id = '0c75910d-439c-5870-877b-9173f65c1a61'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('becde21e-3473-5fc8-91c7-33ee7d2e6b75'::uuid, 'connector', E'dp2916-p4-2', E'DP29系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P4-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P4-2","DP29",4,"male"]', 0, '元/个', 13.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p4-2' and c.id = 'becde21e-3473-5fc8-91c7-33ee7d2e6b75'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bc2a7007-e92a-50d5-a04f-8a3c267b1a8c'::uuid, 'connector', E'dp2916-p4-2-1', E'DP29系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径13-16mm 带丝印款', E'DP2916/P4-2-1', '圆形连接器', E'DP2916/P4-2-1', null, '{}'::jsonb, 15250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯弯式电缆公插头 螺钉压接 电缆直径13-16mm 带丝印款', E'["DP2916/P4-2-1","DP29",4,"male"]', 0, '元/个', 13.12, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p4-2-1' and c.id = 'bc2a7007-e92a-50d5-a04f-8a3c267b1a8c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2ffd9571-bf1a-5e17-a5c4-7aca43cf3a6f'::uuid, 'connector', E'dp2916-p5-2', E'DP29系列 航空插头 5芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P5-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 5芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P5-2","DP29",5,"male"]', 0, '元/个', 13.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p5-2' and c.id = '2ffd9571-bf1a-5e17-a5c4-7aca43cf3a6f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6bd25004-cad1-572a-9bcc-b2b5c59b6a2b'::uuid, 'connector', E'dp2916-p6-2', E'DP29系列 航空插头 6芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P6-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 6芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P6-2","DP29",6,"male"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p6-2' and c.id = '6bd25004-cad1-572a-9bcc-b2b5c59b6a2b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('09218829-e6ff-5a51-a6db-6056858c93c5'::uuid, 'connector', E'dp2916-p7-2', E'DP29系列 航空插头 7芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P7-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 7芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P7-2","DP29",7,"male"]', 0, '元/个', 13.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p7-2' and c.id = '09218829-e6ff-5a51-a6db-6056858c93c5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1a7d0aaa-6b85-5141-982b-c90b7e2fa8fa'::uuid, 'connector', E'dp2916-p8-2', E'DP29系列 航空插头 8芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P8-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 8芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P8-2","DP29",8,"male"]', 0, '元/个', 15, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p8-2' and c.id = '1a7d0aaa-6b85-5141-982b-c90b7e2fa8fa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e5b19806-2b87-5089-92b7-e99bf0978e35'::uuid, 'connector', E'dp2916-p9-2', E'DP29系列 航空插头 9芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'DP2916/P9-2', '圆形连接器', E'DP2916/PX-2', null, '{}'::jsonb, 15300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 9芯弯式电缆公插头 螺钉压接 电缆直径13-16mm', E'["DP2916/P9-2","DP29",9,"male"]', 0, '元/个', 15.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p9-2' and c.id = 'e5b19806-2b87-5089-92b7-e99bf0978e35'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4bb6c504-09ab-55c4-abd6-2021ed8b587a'::uuid, 'connector', E'dp2916-s10-2', E'DP29系列 航空插头 10芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S10-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S10-2","DP29",10,"female"]', 0, '元/个', 16.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s10-2' and c.id = '4bb6c504-09ab-55c4-abd6-2021ed8b587a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ae32a554-3d49-554b-9b03-d90ced6bebc4'::uuid, 'connector', E'dp2916-s12-2', E'DP29系列 航空插头 12芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S12-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 12芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S12-2","DP29",12,"female"]', 0, '元/个', 18.496, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s12-2' and c.id = 'ae32a554-3d49-554b-9b03-d90ced6bebc4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8b377ea3-46cb-5134-8b68-866cbf362a9a'::uuid, 'connector', E'dp2916-s2-2', E'DP29系列 航空插头 2芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S2-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 2芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S2-2","DP29",2,"female"]', 0, '元/个', 11.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s2-2' and c.id = '8b377ea3-46cb-5134-8b68-866cbf362a9a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('49cc42f9-12c3-57d7-955d-e68f49568b62'::uuid, 'connector', E'dp2916-s3-2', E'DP29系列 航空插头 3芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S3-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 3芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S3-2","DP29",3,"female"]', 0, '元/个', 12.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s3-2' and c.id = '49cc42f9-12c3-57d7-955d-e68f49568b62'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7daeacc6-2a1b-5ad5-be08-3f9806b23128'::uuid, 'connector', E'dp2916-s4-2', E'DP29系列 航空插头 4芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S4-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S4-2","DP29",4,"female"]', 0, '元/个', 13.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s4-2' and c.id = '7daeacc6-2a1b-5ad5-be08-3f9806b23128'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('74aab53c-5fe1-5483-bd18-cf2ada84d77e'::uuid, 'connector', E'dp2916-s5-2', E'DP29系列 航空插头 5芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S5-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 5芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S5-2","DP29",5,"female"]', 0, '元/个', 13.104, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s5-2' and c.id = '74aab53c-5fe1-5483-bd18-cf2ada84d77e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e612b558-90eb-5fcf-863e-2f8791ca8044'::uuid, 'connector', E'dp2916-s6-2', E'DP29系列 航空插头 6芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S6-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 6芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S6-2","DP29",6,"female"]', 0, '元/个', 13.504, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s6-2' and c.id = 'e612b558-90eb-5fcf-863e-2f8791ca8044'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4c77f74f-b17b-544c-9eee-ec0514ca7b99'::uuid, 'connector', E'dp2916-s7-2', E'DP29系列 航空插头 7芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S7-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 7芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S7-2","DP29",7,"female"]', 0, '元/个', 13.696, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s7-2' and c.id = '4c77f74f-b17b-544c-9eee-ec0514ca7b99'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8eef6520-e003-50c6-b0d6-8e33879b39aa'::uuid, 'connector', E'dp2916-s8-2', E'DP29系列 航空插头 8芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S8-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 8芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S8-2","DP29",8,"female"]', 0, '元/个', 15, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s8-2' and c.id = '8eef6520-e003-50c6-b0d6-8e33879b39aa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c624580d-5536-5735-bbc2-224408d1342c'::uuid, 'connector', E'dp2916-s9-2', E'DP29系列 航空插头 9芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'DP2916/S9-2', '圆形连接器', E'DP2916/SX-2', null, '{}'::jsonb, 15400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 9芯弯式电缆母插头 螺钉压接 电缆直径13-16mm', E'["DP2916/S9-2","DP29",9,"female"]', 0, '元/个', 15.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s9-2' and c.id = 'c624580d-5536-5735-bbc2-224408d1342c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('955a6e61-0728-59eb-ac17-18518b63e157'::uuid, 'connector', E'ds16j10z', E'DS16系列 航空插座 10芯公头 方形法兰插座 面板安装 焊线式', E'DS16J10Z', '圆形连接器', E'DS16JXZ', null, '{}'::jsonb, 15410, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":10,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 10芯公头 方形法兰插座 面板安装 焊线式', E'["DS16J10Z","DS16",10,"male"]', 0, '元/个', 5.8968, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j10z' and c.id = '955a6e61-0728-59eb-ac17-18518b63e157'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cde7ddba-e1e7-54e2-85b0-8365030ad7f7'::uuid, 'connector', E'ds16j2z', E'DS16系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'DS16J2Z', '圆形连接器', E'DS16JXZ', null, '{}'::jsonb, 15420, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'["DS16J2Z","DS16",2,"male"]', 0, '元/个', 4.004, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j2z' and c.id = 'cde7ddba-e1e7-54e2-85b0-8365030ad7f7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c37db77e-bc87-5c31-b71a-de415fc2488e'::uuid, 'connector', E'ds16j2z-1', E'DS16系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'DS16J2Z-1', '圆形连接器', E'DS16JXZ-1', null, '{}'::jsonb, 15430, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":2,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP55"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'["DS16J2Z-1","DS16",2,"male"]', 0, '元/个', 3.842, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j2z-1' and c.id = 'c37db77e-bc87-5c31-b71a-de415fc2488e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('231c121c-c03e-5d5d-8f0f-fe9f30eda807'::uuid, 'connector', E'ds16j3z', E'DS16系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'DS16J3Z', '圆形连接器', E'DS16JXZ', null, '{}'::jsonb, 15440, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'["DS16J3Z","DS16",3,"male"]', 0, '元/个', 4.2328, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j3z' and c.id = '231c121c-c03e-5d5d-8f0f-fe9f30eda807'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('639e7c34-832e-530d-81f6-d95c505243c1'::uuid, 'connector', E'ds16j4z', E'DS16系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'DS16J4Z', '圆形连接器', E'DS16JXZ', null, '{}'::jsonb, 15450, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'["DS16J4Z","DS16",4,"male"]', 0, '元/个', 4.472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j4z' and c.id = '639e7c34-832e-530d-81f6-d95c505243c1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('921f37d0-e5cd-516b-a1d3-a9d8456e7b9d'::uuid, 'connector', E'ds16j4z-1', E'DS16系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'DS16J4Z-1', '圆形连接器', E'DS16JXZ-1', null, '{}'::jsonb, 15460, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":4,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP55"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'["DS16J4Z-1","DS16",4,"male"]', 0, '元/个', 4.294, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j4z-1' and c.id = '921f37d0-e5cd-516b-a1d3-a9d8456e7b9d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('98b8f1eb-33e1-50ef-9a68-4179f2a05a18'::uuid, 'connector', E'ds16j5z', E'DS16系列 航空插座 5芯公头 方形法兰插座 面板安装 焊线式', E'DS16J5Z', '圆形连接器', E'DS16JXZ', null, '{}'::jsonb, 15470, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 5芯公头 方形法兰插座 面板安装 焊线式', E'["DS16J5Z","DS16",5,"male"]', 0, '元/个', 4.7112, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j5z' and c.id = '98b8f1eb-33e1-50ef-9a68-4179f2a05a18'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bc2a921e-a44e-5ed6-ad7c-0dcc8ecf7a65'::uuid, 'connector', E'ds16j5z-1', E'DS16系列 航空插座 5芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'DS16J5Z-1', '圆形连接器', E'DS16JXZ-1', null, '{}'::jsonb, 15480, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":5,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP55"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 5芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'["DS16J5Z-1","DS16",5,"male"]', 0, '元/个', 4.52, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j5z-1' and c.id = 'bc2a921e-a44e-5ed6-ad7c-0dcc8ecf7a65'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('df5e9235-3324-598e-bbfb-d75965d13125'::uuid, 'connector', E'ds16j7z', E'DS16系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式', E'DS16J7Z', '圆形连接器', E'DS16JXZ', null, '{}'::jsonb, 15490, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式', E'["DS16J7Z","DS16",7,"male"]', 0, '元/个', 5.1792, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j7z' and c.id = 'df5e9235-3324-598e-bbfb-d75965d13125'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ad636cef-4d91-54d0-ba45-f50be21278a8'::uuid, 'connector', E'ds16j7z-1', E'DS16系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'DS16J7Z-1', '圆形连接器', E'DS16JXZ-1', null, '{}'::jsonb, 15500, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":7,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP55"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'["DS16J7Z-1","DS16",7,"male"]', 0, '元/个', 4.972, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j7z-1' and c.id = 'ad636cef-4d91-54d0-ba45-f50be21278a8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4c60b1e4-76f9-5816-977c-716006a157e8'::uuid, 'connector', E'ds16j9z', E'DS16系列 航空插座 9芯公头 方形法兰插座 面板安装 焊线式', E'DS16J9Z', '圆形连接器', E'DS16JXZ', null, '{}'::jsonb, 15510, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 9芯公头 方形法兰插座 面板安装 焊线式', E'["DS16J9Z","DS16",9,"male"]', 0, '元/个', 5.6472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j9z' and c.id = '4c60b1e4-76f9-5816-977c-716006a157e8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('532ef710-f51b-51be-b55f-0ba4670f1d73'::uuid, 'connector', E'ds16j9z-1', E'DS16系列 航空插座 9芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'DS16J9Z-1', '圆形连接器', E'DS16JXZ-1', null, '{}'::jsonb, 15520, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":9,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP55"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 9芯公头 方形法兰插座 面板安装 焊线式 带黑色软连体盖', E'["DS16J9Z-1","DS16",9,"male"]', 0, '元/个', 5.424, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j9z-1' and c.id = '532ef710-f51b-51be-b55f-0ba4670f1d73'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ffb42665-b897-593c-8f5b-89b16a336b5c'::uuid, 'connector', E'ds16k10z', E'DS16系列 航空插座 10芯母头 方形法兰插座 面板安装 焊线式', E'DS16K10Z', '圆形连接器', E'DS16KXZ', null, '{}'::jsonb, 15530, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":10,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 10芯母头 方形法兰插座 面板安装 焊线式', E'["DS16K10Z","DS16",10,"female"]', 0, '元/个', 5.8968, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k10z' and c.id = 'ffb42665-b897-593c-8f5b-89b16a336b5c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('81f7d2a8-59a8-56f2-8c84-c6f115c0d347'::uuid, 'connector', E'ds16k2z', E'DS16系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'DS16K2Z', '圆形连接器', E'DS16KXZ', null, '{}'::jsonb, 15540, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'["DS16K2Z","DS16",2,"female"]', 0, '元/个', 4.004, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k2z' and c.id = '81f7d2a8-59a8-56f2-8c84-c6f115c0d347'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e975a43e-eba4-59f4-bd86-502170371805'::uuid, 'connector', E'ds16k3z', E'DS16系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'DS16K3Z', '圆形连接器', E'DS16KXZ', null, '{}'::jsonb, 15550, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'["DS16K3Z","DS16",3,"female"]', 0, '元/个', 4.2328, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k3z' and c.id = 'e975a43e-eba4-59f4-bd86-502170371805'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('44de4c07-e648-5593-ba62-96264fb1f44b'::uuid, 'connector', E'ds16k4z', E'DS16系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'DS16K4Z', '圆形连接器', E'DS16KXZ', null, '{}'::jsonb, 15560, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'["DS16K4Z","DS16",4,"female"]', 0, '元/个', 4.472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k4z' and c.id = '44de4c07-e648-5593-ba62-96264fb1f44b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ef844ae0-f8bf-53ff-96fe-80ca94ec97a5'::uuid, 'connector', E'ds16k4zm', E'DS16系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'DS16K4ZM', '圆形连接器', E'DS16KXZM', null, '{}'::jsonb, 15570, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'["DS16K4ZM","DS16",4,"female"]', 0, '元/个', 4.472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k4zm' and c.id = 'ef844ae0-f8bf-53ff-96fe-80ca94ec97a5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a5757832-86d6-563c-81d5-283832e974f9'::uuid, 'connector', E'ds16k5z', E'DS16系列 航空插座 5芯母头 方形法兰插座 面板安装 焊线式', E'DS16K5Z', '圆形连接器', E'DS16KXZ', null, '{}'::jsonb, 15580, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 5芯母头 方形法兰插座 面板安装 焊线式', E'["DS16K5Z","DS16",5,"female"]', 0, '元/个', 4.7112, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k5z' and c.id = 'a5757832-86d6-563c-81d5-283832e974f9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a03e47c5-a423-54f2-82a8-07515ee8d1e5'::uuid, 'connector', E'ds16k7z', E'DS16系列 航空插座 7芯母头 方形法兰插座 面板安装 焊线式', E'DS16K7Z', '圆形连接器', E'DS16KXZ', null, '{}'::jsonb, 15590, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 7芯母头 方形法兰插座 面板安装 焊线式', E'["DS16K7Z","DS16",7,"female"]', 0, '元/个', 5.1792, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k7z' and c.id = 'a03e47c5-a423-54f2-82a8-07515ee8d1e5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a193442e-9cc1-5f53-85f0-38684cbc6a3a'::uuid, 'connector', E'ds16k9z', E'DS16系列 航空插座 9芯母头 方形法兰插座 面板安装 焊线式', E'DS16K9Z', '圆形连接器', E'DS16KXZ', null, '{}'::jsonb, 15600, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 9芯母头 方形法兰插座 面板安装 焊线式', E'["DS16K9Z","DS16",9,"female"]', 0, '元/个', 5.6472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k9z' and c.id = 'a193442e-9cc1-5f53-85f0-38684cbc6a3a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d8db10dd-5a12-5459-afcb-f4a016922965'::uuid, 'connector', E'ds20j12z', E'DS20系列 航空插座 12芯公头 方形法兰插座 面板安装 焊线式', E'DS20J12Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15610, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 12芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J12Z","DS20",12,"male"]', 0, '元/个', 7.54, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j12z' and c.id = 'd8db10dd-5a12-5459-afcb-f4a016922965'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7779e789-c7b7-5a23-8fa8-a4f3b1136572'::uuid, 'connector', E'ds20j15z', E'DS20系列 航空插座 15芯公头 方形法兰插座 面板安装 焊线式', E'DS20J15Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15620, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":15,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 15芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J15Z","DS20",15,"male"]', 0, '元/个', 8.2472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j15z' and c.id = '7779e789-c7b7-5a23-8fa8-a4f3b1136572'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('36aeb473-7ac1-502a-9ed3-309bf48e9264'::uuid, 'connector', E'ds20j2z', E'DS20系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'DS20J2Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15630, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J2Z","DS20",2,"male"]', 0, '元/个', 4.94, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j2z' and c.id = '36aeb473-7ac1-502a-9ed3-309bf48e9264'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('59b94db1-167f-522c-9b82-28218bd7e63c'::uuid, 'connector', E'ds20j3z', E'DS20系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'DS20J3Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15640, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J3Z","DS20",3,"male"]', 0, '元/个', 5.2936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j3z' and c.id = '59b94db1-167f-522c-9b82-28218bd7e63c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('177e6195-f465-5402-be85-f66f281d7681'::uuid, 'connector', E'ds20j4z', E'DS20系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'DS20J4Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15650, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J4Z","DS20",4,"male"]', 0, '元/个', 5.6472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j4z' and c.id = '177e6195-f465-5402-be85-f66f281d7681'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('29879280-a8fd-55d9-9b7e-5e3bd1ca5fb0'::uuid, 'connector', E'ds20j5z', E'DS20系列 航空插座 5芯公头 方形法兰插座 面板安装 焊线式', E'DS20J5Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15660, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 5芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J5Z","DS20",5,"male"]', 0, '元/个', 5.8968, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j5z' and c.id = '29879280-a8fd-55d9-9b7e-5e3bd1ca5fb0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('59854aec-e96a-57aa-ab1a-84db62940978'::uuid, 'connector', E'ds20j6z', E'DS20系列 航空插座 6芯(4大+2小针)公头 方形法兰插座 面板安装 焊线式', E'DS20J6Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15670, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":6,"rowCount":1,"shielded":true,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 6芯(4大+2小针)公头 方形法兰插座 面板安装 焊线式', E'["DS20J6Z","DS20",6,"male"]', 0, '元/个', 6.1256, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j6z' and c.id = '59854aec-e96a-57aa-ab1a-84db62940978'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('76903a76-d672-545f-9135-2be739d66f03'::uuid, 'connector', E'ds20j7z', E'DS20系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式', E'DS20J7Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15680, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J7Z","DS20",7,"male"]', 0, '元/个', 6.3648, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j7z' and c.id = '76903a76-d672-545f-9135-2be739d66f03'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('45b9da56-7b5b-53d3-b84f-de5d4c255608'::uuid, 'connector', E'ds20j8z', E'DS20系列 航空插座 8芯公头 方形法兰插座 面板安装 焊线式', E'DS20J8Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15690, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":8,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 8芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J8Z","DS20",8,"male"]', 0, '元/个', 6.5936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j8z' and c.id = '45b9da56-7b5b-53d3-b84f-de5d4c255608'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3c4572f4-5792-59fe-97c7-081bf1c7e1db'::uuid, 'connector', E'ds20j9z', E'DS20系列 航空插座 9芯公头 方形法兰插座 面板安装 焊线式', E'DS20J9Z', '圆形连接器', E'DS20JXZ', null, '{}'::jsonb, 15700, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 9芯公头 方形法兰插座 面板安装 焊线式', E'["DS20J9Z","DS20",9,"male"]', 0, '元/个', 6.8328, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j9z' and c.id = '3c4572f4-5792-59fe-97c7-081bf1c7e1db'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('05f635df-38c1-556e-a6a2-c085cbd9a87e'::uuid, 'connector', E'ds20k12z', E'DS20系列 航空插座 12芯母头 方形法兰插座 面板安装 焊线式', E'DS20K12Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15710, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 12芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K12Z","DS20",12,"female"]', 0, '元/个', 7.54, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k12z' and c.id = '05f635df-38c1-556e-a6a2-c085cbd9a87e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('36ebed40-b918-517b-a7fa-2eec9ab20f5c'::uuid, 'connector', E'ds20k15z', E'DS20系列 航空插座 15芯母头 方形法兰插座 面板安装 焊线式', E'DS20K15Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15720, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":15,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 15芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K15Z","DS20",15,"female"]', 0, '元/个', 8.2472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k15z' and c.id = '36ebed40-b918-517b-a7fa-2eec9ab20f5c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eeefce89-88a8-5b57-b4f8-793210dce6b6'::uuid, 'connector', E'ds20k15zm', E'DS20系列 航空插座 15芯母头 后螺母插座 焊线式', E'DS20K15ZM', '圆形连接器', E'DS20KXZM', null, '{}'::jsonb, 15730, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":15,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP55"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 15芯母头 后螺母插座 焊线式', E'["DS20K15ZM","DS20",15,"female"]', 0, '元/个', 8.2472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k15zm' and c.id = 'eeefce89-88a8-5b57-b4f8-793210dce6b6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('89535b20-0125-527f-a769-c1f18134770d'::uuid, 'connector', E'ds20k2z', E'DS20系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'DS20K2Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15740, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K2Z","DS20",2,"female"]', 0, '元/个', 4.94, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k2z' and c.id = '89535b20-0125-527f-a769-c1f18134770d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7743edea-330b-5069-ba8d-e3648b92945a'::uuid, 'connector', E'ds20k3z', E'DS20系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'DS20K3Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15750, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K3Z","DS20",3,"female"]', 0, '元/个', 5.2936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k3z' and c.id = '7743edea-330b-5069-ba8d-e3648b92945a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8d21198c-0b3d-5ad1-abf9-96c55f6081a9'::uuid, 'connector', E'ds20k4z', E'DS20系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'DS20K4Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15760, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K4Z","DS20",4,"female"]', 0, '元/个', 5.6472, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k4z' and c.id = '8d21198c-0b3d-5ad1-abf9-96c55f6081a9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f049ab0b-010d-5673-abf9-cca9e24dbbe6'::uuid, 'connector', E'ds20k5z', E'DS20系列 航空插座 5芯母头 方形法兰插座 面板安装 焊线式', E'DS20K5Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15770, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 5芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K5Z","DS20",5,"female"]', 0, '元/个', 5.8968, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k5z' and c.id = 'f049ab0b-010d-5673-abf9-cca9e24dbbe6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('658d74cc-1643-53f0-8a78-d938a79e8003'::uuid, 'connector', E'ds20k6z', E'DS20系列 航空插座 6芯(4大+2小针)母头 方形法兰插座 面板安装 焊线式', E'DS20K6Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15780, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":6,"rowCount":1,"shielded":true,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 6芯(4大+2小针)母头 方形法兰插座 面板安装 焊线式', E'["DS20K6Z","DS20",6,"female"]', 0, '元/个', 6.1256, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k6z' and c.id = '658d74cc-1643-53f0-8a78-d938a79e8003'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8a82e038-8d4e-5ab8-b284-5e10937909b8'::uuid, 'connector', E'ds20k7z', E'DS20系列 航空插座 7芯母头 方形法兰插座 面板安装 焊线式', E'DS20K7Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15790, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 7芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K7Z","DS20",7,"female"]', 0, '元/个', 6.3648, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k7z' and c.id = '8a82e038-8d4e-5ab8-b284-5e10937909b8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('164a2dd3-1703-51ae-870a-3bf82f4bf074'::uuid, 'connector', E'ds20k8z', E'DS20系列 航空插座 8芯母头 方形法兰插座 面板安装 焊线式', E'DS20K8Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15800, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":8,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 8芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K8Z","DS20",8,"female"]', 0, '元/个', 6.5936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k8z' and c.id = '164a2dd3-1703-51ae-870a-3bf82f4bf074'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('177ad3f6-a97a-593c-af61-d2d12599e29d'::uuid, 'connector', E'ds20k9z', E'DS20系列 航空插座 9芯母头 方形法兰插座 面板安装 焊线式', E'DS20K9Z', '圆形连接器', E'DS20KXZ', null, '{}'::jsonb, 15810, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 9芯母头 方形法兰插座 面板安装 焊线式', E'["DS20K9Z","DS20",9,"female"]', 0, '元/个', 6.8328, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k9z' and c.id = '177ad3f6-a97a-593c-af61-d2d12599e29d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('181474cb-dd26-5cc7-b8c9-8956f06bf20f'::uuid, 'connector', E'ds24j10z', E'DS24系列 航空插座 10芯公头 方形法兰插座 面板安装 焊线式', E'DS24J10Z', '圆形连接器', E'DS24JXZ', null, '{}'::jsonb, 15820, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":10,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 10芯公头 方形法兰插座 面板安装 焊线式', E'["DS24J10Z","DS24",10,"male"]', 0, '元/个', 7.8936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j10z' and c.id = '181474cb-dd26-5cc7-b8c9-8956f06bf20f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('158c3500-c320-588c-80c0-48de686ba20d'::uuid, 'connector', E'ds24j12z', E'DS24系列 航空插座 12芯公头 方形法兰插座 面板安装 焊线式', E'DS24J12Z', '圆形连接器', E'DS24JXZ', null, '{}'::jsonb, 15830, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 12芯公头 方形法兰插座 面板安装 焊线式', E'["DS24J12Z","DS24",12,"male"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j12z' and c.id = '158c3500-c320-588c-80c0-48de686ba20d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('52bce8ae-6f41-58a9-872d-ee3ef911df45'::uuid, 'connector', E'ds24j19z', E'DS24系列 航空插座 19芯公头 方形法兰插座 面板安装 焊线式', E'DS24J19Z', '圆形连接器', E'DS24JXZ', null, '{}'::jsonb, 15840, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":19,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 19芯公头 方形法兰插座 面板安装 焊线式', E'["DS24J19Z","DS24",19,"male"]', 0, '元/个', 9.6512, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j19z' and c.id = '52bce8ae-6f41-58a9-872d-ee3ef911df45'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1d78c9b8-bae1-50f7-8f6b-a38fd39017c7'::uuid, 'connector', E'ds24j2z', E'DS24系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'DS24J2Z', '圆形连接器', E'DS24JXZ', null, '{}'::jsonb, 15850, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'["DS24J2Z","DS24",2,"male"]', 0, '元/个', 6.0112, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j2z' and c.id = '1d78c9b8-bae1-50f7-8f6b-a38fd39017c7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c82eddf7-f52d-5d99-8a81-f6f59e3156e4'::uuid, 'connector', E'ds24j3z', E'DS24系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'DS24J3Z', '圆形连接器', E'DS24JXZ', null, '{}'::jsonb, 15860, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'["DS24J3Z","DS24",3,"male"]', 0, '元/个', 6.3648, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j3z' and c.id = 'c82eddf7-f52d-5d99-8a81-f6f59e3156e4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0ab88244-a8e7-59a9-8f2f-5ddab3d8cc95'::uuid, 'connector', E'ds24j4z', E'DS24系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'DS24J4Z', '圆形连接器', E'DS24JXZ', null, '{}'::jsonb, 15870, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'["DS24J4Z","DS24",4,"male"]', 0, '元/个', 6.7184, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j4z' and c.id = '0ab88244-a8e7-59a9-8f2f-5ddab3d8cc95'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('07e3a9ca-0460-5ca5-bf81-9fe222f1c6d0'::uuid, 'connector', E'ds24j9z', E'DS24系列 航空插座 9芯(4大+5小针)公头 方形法兰插座 面板安装 焊线式', E'DS24J9Z', '圆形连接器', E'DS24JXZ', null, '{}'::jsonb, 15880, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 9芯(4大+5小针)公头 方形法兰插座 面板安装 焊线式', E'["DS24J9Z","DS24",9,"male"]', 0, '元/个', 7.8936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j9z' and c.id = '07e3a9ca-0460-5ca5-bf81-9fe222f1c6d0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a7623edb-ed5c-53aa-8f74-0d65ccc11ade'::uuid, 'connector', E'ds24k10z', E'DS24系列 航空插座 10芯母头 方形法兰插座 面板安装 焊线式', E'DS24K10Z', '圆形连接器', E'DS24KXZ', null, '{}'::jsonb, 15890, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":10,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 10芯母头 方形法兰插座 面板安装 焊线式', E'["DS24K10Z","DS24",10,"female"]', 0, '元/个', 7.8936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k10z' and c.id = 'a7623edb-ed5c-53aa-8f74-0d65ccc11ade'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('170b273a-d322-5adf-b04d-6854b44bc706'::uuid, 'connector', E'ds24k12z', E'DS24系列 航空插座 12芯母头 方形法兰插座 面板安装 焊线式', E'DS24K12Z', '圆形连接器', E'DS24KXZ', null, '{}'::jsonb, 15900, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 12芯母头 方形法兰插座 面板安装 焊线式', E'["DS24K12Z","DS24",12,"female"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k12z' and c.id = '170b273a-d322-5adf-b04d-6854b44bc706'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('54d706a4-104d-57b4-9c19-6584832aff46'::uuid, 'connector', E'ds24k19z', E'DS24系列 航空插座 19芯母头 方形法兰插座 面板安装 焊线式', E'DS24K19Z', '圆形连接器', E'DS24KXZ', null, '{}'::jsonb, 15910, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":19,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 19芯母头 方形法兰插座 面板安装 焊线式', E'["DS24K19Z","DS24",19,"female"]', 0, '元/个', 9.6512, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k19z' and c.id = '54d706a4-104d-57b4-9c19-6584832aff46'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eca83b2a-9eb3-5fd3-9835-42d0c277f4ac'::uuid, 'connector', E'ds24k2z', E'DS24系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'DS24K2Z', '圆形连接器', E'DS24KXZ', null, '{}'::jsonb, 15920, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'["DS24K2Z","DS24",2,"female"]', 0, '元/个', 6.0112, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k2z' and c.id = 'eca83b2a-9eb3-5fd3-9835-42d0c277f4ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('959cf49e-5211-577e-87e5-c9e655bd2cc4'::uuid, 'connector', E'ds24k3z', E'DS24系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'DS24K3Z', '圆形连接器', E'DS24KXZ', null, '{}'::jsonb, 15930, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'["DS24K3Z","DS24",3,"female"]', 0, '元/个', 6.3648, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k3z' and c.id = '959cf49e-5211-577e-87e5-c9e655bd2cc4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4829954a-9a4e-59c3-bda3-05e503b4527e'::uuid, 'connector', E'ds24k4z', E'DS24系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'DS24K4Z', '圆形连接器', E'DS24KXZ', null, '{}'::jsonb, 15940, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'["DS24K4Z","DS24",4,"female"]', 0, '元/个', 6.7184, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k4z' and c.id = '4829954a-9a4e-59c3-bda3-05e503b4527e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('13fb6cd0-96ef-5683-9231-fe77e498aba3'::uuid, 'connector', E'ds24k9z', E'DS24系列 航空插座 9芯(4大+5小针)母头 方形法兰插座 面板安装 焊线式', E'DS24K9Z', '圆形连接器', E'DS24KXZ', null, '{}'::jsonb, 15950, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插座 9芯(4大+5小针)母头 方形法兰插座 面板安装 焊线式', E'["DS24K9Z","DS24",9,"female"]', 0, '元/个', 7.8936, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k9z' and c.id = '13fb6cd0-96ef-5683-9231-fe77e498aba3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3b5df38b-d063-54d5-a7bb-6ab8db634c3f'::uuid, 'connector', E'ds28j10z', E'DS28系列 航空插座 10芯公头 方形法兰插座 面板安装 焊线式', E'DS28J10Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 15960, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":10,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 10芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J10Z","DS28",10,"male"]', 0, '元/个', 10.4832, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j10z' and c.id = '3b5df38b-d063-54d5-a7bb-6ab8db634c3f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3f34caa4-aa8d-5d01-85dd-c23dfbce30d7'::uuid, 'connector', E'ds28j12z', E'DS28系列 航空插座 12芯公头 方形法兰插座 面板安装 焊线式', E'DS28J12Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 15970, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 12芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J12Z","DS28",12,"male"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j12z' and c.id = '3f34caa4-aa8d-5d01-85dd-c23dfbce30d7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('90538976-175a-5682-b8ed-616d818c3503'::uuid, 'connector', E'ds28j16z', E'DS28系列 航空插座 16芯公头 方形法兰插座 面板安装 焊线式', E'DS28J16Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 15980, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":16,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 16芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J16Z","DS28",16,"male"]', 0, '元/个', 10.712, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j16z' and c.id = '90538976-175a-5682-b8ed-616d818c3503'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c7d0883e-48e5-5614-992d-31ea7fb8ed10'::uuid, 'connector', E'ds28j17z', E'DS28系列 航空插座 17芯公头 方形法兰插座 面板安装 焊线式', E'DS28J17Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 15990, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":17,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 17芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J17Z","DS28",17,"male"]', 0, '元/个', 10.9512, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j17z' and c.id = 'c7d0883e-48e5-5614-992d-31ea7fb8ed10'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a08638f2-76a5-5bd4-9234-6ce0be846847'::uuid, 'connector', E'ds28j20z', E'DS28系列 航空插座 20芯公头 方形法兰插座 面板安装 焊线式', E'DS28J20Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16000, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":20,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 20芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J20Z","DS28",20,"male"]', 0, '元/个', 10.2544, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j20z' and c.id = 'a08638f2-76a5-5bd4-9234-6ce0be846847'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2eed8a9b-9e8b-5ca7-8c5b-e29fa3992ea8'::uuid, 'connector', E'ds28j24z', E'DS28系列 航空插座 24芯公头 方形法兰插座 面板安装 焊线式', E'DS28J24Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16010, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":24,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 24芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J24Z","DS28",24,"male"]', 0, '元/个', 10.9512, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j24z' and c.id = '2eed8a9b-9e8b-5ca7-8c5b-e29fa3992ea8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('50368318-4186-5c83-902b-a52c9f541824'::uuid, 'connector', E'ds28j26z', E'DS28系列 航空插座 26芯公头 方形法兰插座 面板安装 焊线式', E'DS28J26Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16020, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":26,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 26芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J26Z","DS28",26,"male"]', 0, '元/个', 11.1904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j26z' and c.id = '50368318-4186-5c83-902b-a52c9f541824'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('788ccd6d-0597-5ab7-869d-5e79eb4df755'::uuid, 'connector', E'ds28j2z', E'DS28系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'DS28J2Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16030, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J2Z","DS28",2,"male"]', 0, '元/个', 9.1832, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j2z' and c.id = '788ccd6d-0597-5ab7-869d-5e79eb4df755'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('43522090-7779-5efd-a069-c3de21951018'::uuid, 'connector', E'ds28j3z', E'DS28系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'DS28J3Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16040, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 3芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J3Z","DS28",3,"male"]', 0, '元/个', 10.1296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j3z' and c.id = '43522090-7779-5efd-a069-c3de21951018'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('93559f1a-ae10-5e28-ac01-57f5064b9733'::uuid, 'connector', E'ds28j4z', E'DS28系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'DS28J4Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16050, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 4芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J4Z","DS28",4,"male"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j4z' and c.id = '93559f1a-ae10-5e28-ac01-57f5064b9733'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('893f204c-734f-558b-9e81-18d982e89baa'::uuid, 'connector', E'ds28j7z', E'DS28系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式', E'DS28J7Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16060, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 7芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J7Z","DS28",7,"male"]', 0, '元/个', 9.4224, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j7z' and c.id = '893f204c-734f-558b-9e81-18d982e89baa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('35ce8cf9-278d-5db1-8b38-a3fd20cec0c2'::uuid, 'connector', E'ds28j8z', E'DS28系列 航空插座 8芯公头 方形法兰插座 面板安装 焊线式', E'DS28J8Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16070, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":8,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 8芯公头 方形法兰插座 面板安装 焊线式', E'["DS28J8Z","DS28",8,"male"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j8z' and c.id = '35ce8cf9-278d-5db1-8b38-a3fd20cec0c2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('06671ff1-8754-58db-b3fc-afe035c45642'::uuid, 'connector', E'ds28j9z', E'DS28系列 航空插座 9芯(4大+5小针)公头 方形法兰插座 面板安装 焊线式', E'DS28J9Z', '圆形连接器', E'DS28JXZ', null, '{}'::jsonb, 16080, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 9芯(4大+5小针)公头 方形法兰插座 面板安装 焊线式', E'["DS28J9Z","DS28",9,"male"]', 0, '元/个', 10.1296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j9z' and c.id = '06671ff1-8754-58db-b3fc-afe035c45642'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bda3bbf5-6a58-5242-acf0-46cd5c5711fe'::uuid, 'connector', E'ds28k10z', E'DS28系列 航空插座 10芯母头 方形法兰插座 面板安装 焊线式', E'DS28K10Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16090, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":10,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":1,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 10芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K10Z","DS28",10,"female"]', 0, '元/个', 10.4832, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k10z' and c.id = 'bda3bbf5-6a58-5242-acf0-46cd5c5711fe'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('df63307e-034f-5116-92c5-4009e42c87f6'::uuid, 'connector', E'ds28k12z', E'DS28系列 航空插座 12芯母头 方形法兰插座 面板安装 焊线式', E'DS28K12Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16100, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 12芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K12Z","DS28",12,"female"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k12z' and c.id = 'df63307e-034f-5116-92c5-4009e42c87f6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5b706918-8bfc-5828-9235-0a337b8468ae'::uuid, 'connector', E'ds28k16z', E'DS28系列 航空插座 16芯母头 方形法兰插座 面板安装 焊线式', E'DS28K16Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16110, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":16,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 16芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K16Z","DS28",16,"female"]', 0, '元/个', 10.712, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k16z' and c.id = '5b706918-8bfc-5828-9235-0a337b8468ae'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('59e3056a-69f2-5eb0-be71-d193fd55b0d3'::uuid, 'connector', E'ds28k17z', E'DS28系列 航空插座 17芯母头 方形法兰插座 面板安装 焊线式', E'DS28K17Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16120, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":17,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 17芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K17Z","DS28",17,"female"]', 0, '元/个', 10.9512, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k17z' and c.id = '59e3056a-69f2-5eb0-be71-d193fd55b0d3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cdf937a6-2cb6-55fb-8115-c8730c2ae8db'::uuid, 'connector', E'ds28k20z', E'DS28系列 航空插座 20芯母头 方形法兰插座 面板安装 焊线式', E'DS28K20Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16130, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":20,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 20芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K20Z","DS28",20,"female"]', 0, '元/个', 10.2544, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k20z' and c.id = 'cdf937a6-2cb6-55fb-8115-c8730c2ae8db'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('218f3eff-c31b-5f08-b064-944db58e56ca'::uuid, 'connector', E'ds28k24z', E'DS28系列 航空插座 24芯母头 方形法兰插座 面板安装 焊线式', E'DS28K24Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16140, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":24,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 24芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K24Z","DS28",24,"female"]', 0, '元/个', 10.9512, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k24z' and c.id = '218f3eff-c31b-5f08-b064-944db58e56ca'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bf8e9e10-6cad-500f-8c29-c57e7ad0badc'::uuid, 'connector', E'ds28k26z', E'DS28系列 航空插座 26芯母头 方形法兰插座 面板安装 焊线式', E'DS28K26Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16150, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":26,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 26芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K26Z","DS28",26,"female"]', 0, '元/个', 11.1904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k26z' and c.id = 'bf8e9e10-6cad-500f-8c29-c57e7ad0badc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1b33a5b2-046d-5f19-8a2c-dba6ff6bd49e'::uuid, 'connector', E'ds28k2z', E'DS28系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'DS28K2Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16160, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 2芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K2Z","DS28",2,"female"]', 0, '元/个', 9.1832, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k2z' and c.id = '1b33a5b2-046d-5f19-8a2c-dba6ff6bd49e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9f48c24c-8b89-57cc-9978-c15507115f0a'::uuid, 'connector', E'ds28k3z', E'DS28系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'DS28K3Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16170, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 3芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K3Z","DS28",3,"female"]', 0, '元/个', 10.1296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k3z' and c.id = '9f48c24c-8b89-57cc-9978-c15507115f0a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c562d647-7adf-5f9b-b7d7-151c0f38f29c'::uuid, 'connector', E'ds28k4z', E'DS28系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'DS28K4Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16180, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 4芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K4Z","DS28",4,"female"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k4z' and c.id = 'c562d647-7adf-5f9b-b7d7-151c0f38f29c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('14dcf30f-1661-533e-a3ac-78a793f74fa1'::uuid, 'connector', E'ds28k7z', E'DS28系列 航空插座 7芯母头 方形法兰插座 面板安装 焊线式', E'DS28K7Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16190, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 7芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K7Z","DS28",7,"female"]', 0, '元/个', 9.4224, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k7z' and c.id = '14dcf30f-1661-533e-a3ac-78a793f74fa1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5e1f7ab5-2c86-545c-806f-ccb87b49af21'::uuid, 'connector', E'ds28k8z', E'DS28系列 航空插座 8芯母头 方形法兰插座 面板安装 焊线式', E'DS28K8Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16200, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":8,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 8芯母头 方形法兰插座 面板安装 焊线式', E'["DS28K8Z","DS28",8,"female"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k8z' and c.id = '5e1f7ab5-2c86-545c-806f-ccb87b49af21'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8b1362a6-5a52-5e70-a2eb-5e9a198a09dc'::uuid, 'connector', E'ds28k9z', E'DS28系列 航空插座 9芯(4大+5小针)母头 方形法兰插座 面板安装 焊线式', E'DS28K9Z', '圆形连接器', E'DS28KXZ', null, '{}'::jsonb, 16210, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插座 9芯(4大+5小针)母头 方形法兰插座 面板安装 焊线式', E'["DS28K9Z","DS28",9,"female"]', 0, '元/个', 10.1296, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k9z' and c.id = '8b1362a6-5a52-5e70-a2eb-5e9a198a09dc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3c4eea06-9eed-5cbd-a894-c52994a245f8'::uuid, 'connector', E'df10j212', E'DF10系列 航空插座 2芯后螺母公插座 面板安装 焊线式', E'DF10J212', '圆形连接器', E'DF10JX12', null, '{}'::jsonb, 16220, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF10","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 2芯后螺母公插座 面板安装 焊线式', E'["DF10J212","DF10",2,"male"]', 0, '元/个', 9.752, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10j212' and c.id = '3c4eea06-9eed-5cbd-a894-c52994a245f8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('71eb6f02-ddb3-554a-ba05-f4ab81b483a7'::uuid, 'connector', E'df10k212', E'DF10系列 航空插座 2芯后螺母母插座 面板安装 焊线式', E'DF10K212', '圆形连接器', E'DF10KX12', null, '{}'::jsonb, 16230, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF10","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 2芯后螺母母插座 面板安装 焊线式', E'["DF10K212","DF10",2,"female"]', 0, '元/个', 9.752, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10k212' and c.id = '71eb6f02-ddb3-554a-ba05-f4ab81b483a7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aa6b5c4b-c915-5917-90c8-83e98e1c21f2'::uuid, 'connector', E'df10k312', E'DF10系列 航空插座 3芯后螺母母插座 面板安装 焊线式', E'DF10K312', '圆形连接器', E'DF10KX12', null, '{}'::jsonb, 16240, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF10","pinCount":3,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 3芯后螺母母插座 面板安装 焊线式', E'["DF10K312","DF10",3,"female"]', 0, '元/个', 9.752, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10k312' and c.id = 'aa6b5c4b-c915-5917-90c8-83e98e1c21f2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4dc452b9-9f7f-5369-a97b-c29bd577a3dd'::uuid, 'connector', E'df12j212', E'DF12系列 航空插座 2芯后螺母公插座 面板安装 焊线式', E'DF12J212', '圆形连接器', E'DF12JX12', null, '{}'::jsonb, 16250, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 2芯后螺母公插座 面板安装 焊线式', E'["DF12J212","DF12",2,"male"]', 0, '元/个', 11.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j212' and c.id = '4dc452b9-9f7f-5369-a97b-c29bd577a3dd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0073c6b8-f4fd-59e4-a939-c9d0eba432a7'::uuid, 'connector', E'df12j312', E'DF12系列 航空插座 3芯后螺母公插座 面板安装 焊线式', E'DF12J312', '圆形连接器', E'DF12JX12', null, '{}'::jsonb, 16260, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 3芯后螺母公插座 面板安装 焊线式', E'["DF12J312","DF12",3,"male"]', 0, '元/个', 11.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j312' and c.id = '0073c6b8-f4fd-59e4-a939-c9d0eba432a7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4df7e733-2cfc-5d90-af44-6766cce542d7'::uuid, 'connector', E'df12j313', E'DF12系列 航空插座 3芯方形法兰公插座 面板安装 焊线式', E'DF12J313', '圆形连接器', E'DF12JX13', null, '{}'::jsonb, 16270, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 3芯方形法兰公插座 面板安装 焊线式', E'["DF12J313","DF12",3,"male"]', 0, '元/个', 11.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j313' and c.id = '4df7e733-2cfc-5d90-af44-6766cce542d7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('10c2b6ae-0b92-594c-9daa-02d05f944a45'::uuid, 'connector', E'df12j412', E'DF12系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'DF12J412', '圆形连接器', E'DF12JX12', null, '{}'::jsonb, 16280, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'["DF12J412","DF12",4,"male"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j412' and c.id = '10c2b6ae-0b92-594c-9daa-02d05f944a45'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8844edda-16a8-57c0-8221-11b287646ace'::uuid, 'connector', E'df12j413', E'DF12系列 航空插座 4芯方形法兰公插座 面板安装 焊线式', E'DF12J413', '圆形连接器', E'DF12JX13', null, '{}'::jsonb, 16290, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 4芯方形法兰公插座 面板安装 焊线式', E'["DF12J413","DF12",4,"male"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j413' and c.id = '8844edda-16a8-57c0-8221-11b287646ace'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cfd82a50-001f-56f5-ba58-ce05d3048f01'::uuid, 'connector', E'df12j415', E'DF12系列 航空插头 4芯前螺母公插座', E'DF12J415', '圆形连接器', E'DF12JX15', null, '{}'::jsonb, 16300, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 4芯前螺母公插座', E'["DF12J415","DF12",4,"female"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j415' and c.id = 'cfd82a50-001f-56f5-ba58-ce05d3048f01'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e2a7c78a-5442-5ef8-994c-5ed559759798'::uuid, 'connector', E'df12j512', E'DF12系列 航空插座 5芯后螺母公插座 面板安装 焊线式', E'DF12J512', '圆形连接器', E'DF12JX12', null, '{}'::jsonb, 16310, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 5芯后螺母公插座 面板安装 焊线式', E'["DF12J512","DF12",5,"male"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j512' and c.id = 'e2a7c78a-5442-5ef8-994c-5ed559759798'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('23874a70-bdd4-5658-b987-bc3369cb8149'::uuid, 'connector', E'df12j513', E'DF12系列 航空插座 5芯方形法兰公插座 面板安装 焊线式', E'DF12J513', '圆形连接器', E'DF12JX13', null, '{}'::jsonb, 16320, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 5芯方形法兰公插座 面板安装 焊线式', E'["DF12J513","DF12",5,"male"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j513' and c.id = '23874a70-bdd4-5658-b987-bc3369cb8149'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4970cec0-ea00-5320-97a4-3e53bab85ed3'::uuid, 'connector', E'df12j612', E'DF12系列 航空插座 6芯后螺母公插座 面板安装 焊线式', E'DF12J612', '圆形连接器', E'DF12JX12', null, '{}'::jsonb, 16330, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":6,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 6芯后螺母公插座 面板安装 焊线式', E'["DF12J612","DF12",6,"male"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j612' and c.id = '4970cec0-ea00-5320-97a4-3e53bab85ed3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f5377af8-2236-529f-b2c0-9ace07f5c7e0'::uuid, 'connector', E'df12j613', E'DF12系列 航空插座 6芯方形法兰公插座 面板安装 焊线式', E'DF12J613', '圆形连接器', E'DF12JX13', null, '{}'::jsonb, 16340, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":6,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 6芯方形法兰公插座 面板安装 焊线式', E'["DF12J613","DF12",6,"male"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j613' and c.id = 'f5377af8-2236-529f-b2c0-9ace07f5c7e0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ff01e445-607e-5948-9417-4ef68977d301'::uuid, 'connector', E'df12j712', E'DF12系列 航空插座 7芯后螺母公插座 面板安装 焊线式', E'DF12J712', '圆形连接器', E'DF12JX12', null, '{}'::jsonb, 16350, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 7芯后螺母公插座 面板安装 焊线式', E'["DF12J712","DF12",7,"male"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j712' and c.id = 'ff01e445-607e-5948-9417-4ef68977d301'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2661c888-2d45-5112-8317-3fcfc7e6a4d1'::uuid, 'connector', E'df12j713', E'DF12系列 航空插座 7芯方形法兰公插座 面板安装 焊线式', E'DF12J713', '圆形连接器', E'DF12JX13', null, '{}'::jsonb, 16360, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 7芯方形法兰公插座 面板安装 焊线式', E'["DF12J713","DF12",7,"male"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j713' and c.id = '2661c888-2d45-5112-8317-3fcfc7e6a4d1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('76ff2b48-9c55-5955-a408-a36b7256880c'::uuid, 'connector', E'df12j912', E'DF12系列 航空插座 9芯后螺母公插座 面板安装 焊线式', E'DF12J912', '圆形连接器', E'DF12JX12', null, '{}'::jsonb, 16370, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 9芯后螺母公插座 面板安装 焊线式', E'["DF12J912","DF12",9,"male"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j912' and c.id = '76ff2b48-9c55-5955-a408-a36b7256880c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b742adc4-6fbc-5511-8438-bc3386c17a3d'::uuid, 'connector', E'df12j913', E'DF12系列 航空插座 9芯方形法兰公插座 面板安装 焊线式', E'DF12J913', '圆形连接器', E'DF12JX13', null, '{}'::jsonb, 16380, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 9芯方形法兰公插座 面板安装 焊线式', E'["DF12J913","DF12",9,"male"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j913' and c.id = 'b742adc4-6fbc-5511-8438-bc3386c17a3d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1b1e30a2-2f9a-52e3-be9d-8f34e567aa11'::uuid, 'connector', E'df12k212', E'DF12系列 航空插座 2芯后螺母母插座 面板安装 焊线式', E'DF12K212', '圆形连接器', E'DF12KX12', null, '{}'::jsonb, 16390, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 2芯后螺母母插座 面板安装 焊线式', E'["DF12K212","DF12",2,"female"]', 0, '元/个', 11.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k212' and c.id = '1b1e30a2-2f9a-52e3-be9d-8f34e567aa11'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2ccf6e07-f9a9-56fc-b849-ef885cf5e309'::uuid, 'connector', E'df12k213', E'DF12系列 航空插座 2芯方形法兰母插座 面板安装 焊线式', E'DF12K213', '圆形连接器', E'DF12KX13', null, '{}'::jsonb, 16400, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 2芯方形法兰母插座 面板安装 焊线式', E'["DF12K213","DF12",2,"female"]', 0, '元/个', 11.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k213' and c.id = '2ccf6e07-f9a9-56fc-b849-ef885cf5e309'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3e3eb45b-d446-5d8e-981e-85248cfae7e9'::uuid, 'connector', E'df12k312', E'DF12系列 航空插座 3芯后螺母母插座 面板安装 焊线式', E'DF12K312', '圆形连接器', E'DF12KX12', null, '{}'::jsonb, 16410, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 3芯后螺母母插座 面板安装 焊线式', E'["DF12K312","DF12",3,"female"]', 0, '元/个', 11.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k312' and c.id = '3e3eb45b-d446-5d8e-981e-85248cfae7e9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('870f85db-c09d-5beb-924b-c24d5afe8757'::uuid, 'connector', E'df12k313', E'DF12系列 航空插座 3芯方形法兰母插座 面板安装 焊线式', E'DF12K313', '圆形连接器', E'DF12KX13', null, '{}'::jsonb, 16420, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 3芯方形法兰母插座 面板安装 焊线式', E'["DF12K313","DF12",3,"female"]', 0, '元/个', 11.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k313' and c.id = '870f85db-c09d-5beb-924b-c24d5afe8757'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1714e6da-0fac-5159-b4ef-e552ca103d23'::uuid, 'connector', E'df12k412', E'DF12系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'DF12K412', '圆形连接器', E'DF12KX12', null, '{}'::jsonb, 16430, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'["DF12K412","DF12",4,"female"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k412' and c.id = '1714e6da-0fac-5159-b4ef-e552ca103d23'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ea7c1cc9-d0fa-5533-bcd3-0c3bb49d235b'::uuid, 'connector', E'df12k413', E'DF12系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'DF12K413', '圆形连接器', E'DF12KX13', null, '{}'::jsonb, 16440, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'["DF12K413","DF12",4,"female"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k413' and c.id = 'ea7c1cc9-d0fa-5533-bcd3-0c3bb49d235b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9875c71e-3ae7-56ef-8f06-b7ac57266e12'::uuid, 'connector', E'df12k512', E'DF12系列 航空插座 5芯后螺母母插座 面板安装 焊线式', E'DF12K512', '圆形连接器', E'DF12KX12', null, '{}'::jsonb, 16450, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 5芯后螺母母插座 面板安装 焊线式', E'["DF12K512","DF12",5,"female"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k512' and c.id = '9875c71e-3ae7-56ef-8f06-b7ac57266e12'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('334f096c-3a9d-52ad-8db1-41d95dbd01b8'::uuid, 'connector', E'df12k513', E'DF12系列 航空插座 5芯方形法兰母插座 面板安装 焊线式', E'DF12K513', '圆形连接器', E'DF12KX13', null, '{}'::jsonb, 16460, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 5芯方形法兰母插座 面板安装 焊线式', E'["DF12K513","DF12",5,"female"]', 0, '元/个', 12.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k513' and c.id = '334f096c-3a9d-52ad-8db1-41d95dbd01b8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dfc92a32-a0eb-5b30-931e-fad4ad4064c9'::uuid, 'connector', E'df12k612', E'DF12系列 航空插座 6芯后螺母母插座 面板安装 焊线式', E'DF12K612', '圆形连接器', E'DF12KX12', null, '{}'::jsonb, 16470, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":6,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 6芯后螺母母插座 面板安装 焊线式', E'["DF12K612","DF12",6,"female"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k612' and c.id = 'dfc92a32-a0eb-5b30-931e-fad4ad4064c9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d4969272-f903-5d14-b7b4-6f5ea88375c4'::uuid, 'connector', E'df12k613', E'DF12系列 航空插座 6芯方形法兰母插座 面板安装 焊线式', E'DF12K613', '圆形连接器', E'DF12KX13', null, '{}'::jsonb, 16480, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":6,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 6芯方形法兰母插座 面板安装 焊线式', E'["DF12K613","DF12",6,"female"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k613' and c.id = 'd4969272-f903-5d14-b7b4-6f5ea88375c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2eae56a5-9394-5dd9-836d-c4a1f7038898'::uuid, 'connector', E'df12k712', E'DF12系列 航空插座 7芯后螺母母插座 面板安装 焊线式', E'DF12K712', '圆形连接器', E'DF12KX12', null, '{}'::jsonb, 16490, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 7芯后螺母母插座 面板安装 焊线式', E'["DF12K712","DF12",7,"female"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k712' and c.id = '2eae56a5-9394-5dd9-836d-c4a1f7038898'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('53a7febf-8560-5126-b688-fcad78ca2ab6'::uuid, 'connector', E'df12k713', E'DF12系列 航空插座 7芯方形法兰母插座 面板安装 焊线式', E'DF12K713', '圆形连接器', E'DF12KX13', null, '{}'::jsonb, 16500, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 7芯方形法兰母插座 面板安装 焊线式', E'["DF12K713","DF12",7,"female"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k713' and c.id = '53a7febf-8560-5126-b688-fcad78ca2ab6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5172e133-0e1d-578c-a5a1-7f6c84328abe'::uuid, 'connector', E'df12k912', E'DF12系列 航空插座 9芯后螺母母插座 面板安装 焊线式', E'DF12K912', '圆形连接器', E'DF12KX12', null, '{}'::jsonb, 16510, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 9芯后螺母母插座 面板安装 焊线式', E'["DF12K912","DF12",9,"female"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k912' and c.id = '5172e133-0e1d-578c-a5a1-7f6c84328abe'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6284f64d-b47c-5c09-ab40-e2ee091125f2'::uuid, 'connector', E'df12k913', E'DF12系列 航空插座 9芯方形法兰母插座 面板安装 焊线式', E'DF12K913', '圆形连接器', E'DF12KX13', null, '{}'::jsonb, 16520, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 9芯方形法兰母插座 面板安装 焊线式', E'["DF12K913","DF12",9,"female"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k913' and c.id = '6284f64d-b47c-5c09-ab40-e2ee091125f2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('95e52ffa-8708-5945-92e5-7c1cb80d7595'::uuid, 'connector', E'df16j412', E'DF16系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'DF16J412', '圆形连接器', E'DF16JX12', null, '{}'::jsonb, 16530, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'["DF16J412","DF16",4,"male"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j412' and c.id = '95e52ffa-8708-5945-92e5-7c1cb80d7595'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('29d58891-1e09-5278-9b22-5658f7cf4fc8'::uuid, 'connector', E'df16k1012', E'DF16系列 航空插座 10芯后螺母母插座 面板安装 焊线式', E'DF16K1012', '圆形连接器', E'DF16KX12', null, '{}'::jsonb, 16540, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":10,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 10芯后螺母母插座 面板安装 焊线式', E'["DF16K1012","DF16",10,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k1012' and c.id = '29d58891-1e09-5278-9b22-5658f7cf4fc8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('91f92725-b92e-5896-97d5-5b6314f332cf'::uuid, 'connector', E'df16k1013', E'DF16系列 航空插座 10芯方形法兰母插座 面板安装 焊线式', E'DF16K1013', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16550, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":10,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 10芯方形法兰母插座 面板安装 焊线式', E'["DF16K1013","DF16",10,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k1013' and c.id = '91f92725-b92e-5896-97d5-5b6314f332cf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f906b18a-f4eb-5f0d-b590-6f6116a24a5a'::uuid, 'connector', E'df16k213', E'DF16系列 航空插座 2芯方形法兰母插座 面板安装 焊线式', E'DF16K213', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16560, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 2芯方形法兰母插座 面板安装 焊线式', E'["DF16K213","DF16",2,"female"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k213' and c.id = 'f906b18a-f4eb-5f0d-b590-6f6116a24a5a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c792ad28-e1ab-5b86-b26b-e9fb2bb334f6'::uuid, 'connector', E'df16k2b13', E'DF16系列 航空插座 2B芯方形法兰母插座 面板安装 焊线式', E'DF16K2B13', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16570, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":2,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 2B芯方形法兰母插座 面板安装 焊线式', E'["DF16K2B13","DF16",2,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k2b13' and c.id = 'c792ad28-e1ab-5b86-b26b-e9fb2bb334f6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('56876d39-3250-558a-9fd0-66a1b49b7365'::uuid, 'connector', E'df16k313', E'DF16系列 航空插座 3芯方形法兰母插座 面板安装 焊线式', E'DF16K313', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16580, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 3芯方形法兰母插座 面板安装 焊线式', E'["DF16K313","DF16",3,"female"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k313' and c.id = '56876d39-3250-558a-9fd0-66a1b49b7365'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f08d0697-c5d8-50d4-99f6-2fdbec94ff50'::uuid, 'connector', E'df16k3b13', E'DF16系列 航空插座 3B芯方形法兰母插座 面板安装 焊线式', E'DF16K3B13', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16590, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":3,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 3B芯方形法兰母插座 面板安装 焊线式', E'["DF16K3B13","DF16",3,"male"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k3b13' and c.id = 'f08d0697-c5d8-50d4-99f6-2fdbec94ff50'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('79ab7065-e0ab-55dd-8de2-1e6722502291'::uuid, 'connector', E'df16k412', E'DF16系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'DF16K412', '圆形连接器', E'DF16KX12', null, '{}'::jsonb, 16600, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'["DF16K412","DF16",4,"female"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k412' and c.id = '79ab7065-e0ab-55dd-8de2-1e6722502291'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('61db5b90-4bd7-5a07-a030-2efa73d173a5'::uuid, 'connector', E'df16k412-a', E'DF16系列 航空插座 4芯后螺母母插座 面板安装 焊线式 定制款屏蔽环', E'DF16K412-A', '圆形连接器', E'DF16K412-A', null, '{}'::jsonb, 16610, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯后螺母母插座 面板安装 焊线式 定制款屏蔽环', E'["DF16K412-A","DF16",4,"female"]', 0, '元/个', 15.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k412-a' and c.id = '61db5b90-4bd7-5a07-a030-2efa73d173a5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('55bef4bf-612b-5611-a9b5-1c8339536cf7'::uuid, 'connector', E'df16k413', E'DF16系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'DF16K413', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16620, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'["DF16K413","DF16",4,"female"]', 0, '元/个', 14.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k413' and c.id = '55bef4bf-612b-5611-a9b5-1c8339536cf7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('edb59e49-2203-5911-9d9a-4b74f669e3ef'::uuid, 'connector', E'df16k413-a', E'DF16系列 航空插座 4芯方形法兰母插座 面板安装 焊线式 定制款屏蔽环', E'DF16K413-A', '圆形连接器', E'DF16K413-A', null, '{}'::jsonb, 16630, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯方形法兰母插座 面板安装 焊线式 定制款屏蔽环', E'["DF16K413-A","DF16",4,"female"]', 0, '元/个', 15.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k413-a' and c.id = 'edb59e49-2203-5911-9d9a-4b74f669e3ef'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8b21966d-ba33-512e-9d54-a5122cafd805'::uuid, 'connector', E'df16k513', E'DF16系列 航空插座 5芯方形法兰母插座 面板安装 焊线式', E'DF16K513', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16640, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":5,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 5芯方形法兰母插座 面板安装 焊线式', E'["DF16K513","DF16",5,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k513' and c.id = '8b21966d-ba33-512e-9d54-a5122cafd805'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e25126f6-32c4-5e3a-b862-3ede18913fc5'::uuid, 'connector', E'df16k712', E'DF16系列 航空插座 7芯后螺母母插座 面板安装 焊线式', E'DF16K712', '圆形连接器', E'DF16KX12', null, '{}'::jsonb, 16650, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":7,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 7芯后螺母母插座 面板安装 焊线式', E'["DF16K712","DF16",7,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k712' and c.id = 'e25126f6-32c4-5e3a-b862-3ede18913fc5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ff910dfd-0e3e-5ba2-aa63-1a3f1ab98f23'::uuid, 'connector', E'df16k713', E'DF16系列 航空插座 7芯方形法兰母插座 面板安装 焊线式', E'DF16K713', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16660, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":7,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 7芯方形法兰母插座 面板安装 焊线式', E'["DF16K713","DF16",7,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k713' and c.id = 'ff910dfd-0e3e-5ba2-aa63-1a3f1ab98f23'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1569b0bd-53ce-513d-bc0b-7b1f6086c7f9'::uuid, 'connector', E'df16k912', E'DF16系列 航空插座 9芯后螺母母插座 面板安装 焊线式', E'DF16K912', '圆形连接器', E'DF16KX12', null, '{}'::jsonb, 16670, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 9芯后螺母母插座 面板安装 焊线式', E'["DF16K912","DF16",9,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k912' and c.id = '1569b0bd-53ce-513d-bc0b-7b1f6086c7f9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('87039a88-0b55-59c2-a42e-2a105501ce0a'::uuid, 'connector', E'df16k913', E'DF16系列 航空插座 9芯方形法兰母插座 面板安装 焊线式', E'DF16K913', '圆形连接器', E'DF16KX13', null, '{}'::jsonb, 16680, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 9芯方形法兰母插座 面板安装 焊线式', E'["DF16K913","DF16",9,"male"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k913' and c.id = '87039a88-0b55-59c2-a42e-2a105501ce0a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6460a0cd-4470-5385-a08e-6d6385900af7'::uuid, 'connector', E'df20j1212', E'DF20系列 航空插座 12芯后螺母公插座 面板安装 焊线式', E'DF20J1212', '圆形连接器', E'DF20JX12', null, '{}'::jsonb, 16690, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 12芯后螺母公插座 面板安装 焊线式', E'["DF20J1212","DF20",12,"male"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j1212' and c.id = '6460a0cd-4470-5385-a08e-6d6385900af7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('46119aeb-7658-5a81-b0bd-1d23a9a72dbd'::uuid, 'connector', E'df20j1213', E'DF20系列 航空插座 12芯方形法兰公插座 面板安装 焊线式', E'DF20J1213', '圆形连接器', E'DF20JX13', null, '{}'::jsonb, 16700, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 12芯方形法兰公插座 面板安装 焊线式', E'["DF20J1213","DF20",12,"male"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j1213' and c.id = '46119aeb-7658-5a81-b0bd-1d23a9a72dbd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9ede1411-208c-5b7c-a134-777d893597cd'::uuid, 'connector', E'df20j513', E'DF20系列 航空插座 5芯方形法兰公插座 面板安装 焊线式', E'DF20J513', '圆形连接器', E'DF20JX13', null, '{}'::jsonb, 16710, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":5,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 5芯方形法兰公插座 面板安装 焊线式', E'["DF20J513","DF20",5,"male"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j513' and c.id = '9ede1411-208c-5b7c-a134-777d893597cd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a29421dc-d091-583c-a452-d1e63954a761'::uuid, 'connector', E'df20k1212', E'DF20系列 航空插座 12芯后螺母母插座 面板安装 焊线式', E'DF20K1212', '圆形连接器', E'DF20KX12', null, '{}'::jsonb, 16720, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":12,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 12芯后螺母母插座 面板安装 焊线式', E'["DF20K1212","DF20",12,"female"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k1212' and c.id = 'a29421dc-d091-583c-a452-d1e63954a761'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd911751-8bca-5494-831b-f5be823a7930'::uuid, 'connector', E'df20k1213', E'DF20系列 航空插座 12芯方形法兰母插座 面板安装 焊线式', E'DF20K1213', '圆形连接器', E'DF20KX13', null, '{}'::jsonb, 16730, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":12,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 12芯方形法兰母插座 面板安装 焊线式', E'["DF20K1213","DF20",12,"female"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k1213' and c.id = 'dd911751-8bca-5494-831b-f5be823a7930'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b6d3729e-316b-5cc4-b057-f73c8ec0c748'::uuid, 'connector', E'df20k1512', E'DF20系列 航空插座 15芯后螺母母插座 面板安装 焊线式', E'DF20K1512', '圆形连接器', E'DF20KX12', null, '{}'::jsonb, 16740, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":15,"rowCount":1,"shielded":true,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 15芯后螺母母插座 面板安装 焊线式', E'["DF20K1512","DF20",15,"female"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k1512' and c.id = 'b6d3729e-316b-5cc4-b057-f73c8ec0c748'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a0342b80-14a4-5102-98e0-41454abc168e'::uuid, 'connector', E'df20k312', E'DF20系列 航空插座 3芯后螺母母插座 面板安装 焊线式', E'DF20K312', '圆形连接器', E'DF20KX12', null, '{}'::jsonb, 16750, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":3,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 3芯后螺母母插座 面板安装 焊线式', E'["DF20K312","DF20",3,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k312' and c.id = 'a0342b80-14a4-5102-98e0-41454abc168e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fe9f8ce7-7348-5409-a7cd-acf467650b6e'::uuid, 'connector', E'df20k412', E'DF20系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'DF20K412', '圆形连接器', E'DF20KX12', null, '{}'::jsonb, 16760, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'["DF20K412","DF20",4,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k412' and c.id = 'fe9f8ce7-7348-5409-a7cd-acf467650b6e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bfce41a9-d1f4-5287-aa01-51420562bd0d'::uuid, 'connector', E'df20k413', E'DF20系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'DF20K413', '圆形连接器', E'DF20KX13', null, '{}'::jsonb, 16770, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'["DF20K413","DF20",4,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k413' and c.id = 'bfce41a9-d1f4-5287-aa01-51420562bd0d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('542039be-64b9-5945-aa3b-2df1d3073879'::uuid, 'connector', E'df20k512', E'DF20系列 航空插座 5芯后螺母母插座 面板安装 焊线式', E'DF20K512', '圆形连接器', E'DF20KX12', null, '{}'::jsonb, 16780, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":5,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 5芯后螺母母插座 面板安装 焊线式', E'["DF20K512","DF20",5,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k512' and c.id = '542039be-64b9-5945-aa3b-2df1d3073879'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('05ae2ffe-091b-5dac-bc9d-ecb45617aa20'::uuid, 'connector', E'df20k513', E'DF20系列 航空插座 5芯方形法兰母插座 面板安装 焊线式', E'DF20K513', '圆形连接器', E'DF20KX13', null, '{}'::jsonb, 16790, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":5,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 5芯方形法兰母插座 面板安装 焊线式', E'["DF20K513","DF20",5,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k513' and c.id = '05ae2ffe-091b-5dac-bc9d-ecb45617aa20'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a581c3fc-cbff-57cf-8ee0-f65f5be73207'::uuid, 'connector', E'df20k612', E'DF20系列 航空插座 6芯(4大+2小针)后螺母母插座 面板安装 焊线式', E'DF20K612', '圆形连接器', E'DF20KX12', null, '{}'::jsonb, 16800, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":6,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 6芯(4大+2小针)后螺母母插座 面板安装 焊线式', E'["DF20K612","DF20",6,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k612' and c.id = 'a581c3fc-cbff-57cf-8ee0-f65f5be73207'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b1860ead-9e86-5066-818d-e0b5d92e8c35'::uuid, 'connector', E'df28j1812', E'DF28系列 航空插座 18芯后螺母公插座 面板安装 焊线式', E'DF28J1812', '圆形连接器', E'DF28JX12', null, '{}'::jsonb, 16810, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":18,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 18芯后螺母公插座 面板安装 焊线式', E'["DF28J1812","DF28",18,"male"]', 0, '元/个', 21.84, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j1812' and c.id = 'b1860ead-9e86-5066-818d-e0b5d92e8c35'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('26668ae5-4b9c-5721-824f-fb3684b278e5'::uuid, 'connector', E'df28j1813', E'DF28系列 航空插座 18芯方形法兰公插座 面板安装 焊线式', E'DF28J1813', '圆形连接器', E'DF28JX13', null, '{}'::jsonb, 16820, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":18,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 18芯方形法兰公插座 面板安装 焊线式', E'["DF28J1813","DF28",18,"male"]', 0, '元/个', 21.84, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j1813' and c.id = '26668ae5-4b9c-5721-824f-fb3684b278e5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8454ada7-140b-51dd-86af-749033a43d8b'::uuid, 'connector', E'df28j412', E'DF28系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'DF28J412', '圆形连接器', E'DF28JX12', null, '{}'::jsonb, 16830, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'["DF28J412","DF28",4,"male"]', 0, '元/个', 20.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j412' and c.id = '8454ada7-140b-51dd-86af-749033a43d8b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('190ac6c5-b803-579e-be58-c275d0f5136a'::uuid, 'connector', E'df28j413', E'DF28系列 航空插座 4芯方形法兰公插座 面板安装 焊线式', E'DF28J413', '圆形连接器', E'DF28JX13', null, '{}'::jsonb, 16840, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 4芯方形法兰公插座 面板安装 焊线式', E'["DF28J413","DF28",4,"male"]', 0, '元/个', 20.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j413' and c.id = '190ac6c5-b803-579e-be58-c275d0f5136a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('454d1a48-3368-5c61-be60-c3a827beeee9'::uuid, 'connector', E'df28k1812', E'DF28系列 航空插座 18芯后螺母母插座 面板安装 焊线式', E'DF28K1812', '圆形连接器', E'DF28KX12', null, '{}'::jsonb, 16850, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":18,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 18芯后螺母母插座 面板安装 焊线式', E'["DF28K1812","DF28",18,"female"]', 0, '元/个', 21.84, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k1812' and c.id = '454d1a48-3368-5c61-be60-c3a827beeee9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3fb597b4-ec94-5095-b009-e9dfe505fe1b'::uuid, 'connector', E'df28k1813', E'DF28系列 航空插座 18芯方形法兰母插座 面板安装 焊线式', E'DF28K1813', '圆形连接器', E'DF28KX13', null, '{}'::jsonb, 16860, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":18,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 18芯方形法兰母插座 面板安装 焊线式', E'["DF28K1813","DF28",18,"female"]', 0, '元/个', 21.84, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k1813' and c.id = '3fb597b4-ec94-5095-b009-e9dfe505fe1b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1a89c2ff-e541-5d39-9f7e-b5f6877d0e6c'::uuid, 'connector', E'df28k2413', E'DF28系列 航空插座 24芯方形法兰母插座 面板安装 焊线式', E'DF28K2413', '圆形连接器', E'DF28KX13', null, '{}'::jsonb, 16870, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":24,"rowCount":1,"shielded":true,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 24芯方形法兰母插座 面板安装 焊线式', E'["DF28K2413","DF28",24,"female"]', 0, '元/个', 22.432, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k2413' and c.id = '1a89c2ff-e541-5d39-9f7e-b5f6877d0e6c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('23dfc273-ae27-5502-84a5-9c0ced82c0d4'::uuid, 'connector', E'df28k412', E'DF28系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'DF28K412', '圆形连接器', E'DF28KX12', null, '{}'::jsonb, 16880, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 4芯后螺母母插座 面板安装 焊线式', E'["DF28K412","DF28",4,"female"]', 0, '元/个', 20.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k412' and c.id = '23dfc273-ae27-5502-84a5-9c0ced82c0d4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0f4a847c-e256-519b-88f2-28cff63c919e'::uuid, 'connector', E'df28k413', E'DF28系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'DF28K413', '圆形连接器', E'DF28KX13', null, '{}'::jsonb, 16890, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 4芯方形法兰母插座 面板安装 焊线式', E'["DF28K413","DF28",4,"female"]', 0, '元/个', 20.352, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k413' and c.id = '0f4a847c-e256-519b-88f2-28cff63c919e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0dfb027a-07d8-57b3-9bd4-73ad8144c47c'::uuid, 'connector', E'df8j412', E'DF8系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'DF8J412', '圆形连接器', E'DF8JX12', null, '{}'::jsonb, 16900, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF8","pinCount":4,"rowCount":1,"shielded":true,"ratedVoltageV":30,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF8系列 航空插座 4芯后螺母公插座 面板安装 焊线式', E'["DF8J412","DF8",4,"male"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df8j412' and c.id = '0dfb027a-07d8-57b3-9bd4-73ad8144c47c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ec682fd9-55d7-5aae-b45c-7e34d9d0c8a3'::uuid, 'connector', E'lp12-s0413-03-401', E'LP12系列 4芯方形法兰母插座 焊接式 金属款 5A', E'LP12-S0413-03-401', '圆形连接器', E'LP12-SXX13-03-401', null, '{}'::jsonb, 16910, null, E'{"connectorType":"female","series":"LP12","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":80},"matingCyclesMin":1700,"ingressProtection":"IP67","housingMaterial":"锌合金+PBT"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'LP12系列 4芯方形法兰母插座 焊接式 金属款 5A', E'["LP12-S0413-03-401","LP12",4,"female"]', 0, '元/个', 9.6, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'lp12-s0413-03-401' and c.id = 'ec682fd9-55d7-5aae-b45c-7e34d9d0c8a3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1e52fef3-c08a-5d33-b20c-4a83a215a3b8'::uuid, 'connector', E'lp12-s0813-03-401', E'LP12系列 8芯方形法兰母插座 焊接式 金属款 3A', E'LP12-S0813-03-401', '圆形连接器', E'LP12-SXX13-03-401', null, '{}'::jsonb, 16920, null, E'{"connectorType":"female","series":"LP12","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":100,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":80},"matingCyclesMin":1700,"ingressProtection":"IP67","housingMaterial":"锌合金+PBT"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'LP12系列 8芯方形法兰母插座 焊接式 金属款 3A', E'["LP12-S0813-03-401","LP12",8,"female"]', 0, '元/个', 11.304, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'lp12-s0813-03-401' and c.id = '1e52fef3-c08a-5d33-b20c-4a83a215a3b8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0b80e819-004b-52a5-9b7d-3462f34686f7'::uuid, 'connector', E'lp16-s0912-03-101', E'LP16系列 9芯单孔后螺母母插座 焊接式 金属款', E'LP16-S0912-03-101', '圆形连接器', E'LP16-SXX12-03-101', null, '{}'::jsonb, 16930, null, E'{"connectorType":"female","series":"LP16","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":80},"matingCyclesMin":1700,"ingressProtection":"IP67","housingMaterial":"锌合金镀镍"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'LP16系列 9芯单孔后螺母母插座 焊接式 金属款', E'["LP16-S0912-03-101","LP16",9,"female"]', 0, '元/个', 16.704, E'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'lp16-s0912-03-101' and c.id = '0b80e819-004b-52a5-9b7d-3462f34686f7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

commit;
