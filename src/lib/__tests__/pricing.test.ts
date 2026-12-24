import { describe, expect, it } from 'vitest';
import * as XLSX from 'xlsx';
import { formatQuoteMoney } from '@/lib/pricing';
import { calculatePrice, DEFAULT_PRICING_SETTINGS } from '../../../server/pricing';
import { formatMaterialSpecification, getPriceImportCandidates, getQuoteMaterials } from '@/lib/quoteMaterials';
import { createQuoteWorkbook } from '@/lib/quoteExport';
import { createPriceTemplate, diffImportedPrices, parsePriceWorkbook, parsePriceWorkbookDetailed } from '@/lib/priceImport';
import { validatePrices, type MaterialPrice } from '@/repositories/priceRepository';
import { createFallbackConfig } from '@/lib/normalizeHarnessConfig';
import { parseHarnessConfig } from '@/lib/harnessConfigSchema';
import { generateBOM } from '@/lib/bom';
import type { HarnessConfig } from '@/types/harness';
import type { CatalogSnapshot } from '@/types/catalog';

const catalog = { overmolds: [{ id: 'mold', name: '外模', outerMaterial: '黑色PVC', outerHardness: '45P', outerForm: 'straight', innerMaterial: '低密度透明PE', innerForm: 'straight' }] } as CatalogSnapshot;
function fixture() {
  const config: HarnessConfig = { ...createFallbackConfig(), quantity: 100, quotation: { processingEnds: 2, srPoints: 2, processingBasis: 'specification' },
    connectors: ['a', 'b'].map((id) => ({ id, label: id, position: { x: 0, y: 0 }, jumpers: [], connector: {
      id: 'connector', name: 'M12连接器', series: 'M12', pinCount: 4, shielded: true, type: 'male', pinLabels: ['1', '2', '3', '4'],
    } })),
    materials: [{ id: 'wire', resourceItemId: 'wire-resource', name: '线材', position: { x: 0, y: 0 }, width: 200, circuits: [],
      spec: { kind: 'jacketed', awg: 24, coreCount: 4, shielded: true, jacketMaterial: 'PVC', jacketColor: 'black', odMm: 5,
        coreColors: ['红色', '黑色', '绿色', '白色'], lengthMm: 600,
        endTreatment: { start: { stripped: false, termination: 'none' }, end: { stripped: false, termination: 'none' } } } }],
    models: ['a', 'b'].map((id) => ({ id, kind: 'outer-box', position: { x: 0, y: 0 }, width: 50, height: 50, overmoldSpecId: 'mold', includeInnerMold: true })),
  };
  const prices = pricesFor(config);
  return { config, prices };
}
function pricesFor(config: HarnessConfig): MaterialPrice[] {
  return getQuoteMaterials(config, catalog).map((row) => ({ ...row, lengthMm: 0, taxIncludedPrice: row.kind === 'wire' ? '4' : row.kind === 'connector' ? '2' : row.kind === 'inner-mold' ? '0.3' : '1' }));
}
function ready(config: HarnessConfig, prices = pricesFor(config)) {
  const result = calculatePrice(config, prices, catalog);
  expect(result.status).toBe('ready');
  if (result.status !== 'ready') throw new Error(JSON.stringify(result));
  return result.price;
}
describe('M8/M12 quotation', () => {
  it.each([false, true])('charges a tinned B end separately from molded A (shielded=%s)', (shielded) => {
    const { config } = fixture();
    config.connectors.pop(); config.models.pop();
    config.quotation = { processingEnds: 1, srPoints: 1, endpointBType: 'strip-tin', processingBasis: 'specification' };
    const spec = config.materials[0].spec;
    if (spec.kind !== 'jacketed') throw new Error('Expected jacketed cable');
    spec.shielded = shielded;
    config.connectors[0].connector.shielded = shielded;
    const p = ready(config);
    const amount = (name: string) => p.labor.find(row => row.name === name)?.amount;
    expect(amount('去皮')).toBe('0.4');
    expect(amount('去外皮')).toBe('0.1');
    expect(amount('沾锡')).toBe(shielded ? '0.25' : '0.2');
    expect(amount('焊接')).toBe(shielded ? '1' : '0.8');
    expect(amount('处理编织')).toBe(shielded ? '0.2' : '0');
    expect(amount('热缩编织')).toBe(shielded ? '0.2' : '0');
    expect(amount('成型')).toBe('0.4');
    expect(p.materials.find(row => row.kind === 'outer-mold')?.points).toBe(1);
  });
  it('does not charge SR molding', () => {
    const { config } = fixture();
    const withSr = ready(config);
    config.quotation!.srPoints = 0;
    expect(ready(config)).toEqual(withSr);
    expect(withSr.labor.find(row => row.name === '成型')?.amount).toBe('0.8');
  });
  it.each([false, true])('charges only the selected molds at one molded end (inner=%s)', (includeInnerMold) => {
    const { config } = fixture();
    config.connectors.pop(); config.models.pop();
    config.models[0].includeInnerMold = includeInnerMold;
    config.quotation = { processingEnds: 1, srPoints: 1, endpointBType: 'strip-tin', processingBasis: 'specification' };
    const prices = pricesFor(config).map(row => ['inner-mold', 'outer-mold'].includes(row.kind)
      ? { ...row, taxIncludedPrice: '0.30' } : row);
    const p = ready(config, prices);
    const materials = p.materials.filter(row => row.kind === 'inner-mold' || row.kind === 'outer-mold');
    expect(materials.map(row => row.amount)).toEqual(includeInnerMold ? ['0.3', '0.3'] : ['0.3']);
    expect(p.labor.find(row => row.name === '成型')?.amount).toBe(includeInnerMold ? '0.4' : '0.2');
  });
  it.each([
    [1, '0.20', '0.20', '0.10'], [1000, '0.20', '0.20', '0.10'],
    [1001, '0.20', '0.20', '0.20'], [5000, '0.20', '0.20', '0.20'],
    [5001, '0.20', '0.20', '0.40'], [10000, '0.20', '0.20', '0.40'],
    [10001, '0.30', '0.30', '0.50'], [15000, '0.30', '0.30', '0.50'],
    [15001, '0.40', '0.30', '0.60'], [20000, '0.40', '0.30', '0.60'],
  ])('charges finishing fees for %i mm using the next length tier', (length, electrical, appearance, packaging) => {
    const { config } = fixture();
    config.materials[0].spec.lengthMm = Number(length);
    const p = ready(config);
    for (const [index, rate] of [electrical, appearance, packaging].entries()) {
      expect(p.labor[index + 8]).toMatchObject({ points: 1, unitPrice: rate, amount: String(Number(rate)) });
    }
  });
  it('matches the authoritative example and rounds unit price before quantity', () => {
    const { config, prices } = fixture();
    const p = ready(config, prices);
    expect(p.labor.map((line) => line.points)).toEqual([2, 8, 2, 2, 2, 10, 4, 0, 1, 1, 1]);
    expect(p).toMatchObject({ materialSubtotal: '9', materialLoss: '0.27', laborSubtotal: '4.3', processingLoss: '0.215', cost: '13.785', sellingPrice: '17.23125', unitPrice: '17.75', totalPrice: '1775.00' });
  });
  it('uses database finishing prices at actual wire length with per-meter wire pricing', () => {
    const { config, prices } = fixture();
    config.materials[0].spec.lengthMm = 500;
    const parameters = { ...DEFAULT_PRICING_SETTINGS, laborRates: {
      ...DEFAULT_PRICING_SETTINGS.laborRates, 裁线: '0.07',
    }, finishingLaborRates: { ...DEFAULT_PRICING_SETTINGS.finishingLaborRates,
      '1000': { 电测: '0.12', 外观: '0.23', 包装人工: '0.34' },
    } };
    const result = calculatePrice(config, prices, catalog, parameters);
    expect(result.status).toBe('ready');
    if (result.status !== 'ready') throw new Error(JSON.stringify(result));
    expect(result.price.labor.slice(-3).map(row => row.amount)).toEqual(['0.12', '0.23', '0.34']);
    expect(result.price.labor[0].amount).toBe('0.07');
    const original = ready(config, prices);
    expect(Number(result.price.laborSubtotal) - Number(original.laborSubtotal)).toBeCloseTo(0.21);
    expect(Number(result.price.processingLoss) - Number(original.processingLoss)).toBeCloseTo(0.0105);
  });
  it('blocks missing tier configuration instead of falling back to hardcoded prices', () => {
    const { config, prices } = fixture();
    const broken = { ...DEFAULT_PRICING_SETTINGS, finishingLaborRates: undefined };
    expect(calculatePrice(config, prices, catalog, broken as unknown as typeof DEFAULT_PRICING_SETTINGS).status).toBe('blocked');
  });
  it.each([0, 2])('charges %i inner molds using shared prices without changing outer mold costs', (count) => {
    const { config, prices } = fixture();
    config.models.forEach((model, index) => { model.includeInnerMold = index < count; });
    const p = ready(config, prices);
    const inner = p.materials.find((row) => row.kind === 'inner-mold');
    if (count === 0) expect(inner).toBeUndefined();
    else expect(inner).toMatchObject({ points: count, unitPrice: '0.3', amount: String(count * 0.3) });
    expect(p.materialSubtotal).toBe(String(8.4 + count * 0.3));
    expect(p.materials.find((row) => row.kind === 'outer-mold')?.amount).toBe('2');
    expect(p.labor.find((row) => row.name === '成型')?.points).toBe(2 + count);
  });
  it('charges a single inner mold on a double-ended harness', () => {
    const { config, prices } = fixture();
    config.models[1].includeInnerMold = false;
    const price = ready(config, prices);
    expect(price.materials.find(row => row.kind === 'inner-mold')?.points).toBe(1);
    expect(price.labor.find(row => row.name === '成型')?.points).toBe(3);
  });
  it('uses the database inner mold price and blocks missing prices instead of defaulting to 0.30', () => {
    const { config, prices } = fixture();
    const changed = prices.map((row) => row.kind === 'inner-mold' ? { ...row, taxIncludedPrice: '0.45' } : row);
    expect(ready(config, changed).materials.find((row) => row.kind === 'inner-mold'))
      .toMatchObject({ unitPrice: '0.45', amount: '0.9' });
    expect(calculatePrice(config, prices.filter((row) => row.kind !== 'inner-mold'), catalog).status).toBe('blocked');
  });
  it.each([[1, 1, '0.004', '6.604'], [500, 1, '2', '8.6'], [501, 2, '2.004', '8.604'], [600, 2, '2.4', '9'], [1000, 2, '4', '10.6'], [5000, 10, '20', '26.6'], [20000, 40, '80', '86.6']])('rounds %i mm cutting to %i points while scaling wire cost by actual meters', (length, points, wireAmount, subtotal) => {
    const { config } = fixture(); config.materials[0].spec.lengthMm = length;
    const p = ready(config);
    expect(p.labor[0].points).toBe(points);
    expect(p.materials.find((row) => row.kind === 'wire')).toMatchObject({ points: length / 1000, unitPrice: '4', amount: wireAmount });
    expect(p.materialSubtotal).toBe(subtotal);
  });
  it('charges all nominal cores on a single nonshielded end', () => {
    const { config } = fixture(); config.connectors.pop(); config.models.pop(); config.quotation = { processingEnds: 1, srPoints: 0, processingBasis: 'specification' };
    const spec = config.materials[0].spec;
    if (spec.kind === 'jacketed') { spec.shielded = false; spec.coreCount = 5; }
    config.connectors[0].connector = { ...config.connectors[0].connector, pinCount: 5, shielded: false };
    expect(ready(config).labor.map((line) => line.points)).toEqual([2, 5, 1, 0, 0, 5, 2, 0, 1, 1, 1]);
  });
  it('requires manual pricing beyond 20m even when prices are missing', () => {
    const { config, prices } = fixture();
    config.materials[0].spec.lengthMm = 20000;
    expect(calculatePrice(config, prices, catalog).status).toBe('ready');
    config.materials[0].spec.lengthMm = 20001;
    expect(calculatePrice(config, [], catalog)).toEqual({ status: 'manual', issues: ['超过 20 米，需人工核价'] });
  });
  it('blocks missing, duplicate, non-zero-length wire and changed-spec prices', () => {
    const { config, prices } = fixture();
    expect(calculatePrice(config, [], catalog).status).toBe('blocked');
    expect(calculatePrice(config, [...prices, prices[0]], catalog).status).toBe('blocked');
    const nonZeroWire = prices.map((row) => row.kind === 'wire' ? { ...row, lengthMm: 1000 } : row);
    expect(calculatePrice(config, nonZeroWire, catalog).status).toBe('blocked');
    config.materials[0].spec.lengthMm = 600; config.materials[0].spec.awg = 26;
    expect(calculatePrice(config, prices, catalog).status).toBe('blocked');
  });
  it.each(['multi-wire', 'series', 'quantity', 'ends', 'sr', 'molds', 'unconfirmed'])('blocks invalid %s', (kind) => {
    const { config, prices } = fixture();
    if (kind === 'multi-wire') config.materials.push(config.materials[0]);
    if (kind === 'series') config.connectors[0].connector.series = 'M16';
    if (kind === 'quantity') config.quantity = 1.5;
    if (kind === 'ends') config.quotation!.processingEnds = 1;
    if (kind === 'sr') config.quotation!.srPoints = 3;
    if (kind === 'molds') config.models.push(config.models[0]);
    if (kind === 'unconfirmed') delete config.quotation;
    expect(calculatePrice(config, prices, catalog).status).toBe('blocked');
  });
  it('ignores lead time and has no quantity discounts', () => {
    const { config } = fixture(); const first = ready(config);
    config.leadTime = 'rush'; config.quantity = 10000;
    expect(ready(config).unitPrice).toBe(first.unitPrice);
  });
  it('blocks malformed purchase prices without throwing', () => {
    const { config, prices } = fixture(); prices[0].taxIncludedPrice = 'not-a-price';
    expect(calculatePrice(config, prices, catalog).status).toBe('blocked');
  });
  it('calculates wire material cost as actual meters multiplied by per-meter price with no minimum floor', () => {
    const { config, prices } = fixture();
    const wire = prices.find((row) => row.kind === 'wire')!;
    const perMeterPrices = [...prices.filter((row) => row.kind !== 'wire'), { ...wire, taxIncludedPrice: '3' }];
    for (const [length, expectedAmount] of [[1, '0.003'], [280, '0.84'], [499, '1.497'], [500, '1.5'], [600, '1.8'],
      [1000, '3'], [1500, '4.5'], [5000, '15'], [20000, '60']] as const) {
      config.materials[0].spec.lengthMm = length;
      const quote = ready(config, perMeterPrices);
      expect(quote.materials.find((row) => row.kind === 'wire')).toMatchObject({ points: length / 1000, unitPrice: '3', amount: expectedAmount });
      expect(quote.labor[0].points).toBe(Math.ceil(length / 500));
    }
    config.materials[0].spec.lengthMm = 600;
    expect(calculatePrice(config, [...perMeterPrices, { ...wire, taxIncludedPrice: '99' }], catalog).status).toBe('blocked');
  });
  it('uses decimal half-up formatting', () => { expect(formatQuoteMoney('1.005')).toBe('1.01'); });
  it('preserves quotation settings on project save/read and rejects invalid settings', () => {
    const { config } = fixture(); const parsed = parseHarnessConfig(JSON.parse(JSON.stringify(config)));
    expect(parsed.success).toBe(true);
    if (parsed.success) expect(parsed.data.quotation).toEqual(config.quotation);
    config.quotation!.srPoints = 3;
    expect(parseHarnessConfig(config).success).toBe(false);
  });
  it('removes demo prices from BOM', () => {
    expect(generateBOM(fixture().config).every((row) => row.unitPrice === undefined && row.totalPrice === undefined)).toBe(true);
  });
});

