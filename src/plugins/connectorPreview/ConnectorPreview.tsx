import { useDeferredValue, useEffect, useMemo, useRef, useState } from 'react';
import {
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  ChevronUp,
  FileCheck2,
  Globe,
  RotateCcw,
  Search,
  SlidersHorizontal,
  Store,
  X,
} from 'lucide-react';
import { PageHeaderActions } from '@/components/layout/PageHeaderActions';
import { ConnectorDetailPane } from './ConnectorDetailPane';
import {
  formatCount,
  formatFacetValue,
  formatShopPrice,
  formatWebsitePrice,
  getCachedShopSnapshot,
  getCachedWebsiteSnapshot,
  getShopFacetValues,
  getWebsiteFacetValues,
  loadShopSnapshot,
  loadWebsiteSnapshot,
  SHOP_ALL_CATEGORY,
  SHOP_PRIMARY_FACETS,
  SHOP_SECONDARY_FACETS,
  SNAPSHOT_DATE,
  WEBSITE_GROUP_FACETS,
  WEBSITE_GROUPS,
  WEBSITE_SECONDARY_FACETS,
  type ShopPriceMode,
  type ShopRow,
  type ShopSnapshot,
  type Source,
  type WebsiteRow,
  type WebsiteSnapshot,
} from './snapshotData';

const PAGE_SIZE_OPTIONS = [15, 20, 50] as const;

const SOURCES: Record<Source, { label: string; icon: typeof Globe }> = {
  website: { label: '官网选型', icon: Globe },
  shop: { label: '商城选型', icon: Store },
};

function SnapshotStatusView({
  failed,
  loadingText,
  onRetry,
}: {
  failed: boolean;
  loadingText: string;
  onRetry: () => void;
}) {
  if (failed) {
    return (
      <div
        role="alert"
        className="flex h-full min-h-60 flex-col items-center justify-center gap-3 p-6 text-center"
      >
        <p className="text-sm font-medium text-red-700">选型快照未能加载，请刷新页面或重试。</p>
        <button
          type="button"
          onClick={onRetry}
          className="cursor-pointer rounded-md border border-slate-200 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 shadow-2xs transition hover:bg-slate-50"
        >
          重新加载
        </button>
      </div>
    );
  }

  return (
    <div role="status" className="flex h-full min-h-60 items-center justify-center p-6">
      <div className="flex items-center gap-2.5 rounded-lg border border-slate-200 bg-white px-4 py-2.5 text-sm text-slate-600 shadow-2xs">
        <span className="h-4 w-4 animate-spin rounded-full border-2 border-slate-200 border-t-blue-600" />
        <span>{loadingText}</span>
      </div>
    </div>
  );
}

function FacetSelect({
  label,
  value,
  options,
  formatOption,
  onChange,
}: {
  label: string;
  value: string;
  options: string[];
  formatOption?: (val: string) => string;
  onChange: (nextValue: string) => void;
}) {
  return (
    <label className="block min-w-0">
      <span className="mb-1 block truncate text-[11px] font-medium text-slate-500">{label}</span>
      <select
        aria-label={label}
        value={value}
        onChange={(event) => onChange(event.target.value)}
        className={`w-full cursor-pointer rounded-md border px-2 py-1.5 text-xs transition-colors focus:border-blue-500 focus:outline-none focus:ring-1 focus:ring-blue-500 ${
          value
            ? 'border-blue-300 bg-blue-50/50 font-medium text-blue-800'
            : 'border-slate-200 bg-white text-slate-700 hover:border-slate-300'
        }`}
      >
        <option value="">全部</option>
        {options.map((opt) => (
          <option key={opt} value={opt}>
            {formatOption ? formatOption(opt) : opt}
          </option>
        ))}
      </select>
    </label>
  );
}

function ActiveFilterChips({
  filters,
  formatValue,
  onRemove,
  onClearAll,
}: {
  filters: Record<string, string>;
  formatValue?: (val: string) => string;
  onRemove: (key: string) => void;
  onClearAll: () => void;
}) {
  const entries = Object.entries(filters);
  if (!entries.length) return null;

  return (
    <div className="flex flex-wrap items-center gap-1.5 pt-2">
      <span className="text-[11px] font-medium text-slate-400">已选:</span>
      {entries.map(([key, value]) => (
        <button
          key={key}
          type="button"
          onClick={() => onRemove(key)}
          className="inline-flex cursor-pointer items-center gap-1 rounded-full border border-blue-200 bg-blue-50 px-2.5 py-0.5 text-[11px] font-medium text-blue-700 transition hover:bg-blue-100"
          title={`移除 ${key} 筛选`}
        >
          <span>
            {key}: {formatValue ? formatValue(value) : value}
          </span>
          <X className="h-3 w-3" aria-hidden="true" />
        </button>
      ))}
      <button
        type="button"
        onClick={onClearAll}
        className="ml-1 cursor-pointer text-[11px] font-medium text-slate-500 hover:text-blue-600 hover:underline"
      >
        清空全部
      </button>
    </div>
  );
}

