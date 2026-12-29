import { useCallback, useEffect, useRef, useState } from 'react';
import { Download, LoaderCircle, RefreshCw, RotateCcw, Search, X } from 'lucide-react';
import {
  downloadOriginalArchive,
  listOriginalArchives,
  retryOriginalArchives,
  type OriginalArchiveFilters,
  type OriginalArchiveItem,
  type OriginalArchiveSource,
  type OriginalArchiveStatus,
} from '@/lib/aiQuote';

export interface OriginalArchivesDrawerProps {
  userId: string;
  isAdmin: boolean;
  initialJobId?: string;
  initialProjectId?: string;
  initialSource?: OriginalArchiveSource;
  onClose: () => void;
}

const SOURCE_LABELS: Record<OriginalArchiveSource, string> = {
  ai_quote: 'AI 拆图报价',
  ai_bom: '纯 BOM',
  internal_bom: 'CRM 内部 BOM',
};

const STATUS_META: Record<OriginalArchiveStatus, { label: string; className: string }> = {
  archived: { label: '已归档', className: 'bg-emerald-100 text-emerald-800' },
  pending: { label: '待同步', className: 'bg-amber-100 text-amber-900' },
  failed: { label: '失败', className: 'bg-red-100 text-red-800' },
};

const secondaryBtn = 'inline-flex cursor-pointer items-center justify-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-50 disabled:cursor-not-allowed disabled:opacity-50';
const primaryBtn = 'inline-flex cursor-pointer items-center justify-center gap-1.5 rounded-lg bg-blue-600 px-3 py-1.5 text-xs font-medium text-white transition-colors hover:bg-blue-700 disabled:cursor-not-allowed disabled:bg-slate-300';
const dateFormat = new Intl.DateTimeFormat('zh-CN', { dateStyle: 'short', timeStyle: 'short' });

