import { describe, expect, it } from 'vitest';
import XLSX from 'xlsx';
import { parseWireQuoteWorkbook, partitionExistingBaselineWires } from './wireQuoteImport.mjs';
import { parseCatalogItemRow } from '@/lib/catalogItem';
import { catalogFromRows } from '../../server/quoteService';
import { calculatePrice, DEFAULT_PRICING_SETTINGS } from '../../server/pricing';
import { getCatalogPriceCandidates, materialPriceKey } from '@/lib/quoteMaterials';

const SCREENSHOT_ROWS = [
  ['11月6日', '万连', 'CAT.5E 7/0.16BC*HDPE*0.94*4P+AL+60%编织B16/7/0.08TC TPU OD6.5', 5.16, '108001-110000', ''],
  ['11月7日', '万连', 'CAT.5E 7/0.16BC*HDPE*0.94*2P+填充棉线+AL+65%编织B16/5/0.10TC TPU OD5.0', 3.48, '108001-110000', ''],
  ['11月20日', '万连', '3C*0.14平方+2C*0.5平方 UL20549 (28/0.08TC*改性PP*1.0*3C+填充棉线+无纺布+85%编织B16/7/0.08TC)+98/0.08BC*改性PP*1.6*2C+填充棉线+无纺布 TPU OD5.7 拖链1000万次', 4.71, '102001-104000', 'MOQ3000米'],
  ['11月20日', '万连', '1000万次拖链线 0.14mm2(28/0.08TC)X4P(PP ID:0.9)+F+W+B(160/0.08TC) OD:5.95 黑色 改性PVC (GT35.014.08.BKV.002料号103330000)', 4.13, '102001-104000', 'MOQ3000米'],
  ['11月21日', '万连', 'UL2464 (7/0.16TC*PVC*1.0*2P+AL)PVC中被OD4.5+11/0.16TC*PVC*1.1*5C+无纺布 PVC OD8.0', 3.36, '102001-104000', 'MOQ3000米'],
  ['11月23日', '万连', '5C*1.5平方 84/0.15BC*PVC*3.0*5C+无纺布 PVC OD10.5', 11.39, '96001-98000', 'MOQ3000米'],
  ['11月23日', '万连', '5C*1.5平方 84/0.15BC*PVC*2.4*5C+无纺布 PVC OD9.0', 10.77, '96001-98000', 'MOQ3000米'],
  ['11月24日', '万连', 'UL2464 22AWG(17/0.16TC)X1P(红,黑 PVC ID:1.3)+AL+B(64/0.1TC) OD:4.5 黑色 PVC (GT2010222004料号101191000)', 1.98, '98001-100000', ''],
  ['11月24日', '万连', 'UL20276 7/0.16TC*HDPE*0.8*6P+AL+65%编织B16/7/0.10TC PVC OD6.5', 4.26, '98001-100000', ''],
  ['11月25日', '万连', 'CAT.6A (28/0.08BC*HDPE*0.94*1P+无纺布)4C+填充棉线+AL+85%编织B16/11/0.08TC+无纺布 TPU OD6.8 拖链1000万次 (GT65.014.08.GNU.003)', 5.71, '96001-98000', ''],
  ['11月25日', '万连', 'UL2517 13/0.15BC*PVC*1.1*5C+AL+65%编织B16/7/0.08TC PVC OD5.5 (速通 GT81.24.05.BKV.004) (GT81.24.05.BKV.006)', 2.96, '94001-96000', ''],
  ['11月25日', '万连', 'UL2517 17/0.16TC*PVC*1.3*5C+AL+65%编织B16/6/0.10TC PVC OD6.0 (GT81.22.05.BKV.005)', 4.03, '94001-96000', 'MOQ3000米'],
  ['11月26日', '万连', '4P*0.2平方 41/0.08TC*PVC*1.1*4P+填充棉线+无纺布+85%编织B16/12/0.08TC PVC OD7.0 拖链1000万次 （注意：我们没有CCC认证）', 5.22, '94001-96000', ''],
  ['11月26日', '万连', '10C*0.3平方 17/0.15BC*PVC*1.8*10C+无纺布 PVC OD9.5（注意：我们没有CCC认证）', 5.44, '94001-96000', ''],
  ['11月30日', '万连', '4C*1.5平方 84/0.15BC*PVC*2.4*4C+无纺布 TPU OD8.0', 11.75, '96001-98000', 'MOQ3000米'],
  ['11月30日', '万连', 'CAT.6A 7/0.16BC*HDPE*0.94*4P+十字架+AL PVC OD6.0 (GT80.26.08.BKV.004)', 1.95, '96001-98000', ''],
];