function PaginationBar({
  page,
  totalPages,
  totalCount,
  pageSize,
  onPageChange,
  onPageSizeChange,
}: {
  page: number;
  totalPages: number;
  totalCount: number;
  pageSize: number;
  onPageChange: (nextPage: number) => void;
  onPageSizeChange: (nextSize: number) => void;
}) {
  const [jumpDraft, setJumpDraft] = useState('');

  const handleJump = () => {
    const parsed = Number.parseInt(jumpDraft, 10);
    if (!Number.isNaN(parsed) && totalPages > 0) {
      const clamped = Math.max(1, Math.min(totalPages, parsed));
      onPageChange(clamped - 1);
    }
    setJumpDraft('');
  };

  return (
    <div className="flex flex-wrap items-center justify-between gap-2 border-t border-slate-200 bg-slate-50/70 px-3 py-2 text-xs text-slate-600">
      <div className="flex items-center gap-1.5">
        <button
          type="button"
          disabled={page === 0}
          onClick={() => onPageChange(Math.max(0, page - 1))}
          className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 font-medium text-slate-700 transition hover:bg-slate-100 disabled:cursor-default disabled:opacity-40"
        >
          <ChevronLeft className="h-3.5 w-3.5" aria-hidden="true" />
          <span>上一页</span>
        </button>
        <span className="px-1.5 font-medium tabular-nums text-slate-700">
          {totalCount > 0 ? `第 ${page + 1} / ${formatCount(totalPages)} 页` : '0 个结果'}
        </span>
        <button
          type="button"
          disabled={page + 1 >= totalPages}
          onClick={() => onPageChange(Math.min(totalPages - 1, page + 1))}
          className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 font-medium text-slate-700 transition hover:bg-slate-100 disabled:cursor-default disabled:opacity-40"
        >
          <span>下一页</span>
          <ChevronRight className="h-3.5 w-3.5" aria-hidden="true" />
        </button>
      </div>

      <div className="flex items-center gap-2">
        {totalPages > 1 && (
          <form
            onSubmit={(event) => {
              event.preventDefault();
              handleJump();
            }}
            className="hidden items-center gap-1 sm:flex"
          >
            <span className="text-slate-500">跳至</span>
            <input
              type="text"
              inputMode="numeric"
              aria-label="跳转页码"
              placeholder={String(page + 1)}
              value={jumpDraft}
              onChange={(event) => setJumpDraft(event.target.value)}
              className="w-12 rounded border border-slate-200 bg-white px-1.5 py-0.5 text-center text-xs tabular-nums text-slate-700 focus:border-blue-500 focus:outline-none"
            />
            <span className="text-slate-500">页</span>
          </form>
        )}

        <label className="flex items-center gap-1 text-slate-500">
          <span className="sr-only">每页显示条数</span>
          <select
            aria-label="每页显示条数"
            value={pageSize}
            onChange={(event) => onPageSizeChange(Number(event.target.value))}
            className="cursor-pointer rounded border border-slate-200 bg-white px-1.5 py-0.5 text-xs text-slate-700 focus:border-blue-500 focus:outline-none"
          >
            {PAGE_SIZE_OPTIONS.map((size) => (
              <option key={size} value={size}>
                {size} 条/页
              </option>
            ))}
          </select>
        </label>
      </div>
    </div>
  );
}

