import { useEffect, useMemo, useState } from 'react';
import { Cable, Check, RotateCcw, Search, Sparkles, X } from 'lucide-react';
import { formatWireUlNumber } from '@/lib/canvasMaterials';
import {
  DEFAULT_WIRE_PICKER_FILTERS,
  deriveWireRecommendationTarget,
  filterPickerWires,
  getWirePickerOptions,
  hasActiveWirePickerFilters,
  rankPickerWires,
  type WireFeatureFilter,
  type WireJacketMaterialFilter,
  type WireMatchBadge,
  type WirePickerFilters,
  type WireShieldedFilter,
} from '@/components/autoQuote/wirePickerFilters';
import type { CatalogWire } from '@/types/catalog';
import type { Connector } from '@/types/harness';

interface WirePickerModalProps {
  isOpen: boolean;
  wires: CatalogWire[];
  selectedResourceId: string;
  connectorA?: Connector;
  connectorB?: Connector;
  onSelect: (wire: CatalogWire) => void;
  onClose: () => void;
}

const BADGE_TONE_CLASSES: Record<WireMatchBadge['tone'], string> = {
  emerald: 'bg-emerald-50 text-emerald-700 border border-emerald-200/80',
  blue: 'bg-blue-50 text-blue-700 border border-blue-200/80',
  slate: 'bg-slate-100 text-slate-600 border border-slate-200',
};