const bytes = (book: XLSX.WorkBook) => XLSX.write(book, { type: 'array', bookType: 'xlsx' }) as ArrayBuffer;
describe('price workbook and repository', () => {
  it('round-trips a filled current-design template', () => {
    const { config, prices } = fixture();
    const result = parsePriceWorkbook(bytes(createPriceTemplate(getQuoteMaterials(config, catalog), prices)), getPriceImportCandidates(config, catalog));
    expect(result.map((row) => row.taxIncludedPrice)).toEqual(['2', '4', '1', '0.3']);
  });
  it('rejects empty prices, duplicate rows, wrong units and formulas', () => {
    const { config, prices } = fixture();
    expect(() => parsePriceWorkbook(bytes(createPriceTemplate(getQuoteMaterials(config, catalog), [])), getPriceImportCandidates(config, catalog))).toThrow();
    expect(() => validatePrices([...prices, prices[0]])).toThrow('重复');
    expect(() => validatePrices([{ ...prices[1], unit: '元/条' }])).toThrow();
    expect(() => validatePrices([{ ...prices[1], lengthMm: 1000 }])).toThrow();
    const book = createPriceTemplate(getQuoteMaterials(config, catalog), prices); book.Sheets['材料价格'].E2.f = '1+1';
    expect(() => parsePriceWorkbook(bytes(book), getPriceImportCandidates(config, catalog))).toThrow('公式');
  });
  it.each(['-1', '', 'NaN', 'Infinity', '1.1234567'])('rejects invalid price %s', (price) => {
    expect(() => validatePrices([{ ...fixture().prices[0], taxIncludedPrice: price }])).toThrow();
  });
  it('accepts explicit zero and six-decimal purchase prices', () => {
    for (const price of ['0', '0.123456']) expect(validatePrices([{ ...fixture().prices[0], taxIncludedPrice: price }])[0].taxIncludedPrice).toBe(price);
  });
  it('exports only five business columns, without length in wire specification and with numeric prices', () => {
    const { config, prices } = fixture();
    const sheet = createPriceTemplate(getQuoteMaterials(config, catalog), prices).Sheets['材料价格'];
    const rows = XLSX.utils.sheet_to_json<unknown[]>(sheet, { header: 1 });
    expect(rows[0]).toEqual(['物料类型', '物料名称', '规格', '单位', '含税单价']);
    expect(rows[2][2]).toContain('4芯 24AWG 屏蔽 黑色 OD5mm');
    expect(rows[2][2]).not.toContain('0.6m');
    expect(rows[2][3]).toBe('元/米');
    expect(rows[2][2]).not.toContain('"');
    expect(rows[2][4]).toBe(4);
  });
  it.each([' ', ',', '，'])('matches separator %s and assigns internal identity automatically', (separator) => {
    const { config, prices } = fixture(); const materials = getQuoteMaterials(config, catalog);
    const book = createPriceTemplate(materials, prices);
    book.Sheets['材料价格'].C3.v = formatMaterialSpecification(materials[1], false).replace(/ /g, separator);
    const result = parsePriceWorkbook(bytes(book), materials);
    expect(result[1]).toMatchObject({ resourceId: 'wire-resource', lengthMm: 0, unit: '元/米', taxIncludedPrice: '4', specification: materials[1].specification });
  });
  it('round-trips every shared price with per-meter wire pricing', () => {
    const { config, prices } = fixture();
    const rows = prices.map((row) => ({ ...row, quantity: 1 }));
    const exported = createPriceTemplate(rows, prices);
    const imported = parsePriceWorkbook(bytes(exported), [...getPriceImportCandidates(config, catalog), ...rows]);
    expect(imported.map(({ lengthMm, unit, taxIncludedPrice }) => ({ lengthMm, unit, taxIncludedPrice })))
      .toEqual(prices.map(({ lengthMm, unit, taxIncludedPrice }) => ({ lengthMm, unit, taxIncludedPrice })));
    expect(imported).toHaveLength(4);
  });
  it('rejects unknown names, length-suffixed wire specs, ambiguous materials and duplicate keys', () => {
    const { config, prices } = fixture(); const materials = getQuoteMaterials(config, catalog);
    let book = createPriceTemplate(materials, prices);
    book.Sheets['材料价格'].B2.v = 'unknown';
    expect(() => parsePriceWorkbook(bytes(book), materials)).toThrow('未匹配');
    book = createPriceTemplate(materials, prices);
    book.Sheets['材料价格'].C3.v = `${formatMaterialSpecification(materials[1], false)} 0.6m`;
    expect(() => parsePriceWorkbook(bytes(book), materials)).toThrow('未匹配');
    book = createPriceTemplate(materials, prices);
    expect(() => parsePriceWorkbook(bytes(book), [...materials, { ...materials[0], resourceId: 'another-id' }])).toThrow('多个物料');
    book = createPriceTemplate(materials, prices);
    const aoa = XLSX.utils.sheet_to_json<unknown[]>(book.Sheets['材料价格'], { header: 1 });
    aoa.push(aoa[1]);
    book.Sheets['材料价格'] = XLSX.utils.aoa_to_sheet(aoa);
    expect(() => parsePriceWorkbook(bytes(book), materials)).toThrow('重复');
  });
  it('matches catalog-only materials not yet placed in the current design', () => {
    const { config, prices } = fixture();
    const populated = { ...catalog, connectors: config.connectors.map((row) => row.connector) };
    const candidates = getPriceImportCandidates({ ...config, connectors: [] }, populated);
    const book = createPriceTemplate(getQuoteMaterials(config, catalog), prices);
    expect(parsePriceWorkbook(bytes(book), candidates)[0].resourceId).toBe('connector');
  });
  it('exports one product cost-analysis row with no internal identifiers and correct rounded total', () => {
    const { config, prices } = fixture();
    const p = ready(config, prices);
    const result = XLSX.read(bytes(createQuoteWorkbook(config, { unitPrice: p.unitPrice, totalPrice: p.totalPrice, breakdown: p }, 'internal', 'engineer')), { type: 'array' });
    expect(result.SheetNames).toEqual(['成本分析']);
    const row = XLSX.utils.sheet_to_json<Record<string, unknown>>(result.Sheets[result.SheetNames[0]])[0];
    expect(row).toMatchObject({ '产品名称': config.name, '材料损耗': '0.27', '加工损耗': '0.215',
      '产品含税成本': '13.785', '含税含运费单价': '17.75', '订单总价': '1775.00' });
    expect(row).not.toHaveProperty('交期');
    expect(JSON.stringify(row)).not.toContain('wire-resource');
    expect(() => createQuoteWorkbook(config, { unitPrice: p.unitPrice, totalPrice: p.totalPrice, breakdown: p }, 'internal', 'sales')).toThrow('权限');
  });

  it('skips blank unpriced rows in exported templates and rejects workbooks with no prices filled', () => {
    const { config, prices } = fixture();
    const materials = getQuoteMaterials(config, catalog);
    const partialPrices = prices.slice(0, 2);
    const exported = createPriceTemplate(materials, partialPrices);
    const parsed = parsePriceWorkbookDetailed(bytes(exported), materials);

    expect(parsed.prices).toHaveLength(2);
    expect(parsed.skippedUnpricedCount).toBe(2);

    const allBlank = createPriceTemplate(materials, []);
    expect(() => parsePriceWorkbookDetailed(bytes(allBlank), materials)).toThrow('未填写任何含税单价');
  });

  it('reports real Excel row numbers after blank lines and aggregates multiple row errors', () => {
    const { config, prices } = fixture();
    const materials = getQuoteMaterials(config, catalog);
    const book = createPriceTemplate(materials, prices);
    const sheet = book.Sheets['材料价格'];
    const aoa = XLSX.utils.sheet_to_json<unknown[]>(sheet, { header: 1, defval: '' });
    aoa.splice(2, 0, ['', '', '', '', '']); // Excel 第 3 行为空行
    (aoa[3] as unknown[])[4] = '-1'; // Excel 第 4 行单价无效
    (aoa[4] as unknown[])[1] = '不存在物料'; // Excel 第 5 行未匹配
    book.Sheets['材料价格'] = XLSX.utils.aoa_to_sheet(aoa);

    let message = '';
    try {
      parsePriceWorkbook(bytes(book), materials);
    } catch (cause) {
      message = cause instanceof Error ? cause.message : String(cause);
    }
    expect(message).toContain('共发现 2 处错误');
    expect(message).toContain('第 4 行');
    expect(message).toContain('第 5 行');
  });

  it('returns parsed prices and skipped unpriced count without wire length fields', () => {
    const { config, prices } = fixture();
    const materials = getQuoteMaterials(config, catalog);
    const book = createPriceTemplate(materials, prices);
    const parsed = parsePriceWorkbookDetailed(bytes(book), materials);
    expect(parsed.prices.find((row) => row.kind === 'wire')).toMatchObject({ lengthMm: 0, unit: '元/米', taxIncludedPrice: '4' });
    expect(parsed.skippedUnpricedCount).toBe(0);
  });

  it('normalizes IEEE-754 float tails while still rejecting true 7-decimal prices', () => {
    const { config, prices } = fixture();
    const materials = getQuoteMaterials(config, catalog);
    const book = createPriceTemplate(materials, prices);
    book.Sheets['材料价格'].E2 = { t: 'n', v: 3.5934000000000004 };
    expect(parsePriceWorkbook(bytes(book), materials)[0].taxIncludedPrice).toBe('3.5934');

    const badBook = createPriceTemplate(materials, prices);
    badBook.Sheets['材料价格'].E2 = { t: 'n', v: 1.1234567 };
    expect(() => parsePriceWorkbook(bytes(badBook), materials)).toThrow('第 2 行');
  });

  it('diffs added, updated, and numerically unchanged prices accurately', () => {
    const { prices } = fixture();
    const existing = [
      { ...prices[0], taxIncludedPrice: '2.00' },
      prices[1],
    ];
    const incoming = [
      { ...prices[0], taxIncludedPrice: '2' }, // 数值相同，视为未变动
      { ...prices[1], taxIncludedPrice: '4.50' }, // 单价变动
      prices[2], // 新增
    ];
    const diff = diffImportedPrices(incoming, existing);
    expect(diff.unchanged).toHaveLength(1);
    expect(diff.updated).toHaveLength(1);
    expect(diff.updated[0].previous.taxIncludedPrice).toBe('4');
    expect(diff.updated[0].next.taxIncludedPrice).toBe('4.50');
    expect(diff.added).toHaveLength(1);
    expect(diff.changes.map((row) => row.kind)).toEqual(['wire', 'outer-mold']);
  });

  it('formats inner-mold specifications cleanly without extra fields', () => {
    const straight = formatMaterialSpecification({
      kind: 'inner-mold',
      resourceId: 'mold',
      name: '低密度透明PE直头内模',
      specification: JSON.stringify(['低密度透明PE', 'straight']),
      lengthMm: 0,
      unit: '元/个',
    });
    const bent = formatMaterialSpecification({
      kind: 'inner-mold',
      resourceId: 'mold',
      name: '低密度透明PE弯头内模',
      specification: JSON.stringify(['低密度透明PE', 'bent']),
      lengthMm: 0,
      unit: '元/个',
    });
    expect(straight).toBe('低密度透明PE 直头');
    expect(bent).toBe('低密度透明PE 弯头');
  });
});