function WebsiteSelector() {
  const [snapshot, setSnapshot] = useState<WebsiteSnapshot | null>(() => getCachedWebsiteSnapshot());
  const [failed, setFailed] = useState(false);
  const [reloadNonce, setReloadNonce] = useState(0);

  const [groupIndex, setGroupIndex] = useState(0);
  const [filters, setFilters] = useState<Record<string, string>>({});
  const [search, setSearch] = useState('');
  const [readyOnly, setReadyOnly] = useState(false);
  const [showMoreFacets, setShowMoreFacets] = useState(false);
  const [page, setPage] = useState(0);
  const [pageSize, setPageSize] = useState<number>(20);
  const [selectedCode, setSelectedCode] = useState<string | null>(null);

  const deferredSearch = useDeferredValue(search);
  const listScrollRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (snapshot) return;
    let active = true;
    loadWebsiteSnapshot()
      .then((data) => {
        if (active) setSnapshot(data);
      })
      .catch(() => {
        if (active) setFailed(true);
      });
    return () => {
      active = false;
    };
  }, [snapshot, reloadNonce]);

  const primaryKeys = useMemo(
    () => ['产品分类', ...(WEBSITE_GROUP_FACETS[groupIndex] ?? [])],
    [groupIndex],
  );
  const secondaryKeys = WEBSITE_SECONDARY_FACETS;

  const pool = useMemo(() => {
    if (!snapshot) return [];
    const base = snapshot.groupRows[groupIndex] ?? [];
    const query = deferredSearch.trim().toLowerCase();
    return base.filter((row) => {
      if (readyOnly && !(row.p > 0 && row.f.length > 0)) return false;
      if (query) {
        return [row.code, row.c, row.sub ?? ''].some((field) =>
          field.toLowerCase().includes(query),
        );
      }
      return true;
    });
  }, [snapshot, groupIndex, deferredSearch, readyOnly]);

  const facetOptions = useMemo(() => {
    const allKeys = [...primaryKeys, ...secondaryKeys];
    const result: Record<string, string[]> = {};
    const acceptExcept = (row: WebsiteRow, exceptKey: string) =>
      Object.entries(filters).every(
        ([k, v]) => k === exceptKey || getWebsiteFacetValues(row, k).includes(v),
      );

    for (const key of allKeys) {
      const opts = new Set<string>();
      for (const row of pool) {
        if (acceptExcept(row, key)) {
          for (const v of getWebsiteFacetValues(row, key)) {
            opts.add(v);
          }
        }
      }
      if (filters[key]) opts.add(filters[key]);
      if (opts.size > 0 || key === '产品分类') {
        result[key] = Array.from(opts).sort((a, b) =>
          a.localeCompare(b, 'zh-CN', { numeric: true }),
        );
      }
    }
    return result;
  }, [pool, filters, primaryKeys, secondaryKeys]);

  const matches = useMemo(() => {
    const filterEntries = Object.entries(filters);
    const filtered = pool.filter((row) =>
      filterEntries.every(([k, v]) => getWebsiteFacetValues(row, k).includes(v)),
    );
    filtered.sort(
      (a, b) => Number(Boolean(b.p > 0 && b.f.length)) - Number(Boolean(a.p > 0 && a.f.length)),
    );
    return filtered;
  }, [pool, filters]);

  const totalPages = Math.max(1, Math.ceil(matches.length / pageSize));
  const safePage = Math.max(0, Math.min(page, totalPages - 1));
  const pageRows = useMemo(
    () => matches.slice(safePage * pageSize, (safePage + 1) * pageSize),
    [matches, safePage, pageSize],
  );
  const selectedRow = useMemo(
    () => pageRows.find((row) => row.code === selectedCode) ?? pageRows[0] ?? null,
    [pageRows, selectedCode],
  );

  if (!snapshot) {
    return (
      <SnapshotStatusView
        failed={failed}
        loadingText="正在加载官网选型快照…"
        onRetry={() => {
          setFailed(false);
          setReloadNonce((n) => n + 1);
        }}
      />
    );
  }

  const hiddenSelectedCount = secondaryKeys.filter((k) => Boolean(filters[k])).length;
  const hasAnyFilter =
    Boolean(search.trim()) || readyOnly || Object.keys(filters).length > 0;

  const resetAll = () => {
    setFilters({});
    setSearch('');
    setReadyOnly(false);
    setPage(0);
    setSelectedCode(null);
  };

  const handleGroupChange = (nextIndex: number) => {
    setGroupIndex(nextIndex);
    setFilters({});
    setSearch('');
    setReadyOnly(false);
    setPage(0);
    setSelectedCode(null);
    listScrollRef.current?.scrollTo({ top: 0 });
  };

  const handleFilterChange = (key: string, value: string) => {
    setFilters((prev) => {
      const next = { ...prev };
      if (value) next[key] = value;
      else delete next[key];
      return next;
    });
    setPage(0);
    listScrollRef.current?.scrollTo({ top: 0 });
  };

  const handlePageChange = (nextPage: number) => {
    setPage(nextPage);
    listScrollRef.current?.scrollTo({ top: 0 });
  };

  return (
    <div className="flex h-full min-h-0 flex-col overflow-y-auto lg:overflow-hidden">
      <div className="flex flex-1 min-h-0 flex-col gap-3 p-3 sm:p-4">
        {/* 顶部分组胶囊栏 + 搜索框 */}
        <section className="shrink-0 rounded-xl border border-slate-200 bg-white p-3 shadow-2xs">
          <div className="flex flex-wrap items-center justify-between gap-2.5">
            <nav aria-label="展示分组" className="flex flex-wrap items-center gap-1.5">
              {WEBSITE_GROUPS.map((groupName, idx) => {
                const active = idx === groupIndex;
                return (
                  <button
                    key={groupName}
                    type="button"
                    aria-pressed={active}
                    onClick={() => handleGroupChange(idx)}
                    className={`inline-flex cursor-pointer items-center gap-2 rounded-lg border px-3 py-1.5 text-xs font-semibold transition-all ${
                      active
                        ? 'border-blue-600 bg-blue-600 text-white shadow-xs'
                        : 'border-slate-200 bg-slate-50 text-slate-700 hover:border-slate-300 hover:bg-slate-100'
                    }`}
                  >
                    <span>{groupName}</span>
                    <span
                      className={`rounded-full px-1.5 py-0.5 text-[11px] font-medium tabular-nums ${
                        active ? 'bg-blue-500/70 text-white' : 'bg-white text-slate-500'
                      }`}
                    >
                      {formatCount(snapshot.groupRows[idx]?.length ?? 0)}
                    </span>
                  </button>
                );
              })}
            </nav>

            <div className="relative w-full sm:w-72">
              <Search
                className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-400"
                aria-hidden="true"
              />
              <input
                type="search"
                aria-label="搜索料号或分类"
                placeholder="在当前分组中搜索料号或分类"
                value={search}
                onChange={(event) => {
                  setSearch(event.target.value);
                  setPage(0);
                }}
                className="w-full rounded-lg border border-slate-200 bg-slate-50 py-1.5 pr-3 pl-8 text-xs text-slate-800 placeholder:text-slate-400 focus:border-blue-500 focus:bg-white focus:outline-none focus:ring-1 focus:ring-blue-500"
              />
            </div>
          </div>

          {/* 筛选控件 */}
          <div className="mt-3 grid grid-cols-2 gap-2.5 border-t border-slate-100 pt-3 sm:grid-cols-3 lg:grid-cols-6">
            {primaryKeys.map((key) => {
              const options = facetOptions[key];
              if (!options) return null;
              return (
                <FacetSelect
                  key={key}
                  label={key}
                  value={filters[key] ?? ''}
                  options={options}
                  formatOption={formatFacetValue}
                  onChange={(val) => handleFilterChange(key, val)}
                />
              );
            })}
          </div>

          {showMoreFacets && (
            <div className="mt-2.5 grid grid-cols-2 gap-2.5 sm:grid-cols-3 lg:grid-cols-6">
              {secondaryKeys.map((key) => {
                const options = facetOptions[key];
                if (!options) return null;
                return (
                  <FacetSelect
                    key={key}
                    label={key}
                    value={filters[key] ?? ''}
                    options={options}
                    formatOption={formatFacetValue}
                    onChange={(val) => handleFilterChange(key, val)}
                  />
                );
              })}
            </div>
          )}

          <div className="mt-2.5 flex flex-wrap items-center justify-between gap-2 border-t border-slate-100 pt-2.5 text-xs">
            <div className="flex flex-wrap items-center gap-3">
              <label className="inline-flex cursor-pointer items-center gap-1.5 text-slate-600 select-none">
                <input
                  type="checkbox"
                  checked={readyOnly}
                  onChange={(event) => {
                    setReadyOnly(event.target.checked);
                    setPage(0);
                  }}
                  className="h-3.5 w-3.5 rounded border-slate-300 accent-blue-600"
                />
                <span>只看有图纸和参考面价</span>
              </label>

              <button
                type="button"
                aria-expanded={showMoreFacets}
                onClick={() => setShowMoreFacets((prev) => !prev)}
                className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-slate-200 bg-slate-50 px-2 py-1 text-xs font-medium text-slate-600 transition hover:bg-slate-100 hover:text-slate-900"
              >
                <SlidersHorizontal className="h-3.5 w-3.5" aria-hidden="true" />
                <span>更多参数</span>
                {hiddenSelectedCount > 0 && (
                  <span className="rounded-full bg-blue-600 px-1.5 text-[10px] font-semibold text-white">
                    {hiddenSelectedCount}
                  </span>
                )}
                {showMoreFacets ? (
                  <ChevronUp className="h-3.5 w-3.5" aria-hidden="true" />
                ) : (
                  <ChevronDown className="h-3.5 w-3.5" aria-hidden="true" />
                )}
              </button>
            </div>

            <button
              type="button"
              disabled={!hasAnyFilter}
              onClick={resetAll}
              className="inline-flex cursor-pointer items-center gap-1 rounded-md px-2 py-1 text-xs font-medium text-blue-600 transition hover:bg-blue-50 disabled:cursor-default disabled:text-slate-400 disabled:hover:bg-transparent"
            >
              <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" />
              <span>重置条件</span>
            </button>
          </div>

          <ActiveFilterChips
            filters={filters}
            formatValue={formatFacetValue}
            onRemove={(key) => handleFilterChange(key, '')}
            onClearAll={resetAll}
          />
        </section>

        {/* 主从双栏：匹配列表 + 料号详情 */}
        <div className="grid min-h-0 flex-1 grid-cols-1 gap-3 lg:grid-cols-[minmax(0,1.15fr)_minmax(380px,0.95fr)]">
          <section
            aria-label="匹配料号列表"
            className="flex min-h-80 flex-col overflow-hidden rounded-xl border border-slate-200 bg-white shadow-2xs lg:min-h-0"
          >
            <div className="flex shrink-0 items-center justify-between gap-2 border-b border-slate-200 px-4 py-2.5">
              <h2 className="text-sm font-semibold text-slate-900">匹配料号</h2>
              <span className="rounded-full bg-blue-50 px-2.5 py-0.5 text-xs font-semibold tabular-nums text-blue-700">
                {formatCount(matches.length)} 个料号
              </span>
            </div>

            <div ref={listScrollRef} className="min-h-0 flex-1 overflow-y-auto divide-y divide-slate-100">
              {pageRows.length > 0 ? (
                pageRows.map((row) => {
                  const selected = selectedRow?.code === row.code;
                  const metaParts = [
                    row.c,
                    ...['间距', 'Pin数', '型式'].flatMap((key) =>
                      getWebsiteFacetValues(row, key).map(formatFacetValue),
                    ),
                  ].filter(Boolean);

                  return (
                    <button
                      key={row.code}
                      type="button"
                      onClick={() => setSelectedCode(row.code)}
                      className={`grid w-full cursor-pointer grid-cols-[minmax(0,1fr)_auto] items-center gap-3 px-4 py-2.5 text-left transition-colors ${
                        selected
                          ? 'bg-blue-50/80 shadow-[inset_3px_0_0_#2563eb]'
                          : 'hover:bg-slate-50/90'
                      }`}
                    >
                      <div className="min-w-0">
                        <div className="flex items-center gap-2">
                          <strong className="truncate font-mono text-sm font-semibold text-slate-900">
                            {row.code}
                          </strong>
                        </div>
                        <p className="mt-0.5 truncate text-xs text-slate-500">
                          {metaParts.join(' · ')}
                        </p>
                      </div>

                      <div className="text-right">
                        <span className="block text-sm font-semibold tabular-nums text-slate-900">
                          {formatWebsitePrice(row.p)}
                        </span>
                        <span
                          className={`mt-0.5 inline-flex items-center gap-1 rounded px-1.5 py-0.5 text-[11px] font-medium ${
                            row.f.length > 0
                              ? 'bg-emerald-50 text-emerald-700'
                              : 'bg-slate-100 text-slate-500'
                          }`}
                        >
                          {row.f.length > 0 && <FileCheck2 className="h-3 w-3" aria-hidden="true" />}
                          <span>{row.f.length > 0 ? '有图纸' : '暂无图纸'}</span>
                        </span>
                      </div>
                    </button>
                  );
                })
              ) : (
                <div className="flex h-full min-h-48 flex-col items-center justify-center gap-2 p-6 text-center">
                  <p className="text-sm text-slate-500">没有匹配料号。请调整条件或重置筛选。</p>
                  {hasAnyFilter && (
                    <button
                      type="button"
                      onClick={resetAll}
                      className="cursor-pointer rounded-md border border-slate-200 bg-white px-3 py-1 text-xs font-medium text-blue-600 hover:bg-blue-50"
                    >
                      重置条件
                    </button>
                  )}
                </div>
              )}
            </div>

            <PaginationBar
              page={safePage}
              totalPages={totalPages}
              totalCount={matches.length}
              pageSize={pageSize}
              onPageChange={handlePageChange}
              onPageSizeChange={(nextSize) => {
                setPageSize(nextSize);
                setPage(0);
                listScrollRef.current?.scrollTo({ top: 0 });
              }}
            />
          </section>

          <div className="min-h-80 lg:min-h-0">
            <ConnectorDetailPane
              source="website"
              row={selectedRow}
              groupIndex={groupIndex}
              thumbs={snapshot.thumbs}
            />
          </div>
        </div>

        <footer className="shrink-0 text-[11px] text-slate-400">
          数据来自 dzg_website 启用料号（目录快照 {SNAPSHOT_DATE}）。价格取官网销售面价，原图和图纸原件需联网查看。
        </footer>
      </div>
    </div>
  );
}

