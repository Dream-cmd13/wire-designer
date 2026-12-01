import { useEffect, useRef, useState } from 'react';
import {
  Check,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  ChevronUp,
  Copy,
  ExternalLink,
  FileText,
  ImageOff,
  Maximize2,
  X,
} from 'lucide-react';
import {
  extractFilenameFromUrl,
  extractHostFromUrl,
  formatFacetValue,
  formatShopPrice,
  formatWebsitePrice,
  groupPhotos,
  SHOP_ALL_FACETS,
  WEBSITE_GROUP_FACETS,
  type PhotoGroup,
  type ShopPriceMode,
  type ShopRow,
  type WebsiteRow,
} from './snapshotData';

export type ConnectorDetailPaneProps =
  | {
      source: 'website';
      row: WebsiteRow | null;
      groupIndex: number;
      thumbs: Record<string, string>;
    }
  | {
      source: 'shop';
      row: ShopRow | null;
      priceMode: ShopPriceMode;
      thumbs: Record<string, string>;
    };

interface LightboxState {
  items: { src: string; href: string; title: string; subtitle?: string }[];
  index: number;
}

function ImageLightbox({
  lightbox,
  onClose,
  onChangeIndex,
}: {
  lightbox: LightboxState;
  onClose: () => void;
  onChangeIndex: (nextIndex: number) => void;
}) {
  useEffect(() => {
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        onClose();
      } else if (event.key === 'ArrowLeft' && lightbox.items.length > 1) {
        onChangeIndex((lightbox.index - 1 + lightbox.items.length) % lightbox.items.length);
      } else if (event.key === 'ArrowRight' && lightbox.items.length > 1) {
        onChangeIndex((lightbox.index + 1) % lightbox.items.length);
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [lightbox.index, lightbox.items.length, onChangeIndex, onClose]);

  const current = lightbox.items[lightbox.index];
  if (!current) return null;

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label={current.title}
      className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/80 p-4 backdrop-blur-xs"
      onClick={onClose}
    >
      <div
        className="relative flex max-h-[90vh] w-full max-w-4xl flex-col overflow-hidden rounded-xl border border-slate-700 bg-slate-900 text-slate-100 shadow-2xl"
        onClick={(event) => event.stopPropagation()}
      >
        <div className="flex items-center justify-between gap-3 border-b border-slate-800 px-4 py-3">
          <div className="min-w-0">
            <h3 className="truncate text-sm font-semibold text-white">{current.title}</h3>
            {current.subtitle && (
              <p className="truncate text-xs text-slate-400">{current.subtitle}</p>
            )}
          </div>
          <div className="flex shrink-0 items-center gap-2">
            {lightbox.items.length > 1 && (
              <span className="rounded bg-slate-800 px-2 py-0.5 text-xs tabular-nums text-slate-300">
                {lightbox.index + 1} / {lightbox.items.length}
              </span>
            )}
            <a
              href={current.href}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1 rounded-md border border-slate-700 bg-slate-800 px-2.5 py-1 text-xs font-medium text-slate-200 transition-colors hover:bg-slate-700 hover:text-white"
            >
              <span>打开原图</span>
              <ExternalLink className="h-3.5 w-3.5" aria-hidden="true" />
            </a>
            <button
              type="button"
              onClick={onClose}
              aria-label="关闭大图预览"
              className="flex h-8 w-8 cursor-pointer items-center justify-center rounded-md text-slate-400 transition-colors hover:bg-slate-800 hover:text-white"
            >
              <X className="h-4 w-4" aria-hidden="true" />
            </button>
          </div>
        </div>

        <div className="relative flex min-h-72 flex-1 items-center justify-center bg-white p-4">
          <img
            src={current.src}
            alt={current.title}
            referrerPolicy="no-referrer"
            className="max-h-[72vh] max-w-full object-contain"
          />
          {lightbox.items.length > 1 && (
            <>
              <button
                type="button"
                aria-label="上一张预览图"
                onClick={() =>
                  onChangeIndex((lightbox.index - 1 + lightbox.items.length) % lightbox.items.length)
                }
                className="absolute left-3 top-1/2 flex h-9 w-9 -translate-y-1/2 cursor-pointer items-center justify-center rounded-full border border-slate-200 bg-white/90 text-slate-700 shadow-md transition hover:bg-white hover:text-slate-950"
              >
                <ChevronLeft className="h-5 w-5" aria-hidden="true" />
              </button>
              <button
                type="button"
                aria-label="下一张预览图"
                onClick={() => onChangeIndex((lightbox.index + 1) % lightbox.items.length)}
                className="absolute right-3 top-1/2 flex h-9 w-9 -translate-y-1/2 cursor-pointer items-center justify-center rounded-full border border-slate-200 bg-white/90 text-slate-700 shadow-md transition hover:bg-white hover:text-slate-950"
              >
                <ChevronRight className="h-5 w-5" aria-hidden="true" />
              </button>
            </>
          )}
        </div>
      </div>
    </div>
  );
}

