import { describe, expect, it } from 'vitest';
import { createPriceDrafts, buildPriceEdits, formatMaterialPrice } from '@/lib/materialPriceEdit';
import type { QuoteMaterial } from '@/lib/quoteMaterials';
const wire: QuoteMaterial = { kind: 'wire', resourceId: 'w', name: '线材', specification: '[]', lengthMm: 0, unit: '元/米', quantity: 1 };
const existing = { ...wire, taxIncludedPrice: '1.123456', updatedAt: '2026-10-12T00:00:00Z' };
describe('manual material price drafts', () => {
  it('displays six-decimal and zero prices without rounding away changes', () => {
    expect(formatMaterialPrice('0.000001')).toBe('0.000001');
    expect(formatMaterialPrice('1.123456')).toBe('1.123456');
    expect(formatMaterialPrice('0')).toBe('0.00');
    expect(formatMaterialPrice('2.500000')).toBe('2.50');
  });
  it('keeps exact precision for existing per-meter wire price', () => {
    const rows = createPriceDrafts([wire], [existing]);
    expect(rows.map(r => r.price)).toEqual(['1.123456']);
    expect(buildPriceEdits(rows)).toEqual([]);
    expect(buildPriceEdits([{ ...rows[0], price: '2.123456' }])[0]).toMatchObject({
      lengthMm: 0,
      unit: '元/米',
      expectedUpdatedAt: existing.updatedAt,
    });
  });
  it('leaves missing prices blank and permits explicit zero', () => {
    const rows = createPriceDrafts([wire], []);
    expect(rows[0].price).toBe('');
    expect(buildPriceEdits(rows)).toEqual([]);
    expect(buildPriceEdits([{ ...rows[0], price: '0' }])[0]).toMatchObject({ lengthMm: 0, unit: '元/米', taxIncludedPrice: '0', expectedUpdatedAt: null });
  });
  it('rejects clearing saved prices, negative prices, overprecision and invalid or duplicate entries', () => {
    const row = createPriceDrafts([wire], [existing])[0];
    for (const price of ['', '-1', '1.1234567', '1e2']) expect(() => buildPriceEdits([{ ...row, price }])).toThrow();
    expect(() => buildPriceEdits([{ ...row, unit: '元/条' as QuoteMaterial['unit'], price: '2' }])).toThrow();
    const blank = createPriceDrafts([wire], [])[0];
    expect(() => buildPriceEdits([{ ...blank, price: '1' }, { ...blank, price: '2' }])).toThrow('重复');
  });
  it('treats inner and outer mold prices independently', () => {
    const outer: QuoteMaterial = { ...wire, kind: 'outer-mold', lengthMm: 0, unit: '元/个' };
    const rows = createPriceDrafts([outer, { ...outer, kind: 'inner-mold' }], []);
    expect(buildPriceEdits(rows.map((r, i) => ({ ...r, price: String(i) }))).map(r => r.kind)).toEqual(['outer-mold', 'inner-mold']);
  });
});
