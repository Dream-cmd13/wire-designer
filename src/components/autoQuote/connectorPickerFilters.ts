import { isSupportedConnector } from '@/lib/autoQuote';
import type { Connector } from '@/types/harness';

export type ConnectorFamilyFilter = 'all' | 'M12' | 'M8';

export interface ConnectorPickerFilters {
  keyword: string;
  onlySupported: boolean;
  family: ConnectorFamilyFilter;
  series: string;
  type: 'all' | Connector['type'];
  pinCount: string;
  shielded: 'all' | 'shielded' | 'unshielded';
  supplierNo: string;
}

export const DEFAULT_CONNECTOR_PICKER_FILTERS: ConnectorPickerFilters = {
  keyword: '',
  onlySupported: true,
  family: 'all',
  series: 'all',
  type: 'all',
  pinCount: 'all',
  shielded: 'all',
  supplierNo: 'all',
};

export function getConnectorFamily(connector: Connector): 'M12' | 'M8' | null {
  const target = connector.series || connector.name;
  if (/\bM12(?!\d)/i.test(target)) return 'M12';
  if (/\bM8(?!\d)/i.test(target)) return 'M8';
  return null;
}

export function getConnectorPickerOptions(
  connectors: Connector[],
  scope: Pick<ConnectorPickerFilters, 'onlySupported' | 'family'>,
) {
  let scoped = scope.onlySupported ? connectors.filter(isSupportedConnector) : connectors;
  if (scope.family !== 'all') {
    scoped = scoped.filter((c) => getConnectorFamily(c) === scope.family);
  }
  const seriesList = Array.from(
    new Set(scoped.map((c) => c.series).filter((v): v is string => Boolean(v))),
  ).sort();
  const pinCounts = Array.from(new Set(scoped.map((c) => c.pinCount))).sort((a, b) => a - b);
  const supplierNos = Array.from(
    new Set(scoped.map((c) => c.supplierNo || '未配置供应商')),
  ).sort();
  const hasReceptacle = scoped.some((c) => c.type === 'receptacle');
  return { scopedCount: scoped.length, seriesList, pinCounts, supplierNos, hasReceptacle };
}

export function filterPickerConnectors(
  connectors: Connector[],
  filters: ConnectorPickerFilters,
): Connector[] {
  const q = filters.keyword.trim().toLowerCase();
  return connectors.filter((c) => {
    if (filters.onlySupported && !isSupportedConnector(c)) return false;
    if (filters.family !== 'all' && getConnectorFamily(c) !== filters.family) return false;
    if (filters.series !== 'all' && c.series !== filters.series) return false;
    if (filters.type !== 'all' && c.type !== filters.type) return false;
    if (filters.pinCount !== 'all' && c.pinCount !== Number(filters.pinCount)) return false;
    if (filters.shielded === 'shielded' && c.shielded !== true) return false;
    if (filters.shielded === 'unshielded' && c.shielded !== false) return false;
    if (filters.supplierNo !== 'all' && (c.supplierNo || '未配置供应商') !== filters.supplierNo) {
      return false;
    }
    if (!q) return true;
    return (
      c.name.toLowerCase().includes(q)
      || c.id.toLowerCase().includes(q)
      || (c.model?.toLowerCase().includes(q) ?? false)
      || (c.series?.toLowerCase().includes(q) ?? false)
      || (c.supplierNo?.toLowerCase().includes(q) ?? false)
      || (c.description?.toLowerCase().includes(q) ?? false)
    );
  });
}

export function hasActivePickerFilters(filters: ConnectorPickerFilters): boolean {
  return (
    filters.keyword !== ''
    || !filters.onlySupported
    || filters.family !== 'all'
    || filters.series !== 'all'
    || filters.type !== 'all'
    || filters.pinCount !== 'all'
    || filters.shielded !== 'all'
    || filters.supplierNo !== 'all'
  );
}

export interface ConnectorRecommendationQuickFilter {
  label: string;
  family: ConnectorFamilyFilter;
  series: string;
  pinCount: string;
  shielded: ConnectorPickerFilters['shielded'];
}

export interface ConnectorRecommendationTarget {
  label: string;
  quickFilter: ConnectorRecommendationQuickFilter | null;
}