function GalleryStage({
  code,
  group,
  onOpenLightbox,
}: {
  code: string;
  group: PhotoGroup;
  onOpenLightbox: () => void;
}) {
  const [retryIndex, setRetryIndex] = useState(0);
  const [loadFailed, setLoadFailed] = useState(false);

  const activeSrc =
    retryIndex === 0 ? group.displaySrc : group.alternates[retryIndex - 1] ?? group.displaySrc;

  const handleError = () => {
    if (retryIndex < group.alternates.length) {
      setRetryIndex((prev) => prev + 1);
    } else {
      setLoadFailed(true);
    }
  };

  if (loadFailed) {
    return (
      <div className="flex h-44 flex-col items-center justify-center gap-1.5 rounded-lg border border-dashed border-slate-200 bg-slate-50 px-4 text-center">
        <ImageOff className="h-6 w-6 text-slate-400" aria-hidden="true" />
        <p className="text-xs text-slate-500">图片加载失败，请打开原图或备用来源</p>
      </div>
    );
  }

  return (
    <button
      type="button"
      onClick={onOpenLightbox}
      title="点击放大查看图片"
      className="group relative flex h-44 w-full cursor-zoom-in items-center justify-center overflow-hidden rounded-lg border border-slate-200 bg-white p-2 transition-colors hover:border-blue-300"
    >
      <img
        src={activeSrc}
        alt={`${code} · ${group.role}`}
        referrerPolicy="no-referrer"
        onError={handleError}
        className="max-h-full max-w-full object-contain transition-transform duration-200 group-hover:scale-[1.03]"
      />
      <span className="pointer-events-none absolute right-2 bottom-2 inline-flex items-center gap-1 rounded-md bg-slate-900/70 px-2 py-0.5 text-[11px] font-medium text-white opacity-0 transition-opacity group-hover:opacity-100">
        <Maximize2 className="h-3 w-3" aria-hidden="true" />
        放大
      </span>
    </button>
  );
}

