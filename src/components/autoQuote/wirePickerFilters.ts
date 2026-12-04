import { formatWireUlNumber } from '@/lib/canvasMaterials';
import type { CatalogWire } from '@/types/catalog';
import type { Connector, JacketMaterial } from '@/types/harness';

export type WireJacketMaterialFilter = 'all' | JacketMaterial;
export type WireShieldedFilter = 'all' | 'shielded' | 'unshielded';
export type WireFeatureFilter = 'all' | 'drag-chain' | 'cat' | 'ul' | 'non-ul';

export interface WirePickerFilters {
  keyword: string;
  jacketMaterial: WireJacketMaterialFilter;
  coreCount: string;
  shielded: WireShieldedFilter;
  gauge: string;
  feature: WireFeatureFilter;
}

export const DEFAULT_WIRE_PICKER_FILTERS: WirePickerFilters = {
  keyword: '',
  jacketMaterial: 'all',
  coreCount: 'all',
  shielded: 'all',
  gauge: 'all',
  feature: 'all',
};

export interface WireGaugeOption {
  key: string;
  label: string;
  sortKey: number;
}

export interface WireRecommendationContext {
  connectorA?: Connector;
  connectorB?: Connector;
}

export interface WireRecommendationQuickFilter {
  label: string;
  coreCount: string;
  shielded: WireShieldedFilter;
}

export interface WireRecommendationTarget {
  primaryPinCount?: number;
  secondaryPinCount?: number;
  targetShielded?: boolean;
  shieldMixed: boolean;
  label: string;
  quickFilter: WireRecommendationQuickFilter | null;
}

export interface WireMatchBadge {
  label: string;
  tone: 'emerald' | 'blue' | 'slate';
}

export interface WireMatchInfo {
  badge: WireMatchBadge | null;
}

export interface RankedPickerWire {
  wire: CatalogWire;
  match: WireMatchInfo | null;
}

export function hasActiveWirePickerFilters(filters: WirePickerFilters): boolean {
  return (
    filters.keyword !== ''
    || filters.jacketMaterial !== 'all'
    || filters.coreCount !== 'all'
    || filters.shielded !== 'all'
    || filters.gauge !== 'all'
    || filters.feature !== 'all'
  );
}

export function getWireGaugeOption(wire: CatalogWire): WireGaugeOption | null {
  const { spec } = wire;
  if (spec.awg !== undefined) {
    return {
      key: `awg:${spec.awg}`,
      label: `${spec.awg} AWG`,
      sortKey: spec.awg,
    };
  }
  if (spec.kind === 'jacketed' && spec.conductorAreaMm2 !== undefined) {
    return {
      key: `area:${spec.conductorAreaMm2}`,
      label: `${spec.conductorAreaMm2} mm²`,
      sortKey: 1000 + spec.conductorAreaMm2,
    };
  }
  return null;
}

export function getWirePickerOptions(
  wires: CatalogWire[],
  scope?: Pick<WirePickerFilters, 'jacketMaterial'>,
) {
  const jacketMaterial = scope?.jacketMaterial ?? 'all';
  const scoped = jacketMaterial === 'all'
    ? wires
    : wires.filter((w) => w.spec.kind === 'jacketed' && w.spec.jacketMaterial === jacketMaterial);

  const coreCountSet = new Set<number>();
  const gaugeMap = new Map<string, WireGaugeOption>();

  for (const wire of scoped) {
    if (wire.spec.kind === 'jacketed') {
      coreCountSet.add(wire.spec.coreCount);
    }
    const gauge = getWireGaugeOption(wire);
    if (gauge && !gaugeMap.has(gauge.key)) {
      gaugeMap.set(gauge.key, gauge);
    }
  }

  const coreCounts = Array.from(coreCountSet).sort((a, b) => a - b);
  const gauges = Array.from(gaugeMap.values())
    .sort((a, b) => a.sortKey - b.sortKey)
    .map(({ key, label }) => ({ key, label }));

  return {
    scopedCount: scoped.length,
    coreCounts,
    gauges,
  };
}

