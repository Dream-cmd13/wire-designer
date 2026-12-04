import { useEffect, useMemo, useState } from 'react';
import { Check, Filter, RotateCcw, Search, Sparkles, X } from 'lucide-react';
import { isSupportedConnector } from '@/lib/autoQuote';
import {
  DEFAULT_CONNECTOR_PICKER_FILTERS,
  deriveConnectorRecommendationTarget,
  filterPickerConnectors,
  getConnectorPickerOptions,
  hasActivePickerFilters,
  rankPickerConnectors,
  type ConnectorMatchBadge,
  type ConnectorPickerFilters,
} from '@/components/autoQuote/connectorPickerFilters';
import type { Connector } from '@/types/harness';

const CONNECTOR_GENDER_LABELS: Record<Connector['type'], string> = {
  male: '公头',
  female: '母头',
  receptacle: '插座',
};

// 母头不用琥珀色，避免与“非 M8/M12 需核价”提示混淆。
const CONNECTOR_GENDER_TILE_CLASSES: Record<Connector['type'], string> = {
  male: 'bg-blue-50 text-blue-700',
  female: 'bg-orange-50 text-orange-700',
  receptacle: 'bg-slate-100 text-slate-600',
};

/** 列表左侧标识：芯数是同系列物料间最主要的区分项，系列名已在标题中展示。 */
function connectorPinLabel(connector: Connector): string {
  return Number.isInteger(connector.pinCount) && connector.pinCount > 0 ? `${connector.pinCount}P` : '—';
}

interface ConnectorPickerModalProps {
  isOpen: boolean;
  title: string;
  connectors: Connector[];
  selectedId: string;
  referenceConnector?: Connector;
  onSelect: (connector: Connector) => void;
  onClose: () => void;
}

const BADGE_TONE_CLASSES: Record<ConnectorMatchBadge['tone'], string> = {
  emerald: 'bg-emerald-50 text-emerald-700 border border-emerald-200/80',
  blue: 'bg-blue-50 text-blue-700 border border-blue-200/80',
  slate: 'bg-slate-100 text-slate-600 border border-slate-200',
};