function PhotoGallery({
  code,
  groups,
  onOpenLightbox,
}: {
  code: string;
  groups: PhotoGroup[];
  onOpenLightbox: (startIndex: number) => void;
}) {
  const [photoIndex, setPhotoIndex] = useState(0);

  if (!groups.length) {
    return (
      <section className="space-y-1.5" aria-label="产品图片">
        <h3 className="text-xs font-semibold tracking-wide text-slate-700">产品图片</h3>
        <div className="flex h-24 items-center justify-center rounded-lg border border-dashed border-slate-200 bg-slate-50/70 text-xs text-slate-400">
          暂无料号图片或系列参考图
        </div>
      </section>
    );
  }

  const safeIndex = Math.min(photoIndex, groups.length - 1);
  const activeGroup = groups[safeIndex];

  return (
    <section className="space-y-2" aria-label="产品图片">
      <div className="flex items-center justify-between gap-2">
        <h3 className="text-xs font-semibold tracking-wide text-slate-700">产品图片</h3>
        <div className="flex items-center gap-2 text-xs text-slate-500">
          <span>
            {activeGroup.role} · {safeIndex + 1} / {groups.length}
          </span>
          <a
            href={activeGroup.preferred}
            target="_blank"
            rel="noopener noreferrer"
            className="inline-flex items-center gap-0.5 font-medium text-blue-600 hover:text-blue-700 hover:underline"
          >
            <span>打开原图</span>
            <ExternalLink className="h-3 w-3" aria-hidden="true" />
          </a>
        </div>
      </div>

      <div className="relative">
        <GalleryStage
          key={`${code}:${safeIndex}`}
          code={code}
          group={activeGroup}
          onOpenLightbox={() => onOpenLightbox(safeIndex)}
        />
        {groups.length > 1 && (
          <>
            <button
              type="button"
              aria-label="上一张"
              disabled={safeIndex === 0}
              onClick={() => setPhotoIndex((prev) => Math.max(0, prev - 1))}
              className="absolute left-2 top-1/2 flex h-7 w-7 -translate-y-1/2 cursor-pointer items-center justify-center rounded-full border border-slate-200 bg-white/95 text-slate-700 shadow-xs transition hover:border-blue-300 hover:text-blue-700 disabled:cursor-default disabled:opacity-35"
            >
              <ChevronLeft className="h-4 w-4" aria-hidden="true" />
            </button>
            <button
              type="button"
              aria-label="下一张"
              disabled={safeIndex + 1 >= groups.length}
              onClick={() => setPhotoIndex((prev) => Math.min(groups.length - 1, prev + 1))}
              className="absolute right-2 top-1/2 flex h-7 w-7 -translate-y-1/2 cursor-pointer items-center justify-center rounded-full border border-slate-200 bg-white/95 text-slate-700 shadow-xs transition hover:border-blue-300 hover:text-blue-700 disabled:cursor-default disabled:opacity-35"
            >
              <ChevronRight className="h-4 w-4" aria-hidden="true" />
            </button>
          </>
        )}
      </div>

      {groups.length > 1 && (
        <div className="flex items-center justify-between gap-2">
          <button
            type="button"
            disabled={safeIndex === 0}
            onClick={() => setPhotoIndex((prev) => Math.max(0, prev - 1))}
            className="cursor-pointer rounded-md border border-slate-200 bg-white px-2.5 py-1 text-xs font-medium text-slate-700 transition hover:bg-slate-50 disabled:cursor-default disabled:opacity-40"
          >
            上一张
          </button>
          <div className="flex items-center gap-1.5" aria-label="图片切换指示器">
            {groups.map((item, idx) => (
              <button
                key={`${item.preferred}-${idx}`}
                type="button"
                aria-label={`查看第 ${idx + 1} 张图片`}
                aria-pressed={idx === safeIndex}
                onClick={() => setPhotoIndex(idx)}
                className={`h-1.5 cursor-pointer rounded-full transition-all ${
                  idx === safeIndex ? 'w-5 bg-blue-600' : 'w-1.5 bg-slate-300 hover:bg-slate-400'
                }`}
              />
            ))}
          </div>
          <button
            type="button"
            disabled={safeIndex + 1 >= groups.length}
            onClick={() => setPhotoIndex((prev) => Math.min(groups.length - 1, prev + 1))}
            className="cursor-pointer rounded-md border border-slate-200 bg-white px-2.5 py-1 text-xs font-medium text-slate-700 transition hover:bg-slate-50 disabled:cursor-default disabled:opacity-40"
          >
            下一张
          </button>
        </div>
      )}

      {activeGroup.alternates.length > 0 && (
        <details className="rounded-md border border-slate-200 bg-slate-50/70 px-2.5 py-1.5 text-xs text-slate-600">
          <summary className="cursor-pointer font-medium text-slate-700">
            同路径备用来源 ({activeGroup.alternates.length})
          </summary>
          <div className="mt-1.5 flex flex-wrap gap-x-3 gap-y-1">
            {activeGroup.alternates.map((url) => (
              <a
                key={url}
                href={url}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-0.5 text-blue-600 hover:underline"
              >
                <span>{extractHostFromUrl(url)}</span>
                <ExternalLink className="h-3 w-3" aria-hidden="true" />
              </a>
            ))}
          </div>
        </details>
      )}
    </section>
  );
}