function matchesWireKeyword(wire: CatalogWire, query: string): boolean {
  const { spec } = wire;
  if (query === '屏蔽') {
    return spec.kind === 'jacketed' && spec.shielded === true;
  }
  if (query === '非屏蔽' || query === '不屏蔽') {
    return spec.kind === 'jacketed' && spec.shielded === false;
  }
  if (query === '非ul' || query === '非 ul') {
    return !spec.ulNumber;
  }

  if (
    wire.name.toLowerCase().includes(query)
    || wire.id.toLowerCase().includes(query)
    || (wire.model?.toLowerCase().includes(query) ?? false)
    || (wire.supplierNo?.toLowerCase().includes(query) ?? false)
    || (wire.description?.toLowerCase().includes(query) ?? false)
    || (spec.ulNumber ? formatWireUlNumber(spec.ulNumber).toLowerCase().includes(query) : false)
    || (spec.cableStandard?.toLowerCase().includes(query) ?? false)
    || (spec.dragChainCycles?.toLowerCase().includes(query) ?? false)
    || (spec.certificationNote?.toLowerCase().includes(query) ?? false)
    || (spec.compositeSpec?.toLowerCase().includes(query) ?? false)
    || (spec.conductorStructure?.toLowerCase().includes(query) ?? false)
    || (spec.referencePartNos?.some((partNo) => partNo.toLowerCase().includes(query)) ?? false)
  ) {
    return true;
  }

  if (spec.awg !== undefined) {
    const awgText = `${spec.awg}`;
    if (
      awgText.includes(query)
      || `${awgText}awg`.includes(query)
      || `${awgText} awg`.includes(query)
    ) {
      return true;
    }
  }

  if (spec.kind === 'electronic') {
    return spec.color.toLowerCase().includes(query);
  }

  const jacketColorLabel = spec.jacketColor === 'black' ? '黑色' : spec.jacketColor === 'green' ? '绿色' : '';
  const coreText = `${spec.coreCount}`;
  if (
    spec.jacketMaterial.toLowerCase().includes(query)
    || (jacketColorLabel !== '' && jacketColorLabel.includes(query))
    || coreText.includes(query)
    || `${coreText}芯`.includes(query)
    || `${coreText}c`.includes(query)
  ) {
    return true;
  }

  if (spec.conductorAreaMm2 !== undefined) {
    const areaText = `${spec.conductorAreaMm2}`;
    if (
      areaText.includes(query)
      || `${areaText}mm2`.includes(query)
      || `${areaText}mm²`.includes(query)
      || `${areaText}平方`.includes(query)
    ) {
      return true;
    }
  }

  if (spec.outerDiameterMm !== undefined) {
    const odText = `${spec.outerDiameterMm}`;
    if (
      odText.includes(query)
      || `od${odText}`.includes(query)
      || `od ${odText}`.includes(query)
      || `${odText}mm`.includes(query)
    ) {
      return true;
    }
  }

  return false;
}

export function filterPickerWires(
  wires: CatalogWire[],
  filters: WirePickerFilters,
): CatalogWire[] {
  const query = filters.keyword.trim().toLowerCase();
  return wires.filter((wire) => {
    const { spec } = wire;
    if (filters.jacketMaterial !== 'all') {
      if (spec.kind !== 'jacketed' || spec.jacketMaterial !== filters.jacketMaterial) return false;
    }
    if (filters.coreCount !== 'all') {
      if (spec.kind !== 'jacketed' || spec.coreCount !== Number(filters.coreCount)) return false;
    }
    if (filters.shielded === 'shielded') {
      if (spec.kind !== 'jacketed' || spec.shielded !== true) return false;
    }
    if (filters.shielded === 'unshielded') {
      if (spec.kind !== 'jacketed' || spec.shielded !== false) return false;
    }
    if (filters.gauge !== 'all') {
      if (getWireGaugeOption(wire)?.key !== filters.gauge) return false;
    }
    if (filters.feature === 'drag-chain' && !spec.dragChainCycles) return false;
    if (filters.feature === 'cat' && !(spec.cableStandard && /^CAT/i.test(spec.cableStandard))) {
      return false;
    }
    if (filters.feature === 'ul' && !spec.ulNumber) return false;
    if (filters.feature === 'non-ul' && Boolean(spec.ulNumber)) return false;
    if (!query) return true;
    return matchesWireKeyword(wire, query);
  });
}

