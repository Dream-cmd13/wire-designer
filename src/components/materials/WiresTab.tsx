import { useMemo, useRef, useState, type ReactNode } from 'react';
import { Search } from 'lucide-react';
import { useMaterialTabPage } from './useMaterialTabPage';
import { MaterialPagination } from '@/components/materials/MaterialPagination';
import { PriceUpdateInfo } from '@/components/materials/PriceUpdateInfo';
import {
  getWirePriceFromIndex,
  type MaterialPriceIndex,
} from '@/components/materials/materialPriceLookup';
import { formatWireUlNumber } from '@/lib/canvasMaterials';
import { formatMaterialPrice } from '@/lib/materialPriceEdit';
import type { QuoteMaterial } from '@/lib/quoteMaterials';
import type { CatalogWire } from '@/types/catalog';

interface WiresTabState {
  query: string;
  kind: string;
  awg: string;
  shielded: string;
  priceStatus: 'all' | 'priced' | 'unpriced';
  page: number;
  pageSize: number;
}

interface WiresTabProps {
  wires: CatalogWire[];
  priceIndex: MaterialPriceIndex;
  catalogStatus: string;
  catalogReady: boolean;
  isRefreshing: boolean;
  active: boolean;
  initialPage: number;
  initialPriceStatus: WiresTabState['priceStatus'];
  pricesReady: boolean;
  renderEditPriceButton: (resourceId: string, kind: QuoteMaterial['kind']) => ReactNode;
}

