import { useEffect, useRef, useState } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Download,
  LoaderCircle,
  Maximize2,
  X,
  ZoomIn,
  ZoomOut,
} from 'lucide-react';

const ZOOM_STEPS = [50, 75, 100, 150, 200, 300] as const;

export interface DrawingPagePreviewModalProps {
  title: string;
  pageCount: number;
  fileNames?: string[];
  fetchPage: (pageIndex: number, signal: AbortSignal) => Promise<Blob>;
  onClose: () => void;
}

type PageEntry = { url?: string; error?: string };

export function DrawingPagePreviewModal({
  title,
  pageCount,
  fileNames = [],
  fetchPage,
  onClose,
}: DrawingPagePreviewModalProps) {
  const safePageCount = Math.max(0, pageCount);
  const [pageIndex, setPageIndex] = useState(0);
  const [zoom, setZoom] = useState<number | 'fit'>('fit');
  const [retryCount, setRetryCount] = useState(0);
  const [pageCache, setPageCache] = useState<Record<number, PageEntry>>({});
  const objectUrlsRef = useRef<Map<number, string>>(new Map());
  const failedAttemptedRef = useRef<Set<string>>(new Set());

  const activeIndex = safePageCount > 0 ? Math.min(pageIndex, safePageCount - 1) : 0;
  const activeEntry = pageCache[activeIndex];
  const activeUrl = activeEntry?.url;
  const activeError = activeEntry?.error;

  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        event.stopPropagation();
        onClose();
      } else if (event.key === 'ArrowLeft' && safePageCount > 1) {
        setPageIndex(prev => Math.max(0, prev - 1));
      } else if (event.key === 'ArrowRight' && safePageCount > 1) {
        setPageIndex(prev => Math.min(safePageCount - 1, prev + 1));
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [onClose, safePageCount]);

  useEffect(() => {
    const urls = objectUrlsRef.current;
    return () => {
      for (const url of urls.values()) {
        URL.revokeObjectURL(url);
      }
      urls.clear();
    };
  }, []);

  useEffect(() => {
    if (safePageCount === 0) return;
    if (objectUrlsRef.current.has(activeIndex)) return;
    const attemptKey = `${activeIndex}:${retryCount}`;
    if (failedAttemptedRef.current.has(attemptKey)) return;

    const controller = new AbortController();
    fetchPage(activeIndex, controller.signal)
      .then(blob => {
        if (controller.signal.aborted) return;
        const url = URL.createObjectURL(blob);
        const existing = objectUrlsRef.current.get(activeIndex);
        if (existing) URL.revokeObjectURL(existing);
        objectUrlsRef.current.set(activeIndex, url);
        setPageCache(prev => ({ ...prev, [activeIndex]: { url } }));
      })
      .catch(error => {
        if (controller.signal.aborted) return;
        failedAttemptedRef.current.add(attemptKey);
        const msg = error instanceof Error
          ? error.message
          : '未能加载该任务的渲染图页（可能为旧版历史记录）。';
        setPageCache(prev => ({ ...prev, [activeIndex]: { error: msg } }));
      });
    return () => {
      controller.abort();
    };
  }, [activeIndex, fetchPage, retryCount, safePageCount]);

  function handleRetry() {
    setPageCache(prev => {
      const next = { ...prev };
      delete next[activeIndex];
      return next;
    });
    setRetryCount(prev => prev + 1);
  }

  function handleDownloadCurrent() {
    if (!activeUrl) return;
    const link = document.createElement('a');
    link.href = activeUrl;
    const safeName = title.replace(/[\\/:*?"<>|]/g, '_');
    link.download = `${safeName}_第${activeIndex + 1}页.png`;
    document.body.append(link);
    try {
      link.click();
    } finally {
      link.remove();
    }
  }

  function stepZoom(direction: -1 | 1) {
    setZoom(prev => {
      const current = prev === 'fit' ? 100 : prev;
      const idx = ZOOM_STEPS.findIndex(step => step >= current);
      const baseIdx = idx === -1 ? ZOOM_STEPS.length - 1 : idx;
      const nextIdx = Math.max(0, Math.min(ZOOM_STEPS.length - 1, baseIdx + direction));
      return ZOOM_STEPS[nextIdx];
    });
  }

  const fileLabel = fileNames.length > 0 ? fileNames.join('、') : '';

  return (
    <div
      className="fixed inset-0 z-[60] flex items-center justify-center bg-slate-900/70 p-3 backdrop-blur-xs sm:p-5"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label={`原图预览：${title}`}
        onClick={event => event.stopPropagation()}
        className="flex h-[90vh] w-full max-w-6xl flex-col overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-2xl"
      >
        <header className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-4 py-3">
          <div className="min-w-0 flex-1">
            <h3 className="truncate text-sm font-semibold text-slate-900">
              原图预览 · {title}
            </h3>
            {fileLabel && (
              <p className="truncate text-xs text-slate-500" title={fileLabel}>
                {fileLabel}
              </p>
            )}
          </div>

          <div className="flex flex-wrap items-center gap-1.5">
            <div className="inline-flex items-center gap-1 rounded-lg border border-slate-200 bg-white px-1.5 py-1 text-xs">
              <button
                type="button"
                aria-label="缩小"
                onClick={() => stepZoom(-1)}
                className="rounded p-1 text-slate-600 hover:bg-slate-100 hover:text-slate-900 disabled:opacity-40"
                disabled={zoom === ZOOM_STEPS[0]}
              >
                <ZoomOut className="size-3.5" />
              </button>
              <select
                aria-label="缩放比例"
                value={zoom === 'fit' ? 'fit' : String(zoom)}
                onChange={event => {
                  const val = event.target.value;
                  setZoom(val === 'fit' ? 'fit' : Number(val));
                }}
                className="cursor-pointer bg-transparent px-1 font-medium text-slate-700 outline-none"
              >
                <option value="fit">适应宽度</option>
                {ZOOM_STEPS.map(step => (
                  <option key={step} value={step}>
                    {step}%
                  </option>
                ))}
              </select>
              <button
                type="button"
                aria-label="放大"
                onClick={() => stepZoom(1)}
                className="rounded p-1 text-slate-600 hover:bg-slate-100 hover:text-slate-900 disabled:opacity-40"
                disabled={zoom === ZOOM_STEPS[ZOOM_STEPS.length - 1]}
              >
                <ZoomIn className="size-3.5" />
              </button>
              <button
                type="button"
                aria-label="适应宽度"
                onClick={() => setZoom('fit')}
                className="rounded p-1 text-slate-600 hover:bg-slate-100 hover:text-slate-900"
                title="适应宽度"
              >
                <Maximize2 className="size-3.5" />
              </button>
            </div>

            <button
              type="button"
              onClick={handleDownloadCurrent}
              disabled={!activeUrl}
              className="inline-flex cursor-pointer items-center gap-1 rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-100 disabled:cursor-not-allowed disabled:opacity-50"
            >
              <Download className="size-3.5" />
              下载当前页
            </button>
            <button
              type="button"
              aria-label="关闭原图预览"
              onClick={onClose}
              className="inline-flex size-8 cursor-pointer items-center justify-center rounded-lg border border-slate-200 bg-white text-slate-600 hover:bg-slate-100 hover:text-slate-900"
            >
              <X className="size-4" />
            </button>
          </div>
        </header>

        <div className="min-h-0 flex-1 overflow-auto bg-slate-100/90 p-4">
          {safePageCount === 0 ? (
            <div className="flex h-full items-center justify-center text-sm text-slate-500">
              该任务没有可预览的渲染图页。
            </div>
          ) : activeError ? (
            <div className="flex h-full flex-col items-center justify-center gap-3 text-center">
              <p className="max-w-md text-sm text-red-700">{activeError}</p>
              <button
                type="button"
                onClick={handleRetry}
                className="rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50"
              >
                重试加载
              </button>
            </div>
          ) : !activeUrl ? (
            <div className="flex h-full items-center justify-center gap-2 text-sm text-slate-600">
              <LoaderCircle className="size-5 animate-spin text-blue-600" />
              <span>正在加载第 {activeIndex + 1} 页图页…</span>
            </div>
          ) : (
            <div className="flex min-h-full items-start justify-center">
              <img
                src={activeUrl}
                alt={`${title} 第 ${activeIndex + 1} 页`}
                className={`rounded-lg border border-slate-200 bg-white shadow-sm ${zoom === 'fit' ? 'h-auto max-w-full' : 'max-w-none'}`}
                style={zoom === 'fit' ? undefined : { width: `${zoom}%` }}
              />
            </div>
          )}
        </div>

        {safePageCount > 1 && (
          <footer className="flex flex-wrap items-center justify-center gap-2 border-t border-slate-200 bg-white px-4 py-2.5 text-xs">
            <button
              type="button"
              onClick={() => setPageIndex(prev => Math.max(0, prev - 1))}
              disabled={activeIndex === 0}
              className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-slate-300 bg-white px-2.5 py-1 font-medium text-slate-700 hover:bg-slate-50 disabled:cursor-not-allowed disabled:opacity-40"
            >
              <ChevronLeft className="size-3.5" />
              上一页
            </button>
            <div className="flex flex-wrap items-center justify-center gap-1">
              {Array.from({ length: safePageCount }, (_, idx) => (
                <button
                  key={idx}
                  type="button"
                  aria-current={idx === activeIndex ? 'page' : undefined}
                  onClick={() => setPageIndex(idx)}
                  className={`min-w-7 cursor-pointer rounded-md px-2 py-1 font-medium tabular-nums ${
                    idx === activeIndex
                      ? 'bg-blue-600 text-white'
                      : 'border border-slate-200 bg-white text-slate-700 hover:bg-slate-100'
                  }`}
                >
                  {idx + 1}
                </button>
              ))}
            </div>
            <button
              type="button"
              onClick={() => setPageIndex(prev => Math.min(safePageCount - 1, prev + 1))}
              disabled={activeIndex >= safePageCount - 1}
              className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-slate-300 bg-white px-2.5 py-1 font-medium text-slate-700 hover:bg-slate-50 disabled:cursor-not-allowed disabled:opacity-40"
            >
              下一页
              <ChevronRight className="size-3.5" />
            </button>
            <span className="ml-2 text-slate-500 tabular-nums">
              第 {activeIndex + 1} / {safePageCount} 页
            </span>
          </footer>
        )}
      </div>
    </div>
  );
}