function formatConnectorShortSpec(connector: Connector): string {
  const parts: string[] = [];
  if (Number.isInteger(connector.pinCount) && connector.pinCount > 0) {
    parts.push(`${connector.pinCount}芯`);
  }
  if (typeof connector.shielded === 'boolean') {
    parts.push(connector.shielded ? '屏蔽' : '非屏蔽');
  }
  return parts.join('');
}

export function deriveWireRecommendationTarget(
  context?: WireRecommendationContext,
): WireRecommendationTarget | null {
  const connA = context?.connectorA;
  const connB = context?.connectorB;
  if (!connA && !connB) return null;

  const pinA = connA && Number.isInteger(connA.pinCount) && connA.pinCount > 0 ? connA.pinCount : undefined;
  const pinB = connB && Number.isInteger(connB.pinCount) && connB.pinCount > 0 ? connB.pinCount : undefined;
  const primaryPinCount = pinA ?? pinB;
  const secondaryPinCount = pinA !== undefined && pinB !== undefined && pinB !== pinA ? pinB : undefined;

  const shieldValues = [connA, connB]
    .map((c) => c?.shielded)
    .filter((value): value is boolean => typeof value === 'boolean');

  let targetShielded: boolean | undefined;
  let shieldMixed = false;
  if (shieldValues.length > 0) {
    const hasTrue = shieldValues.includes(true);
    const hasFalse = shieldValues.includes(false);
    if (hasTrue && hasFalse) {
      targetShielded = true;
      shieldMixed = true;
    } else {
      targetShielded = hasTrue;
    }
  }

  if (primaryPinCount === undefined && targetShielded === undefined) {
    return null;
  }

  let label: string;
  if (connA && connB && (secondaryPinCount !== undefined || shieldMixed)) {
    const descA = formatConnectorShortSpec(connA) || '未完善';
    const descB = formatConnectorShortSpec(connB) || '未完善';
    label = `A端 ${descA} / B端 ${descB}`;
  } else {
    const parts: string[] = [];
    if (primaryPinCount !== undefined) parts.push(`${primaryPinCount}芯`);
    if (targetShielded !== undefined) parts.push(targetShielded ? '屏蔽' : '非屏蔽');
    label = `当前连接器（${parts.join(' · ')}）`;
  }

  const quickParts: string[] = [];
  if (primaryPinCount !== undefined) quickParts.push(`${primaryPinCount}芯`);
  if (targetShielded !== undefined) quickParts.push(targetShielded ? '屏蔽' : '非屏蔽');

  const quickFilter: WireRecommendationQuickFilter | null = quickParts.length > 0
    ? {
        label: `仅看 ${quickParts.join('')}`,
        coreCount: primaryPinCount !== undefined ? String(primaryPinCount) : 'all',
        shielded: targetShielded === true ? 'shielded' : targetShielded === false ? 'unshielded' : 'all',
      }
    : null;

  return {
    primaryPinCount,
    secondaryPinCount,
    targetShielded,
    shieldMixed,
    label,
    quickFilter,
  };
}