export function ConnectorPickerModal({
  isOpen,
  title,
  connectors,
  selectedId,
  referenceConnector,
  onSelect,
  onClose,
}: ConnectorPickerModalProps) {
  const [filters, setFilters] = useState<ConnectorPickerFilters>(DEFAULT_CONNECTOR_PICKER_FILTERS);

  useEffect(() => {
    if (!isOpen) return;
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        onClose();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, onClose]);

  const options = useMemo(
    () => getConnectorPickerOptions(connectors, {
      onlySupported: filters.onlySupported,
      family: filters.family,
    }),
    [connectors, filters.onlySupported, filters.family],
  );

  const recommendationTarget = useMemo(
    () => deriveConnectorRecommendationTarget(referenceConnector),
    [referenceConnector],
  );

  const filteredConnectors = useMemo(
    () => filterPickerConnectors(connectors, filters),
    [connectors, filters],
  );

  const rankedConnectors = useMemo(
    () => rankPickerConnectors(filteredConnectors, referenceConnector),
    [filteredConnectors, referenceConnector],
  );

  const handleScopeChange = (patch: Partial<Pick<ConnectorPickerFilters, 'onlySupported' | 'family'>>) => {
    setFilters((prev) => {
      const nextScope = {
        onlySupported: patch.onlySupported ?? prev.onlySupported,
        family: patch.family ?? prev.family,
      };
      const nextOptions = getConnectorPickerOptions(connectors, nextScope);
      return {
        ...prev,
        ...patch,
        series: prev.series !== 'all' && !nextOptions.seriesList.includes(prev.series) ? 'all' : prev.series,
        pinCount: prev.pinCount !== 'all' && !nextOptions.pinCounts.includes(Number(prev.pinCount)) ? 'all' : prev.pinCount,
        supplierNo: prev.supplierNo !== 'all' && !nextOptions.supplierNos.includes(prev.supplierNo) ? 'all' : prev.supplierNo,
        type: prev.type === 'receptacle' && !nextOptions.hasReceptacle ? 'all' : prev.type,
      };
    });
  };

  const quickFilter = recommendationTarget?.quickFilter ?? null;
  const isQuickFilterActive = Boolean(
    quickFilter
    && filters.family === quickFilter.family
    && filters.series === quickFilter.series
    && filters.pinCount === quickFilter.pinCount
    && filters.shielded === quickFilter.shielded,
  );

  const handleToggleQuickFilter = () => {
    if (!quickFilter) return;
    setFilters((prev) => {
      if (
        prev.family === quickFilter.family
        && prev.series === quickFilter.series
        && prev.pinCount === quickFilter.pinCount
        && prev.shielded === quickFilter.shielded
      ) {
        return {
          ...prev,
          family: 'all',
          series: 'all',
          pinCount: 'all',
          shielded: 'all',
        };
      }
      const nextOptions = getConnectorPickerOptions(connectors, {
        onlySupported: prev.onlySupported,
        family: quickFilter.family,
      });
      return {
        ...prev,
        family: quickFilter.family,
        series: quickFilter.series !== 'all' && nextOptions.seriesList.includes(quickFilter.series)
          ? quickFilter.series
          : 'all',
        pinCount: quickFilter.pinCount !== 'all' && nextOptions.pinCounts.includes(Number(quickFilter.pinCount))
          ? quickFilter.pinCount
          : 'all',
        shielded: quickFilter.shielded,
        supplierNo: prev.supplierNo !== 'all' && !nextOptions.supplierNos.includes(prev.supplierNo)
          ? 'all'
          : prev.supplierNo,
        type: prev.type === 'receptacle' && !nextOptions.hasReceptacle ? 'all' : prev.type,
      };
    });
  };

  if (!isOpen) return null;

  const isFiltered = hasActivePickerFilters(filters);

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-xs animate-in fade-in duration-150"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div
        className="relative flex max-h-[85vh] w-full max-w-3xl flex-col rounded-xl bg-white shadow-2xl border border-slate-200 overflow-hidden"
        role="dialog"
        aria-modal="true"
        aria-label={title}
      >
        {/* 头部 */}
        <div className="flex items-center justify-between border-b border-slate-200 px-5 py-3.5 bg-slate-50/80">
          <div>
            <h2 className="text-base font-bold text-slate-900">{title}</h2>
            <p className="text-xs text-slate-500 font-normal">首版自动报价公式支持 M8 与 M12 工业连接器</p>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="cursor-pointer rounded-md p-1.5 text-slate-400 hover:bg-slate-200 hover:text-slate-700 transition"
            aria-label="关闭"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* 搜索与多维筛选栏 */}
        <div className="border-b border-slate-100 p-3 bg-white space-y-2.5">
          <div className="flex flex-wrap items-center gap-2">
            <div className="relative flex-1 min-w-[220px]">
              <Search className="absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
              <input
                type="search"
                autoFocus
                value={filters.keyword}
                onChange={(e) => setFilters((prev) => ({ ...prev, keyword: e.target.value }))}
                placeholder="搜索连接器名称、料号、产品编号、编码或供应商..."
                className="w-full rounded-lg border border-slate-300 pl-9 pr-3 py-1.5 text-sm focus:border-blue-500 focus:ring-1 focus:ring-blue-500 outline-none"
              />
            </div>

            <div className="inline-flex rounded-lg border border-slate-200 bg-slate-50 p-0.5 text-xs">
              {([
                { value: 'all', label: '全部' },
                { value: 'M12', label: 'M12' },
                { value: 'M8', label: 'M8' },
              ] as const).map((item) => (
                <button
                  key={item.value}
                  type="button"
                  onClick={() => handleScopeChange({ family: item.value })}
                  className={`cursor-pointer rounded-md px-2.5 py-1 font-medium transition ${
                    filters.family === item.value
                      ? 'bg-white text-blue-600 shadow-xs'
                      : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  {item.label}
                </button>
              ))}
            </div>
          </div>

          <div className="grid grid-cols-2 sm:grid-cols-5 gap-2">
            <select
              aria-label="按编码系列筛选"
              value={filters.series}
              onChange={(e) => setFilters((prev) => ({ ...prev, series: e.target.value }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部编码系列</option>
              {options.seriesList.map((s) => (
                <option key={s} value={s}>{s}</option>
              ))}
            </select>

            <select
              aria-label="按公母头筛选"
              value={filters.type}
              onChange={(e) => setFilters((prev) => ({ ...prev, type: e.target.value as ConnectorPickerFilters['type'] }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部公母头</option>
              <option value="male">公头</option>
              <option value="female">母头</option>
              {options.hasReceptacle && <option value="receptacle">插座</option>}
            </select>

            <select
              aria-label="按芯数筛选"
              value={filters.pinCount}
              onChange={(e) => setFilters((prev) => ({ ...prev, pinCount: e.target.value }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部芯数</option>
              {options.pinCounts.map((pin) => (
                <option key={pin} value={pin}>{pin} Pin</option>
              ))}
            </select>

            <select
              aria-label="按屏蔽属性筛选"
              value={filters.shielded}
              onChange={(e) => setFilters((prev) => ({ ...prev, shielded: e.target.value as ConnectorPickerFilters['shielded'] }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部屏蔽</option>
              <option value="shielded">屏蔽</option>
              <option value="unshielded">非屏蔽</option>
            </select>

            <select
              aria-label="按供应商筛选"
              value={filters.supplierNo}
              onChange={(e) => setFilters((prev) => ({ ...prev, supplierNo: e.target.value }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400 col-span-2 sm:col-span-1"
            >
              <option value="all">全部供应商</option>
              {options.supplierNos.map((sup) => (
                <option key={sup} value={sup}>{sup}</option>
              ))}
            </select>
          </div>

          <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-slate-600 px-0.5">
            <label className="flex items-center gap-1.5 cursor-pointer">
              <input
                type="checkbox"
                checked={filters.onlySupported}
                onChange={(e) => handleScopeChange({ onlySupported: e.target.checked })}
                className="rounded border-slate-300 text-blue-600 focus:ring-blue-500"
              />
              <span className="font-medium">仅显示公式支持的 M8 / M12 系列</span>
            </label>

            <div className="flex items-center gap-3">
              {isFiltered && (
                <button
                  type="button"
                  onClick={() => setFilters(DEFAULT_CONNECTOR_PICKER_FILTERS)}
                  className="inline-flex cursor-pointer items-center gap-1 text-blue-600 hover:text-blue-700 hover:underline font-medium"
                >
                  <RotateCcw className="h-3 w-3" />
                  <span>重置筛选</span>
                </button>
              )}
              <span className="text-slate-400">
                匹配 {rankedConnectors.length} / 共 {options.scopedCount} 个候选物料
              </span>
            </div>
          </div>

          {recommendationTarget && (
            <div className="flex flex-wrap items-center gap-2 text-xs text-slate-600 px-0.5 pt-0.5">
              <span className="inline-flex items-center gap-1">
                <Sparkles className="h-3.5 w-3.5 text-blue-600 shrink-0" />
                <span>已按{recommendationTarget.label}优先排序</span>
              </span>
              {quickFilter && (
                <button
                  type="button"
                  onClick={handleToggleQuickFilter}
                  className={`cursor-pointer rounded-md border px-2 py-0.5 text-[11px] font-medium transition ${
                    isQuickFilterActive
                      ? 'border-blue-600 bg-blue-50 text-blue-700'
                      : 'border-slate-200 bg-slate-50 text-slate-700 hover:border-blue-300 hover:text-blue-600'
                  }`}
                >
                  {quickFilter.label}
                </button>
              )}
            </div>
          )}
        </div>

        {/* 物料列表 */}
        <div className="flex-1 overflow-y-auto p-3 space-y-2 max-h-[52vh]">
          {rankedConnectors.length === 0 ? (
            <div className="py-12 text-center text-sm text-slate-400">
              <Filter className="mx-auto h-8 w-8 text-slate-300 mb-2" />
              未找到符合条件的连接器物料
            </div>
          ) : (
            rankedConnectors.map(({ connector, match }) => {
              const selected = connector.id === selectedId;
              const supported = isSupportedConnector(connector);
              return (
                <div
                  key={connector.id}
                  onClick={() => {
                    onSelect(connector);
                    onClose();
                  }}
                  className={`flex items-center justify-between p-3 rounded-lg border cursor-pointer transition ${
                    selected
                      ? 'border-blue-500 bg-blue-50/70 shadow-xs'
                      : 'border-slate-200 hover:border-blue-300 hover:bg-slate-50'
                  }`}
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <div
                      aria-hidden="true"
                      data-testid="connector-pin-tile"
                      className={`flex h-12 w-12 shrink-0 flex-col items-center justify-center rounded-md ${CONNECTOR_GENDER_TILE_CLASSES[connector.type] ?? CONNECTOR_GENDER_TILE_CLASSES.receptacle}`}
                    >
                      <span className="text-base font-bold leading-none">{connectorPinLabel(connector)}</span>
                      <span className="mt-1 text-[10px] font-medium leading-none">
                        {CONNECTOR_GENDER_LABELS[connector.type] ?? CONNECTOR_GENDER_LABELS.receptacle}
                      </span>
                    </div>
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span
                          title={connector.name}
                          className="text-sm font-semibold text-slate-800 truncate"
                        >
                          {connector.name}
                        </span>
                        {match?.badge && (
                          <span className={`shrink-0 rounded px-1.5 py-0.5 text-[10px] font-medium ${BADGE_TONE_CLASSES[match.badge.tone]}`}>
                            {match.badge.label}
                          </span>
                        )}
                        {supported ? (
                          <span className="shrink-0 rounded bg-emerald-50 px-1.5 py-0.5 text-[10px] font-medium text-emerald-700">
                            支持在线报价
                          </span>
                        ) : (
                          <span className="shrink-0 rounded bg-amber-50 px-1.5 py-0.5 text-[10px] font-medium text-amber-700">
                            非 M8/M12 需核价
                          </span>
                        )}
                      </div>
                      <div className="mt-0.5 text-xs text-slate-500 flex flex-wrap gap-x-2">
                        <span className="font-mono text-slate-700">{connector.model || connector.id}</span>
                        {connector.series && (
                          <>
                            <span>·</span>
                            <span>{connector.series}</span>
                          </>
                        )}
                        <span>·</span>
                        <span>{connector.pinCount} Pin</span>
                        <span>·</span>
                        <span>{connector.shielded === undefined ? '屏蔽属性未维护' : connector.shielded ? '屏蔽' : '非屏蔽'}</span>
                        <span>·</span>
                        <span>{CONNECTOR_GENDER_LABELS[connector.type] ?? CONNECTOR_GENDER_LABELS.receptacle}</span>
                        {connector.supplierNo && (
                          <>
                            <span>·</span>
                            <span>{connector.supplierNo}</span>
                          </>
                        )}
                      </div>
                    </div>
                  </div>

                  <div className="shrink-0 pl-3">
                    {selected ? (
                      <div className="flex h-6 w-6 items-center justify-center rounded-full bg-blue-600 text-white">
                        <Check className="h-4 w-4" />
                      </div>
                    ) : (
                      <button
                        type="button"
                        className="text-xs text-blue-600 font-medium hover:underline"
                      >
                        选择
                      </button>
                    )}
                  </div>
                </div>
              );
            })
          )}
        </div>

        {/* 底部 */}
        <div className="flex justify-end border-t border-slate-200 bg-slate-50 px-4 py-2.5">
          <button
            type="button"
            onClick={onClose}
            className="cursor-pointer rounded-lg border border-slate-300 bg-white px-4 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50"
          >
            关闭
          </button>
        </div>
      </div>
    </div>
  );
}
