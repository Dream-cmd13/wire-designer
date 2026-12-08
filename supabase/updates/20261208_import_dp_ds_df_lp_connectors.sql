begin;

-- 编号已存在时沿用目标库供应商；不覆盖现有资料。
insert into public.suppliers (id, supplier_name, supplier_no)
select 'f9a2035f-3fa6-5d98-a3fe-9aa68caf6d68'::uuid, E'禾丰电子', 'A500'
where not exists (select 1 from public.suppliers where supplier_no = 'A500')
on conflict (supplier_name) do nothing;
insert into public.suppliers (id, supplier_name, supplier_no)
select '14c8ac40-5791-565f-9a0f-17c3cfc41396'::uuid, E'英茂', 'A551'
where not exists (select 1 from public.suppliers where supplier_no = 'A551')
on conflict (supplier_name) do nothing;
insert into public.suppliers (id, supplier_name, supplier_no)
select '069c6347-0a20-59ba-92fb-095112ca1be4'::uuid, E'慈溪市迅连通连接器厂', 'G50145_LS'
where not exists (select 1 from public.suppliers where supplier_no = 'G50145_LS')
on conflict (supplier_name) do nothing;

-- 不允许将本批次报价挂到来源不明的同 code 记录上。
do $validate_batch$
begin
  if (select count(*) from public.suppliers where supplier_no in ('A523', 'A500', 'A551', 'G50145_LS')) <> 4 then
    raise exception 'Required supplier numbers are missing';
  end if;
  if exists (
    select 1 from public.catalog_items
    where kind = 'connector' and code in (
  E'dp1110-p2',
  E'dp1110-p3',
  E'dp1110-p4',
  E'dp1110-p5',
  E'dp1110-s2',
  E'dp1110-s3',
  E'dp1110-s4',
  E'dp1110-s5',
  E'dp1111-p2',
  E'dp1111-p3',
  E'dp1111-p4',
  E'dp1111-p5',
  E'dp1111-s2',
  E'dp1111-s3',
  E'dp1111-s4',
  E'dp1111-s5',
  E'dp1310-p2',
  E'dp1310-p2-bk',
  E'dp1310-p2s',
  E'dp1310-p3',
  E'dp1310-p3s',
  E'dp1310-p4',
  E'dp1310-p4s',
  E'dp1310-p5',
  E'dp1310-p5-5',
  E'dp1310-p5s',
  E'dp1310-p6',
  E'dp1310-p6-bk-1',
  E'dp1310-p6s',
  E'dp1310-p7',
  E'dp1310-p7-7',
  E'dp1310-p9',
  E'dp1310-p9-bk',
  E'dp1310-p9s',
  E'dp1310-s2',
  E'dp1310-s2-bk',
  E'dp1310-s2s-bk',
  E'dp1310-s3',
  E'dp1310-s4',
  E'dp1310-s4-bk',
  E'dp1310-s4s-bk',
  E'dp1310-s5',
  E'dp1310-s6',
  E'dp1310-s6-bk',
  E'dp1310-s7',
  E'dp1310-s9',
  E'dp1311-p2',
  E'dp1311-p2-bk',
  E'dp1311-p2s-bk',
  E'dp1311-p3',
  E'dp1311-p4',
  E'dp1311-p4-bk',
  E'dp1311-p4s-bk',
  E'dp1311-p5',
  E'dp1311-p6',
  E'dp1311-p7',
  E'dp1311-p9',
  E'dp1311-s2',
  E'dp1311-s2s',
  E'dp1311-s3',
  E'dp1311-s3s',
  E'dp1311-s4',
  E'dp1311-s4s',
  E'dp1311-s5',
  E'dp1311-s5-5',
  E'dp1311-s6',
  E'dp1311-s7',
  E'dp1311-s7s-7',
  E'dp1311-s9',
  E'dp1311-s9s',
  E'dp1312-s6-bk-1',
  E'dp1710-p10',
  E'dp1710-p2',
  E'dp1710-p2-bk',
  E'dp1710-p2b-bk',
  E'dp1710-p3',
  E'dp1710-p3b-bk',
  E'dp1710-p4',
  E'dp1710-p4b',
  E'dp1710-p5',
  E'dp1710-p5-a',
  E'dp1710-p6',
  E'dp1710-p7',
  E'dp1710-p7-bk',
  E'dp1710-p9',
  E'dp1710-s10',
  E'dp1710-s2',
  E'dp1710-s3',
  E'dp1710-s4',
  E'dp1710-s4b',
  E'dp1710-s5',
  E'dp1710-s6',
  E'dp1710-s7',
  E'dp1710-s9',
  E'dp1711-p10',
  E'dp1711-p2',
  E'dp1711-p3',
  E'dp1711-p4',
  E'dp1711-p5',
  E'dp1711-p6',
  E'dp1711-p7',
  E'dp1711-p9',
  E'dp1711-s10',
  E'dp1711-s2',
  E'dp1711-s3',
  E'dp1711-s4',
  E'dp1711-s4b',
  E'dp1711-s5',
  E'dp1711-s6',
  E'dp1711-s7',
  E'dp1711-s9',
  E'dp1716-p10',
  E'dp1716-p2',
  E'dp1716-p3',
  E'dp1716-p4',
  E'dp1716-p5',
  E'dp1716-p6',
  E'dp1716-p7',
  E'dp1716-p9',
  E'dp1716-s10',
  E'dp1716-s2',
  E'dp1716-s3',
  E'dp1716-s4',
  E'dp1716-s5',
  E'dp1716-s6',
  E'dp1716-s7',
  E'dp1716-s9',
  E'dp2110-p12',
  E'dp2110-p15',
  E'dp2110-p2',
  E'dp2110-p2-bk',
  E'dp2110-p3',
  E'dp2110-p4',
  E'dp2110-p4-bk',
  E'dp2110-p4-gk',
  E'dp2110-p4s',
  E'dp2110-p5',
  E'dp2110-p5-bk',
  E'dp2110-p5-qk',
  E'dp2110-p5b',
  E'dp2110-p5c',
  E'dp2110-p6',
  E'dp2110-p6-bk',
  E'dp2110-p6b',
  E'dp2110-p6b-bk',
  E'dp2110-p7',
  E'dp2110-p8',
  E'dp2110-p9',
  E'dp2110-s12',
  E'dp2110-s2',
  E'dp2110-s3',
  E'dp2110-s3-bk',
  E'dp2110-s4',
  E'dp2110-s4-bk',
  E'dp2110-s5',
  E'dp2110-s5b',
  E'dp2110-s5c',
  E'dp2110-s7',
  E'dp2110-s7-zt',
  E'dp2110-s8',
  E'dp2110-s9',
  E'dp2111-p12',
  E'dp2111-p2',
  E'dp2111-p3',
  E'dp2111-p4',
  E'dp2111-p5',
  E'dp2111-p5b',
  E'dp2111-p5c',
  E'dp2111-p7',
  E'dp2111-p8',
  E'dp2111-p9',
  E'dp2111-s12',
  E'dp2111-s2',
  E'dp2111-s3',
  E'dp2111-s4',
  E'dp2111-s4-gk',
  E'dp2111-s5',
  E'dp2111-s5-bk',
  E'dp2111-s5b',
  E'dp2111-s5c',
  E'dp2111-s6b',
  E'dp2111-s7',
  E'dp2111-s8',
  E'dp2111-s9',
  E'dp2116-p2',
  E'dp2116-p3',
  E'dp2116-p4',
  E'dp2116-p7',
  E'dp2116-p8',
  E'dp2116-s3',
  E'dp2116-s8',
  E'dp2910-p10',
  E'dp2910-p10b',
  E'dp2910-p12',
  E'dp2910-p16',
  E'dp2910-p17',
  E'dp2910-p2',
  E'dp2910-p20',
  E'dp2910-p20-sr',
  E'dp2910-p24',
  E'dp2910-p26',
  E'dp2910-p3',
  E'dp2910-p35',
  E'dp2910-p4',
  E'dp2910-p4-bk',
  E'dp2910-p5-5-sr',
  E'dp2910-p7',
  E'dp2910-p7-7',
  E'dp2910-p7-8',
  E'dp2910-p8',
  E'dp2910-p8b',
  E'dp2910-p9',
  E'dp2910-s10',
  E'dp2910-s10b',
  E'dp2910-s12',
  E'dp2910-s16',
  E'dp2910-s17',
  E'dp2910-s2',
  E'dp2910-s20',
  E'dp2910-s24',
  E'dp2910-s26',
  E'dp2910-s3',
  E'dp2910-s35',
  E'dp2910-s4',
  E'dp2910-s7',
  E'dp2910-s7-7',
  E'dp2910-s7-8',
  E'dp2910-s8',
  E'dp2910-s9',
  E'dp2911-p10',
  E'dp2911-p10b',
  E'dp2911-p12',
  E'dp2911-p16',
  E'dp2911-p17',
  E'dp2911-p2',
  E'dp2911-p20',
  E'dp2911-p24',
  E'dp2911-p26',
  E'dp2911-p3',
  E'dp2911-p35',
  E'dp2911-p4',
  E'dp2911-p7',
  E'dp2911-p8',
  E'dp2911-p9',
  E'dp2911-s10',
  E'dp2911-s10b',
  E'dp2911-s12',
  E'dp2911-s16',
  E'dp2911-s17',
  E'dp2911-s2',
  E'dp2911-s20',
  E'dp2911-s20-sr',
  E'dp2911-s24',
  E'dp2911-s26',
  E'dp2911-s3',
  E'dp2911-s35',
  E'dp2911-s4',
  E'dp2911-s5-5-sr',
  E'dp2911-s7',
  E'dp2911-s8',
  E'dp2911-s8b',
  E'dp2911-s9',
  E'dp2916-p24',
  E'dp2916-p35',
  E'dp2916-p4',
  E'dp2916-s35',
  E'ds16j10tq',
  E'ds16j2tq',
  E'ds16j3tq',
  E'ds16j4tq',
  E'ds16j5tq',
  E'ds16j7tq',
  E'ds16j9tq',
  E'ds16k10tq',
  E'ds16k2tq',
  E'ds16k3tq',
  E'ds16k4tq',
  E'ds16k5tq',
  E'ds16k7tq',
  E'ds16k9tq',
  E'ds16k9zq',
  E'ds20j12tq',
  E'ds20j15tq',
  E'ds20j2tq',
  E'ds20j3tq',
  E'ds20j4tq',
  E'ds20j4zq',
  E'ds20j5tq',
  E'ds20j6tq',
  E'ds20j6ts',
  E'ds20j7tq',
  E'ds20j8tq',
  E'ds20j9tq',
  E'ds20k12tq',
  E'ds20k15tq',
  E'ds20k2tq',
  E'ds20k3tq',
  E'ds20k4tq',
  E'ds20k4zq',
  E'ds20k5tq',
  E'ds20k6tq',
  E'ds20k6zqb',
  E'ds20k7tq',
  E'ds20k8tq',
  E'ds20k9tq',
  E'ds24j10tq',
  E'ds24j12tq',
  E'ds24j19tq',
  E'ds24j2tq',
  E'ds24j3tq',
  E'ds24j4tq',
  E'ds24j9tq',
  E'ds24k10tq',
  E'ds24k12tq',
  E'ds24k19tq',
  E'ds24k2tq',
  E'ds24k3tq',
  E'ds24k4tq',
  E'ds24k9tq',
  E'ds28j10tq',
  E'ds28j12tq',
  E'ds28j16tq',
  E'ds28j17tq',
  E'ds28j20tq',
  E'ds28j24tq',
  E'ds28j26tq',
  E'ds28j2tq',
  E'ds28j3tq',
  E'ds28j4tq',
  E'ds28j7tq',
  E'ds28j8tq',
  E'ds28j9tq',
  E'ds28k10tq',
  E'ds28k12tq',
  E'ds28k16tq',
  E'ds28k17tq',
  E'ds28k20tq',
  E'ds28k24tq',
  E'ds28k26tq',
  E'ds28k2tq',
  E'ds28k3tq',
  E'ds28k4tq',
  E'ds28k7tq',
  E'ds28k8tq',
  E'ds28k9tq',
  E'df10j210',
  E'df10j211',
  E'df10j310',
  E'df10j410',
  E'df10j510',
  E'df10k210',
  E'df10k211',
  E'df10k311',
  E'df10k411',
  E'df10k511',
  E'df12j210',
  E'df12j211',
  E'df12j310',
  E'df12j311',
  E'df12j410',
  E'df12j410s',
  E'df12j411',
  E'df12j510',
  E'df12j511',
  E'df12j610',
  E'df12j611',
  E'df12j710',
  E'df12j711',
  E'df12j910',
  E'df12j911',
  E'df12k210',
  E'df12k211',
  E'df12k310',
  E'df12k311',
  E'df12k410',
  E'df12k411',
  E'df12k411s',
  E'df12k510',
  E'df12k510s',
  E'df12k511',
  E'df12k610',
  E'df12k611',
  E'df12k710',
  E'df12k711',
  E'df12k910',
  E'df12k911',
  E'df16j1010',
  E'df16j210',
  E'df16j2b10',
  E'df16j310',
  E'df16j3b10',
  E'df16j410',
  E'df16j410-a',
  E'df16j411',
  E'df16j4b10',
  E'df16j510',
  E'df16j710',
  E'df16j910',
  E'df16k1011',
  E'df16k410',
  E'df16k411',
  E'df16k411-a',
  E'df16k4b10',
  E'df16k4b10s',
  E'df16k911',
  E'df20j1210',
  E'df20j1211',
  E'df20j1510',
  E'df20j210',
  E'df20j310',
  E'df20j410',
  E'df20j510',
  E'df20j610',
  E'df20j6b10',
  E'df20j710',
  E'df20j810',
  E'df20j910',
  E'df20k1210',
  E'df20k1211',
  E'df20k1511',
  E'df20k410',
  E'df20k411',
  E'df20k510',
  E'df20k610',
  E'df20k6b11',
  E'df28j1810',
  E'df28j1811',
  E'df28j2410',
  E'df28j410',
  E'df28j411',
  E'df28k1810',
  E'df28k1811',
  E'df28k410',
  E'df28k411',
  E'df8k410',
  E'lp12-p0410-01-001',
  E'lp12-p0810-01-001',
  E'lp16-p0910-03-001'
    ) and id not in (
  'a6a0c216-182b-5b65-a871-8082a917d8d2'::uuid,
  '828b72fc-6f1f-5878-9a3e-4e766c372827'::uuid,
  'abe80b93-3159-5670-a1ef-2d8d073b6641'::uuid,
  '61013dd0-28df-589a-9007-72a867116f1b'::uuid,
  '69025b2a-987b-5cbc-9af9-03b338395b63'::uuid,
  '9e340c94-acc5-5d59-bfd8-916dade3d8de'::uuid,
  'f8c60d92-41f7-5323-9817-b519442e9572'::uuid,
  'c0201847-4742-5f56-852a-e96abdd97806'::uuid,
  'e6f62185-c1e4-5ba4-ba60-87d59af47a37'::uuid,
  '9edf5434-04da-5555-80e4-6b8ad48ad5eb'::uuid,
  '3a4dbdde-2e34-5c2e-a4e2-86ddb0a5bcb7'::uuid,
  '506c9345-6627-57c1-bb56-e8a998869651'::uuid,
  '6ff0e79f-c915-5897-b66c-ec911ce1a388'::uuid,
  '2353cfc8-bf0a-57ea-8e60-9b3417316dc0'::uuid,
  'b16ec57d-9f55-5592-84e7-180d1ace9a54'::uuid,
  '29126509-38ac-5659-a5ea-aac4262173ad'::uuid,
  'a028f694-da52-5c12-ba21-c401e6a58511'::uuid,
  '3f20e477-a6d6-5c12-a44c-5f882128c7b8'::uuid,
  '7f2d0853-dd20-5edc-9225-cecb541f7cd2'::uuid,
  '703d5f1c-2d1b-5426-b8c3-9dd73bd537e9'::uuid,
  'f4c66d15-a102-5ebc-94ff-c5d749d2a39e'::uuid,
  '6895aba2-1bbe-5a69-9b87-3256ed9ffc07'::uuid,
  '9fbc518e-2f82-5e53-b411-9cc1684c0f75'::uuid,
  'fac558fe-2070-5875-bd91-c8282f082787'::uuid,
  '5511fc5d-f28d-5a58-9d62-ab028f4cfccf'::uuid,
  '5f0e432f-f3c6-5944-b266-42dcd36b92cf'::uuid,
  'f39bc15c-281a-59e5-9aa6-4a35e09bf4cd'::uuid,
  'faf22a01-6929-58a2-918b-9f72418717b6'::uuid,
  '1ae31820-46eb-59e8-9859-45a673ec96bc'::uuid,
  '7234ab90-ef0a-5193-868a-9ea13850925a'::uuid,
  '6858c586-4f24-57e0-a7ed-0bf1715b46f6'::uuid,
  '52fd9af0-7618-51f1-a471-9291f7ce7049'::uuid,
  'baf2aca5-5571-5d10-8139-9879da17d22f'::uuid,
  'bf1f01c6-5288-5f80-8d41-77700ca4b299'::uuid,
  '71920e75-5e6a-5e7f-a099-6b93a4d334cd'::uuid,
  'e8a34e9f-2d70-5c33-90eb-914429debce6'::uuid,
  '83bda432-067e-5f9b-ba37-c8c58e5564fe'::uuid,
  '24260947-73f5-505a-9fa6-64c0182e0098'::uuid,
  'c9d7e76b-f335-5e76-a5d8-1bdac4844ff2'::uuid,
  'a1b0356d-ed34-5fd8-939a-c15c4e3075c1'::uuid,
  'e1629770-0a93-5a77-8811-93621920cbf1'::uuid,
  '9e2b84db-91b2-5043-9fc5-ae0c45ef8e1d'::uuid,
  'ee06b725-ef49-524f-9518-9af95696d668'::uuid,
  'b20f43b2-2b02-52fb-bd8a-f3ed8f708c16'::uuid,
  'dd966085-e93f-5679-b56f-a3498ac1cf5d'::uuid,
  '23fbf8d8-6ac8-59a0-b55a-507b6e9e803e'::uuid,
  '9048e852-2736-514b-a564-0844bb051834'::uuid,
  '259a24d4-6343-5a83-9470-3b566066b369'::uuid,
  'bca5afe3-9081-58e6-9ac0-fa949a67047e'::uuid,
  '9c18a232-5e87-5377-8cc1-b29cda53c5d1'::uuid,
  '3be9231c-52f8-5ad7-ae79-0334b4651514'::uuid,
  '2cb3e783-8a3c-5e7e-8637-d74553f7c2e8'::uuid,
  '77102d03-c571-533a-9999-f8b6ce9fc311'::uuid,
  'c69811a3-efb2-5e90-aef4-57dedd74965e'::uuid,
  '47ba2cc1-f95a-5cdc-b781-eb01bc406ffe'::uuid,
  '6fb3efaf-6a16-5169-94a8-bc7d290b949b'::uuid,
  '83625db4-8c9b-546d-b258-d868c080e9d9'::uuid,
  '06986bd4-5dcf-5643-aef3-78daec8b658b'::uuid,
  '75b3eb5c-d092-5250-a078-739e104a859e'::uuid,
  '89c53c4d-c67f-551b-b25e-25f519c19b2a'::uuid,
  '6ab5234a-cc8d-5cd0-9fbd-6356e5abd60d'::uuid,
  'aceaf7c6-c9ca-59b2-901b-5e6d19a31bc0'::uuid,
  'ca3b1726-3e5f-508c-a5af-8e3166df9137'::uuid,
  '5abd2dfe-351e-5763-8f4d-18fc489b4c08'::uuid,
  'b47797f3-3d9f-5b4c-ab38-a03b460fd134'::uuid,
  '529ec0c0-7b2a-5cfa-bbc8-6c92647e7633'::uuid,
  'b1b8f906-3c4b-5cc5-a9ec-3c9490174c2d'::uuid,
  'edb85abe-3809-52a4-858f-c7bd97379f19'::uuid,
  'a60cb6ba-b8c3-5751-b66d-8e4a559ea092'::uuid,
  '4f098bc4-416a-5ffb-9063-985b994b51d1'::uuid,
  '0c421d20-c611-5434-a625-d462a955f48a'::uuid,
  '9fd7ecdd-b977-5993-90cc-5024c146fdf9'::uuid,
  'e3ce59dd-9248-5587-9ebd-26fa5c84003c'::uuid,
  'f13909c8-f8ba-5a66-b397-abcf4fa03b31'::uuid,
  '96bcda59-c8d1-59e2-8e8b-af33146ae5d8'::uuid,
  'ce504d51-e9e9-5128-bc61-b5a4eaec22e1'::uuid,
  'a03da6de-b53e-529f-a9c0-b88d2bd7675d'::uuid,
  '11c469d9-5f56-5033-8d68-cdf6740484d9'::uuid,
  '79d81a06-99fd-5ea3-aa67-c8fd1790c4f3'::uuid,
  '5552eca1-b597-513e-86fa-b9fb4584dd93'::uuid,
  '118f5bd3-32f0-5bb9-865a-56bbba286c16'::uuid,
  '98ae3451-dda0-59bc-b1b8-00f3794c2ef7'::uuid,
  '3970a60e-083c-5695-a629-46164dc572b9'::uuid,
  '5bad0248-0114-5162-9f4e-bac45d85e5a8'::uuid,
  '64735c39-70c3-584a-ba6e-5d758ec11bb9'::uuid,
  '8672ddfe-3738-5670-8e87-fab6d6390673'::uuid,
  '6f5b75ba-c797-5558-9989-97f833a4bea1'::uuid,
  'aae668e4-7566-5719-b351-8defad3a1f16'::uuid,
  '2e0f9d12-edec-5cb0-80f8-af1da85f2913'::uuid,
  'd91c1887-2490-5d52-8dd2-b9986fcf2834'::uuid,
  '1593508f-880e-5ef7-9597-73724ce314ac'::uuid,
  'b707af2c-a94e-5866-b9ab-d56c3feec8ad'::uuid,
  '1ec22af0-72cb-5f8a-bbbf-30eba7b1f92e'::uuid,
  '97755d0e-dfc7-530f-9ff0-6d97399dd2a3'::uuid,
  '26eafdf1-aaae-504f-8f1a-9562a4e46533'::uuid,
  'c4492b35-24cf-5325-a9ed-5bd6f3e63602'::uuid,
  'ea8efc95-b849-58d1-804e-c32fe285bcda'::uuid,
  '5ef9d4de-ab02-59bc-bdd5-0b39380ce75f'::uuid,
  '81ab0ccb-821a-58d7-be2a-2bb222e38a1a'::uuid,
  '2311223d-ffec-5517-8860-ea3d5ba8782c'::uuid,
  '1e74dba6-d567-5072-9ef7-5069fc3925f5'::uuid,
  '65d33541-8e6b-5252-94b2-5bbdc7de277f'::uuid,
  '7a1edd7e-e2b3-55c9-9a96-6cb36f568777'::uuid,
  'caf4d627-d163-596a-b708-1dd00569d39e'::uuid,
  '1b6ae5cd-7848-5408-aab2-851433ba78ee'::uuid,
  '209f6601-2463-5355-916b-27ad1a93fa35'::uuid,
  '1baf68f0-e71a-5985-ba6b-f9a912dd2071'::uuid,
  '8e29e531-ad5e-5f1b-a57b-cc058a48cd12'::uuid,
  '37373a89-8870-5e02-8d7a-5805807abab4'::uuid,
  '315b7031-1537-59be-957e-6c62c82f667e'::uuid,
  'd51acab3-ee39-5170-8828-d8289fcb8a56'::uuid,
  'ff8ee84a-d154-5bc1-bf9c-87add82e8415'::uuid,
  '5179d91b-5181-5229-90f9-9a84cfc6dc39'::uuid,
  'ea714539-0628-5710-8eb7-e21cbfa32110'::uuid,
  'dedfdf5f-0cba-5697-85d4-b077177ffec9'::uuid,
  '05e81dce-4c49-5eca-9483-be721d78cfcf'::uuid,
  '1487c516-446d-5be7-94de-4480bb2b186e'::uuid,
  'b91f8fef-61cc-5932-acb1-20397450fa1f'::uuid,
  'cd7ac7f7-ed4b-5b94-82d2-93a35b759ecb'::uuid,
  '11e9fa3f-11fc-58d8-a5f1-586e22b096cf'::uuid,
  'ccf0e8ac-cc63-5038-8b1c-a172e14ca3a1'::uuid,
  '0b76397f-8e67-5617-b71b-b983331d8631'::uuid,
  'c5104a9e-5590-5bf3-a7bd-273b4b22cfc8'::uuid,
  'f57a6510-0b47-5622-90f3-d20a54658bd7'::uuid,
  '7b353912-fed4-572e-b968-871cc508dbd6'::uuid,
  '67091c18-1c8c-599c-ace3-247dab440ee8'::uuid,
  'f8b8ab4d-37f8-575f-bc6a-d31f7bdce62b'::uuid,
  'eff040e7-938d-5f5d-984b-72f08f6f8bd4'::uuid,
  '283248c1-1413-5e43-95d1-ad2f4d8fea48'::uuid,
  '82a157e9-1262-5da9-abd2-3a3bdcf45b6d'::uuid,
  '5f51aca4-7434-5bf0-96b9-e024f6494a51'::uuid,
  '322be58b-76e3-5757-a426-3b8b0803c05f'::uuid,
  '04e74089-a80f-54cb-bd39-52dec2f5b5be'::uuid,
  '8e9fe4ab-b38a-5b12-b0f9-64625b353eaa'::uuid,
  'b053f239-13d2-51b4-a95e-6fc0ce7c9fb6'::uuid,
  '91e5ec89-543a-5990-b2be-f4d4364aeaff'::uuid,
  'ed3c276f-d974-5f2d-bdd6-489e437b5859'::uuid,
  '21d94258-0583-53b4-b668-2217bf83d93f'::uuid,
  '7d477e81-9488-58e1-a172-ca163dce0cde'::uuid,
  'c49bb307-9be4-51ae-b686-43ad9cd23a88'::uuid,
  '844fad11-b7dc-5160-964e-6419b8e53c92'::uuid,
  '9be86f7b-b041-59f7-854b-e190ffc17ee5'::uuid,
  '2a4ec61f-0f35-5e5e-97b2-757194750e04'::uuid,
  '2bd59b39-ac57-5705-960a-3ad277587bfc'::uuid,
  'ba588f64-1a5f-5fb2-a6a3-5274359a3c74'::uuid,
  '379818af-2a8b-5bed-be17-d693c1677cc9'::uuid,
  '2e0337a7-7351-593d-8cd9-6d1084a3b47d'::uuid,
  '921352a0-d36a-586a-a80d-ba4fdd47ecbf'::uuid,
  '98a74a3b-db64-570f-8da6-512a7b99e544'::uuid,
  '6da53087-810b-5b4f-9b7e-ca3f0b14f597'::uuid,
  '5680c79f-9468-5f44-8d49-b6e24dac4c7e'::uuid,
  'c6d2d0b9-520b-5a75-bdca-ba3c7ec32c1c'::uuid,
  '4c2322a0-fb2a-57b7-a6bc-c549453f9385'::uuid,
  '85a32c83-a408-526b-98d9-4f10723e1375'::uuid,
  '880f01ed-d669-5d1e-8407-d567bd8e300c'::uuid,
  'f01446d8-011d-5c2f-a105-f7b5487ff423'::uuid,
  '4dbb23dc-4cf3-565a-84f0-51f16a3dd43a'::uuid,
  'd2fd08dd-5f96-5d27-b0eb-d4f6073356ed'::uuid,
  '57d95f66-434c-574a-8408-78788f97e10b'::uuid,
  'df85a93f-9013-572e-9563-ca733aed21c0'::uuid,
  '4a4a54e3-f129-5db8-b39e-88abf0767019'::uuid,
  'eaf8c299-8f44-50da-bc26-5ab19f0350b6'::uuid,
  'd41697f3-b581-5847-bd45-56f7ee571947'::uuid,
  '75e4b13e-6678-5ee7-b092-28a687f5f819'::uuid,
  '4b7f2173-6702-5b3e-ade2-33af5c35700a'::uuid,
  '1863f035-da86-570d-94b7-1c253ad2124a'::uuid,
  '769da56a-081a-50d4-86d8-1ddf754ac3d7'::uuid,
  '0ce82ba7-50b3-57d5-91eb-e31931bf795e'::uuid,
  '4c2d9bd8-22c0-5bfa-bc14-551e27a91668'::uuid,
  '21ddf67f-402b-5c76-873b-cacd3b764d55'::uuid,
  '30732238-f6c7-5cb6-a85c-1edbbfe3b5ac'::uuid,
  'e29ad27e-995f-5398-bde9-e6404c97ab75'::uuid,
  '8bf3fec4-de2e-55aa-b38a-36ac9ee12c0a'::uuid,
  '123f310f-2e7e-5357-b619-6db43ba7c53f'::uuid,
  'f3bf36f1-c106-5500-86ca-b2dad82c6f95'::uuid,
  '1ebc6e2c-bbb3-5325-80b8-64f163455471'::uuid,
  'fd7f8c02-b510-533a-9fc6-d5626cc27fe1'::uuid,
  'b6d13cb9-993a-5b1f-98e5-ad31dd9f3281'::uuid,
  'f2894473-3a33-5523-9641-e59ef326c578'::uuid,
  '1db5fee5-0ac4-5ca0-b70c-c90b51e77c0e'::uuid,
  '526ef0e6-1d40-54dc-8a08-c13aa0eb5256'::uuid,
  'e87c48b5-4a0e-5797-9e13-b4d094f13f52'::uuid,
  '3a2e901c-a887-58d7-b839-a58b16db681a'::uuid,
  '1a1d0a8c-e3d6-50c9-a91c-b8411aa618f3'::uuid,
  '453a0b84-2568-5661-a068-7f988a359cd3'::uuid,
  'effb52dd-12ab-5705-a667-8d9d47c26f88'::uuid,
  '937a1b84-0995-55ce-9d33-304c161a0e62'::uuid,
  'c806d6a7-a172-50b8-b2d5-371d8ad459b3'::uuid,
  'ed8a57b6-8b91-5f76-ae1e-b4ebf90331e5'::uuid,
  'bb5b3f84-7853-5474-88bd-aab3f4511963'::uuid,
  'ad25ba32-fdca-5c45-a75f-185f8c407f70'::uuid,
  '0472d0b0-f6b6-5d04-9f9b-9bfa613bbca0'::uuid,
  'dd09ab00-6faf-582b-ace8-df9cf226b3aa'::uuid,
  'd851ca71-e108-5246-adae-14769fb964f1'::uuid,
  'dec3f7bd-2af0-54b5-a09a-146f8af18ead'::uuid,
  '843bd1ac-8d8e-5d07-abf8-c2b79ba1202b'::uuid,
  '74b7d174-cc4a-580a-9c28-d14c639be8d2'::uuid,
  '3195d98a-6717-5d4b-aa94-d53a5692202e'::uuid,
  '46d45d5c-8c46-5025-a57c-3b000c5063fb'::uuid,
  '30d11477-ff9d-571d-b806-dee43f5464fc'::uuid,
  'b35a3264-bd4d-51ae-b9a3-3a3c44817c09'::uuid,
  '3f090b67-41e3-5ad6-8a5a-d0b61ca0a667'::uuid,
  '6a3c8425-f625-5eaf-b039-ca81f4ef544c'::uuid,
  '12ec459f-6775-51ce-a899-0bad2e87cc41'::uuid,
  'c6747ad0-8081-5f8a-8c97-2bab784e8436'::uuid,
  '5c104c5a-b98d-5cf1-9ad2-4b0db5fd0f99'::uuid,
  'dd4bfa78-b512-5e73-84ca-99aec88916c3'::uuid,
  '6b5615de-75ae-5f01-a29f-3828528b413b'::uuid,
  '3eaa5e40-99ff-5d1e-b31d-a11e740d4592'::uuid,
  '37f47d98-8808-504c-95a1-c93e5db43a7d'::uuid,
  'a2d4fec4-a714-572b-8684-2558ca35121d'::uuid,
  '0250dfb7-e93d-578d-84c6-9e40aedfffdb'::uuid,
  '9fbc376a-b658-5ed3-8515-647495734730'::uuid,
  '3e3f4d07-fcbc-5673-8ddf-af00c77250d2'::uuid,
  'b249be20-0537-51e2-a4c1-d0f7492e3c21'::uuid,
  'ab52f1a6-7a04-57cd-b399-238af2be8acf'::uuid,
  'a5abaf9b-3639-5d57-b09f-820269e5db1e'::uuid,
  '40ade627-212e-5c50-9447-d391f988bead'::uuid,
  'cc4e95ba-72e3-594f-b616-50f8922d447b'::uuid,
  'd1b90a29-d85a-5981-8bac-94f5d5ffac53'::uuid,
  '756ae89f-e393-5e9f-b369-a6266aea9fa0'::uuid,
  '3c1efbd3-f23c-53c4-ac44-1b959ee01e76'::uuid,
  '4ec8d0ff-e9c7-5fe0-a8f4-8d42a45b4bcf'::uuid,
  '63c7b707-b732-52ba-aecc-44e4b5527db6'::uuid,
  '231d85ea-4951-5c7e-b02b-f1e975f28e2f'::uuid,
  '3d892935-734c-53fd-9922-5ce548106f54'::uuid,
  '6192fea8-f602-5375-9758-85b46709d568'::uuid,
  '69a48ac4-8eeb-54e7-a50f-3b9b69b05bcc'::uuid,
  '8a65e54b-f719-56d8-9d97-8ea6d8447ec6'::uuid,
  'c73ea0a3-8923-5dc4-9bee-aa0d487eb8e9'::uuid,
  '51068b05-9cd9-563f-9f82-9b16858d4f3a'::uuid,
  'a99f5825-69a2-5fa7-b811-7c6eb981f585'::uuid,
  '0ba09f16-41a2-560b-9d0f-62e6aa25e578'::uuid,
  '13dd1702-8a17-58a5-8a4b-b66fec6655b6'::uuid,
  '7f483000-8f1e-50df-a53e-0268ba410678'::uuid,
  '9b5a7df0-40c1-57db-97eb-650cf926359a'::uuid,
  'abf2ec49-f427-5df1-9cef-654b5daa8c42'::uuid,
  'd394d997-5345-5405-a708-221757c3a617'::uuid,
  'e899f1e8-8c9f-53e4-ab1e-0c2fbc908160'::uuid,
  'a5590e79-7726-5eeb-bfbb-1f350e247da3'::uuid,
  'f04dae5b-7dde-5970-ac43-aab5d0c037a0'::uuid,
  '2eb4e97d-2f65-5074-a44a-36cb61b7e2d0'::uuid,
  '2910cc12-333d-5891-8198-88ca1a951dbd'::uuid,
  '8ac0b31a-bffb-528b-80de-d0c0ffb01119'::uuid,
  '943310a2-7240-519f-a932-fbd82efbce46'::uuid,
  'ace166ce-921f-533c-983c-a1b7cdcd6a86'::uuid,
  '7b09229c-755e-527b-a726-6cb4312b53c6'::uuid,
  '9aa63ac2-1b1f-58d4-8eab-4e0875647742'::uuid,
  'b077caea-9f7e-520f-9ed2-a9a0eea6940f'::uuid,
  'e3b29cdc-4b2c-5ef6-9b78-73705296855e'::uuid,
  '405d24de-e4e6-5b08-a4f8-67b396bbfb72'::uuid,
  '47234102-5332-5f64-8c2a-a92e962e32c8'::uuid,
  '97d1e5f6-a7ab-52fc-bce4-89fe2085256f'::uuid,
  '92df23f6-c0c2-5020-8f8a-acc305248a11'::uuid,
  '04751a33-3362-5cf7-896c-c9722ba47dfa'::uuid,
  'e78f1149-3823-51b4-b5f6-72feb99f25f4'::uuid,
  'd993321c-776c-5475-90aa-b9602c68741b'::uuid,
  'a1ff355c-a671-5249-b079-29d9fb027153'::uuid,
  'cd71541c-4325-5dae-a52f-666092fc0d85'::uuid,
  '892b99ce-2e75-5323-8424-1e692b4d99a1'::uuid,
  '3db163de-7c00-545a-811e-3765675634c4'::uuid,
  '5c735564-ace2-59b5-b0d2-67bc5a3c8e00'::uuid,
  '25bdba5e-791e-5b6b-84d2-ef1ff29cb33b'::uuid,
  '148f5828-3f64-517e-81e0-24683e6fa57f'::uuid,
  'cd1a22f2-fe40-53cc-be4f-0ebc04cbb39f'::uuid,
  '6671c7ee-5fc7-5939-849f-5bc03e123ff8'::uuid,
  '338df1c5-6ac9-5c3a-9b0b-489cd16efeaa'::uuid,
  '92ead67a-3644-5d6c-ae3f-e38e6c23c71d'::uuid,
  'bdcf0a57-6d50-538a-80a7-f8914b77e529'::uuid,
  '24430ed0-5a10-5519-8aaa-94f9ec0a95db'::uuid,
  '65536d82-47e7-5bb7-92c1-0966471f83b8'::uuid,
  'b24c001f-e444-5bf0-afe0-a20ae90698f0'::uuid,
  '92996fec-bdb7-543a-a741-c5d4eceedd51'::uuid,
  '0c5de795-0580-5578-9094-46b37e5bb3d4'::uuid,
  '1e5fb2ba-4f62-5184-a782-64642b5a4f84'::uuid,
  'd6395c46-7a5a-5a28-a36e-621a7d184d78'::uuid,
  'bdc50718-6593-5d83-8ba4-fa13fb2f8697'::uuid,
  '557a2aa9-cb61-5f34-9260-40248142102c'::uuid,
  '151afe5c-3bcc-5c46-8680-66577878aa8f'::uuid,
  '9e76e5e5-cb44-53e8-be92-d5d6d9847108'::uuid,
  '7f8550b8-5152-5663-be4a-7238f67a53a4'::uuid,
  'b1ea856c-d7be-5b86-9a90-36f715b4b5e6'::uuid,
  '5c8d9f22-043f-5c2a-bc2a-5e17c270e320'::uuid,
  'a487071e-87ac-531c-b5bc-84e1cc5ea979'::uuid,
  '302d6d31-0565-5f00-b596-d80014e97370'::uuid,
  '6ef36125-134d-5168-918d-8c4fac362e0e'::uuid,
  'dffc8038-662a-5a6a-8d91-915d25826f64'::uuid,
  '66fbe098-3cd7-52b5-bb7e-1b1e526da5f1'::uuid,
  '840394ca-ff96-54e1-86df-c80a2dcb8190'::uuid,
  '20eb6a12-7dca-5f8f-aa44-f54bfad08f40'::uuid,
  'a0ac9ce4-b886-5f59-a604-7991f1766e17'::uuid,
  'e9df1047-7d6e-5b2d-baa3-c41d94587030'::uuid,
  '5362e9db-1a05-51d0-8a1b-eee9c1497d44'::uuid,
  '51349ac9-0836-5d3f-accd-13f2f5f26f90'::uuid,
  'e344e410-664c-58f8-a818-2849c2ff6b5c'::uuid,
  '582f622a-706c-52ca-a330-74ded935286e'::uuid,
  '6c0426ff-dee8-5b05-b8a1-bebe2120de36'::uuid,
  'e2a1e134-c75d-5109-bf55-9772870f6317'::uuid,
  'abfc1bcf-0b81-504c-8cd5-bf2f97a6f283'::uuid,
  '4d28df1f-6cce-51aa-ba3f-ac35186fc603'::uuid,
  '317f6964-188d-5fde-80fa-705edc29859a'::uuid,
  '81cf803f-676d-5599-b953-91dc0b20e3d4'::uuid,
  '98bf174a-f638-54c7-8d1b-51626ac20c47'::uuid,
  '5bcecf09-2fa1-5ec9-a92e-e06d77895bef'::uuid,
  '79bebdb3-79c0-50f6-bb0c-398810cf69ac'::uuid,
  '8a7ee65d-c603-5b86-b99c-1447a1d3fbb6'::uuid,
  'adeb0938-bacc-55c1-86dd-3b2cbbb761bc'::uuid,
  'fd19fb72-c2d4-5072-9a1a-1286e530db83'::uuid,
  '478df8b1-7942-57ee-8a2d-0def03b9ce80'::uuid,
  '7eb1fce7-d640-50c2-8106-a3bb231f86b3'::uuid,
  'ca75499f-176c-520d-adfe-1e083f696b9e'::uuid,
  'c2b43f96-2f8d-56b4-b4a1-5e40e474c169'::uuid,
  '1f0e48f2-9d66-5268-b298-a423445cccfd'::uuid,
  '7f160d2c-4c33-5c75-aeb5-08123e5dc077'::uuid,
  '11abdf6a-16b7-5872-8930-48f5682a1156'::uuid,
  'f826839d-9caf-55af-addb-92b95d58dc20'::uuid,
  '49f11cd6-91e8-5c83-9812-9616f453f79c'::uuid,
  '0669a419-ee6a-5d53-a23a-fc8c9cbe3546'::uuid,
  'f098c550-e6c1-5bbd-8734-402fa6dccdb0'::uuid,
  '60f6bfe6-b607-5695-b275-58cfc354bbbb'::uuid,
  'c5dc80cd-c585-5204-9cbd-92af66b1a1f0'::uuid,
  'f7e8ace5-d88f-5a3b-b84d-1910d888a382'::uuid,
  'aacb7917-4ddf-5b32-8790-2ee37d5be45b'::uuid,
  'a4fcf99c-cd8f-582d-a4b6-7b773ebb7c86'::uuid,
  '435fd017-c88f-5c69-888c-595d12fd7878'::uuid,
  '6258db46-0d8f-5d41-969d-cce3aec3e976'::uuid,
  '04ba19ce-8c5e-5953-b2a9-cf1e2b7a7c80'::uuid,
  'ac92e3e4-d06c-51c7-ad78-c4e213e2432b'::uuid,
  'beb070d9-f62c-5134-8334-191bf379f9d0'::uuid,
  '7603640b-9e83-56ff-b898-53b4fefbae65'::uuid,
  'ad79458a-b948-583a-b107-fef27488c7b2'::uuid,
  '6e0dbef6-d86e-5d4d-a638-e9775304d632'::uuid,
  '6ade9778-6037-58f1-bcec-dd29ae6ccc8d'::uuid,
  'f6c5c31f-305a-52d1-bc7b-0566e23769c0'::uuid,
  'a8b129ff-676d-5985-b76c-89301c4fffe6'::uuid,
  'c936e5bb-e140-5eac-b3f7-9e78987d7853'::uuid,
  'c99390bc-43ef-595c-974f-08bd9ff31ca7'::uuid,
  'e1187eaa-da3f-5952-9acf-0b0137b7618e'::uuid,
  'ff086b30-6d47-52f9-aa8b-1f149e6b6580'::uuid,
  '58430d7a-3d7c-5a54-9d70-32c63fa3ee94'::uuid,
  '856f6cd6-5363-50e6-8fb3-00c5043f458a'::uuid,
  '3c9fcc76-0d91-5311-8380-572d3c966e0a'::uuid,
  '0f081dbe-7d79-534e-8810-6904f0b33cba'::uuid,
  '4388bc81-f96f-5355-a09f-ed99aff0a99c'::uuid,
  '45544cc3-5e41-5b2d-adb0-3ba7a7a10301'::uuid,
  '6f561ef8-4fb9-5036-850e-4ce9123c2a2b'::uuid,
  'dbdaff09-f107-567e-b523-30ef19bb948c'::uuid,
  '0704346f-ff79-50e2-8dcc-d210ef3b152e'::uuid,
  'f3ab2718-4a59-52cd-8bac-e90f68ba0982'::uuid,
  '4eeec497-6f72-59f2-bab2-7fb9b498b9ae'::uuid,
  '0c14fc9c-2e4f-5e55-ad48-b06652998129'::uuid,
  '6df53d2f-ffa3-522f-b3b9-7b9cead5734c'::uuid,
  'a7a8512b-84de-5bda-a2a2-d800b2e469ac'::uuid,
  '222359dd-6b72-575a-9e7a-bb63664c634a'::uuid,
  'bd0af31d-74ff-5a70-8b23-8bf66003e4e9'::uuid,
  'b0a78f95-b2c1-5bb5-951b-82c94bfeac23'::uuid,
  '45412e07-a94d-5cac-9cdd-ce86c7744199'::uuid,
  'c87d73b6-91bd-563a-b80a-06b12e730ced'::uuid,
  '7964fe2a-daec-55d9-a182-f7b64c004b99'::uuid,
  '2004617d-5415-5e90-b93f-9947495a50d1'::uuid,
  '324e2f5f-f651-5b35-a59d-88bc2ca0f0ad'::uuid,
  'acd14eb6-102e-5f80-8947-531de7e70bbd'::uuid,
  'cad2f61d-0b82-5746-9b45-563550c58d75'::uuid,
  '5e915713-3956-501b-9aab-ae2fbde181c8'::uuid,
  'c50fc269-ceba-5b66-bfb3-318a6008b079'::uuid,
  '6feaec0a-ef65-5c2f-ad70-f5254f61ecf6'::uuid,
  '038ae631-427a-5420-90cf-fb9834f391e8'::uuid,
  '5e80240c-9807-5097-ac32-338fc9935317'::uuid,
  '7e7f7450-9fb8-5f24-8835-828a8d902653'::uuid,
  '17ceaedf-d38e-5152-b908-6ceb260fe2cb'::uuid,
  '6e285d1a-6e8a-5843-b40c-b94212d22116'::uuid,
  'f09235e8-4aca-53af-8225-aeaf62396769'::uuid,
  '4865b99f-aee1-531b-a633-273ac38fd308'::uuid,
  '5793ee87-3c36-5916-8734-1020990e1c8e'::uuid,
  '0308fdbe-1768-5d05-8c1d-87ca8e421564'::uuid,
  '0544bb80-d26d-5cda-bd12-b1365050246d'::uuid,
  '36616595-4872-5e52-8e36-45bf14a37ff7'::uuid,
  'e5513eea-3f8c-5e45-a463-81dd908d571b'::uuid,
  '5a7dd5ed-1bb4-54d1-8cec-1579903adff6'::uuid,
  'b20194e3-bacd-5f96-8e4c-a6ee9c0c5653'::uuid,
  '928a2b80-afd3-581f-875e-1f8fafca92d1'::uuid,
  'b9401abf-5cea-5f22-b312-35e2259c88cd'::uuid,
  'ceb74afe-356a-55d7-97f7-24cbf9acdf7b'::uuid,
  'ea038685-6b52-5c40-8404-9b44bf001b5f'::uuid,
  '49a0e275-bffb-5ba2-bdc4-c5b008b1a11c'::uuid,
  '85c6f0dc-81cb-57a4-9ee2-9d3284ec1630'::uuid,
  'd234fe96-79e1-5c36-bb08-bb859409f1a3'::uuid,
  'ce1148a8-e89a-5cc3-8025-245553cc4a09'::uuid,
  '225b40d7-badf-524b-97b9-9a06f71bbc5c'::uuid,
  '183e2b0a-8395-56a4-b87c-c81bc68559d3'::uuid,
  '2ae37adb-85c6-5141-9daf-d3609369d580'::uuid,
  '5bd84912-75de-516a-858f-a1ae6ac2cfbe'::uuid,
  'e04b5c11-e72a-53e3-9b44-86aed286bd1c'::uuid,
  'aa36737e-5cb7-532e-a63c-0f1a3f048a34'::uuid,
  '2c6cd58c-8788-5c33-b4be-7574b7a02b86'::uuid,
  'ceca3faa-f4df-5f16-8644-fc564bb2624e'::uuid,
  '21ef8dbb-1eff-5176-bb4d-466fc95109de'::uuid,
  'bc6f78e9-e7fe-5454-932b-d1856edbdf1f'::uuid,
  '5ce94bef-a967-5447-9ec0-548051044229'::uuid,
  'e802e19f-6eea-5792-9192-d8f3895b0efd'::uuid,
  'a5c1527d-7399-5e37-9f7e-262a23e27104'::uuid,
  'fb28f2a5-8137-5071-baf7-b1466158a8b1'::uuid,
  '21805b53-9d95-531f-ae2a-75f1517e5eae'::uuid,
  '9b4f0044-e497-5fd7-887b-d45fb53a19c1'::uuid,
  '47784edc-fa6a-5df1-be87-cc0c16f0ac48'::uuid,
  '86dc0a88-8790-5b45-b123-1338a0033962'::uuid,
  '41bbd899-b987-527c-987c-c17e059b5729'::uuid,
  'a14334ab-018d-527a-8715-63a332eeb071'::uuid,
  '543bf93d-dd3b-5071-9050-76ca07f1da9f'::uuid,
  'df86df7e-1359-575d-aeec-c69d5b939b02'::uuid,
  'a769557d-17e8-5c4c-a195-0f8e1c257e90'::uuid,
  '511b4f63-d063-52bc-8a54-21bfcae9c21e'::uuid,
  '046dd8c3-c7b9-55a8-86ae-6112e8c28407'::uuid,
  'c692212d-edbb-5954-8954-b15dc508673e'::uuid,
  'eb657b15-9eeb-502b-a6fb-c79661d65a34'::uuid,
  '85dd81a0-4514-535f-955a-684eefa81342'::uuid,
  '11598c0d-e13d-55a2-bb7b-bdce94960116'::uuid,
  '79f444a7-e844-5b1e-95f1-af5a1521c9fb'::uuid,
  '8f6026a9-091c-580c-80b6-aea682647218'::uuid,
  'a4e2f639-1602-5703-a2b4-7e3cba8190d9'::uuid,
  'dd782b2b-2a91-5af7-990d-b6ecac5fa1a0'::uuid,
  '94a1c652-1c24-53d9-b5a3-a8def81d5acc'::uuid,
  'ca5a3e48-3dfd-5867-aa31-1a232ee85d96'::uuid,
  'dd9b74f9-55a9-5b34-b45d-1434489e326e'::uuid,
  'f2e45198-b872-5f8f-89b8-41a83295d331'::uuid,
  'dac12315-a712-5219-8f5a-ed16ac78900a'::uuid,
  '0b01a3fc-91c9-5bcd-ba3c-e1384546addb'::uuid,
  '2ab53d87-15bc-5b96-a7de-9268ce1b6239'::uuid,
  'd18249c9-69d0-5534-8f7e-fdc9ddab9cc7'::uuid,
  '92a5b766-d398-54ab-a5f8-f5cc5cbff1c4'::uuid,
  '3167cc63-726c-59c7-8f4c-98e8de166daa'::uuid,
  'c569f9ae-4e3a-5e6e-b106-38393e23d3cb'::uuid,
  'c2b9cd81-3d13-55d2-9c89-54944b6c0ee6'::uuid,
  'c5482148-aa9e-5768-93b9-0d5d4879427e'::uuid,
  'a1b96dbd-b1f3-54e2-b069-c3652b675463'::uuid,
  'f86a982d-f3cd-5f5c-9602-88031ad6c86b'::uuid,
  '4df28b0e-a911-55e8-940a-ebb9171a041f'::uuid,
  '319861d9-7122-546e-9959-523d55ff8bc1'::uuid
    )
  ) then
    raise exception 'An import code already belongs to a different catalog item';
  end if;
