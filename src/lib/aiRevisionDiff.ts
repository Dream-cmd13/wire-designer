import type { AiBomMaterialItem, AiBomResult } from './aiBom';
import type { AiQuoteLaborItem, AiQuoteMaterialItem, AiQuoteResult } from './aiQuote';

export interface RevisionFieldChange {
  field: string;
  label: string;
  before: string;
  after: string;
}

export interface RevisionMaterialDiffRow {
  status: 'added' | 'removed' | 'modified' | 'unchanged';
  baseIndex: number | null;
  targetIndex: number | null;
  label: string;
  category: string;
  spec: string;
  unit: string;
  changes: RevisionFieldChange[];
}

export interface RevisionLaborDiffRow {
  status: 'added' | 'removed' | 'modified' | 'unchanged';
  baseIndex: number | null;
  targetIndex: number | null;
  name: string;
  changes: RevisionFieldChange[];
}

export interface RevisionListDiff {
  added: string[];
  removed: string[];
}

export interface RevisionDiffResult {
  headerChanges: RevisionFieldChange[];
  materials: RevisionMaterialDiffRow[];
  questions: RevisionListDiff;
  techRequirements: RevisionListDiff;
  labor: RevisionLaborDiffRow[];
  counts: {
    added: number;
    removed: number;
    modified: number;
    unchanged: number;
    headerChanges: number;
    questionChanges: number;
    techChanges: number;
    laborChanges: number;
  };
}

function normText(value: unknown): string {
  return String(value ?? '').trim().toLowerCase();
}

function formatValue(value: unknown): string {
  if (value === null || value === undefined || value === '') return '—';
  if (typeof value === 'boolean') return value ? '是' : '否';
  return String(value);
}

function isEqualValue(a: unknown, b: unknown): boolean {
  if (a === b) return true;
  if ((a === null || a === undefined || a === '') && (b === null || b === undefined || b === '')) return true;
  if (typeof a === 'number' && typeof b === 'number') {
    return Math.abs(a - b) < 1e-9;
  }
  return String(a ?? '').trim() === String(b ?? '').trim();
}

function diffFields(
  base: Record<string, unknown>,
  target: Record<string, unknown>,
  defs: ReadonlyArray<readonly [string, string]>,
): RevisionFieldChange[] {
  const changes: RevisionFieldChange[] = [];
  for (const [field, label] of defs) {
    const before = base[field];
    const after = target[field];
    if (!isEqualValue(before, after)) {
      changes.push({
        field,
        label,
        before: formatValue(before),
        after: formatValue(after),
      });
    }
  }
  return changes;
}

function diffStringList(baseList?: string[], targetList?: string[]): RevisionListDiff {
  const base = (baseList ?? []).map(s => s.trim()).filter(Boolean);
  const target = (targetList ?? []).map(s => s.trim()).filter(Boolean);
  const baseCount = new Map<string, number>();
  for (const item of base) baseCount.set(item, (baseCount.get(item) ?? 0) + 1);
  const targetCount = new Map<string, number>();
  for (const item of target) targetCount.set(item, (targetCount.get(item) ?? 0) + 1);

  const removed: string[] = [];
  const usedRemoved = new Map<string, number>();
  for (const item of base) {
    const avail = (baseCount.get(item) ?? 0) - (targetCount.get(item) ?? 0);
    const used = usedRemoved.get(item) ?? 0;
    if (used < avail) {
      removed.push(item);
      usedRemoved.set(item, used + 1);
    }
  }

  const added: string[] = [];
  const usedAdded = new Map<string, number>();
  for (const item of target) {
    const avail = (targetCount.get(item) ?? 0) - (baseCount.get(item) ?? 0);
    const used = usedAdded.get(item) ?? 0;
    if (used < avail) {
      added.push(item);
      usedAdded.set(item, used + 1);
    }
  }

  return { added, removed };
}

type ComparableMaterial = {
  originalSpec?: string;
  category: string;
  spec: string;
  brand: string;
  colorOrCode: string;
  unit: string;
  netQty?: number;
  cutQty: number;
  customerSupplied?: boolean;
  note: string;
  sourceTag?: string;
  unitPrice?: number | null;
  sourceType?: string;
  confidence?: string;
};

