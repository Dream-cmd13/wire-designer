import { materialPriceKey, type QuoteMaterial } from './quoteMaterials';
import type { MaterialPrice, MaterialPriceEdit } from '@/repositories/priceRepository';
import { UserFacingError } from './userErrorMessage';
export interface PriceDraft { kind: MaterialPrice['kind']; resourceId: string; name: string; specification: string; unit: MaterialPrice['unit']; price: string; original?: MaterialPrice; }
const pricePattern = /^\d{1,9}(\.\d{1,6})?$/;
export function createPriceDrafts(candidates: QuoteMaterial[], prices: MaterialPrice[]): PriceDraft[] {
  return candidates.map((candidate) => {
    const key = materialPriceKey({ ...candidate, lengthMm: 0 });
    const match = prices.find((p) => materialPriceKey(p) === key);
    return match
      ? { kind: candidate.kind, resourceId: candidate.resourceId, name: candidate.name, specification: match.specification, unit: candidate.unit, price: match.taxIncludedPrice, original: match }
      : { kind: candidate.kind, resourceId: candidate.resourceId, name: candidate.name, specification: candidate.specification, unit: candidate.unit, price: '' };
  });
}
export function buildPriceEdits(rows: PriceDraft[]): MaterialPriceEdit[] {
  const keys = new Set<string>();
  const edits: MaterialPriceEdit[] = [];
  rows.forEach((row, index) => {
    if (!row.original && row.price.trim() === '') return;
    if (!pricePattern.test(row.price) || row.unit !== (row.kind === 'wire' ? '元/米' : '元/个')) {
      throw new UserFacingError(`第 ${index + 1} 项单价或单位无效。`);
    }
    const result: MaterialPriceEdit = { kind: row.kind, resourceId: row.resourceId, name: row.name, specification: row.specification,
      lengthMm: 0, unit: row.unit, taxIncludedPrice: row.price, expectedUpdatedAt: row.original?.updatedAt ?? null };
    const key = materialPriceKey(result);
    if (keys.has(key)) throw new UserFacingError(`第 ${index + 1} 项与其他价格记录重复。`);
    keys.add(key);
    if (row.original && Number(row.price) === Number(row.original.taxIncludedPrice)) return;
    if (row.original && !row.original.updatedAt) throw new UserFacingError('价格版本缺失，请关闭弹窗并刷新价格。');
    edits.push(result);
  });
  return edits;
}

/** Preserve small unit-price differences while keeping at least two decimal places. */
export function formatMaterialPrice(value: string): string {
  const [integer, fraction = ''] = value.split('.');
  return `${integer}.${fraction.replace(/0+$/, '').padEnd(2, '0')}`;
}