end;
$validate_batch$;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a6a0c216-182b-5b65-a871-8082a917d8d2'::uuid, 'connector', E'dp1110-p2', E'DP11系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1110/P2', '圆形连接器', E'DP1110/PX', null, '{}'::jsonb, 5000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1110/P2","DP11",2,"male"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-p2' and c.id = 'a6a0c216-182b-5b65-a871-8082a917d8d2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('828b72fc-6f1f-5878-9a3e-4e766c372827'::uuid, 'connector', E'dp1110-p3', E'DP11系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1110/P3', '圆形连接器', E'DP1110/PX', null, '{}'::jsonb, 5010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1110/P3","DP11",3,"male"]', 0, '元/个', 3.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-p3' and c.id = '828b72fc-6f1f-5878-9a3e-4e766c372827'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('abe80b93-3159-5670-a1ef-2d8d073b6641'::uuid, 'connector', E'dp1110-p4', E'DP11系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1110/P4', '圆形连接器', E'DP1110/PX', null, '{}'::jsonb, 5020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":4,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1110/P4","DP11",4,"male"]', 0, '元/个', 3.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-p4' and c.id = 'abe80b93-3159-5670-a1ef-2d8d073b6641'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('61013dd0-28df-589a-9007-72a867116f1b'::uuid, 'connector', E'dp1110-p5', E'DP11系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1110/P5', '圆形连接器', E'DP1110/PX', null, '{}'::jsonb, 5030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1110/P5","DP11",5,"male"]', 0, '元/个', 3.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-p5' and c.id = '61013dd0-28df-589a-9007-72a867116f1b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('69025b2a-987b-5cbc-9af9-03b338395b63'::uuid, 'connector', E'dp1110-s2', E'DP11系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1110/S2', '圆形连接器', E'DP1110/SX', null, '{}'::jsonb, 5040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1110/S2","DP11",2,"female"]', 0, '元/个', 3.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-s2' and c.id = '69025b2a-987b-5cbc-9af9-03b338395b63'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9e340c94-acc5-5d59-bfd8-916dade3d8de'::uuid, 'connector', E'dp1110-s3', E'DP11系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1110/S3', '圆形连接器', E'DP1110/SX', null, '{}'::jsonb, 5050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1110/S3","DP11",3,"female"]', 0, '元/个', 3.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-s3' and c.id = '9e340c94-acc5-5d59-bfd8-916dade3d8de'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f8c60d92-41f7-5323-9817-b519442e9572'::uuid, 'connector', E'dp1110-s4', E'DP11系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1110/S4', '圆形连接器', E'DP1110/SX', null, '{}'::jsonb, 5060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1110/S4","DP11",4,"female"]', 0, '元/个', 3.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-s4' and c.id = 'f8c60d92-41f7-5323-9817-b519442e9572'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c0201847-4742-5f56-852a-e96abdd97806'::uuid, 'connector', E'dp1110-s5', E'DP11系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1110/S5', '圆形连接器', E'DP1110/SX', null, '{}'::jsonb, 5070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1110/S5","DP11",5,"female"]', 0, '元/个', 3.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1110-s5' and c.id = 'c0201847-4742-5f56-852a-e96abdd97806'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e6f62185-c1e4-5ba4-ba60-87d59af47a37'::uuid, 'connector', E'dp1111-p2', E'DP11系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1111/P2', '圆形连接器', E'DP1111/PX', null, '{}'::jsonb, 5080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1111/P2","DP11",2,"male"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-p2' and c.id = 'e6f62185-c1e4-5ba4-ba60-87d59af47a37'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9edf5434-04da-5555-80e4-6b8ad48ad5eb'::uuid, 'connector', E'dp1111-p3', E'DP11系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1111/P3', '圆形连接器', E'DP1111/PX', null, '{}'::jsonb, 5090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1111/P3","DP11",3,"male"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-p3' and c.id = '9edf5434-04da-5555-80e4-6b8ad48ad5eb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3a4dbdde-2e34-5c2e-a4e2-86ddb0a5bcb7'::uuid, 'connector', E'dp1111-p4', E'DP11系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1111/P4', '圆形连接器', E'DP1111/PX', null, '{}'::jsonb, 5100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1111/P4","DP11",4,"male"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-p4' and c.id = '3a4dbdde-2e34-5c2e-a4e2-86ddb0a5bcb7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('506c9345-6627-57c1-bb56-e8a998869651'::uuid, 'connector', E'dp1111-p5', E'DP11系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1111/P5', '圆形连接器', E'DP1111/PX', null, '{}'::jsonb, 5110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP11","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1111/P5","DP11",5,"male"]', 0, '元/个', 4.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-p5' and c.id = '506c9345-6627-57c1-bb56-e8a998869651'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6ff0e79f-c915-5897-b66c-ec911ce1a388'::uuid, 'connector', E'dp1111-s2', E'DP11系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1111/S2', '圆形连接器', E'DP1111/SX', null, '{}'::jsonb, 5120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1111/S2","DP11",2,"female"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-s2' and c.id = '6ff0e79f-c915-5897-b66c-ec911ce1a388'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2353cfc8-bf0a-57ea-8e60-9b3417316dc0'::uuid, 'connector', E'dp1111-s3', E'DP11系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1111/S3', '圆形连接器', E'DP1111/SX', null, '{}'::jsonb, 5130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1111/S3","DP11",3,"female"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-s3' and c.id = '2353cfc8-bf0a-57ea-8e60-9b3417316dc0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b16ec57d-9f55-5592-84e7-180d1ace9a54'::uuid, 'connector', E'dp1111-s4', E'DP11系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1111/S4', '圆形连接器', E'DP1111/SX', null, '{}'::jsonb, 5140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1111/S4","DP11",4,"female"]', 0, '元/个', 4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-s4' and c.id = 'b16ec57d-9f55-5592-84e7-180d1ace9a54'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('29126509-38ac-5659-a5ea-aac4262173ad'::uuid, 'connector', E'dp1111-s5', E'DP11系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1111/S5', '圆形连接器', E'DP1111/SX', null, '{}'::jsonb, 5150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP11","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP11系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1111/S5","DP11",5,"female"]', 0, '元/个', 4.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1111-s5' and c.id = '29126509-38ac-5659-a5ea-aac4262173ad'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a028f694-da52-5c12-ba21-c401e6a58511'::uuid, 'connector', E'dp1310-p2', E'DP13系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P2', '圆形连接器', E'DP1310/PX', null, '{}'::jsonb, 5160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P2","DP13",2,"male"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p2' and c.id = 'a028f694-da52-5c12-ba21-c401e6a58511'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3f20e477-a6d6-5c12-a44c-5f882128c7b8'::uuid, 'connector', E'dp1310-p2-bk', E'DP13系列 航空插头 2芯直式电缆公插头 黑色 焊线式 电缆直径4-6.5mm', E'DP1310/P2-BK', '圆形连接器', E'DP1310/PX-BK', null, '{}'::jsonb, 5170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆公插头 黑色 焊线式 电缆直径4-6.5mm', E'["DP1310/P2-BK","DP13",2,"male"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p2-bk' and c.id = '3f20e477-a6d6-5c12-a44c-5f882128c7b8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7f2d0853-dd20-5edc-9225-cecb541f7cd2'::uuid, 'connector', E'dp1310-p2s', E'DP13系列 航空插头 2芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'DP1310/P2S', '圆形连接器', E'DP1310/PXS', null, '{}'::jsonb, 5180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'["DP1310/P2S","DP13",2,"male"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p2s' and c.id = '7f2d0853-dd20-5edc-9225-cecb541f7cd2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('703d5f1c-2d1b-5426-b8c3-9dd73bd537e9'::uuid, 'connector', E'dp1310-p3', E'DP13系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P3', '圆形连接器', E'DP1310/PX', null, '{}'::jsonb, 5190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P3","DP13",3,"male"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p3' and c.id = '703d5f1c-2d1b-5426-b8c3-9dd73bd537e9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f4c66d15-a102-5ebc-94ff-c5d749d2a39e'::uuid, 'connector', E'dp1310-p3s', E'DP13系列 航空插头 3芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'DP1310/P3S', '圆形连接器', E'DP1310/PXS', null, '{}'::jsonb, 5200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 3芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'["DP1310/P3S","DP13",3,"male"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p3s' and c.id = 'f4c66d15-a102-5ebc-94ff-c5d749d2a39e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6895aba2-1bbe-5a69-9b87-3256ed9ffc07'::uuid, 'connector', E'dp1310-p4', E'DP13系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P4', '圆形连接器', E'DP1310/PX', null, '{}'::jsonb, 5210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P4","DP13",4,"male"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p4' and c.id = '6895aba2-1bbe-5a69-9b87-3256ed9ffc07'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9fbc518e-2f82-5e53-b411-9cc1684c0f75'::uuid, 'connector', E'dp1310-p4s', E'DP13系列 航空插头 4芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'DP1310/P4S', '圆形连接器', E'DP1310/PXS', null, '{}'::jsonb, 5220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 4芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'["DP1310/P4S","DP13",4,"male"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p4s' and c.id = '9fbc518e-2f82-5e53-b411-9cc1684c0f75'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fac558fe-2070-5875-bd91-c8282f082787'::uuid, 'connector', E'dp1310-p5', E'DP13系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P5', '圆形连接器', E'DP1310/PX', null, '{}'::jsonb, 5230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P5","DP13",5,"male"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p5' and c.id = 'fac558fe-2070-5875-bd91-c8282f082787'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5511fc5d-f28d-5a58-9d62-ab028f4cfccf'::uuid, 'connector', E'dp1310-p5-5', E'DP13系列 航空插头 5芯直式电缆公插头 定制款 焊线式 电缆直径4-6.5mm', E'DP1310/P5-5', '圆形连接器', E'DP1310/P5-5', null, '{}'::jsonb, 5240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 5芯直式电缆公插头 定制款 焊线式 电缆直径4-6.5mm', E'["DP1310/P5-5","DP13",5,"male"]', 0, '元/个', 3.9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p5-5' and c.id = '5511fc5d-f28d-5a58-9d62-ab028f4cfccf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5f0e432f-f3c6-5944-b266-42dcd36b92cf'::uuid, 'connector', E'dp1310-p5s', E'DP13系列 航空插头 5芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'DP1310/P5S', '圆形连接器', E'DP1310/PXS', null, '{}'::jsonb, 5250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 5芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'["DP1310/P5S","DP13",9,"male"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p5s' and c.id = '5f0e432f-f3c6-5944-b266-42dcd36b92cf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f39bc15c-281a-59e5-9aa6-4a35e09bf4cd'::uuid, 'connector', E'dp1310-p6', E'DP13系列 航空插头 6芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P6', '圆形连接器', E'DP1310/PX', null, '{}'::jsonb, 5260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 6芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P6","DP13",6,"male"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p6' and c.id = 'f39bc15c-281a-59e5-9aa6-4a35e09bf4cd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('faf22a01-6929-58a2-918b-9f72418717b6'::uuid, 'connector', E'dp1310-p6-bk-1', E'DP1310/P6-6 全黑色6芯公插头 焊线式 灌胶', E'DP1310/P6-BK-1', '圆形连接器', E'DP1310/P6-BK-1', null, '{}'::jsonb, 5270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":6,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP1310/P6-6 全黑色6芯公插头 焊线式 灌胶', E'["DP1310/P6-BK-1","DP13",6,"male"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p6-bk-1' and c.id = 'faf22a01-6929-58a2-918b-9f72418717b6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1ae31820-46eb-59e8-9859-45a673ec96bc'::uuid, 'connector', E'dp1310-p6s', E'DP13系列 航空插头 6芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'DP1310/P6S', '圆形连接器', E'DP1310/PXS', null, '{}'::jsonb, 5280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 6芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'["DP1310/P6S","DP13",6,"male"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p6s' and c.id = '1ae31820-46eb-59e8-9859-45a673ec96bc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7234ab90-ef0a-5193-868a-9ea13850925a'::uuid, 'connector', E'dp1310-p7', E'DP13系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P7', '圆形连接器', E'DP1310/PX', null, '{}'::jsonb, 5290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P7","DP13",7,"male"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p7' and c.id = '7234ab90-ef0a-5193-868a-9ea13850925a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6858c586-4f24-57e0-a7ed-0bf1715b46f6'::uuid, 'connector', E'dp1310-p7-7', E'DP13系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径4-6.5mm 中心针加长定制款', E'DP1310/P7-7', '圆形连接器', E'DP1310/P7-7', null, '{}'::jsonb, 5300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径4-6.5mm 中心针加长定制款', E'["DP1310/P7-7","DP13",7,"male"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p7-7' and c.id = '6858c586-4f24-57e0-a7ed-0bf1715b46f6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('52fd9af0-7618-51f1-a471-9291f7ce7049'::uuid, 'connector', E'dp1310-p9', E'DP13系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P9', '圆形连接器', E'DP1310/PX', null, '{}'::jsonb, 5310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P9","DP13",9,"male"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p9' and c.id = '52fd9af0-7618-51f1-a471-9291f7ce7049'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('baf2aca5-5571-5d10-8139-9879da17d22f'::uuid, 'connector', E'dp1310-p9-bk', E'DP13系列 航空插头 9芯黑色直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DP1310/P9-BK', '圆形连接器', E'DP1310/P9-BK', null, '{}'::jsonb, 5320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 9芯黑色直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DP1310/P9-BK","DP13",9,"male"]', 0, '元/个', 4.504, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p9-bk' and c.id = 'baf2aca5-5571-5d10-8139-9879da17d22f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bf1f01c6-5288-5f80-8d41-77700ca4b299'::uuid, 'connector', E'dp1310-p9s', E'DP13系列 航空插头 9芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'DP1310/P9S', '圆形连接器', E'DP1310/PXS', null, '{}'::jsonb, 5330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 9芯直式电缆公插头 焊线式 定制款电缆直径5-8mm', E'["DP1310/P9S","DP13",9,"male"]', 0, '元/个', 4.5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-p9s' and c.id = 'bf1f01c6-5288-5f80-8d41-77700ca4b299'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('71920e75-5e6a-5e7f-a099-6b93a4d334cd'::uuid, 'connector', E'dp1310-s2', E'DP13系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1310/S2', '圆形连接器', E'DP1310/SX', null, '{}'::jsonb, 5340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1310/S2","DP13",2,"female"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s2' and c.id = '71920e75-5e6a-5e7f-a099-6b93a4d334cd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e8a34e9f-2d70-5c33-90eb-914429debce6'::uuid, 'connector', E'dp1310-s2-bk', E'DP13系列 航空插头 2芯直式电缆母插头 全黑色 焊线式 电缆直径4-6.5mm', E'DP1310/S2-BK', '圆形连接器', E'DP1310/S2-BK', null, '{}'::jsonb, 5350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆母插头 全黑色 焊线式 电缆直径4-6.5mm', E'["DP1310/S2-BK","DP13",2,"female"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s2-bk' and c.id = 'e8a34e9f-2d70-5c33-90eb-914429debce6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('83bda432-067e-5f9b-ba37-c8c58e5564fe'::uuid, 'connector', E'dp1310-s2s-bk', E'DP13系列 航空插头 2芯直式电缆母插头 全黑色 焊线式 电缆直径5-8mm', E'DP1310/S2S-BK', '圆形连接器', E'DP1310/SXS-BK', null, '{}'::jsonb, 5360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 2芯直式电缆母插头 全黑色 焊线式 电缆直径5-8mm', E'["DP1310/S2S-BK","DP13",2,"female"]', 0, '元/个', 3.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s2s-bk' and c.id = '83bda432-067e-5f9b-ba37-c8c58e5564fe'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('24260947-73f5-505a-9fa6-64c0182e0098'::uuid, 'connector', E'dp1310-s3', E'DP13系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1310/S3', '圆形连接器', E'DP1310/SX', null, '{}'::jsonb, 5370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1310/S3","DP13",3,"female"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s3' and c.id = '24260947-73f5-505a-9fa6-64c0182e0098'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c9d7e76b-f335-5e76-a5d8-1bdac4844ff2'::uuid, 'connector', E'dp1310-s4', E'DP13系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1310/S4', '圆形连接器', E'DP1310/SX', null, '{}'::jsonb, 5380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1310/S4","DP13",4,"female"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s4' and c.id = 'c9d7e76b-f335-5e76-a5d8-1bdac4844ff2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a1b0356d-ed34-5fd8-939a-c15c4e3075c1'::uuid, 'connector', E'dp1310-s4-bk', E'DP13系列 航空插头 4芯直式电缆母插头 全黑色 焊线式 电缆直径4-6.5mm', E'DP1310/S4-BK', '圆形连接器', E'DP1310/S4-BK', null, '{}'::jsonb, 5390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 4芯直式电缆母插头 全黑色 焊线式 电缆直径4-6.5mm', E'["DP1310/S4-BK","DP13",4,"female"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s4-bk' and c.id = 'a1b0356d-ed34-5fd8-939a-c15c4e3075c1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e1629770-0a93-5a77-8811-93621920cbf1'::uuid, 'connector', E'dp1310-s4s-bk', E'DP13系列 航空插头 4芯直式电缆母插头 全黑色 焊线式 定制款 电缆直径5-8mm', E'DP1310/S4S-BK', '圆形连接器', E'DP1310/SXS-BK', null, '{}'::jsonb, 5400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 4芯直式电缆母插头 全黑色 焊线式 定制款 电缆直径5-8mm', E'["DP1310/S4S-BK","DP13",4,"female"]', 0, '元/个', 3.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s4s-bk' and c.id = 'e1629770-0a93-5a77-8811-93621920cbf1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9e2b84db-91b2-5043-9fc5-ae0c45ef8e1d'::uuid, 'connector', E'dp1310-s5', E'DP13系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1310/S5', '圆形连接器', E'DP1310/SX', null, '{}'::jsonb, 5410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1310/S5","DP13",5,"female"]', 0, '元/个', 3.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s5' and c.id = '9e2b84db-91b2-5043-9fc5-ae0c45ef8e1d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ee06b725-ef49-524f-9518-9af95696d668'::uuid, 'connector', E'dp1310-s6', E'DP13系列 航空插头 6芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1310/S6', '圆形连接器', E'DP1310/SX', null, '{}'::jsonb, 5420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 6芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1310/S6","DP13",6,"female"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s6' and c.id = 'ee06b725-ef49-524f-9518-9af95696d668'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b20f43b2-2b02-52fb-bd8a-f3ed8f708c16'::uuid, 'connector', E'dp1310-s6-bk', E'DP13系列 航空插头 6芯直式电缆母插头 全黑色 焊线式 电缆直径4-6.5mm', E'DP1310/S6-BK', '圆形连接器', E'DP1310/S6-BK', null, '{}'::jsonb, 5430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 6芯直式电缆母插头 全黑色 焊线式 电缆直径4-6.5mm', E'["DP1310/S6-BK","DP13",6,"female"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s6-bk' and c.id = 'b20f43b2-2b02-52fb-bd8a-f3ed8f708c16'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd966085-e93f-5679-b56f-a3498ac1cf5d'::uuid, 'connector', E'dp1310-s7', E'DP13系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1310/S7', '圆形连接器', E'DP1310/SX', null, '{}'::jsonb, 5440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1310/S7","DP13",7,"female"]', 0, '元/个', 4.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s7' and c.id = 'dd966085-e93f-5679-b56f-a3498ac1cf5d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('23fbf8d8-6ac8-59a0-b55a-507b6e9e803e'::uuid, 'connector', E'dp1310-s9', E'DP13系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DP1310/S9', '圆形连接器', E'DP1310/SX', null, '{}'::jsonb, 5450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DP1310/S9","DP13",9,"female"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1310-s9' and c.id = '23fbf8d8-6ac8-59a0-b55a-507b6e9e803e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9048e852-2736-514b-a564-0844bb051834'::uuid, 'connector', E'dp1311-p2', E'DP13系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1311/P2', '圆形连接器', E'DP1311/PX', null, '{}'::jsonb, 5460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1311/P2","DP13",2,"male"]', 0, '元/个', 3.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p2' and c.id = '9048e852-2736-514b-a564-0844bb051834'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('259a24d4-6343-5a83-9470-3b566066b369'::uuid, 'connector', E'dp1311-p2-bk', E'DP13系列 航空插座 2芯电缆对接公插座 全黑色 焊线式 电缆直径4-6.5mm', E'DP1311/P2-BK', '圆形连接器', E'DP1311/P2-BK', null, '{}'::jsonb, 5470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯电缆对接公插座 全黑色 焊线式 电缆直径4-6.5mm', E'["DP1311/P2-BK","DP13",2,"male"]', 0, '元/个', 3.9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p2-bk' and c.id = '259a24d4-6343-5a83-9470-3b566066b369'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bca5afe3-9081-58e6-9ac0-fa949a67047e'::uuid, 'connector', E'dp1311-p2s-bk', E'DP13系列 航空插座 2芯电缆对接公插座 全黑色 焊线式 电缆直径5-8mm', E'DP1311/P2S-BK', '圆形连接器', E'DP1311/PXS-BK', null, '{}'::jsonb, 5480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯电缆对接公插座 全黑色 焊线式 电缆直径5-8mm', E'["DP1311/P2S-BK","DP13",2,"male"]', 0, '元/个', 3.9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p2s-bk' and c.id = 'bca5afe3-9081-58e6-9ac0-fa949a67047e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9c18a232-5e87-5377-8cc1-b29cda53c5d1'::uuid, 'connector', E'dp1311-p3', E'DP13系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1311/P3', '圆形连接器', E'DP1311/PX', null, '{}'::jsonb, 5490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1311/P3","DP13",3,"male"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p3' and c.id = '9c18a232-5e87-5377-8cc1-b29cda53c5d1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3be9231c-52f8-5ad7-ae79-0334b4651514'::uuid, 'connector', E'dp1311-p4', E'DP13系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1311/P4', '圆形连接器', E'DP1311/PX', null, '{}'::jsonb, 5500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1311/P4","DP13",4,"male"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p4' and c.id = '3be9231c-52f8-5ad7-ae79-0334b4651514'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2cb3e783-8a3c-5e7e-8637-d74553f7c2e8'::uuid, 'connector', E'dp1311-p4-bk', E'DP13系列 航空插座 4芯电缆对接公插座 全黑色 焊线式 电缆直径4-6.5mm', E'DP1311/P4-BK', '圆形连接器', E'DP1311/P4-BK', null, '{}'::jsonb, 5510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯电缆对接公插座 全黑色 焊线式 电缆直径4-6.5mm', E'["DP1311/P4-BK","DP13",4,"male"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p4-bk' and c.id = '2cb3e783-8a3c-5e7e-8637-d74553f7c2e8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('77102d03-c571-533a-9999-f8b6ce9fc311'::uuid, 'connector', E'dp1311-p4s-bk', E'DP13系列 航空插座 4芯电缆对接公插座 全黑色 焊线式 定制款 电缆直径5-8mm', E'DP1311/P4S-BK', '圆形连接器', E'DP1311/PXS-BK', null, '{}'::jsonb, 5520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯电缆对接公插座 全黑色 焊线式 定制款 电缆直径5-8mm', E'["DP1311/P4S-BK","DP13",4,"male"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p4s-bk' and c.id = '77102d03-c571-533a-9999-f8b6ce9fc311'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c69811a3-efb2-5e90-aef4-57dedd74965e'::uuid, 'connector', E'dp1311-p5', E'DP13系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1311/P5', '圆形连接器', E'DP1311/PX', null, '{}'::jsonb, 5530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1311/P5","DP13",5,"male"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p5' and c.id = 'c69811a3-efb2-5e90-aef4-57dedd74965e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('47ba2cc1-f95a-5cdc-b781-eb01bc406ffe'::uuid, 'connector', E'dp1311-p6', E'DP13系列 航空插座 6芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1311/P6', '圆形连接器', E'DP1311/PX', null, '{}'::jsonb, 5540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 6芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1311/P6","DP13",6,"male"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p6' and c.id = '47ba2cc1-f95a-5cdc-b781-eb01bc406ffe'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6fb3efaf-6a16-5169-94a8-bc7d290b949b'::uuid, 'connector', E'dp1311-p7', E'DP13系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1311/P7', '圆形连接器', E'DP1311/PX', null, '{}'::jsonb, 5550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1311/P7","DP13",7,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p7' and c.id = '6fb3efaf-6a16-5169-94a8-bc7d290b949b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('83625db4-8c9b-546d-b258-d868c080e9d9'::uuid, 'connector', E'dp1311-p9', E'DP13系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DP1311/P9', '圆形连接器', E'DP1311/PX', null, '{}'::jsonb, 5560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DP1311/P9","DP13",9,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-p9' and c.id = '83625db4-8c9b-546d-b258-d868c080e9d9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('06986bd4-5dcf-5643-aef3-78daec8b658b'::uuid, 'connector', E'dp1311-s2', E'DP13系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1311/S2', '圆形连接器', E'DP1311/SX', null, '{}'::jsonb, 5570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1311/S2","DP13",2,"female"]', 0, '元/个', 3.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s2' and c.id = '06986bd4-5dcf-5643-aef3-78daec8b658b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('75b3eb5c-d092-5250-a078-739e104a859e'::uuid, 'connector', E'dp1311-s2s', E'DP13系列 航空插座 2芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'DP1311/S2S', '圆形连接器', E'DP1311/SXS', null, '{}'::jsonb, 5580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 2芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'["DP1311/S2S","DP13",2,"female"]', 0, '元/个', 3.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s2s' and c.id = '75b3eb5c-d092-5250-a078-739e104a859e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('89c53c4d-c67f-551b-b25e-25f519c19b2a'::uuid, 'connector', E'dp1311-s3', E'DP13系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1311/S3', '圆形连接器', E'DP1311/SX', null, '{}'::jsonb, 5590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1311/S3","DP13",3,"female"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s3' and c.id = '89c53c4d-c67f-551b-b25e-25f519c19b2a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6ab5234a-cc8d-5cd0-9fbd-6356e5abd60d'::uuid, 'connector', E'dp1311-s3s', E'DP13系列 航空插座 3芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'DP1311/S3S', '圆形连接器', E'DP1311/SXS', null, '{}'::jsonb, 5600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 3芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'["DP1311/S3S","DP13",3,"female"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s3s' and c.id = '6ab5234a-cc8d-5cd0-9fbd-6356e5abd60d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aceaf7c6-c9ca-59b2-901b-5e6d19a31bc0'::uuid, 'connector', E'dp1311-s4', E'DP13系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1311/S4', '圆形连接器', E'DP1311/SX', null, '{}'::jsonb, 5610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1311/S4","DP13",4,"female"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s4' and c.id = 'aceaf7c6-c9ca-59b2-901b-5e6d19a31bc0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ca3b1726-3e5f-508c-a5af-8e3166df9137'::uuid, 'connector', E'dp1311-s4s', E'DP13系列 航空插座 4芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'DP1311/S4S', '圆形连接器', E'DP1311/SXS', null, '{}'::jsonb, 5620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 4芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'["DP1311/S4S","DP13",4,"female"]', 0, '元/个', 4.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s4s' and c.id = 'ca3b1726-3e5f-508c-a5af-8e3166df9137'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5abd2dfe-351e-5763-8f4d-18fc489b4c08'::uuid, 'connector', E'dp1311-s5', E'DP13系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1311/S5', '圆形连接器', E'DP1311/SX', null, '{}'::jsonb, 5630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1311/S5","DP13",5,"female"]', 0, '元/个', 4.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s5' and c.id = '5abd2dfe-351e-5763-8f4d-18fc489b4c08'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b47797f3-3d9f-5b4c-ab38-a03b460fd134'::uuid, 'connector', E'dp1311-s5-5', E'DP13系列 航空插座 5芯电缆对接母插座 定制款 焊线式 电缆直径4-6.5mm', E'DP1311/S5-5', '圆形连接器', E'DP1311/S5-5', null, '{}'::jsonb, 5640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 5芯电缆对接母插座 定制款 焊线式 电缆直径4-6.5mm', E'["DP1311/S5-5","DP13",5,"female"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s5-5' and c.id = 'b47797f3-3d9f-5b4c-ab38-a03b460fd134'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('529ec0c0-7b2a-5cfa-bbc8-6c92647e7633'::uuid, 'connector', E'dp1311-s6', E'DP13系列 航空插座 6芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1311/S6', '圆形连接器', E'DP1311/SX', null, '{}'::jsonb, 5650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 6芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1311/S6","DP13",6,"female"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s6' and c.id = '529ec0c0-7b2a-5cfa-bbc8-6c92647e7633'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b1b8f906-3c4b-5cc5-a9ec-3c9490174c2d'::uuid, 'connector', E'dp1311-s7', E'DP13系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1311/S7', '圆形连接器', E'DP1311/SX', null, '{}'::jsonb, 5660, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1311/S7","DP13",7,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s7' and c.id = 'b1b8f906-3c4b-5cc5-a9ec-3c9490174c2d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('edb85abe-3809-52a4-858f-c7bd97379f19'::uuid, 'connector', E'dp1311-s7s-7', E'DP13系列 航空插座 7芯电缆对接母插座 焊线式 定制款电缆直径5-8mm 中心针加长', E'DP1311/S7S-7', '圆形连接器', E'DP1311/S7S-7', null, '{}'::jsonb, 5670, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 7芯电缆对接母插座 焊线式 定制款电缆直径5-8mm 中心针加长', E'["DP1311/S7S-7","DP13",7,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s7s-7' and c.id = 'edb85abe-3809-52a4-858f-c7bd97379f19'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a60cb6ba-b8c3-5751-b66d-8e4a559ea092'::uuid, 'connector', E'dp1311-s9', E'DP13系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DP1311/S9', '圆形连接器', E'DP1311/SX', null, '{}'::jsonb, 5680, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DP1311/S9","DP13",9,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s9' and c.id = 'a60cb6ba-b8c3-5751-b66d-8e4a559ea092'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4f098bc4-416a-5ffb-9063-985b994b51d1'::uuid, 'connector', E'dp1311-s9s', E'DP13系列 航空插座 9芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'DP1311/S9S', '圆形连接器', E'DP1311/SXS', null, '{}'::jsonb, 5690, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP13系列 航空插座 9芯电缆对接母插座 焊线式 定制款电缆直径5-8mm', E'["DP1311/S9S","DP13",9,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1311-s9s' and c.id = '4f098bc4-416a-5ffb-9063-985b994b51d1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0c421d20-c611-5434-a625-d462a955f48a'::uuid, 'connector', E'dp1312-s6-bk-1', E'DP1312/S6全黑色6芯直式电缆插头 焊线式 灌胶款 电缆直径4-6.5mm', E'DP1312/S6-BK-1', '圆形连接器', E'DP1312/S6-BK-1', null, '{}'::jsonb, 5700, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP13","pinCount":6,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP1312/S6全黑色6芯直式电缆插头 焊线式 灌胶款 电缆直径4-6.5mm', E'["DP1312/S6-BK-1","DP13",6,"female"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1312-s6-bk-1' and c.id = '0c421d20-c611-5434-a625-d462a955f48a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9fd7ecdd-b977-5993-90cc-5024c146fdf9'::uuid, 'connector', E'dp1710-p10', E'DP17系列 航空插头 10芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P10', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5710, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 10芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P10","DP17",10,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p10' and c.id = '9fd7ecdd-b977-5993-90cc-5024c146fdf9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e3ce59dd-9248-5587-9ebd-26fa5c84003c'::uuid, 'connector', E'dp1710-p2', E'DP17系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P2', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5720, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P2","DP17",2,"male"]', 0, '元/个', 4.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p2' and c.id = 'e3ce59dd-9248-5587-9ebd-26fa5c84003c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f13909c8-f8ba-5a66-b397-abcf4fa03b31'::uuid, 'connector', E'dp1710-p2-bk', E'DP17系列 航空插头 2芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'DP1710/P2-BK', '圆形连接器', E'DP1710/PX-BK', null, '{}'::jsonb, 5730, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'["DP1710/P2-BK","DP17",2,"male"]', 0, '元/个', 4.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p2-bk' and c.id = 'f13909c8-f8ba-5a66-b397-abcf4fa03b31'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('96bcda59-c8d1-59e2-8e8b-af33146ae5d8'::uuid, 'connector', E'dp1710-p2b-bk', E'DP17系列 航空插头 2B芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'DP1710/P2B-BK', '圆形连接器', E'DP1710/PX-BK', null, '{}'::jsonb, 5740, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2B芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'["DP1710/P2B-BK","DP17",2,"male"]', 0, '元/个', 4.504, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p2b-bk' and c.id = '96bcda59-c8d1-59e2-8e8b-af33146ae5d8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ce504d51-e9e9-5128-bc61-b5a4eaec22e1'::uuid, 'connector', E'dp1710-p3', E'DP17系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P3', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5750, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P3","DP17",3,"male"]', 0, '元/个', 4.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p3' and c.id = 'ce504d51-e9e9-5128-bc61-b5a4eaec22e1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a03da6de-b53e-529f-a9c0-b88d2bd7675d'::uuid, 'connector', E'dp1710-p3b-bk', E'DP17系列 航空插头 3芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'DP1710/P3B-BK', '圆形连接器', E'DP1710/PX-BK', null, '{}'::jsonb, 5760, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'["DP1710/P3B-BK","DP17",3,"male"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p3b-bk' and c.id = 'a03da6de-b53e-529f-a9c0-b88d2bd7675d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('11c469d9-5f56-5033-8d68-cdf6740484d9'::uuid, 'connector', E'dp1710-p4', E'DP17系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P4', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5770, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P4","DP17",4,"male"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p4' and c.id = '11c469d9-5f56-5033-8d68-cdf6740484d9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('79d81a06-99fd-5ea3-aa67-c8fd1790c4f3'::uuid, 'connector', E'dp1710-p4b', E'DP17系列 航空插头 4B芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P4B', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5780, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4B芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P4B","DP17",4,"male"]', 0, '元/个', 4.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p4b' and c.id = '79d81a06-99fd-5ea3-aa67-c8fd1790c4f3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5552eca1-b597-513e-86fa-b9fb4584dd93'::uuid, 'connector', E'dp1710-p5', E'DP17系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P5', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5790, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P5","DP17",5,"male"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p5' and c.id = '5552eca1-b597-513e-86fa-b9fb4584dd93'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('118f5bd3-32f0-5bb9-865a-56bbba286c16'::uuid, 'connector', E'dp1710-p5-a', E'DP17系列 5芯 航空插 直式电缆公插头 焊杯口都朝外 定制款', E'DP1710/P5-A', '圆形连接器', E'DP1710/P5-A', null, '{}'::jsonb, 5800, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 5芯 航空插 直式电缆公插头 焊杯口都朝外 定制款', E'["DP1710/P5-A","DP17",5,"male"]', 0, '元/个', 4.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p5-a' and c.id = '118f5bd3-32f0-5bb9-865a-56bbba286c16'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('98ae3451-dda0-59bc-b1b8-00f3794c2ef7'::uuid, 'connector', E'dp1710-p6', E'DP17系列 航空插头 6芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P6', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5810, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 6芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P6","DP17",6,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p6' and c.id = '98ae3451-dda0-59bc-b1b8-00f3794c2ef7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3970a60e-083c-5695-a629-46164dc572b9'::uuid, 'connector', E'dp1710-p7', E'DP17系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P7', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5820, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P7","DP17",7,"male"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p7' and c.id = '3970a60e-083c-5695-a629-46164dc572b9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5bad0248-0114-5162-9f4e-bac45d85e5a8'::uuid, 'connector', E'dp1710-p7-bk', E'DP17系列 航空插头 7芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'DP1710/P7-BK', '圆形连接器', E'DP1710/PX-BK', null, '{}'::jsonb, 5830, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 7芯直式电缆公插头 黑色 焊线式 电缆直径6-10mm', E'["DP1710/P7-BK","DP17",7,"male"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p7-bk' and c.id = '5bad0248-0114-5162-9f4e-bac45d85e5a8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('64735c39-70c3-584a-ba6e-5d758ec11bb9'::uuid, 'connector', E'dp1710-p9', E'DP17系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径6-10mm', E'DP1710/P9', '圆形连接器', E'DP1710/PX', null, '{}'::jsonb, 5840, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1710/P9","DP17",9,"male"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-p9' and c.id = '64735c39-70c3-584a-ba6e-5d758ec11bb9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8672ddfe-3738-5670-8e87-fab6d6390673'::uuid, 'connector', E'dp1710-s10', E'DP17系列 航空插头 10芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S10', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5850, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 10芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S10","DP17",10,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s10' and c.id = '8672ddfe-3738-5670-8e87-fab6d6390673'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6f5b75ba-c797-5558-9989-97f833a4bea1'::uuid, 'connector', E'dp1710-s2', E'DP17系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S2', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5860, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S2","DP17",2,"female"]', 0, '元/个', 4.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s2' and c.id = '6f5b75ba-c797-5558-9989-97f833a4bea1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aae668e4-7566-5719-b351-8defad3a1f16'::uuid, 'connector', E'dp1710-s3', E'DP17系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S3', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5870, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S3","DP17",3,"female"]', 0, '元/个', 4.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s3' and c.id = 'aae668e4-7566-5719-b351-8defad3a1f16'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2e0f9d12-edec-5cb0-80f8-af1da85f2913'::uuid, 'connector', E'dp1710-s4', E'DP17系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S4', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5880, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S4","DP17",4,"female"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s4' and c.id = '2e0f9d12-edec-5cb0-80f8-af1da85f2913'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d91c1887-2490-5d52-8dd2-b9986fcf2834'::uuid, 'connector', E'dp1710-s4b', E'DP17系列 航空插头 4B芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S4B', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5890, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4B芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S4B","DP17",4,"female"]', 0, '元/个', 4.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s4b' and c.id = 'd91c1887-2490-5d52-8dd2-b9986fcf2834'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1593508f-880e-5ef7-9597-73724ce314ac'::uuid, 'connector', E'dp1710-s5', E'DP17系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S5', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5900, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S5","DP17",5,"female"]', 0, '元/个', 4.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s5' and c.id = '1593508f-880e-5ef7-9597-73724ce314ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b707af2c-a94e-5866-b9ab-d56c3feec8ad'::uuid, 'connector', E'dp1710-s6', E'DP17系列 航空插头 6芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S6', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5910, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 6芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S6","DP17",6,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s6' and c.id = 'b707af2c-a94e-5866-b9ab-d56c3feec8ad'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1ec22af0-72cb-5f8a-bbbf-30eba7b1f92e'::uuid, 'connector', E'dp1710-s7', E'DP17系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S7', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5920, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S7","DP17",7,"female"]', 0, '元/个', 5.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s7' and c.id = '1ec22af0-72cb-5f8a-bbbf-30eba7b1f92e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('97755d0e-dfc7-530f-9ff0-6d97399dd2a3'::uuid, 'connector', E'dp1710-s9', E'DP17系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径6-10mm', E'DP1710/S9', '圆形连接器', E'DP1710/SX', null, '{}'::jsonb, 5930, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1710/S9","DP17",9,"female"]', 0, '元/个', 5.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1710-s9' and c.id = '97755d0e-dfc7-530f-9ff0-6d97399dd2a3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('26eafdf1-aaae-504f-8f1a-9562a4e46533'::uuid, 'connector', E'dp1711-p10', E'DP17系列 航空插座 10芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P10', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 5940, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P10","DP17",10,"male"]', 0, '元/个', 6.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p10' and c.id = '26eafdf1-aaae-504f-8f1a-9562a4e46533'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c4492b35-24cf-5325-a9ed-5bd6f3e63602'::uuid, 'connector', E'dp1711-p2', E'DP17系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P2', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 5950, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P2","DP17",2,"male"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p2' and c.id = 'c4492b35-24cf-5325-a9ed-5bd6f3e63602'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ea8efc95-b849-58d1-804e-c32fe285bcda'::uuid, 'connector', E'dp1711-p3', E'DP17系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P3', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 5960, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P3","DP17",3,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p3' and c.id = 'ea8efc95-b849-58d1-804e-c32fe285bcda'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5ef9d4de-ab02-59bc-bdd5-0b39380ce75f'::uuid, 'connector', E'dp1711-p4', E'DP17系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P4', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 5970, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P4","DP17",4,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p4' and c.id = '5ef9d4de-ab02-59bc-bdd5-0b39380ce75f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('81ab0ccb-821a-58d7-be2a-2bb222e38a1a'::uuid, 'connector', E'dp1711-p5', E'DP17系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P5', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 5980, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P5","DP17",5,"male"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p5' and c.id = '81ab0ccb-821a-58d7-be2a-2bb222e38a1a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2311223d-ffec-5517-8860-ea3d5ba8782c'::uuid, 'connector', E'dp1711-p6', E'DP17系列 航空插座 6芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P6', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 5990, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 6芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P6","DP17",6,"male"]', 0, '元/个', 5.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p6' and c.id = '2311223d-ffec-5517-8860-ea3d5ba8782c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1e74dba6-d567-5072-9ef7-5069fc3925f5'::uuid, 'connector', E'dp1711-p7', E'DP17系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P7', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 6000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P7","DP17",7,"male"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p7' and c.id = '1e74dba6-d567-5072-9ef7-5069fc3925f5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('65d33541-8e6b-5252-94b2-5bbdc7de277f'::uuid, 'connector', E'dp1711-p9', E'DP17系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径6-10mm', E'DP1711/P9', '圆形连接器', E'DP1711/PX', null, '{}'::jsonb, 6010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径6-10mm', E'["DP1711/P9","DP17",9,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-p9' and c.id = '65d33541-8e6b-5252-94b2-5bbdc7de277f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7a1edd7e-e2b3-55c9-9a96-6cb36f568777'::uuid, 'connector', E'dp1711-s10', E'DP17系列 航空插座 10芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S10', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 10芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S10","DP17",10,"female"]', 0, '元/个', 6.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s10' and c.id = '7a1edd7e-e2b3-55c9-9a96-6cb36f568777'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('caf4d627-d163-596a-b708-1dd00569d39e'::uuid, 'connector', E'dp1711-s2', E'DP17系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S2', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S2","DP17",2,"female"]', 0, '元/个', 4.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s2' and c.id = 'caf4d627-d163-596a-b708-1dd00569d39e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1b6ae5cd-7848-5408-aab2-851433ba78ee'::uuid, 'connector', E'dp1711-s3', E'DP17系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S3', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S3","DP17",3,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s3' and c.id = '1b6ae5cd-7848-5408-aab2-851433ba78ee'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('209f6601-2463-5355-916b-27ad1a93fa35'::uuid, 'connector', E'dp1711-s4', E'DP17系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S4', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S4","DP17",4,"female"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s4' and c.id = '209f6601-2463-5355-916b-27ad1a93fa35'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1baf68f0-e71a-5985-ba6b-f9a912dd2071'::uuid, 'connector', E'dp1711-s4b', E'DP17系列 航空插座 4B芯电缆对接母插座 焊线式 电缆直径7-10mm', E'DP1711/S4B', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 4B芯电缆对接母插座 焊线式 电缆直径7-10mm', E'["DP1711/S4B","DP17",4,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s4b' and c.id = '1baf68f0-e71a-5985-ba6b-f9a912dd2071'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8e29e531-ad5e-5f1b-a57b-cc058a48cd12'::uuid, 'connector', E'dp1711-s5', E'DP17系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S5', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S5","DP17",5,"female"]', 0, '元/个', 5.504, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s5' and c.id = '8e29e531-ad5e-5f1b-a57b-cc058a48cd12'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('37373a89-8870-5e02-8d7a-5805807abab4'::uuid, 'connector', E'dp1711-s6', E'DP17系列 航空插座 6芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S6', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 6芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S6","DP17",6,"female"]', 0, '元/个', 5.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s6' and c.id = '37373a89-8870-5e02-8d7a-5805807abab4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('315b7031-1537-59be-957e-6c62c82f667e'::uuid, 'connector', E'dp1711-s7', E'DP17系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S7', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S7","DP17",7,"female"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s7' and c.id = '315b7031-1537-59be-957e-6c62c82f667e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d51acab3-ee39-5170-8828-d8289fcb8a56'::uuid, 'connector', E'dp1711-s9', E'DP17系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径6-10mm', E'DP1711/S9', '圆形连接器', E'DP1711/SX', null, '{}'::jsonb, 6100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径6-10mm', E'["DP1711/S9","DP17",9,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1711-s9' and c.id = 'd51acab3-ee39-5170-8828-d8289fcb8a56'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ff8ee84a-d154-5bc1-bf9c-87add82e8415'::uuid, 'connector', E'dp1716-p10', E'DP17系列 航空插头 10芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P10', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 10芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P10","DP17",10,"male"]', 0, '元/个', 7.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p10' and c.id = 'ff8ee84a-d154-5bc1-bf9c-87add82e8415'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5179d91b-5181-5229-90f9-9a84cfc6dc39'::uuid, 'connector', E'dp1716-p2', E'DP17系列 航空插头 2芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P2', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P2","DP17",2,"male"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p2' and c.id = '5179d91b-5181-5229-90f9-9a84cfc6dc39'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ea714539-0628-5710-8eb7-e21cbfa32110'::uuid, 'connector', E'dp1716-p3', E'DP17系列 航空插头 3芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P3', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P3","DP17",3,"male"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p3' and c.id = 'ea714539-0628-5710-8eb7-e21cbfa32110'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dedfdf5f-0cba-5697-85d4-b077177ffec9'::uuid, 'connector', E'dp1716-p4', E'DP17系列 航空插头 4芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P4', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P4","DP17",4,"male"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p4' and c.id = 'dedfdf5f-0cba-5697-85d4-b077177ffec9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('05e81dce-4c49-5eca-9483-be721d78cfcf'::uuid, 'connector', E'dp1716-p5', E'DP17系列 航空插头 5芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P5', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P5","DP17",5,"male"]', 0, '元/个', 6.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p5' and c.id = '05e81dce-4c49-5eca-9483-be721d78cfcf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1487c516-446d-5be7-94de-4480bb2b186e'::uuid, 'connector', E'dp1716-p6', E'DP17系列 航空插头 6芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P6', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 6芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P6","DP17",6,"male"]', 0, '元/个', 6.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p6' and c.id = '1487c516-446d-5be7-94de-4480bb2b186e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b91f8fef-61cc-5932-acb1-20397450fa1f'::uuid, 'connector', E'dp1716-p7', E'DP17系列 航空插头 7芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P7', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 7芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P7","DP17",7,"male"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p7' and c.id = 'b91f8fef-61cc-5932-acb1-20397450fa1f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cd7ac7f7-ed4b-5b94-82d2-93a35b759ecb'::uuid, 'connector', E'dp1716-p9', E'DP17系列 航空插头 9芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'DP1716/P9', '圆形连接器', E'DP1716/PX', null, '{}'::jsonb, 6180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 9芯弯式电缆公插头 焊线式 电缆直径6-10mm', E'["DP1716/P9","DP17",9,"male"]', 0, '元/个', 6.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-p9' and c.id = 'cd7ac7f7-ed4b-5b94-82d2-93a35b759ecb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('11e9fa3f-11fc-58d8-a5f1-586e22b096cf'::uuid, 'connector', E'dp1716-s10', E'DP17系列 航空插头 10芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S10', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 10芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S10","DP17",10,"female"]', 0, '元/个', 7.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s10' and c.id = '11e9fa3f-11fc-58d8-a5f1-586e22b096cf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ccf0e8ac-cc63-5038-8b1c-a172e14ca3a1'::uuid, 'connector', E'dp1716-s2', E'DP17系列 航空插头 2芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S2', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 2芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S2","DP17",2,"female"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s2' and c.id = 'ccf0e8ac-cc63-5038-8b1c-a172e14ca3a1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0b76397f-8e67-5617-b71b-b983331d8631'::uuid, 'connector', E'dp1716-s3', E'DP17系列 航空插头 3芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S3', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 3芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S3","DP17",3,"female"]', 0, '元/个', 5.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s3' and c.id = '0b76397f-8e67-5617-b71b-b983331d8631'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c5104a9e-5590-5bf3-a7bd-273b4b22cfc8'::uuid, 'connector', E'dp1716-s4', E'DP17系列 航空插头 4芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S4', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 4芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S4","DP17",4,"female"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s4' and c.id = 'c5104a9e-5590-5bf3-a7bd-273b4b22cfc8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f57a6510-0b47-5622-90f3-d20a54658bd7'::uuid, 'connector', E'dp1716-s5', E'DP17系列 航空插头 5芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S5', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 5芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S5","DP17",5,"female"]', 0, '元/个', 6.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s5' and c.id = 'f57a6510-0b47-5622-90f3-d20a54658bd7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7b353912-fed4-572e-b968-871cc508dbd6'::uuid, 'connector', E'dp1716-s6', E'DP17系列 航空插头 6芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S6', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 6芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S6","DP17",6,"female"]', 0, '元/个', 6.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s6' and c.id = '7b353912-fed4-572e-b968-871cc508dbd6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('67091c18-1c8c-599c-ace3-247dab440ee8'::uuid, 'connector', E'dp1716-s7', E'DP17系列 航空插头 7芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S7', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 7芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S7","DP17",7,"female"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s7' and c.id = '67091c18-1c8c-599c-ace3-247dab440ee8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f8b8ab4d-37f8-575f-bc6a-d31f7bdce62b'::uuid, 'connector', E'dp1716-s9', E'DP17系列 航空插头 9芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'DP1716/S9', '圆形连接器', E'DP1716/SX', null, '{}'::jsonb, 6260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP17","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP17系列 航空插头 9芯弯式电缆母插头 焊线式 电缆直径6-10mm', E'["DP1716/S9","DP17",9,"female"]', 0, '元/个', 6.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp1716-s9' and c.id = 'f8b8ab4d-37f8-575f-bc6a-d31f7bdce62b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eff040e7-938d-5f5d-984b-72f08f6f8bd4'::uuid, 'connector', E'dp2110-p12', E'DP21系列 航空插座 12芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P12', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P12","DP21",12,"male"]', 0, '元/个', 7, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p12' and c.id = 'eff040e7-938d-5f5d-984b-72f08f6f8bd4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('283248c1-1413-5e43-95d1-ad2f4d8fea48'::uuid, 'connector', E'dp2110-p15', E'DP21系列 航空插头 15芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P15', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":15,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 15芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P15","DP21",15,"male"]', 0, '元/个', 7.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p15' and c.id = '283248c1-1413-5e43-95d1-ad2f4d8fea48'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('82a157e9-1262-5da9-abd2-3a3bdcf45b6d'::uuid, 'connector', E'dp2110-p2', E'DP21系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P2', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P2","DP21",2,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p2' and c.id = '82a157e9-1262-5da9-abd2-3a3bdcf45b6d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5f51aca4-7434-5bf0-96b9-e024f6494a51'::uuid, 'connector', E'dp2110-p2-bk', E'DP21系列 航空插头 2芯直式电缆公插头(黑色外壳) 焊线式 电缆直径7-12mm', E'DP2110/P2-BK', '圆形连接器', E'DP2110/PX-BK', null, '{}'::jsonb, 6300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66+PA","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯直式电缆公插头(黑色外壳) 焊线式 电缆直径7-12mm', E'["DP2110/P2-BK","DP21",2,"male"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p2-bk' and c.id = '5f51aca4-7434-5bf0-96b9-e024f6494a51'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('322be58b-76e3-5757-a426-3b8b0803c05f'::uuid, 'connector', E'dp2110-p3', E'DP21系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P3', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P3","DP21",3,"male"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p3' and c.id = '322be58b-76e3-5757-a426-3b8b0803c05f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('04e74089-a80f-54cb-bd39-52dec2f5b5be'::uuid, 'connector', E'dp2110-p4', E'DP21系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P4', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P4","DP21",4,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p4' and c.id = '04e74089-a80f-54cb-bd39-52dec2f5b5be'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8e9fe4ab-b38a-5b12-b0f9-64625b353eaa'::uuid, 'connector', E'dp2110-p4-bk', E'DP21系列 航空插头 4芯直式电缆公插头(黑色外壳) 焊线式 电缆直径7-12mm', E'DP2110/P4-BK', '圆形连接器', E'DP2110/PX-BK', null, '{}'::jsonb, 6330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66+PA","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆公插头(黑色外壳) 焊线式 电缆直径7-12mm', E'["DP2110/P4-BK","DP21",4,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p4-bk' and c.id = '8e9fe4ab-b38a-5b12-b0f9-64625b353eaa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b053f239-13d2-51b4-a95e-6fc0ce7c9fb6'::uuid, 'connector', E'dp2110-p4-gk', E'DP21系列 航空插头 4芯直式电缆公插头(绿色外壳) 焊线式 电缆直径7-12mm', E'DP2110/P4-GK', '圆形连接器', E'DP2110/PX-GK', null, '{}'::jsonb, 6340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆公插头(绿色外壳) 焊线式 电缆直径7-12mm', E'["DP2110/P4-GK","DP21",4,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p4-gk' and c.id = 'b053f239-13d2-51b4-a95e-6fc0ce7c9fb6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('91e5ec89-543a-5990-b2be-f4d4364aeaff'::uuid, 'connector', E'dp2110-p4s', E'DP21系列 航空插头 4芯直式电缆公插头 焊线式 定制款电缆直4.5-7mm', E'DP2110/P4S', '圆形连接器', E'DP2110/PXS', null, '{}'::jsonb, 6350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆公插头 焊线式 定制款电缆直4.5-7mm', E'["DP2110/P4S","DP21",4,"male"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p4s' and c.id = '91e5ec89-543a-5990-b2be-f4d4364aeaff'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ed3c276f-d974-5f2d-bdd6-489e437b5859'::uuid, 'connector', E'dp2110-p5', E'DP21系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P5', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P5","DP21",5,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p5' and c.id = 'ed3c276f-d974-5f2d-bdd6-489e437b5859'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('21d94258-0583-53b4-b668-2217bf83d93f'::uuid, 'connector', E'dp2110-p5-bk', E'DP21系列 航空插头 5芯直式电缆公插头(黑色外壳) 焊线式 电缆直径7-12mm', E'DP2110/P5-BK', '圆形连接器', E'DP2110/PX-BK', null, '{}'::jsonb, 6370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯直式电缆公插头(黑色外壳) 焊线式 电缆直径7-12mm', E'["DP2110/P5-BK","DP21",5,"male"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p5-bk' and c.id = '21d94258-0583-53b4-b668-2217bf83d93f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7d477e81-9488-58e1-a172-ca163dce0cde'::uuid, 'connector', E'dp2110-p5-qk', E'DP21系列 航空插头 5芯直式电缆公插头不带外壳', E'DP2110/P5-QK', '圆形连接器', E'DP2110/P5-QK', null, '{}'::jsonb, 6380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯直式电缆公插头不带外壳', E'["DP2110/P5-QK","DP21",5,"male"]', 0, '元/个', 5.12, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p5-qk' and c.id = '7d477e81-9488-58e1-a172-ca163dce0cde'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c49bb307-9be4-51ae-b686-43ad9cd23a88'::uuid, 'connector', E'dp2110-p5b', E'DP21系列 航空插头 5B芯(2大+3小针)直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P5B', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5B芯(2大+3小针)直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P5B","DP21",5,"male"]', 0, '元/个', 5.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p5b' and c.id = 'c49bb307-9be4-51ae-b686-43ad9cd23a88'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('844fad11-b7dc-5160-964e-6419b8e53c92'::uuid, 'connector', E'dp2110-p5c', E'DP21系列 航空插头 5C芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P5C', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5C芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P5C","DP21",5,"male"]', 0, '元/个', 5.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p5c' and c.id = '844fad11-b7dc-5160-964e-6419b8e53c92'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9be86f7b-b041-59f7-854b-e190ffc17ee5'::uuid, 'connector', E'dp2110-p6', E'DP21系列 航空插头 6芯(4大+2小针)直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P6', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 6芯(4大+2小针)直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P6","DP21",6,"male"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p6' and c.id = '9be86f7b-b041-59f7-854b-e190ffc17ee5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2a4ec61f-0f35-5e5e-97b2-757194750e04'::uuid, 'connector', E'dp2110-p6-bk', E'DP21系列 航空插头 6芯(4大+2小针)直式电缆公插头全黑色 焊线式 电缆直径7-12mm', E'DP2110/P6-BK', '圆形连接器', E'DP2110/P6-BK', null, '{}'::jsonb, 6420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 6芯(4大+2小针)直式电缆公插头全黑色 焊线式 电缆直径7-12mm', E'["DP2110/P6-BK","DP21",6,"male"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p6-bk' and c.id = '2a4ec61f-0f35-5e5e-97b2-757194750e04'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2bd59b39-ac57-5705-960a-3ad277587bfc'::uuid, 'connector', E'dp2110-p6b', E'DP21系列 航空插头 6B芯(2大+4小针)直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P6B', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 6B芯(2大+4小针)直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P6B","DP21",6,"male"]', 0, '元/个', 6.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p6b' and c.id = '2bd59b39-ac57-5705-960a-3ad277587bfc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ba588f64-1a5f-5fb2-a6a3-5274359a3c74'::uuid, 'connector', E'dp2110-p6b-bk', E'DP21系列 航空插头 6B芯(2大+4小针)黑色直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P6B-BK', '圆形连接器', E'DP2110/P6B-BK', null, '{}'::jsonb, 6440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 6B芯(2大+4小针)黑色直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P6B-BK","DP21",6,"male"]', 0, '元/个', 6.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p6b-bk' and c.id = 'ba588f64-1a5f-5fb2-a6a3-5274359a3c74'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('379818af-2a8b-5bed-be17-d693c1677cc9'::uuid, 'connector', E'dp2110-p7', E'DP21系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P7', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P7","DP21",7,"male"]', 0, '元/个', 6.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p7' and c.id = '379818af-2a8b-5bed-be17-d693c1677cc9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2e0337a7-7351-593d-8cd9-6d1084a3b47d'::uuid, 'connector', E'dp2110-p8', E'DP21系列 航空插头 8芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P8', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 8芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P8","DP21",8,"male"]', 0, '元/个', 6.5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p8' and c.id = '2e0337a7-7351-593d-8cd9-6d1084a3b47d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('921352a0-d36a-586a-a80d-ba4fdd47ecbf'::uuid, 'connector', E'dp2110-p9', E'DP21系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径7-12mm', E'DP2110/P9', '圆形连接器', E'DP2110/PX', null, '{}'::jsonb, 6470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2110/P9","DP21",9,"male"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-p9' and c.id = '921352a0-d36a-586a-a80d-ba4fdd47ecbf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('98a74a3b-db64-570f-8da6-512a7b99e544'::uuid, 'connector', E'dp2110-s12', E'DP21系列 航空插座 12芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S12', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S12","DP21",12,"female"]', 0, '元/个', 7, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s12' and c.id = '98a74a3b-db64-570f-8da6-512a7b99e544'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6da53087-810b-5b4f-9b7e-ca3f0b14f597'::uuid, 'connector', E'dp2110-s2', E'DP21系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S2', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S2","DP21",2,"female"]', 0, '元/个', 4.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s2' and c.id = '6da53087-810b-5b4f-9b7e-ca3f0b14f597'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5680c79f-9468-5f44-8d49-b6e24dac4c7e'::uuid, 'connector', E'dp2110-s3', E'DP21系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S3', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S3","DP21",3,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s3' and c.id = '5680c79f-9468-5f44-8d49-b6e24dac4c7e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c6d2d0b9-520b-5a75-bdca-ba3c7ec32c1c'::uuid, 'connector', E'dp2110-s3-bk', E'DP21系列 航空插头 3芯直式电缆母插头 全黑色 焊线式 电缆直径7-12mm', E'DP2110/S3-BK', '圆形连接器', E'DP2110/SX-BK', null, '{}'::jsonb, 6510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66+PA","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯直式电缆母插头 全黑色 焊线式 电缆直径7-12mm', E'["DP2110/S3-BK","DP21",3,"female"]', 0, '元/个', 5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s3-bk' and c.id = 'c6d2d0b9-520b-5a75-bdca-ba3c7ec32c1c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4c2322a0-fb2a-57b7-a6bc-c549453f9385'::uuid, 'connector', E'dp2110-s4', E'DP21系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S4', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S4","DP21",4,"female"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s4' and c.id = '4c2322a0-fb2a-57b7-a6bc-c549453f9385'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('85a32c83-a408-526b-98d9-4f10723e1375'::uuid, 'connector', E'dp2110-s4-bk', E'DP21系列 航空插头 4芯直式电缆母插头 全黑色 焊线式 电缆直径7-12mm', E'DP2110/S4-BK', '圆形连接器', E'DP2110/SX-BK', null, '{}'::jsonb, 6530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯直式电缆母插头 全黑色 焊线式 电缆直径7-12mm', E'["DP2110/S4-BK","DP21",4,"female"]', 0, '元/个', 5.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s4-bk' and c.id = '85a32c83-a408-526b-98d9-4f10723e1375'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('880f01ed-d669-5d1e-8407-d567bd8e300c'::uuid, 'connector', E'dp2110-s5', E'DP21系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S5', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S5","DP21",5,"female"]', 0, '元/个', 5.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s5' and c.id = '880f01ed-d669-5d1e-8407-d567bd8e300c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f01446d8-011d-5c2f-a105-f7b5487ff423'::uuid, 'connector', E'dp2110-s5b', E'DP21系列 航空插头 5B芯(2大+3小针)直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S5B', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5B芯(2大+3小针)直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S5B","DP21",5,"female"]', 0, '元/个', 5.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s5b' and c.id = 'f01446d8-011d-5c2f-a105-f7b5487ff423'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4dbb23dc-4cf3-565a-84f0-51f16a3dd43a'::uuid, 'connector', E'dp2110-s5c', E'DP21系列 航空插头 5C芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S5C', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 5C芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S5C","DP21",5,"female"]', 0, '元/个', 5.296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s5c' and c.id = '4dbb23dc-4cf3-565a-84f0-51f16a3dd43a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d2fd08dd-5f96-5d27-b0eb-d4f6073356ed'::uuid, 'connector', E'dp2110-s7', E'DP21系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S7', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S7","DP21",7,"female"]', 0, '元/个', 6.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s7' and c.id = 'd2fd08dd-5f96-5d27-b0eb-d4f6073356ed'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('57d95f66-434c-574a-8408-78788f97e10b'::uuid, 'connector', E'dp2110-s7-zt', E'DP2110/S7 7芯主体母插头 焊线式 灌胶(无外壳)', E'DP2110/S7-ZT', '圆形连接器', E'DP2110/S7-ZT', null, '{}'::jsonb, 6580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP2110/S7 7芯主体母插头 焊线式 灌胶(无外壳)', E'["DP2110/S7-ZT","DP21",7,"female"]', 0, '元/个', 6.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s7-zt' and c.id = '57d95f66-434c-574a-8408-78788f97e10b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('df85a93f-9013-572e-9563-ca733aed21c0'::uuid, 'connector', E'dp2110-s8', E'DP21系列 航空插头 8芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S8', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 8芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S8","DP21",8,"female"]', 0, '元/个', 6.5, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s8' and c.id = 'df85a93f-9013-572e-9563-ca733aed21c0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4a4a54e3-f129-5db8-b39e-88abf0767019'::uuid, 'connector', E'dp2110-s9', E'DP21系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径7-12mm', E'DP2110/S9', '圆形连接器', E'DP2110/SX', null, '{}'::jsonb, 6600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2110/S9","DP21",9,"female"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2110-s9' and c.id = '4a4a54e3-f129-5db8-b39e-88abf0767019'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eaf8c299-8f44-50da-bc26-5ab19f0350b6'::uuid, 'connector', E'dp2111-p12', E'DP21系列 航空插座 12芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P12', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P12","DP21",12,"male"]', 0, '元/个', 8.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p12' and c.id = 'eaf8c299-8f44-50da-bc26-5ab19f0350b6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d41697f3-b581-5847-bd45-56f7ee571947'::uuid, 'connector', E'dp2111-p2', E'DP21系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P2', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P2","DP21",2,"male"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p2' and c.id = 'd41697f3-b581-5847-bd45-56f7ee571947'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('75e4b13e-6678-5ee7-b092-28a687f5f819'::uuid, 'connector', E'dp2111-p3', E'DP21系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P3', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P3","DP21",3,"male"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p3' and c.id = '75e4b13e-6678-5ee7-b092-28a687f5f819'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4b7f2173-6702-5b3e-ade2-33af5c35700a'::uuid, 'connector', E'dp2111-p4', E'DP21系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P4', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P4","DP21",4,"male"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p4' and c.id = '4b7f2173-6702-5b3e-ade2-33af5c35700a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1863f035-da86-570d-94b7-1c253ad2124a'::uuid, 'connector', E'dp2111-p5', E'DP21系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P5', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P5","DP21",5,"male"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p5' and c.id = '1863f035-da86-570d-94b7-1c253ad2124a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('769da56a-081a-50d4-86d8-1ddf754ac3d7'::uuid, 'connector', E'dp2111-p5b', E'DP21系列 航空插座 5B芯(2大+3小针)电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P5B', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6660, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P5B","DP21",5,"male"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p5b' and c.id = '769da56a-081a-50d4-86d8-1ddf754ac3d7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0ce82ba7-50b3-57d5-91eb-e31931bf795e'::uuid, 'connector', E'dp2111-p5c', E'DP21系列 航空插座 5C芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P5C', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6670, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5C芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P5C","DP21",5,"male"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p5c' and c.id = '0ce82ba7-50b3-57d5-91eb-e31931bf795e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4c2d9bd8-22c0-5bfa-bc14-551e27a91668'::uuid, 'connector', E'dp2111-p7', E'DP21系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P7', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6680, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P7","DP21",7,"male"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p7' and c.id = '4c2d9bd8-22c0-5bfa-bc14-551e27a91668'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('21ddf67f-402b-5c76-873b-cacd3b764d55'::uuid, 'connector', E'dp2111-p8', E'DP21系列 航空插座 8芯 电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P8', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6690, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P8","DP21",8,"male"]', 0, '元/个', 7.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p8' and c.id = '21ddf67f-402b-5c76-873b-cacd3b764d55'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('30732238-f6c7-5cb6-a85c-1edbbfe3b5ac'::uuid, 'connector', E'dp2111-p9', E'DP21系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径7-12mm', E'DP2111/P9', '圆形连接器', E'DP2111/PX', null, '{}'::jsonb, 6700, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径7-12mm', E'["DP2111/P9","DP21",9,"male"]', 0, '元/个', 7.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-p9' and c.id = '30732238-f6c7-5cb6-a85c-1edbbfe3b5ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e29ad27e-995f-5398-bde9-e6404c97ab75'::uuid, 'connector', E'dp2111-s12', E'DP21系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S12', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6710, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S12","DP21",12,"female"]', 0, '元/个', 8.096, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s12' and c.id = 'e29ad27e-995f-5398-bde9-e6404c97ab75'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8bf3fec4-de2e-55aa-b38a-36ac9ee12c0a'::uuid, 'connector', E'dp2111-s2', E'DP21系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S2', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6720, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S2","DP21",2,"female"]', 0, '元/个', 5.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s2' and c.id = '8bf3fec4-de2e-55aa-b38a-36ac9ee12c0a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('123f310f-2e7e-5357-b619-6db43ba7c53f'::uuid, 'connector', E'dp2111-s3', E'DP21系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S3', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6730, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S3","DP21",3,"female"]', 0, '元/个', 6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s3' and c.id = '123f310f-2e7e-5357-b619-6db43ba7c53f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f3bf36f1-c106-5500-86ca-b2dad82c6f95'::uuid, 'connector', E'dp2111-s4', E'DP21系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S4', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6740, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S4","DP21",4,"female"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s4' and c.id = 'f3bf36f1-c106-5500-86ca-b2dad82c6f95'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1ebc6e2c-bbb3-5325-80b8-64f163455471'::uuid, 'connector', E'dp2111-s4-gk', E'DP21系列 航空插座 4芯电缆对接母插座(绿色外壳) 焊线式 电缆直径7-12mm', E'DP2111/S4-GK', '圆形连接器', E'DP2111/SX-GK', null, '{}'::jsonb, 6750, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 4芯电缆对接母插座(绿色外壳) 焊线式 电缆直径7-12mm', E'["DP2111/S4-GK","DP21",4,"female"]', 0, '元/个', 6.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s4-gk' and c.id = '1ebc6e2c-bbb3-5325-80b8-64f163455471'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fd7f8c02-b510-533a-9fc6-d5626cc27fe1'::uuid, 'connector', E'dp2111-s5', E'DP21系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S5', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6760, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S5","DP21",5,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s5' and c.id = 'fd7f8c02-b510-533a-9fc6-d5626cc27fe1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b6d13cb9-993a-5b1f-98e5-ad31dd9f3281'::uuid, 'connector', E'dp2111-s5-bk', E'DP21系列 航空插座 5芯电缆对接母插座(黑色外壳) 焊线式 电缆直径7-12mm', E'DP2111/S5-BK', '圆形连接器', E'DP2111/SX-BK', null, '{}'::jsonb, 6770, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5芯电缆对接母插座(黑色外壳) 焊线式 电缆直径7-12mm', E'["DP2111/S5-BK","DP21",5,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s5-bk' and c.id = 'b6d13cb9-993a-5b1f-98e5-ad31dd9f3281'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f2894473-3a33-5523-9641-e59ef326c578'::uuid, 'connector', E'dp2111-s5b', E'DP21系列 航空插座 5B芯(2大+3小针)电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S5B', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6780, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5B芯(2大+3小针)电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S5B","DP21",5,"female"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s5b' and c.id = 'f2894473-3a33-5523-9641-e59ef326c578'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1db5fee5-0ac4-5ca0-b70c-c90b51e77c0e'::uuid, 'connector', E'dp2111-s5c', E'DP21系列 航空插座 5C芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S5C', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6790, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 5C芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S5C","DP21",5,"female"]', 0, '元/个', 6.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s5c' and c.id = '1db5fee5-0ac4-5ca0-b70c-c90b51e77c0e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('526ef0e6-1d40-54dc-8a08-c13aa0eb5256'::uuid, 'connector', E'dp2111-s6b', E'DP21系列 航空插座 6B芯(2大+4小针)电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S6B', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6800, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":6,"rowCount":1,"shielded":false,"matingCyclesMin":500}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 6B芯(2大+4小针)电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S6B","DP21",6,"female"]', 0, '元/个', 7.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s6b' and c.id = '526ef0e6-1d40-54dc-8a08-c13aa0eb5256'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e87c48b5-4a0e-5797-9e13-b4d094f13f52'::uuid, 'connector', E'dp2111-s7', E'DP21系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S7', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6810, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S7","DP21",7,"female"]', 0, '元/个', 6.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s7' and c.id = 'e87c48b5-4a0e-5797-9e13-b4d094f13f52'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3a2e901c-a887-58d7-b839-a58b16db681a'::uuid, 'connector', E'dp2111-s8', E'DP21系列 航空插座 8芯 电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S8', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6820, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 8芯 电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S8","DP21",8,"female"]', 0, '元/个', 7.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s8' and c.id = '3a2e901c-a887-58d7-b839-a58b16db681a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1a1d0a8c-e3d6-50c9-a91c-b8411aa618f3'::uuid, 'connector', E'dp2111-s9', E'DP21系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径7-12mm', E'DP2111/S9', '圆形连接器', E'DP2111/SX', null, '{}'::jsonb, 6830, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径7-12mm', E'["DP2111/S9","DP21",9,"female"]', 0, '元/个', 7.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2111-s9' and c.id = '1a1d0a8c-e3d6-50c9-a91c-b8411aa618f3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('453a0b84-2568-5661-a068-7f988a359cd3'::uuid, 'connector', E'dp2116-p2', E'DP21系列 航空插头 2芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'DP2116/P2', '圆形连接器', E'DP2116/PX', null, '{}'::jsonb, 6840, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 2芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2116/P2","DP21",2,"male"]', 0, '元/个', 6.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p2' and c.id = '453a0b84-2568-5661-a068-7f988a359cd3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('effb52dd-12ab-5705-a667-8d9d47c26f88'::uuid, 'connector', E'dp2116-p3', E'DP21系列 航空插头 3芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'DP2116/P3', '圆形连接器', E'DP2116/PX', null, '{}'::jsonb, 6850, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2116/P3","DP21",3,"male"]', 0, '元/个', 6.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p3' and c.id = 'effb52dd-12ab-5705-a667-8d9d47c26f88'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('937a1b84-0995-55ce-9d33-304c161a0e62'::uuid, 'connector', E'dp2116-p4', E'DP21系列 航空插头 4芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'DP2116/P4', '圆形连接器', E'DP2116/PX', null, '{}'::jsonb, 6860, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 4芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2116/P4","DP21",4,"male"]', 0, '元/个', 7.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p4' and c.id = '937a1b84-0995-55ce-9d33-304c161a0e62'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c806d6a7-a172-50b8-b2d5-371d8ad459b3'::uuid, 'connector', E'dp2116-p7', E'DP21系列 航空插头 7芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'DP2116/P7', '圆形连接器', E'DP2116/PX', null, '{}'::jsonb, 6870, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 7芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2116/P7","DP21",7,"male"]', 0, '元/个', 8.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p7' and c.id = 'c806d6a7-a172-50b8-b2d5-371d8ad459b3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ed8a57b6-8b91-5f76-ae1e-b4ebf90331e5'::uuid, 'connector', E'dp2116-p8', E'DP21系列 航空插头 8芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'DP2116/P8', '圆形连接器', E'DP2116/PX', null, '{}'::jsonb, 6880, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 8芯弯式电缆公插头 焊线式 电缆直径7-12mm', E'["DP2116/P8","DP21",8,"male"]', 0, '元/个', 8.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-p8' and c.id = 'ed8a57b6-8b91-5f76-ae1e-b4ebf90331e5'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bb5b3f84-7853-5474-88bd-aab3f4511963'::uuid, 'connector', E'dp2116-s3', E'DP21系列 航空插头 3芯弯式电缆母插头 焊线式 电缆直径7-12mm', E'DP2116/S3', '圆形连接器', E'DP2116/SX', null, '{}'::jsonb, 6890, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 3芯弯式电缆母插头 焊线式 电缆直径7-12mm', E'["DP2116/S3","DP21",3,"female"]', 0, '元/个', 6.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s3' and c.id = 'bb5b3f84-7853-5474-88bd-aab3f4511963'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ad25ba32-fdca-5c45-a75f-185f8c407f70'::uuid, 'connector', E'dp2116-s8', E'DP21系列 航空插头 8芯弯式电缆母插头 焊线式 螺纹锁紧 电缆直径7-12mm', E'DP2116/S8', '圆形连接器', E'DP2116/SX', null, '{}'::jsonb, 6900, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP21","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":16,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP21系列 航空插头 8芯弯式电缆母插头 焊线式 螺纹锁紧 电缆直径7-12mm', E'["DP2116/S8","DP21",8,"female"]', 0, '元/个', 8.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2116-s8' and c.id = 'ad25ba32-fdca-5c45-a75f-185f8c407f70'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0472d0b0-f6b6-5d04-9f9b-9bfa613bbca0'::uuid, 'connector', E'dp2910-p10', E'DP29系列 航空插头 10芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P10', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6910, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P10","DP29",10,"male"]', 0, '元/个', 10.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p10' and c.id = '0472d0b0-f6b6-5d04-9f9b-9bfa613bbca0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd09ab00-6faf-582b-ace8-df9cf226b3aa'::uuid, 'connector', E'dp2910-p10b', E'DP29系列 航空插头 10B芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P10B', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6920, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10B芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P10B","DP29",10,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p10b' and c.id = 'dd09ab00-6faf-582b-ace8-df9cf226b3aa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d851ca71-e108-5246-adae-14769fb964f1'::uuid, 'connector', E'dp2910-p12', E'DP29系列 航空插座 12芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P12', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6930, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P12","DP29",12,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p12' and c.id = 'd851ca71-e108-5246-adae-14769fb964f1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dec3f7bd-2af0-54b5-a09a-146f8af18ead'::uuid, 'connector', E'dp2910-p16', E'DP29系列 航空插头 16芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P16', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6940, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 16芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P16","DP29",16,"male"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p16' and c.id = 'dec3f7bd-2af0-54b5-a09a-146f8af18ead'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('843bd1ac-8d8e-5d07-abf8-c2b79ba1202b'::uuid, 'connector', E'dp2910-p17', E'DP29系列 航空插头 17芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P17', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6950, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 17芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P17","DP29",17,"male"]', 0, '元/个', 12, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p17' and c.id = '843bd1ac-8d8e-5d07-abf8-c2b79ba1202b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('74b7d174-cc4a-580a-9c28-d14c639be8d2'::uuid, 'connector', E'dp2910-p2', E'DP29系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P2', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6960, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P2","DP29",2,"male"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p2' and c.id = '74b7d174-cc4a-580a-9c28-d14c639be8d2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3195d98a-6717-5d4b-aa94-d53a5692202e'::uuid, 'connector', E'dp2910-p20', E'DP29系列 航空插头 20芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P20', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6970, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 20芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P20","DP29",20,"male"]', 0, '元/个', 11.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p20' and c.id = '3195d98a-6717-5d4b-aa94-d53a5692202e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('46d45d5c-8c46-5025-a57c-3b000c5063fb'::uuid, 'connector', E'dp2910-p20-sr', E'DP29系列 航空插头 20芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P20-SR', '圆形连接器', E'DP2910/PX-SR', null, '{}'::jsonb, 6980, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":20,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 20芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P20-SR","DP29",20,"male"]', 0, '元/个', 11.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p20-sr' and c.id = '46d45d5c-8c46-5025-a57c-3b000c5063fb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('30d11477-ff9d-571d-b806-dee43f5464fc'::uuid, 'connector', E'dp2910-p24', E'DP29系列 航空插头 24芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P24', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 6990, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 24芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P24","DP29",24,"male"]', 0, '元/个', 12, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p24' and c.id = '30d11477-ff9d-571d-b806-dee43f5464fc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b35a3264-bd4d-51ae-b9a3-3a3c44817c09'::uuid, 'connector', E'dp2910-p26', E'DP29系列 航空插头 26芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P26', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7000, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 26芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P26","DP29",26,"male"]', 0, '元/个', 12.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p26' and c.id = 'b35a3264-bd4d-51ae-b9a3-3a3c44817c09'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3f090b67-41e3-5ad6-8a5a-d0b61ca0a667'::uuid, 'connector', E'dp2910-p3', E'DP29系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P3', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7010, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P3","DP29",3,"male"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p3' and c.id = '3f090b67-41e3-5ad6-8a5a-d0b61ca0a667'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6a3c8425-f625-5eaf-b039-ca81f4ef544c'::uuid, 'connector', E'dp2910-p35', E'DP29系列 航空插头 35芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P35', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7020, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 35芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P35","DP29",35,"male"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p35' and c.id = '6a3c8425-f625-5eaf-b039-ca81f4ef544c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('12ec459f-6775-51ce-a899-0bad2e87cc41'::uuid, 'connector', E'dp2910-p4', E'DP29系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P4', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7030, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P4","DP29",4,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p4' and c.id = '12ec459f-6775-51ce-a899-0bad2e87cc41'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c6747ad0-8081-5f8a-8c97-2bab784e8436'::uuid, 'connector', E'dp2910-p4-bk', E'DP29系列 航空插头 4芯直式电缆公插头 黑色 焊线式 电缆直径13-16mm', E'DP2910/P4-BK', '圆形连接器', E'DP2910/PX-BK', null, '{}'::jsonb, 7040, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯直式电缆公插头 黑色 焊线式 电缆直径13-16mm', E'["DP2910/P4-BK","DP29",4,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p4-bk' and c.id = 'c6747ad0-8081-5f8a-8c97-2bab784e8436'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5c104c5a-b98d-5cf1-9ad2-4b0db5fd0f99'::uuid, 'connector', E'dp2910-p5-5-sr', E'DP29系列 航空插头 5芯直式电缆公插头 焊线式 定制款 线径6mm/pin', E'DP2910/P5-5-SR', '圆形连接器', E'DP2910/P5-5-SR', null, '{}'::jsonb, 7050, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 5芯直式电缆公插头 焊线式 定制款 线径6mm/pin', E'["DP2910/P5-5-SR","DP29",5,"male"]', 0, '元/个', 15, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p5-5-sr' and c.id = '5c104c5a-b98d-5cf1-9ad2-4b0db5fd0f99'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd4bfa78-b512-5e73-84ca-99aec88916c3'::uuid, 'connector', E'dp2910-p7', E'DP29系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P7', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7060, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P7","DP29",7,"male"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p7' and c.id = 'dd4bfa78-b512-5e73-84ca-99aec88916c3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6b5615de-75ae-5f01-a29f-3828528b413b'::uuid, 'connector', E'dp2910-p7-7', E'DP29系列 7芯直式电缆公插头 焊接式不带波纹管快插结构 定制款', E'DP2910/P7-7', '圆形连接器', E'DP2910/P7-7', null, '{}'::jsonb, 7070, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆公插头 焊接式不带波纹管快插结构 定制款', E'["DP2910/P7-7","DP29",7,"male"]', 0, '元/个', 14.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p7-7' and c.id = '6b5615de-75ae-5f01-a29f-3828528b413b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3eaa5e40-99ff-5d1e-b31d-a11e740d4592'::uuid, 'connector', E'dp2910-p7-8', E'DP29系列 7芯直式电缆公插头 焊接式带AD25波纹管快插结构 定制款', E'DP2910/P7-8', '圆形连接器', E'DP2910/P7-8', null, '{}'::jsonb, 7080, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆公插头 焊接式带AD25波纹管快插结构 定制款', E'["DP2910/P7-8","DP29",7,"male"]', 0, '元/个', 16.28, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p7-8' and c.id = '3eaa5e40-99ff-5d1e-b31d-a11e740d4592'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('37f47d98-8808-504c-95a1-c93e5db43a7d'::uuid, 'connector', E'dp2910-p8', E'DP29系列 航空插头 8芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P8', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7090, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 8芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P8","DP29",8,"male"]', 0, '元/个', 9.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p8' and c.id = '37f47d98-8808-504c-95a1-c93e5db43a7d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a2d4fec4-a714-572b-8684-2558ca35121d'::uuid, 'connector', E'dp2910-p8b', E'DP29系列 航空插头 8B芯(2大6小针)直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P8B', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7100, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 8B芯(2大6小针)直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P8B","DP29",8,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p8b' and c.id = 'a2d4fec4-a714-572b-8684-2558ca35121d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0250dfb7-e93d-578d-84c6-9e40aedfffdb'::uuid, 'connector', E'dp2910-p9', E'DP29系列 航空插头 9芯(4大+5小针)直式电缆公插头 焊线式 电缆直径13-16mm', E'DP2910/P9', '圆形连接器', E'DP2910/PX', null, '{}'::jsonb, 7110, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 9芯(4大+5小针)直式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2910/P9","DP29",9,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-p9' and c.id = '0250dfb7-e93d-578d-84c6-9e40aedfffdb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9fbc376a-b658-5ed3-8515-647495734730'::uuid, 'connector', E'dp2910-s10', E'DP29系列 航空插头 10芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S10', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7120, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S10","DP29",10,"female"]', 0, '元/个', 10.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s10' and c.id = '9fbc376a-b658-5ed3-8515-647495734730'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3e3f4d07-fcbc-5673-8ddf-af00c77250d2'::uuid, 'connector', E'dp2910-s10b', E'DP29系列 航空插头 10B芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S10B', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7130, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 10B芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S10B","DP29",10,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s10b' and c.id = '3e3f4d07-fcbc-5673-8ddf-af00c77250d2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b249be20-0537-51e2-a4c1-d0f7492e3c21'::uuid, 'connector', E'dp2910-s12', E'DP29系列 航空插座 12芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S12', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7140, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S12","DP29",12,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s12' and c.id = 'b249be20-0537-51e2-a4c1-d0f7492e3c21'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ab52f1a6-7a04-57cd-b399-238af2be8acf'::uuid, 'connector', E'dp2910-s16', E'DP29系列 航空插头 16芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S16', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7150, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 16芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S16","DP29",16,"female"]', 0, '元/个', 11.8, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s16' and c.id = 'ab52f1a6-7a04-57cd-b399-238af2be8acf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a5abaf9b-3639-5d57-b09f-820269e5db1e'::uuid, 'connector', E'dp2910-s17', E'DP29系列 航空插头 17芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S17', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7160, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 17芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S17","DP29",17,"female"]', 0, '元/个', 12, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s17' and c.id = 'a5abaf9b-3639-5d57-b09f-820269e5db1e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('40ade627-212e-5c50-9447-d391f988bead'::uuid, 'connector', E'dp2910-s2', E'DP29系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S2', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7170, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S2","DP29",2,"female"]', 0, '元/个', 8.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s2' and c.id = '40ade627-212e-5c50-9447-d391f988bead'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cc4e95ba-72e3-594f-b616-50f8922d447b'::uuid, 'connector', E'dp2910-s20', E'DP29系列 航空插头 20芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S20', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7180, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 20芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S20","DP29",20,"female"]', 0, '元/个', 11.104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s20' and c.id = 'cc4e95ba-72e3-594f-b616-50f8922d447b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d1b90a29-d85a-5981-8bac-94f5d5ffac53'::uuid, 'connector', E'dp2910-s24', E'DP29系列 航空插头 24芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S24', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7190, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 24芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S24","DP29",24,"female"]', 0, '元/个', 12, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s24' and c.id = 'd1b90a29-d85a-5981-8bac-94f5d5ffac53'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('756ae89f-e393-5e9f-b369-a6266aea9fa0'::uuid, 'connector', E'dp2910-s26', E'DP29系列 航空插头 26芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S26', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7200, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 26芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S26","DP29",26,"female"]', 0, '元/个', 12.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s26' and c.id = '756ae89f-e393-5e9f-b369-a6266aea9fa0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3c1efbd3-f23c-53c4-ac44-1b959ee01e76'::uuid, 'connector', E'dp2910-s3', E'DP29系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S3', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7210, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S3","DP29",3,"female"]', 0, '元/个', 9.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s3' and c.id = '3c1efbd3-f23c-53c4-ac44-1b959ee01e76'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4ec8d0ff-e9c7-5fe0-a8f4-8d42a45b4bcf'::uuid, 'connector', E'dp2910-s35', E'DP29系列 航空插头 35芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S35', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7220, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 35芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S35","DP29",35,"female"]', 0, '元/个', 14, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s35' and c.id = '4ec8d0ff-e9c7-5fe0-a8f4-8d42a45b4bcf'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('63c7b707-b732-52ba-aecc-44e4b5527db6'::uuid, 'connector', E'dp2910-s4', E'DP29系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S4', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7230, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S4","DP29",4,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s4' and c.id = '63c7b707-b732-52ba-aecc-44e4b5527db6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('231d85ea-4951-5c7e-b02b-f1e975f28e2f'::uuid, 'connector', E'dp2910-s7', E'DP29系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S7', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7240, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 7芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S7","DP29",7,"female"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s7' and c.id = '231d85ea-4951-5c7e-b02b-f1e975f28e2f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3d892935-734c-53fd-9922-5ce548106f54'::uuid, 'connector', E'dp2910-s7-7', E'DP29系列 7芯直式电缆母插头 焊接式不带波纹管快插结构 定制款', E'DP2910/S7-7', '圆形连接器', E'DP2910/S7-7', null, '{}'::jsonb, 7250, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆母插头 焊接式不带波纹管快插结构 定制款', E'["DP2910/S7-7","DP29",7,"female"]', 0, '元/个', 14.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s7-7' and c.id = '3d892935-734c-53fd-9922-5ce548106f54'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6192fea8-f602-5375-9758-85b46709d568'::uuid, 'connector', E'dp2910-s7-8', E'DP29系列 7芯直式电缆母插头 焊接式带AD25波纹管快插结构 定制款', E'DP2910/S7-8', '圆形连接器', E'DP2910/S7-8', null, '{}'::jsonb, 7260, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 7芯直式电缆母插头 焊接式带AD25波纹管快插结构 定制款', E'["DP2910/S7-8","DP29",7,"female"]', 0, '元/个', 16.28, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s7-8' and c.id = '6192fea8-f602-5375-9758-85b46709d568'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('69a48ac4-8eeb-54e7-a50f-3b9b69b05bcc'::uuid, 'connector', E'dp2910-s8', E'DP29系列 航空插头 8芯直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S8', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7270, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 8芯直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S8","DP29",8,"female"]', 0, '元/个', 9.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s8' and c.id = '69a48ac4-8eeb-54e7-a50f-3b9b69b05bcc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8a65e54b-f719-56d8-9d97-8ea6d8447ec6'::uuid, 'connector', E'dp2910-s9', E'DP29系列 航空插头 9芯(4大+5小针)直式电缆母插头 焊线式 电缆直径13-16mm', E'DP2910/S9', '圆形连接器', E'DP2910/SX', null, '{}'::jsonb, 7280, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 9芯(4大+5小针)直式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2910/S9","DP29",9,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2910-s9' and c.id = '8a65e54b-f719-56d8-9d97-8ea6d8447ec6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c73ea0a3-8923-5dc4-9bee-aa0d487eb8e9'::uuid, 'connector', E'dp2911-p10', E'DP29系列 航空插座 10芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P10', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7290, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P10","DP29",10,"male"]', 0, '元/个', 10.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p10' and c.id = 'c73ea0a3-8923-5dc4-9bee-aa0d487eb8e9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('51068b05-9cd9-563f-9f82-9b16858d4f3a'::uuid, 'connector', E'dp2911-p10b', E'DP29系列 航空插座 10B芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P10B', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7300, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P10B","DP29",10,"male"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p10b' and c.id = '51068b05-9cd9-563f-9f82-9b16858d4f3a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a99f5825-69a2-5fa7-b811-7c6eb981f585'::uuid, 'connector', E'dp2911-p12', E'DP29系列 航空插座 12芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P12', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7310, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P12","DP29",12,"male"]', 0, '元/个', 10.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p12' and c.id = 'a99f5825-69a2-5fa7-b811-7c6eb981f585'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0ba09f16-41a2-560b-9d0f-62e6aa25e578'::uuid, 'connector', E'dp2911-p16', E'DP29系列 航空插座 16芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P16', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7320, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P16","DP29",16,"male"]', 0, '元/个', 12.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p16' and c.id = '0ba09f16-41a2-560b-9d0f-62e6aa25e578'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('13dd1702-8a17-58a5-8a4b-b66fec6655b6'::uuid, 'connector', E'dp2911-p17', E'DP29系列 航空插座 17芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P17', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7330, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P17","DP29",17,"male"]', 0, '元/个', 12.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p17' and c.id = '13dd1702-8a17-58a5-8a4b-b66fec6655b6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7f483000-8f1e-50df-a53e-0268ba410678'::uuid, 'connector', E'dp2911-p2', E'DP29系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P2', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7340, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P2","DP29",2,"male"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p2' and c.id = '7f483000-8f1e-50df-a53e-0268ba410678'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9b5a7df0-40c1-57db-97eb-650cf926359a'::uuid, 'connector', E'dp2911-p20', E'DP29系列 航空插座 20芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P20', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7350, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P20","DP29",20,"male"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p20' and c.id = '9b5a7df0-40c1-57db-97eb-650cf926359a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('abf2ec49-f427-5df1-9cef-654b5daa8c42'::uuid, 'connector', E'dp2911-p24', E'DP29系列 航空插座 24芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P24', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7360, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P24","DP29",24,"male"]', 0, '元/个', 12.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p24' and c.id = 'abf2ec49-f427-5df1-9cef-654b5daa8c42'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d394d997-5345-5405-a708-221757c3a617'::uuid, 'connector', E'dp2911-p26', E'DP29系列 航空插座 26芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P26', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7370, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P26","DP29",26,"male"]', 0, '元/个', 12.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p26' and c.id = 'd394d997-5345-5405-a708-221757c3a617'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e899f1e8-8c9f-53e4-ab1e-0c2fbc908160'::uuid, 'connector', E'dp2911-p3', E'DP29系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P3', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7380, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P3","DP29",3,"male"]', 0, '元/个', 9.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p3' and c.id = 'e899f1e8-8c9f-53e4-ab1e-0c2fbc908160'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a5590e79-7726-5eeb-bfbb-1f350e247da3'::uuid, 'connector', E'dp2911-p35', E'DP29系列 航空插座 35芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P35', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7390, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P35","DP29",35,"male"]', 0, '元/个', 14.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p35' and c.id = 'a5590e79-7726-5eeb-bfbb-1f350e247da3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f04dae5b-7dde-5970-ac43-aab5d0c037a0'::uuid, 'connector', E'dp2911-p4', E'DP29系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P4', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7400, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P4","DP29",4,"male"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p4' and c.id = 'f04dae5b-7dde-5970-ac43-aab5d0c037a0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2eb4e97d-2f65-5074-a44a-36cb61b7e2d0'::uuid, 'connector', E'dp2911-p7', E'DP29系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P7', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7410, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P7","DP29",7,"male"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p7' and c.id = '2eb4e97d-2f65-5074-a44a-36cb61b7e2d0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2910cc12-333d-5891-8198-88ca1a951dbd'::uuid, 'connector', E'dp2911-p8', E'DP29系列 航空插座 8芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P8', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7420, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P8","DP29",8,"male"]', 0, '元/个', 10.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p8' and c.id = '2910cc12-333d-5891-8198-88ca1a951dbd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8ac0b31a-bffb-528b-80de-d0c0ffb01119'::uuid, 'connector', E'dp2911-p9', E'DP29系列 航空插座 9芯(4大+5小针)电缆对接公插座 焊线式 电缆直径13-16mm', E'DP2911/P9', '圆形连接器', E'DP2911/PX', null, '{}'::jsonb, 7430, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针)电缆对接公插座 焊线式 电缆直径13-16mm', E'["DP2911/P9","DP29",9,"male"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-p9' and c.id = '8ac0b31a-bffb-528b-80de-d0c0ffb01119'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('943310a2-7240-519f-a932-fbd82efbce46'::uuid, 'connector', E'dp2911-s10', E'DP29系列 航空插座 10芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S10', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7440, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S10","DP29",10,"female"]', 0, '元/个', 10.896, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s10' and c.id = '943310a2-7240-519f-a932-fbd82efbce46'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ace166ce-921f-533c-983c-a1b7cdcd6a86'::uuid, 'connector', E'dp2911-s10b', E'DP29系列 航空插座 10B芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S10B', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7450, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":10,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 10B芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S10B","DP29",10,"female"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s10b' and c.id = 'ace166ce-921f-533c-983c-a1b7cdcd6a86'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7b09229c-755e-527b-a726-6cb4312b53c6'::uuid, 'connector', E'dp2911-s12', E'DP29系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S12', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7460, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":12,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S12","DP29",12,"female"]', 0, '元/个', 10.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s12' and c.id = '7b09229c-755e-527b-a726-6cb4312b53c6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9aa63ac2-1b1f-58d4-8eab-4e0875647742'::uuid, 'connector', E'dp2911-s16', E'DP29系列 航空插座 16芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S16', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7470, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":16,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 16芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S16","DP29",16,"female"]', 0, '元/个', 12.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s16' and c.id = '9aa63ac2-1b1f-58d4-8eab-4e0875647742'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b077caea-9f7e-520f-9ed2-a9a0eea6940f'::uuid, 'connector', E'dp2911-s17', E'DP29系列 航空插座 17芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S17', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7480, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":17,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 17芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S17","DP29",17,"female"]', 0, '元/个', 12.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s17' and c.id = 'b077caea-9f7e-520f-9ed2-a9a0eea6940f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e3b29cdc-4b2c-5ef6-9b78-73705296855e'::uuid, 'connector', E'dp2911-s2', E'DP29系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S2', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7490, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":2,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S2","DP29",2,"female"]', 0, '元/个', 9, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s2' and c.id = 'e3b29cdc-4b2c-5ef6-9b78-73705296855e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('405d24de-e4e6-5b08-a4f8-67b396bbfb72'::uuid, 'connector', E'dp2911-s20', E'DP29系列 航空插座 20芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S20', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7500, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":20,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S20","DP29",20,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s20' and c.id = '405d24de-e4e6-5b08-a4f8-67b396bbfb72'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('47234102-5332-5f64-8c2a-a92e962e32c8'::uuid, 'connector', E'dp2911-s20-sr', E'DP29系列 航空插座 20芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S20-SR', '圆形连接器', E'DP2911/SX-SR', null, '{}'::jsonb, 7510, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":20,"rowCount":1,"shielded":false}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 20芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S20-SR","DP29",20,"female"]', 0, '元/个', 11.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s20-sr' and c.id = '47234102-5332-5f64-8c2a-a92e962e32c8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('97d1e5f6-a7ab-52fc-bce4-89fe2085256f'::uuid, 'connector', E'dp2911-s24', E'DP29系列 航空插座 24芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S24', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7520, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 24芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S24","DP29",24,"female"]', 0, '元/个', 12.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s24' and c.id = '97d1e5f6-a7ab-52fc-bce4-89fe2085256f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('92df23f6-c0c2-5020-8f8a-acc305248a11'::uuid, 'connector', E'dp2911-s26', E'DP29系列 航空插座 26芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S26', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7530, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":26,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 26芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S26","DP29",26,"female"]', 0, '元/个', 12.704, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s26' and c.id = '92df23f6-c0c2-5020-8f8a-acc305248a11'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('04751a33-3362-5cf7-896c-c9722ba47dfa'::uuid, 'connector', E'dp2911-s3', E'DP29系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S3', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7540, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":3,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S3","DP29",3,"female"]', 0, '元/个', 9.696, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s3' and c.id = '04751a33-3362-5cf7-896c-c9722ba47dfa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e78f1149-3823-51b4-b5f6-72feb99f25f4'::uuid, 'connector', E'dp2911-s35', E'DP29系列 航空插座 35芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S35', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7550, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 35芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S35","DP29",35,"female"]', 0, '元/个', 14.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s35' and c.id = 'e78f1149-3823-51b4-b5f6-72feb99f25f4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d993321c-776c-5475-90aa-b9602c68741b'::uuid, 'connector', E'dp2911-s4', E'DP29系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S4', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7560, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S4","DP29",4,"female"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s4' and c.id = 'd993321c-776c-5475-90aa-b9602c68741b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a1ff355c-a671-5249-b079-29d9fb027153'::uuid, 'connector', E'dp2911-s5-5-sr', E'DP29系列 航空插座 5芯电缆对接母插座 焊线式 定制款 线径6mm/pin', E'DP2911/S5-5-SR', '圆形连接器', E'DP2911/S5-5-SR', null, '{}'::jsonb, 7570, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":5,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 5芯电缆对接母插座 焊线式 定制款 线径6mm/pin', E'["DP2911/S5-5-SR","DP29",5,"female"]', 0, '元/个', 15.44, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s5-5-sr' and c.id = 'a1ff355c-a671-5249-b079-29d9fb027153'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cd71541c-4325-5dae-a52f-666092fc0d85'::uuid, 'connector', E'dp2911-s7', E'DP29系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S7', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7580, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":7,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S7","DP29",7,"female"]', 0, '元/个', 9.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s7' and c.id = 'cd71541c-4325-5dae-a52f-666092fc0d85'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('892b99ce-2e75-5323-8424-1e692b4d99a1'::uuid, 'connector', E'dp2911-s8', E'DP29系列 航空插座 8芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S8', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7590, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S8","DP29",8,"female"]', 0, '元/个', 10.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s8' and c.id = '892b99ce-2e75-5323-8424-1e692b4d99a1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3db163de-7c00-545a-811e-3765675634c4'::uuid, 'connector', E'dp2911-s8b', E'DP29系列 航空插座 8B芯(2大6小针)电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S8B', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7600, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":8,"rowCount":1,"shielded":false,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 8B芯(2大6小针)电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S8B","DP29",8,"female"]', 0, '元/个', 10.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s8b' and c.id = '3db163de-7c00-545a-811e-3765675634c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5c735564-ace2-59b5-b0d2-67bc5a3c8e00'::uuid, 'connector', E'dp2911-s9', E'DP29系列 航空插座 9芯(4大+5小针)电缆对接母插座 焊线式 电缆直径13-16mm', E'DP2911/S9', '圆形连接器', E'DP2911/SX', null, '{}'::jsonb, 7610, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":9,"rowCount":1,"shielded":false,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插座 9芯(4大+5小针)电缆对接母插座 焊线式 电缆直径13-16mm', E'["DP2911/S9","DP29",9,"female"]', 0, '元/个', 9.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2911-s9' and c.id = '5c735564-ace2-59b5-b0d2-67bc5a3c8e00'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('25bdba5e-791e-5b6b-84d2-ef1ff29cb33b'::uuid, 'connector', E'dp2916-p24', E'DP29系列 航空插头 24芯弯式电缆公插头 焊线式 电缆直径13-16mm', E'DP2916/P24', '圆形连接器', E'DP2916/PX', null, '{}'::jsonb, 7620, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":24,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66+PA","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 24芯弯式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2916/P24","DP29",24,"male"]', 0, '元/个', 13, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p24' and c.id = '25bdba5e-791e-5b6b-84d2-ef1ff29cb33b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('148f5828-3f64-517e-81e0-24683e6fa57f'::uuid, 'connector', E'dp2916-p35', E'DP29系列 航空插头 35芯弯式电缆公插头 焊线式 电缆直径13-16mm', E'DP2916/P35', '圆形连接器', E'DP2916/PX', null, '{}'::jsonb, 7630, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 35芯弯式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2916/P35","DP29",35,"male"]', 0, '元/个', 16.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p35' and c.id = '148f5828-3f64-517e-81e0-24683e6fa57f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cd1a22f2-fe40-53cc-be4f-0ebc04cbb39f'::uuid, 'connector', E'dp2916-p4', E'DP29系列 航空插头 4芯弯式电缆公插头 焊线式 电缆直径13-16mm', E'DP2916/P4', '圆形连接器', E'DP2916/PX', null, '{}'::jsonb, 7640, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"male","series":"DP29","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 4芯弯式电缆公插头 焊线式 电缆直径13-16mm', E'["DP2916/P4","DP29",4,"male"]', 0, '元/个', 10.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-p4' and c.id = 'cd1a22f2-fe40-53cc-be4f-0ebc04cbb39f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6671c7ee-5fc7-5939-849f-5bc03e123ff8'::uuid, 'connector', E'dp2916-s35', E'DP29系列 航空插头 35芯弯式电缆母插头 焊线式 电缆直径13-16mm', E'DP2916/S35', '圆形连接器', E'DP2916/SX', null, '{}'::jsonb, 7650, (select id from public.suppliers where supplier_no = 'A523'), E'{"connectorType":"female","series":"DP29","pinCount":35,"rowCount":1,"shielded":false,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP68","housingMaterial":"PA66","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DP29系列 航空插头 35芯弯式电缆母插头 焊线式 电缆直径13-16mm', E'["DP2916/S35","DP29",35,"female"]', 0, '元/个', 16.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'dp2916-s35' and c.id = '6671c7ee-5fc7-5939-849f-5bc03e123ff8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('338df1c5-6ac9-5c3a-9b0b-489cd16efeaa'::uuid, 'connector', E'ds16j10tq', E'DS16系列 航空插头 10芯公头 直式电缆护套插头 焊线式', E'DS16J10TQ', '圆形连接器', E'DS16JXTQ', null, '{}'::jsonb, 7660, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":10,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 10芯公头 直式电缆护套插头 焊线式', E'["DS16J10TQ","DS16",10,"male"]', 0, '元/个', 6.9472, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j10tq' and c.id = '338df1c5-6ac9-5c3a-9b0b-489cd16efeaa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('92ead67a-3644-5d6c-ae3f-e38e6c23c71d'::uuid, 'connector', E'ds16j2tq', E'DS16系列 航空插头 2芯公头 直式电缆护套插头 焊线式', E'DS16J2TQ', '圆形连接器', E'DS16JXTQ', null, '{}'::jsonb, 7670, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 2芯公头 直式电缆护套插头 焊线式', E'["DS16J2TQ","DS16",2,"male"]', 0, '元/个', 5.0544, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j2tq' and c.id = '92ead67a-3644-5d6c-ae3f-e38e6c23c71d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bdcf0a57-6d50-538a-80a7-f8914b77e529'::uuid, 'connector', E'ds16j3tq', E'DS16系列 航空插头 3芯公头 直式电缆护套插头 焊线式', E'DS16J3TQ', '圆形连接器', E'DS16JXTQ', null, '{}'::jsonb, 7680, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 3芯公头 直式电缆护套插头 焊线式', E'["DS16J3TQ","DS16",3,"male"]', 0, '元/个', 5.2936, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j3tq' and c.id = 'bdcf0a57-6d50-538a-80a7-f8914b77e529'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('24430ed0-5a10-5519-8aaa-94f9ec0a95db'::uuid, 'connector', E'ds16j4tq', E'DS16系列 航空插头 4芯公头 直式电缆护套插头 焊线式', E'DS16J4TQ', '圆形连接器', E'DS16JXTQ', null, '{}'::jsonb, 7690, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 4芯公头 直式电缆护套插头 焊线式', E'["DS16J4TQ","DS16",4,"male"]', 0, '元/个', 5.5328, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j4tq' and c.id = '24430ed0-5a10-5519-8aaa-94f9ec0a95db'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('65536d82-47e7-5bb7-92c1-0966471f83b8'::uuid, 'connector', E'ds16j5tq', E'DS16系列 航空插头 5芯公头 直式电缆护套插头 焊线式', E'DS16J5TQ', '圆形连接器', E'DS16JXTQ', null, '{}'::jsonb, 7700, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":5,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 5芯公头 直式电缆护套插头 焊线式', E'["DS16J5TQ","DS16",5,"male"]', 0, '元/个', 5.7616, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j5tq' and c.id = '65536d82-47e7-5bb7-92c1-0966471f83b8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b24c001f-e444-5bf0-afe0-a20ae90698f0'::uuid, 'connector', E'ds16j7tq', E'DS16系列 航空插头 7芯公头 直式电缆护套插头 焊线式', E'DS16J7TQ', '圆形连接器', E'DS16JXTQ', null, '{}'::jsonb, 7710, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":7,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 7芯公头 直式电缆护套插头 焊线式', E'["DS16J7TQ","DS16",7,"male"]', 0, '元/个', 6.24, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j7tq' and c.id = 'b24c001f-e444-5bf0-afe0-a20ae90698f0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('92996fec-bdb7-543a-a741-c5d4eceedd51'::uuid, 'connector', E'ds16j9tq', E'DS16系列 航空插头 9芯公头 直式电缆护套插头 焊线式', E'DS16J9TQ', '圆形连接器', E'DS16JXTQ', null, '{}'::jsonb, 7720, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS16","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 9芯公头 直式电缆护套插头 焊线式', E'["DS16J9TQ","DS16",9,"male"]', 0, '元/个', 6.7184, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16j9tq' and c.id = '92996fec-bdb7-543a-a741-c5d4eceedd51'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0c5de795-0580-5578-9094-46b37e5bb3d4'::uuid, 'connector', E'ds16k10tq', E'DS16系列 航空插头 10芯母头 直式电缆护套插头 焊线式', E'DS16K10TQ', '圆形连接器', E'DS16KXTQ', null, '{}'::jsonb, 7730, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":10,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 10芯母头 直式电缆护套插头 焊线式', E'["DS16K10TQ","DS16",10,"female"]', 0, '元/个', 6.9472, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k10tq' and c.id = '0c5de795-0580-5578-9094-46b37e5bb3d4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1e5fb2ba-4f62-5184-a782-64642b5a4f84'::uuid, 'connector', E'ds16k2tq', E'DS16系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'DS16K2TQ', '圆形连接器', E'DS16KXTQ', null, '{}'::jsonb, 7740, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'["DS16K2TQ","DS16",2,"female"]', 0, '元/个', 5.0544, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k2tq' and c.id = '1e5fb2ba-4f62-5184-a782-64642b5a4f84'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d6395c46-7a5a-5a28-a36e-621a7d184d78'::uuid, 'connector', E'ds16k3tq', E'DS16系列 航空插头 3芯母头 直式电缆护套插头 焊线式', E'DS16K3TQ', '圆形连接器', E'DS16KXTQ', null, '{}'::jsonb, 7750, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 3芯母头 直式电缆护套插头 焊线式', E'["DS16K3TQ","DS16",3,"female"]', 0, '元/个', 5.2936, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k3tq' and c.id = 'd6395c46-7a5a-5a28-a36e-621a7d184d78'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bdc50718-6593-5d83-8ba4-fa13fb2f8697'::uuid, 'connector', E'ds16k4tq', E'DS16系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'DS16K4TQ', '圆形连接器', E'DS16KXTQ', null, '{}'::jsonb, 7760, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'["DS16K4TQ","DS16",4,"female"]', 0, '元/个', 5.5328, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k4tq' and c.id = 'bdc50718-6593-5d83-8ba4-fa13fb2f8697'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('557a2aa9-cb61-5f34-9260-40248142102c'::uuid, 'connector', E'ds16k5tq', E'DS16系列 航空插头 5芯母头 直式电缆护套插头 焊线式', E'DS16K5TQ', '圆形连接器', E'DS16KXTQ', null, '{}'::jsonb, 7770, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":5,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 5芯母头 直式电缆护套插头 焊线式', E'["DS16K5TQ","DS16",5,"female"]', 0, '元/个', 5.7616, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k5tq' and c.id = '557a2aa9-cb61-5f34-9260-40248142102c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('151afe5c-3bcc-5c46-8680-66577878aa8f'::uuid, 'connector', E'ds16k7tq', E'DS16系列 航空插头 7芯母头 直式电缆护套插头 焊线式', E'DS16K7TQ', '圆形连接器', E'DS16KXTQ', null, '{}'::jsonb, 7780, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":7,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 7芯母头 直式电缆护套插头 焊线式', E'["DS16K7TQ","DS16",7,"female"]', 0, '元/个', 6.24, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k7tq' and c.id = '151afe5c-3bcc-5c46-8680-66577878aa8f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9e76e5e5-cb44-53e8-be92-d5d6d9847108'::uuid, 'connector', E'ds16k9tq', E'DS16系列 航空插头 9芯母头 直式电缆护套插头 焊线式', E'DS16K9TQ', '圆形连接器', E'DS16KXTQ', null, '{}'::jsonb, 7790, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插头 9芯母头 直式电缆护套插头 焊线式', E'["DS16K9TQ","DS16",9,"female"]', 0, '元/个', 6.7184, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k9tq' and c.id = '9e76e5e5-cb44-53e8-be92-d5d6d9847108'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7f8550b8-5152-5663-be4a-7238f67a53a4'::uuid, 'connector', E'ds16k9zq', E'DS16系列 航空插座 9芯母头 电缆对接插座 焊线式', E'DS16K9ZQ', '圆形连接器', E'DS16KXZQ', null, '{}'::jsonb, 7800, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS16","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS16系列 航空插座 9芯母头 电缆对接插座 焊线式', E'["DS16K9ZQ","DS16",9,"female"]', 0, '元/个', 7.152, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds16k9zq' and c.id = '7f8550b8-5152-5663-be4a-7238f67a53a4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b1ea856c-d7be-5b86-9a90-36f715b4b5e6'::uuid, 'connector', E'ds20j12tq', E'DS20系列 航空插头 12芯公头 直式电缆护套插头 焊线式', E'DS20J12TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7810, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":12,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 12芯公头 直式电缆护套插头 焊线式', E'["DS20J12TQ","DS20",12,"male"]', 0, '元/个', 9.4224, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j12tq' and c.id = 'b1ea856c-d7be-5b86-9a90-36f715b4b5e6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5c8d9f22-043f-5c2a-bc2a-5e17c270e320'::uuid, 'connector', E'ds20j15tq', E'DS20系列 航空插头 15芯公头 直式电缆护套插头 焊线式', E'DS20J15TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7820, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":15,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 15芯公头 直式电缆护套插头 焊线式', E'["DS20J15TQ","DS20",15,"male"]', 0, '元/个', 10.1296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j15tq' and c.id = '5c8d9f22-043f-5c2a-bc2a-5e17c270e320'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a487071e-87ac-531c-b5bc-84e1cc5ea979'::uuid, 'connector', E'ds20j2tq', E'DS20系列 航空插头 2芯公头 直式电缆护套插头 焊线式', E'DS20J2TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7830, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 2芯公头 直式电缆护套插头 焊线式', E'["DS20J2TQ","DS20",2,"male"]', 0, '元/个', 6.8328, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j2tq' and c.id = 'a487071e-87ac-531c-b5bc-84e1cc5ea979'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('302d6d31-0565-5f00-b596-d80014e97370'::uuid, 'connector', E'ds20j3tq', E'DS20系列 航空插头 3芯公头 直式电缆护套插头 焊线式', E'DS20J3TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7840, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 3芯公头 直式电缆护套插头 焊线式', E'["DS20J3TQ","DS20",3,"male"]', 0, '元/个', 7.1864, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j3tq' and c.id = '302d6d31-0565-5f00-b596-d80014e97370'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6ef36125-134d-5168-918d-8c4fac362e0e'::uuid, 'connector', E'ds20j4tq', E'DS20系列 航空插头 4芯公头 直式电缆护套插头 焊线式', E'DS20J4TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7850, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 4芯公头 直式电缆护套插头 焊线式', E'["DS20J4TQ","DS20",4,"male"]', 0, '元/个', 7.54, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j4tq' and c.id = '6ef36125-134d-5168-918d-8c4fac362e0e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dffc8038-662a-5a6a-8d91-915d25826f64'::uuid, 'connector', E'ds20j4zq', E'DS20系列 航空插座 4芯公头 电缆对接插座ZQ 焊线式', E'DS20J4ZQ', '圆形连接器', E'DS20J4ZQ', null, '{}'::jsonb, 7860, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 4芯公头 电缆对接插座ZQ 焊线式', E'["DS20J4ZQ","DS20",4,"female"]', 0, '元/个', 8.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j4zq' and c.id = 'dffc8038-662a-5a6a-8d91-915d25826f64'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('66fbe098-3cd7-52b5-bb7e-1b1e526da5f1'::uuid, 'connector', E'ds20j5tq', E'DS20系列 航空插头 5芯公头 直式电缆护套插头 焊线式', E'DS20J5TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7870, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":5,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 5芯公头 直式电缆护套插头 焊线式', E'["DS20J5TQ","DS20",5,"male"]', 0, '元/个', 7.7688, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j5tq' and c.id = '66fbe098-3cd7-52b5-bb7e-1b1e526da5f1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('840394ca-ff96-54e1-86df-c80a2dcb8190'::uuid, 'connector', E'ds20j6tq', E'DS20系列 航空插头 6芯(4大+2小针)公头 直式电缆护套插头 焊线式', E'DS20J6TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7880, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":6,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 6芯(4大+2小针)公头 直式电缆护套插头 焊线式', E'["DS20J6TQ","DS20",6,"male"]', 0, '元/个', 8.008, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j6tq' and c.id = '840394ca-ff96-54e1-86df-c80a2dcb8190'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('20eb6a12-7dca-5f8f-aa44-f54bfad08f40'::uuid, 'connector', E'ds20j6ts', E'DS20系列 航空插头 6芯(4大+2小针)公头 弯式双压板电缆插头TS 焊线式', E'DS20J6TS', '圆形连接器', E'DS20JXTS', null, '{}'::jsonb, 7890, (select id from public.suppliers where supplier_no = 'G50145_LS'), E'{"connectorType":"male","series":"DS20","pinCount":6,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 6芯(4大+2小针)公头 弯式双压板电缆插头TS 焊线式', E'["DS20J6TS","DS20",6,"male"]', 0, '元/个', 11.08, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j6ts' and c.id = '20eb6a12-7dca-5f8f-aa44-f54bfad08f40'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a0ac9ce4-b886-5f59-a604-7991f1766e17'::uuid, 'connector', E'ds20j7tq', E'DS20系列 航空插头 7芯公头 直式电缆护套插头 焊线式', E'DS20J7TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7900, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":7,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 7芯公头 直式电缆护套插头 焊线式', E'["DS20J7TQ","DS20",7,"male"]', 0, '元/个', 8.2472, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j7tq' and c.id = 'a0ac9ce4-b886-5f59-a604-7991f1766e17'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e9df1047-7d6e-5b2d-baa3-c41d94587030'::uuid, 'connector', E'ds20j8tq', E'DS20系列 航空插头 8芯公头 直式电缆护套插头 焊线式', E'DS20J8TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7910, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":8,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 8芯公头 直式电缆护套插头 焊线式', E'["DS20J8TQ","DS20",8,"male"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j8tq' and c.id = 'e9df1047-7d6e-5b2d-baa3-c41d94587030'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5362e9db-1a05-51d0-8a1b-eee9c1497d44'::uuid, 'connector', E'ds20j9tq', E'DS20系列 航空插头 9芯公头 直式电缆护套插头 焊线式', E'DS20J9TQ', '圆形连接器', E'DS20JXTQ', null, '{}'::jsonb, 7920, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS20","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 9芯公头 直式电缆护套插头 焊线式', E'["DS20J9TQ","DS20",9,"male"]', 0, '元/个', 8.7152, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20j9tq' and c.id = '5362e9db-1a05-51d0-8a1b-eee9c1497d44'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('51349ac9-0836-5d3f-accd-13f2f5f26f90'::uuid, 'connector', E'ds20k12tq', E'DS20系列 航空插头 12芯母头 直式电缆护套插头 焊线式', E'DS20K12TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 7930, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":12,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 12芯母头 直式电缆护套插头 焊线式', E'["DS20K12TQ","DS20",12,"female"]', 0, '元/个', 9.4224, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k12tq' and c.id = '51349ac9-0836-5d3f-accd-13f2f5f26f90'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e344e410-664c-58f8-a818-2849c2ff6b5c'::uuid, 'connector', E'ds20k15tq', E'DS20系列 航空插头 15芯母头 直式电缆护套插头 焊线式', E'DS20K15TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 7940, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":15,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 15芯母头 直式电缆护套插头 焊线式', E'["DS20K15TQ","DS20",15,"female"]', 0, '元/个', 10.1296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k15tq' and c.id = 'e344e410-664c-58f8-a818-2849c2ff6b5c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('582f622a-706c-52ca-a330-74ded935286e'::uuid, 'connector', E'ds20k2tq', E'DS20系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'DS20K2TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 7950, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'["DS20K2TQ","DS20",2,"female"]', 0, '元/个', 6.8328, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k2tq' and c.id = '582f622a-706c-52ca-a330-74ded935286e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6c0426ff-dee8-5b05-b8a1-bebe2120de36'::uuid, 'connector', E'ds20k3tq', E'DS20系列 航空插头 3芯母头 直式电缆护套插头 焊线式', E'DS20K3TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 7960, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 3芯母头 直式电缆护套插头 焊线式', E'["DS20K3TQ","DS20",3,"female"]', 0, '元/个', 7.1864, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k3tq' and c.id = '6c0426ff-dee8-5b05-b8a1-bebe2120de36'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e2a1e134-c75d-5109-bf55-9772870f6317'::uuid, 'connector', E'ds20k4tq', E'DS20系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'DS20K4TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 7970, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'["DS20K4TQ","DS20",4,"female"]', 0, '元/个', 7.54, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k4tq' and c.id = 'e2a1e134-c75d-5109-bf55-9772870f6317'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('abfc1bcf-0b81-504c-8cd5-bf2f97a6f283'::uuid, 'connector', E'ds20k4zq', E'DS20系列 航空插座 4芯母头 电缆对接插座 焊线式', E'DS20K4ZQ', '圆形连接器', E'DS20KXZQ', null, '{}'::jsonb, 7980, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":4,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP55"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 4芯母头 电缆对接插座 焊线式', E'["DS20K4ZQ","DS20",4,"female"]', 0, '元/个', 9.08544, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k4zq' and c.id = 'abfc1bcf-0b81-504c-8cd5-bf2f97a6f283'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4d28df1f-6cce-51aa-ba3f-ac35186fc603'::uuid, 'connector', E'ds20k5tq', E'DS20系列 航空插头 5芯母头 直式电缆护套插头 焊线式', E'DS20K5TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 7990, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":5,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 5芯母头 直式电缆护套插头 焊线式', E'["DS20K5TQ","DS20",5,"female"]', 0, '元/个', 7.7688, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k5tq' and c.id = '4d28df1f-6cce-51aa-ba3f-ac35186fc603'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('317f6964-188d-5fde-80fa-705edc29859a'::uuid, 'connector', E'ds20k6tq', E'DS20系列 航空插头 6芯(4大+2小针)母头 直式电缆护套插头 焊线式', E'DS20K6TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 8000, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":6,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 6芯(4大+2小针)母头 直式电缆护套插头 焊线式', E'["DS20K6TQ","DS20",6,"female"]', 0, '元/个', 8.008, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k6tq' and c.id = '317f6964-188d-5fde-80fa-705edc29859a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('81cf803f-676d-5599-b953-91dc0b20e3d4'::uuid, 'connector', E'ds20k6zqb', E'DS20系列 航空插座 6芯(4大+2小针)母头 直式对接电缆护套插座B 焊线式', E'DS20K6ZQB', '圆形连接器', E'DS20KXZQB', null, '{}'::jsonb, 8010, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":6,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插座 6芯(4大+2小针)母头 直式对接电缆护套插座B 焊线式', E'["DS20K6ZQB","DS20",6,"female"]', 0, '元/个', 9.24352, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k6zqb' and c.id = '81cf803f-676d-5599-b953-91dc0b20e3d4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('98bf174a-f638-54c7-8d1b-51626ac20c47'::uuid, 'connector', E'ds20k7tq', E'DS20系列 航空插头 7芯母头 直式电缆护套插头 焊线式', E'DS20K7TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 8020, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":7,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 7芯母头 直式电缆护套插头 焊线式', E'["DS20K7TQ","DS20",7,"female"]', 0, '元/个', 8.2472, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k7tq' and c.id = '98bf174a-f638-54c7-8d1b-51626ac20c47'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5bcecf09-2fa1-5ec9-a92e-e06d77895bef'::uuid, 'connector', E'ds20k8tq', E'DS20系列 航空插头 8芯母头 直式电缆护套插头 焊线式', E'DS20K8TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 8030, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":8,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 8芯母头 直式电缆护套插头 焊线式', E'["DS20K8TQ","DS20",8,"female"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k8tq' and c.id = '5bcecf09-2fa1-5ec9-a92e-e06d77895bef'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('79bebdb3-79c0-50f6-bb0c-398810cf69ac'::uuid, 'connector', E'ds20k9tq', E'DS20系列 航空插头 9芯母头 直式电缆护套插头 焊线式', E'DS20K9TQ', '圆形连接器', E'DS20KXTQ', null, '{}'::jsonb, 8040, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS20","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS20系列 航空插头 9芯母头 直式电缆护套插头 焊线式', E'["DS20K9TQ","DS20",9,"female"]', 0, '元/个', 8.7152, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds20k9tq' and c.id = '79bebdb3-79c0-50f6-bb0c-398810cf69ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8a7ee65d-c603-5b86-b99c-1447a1d3fbb6'::uuid, 'connector', E'ds24j10tq', E'DS24系列 航空插头 10芯公头 直式电缆护套插头 焊线式', E'DS24J10TQ', '圆形连接器', E'DS24JXTQ', null, '{}'::jsonb, 8050, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":10,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 10芯公头 直式电缆护套插头 焊线式', E'["DS24J10TQ","DS24",10,"male"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j10tq' and c.id = '8a7ee65d-c603-5b86-b99c-1447a1d3fbb6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('adeb0938-bacc-55c1-86dd-3b2cbbb761bc'::uuid, 'connector', E'ds24j12tq', E'DS24系列 航空插头 12芯公头 直式电缆护套插头 焊线式', E'DS24J12TQ', '圆形连接器', E'DS24JXTQ', null, '{}'::jsonb, 8060, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":12,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 12芯公头 直式电缆护套插头 焊线式', E'["DS24J12TQ","DS24",12,"male"]', 0, '元/个', 10.3688, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j12tq' and c.id = 'adeb0938-bacc-55c1-86dd-3b2cbbb761bc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fd19fb72-c2d4-5072-9a1a-1286e530db83'::uuid, 'connector', E'ds24j19tq', E'DS24系列 航空插头 19芯公头 直式电缆护套插头 焊线式', E'DS24J19TQ', '圆形连接器', E'DS24JXTQ', null, '{}'::jsonb, 8070, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":19,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 19芯公头 直式电缆护套插头 焊线式', E'["DS24J19TQ","DS24",19,"male"]', 0, '元/个', 11.544, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j19tq' and c.id = 'fd19fb72-c2d4-5072-9a1a-1286e530db83'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('478df8b1-7942-57ee-8a2d-0def03b9ce80'::uuid, 'connector', E'ds24j2tq', E'DS24系列 航空插头 2芯公头 直式电缆护套插头 焊线式', E'DS24J2TQ', '圆形连接器', E'DS24JXTQ', null, '{}'::jsonb, 8080, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 2芯公头 直式电缆护套插头 焊线式', E'["DS24J2TQ","DS24",2,"male"]', 0, '元/个', 8.1224, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j2tq' and c.id = '478df8b1-7942-57ee-8a2d-0def03b9ce80'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7eb1fce7-d640-50c2-8106-a3bb231f86b3'::uuid, 'connector', E'ds24j3tq', E'DS24系列 航空插头 3芯公头 直式电缆护套插头 焊线式', E'DS24J3TQ', '圆形连接器', E'DS24JXTQ', null, '{}'::jsonb, 8090, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 3芯公头 直式电缆护套插头 焊线式', E'["DS24J3TQ","DS24",3,"male"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j3tq' and c.id = '7eb1fce7-d640-50c2-8106-a3bb231f86b3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ca75499f-176c-520d-adfe-1e083f696b9e'::uuid, 'connector', E'ds24j4tq', E'DS24系列 航空插头 4芯公头 直式电缆护套插头 焊线式', E'DS24J4TQ', '圆形连接器', E'DS24JXTQ', null, '{}'::jsonb, 8100, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 4芯公头 直式电缆护套插头 焊线式', E'["DS24J4TQ","DS24",4,"male"]', 0, '元/个', 8.8296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j4tq' and c.id = 'ca75499f-176c-520d-adfe-1e083f696b9e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c2b43f96-2f8d-56b4-b4a1-5e40e474c169'::uuid, 'connector', E'ds24j9tq', E'DS24系列 航空插头 9芯(4大+5小针)公头 直式电缆护套插头 焊线式', E'DS24J9TQ', '圆形连接器', E'DS24JXTQ', null, '{}'::jsonb, 8110, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS24","pinCount":9,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 9芯(4大+5小针)公头 直式电缆护套插头 焊线式', E'["DS24J9TQ","DS24",9,"male"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24j9tq' and c.id = 'c2b43f96-2f8d-56b4-b4a1-5e40e474c169'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('1f0e48f2-9d66-5268-b298-a423445cccfd'::uuid, 'connector', E'ds24k10tq', E'DS24系列 航空插头 10芯母头 直式电缆护套插头 焊线式', E'DS24K10TQ', '圆形连接器', E'DS24KXTQ', null, '{}'::jsonb, 8120, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":10,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 10芯母头 直式电缆护套插头 焊线式', E'["DS24K10TQ","DS24",10,"female"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k10tq' and c.id = '1f0e48f2-9d66-5268-b298-a423445cccfd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7f160d2c-4c33-5c75-aeb5-08123e5dc077'::uuid, 'connector', E'ds24k12tq', E'DS24系列 航空插头 12芯母头 直式电缆护套插头 焊线式', E'DS24K12TQ', '圆形连接器', E'DS24KXTQ', null, '{}'::jsonb, 8130, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":12,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 12芯母头 直式电缆护套插头 焊线式', E'["DS24K12TQ","DS24",12,"female"]', 0, '元/个', 10.3688, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k12tq' and c.id = '7f160d2c-4c33-5c75-aeb5-08123e5dc077'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('11abdf6a-16b7-5872-8930-48f5682a1156'::uuid, 'connector', E'ds24k19tq', E'DS24系列 航空插头 19芯母头 直式电缆护套插头 焊线式', E'DS24K19TQ', '圆形连接器', E'DS24KXTQ', null, '{}'::jsonb, 8140, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":19,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 19芯母头 直式电缆护套插头 焊线式', E'["DS24K19TQ","DS24",19,"female"]', 0, '元/个', 11.544, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k19tq' and c.id = '11abdf6a-16b7-5872-8930-48f5682a1156'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f826839d-9caf-55af-addb-92b95d58dc20'::uuid, 'connector', E'ds24k2tq', E'DS24系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'DS24K2TQ', '圆形连接器', E'DS24KXTQ', null, '{}'::jsonb, 8150, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'["DS24K2TQ","DS24",2,"female"]', 0, '元/个', 8.1224, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k2tq' and c.id = 'f826839d-9caf-55af-addb-92b95d58dc20'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('49f11cd6-91e8-5c83-9812-9616f453f79c'::uuid, 'connector', E'ds24k3tq', E'DS24系列 航空插头 3芯母头 直式电缆护套插头 焊线式', E'DS24K3TQ', '圆形连接器', E'DS24KXTQ', null, '{}'::jsonb, 8160, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 3芯母头 直式电缆护套插头 焊线式', E'["DS24K3TQ","DS24",3,"female"]', 0, '元/个', 8.476, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k3tq' and c.id = '49f11cd6-91e8-5c83-9812-9616f453f79c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0669a419-ee6a-5d53-a23a-fc8c9cbe3546'::uuid, 'connector', E'ds24k4tq', E'DS24系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'DS24K4TQ', '圆形连接器', E'DS24KXTQ', null, '{}'::jsonb, 8170, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'["DS24K4TQ","DS24",4,"female"]', 0, '元/个', 8.8296, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k4tq' and c.id = '0669a419-ee6a-5d53-a23a-fc8c9cbe3546'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f098c550-e6c1-5bbd-8734-402fa6dccdb0'::uuid, 'connector', E'ds24k9tq', E'DS24系列 航空插头 9芯(4大+5小针)母头 直式电缆护套插头 焊线式', E'DS24K9TQ', '圆形连接器', E'DS24KXTQ', null, '{}'::jsonb, 8180, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS24","pinCount":9,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS24系列 航空插头 9芯(4大+5小针)母头 直式电缆护套插头 焊线式', E'["DS24K9TQ","DS24",9,"female"]', 0, '元/个', 9.7656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds24k9tq' and c.id = 'f098c550-e6c1-5bbd-8734-402fa6dccdb0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('60f6bfe6-b607-5695-b275-58cfc354bbbb'::uuid, 'connector', E'ds28j10tq', E'DS28系列 航空插头 10芯公头 直式电缆护套插头 焊线式', E'DS28J10TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8190, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":10,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 10芯公头 直式电缆护套插头 焊线式', E'["DS28J10TQ","DS28",10,"male"]', 0, '元/个', 12.8336, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j10tq' and c.id = '60f6bfe6-b607-5695-b275-58cfc354bbbb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c5dc80cd-c585-5204-9cbd-92af66b1a1f0'::uuid, 'connector', E'ds28j12tq', E'DS28系列 航空插头 12芯公头 直式电缆护套插头 焊线式', E'DS28J12TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8200, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":12,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 12芯公头 直式电缆护套插头 焊线式', E'["DS28J12TQ","DS28",12,"male"]', 0, '元/个', 12.1264, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j12tq' and c.id = 'c5dc80cd-c585-5204-9cbd-92af66b1a1f0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f7e8ace5-d88f-5a3b-b84d-1910d888a382'::uuid, 'connector', E'ds28j16tq', E'DS28系列 航空插头 16芯公头 直式电缆护套插头 焊线式', E'DS28J16TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8210, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":16,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 16芯公头 直式电缆护套插头 焊线式', E'["DS28J16TQ","DS28",16,"male"]', 0, '元/个', 13.0728, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j16tq' and c.id = 'f7e8ace5-d88f-5a3b-b84d-1910d888a382'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aacb7917-4ddf-5b32-8790-2ee37d5be45b'::uuid, 'connector', E'ds28j17tq', E'DS28系列 航空插头 17芯公头 直式电缆护套插头 焊线式', E'DS28J17TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8220, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":17,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 17芯公头 直式电缆护套插头 焊线式', E'["DS28J17TQ","DS28",17,"male"]', 0, '元/个', 13.3016, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j17tq' and c.id = 'aacb7917-4ddf-5b32-8790-2ee37d5be45b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a4fcf99c-cd8f-582d-a4b6-7b773ebb7c86'::uuid, 'connector', E'ds28j20tq', E'DS28系列 航空插头 20芯公头 直式电缆护套插头 焊线式', E'DS28J20TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8230, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":20,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 20芯公头 直式电缆护套插头 焊线式', E'["DS28J20TQ","DS28",20,"male"]', 0, '元/个', 12.6048, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j20tq' and c.id = 'a4fcf99c-cd8f-582d-a4b6-7b773ebb7c86'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('435fd017-c88f-5c69-888c-595d12fd7878'::uuid, 'connector', E'ds28j24tq', E'DS28系列 航空插头 24芯公头 直式电缆护套插头 焊线式', E'DS28J24TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8240, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":24,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 24芯公头 直式电缆护套插头 焊线式', E'["DS28J24TQ","DS28",24,"male"]', 0, '元/个', 13.3016, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j24tq' and c.id = '435fd017-c88f-5c69-888c-595d12fd7878'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6258db46-0d8f-5d41-969d-cce3aec3e976'::uuid, 'connector', E'ds28j26tq', E'DS28系列 航空插头 26芯公头 直式电缆护套插头 焊线式', E'DS28J26TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8250, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":26,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 26芯公头 直式电缆护套插头 焊线式', E'["DS28J26TQ","DS28",26,"male"]', 0, '元/个', 13.5408, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j26tq' and c.id = '6258db46-0d8f-5d41-969d-cce3aec3e976'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('04ba19ce-8c5e-5953-b2a9-cf1e2b7a7c80'::uuid, 'connector', E'ds28j2tq', E'DS28系列 航空插头 2芯公头 直式金属软管插头 焊线式', E'DS28J2TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8260, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 2芯公头 直式金属软管插头 焊线式', E'["DS28J2TQ","DS28",2,"male"]', 0, '元/个', 11.544, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j2tq' and c.id = '04ba19ce-8c5e-5953-b2a9-cf1e2b7a7c80'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ac92e3e4-d06c-51c7-ad78-c4e213e2432b'::uuid, 'connector', E'ds28j3tq', E'DS28系列 航空插头 3芯公头 直式金属软管插头 焊线式', E'DS28J3TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8270, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 3芯公头 直式金属软管插头 焊线式', E'["DS28J3TQ","DS28",3,"male"]', 0, '元/个', 12.48104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j3tq' and c.id = 'ac92e3e4-d06c-51c7-ad78-c4e213e2432b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('beb070d9-f62c-5134-8334-191bf379f9d0'::uuid, 'connector', E'ds28j4tq', E'DS28系列 航空插头 4芯公头 直式金属软管插头 焊线式', E'DS28J4TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8280, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 4芯公头 直式金属软管插头 焊线式', E'["DS28J4TQ","DS28",4,"male"]', 0, '元/个', 10.8368, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j4tq' and c.id = 'beb070d9-f62c-5134-8334-191bf379f9d0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7603640b-9e83-56ff-b898-53b4fefbae65'::uuid, 'connector', E'ds28j7tq', E'DS28系列 航空插头 7芯公头 直式电缆护套插头 焊线式', E'DS28J7TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8290, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":7,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 7芯公头 直式电缆护套插头 焊线式', E'["DS28J7TQ","DS28",7,"male"]', 0, '元/个', 11.7832, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j7tq' and c.id = '7603640b-9e83-56ff-b898-53b4fefbae65'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ad79458a-b948-583a-b107-fef27488c7b2'::uuid, 'connector', E'ds28j8tq', E'DS28系列 航空插头 8芯公头 直式电缆护套插头 焊线式', E'DS28J8TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8300, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":8,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 8芯公头 直式电缆护套插头 焊线式', E'["DS28J8TQ","DS28",8,"male"]', 0, '元/个', 12.1264, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j8tq' and c.id = 'ad79458a-b948-583a-b107-fef27488c7b2'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6e0dbef6-d86e-5d4d-a638-e9775304d632'::uuid, 'connector', E'ds28j9tq', E'DS28系列 航空插头 9芯(4大+5小针)公头 直式电缆护套插头 焊线式', E'DS28J9TQ', '圆形连接器', E'DS28JXTQ', null, '{}'::jsonb, 8310, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"male","series":"DS28","pinCount":9,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 9芯(4大+5小针)公头 直式电缆护套插头 焊线式', E'["DS28J9TQ","DS28",9,"male"]', 0, '元/个', 12.48, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28j9tq' and c.id = '6e0dbef6-d86e-5d4d-a638-e9775304d632'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6ade9778-6037-58f1-bcec-dd29ae6ccc8d'::uuid, 'connector', E'ds28k10tq', E'DS28系列 航空插头 10芯母头 直式电缆护套插头 焊线式', E'DS28K10TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8320, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":10,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 10芯母头 直式电缆护套插头 焊线式', E'["DS28K10TQ","DS28",10,"female"]', 0, '元/个', 12.8336, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k10tq' and c.id = '6ade9778-6037-58f1-bcec-dd29ae6ccc8d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f6c5c31f-305a-52d1-bc7b-0566e23769c0'::uuid, 'connector', E'ds28k12tq', E'DS28系列 航空插头 12芯母头 直式电缆护套插头 焊线式', E'DS28K12TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8330, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":12,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 12芯母头 直式电缆护套插头 焊线式', E'["DS28K12TQ","DS28",12,"female"]', 0, '元/个', 12.1264, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k12tq' and c.id = 'f6c5c31f-305a-52d1-bc7b-0566e23769c0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a8b129ff-676d-5985-b76c-89301c4fffe6'::uuid, 'connector', E'ds28k16tq', E'DS28系列 航空插头 16芯母头 直式电缆护套插头 焊线式', E'DS28K16TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8340, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":16,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 16芯母头 直式电缆护套插头 焊线式', E'["DS28K16TQ","DS28",16,"female"]', 0, '元/个', 13.0728, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k16tq' and c.id = 'a8b129ff-676d-5985-b76c-89301c4fffe6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c936e5bb-e140-5eac-b3f7-9e78987d7853'::uuid, 'connector', E'ds28k17tq', E'DS28系列 航空插头 17芯母头 直式电缆护套插头 焊线式', E'DS28K17TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8350, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":17,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 17芯母头 直式电缆护套插头 焊线式', E'["DS28K17TQ","DS28",17,"female"]', 0, '元/个', 13.3016, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k17tq' and c.id = 'c936e5bb-e140-5eac-b3f7-9e78987d7853'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c99390bc-43ef-595c-974f-08bd9ff31ca7'::uuid, 'connector', E'ds28k20tq', E'DS28系列 航空插头 20芯母头 直式电缆护套插头 焊线式', E'DS28K20TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8360, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":20,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 20芯母头 直式电缆护套插头 焊线式', E'["DS28K20TQ","DS28",20,"female"]', 0, '元/个', 12.6048, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k20tq' and c.id = 'c99390bc-43ef-595c-974f-08bd9ff31ca7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e1187eaa-da3f-5952-9acf-0b0137b7618e'::uuid, 'connector', E'ds28k24tq', E'DS28系列 航空插头 24芯母头 直式电缆护套插头 焊线式', E'DS28K24TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8370, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":24,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 24芯母头 直式电缆护套插头 焊线式', E'["DS28K24TQ","DS28",24,"female"]', 0, '元/个', 13.3016, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k24tq' and c.id = 'e1187eaa-da3f-5952-9acf-0b0137b7618e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ff086b30-6d47-52f9-aa8b-1f149e6b6580'::uuid, 'connector', E'ds28k26tq', E'DS28系列 航空插头 26芯母头 直式电缆护套插头 焊线式', E'DS28K26TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8380, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":26,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 26芯母头 直式电缆护套插头 焊线式', E'["DS28K26TQ","DS28",26,"female"]', 0, '元/个', 13.5408, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k26tq' and c.id = 'ff086b30-6d47-52f9-aa8b-1f149e6b6580'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('58430d7a-3d7c-5a54-9d70-32c63fa3ee94'::uuid, 'connector', E'ds28k2tq', E'DS28系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'DS28K2TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8390, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 2芯母头 直式电缆护套插头 焊线式', E'["DS28K2TQ","DS28",2,"female"]', 0, '元/个', 11.544, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k2tq' and c.id = '58430d7a-3d7c-5a54-9d70-32c63fa3ee94'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('856f6cd6-5363-50e6-8fb3-00c5043f458a'::uuid, 'connector', E'ds28k3tq', E'DS28系列 航空插头 3芯母头 直直式电缆护套插头 焊线式', E'DS28K3TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8400, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":50,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 3芯母头 直直式电缆护套插头 焊线式', E'["DS28K3TQ","DS28",3,"female"]', 0, '元/个', 12.48104, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k3tq' and c.id = '856f6cd6-5363-50e6-8fb3-00c5043f458a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3c9fcc76-0d91-5311-8380-572d3c966e0a'::uuid, 'connector', E'ds28k4tq', E'DS28系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'DS28K4TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8410, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 4芯母头 直式电缆护套插头 焊线式', E'["DS28K4TQ","DS28",4,"female"]', 0, '元/个', 10.8368, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k4tq' and c.id = '3c9fcc76-0d91-5311-8380-572d3c966e0a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0f081dbe-7d79-534e-8810-6904f0b33cba'::uuid, 'connector', E'ds28k7tq', E'DS28系列 航空插头 7芯母头 直式电缆护套插头 焊线式', E'DS28K7TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8420, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":7,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 7芯母头 直式电缆护套插头 焊线式', E'["DS28K7TQ","DS28",7,"female"]', 0, '元/个', 11.7832, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k7tq' and c.id = '0f081dbe-7d79-534e-8810-6904f0b33cba'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4388bc81-f96f-5355-a09f-ed99aff0a99c'::uuid, 'connector', E'ds28k8tq', E'DS28系列 航空插头 8芯母头 直式电缆护套插头 焊线式', E'DS28K8TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8430, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":8,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 8芯母头 直式电缆护套插头 焊线式', E'["DS28K8TQ","DS28",8,"female"]', 0, '元/个', 12.1264, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k8tq' and c.id = '4388bc81-f96f-5355-a09f-ed99aff0a99c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('45544cc3-5e41-5b2d-adb0-3ba7a7a10301'::uuid, 'connector', E'ds28k9tq', E'DS28系列 航空插头 9芯(4大+5小针)母头 直式电缆护套插头 焊线式', E'DS28K9TQ', '圆形连接器', E'DS28KXTQ', null, '{}'::jsonb, 8440, (select id from public.suppliers where supplier_no = 'A500'), E'{"connectorType":"female","series":"DS28","pinCount":9,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP55","housingMaterial":"锌合金","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DS28系列 航空插头 9芯(4大+5小针)母头 直式电缆护套插头 焊线式', E'["DS28K9TQ","DS28",9,"female"]', 0, '元/个', 12.48, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'ds28k9tq' and c.id = '45544cc3-5e41-5b2d-adb0-3ba7a7a10301'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6f561ef8-4fb9-5036-850e-4ce9123c2a2b'::uuid, 'connector', E'df10j210', E'DF10系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF10J210', '圆形连接器', E'DF10JX10', null, '{}'::jsonb, 8450, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF10","pinCount":2,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF10J210","DF10",2,"male"]', 0, '元/个', 14.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10j210' and c.id = '6f561ef8-4fb9-5036-850e-4ce9123c2a2b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dbdaff09-f107-567e-b523-30ef19bb948c'::uuid, 'connector', E'df10j211', E'DF10系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF10J211', '圆形连接器', E'DF10JX11', null, '{}'::jsonb, 8460, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF10","pinCount":2,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF10J211","DF10",2,"male"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10j211' and c.id = 'dbdaff09-f107-567e-b523-30ef19bb948c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0704346f-ff79-50e2-8dcc-d210ef3b152e'::uuid, 'connector', E'df10j310', E'DF10系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF10J310', '圆形连接器', E'DF10JX10', null, '{}'::jsonb, 8470, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF10","pinCount":3,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF10J310","DF10",3,"male"]', 0, '元/个', 14.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10j310' and c.id = '0704346f-ff79-50e2-8dcc-d210ef3b152e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f3ab2718-4a59-52cd-8bac-e90f68ba0982'::uuid, 'connector', E'df10j410', E'DF10系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF10J410', '圆形连接器', E'DF10JX10', null, '{}'::jsonb, 8480, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF10","pinCount":4,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF10J410","DF10",4,"male"]', 0, '元/个', 14.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10j410' and c.id = 'f3ab2718-4a59-52cd-8bac-e90f68ba0982'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4eeec497-6f72-59f2-bab2-7fb9b498b9ae'::uuid, 'connector', E'df10j510', E'DF10系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF10J510', '圆形连接器', E'DF10JX10', null, '{}'::jsonb, 8490, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF10","pinCount":5,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF10J510","DF10",5,"male"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10j510' and c.id = '4eeec497-6f72-59f2-bab2-7fb9b498b9ae'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0c14fc9c-2e4f-5e55-ad48-b06652998129'::uuid, 'connector', E'df10k210', E'DF10系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DF10K210', '圆形连接器', E'DF10KX10', null, '{}'::jsonb, 8500, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF10","pinCount":2,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DF10K210","DF10",2,"female"]', 0, '元/个', 14.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10k210' and c.id = '0c14fc9c-2e4f-5e55-ad48-b06652998129'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6df53d2f-ffa3-522f-b3b9-7b9cead5734c'::uuid, 'connector', E'df10k211', E'DF10系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF10K211', '圆形连接器', E'DF10KX11', null, '{}'::jsonb, 8510, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF10","pinCount":2,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF10K211","DF10",2,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10k211' and c.id = '6df53d2f-ffa3-522f-b3b9-7b9cead5734c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a7a8512b-84de-5bda-a2a2-d800b2e469ac'::uuid, 'connector', E'df10k311', E'DF10系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF10K311', '圆形连接器', E'DF10KX11', null, '{}'::jsonb, 8520, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF10","pinCount":3,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF10K311","DF10",3,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10k311' and c.id = 'a7a8512b-84de-5bda-a2a2-d800b2e469ac'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('222359dd-6b72-575a-9e7a-bb63664c634a'::uuid, 'connector', E'df10k411', E'DF10系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF10K411', '圆形连接器', E'DF10KX11', null, '{}'::jsonb, 8530, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF10","pinCount":4,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF10K411","DF10",4,"female"]', 0, '元/个', 15.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10k411' and c.id = '222359dd-6b72-575a-9e7a-bb63664c634a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bd0af31d-74ff-5a70-8b23-8bf66003e4e9'::uuid, 'connector', E'df10k511', E'DF10系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF10K511', '圆形连接器', E'DF10KX11', null, '{}'::jsonb, 8540, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF10","pinCount":5,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF10系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF10K511","DF10",5,"female"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df10k511' and c.id = 'bd0af31d-74ff-5a70-8b23-8bf66003e4e9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b0a78f95-b2c1-5bb5-951b-82c94bfeac23'::uuid, 'connector', E'df12j210', E'DF12系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF12J210', '圆形连接器', E'DF12JX10', null, '{}'::jsonb, 8550, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":2,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF12J210","DF12",2,"male"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j210' and c.id = 'b0a78f95-b2c1-5bb5-951b-82c94bfeac23'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('45412e07-a94d-5cac-9cdd-ce86c7744199'::uuid, 'connector', E'df12j211', E'DF12系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF12J211', '圆形连接器', E'DF12JX11', null, '{}'::jsonb, 8560, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":2,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 2芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF12J211","DF12",2,"male"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j211' and c.id = '45412e07-a94d-5cac-9cdd-ce86c7744199'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c87d73b6-91bd-563a-b80a-06b12e730ced'::uuid, 'connector', E'df12j310', E'DF12系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF12J310', '圆形连接器', E'DF12JX10', null, '{}'::jsonb, 8570, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":3,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF12J310","DF12",3,"male"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j310' and c.id = 'c87d73b6-91bd-563a-b80a-06b12e730ced'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7964fe2a-daec-55d9-a182-f7b64c004b99'::uuid, 'connector', E'df12j311', E'DF12系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF12J311', '圆形连接器', E'DF12JX11', null, '{}'::jsonb, 8580, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":3,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 3芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF12J311","DF12",3,"male"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j311' and c.id = '7964fe2a-daec-55d9-a182-f7b64c004b99'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2004617d-5415-5e90-b93f-9947495a50d1'::uuid, 'connector', E'df12j410', E'DF12系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF12J410', '圆形连接器', E'DF12JX10', null, '{}'::jsonb, 8590, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":4,"rowCount":1,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF12J410","DF12",4,"male"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j410' and c.id = '2004617d-5415-5e90-b93f-9947495a50d1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('324e2f5f-f651-5b35-a59d-88bc2ca0f0ad'::uuid, 'connector', E'df12j410s', E'DF12系列 航空插头 4芯直式电缆公插头 焊线式 定制款大尾电缆直径5-8mm', E'DF12J410S', '圆形连接器', E'DF12JX10S', null, '{}'::jsonb, 8600, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":4,"rowCount":1,"ratedVoltageV":300,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 4芯直式电缆公插头 焊线式 定制款大尾电缆直径5-8mm', E'["DF12J410S","DF12",4,"male"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j410s' and c.id = '324e2f5f-f651-5b35-a59d-88bc2ca0f0ad'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('acd14eb6-102e-5f80-8947-531de7e70bbd'::uuid, 'connector', E'df12j411', E'DF12系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF12J411', '圆形连接器', E'DF12JX11', null, '{}'::jsonb, 8610, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":4,"rowCount":1,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF12J411","DF12",4,"male"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j411' and c.id = 'acd14eb6-102e-5f80-8947-531de7e70bbd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('cad2f61d-0b82-5746-9b45-563550c58d75'::uuid, 'connector', E'df12j510', E'DF12系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF12J510', '圆形连接器', E'DF12JX10', null, '{}'::jsonb, 8620, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":5,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF12J510","DF12",5,"male"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j510' and c.id = 'cad2f61d-0b82-5746-9b45-563550c58d75'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5e915713-3956-501b-9aab-ae2fbde181c8'::uuid, 'connector', E'df12j511', E'DF12系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF12J511', '圆形连接器', E'DF12JX11', null, '{}'::jsonb, 8630, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":5,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 5芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF12J511","DF12",5,"male"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j511' and c.id = '5e915713-3956-501b-9aab-ae2fbde181c8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c50fc269-ceba-5b66-bfb3-318a6008b079'::uuid, 'connector', E'df12j610', E'DF12系列 航空插头 6芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF12J610', '圆形连接器', E'DF12JX10', null, '{}'::jsonb, 8640, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":6,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 6芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF12J610","DF12",6,"male"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j610' and c.id = 'c50fc269-ceba-5b66-bfb3-318a6008b079'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6feaec0a-ef65-5c2f-ad70-f5254f61ecf6'::uuid, 'connector', E'df12j611', E'DF12系列 航空插座 6芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF12J611', '圆形连接器', E'DF12JX11', null, '{}'::jsonb, 8650, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":6,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 6芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF12J611","DF12",6,"male"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j611' and c.id = '6feaec0a-ef65-5c2f-ad70-f5254f61ecf6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('038ae631-427a-5420-90cf-fb9834f391e8'::uuid, 'connector', E'df12j710', E'DF12系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF12J710', '圆形连接器', E'DF12JX10', null, '{}'::jsonb, 8660, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":7,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF12J710","DF12",7,"male"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j710' and c.id = '038ae631-427a-5420-90cf-fb9834f391e8'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5e80240c-9807-5097-ac32-338fc9935317'::uuid, 'connector', E'df12j711', E'DF12系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF12J711', '圆形连接器', E'DF12JX11', null, '{}'::jsonb, 8670, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":7,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 7芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF12J711","DF12",7,"male"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j711' and c.id = '5e80240c-9807-5097-ac32-338fc9935317'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('7e7f7450-9fb8-5f24-8835-828a8d902653'::uuid, 'connector', E'df12j910', E'DF12系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'DF12J910', '圆形连接器', E'DF12JX10', null, '{}'::jsonb, 8680, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":9,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径4-6.5mm', E'["DF12J910","DF12",9,"male"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j910' and c.id = '7e7f7450-9fb8-5f24-8835-828a8d902653'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('17ceaedf-d38e-5152-b908-6ceb260fe2cb'::uuid, 'connector', E'df12j911', E'DF12系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'DF12J911', '圆形连接器', E'DF12JX11', null, '{}'::jsonb, 8690, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF12","pinCount":9,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 9芯电缆对接公插座 焊线式 电缆直径4-6.5mm', E'["DF12J911","DF12",9,"male"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12j911' and c.id = '17ceaedf-d38e-5152-b908-6ceb260fe2cb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('6e285d1a-6e8a-5843-b40c-b94212d22116'::uuid, 'connector', E'df12k210', E'DF12系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DF12K210', '圆形连接器', E'DF12KX10', null, '{}'::jsonb, 8700, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":2,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 2芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DF12K210","DF12",2,"female"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k210' and c.id = '6e285d1a-6e8a-5843-b40c-b94212d22116'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f09235e8-4aca-53af-8225-aeaf62396769'::uuid, 'connector', E'df12k211', E'DF12系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF12K211', '圆形连接器', E'DF12KX11', null, '{}'::jsonb, 8710, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":2,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 2芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF12K211","DF12",2,"female"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k211' and c.id = 'f09235e8-4aca-53af-8225-aeaf62396769'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4865b99f-aee1-531b-a633-273ac38fd308'::uuid, 'connector', E'df12k310', E'DF12系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DF12K310', '圆形连接器', E'DF12KX10', null, '{}'::jsonb, 8720, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":3,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 3芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DF12K310","DF12",3,"female"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k310' and c.id = '4865b99f-aee1-531b-a633-273ac38fd308'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5793ee87-3c36-5916-8734-1020990e1c8e'::uuid, 'connector', E'df12k311', E'DF12系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF12K311', '圆形连接器', E'DF12KX11', null, '{}'::jsonb, 8730, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":3,"rowCount":1,"ratedVoltageV":250,"ratedCurrentA":13,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 3芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF12K311","DF12",3,"female"]', 0, '元/个', 16.256, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k311' and c.id = '5793ee87-3c36-5916-8734-1020990e1c8e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0308fdbe-1768-5d05-8c1d-87ca8e421564'::uuid, 'connector', E'df12k410', E'DF12系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DF12K410', '圆形连接器', E'DF12KX10', null, '{}'::jsonb, 8740, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":4,"rowCount":1,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DF12K410","DF12",4,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k410' and c.id = '0308fdbe-1768-5d05-8c1d-87ca8e421564'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0544bb80-d26d-5cda-bd12-b1365050246d'::uuid, 'connector', E'df12k411', E'DF12系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF12K411', '圆形连接器', E'DF12KX11', null, '{}'::jsonb, 8750, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":4,"rowCount":1,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF12K411","DF12",4,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k411' and c.id = '0544bb80-d26d-5cda-bd12-b1365050246d'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('36616595-4872-5e52-8e36-45bf14a37ff7'::uuid, 'connector', E'df12k411s', E'DF12系列 航空插座 4芯电缆对接母插座 焊线式 定制款大尾电缆直径5-8mm', E'DF12K411S', '圆形连接器', E'DF12KX11S', null, '{}'::jsonb, 8760, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":4,"rowCount":1,"ratedVoltageV":200,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 4芯电缆对接母插座 焊线式 定制款大尾电缆直径5-8mm', E'["DF12K411S","DF12",4,"female"]', 0, '元/个', 18.528, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k411s' and c.id = '36616595-4872-5e52-8e36-45bf14a37ff7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e5513eea-3f8c-5e45-a463-81dd908d571b'::uuid, 'connector', E'df12k510', E'DF12系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DF12K510', '圆形连接器', E'DF12KX10', null, '{}'::jsonb, 8770, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":5,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DF12K510","DF12",5,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k510' and c.id = 'e5513eea-3f8c-5e45-a463-81dd908d571b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5a7dd5ed-1bb4-54d1-8cec-1579903adff6'::uuid, 'connector', E'df12k510s', E'DF12系列 航空插头 5芯直式电缆母插头 焊线式 定制款电缆直径5-8mm', E'DF12K510S', '圆形连接器', E'DF12KX10S', null, '{}'::jsonb, 8780, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":5,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 5芯直式电缆母插头 焊线式 定制款电缆直径5-8mm', E'["DF12K510S","DF12",5,"female"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k510s' and c.id = '5a7dd5ed-1bb4-54d1-8cec-1579903adff6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b20194e3-bacd-5f96-8e4c-a6ee9c0c5653'::uuid, 'connector', E'df12k511', E'DF12系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF12K511', '圆形连接器', E'DF12KX11', null, '{}'::jsonb, 8790, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":5,"rowCount":1,"ratedVoltageV":180,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 5芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF12K511","DF12",5,"female"]', 0, '元/个', 16.904, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k511' and c.id = 'b20194e3-bacd-5f96-8e4c-a6ee9c0c5653'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('928a2b80-afd3-581f-875e-1f8fafca92d1'::uuid, 'connector', E'df12k610', E'DF12系列 航空插头 6芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DF12K610', '圆形连接器', E'DF12KX10', null, '{}'::jsonb, 8800, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":6,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 6芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DF12K610","DF12",6,"female"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k610' and c.id = '928a2b80-afd3-581f-875e-1f8fafca92d1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('b9401abf-5cea-5f22-b312-35e2259c88cd'::uuid, 'connector', E'df12k611', E'DF12系列 航空插座 6芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF12K611', '圆形连接器', E'DF12KX11', null, '{}'::jsonb, 8810, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":6,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 6芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF12K611","DF12",6,"female"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k611' and c.id = 'b9401abf-5cea-5f22-b312-35e2259c88cd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ceb74afe-356a-55d7-97f7-24cbf9acdf7b'::uuid, 'connector', E'df12k710', E'DF12系列 航空插头 7芯直式电缆母插头焊线式 电缆直径4-6.5mm', E'DF12K710', '圆形连接器', E'DF12KX10', null, '{}'::jsonb, 8820, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":7,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 7芯直式电缆母插头焊线式 电缆直径4-6.5mm', E'["DF12K710","DF12",7,"female"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k710' and c.id = 'ceb74afe-356a-55d7-97f7-24cbf9acdf7b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ea038685-6b52-5c40-8404-9b44bf001b5f'::uuid, 'connector', E'df12k711', E'DF12系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF12K711', '圆形连接器', E'DF12KX11', null, '{}'::jsonb, 8830, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":7,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 7芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF12K711","DF12",7,"female"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k711' and c.id = 'ea038685-6b52-5c40-8404-9b44bf001b5f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('49a0e275-bffb-5ba2-bdc4-c5b008b1a11c'::uuid, 'connector', E'df12k910', E'DF12系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'DF12K910', '圆形连接器', E'DF12KX10', null, '{}'::jsonb, 8840, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":9,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插头 9芯直式电缆母插头 焊线式 电缆直径4-6.5mm', E'["DF12K910","DF12",9,"female"]', 0, '元/个', 17.552, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k910' and c.id = '49a0e275-bffb-5ba2-bdc4-c5b008b1a11c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('85c6f0dc-81cb-57a4-9ee2-9d3284ec1630'::uuid, 'connector', E'df12k911', E'DF12系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'DF12K911', '圆形连接器', E'DF12KX11', null, '{}'::jsonb, 8850, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF12","pinCount":9,"rowCount":1,"ratedVoltageV":125,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF12系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径4-6.5mm', E'["DF12K911","DF12",9,"female"]', 0, '元/个', 18.2, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df12k911' and c.id = '85c6f0dc-81cb-57a4-9ee2-9d3284ec1630'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d234fe96-79e1-5c36-bb08-bb859409f1a3'::uuid, 'connector', E'df16j1010', E'DF16系列 航空插头 10芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J1010', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8860, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":10,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 10芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J1010","DF16",10,"male"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j1010' and c.id = 'd234fe96-79e1-5c36-bb08-bb859409f1a3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ce1148a8-e89a-5cc3-8025-245553cc4a09'::uuid, 'connector', E'df16j210', E'DF16系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J210', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8870, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J210","DF16",2,"male"]', 0, '元/个', 19.24, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j210' and c.id = 'ce1148a8-e89a-5cc3-8025-245553cc4a09'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('225b40d7-badf-524b-97b9-9a06f71bbc5c'::uuid, 'connector', E'df16j2b10', E'DF16系列 航空插头 2B芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J2B10', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8880, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 2B芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J2B10","DF16",2,"male"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j2b10' and c.id = '225b40d7-badf-524b-97b9-9a06f71bbc5c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('183e2b0a-8395-56a4-b87c-c81bc68559d3'::uuid, 'connector', E'df16j310', E'DF16系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J310', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8890, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J310","DF16",3,"male"]', 0, '元/个', 19.24, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j310' and c.id = '183e2b0a-8395-56a4-b87c-c81bc68559d3'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2ae37adb-85c6-5141-9daf-d3609369d580'::uuid, 'connector', E'df16j3b10', E'DF16系列 航空插头 3B芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J3B10', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8900, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":3,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 3B芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J3B10","DF16",3,"male"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j3b10' and c.id = '2ae37adb-85c6-5141-9daf-d3609369d580'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5bd84912-75de-516a-858f-a1ae6ac2cfbe'::uuid, 'connector', E'df16j410', E'DF16系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J410', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8910, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":4,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J410","DF16",4,"male"]', 0, '元/个', 19.24, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j410' and c.id = '5bd84912-75de-516a-858f-a1ae6ac2cfbe'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e04b5c11-e72a-53e3-9b44-86aed286bd1c'::uuid, 'connector', E'df16j410-a', E'DF16系列 航空插头 4芯直式电缆公插头 焊线式 定制款屏蔽环 电缆直径5-8mm', E'DF16J410-A', '圆形连接器', E'DF16J410-A', null, '{}'::jsonb, 8920, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 4芯直式电缆公插头 焊线式 定制款屏蔽环 电缆直径5-8mm', E'["DF16J410-A","DF16",4,"male"]', 0, '元/个', 20.24, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j410-a' and c.id = 'e04b5c11-e72a-53e3-9b44-86aed286bd1c'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('aa36737e-5cb7-532e-a63c-0f1a3f048a34'::uuid, 'connector', E'df16j411', E'DF16系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径5-8mm', E'DF16J411', '圆形连接器', E'DF16JX11', null, '{}'::jsonb, 8930, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径5-8mm', E'["DF16J411","DF16",4,"male"]', 0, '元/个', 20.152, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j411' and c.id = 'aa36737e-5cb7-532e-a63c-0f1a3f048a34'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2c6cd58c-8788-5c33-b4be-7574b7a02b86'::uuid, 'connector', E'df16j4b10', E'DF16系列 航空插头 4B芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J4B10', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8940, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 4B芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J4B10","DF16",4,"male"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j4b10' and c.id = '2c6cd58c-8788-5c33-b4be-7574b7a02b86'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ceca3faa-f4df-5f16-8644-fc564bb2624e'::uuid, 'connector', E'df16j510', E'DF16系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J510', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8950, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":5,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J510","DF16",5,"male"]', 0, '元/个', 19.96, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j510' and c.id = 'ceca3faa-f4df-5f16-8644-fc564bb2624e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('21ef8dbb-1eff-5176-bb4d-466fc95109de'::uuid, 'connector', E'df16j710', E'DF16系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J710', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8960, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":7,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J710","DF16",7,"male"]', 0, '元/个', 19.96, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j710' and c.id = '21ef8dbb-1eff-5176-bb4d-466fc95109de'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('bc6f78e9-e7fe-5454-932b-d1856edbdf1f'::uuid, 'connector', E'df16j910', E'DF16系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径5-8mm', E'DF16J910', '圆形连接器', E'DF16JX10', null, '{}'::jsonb, 8970, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF16","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径5-8mm', E'["DF16J910","DF16",9,"male"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16j910' and c.id = 'bc6f78e9-e7fe-5454-932b-d1856edbdf1f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('5ce94bef-a967-5447-9ec0-548051044229'::uuid, 'connector', E'df16k1011', E'DF16系列 航空插座 10芯电缆对接母插座 焊线式 电缆直径5-8mm', E'DF16K1011', '圆形连接器', E'DF16KX11', null, '{}'::jsonb, 8980, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":10,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 10芯电缆对接母插座 焊线式 电缆直径5-8mm', E'["DF16K1011","DF16",10,"female"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k1011' and c.id = '5ce94bef-a967-5447-9ec0-548051044229'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('e802e19f-6eea-5792-9192-d8f3895b0efd'::uuid, 'connector', E'df16k410', E'DF16系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径5-8mm', E'DF16K410', '圆形连接器', E'DF16KX10', null, '{}'::jsonb, 8990, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径5-8mm', E'["DF16K410","DF16",4,"female"]', 0, '元/个', 19.24, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k410' and c.id = 'e802e19f-6eea-5792-9192-d8f3895b0efd'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a5c1527d-7399-5e37-9f7e-262a23e27104'::uuid, 'connector', E'df16k411', E'DF16系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径5-8mm', E'DF16K411', '圆形连接器', E'DF16KX11', null, '{}'::jsonb, 9000, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径5-8mm', E'["DF16K411","DF16",4,"female"]', 0, '元/个', 20.152, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k411' and c.id = 'a5c1527d-7399-5e37-9f7e-262a23e27104'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('fb28f2a5-8137-5071-baf7-b1466158a8b1'::uuid, 'connector', E'df16k411-a', E'DF16系列 航空插座 4芯电缆对接母插座 焊线式 定制款屏蔽环 电缆直径5-8mm', E'DF16K411-A', '圆形连接器', E'DF16K411-A', null, '{}'::jsonb, 9010, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 4芯电缆对接母插座 焊线式 定制款屏蔽环 电缆直径5-8mm', E'["DF16K411-A","DF16",4,"female"]', 0, '元/个', 21.152, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k411-a' and c.id = 'fb28f2a5-8137-5071-baf7-b1466158a8b1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('21805b53-9d95-531f-ae2a-75f1517e5eae'::uuid, 'connector', E'df16k4b10', E'DF16系列 航空插头 4B芯直式电缆插头 母头 焊线式 电缆直径5-8mm', E'DF16K4B10', '圆形连接器', E'DF16KX10', null, '{}'::jsonb, 9020, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 4B芯直式电缆插头 母头 焊线式 电缆直径5-8mm', E'["DF16K4B10","DF16",4,"female"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k4b10' and c.id = '21805b53-9d95-531f-ae2a-75f1517e5eae'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('9b4f0044-e497-5fd7-887b-d45fb53a19c1'::uuid, 'connector', E'df16k4b10s', E'DF16系列 航空插头 4B芯直式电缆插头 母头 电缆连接用 定制款电缆直径8-12mm', E'DF16K4B10S', '圆形连接器', E'DF16KX10S', null, '{}'::jsonb, 9030, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插头 4B芯直式电缆插头 母头 电缆连接用 定制款电缆直径8-12mm', E'["DF16K4B10S","DF16",4,"female"]', 0, '元/个', 23.664, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k4b10s' and c.id = '9b4f0044-e497-5fd7-887b-d45fb53a19c1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('47784edc-fa6a-5df1-be87-cc0c16f0ac48'::uuid, 'connector', E'df16k911', E'DF16系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径5-8mm', E'DF16K911', '圆形连接器', E'DF16KX11', null, '{}'::jsonb, 9040, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF16","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF16系列 航空插座 9芯电缆对接母插座 焊线式 电缆直径5-8mm', E'["DF16K911","DF16",9,"female"]', 0, '元/个', 21.392, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df16k911' and c.id = '47784edc-fa6a-5df1-be87-cc0c16f0ac48'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('86dc0a88-8790-5b45-b123-1338a0033962'::uuid, 'connector', E'df20j1210', E'DF20系列 航空插头 12芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J1210', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9050, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":12,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 12芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J1210","DF20",12,"male"]', 0, '元/个', 27.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j1210' and c.id = '86dc0a88-8790-5b45-b123-1338a0033962'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('41bbd899-b987-527c-987c-c17e059b5729'::uuid, 'connector', E'df20j1211', E'DF20系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径8-12mm', E'DF20J1211', '圆形连接器', E'DF20JX11', null, '{}'::jsonb, 9060, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":12,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径8-12mm', E'["DF20J1211","DF20",12,"male"]', 0, '元/个', 28.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j1211' and c.id = '41bbd899-b987-527c-987c-c17e059b5729'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a14334ab-018d-527a-8715-63a332eeb071'::uuid, 'connector', E'df20j1510', E'DF20系列 航空插头 15芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J1510', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9070, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":15,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 15芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J1510","DF20",15,"male"]', 0, '元/个', 27.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j1510' and c.id = 'a14334ab-018d-527a-8715-63a332eeb071'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('543bf93d-dd3b-5071-9050-76ca07f1da9f'::uuid, 'connector', E'df20j210', E'DF20系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J210', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9080, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":2,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 2芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J210","DF20",2,"male"]', 0, '元/个', 26.656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j210' and c.id = '543bf93d-dd3b-5071-9050-76ca07f1da9f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('df86df7e-1359-575d-aeec-c69d5b939b02'::uuid, 'connector', E'df20j310', E'DF20系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J310', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9090, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":3,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 3芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J310","DF20",3,"male"]', 0, '元/个', 26.656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j310' and c.id = 'df86df7e-1359-575d-aeec-c69d5b939b02'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a769557d-17e8-5c4c-a195-0f8e1c257e90'::uuid, 'connector', E'df20j410', E'DF20系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J410', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9100, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 4芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J410","DF20",4,"male"]', 0, '元/个', 26.656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j410' and c.id = 'a769557d-17e8-5c4c-a195-0f8e1c257e90'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('511b4f63-d063-52bc-8a54-21bfcae9c21e'::uuid, 'connector', E'df20j510', E'DF20系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J510', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9110, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":5,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 5芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J510","DF20",5,"male"]', 0, '元/个', 27.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j510' and c.id = '511b4f63-d063-52bc-8a54-21bfcae9c21e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('046dd8c3-c7b9-55a8-86ae-6112e8c28407'::uuid, 'connector', E'df20j610', E'DF20系列 航空插头 6芯(4大+2小针)直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J610', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9120, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":6,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 6芯(4大+2小针)直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J610","DF20",6,"male"]', 0, '元/个', 27.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j610' and c.id = '046dd8c3-c7b9-55a8-86ae-6112e8c28407'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c692212d-edbb-5954-8954-b15dc508673e'::uuid, 'connector', E'df20j6b10', E'DF20系列 航空插头 6B芯(2大+4小针)直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J6B10', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9130, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":6,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 6B芯(2大+4小针)直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J6B10","DF20",6,"male"]', 0, '元/个', 27.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j6b10' and c.id = 'c692212d-edbb-5954-8954-b15dc508673e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('eb657b15-9eeb-502b-a6fb-c79661d65a34'::uuid, 'connector', E'df20j710', E'DF20系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J710', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9140, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":7,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":15,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 7芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J710","DF20",7,"male"]', 0, '元/个', 27.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j710' and c.id = 'eb657b15-9eeb-502b-a6fb-c79661d65a34'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('85dd81a0-4514-535f-955a-684eefa81342'::uuid, 'connector', E'df20j810', E'DF20系列 航空插头 8芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J810', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9150, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":8,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 8芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J810","DF20",8,"male"]', 0, '元/个', 27.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j810' and c.id = '85dd81a0-4514-535f-955a-684eefa81342'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('11598c0d-e13d-55a2-bb7b-bdce94960116'::uuid, 'connector', E'df20j910', E'DF20系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径8-12mm', E'DF20J910', '圆形连接器', E'DF20JX10', null, '{}'::jsonb, 9160, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF20","pinCount":9,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 9芯直式电缆公插头 焊线式 电缆直径8-12mm', E'["DF20J910","DF20",9,"male"]', 0, '元/个', 27.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20j910' and c.id = '11598c0d-e13d-55a2-bb7b-bdce94960116'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('79f444a7-e844-5b1e-95f1-af5a1521c9fb'::uuid, 'connector', E'df20k1210', E'DF20系列 航空插头 12芯直式电缆母插头 焊线式 电缆直径8-12mm', E'DF20K1210', '圆形连接器', E'DF20KX10', null, '{}'::jsonb, 9170, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":12,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 12芯直式电缆母插头 焊线式 电缆直径8-12mm', E'["DF20K1210","DF20",12,"female"]', 0, '元/个', 27.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k1210' and c.id = '79f444a7-e844-5b1e-95f1-af5a1521c9fb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('8f6026a9-091c-580c-80b6-aea682647218'::uuid, 'connector', E'df20k1211', E'DF20系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径8-12mm', E'DF20K1211', '圆形连接器', E'DF20KX11', null, '{}'::jsonb, 9180, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":12,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 12芯电缆对接母插座 焊线式 电缆直径8-12mm', E'["DF20K1211","DF20",12,"female"]', 0, '元/个', 28.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k1211' and c.id = '8f6026a9-091c-580c-80b6-aea682647218'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a4e2f639-1602-5703-a2b4-7e3cba8190d9'::uuid, 'connector', E'df20k1511', E'DF20系列 航空插座 15芯电缆对接母插座 焊线式 电缆直径8-12mm', E'DF20K1511', '圆形连接器', E'DF20KX11', null, '{}'::jsonb, 9190, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":15,"rowCount":1,"ratedVoltageV":400,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 15芯电缆对接母插座 焊线式 电缆直径8-12mm', E'["DF20K1511","DF20",15,"female"]', 0, '元/个', 28.6, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k1511' and c.id = 'a4e2f639-1602-5703-a2b4-7e3cba8190d9'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd782b2b-2a91-5af7-990d-b6ecac5fa1a0'::uuid, 'connector', E'df20k410', E'DF20系列 航空插头 4芯直式电缆插头 母头 焊线式 电缆直径8-12mm', E'DF20K410', '圆形连接器', E'DF20KX10', null, '{}'::jsonb, 9200, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 4芯直式电缆插头 母头 焊线式 电缆直径8-12mm', E'["DF20K410","DF20",4,"female"]', 0, '元/个', 26.656, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k410' and c.id = 'dd782b2b-2a91-5af7-990d-b6ecac5fa1a0'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('94a1c652-1c24-53d9-b5a3-a8def81d5acc'::uuid, 'connector', E'df20k411', E'DF20系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径8-12mm', E'DF20K411', '圆形连接器', E'DF20KX11', null, '{}'::jsonb, 9210, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":30,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径8-12mm', E'["DF20K411","DF20",4,"female"]', 0, '元/个', 27.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k411' and c.id = '94a1c652-1c24-53d9-b5a3-a8def81d5acc'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('ca5a3e48-3dfd-5867-aa31-1a232ee85d96'::uuid, 'connector', E'df20k510', E'DF20系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径8-12mm', E'DF20K510', '圆形连接器', E'DF20KX10', null, '{}'::jsonb, 9220, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":5,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 5芯直式电缆母插头 焊线式 电缆直径8-12mm', E'["DF20K510","DF20",5,"female"]', 0, '元/个', 27.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k510' and c.id = 'ca5a3e48-3dfd-5867-aa31-1a232ee85d96'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dd9b74f9-55a9-5b34-b45d-1434489e326e'::uuid, 'connector', E'df20k610', E'DF20系列 航空插头 6芯(4大+2小针)直式电缆母插头 焊线式 电缆直径8-12mm', E'DF20K610', '圆形连接器', E'DF20KX10', null, '{}'::jsonb, 9230, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":6,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插头 6芯(4大+2小针)直式电缆母插头 焊线式 电缆直径8-12mm', E'["DF20K610","DF20",6,"female"]', 0, '元/个', 27.304, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k610' and c.id = 'dd9b74f9-55a9-5b34-b45d-1434489e326e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f2e45198-b872-5f8f-89b8-41a83295d331'::uuid, 'connector', E'df20k6b11', E'DF20系列 航空插座 6B芯(2大+4小针)电缆对接母插座 焊线式 电缆直径8-12mm', E'DF20K6B11', '圆形连接器', E'DF20KX11', null, '{}'::jsonb, 9240, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF20","pinCount":6,"rowCount":1,"ratedVoltageV":500,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"锌合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF20系列 航空插座 6B芯(2大+4小针)电缆对接母插座 焊线式 电缆直径8-12mm', E'["DF20K6B11","DF20",6,"female"]', 0, '元/个', 27.952, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df20k6b11' and c.id = 'f2e45198-b872-5f8f-89b8-41a83295d331'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('dac12315-a712-5219-8f5a-ed16ac78900a'::uuid, 'connector', E'df28j1810', E'DF28系列 航空插头 18芯直式电缆插头 公头 焊线式 电缆直径13-16mm', E'DF28J1810', '圆形连接器', E'DF28JX10', null, '{}'::jsonb, 9250, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":18,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插头 18芯直式电缆插头 公头 焊线式 电缆直径13-16mm', E'["DF28J1810","DF28",18,"male"]', 0, '元/个', 28.992, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j1810' and c.id = 'dac12315-a712-5219-8f5a-ed16ac78900a'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('0b01a3fc-91c9-5bcd-ba3c-e1384546addb'::uuid, 'connector', E'df28j1811', E'DF28系列 航空插座 18芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DF28J1811', '圆形连接器', E'DF28JX11', null, '{}'::jsonb, 9260, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":18,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 18芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DF28J1811","DF28",18,"male"]', 0, '元/个', 28.992, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j1811' and c.id = '0b01a3fc-91c9-5bcd-ba3c-e1384546addb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('2ab53d87-15bc-5b96-a7de-9268ce1b6239'::uuid, 'connector', E'df28j2410', E'DF28系列 航空插头 24芯直式电缆公插头 焊线式 电缆直径13-16mm', E'DF28J2410', '圆形连接器', E'DF28JX10', null, '{}'::jsonb, 9270, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":24,"rowCount":1,"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插头 24芯直式电缆公插头 焊线式 电缆直径13-16mm', E'["DF28J2410","DF28",24,"male"]', 0, '元/个', 30.36, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j2410' and c.id = '2ab53d87-15bc-5b96-a7de-9268ce1b6239'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('d18249c9-69d0-5534-8f7e-fdc9ddab9cc7'::uuid, 'connector', E'df28j410', E'DF28系列 航空插头 4芯直式电缆插头 公头 焊线式 电缆直径13-16mm', E'DF28J410', '圆形连接器', E'DF28JX10', null, '{}'::jsonb, 9280, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插头 4芯直式电缆插头 公头 焊线式 电缆直径13-16mm', E'["DF28J410","DF28",4,"male"]', 0, '元/个', 27.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j410' and c.id = 'd18249c9-69d0-5534-8f7e-fdc9ddab9cc7'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('92a5b766-d398-54ab-a5f8-f5cc5cbff1c4'::uuid, 'connector', E'df28j411', E'DF28系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径13-16mm', E'DF28J411', '圆形连接器', E'DF28JX11', null, '{}'::jsonb, 9290, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"male","series":"DF28","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 4芯电缆对接公插座 焊线式 电缆直径13-16mm', E'["DF28J411","DF28",4,"male"]', 0, '元/个', 27.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28j411' and c.id = '92a5b766-d398-54ab-a5f8-f5cc5cbff1c4'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('3167cc63-726c-59c7-8f4c-98e8de166daa'::uuid, 'connector', E'df28k1810', E'DF28系列 航空插头 18芯直式电缆插头 母头 焊线式 电缆直径13-16mm', E'DF28K1810', '圆形连接器', E'DF28KX10', null, '{}'::jsonb, 9300, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":18,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插头 18芯直式电缆插头 母头 焊线式 电缆直径13-16mm', E'["DF28K1810","DF28",18,"female"]', 0, '元/个', 28.992, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k1810' and c.id = '3167cc63-726c-59c7-8f4c-98e8de166daa'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c569f9ae-4e3a-5e6e-b106-38393e23d3cb'::uuid, 'connector', E'df28k1811', E'DF28系列 航空插座 18芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DF28K1811', '圆形连接器', E'DF28KX11', null, '{}'::jsonb, 9310, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":18,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":10,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 18芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DF28K1811","DF28",18,"female"]', 0, '元/个', 28.992, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k1811' and c.id = 'c569f9ae-4e3a-5e6e-b106-38393e23d3cb'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c2b9cd81-3d13-55d2-9c89-54944b6c0ee6'::uuid, 'connector', E'df28k410', E'DF28系列 航空插头 4芯直式电缆插头 母头 焊线式 电缆直径13-16mm', E'DF28K410', '圆形连接器', E'DF28KX10', null, '{}'::jsonb, 9320, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插头 4芯直式电缆插头 母头 焊线式 电缆直径13-16mm', E'["DF28K410","DF28",4,"female"]', 0, '元/个', 27.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k410' and c.id = 'c2b9cd81-3d13-55d2-9c89-54944b6c0ee6'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('c5482148-aa9e-5768-93b9-0d5d4879427e'::uuid, 'connector', E'df28k411', E'DF28系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径13-16mm', E'DF28K411', '圆形连接器', E'DF28KX11', null, '{}'::jsonb, 9330, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF28","pinCount":4,"rowCount":1,"ratedVoltageV":500,"ratedCurrentA":25,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF28系列 航空插座 4芯电缆对接母插座 焊线式 电缆直径13-16mm', E'["DF28K411","DF28",4,"female"]', 0, '元/个', 27.496, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df28k411' and c.id = 'c5482148-aa9e-5768-93b9-0d5d4879427e'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('a1b96dbd-b1f3-54e2-b069-c3652b675463'::uuid, 'connector', E'df8k410', E'DF8系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径3-4mm', E'DF8K410', '圆形连接器', E'DF8KX10', null, '{}'::jsonb, 9340, (select id from public.suppliers where supplier_no = 'A551'), E'{"connectorType":"female","series":"DF8","pinCount":4,"rowCount":1,"ratedVoltageV":30,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":85},"matingCyclesMin":500,"ingressProtection":"IP67","housingMaterial":"铜合金镀铬","contactMaterial":"黄铜，镀金"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'DF8系列 航空插头 4芯直式电缆母插头 焊线式 电缆直径3-4mm', E'["DF8K410","DF8",4,"female"]', 0, '元/个', 18, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'df8k410' and c.id = 'a1b96dbd-b1f3-54e2-b069-c3652b675463'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('f86a982d-f3cd-5f5c-9602-88031ad6c86b'::uuid, 'connector', E'lp12-p0410-01-001', E'LP12系列 4芯公插头 焊接式 塑胶+金属款 5A', E'LP12-P0410-01-001', '圆形连接器', E'LP12-PXX10-01-001', null, '{}'::jsonb, 9350, null, E'{"connectorType":"male","series":"LP12","pinCount":4,"rowCount":1,"shielded":false,"ratedVoltageV":125,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":80},"matingCyclesMin":1700,"ingressProtection":"IP67","housingMaterial":"锌合金+PBT"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'LP12系列 4芯公插头 焊接式 塑胶+金属款 5A', E'["LP12-P0410-01-001","LP12",4,"male"]', 0, '元/个', 14.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'lp12-p0410-01-001' and c.id = 'f86a982d-f3cd-5f5c-9602-88031ad6c86b'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('4df28b0e-a911-55e8-940a-ebb9171a041f'::uuid, 'connector', E'lp12-p0810-01-001', E'LP12系列 8芯公插头 焊接式 塑胶+金属款 3A', E'LP12-P0810-01-001', '圆形连接器', E'LP12-PXX10-01-001', null, '{}'::jsonb, 9360, null, E'{"connectorType":"male","series":"LP12","pinCount":8,"rowCount":1,"shielded":false,"ratedVoltageV":100,"ratedCurrentA":3,"temperatureRangeC":{"min":-40,"max":80},"matingCyclesMin":1700,"ingressProtection":"IP67","housingMaterial":"锌合金+PBT"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'LP12系列 8芯公插头 焊接式 塑胶+金属款 3A', E'["LP12-P0810-01-001","LP12",8,"male"]', 0, '元/个', 15.4, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'lp12-p0810-01-001' and c.id = '4df28b0e-a911-55e8-940a-ebb9171a041f'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

insert into public.catalog_items (id, kind, code, name, model, resource_group, description, image_path, image_variants, sort_order, supplier_id, spec)
values ('319861d9-7122-546e-9959-523d55ff8bc1'::uuid, 'connector', E'lp16-p0910-03-001', E'LP16系列 9芯公插头 焊接式 金属款', E'LP16-P0910-03-001', '圆形连接器', E'LP16-PXX10-03-001', null, '{}'::jsonb, 9370, null, E'{"connectorType":"male","series":"LP16","pinCount":9,"rowCount":1,"shielded":true,"ratedVoltageV":250,"ratedCurrentA":5,"temperatureRangeC":{"min":-40,"max":80},"matingCyclesMin":1700,"ingressProtection":"IP67","housingMaterial":"锌合金镀镍"}'::jsonb)
on conflict (kind, code) do nothing;
insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, tax_included_price, source_name)
select c.id, 'connector', E'LP16系列 9芯公插头 焊接式 金属款', E'["LP16-P0910-03-001","LP16",9,"male"]', 0, '元/个', 25, E'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
from public.catalog_items c where c.kind = 'connector' and c.code = E'lp16-p0910-03-001' and c.id = '319861d9-7122-546e-9959-523d55ff8bc1'::uuid
on conflict (kind, resource_id, specification, length_mm, unit) do nothing;

commit;