function pairMaterials(
  baseItems: ComparableMaterial[],
  targetItems: ComparableMaterial[],
): Array<[number | null, number | null]> {
  const matchedBase = new Set<number>();
  const matchedTarget = new Set<number>();
  const pairs: Array<[number | null, number | null]> = [];

  const matchByKey = (keyFn: (item: ComparableMaterial) => string) => {
    const buckets = new Map<string, number[]>();
    baseItems.forEach((item, index) => {
      if (matchedBase.has(index)) return;
      const key = keyFn(item);
      if (!key) return;
      const list = buckets.get(key);
      if (list) list.push(index);
      else buckets.set(key, [index]);
    });
    targetItems.forEach((item, targetIndex) => {
      if (matchedTarget.has(targetIndex)) return;
      const key = keyFn(item);
      const list = buckets.get(key);
      if (!list || list.length === 0) return;
      const baseIndex = list.shift()!;
      matchedBase.add(baseIndex);
      matchedTarget.add(targetIndex);
      pairs.push([baseIndex, targetIndex]);
    });
  };

  // 1. Prefer (originalSpec || spec, unit, colorOrCode)
  matchByKey(item => [
    normText(item.originalSpec || item.spec),
    normText(item.unit),
    normText(item.colorOrCode),
  ].join('\0'));

  // 2. Fallback to (spec, unit)
  matchByKey(item => [normText(item.spec), normText(item.unit)].join('\0'));

  // 3. Fallback to same remaining index only when category or unit still matches
  const maxLen = Math.max(baseItems.length, targetItems.length);
  for (let i = 0; i < maxLen; i += 1) {
    if (i < baseItems.length && i < targetItems.length && !matchedBase.has(i) && !matchedTarget.has(i)) {
      const base = baseItems[i];
      const target = targetItems[i];
      const sameCategory = normText(base.category) !== '' && normText(base.category) === normText(target.category);
      const sameUnit = normText(base.unit) !== '' && normText(base.unit) === normText(target.unit);
      if (sameCategory || sameUnit) {
        matchedBase.add(i);
        matchedTarget.add(i);
        pairs.push([i, i]);
      }
    }
  }

  for (let i = 0; i < baseItems.length; i += 1) {
    if (!matchedBase.has(i)) pairs.push([i, null]);
  }
  for (let j = 0; j < targetItems.length; j += 1) {
    if (!matchedTarget.has(j)) pairs.push([null, j]);
  }

  // Keep rows ordered naturally by target index first, then base index.
  pairs.sort((a, b) => {
    const posA = a[1] ?? a[0] ?? 0;
    const posB = b[1] ?? b[0] ?? 0;
    if (posA !== posB) return posA - posB;
    return (a[0] ?? -1) - (b[0] ?? -1);
  });
  return pairs;
}

const BOM_HEADER_FIELDS: ReadonlyArray<readonly [string, string]> = [
  ['title', '图纸标题'],
  ['lengthMm', '成品长度 (mm)'],
];

const QUOTE_HEADER_FIELDS: ReadonlyArray<readonly [string, string]> = [
  ['title', '产品名称'],
  ['lengthMm', '成品长度 (mm)'],
  ['quantity', '订单数量'],
];

const BOM_MATERIAL_FIELDS: ReadonlyArray<readonly [string, string]> = [
  ['category', '类别'],
  ['spec', '规格型号'],
  ['brand', '品牌'],
  ['colorOrCode', '颜色/料号'],
  ['unit', '单位'],
  ['netQty', '净用量'],
  ['cutQty', '含余量用量'],
  ['sourceTag', '来源标签'],
  ['customerSupplied', '客供'],
  ['note', '备注'],
];

const QUOTE_MATERIAL_FIELDS: ReadonlyArray<readonly [string, string]> = [
  ['category', '类别'],
  ['spec', '规格型号'],
  ['brand', '品牌'],
  ['colorOrCode', '颜色/料号'],
  ['unit', '单位'],
  ['netQty', '净用量'],
  ['cutQty', '含余量用量'],
  ['customerSupplied', '客供'],
  ['unitPrice', '含税单价'],
  ['sourceType', '价格来源'],
  ['confidence', '置信度'],
  ['note', '备注'],
];

const LABOR_FIELDS: ReadonlyArray<readonly [string, string]> = [
  ['points', '数量/点数'],
  ['unit', '单位'],
  ['rate', '单价'],
  ['desc', '说明'],
];

function buildMaterialDiff(
  baseItems: ComparableMaterial[],
  targetItems: ComparableMaterial[],
  fieldDefs: ReadonlyArray<readonly [string, string]>,
): RevisionMaterialDiffRow[] {
  const pairs = pairMaterials(baseItems, targetItems);
  return pairs.map(([baseIndex, targetIndex]) => {
    const base = baseIndex !== null ? baseItems[baseIndex] : null;
    const target = targetIndex !== null ? targetItems[targetIndex] : null;
    const representative = target ?? base!;
    const label = `${representative.category} · ${representative.spec}`;
    if (!base && target) {
      return {
        status: 'added',
        baseIndex: null,
        targetIndex,
        label,
        category: target.category,
        spec: target.spec,
        unit: target.unit,
        changes: [],
      };
    }
    if (base && !target) {
      return {
        status: 'removed',
        baseIndex,
        targetIndex: null,
        label,
        category: base.category,
        spec: base.spec,
        unit: base.unit,
        changes: [],
      };
    }
    const changes = diffFields(
      base as unknown as Record<string, unknown>,
      target as unknown as Record<string, unknown>,
      fieldDefs,
    );
    return {
      status: changes.length > 0 ? 'modified' : 'unchanged',
      baseIndex,
      targetIndex,
      label,
      category: representative.category,
      spec: representative.spec,
      unit: representative.unit,
      changes,
    };
  });
}