function buildWorkbookBuffer(rows) {
  const wb = XLSX.utils.book_new();
  const sheet = XLSX.utils.aoa_to_sheet([
    ['日期', '公司名称', '产品规格', '报价/米', '铜价区间', '备注'],
    ...rows,
  ]);
  XLSX.utils.book_append_sheet(wb, sheet, '线材报价');
  return XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });
}

describe('wireQuoteImport', () => {
  it('parses all 16 wire quotation rows from the screenshots with zero errors and feeds auto-quote end-to-end', () => {
    const buffer = buildWorkbookBuffer(SCREENSHOT_ROWS);
    const parsed = parseWireQuoteWorkbook(buffer, { defaultYear: 2025, sourceName: 'supplier-quotes.xlsx' });

    expect(parsed.errors).toEqual([]);
    expect(parsed.items).toHaveLength(16);
    expect(parsed.warnings).toHaveLength(16);

    const byIndex = (idx) => parsed.items[idx];

    // Row 1: CAT.5E TPU 4P (8 cores), no color specified -> omitted/empty
    expect(byIndex(0).catalogItem.spec).toMatchObject({
      kind: 'jacketed',
      cableStandard: 'CAT.5E',
      jacketMaterial: 'TPU',
      coreCount: 8,
      conductorAreaMm2: 0.14,
      shielded: true,
      outerDiameterMm: 6.5,
      coreColors: [],
    });
    expect(byIndex(0).catalogItem.spec.jacketColor).toBeUndefined();

    // Row 3: composite 3C*0.14 + 2C*0.5 UL20549 TPU OD5.7
    expect(byIndex(2).catalogItem.spec).toMatchObject({
      ulNumber: 'UL20549',
      jacketMaterial: 'TPU',
      coreCount: 5,
      conductorAreaMm2: 0.5,
      compositeSpec: '3C*0.14mm² + 2C*0.5mm²',
      outerDiameterMm: 5.7,
      dragChainCycles: '拖链1000万次',
    });
    expect(byIndex(2).priceRow).toMatchObject({
      tax_included_price: '4.71',
      copper_price_range: '102001-104000',
      quote_date: '2025-11-20',
      moq_note: 'MOQ3000米',
    });

    // Row 4: 改性PVC -> PVC, 黑色 -> black, 料号 extraction
    expect(byIndex(3).catalogItem.spec).toMatchObject({
      jacketMaterial: 'PVC',
      jacketColor: 'black',
      coreCount: 8,
      conductorAreaMm2: 0.14,
      outerDiameterMm: 5.95,
      dragChainCycles: '拖链1000万次',
      referencePartNos: ['GT35.014.08.BKV.002', '103330000'],
    });

    // Row 5: composite 2P + 5C = 9 cores, outer OD 8.0 (not inner 中被 OD4.5)
    expect(byIndex(4).catalogItem.spec).toMatchObject({
      ulNumber: 'UL2464',
      coreCount: 9,
      outerDiameterMm: 8,
      shielded: true,
      compositeSpec: '2P(7/0.16TC) + 5C(11/0.16TC)',
    });

    // Row 8: explicit 22AWG + 1P(红,黑) + GT2010222004 & 101191000
    expect(byIndex(7).catalogItem.spec).toMatchObject({
      ulNumber: 'UL2464',
      awg: 22,
      coreCount: 2,
      jacketColor: 'black',
      coreColors: ['红色', '黑色'],
      outerDiameterMm: 4.5,
      referencePartNos: ['GT2010222004', '101191000'],
    });
    expect(byIndex(7).catalogItem.spec.conductorAreaMm2).toBeUndefined();

    // Row 10: CAT.6A (1P)4C -> 8 cores
    expect(byIndex(9).catalogItem.spec).toMatchObject({
      cableStandard: 'CAT.6A',
      coreCount: 8,
      jacketMaterial: 'TPU',
      outerDiameterMm: 6.8,
      dragChainCycles: '拖链1000万次',
      referencePartNos: ['GT65.014.08.GNU.003'],
    });

    // Row 11: UL2517 + two GT part numbers
    expect(byIndex(10).catalogItem.spec).toMatchObject({
      ulNumber: 'UL2517',
      coreCount: 5,
      outerDiameterMm: 5.5,
      referencePartNos: ['GT81.24.05.BKV.004', 'GT81.24.05.BKV.006'],
    });

    // Row 13 & 14: No CCC warning + 10C
    expect(byIndex(12).catalogItem.spec.certificationNote).toBe('注意：我们没有CCC认证');
    expect(byIndex(13).catalogItem.spec).toMatchObject({
      coreCount: 10,
      conductorAreaMm2: 0.3,
      outerDiameterMm: 9.5,
      certificationNote: '注意：我们没有CCC认证',
    });

    // Verify all 16 catalog items validate through parseCatalogItemRow and price lookup matches calculatePrice
    const connectorRow = {
      id: '00000000-0000-4000-8000-000000000010',
      kind: 'connector',
      code: 'm12a08-07-068',
      name: 'M12 A编码 8芯公头 屏蔽',
      model: 'M12A08-07-068',
      resource_group: '圆形连接器',
      description: '',
      image_path: null,
      image_variants: {},
      sort_order: 10,
      spec: {
        connectorType: 'male',
        series: 'M12 A-Coded',
        pinCount: 8,
        pinLabels: ['1', '2', '3', '4', '5', '6', '7', '8'],
        shielded: true,
      },
    };
    const overmoldRow = {
      id: '00000000-0000-4000-8000-000000000020',
      kind: 'overmold',
      code: 'pvc-straight',
      name: '黑色PVC 45P直头外模',
      model: 'PVC-45P-S',
      resource_group: '外模',
      description: '',
      image_path: null,
      image_variants: {},
      sort_order: 20,
      spec: { outerMaterial: '黑色PVC', outerHardness: '45P', outerForm: 'straight' },
    };

    const rawCatalogRows = [connectorRow, overmoldRow, ...parsed.items.map((item) => item.catalogItem)];
    for (const row of rawCatalogRows) {
      expect(() => parseCatalogItemRow(row)).not.toThrow();
    }

    const catalog = catalogFromRows(rawCatalogRows);
    const candidateKeys = new Set(getCatalogPriceCandidates(catalog).map((c) => materialPriceKey(c)));
    const prices = [
      {
        kind: 'connector',
        resourceId: connectorRow.id,
        name: connectorRow.name,
        specification: JSON.stringify(['M12A08-07-068', 'M12 A-Coded', 8, 'male']),
        lengthMm: 0,
        unit: '元/个',
        taxIncludedPrice: '4.10',
      },
      {
        kind: 'outer-mold',
        resourceId: overmoldRow.id,
        name: overmoldRow.name,
        specification: JSON.stringify(['黑色PVC', '45P', 'straight']),
        lengthMm: 0,
        unit: '元/个',
        taxIncludedPrice: '0.30',
      },
      ...parsed.items.map((entry) => ({
        kind: 'wire',
        resourceId: entry.priceRow.resource_id,
        name: entry.priceRow.name,
        specification: entry.priceRow.specification,
        lengthMm: 0,
        unit: '元/米',
        taxIncludedPrice: entry.priceRow.tax_included_price,
      })),
    ];

    for (const p of prices) {
      expect(candidateKeys.has(materialPriceKey(p))).toBe(true);
    }

    // End-to-end auto-quote test with imported CAT.5E TPU wire (Row 1)
    const tpuWire = catalog.wires[0];
    const quoteConfig = {
      schemaVersion: 3,
      id: 'test-quote-tpu',
      name: 'TPU Quote Test',
      createdAt: 0,
      updatedAt: 0,
      connectors: [
        { id: 'c1', label: 'A', position: { x: 0, y: 0 }, jumpers: [], connector: catalog.connectors[0] },
      ],
      materials: [
        {
          id: 'w1',
          resourceItemId: tpuWire.resourceItemId,
          name: tpuWire.name,
          position: { x: 100, y: 0 },
          width: 200,
          circuits: [],
          spec: {
            kind: 'jacketed',
            jacketMaterial: 'TPU',
            conductorAreaMm2: 0.14,
            coreCount: 8,
            shielded: true,
            odMm: 6.5,
            coreColors: [],
            lengthMm: 1000,
            endTreatment: {
              start: { stripped: false, termination: 'none' },
              end: { stripped: false, termination: 'none' },
            },
          },
        },
      ],
      protectiveSleeves: [],
      models: [
        { id: 'm1', kind: 'outer-box', position: { x: 50, y: 0 }, width: 84, height: 84, overmoldSpecId: 'pvc-straight', includeInnerMold: false },
      ],
      quantity: 100,
      leadTime: 'standard',
      quotation: {
        processingEnds: 1,
        srPoints: 1,
        endpointBType: 'cut',
        processingBasis: 'specification',
      },
    };

    const result = calculatePrice(quoteConfig, prices, catalog, DEFAULT_PRICING_SETTINGS);
    expect(result.status).toBe('ready');
    if (result.status === 'ready') {
      const wireLine = result.price.materials.find((m) => m.kind === 'wire');
      expect(wireLine?.unitPrice).toBe('5.16');
    }
  });

  it('parses the 线材价格 sheet format and skips all 10 existing baseline wires while validating 21 new wires', () => {
    const priceSheetRows = [
      ['线材规格', '葛藤价格', '', 'MOQ', 'XX价格', 'XX价格', 'XX价格', 'XX价格', '铜价区间', ''],
      ['22AWG*2C 黑色PVC', 1.16952, '2C*0.3平方 39/0.10TC*PVC*1.2*2C+无纺布 PVC OD4.0 (GT20.03.02.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['22AWG*3C 黑色PVC', 1.60512, '3C*0.3平方 39/0.10TC*PVC*1.2*3C+无纺布 PVC OD4.2 (GT20.03.03.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['22AWG*4C 黑色PVC', 2.08428, '4C*0.3平方 39/0.10TC*PVC*1.2*4C+无纺布 PVC OD4.5 (GT20.03.04.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['22AWG*5C 黑色PVC', 2.60436, '5C*0.3平方 39/0.10TC*PVC*1.2*5C+无纺布 PVC OD5.0 (GT20.03.05.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['24AWG*6C 黑色PVC', 2.19516, '6C*0.2平方 26/0.10TC*PVC*1.1*6C+无纺布 PVC OD5.0 (GT20.02.06.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['24AWG*8C 黑色PVC', 2.8446, '8C*0.2平方 26/0.10TC*PVC*1.1*8C+无纺布 PVC OD5.5 (GT20.02.08.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['26AWG*12C 黑色PVC', 3.00168, '12C*0.14平方 18/0.10TC*PVC*1.0*12C+无纺布 PVC OD6.0 (GT20.014.12.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['26AWG*17C 黑色PVC', 4.28208, '17C*0.14平方 18/0.10TC*PVC*1.0*17C+无纺布 PVC OD7.0 (GT20.014.17.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['22AWG*2C+屏蔽 黑色PVC', 1.97472, '2C*0.3平方 39/0.10TC*PVC*1.2*2C+AL+65%编织B16/4/0.10TC PVC OD4.5 (GT21.03.02.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['22AWG*3C+屏蔽 黑色PVC', 2.6334, '3C*0.3平方 39/0.10TC*PVC*1.2*3C+AL+65%编织B16/5/0.10TC PVC OD4.8 (GT21.03.03.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['22AWG*4C+屏蔽 黑色PVC', 3.11256, '4C*0.3平方 39/0.10TC*PVC*1.2*4C+AL+65%编织B16/5/0.10TC PVC OD5.0 (GT21.03.04.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['22AWG*5C+屏蔽 黑色PVC', 3.84648, '5C*0.3平方 39/0.10TC*PVC*1.2*5C+AL+65%编织B16/6/0.10TC PVC OD5.5 (GT20.03.05.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['24AWG*6C+屏蔽 黑色PVC', 3.44256, '6C*0.2平方 26/0.10TC*PVC*1.1*6C+AL+65%编织B16/6/0.10TC PVC OD5.5 (GT21.02.06.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['24AWG*8C+屏蔽 黑色PVC', 4.0788, '8C*0.2平方 26/0.10TC*PVC*1.1*8C+AL+65%编织B16/6/0.10TC PVC OD5.8 (GT21.02.08.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['26AWG*12C+屏蔽 黑色PVC', 4.521, '12C*0.14平方 18/0.10TC*PVC*1.0*12C+AL+65%编织B16/7/0.10TC PVC OD6.5 (GT21.014.12.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['26AWG*17C+屏蔽 黑色PVC', 6.0918, '17C*0.14平方 18/0.10TC*PVC*1.0*17C+AL+65%编织B16/8/0.10TC PVC OD7.5 (GT21.014.17.BKV)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT5e 4P*24AWG+MY+ADB 黑色PVC', 4.53288, 'CAT.5E 7/0.20BC*HDPE*0.98*4P+AL+D7/0.20BC+65%编织B16/8/0.08TC PVC OD6.2 (GT60.02.08.BKV.004)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT5Ee 4P*26AWG+AL+B 黑色PVC', 3.09936, 'CAT.5E 7/0.16BC*HDPE*0.94*4P+AL+60%编织B16/7/0.08TC PVC OD6.5 (GT60.014.08.BKV.001)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT5e  UL20276 4P*26AWG+F+B 黑色PVC 1000万次拖链线', 4.2042, 'CAT.5E 28/0.08BC*HDPE*0.94*4P+填充棉线+无纺布+85%编织B16/12/0.08TC PVC OD6.4 拖链1000万次 (GT64.014.08.BKV.001)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT5e  UL20276 4P*26AWG+F+B 绿色TPU 1000万次拖链线', 5.5044, 'CAT.5E 28/0.08BC*HDPE*0.94*4P+填充棉线+无纺布+85%编织B16/12/0.08TC TPU OD6.4 拖链1000万次', '3000M', '', '', '', '', '104-106', ''],
      ['CAT5e 2P*24AWG+AL+65%编织 黑色PVC', 2.76672, 'CAT.5E 7/0.20BC*HDPE*1.1*2P+AL+65%编织B16/7/0.08TC PVC OD6.0', '3000M', '', '', '', '', '104-106', ''],
      ['CAT5e 2P*24AWG+填充棉线+无纺布+85%编织 绿色TPU 1000万次拖链线', 4.74408, 'CAT.5E 41/0.08BC*HDPE*1.1*2P+填充棉线+无纺布+85%编织B16/10/0.08TC+无纺布 TPU OD6.0 拖链1000万次 GT64.02.04.GNU.001)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT5e 2P*24AWG+填充棉线+无纺布+85%编织 黑色PVC 1000万次拖链线', 3.50988, 'CAT.5E 41/0.08BC*HDPE*1.1*2P+填充棉线+无纺布+85%编织B16/10/0.08TC PVC OD6.0 拖链1000万次 (GT64.02.04.GNV.002)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT6A 4P*26AWG+十字架+MY+AL+B 黑色PVC', 3.96264, 'CAT.6A 7/0.16BC*HDPE*0.94*4P+十字架+MY+AL+80%编织B16/12/0.08TC PVC OD6.5 (GT61.014.08.BKV.004)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT6A 4P*26AWG+F+W+B 黑色PVC 1000万次拖链线', 4.24512, 'CAT.6A (28/0.08BC*HDPE*0.94*1P+无纺布)4C+填充棉线+无纺布+85%编织B16/11/0.08TC PVC OD6.5 拖链1000万次 GT65.014.08.BKV.008)', '3000M', '', '', '', '', '104-106', ''],
      ['CAT6A 2P*26AWG+AL+B 黑色PVC', 2.72316, 'CAT.5E 7/0.16BC*HDPE*0.94*2P+填充棉线+AL+85%编织B16/7/0.10TC PVC OD5.5', '3000M', '', '', '', '', '104-106', ''],
      ['CAT6A 2P*26AWG+F+W+B 黑色PVC 1000万次拖链线', 2.8842, 'CAT.5E 28/0.08BC*HDPE*0.94*2P+填充棉线+无纺布+85%编织B16/9/0.08TC PVC OD5.5 拖链1000万次 (GT64.014.04.BKV.001)', '3000M', '', '', '', '', '104-106', ''],
      ['UL2464 17/0.16TC*PVC*1.3*4C+AL+60%编织B16/5/0.10TC PVC 棕白蓝黑灰 OD5.2', 3.39, '', '3000M', '', '', '', '', '', 'WL-HTX-PVC-033'],
      ['UL2464 17/0.16TC*PVC*1.3*5C+AL+65%编织B16/6/0.10TC PVC 棕白蓝黑灰 OD5.6', 4.1, '', '3000M', '', '', '', '', '', 'WL-HTX-PVC-034'],
      ['UL2464 17/0.16TC*PVC*1.3*5C PVC 棕白蓝黑 OD5.1', 2.87, '', '3000M', '', '', '', '', '', 'WL-HTX-PVC-036'],
      ['UL2464 17/0.16TC*PVC*1.3*4C PVC 棕白蓝黑 OD5.0', 2.34, '', '3000M', '', '', '', '', '', 'WL-HTX-PVC-037'],
    ];

    const wb = XLSX.utils.book_new();
    const sheet = XLSX.utils.aoa_to_sheet(priceSheetRows);
    XLSX.utils.book_append_sheet(wb, sheet, '线材价格');
    const buffer = XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });

    const parsed = parseWireQuoteWorkbook(buffer, {
      defaultYear: 2026,
      sourceName: 'M12、M8线束报价 - IT版本(1).xlsx',
    });

    expect(parsed.errors).toEqual([]);
    expect(parsed.items).toHaveLength(31);

    const existingBaselineWires = [
      { code: 'pvc-4c-0_3mm2-ns-od4_5', model: 'PVC-4C-0.3MM2-NS-OD4.5', description: '4C*0.3平方 39/0.10TC*PVC*1.2*4C+无纺布 PVC OD4.5' },
      { code: 'pvc-5c-0_3mm2-ns-od5', model: 'PVC-5C-0.3MM2-NS-OD5', description: '5C*0.3平方 39/0.10TC*PVC*1.2*5C+无纺布 PVC OD5.0' },
      { code: 'pvc-8c-0_2mm2-ns-od5_5', model: 'PVC-8C-0.2MM2-NS-OD5.5', description: '8C*0.2平方 26/0.10TC*PVC*1.1*8C+无纺布 PVC OD5.5' },
      { code: 'pvc-4c-0_3mm2-sh-od5', model: 'PVC-4C-0.3MM2-SH-OD5', description: '4C*0.3平方 39/0.10TC*PVC*1.2*4C+AL+65%编织B16/5/0.10TC PVC OD5.0' },
      { code: 'pvc-5c-0_3mm2-sh-od5_5', model: 'PVC-5C-0.3MM2-SH-OD5.5', description: '5C*0.3平方 39/0.10TC*PVC*1.2*5C+AL+65%编织B16/6/0.10TC PVC OD5.5' },
      { code: 'pvc-8c-0_2mm2-sh-od5_8', model: 'PVC-8C-0.2MM2-SH-OD5.8', description: '8C*0.2平方 26/0.10TC*PVC*1.1*8C+AL+65%编织B16/6/0.10TC PVC OD5.8' },
      { code: 'wl-htx-pvc-033', model: 'WL-HTX-PVC-033', description: 'WL-HTX-PVC-033 UL2464 4芯屏蔽线' },
      { code: 'wl-htx-pvc-034', model: 'WL-HTX-PVC-034', description: 'WL-HTX-PVC-034 UL2464 5芯屏蔽线' },
      { code: 'wl-htx-pvc-036', model: 'WL-HTX-PVC-036', description: 'WL-HTX-PVC-036 UL2464 5芯非屏蔽线' },
      { code: 'wl-htx-pvc-037', model: 'WL-HTX-PVC-037', description: 'WL-HTX-PVC-037 UL2464 4芯非屏蔽线' },
    ];

    const { toImport, skippedExisting } = partitionExistingBaselineWires(parsed.items, existingBaselineWires);
    expect(skippedExisting).toHaveLength(10);
    expect(toImport).toHaveLength(21);

    // Check UL20276 + 绿色TPU + referencePartNos inherited cleanly
    const tpuDragChain = toImport.find((entry) => entry.rowNumber === 21);
    expect(tpuDragChain?.catalogItem.spec).toMatchObject({
      cableStandard: 'CAT.5E',
      ulNumber: 'UL20276',
      jacketMaterial: 'TPU',
      jacketColor: 'green',
      dragChainCycles: '拖链1000万次',
    });
    expect(tpuDragChain?.priceRow).toMatchObject({
      tax_included_price: '5.5044',
      moq_note: 'MOQ3000米',
      copper_price_range: '104-106',
    });

    const cat6DragChain = toImport.find((entry) => entry.rowNumber === 26);
    expect(cat6DragChain?.catalogItem.spec.referencePartNos).toEqual(['GT65.014.08.BKV.008']);

    for (const entry of toImport) {
      expect(() => parseCatalogItemRow(entry.catalogItem)).not.toThrow();
    }
  });
});
