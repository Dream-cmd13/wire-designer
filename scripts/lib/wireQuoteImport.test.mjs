import { describe, expect, it } from 'vitest';
import XLSX from 'xlsx';
import { parseWireQuoteWorkbook } from './wireQuoteImport.mjs';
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

    // Row 8: explicit 22AWG + 1P(红,黑)
    expect(byIndex(7).catalogItem.spec).toMatchObject({
      ulNumber: 'UL2464',
      awg: 22,
      coreCount: 2,
      jacketColor: 'black',
      coreColors: ['红色', '黑色'],
      outerDiameterMm: 4.5,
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
});