function ExtraPictureTile({
  url,
  alt,
  label,
}: {
  url: string;
  alt: string;
  label: string;
}) {
  const [hidden, setHidden] = useState(false);

  return (
    <a
      href={url}
      target="_blank"
      rel="noopener noreferrer"
      aria-label={label}
      className="flex flex-col justify-between gap-1.5 rounded-md border border-slate-200 bg-white p-1.5 text-xs text-slate-700 transition-colors hover:border-blue-300 hover:text-blue-700"
    >
      {!hidden && (
        <img
          src={url}
          alt={alt}
          loading="lazy"
          referrerPolicy="no-referrer"
          onError={() => setHidden(true)}
          className="h-24 w-full object-contain"
        />
      )}
      <span className="inline-flex items-center justify-between gap-1 text-[11px] font-medium text-blue-600">
        <span className="truncate">{label}</span>
        <ExternalLink className="h-3 w-3 shrink-0" aria-hidden="true" />
      </span>
    </a>
  );
}

function ExtraPicturesSection({
  code,
  urls,
  title,
  caption,
  thumbs,
}: {
  code: string;
  urls: string[] | undefined;
  title: string;
  caption: string;
  thumbs: Record<string, string>;
}) {
  if (!urls?.length) return null;

  return (
    <details className="rounded-lg border border-slate-200 bg-slate-50/70 px-3 py-2 text-xs">
      <summary className="cursor-pointer font-semibold text-slate-700">
        {title} · {urls.length} 张
      </summary>
      <p className="mt-1 text-slate-500">{caption}</p>
      <div className="mt-2 grid grid-cols-2 gap-2 sm:grid-cols-3">
        {urls.map((url, idx) => (
          <ExtraPictureTile
            key={`${url}-${idx}`}
            url={thumbs[url] || url}
            alt={`${code} · ${title} ${idx + 1}`}
            label={`图 ${idx + 1} · 原图`}
          />
        ))}
      </div>
    </details>
  );
}

function CopyCodeButton({ code }: { code: string }) {
  const [copied, setCopied] = useState(false);
  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    return () => {
      if (timerRef.current) clearTimeout(timerRef.current);
    };
  }, []);

  const handleCopy = async () => {
    try {
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(code);
      } else {
        const input = document.createElement('input');
        input.value = code;
        document.body.appendChild(input);
        input.select();
        document.execCommand('copy');
        document.body.removeChild(input);
      }
      setCopied(true);
      if (timerRef.current) clearTimeout(timerRef.current);
      timerRef.current = setTimeout(() => setCopied(false), 1600);
    } catch {
      // 忽略剪贴板权限拒绝
    }
  };

  return (
    <button
      type="button"
      onClick={() => void handleCopy()}
      aria-label={copied ? '已复制料号' : '复制料号'}
      title="复制料号"
      className={`inline-flex shrink-0 cursor-pointer items-center gap-1 rounded-md border px-2 py-1 text-xs font-medium transition-colors ${
        copied
          ? 'border-emerald-200 bg-emerald-50 text-emerald-700'
          : 'border-slate-200 bg-white text-slate-600 hover:border-blue-300 hover:bg-blue-50/60 hover:text-blue-700'
      }`}
    >
      {copied ? (
        <>
          <Check className="h-3.5 w-3.5" aria-hidden="true" />
          <span>已复制</span>
        </>
      ) : (
        <>
          <Copy className="h-3.5 w-3.5" aria-hidden="true" />
          <span>复制料号</span>
        </>
      )}
    </button>
  );
}

type DetailContentProps =
  | {
      source: 'website';
      row: WebsiteRow;
      groupIndex: number;
      thumbs: Record<string, string>;
    }
  | {
      source: 'shop';
      row: ShopRow;
      priceMode: ShopPriceMode;
      thumbs: Record<string, string>;
    };

