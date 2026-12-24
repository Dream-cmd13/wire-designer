import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';
import { DEFAULT_PRICING_SETTINGS } from '../../../server/pricing';

const sales = '00000000-0000-4000-8000-000000000001';
const engineer = '00000000-0000-4000-8000-000000000002';
const admin = '00000000-0000-4000-8000-000000000003';
const material = '00000000-0000-4000-8000-000000000004';
const db = new PGlite();
async function asUser(id: string) {
  await db.exec(`reset role; set role authenticated; select set_config('request.jwt.claim.sub', '${id}', false);`);
}
async function scalar(sql: string) { return (await db.query<Record<string, unknown>>(sql)).rows[0]; }

describe('real PostgreSQL pricing permissions', () => {
  beforeAll(async () => {
    await db.exec(`
      create role anon; create role authenticated; create role service_role bypassrls;
      create schema auth; create table auth.users(id uuid primary key, email text, raw_app_meta_data jsonb not null default '{}', encrypted_password text);
      create function auth.uid() returns uuid language sql stable as
        $$select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid$$;
      grant usage on schema auth to anon, authenticated, service_role;
      grant execute on function auth.uid() to anon, authenticated, service_role;
      create schema storage; create table storage.objects(id uuid default gen_random_uuid(), bucket_id text, name text);
      alter table storage.objects enable row level security;
      grant usage on schema storage to anon, authenticated, service_role;
      grant select on storage.objects to authenticated;
      insert into auth.users values ('${sales}','sales@test'), ('${engineer}','engineer@test'), ('${admin}','admin@test');
    `);
    for (const file of ['10_schema/01_core', '10_schema/02_catalog', '10_schema/03_material_prices',
      '10_schema/04_suppliers', '10_schema/05_finished_harness_materials', '10_schema/06_finished_harness_cost_analyses',
      '10_schema/07_pricing_permissions', '10_schema/10_model_assets', '30_security/01_rls', '30_security/02_pricing_permissions']) {
      await db.exec(readFileSync(`supabase/sql/${file}.sql`, 'utf8').replace('create extension if not exists pgcrypto;', ''));
    }
    await db.exec(readFileSync('supabase/updates/20261013_password_change_required.sql', 'utf8'));
    await db.exec(`
      insert into public.user_roles values ('${engineer}','engineer'), ('${admin}','admin');
      insert into public.catalog_items(id,kind,code,name,model,spec) values ('${material}','connector','test','M12','M12','{"connectorType":"male","pinCount":4,"pinLabels":["1","2","3","4"],"series":"M12","shielded":true}');
      insert into public.material_prices(resource_id,kind,name,specification,length_mm,unit,tax_included_price,source_name)
        values ('${material}','connector','M12','[]',0,'元/个',2,'test');
      insert into public.finished_harness_materials(platform_no,son_name,total_cost,quote_price,sales_price,son_price_low,has_cost_analysis,source_excel_url)
        values ('TEST','test',10,20,15,12,true,'secret.xlsx');
      insert into public.finished_harness_cost_analyses(platform_no,source_excel_file,source_sheet_name,total_cost)
        values ('TEST','secret.xlsx','TEST',10);
      insert into storage.objects(bucket_id,name) values ('cost-analysis-sources','secret.xlsx');
    `);
  }, 30000);
  afterAll(async () => { await db.close(); });
  it('preserves existing data and blocks tables, storage, owner views and admin RPCs until password change', async () => {
    const migration = readFileSync('supabase/updates/20261013_password_change_required.sql', 'utf8');
    await db.exec(migration);
    await db.exec(migration);
    expect(await scalar('select count(*)::int as count from public.catalog_items')).toEqual({ count: 1 });
    await db.exec(`update auth.users set raw_app_meta_data = '{"must_change_password":true}' where id = '${admin}'`);
    await asUser(admin);
    expect(await scalar('select public.current_app_role() as role')).toEqual({ role: 'password_required' });
    for (const table of ['catalog_items', 'material_prices', 'finished_harness_materials_visible']) {
      expect(await scalar(`select count(*)::int as count from public.${table}`)).toEqual({ count: 0 });
    }
    expect(await scalar('select count(*)::int as count from storage.objects')).toEqual({ count: 0 });
    await expect(db.exec('select * from public.list_app_users()')).rejects.toThrow('Forbidden');
    await expect(db.exec(`select public.assign_user_role('${sales}', 'admin')`)).rejects.toThrow('Forbidden');
    await db.exec(`reset role; update auth.users set raw_app_meta_data = '{}' where id = '${admin}'`);
    await asUser(admin);
    expect(await scalar('select public.current_app_role() as role')).toEqual({ role: 'admin' });
    expect(await scalar('select count(*)::int as count from public.catalog_items')).toEqual({ count: 1 });
  });
  it('denies direct sensitive reads and writes to sales while allowing catalog and safe quote', async () => {
    await asUser(sales);
    expect(await scalar('select public.current_app_role() as role')).toEqual({ role: 'sales' });
    for (const table of ['material_prices','pricing_settings','finished_harness_materials','finished_harness_cost_analyses']) {
      expect(await scalar(`select count(*)::int as count from public.${table}`)).toEqual({ count: 0 });
    }
    expect(await scalar('select count(*)::int as count from storage.objects')).toEqual({ count: 0 });
    expect(await scalar('select total_cost, quote_price, sales_price, son_price_low, source_excel_url from public.finished_harness_materials_visible')).toEqual({
      total_cost: null, quote_price: '20', sales_price: null, son_price_low: null, source_excel_url: null,
    });
    await expect(db.exec(`insert into public.user_roles values ('${sales}','admin')`)).rejects.toThrow();
    await expect(db.exec(`select public.assign_user_role('${sales}','admin')`)).rejects.toThrow('Forbidden');
    await expect(db.exec(`select public.quote_snapshot('${admin}')`)).rejects.toThrow();
    await expect(db.exec(`insert into public.material_prices(resource_id,kind,name,specification,length_mm,unit,tax_included_price,source_name)
      values ('${material}','connector','M12','[1]',0,'元/个',3,'hack')`)).rejects.toThrow();
  });
  it('engineers can read, update prices and save parameters, with version checks and auditing', async () => {
    await asUser(engineer);
    expect(await scalar('select count(*)::int as count from public.material_prices')).toEqual({ count: 1 });
    expect(await scalar('select count(*)::int as count from storage.objects')).toEqual({ count: 1 });
    await db.exec('update public.material_prices set tax_included_price = 3');
    const result = await scalar(`select public.save_pricing_settings(1, (select settings from public.pricing_settings)) as version`);
    expect(result).toEqual({ version: 2 });
    await expect(db.exec(`select public.save_pricing_settings(1, (select settings from public.pricing_settings))`)).rejects.toThrow('修改');
    await expect(db.exec(`select public.save_pricing_settings(2, '{"marginRate":"1"}'::jsonb)`)).rejects.toThrow('Invalid');
    await expect(db.exec(`select public.assign_user_role('${sales}','admin')`)).rejects.toThrow('Forbidden');
    await expect(db.exec(`update public.pricing_settings set version = 999`)).rejects.toThrow();
  });
  it('validates price imports in the database and rolls back invalid batches', async () => {
    await asUser(engineer);
    const entry = { kind: 'connector', resourceId: material, name: 'M12', specification: '[]', lengthMm: 0, unit: '元/个', taxIncludedPrice: '4' };
    const merge = (rows: unknown[]) => db.query('select public.import_material_prices($1::jsonb, $2::text)', [JSON.stringify(rows), 'import.xlsx']);
    await expect(merge([entry, entry])).rejects.toThrow('Duplicate');
    await expect(merge([])).rejects.toThrow('Invalid');
    await expect(merge(Array.from({ length: 10001 }, () => entry))).rejects.toThrow('Invalid');
    await expect(merge([entry, { ...entry, specification: '[1]', taxIncludedPrice: '0.1234567' }])).rejects.toThrow();
    await expect(merge([entry, { ...entry, resourceId: sales }])).rejects.toThrow();
    expect(await scalar('select tax_included_price from public.material_prices')).toEqual({ tax_included_price: '3' });
    await merge([entry]);
    expect(await scalar('select tax_included_price from public.material_prices')).toEqual({ tax_included_price: '4' });
    await asUser(sales);
    await expect(merge([entry])).rejects.toThrow('Forbidden');
  });
  it('saves manual prices atomically with conflict checks, audit and role enforcement', async () => {
    await db.exec('reset role');
    const migration = readFileSync('supabase/updates/20261012_material_price_edit.sql', 'utf8');
    expect(migration).toBe(readFileSync('supabase/sql/10_schema/08_material_price_edit.sql', 'utf8'));
    const before = await db.query('select * from public.material_prices order by id');
    await db.exec(migration);
    await db.exec(migration);
    expect(await db.query('select * from public.material_prices order by id')).toEqual(before);
    await asUser(engineer);
    const current = await scalar('select updated_at::text as stamp from public.material_prices');
    const entry = { kind: 'connector', resourceId: material, name: 'M12', specification: '[]',
      lengthMm: 0, unit: '元/个', taxIncludedPrice: '0.123456', expectedUpdatedAt: current?.stamp };
    const save = (rows: unknown[]) => db.query('select public.save_material_prices($1::jsonb)', [JSON.stringify(rows)]);
    await save([entry]);
    expect(await scalar('select tax_included_price from public.material_prices')).toEqual({ tax_included_price: '0.123456' });
    await expect(save([{ ...entry, taxIncludedPrice: '9' }])).rejects.toThrow('Price conflict');
    await expect(save([{ ...entry, expectedUpdatedAt: null }])).rejects.toThrow('Price conflict');
    const fresh = await scalar('select updated_at::text as stamp from public.material_prices');
    await expect(save([{ ...entry, expectedUpdatedAt: fresh?.stamp, taxIncludedPrice: '5' },
      { ...entry, specification: '[1]', expectedUpdatedAt: null, taxIncludedPrice: '-1' }])).rejects.toThrow();
    expect(await scalar('select tax_included_price from public.material_prices')).toEqual({ tax_included_price: '0.123456' });
    await expect(save([{ ...entry, expectedUpdatedAt: fresh?.stamp, taxIncludedPrice: '1.1234567' }])).rejects.toThrow();
    await expect(save([entry, entry])).rejects.toThrow();
    await save([{ ...entry, expectedUpdatedAt: fresh?.stamp, taxIncludedPrice: '0' }]);
    await asUser(sales);
    await expect(save([{ ...entry, specification: '[1]', expectedUpdatedAt: null }])).rejects.toThrow('Forbidden');
    await asUser(admin);
    await save([{ ...entry, specification: '[1]', expectedUpdatedAt: null }]);
    expect(await scalar("select count(*)::int as count from public.pricing_audit where after_value->>'source_name' = '页面编辑'"))
      .toEqual({ count: 3 });
    const snapshot = await db.query('select * from public.material_prices order by specification');
    const audit = await scalar('select count(*)::int as count from public.pricing_audit');
    const stamps = await db.query<{ specification: string; stamp: string }>('select specification, updated_at::text as stamp from public.material_prices');
    const firstStamp = stamps.rows.find(r => r.specification === '[1]')!.stamp;
    // '[1]' sorts before '[]': the first update really executes before the stale second row fails.
    await expect(save([
      { ...entry, specification: '[1]', expectedUpdatedAt: firstStamp, taxIncludedPrice: '99' },
      { ...entry, expectedUpdatedAt: '2000-01-01T00:00:00Z', taxIncludedPrice: '88' },
    ])).rejects.toThrow('Price conflict');
    expect(await db.query('select * from public.material_prices order by specification')).toEqual(snapshot);
    expect(await scalar('select count(*)::int as count from public.pricing_audit')).toEqual(audit);

  });
  it('upgrades existing settings without losing other prices and can safely run twice', async () => {
    await db.exec('reset role');
    await db.exec(`update public.pricing_settings set settings =
      jsonb_set(settings - 'finishingLaborRates', '{laborRates}',
        (settings->'laborRates') || '{"电测":"9","外观":"8","包装人工":"7","裁线":"0.08"}'::jsonb)`);
    const before = await scalar('select version from public.pricing_settings');
    const update = readFileSync('supabase/updates/20261012_finishing_labor_rates.sql', 'utf8');
    await db.exec(update);
    const after = await scalar('select version, settings from public.pricing_settings');
    expect(after?.version).toBe(Number(before?.version) + 1);
    expect(after?.settings).toEqual({
      ...DEFAULT_PRICING_SETTINGS, version: undefined,
      laborRates: { ...DEFAULT_PRICING_SETTINGS.laborRates, 裁线: '0.08' },
      finishingLaborRates: {
        '500': { 电测: '0.05', 外观: '0.05', 包装人工: '0.05' },
        '1000': { 电测: '0.10', 外观: '0.20', 包装人工: '0.10' },
        '2000': { 电测: '0.10', 外观: '0.20', 包装人工: '0.20' },
        '3000': { 电测: '0.10', 外观: '0.20', 包装人工: '0.20' },
        '5000': { 电测: '0.10', 外观: '0.20', 包装人工: '0.30' },
      },
    });
    await db.exec(update);
    expect(await scalar('select version, settings from public.pricing_settings')).toEqual(after);
    await db.exec(readFileSync('supabase/updates/20261012_tinning_labor_rates.sql', 'utf8'));
  });
  it('upgrades tinning rates once, preserves existing data and validates the new rate', async () => {
    await db.exec('reset role');
    await db.exec(`update public.pricing_settings set settings = jsonb_set(settings, '{laborRates}',
      ((settings->'laborRates') - '沾锡') || '{"去皮":"0.02","处理编织":"0.20","热缩编织":"0.30"}'::jsonb)`);
    const before = await scalar('select version, settings from public.pricing_settings');
    const materialBefore = await scalar('select count(*)::int as count from public.material_prices');
    const migration = readFileSync('supabase/updates/20261012_tinning_labor_rates.sql', 'utf8');
    await db.exec(migration);
    const after = await scalar('select version, settings from public.pricing_settings');
    const original = before!.settings as typeof DEFAULT_PRICING_SETTINGS;
    expect(after).toEqual({ version: Number(before!.version) + 1, settings: {
      ...original, laborRates: { ...original.laborRates, 去皮: '0.05', 沾锡: '0.05', 处理编织: '0.10', 热缩编织: '0.10' },
    } });
    expect(await scalar('select count(*)::int as count from public.material_prices')).toEqual(materialBefore);
    await db.exec(migration);
    expect(await scalar('select version, settings from public.pricing_settings')).toEqual(after);
    await asUser(engineer);
    for (const rate of [null, '-0.05', '0.1234567', 0.05]) {
      const settings = after!.settings as typeof DEFAULT_PRICING_SETTINGS;
      await expect(db.query('select public.save_pricing_settings($1, $2::jsonb)',
        [after!.version as number, JSON.stringify({ ...settings, laborRates: { ...settings.laborRates, 沾锡: rate } })])).rejects.toThrow('Invalid');
    }
    expect(await scalar('select version, settings from public.pricing_settings')).toEqual(after);
  });
  it('updates only outer stripping and does not repeat the version change', async () => {
    await db.exec('reset role');
    await db.exec(`update public.pricing_settings set settings = jsonb_set(settings, '{laborRates,去外皮}', '"0.02"'::jsonb)`);
    const before = await scalar('select version, settings from public.pricing_settings');
    const migration = readFileSync('supabase/updates/20261012_outer_strip_rate.sql', 'utf8');
    await db.exec(migration);
    const after = await scalar('select version, settings from public.pricing_settings');
    const original = before!.settings as typeof DEFAULT_PRICING_SETTINGS;
    expect(after).toEqual({ version: Number(before!.version) + 1, settings: {
      ...original, laborRates: { ...original.laborRates, 去外皮: '0.05' },
    } });
    await db.exec(migration);
    expect(await scalar('select version, settings from public.pricing_settings')).toEqual(after);
  });
  it('upgrades finishing tiers to 20m idempotently without losing laborRates or material_prices', async () => {
    await db.exec('reset role');
    const before = await scalar('select version, settings from public.pricing_settings');
    const materialBefore = await db.query('select * from public.material_prices order by id');
    const migration = readFileSync('supabase/updates/20261224_finishing_labor_rates_20m.sql', 'utf8');
    await db.exec(migration);
    const after = await scalar('select version, settings from public.pricing_settings');
    const original = before!.settings as typeof DEFAULT_PRICING_SETTINGS;
    expect(after).toEqual({
      version: Number(before!.version) + 1,
      settings: {
        ...original,
        laborRates: { ...original.laborRates, 裁线: '0.08' },
        finishingLaborRates: DEFAULT_PRICING_SETTINGS.finishingLaborRates,
      },
    });
    expect(await db.query('select * from public.material_prices order by id')).toEqual(materialBefore);
    // Re-running migration is idempotent and does not bump version again.
    await db.exec(migration);
    expect(await scalar('select version, settings from public.pricing_settings')).toEqual(after);
    // Engineer edits to new tiers are preserved when migration runs again.
    await asUser(engineer);
    const edited = {
      ...(after!.settings as typeof DEFAULT_PRICING_SETTINGS),
      finishingLaborRates: {
        ...DEFAULT_PRICING_SETTINGS.finishingLaborRates,
        '1000': { 电测: '0.25', 外观: '0.22', 包装人工: '0.15' },
      },
    };
    await db.query('select public.save_pricing_settings($1, $2::jsonb)', [after!.version as number, JSON.stringify(edited)]);
    const savedByEngineer = await scalar('select version, settings from public.pricing_settings');
    await db.exec('reset role');
    await db.exec(migration);
    expect(await scalar('select version, settings from public.pricing_settings')).toEqual(savedByEngineer);
  });
  it('persists editable finishing tiers and rejects malformed data atomically', async () => {
    await asUser(engineer);
    const before = await scalar('select version, settings from public.pricing_settings');
    const settings = before!.settings as typeof DEFAULT_PRICING_SETTINGS;
    const changed = { ...settings, finishingLaborRates: { ...settings.finishingLaborRates,
      '1000': { 电测: '0.123456', 外观: '0', 包装人工: '0.45' },
    } };
    await db.query('select public.save_pricing_settings($1, $2::jsonb)', [before!.version as number, JSON.stringify(changed)]);
    const saved = await scalar('select version, settings from public.pricing_settings');
    expect(saved?.settings).toEqual(changed);
    for (const invalid of [null, {}, [], { ...changed.finishingLaborRates, '25000': {} },
      ...[null, {}, { 电测: 0.1, 外观: '0.2', 包装人工: '0.3' },
        { 电测: '-1', 外观: '0.2', 包装人工: '0.3' },
        { 电测: '0.1234567', 外观: '0.2', 包装人工: '0.3' },
      ].map(tier => ({ ...changed.finishingLaborRates, '1000': tier })),
    ]) {
      await expect(db.query('select public.save_pricing_settings($1, $2::jsonb)',
        [saved!.version as number, JSON.stringify({ ...changed, finishingLaborRates: invalid })])).rejects.toThrow('Invalid');
    }
    expect(await scalar('select version, settings from public.pricing_settings')).toEqual(saved);
    await asUser(sales);
    await expect(db.query('select public.save_pricing_settings($1, $2::jsonb)',
      [saved!.version as number, JSON.stringify(changed)])).rejects.toThrow('Forbidden');
  });
  it('admins assign roles and downgrades take effect for the next database request', async () => {
    await asUser(admin);
    expect((await db.query('select * from public.list_app_users()')).rows).toHaveLength(3);
    expect(Number((await scalar('select count(*) as count from public.pricing_audit'))?.count)).toBeGreaterThan(0);
    await db.exec(`select public.assign_user_role('${engineer}','sales')`);
    await expect(db.exec(`select public.assign_user_role('${admin}','sales')`)).rejects.toThrow('自己');
    await asUser(engineer);
    expect(await scalar('select count(*)::int as count from public.material_prices')).toEqual({ count: 0 });
    expect(await scalar('select count(*)::int as count from storage.objects')).toEqual({ count: 0 });
  });
  it('records the authenticated updater for edits and imports without rewriting historical prices', async () => {
    await db.exec('reset role');
    await db.exec("alter table auth.users add column raw_user_meta_data jsonb default '{}'::jsonb");
    await db.query("update public.user_roles set role = 'engineer' where user_id = $1", [engineer]);
    await db.query("update auth.users set raw_user_meta_data = $1::jsonb where id = $2", [JSON.stringify({ display_name: '张工' }), engineer]);
    const before = await db.query('select id, tax_included_price, updated_at::text from public.material_prices order by id');
    const migration = readFileSync('supabase/updates/20261012_material_price_updater.sql', 'utf8');
    expect(migration).toBe(readFileSync('supabase/sql/10_schema/09_material_price_updater.sql', 'utf8'));
    await db.exec(migration);
    await db.exec(migration);
    expect(await db.query('select id, tax_included_price, updated_at::text from public.material_prices order by id')).toEqual(before);
    expect(await scalar('select count(*)::int as count from public.material_prices where updated_by is not null')).toEqual({ count: 0 });
    await asUser(engineer);
    // Attempting to spoof the updater and timestamp must be overwritten by database triggers.
    await db.query("update public.material_prices set tax_included_price = 12, updated_by = $1, updated_by_name = '伪造用户', updated_at = '2000-01-01' where specification = '[]'", [admin]);
    expect(await scalar("select updated_by, updated_by_name, updated_at > '2000-01-02'::timestamptz as fresh from public.material_prices where specification = '[]'"))
      .toEqual({ updated_by: engineer, updated_by_name: '张工', fresh: true });
    await asUser(admin);
    await db.query('select public.import_material_prices($1::jsonb, $2)', [JSON.stringify([{ kind: 'connector', resourceId: material, name: 'M12', specification: '[]', lengthMm: 0, unit: '元/个', taxIncludedPrice: '13' }]), 'test.xlsx']);
    expect(await scalar("select updated_by, updated_by_name from public.material_prices where specification = '[]'"))
      .toEqual({ updated_by: admin, updated_by_name: 'admin' });
    expect(await scalar("select after_value->>'updated_by' as actor from public.pricing_audit where action = 'material_prices:UPDATE' order by id desc limit 1"))
      .toEqual({ actor: admin });
    await asUser(sales);
    expect(await scalar('select count(*)::int as count from public.material_prices')).toEqual({ count: 0 });
  });
  it('records initial price entry and replaces metadata with the latest editor', async () => {
    const entry = { kind: 'connector', resourceId: material, name: 'M12', specification: '["metadata-lifecycle"]',
      lengthMm: 0, unit: '元/个', taxIncludedPrice: '10', expectedUpdatedAt: null as string | null };
    await asUser(engineer);
    await db.query('select public.save_material_prices($1::jsonb)', [JSON.stringify([entry])]);
    const first = await scalar(`select updated_at::text as stamp, updated_by, updated_by_name,
      updated_at > '2020-01-01'::timestamptz as fresh from public.material_prices where specification = '["metadata-lifecycle"]'`);
    expect(first).toMatchObject({ updated_by: engineer, updated_by_name: '张工', fresh: true });
    await asUser(admin);
    await db.query('select public.save_material_prices($1::jsonb)', [JSON.stringify([{ ...entry,
      taxIncludedPrice: '11', expectedUpdatedAt: first.stamp }])]);
    const latest = await scalar(`select updated_at::text as stamp, updated_by, updated_by_name,
      tax_included_price from public.material_prices where specification = '["metadata-lifecycle"]'`);
    expect(latest).toMatchObject({ updated_by: admin, updated_by_name: 'admin', tax_included_price: '11' });
    expect(Date.parse(String(latest.stamp))).toBeGreaterThan(Date.parse(String(first.stamp)));
  });
  it('tightens the overmold catalog constraint without touching data and aborts on legacy TPE rows', async () => {
    await db.exec('reset role');
    const migration = readFileSync('supabase/updates/20261013_overmold_pvc_only.sql', 'utf8');
    /** 从迁移脚本末尾的备份注释还原原约束，用于模拟收紧前的数据库。 */
    const legacyConstraint = migration
      .split('-- 原约束定义（2026-10-13 收紧前）')[1]
      .split('-- ============================================================================')[0]
      .split('\n')
      .filter((line) => line.startsWith('--'))
      .map((line) => line.slice(2))
      .join('\n');
    await db.exec(`
      insert into public.catalog_items(id,kind,code,name,model,spec) values
        ('40000000-0000-4000-8000-000000000201','overmold','pvc-45p-straight','黑色PVC 45P直头外模','PVC-45P-STRAIGHT','{"innerForm":"straight","outerForm":"straight","innerMaterial":"低密度透明PE","outerHardness":"45P","outerMaterial":"黑色PVC"}'),
        ('40000000-0000-4000-8000-000000000202','overmold','pvc-45p-bent','黑色PVC 45P弯头外模','PVC-45P-BENT','{"innerForm":"bent","outerForm":"bent","innerMaterial":"低密度透明PE","outerHardness":"45P","outerMaterial":"黑色PVC"}')`);
    const before = await db.query('select id, kind, code, spec from public.catalog_items order by code');
    await db.exec(migration);
    await db.exec(migration);
    expect(await db.query('select id, kind, code, spec from public.catalog_items order by code')).toEqual(before);
    await expect(db.exec(`insert into public.catalog_items(kind,code,name,model,spec)
      values ('overmold','tpe-straight','TPE直头','TPE','{"outerForm":"straight","outerMaterial":"黑色TPE"}')`)).rejects.toThrow();
    await expect(db.exec(`insert into public.catalog_items(kind,code,name,model,spec)
      values ('overmold','pvc-no-hardness','PVC无硬度','PVC','{"outerForm":"straight","outerMaterial":"黑色PVC"}')`)).rejects.toThrow();

    await db.exec('alter table public.catalog_items drop constraint catalog_items_overmold_spec_check');
    await db.exec(legacyConstraint);
    await db.exec(`insert into public.catalog_items(kind,code,name,model,spec)
      values ('overmold','tpe-legacy','TPE遗留外模','TPE','{"outerForm":"straight","outerMaterial":"黑色TPE"}')`);
    const definition = () => db.query("select pg_get_constraintdef(oid) as definition from pg_constraint where conname = 'catalog_items_overmold_spec_check'");
    const legacyDefinition = await definition();
    const legacyRows = await db.query('select id, kind, code, spec from public.catalog_items order by code');
    await expect(db.exec(migration)).rejects.toThrow('不符合黑色 PVC 45P 目标规则');
    await db.exec('rollback');
    expect(await definition()).toEqual(legacyDefinition);
    expect(await db.query('select id, kind, code, spec from public.catalog_items order by code')).toEqual(legacyRows);
  }, 30000);

  it('skips unchanged price rows during import_material_prices without touching audit or updated_at', async () => {
    await db.exec('reset role');
    const migration = readFileSync('supabase/updates/20261125_import_material_prices_skip_unchanged.sql', 'utf8');
    const beforePrices = await db.query('select id, tax_included_price, updated_at::text from public.material_prices order by id');
    await db.exec(migration);
    await db.exec(migration);
    expect(await db.query('select id, tax_included_price, updated_at::text from public.material_prices order by id')).toEqual(beforePrices);

    await asUser(engineer);
    const unchangedEntry = {
      kind: 'connector',
      resourceId: material,
      name: 'M12',
      specification: '["skip-unchanged"]',
      lengthMm: 0,
      unit: '元/个',
      taxIncludedPrice: '15.50',
    };
    await db.query('select public.import_material_prices($1::jsonb, $2)', [JSON.stringify([unchangedEntry]), 'initial.xlsx']);
    const firstState = await scalar(`select updated_at::text as stamp from public.material_prices where specification = '["skip-unchanged"]'`);
    await asUser(admin);
    const auditBefore = await scalar('select count(*)::int as count from public.pricing_audit');
    expect(Number(auditBefore.count)).toBeGreaterThan(0);

    // 数值相等（15.5 vs 15.50）且名称一致时，应跳过更新，不改写 updated_at 也不新增审计日志
    await asUser(engineer);
    await db.query('select public.import_material_prices($1::jsonb, $2)', [JSON.stringify([{ ...unchangedEntry, taxIncludedPrice: '15.5' }]), 'reimport.xlsx']);
    expect(await scalar(`select updated_at::text as stamp from public.material_prices where specification = '["skip-unchanged"]'`)).toEqual(firstState);
    await asUser(admin);
    expect(await scalar('select count(*)::int as count from public.pricing_audit')).toEqual(auditBefore);

    // 价格或名称真正变化时，正常更新并记录审计
    await asUser(engineer);
    await db.query('select public.import_material_prices($1::jsonb, $2)', [JSON.stringify([{ ...unchangedEntry, taxIncludedPrice: '16.00' }]), 'changed.xlsx']);
    expect(await scalar(`select tax_included_price from public.material_prices where specification = '["skip-unchanged"]'`)).toEqual({ tax_included_price: '16.00' });
    await asUser(admin);
    expect(Number((await scalar('select count(*)::int as count from public.pricing_audit'))?.count)).toBe(Number(auditBefore.count) + 1);
  });

  it('migrates wire prices from length tiers to per-meter preserving 1000mm rate and aborts if 1000mm is missing', async () => {
    await db.exec('reset role');
    const migration = readFileSync('supabase/updates/20261202_wire_price_per_meter.sql', 'utf8');
    expect(/^(?:[\t \n]|--[^\n]*\n)*begin[\t ]*;([\s\S]+)\bcommit[\t ]*;\s*$/i.test(migration.replace(/^\uFEFF/, '').replace(/\r\n/g, '\n'))).toBe(true);

    const wireId = '00000000-0000-4000-8000-000000000099';
    const wireWithout1000Id = '00000000-0000-4000-8000-000000000098';
    await db.exec(`
      insert into public.catalog_items(id,kind,code,name,model,spec) values
        ('${wireId}','wire','test-wire-mig','测试护套线','TEST-WIRE','{"kind":"jacketed","awg":24,"coreCount":4,"shielded":true,"jacketMaterial":"PVC","jacketColor":"black","outerDiameterMm":5,"coreColors":["棕色","白色","蓝色","黑色"]}'),
        ('${wireWithout1000Id}','wire','test-wire-missing','缺1米价线材','TEST-WIRE-2','{"kind":"jacketed","awg":24,"coreCount":4,"shielded":false,"jacketMaterial":"PVC","jacketColor":"black","outerDiameterMm":5,"coreColors":["棕色","白色","蓝色","黑色"]}');
      alter table public.material_prices drop constraint material_prices_kind_length_unit_check;
      alter table public.material_prices add constraint material_prices_legacy_check
        check ((kind = 'wire' and length_mm > 0 and unit = '元/条') or (kind <> 'wire' and length_mm = 0 and unit = '元/个'));
      insert into public.material_prices(id,resource_id,kind,name,specification,length_mm,unit,tax_included_price,source_name) values
        ('10000000-0000-4000-8000-000000000500','${wireId}','wire','测试护套线','["jacketed",24,4,true,"PVC","black",5,"",["棕色","白色","蓝色","黑色"]]',500,'元/条',1.80,'legacy.xlsx'),
        ('10000000-0000-4000-8000-000000001000','${wireId}','wire','测试护套线','["jacketed",24,4,true,"PVC","black",5,"",["棕色","白色","蓝色","黑色"]]',1000,'元/条',3.2655,'legacy.xlsx'),
        ('10000000-0000-4000-8000-000000002000','${wireId}','wire','测试护套线','["jacketed",24,4,true,"PVC","black",5,"",["棕色","白色","蓝色","黑色"]]',2000,'元/条',6.30,'legacy.xlsx'),
        ('10000000-0000-4000-8000-000000005000','${wireId}','wire','测试护套线','["jacketed",24,4,true,"PVC","black",5,"",["棕色","白色","蓝色","黑色"]]',5000,'元/条',15.50,'legacy.xlsx'),
        ('20000000-0000-4000-8000-000000000500','${wireWithout1000Id}','wire','缺1米价线材','["jacketed",24,4,false,"PVC","black",5,"",["棕色","白色","蓝色","黑色"]]',500,'元/条',1.20,'legacy.xlsx');
    `);

    const beforeAbort = await db.query('select id, length_mm, unit, tax_included_price from public.material_prices order by id');
    await expect(db.exec(migration)).rejects.toThrow('缺1米价线材');
    await db.exec('rollback');
    expect(await db.query('select id, length_mm, unit, tax_included_price from public.material_prices order by id')).toEqual(beforeAbort);

    await db.exec(`delete from public.material_prices where resource_id = '${wireWithout1000Id}'`);
    const connectorsBefore = await db.query(`select id, tax_included_price, unit, length_mm from public.material_prices where kind <> 'wire' order by id`);

    await db.exec(migration);
    await db.exec(migration);

    expect(await db.query(`select id, tax_included_price, unit, length_mm from public.material_prices where kind <> 'wire' order by id`)).toEqual(connectorsBefore);
    const wiresAfter = await db.query(`select id, length_mm, unit, tax_included_price from public.material_prices where kind = 'wire' order by id`);
    expect(wiresAfter.rows).toEqual([
      { id: '10000000-0000-4000-8000-000000001000', length_mm: 0, unit: '元/米', tax_included_price: '3.2655' },
    ]);

    await expect(db.exec(`insert into public.material_prices(resource_id,kind,name,specification,length_mm,unit,tax_included_price,source_name)
      values ('${wireWithout1000Id}','wire','缺1米价线材','[]',1000,'元/条',2,'bad')`)).rejects.toThrow();
    await expect(db.exec(`insert into public.material_prices(resource_id,kind,name,specification,length_mm,unit,tax_included_price,source_name)
      values ('${wireWithout1000Id}','wire','缺1米价线材','[]',1000,'元/米',2,'bad')`)).rejects.toThrow();
  });

  it('adds nullable quote metadata columns idempotently without modifying existing prices', async () => {
    await db.exec('reset role');
    const migration = readFileSync('supabase/updates/20261202_wire_quote_metadata.sql', 'utf8');
    expect(/^(?:[\t \n]|--[^\n]*\n)*begin[\t ]*;([\s\S]+)\bcommit[\t ]*;\s*$/i.test(migration.replace(/^\uFEFF/, '').replace(/\r\n/g, '\n'))).toBe(true);

    const before = await db.query('select id, tax_included_price, source_name from public.material_prices order by id');
    await db.exec(migration);
    await db.exec(migration);
    expect(await db.query('select id, tax_included_price, source_name from public.material_prices order by id')).toEqual(before);

    const tpuWireId = '00000000-0000-4000-8000-000000000199';
    await db.exec(`
      insert into public.catalog_items(id,kind,code,name,model,spec) values
        ('${tpuWireId}','wire','test-tpu-meta','CAT.5E TPU 测试线','TEST-TPU','{"kind":"jacketed","conductorAreaMm2":0.14,"coreCount":8,"shielded":true,"jacketMaterial":"TPU","outerDiameterMm":6.5,"coreColors":[],"cableStandard":"CAT.5E","dragChainCycles":"拖链1000万次","certificationNote":"注意：我们没有CCC认证","referencePartNos":["GT80.26.08.BKV.004"]}');
      insert into public.material_prices(resource_id,kind,name,specification,length_mm,unit,tax_included_price,source_name,copper_price_range,quote_date,moq_note)
        values ('${tpuWireId}','wire','CAT.5E TPU 测试线','["jacketed",null,8,true,"TPU","",6.5,"",[],0.14]',0,'元/米',5.16,'supplier.xlsx','108001-110000','2025-11-06','MOQ3000米');
    `);

    const stored = await scalar(`select copper_price_range, quote_date::text, moq_note from public.material_prices where resource_id = '${tpuWireId}'`);
    expect(stored).toEqual({
      copper_price_range: '108001-110000',
      quote_date: '2025-11-06',
      moq_note: 'MOQ3000米',
    });
  });

  it('scopes quote_snapshot to requested materials idempotently while keeping default full-snapshot fallback and sales denial', async () => {
    await db.exec('reset role');
    const migration = readFileSync('supabase/updates/20261204_quote_snapshot_scoped.sql', 'utf8');
    expect(/^(?:[\t \n]|--[^\n]*\n)*begin[\t ]*;([\s\S]+)\bcommit[\t ]*;\s*$/i.test(migration.replace(/^\uFEFF/, '').replace(/\r\n/g, '\n'))).toBe(true);

    const extraConnId = '00000000-0000-4000-8000-000000000201';
    const extraWireId = '00000000-0000-4000-8000-000000000202';
    const extraMoldId = '00000000-0000-4000-8000-000000000203';
    await db.exec(`
      insert into public.catalog_items(id,kind,code,name,model,spec) values
        ('${extraConnId}','connector','conn-extra','额外连接器','CONN-EXTRA','{"connectorType":"female","pinCount":4,"pinLabels":["1","2","3","4"],"series":"M12","shielded":true}'),
        ('${extraWireId}','wire','wire-extra','额外线材','WIRE-EXTRA','{"kind":"jacketed","awg":24,"coreCount":4,"shielded":true,"jacketMaterial":"PVC","jacketColor":"black","outerDiameterMm":5,"coreColors":["棕色","白色","蓝色","黑色"]}'),
        ('${extraMoldId}','overmold','mold-extra','额外外模','MOLD-EXTRA','{"innerForm":"straight","outerForm":"straight","innerMaterial":"低密度透明PE","outerHardness":"45P","outerMaterial":"黑色PVC"}');
      insert into public.material_prices(resource_id,kind,name,specification,length_mm,unit,tax_included_price,source_name) values
        ('${extraConnId}','connector','额外连接器','[]',0,'元/个',3.5,'test'),
        ('${extraWireId}','wire','额外线材','[]',0,'元/米',4.2,'test'),
        ('${extraMoldId}','outer-mold','额外外模','[]',0,'元/个',1.2,'test');
    `);

    const beforeItems = await db.query('select id, code from public.catalog_items order by id');
    const beforePrices = await db.query('select id, resource_id, tax_included_price from public.material_prices order by id');

    await db.exec(migration);
    await db.exec(migration);

    expect(await db.query('select id, code from public.catalog_items order by id')).toEqual(beforeItems);
    expect(await db.query('select id, resource_id, tax_included_price from public.material_prices order by id')).toEqual(beforePrices);

    await db.exec('set role service_role');
    const scoped = await db.query<{ snap: { catalog: Array<{ id: string }>; prices: Array<{ resource_id: string }> } }>(
      `select public.quote_snapshot($1::uuid, $2::uuid[], $3::text[]) as snap`,
      [admin, [extraConnId, extraWireId], ['mold-extra']],
    );
    expect(scoped.rows[0].snap.catalog.map((row) => row.id).sort()).toEqual([
      extraConnId,
      extraWireId,
      extraMoldId,
    ].sort());
    expect(scoped.rows[0].snap.prices.map((row) => row.resource_id).sort()).toEqual([
      extraConnId,
      extraWireId,
      extraMoldId,
    ].sort());

    const full = await db.query<{ snap: { catalog: Array<{ id: string }>; prices: Array<{ resource_id: string }> } }>(
      `select public.quote_snapshot($1::uuid) as snap`,
      [admin],
    );
    expect(full.rows[0].snap.catalog.length).toBeGreaterThan(3);
    expect(full.rows[0].snap.prices.length).toBeGreaterThan(3);

    await asUser(sales);
    await expect(db.query(`select public.quote_snapshot($1::uuid)`, [admin])).rejects.toThrow();
    await expect(
      db.query(`select public.quote_snapshot($1::uuid, $2::uuid[], $3::text[])`, [admin, [extraConnId], []]),
    ).rejects.toThrow();
  });

});