export interface ConnectorMatchBadge {
  label: string;
  tone: 'emerald' | 'blue' | 'slate';
}

export interface RankedPickerConnector {
  connector: Connector;
  match: { badge: ConnectorMatchBadge | null } | null;
}

export function deriveConnectorRecommendationTarget(
  referenceConnector?: Connector,
): ConnectorRecommendationTarget | null {
  if (!referenceConnector) return null;

  const family = getConnectorFamily(referenceConnector);
  const seriesLabel = referenceConnector.series || family || '';
  const pinLabel = Number.isInteger(referenceConnector.pinCount) && referenceConnector.pinCount > 0
    ? `${referenceConnector.pinCount}P`
    : '';
  const shieldLabel = typeof referenceConnector.shielded === 'boolean'
    ? (referenceConnector.shielded ? '屏蔽' : '非屏蔽')
    : '';

  const summaryParts = [seriesLabel, pinLabel, shieldLabel].filter(Boolean);
  if (summaryParts.length === 0) return null;

  const quickParts = [seriesLabel, pinLabel, shieldLabel].filter(Boolean);
  const quickFilter: ConnectorRecommendationQuickFilter | null = quickParts.length > 0
    ? {
        label: `仅看 ${quickParts.join(' ')}`,
        family: family ?? 'all',
        series: referenceConnector.series || 'all',
        pinCount: pinLabel ? String(referenceConnector.pinCount) : 'all',
        shielded: typeof referenceConnector.shielded === 'boolean'
          ? (referenceConnector.shielded ? 'shielded' : 'unshielded')
          : 'all',
      }
    : null;

  return {
    label: `A端（${summaryParts.join(' · ')}）`,
    quickFilter,
  };
}

export function rankPickerConnectors(
  connectors: Connector[],
  referenceConnector?: Connector,
): RankedPickerConnector[] {
  if (!referenceConnector) {
    return connectors.map((connector) => ({ connector, match: null }));
  }

  const refFamily = getConnectorFamily(referenceConnector);
  const preferredType: Connector['type'] | null = referenceConnector.type === 'male'
    ? 'female'
    : referenceConnector.type === 'female'
      ? 'male'
      : null;

  const scored = connectors.map((connector, index) => {
    const pinTier = connector.pinCount === referenceConnector.pinCount ? 0 : 1;
    const seriesTier = referenceConnector.series && connector.series === referenceConnector.series
      ? 0
      : refFamily && getConnectorFamily(connector) === refFamily
        ? 1
        : 2;
    const shieldTier = typeof referenceConnector.shielded === 'boolean'
      ? (connector.shielded === referenceConnector.shielded ? 0 : 1)
      : 0;
    const genderTier = !preferredType
      ? 0
      : connector.type === preferredType
        ? 0
        : connector.type === referenceConnector.type
          ? 1
          : 2;
    const pinDistance = Math.abs(connector.pinCount - referenceConnector.pinCount);

    let badge: ConnectorMatchBadge | null = null;
    if (pinTier === 0 && seriesTier === 0 && shieldTier === 0) {
      badge = preferredType && genderTier === 0
        ? { label: '对插推荐', tone: 'emerald' }
        : { label: '同规格匹配', tone: 'emerald' };
    } else if (pinTier === 0 && seriesTier === 0) {
      badge = { label: '同编码同芯', tone: 'blue' };
    } else if (pinTier === 0) {
      badge = { label: `${referenceConnector.pinCount}芯匹配`, tone: 'blue' };
    } else if (seriesTier === 0) {
      badge = { label: '同系列', tone: 'slate' };
    }

    return {
      connector,
      index,
      pinTier,
      seriesTier,
      shieldTier,
      genderTier,
      pinDistance,
      badge,
    };
  });

  scored.sort((a, b) => (
    a.pinTier - b.pinTier
    || a.seriesTier - b.seriesTier
    || a.shieldTier - b.shieldTier
    || a.genderTier - b.genderTier
    || a.pinDistance - b.pinDistance
    || a.index - b.index
  ));

  return scored.map(({ connector, badge }) => ({
    connector,
    match: { badge },
  }));
}