export function WirePickerModal({
  isOpen,
  wires,
  selectedResourceId,
  connectorA,
  connectorB,
  onSelect,
  onClose,
}: WirePickerModalProps) {
  const [filters, setFilters] = useState<WirePickerFilters>(DEFAULT_WIRE_PICKER_FILTERS);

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
    () => getWirePickerOptions(wires, { jacketMaterial: filters.jacketMaterial }),
    [wires, filters.jacketMaterial],
  );

  const recommendationTarget = useMemo(
    () => deriveWireRecommendationTarget({ connectorA, connectorB }),
    [connectorA, connectorB],
  );

  const filteredWires = useMemo(
    () => filterPickerWires(wires, filters),
    [wires, filters],
  );

  const rankedWires = useMemo(
    () => rankPickerWires(filteredWires, { connectorA, connectorB }),
    [filteredWires, connectorA, connectorB],
  );

  const handleJacketMaterialChange = (jacketMaterial: WireJacketMaterialFilter) => {
    setFilters((prev) => {
      const nextOptions = getWirePickerOptions(wires, { jacketMaterial });
      return {
        ...prev,
        jacketMaterial,
        coreCount: prev.coreCount !== 'all' && !nextOptions.coreCounts.includes(Number(prev.coreCount))
          ? 'all'
          : prev.coreCount,
        gauge: prev.gauge !== 'all' && !nextOptions.gauges.some((item) => item.key === prev.gauge)
          ? 'all'
          : prev.gauge,
      };
    });
  };

  const quickFilter = recommendationTarget?.quickFilter ?? null;
  const isQuickFilterActive = Boolean(
    quickFilter
    && filters.coreCount === quickFilter.coreCount
    && filters.shielded === quickFilter.shielded,
  );

  const handleToggleQuickFilter = () => {
    if (!quickFilter) return;
    setFilters((prev) => {
      if (prev.coreCount === quickFilter.coreCount && prev.shielded === quickFilter.shielded) {
        return {
          ...prev,
          coreCount: 'all',
          shielded: 'all',
        };
      }
      const needResetJacket = quickFilter.coreCount !== 'all'
        && !options.coreCounts.includes(Number(quickFilter.coreCount));
      return {
        ...prev,
        ...(needResetJacket ? { jacketMaterial: 'all' } : {}),
        coreCount: quickFilter.coreCount,
        shielded: quickFilter.shielded,
      };
    });
  };

  if (!isOpen) return null;

  const isFiltered = hasActiveWirePickerFilters(filters);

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
        aria-label="选择线材规格"
      >
        {/* 头部 */}
        <div className="flex items-center justify-between border-b border-slate-200 px-5 py-3.5 bg-slate-50/80">
          <div>
            <h2 className="text-base font-bold text-slate-900">选择线材规格</h2>
            <p className="text-xs text-slate-500 font-normal">从标准物料库中选择适合加工的工业线材</p>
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
                placeholder="搜索线材名称、型号、料号、芯数、AWG/mm²、屏蔽或标准..."
                className="w-full rounded-lg border border-slate-300 pl-9 pr-3 py-1.5 text-sm focus:border-blue-500 focus:ring-1 focus:ring-blue-500 outline-none"
              />
            </div>

            <div className="inline-flex rounded-lg border border-slate-200 bg-slate-50 p-0.5 text-xs">
              {([
                { value: 'all', label: '全部' },
                { value: 'PVC', label: 'PVC' },
                { value: 'PUR', label: 'PUR' },
                { value: 'TPU', label: 'TPU' },
              ] as const).map((item) => (
                <button
                  key={item.value}
                  type="button"
                  onClick={() => handleJacketMaterialChange(item.value)}
                  className={`cursor-pointer rounded-md px-2.5 py-1 font-medium transition ${
                    filters.jacketMaterial === item.value
                      ? 'bg-white text-blue-600 shadow-xs'
                      : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  {item.label}
                </button>
              ))}
            </div>
          </div>

          <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
            <select
              aria-label="按芯数筛选"
              value={filters.coreCount}
              onChange={(e) => setFilters((prev) => ({ ...prev, coreCount: e.target.value }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部芯数</option>
              {options.coreCounts.map((count) => (
                <option key={count} value={String(count)}>{count} 芯</option>
              ))}
            </select>

            <select
              aria-label="按屏蔽属性筛选"
              value={filters.shielded}
              onChange={(e) => setFilters((prev) => ({ ...prev, shielded: e.target.value as WireShieldedFilter }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部屏蔽</option>
              <option value="shielded">屏蔽</option>
              <option value="unshielded">非屏蔽</option>
            </select>

            <select
              aria-label="按线规筛选"
              value={filters.gauge}
              onChange={(e) => setFilters((prev) => ({ ...prev, gauge: e.target.value }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部线规</option>
              {options.gauges.map((gauge) => (
                <option key={gauge.key} value={gauge.key}>{gauge.label}</option>
              ))}
            </select>

            <select
              aria-label="按线缆特性筛选"
              value={filters.feature}
              onChange={(e) => setFilters((prev) => ({ ...prev, feature: e.target.value as WireFeatureFilter }))}
              className="h-8 rounded-md border border-slate-200 bg-white px-2 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
            >
              <option value="all">全部特性</option>
              <option value="drag-chain">拖链线</option>
              <option value="cat">工业网线 (CAT)</option>
              <option value="ul">UL 标准线</option>
              <option value="non-ul">非 UL 线</option>
            </select>
          </div>

          <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-slate-600 px-0.5">
            <div className="flex flex-wrap items-center gap-2">
              {recommendationTarget ? (
                <>
                  <span className="inline-flex items-center gap-1 text-slate-600">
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
                </>
              ) : (
                <span className="text-slate-400">可按外被材质、芯数、屏蔽与线规组合筛选</span>
              )}
            </div>

            <div className="flex items-center gap-3">
              {isFiltered && (
                <button
                  type="button"
                  onClick={() => setFilters(DEFAULT_WIRE_PICKER_FILTERS)}
                  className="inline-flex cursor-pointer items-center gap-1 text-blue-600 hover:text-blue-700 hover:underline font-medium"
                >
                  <RotateCcw className="h-3 w-3" />
                  <span>重置筛选</span>
                </button>
              )}
              <span className="text-slate-400">
                匹配 {rankedWires.length} / 共 {options.scopedCount} 款线材
              </span>
            </div>
          </div>
        </div>

        {/* 列表 */}
        <div className="flex-1 overflow-y-auto p-3 space-y-2 max-h-[52vh]">
          {rankedWires.length === 0 ? (
            <div className="py-12 text-center text-sm text-slate-400">
              <Cable className="mx-auto h-8 w-8 text-slate-300 mb-2" />
              未找到符合条件的线材物料
            </div>
          ) : (
            rankedWires.map(({ wire, match }) => {
              const selected = wire.resourceItemId === selectedResourceId;
              const s = wire.spec;
              const jacketColorLabel = s.kind === 'jacketed'
                ? (s.jacketColor === 'black' ? '黑色' : s.jacketColor === 'green' ? '绿色' : '')
                : '';
              const specSummary = s.kind === 'jacketed'
                ? [
                    s.cableStandard,
                    formatWireUlNumber(s.ulNumber),
                    s.jacketMaterial,
                    `${s.coreCount}芯`,
                    s.awg ? `${s.awg}AWG` : s.conductorAreaMm2 ? `${s.conductorAreaMm2}mm²` : '',
                    s.compositeSpec,
                    s.shielded ? '屏蔽' : '非屏蔽',
                    jacketColorLabel,
                    s.outerDiameterMm !== undefined ? `OD${s.outerDiameterMm}mm` : '',
                  ].filter(Boolean).join(' ')
                : `UL1007 电子线 ${s.awg}AWG ${s.color}`;

              return (
                <div
                  key={wire.resourceItemId}
                  onClick={() => {
                    onSelect(wire);
                    onClose();
                  }}
                  className={`flex items-center justify-between p-3 rounded-lg border cursor-pointer transition ${
                    selected
                      ? 'border-blue-500 bg-blue-50/70 shadow-xs'
                      : 'border-slate-200 hover:border-blue-300 hover:bg-slate-50'
                  }`}
                >
                  <div className="flex items-center gap-3 min-w-0">
                    {wire.image ? (
                      <img
                        src={wire.image}
                        alt={wire.name}
                        className="h-12 w-12 shrink-0 rounded-md border border-slate-200 bg-white object-contain p-1"
                      />
                    ) : (
                      <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-md bg-blue-50 text-blue-600">
                        <Cable className="h-6 w-6" />
                      </div>
                    )}
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span
                          title={wire.name}
                          className="text-sm font-semibold text-slate-800 truncate"
                        >
                          {wire.name}
                        </span>
                        {match?.badge && (
                          <span className={`rounded px-1.5 py-0.5 text-[10px] font-medium ${BADGE_TONE_CLASSES[match.badge.tone]}`}>
                            {match.badge.label}
                          </span>
                        )}
                        {s.kind === 'jacketed' && s.shielded && (
                          <span className="rounded bg-indigo-50 px-1.5 py-0.5 text-[10px] font-medium text-indigo-700">
                            屏蔽
                          </span>
                        )}
                        {s.dragChainCycles && (
                          <span className="rounded bg-sky-50 px-1.5 py-0.5 text-[10px] font-medium text-sky-700">
                            {s.dragChainCycles}
                          </span>
                        )}
                        {s.certificationNote && (
                          <span className="rounded bg-amber-50 px-1.5 py-0.5 text-[10px] font-medium text-amber-800">
                            {s.certificationNote}
                          </span>
                        )}
                      </div>
                      <p title={specSummary} className="mt-0.5 text-xs text-slate-500 truncate">
                        {specSummary}
                      </p>
                      {wire.model && (
                        <p className="text-[11px] text-slate-400 mt-0.5 font-mono">
                          型号: {wire.model}
                        </p>
                      )}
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
