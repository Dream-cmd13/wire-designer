import fs from 'node:fs';
import path from 'node:path';
import { parseArgs } from 'node:util';
import { createClient } from '@supabase/supabase-js';
import { parseWireQuoteWorkbook } from './lib/wireQuoteImport.mjs';

function printUsage() {
  console.log('Usage: node --env-file=.env scripts/import-wire-quotes.mjs <excel-path> [--sheet <name>] [--year 2025] [--apply]');
}

async function fetchAllRows(client, table) {
  const rows = [];
  for (let offset = 0; ; offset += 500) {
    const { data, error } = await client.from(table).select('*').range(offset, offset + 499);
    if (error) throw new Error(`读取 ${table} 失败：${error.message}`);
    rows.push(...(data ?? []));
    if ((data?.length ?? 0) < 500) break;
  }
  return rows;
}

async function main() {
  const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: {
      apply: { type: 'boolean', default: false },
      sheet: { type: 'string' },
      year: { type: 'string' },
    },
  });

  const filePath = positionals[0];
  if (!filePath) {
    printUsage();
    process.exitCode = 1;
    return;
  }

  const resolvedFile = path.resolve(filePath);
  if (!fs.existsSync(resolvedFile)) {
    throw new Error(`找不到 Excel 文件：${resolvedFile}`);
  }

  const defaultYear = values.year ? Number(values.year) : new Date().getFullYear();
  if (!Number.isInteger(defaultYear) || defaultYear < 2000 || defaultYear > 2100) {
    throw new Error(`无效年份参数：${values.year}`);
  }

  const parsed = parseWireQuoteWorkbook(resolvedFile, {
    defaultYear,
    sheetName: values.sheet,
  });

  const stamp = new Date().toISOString().replace(/[:.]/g, '-');
  const outDir = path.resolve('.tmp', `wire-quote-import-${stamp}`);
  fs.mkdirSync(outDir, { recursive: true });
  const previewPath = path.join(outDir, 'preview.json');
  fs.writeFileSync(previewPath, JSON.stringify(parsed, null, 2));

  console.table(parsed.items.map((entry) => ({
    row: `${entry.sheetName}:${entry.rowNumber}`,
    model: entry.catalogItem.model,
    material: entry.catalogItem.spec.jacketMaterial,
    cores: entry.catalogItem.spec.coreCount,
    gauge: entry.catalogItem.spec.awg
      ? `${entry.catalogItem.spec.awg}AWG`
      : `${entry.catalogItem.spec.conductorAreaMm2}mm²`,
    od: entry.catalogItem.spec.outerDiameterMm,
    shielded: entry.catalogItem.spec.shielded ? '屏蔽' : '非屏蔽',
    price: entry.priceRow.tax_included_price,
    copper: entry.priceRow.copper_price_range ?? '-',
    date: entry.priceRow.quote_date ?? '-',
    moq: entry.priceRow.moq_note ?? '-',
  })));

  console.log(JSON.stringify({
    mode: values.apply ? 'apply' : 'dry-run',
    source: resolvedFile,
    previewPath,
    readyCount: parsed.items.length,
    duplicateCount: parsed.duplicates.length,
    warningCount: parsed.warnings.length,
    errorCount: parsed.errors.length,
  }, null, 2));

  if (parsed.warnings.length > 0) {
    console.warn('Warnings:', parsed.warnings);
  }
  if (parsed.errors.length > 0) {
    console.error('Parse errors:', parsed.errors);
    throw new Error(`存在 ${parsed.errors.length} 条解析错误，已中止。`);
  }

  if (!values.apply) {
    console.log('当前为只读预检模式（--dry-run），未写入任何数据库数据。确认无误后追加 --apply 执行导入。');
    return;
  }

  const url = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL;
  const key = process.env.SUPABASE_SECRET_KEY || process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    throw new Error('缺少 SUPABASE_URL 或 SUPABASE_SECRET_KEY / SUPABASE_SERVICE_ROLE_KEY 环境变量');
  }

  const client = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });

  // 写入前导出全量备份快照，严禁清空或删除现有数据
  const backupDir = path.join(outDir, 'backup');
  fs.mkdirSync(backupDir, { recursive: true });
  const existingCatalog = await fetchAllRows(client, 'catalog_items');
  const existingPrices = await fetchAllRows(client, 'material_prices');
  fs.writeFileSync(path.join(backupDir, 'catalog_items.json'), JSON.stringify(existingCatalog, null, 2));
  fs.writeFileSync(path.join(backupDir, 'material_prices.json'), JSON.stringify(existingPrices, null, 2));
  console.log(`已备份现有数据至：${backupDir}（catalog_items=${existingCatalog.length}，material_prices=${existingPrices.length}）`);

  let upsertedCatalog = 0;
  let upsertedPrices = 0;

  for (const entry of parsed.items) {
    const item = entry.catalogItem;
    const { data: savedCatalog, error: catalogError } = await client
      .from('catalog_items')
      .upsert(
        {
          kind: item.kind,
          code: item.code,
          name: item.name,
          model: item.model,
          supplier_id: item.supplier_id,
          resource_group: item.resource_group,
          description: item.description,
          image_path: item.image_path,
          image_variants: item.image_variants,
          sort_order: item.sort_order,
          spec: item.spec,
        },
        { onConflict: 'kind,code' },
      )
      .select('id')
      .single();

    if (catalogError || !savedCatalog?.id) {
      throw new Error(`写入 catalog_items (${item.code}) 失败：${catalogError?.message ?? 'missing id'}`);
    }
    upsertedCatalog += 1;

    const p = entry.priceRow;
    const { error: priceError } = await client
      .from('material_prices')
      .upsert(
        {
          kind: p.kind,
          resource_id: savedCatalog.id,
          name: p.name,
          specification: p.specification,
          length_mm: p.length_mm,
          unit: p.unit,
          tax_included_price: p.tax_included_price,
          source_name: p.source_name,
          copper_price_range: p.copper_price_range,
          quote_date: p.quote_date,
          moq_note: p.moq_note,
        },
        { onConflict: 'kind,resource_id,specification,length_mm,unit' },
      );

    if (priceError) {
      throw new Error(`写入 material_prices (${item.code}) 失败：${priceError.message}`);
    }
    upsertedPrices += 1;
  }

  console.log(`导入完成：catalog_items 写入/更新 ${upsertedCatalog} 条，material_prices 写入/更新 ${upsertedPrices} 条。`);
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