function DetailContent(props: DetailContentProps) {
  const { source, row, thumbs } = props;
  const [showAllParams, setShowAllParams] = useState(false);
  const [lightbox, setLightbox] = useState<LightboxState | null>(null);

  const photoGroups = groupPhotos(row.photos, thumbs);

  const openPhotoLightbox = (startIndex: number) => {
    if (!photoGroups.length) return;
    setLightbox({
      items: photoGroups.map((group) => ({
        src: group.displaySrc,
        href: group.preferred,
        title: `${row.code} · ${group.role}`,
        subtitle: extractHostFromUrl(group.preferred),
      })),
      index: startIndex,
    });
  };

  const openDrawingLightbox = (src: string, href: string, name: string) => {
    setLightbox({
      items: [
        {
          src,
          href,
          title: `${row.code} · ${name}`,
          subtitle: '二维图纸首页预览',
        },
      ],
      index: 0,
    });
  };

  let breadcrumb: string;
  let subtitle: string | undefined;
  let drawingHeading: string;
  let drawingPreviewSrc: string | undefined;
  let drawingPreviewHref: string | undefined;
  let drawingPreviewName = '二维图纸';
  let drawingFiles: { name: string; url: string }[] = [];
  let paramPairs: { key: string; value: string }[];

  if (props.source === 'website') {
    const r = props.row as WebsiteRow;
    breadcrumb = r.sub ? `${r.c} / ${r.sub}` : r.c;
    drawingHeading = '产品图纸';
    const previewFile = r.f.find(([, url]) => Boolean(thumbs[url]));
    if (previewFile) {
      drawingPreviewName = previewFile[0];
      drawingPreviewHref = previewFile[1];
      drawingPreviewSrc = thumbs[previewFile[1]];
    }
    drawingFiles = r.f.map(([name, url]) => ({ name, url }));

    const preferredKeys = Array.from(
      new Set([
        ...(WEBSITE_GROUP_FACETS[props.groupIndex] ?? []),
        '额定电流',
        '额定电压',
        ...Object.keys(r.a),
      ]),
    ).filter((key) => Boolean(r.a[key]?.length));

    paramPairs = preferredKeys.map((key) => ({
      key,
      value: r.a[key].map(formatFacetValue).join(' / '),
    }));
  } else {
    const r = props.row as ShopRow;
    breadcrumb = r.sub ? `${r.cat} / ${r.sub}` : r.cat;
    subtitle = r.name;
    drawingHeading = '二维图纸';
    if (r.file) {
      const fileName = extractFilenameFromUrl(r.file, '二维图纸');
      drawingFiles = [{ name: fileName, url: r.file }];
      if (thumbs[r.file]) {
        drawingPreviewName = fileName;
        drawingPreviewHref = r.file;
        drawingPreviewSrc = thumbs[r.file];
      }
    }

    const sortedEntries = Object.entries(r.a).sort(([a], [b]) => {
      const idxA = SHOP_ALL_FACETS.indexOf(a);
      const idxB = SHOP_ALL_FACETS.indexOf(b);
      return (idxA === -1 ? 99 : idxA) - (idxB === -1 ? 99 : idxB);
    });
    paramPairs = sortedEntries.map(([key, vals]) => ({
      key,
      value: vals.join(' / '),
    }));
  }

  const visibleParams = showAllParams ? paramPairs : paramPairs.slice(0, 6);
  const isSeriesSource = source === 'website';

  return (
    <div className="space-y-4">
      {/* 头部：分类面包屑 + 料号 + 复制 */}
      <div className="space-y-1.5 border-b border-slate-100 pb-3">
        <p className="text-xs font-medium text-slate-500">{breadcrumb}</p>
        <div className="flex flex-wrap items-start justify-between gap-2">
          <h2 className="min-w-0 font-mono text-xl font-bold tracking-tight text-slate-900 break-all">
            {row.code}
          </h2>
          <CopyCodeButton code={row.code} />
        </div>
        {subtitle && <p className="text-xs leading-relaxed text-slate-600">{subtitle}</p>}
      </div>

      {/* 价格展示区 */}
      {props.source === 'website' ? (
        <div className="rounded-lg border border-blue-100 bg-gradient-to-r from-blue-50/90 to-slate-50 px-3.5 py-2.5">
          <div className="flex items-center justify-between gap-2">
            <span className="text-xs font-medium text-slate-600">官网参考面价</span>
            <span className="rounded bg-white/90 px-1.5 py-0.5 text-[11px] font-medium text-slate-500 ring-1 ring-slate-200/80">
              非实时报价
            </span>
          </div>
          <div className="mt-1 flex items-baseline gap-1.5">
            <strong className="text-2xl font-bold tabular-nums text-slate-900">
              {formatWebsitePrice((props.row as WebsiteRow).p)}
            </strong>
            {(props.row as WebsiteRow).p > 0 && (props.row as WebsiteRow).u && (
              <span className="text-xs font-medium text-slate-500">
                / {(props.row as WebsiteRow).u}
              </span>
            )}
          </div>
        </div>
      ) : (
        <div className="grid grid-cols-2 gap-2.5">
          {(['face', 'floor'] as const).map((mode) => {
            const shopRow = props.row as ShopRow;
            const active = props.priceMode === mode;
            const label = mode === 'face' ? '商品面价' : '最低售价（内部）';
            return (
              <div
                key={mode}
                className={`rounded-lg border px-3 py-2.5 transition-colors ${
                  active
                    ? 'border-blue-200 bg-blue-50/75 ring-1 ring-blue-100'
                    : 'border-slate-200 bg-slate-50/70'
                }`}
              >
                <div className="flex items-center justify-between gap-1">
                  <span className="text-[11px] font-medium text-slate-600">
                    {label}
                    {shopRow.u ? ` / ${shopRow.u}` : ''}
                  </span>
                  {mode === 'floor' && (
                    <span className="rounded bg-amber-100/80 px-1.5 py-0.5 text-[10px] font-semibold text-amber-800">
                      内部
                    </span>
                  )}
                </div>
                <strong className="mt-1 block text-lg font-bold tabular-nums text-slate-900">
                  {formatShopPrice(shopRow[mode])}
                </strong>
              </div>
            );
          })}
        </div>
      )}

      {/* 产品图片画廊 */}
      <PhotoGallery code={row.code} groups={photoGroups} onOpenLightbox={openPhotoLightbox} />

      {/* 扩展详情图 / 同编码参考图 */}
      <ExtraPicturesSection
        code={row.code}
        urls={row.detailsPics}
        title={isSeriesSource ? '系列详情图' : '商品详情图'}
        caption={
          isSeriesSource
            ? '来自官网系列商品详情，适用于该系列。'
            : '来自商城该料号的商品详情。'
        }
        thumbs={thumbs}
      />
      <ExtraPicturesSection
        code={row.code}
        urls={row.shopPics}
        title="商城同编码参考图"
        caption="来自商城同编码料号。型号、变体和外观对应关系待业务确认。"
        thumbs={thumbs}
      />

      {/* 产品图纸 / 二维图纸 */}
      <section className="space-y-2" aria-label={drawingHeading}>
        <h3 className="text-xs font-semibold tracking-wide text-slate-700">{drawingHeading}</h3>
        {drawingPreviewSrc && drawingPreviewHref && (
          <button
            type="button"
            onClick={() =>
              openDrawingLightbox(drawingPreviewSrc, drawingPreviewHref, drawingPreviewName)
            }
            title="点击放大查看图纸首页"
            className="group relative flex h-44 w-full cursor-zoom-in items-center justify-center overflow-hidden rounded-lg border border-slate-200 bg-slate-50/80 p-2 transition-colors hover:border-blue-300"
          >
            <img
              src={drawingPreviewSrc}
              alt={`${drawingPreviewName} 第一页`}
              className="max-h-full max-w-full object-contain"
            />
            <span className="pointer-events-none absolute right-2 bottom-2 inline-flex items-center gap-1 rounded-md bg-slate-900/70 px-2 py-0.5 text-[11px] font-medium text-white opacity-0 transition-opacity group-hover:opacity-100">
              <Maximize2 className="h-3 w-3" aria-hidden="true" />
              放大图纸
            </span>
          </button>
        )}

        {drawingFiles.length > 0 ? (
          <div className="space-y-1.5">
            {drawingFiles.map((file) => (
              <a
                key={file.url}
                href={file.url}
                target="_blank"
                rel="noopener noreferrer"
                className="flex items-center justify-between gap-2 rounded-lg border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-medium text-slate-700 transition-colors hover:border-blue-300 hover:bg-blue-50/60 hover:text-blue-700"
              >
                <span className="inline-flex min-w-0 items-center gap-2">
                  <FileText className="h-4 w-4 shrink-0 text-blue-600" aria-hidden="true" />
                  <span className="truncate">{file.name}</span>
                </span>
                <span className="inline-flex shrink-0 items-center gap-1 font-semibold text-blue-600">
                  <span>{source === 'website' ? '打开' : '打开原图'}</span>
                  <ExternalLink className="h-3.5 w-3.5" aria-hidden="true" />
                </span>
              </a>
            ))}
          </div>
        ) : (
          <p className="rounded-lg border border-dashed border-slate-200 bg-slate-50/70 px-3 py-2.5 text-xs text-slate-400">
            {source === 'website' ? '暂无关联图纸' : '暂无外发供应商图纸'}
          </p>
        )}
      </section>

      {/* 选型参数 */}
      <section className="space-y-2" aria-label="选型参数">
        <div className="flex items-center justify-between gap-2">
          <h3 className="text-xs font-semibold tracking-wide text-slate-700">选型参数</h3>
          {paramPairs.length > 6 && (
            <button
              type="button"
              onClick={() => setShowAllParams((prev) => !prev)}
              className="inline-flex cursor-pointer items-center gap-1 text-xs font-medium text-blue-600 hover:text-blue-700 hover:underline"
            >
              {showAllParams ? (
                <>
                  <span>收起参数</span>
                  <ChevronUp className="h-3.5 w-3.5" aria-hidden="true" />
                </>
              ) : (
                <>
                  <span>
                    {source === 'website'
                      ? `全部 ${paramPairs.length} 项参数`
                      : `查看其余 ${paramPairs.length - 6} 项参数`}
                  </span>
                  <ChevronDown className="h-3.5 w-3.5" aria-hidden="true" />
                </>
              )}
            </button>
          )}
        </div>

        {visibleParams.length > 0 ? (
          <dl className="grid grid-cols-2 gap-2">
            {visibleParams.map(({ key, value }) => (
              <div
                key={key}
                className="rounded-md border border-slate-100 bg-slate-50/80 px-2.5 py-2"
              >
                <dt className="text-[11px] text-slate-500">{key}</dt>
                <dd className="mt-0.5 text-xs font-medium text-slate-800 break-words">{value}</dd>
              </div>
            ))}
          </dl>
        ) : (
          <p className="rounded-lg border border-dashed border-slate-200 bg-slate-50/70 px-3 py-2.5 text-xs text-slate-400">
            暂无结构化规格
          </p>
        )}
      </section>

      {lightbox && (
        <ImageLightbox
          lightbox={lightbox}
          onClose={() => setLightbox(null)}
          onChangeIndex={(nextIndex) =>
            setLightbox((prev) => (prev ? { ...prev, index: nextIndex } : null))
          }
        />
      )}
    </div>
  );
}

export function ConnectorDetailPane(props: ConnectorDetailPaneProps) {
  if (!props.row) {
    return (
      <div className="flex h-full min-h-64 flex-col items-center justify-center rounded-xl border border-slate-200 bg-white p-6 text-center shadow-2xs">
        <h3 className="text-sm font-semibold text-slate-700">料号详情</h3>
        <p className="mt-1.5 text-xs text-slate-500">
          {props.source === 'website'
            ? '匹配到料号后在这里查看图纸和价格。'
            : '选中一个匹配料号后，在这里查看资料。'}
        </p>
      </div>
    );
  }

  return (
    <aside
      aria-live="polite"
      aria-label="料号详情"
      className="h-full overflow-y-auto rounded-xl border border-slate-200 bg-white p-4 shadow-2xs"
    >
      {props.source === 'website' ? (
        <DetailContent
          key={`website:${props.row.code}`}
          source="website"
          row={props.row}
          groupIndex={props.groupIndex}
          thumbs={props.thumbs}
        />
      ) : (
        <DetailContent
          key={`shop:${props.row.code}`}
          source="shop"
          row={props.row}
          priceMode={props.priceMode}
          thumbs={props.thumbs}
        />
      )}
    </aside>
  );
}