function diffLabor(baseItems: AiQuoteLaborItem[], targetItems: AiQuoteLaborItem[]): RevisionLaborDiffRow[] {
  const matchedBase = new Set<number>();
  const matchedTarget = new Set<number>();
  const rows: RevisionLaborDiffRow[] = [];
  const buckets = new Map<string, number[]>();

  baseItems.forEach((item, index) => {
    const key = normText(item.name);
    const list = buckets.get(key);
    if (list) list.push(index);
    else buckets.set(key, [index]);
  });

  targetItems.forEach((target, targetIndex) => {
    const list = buckets.get(normText(target.name));
    if (list && list.length > 0) {
      const baseIndex = list.shift()!;
      matchedBase.add(baseIndex);
      matchedTarget.add(targetIndex);
      const changes = diffFields(
        baseItems[baseIndex] as unknown as Record<string, unknown>,
        target as unknown as Record<string, unknown>,
        LABOR_FIELDS,
      );
      rows.push({
        status: changes.length > 0 ? 'modified' : 'unchanged',
        baseIndex,
        targetIndex,
        name: target.name,
        changes,
      });
    }
  });

  baseItems.forEach((base, baseIndex) => {
    if (!matchedBase.has(baseIndex)) {
      rows.push({ status: 'removed', baseIndex, targetIndex: null, name: base.name, changes: [] });
    }
  });
  targetItems.forEach((target, targetIndex) => {
    if (!matchedTarget.has(targetIndex)) {
      rows.push({ status: 'added', baseIndex: null, targetIndex, name: target.name, changes: [] });
    }
  });

  rows.sort((a, b) => (a.targetIndex ?? a.baseIndex ?? 0) - (b.targetIndex ?? b.baseIndex ?? 0));
  return rows;
}

function summarizeCounts(
  headerChanges: RevisionFieldChange[],
  materials: RevisionMaterialDiffRow[],
  questions: RevisionListDiff,
  techRequirements: RevisionListDiff,
  labor: RevisionLaborDiffRow[],
): RevisionDiffResult['counts'] {
  let added = 0;
  let removed = 0;
  let modified = 0;
  let unchanged = 0;
  for (const row of materials) {
    if (row.status === 'added') added += 1;
    else if (row.status === 'removed') removed += 1;
    else if (row.status === 'modified') modified += 1;
    else unchanged += 1;
  }
  return {
    added,
    removed,
    modified,
    unchanged,
    headerChanges: headerChanges.length,
    questionChanges: questions.added.length + questions.removed.length,
    techChanges: techRequirements.added.length + techRequirements.removed.length,
    laborChanges: labor.filter(row => row.status !== 'unchanged').length,
  };
}

export function diffBomResults(base: AiBomResult, target: AiBomResult): RevisionDiffResult {
  const headerChanges = diffFields(
    base as unknown as Record<string, unknown>,
    target as unknown as Record<string, unknown>,
    BOM_HEADER_FIELDS,
  );
  const materials = buildMaterialDiff(
    (base.bomItems ?? []) as AiBomMaterialItem[],
    (target.bomItems ?? []) as AiBomMaterialItem[],
    BOM_MATERIAL_FIELDS,
  );
  const questions = diffStringList(base.questions, target.questions);
  const techRequirements = diffStringList(base.techRequirements, target.techRequirements);
  const labor: RevisionLaborDiffRow[] = [];
  return {
    headerChanges,
    materials,
    questions,
    techRequirements,
    labor,
    counts: summarizeCounts(headerChanges, materials, questions, techRequirements, labor),
  };
}

export function diffQuoteResults(base: AiQuoteResult, target: AiQuoteResult): RevisionDiffResult {
  const headerChanges = diffFields(
    base as unknown as Record<string, unknown>,
    target as unknown as Record<string, unknown>,
    QUOTE_HEADER_FIELDS,
  );
  const normalizeQuoteMat = (item: AiQuoteMaterialItem): ComparableMaterial => ({
    ...item,
    netQty: item.netQty ?? item.cutQty,
    customerSupplied: Boolean(item.customerSupplied || item.sourceChannel?.startsWith('客供')),
  });
  const materials = buildMaterialDiff(
    (base.materials ?? []).map(normalizeQuoteMat),
    (target.materials ?? []).map(normalizeQuoteMat),
    QUOTE_MATERIAL_FIELDS,
  );
  const questions = diffStringList(base.questions, target.questions);
  const techRequirements = diffStringList(base.techRequirements, target.techRequirements);
  const labor = diffLabor(base.labor ?? [], target.labor ?? []);
  return {
    headerChanges,
    materials,
    questions,
    techRequirements,
    labor,
    counts: summarizeCounts(headerChanges, materials, questions, techRequirements, labor),
  };
}