function formatFileSize(bytes: number) {
  if (bytes >= 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
  if (bytes >= 1024) return `${Math.max(1, Math.round(bytes / 1024))} KB`;
  return `${bytes} B`;
}

function formatBadgeLabel(item: Pick<OriginalArchiveItem, 'originalName' | 'mimeType'>) {
  const dot = item.originalName.lastIndexOf('.');
  if (dot >= 0) {
    const ext = item.originalName.slice(dot + 1).toUpperCase();
    if (['PDF', 'JPG', 'JPEG', 'PNG', 'DWG', 'DXF'].includes(ext)) return ext === 'JPEG' ? 'JPG' : ext;
  }
  const byMime: Record<string, string> = {
    'application/pdf': 'PDF',
    'image/jpeg': 'JPG',
    'image/png': 'PNG',
    'application/acad': 'DWG',
    'application/dxf': 'DXF',
  };
  return byMime[item.mimeType] ?? 'FILE';
}

function formatSubmitter(item: OriginalArchiveItem) {
  const parts = [item.uploaderName, item.uploaderEmail].map(value => value.trim()).filter(Boolean);
  if (parts.length > 0) return parts.join(' · ');
  if (item.uploaderRole) return item.uploaderRole;
  return item.uploaderUserId;
}

function formatError(problem: unknown) {
  return problem instanceof Error ? problem.message : '操作失败，请稍后再试。';
}

export function OriginalArchivesDrawer({
  userId,
  isAdmin,
  initialJobId,
  initialProjectId,
  initialSource,
  onClose,
}: OriginalArchivesDrawerProps) {
  const [source, setSource] = useState<OriginalArchiveSource | ''>(initialSource ?? '');
  const [status, setStatus] = useState<OriginalArchiveStatus | ''>('');
  const [queryInput, setQueryInput] = useState('');
  const [appliedQuery, setAppliedQuery] = useState('');
  const [scopedJobId, setScopedJobId] = useState(initialJobId ?? '');
  const [scopedProjectId, setScopedProjectId] = useState(initialProjectId ?? '');
  const [items, setItems] = useState<OriginalArchiveItem[] | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [downloadingId, setDownloadingId] = useState<string | null>(null);
  const [retryingKey, setRetryingKey] = useState<string | null>(null);
  const listRequestRef = useRef<AbortController | null>(null);
  const actionRequestRef = useRef<AbortController | null>(null);
  const retryRefreshTimerRef = useRef<number | null>(null);
  const latestFiltersRef = useRef<OriginalArchiveFilters>({
    source: initialSource ?? '',
    status: '',
    jobId: initialJobId ?? '',
    projectId: initialProjectId ?? '',
    query: '',
  });
  const mountedRef = useRef(true);

  const fetchList = useCallback(async (filters: OriginalArchiveFilters) => {
    listRequestRef.current?.abort();
    const controller = new AbortController();
    listRequestRef.current = controller;
    setLoading(true);
    setError('');
    try {
      const archives = await listOriginalArchives(userId, filters, controller.signal);
      if (!controller.signal.aborted && mountedRef.current) {
        setItems(archives);
      }
    } catch (problem) {
      if (!controller.signal.aborted && mountedRef.current) {
        setError(formatError(problem));
      }
    } finally {
      if (listRequestRef.current === controller) {
        listRequestRef.current = null;
      }
      if (!controller.signal.aborted && mountedRef.current) {
        setLoading(false);
      }
    }
  }, [userId]);

  const currentFilters = useCallback((overrides: Partial<OriginalArchiveFilters> = {}): OriginalArchiveFilters => ({
    source: overrides.source !== undefined ? overrides.source : source,
    status: overrides.status !== undefined ? overrides.status : status,
    jobId: overrides.jobId !== undefined ? overrides.jobId : scopedJobId,
    projectId: overrides.projectId !== undefined ? overrides.projectId : scopedProjectId,
    query: overrides.query !== undefined ? overrides.query : appliedQuery,
  }), [appliedQuery, scopedJobId, scopedProjectId, source, status]);

  useEffect(() => {
    latestFiltersRef.current = currentFilters();
  }, [currentFilters]);

  useEffect(() => {
    mountedRef.current = true;
    const timer = window.setTimeout(() => {
      void fetchList({
        source: initialSource ?? '',
        jobId: initialJobId ?? '',
        projectId: initialProjectId ?? '',
      });
    }, 0);
    return () => {
      mountedRef.current = false;
      window.clearTimeout(timer);
      if (retryRefreshTimerRef.current !== null) {
        window.clearTimeout(retryRefreshTimerRef.current);
        retryRefreshTimerRef.current = null;
      }
      listRequestRef.current?.abort();
      actionRequestRef.current?.abort();
    };
  }, [fetchList, initialJobId, initialProjectId, initialSource]);

  useEffect(() => {
    function handleKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape') onClose();
    }
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [onClose]);

  async function handleDownload(item: OriginalArchiveItem) {
    if (downloadingId) return;
    actionRequestRef.current?.abort();
    const controller = new AbortController();
    actionRequestRef.current = controller;
    setDownloadingId(item.id);
    setError('');
    setNotice('');
    try {
      await downloadOriginalArchive(userId, item.id, item.originalName, controller.signal);
    } catch (problem) {
      if (!controller.signal.aborted && mountedRef.current) {
        setError(formatError(problem));
      }
    } finally {
      if (actionRequestRef.current === controller) actionRequestRef.current = null;
      if (mountedRef.current) setDownloadingId(null);
    }
  }

  async function handleRetry(archiveId?: string) {
    if (!isAdmin || retryingKey) return;
    actionRequestRef.current?.abort();
    const controller = new AbortController();
    actionRequestRef.current = controller;
    setRetryingKey(archiveId ?? 'all');
    setError('');
    setNotice('');
    try {
      const result = await retryOriginalArchives(userId, archiveId, controller.signal);
      if (!controller.signal.aborted && mountedRef.current) {
        if (result.queued > 0) {
          setNotice(`已提交 ${result.queued} 条原件归档补传任务，后台同步中，稍后自动刷新…`);
          await fetchList(currentFilters());
          if (mountedRef.current) {
            if (retryRefreshTimerRef.current !== null) {
              window.clearTimeout(retryRefreshTimerRef.current);
            }
            retryRefreshTimerRef.current = window.setTimeout(() => {
              retryRefreshTimerRef.current = null;
              if (mountedRef.current) {
                void fetchList(latestFiltersRef.current);
              }
            }, 2500);
          }
        } else {
          setNotice('当前没有需要补传的未归档原件。');
          await fetchList(currentFilters());
        }
      }
    } catch (problem) {
      if (!controller.signal.aborted && mountedRef.current) {
        setError(formatError(problem));
      }
    } finally {
      if (actionRequestRef.current === controller) actionRequestRef.current = null;
      if (mountedRef.current) setRetryingKey(null);
    }
  }

  const pendingOrFailedCount = (items ?? []).filter(item => item.archiveStatus !== 'archived').length;
  const hasScopedFilter = Boolean(scopedJobId || scopedProjectId);

  return (
    <div
      className="fixed inset-0 z-50 flex justify-end bg-slate-900/40 backdrop-blur-[1px]"
      onClick={event => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <aside
        role="dialog"
        aria-modal="true"
        aria-label="原件追溯记录"
        className="flex h-full w-full max-w-3xl flex-col bg-white shadow-2xl"
      >
        <div className="flex flex-wrap items-start justify-between gap-2 border-b border-slate-200 px-5 py-4">
          <div className="min-w-0">
            <h2 className="text-base font-semibold text-slate-900">原件追溯记录</h2>
            <p className="mt-0.5 text-xs text-slate-500">
              {isAdmin ? '查看全员上传的原始图纸、提交人、哈希与云盘归档状态。' : '查看本人提交的原始图纸、哈希与云盘归档状态。'}
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            {isAdmin && pendingOrFailedCount > 0 && (
              <button
                type="button"
                className={primaryBtn}
                disabled={retryingKey !== null}
                onClick={() => void handleRetry()}
              >
                {retryingKey === 'all' ? <LoaderCircle className="size-3.5 animate-spin" /> : <RotateCcw className="size-3.5" />}
                补传未归档原件
              </button>
            )}
            <button type="button" className={secondaryBtn} onClick={onClose} aria-label="关闭原件追溯">
              <X className="size-3.5" />关闭
            </button>
          </div>
        </div>

        <div className="space-y-2.5 border-b border-slate-200 bg-slate-50/70 px-5 py-3">
          <div className="flex flex-wrap items-center gap-2">
            <select
              aria-label="原件来源"
              value={source}
              onChange={event => {
                const next = event.currentTarget.value as OriginalArchiveSource | '';
                setSource(next);
                void fetchList(currentFilters({ source: next }));
              }}
              className="rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs text-slate-800 outline-none focus:border-blue-500"
            >
              <option value="">全部来源</option>
              <option value="ai_quote">AI 拆图报价</option>
              <option value="ai_bom">纯 BOM</option>
              <option value="internal_bom">CRM 内部 BOM</option>
            </select>
            <select
              aria-label="归档状态"
              value={status}
              onChange={event => {
                const next = event.currentTarget.value as OriginalArchiveStatus | '';
                setStatus(next);
                void fetchList(currentFilters({ status: next }));
              }}
              className="rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs text-slate-800 outline-none focus:border-blue-500"
            >
              <option value="">全部状态</option>
              <option value="archived">已归档</option>
              <option value="pending">待同步</option>
              <option value="failed">失败</option>
            </select>
            <form
              className="flex min-w-44 flex-1 items-center gap-1.5"
              onSubmit={event => {
                event.preventDefault();
                const nextQuery = queryInput.trim();
                setAppliedQuery(nextQuery);
                void fetchList(currentFilters({ query: nextQuery }));
              }}
            >
              <div className="relative flex-1">
                <Search className="pointer-events-none absolute top-1/2 left-2.5 size-3.5 -translate-y-1/2 text-slate-400" />
                <input
                  type="text"
                  value={queryInput}
                  onChange={event => setQueryInput(event.currentTarget.value)}
                  placeholder="搜索文件名、提交人、项目号或 SHA-256"
                  aria-label="搜索原件"
                  className="w-full rounded-lg border border-slate-300 bg-white py-1.5 pr-2.5 pl-8 text-xs text-slate-900 outline-none focus:border-blue-500"
                />
              </div>
              <button type="submit" className={secondaryBtn} disabled={loading}>查询</button>
            </form>
            <button
              type="button"
              className={secondaryBtn}
              disabled={loading}
              onClick={() => void fetchList(currentFilters())}
            >
              <RefreshCw className={`size-3.5 ${loading ? 'animate-spin' : ''}`} />刷新
            </button>
          </div>
          {hasScopedFilter && (
            <div className="flex flex-wrap items-center gap-2 text-xs">
              <span className="rounded-full bg-blue-100 px-2.5 py-0.5 font-medium text-blue-800">
                {scopedJobId ? '当前任务筛选' : '当前项目筛选'}
              </span>
              <button
                type="button"
                className="cursor-pointer font-medium text-blue-700 hover:underline"
                onClick={() => {
                  setScopedJobId('');
                  setScopedProjectId('');
                  void fetchList(currentFilters({ jobId: '', projectId: '' }));
                }}
              >
                查看全部原件
              </button>
            </div>
          )}
        </div>

        <div className="min-h-0 flex-1 overflow-y-auto px-5 py-4">
          {error && (
            <p role="alert" className="mb-3 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {error}
            </p>
          )}
          {notice && (
            <p role="status" className="mb-3 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs text-emerald-800">
              {notice}
            </p>
          )}
          {loading && items === null && (
            <p role="status" className="flex items-center gap-2 text-sm text-slate-600">
              <LoaderCircle className="size-4 animate-spin text-blue-600" />正在读取原件记录…
            </p>
          )}
          {items !== null && items.length === 0 && (
            <p className="rounded-lg border border-dashed border-slate-300 p-6 text-center text-sm text-slate-500">
              未找到符合条件的原件记录。
            </p>
          )}
          {items !== null && items.length > 0 && (
            <ul className="space-y-2.5" aria-label="原件列表">
              {items.map(item => {
                const statusMeta = STATUS_META[item.archiveStatus];
                const formatLabel = formatBadgeLabel(item);
                const canDownloadFromRemote = item.archiveStatus === 'archived' && Boolean(item.remoteFileId);
                const canDownload = item.hasLocalOriginal || canDownloadFromRemote;
                const submitted = Number.isFinite(Date.parse(item.submittedAt))
                  ? dateFormat.format(new Date(item.submittedAt))
                  : item.submittedAt;
                return (
                  <li key={item.id} className="rounded-xl border border-slate-200 bg-white p-3.5 shadow-2xs">
                    <div className="flex flex-wrap items-start justify-between gap-2">
                      <div className="min-w-0 flex-1 space-y-1">
                        <div className="flex flex-wrap items-center gap-1.5">
                          <span className="rounded bg-slate-900 px-1.5 py-0.5 font-mono text-[10px] font-semibold text-white">
                            {formatLabel}
                          </span>
                          <span className="break-all text-sm font-semibold text-slate-900">{item.originalName}</span>
                          <span className={`rounded-full px-2 py-0.5 text-[11px] font-medium ${statusMeta.className}`}>
                            {statusMeta.label}
                          </span>
                        </div>
                        <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-slate-600">
                          <span>{SOURCE_LABELS[item.source]}</span>
                          {item.refCode && <span className="font-mono text-slate-700">关联：{item.refCode}</span>}
                          <span>{formatFileSize(item.sizeBytes)}</span>
                          <span title={item.sha256} className="font-mono text-slate-500">
                            SHA-256: {item.sha256.slice(0, 12)}
                          </span>
                        </div>
                        <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-slate-500">
                          <span>提交人：{formatSubmitter(item)}</span>
                          {item.uploaderRole && <span>角色：{item.uploaderRole}</span>}
                          <time dateTime={item.submittedAt}>{submitted}</time>
                          {item.attempts > 0 && <span>重试：{item.attempts} 次</span>}
                        </div>
                        {item.lastError && (
                          <p className="rounded bg-red-50/70 px-2 py-1 text-[11px] text-red-700 break-all">
                            归档提示：{item.lastError}
                          </p>
                        )}
                        {!item.hasLocalOriginal && (
                          <p className="text-[11px] text-amber-700">
                            {canDownloadFromRemote ? '本地原件缺失，点击下载将从云盘拉取。' : '本地原件文件缺失。'}
                          </p>
                        )}
                      </div>
                      <div className="flex shrink-0 flex-wrap items-center gap-1.5">
                        {isAdmin && item.archiveStatus !== 'archived' && (
                          <button
                            type="button"
                            className={secondaryBtn}
                            disabled={retryingKey !== null}
                            onClick={() => void handleRetry(item.id)}
                          >
                            {retryingKey === item.id ? <LoaderCircle className="size-3.5 animate-spin" /> : <RotateCcw className="size-3.5" />}
                            重试归档
                          </button>
                        )}
                        <button
                          type="button"
                          className={secondaryBtn}
                          disabled={!canDownload || downloadingId === item.id}
                          onClick={() => void handleDownload(item)}
                        >
                          {downloadingId === item.id ? <LoaderCircle className="size-3.5 animate-spin" /> : <Download className="size-3.5" />}
                          下载原件
                        </button>
                      </div>
                    </div>
                  </li>
                );
              })}
            </ul>
          )}
        </div>
      </aside>
    </div>
  );
}