export function WiresTab({
  wires,
  priceIndex,
  catalogStatus,
  catalogReady,
  isRefreshing,
  active,
  initialPage,
  initialPriceStatus,
  pricesReady,
  renderEditPriceButton,
}: WiresTabProps) {
  const [state, setState] = useState<WiresTabState>(() => ({
    query: '',
    kind: 'all',
    awg: 'all',
    shielded: 'all',
    priceStatus: initialPriceStatus,
    page: initialPage,
    pageSize: 20,
  }));
  const {
    query: wireQuery,
    kind: wireKind,
    awg: wireAwg,
    shielded: wireShielded,
    priceStatus: wirePriceStatus,
    pageSize: wirePageSize,
  } = state;
  const wireTableRef = useRef<HTMLDivElement>(null);

  const wireAwgs = useMemo(() => {
    const set = new Set<number>();
    for (const w of wires) {
      if (w.spec.awg != null) set.add(w.spec.awg);
    }
    return Array.from(set).sort((a, b) => a - b);
  }, [wires]);

  const filteredWires = useMemo(() => {
    const q = wireQuery.trim().toLowerCase();
    return wires.filter((w) => {
      const s = w.spec;
      const price = getWirePriceFromIndex(priceIndex, w);
      const areaText = s.kind === 'jacketed' && s.conductorAreaMm2 != null ? `${s.conductorAreaMm2}` : '';
      const matchQ =
        !q ||
        w.name.toLowerCase().includes(q) ||
        w.id.toLowerCase().includes(q) ||
        (w.model?.toLowerCase().includes(q) ?? false) ||
        (w.description?.toLowerCase().includes(q) ?? false) ||
        (w.supplierNo ? w.supplierNo.toLowerCase().includes(q) : false) ||
        (s.ulNumber ? formatWireUlNumber(s.ulNumber).toLowerCase().includes(q) : false) ||
        (s.cableStandard ? s.cableStandard.toLowerCase().includes(q) : false) ||
        (s.conductorStructure ? s.conductorStructure.toLowerCase().includes(q) : false) ||
        (s.dragChainCycles ? s.dragChainCycles.toLowerCase().includes(q) : false) ||
        (s.certificationNote ? s.certificationNote.toLowerCase().includes(q) : false) ||
        (s.compositeSpec ? s.compositeSpec.toLowerCase().includes(q) : false) ||
        (s.referencePartNos?.some((partNo) => partNo.toLowerCase().includes(q)) ?? false) ||
        (areaText !== '' && (areaText.includes(q) || `${areaText}mm2`.includes(q) || `${areaText}mm²`.includes(q) || `${areaText}平方`.includes(q))) ||
        (price?.copperPriceRange ? price.copperPriceRange.toLowerCase().includes(q) : false) ||
        (price?.moqNote ? price.moqNote.toLowerCase().includes(q) : false) ||
        (price?.quoteDate ? price.quoteDate.toLowerCase().includes(q) : false) ||
        (s.awg != null &&
          (String(s.awg).includes(q) ||
            `${s.awg}awg`.includes(q) ||
            `${s.awg} awg`.includes(q)));

      const matchK =
        wireKind === 'all' ||
        (wireKind === 'electronic' && s.kind === 'electronic') ||
        (wireKind === 'jacketed' && s.kind === 'jacketed');

      const matchA = wireAwg === 'all' || s.awg === Number(wireAwg);

      const isShielded = s.kind === 'jacketed' && Boolean(s.shielded);
      const matchSh =
        wireShielded === 'all' ||
        (wireShielded === 'shielded' && isShielded) ||
        (wireShielded === 'unshielded' && !isShielded);

      if (!(matchQ && matchK && matchA && matchSh)) return false;
      if (wirePriceStatus === 'all') return true;
      const hasPrice = Boolean(price);
      return wirePriceStatus === 'priced' ? hasPrice : !hasPrice;
    });
  }, [wires, wireQuery, wireKind, wireAwg, wireShielded, wirePriceStatus, priceIndex]);

  const { page: safeWirePage, rows: paginatedWires } = useMaterialTabPage(
    filteredWires, state, setState,
    catalogReady && (wirePriceStatus === 'all' || pricesReady),
  );

  if (!active) return null;
  return (
    <div className="flex-1 min-h-0 flex flex-col gap-2.5 sm:gap-3">
      <section className="shrink-0 rounded-lg border border-slate-200 bg-white p-2.5 sm:p-3 shadow-xs">
        <div className="flex flex-wrap items-center gap-2">
          <label className="relative block min-w-[200px] flex-[2_1_220px]">
            <Search className="pointer-events-none absolute top-1/2 left-3 h-4 w-4 -translate-y-1/2 text-slate-400" />
            <input
              type="search"
              value={wireQuery}
              onChange={(e) => {
                setState((prev) => ({ ...prev, query: e.target.value, page: 1 }));
              }}
              placeholder="搜索线缆名称、型号、料号、UL/CAT标准、AWG/mm²、铜价区间"
              className="h-8.5 w-full rounded-md border border-slate-200 bg-white pr-3 pl-9 text-xs outline-none transition focus:border-blue-400 focus:ring-2 focus:ring-blue-100"
            />
          </label>

          <select
            value={wireKind}
            onChange={(e) => {
              setState((prev) => ({ ...prev, kind: e.target.value, page: 1 }));
            }}
            className="h-8.5 min-w-[112px] flex-1 rounded-md border border-slate-200 bg-white px-2.5 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
          >
            <option value="all">全部线种类型</option>
            <option value="electronic">电子线 (单芯)</option>
            <option value="jacketed">护套线 (多芯/屏蔽)</option>
          </select>

          <select
            value={wireAwg}
            onChange={(e) => {
              setState((prev) => ({ ...prev, awg: e.target.value, page: 1 }));
            }}
            className="h-8.5 min-w-[112px] flex-1 rounded-md border border-slate-200 bg-white px-2.5 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
          >
            <option value="all">全部 AWG 规格</option>
            {wireAwgs.map((awg) => (
              <option key={awg} value={awg}>
                {awg} AWG
              </option>
            ))}
          </select>

          <select
            value={wireShielded}
            onChange={(e) => {
              setState((prev) => ({ ...prev, shielded: e.target.value, page: 1 }));
            }}
            className="h-8.5 min-w-[108px] flex-1 rounded-md border border-slate-200 bg-white px-2.5 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
          >
            <option value="all">全部屏蔽状态</option>
            <option value="shielded">已屏蔽</option>
            <option value="unshielded">非屏蔽</option>
          </select>

          <select
            value={wirePriceStatus}
            onChange={(e) => {
              setState((prev) => ({
                ...prev,
                priceStatus: e.target.value as 'all' | 'priced' | 'unpriced',
                page: 1,
              }));
            }}
            className="h-8.5 min-w-[108px] flex-1 rounded-md border border-slate-200 bg-white px-2.5 text-xs text-slate-700 outline-none transition hover:border-slate-300 focus:border-blue-400"
          >
            <option value="all">全部价格状态</option>
            <option value="priced">已定价</option>
            <option value="unpriced">待定价</option>
          </select>

          {(wireQuery || wireKind !== 'all' || wireAwg !== 'all' || wireShielded !== 'all' || wirePriceStatus !== 'all') && (
            <button
              type="button"
              onClick={() => {
                setState((prev) => ({
                  ...prev,
                  query: '',
                  kind: 'all',
                  awg: 'all',
                  shielded: 'all',
                  priceStatus: 'all',
                  page: 1,
                }));
              }}
              className="h-8.5 shrink-0 cursor-pointer rounded-md border border-slate-200 bg-slate-50 px-2.5 text-xs font-medium text-slate-600 transition hover:bg-slate-100 hover:text-slate-900"
            >
              重置筛选
            </button>
          )}
        </div>
      </section>

      <section className="relative flex-1 min-h-0 flex flex-col rounded-lg border border-slate-200 bg-white shadow-xs overflow-hidden">
        {isRefreshing && (
          <div
            data-testid="wire-syncing-progress"
            className="absolute top-0 left-0 right-0 z-20 h-0.5 bg-blue-100 overflow-hidden"
          >
            <div className="h-full w-full bg-blue-600 animate-pulse" />
          </div>
        )}
        <div ref={wireTableRef} className="flex-1 min-h-0 overflow-auto">
          <table className="min-w-[1220px] w-full border-collapse text-left text-xs">
            <thead className="sticky top-0 z-10 bg-slate-50 uppercase text-slate-500 shadow-2xs">
              <tr>
                <th className="min-w-[210px] px-4 py-3 font-semibold">线缆名称与型号</th>
                <th className="w-[105px] min-w-[95px] px-4 py-3 font-semibold">线种 / 标准</th>
                <th className="w-[130px] min-w-[115px] px-4 py-3 font-semibold">线规 / 导体</th>
                <th className="w-[95px] min-w-[85px] px-4 py-3 font-semibold">芯数 / 屏蔽</th>
                <th className="w-[115px] min-w-[105px] px-4 py-3 font-semibold">绝缘与外径 OD</th>
                <th className="w-[110px] min-w-[100px] px-4 py-3 font-semibold">耐温与电气</th>
                <th className="w-[120px] min-w-[110px] px-4 py-3 font-semibold text-right">含税单价</th>
                <th className="w-[80px] min-w-[80px] px-4 py-3 font-semibold text-center">计价单位</th>
                <th className="min-w-[155px] px-4 py-3 font-semibold">铜价区间 / 报价 / MOQ</th>
                <th className="min-w-[150px] px-4 py-3 font-semibold">价格更新时间</th>
                <th className="min-w-[105px] px-4 py-3 font-semibold">价格更新人</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {paginatedWires.map((w) => {
                const price = getWirePriceFromIndex(priceIndex, w);
                const s = w.spec;
                const ulLabel = formatWireUlNumber(s.ulNumber);
                const standardLabels = [ulLabel, s.cableStandard].filter(Boolean);
                const jacketColorLabel = s.kind === 'jacketed'
                  ? (s.jacketColor === 'black' ? '黑色' : s.jacketColor === 'green' ? '绿色' : '')
                  : '';
                const hasQuoteMeta = Boolean(price?.copperPriceRange || price?.quoteDate || price?.moqNote);
                return (
                  <tr key={w.id} className="hover:bg-slate-50 transition-colors">
                    <td className="px-4 py-3">
                      <p className="font-semibold text-slate-900">{w.name}</p>
                      <p className="mt-0.5 font-mono text-[11px] text-blue-600">
                        {w.model || w.id}
                      </p>
                      {s.referencePartNos && s.referencePartNos.length > 0 && (
                        <p className="mt-0.5 font-mono text-[11px] text-slate-500">
                          料号: {s.referencePartNos.join(' / ')}
                        </p>
                      )}
                      {w.supplierNo && (
                        <p className="text-[11px] text-slate-400">
                          {w.supplierNo}
                        </p>
                      )}
                      {(s.dragChainCycles || s.certificationNote) && (
                        <div className="mt-1 flex flex-wrap gap-1">
                          {s.dragChainCycles && (
                            <span className="inline-flex items-center rounded border border-sky-200 bg-sky-50 px-1.5 py-0.5 text-[10px] font-medium text-sky-700">
                              {s.dragChainCycles}
                            </span>
                          )}
                          {s.certificationNote && (
                            <span className="inline-flex items-center rounded border border-amber-200 bg-amber-50 px-1.5 py-0.5 text-[10px] font-medium text-amber-800">
                              {s.certificationNote}
                            </span>
                          )}
                        </div>
                      )}
                    </td>
                    <td className="px-4 py-3 text-slate-600">
                      <p className="font-medium text-slate-800">
                        {s.kind === 'electronic' ? '电子线' : '护套线'}
                      </p>
                      <p className="text-[11px] text-slate-400">
                        {standardLabels.length > 0 ? standardLabels.join(' · ') : '-'}
                      </p>
                    </td>
                    <td className="px-4 py-3 text-slate-600">
                      {s.awg != null ? (
                        <>
                          <span className="rounded bg-slate-100 px-2 py-0.5 text-xs font-semibold text-slate-700">
                            {s.awg} AWG
                          </span>
                          {s.kind === 'jacketed' && s.conductorAreaMm2 != null && (
                            <span className="ml-1 text-[11px] text-slate-500">
                              {s.conductorAreaMm2} mm²
                            </span>
                          )}
                        </>
                      ) : s.kind === 'jacketed' && s.conductorAreaMm2 != null ? (
                        <span className="rounded bg-slate-100 px-2 py-0.5 text-xs font-semibold text-slate-700">
                          {s.conductorAreaMm2} mm²
                        </span>
                      ) : (
                        <span className="rounded bg-slate-100 px-2 py-0.5 text-xs font-semibold text-slate-700">-</span>
                      )}
                      {s.compositeSpec && (
                        <p className="mt-1 text-[11px] font-medium text-slate-600">{s.compositeSpec}</p>
                      )}
                      {(s.conductorStructure || s.conductorMaterial) && (
                        <p className="mt-1 text-[11px] text-slate-400">
                          {[s.conductorMaterial, s.conductorStructure].filter(Boolean).join(' · ')}
                        </p>
                      )}
                    </td>
                    <td className="px-4 py-3 text-slate-600">
                      <p className="font-medium">
                        {s.kind === 'jacketed' ? `${s.coreCount} 芯` : '单芯'}
                      </p>
                      <p className="text-[11px] text-slate-400">
                        {s.kind === 'jacketed'
                          ? `${s.shielded ? '屏蔽' : '非屏蔽'}${s.shieldCoverageDescription ? ` (${s.shieldCoverageDescription})` : ''}`
                          : '无屏蔽'}
                      </p>
                    </td>
                    <td className="px-4 py-3 text-slate-600">
                      <p className="font-medium">
                        {s.outerDiameterMm != null
                          ? `OD ${s.outerDiameterMm}mm`
                          : s.insulationDiameterMm != null
                            ? `OD ${s.insulationDiameterMm}mm`
                            : '-'}
                      </p>
                      <p className="text-[11px] text-slate-400">
                        {s.kind === 'jacketed'
                          ? [s.jacketMaterial, jacketColorLabel].filter(Boolean).join(' · ') || '-'
                          : s.insulationMaterial || '-'}
                      </p>
                    </td>
                    <td className="px-4 py-3 text-slate-600">
                      <p>
                        {s.ratedVoltageV ? `${s.ratedVoltageV}V` : ''}
                        {s.temperatureRangeC
                          ? ` · ${s.temperatureRangeC.min ?? ''}~${s.temperatureRangeC.max ?? ''}℃`
                          : ''}
                        {!s.ratedVoltageV && !s.temperatureRangeC ? '-' : ''}
                      </p>
                      <p className="text-[11px] text-slate-400">
                        {s.flameTest || s.ingressProtection || '-'}
                      </p>
                    </td>
                    <td className="w-[120px] min-w-[110px] px-4 py-3 text-right">
                      {price ? (
                        <span className="inline-block whitespace-nowrap rounded-md border border-emerald-200/90 bg-emerald-50/90 px-2.5 py-0.5 text-xs font-bold tabular-nums text-emerald-700 shadow-2xs">
                          ¥ {formatMaterialPrice(price.taxIncludedPrice)}
                        </span>
                      ) : (
                        <span className="inline-block px-2 py-0.5 text-xs text-slate-400">
                          待定价
                        </span>
                      )}
                      {renderEditPriceButton(w.resourceItemId || w.id, 'wire')}
                    </td>
                    <td className="w-[80px] min-w-[80px] px-4 py-3 text-center text-slate-500 whitespace-nowrap">
                      {price?.unit ?? '元/米'}
                    </td>
                    <td className="px-4 py-3 text-slate-600 whitespace-nowrap">
                      {hasQuoteMeta ? (
                        <div className="space-y-0.5 text-[11px]">
                          {price?.copperPriceRange && (
                            <p className="font-medium text-slate-700 tabular-nums">铜价 {price.copperPriceRange}</p>
                          )}
                          {(price?.quoteDate || price?.moqNote) && (
                            <p className="text-slate-500">
                              {[price?.quoteDate, price?.moqNote].filter(Boolean).join(' · ')}
                            </p>
                          )}
                        </div>
                      ) : (
                        <span className="text-slate-400">-</span>
                      )}
                    </td>
                    <td className="px-4 py-3 whitespace-nowrap"><PriceUpdateInfo price={price} field="time" /></td>
                    <td className="px-4 py-3"><PriceUpdateInfo price={price} field="user" /></td>
                  </tr>
                );
              })}
            </tbody>
          </table>

          {catalogStatus === 'loading' && wires.length === 0 && (
            <div className="py-14 text-center text-sm text-slate-500">
              正在加载线缆物料...
            </div>
          )}

          {filteredWires.length === 0 && (catalogStatus !== 'loading' || wires.length > 0) && (
            <div className="py-14 text-center text-sm text-slate-500">
              未找到匹配的线缆规格。
            </div>
          )}
        </div>

        <MaterialPagination
          currentPage={safeWirePage}
          pageSize={wirePageSize}
          totalCount={filteredWires.length}
          onPageChange={(page) => setState((prev) => ({ ...prev, page }))}
          onPageSizeChange={(pageSize) => setState((prev) => ({ ...prev, pageSize, page: 1 }))}
          scrollContainerRef={wireTableRef}
        />
      </section>
    </div>
  );
}