export function rankPickerWires(
  wires: CatalogWire[],
  context?: WireRecommendationContext,
): RankedPickerWire[] {
  const target = deriveWireRecommendationTarget(context);
  if (!target) {
    return wires.map((wire) => ({ wire, match: null }));
  }

  const scored = wires.map((wire, index) => {
    const { spec } = wire;
    if (spec.kind !== 'jacketed') {
      return {
        wire,
        index,
        coreTier: 3,
        shieldTier: 2,
        coreDistance: Number.POSITIVE_INFINITY,
        badge: null,
      };
    }

    let coreTier = 2;
    if (target.primaryPinCount !== undefined && spec.coreCount === target.primaryPinCount) {
      coreTier = 0;
    } else if (target.secondaryPinCount !== undefined && spec.coreCount === target.secondaryPinCount) {
      coreTier = 1;
    }

    let shieldTier = 0;
    if (target.targetShielded !== undefined && spec.shielded !== target.targetShielded) {
      shieldTier = 1;
    }

    let coreDistance = 0;
    if (coreTier === 2) {
      const distPrimary = target.primaryPinCount !== undefined
        ? Math.abs(spec.coreCount - target.primaryPinCount)
        : Number.POSITIVE_INFINITY;
      const distSecondary = target.secondaryPinCount !== undefined
        ? Math.abs(spec.coreCount - target.secondaryPinCount)
        : Number.POSITIVE_INFINITY;
      coreDistance = Math.min(distPrimary, distSecondary);
    }

    const coreMatched = coreTier < 2 && (target.primaryPinCount !== undefined || target.secondaryPinCount !== undefined);
    const shieldMatched = target.targetShielded !== undefined && shieldTier === 0;

    let badge: WireMatchBadge | null = null;
    if (coreMatched && shieldMatched) {
      badge = {
        label: coreTier === 1 || target.shieldMixed ? '推荐匹配' : '完全匹配',
        tone: 'emerald',
      };
    } else if (coreMatched) {
      badge = { label: '芯数匹配', tone: 'blue' };
    } else if (shieldMatched) {
      badge = { label: '屏蔽一致', tone: 'slate' };
    }

    return {
      wire,
      index,
      coreTier,
      shieldTier,
      coreDistance,
      badge,
    };
  });

  scored.sort((a, b) => (
    a.coreTier - b.coreTier
    || a.shieldTier - b.shieldTier
    || a.coreDistance - b.coreDistance
    || a.index - b.index
  ));

  return scored.map(({ wire, badge }) => ({
    wire,
    match: { badge },
  }));
}

export function getWireConnectorMismatchHint(
  wire: CatalogWire | undefined,
  context?: WireRecommendationContext,
): string | null {
  if (!wire || wire.spec.kind !== 'jacketed') return null;
  const connA = context?.connectorA;
  if (!connA) return null;
  const connB = context?.connectorB;

  const pinA = Number.isInteger(connA.pinCount) && connA.pinCount > 0 ? connA.pinCount : undefined;
  const pinB = connB && Number.isInteger(connB.pinCount) && connB.pinCount > 0 ? connB.pinCount : undefined;

  let pinMismatch = false;
  if (pinA !== undefined) {
    if (pinB !== undefined && pinB !== pinA) {
      pinMismatch = wire.spec.coreCount !== pinA && wire.spec.coreCount !== pinB;
    } else {
      pinMismatch = wire.spec.coreCount !== pinA;
    }
  }

  let shieldMismatch = false;
  let uniformConnectorShield: boolean | undefined;
  if (typeof connA.shielded === 'boolean') {
    if (!connB) {
      uniformConnectorShield = connA.shielded;
      shieldMismatch = wire.spec.shielded !== connA.shielded;
    } else if (typeof connB.shielded === 'boolean' && connB.shielded === connA.shielded) {
      uniformConnectorShield = connA.shielded;
      shieldMismatch = wire.spec.shielded !== connA.shielded;
    }
  }

  if (!pinMismatch && !shieldMismatch) return null;

  const wireDesc = `${wire.spec.coreCount} 芯${wire.spec.shielded ? '屏蔽' : '非屏蔽'}`;
  const connectorParts: string[] = [];
  if (pinA !== undefined) {
    connectorParts.push(pinB !== undefined && pinB !== pinA ? `${pinA}/${pinB} 芯` : `${pinA} 芯`);
  }
  if (uniformConnectorShield !== undefined) {
    connectorParts.push(uniformConnectorShield ? '屏蔽' : '非屏蔽');
  }

  return `当前线材为 ${wireDesc}，与连接器（${connectorParts.join(' · ')}）规格不同，可按需点击“更换”调整。`;
}
