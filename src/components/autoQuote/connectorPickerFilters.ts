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