function ShopSelector() {
  const [snapshot, setSnapshot] = useState<ShopSnapshot | null>(() => getCachedShopSnapshot());
  const [failed, setFailed] = useState(false);
  const [reloadNonce, setReloadNonce] = useState(0);

  const [category, setCategory] = useState(SHOP_ALL_CATEGORY);
  const [filters, setFilters] = useState<Record<string, string>>({});
  const [search, setSearch] = useState('');
  const [priceMode, setPriceMode] = useState<ShopPriceMode>('face');
  const [readyOnly, setReadyOnly] = useState(false);
  const [showMoreFacets, setShowMoreFacets] = useState(false);
  const [page, setPage] = useState(0);
  const [pageSize, setPageSize] = useState<number>(20);
  const [selectedCode, setSelectedCode] = useState<string | null>(null);

  const deferredSearch = useDeferredValue(search);
  const listScrollRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (snapshot) return;
    let active = true;
    loadShopSnapshot()
      .then((data) => {
        if (active) setSnapshot(data);
      })
      .catch(() => {
        if (active) setFailed(true);
      });
    return () => {
      active = false;
    };
  }, [snapshot, reloadNonce]);

  const pool = useMemo(() => {
    if (!snapshot) return [];
    const query = deferredSearch.trim().toLowerCase();
    return snapshot.rows.filter((row) => {
      if (category !== SHOP_ALL_CATEGORY && row.cat !== category) return false;
      if (
        readyOnly &&
        !(row[priceMode] > 0 && Boolean(row.file) && Object.keys(row.a).length > 0)
      ) {
        return false;
      }
      if (query) {
        return [row.code, row.name ?? '', row.cat, row.sub ?? ''].some((field) =>
          field.toLowerCase().includes(query),
        );
      }
      return true;
    });
  }, [snapshot, category, deferredSearch, priceMode, readyOnly]);

  const facetOptions = useMemo(() => {
    const allKeys = [...SHOP_PRIMARY_FACETS, ...SHOP_SECONDARY_FACETS];
    const result: Record<string, string[]> = {};
    const acceptExcept = (row: ShopRow, exceptKey: string) =>
      Object.entries(filters).every(
        ([k, v]) => k === exceptKey || getShopFacetValues(row, k).includes(v),
      );

    for (const key of allKeys) {
      const opts = new Set<string>();
      for (const row of pool) {
        if (acceptExcept(row, key)) {
          for (const v of getShopFacetValues(row, key)) {
            opts.add(v);
          }
        }
      }
      if (filters[key]) opts.add(filters[key]);
      if (opts.size > 0) {
        result[key] = Array.from(opts).sort((a, b) =>
          a.localeCompare(b, 'zh-CN', { numeric: true }),
        );
      }
    }
    return result;
  }, [pool, filters]);

  const matches = useMemo(() => {
    const filterEntries = Object.entries(filters);
    return pool.filter((row) =>
      filterEntries.every(([k, v]) => getShopFacetValues(row, k).includes(v)),
    );
  }, [pool, filters]);

  const totalPages = Math.max(1, Math.ceil(matches.length / pageSize));
  const safePage = Math.max(0, Math.min(page, totalPages - 1));
  const pageRows = useMemo(
    () => matches.slice(safePage * pageSize, (safePage + 1) * pageSize),
    [matches, safePage, pageSize],
  );
  const selectedRow = useMemo(
    () => pageRows.find((row) => row.code === selectedCode) ?? pageRows[0] ?? null,
    [pageRows, selectedCode],
  );

  if (!snapshot) {
    return (
      <SnapshotStatusView
        failed={failed}
        loadingText="正在加载商城选型快照…"
        onRetry={() => {
          setFailed(false);
          setReloadNonce((n) => n + 1);
        }}
      />
    );
  }

  const hiddenSelectedCount = SHOP_SECONDARY_FACETS.filter((k) => Boolean(filters[k])).length;
  const hasAnyFilter =
    Boolean(search.trim()) || readyOnly || Object.keys(filters).length > 0;
  const priceModeLabel = priceMode === 'floor' ? '最低售价（内部）' : '商品面价';

  const resetAll = () => {
    setFilters({});
    setSearch('');
    setReadyOnly(false);
    setPage(0);
    setSelectedCode(null);
  };

  const handleCategoryChange = (nextCategory: string) => {
    setCategory(nextCategory);
    setFilters({});
    setSearch('');
    setPage(0);
    setSelectedCode(null);
    listScrollRef.current?.scrollTo({ top: 0 });
  };

  const handleFilterChange = (key: string, value: string) => {
    setFilters((prev) => {
      const next = { ...prev };
      if (value) next[key] = value;
      else delete next[key];
      return next;
    });
    setPage(0);
    listScrollRef.current?.scrollTo({ top: 0 });
  };

  const handlePageChange = (nextPage: number) => {
    setPage(nextPage);
    listScrollRef.current?.scrollTo({ top: 0 });
  };

  return (
    <div className="flex h-full min-h-0 flex-col overflow-y-auto lg:overflow-hidden">
      <div className="flex flex-1 min-h-0 flex-col gap-3 p-3 sm:p-4">
        <div className="grid min-h-0 flex-1 grid-cols-1 gap-3 lg:grid-cols-[208px_minmax(0,1fr)]">
          {/* 左侧商城分类导航 */}
          <nav
            aria-label="商城二级分类"
            className="flex shrink-0 flex-col overflow-hidden rounded-xl border border-slate-200 bg-white shadow-2xs lg:min-h-0"
          >
            <div className="hidden items-center justify-between border-b border-slate-100 px-3 py-2.5 lg:flex">
              <h2 className="text-xs font-semibold tracking-wide text-slate-700">产品分类</h2>
              <span className="text-[11px] text-slate-400">含最低售价</span>
            </div>
            <div className="flex gap-1 overflow-x-auto p-2 lg:flex-1 lg:flex-col lg:overflow-y-auto">
              {snapshot.categories.map((catName) => {
                const active = catName === category;
                const count =
                  catName === SHOP_ALL_CATEGORY
                    ? snapshot.rows.length
                    : (snapshot.counts[catName] ?? 0);
                return (
                  <button
                    key={catName}
                    type="button"
                    aria-pressed={active}
                    onClick={() => handleCategoryChange(catName)}
                    className={`flex shrink-0 cursor-pointer items-center justify-between gap-2 rounded-lg px-2.5 py-1.5 text-left text-xs transition-colors lg:w-full ${
                      active
                        ? 'bg-blue-50 font-semibold text-blue-700'
                        : 'text-slate-700 hover:bg-slate-50 hover:text-slate-950'
                    }`}
                  >
                    <span className="truncate">{catName}</span>
                    <span
                      className={`rounded-full px-1.5 py-0.5 text-[11px] tabular-nums ${
                        active ? 'bg-blue-100 text-blue-700' : 'text-slate-400'
                      }`}
                    >
                      {formatCount(count)}
                    </span>
                  </button>
                );
              })}
            </div>
          </nav>

          {/* 右侧：筛选栏 + 列表/详情工作区 */}
          <div className="flex min-w-0 min-h-0 flex-1 flex-col gap-3">
            <section className="shrink-0 rounded-xl border border-slate-200 bg-white p-3 shadow-2xs">
              <div className="flex flex-wrap items-center justify-between gap-2.5">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="text-xs font-semibold text-slate-700">选型条件</span>
                  <div
                    role="group"
                    aria-label="列表价格"
                    className="inline-flex rounded-lg border border-slate-200 bg-slate-100 p-0.5 text-xs"
                  >
                    {(
                      [
                        ['face', '商品面价'],
                        ['floor', '最低售价（内部）'],
                      ] as const
                    ).map(([mode, label]) => {
                      const active = priceMode === mode;
                      return (
                        <button
                          key={mode}
                          type="button"
                          aria-pressed={active}
                          onClick={() => {
                            setPriceMode(mode);
                            setPage(0);
                          }}
                          className={`cursor-pointer rounded-md px-2.5 py-1 font-medium transition-all ${
                            active
                              ? 'bg-white font-semibold text-blue-700 shadow-2xs'
                              : 'text-slate-600 hover:text-slate-900'
                          }`}
                        >
                          {label}
                        </button>
                      );
                    })}
                  </div>
                </div>

                <div className="relative w-full sm:w-72">
                  <Search
                    className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-400"
                    aria-hidden="true"
                  />
                  <input
                    type="search"
                    aria-label="搜索平台料号或商品名称"
                    placeholder="搜索平台料号、名称或分类"
                    value={search}
                    onChange={(event) => {
                      setSearch(event.target.value);
                      setPage(0);
                    }}
                    className="w-full rounded-lg border border-slate-200 bg-slate-50 py-1.5 pr-3 pl-8 text-xs text-slate-800 placeholder:text-slate-400 focus:border-blue-500 focus:bg-white focus:outline-none focus:ring-1 focus:ring-blue-500"
                  />
                </div>
              </div>

              <div className="mt-3 grid grid-cols-2 gap-2.5 border-t border-slate-100 pt-3 sm:grid-cols-3 lg:grid-cols-6">
                {SHOP_PRIMARY_FACETS.map((key) => {
                  const options = facetOptions[key];
                  if (!options) return null;
                  return (
                    <FacetSelect
                      key={key}
                      label={key}
                      value={filters[key] ?? ''}
                      options={options}
                      onChange={(val) => handleFilterChange(key, val)}
                    />
                  );
                })}
              </div>

              {showMoreFacets && (
                <div className="mt-2.5 grid grid-cols-2 gap-2.5 sm:grid-cols-3 lg:grid-cols-6">
                  {SHOP_SECONDARY_FACETS.map((key) => {
                    const options = facetOptions[key];
                    if (!options) return null;
                    return (
                      <FacetSelect
                        key={key}
                        label={key}
                        value={filters[key] ?? ''}
                        options={options}
                        onChange={(val) => handleFilterChange(key, val)}
                      />
                    );
                  })}
                </div>
              )}

              <div className="mt-2.5 flex flex-wrap items-center justify-between gap-2 border-t border-slate-100 pt-2.5 text-xs">
                <div className="flex flex-wrap items-center gap-3">
                  <label className="inline-flex cursor-pointer items-center gap-1.5 text-slate-600 select-none">
                    <input
                      type="checkbox"
                      checked={readyOnly}
                      onChange={(event) => {
                        setReadyOnly(event.target.checked);
                        setPage(0);
                      }}
                      className="h-3.5 w-3.5 rounded border-slate-300 accent-blue-600"
                    />
                    <span>仅看有参数、图纸和所选价格</span>
                  </label>

                  <button
                    type="button"
                    aria-expanded={showMoreFacets}
                    onClick={() => setShowMoreFacets((prev) => !prev)}
                    className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-slate-200 bg-slate-50 px-2 py-1 text-xs font-medium text-slate-600 transition hover:bg-slate-100 hover:text-slate-900"
                  >
                    <SlidersHorizontal className="h-3.5 w-3.5" aria-hidden="true" />
                    <span>更多参数</span>
                    {hiddenSelectedCount > 0 && (
                      <span className="rounded-full bg-blue-600 px-1.5 text-[10px] font-semibold text-white">
                        {hiddenSelectedCount}
                      </span>
                    )}
                    {showMoreFacets ? (
                      <ChevronUp className="h-3.5 w-3.5" aria-hidden="true" />
                    ) : (
                      <ChevronDown className="h-3.5 w-3.5" aria-hidden="true" />
                    )}
                  </button>
                </div>

                <button
                  type="button"
                  disabled={!hasAnyFilter}
                  onClick={resetAll}
                  className="inline-flex cursor-pointer items-center gap-1 rounded-md px-2 py-1 text-xs font-medium text-blue-600 transition hover:bg-blue-50 disabled:cursor-default disabled:text-slate-400 disabled:hover:bg-transparent"
                >
                  <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" />
                  <span>重置条件</span>
                </button>
              </div>

              <ActiveFilterChips
                filters={filters}
                onRemove={(key) => handleFilterChange(key, '')}
                onClearAll={resetAll}
              />
            </section>

            {/* 商城列表 + 详情分栏 */}
            <div className="grid min-h-0 flex-1 grid-cols-1 gap-3 lg:grid-cols-[minmax(0,1fr)_minmax(360px,1fr)]">
              <section
                aria-label="匹配料号列表"
                className="flex min-h-80 flex-col overflow-hidden rounded-xl border border-slate-200 bg-white shadow-2xs lg:min-h-0"
              >
                <div className="flex shrink-0 items-center justify-between gap-2 border-b border-slate-200 px-4 py-2.5">
                  <h2 className="text-sm font-semibold text-slate-900">匹配料号</h2>
                  <span className="rounded-full bg-blue-50 px-2.5 py-0.5 text-xs font-semibold tabular-nums text-blue-700">
                    {formatCount(matches.length)} 个料号
                  </span>
                </div>

                <div ref={listScrollRef} className="min-h-0 flex-1 overflow-y-auto divide-y divide-slate-100">
                  {pageRows.length > 0 ? (
                    pageRows.map((row) => {
                      const selected = selectedRow?.code === row.code;
                      return (
                        <button
                          key={row.code}
                          type="button"
                          onClick={() => setSelectedCode(row.code)}
                          className={`grid w-full cursor-pointer grid-cols-[minmax(0,1fr)_auto] items-center gap-3 px-4 py-2.5 text-left transition-colors ${
                            selected
                              ? 'bg-blue-50/80 shadow-[inset_3px_0_0_#2563eb]'
                              : 'hover:bg-slate-50/90'
                          }`}
                        >
                          <div className="min-w-0">
                            <strong className="block truncate font-mono text-sm font-semibold text-slate-900">
                              {row.code}
                            </strong>
                            <p className="mt-0.5 truncate text-xs text-slate-500">
                              {row.cat} · {row.sub || row.name || '—'}
                            </p>
                          </div>

                          <div className="text-right">
                            <span className="block text-sm font-semibold tabular-nums text-slate-900">
                              {formatShopPrice(row[priceMode])}
                            </span>
                            <span className="mt-0.5 block text-[11px] text-slate-500">
                              {priceModeLabel}
                            </span>
                          </div>
                        </button>
                      );
                    })
                  ) : (
                    <div className="flex h-full min-h-48 flex-col items-center justify-center gap-2 p-6 text-center">
                      <p className="text-sm text-slate-500">没有匹配料号。可减少筛选条件或更换分类。</p>
                      {hasAnyFilter && (
                        <button
                          type="button"
                          onClick={resetAll}
                          className="cursor-pointer rounded-md border border-slate-200 bg-white px-3 py-1 text-xs font-medium text-blue-600 hover:bg-blue-50"
                        >
                          重置条件
                        </button>
                      )}
                    </div>
                  )}
                </div>

                <PaginationBar
                  page={safePage}
                  totalPages={totalPages}
                  totalCount={matches.length}
                  pageSize={pageSize}
                  onPageChange={handlePageChange}
                  onPageSizeChange={(nextSize) => {
                    setPageSize(nextSize);
                    setPage(0);
                    listScrollRef.current?.scrollTo({ top: 0 });
                  }}
                />
              </section>

              <div className="min-h-80 lg:min-h-0">
                <ConnectorDetailPane
                  source="shop"
                  row={selectedRow}
                  priceMode={priceMode}
                  thumbs={snapshot.thumbs}
                />
              </div>
            </div>
          </div>
        </div>

        <footer className="shrink-0 text-[11px] text-slate-400">
          来源：wanlian_shop · 一级分类「接插件」（目录快照 {SNAPSHOT_DATE} · 含内部最低售价）。图纸按外发供应商图纸字段取值，原图和图纸原件需联网查看。
        </footer>
      </div>
    </div>
  );
}

export default function ConnectorPreview() {
  const [source, setSource] = useState<Source>('website');

  return (
    <section aria-label="接插件选型" className="flex h-full min-h-0 flex-col bg-slate-100">
      <PageHeaderActions>
        <div className="flex flex-wrap items-center gap-2">
          <span className="hidden text-xs text-slate-500 sm:inline">
            数据快照：{SNAPSHOT_DATE} · 非实时报价
          </span>
          <div
            role="group"
            aria-label="选型来源"
            className="inline-flex rounded-lg border border-slate-200 bg-slate-100 p-0.5 text-xs"
          >
            {(['website', 'shop'] as const).map((key) => {
              const { label, icon: Icon } = SOURCES[key];
              const active = source === key;
              return (
                <button
                  key={key}
                  type="button"
                  aria-pressed={active}
                  onClick={() => setSource(key)}
                  className={`flex cursor-pointer items-center gap-1.5 rounded-md px-2.5 py-1 font-medium transition-all ${
                    active
                      ? 'bg-white font-semibold text-blue-600 shadow-2xs'
                      : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  <Icon className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
                  <span>{label}</span>
                </button>
              );
            })}
          </div>
        </div>
      </PageHeaderActions>

      <div className="min-h-0 flex-1">
        {source === 'website' ? <WebsiteSelector /> : <ShopSelector />}
      </div>
    </section>
  );
}
