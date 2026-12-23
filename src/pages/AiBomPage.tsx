import { withRequestId } from '@/lib/aiRequestError';
import { DrawingPagePreviewModal } from '@/components/ai/DrawingPagePreviewModal';
import { OriginalArchivesDrawer } from '@/components/ai/OriginalArchivesDrawer';
import { RevisionDiffModal } from '@/components/ai/RevisionDiffModal';
import { RunCostSummaryBar } from '@/components/ai/RunCostSummaryBar';
import { ConfirmToast } from '@/components/shared/ConfirmToast';
import { DeleteConfirmToast } from '@/components/shared/DeleteConfirmToast';
import { memo, useCallback, useEffect, useId, useMemo, useRef, useState, useSyncExternalStore, useTransition, type FormEvent } from 'react';
import {
  AlertTriangle,
  ArrowDown,
  ArrowUp,
  Check,
  CheckCircle2,
  ChevronDown,
  ChevronRight,
  Clock,
  Copy,
  Download,
  FileSpreadsheet,
  FileText,
  FolderOpen,
  GitCompareArrows,
  Image as ImageIcon,
  Layers,
  LoaderCircle,
  PanelLeftClose,
  PanelLeftOpen,
  Play,
  RefreshCw,
  RotateCcw,
  Search,
  SlidersHorizontal,
  Trash2,
  UploadCloud,
  X,
} from 'lucide-react';
import {
  AI_QUOTE_JOB_STAGE_LABELS,
  AI_QUOTE_JOB_STATUS_LABELS,
  AI_QUOTE_REASONING_EFFORT_LABELS,
  DEFAULT_AI_QUOTE_REASONING_EFFORT,
  PROJECT_STATUS_LABELS,
  type AiQuoteJobStage,
  type AiQuoteReasoningEffort,
  type OriginalArchiveSource,
} from '@/lib/aiQuote';
import {
  AI_BOM_DEPTH_LABELS,
  type AiBomDepth,
  BOM_AUDIT_STATUS_LABELS,
  buildProjectAggregatedBomWorkbook,
  buildProjectBomJsonPayload,
  buildSingleBomWorkbook,
  buildSingleBomJsonPayload,
  cancelAiBomJob,
  copyTextToClipboard,
  createAiBomProject,
  deleteAiBomJob,
  deleteAiBomProject,
  downloadBomXlsx,
  downloadBomJson,
  fetchAiBomPageBlob,
  getAiBomJob,
  getAiBomProject,
  listAiBomJobRevisions,
  listAiBomJobs,
  listAiBomProjects,
  reviseAiBomJob,
  type AiBomRevision,
  type AiBomRevisionRow,
  runAiBomProjectAction,
  submitAiBomJob,
  uploadAiBomProjectItem,
  type AiBomAggregatedMaterial,
  type AiBomAuditFinding,
  type AiBomCriticModelKey,
  type AiBomJobDetail,
  type AiBomJobSummary,
  type AiBomMaterialItem,
  type AiBomModelKey,
  type AiBomProject,
  type AiBomProjectHistory,
  type AiBomProjectItem,
  type AiBomProjectOptions,
  type AiBomResult,
} from '@/lib/aiBom';
import {
  AI_QUOTE_ACCEPT,
  DRAWING_ACCEPT,
  MAX_DRAWING_BYTES,
  MAX_PROJECT_DRAWINGS,
  SUPPORTED_DRAWING_RE,
  detectProjectImportIntent,
  drawingImportMessage,
  extractDroppedEntries,
  importAiQuoteSources,
  isAiQuoteDrawing,
  projectImportReasonText,
  type DroppedEntries,
  type ImportedDrawingBundle,
} from '@/lib/aiQuoteFiles';

const primaryBtn = 'inline-flex cursor-pointer items-center justify-center gap-1.5 rounded-lg bg-blue-600 px-3.5 py-2 text-sm font-medium text-white shadow-xs transition-all hover:bg-blue-700 active:scale-[0.99] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-600 disabled:cursor-not-allowed disabled:bg-slate-300 disabled:shadow-none';
const secondaryBtn = 'inline-flex cursor-pointer items-center justify-center gap-1.5 rounded-lg border border-slate-300/90 bg-white px-3 py-2 text-sm font-medium text-slate-700 shadow-2xs transition-colors hover:border-slate-400/80 hover:bg-slate-50 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-600 disabled:cursor-not-allowed disabled:opacity-50';
const compactBtn = 'inline-flex cursor-pointer items-center justify-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-xs font-medium text-slate-700 transition-colors hover:border-slate-300 hover:bg-slate-100 focus-visible:outline-2 focus-visible:outline-blue-600 disabled:cursor-not-allowed disabled:opacity-50';
const fieldCls = 'mt-1 block w-full rounded-lg border border-slate-300/90 bg-white px-3 py-1.5 text-sm text-slate-900 shadow-2xs outline-none transition-colors focus:border-blue-500 focus:ring-2 focus:ring-blue-100 disabled:bg-slate-50 disabled:text-slate-400';
const inlineTableInputCls = 'w-full rounded-md border border-transparent bg-transparent px-2 py-1 text-xs text-slate-900 outline-none transition-colors hover:border-slate-200 hover:bg-slate-50/90 focus:border-blue-500 focus:bg-white focus:ring-2 focus:ring-blue-100 disabled:bg-transparent disabled:text-slate-600';

const MODEL_LABELS: Record<AiBomModelKey, string> = {
  auto: '自动优选（优先 GPT）',
  gemini: 'Gemini',
  gpt: 'GPT',
};
const CRITIC_LABELS: Record<AiBomCriticModelKey, string> = {
  auto: '自动（同主模型独立复核·推荐）',
  same: '同主模型独立复核',
  gemini: 'Gemini 复核（自动中档）',
  gpt: 'GPT 复核',
};
const VERDICT_META = {
  pass: { label: '复核通过', badge: 'bg-emerald-100 text-emerald-800' },
  needs_review: { label: '建议人工复核', badge: 'bg-amber-100 text-amber-900' },
  high_risk: { label: '高风险 · 存在阻断项', badge: 'bg-red-100 text-red-800' },
} as const;
const STATUS_BADGE: Record<string, string> = {
  draft: 'bg-slate-100 text-slate-600',
  queued: 'bg-slate-100 text-slate-700',
  running: 'bg-blue-100 text-blue-800',
  completed: 'bg-emerald-50 text-emerald-700 ring-1 ring-inset ring-emerald-200/70',
  partial_failed: 'bg-amber-50 text-amber-800 ring-1 ring-inset ring-amber-200/80',
  failed: 'bg-red-50 text-red-700 ring-1 ring-inset ring-red-200/80',
  cancelled: 'bg-slate-100 text-slate-500',
};
const STATUS_DOT: Record<string, string> = {
  draft: 'bg-slate-400',
  queued: 'bg-slate-400',
  running: 'bg-blue-600',
  completed: 'bg-emerald-500',
  partial_failed: 'bg-amber-500',
  failed: 'bg-red-500',
  cancelled: 'bg-slate-400',
};
const BOM_STAGE_LABELS: Record<string, string> = {
  ...AI_QUOTE_JOB_STAGE_LABELS,
  draft: '草稿待启动',
  analyzing: '视觉拆图提取 BOM',
  auditing: '反方视觉复核 BOM',
  building: '汇总纯 BOM 结构',
};
const FINDING_ORDER = { blocker: 0, warning: 1, info: 2 } as const;
const FINDING_BADGE = {
  blocker: 'bg-red-100 text-red-800',
  warning: 'bg-amber-100 text-amber-900',
  info: 'bg-sky-100 text-sky-800',
} as const;
const FINDING_LABEL = { blocker: '阻断', warning: '警告', info: '提示' } as const;
const SOURCE_TAG_BADGE: Record<AiBomMaterialItem['sourceTag'], string> = {
  图纸BOM: 'bg-slate-100 text-slate-700',
  隐含辅料: 'bg-violet-100 text-violet-800',
  备选: 'bg-slate-100 text-slate-500',
  客供: 'bg-cyan-100 text-cyan-800',
};
const dateFormat = new Intl.DateTimeFormat('zh-CN', {
  month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hour12: false,
});
const directoryInputProps = { webkitdirectory: '' } as Record<string, string>;

interface DraftGroup {
  id: string;
  files: File[];
  partNo: string;
  title: string;
  notes: string;
  qtyPerSet: number;
  quantity: number;
  included: boolean;
}

interface ProjectUploadState {
  phase: 'creating' | 'uploading' | 'starting';
  currentIndex: number;
  total: number;
  currentGroupId: string | null;
  uploadedIds: string[];
}

const DEFAULT_PROJECT_OPTIONS: AiBomProjectOptions = {
  name: '',
  quantityMode: 'set',
  setQuantity: 1,
  notes: '',
  modelKey: 'auto',
  criticModelKey: 'auto',
  reasoningEffort: DEFAULT_AI_QUOTE_REASONING_EFFORT,
  analysisDepth: 'smart',
};

function isActiveStatus(status: string) {
  return status === 'queued' || status === 'running';
}

function errorMessage(error: unknown) {
  return error instanceof Error ? error.message : '纯 BOM 服务暂不可用，请稍后再试。';
}

function formatFileSize(bytes: number) {
  if (bytes >= 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  if (bytes >= 1024) return `${Math.max(1, Math.round(bytes / 1024))} KB`;
  return `${bytes} B`;
}

function formatStage(stage: string) {
  return BOM_STAGE_LABELS[stage] ?? stage;
}

function materialRowClass(item: AiBomMaterialItem) {
  if (item.auditSeverity === 'blocker') return 'bg-red-50/70';
  if (item.auditSeverity === 'warning' || item.style === 'warn') return 'bg-amber-50/70';
  if (item.customerSupplied || item.style === 'muted' || !item.isMainMaterial) return 'bg-slate-50/60 text-slate-500';
  if (item.style === 'uv') return 'bg-violet-50/40';
  return 'bg-white';
}

export function BomReviewStatus({ result, version }: { result: AiBomResult; version?: number }) {
  const { routing, appliedPatches, rejectedPatches, audit } = result;
  const label = version ? '人工修订，已执行本地规则，未重新调用反方'
    : routing?.cacheHit ? '复用历史分析，本次未调用模型'
    : routing?.fastPath ? '受控纯表解析，未调用模型'
    : audit.status === 'auto_passed' ? '规则直通，未调用反方'
    : audit.status === 'failed' ? '复核失败'
    : audit.status === 'skipped' ? '快速档未复核'
    : result.analysisDepth === 'smart' ? '已升级复核' : '反方复核完成';
  return <div className="space-y-1 rounded-lg bg-slate-50 px-3 py-2 text-xs leading-5 text-slate-700">
    <strong>{label}</strong>{version != null && <> · 版本 {version}</>}
    {routing ? <>{routing.extractionEffort && <> · 提取 {routing.extractionEffort}</>}
      {routing.criticExecuted && <> · 反方 {result.criticModelLabel} / {routing.criticEffort}</>}
      {routing.escalationReasons.length > 0 && <p>{routing.escalationReasons.join('、')}</p>}
    </> : ' · 路由无记录'}
    {appliedPatches ? <details>
      <summary className="cursor-pointer">已修正 {appliedPatches.length} 项 · 未采用 {rejectedPatches?.length ?? 0} 项</summary>
      {appliedPatches.map(change => <p key={change.evidenceId}>
        第 {change.targetIndex + 1} 行 · {change.location} · 净量 {change.before.netQty} → {change.after.netQty}
        {' · '}含余量 {change.before.cutQty} → {change.after.cutQty}
      </p>)}
      {rejectedPatches?.map((change, i) => <p key={i}>
        {change.targetIndex == null ? '图纸' : '第 ' + (change.targetIndex + 1) + ' 行'}的建议未通过证据校验，请人工核实。
      </p>)}
    </details> : ' · 修正无记录'}
  </div>;
}

const AuditAndQuestions = memo(function AuditAndQuestions({
  summary,
  questions,
  findings,
  manualReview = false,
  defaultExpanded,
  compact = false,
}: {
  summary: string | null;
  questions: string[];
  findings: (AiBomAuditFinding & { itemKey?: string; partNo?: string })[];
  manualReview?: boolean;
  defaultExpanded?: boolean;
  compact?: boolean;
}) {
  const { ordered, blockerFindings, warningCount, infoCount } = useMemo(() => {
    const ordered = [...findings].sort((a, b) => FINDING_ORDER[a.severity] - FINDING_ORDER[b.severity]);
    return {
      ordered,
      blockerFindings: ordered.filter(item => item.severity === 'blocker'),
      warningCount: ordered.filter(item => item.severity === 'warning').length,
      infoCount: ordered.filter(item => item.severity === 'info').length,
    };
  }, [findings]);
  const totalDetails = ordered.length + questions.length;
  const detailsId = useId();
  const [expanded, setExpanded] = useState(() => defaultExpanded ?? (!compact && totalDetails <= 3));

  if (!summary && !questions.length && !findings.length && !manualReview) return null;

  return (
    <div className="rounded-lg border border-amber-200 bg-amber-50/50">
      <div className="flex flex-wrap items-center justify-between gap-1.5 px-2.5 py-1.5 sm:px-3">
        <div className="flex flex-wrap items-center gap-2 text-xs">
          <span className="inline-flex items-center gap-1.5 font-semibold text-amber-950">
            <AlertTriangle className="h-4 w-4 shrink-0 text-amber-600" />
            反方复核与工程疑点
          </span>
          {blockerFindings.length > 0 && (
            <span className="rounded-full bg-red-100 px-2 py-0.5 text-[11px] font-semibold tabular-nums text-red-800">
              {blockerFindings.length} 阻断
            </span>
          )}
          {warningCount > 0 && (
            <span className="rounded-full bg-amber-200/80 px-2 py-0.5 text-[11px] font-semibold tabular-nums text-amber-950">
              {warningCount} 警告
            </span>
          )}
          {infoCount > 0 && (
            <span className="rounded-full bg-sky-100 px-2 py-0.5 text-[11px] font-medium tabular-nums text-sky-800">
              {infoCount} 提示
            </span>
          )}
          {questions.length > 0 && (
            <span className="rounded-full bg-white/90 px-2 py-0.5 text-[11px] font-medium tabular-nums text-slate-700 ring-1 ring-inset ring-amber-200">
              {questions.length} 项待确认
            </span>
          )}
        </div>
        {totalDetails > 0 && (
          <button
            type="button"
            onClick={() => setExpanded(prev => !prev)}
            aria-expanded={expanded}
            aria-controls={expanded ? detailsId : undefined}
            className="inline-flex min-h-7 cursor-pointer items-center gap-1 rounded-md border border-amber-300/80 bg-white px-2.5 text-xs font-medium text-amber-950 transition-colors hover:bg-amber-100/70 focus-visible:outline-2 focus-visible:outline-amber-600"
          >
            {expanded ? <ChevronDown className="h-3.5 w-3.5" /> : <ChevronRight className="h-3.5 w-3.5" />}
            {expanded ? '收起复核详情' : `展开复核详情（${totalDetails} 项）`}
          </button>
        )}
      </div>

      {summary ? (
        <p className={`border-t border-amber-200/60 px-3.5 py-2 text-xs leading-5 text-slate-700 ${expanded ? '' : 'line-clamp-2'}`}>
          {summary}
        </p>
      ) : (
        manualReview && !questions.length && !ordered.length && (
          <p className="border-t border-amber-200/60 px-3.5 py-2 text-xs leading-5 text-slate-700">
            当前结果已标记需人工复核，请对照原始图纸核实关键规格与用量。
          </p>
        )
      )}

      {!expanded && blockerFindings.length > 0 && (
        <ul className="divide-y divide-red-100 border-t border-red-200/70 bg-red-50/50 px-3">
          {(compact ? blockerFindings.slice(0, 2) : blockerFindings).map((finding, index) => (
            <li key={`blocker-${finding.category}-${finding.targetIndex ?? 'd'}-${index}`} className="flex flex-wrap items-baseline gap-x-2 gap-y-0.5 py-1.5 text-xs/5">
              <div className="flex flex-wrap items-baseline gap-x-1.5">
                <span className={`rounded px-1.5 py-0.5 font-semibold ${FINDING_BADGE.blocker}`}>阻断</span>
                <span className="font-semibold text-slate-900">{finding.origin === 'rule' && '规则提示 · '}{finding.category}</span>
                {finding.partNo && (
                  <span className="rounded bg-slate-100 px-1.5 py-0.5 text-slate-600">
                    {finding.itemKey ? `${finding.itemKey} · ` : ''}{finding.partNo}
                  </span>
                )}
                {finding.targetType === 'material' && finding.targetIndex !== null && (
                  <span className="rounded bg-white/80 px-1.5 py-0.5 text-slate-600">
                    物料 #{finding.targetIndex + 1}
                  </span>
                )}
              </div>
              <p className={`min-w-0 flex-[1_1_16rem] wrap-anywhere text-slate-700 ${compact ? 'line-clamp-1' : ''}`}>{finding.issue}</p>
            </li>
          ))}
        </ul>
      )}

      {expanded && totalDetails > 0 && (
        <div
          id={detailsId}
          role={compact ? 'region' : undefined}
          aria-label={compact ? '复核详情' : undefined}
          tabIndex={compact ? 0 : undefined}
          className={`space-y-2 border-t border-amber-200/70 px-3.5 py-2 ${compact ? 'max-h-[min(32vh,16rem)] overflow-y-auto overscroll-y-contain focus-visible:outline-2 focus-visible:outline-amber-600' : ''}`}
        >
          {ordered.length > 0 && (
            <div className="divide-y divide-amber-200/70">
              {ordered.map((finding, index) => (
                <div key={`${finding.category}-${finding.targetIndex ?? 'd'}-${index}`} className="py-2 text-xs wrap-anywhere">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className={`rounded px-1.5 py-0.5 font-semibold ${FINDING_BADGE[finding.severity]}`}>
                      {FINDING_LABEL[finding.severity]}
                    </span>
                    <span className="font-semibold text-slate-900">{finding.origin === 'rule' && '规则提示 · '}{finding.category}</span>
                    {finding.partNo && (
                      <span className="rounded bg-slate-100 px-1.5 py-0.5 text-slate-600">
                        {finding.itemKey ? `${finding.itemKey} · ` : ''}{finding.partNo}
                      </span>
                    )}
                    {finding.targetType === 'material' && finding.targetIndex !== null && (
                      <span className="text-slate-500">物料 #{finding.targetIndex + 1}</span>
                    )}
                  </div>
                  <p className="mt-1 leading-5 text-slate-800">{finding.issue}</p>
                  {finding.evidence && <p className="mt-0.5 leading-5 text-slate-500">依据：{finding.evidence}</p>}
                  {finding.suggestion && <p className="mt-0.5 leading-5 text-blue-700">建议：{finding.suggestion}</p>}
                </div>
              ))}
            </div>
          )}
          {questions.length > 0 && (
            <div className="border-t border-amber-200/70 py-2">
              <div className="mb-1.5 text-[11px] font-semibold text-amber-950">待工程确认问题（{questions.length} 项）</div>
              <ul className="list-disc space-y-1.5 pl-4 text-xs leading-5 text-slate-700">
                {questions.map((question, index) => (
                  <li key={`${index}-${question}`}>{question}</li>
                ))}
              </ul>
            </div>
          )}
        </div>
      )}
    </div>
  );
});

function isMeaningfulMeta(value?: string | null) {
  const trimmed = value?.trim();
  return Boolean(trimmed && trimmed !== '未指定' && trimmed !== '-' && trimmed !== '—' && trimmed !== 'N/A');
}

const BomItemsTable = memo(function BomItemsTable({ items }: { items: AiBomMaterialItem[] }) {
  const [expandedNotes, setExpandedNotes] = useState<Set<number>>(() => new Set());

  function toggleNote(index: number) {
    setExpandedNotes(prev => {
      const next = new Set(prev);
      if (next.has(index)) next.delete(index);
      else next.add(index);
      return next;
    });
  }

  return (
    <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white">
      <table className="w-full divide-y divide-slate-200 text-left text-xs">
        <thead className="bg-slate-50 text-slate-600">
          <tr>
            <th className="w-9 whitespace-nowrap px-2.5 py-2.5 text-center font-semibold">#</th>
            <th className="whitespace-nowrap px-2.5 py-2.5 font-semibold">类别</th>
            <th className="min-w-44 whitespace-nowrap px-2.5 py-2.5 font-semibold">规格型号 / 品牌</th>
            <th className="w-12 whitespace-nowrap px-2 py-2.5 text-center font-semibold">单位</th>
            <th className="whitespace-nowrap px-2.5 py-2.5 text-right font-semibold">净用量</th>
            <th className="whitespace-nowrap px-2.5 py-2.5 text-right font-semibold">含余量</th>
            <th className="whitespace-nowrap px-2.5 py-2.5 font-semibold">来源 / 复核</th>
            <th className="min-w-36 whitespace-nowrap px-2.5 py-2.5 font-semibold">备注</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {items.map((item, index) => {
            const hasBrand = isMeaningfulMeta(item.brand);
            const hasColor = isMeaningfulMeta(item.colorOrCode);
            const noteText = item.note?.trim() ?? '';
            const isLongNote = noteText.length > 36 || noteText.includes('\n');
            const noteExpanded = expandedNotes.has(index);
            return (
              <tr key={`${item.spec}-${item.unit}-${index}`} className={`${materialRowClass(item)} align-top transition-colors hover:bg-slate-50/80`}>
                <td className="whitespace-nowrap px-2.5 py-2.5 text-center font-mono text-slate-400">{index + 1}</td>
                <td className="whitespace-nowrap px-2.5 py-2.5 font-medium text-slate-800">{item.category}</td>
                <td className="px-2.5 py-2.5">
                  <div className="font-semibold text-slate-900 wrap-anywhere">{item.spec}</div>
                  {(hasBrand || hasColor) && (
                    <div className="mt-1 flex flex-wrap items-center gap-1.5 text-[11px] text-slate-500">
                      {hasBrand && (
                        <span className="rounded bg-slate-100 px-1.5 py-0.2 font-medium text-slate-700">
                          {item.brand}
                        </span>
                      )}
                      {hasColor && <span className="wrap-anywhere">{item.colorOrCode}</span>}
                    </div>
                  )}
                </td>
                <td className="whitespace-nowrap px-2 py-2.5 text-center font-mono text-slate-600">{item.unit}</td>
                <td className="whitespace-nowrap px-2.5 py-2.5 text-right font-mono tabular-nums text-slate-700">
                  <div>{item.netQty}</div>
                  {item.drawingQty && (
                    <div className="mt-0.5 font-sans text-[10px] text-slate-400" title={`图纸标注：${item.drawingQty}`}>
                      图注 {item.drawingQty}
                    </div>
                  )}
                </td>
                <td className="whitespace-nowrap px-2.5 py-2.5 text-right font-mono font-semibold tabular-nums text-slate-900">
                  {item.cutQty}
                </td>
                <td className="whitespace-nowrap px-2.5 py-2.5">
                  <div className="flex flex-wrap items-center gap-1">
                    <span className={`inline-flex rounded px-1.5 py-0.5 text-[11px] font-medium ${SOURCE_TAG_BADGE[item.sourceTag]}`}>
                      {item.sourceTag}
                    </span>
                    {item.auditSeverity ? (
                      <span className={`inline-flex rounded px-1.5 py-0.5 text-[11px] font-semibold ${FINDING_BADGE[item.auditSeverity]}`}>
                        {FINDING_LABEL[item.auditSeverity]}
                      </span>
                    ) : (
                      <span className="text-[11px] text-slate-500">{BOM_AUDIT_STATUS_LABELS[item.auditStatus]}</span>
                    )}
                  </div>
                </td>
                <td className="max-w-52 px-2.5 py-2.5 text-slate-600">
                  {noteText ? (
                    <div>
                      <p
                        className={`leading-5 wrap-anywhere ${isLongNote && !noteExpanded ? 'line-clamp-2' : 'whitespace-pre-line'}`}
                        title={noteText}
                      >
                        {noteText}
                      </p>
                      {isLongNote && (
                        <button
                          type="button"
                          onClick={() => toggleNote(index)}
                          className="mt-0.5 cursor-pointer text-[11px] font-medium text-blue-600 hover:underline"
                        >
                          {noteExpanded ? '收起' : '展开全部'}
                        </button>
                      )}
                    </div>
                  ) : (
                    <span className="text-slate-300">—</span>
                  )}
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
});

const aggregateControl = 'inline-flex min-h-8 cursor-pointer items-center justify-center gap-1.5 rounded-md border border-slate-300 bg-white px-2.5 text-xs font-medium text-slate-700 hover:bg-blue-50 hover:text-blue-800 focus-visible:outline-2 focus-visible:outline-blue-500 disabled:cursor-default disabled:opacity-50';

function needsMaterialReview(row: AiBomAggregatedMaterial) {
  return row.auditStatus === 'needs_review' || row.style === 'warn' || row.auditSeverity === 'blocker';
}

function updateExpandedKeys(previous: Set<string>, keys: string[], expand: boolean) {
  const next = new Set(previous);
  for (const key of keys) {
    if (expand) next.add(key);
    else next.delete(key);
  }
  return next;
}

const AggregatedBomRow = memo(function AggregatedBomRow({
  row, setMode, expanded, onToggle,
}: {
  row: AiBomAggregatedMaterial;
  setMode: boolean;
  expanded: boolean;
  onToggle: (key: string, expand: boolean) => void;
}) {
  const detailId = useId();
  const hasBrand = isMeaningfulMeta(row.brand);
  const hasColor = isMeaningfulMeta(row.colorOrCode);
  const label = `${expanded ? '收起' : '展开'} ${row.spec} 子图来源`;
  const partNos = row.partNos.join('、');
  const toggle = () => onToggle(row.materialKey, !expanded);

  return (
    <>
      <tr className={expanded ? 'bg-blue-50' : row.customerSupplied ? 'bg-slate-50/70 hover:bg-slate-100' : 'bg-white hover:bg-slate-50'}>
        <td className={`border-l-2 pl-1 ${expanded ? 'border-blue-500' : 'border-transparent'}`}>
          <button
            type="button"
            onClick={toggle}
            aria-expanded={expanded}
            aria-controls={expanded ? detailId : undefined}
            aria-label={label}
            className={`flex size-7 cursor-pointer items-center justify-center rounded-md hover:bg-blue-100 hover:text-blue-800 focus-visible:outline-2 focus-visible:outline-blue-500 ${expanded ? 'text-blue-700' : 'text-slate-500'}`}
          >
            {expanded ? <ChevronDown className="size-4" /> : <ChevronRight className="size-4" />}
          </button>
        </td>
        <td className="px-2 py-2 font-mono font-semibold text-slate-600">{row.materialCode}</td>
        <td className="px-2 py-2 wrap-anywhere text-slate-700">{row.category}</td>
        <td className="px-2 py-2">
          <div className="text-sm/5 font-semibold wrap-anywhere text-slate-900">{row.spec}</div>
          {(hasBrand || hasColor) && (
            <div className="flex flex-wrap items-baseline gap-x-2 text-xs/4 text-slate-600">
              {hasBrand && <span className="font-medium wrap-anywhere">{row.brand}</span>}
              {hasColor && <span className="wrap-anywhere">{row.colorOrCode}</span>}
            </div>
          )}
        </td>
        <td className="px-1 py-2 text-center font-mono wrap-anywhere text-slate-600">{row.unit}</td>
        {setMode && (
          <td className="px-2 py-2 text-right font-mono tabular-nums wrap-anywhere">
            <div className="text-sm/5 font-semibold text-slate-900">{row.setCutQty ?? '—'}</div>
            <div className="text-[11px] text-slate-600">净 {row.setNetQty ?? '—'}</div>
          </td>
        )}
        <td className="px-2 py-2 text-right font-mono tabular-nums wrap-anywhere">
          <div className="text-sm/5 font-semibold text-blue-800">{row.orderCutQty}</div>
          <div className="text-[11px] text-slate-600">净 {row.orderNetQty}</div>
        </td>
        <td className="px-2 py-2">
          <div className="flex flex-wrap items-center gap-1">
            <span className={`rounded px-1.5 py-0.5 text-[11px] font-medium ${SOURCE_TAG_BADGE[row.sourceTag]}`}>{row.sourceTag}</span>
            {needsMaterialReview(row) && (
              <span
                title={(row.riskNotes ?? []).join('；') || '存在复核风险，请展开子图核对'}
                className={`inline-flex items-center gap-1 rounded px-1.5 py-0.5 text-[11px] font-medium ${row.auditSeverity === 'blocker' ? FINDING_BADGE.blocker : FINDING_BADGE.warning}`}
              >
                <AlertTriangle className="size-3" />需复核
              </span>
            )}
          </div>
        </td>
        <td className="py-2 pr-2">
          <button
            type="button"
            onClick={toggle}
            aria-expanded={expanded}
            aria-controls={expanded ? detailId : undefined}
            aria-label={`${label}（${row.itemCount} 张）`}
            title={partNos}
            className={`flex min-h-7 max-w-full cursor-pointer items-center gap-1.5 rounded-md px-1.5 text-left leading-4 text-blue-800 hover:bg-blue-100 focus-visible:outline-2 focus-visible:outline-blue-500 ${expanded ? 'bg-blue-100' : 'bg-blue-50/80'}`}
          >
            <span className="shrink-0 font-medium tabular-nums">{row.itemCount} 张</span>
            {row.partNos[0] && <span className="min-w-0 truncate font-mono text-slate-600">{row.partNos[0]}</span>}
          </button>
        </td>
      </tr>
      {expanded && (
        <tr id={detailId} className="bg-blue-50/50">
          <td colSpan={setMode ? 9 : 8} className="border-l-2 border-blue-500 px-4 py-2.5">
            <div className="text-xs font-semibold text-slate-700">子图用量构成（{row.breakdown.length} 条）</div>
            {!!row.riskNotes?.length && (
              <p className="mt-1 border-l-2 border-amber-400 pl-2 text-xs/5 wrap-anywhere text-amber-900">
                风险提示：{row.riskNotes.join('；')}
              </p>
            )}
            <ul className="mt-1 grid grid-cols-[repeat(auto-fit,minmax(14rem,1fr))] gap-x-4">
              {row.breakdown.map((part, index) => (
                <li key={`${part.jobId}-${index}`} className="min-w-0 border-t border-blue-100 py-1.5 text-xs/5">
                  <div className="font-semibold wrap-anywhere text-slate-800">{part.itemKey} · {part.partNo}
                    {part.sourceIndex != null && ' · 第 ' + (part.sourceIndex + 1) + ' 行'}</div>
                  {isMeaningfulMeta(part.colorOrCode) && <div className="wrap-anywhere text-slate-600">{part.colorOrCode}</div>}
                  <div className="font-mono tabular-nums wrap-anywhere text-slate-700">
                    净 {part.netQty} / 含余量 {part.cutQty} × {setMode ? `${part.qtyPerSet}/套` : `${part.quantity} 件`}
                  </div>
                </li>
              ))}
            </ul>
          </td>
        </tr>
      )}
    </>
  );
});

const AggregatedBomTable = memo(function AggregatedBomTable({
  rows, setMode, running, completedCount, itemCount, onSwitchToItems,
}: {
  rows: AiBomAggregatedMaterial[];
  setMode: boolean;
  running: boolean;
  completedCount: number;
  itemCount: number;
  onSwitchToItems: () => void;
}) {
  const [keyword, setKeyword] = useState('');
  const [categoryFilter, setCategoryFilter] = useState('');
  const [reviewOnly, setReviewOnly] = useState(false);
  const [expandedKeys, setExpandedKeys] = useState<Set<string>>(() => new Set());
  const [sourcesPending, startSourcesTransition] = useTransition();
  const searchRef = useRef<HTMLInputElement>(null);

  const { categoryCounts, categoryOptions, materials } = useMemo(() => {
    const categoryCounts = new Map<string, number>();
    const materials = rows.map(row => {
      if (row.category) categoryCounts.set(row.category, (categoryCounts.get(row.category) ?? 0) + 1);
      return {
        row,
        needsReview: needsMaterialReview(row),
        searchFields: [row.materialCode, row.category, row.spec, row.brand, row.colorOrCode, ...row.partNos]
          .map(value => value.toLowerCase()),
      };
    });
    const categoryOptions = Array.from(categoryCounts, ([category, count]) => (
      <option key={category} value={category}>{category}（{count}）</option>
    ));
    return { categoryCounts, categoryOptions, materials };
  }, [rows]);

  const activeCategory = categoryCounts.has(categoryFilter) ? categoryFilter : '';
  const normalizedKeyword = keyword.trim().toLowerCase();
  const filteredRows = useMemo(() => materials.filter(({ row, needsReview, searchFields }) => (
    (!activeCategory || row.category === activeCategory)
    && (!reviewOnly || needsReview)
    && (!normalizedKeyword || searchFields.some(field => field.includes(normalizedKeyword)))
  )).map(({ row }) => row), [materials, activeCategory, reviewOnly, normalizedKeyword]);

  const toggleKey = useCallback((key: string, expand: boolean) => {
    setExpandedKeys(prev => updateExpandedKeys(prev, [key], expand));
  }, []);

  const allFilteredExpanded = filteredRows.length > 0 && filteredRows.every(row => expandedKeys.has(row.materialKey));
  function toggleFilteredSources() {
    const keys = filteredRows.map(row => row.materialKey);
    const expand = !allFilteredExpanded;
    startSourcesTransition(() => {
      setExpandedKeys(prev => updateExpandedKeys(prev, keys, expand));
    });
  }

  function clearFilters() {
    setKeyword('');
    setCategoryFilter('');
    setReviewOnly(false);
  }

  if (!rows.length) {
    return running ? (
      <div className="flex flex-col items-center gap-2 rounded-lg border border-dashed border-blue-200 bg-blue-50/40 p-6 text-center">
        <LoaderCircle className="size-5 animate-spin text-blue-600" />
        <p className="text-sm font-medium text-slate-800">整套拆解进行中（已完成 {completedCount}/{itemCount} 张子图）</p>
        <p className="text-xs text-slate-600">全部子图完成后将自动按规格、单位和客供汇总。</p>
        <button type="button" onClick={onSwitchToItems} className={aggregateControl}>查看逐图明细 BOM</button>
      </div>
    ) : (
      <p className="rounded-lg border border-dashed border-slate-300 p-6 text-center text-sm text-slate-600">暂无可汇总的物料明细。</p>
    );
  }

  return (
    <div className="@container">
      <div className="sticky top-0 z-20 flex flex-wrap items-center gap-x-2 gap-y-1.5 rounded-t-lg border border-slate-200 bg-slate-50/95 p-2 backdrop-blur-xs @min-[810px]:h-12 @min-[810px]:flex-nowrap @min-[810px]:py-0">
        <div className="relative min-w-36 flex-[1_1_12rem] sm:max-w-64">
          <Search className="pointer-events-none absolute top-1/2 left-2.5 size-3.5 -translate-y-1/2 text-slate-500" />
          <input
            ref={searchRef}
            type="text"
            value={keyword}
            onChange={event => setKeyword(event.target.value)}
            placeholder="搜索规格、品牌或图号"
            aria-label="筛选汇总物料"
            className="h-8 w-full rounded-md border border-slate-300 bg-white pr-8 pl-8 text-xs text-slate-900 focus-visible:outline-2 focus-visible:outline-blue-500"
          />
          {keyword && (
            <button
              type="button"
              aria-label="清除搜索"
              onClick={() => {
                setKeyword('');
                searchRef.current?.focus();
              }}
              className="absolute top-0.5 right-0.5 flex size-7 cursor-pointer items-center justify-center rounded text-slate-500 hover:bg-blue-50 hover:text-slate-900 focus-visible:outline-2 focus-visible:outline-blue-500"
            >
              <X className="size-3.5" />
            </button>
          )}
        </div>
        <select
          aria-label="物料类别"
          value={activeCategory}
          onChange={event => setCategoryFilter(event.target.value)}
          className={`${aggregateControl} max-w-44`}
        >
          <option value="">全部类别（{rows.length}）</option>
          {categoryOptions}
        </select>
        <label className="inline-flex min-h-8 cursor-pointer items-center gap-1.5 whitespace-nowrap px-1 text-xs font-medium text-slate-700">
          <input
            type="checkbox"
            checked={reviewOnly}
            onChange={event => setReviewOnly(event.target.checked)}
            className="size-3.5 cursor-pointer accent-blue-600 focus-visible:outline-2 focus-visible:outline-blue-500"
          />
          只看需复核
        </label>
        <span role="status" className="ml-auto whitespace-nowrap text-xs tabular-nums text-slate-600">
          {filteredRows.length} / {rows.length} 项
        </span>
        {(keyword || activeCategory || reviewOnly) && filteredRows.length > 0 && (
          <button type="button" onClick={clearFilters} className={aggregateControl}>清空筛选</button>
        )}
        <button
          type="button"
          onClick={toggleFilteredSources}
          aria-busy={sourcesPending}
          disabled={sourcesPending || !filteredRows.length}
          className={`${aggregateControl} min-w-28 whitespace-nowrap`}
        >
          {sourcesPending && <LoaderCircle className="size-3.5 motion-safe:animate-spin" />}
          {sourcesPending ? '更新来源中…' : allFilteredExpanded ? '收起全部来源' : '展开全部来源'}
        </button>
      </div>
      {filteredRows.length === 0 ? (
        <div className="flex flex-col items-center gap-2 rounded-b-lg border border-t-0 border-slate-200 p-6 text-sm text-slate-600">
          <p>没有匹配的物料</p>
          <button type="button" onClick={clearFilters} className={aggregateControl}>清空筛选</button>
        </div>
      ) : (
        <div
          role="region"
          aria-label="汇总物料表格"
          tabIndex={0}
          className="overflow-x-auto rounded-b-lg border border-t-0 border-slate-200 bg-white focus-visible:outline-2 focus-visible:outline-blue-500 @min-[810px]:overflow-visible"
        >
          <table className={`w-full table-fixed text-left text-xs ${setMode ? 'min-w-[800px]' : 'min-w-[720px]'}`}>
            <colgroup>
              <col className="w-9" />
              <col className="w-12" />
              <col className="w-24 2xl:w-28" />
              <col />
              <col className="w-12" />
              {setMode && <col className="w-20" />}
              <col className="w-20" />
              <col className="w-24" />
              <col className="w-40" />
            </colgroup>
            <thead className="bg-slate-100 text-slate-700 shadow-[inset_0_-1px_0_#e2e8f0] @min-[810px]:sticky @min-[810px]:top-12 @min-[810px]:z-10">
              <tr>
                <th scope="col"><span className="sr-only">展开</span></th>
                <th scope="col" className="px-2 py-2.5 font-semibold">编码</th>
                <th scope="col" className="px-2 py-2.5 font-semibold">类别</th>
                <th scope="col" className="px-2 py-2.5 font-semibold">规格型号 / 品牌</th>
                <th scope="col" className="px-1 py-2.5 text-center font-semibold">单位</th>
                {setMode && <th scope="col" className="px-2 py-2.5 text-right font-semibold">单套用量</th>}
                <th scope="col" className="px-2 py-2.5 text-right font-semibold">订单用量</th>
                <th scope="col" className="px-2 py-2.5 font-semibold">来源 / 复核</th>
                <th scope="col" className="py-2.5 pr-2 font-semibold">涉及子图</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {filteredRows.map(row => (
                <AggregatedBomRow key={row.materialKey} row={row} setMode={setMode} expanded={expandedKeys.has(row.materialKey)} onToggle={toggleKey} />
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
});

const historyDockQuery = '(min-width: 1200px)';

function subscribeToHistoryDock(onChange: () => void) {
  const query = window.matchMedia?.(historyDockQuery);
  query?.addEventListener('change', onChange);
  return () => query?.removeEventListener('change', onChange);
}

function getHistoryDock() {
  return window.matchMedia?.(historyDockQuery).matches ?? true;
}

type DraftRow = Omit<AiBomRevisionRow, 'netQty' | 'cutQty'> & { key: number; netQty: string; cutQty: string };
type RevisionDraft = {
  jobId: string; projectId?: string; expectedRevision: number; title: string;
  length: string; questions: string; requirements: string; rows: DraftRow[];
};
const rowFields = [
  ['category', '类别'], ['spec', '规格'], ['brand', '品牌'], ['colorOrCode', '颜色或料号'],
  ['netQty', '净量'], ['cutQty', '含余量'], ['drawingQty', '图纸原标注'], ['note', '备注'],
] as const;

function makeDraft(job: AiBomJobDetail | AiBomProjectItem): RevisionDraft {
  if (!job.result || job.revisionCount == null) throw new Error('请重新加载任务以获取版本。');
  const result = job.result;
  const automatic = new Set(result.auditFindings.filter(f => f.severity === 'blocker').map(f =>
    '【' + (f.origin === 'rule' ? '规则' : '反方') + '阻断·' + f.category + '】' + f.issue
      + (f.suggestion ? '（建议：' + f.suggestion + '）' : '')));
  return {
    jobId: job.id, projectId: 'projectId' in job ? job.projectId : undefined, expectedRevision: job.revisionCount,
    title: result.title, length: result.lengthMm?.toString() ?? '',
    questions: result.questions.filter(q => !automatic.has(q)).join('\n'),
    requirements: result.techRequirements.join('\n'),
    rows: result.bomItems.map((item, index) => ({
      key: index, previousIndex: index, category: item.category, spec: item.spec, brand: item.brand,
      colorOrCode: item.colorOrCode, unit: item.unit, netQty: String(item.netQty), cutQty: String(item.cutQty),
      sourceTag: item.sourceTag, customerSupplied: item.customerSupplied, note: item.note, drawingQty: item.drawingQty,
    })),
  };
}

function rowError(row: DraftRow) {
  if (rowFields.some(([key]) => !row[key].trim() || row[key].trim().length > 800)) return '请填写各列，每项最多 800 字';
  const net = Number(row.netQty), cut = Number(row.cutQty);
  if (![row.netQty, row.cutQty].every(v => /^\d+(?:\.\d+)?$/.test(v)) || net > cut || cut > 100000)
    return '净量和含余量须为 0 至 100000 的数字，净量不得超过含余量';
  if (['PCS', 'SET'].includes(row.unit) && (!Number.isInteger(net) || !Number.isInteger(cut))) return '件、套用量须为整数';
  if ((row.sourceTag === '备选') !== (cut === 0) || (row.customerSupplied && !net)) return '备选两列须为零，客供须有净量，计量行须有含余量';
  return '';
}

function RevisionEditor({ draft, change, save, cancel, reload, saving, error, onViewPages }: {
  draft: RevisionDraft; change: (value: RevisionDraft) => void; save: (value: AiBomRevision) => void;
  cancel: () => void; reload: () => void; saving: boolean; error: string; onViewPages?: () => void;
}) {
  const nextKey = useRef(Math.max(100, ...draft.rows.map(row => row.key + 1)));
  const input = 'mt-1 w-full rounded border border-slate-300 bg-white px-2 py-1.5 text-sm text-slate-900';
  const lines = (value: string) => value.split('\n').map(x => x.trim()).filter(Boolean);
  const questions = lines(draft.questions), techRequirements = lines(draft.requirements);
  const errors = draft.rows.map(rowError);
  const invalid = !draft.title.trim() || draft.title.trim().length > 800 ? '请填写标题，最多 800 字'
    : draft.length && (!/^[1-9]\d*$/.test(draft.length) || Number(draft.length) > 1000000) ? '长度须为 1 到 1000000 的整数或留空'
    : [questions, techRequirements].some(list => list.length > 50 || list.some(x => x.length > 800)) ? '每组最多 50 条，每条最多 800 字'
    : !draft.rows.some(row => Number(row.cutQty) > 0) ? '至少保留一项实际计量的物料' : '';
  function update(key: number, patch: Partial<DraftRow>) {
    change({ ...draft, rows: draft.rows.map(row => row.key === key ? { ...row, ...patch } : row) });
  }
  function add() {
    change({ ...draft, rows: [...draft.rows, {
      previousIndex: null, key: nextKey.current++, category: '', brand: '未指定', colorOrCode: '未指定',
      spec: '', netQty: '', cutQty: '', unit: 'PCS', customerSupplied: false, sourceTag: '图纸BOM',
      drawingQty: '图纸未列', note: '人工补充',
    }] });
  }
  return <fieldset disabled={saving} className="space-y-3 rounded-lg border border-blue-200 bg-blue-50/40 p-3 text-xs text-slate-700">
    <legend className="px-2 text-sm font-semibold">修订 BOM · 版本 {draft.expectedRevision}</legend>
    {onViewPages && (
      <div className="flex items-center justify-end">
        <button type="button" className={compactBtn} onClick={onViewPages}>
          <ImageIcon className="h-3.5 w-3.5" />
          查看原图
        </button>
      </div>
    )}
    <div className="grid gap-3 sm:grid-cols-2">
      {([['title', '标题'], ['length', '成品长度 (mm)']] as const).map(([key, name]) =>
        <label key={key}>{name}<input className={input} value={draft[key]} onChange={e => change({ ...draft, [key]: e.target.value })} /></label>)}
      {([['questions', '疑点'], ['requirements', '技术要求']] as const).map(([key, name]) =>
        <label key={key}>{name}（每行一条）<textarea className={input} value={draft[key]} onChange={e => change({ ...draft, [key]: e.target.value })} /></label>)}
    </div>
    {draft.rows.map((row, i) => <div key={row.key} className="rounded-lg border border-slate-200 bg-white p-3">
      <div className="flex items-center justify-between"><strong>第 {i+1} 行</strong>
        <button type="button" className={compactBtn} onClick={() => change({ ...draft, rows: draft.rows.filter(r => r.key !== row.key) })}>删除行</button>
      </div>
      <div className="grid grid-cols-2 gap-2 md:grid-cols-4">
        {rowFields.map(([key, name]) => <label key={key}>{name}
          <input className={input} value={row[key]} onChange={e => update(row.key, { [key]: e.target.value })} />
        </label>)}
        <label>单位<select className={input} value={row.unit} onChange={e => update(row.key, { unit: e.target.value as DraftRow['unit'] })}>
          {['M','PCS','SET','G','ML'].map(unit => <option key={unit}>{unit}</option>)}
        </select></label>
        <label>来源<select className={input} value={row.sourceTag}
          onChange={e => update(row.key, { sourceTag: e.target.value as DraftRow['sourceTag'], customerSupplied: e.target.value === '客供' })}>
          {['图纸BOM','隐含辅料','客供','备选'].map(tag => <option key={tag}>{tag}</option>)}
        </select></label>
        <label className="self-center"><input type="checkbox" checked={row.customerSupplied}
          onChange={e => update(row.key, { customerSupplied: e.target.checked, sourceTag: e.target.checked ? '客供' : '图纸BOM' })} /> 客供</label>
      </div>
      {errors[i] && <p role="alert" className="mt-2 text-red-700">{errors[i]}</p>}
    </div>)}
    <button type="button" disabled={draft.rows.length >= 100} className={secondaryBtn} onClick={add}>新增行</button>
    {invalid && <p role="alert" className="text-red-700">{invalid}</p>}
    {error && <div role="alert" className="text-red-700">{error} <button type="button" className={secondaryBtn} onClick={reload}>重新加载</button></div>}
    <div className="flex gap-2">
      <button type="button" className={primaryBtn} disabled={!!invalid || errors.some(Boolean) || saving} onClick={() => save({
        jobId: draft.jobId, expectedRevision: draft.expectedRevision, title: draft.title.trim(),
        lengthMm: draft.length ? Number(draft.length) : null, questions, techRequirements,
        bomItems: draft.rows.map(row => ({ ...row, netQty: Number(row.netQty), cutQty: Number(row.cutQty) })),
      })}>{saving ? '保存中…' : '保存并复验'}</button>
      <button type="button" className={secondaryBtn} onClick={cancel}>取消</button>
    </div>
  </fieldset>;
}

type PageProps = { userId: string; userRole?: string };

export default function AiBomPage(props: PageProps) {
  return <BomWorkspace key={props.userId} {...props} />;
}

function BomWorkspace({ userId, userRole }: PageProps) {
  const showMetrics = userRole === 'admin' || userRole === 'engineer';
  const [draft, setDraft] = useState<RevisionDraft | null>(null);
  const [saving, setSaving] = useState(false);
  const [revisionError, setRevisionError] = useState('');
  const [previewTarget, setPreviewTarget] = useState<{
    jobId: string; title: string; pageCount: number; fileNames: string[];
  } | null>(null);
  const [archiveTarget, setArchiveTarget] = useState<{
    jobId?: string; projectId?: string; source?: OriginalArchiveSource;
  } | null>(null);
  const [diffTarget, setDiffTarget] = useState<{
    jobId: string; title: string; pageCount: number; fileNames: string[];
    currentRevision: number; currentUpdatedAt: string; currentResult: AiBomResult;
  } | null>(null);
  const fetchPreviewPage = useCallback(
    (pageIndex: number, signal: AbortSignal) => fetchAiBomPageBlob(userId, previewTarget?.jobId ?? '', pageIndex, signal),
    [userId, previewTarget?.jobId],
  );
  const loadDiffRevisions = useCallback(
    (signal: AbortSignal) => listAiBomJobRevisions(userId, diffTarget?.jobId ?? '', signal),
    [userId, diffTarget?.jobId],
  );
  const openPagePreview = useCallback((job: Pick<AiBomJobDetail, 'id' | 'title' | 'pageCount' | 'fileNames'>) => {
    setPreviewTarget({ jobId: job.id, title: job.title, pageCount: job.pageCount, fileNames: job.fileNames });
  }, []);
  const openDiffModal = useCallback((job: AiBomJobDetail | AiBomProjectItem) => {
    if (!job.result) return;
    setDiffTarget({
      jobId: job.id,
      title: job.result.title || job.title,
      pageCount: job.pageCount,
      fileNames: job.fileNames,
      currentRevision: job.revisionCount ?? 0,
      currentUpdatedAt: job.updatedAt,
      currentResult: job.result,
    });
  }, []);
  const [bypassCache, setBypassCache] = useState(false);
  const bypassControl = (
    <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-md px-1.5 py-1 text-xs font-medium text-slate-600 select-none transition-colors hover:bg-slate-100 hover:text-slate-900">
      <input
        type="checkbox"
        checked={bypassCache}
        onChange={e => setBypassCache(e.target.checked)}
        className="size-3.5 cursor-pointer rounded border-slate-300 accent-blue-600"
      />
      强制重新识图
    </label>
  );
  const [workspaceMode, setWorkspaceMode] = useState<'single' | 'project'>('single');
  const [historyTab, setHistoryTab] = useState<'single' | 'project'>('single');
  const historyDocked = useSyncExternalStore(subscribeToHistoryDock, getHistoryDock, () => true);
  const [sidebarOverride, setSidebarOpen] = useState<boolean | null>(null);
  const sidebarOpen = sidebarOverride ?? historyDocked;
  const historyId = useId();
  const [pendingSelection, setPendingSelection] = useState<{ mode: 'single' | 'project'; id: string } | null>(null);

  const [jobs, setJobs] = useState<AiBomJobSummary[]>([]);
  const [projects, setProjects] = useState<AiBomProjectHistory[]>([]);
  const [activeJob, setActiveJob] = useState<AiBomJobDetail | null>(null);
  const [activeProject, setActiveProject] = useState<AiBomProject | null>(null);
  const [historyError, setHistoryError] = useState('');
  const [historySelectionError, setHistorySelectionError] = useState('');

  // 单图表单状态
  const [singleFiles, setSingleFiles] = useState<File[]>([]);
  const [singleNotes, setSingleNotes] = useState('');
  const [singleModel, setSingleModel] = useState<AiBomModelKey>('auto');
  const [singleDepth, setSingleDepth] = useState<AiBomDepth>('smart');
  const [singleCritic, setSingleCritic] = useState<AiBomCriticModelKey>('auto');
  const [singleEffort, setSingleEffort] = useState<AiQuoteReasoningEffort>(DEFAULT_AI_QUOTE_REASONING_EFFORT);
  const [singleSubmitting, setSingleSubmitting] = useState(false);
  const [singleStrategyExpanded, setSingleStrategyExpanded] = useState(false);
  const [singleError, setSingleError] = useState('');
  const [singleNotice, setSingleNotice] = useState('');
  const [singleDragging, setSingleDragging] = useState(false);

  // 整套项目草稿表单状态
  const [projectOptions, setProjectOptions] = useState<AiBomProjectOptions>(DEFAULT_PROJECT_OPTIONS);
  const [draftGroups, setDraftGroups] = useState<DraftGroup[]>([]);
  const [draftProjectId, setDraftProjectId] = useState<string | null>(null);
  const [projectBusy, setProjectBusy] = useState(false);
  const [importing, setImporting] = useState(false);
  const [projectFormExpanded, setProjectFormExpanded] = useState(true);
  const [projectStrategyExpanded, setProjectStrategyExpanded] = useState(false);
  const [draftFilterQuery, setDraftFilterQuery] = useState('');
  const [projectUploadState, setProjectUploadState] = useState<ProjectUploadState | null>(null);
  const [projectProgress, setProjectProgress] = useState('');
  const [projectError, setProjectError] = useState('');
  const [projectNotice, setProjectNotice] = useState('');
  const [projectDragging, setProjectDragging] = useState(false);
  const [projectViewTab, setProjectViewTab] = useState<'summary' | 'items'>('summary');
  const [childFilter, setChildFilter] = useState<'all' | 'completed' | 'needs_review' | 'active' | 'queued' | 'failed'>('all');
  const [expandedChildIds, setExpandedChildIds] = useState<Set<string>>(() => new Set());
  const [childrenPending, startChildrenTransition] = useTransition();
  const showChildItems = useCallback(() => setProjectViewTab('items'), []);

  // 复制提示反馈
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [actionError, setActionError] = useState('');
  const [confirmAction, setConfirmAction] = useState<
    | { kind: 'cancel-project'; projectId: string; name: string }
    | { kind: 'cancel-job'; jobId: string; title: string }
    | { kind: 'delete-project'; projectId: string; name: string }
    | { kind: 'delete-job'; jobId: string; title: string }
    | { kind: 'discard-draft' }
    | null
  >(null);

  const nextDraftId = useRef(0);
  const selectionSeqRef = useRef(0);
  const workspaceScrollRef = useRef<HTMLDivElement>(null);
  const importRequestRef = useRef(false);
  const draftGroupsRef = useRef<DraftGroup[]>([]);
  const singleFileInputRef = useRef<HTMLInputElement | null>(null);
  const singleFolderInputRef = useRef<HTMLInputElement | null>(null);
  const projectFileInputRef = useRef<HTMLInputElement | null>(null);
  const projectFolderInputRef = useRef<HTMLInputElement | null>(null);
  const copyTimerRef = useRef<number | null>(null);

  const loadHistory = useCallback(async (signal?: AbortSignal) => {
    const seq = selectionSeqRef.current;
    try {
      const [jobList, projectList] = await Promise.all([
        listAiBomJobs(userId, signal),
        listAiBomProjects(userId, signal),
      ]);
      if (seq !== selectionSeqRef.current || signal?.aborted) return;
      setJobs(jobList);
      setProjects(projectList);
      setHistoryError('');
    } catch (error) {
      if (signal?.aborted) return;
      setHistoryError(errorMessage(error));
    }
  }, [userId]);

  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      listAiBomJobs(userId, controller.signal),
      listAiBomProjects(userId, controller.signal),
    ])
      .then(([jobList, projectList]) => {
        if (controller.signal.aborted) return;
        setJobs(jobList);
        setProjects(projectList);
        setHistoryError('');
      })
      .catch(error => {
        if (controller.signal.aborted) return;
        setHistoryError(errorMessage(error));
      });
    return () => controller.abort();
  }, [userId]);

  useEffect(() => {
    return () => {
      if (copyTimerRef.current !== null) window.clearTimeout(copyTimerRef.current);
    };
  }, []);

  // 轮询单图进行中任务
  const activeJobId = activeJob?.id ?? null;
  const activeJobRunning = Boolean(activeJob && isActiveStatus(activeJob.status));
  useEffect(() => {
    if (!activeJobId || !activeJobRunning) return;
    let disposed = false;
    const timer = window.setInterval(() => {
      const seq = selectionSeqRef.current;
      void getAiBomJob(userId, activeJobId)
        .then(detail => {
          if (disposed || seq !== selectionSeqRef.current || detail.id !== activeJobId) return;
          setActiveJob(detail);
          setJobs(prev => prev.map(row => (row.id === detail.id ? detail : row)));
          if (!isActiveStatus(detail.status)) void loadHistory();
        })
        .catch(() => undefined);
    }, 2500);
    return () => {
      disposed = true;
      window.clearInterval(timer);
    };
  }, [activeJobId, activeJobRunning, userId, loadHistory]);

  // 轮询整套项目进行中任务
  const activeProjectId = activeProject?.id ?? null;
  const activeProjectRunning = Boolean(activeProject && isActiveStatus(activeProject.status));
  useEffect(() => {
    if (!activeProjectId || !activeProjectRunning) return;
    let disposed = false;
    const timer = window.setInterval(() => {
      const seq = selectionSeqRef.current;
      void getAiBomProject(userId, activeProjectId)
        .then(detail => {
          if (disposed || seq !== selectionSeqRef.current || detail.id !== activeProjectId) return;
          setActiveProject(detail);
          setProjects(prev => prev.map(row => (row.id === detail.id ? detail : row)));
          if (!isActiveStatus(detail.status)) void loadHistory();
        })
        .catch(() => undefined);
    }, 2500);
    return () => {
      disposed = true;
      window.clearInterval(timer);
    };
  }, [activeProjectId, activeProjectRunning, userId, loadHistory]);

  function flashCopied(key: string) {
    setCopiedId(key);
    if (copyTimerRef.current !== null) window.clearTimeout(copyTimerRef.current);
    copyTimerRef.current = window.setTimeout(() => setCopiedId(null), 2000);
  }

  async function handleCopyJson(key: string, payload: unknown) {
    setActionError('');
    try {
      await copyTextToClipboard(JSON.stringify(payload, null, 2));
      flashCopied(key);
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  function handleExportSingleXlsx(title: string, result: AiBomResult) {
    setActionError('');
    downloadBomXlsx(`${title || result.title || '单图BOM'}_纯BOM.xlsx`, buildSingleBomWorkbook(result));
  }

  function handleExportProjectXlsx(project: AiBomProject) {
    setActionError('');
    downloadBomXlsx(`${project.name || '整套项目'}_汇总BOM.xlsx`, buildProjectAggregatedBomWorkbook(project));
  }

  function fileSignature(file: File) {
    return `${file.name}::${file.size}`;
  }

  function updateDraftGroups(updater: DraftGroup[] | ((prev: DraftGroup[]) => DraftGroup[])) {
    const next = typeof updater === 'function' ? updater(draftGroupsRef.current) : updater;
    draftGroupsRef.current = next;
    setDraftGroups(next);
  }

  function discardRevision() {
    if (!draft) return true;
    if (!saving) {
      setRevisionError('当前有未保存的 BOM 修订，请先保存或点击「取消」放弃修改后再切换。');
      return false;
    }
    ++selectionSeqRef.current;
    setSaving(false);
    setDraft(null);
    setRevisionError('');
    return true;
  }

  async function beginRevision(job: AiBomJobDetail | AiBomProjectItem, reload = false) {
    const seq = ++selectionSeqRef.current;
    setRevisionError('');
    try {
      let source = job;
      if (reload || job.revisionCount == null) {
        if ('projectId' in job) {
          const latest = await getAiBomProject(userId, job.projectId);
          if (seq !== selectionSeqRef.current) return;
          const item = latest.items.find(row => row.id === job.id && row.projectId === job.projectId);
          if (!item || latest.id !== job.projectId || !item.result) throw new Error('未找到该子图');
          setActiveProject(latest);
          source = item;
        } else {
          source = await getAiBomJob(userId, job.id);
          if (seq !== selectionSeqRef.current) return;
          if (source.id !== job.id) throw new Error('任务不匹配');
          setActiveJob(source);
        }
      }
      setDraft(makeDraft(source));
    } catch (error) {
      if (seq === selectionSeqRef.current) (reload ? setRevisionError : setActionError)(errorMessage(error));
    }
  }

  async function saveRevision(value: AiBomRevision) {
    if (!draft || saving || draft.jobId !== value.jobId) return;
    const seq = ++selectionSeqRef.current;
    setSaving(true);
    setRevisionError('');
    try {
      if (draft.projectId) {
        const project = await reviseAiBomJob(userId, { ...value, projectId: draft.projectId });
        if (selectionSeqRef.current !== seq) return;
        if (activeProject?.revisionCount != null && (project.revisionCount ?? -1) <= activeProject.revisionCount) {
          throw new Error('项目版本未更新，请重新加载。');
        }
        setActiveProject(project);
        setProjects(prev => prev.map(row => row.id === project.id ? project : row));
        setChildFilter('all');
      } else {
        const job = await reviseAiBomJob(userId, value);
        if (selectionSeqRef.current !== seq) return;
        setActiveJob(job);
        setJobs(prev => prev.map(row => row.id === job.id ? job : row));
      }
      setDraft(null);
      setCopiedId(null);
    } catch (error) {
      if (selectionSeqRef.current === seq) setRevisionError(error instanceof Error && 'status' in error && error.status === 409
        ? withRequestId('版本冲突，草稿已保留。重新加载将放弃当前修改。', 'requestId' in error ? error.requestId : null)
        : errorMessage(error));
    } finally {
      if (selectionSeqRef.current === seq) setSaving(false);
    }
  }

  function revisionPanel(job: AiBomJobDetail | AiBomProjectItem) {
    if (!draft || draft.jobId !== job.id) return null;
    return <RevisionEditor key={job.id + '-' + draft.expectedRevision} draft={draft} change={setDraft}
      save={saveRevision} cancel={() => { setDraft(null); setRevisionError(''); }} saving={saving} error={revisionError}
      reload={() => void beginRevision(job, true)}
      onViewPages={job.pageCount > 0 ? () => openPagePreview(job) : undefined} />;
  }

  function switchWorkspaceMode(mode: 'single' | 'project') {
    setWorkspaceMode(mode);
    setHistoryTab(mode);
  }

  function addDraftBundle(bundle: ImportedDrawingBundle, prefixNotice = '') {
    if (projectBusy || draftProjectId !== null) {
      throw new Error('当前有未完成的草稿上传，请先继续上传或放弃草稿。');
    }
    if (!bundle.files.length) {
      const skipped = bundle.skippedCount ? `（已跳过 ${bundle.skippedCount} 个非图纸文件）` : '';
      throw new Error(`未找到可导入的 PDF、JPG 或 PNG 图纸${skipped}。`);
    }
    const currentGroups = draftGroupsRef.current;
    const existingSignatures = new Set(currentGroups.flatMap(group => group.files.map(fileSignature)));
    const uniqueFiles: File[] = [];
    let duplicateCount = 0;
    for (const file of bundle.files) {
      if (existingSignatures.has(fileSignature(file))) {
        duplicateCount++;
      } else {
        uniqueFiles.push(file);
      }
    }
    if (!uniqueFiles.length) {
      setProjectError('');
      setProjectFormExpanded(true);
      setProjectNotice(
        [
          prefixNotice,
          `所选的 ${duplicateCount} 份图纸均已在当前列表中，已跳过重复导入。`,
          ...bundle.warnings,
        ].filter(Boolean).join(' '),
      );
      return;
    }
    const nextCount = currentGroups.length + uniqueFiles.length;
    if (nextCount > MAX_PROJECT_DRAWINGS) {
      throw new Error(`导入后共 ${nextCount} 张子图，单项目最多支持 ${MAX_PROJECT_DRAWINGS} 张。`);
    }
    setProjectError('');
    setProjectFormExpanded(true);
    if (!projectOptions.name.trim() && bundle.suggestedProjectName) {
      setProjectOptions(prev => ({ ...prev, name: bundle.suggestedProjectName!.slice(0, 160) }));
    }
    const added = uniqueFiles.map(file => {
      const stem = file.name.replace(/\.[^.]+$/, '');
      const [partNo, ...rest] = stem.split('+');
      return {
        id: `item-${nextDraftId.current++}`,
        files: [file],
        partNo: partNo || stem,
        title: rest.join('+') || stem,
        notes: '',
        qtyPerSet: 1,
        quantity: 1,
        included: true,
      };
    });
    updateDraftGroups(prev => [...prev, ...added]);
    const importSummary = uniqueFiles.length === bundle.files.length
      ? drawingImportMessage(bundle)
      : `已新增导入 ${uniqueFiles.length} 份图纸${bundle.suggestedProjectName ? `（来自「${bundle.suggestedProjectName}」）` : ''}。`;
    const duplicateNote = duplicateCount > 0 ? `已自动跳过 ${duplicateCount} 份列表中已存在的重复图纸。` : '';
    setProjectNotice([prefixNotice, importSummary, duplicateNote, ...bundle.warnings].filter(Boolean).join(' '));
  }

  async function handleSingleImport(read: () => Pick<DroppedEntries, 'files' | 'hasDirectory'> | Promise<DroppedEntries>) {
    if (importRequestRef.current || singleSubmitting) return;
    importRequestRef.current = true;
    setImporting(true);
    setSingleError('');
    setSingleNotice('');
    try {
      const source = await read();
      if (!source.files.length && !source.hasDirectory) return;
      const projectReason = detectProjectImportIntent(source.files, source, singleFiles);
      if (projectReason) {
        const bundle = await importAiQuoteSources([...singleFiles, ...source.files], source);
        addDraftBundle(bundle, `${projectImportReasonText(projectReason)}，已自动切换至「整套项目」。`);
        setSingleFiles([]);
        setSingleError('');
        setSingleNotice('');
        switchWorkspaceMode('project');
        return;
      }
      const drawings = source.files.filter(isAiQuoteDrawing);
      if (!drawings.length) {
        setSingleError('未找到有效的 PDF、JPG 或 PNG 图纸文件。');
        return;
      }
      const empty = drawings.find(file => !file.size);
      if (empty) {
        setSingleError(`图纸「${empty.name}」是空文件，请重新选择。`);
        return;
      }
      const oversized = drawings.find(file => file.size > MAX_DRAWING_BYTES);
      if (oversized) {
        setSingleError(`图纸「${oversized.name}」超过单份 20 MB 上限。`);
        return;
      }
      const existingSignatures = new Set(singleFiles.map(fileSignature));
      const uniqueDrawings: File[] = [];
      let duplicateCount = 0;
      for (const file of drawings) {
        if (existingSignatures.has(fileSignature(file))) {
          duplicateCount++;
        } else {
          existingSignatures.add(fileSignature(file));
          uniqueDrawings.push(file);
        }
      }
      if (!uniqueDrawings.length) {
        setSingleNotice(`所选的 ${duplicateCount} 份图纸已在单图列表中，未重复添加。`);
        return;
      }
      const next = [...singleFiles, ...uniqueDrawings];
      const skipped = source.files.length - drawings.length;
      const notes = [
        `已导入 ${uniqueDrawings.length} 份图纸${skipped ? `（跳过 ${skipped} 个非图纸或隐藏文件）` : ''}。`,
        duplicateCount > 0 ? `已跳过 ${duplicateCount} 份重复图纸。` : '',
      ].filter(Boolean).join(' ');
      setSingleFiles(next);
      setSingleNotice(notes);
    } catch (error) {
      setSingleError(errorMessage(error));
    } finally {
      importRequestRef.current = false;
      setImporting(false);
    }
  }

  async function handleConvertSingleToProject() {
    if (!singleFiles.length || importRequestRef.current || singleSubmitting) return;
    importRequestRef.current = true;
    setImporting(true);
    setSingleError('');
    try {
      const bundle = await importAiQuoteSources(singleFiles, { hasDirectory: false });
      addDraftBundle(bundle, '已转为「整套项目」批量模式。');
      setSingleFiles([]);
      setSingleNotice('');
      switchWorkspaceMode('project');
    } catch (error) {
      setSingleError(errorMessage(error));
    } finally {
      importRequestRef.current = false;
      setImporting(false);
    }
  }

  async function handleProjectImport(read: () => Pick<DroppedEntries, 'files' | 'hasDirectory'> | Promise<DroppedEntries>) {
    if (projectBusy || draftProjectId !== null || importRequestRef.current) return;
    importRequestRef.current = true;
    setImporting(true);
    setProjectError('');
    setProjectNotice('');
    try {
      const source = await read();
      if (!source.files.length && !source.hasDirectory) return;
      const bundle = await importAiQuoteSources(source.files, source);
      addDraftBundle(bundle);
    } catch (error) {
      setProjectError(errorMessage(error));
    } finally {
      importRequestRef.current = false;
      setImporting(false);
    }
  }

  async function handleSingleSubmit(event: FormEvent) {
    event.preventDefault();
    if (!singleFiles.length || singleSubmitting || importing) return;
    if (draft) return;
    const seq = ++selectionSeqRef.current;
    setSingleSubmitting(true);
    setSingleError('');
    setActionError('');
    try {
      const form = new FormData();
      singleFiles.forEach(file => form.append('drawings', file));
      if (singleNotes.trim()) form.set('notes', singleNotes.trim());
      form.set('modelKey', singleModel);
      form.set('analysisDepth', singleDepth);
      form.set('criticModelKey', singleCritic);
      form.set('reasoningEffort', singleEffort);
      if (bypassCache) form.set('bypassCache', 'true');
      const created = await submitAiBomJob(userId, form);
      if (selectionSeqRef.current === seq) setActiveJob(created);
      setJobs(prev => [created, ...prev.filter(row => row.id !== created.id)]);
      setSingleFiles([]);
      setSingleNotes('');
      setSingleNotice('');
    } catch (error) {
      setSingleError(errorMessage(error));
    } finally {
      setSingleSubmitting(false);
    }
  }

  async function handleProjectSubmit(event: FormEvent) {
    event.preventDefault();
    if (!draftGroups.length || projectBusy || importing || draftGroups.length > MAX_PROJECT_DRAWINGS) return;
    if (draft) return;
    const seq = ++selectionSeqRef.current;
    const trimmedName = projectOptions.name.trim() || `纯BOM项目_${new Date().toISOString().slice(0, 10)}`;
    setProjectBusy(true);
    setProjectError('');
    setActionError('');
    setProjectUploadState({
      phase: draftProjectId ? 'uploading' : 'creating',
      currentIndex: 0,
      total: draftGroups.length,
      currentGroupId: null,
      uploadedIds: [],
    });
    try {
      if (!draftProjectId) {
        setProjectProgress('正在创建整套项目草稿…');
      }
      const projectId = draftProjectId ?? (await createAiBomProject(userId, { ...projectOptions, name: trimmedName })).id;
      setDraftProjectId(projectId);
      for (const [index, group] of draftGroups.entries()) {
        setProjectUploadState(prev => ({
          phase: 'uploading',
          currentIndex: index + 1,
          total: draftGroups.length,
          currentGroupId: group.id,
          uploadedIds: prev?.uploadedIds ?? [],
        }));
        setProjectProgress(`正在上传子图 ${index + 1}/${draftGroups.length}（${group.partNo}）…`);
        const form = new FormData();
        form.set('projectId', projectId);
        form.set('clientItemId', group.id);
        form.set('itemOrder', String(index + 1));
        form.set('partNo', group.partNo.trim() || `P${index + 1}`);
        form.set('title', group.title.trim() || group.partNo.trim() || `子图${index + 1}`);
        form.set('notes', group.notes.trim());
        form.set('qtyPerSet', String(Math.max(1, Math.floor(group.qtyPerSet || 1))));
        form.set('quantity', String(Math.max(1, Math.floor(group.quantity || 1))));
        form.set('included', group.included ? 'true' : 'false');
        group.files.forEach(file => form.append('drawings', file));
        await uploadAiBomProjectItem(userId, form);
        setProjectUploadState(prev => (prev
          ? {
            ...prev,
            uploadedIds: prev.uploadedIds.includes(group.id) ? prev.uploadedIds : [...prev.uploadedIds, group.id],
          }
          : null));
      }
      setProjectUploadState(prev => ({
        phase: 'starting',
        currentIndex: draftGroups.length,
        total: draftGroups.length,
        currentGroupId: null,
        uploadedIds: prev?.uploadedIds ?? draftGroups.map(item => item.id),
      }));
      setProjectProgress('正在启动整套纯 BOM 并发拆解…');
      const started = await runAiBomProjectAction(userId, projectId, { action: 'bom-start-project', ...(bypassCache && { bypassCache }) });
      if (seq === selectionSeqRef.current) setActiveProject(started);
      setProjectViewTab(started.aggregatedBom.length > 0 ? 'summary' : 'items');
      setChildFilter('all');
      setExpandedChildIds(new Set());
      setDraftProjectId(null);
      setDraftFilterQuery('');
      updateDraftGroups([]);
      setProjectOptions(DEFAULT_PROJECT_OPTIONS);
      setProjectNotice('');
      setProjectFormExpanded(false);
      setHistoryTab('project');
      void loadHistory();
    } catch (error) {
      setProjectError(errorMessage(error));
    } finally {
      setProjectBusy(false);
      setProjectProgress('');
      setProjectUploadState(null);
    }
  }

  async function handleDiscardDraft() {
    if (projectBusy) return;
    setProjectError('');
    if (draftProjectId) {
      try {
        await deleteAiBomProject(userId, draftProjectId);
      } catch (error) {
        setProjectError(errorMessage(error));
        return;
      }
    }
    setDraftProjectId(null);
    setDraftFilterQuery('');
    updateDraftGroups([]);
    setProjectNotice('');
    void loadHistory();
  }

  function handleClearDraftGroups() {
    if (projectBusy || draftProjectId !== null) return;
    setDraftFilterQuery('');
    updateDraftGroups([]);
    setProjectError('');
    setProjectNotice('');
  }

  async function refreshRunMetrics(detail: AiBomJobDetail | AiBomProject) {
    try {
      if ('items' in detail) {
        const latest = await getAiBomProject(userId, detail.id);
        setActiveProject(current => current === detail ? latest : current);
      } else {
        const latest = await getAiBomJob(userId, detail.id);
        setActiveJob(current => current === detail ? latest : current);
      }
    } catch (error) {
      setActionError('单价已保存，刷新费用失败。' + errorMessage(error));
    }
  }

  async function handleSelectJob(jobId: string) {
    if (!discardRevision()) return;
    const seq = ++selectionSeqRef.current;
    setPendingSelection({ mode: 'single', id: jobId });
    setHistorySelectionError('');
    setActionError('');
    try {
      const detail = await getAiBomJob(userId, jobId);
      if (selectionSeqRef.current !== seq) return;
      setActiveJob(detail);
      switchWorkspaceMode('single');
      if (!historyDocked) setSidebarOpen(false);
      workspaceScrollRef.current?.scrollTo?.({ top: 0 });
    } catch (error) {
      if (selectionSeqRef.current !== seq) return;
      setHistorySelectionError(errorMessage(error));
    } finally {
      if (selectionSeqRef.current === seq) setPendingSelection(null);
    }
  }

  async function handleSelectProject(projectId: string) {
    if (!discardRevision()) return;
    const seq = ++selectionSeqRef.current;
    setPendingSelection({ mode: 'project', id: projectId });
    setHistorySelectionError('');
    setActionError('');
    try {
      const detail = await getAiBomProject(userId, projectId);
      if (selectionSeqRef.current !== seq) return;
      setActiveProject(detail);
      setProjectViewTab(detail.aggregatedBom.length === 0 && isActiveStatus(detail.status) ? 'items' : 'summary');
      setChildFilter('all');
      setExpandedChildIds(new Set());
      if (draftGroupsRef.current.length === 0) setProjectFormExpanded(false);
      switchWorkspaceMode('project');
      if (!historyDocked) setSidebarOpen(false);
      workspaceScrollRef.current?.scrollTo?.({ top: 0 });
    } catch (error) {
      if (selectionSeqRef.current !== seq) return;
      setHistorySelectionError(errorMessage(error));
    } finally {
      if (selectionSeqRef.current === seq) setPendingSelection(null);
    }
  }

  async function handleCancelJob(jobId: string) {
    setActionError('');
    try {
      const seq = ++selectionSeqRef.current;
      const updated = await cancelAiBomJob(userId, jobId);
      if (seq !== selectionSeqRef.current) return;
      setActiveJob(updated);
      setJobs(prev => prev.map(row => (row.id === updated.id ? updated : row)));
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  async function handleDeleteJob(jobId: string) {
    if (!discardRevision()) return;
    setActionError('');
    try {
      await deleteAiBomJob(userId, jobId);
      setJobs(prev => prev.filter(row => row.id !== jobId));
      setActiveJob(current => current?.id === jobId ? null : current);
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  async function handleProjectAction(
    projectId: string,
    operation:
      | { action: 'bom-start-project' | 'bom-cancel-project' | 'bom-retry-project-failed' }
      | { action: 'bom-retry-project-item'; jobId: string },
  ) {
    setActionError('');
    try {
      if (!discardRevision()) return;
      const seq = ++selectionSeqRef.current;
      const updated = await runAiBomProjectAction(userId, projectId, operation.action === 'bom-start-project' && bypassCache
        ? { ...operation, bypassCache } : operation);
      if (seq !== selectionSeqRef.current) return;
      setActiveProject(updated);
      setProjects(prev => prev.map(row => (row.id === updated.id ? updated : row)));
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  async function handleDeleteProject(projectId: string) {
    if (!discardRevision()) return;
    setActionError('');
    try {
      await deleteAiBomProject(userId, projectId);
      setProjects(prev => prev.filter(row => row.id !== projectId));
      if (activeProject?.id === projectId) {
        setActiveProject(null);
        setProjectFormExpanded(true);
      }
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  function updateDraftGroup(id: string, patch: Partial<DraftGroup>) {
    updateDraftGroups(prev => prev.map(item => (item.id === id ? { ...item, ...patch } : item)));
  }

  function removeDraftGroup(id: string) {
    updateDraftGroups(prev => prev.filter(row => row.id !== id));
  }

  function moveDraftGroup(index: number, delta: -1 | 1) {
    const target = index + delta;
    if (target < 0 || target >= draftGroupsRef.current.length) return;
    updateDraftGroups(prev => {
      const next = [...prev];
      [next[index], next[target]] = [next[target], next[index]];
      return next;
    });
  }

  function appendGroupFiles(group: DraftGroup, files: File[]) {
    const next = [...group.files, ...files];
    if (
      next.length > 5
      || next.reduce((sum, file) => sum + file.size, 0) > MAX_DRAWING_BYTES
      || next.some(file => !file.size || !SUPPORTED_DRAWING_RE.test(file.name))
    ) {
      setProjectError('每张子图最多 5 份有效 PDF/JPG/PNG，合计不超过 20 MB。');
      return;
    }
    setProjectError('');
    updateDraftGroup(group.id, { files: next });
  }

  function removeGroupExtraFile(group: DraftGroup, fileIndex: number) {
    if (fileIndex <= 0 || fileIndex >= group.files.length) return;
    updateDraftGroup(group.id, { files: group.files.filter((_, idx) => idx !== fileIndex) });
  }

  const projectLocked = projectBusy || draftProjectId !== null;
  const isOverProjectLimit = draftGroups.length > MAX_PROJECT_DRAWINGS;
  const includedDraftCount = draftGroups.filter(item => item.included).length;
  const allDraftsIncluded = draftGroups.length > 0 && includedDraftCount === draftGroups.length;
  const singleTotalBytes = singleFiles.reduce((sum, file) => sum + file.size, 0);
  const projectTotalBytes = draftGroups.reduce(
    (sum, group) => sum + group.files.reduce((fileSum, file) => fileSum + file.size, 0),
    0,
  );
  const showProjectForm = projectFormExpanded || !activeProject || draftGroups.length > 0;
  const uploadedGroupIdSet = useMemo(
    () => new Set(projectUploadState?.uploadedIds ?? []),
    [projectUploadState],
  );
  const activeDraftFilter = draftGroups.length >= 6 ? draftFilterQuery.trim().toLowerCase() : '';
  const visibleDraftRows = useMemo(
    () => draftGroups
      .map((group, idx) => ({ group, idx }))
      .filter(({ group }) => {
        if (!activeDraftFilter) return true;
        return [group.partNo, group.title, group.notes, ...group.files.map(file => file.name)]
          .some(value => value.toLowerCase().includes(activeDraftFilter));
      }),
    [draftGroups, activeDraftFilter],
  );
  const projectUploadPercent = projectUploadState
    ? projectUploadState.phase === 'creating'
      ? 5
      : projectUploadState.phase === 'starting'
        ? 98
        : Math.min(95, Math.round((projectUploadState.uploadedIds.length / Math.max(1, projectUploadState.total)) * 90) + 5)
    : 0;
  const projectSubmitLabel = projectBusy
    ? projectUploadState?.phase === 'creating'
      ? '正在创建项目…'
      : projectUploadState?.phase === 'starting'
        ? '正在启动拆解…'
        : projectUploadState?.phase === 'uploading'
          ? `正在上传（${projectUploadState.currentIndex}/${projectUploadState.total}）…`
          : '正在上传处理…'
    : draftProjectId
      ? '继续上传并启动'
      : `提交整套拆解（${draftGroups.length} 张子图）`;

  function toggleExpandedChild(id: string, expand: boolean) {
    setExpandedChildIds(prev => updateExpandedKeys(prev, [id], expand));
  }

  return (
    <div className="relative flex h-full min-h-0 overflow-hidden bg-slate-100">
      {/* 左侧历史侧边栏 */}
      <aside
        id={historyId}
        aria-label="纯 BOM 历史记录"
        hidden={!sidebarOpen && !historyDocked}
        className={`shrink-0 flex-col border-r border-slate-200/90 bg-white ${
          sidebarOpen ? 'absolute inset-y-0 left-0 z-30 flex w-72 shadow-xl min-[1200px]:static min-[1200px]:w-64 min-[1200px]:shadow-none' : 'w-10 min-[1200px]:flex'
        }`}
      >
        <div className={`flex h-12 shrink-0 items-center border-b border-slate-200/80 bg-slate-50/50 px-2.5 ${sidebarOpen ? 'justify-between' : 'justify-center'}`}>
          {sidebarOpen && <span className="px-1 text-xs font-semibold tracking-tight text-slate-800">纯 BOM 历史记录</span>}
          <div className="flex items-center gap-0.5">
            {sidebarOpen && (
              <button
                type="button"
                onClick={() => void loadHistory()}
                title="刷新记录"
                aria-label="刷新记录"
                className="flex h-7 w-7 cursor-pointer items-center justify-center rounded-md text-slate-500 transition-colors hover:bg-slate-200/70 hover:text-slate-900"
              >
                <RefreshCw className="h-3.5 w-3.5" />
              </button>
            )}
            <button
              type="button"
              onClick={() => setSidebarOpen(!sidebarOpen)}
              aria-expanded={sidebarOpen}
              title={sidebarOpen ? '收起历史栏' : '展开历史栏'}
              aria-label={sidebarOpen ? '收起历史栏' : '展开历史栏'}
              className="flex h-7 w-7 cursor-pointer items-center justify-center rounded-md text-slate-500 transition-colors hover:bg-slate-200/70 hover:text-slate-900"
            >
              {sidebarOpen ? <PanelLeftClose className="h-4 w-4" /> : <PanelLeftOpen className="h-4 w-4" />}
            </button>
          </div>
        </div>

        {sidebarOpen && (
          <>
            <div className="border-b border-slate-200/80 bg-white px-2.5 py-2">
              <div className="grid grid-cols-2 gap-1 rounded-lg bg-slate-100/90 p-0.5 text-xs">
                <button
                  type="button"
                  onClick={() => setHistoryTab('single')}
                  className={`cursor-pointer rounded-md py-1.5 font-medium transition-all ${
                    historyTab === 'single' ? 'bg-white text-blue-700 shadow-2xs' : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  单图（{jobs.length}）
                </button>
                <button
                  type="button"
                  onClick={() => setHistoryTab('project')}
                  className={`cursor-pointer rounded-md py-1.5 font-medium transition-all ${
                    historyTab === 'project' ? 'bg-white text-blue-700 shadow-2xs' : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  整套项目（{projects.length}）
                </button>
              </div>
            </div>

            {historyError && (
              <div className="m-2.5 rounded-lg border border-red-200/80 bg-red-50 px-2.5 py-2 text-xs text-red-700">{historyError}</div>
            )}
            {historySelectionError && (
              <div role="alert" className="mx-2.5 mt-2.5 rounded-lg border border-red-200/80 bg-red-50 px-2.5 py-2 text-xs/5 text-red-800">
                {historySelectionError} 可再次点击记录重试。
              </div>
            )}

            <div className="min-h-0 flex-1 space-y-1.5 overflow-y-auto overscroll-y-contain p-2.5">
              {historyTab === 'single' ? (
                jobs.length === 0 ? (
                  <div className="flex flex-col items-center justify-center rounded-xl border border-dashed border-slate-200 bg-slate-50/50 px-3 py-10 text-center">
                    <FileSpreadsheet className="h-6 w-6 text-slate-300" />
                    <p className="mt-2 text-xs font-medium text-slate-400">暂无单图纯 BOM 记录</p>
                  </div>
                ) : (
                  jobs.map(job => {
                    const selected = activeJob?.id === job.id && workspaceMode === 'single';
                    const pending = pendingSelection?.mode === 'single' && pendingSelection.id === job.id;
                    return (
                      <div
                        key={job.id}
                        className={`group relative rounded-lg border transition-all ${
                          selected
                            ? 'border-blue-300 border-l-[3px] border-l-blue-600 bg-blue-50/70 shadow-2xs'
                            : pending
                              ? 'border-blue-300 bg-slate-50'
                              : 'border-slate-200/85 bg-white hover:border-slate-300 hover:bg-slate-50/50'
                        }`}
                      >
                        <button
                          type="button"
                          onClick={() => void handleSelectJob(job.id)}
                          aria-current={selected || undefined}
                          aria-busy={pending}
                          className="block w-full cursor-pointer rounded-lg px-2.5 py-2 text-left focus-visible:outline-2 focus-visible:outline-blue-500"
                        >
                          <p className={`truncate pr-6 text-xs font-semibold leading-5 ${selected ? 'text-blue-950' : 'text-slate-900'}`} title={job.title}>
                            {job.title}
                          </p>
                          <div className="mt-1.5 flex items-center justify-between gap-1.5">
                            <span className={`inline-flex items-center gap-1 rounded-full px-1.5 py-0.5 text-[10px] font-medium ${STATUS_BADGE[job.status] ?? 'bg-slate-100 text-slate-700'}`}>
                              <span className={`h-1.5 w-1.5 rounded-full ${STATUS_DOT[job.status] ?? 'bg-slate-400'} ${isActiveStatus(job.status) ? 'animate-pulse' : ''}`} />
                              {AI_QUOTE_JOB_STATUS_LABELS[job.status]}
                            </span>
                            <span className="shrink-0 text-[11px] tabular-nums text-slate-400">{dateFormat.format(new Date(job.createdAt))}</span>
                          </div>
                          {pending && (
                            <span className="mt-1.5 flex items-center gap-1 text-[11px] font-medium text-blue-700">
                              <LoaderCircle className="size-3 animate-spin" />加载详情中
                            </span>
                          )}
                        </button>
                        {!isActiveStatus(job.status) && (
                          <button
                            type="button"
                            onClick={() => {
                              if (!discardRevision()) return;
                              setConfirmAction({ kind: 'delete-job', jobId: job.id, title: job.title });
                            }}
                            title="删除记录"
                            aria-label={`删除 ${job.title}`}
                            className="absolute top-1.5 right-1.5 cursor-pointer rounded-md p-1 text-slate-400 opacity-0 transition-all hover:bg-red-50 hover:text-red-600 group-hover:opacity-100 focus:opacity-100"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        )}
                      </div>
                    );
                  })
                )
              ) : projects.length === 0 ? (
                <div className="flex flex-col items-center justify-center rounded-xl border border-dashed border-slate-200 bg-slate-50/50 px-3 py-10 text-center">
                  <Layers className="h-6 w-6 text-slate-300" />
                  <p className="mt-2 text-xs font-medium text-slate-400">暂无整套项目记录</p>
                </div>
              ) : (
                projects.map(project => {
                  const selected = activeProject?.id === project.id && workspaceMode === 'project';
                  const pending = pendingSelection?.mode === 'project' && pendingSelection.id === project.id;
                  return (
                    <div
                      key={project.id}
                      className={`group relative rounded-lg border transition-all ${
                        selected
                          ? 'border-blue-300 border-l-[3px] border-l-blue-600 bg-blue-50/70 shadow-2xs'
                          : pending
                            ? 'border-blue-300 bg-slate-50'
                            : 'border-slate-200/85 bg-white hover:border-slate-300 hover:bg-slate-50/50'
                      }`}
                    >
                      <button
                        type="button"
                        onClick={() => void handleSelectProject(project.id)}
                        aria-current={selected || undefined}
                        aria-busy={pending}
                        className="block w-full cursor-pointer rounded-lg px-2.5 py-2 text-left focus-visible:outline-2 focus-visible:outline-blue-500"
                      >
                        <p className={`truncate pr-6 text-xs font-semibold leading-5 ${selected ? 'text-blue-950' : 'text-slate-900'}`} title={project.name}>
                          {project.name}
                        </p>
                        <div className="mt-1.5 flex items-center justify-between gap-1.5">
                          <div className="flex min-w-0 items-center gap-1.5">
                            <span className={`inline-flex shrink-0 items-center gap-1 rounded-full px-1.5 py-0.5 text-[10px] font-medium ${STATUS_BADGE[project.status] ?? 'bg-slate-100 text-slate-700'}`}>
                              <span className={`h-1.5 w-1.5 rounded-full ${STATUS_DOT[project.status] ?? 'bg-slate-400'} ${isActiveStatus(project.status) ? 'animate-pulse' : ''}`} />
                              {PROJECT_STATUS_LABELS[project.status] ?? project.status}
                            </span>
                            <span className="truncate text-[11px] font-medium tabular-nums text-slate-500">
                              {project.completedCount}/{project.itemCount} 图
                            </span>
                          </div>
                          <span className="shrink-0 text-[11px] tabular-nums text-slate-400">{dateFormat.format(new Date(project.createdAt))}</span>
                        </div>
                        {pending && (
                          <span className="mt-1.5 flex items-center gap-1 text-[11px] font-medium text-blue-700">
                            <LoaderCircle className="size-3 animate-spin" />加载详情中
                          </span>
                        )}
                      </button>
                      {!isActiveStatus(project.status) && (
                        <button
                          type="button"
                          onClick={() => {
                            if (!discardRevision()) return;
                            setConfirmAction({ kind: 'delete-project', projectId: project.id, name: project.name });
                          }}
                          title="删除项目"
                          aria-label={`删除 ${project.name}`}
                          className="absolute top-1.5 right-1.5 cursor-pointer rounded-md p-1 text-slate-400 opacity-0 transition-all hover:bg-red-50 hover:text-red-600 group-hover:opacity-100 focus:opacity-100"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      )}
                    </div>
                  );
                })
              )}
            </div>
          </>
        )}
      </aside>

      {/* 主工作区 */}
      <div
        ref={workspaceScrollRef}
        className="min-w-0 flex-1 overflow-y-auto px-2 pb-2 [scrollbar-gutter:stable] sm:px-3 sm:pb-3"
        onDragOver={event => {
          const hasFiles = Array.from(event.dataTransfer?.types ?? []).includes('Files')
            || (event.dataTransfer?.files?.length ?? 0) > 0
            || Array.from(event.dataTransfer?.items ?? []).some(item => item.kind === 'file');
          if (!hasFiles) return;
          event.preventDefault();
          if (workspaceMode === 'single' && !importing && !singleSubmitting) setSingleDragging(true);
          if (workspaceMode === 'project' && !importing && !projectLocked) setProjectDragging(true);
        }}
        onDragLeave={event => {
          if (!event.currentTarget.contains(event.relatedTarget as Node | null)) {
            setSingleDragging(false);
            setProjectDragging(false);
          }
        }}
        onDrop={event => {
          const hasFiles = Array.from(event.dataTransfer?.types ?? []).includes('Files')
            || (event.dataTransfer?.files?.length ?? 0) > 0
            || Array.from(event.dataTransfer?.items ?? []).some(item => item.kind === 'file');
          if (!hasFiles) return;
          event.preventDefault();
          setSingleDragging(false);
          setProjectDragging(false);
          if (workspaceMode === 'single') {
            void handleSingleImport(() => extractDroppedEntries(event.dataTransfer));
          } else {
            setProjectFormExpanded(true);
            void handleProjectImport(() => extractDroppedEntries(event.dataTransfer));
          }
        }}
      >
        <div className="mx-auto max-w-7xl space-y-2.5 pt-2 sm:pt-3">
          {/* 顶部模式切换 */}
          <div className="flex flex-wrap items-center gap-2">
            {!sidebarOpen && !historyDocked && (
              <button
                type="button"
                aria-label="展开历史栏"
                aria-controls={historyId}
                aria-expanded={false}
                onClick={() => setSidebarOpen(true)}
                className={aggregateControl}
              >
                <PanelLeftOpen className="size-4" />历史
              </button>
            )}
            <div className="inline-flex max-w-full rounded-xl bg-slate-200/75 p-1 text-xs" role="tablist" aria-label="BOM 模式">
              <button
                type="button"
                role="tab"
                aria-selected={workspaceMode === 'single'}
                disabled={importing}
                onClick={() => { if (discardRevision()) switchWorkspaceMode('single'); }}
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-lg px-3 py-1.5 font-medium transition-all focus-visible:outline-2 focus-visible:outline-blue-500 disabled:opacity-60 ${
                  workspaceMode === 'single' ? 'bg-white text-blue-700 shadow-xs' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                <FileSpreadsheet className="h-4 w-4" />
                <span>单图纯 BOM</span>
                {singleFiles.length > 0 && (
                  <span className="rounded-full bg-blue-100 px-1.5 py-0.2 text-[11px] font-semibold tabular-nums text-blue-700">
                    {singleFiles.length}
                  </span>
                )}
              </button>
              <button
                type="button"
                role="tab"
                aria-selected={workspaceMode === 'project'}
                disabled={importing}
                onClick={() => { if (discardRevision()) switchWorkspaceMode('project'); }}
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-lg px-3 py-1.5 font-medium transition-all focus-visible:outline-2 focus-visible:outline-blue-500 disabled:opacity-60 ${
                  workspaceMode === 'project' ? 'bg-white text-blue-700 shadow-xs' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                <Layers className="h-4 w-4" />
                <span>整套项目</span>
                {draftGroups.length > 0 && (
                  <span className={`rounded-full px-1.5 py-0.2 text-[11px] font-semibold tabular-nums ${
                    isOverProjectLimit ? 'bg-red-100 text-red-700' : 'bg-blue-100 text-blue-700'
                  }`}>
                    {draftGroups.length}
                  </span>
                )}
              </button>
            </div>
            <button
              type="button"
              onClick={() => setArchiveTarget({ source: 'ai_bom' })}
              className={aggregateControl}
            >
              <FileText className="size-3.5" />原件追溯
            </button>
            {workspaceMode === 'project' && !showProjectForm && (
              <div
                role="group"
                aria-label="整套项目图纸拖放区"
                onDrop={event => {
                  event.preventDefault();
                  event.stopPropagation();
                  setProjectDragging(false);
                  setProjectFormExpanded(true);
                  void handleProjectImport(() => extractDroppedEntries(event.dataTransfer));
                }}
                className={`ml-auto flex flex-wrap items-center gap-x-2 rounded-md ${projectDragging ? 'bg-blue-50 ring-2 ring-blue-400' : ''}`}
              >
                <span className="hidden text-xs text-slate-500 sm:inline">拖入图纸、文件夹或压缩包</span>
                <button type="button" onClick={() => setProjectFormExpanded(true)} className={aggregateControl}>
                  <UploadCloud className="size-4 text-blue-700" />新建项目
                </button>
              </div>
            )}
          </div>

          {!sidebarOpen && historySelectionError && (
            <div role="alert" className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-xs/5 text-red-800">
              {historySelectionError} 可从历史栏重新打开记录。
            </div>
          )}
          {actionError && (
            <div role="alert" className="flex items-center justify-between rounded-xl border border-red-200 bg-red-50 px-4 py-2.5 text-sm text-red-700">
              <span>{actionError}</span>
              <button type="button" onClick={() => setActionError('')} className="cursor-pointer p-1 hover:text-red-900">
                <X className="h-4 w-4" />
              </button>
            </div>
          )}

          {/* 模式一：单图纯 BOM */}
          {workspaceMode === 'single' && (
            <>
              <form onSubmit={event => void handleSingleSubmit(event)} className="space-y-3.5 rounded-xl border border-slate-200/90 bg-white p-4 shadow-xs sm:p-5">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <h3 className="text-sm font-semibold text-slate-900">上传单产品图纸</h3>
                    <p className="text-xs text-slate-500">支持 PDF / JPG / PNG（1~5 份，合计 ≤ 20 MB、≤ 6 页），拖入压缩包或多图号自动切至整套项目</p>
                  </div>
                </div>

                <div
                  role="group"
                  aria-label="单图纯 BOM 拖放区"
                  onDragEnter={event => { event.preventDefault(); if (!importing && !singleSubmitting) setSingleDragging(true); }}
                  onDragOver={event => { event.preventDefault(); if (!importing && !singleSubmitting) setSingleDragging(true); }}
                  onDragLeave={event => {
                    if (!event.currentTarget.contains(event.relatedTarget as Node | null)) setSingleDragging(false);
                  }}
                  onDrop={event => {
                    event.preventDefault();
                    event.stopPropagation();
                    setSingleDragging(false);
                    void handleSingleImport(() => extractDroppedEntries(event.dataTransfer));
                  }}
                  className={`rounded-xl border border-dashed transition-all ${
                    singleDragging
                      ? 'border-blue-500 bg-blue-50/80 ring-2 ring-blue-100'
                      : 'border-slate-300 bg-slate-50/60 hover:border-blue-300 hover:bg-blue-50/25'
                  } ${singleFiles.length > 0 ? 'flex flex-wrap items-center justify-between gap-3 px-4 py-3' : 'flex flex-col items-center justify-center px-4 py-6 text-center'}`}
                >
                  {singleFiles.length > 0 ? (
                    <>
                      <div className="flex min-w-0 items-center gap-2.5">
                        <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-blue-50 text-blue-600">
                          <UploadCloud className="h-4 w-4" />
                        </div>
                        <div className="min-w-0 text-left">
                          <p className="truncate text-xs font-medium text-slate-800">
                            {singleDragging ? '松开鼠标即可追加图纸' : '继续拖拽图纸、文件夹或压缩包到此区域'}
                          </p>
                          <p className="text-[11px] tabular-nums text-slate-500">
                            已选 {singleFiles.length}/5 份 · 合计 {formatFileSize(singleTotalBytes)} / 20 MB
                          </p>
                        </div>
                      </div>
                      <div className="flex flex-wrap items-center gap-2">
                        <button
                          type="button"
                          disabled={importing || singleSubmitting}
                          onClick={() => singleFileInputRef.current?.click()}
                          className={compactBtn}
                        >
                          <UploadCloud className="h-3.5 w-3.5" />
                          继续添加
                        </button>
                        <button
                          type="button"
                          disabled={importing || singleSubmitting}
                          onClick={() => singleFolderInputRef.current?.click()}
                          className={compactBtn}
                        >
                          <FolderOpen className="h-3.5 w-3.5" />
                          导入文件夹
                        </button>
                      </div>
                    </>
                  ) : (
                    <>
                      <div className={`flex h-11 w-11 items-center justify-center rounded-full ${singleDragging ? 'bg-blue-100 text-blue-600' : 'bg-white text-blue-600 shadow-2xs ring-1 ring-slate-200/80'}`}>
                        <UploadCloud className="h-5 w-5" />
                      </div>
                      <p className="mt-2.5 text-sm font-medium text-slate-800">
                        {singleDragging ? '松开鼠标即可导入（压缩包/项目图纸将自动切至整套项目）' : '拖拽图纸、文件夹或 ZIP / RAR / 7z 压缩包到此处'}
                      </p>
                      <p className="mt-1 text-xs text-slate-500">
                        拖入压缩包、文件夹、超过 5 份或多图号项目图纸时，会自动切换至「整套项目」批量队列
                      </p>
                      <div className="mt-3.5 flex flex-wrap items-center justify-center gap-2">
                        <button
                          type="button"
                          disabled={importing || singleSubmitting}
                          onClick={() => singleFileInputRef.current?.click()}
                          className={secondaryBtn}
                        >
                          <UploadCloud className="h-4 w-4" />
                          选择图纸/压缩包
                        </button>
                        <button
                          type="button"
                          disabled={importing || singleSubmitting}
                          onClick={() => singleFolderInputRef.current?.click()}
                          className={secondaryBtn}
                        >
                          <FolderOpen className="h-4 w-4" />
                          导入文件夹
                        </button>
                      </div>
                    </>
                  )}
                  <input
                    ref={singleFileInputRef}
                    type="file"
                    multiple
                    accept={AI_QUOTE_ACCEPT}
                    className="hidden"
                    onChange={event => {
                      const files = Array.from(event.target.files ?? []);
                      event.target.value = '';
                      void handleSingleImport(() => ({ files, hasDirectory: false }));
                    }}
                  />
                  <input
                    ref={singleFolderInputRef}
                    type="file"
                    multiple
                    {...directoryInputProps}
                    aria-label="单图导入文件夹"
                    className="hidden"
                    onChange={event => {
                      const files = Array.from(event.target.files ?? []);
                      event.target.value = '';
                      if (files.length) void handleSingleImport(() => ({ files, hasDirectory: true }));
                    }}
                  />
                </div>

                {importing && (
                  <div role="status" className="flex items-center gap-2 rounded-lg border border-blue-200/80 bg-blue-50/90 px-3.5 py-2 text-xs font-medium text-blue-800">
                    <LoaderCircle className="h-4 w-4 shrink-0 animate-spin" />
                    <span>正在解析文件夹或解压压缩包，请稍候…</span>
                  </div>
                )}

                {singleNotice && (
                  <div role="status" className="flex items-center justify-between gap-2 rounded-lg border border-blue-200/80 bg-blue-50/70 px-3 py-2 text-xs text-blue-800">
                    <div className="flex items-center gap-2">
                      <CheckCircle2 className="h-4 w-4 shrink-0 text-blue-600" />
                      <span>{singleNotice}</span>
                    </div>
                    <button type="button" onClick={() => setSingleNotice('')} aria-label="关闭提示" className="cursor-pointer rounded p-0.5 text-blue-500 hover:bg-blue-100 hover:text-blue-800">
                      <X className="h-3.5 w-3.5" />
                    </button>
                  </div>
                )}

                {singleError && (
                  <div role="alert" className="flex items-center justify-between gap-2 rounded-lg border border-red-200/80 bg-red-50 px-3 py-2 text-xs text-red-700">
                    <div className="flex items-center gap-2">
                      <AlertTriangle className="h-4 w-4 shrink-0 text-red-600" />
                      <span>{singleError}</span>
                    </div>
                    <button type="button" onClick={() => setSingleError('')} aria-label="关闭错误" className="cursor-pointer rounded p-0.5 text-red-500 hover:bg-red-100 hover:text-red-800">
                      <X className="h-3.5 w-3.5" />
                    </button>
                  </div>
                )}

                {singleFiles.length > 0 && (
                  <div className="space-y-2 rounded-xl border border-slate-200/90 bg-slate-50/70 p-3">
                    <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                      <span className="font-medium text-slate-700 tabular-nums">
                        已选 {singleFiles.length}/5 份 · 合计 {formatFileSize(singleTotalBytes)} / 20 MB
                      </span>
                      <div className="flex flex-wrap items-center gap-2">
                        {singleFiles.length >= 2 && (
                          <button
                            type="button"
                            disabled={importing || singleSubmitting}
                            onClick={() => void handleConvertSingleToProject()}
                            className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-blue-200 bg-white px-2.5 py-1 font-medium text-blue-700 transition-colors hover:bg-blue-50 disabled:opacity-50"
                          >
                            <Layers className="h-3.5 w-3.5" />
                            转为整套项目（{singleFiles.length} 张）
                          </button>
                        )}
                        <button
                          type="button"
                          disabled={importing || singleSubmitting}
                          onClick={() => { setSingleFiles([]); setSingleNotice(''); setSingleError(''); }}
                          className="cursor-pointer rounded-md border border-slate-200 bg-white px-2 py-1 text-slate-600 transition-colors hover:bg-red-50 hover:text-red-600 disabled:opacity-50"
                        >
                          清空
                        </button>
                      </div>
                    </div>
                    <div className="flex flex-wrap gap-2">
                      {singleFiles.map((file, idx) => (
                        <span key={`${file.name}-${idx}`} className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-2.5 py-1 text-xs text-slate-700 shadow-2xs">
                          <FileText className="h-3.5 w-3.5 shrink-0 text-blue-500" />
                          <span className="max-w-52 truncate font-medium" title={file.name}>{file.name}</span>
                          <span className="tabular-nums text-slate-400">({formatFileSize(file.size)})</span>
                          <button
                            type="button"
                            onClick={() => setSingleFiles(prev => prev.filter((_, i) => i !== idx))}
                            aria-label={`移除 ${file.name}`}
                            className="cursor-pointer text-slate-400 hover:text-red-600"
                          >
                            <X className="h-3.5 w-3.5" />
                          </button>
                        </span>
                      ))}
                    </div>
                  </div>
                )}

                <div>
                  <label className="block text-xs font-medium text-slate-700">
                    补充说明（可选，最多 2000 字）
                    <textarea
                      rows={2}
                      maxLength={2000}
                      value={singleNotes}
                      onChange={event => setSingleNotes(event.target.value)}
                      placeholder="例如：客户指定压接端子替代型号、某接口不装胶壳、线材护套特殊要求等…"
                      className={fieldCls}
                    />
                  </label>
                </div>

                <div className="rounded-xl border border-slate-200/85 bg-slate-50/70">
                  <button
                    type="button"
                    aria-expanded={singleStrategyExpanded}
                    onClick={() => setSingleStrategyExpanded(prev => !prev)}
                    className="flex w-full cursor-pointer flex-wrap items-center justify-between gap-2 px-3.5 py-2.5 text-left transition-colors hover:bg-slate-100/70"
                  >
                    <div className="flex flex-wrap items-center gap-1.5 text-xs">
                      <span className="inline-flex items-center gap-1.5 font-semibold text-slate-700">
                        <SlidersHorizontal className="h-3.5 w-3.5 text-slate-500" />
                        大模型配置修改
                      </span>
                      <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                        {MODEL_LABELS[singleModel]}
                      </span>
                      <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                        {AI_BOM_DEPTH_LABELS[singleDepth]}
                      </span>
                      {singleDepth !== 'fast' && (
                        <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                          {CRITIC_LABELS[singleCritic]}
                        </span>
                      )}
                      <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                        {AI_QUOTE_REASONING_EFFORT_LABELS[singleEffort]}
                      </span>
                    </div>
                    <span className="inline-flex items-center gap-1 text-xs font-medium text-blue-700">
                      {singleStrategyExpanded ? '收起配置' : '展开配置'}
                      {singleStrategyExpanded ? <ChevronDown className="h-3.5 w-3.5" /> : <ChevronRight className="h-3.5 w-3.5" />}
                    </span>
                  </button>
                  {singleStrategyExpanded && (
                    <div className="grid gap-3 border-t border-slate-200/80 p-3.5 sm:grid-cols-2 lg:grid-cols-4">
                      <label className="block text-xs font-medium text-slate-700">
                        主解析模型
                        <select value={singleModel} onChange={event => setSingleModel(event.target.value as AiBomModelKey)} className={fieldCls}>
                          {(Object.keys(MODEL_LABELS) as AiBomModelKey[]).map(key => (
                            <option key={key} value={key}>{MODEL_LABELS[key]}</option>
                          ))}
                        </select>
                      </label>
                      <label className="block text-xs font-medium text-slate-700">
                        解析深度
                        <select value={singleDepth} onChange={event => setSingleDepth(event.target.value as AiBomDepth)} className={fieldCls}>
                          {(Object.keys(AI_BOM_DEPTH_LABELS) as AiBomDepth[]).map(key => (
                            <option key={key} value={key}>{AI_BOM_DEPTH_LABELS[key]}</option>
                          ))}
                        </select>
                      </label>
                      <label className="block text-xs font-medium text-slate-700">
                        反方复核模型
                        <select
                          value={singleCritic}
                          disabled={singleDepth === 'fast'}
                          onChange={event => setSingleCritic(event.target.value as AiBomCriticModelKey)}
                          className={fieldCls}
                        >
                          {(Object.keys(CRITIC_LABELS) as AiBomCriticModelKey[]).map(key => (
                            <option key={key} value={key}>{CRITIC_LABELS[key]}</option>
                          ))}
                        </select>
                      </label>
                      <label className="block text-xs font-medium text-slate-700">
                        推理强度
                        <select value={singleEffort} onChange={event => setSingleEffort(event.target.value as AiQuoteReasoningEffort)} className={fieldCls}>
                          {(Object.keys(AI_QUOTE_REASONING_EFFORT_LABELS) as AiQuoteReasoningEffort[]).map(key => (
                            <option key={key} value={key}>{AI_QUOTE_REASONING_EFFORT_LABELS[key]}</option>
                          ))}
                        </select>
                      </label>
                    </div>
                  )}
                </div>

                <div className="flex flex-wrap items-center justify-end gap-2.5 border-t border-slate-100 pt-3">
                  {bypassControl}
                  <button type="submit" disabled={!!draft || !singleFiles.length || singleSubmitting || importing} className={primaryBtn}>
                    {singleSubmitting && <LoaderCircle className="h-4 w-4 animate-spin" />}
                    开始纯 BOM 拆解
                  </button>
                </div>
              </form>

              {/* 单图任务结果展示 */}
              {activeJob && (
                <section className="space-y-4 rounded-xl border border-slate-200 bg-white p-5 shadow-2xs">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div>
                      <div className="flex flex-wrap items-center gap-2">
                        <h3 className="text-base font-semibold text-slate-900">{activeJob.result?.title ?? activeJob.title}</h3>
                        {activeJob.externalProjectNo && (
                          <span className="rounded-md bg-slate-100 px-2 py-0.5 font-mono text-xs font-medium text-slate-700">
                            项目 {activeJob.externalProjectNo}
                          </span>
                        )}
                        <span className={`rounded-md px-2 py-0.5 text-xs font-medium ${STATUS_BADGE[activeJob.status] ?? 'bg-slate-100 text-slate-700'}`}>
                          {AI_QUOTE_JOB_STATUS_LABELS[activeJob.status]}
                        </span>
                        {activeJob.result && (
                          <span className={`rounded-md px-2 py-0.5 text-xs font-semibold ${VERDICT_META[activeJob.result.audit.overallVerdict].badge}`}>
                            {VERDICT_META[activeJob.result.audit.overallVerdict].label}
                          </span>
                        )}
                      </div>
                      <p className="mt-1 text-xs text-slate-500">
                        配置模型：{activeJob.modelLabel}
                        {activeJob.result?.routing?.fastPath && ' · 受控纯表解析'}
                        {activeJob.criticModelLabel ? ` · 复核：${activeJob.criticModelLabel}` : ''}
                        {activeJob.result?.lengthMm ? ` · 成品长度：${activeJob.result.lengthMm} mm` : ''}
                        {activeJob.result ? ` · 共 ${activeJob.result.bomItems.length} 项物料` : ''}
                      </p>
                    </div>

                    <div className="flex flex-wrap items-center gap-2">
                      {isActiveStatus(activeJob.status) && (
                        <button
                          type="button"
                          onClick={() => setConfirmAction({ kind: 'cancel-job', jobId: activeJob.id, title: activeJob.title })}
                          className={secondaryBtn}
                        >
                          取消任务
                        </button>
                      )}
                      {activeJob.pageCount > 0 && !isActiveStatus(activeJob.status) && (
                        <button type="button" className={secondaryBtn} onClick={() => openPagePreview(activeJob)}>
                          <ImageIcon className="h-4 w-4" />
                          查看原图（{activeJob.pageCount} 页）
                        </button>
                      )}
                      <button
                        type="button"
                        className={secondaryBtn}
                        onClick={() => setArchiveTarget({ jobId: activeJob.id, source: 'ai_bom' })}
                      >
                        <FileText className="h-4 w-4" />
                        原件
                      </button>
                      {activeJob.result && (
                        <>
                          <button type="button" className={secondaryBtn} onClick={() => openDiffModal(activeJob)}>
                            <GitCompareArrows className="h-4 w-4" />
                            版本对比 / 排查
                          </button>
                          <button type="button" className={secondaryBtn} disabled={!!draft || !!pendingSelection}
                            onClick={() => void beginRevision(activeJob)}>修订 BOM</button>
                          <button disabled={!!draft}
                            type="button"
                            onClick={() => void handleCopyJson(`job-${activeJob.id}`, buildSingleBomJsonPayload(activeJob))}
                            className={secondaryBtn}
                          >
                            {copiedId === `job-${activeJob.id}` ? <Check className="h-4 w-4 text-emerald-600" /> : <Copy className="h-4 w-4" />}
                            {copiedId === `job-${activeJob.id}` ? '已复制 JSON' : '复制 JSON'}
                          </button>
                          <button disabled={!!draft} type="button" className={secondaryBtn} onClick={() => downloadBomJson(activeJob.title, buildSingleBomJsonPayload(activeJob))}>下载 JSON</button>
                          <button disabled={!!draft}
                            type="button"
                            onClick={() => handleExportSingleXlsx(activeJob.title, activeJob.result!)}
                            className={primaryBtn}
                          >
                            <Download className="h-4 w-4" />
                            导出 XLSX
                          </button>
                        </>
                      )}
                    </div>
                  </div>

                  {showMetrics && !isActiveStatus(activeJob.status) &&
                    <RunCostSummaryBar key={activeJob.id} userId={userId} metrics={activeJob.runMetrics}
                      canEditPricing={userRole === 'admin'} onPricingSaved={() => void refreshRunMetrics(activeJob)} />}
                  {isActiveStatus(activeJob.status) && (
                    <div className="flex items-center gap-2.5 rounded-lg border border-blue-200 bg-blue-50 px-4 py-3 text-sm text-blue-800">
                      <LoaderCircle className="h-4 w-4 animate-spin" />
                      <span>当前阶段：{formatStage(activeJob.stage as AiQuoteJobStage)}…</span>
                    </div>
                  )}

                  {activeJob.error && (
                    <div role="alert" className="rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700">
                      {activeJob.error}
                    </div>
                  )}

                  {activeJob.result && (
                    <div className="space-y-4">
                      {revisionPanel(activeJob)}
                      <BomReviewStatus result={activeJob.result} version={activeJob.revisionCount} />
                      <AuditAndQuestions
                        summary={activeJob.result.audit.summary}
                        questions={activeJob.result.questions}
                        findings={activeJob.result.auditFindings}
                        manualReview={activeJob.result.manualReview}
                      />
                      <BomItemsTable items={activeJob.result.bomItems} />
                      {activeJob.result.techRequirements.length > 0 && (
                        <div className="rounded-xl border border-slate-200 bg-slate-50/70 p-4">
                          <h4 className="text-xs font-semibold text-slate-700">图纸技术要求</h4>
                          <ul className="mt-2 list-disc space-y-1 pl-5 text-xs text-slate-700">
                            {activeJob.result.techRequirements.map((req, idx) => (
                              <li key={`${idx}-${req}`}>{req}</li>
                            ))}
                          </ul>
                        </div>
                      )}
                    </div>
                  )}
                </section>
              )}
            </>
          )}

          {/* 模式二：整套项目纯 BOM（1~30 张子图） */}
          {workspaceMode === 'project' && (
            <>
              {showProjectForm && (
                <form onSubmit={event => void handleProjectSubmit(event)} className="space-y-3.5 rounded-xl border border-slate-200/90 bg-white p-4 shadow-xs sm:p-5">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <h3 className="text-sm font-semibold text-slate-900">新建整套项目纯 BOM（支持 1~{MAX_PROJECT_DRAWINGS} 张子图批量汇总）</h3>
                      <p className="text-xs text-slate-500">支持直接拖入多张图纸、文件夹或 ZIP / RAR / 7z 压缩包，按规格+单位+客供精确汇总整套 BOM。</p>
                    </div>
                    {activeProject && draftGroups.length === 0 && (
                      <button
                        type="button"
                        onClick={() => setProjectFormExpanded(false)}
                        className="cursor-pointer rounded-md px-2.5 py-1 text-xs font-medium text-slate-500 transition-colors hover:bg-slate-100 hover:text-slate-800"
                      >
                        收起表单
                      </button>
                    )}
                  </div>

                  <div
                    role="group"
                    aria-label="整套项目图纸拖放区"
                    onDragEnter={event => { event.preventDefault(); if (!projectLocked && !importing) setProjectDragging(true); }}
                    onDragOver={event => { event.preventDefault(); if (!projectLocked && !importing) setProjectDragging(true); }}
                    onDragLeave={event => {
                      if (!event.currentTarget.contains(event.relatedTarget as Node | null)) setProjectDragging(false);
                    }}
                    onDrop={event => {
                      event.preventDefault();
                      event.stopPropagation();
                      setProjectDragging(false);
                      void handleProjectImport(() => extractDroppedEntries(event.dataTransfer));
                    }}
                    className={`rounded-xl border border-dashed transition-all ${
                      projectDragging
                        ? 'border-blue-500 bg-blue-50/80 ring-2 ring-blue-100'
                        : projectLocked
                          ? 'border-slate-200 bg-slate-50/60'
                          : 'border-slate-300 bg-slate-50/60 hover:border-blue-300 hover:bg-blue-50/25'
                    } ${draftGroups.length > 0 ? 'flex flex-wrap items-center justify-between gap-3 px-4 py-2.5' : 'flex flex-col items-center justify-center px-4 py-6 text-center'}`}
                  >
                    {draftGroups.length > 0 ? (
                      <>
                        <div className="flex min-w-0 items-center gap-2.5">
                          <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-blue-50 text-blue-600">
                            <UploadCloud className="h-4 w-4" />
                          </div>
                          <div className="min-w-0 text-left">
                            <p className="truncate text-xs font-medium text-slate-800">
                              {projectDragging
                                ? '松开鼠标即可追加到子图队列'
                                : projectLocked
                                  ? '当前子图队列已锁定，正在同步上传或等待草稿继续'
                                  : '继续拖拽子图 PDF / 图片、文件夹或压缩包到此区域追加'}
                            </p>
                            <p className="text-[11px] tabular-nums text-slate-500">
                              已导入{' '}
                              <strong className={isOverProjectLimit ? 'text-red-600' : 'text-slate-700'}>
                                {draftGroups.length}/{MAX_PROJECT_DRAWINGS}
                              </strong>{' '}
                              张 · 自动去重同文件名及大小 · 单张最多 5 份、≤ 20 MB
                            </p>
                          </div>
                        </div>
                        <div className="flex flex-wrap items-center gap-2">
                          <button
                            type="button"
                            disabled={projectLocked || importing}
                            onClick={() => projectFileInputRef.current?.click()}
                            className={compactBtn}
                          >
                            <UploadCloud className="h-3.5 w-3.5" />
                            添加图纸/压缩包
                          </button>
                          <button
                            type="button"
                            disabled={projectLocked || importing}
                            onClick={() => projectFolderInputRef.current?.click()}
                            className={compactBtn}
                          >
                            <FolderOpen className="h-3.5 w-3.5" />
                            导入文件夹
                          </button>
                        </div>
                      </>
                    ) : (
                      <>
                        <div className={`flex h-11 w-11 items-center justify-center rounded-full ${projectDragging ? 'bg-blue-100 text-blue-600' : 'bg-white text-blue-600 shadow-2xs ring-1 ring-slate-200/80'}`}>
                          <UploadCloud className="h-5 w-5" />
                        </div>
                        <p className="mt-2.5 text-sm font-medium text-slate-800">
                          {projectDragging ? '松开鼠标即可导入子图队列' : '拖拽子图 PDF / 图片、文件夹或 ZIP / RAR / 7z 压缩包到此区域'}
                        </p>
                        <div className="mt-3 flex flex-wrap items-center justify-center gap-2">
                          <button
                            type="button"
                            disabled={projectLocked || importing}
                            onClick={() => projectFileInputRef.current?.click()}
                            className={secondaryBtn}
                          >
                            <UploadCloud className="h-4 w-4" />
                            添加图纸/压缩包
                          </button>
                          <button
                            type="button"
                            disabled={projectLocked || importing}
                            onClick={() => projectFolderInputRef.current?.click()}
                            className={secondaryBtn}
                          >
                            <FolderOpen className="h-4 w-4" />
                            导入文件夹
                          </button>
                        </div>
                        <p className="mt-2.5 text-xs text-slate-500 tabular-nums">
                          当前已导入{' '}
                          <strong className={isOverProjectLimit ? 'text-red-600' : 'text-slate-700'}>
                            {draftGroups.length}/{MAX_PROJECT_DRAWINGS}
                          </strong>{' '}
                          张子图 · 自动去重同文件名及大小的重复图纸 · 单张子图最多 5 份、≤ 20 MB
                        </p>
                      </>
                    )}
                    <input
                      ref={projectFileInputRef}
                      type="file"
                      multiple
                      accept={AI_QUOTE_ACCEPT}
                      className="hidden"
                      onChange={event => {
                        const files = Array.from(event.target.files ?? []);
                        event.target.value = '';
                        void handleProjectImport(() => ({ files, hasDirectory: false }));
                      }}
                    />
                    <input
                      ref={projectFolderInputRef}
                      type="file"
                      multiple
                      {...directoryInputProps}
                      className="hidden"
                      onChange={event => {
                        const files = Array.from(event.target.files ?? []);
                        event.target.value = '';
                        if (files.length) void handleProjectImport(() => ({ files, hasDirectory: true }));
                      }}
                    />
                  </div>

                  {importing && (
                    <div role="status" className="flex items-center gap-2 rounded-lg border border-blue-200/80 bg-blue-50/90 px-3.5 py-2 text-xs font-medium text-blue-800">
                      <LoaderCircle className="h-4 w-4 shrink-0 animate-spin" />
                      <span>正在解析文件夹或解压压缩包，请稍候…</span>
                    </div>
                  )}

                  {projectNotice && (
                    <div role="status" className="flex items-center justify-between gap-2 rounded-lg border border-blue-200/80 bg-blue-50/70 px-3 py-2 text-xs text-blue-800">
                      <div className="flex items-center gap-2">
                        <CheckCircle2 className="h-4 w-4 shrink-0 text-blue-600" />
                        <span>{projectNotice}</span>
                      </div>
                      <button type="button" onClick={() => setProjectNotice('')} aria-label="关闭导入提示" className="cursor-pointer rounded p-0.5 text-blue-500 hover:bg-blue-100 hover:text-blue-800">
                        <X className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  )}

                  {isOverProjectLimit && (
                    <div role="alert" className="flex items-center gap-2 rounded-lg border border-red-200/80 bg-red-50 px-3 py-2 text-xs font-medium text-red-700">
                      <AlertTriangle className="h-4 w-4 shrink-0 text-red-600" />
                      <span>当前子图数（{draftGroups.length} 张）已超过单项目上限（{MAX_PROJECT_DRAWINGS} 张），请移除多余子图后再提交。</span>
                    </div>
                  )}

                  {projectError && (
                    <div role="alert" className="flex items-center justify-between gap-2 rounded-lg border border-red-200/80 bg-red-50 px-3 py-2 text-xs text-red-700">
                      <div className="flex items-center gap-2">
                        <AlertTriangle className="h-4 w-4 shrink-0 text-red-600" />
                        <span>{projectError}</span>
                      </div>
                      <button type="button" onClick={() => setProjectError('')} aria-label="关闭项目错误" className="cursor-pointer rounded p-0.5 text-red-500 hover:bg-red-100 hover:text-red-800">
                        <X className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  )}

                  <div className="grid gap-3 sm:grid-cols-12">
                    <label className="block text-xs font-medium text-slate-700 sm:col-span-6">
                      项目名称
                      <input
                        type="text"
                        maxLength={160}
                        disabled={projectLocked}
                        value={projectOptions.name}
                        onChange={event => setProjectOptions(prev => ({ ...prev, name: event.target.value }))}
                        placeholder="例如：控制柜整套线束"
                        className={fieldCls}
                      />
                    </label>
                    <label className="block text-xs font-medium text-slate-700 sm:col-span-4">
                      数量模式
                      <select
                        disabled={projectLocked}
                        value={projectOptions.quantityMode}
                        onChange={event => setProjectOptions(prev => ({ ...prev, quantityMode: event.target.value as 'set' | 'independent' }))}
                        className={fieldCls}
                      >
                        <option value="set">按套汇总（整套 BOM）</option>
                        <option value="independent">各子图独立数量</option>
                      </select>
                    </label>
                    <label className="block text-xs font-medium text-slate-700 sm:col-span-2">
                      {projectOptions.quantityMode === 'set' ? '订单套数' : '默认套数'}
                      <input
                        type="number"
                        min={1}
                        max={1000000}
                        disabled={projectLocked || projectOptions.quantityMode !== 'set'}
                        value={projectOptions.setQuantity}
                        onChange={event => setProjectOptions(prev => ({ ...prev, setQuantity: Math.max(1, Number(event.target.value) || 1) }))}
                        className={`${fieldCls} tabular-nums`}
                      />
                    </label>
                  </div>

                  <div className="rounded-xl border border-slate-200/85 bg-slate-50/70">
                    <button
                      type="button"
                      aria-expanded={projectStrategyExpanded}
                      onClick={() => setProjectStrategyExpanded(prev => !prev)}
                      className="flex w-full cursor-pointer flex-wrap items-center justify-between gap-2 px-3.5 py-2.5 text-left transition-colors hover:bg-slate-100/70"
                    >
                      <div className="flex flex-wrap items-center gap-1.5 text-xs">
                        <span className="inline-flex items-center gap-1.5 font-semibold text-slate-700">
                          <SlidersHorizontal className="h-3.5 w-3.5 text-slate-500" />
                          大模型配置修改
                        </span>
                        <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                          {MODEL_LABELS[projectOptions.modelKey]}
                        </span>
                        <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                          {AI_BOM_DEPTH_LABELS[projectOptions.analysisDepth]}
                        </span>
                        {projectOptions.analysisDepth !== 'fast' && (
                          <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                            {CRITIC_LABELS[projectOptions.criticModelKey]}
                          </span>
                        )}
                        <span className="rounded-md bg-white px-2 py-0.5 text-[11px] font-medium text-slate-600 ring-1 ring-inset ring-slate-200/80">
                          {AI_QUOTE_REASONING_EFFORT_LABELS[projectOptions.reasoningEffort]}
                        </span>
                        {projectOptions.notes.trim() && (
                          <span className="rounded-md bg-blue-50 px-2 py-0.5 text-[11px] font-medium text-blue-700 ring-1 ring-inset ring-blue-200/80">
                            已填公共说明
                          </span>
                        )}
                      </div>
                      <span className="inline-flex items-center gap-1 text-xs font-medium text-blue-700">
                        {projectStrategyExpanded ? '收起配置' : '展开配置'}
                        {projectStrategyExpanded ? <ChevronDown className="h-3.5 w-3.5" /> : <ChevronRight className="h-3.5 w-3.5" />}
                      </span>
                    </button>

                    {projectStrategyExpanded && (
                      <div className="space-y-3 border-t border-slate-200/80 p-3.5">
                        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                          <label className="block text-xs font-medium text-slate-700">
                            主解析模型
                            <select
                              disabled={projectLocked}
                              value={projectOptions.modelKey}
                              onChange={event => setProjectOptions(prev => ({ ...prev, modelKey: event.target.value as AiBomModelKey }))}
                              className={fieldCls}
                            >
                              {(Object.keys(MODEL_LABELS) as AiBomModelKey[]).map(key => (
                                <option key={key} value={key}>{MODEL_LABELS[key]}</option>
                              ))}
                            </select>
                          </label>
                          <label className="block text-xs font-medium text-slate-700">
                            解析深度
                            <select
                              disabled={projectLocked}
                              value={projectOptions.analysisDepth}
                              onChange={event => setProjectOptions(prev => ({ ...prev, analysisDepth: event.target.value as AiBomDepth }))}
                              className={fieldCls}
                            >
                              {(Object.keys(AI_BOM_DEPTH_LABELS) as AiBomDepth[]).map(key => (
                                <option key={key} value={key}>{AI_BOM_DEPTH_LABELS[key]}</option>
                              ))}
                            </select>
                          </label>
                          <label className="block text-xs font-medium text-slate-700">
                            反方复核模型
                            <select
                              disabled={projectLocked || projectOptions.analysisDepth === 'fast'}
                              value={projectOptions.criticModelKey}
                              onChange={event => setProjectOptions(prev => ({ ...prev, criticModelKey: event.target.value as AiBomCriticModelKey }))}
                              className={fieldCls}
                            >
                              {(Object.keys(CRITIC_LABELS) as AiBomCriticModelKey[]).map(key => (
                                <option key={key} value={key}>{CRITIC_LABELS[key]}</option>
                              ))}
                            </select>
                          </label>
                          <label className="block text-xs font-medium text-slate-700">
                            推理强度
                            <select
                              disabled={projectLocked}
                              value={projectOptions.reasoningEffort}
                              onChange={event => setProjectOptions(prev => ({ ...prev, reasoningEffort: event.target.value as AiQuoteReasoningEffort }))}
                              className={fieldCls}
                            >
                              {(Object.keys(AI_QUOTE_REASONING_EFFORT_LABELS) as AiQuoteReasoningEffort[]).map(key => (
                                <option key={key} value={key}>{AI_QUOTE_REASONING_EFFORT_LABELS[key]}</option>
                              ))}
                            </select>
                          </label>
                        </div>

                        <label className="block text-xs font-medium text-slate-700">
                          整套公共说明（可选，会随每张子图下发）
                          <textarea
                            rows={2}
                            maxLength={2000}
                            disabled={projectLocked}
                            value={projectOptions.notes}
                            onChange={event => setProjectOptions(prev => ({ ...prev, notes: event.target.value }))}
                            placeholder="例如：所有连接器统一按原厂品牌提取，不替换国产…"
                            className={fieldCls}
                          />
                        </label>
                      </div>
                    )}
                  </div>

                  {draftGroups.length > 0 && (
                    <div className="overflow-hidden rounded-xl border border-slate-200/90 bg-white">
                      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200/80 bg-slate-50/90 px-3 py-2">
                        <div className="flex flex-wrap items-center gap-2.5 text-xs">
                          <span className={`inline-flex items-center rounded-full px-2.5 py-0.5 font-semibold tabular-nums ${
                            isOverProjectLimit
                              ? 'bg-red-100 text-red-700'
                              : draftGroups.length >= MAX_PROJECT_DRAWINGS
                                ? 'bg-amber-100 text-amber-800'
                                : 'bg-blue-100 text-blue-700'
                          }`}>
                            已导入 {draftGroups.length}/{MAX_PROJECT_DRAWINGS} 张子图
                          </span>
                          <div className="hidden h-1.5 w-20 overflow-hidden rounded-full bg-slate-200 sm:block" aria-hidden="true">
                            <div
                              className={`h-full rounded-full transition-all ${
                                isOverProjectLimit ? 'bg-red-500' : draftGroups.length >= MAX_PROJECT_DRAWINGS ? 'bg-amber-500' : 'bg-blue-600'
                              }`}
                              style={{ width: `${Math.min(100, (draftGroups.length / MAX_PROJECT_DRAWINGS) * 100)}%` }}
                            />
                          </div>
                          <span className="tabular-nums text-slate-600">
                            计入汇总 <strong className="font-semibold text-slate-900">{includedDraftCount}</strong> 张
                          </span>
                          <span className="hidden tabular-nums text-slate-400 md:inline">
                            · 合计 {formatFileSize(projectTotalBytes)}
                          </span>
                        </div>
                        <div className="flex flex-wrap items-center gap-2 text-xs">
                          {draftGroups.length >= 6 && (
                            <div className="relative w-44 sm:w-52">
                              <Search className="pointer-events-none absolute top-1/2 left-2.5 size-3.5 -translate-y-1/2 text-slate-400" />
                              <input
                                type="text"
                                value={draftFilterQuery}
                                onChange={event => setDraftFilterQuery(event.target.value)}
                                placeholder="筛选图号、名称或文件"
                                aria-label="筛选子图队列"
                                className="h-7 w-full rounded-md border border-slate-200 bg-white pr-7 pl-7.5 text-xs text-slate-800 outline-none transition-colors focus:border-blue-500 focus:ring-2 focus:ring-blue-100"
                              />
                              {draftFilterQuery && (
                                <button
                                  type="button"
                                  aria-label="清除子图筛选"
                                  onClick={() => setDraftFilterQuery('')}
                                  className="absolute top-0.5 right-0.5 flex size-6 cursor-pointer items-center justify-center rounded text-slate-400 hover:bg-slate-100 hover:text-slate-700"
                                >
                                  <X className="size-3.5" />
                                </button>
                              )}
                            </div>
                          )}
                          {!projectLocked && (
                            <>
                              <button
                                type="button"
                                onClick={() => updateDraftGroups(prev => prev.map(item => ({ ...item, included: !allDraftsIncluded })))}
                                className="cursor-pointer rounded-md border border-slate-200 bg-white px-2.5 py-1 font-medium text-slate-600 transition-colors hover:border-slate-300 hover:bg-slate-100 hover:text-slate-900"
                              >
                                {allDraftsIncluded ? '全部取消计入' : '全部计入汇总'}
                              </button>
                              <button
                                type="button"
                                onClick={handleClearDraftGroups}
                                className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-red-200/90 bg-white px-2.5 py-1 font-medium text-red-600 transition-colors hover:bg-red-50"
                              >
                                <Trash2 className="h-3.5 w-3.5" />
                                清空列表
                              </button>
                            </>
                          )}
                        </div>
                      </div>

                      <div className="max-h-[min(56vh,540px)] overflow-auto overscroll-y-contain">
                        <table className="w-full min-w-[820px] divide-y divide-slate-200 text-left text-xs">
                          <thead className="sticky top-0 z-10 bg-slate-50/95 text-slate-600 shadow-[inset_0_-1px_0_0_rgb(226_232_240)] backdrop-blur-xs">
                            <tr>
                              <th className="w-14 whitespace-nowrap px-2.5 py-2.5 font-semibold">#</th>
                              <th className="w-44 min-w-[168px] whitespace-nowrap px-1.5 py-2.5 font-semibold">图号</th>
                              <th className="min-w-[180px] whitespace-nowrap px-1.5 py-2.5 font-semibold">名称</th>
                              <th className="w-56 whitespace-nowrap px-1.5 py-2.5 font-semibold">文件</th>
                              <th className="w-20 whitespace-nowrap px-1.5 py-2.5 text-center font-semibold">
                                {projectOptions.quantityMode === 'set' ? '每套' : '数量'}
                              </th>
                              <th className="w-18 whitespace-nowrap px-1.5 py-2.5 text-center font-semibold">计入汇总</th>
                              <th className="w-32 whitespace-nowrap px-1.5 py-2.5 font-semibold">子图备注</th>
                              <th className="w-24 whitespace-nowrap px-2.5 py-2.5 text-right font-semibold">操作</th>
                            </tr>
                          </thead>
                          <tbody className="divide-y divide-slate-100 bg-white">
                            {visibleDraftRows.length === 0 ? (
                              <tr>
                                <td colSpan={8} className="px-4 py-8 text-center text-xs text-slate-500">
                                  <span>没有匹配「{draftFilterQuery}」的子图</span>
                                  <button
                                    type="button"
                                    onClick={() => setDraftFilterQuery('')}
                                    className="ml-2 cursor-pointer font-medium text-blue-600 hover:underline"
                                  >
                                    清除筛选
                                  </button>
                                </td>
                              </tr>
                            ) : (
                              visibleDraftRows.map(({ group, idx }) => {
                                const isUploadingRow = projectUploadState?.phase === 'uploading' && projectUploadState.currentGroupId === group.id;
                                const isUploadedRow = uploadedGroupIdSet.has(group.id);
                                const rowTone = isUploadingRow
                                  ? 'bg-blue-50/80'
                                  : isUploadedRow
                                    ? 'bg-emerald-50/40'
                                    : group.included
                                      ? 'hover:bg-slate-50/80'
                                      : 'bg-slate-50/60 text-slate-400';
                                return (
                                  <tr key={group.id} className={`transition-colors ${rowTone}`}>
                                    <td className={`whitespace-nowrap border-l-2 px-2.5 py-1.5 font-mono text-[11px] ${
                                      isUploadingRow
                                        ? 'border-l-blue-600 font-semibold text-blue-700'
                                        : isUploadedRow
                                          ? 'border-l-emerald-500 text-emerald-700'
                                          : 'border-l-transparent text-slate-500'
                                    }`}>
                                      <span className="inline-flex items-center gap-1">
                                        {isUploadingRow ? (
                                          <LoaderCircle className="h-3.5 w-3.5 shrink-0 animate-spin text-blue-600" aria-hidden="true" />
                                        ) : isUploadedRow ? (
                                          <CheckCircle2 className="h-3.5 w-3.5 shrink-0 text-emerald-600" aria-hidden="true" />
                                        ) : null}
                                        <span>P{String(idx + 1).padStart(2, '0')}</span>
                                      </span>
                                    </td>
                                    <td className="px-1.5 py-1">
                                      <input
                                        type="text"
                                        aria-label={`子图 P${String(idx + 1).padStart(2, '0')} 图号`}
                                        title={group.partNo}
                                        disabled={projectLocked}
                                        value={group.partNo}
                                        onChange={event => updateDraftGroup(group.id, { partNo: event.target.value })}
                                        className={`${inlineTableInputCls} min-w-[152px] font-mono font-medium`}
                                      />
                                    </td>
                                    <td className="px-1.5 py-1">
                                      <input
                                        type="text"
                                        aria-label={`子图 P${String(idx + 1).padStart(2, '0')} 名称`}
                                        title={group.title}
                                        disabled={projectLocked}
                                        value={group.title}
                                        onChange={event => updateDraftGroup(group.id, { title: event.target.value })}
                                        className={`${inlineTableInputCls} min-w-[160px]`}
                                      />
                                    </td>
                                    <td className="px-1.5 py-1.5">
                                      <div className="space-y-1">
                                        <div className="flex items-center gap-1.5">
                                          <FileText className="h-3.5 w-3.5 shrink-0 text-slate-400" />
                                          <span
                                            className="max-w-[138px] truncate text-slate-600"
                                            title={group.files.map(f => `${f.name} (${formatFileSize(f.size)})`).join('、')}
                                          >
                                            {group.files[0]?.name}
                                          </span>
                                          {group.files.length > 1 && (
                                            <span className="shrink-0 rounded bg-blue-50 px-1 py-0.2 text-[10px] font-semibold tabular-nums text-blue-700">
                                              {group.files.length}份
                                            </span>
                                          )}
                                          {!projectLocked && group.files.length < 5 && (
                                            <label
                                              title="追加同子图附页（最多 5 份）"
                                              className="ml-auto shrink-0 cursor-pointer rounded border border-slate-200 bg-white px-1.5 py-0.5 text-[11px] font-medium text-blue-600 transition-colors hover:border-blue-300 hover:bg-blue-50"
                                            >
                                              +页
                                              <input
                                                type="file"
                                                multiple
                                                accept={DRAWING_ACCEPT}
                                                className="hidden"
                                                onChange={event => {
                                                  const files = Array.from(event.target.files ?? []);
                                                  event.target.value = '';
                                                  if (files.length) appendGroupFiles(group, files);
                                                }}
                                              />
                                            </label>
                                          )}
                                        </div>
                                        {group.files.length > 1 && (
                                          <div className="flex flex-wrap gap-1 pl-5">
                                            {group.files.slice(1).map((extraFile, extraIdx) => (
                                              <span
                                                key={`${extraFile.name}-${extraIdx}`}
                                                className="inline-flex max-w-[164px] items-center gap-1 rounded bg-slate-100 px-1.5 py-0.5 text-[10px] text-slate-600"
                                              >
                                                <span className="truncate" title={extraFile.name}>{extraFile.name}</span>
                                                {!projectLocked && (
                                                  <button
                                                    type="button"
                                                    onClick={() => removeGroupExtraFile(group, extraIdx + 1)}
                                                    aria-label={`移除附件 ${extraFile.name}`}
                                                    className="shrink-0 cursor-pointer text-slate-400 hover:text-red-600"
                                                  >
                                                    <X className="h-3 w-3" />
                                                  </button>
                                                )}
                                              </span>
                                            ))}
                                          </div>
                                        )}
                                      </div>
                                    </td>
                                    <td className="px-1.5 py-1 text-center">
                                      <input
                                        type="number"
                                        min={1}
                                        max={1000000}
                                        aria-label={`子图 P${String(idx + 1).padStart(2, '0')} 数量`}
                                        disabled={projectLocked}
                                        value={projectOptions.quantityMode === 'set' ? group.qtyPerSet : group.quantity}
                                        onChange={event => {
                                          const num = Math.max(1, Number(event.target.value) || 1);
                                          updateDraftGroup(
                                            group.id,
                                            projectOptions.quantityMode === 'set' ? { qtyPerSet: num } : { quantity: num },
                                          );
                                        }}
                                        className={`${inlineTableInputCls} mx-auto w-14 px-1.5 text-center font-medium tabular-nums`}
                                      />
                                    </td>
                                    <td className="px-1.5 py-1 text-center">
                                      <input
                                        type="checkbox"
                                        aria-label={`子图 P${String(idx + 1).padStart(2, '0')} 计入汇总`}
                                        disabled={projectLocked}
                                        checked={group.included}
                                        onChange={event => updateDraftGroup(group.id, { included: event.target.checked })}
                                        className="h-4 w-4 cursor-pointer rounded border-slate-300 accent-blue-600 focus:ring-blue-500 disabled:cursor-not-allowed"
                                      />
                                    </td>
                                    <td className="px-1.5 py-1">
                                      <input
                                        type="text"
                                        aria-label={`子图 P${String(idx + 1).padStart(2, '0')} 备注`}
                                        title={group.notes || undefined}
                                        disabled={projectLocked}
                                        value={group.notes}
                                        onChange={event => updateDraftGroup(group.id, { notes: event.target.value })}
                                        placeholder="可选"
                                        className={`${inlineTableInputCls} min-w-[84px] placeholder:text-slate-300`}
                                      />
                                    </td>
                                    <td className="whitespace-nowrap px-2.5 py-1 text-right">
                                      <div className="inline-flex items-center justify-end gap-0.5">
                                        <button
                                          type="button"
                                          disabled={projectLocked || idx === 0}
                                          onClick={() => moveDraftGroup(idx, -1)}
                                          title="上移"
                                          className="cursor-pointer rounded p-1 text-slate-400 transition-colors hover:bg-slate-100 hover:text-slate-700 disabled:cursor-not-allowed disabled:opacity-30"
                                          aria-label={`上移子图 ${group.partNo}`}
                                        >
                                          <ArrowUp className="h-3.5 w-3.5" />
                                        </button>
                                        <button
                                          type="button"
                                          disabled={projectLocked || idx === draftGroups.length - 1}
                                          onClick={() => moveDraftGroup(idx, 1)}
                                          title="下移"
                                          className="cursor-pointer rounded p-1 text-slate-400 transition-colors hover:bg-slate-100 hover:text-slate-700 disabled:cursor-not-allowed disabled:opacity-30"
                                          aria-label={`下移子图 ${group.partNo}`}
                                        >
                                          <ArrowDown className="h-3.5 w-3.5" />
                                        </button>
                                        <button
                                          type="button"
                                          disabled={projectLocked}
                                          onClick={() => removeDraftGroup(group.id)}
                                          title="移除子图"
                                          className="cursor-pointer rounded p-1 text-slate-400 transition-colors hover:bg-red-50 hover:text-red-600 disabled:cursor-not-allowed disabled:opacity-30"
                                          aria-label={`移除子图 ${group.partNo}`}
                                        >
                                          <Trash2 className="h-3.5 w-3.5" />
                                        </button>
                                      </div>
                                    </td>
                                  </tr>
                                );
                              })
                            )}
                          </tbody>
                        </table>
                      </div>
                    </div>
                  )}

                  {projectProgress && (
                    <div role="status" className="space-y-2 rounded-xl border border-blue-200/90 bg-blue-50/80 px-4 py-2.5 text-xs text-blue-900">
                      <div className="flex flex-wrap items-center justify-between gap-2">
                        <div className="flex min-w-0 items-center gap-2 font-medium">
                          <LoaderCircle className="h-4 w-4 shrink-0 animate-spin text-blue-600" />
                          <span className="truncate">{projectProgress}</span>
                        </div>
                        {projectUploadState && (
                          <span className="shrink-0 font-mono text-[11px] font-semibold tabular-nums text-blue-700">
                            {projectUploadPercent}%
                            {projectUploadState.phase === 'uploading' && ` · ${projectUploadState.uploadedIds.length}/${projectUploadState.total}`}
                          </span>
                        )}
                      </div>
                      {projectUploadState && (
                        <div className="h-1.5 w-full overflow-hidden rounded-full bg-blue-200/70" aria-hidden="true">
                          <div
                            className="h-full rounded-full bg-blue-600 transition-all duration-300"
                            style={{ width: `${projectUploadPercent}%` }}
                          />
                        </div>
                      )}
                    </div>
                  )}

                  <div className="sticky bottom-0 z-20 -mx-4 -mb-4 flex flex-wrap items-center justify-between gap-2.5 rounded-b-xl border-t border-slate-200/90 bg-white/95 px-4 py-3 backdrop-blur-xs sm:-mx-5 sm:-mb-5 sm:px-5">
                    <div className="text-xs text-slate-500">
                      {draftGroups.length > 0 ? (
                        <span>
                          将按「<strong className="font-medium text-slate-700">{projectOptions.quantityMode === 'set' ? `按套汇总 × ${projectOptions.setQuantity} 套` : '独立数量'}</strong>」并发拆解{' '}
                          <strong className="font-semibold tabular-nums text-slate-800">{draftGroups.length}</strong> 张子图（
                          <strong className="font-semibold tabular-nums text-slate-800">{includedDraftCount}</strong> 张计入汇总）
                        </span>
                      ) : (
                        '请先拖入或选择至少 1 张子图'
                      )}
                    </div>
                    <div className="flex flex-wrap items-center gap-2">
                      {draftProjectId && !projectBusy && (
                        <button type="button" onClick={() => setConfirmAction({ kind: 'discard-draft' })} className={secondaryBtn}>
                          放弃草稿
                        </button>
                      )}
                      {bypassControl}
                      <button
                        type="submit"
                        disabled={!!draft || !draftGroups.length || projectBusy || importing || isOverProjectLimit}
                        className={primaryBtn}
                      >
                        {projectBusy && <LoaderCircle className="h-4 w-4 animate-spin" />}
                        {projectSubmitLabel}
                      </button>
                    </div>
                  </div>
                </form>
              )}

              {/* 整套项目结果展示 */}
              {activeProject && renderProject(activeProject)}
            </>
          )}
        </div>
      </div>
      {confirmAction?.kind === 'cancel-project' && (
        <ConfirmToast
          title="确认取消项目"
          message={`取消项目“${confirmAction.name}”？正在排队与解析的子图将被中断，已完成结果会保留，后续可重试失败或已取消项。`}
          confirmLabel="确认取消"
          cancelLabel="暂不取消"
          onConfirm={() => {
            const { projectId } = confirmAction;
            setConfirmAction(null);
            void handleProjectAction(projectId, { action: 'bom-cancel-project' });
          }}
          onCancel={() => setConfirmAction(null)}
        />
      )}
      {confirmAction?.kind === 'cancel-job' && (
        <ConfirmToast
          title="确认取消任务"
          message={`取消任务“${confirmAction.title}”？正在执行的拆解将被中断。`}
          confirmLabel="确认取消"
          cancelLabel="暂不取消"
          onConfirm={() => {
            const { jobId } = confirmAction;
            setConfirmAction(null);
            void handleCancelJob(jobId);
          }}
          onCancel={() => setConfirmAction(null)}
        />
      )}
      {confirmAction?.kind === 'discard-draft' && (
        <ConfirmToast
          title="确认放弃草稿"
          message="放弃当前上传草稿？已上传的临时子图将被删除，无法恢复。"
          confirmLabel="确认放弃"
          cancelLabel="继续上传"
          onConfirm={() => {
            setConfirmAction(null);
            void handleDiscardDraft();
          }}
          onCancel={() => setConfirmAction(null)}
        />
      )}
      {confirmAction?.kind === 'delete-project' && (
        <DeleteConfirmToast
          title="确认删除项目"
          message={`删除项目“${confirmAction.name}”？此操作不可撤销。`}
          confirmLabel="确认删除"
          onConfirm={() => {
            const { projectId } = confirmAction;
            setConfirmAction(null);
            void handleDeleteProject(projectId);
          }}
          onCancel={() => setConfirmAction(null)}
        />
      )}
      {confirmAction?.kind === 'delete-job' && (
        <DeleteConfirmToast
          title="确认删除记录"
          message={`删除拆图记录“${confirmAction.title}”？此操作不可撤销。`}
          confirmLabel="确认删除"
          onConfirm={() => {
            const { jobId } = confirmAction;
            setConfirmAction(null);
            void handleDeleteJob(jobId);
          }}
          onCancel={() => setConfirmAction(null)}
        />
      )}
      {diffTarget && (
        <RevisionDiffModal
          key={`diff-${diffTarget.jobId}`}
          mode="bom"
          title={diffTarget.title}
          currentRevision={diffTarget.currentRevision}
          currentUpdatedAt={diffTarget.currentUpdatedAt}
          currentResult={diffTarget.currentResult}
          loadRevisions={loadDiffRevisions}
          suspended={Boolean(previewTarget)}
          onClose={() => setDiffTarget(null)}
          onOpenPages={diffTarget.pageCount > 0 ? () => {
            setPreviewTarget({
              jobId: diffTarget.jobId,
              title: diffTarget.title,
              pageCount: diffTarget.pageCount,
              fileNames: diffTarget.fileNames,
            });
          } : undefined}
        />
      )}
      {previewTarget && (
        <DrawingPagePreviewModal
          key={`preview-${previewTarget.jobId}`}
          title={previewTarget.title}
          pageCount={previewTarget.pageCount}
          fileNames={previewTarget.fileNames}
          fetchPage={fetchPreviewPage}
          onClose={() => setPreviewTarget(null)}
        />
      )}
      {archiveTarget && (
        <OriginalArchivesDrawer
          userId={userId}
          isAdmin={userRole === 'admin'}
          initialJobId={archiveTarget.jobId}
          initialProjectId={archiveTarget.projectId}
          initialSource={archiveTarget.source}
          onClose={() => setArchiveTarget(null)}
        />
      )}
    </div>
  );

  function renderProject(activeProject: AiBomProject) {
                const runningItemsCount = activeProject.items.filter(item => item.status === 'running').length;
                const queuedItemsCount = activeProject.items.filter(item => item.status === 'queued').length;
                const completedItemsCount = activeProject.items.filter(item => item.status === 'completed').length;
                const failedItemsCount = activeProject.items.filter(item => item.status === 'failed' || item.status === 'cancelled').length;
                const needsReviewItemsCount = activeProject.items.filter(
                  item => item.result && (item.result.audit.overallVerdict !== 'pass' || item.result.manualReview),
                ).length;
                const totalItemsCount = Math.max(activeProject.itemCount, activeProject.items.length, 1);
                const progressPercent = Math.min(100, Math.round((activeProject.completedCount / totalItemsCount) * 100));

                const visibleChildItems = activeProject.items.filter(item => {
                  if (childFilter === 'completed') return item.status === 'completed';
                  if (childFilter === 'needs_review') {
                    return Boolean(item.result && (item.result.audit.overallVerdict !== 'pass' || item.result.manualReview));
                  }
                  if (childFilter === 'active') return item.status === 'running';
                  if (childFilter === 'queued') return item.status === 'queued';
                  if (childFilter === 'failed') return item.status === 'failed' || item.status === 'cancelled';
                  return true;
                });
                const completedVisibleIds = visibleChildItems.filter(item => Boolean(item.result)).map(item => item.id);
                const allCompletedExpanded = completedVisibleIds.length > 0 && completedVisibleIds.every(id => expandedChildIds.has(id));

                const childFilterTabs: Array<{
                  id: 'all' | 'completed' | 'needs_review' | 'active' | 'queued' | 'failed';
                  label: string;
                  count: number;
                }> = [
                  { id: 'all', label: '全部', count: activeProject.items.length },
                  { id: 'completed', label: '已完成', count: completedItemsCount },
                  ...(needsReviewItemsCount > 0 ? [{ id: 'needs_review' as const, label: '需复核', count: needsReviewItemsCount }] : []),
                  ...(runningItemsCount > 0 ? [{ id: 'active' as const, label: '进行中', count: runningItemsCount }] : []),
                  ...(queuedItemsCount > 0 ? [{ id: 'queued' as const, label: '排队中', count: queuedItemsCount }] : []),
                  ...(failedItemsCount > 0 ? [{ id: 'failed' as const, label: '失败/取消', count: failedItemsCount }] : []),
                ];

                return (
                  <section className="space-y-2.5 rounded-xl border border-slate-200 bg-white p-2.5 shadow-2xs sm:p-3">
                    <div className="flex flex-wrap items-center justify-between gap-2 pb-0.5">
                      <div className="min-w-0">
                        <div className="flex flex-wrap items-center gap-2">
                          <h3 className="text-lg/6 font-semibold wrap-anywhere text-slate-900">{activeProject.name}</h3>
                          {activeProject.externalProjectNo && (
                            <span className="rounded-md bg-slate-100 px-2 py-0.5 font-mono text-xs font-medium text-slate-700">
                              项目 {activeProject.externalProjectNo}
                            </span>
                          )}
                          <span className={`rounded-md px-2 py-0.5 text-xs font-medium ${STATUS_BADGE[activeProject.status] ?? 'bg-slate-100 text-slate-700'}`}>
                            {PROJECT_STATUS_LABELS[activeProject.status] ?? activeProject.status}
                          </span>
                          {activeProject.summary && (
                            <span className={`rounded-md px-2 py-0.5 text-xs font-semibold ${VERDICT_META[activeProject.summary.overallVerdict].badge}`}>
                              {VERDICT_META[activeProject.summary.overallVerdict].label}
                            </span>
                          )}
                        </div>
                        <p className="mt-1 text-xs text-slate-500">
                          {activeProject.quantityMode === 'set' ? `按套汇总 · ${activeProject.setQuantity} 套` : '独立数量模式'}
                          {' · '}完成 <span className="font-medium tabular-nums text-slate-700">{activeProject.completedCount}/{activeProject.itemCount}</span> 张子图
                          {activeProject.failedCount > 0 ? `（失败 ${activeProject.failedCount} 张）` : ''}
                          {' · '}模型：{activeProject.modelLabel}
                          {activeProject.summary?.criticCount != null
                            ? ` · 实际复核 ${activeProject.summary.criticCount} 张，失败 ${activeProject.summary.criticFailureCount ?? 0} 张`
                            : ' · 复核次数无记录'}
                        </p>
                      </div>

                      <div className="flex flex-wrap items-center gap-1.5">
                        {activeProject.status === 'draft' && activeProject.items.length > 0 && !projectFormExpanded && bypassControl}
                        {activeProject.status === 'draft' && activeProject.items.length > 0 && (
                          <button
                            type="button"
                            onClick={() => void handleProjectAction(activeProject.id, { action: 'bom-start-project' })}
                            className={primaryBtn}
                          >
                            <Play className="h-4 w-4" />
                            启动拆解
                          </button>
                        )}
                        {isActiveStatus(activeProject.status) && (
                          <button
                            type="button"
                            onClick={() => {
                              if (!discardRevision()) return;
                              setConfirmAction({ kind: 'cancel-project', projectId: activeProject.id, name: activeProject.name });
                            }}
                            className={secondaryBtn}
                          >
                            取消项目
                          </button>
                        )}
                        {!isActiveStatus(activeProject.status) && activeProject.items.some(item => item.status === 'failed' || item.status === 'cancelled') && (
                          <button
                            type="button"
                            onClick={() => void handleProjectAction(activeProject.id, { action: 'bom-retry-project-failed' })}
                            className={secondaryBtn}
                          >
                            <RotateCcw className="h-4 w-4" />
                            重试全部失败
                          </button>
                        )}
                        {activeProject.summary && (
                          <>
                            <button disabled={!!draft}
                              type="button"
                              onClick={() => void handleCopyJson(`project-${activeProject.id}`, buildProjectBomJsonPayload(activeProject))}
                              className={secondaryBtn}
                            >
                              {copiedId === `project-${activeProject.id}` ? <Check className="h-4 w-4 text-emerald-600" /> : <Copy className="h-4 w-4" />}
                              {copiedId === `project-${activeProject.id}` ? '已复制整套 JSON' : '复制整套 JSON'}
                            </button>
                            <button disabled={!!draft} type="button" className={secondaryBtn} onClick={() => downloadBomJson(activeProject.name, buildProjectBomJsonPayload(activeProject))}>下载 JSON</button>
                            <button disabled={!!draft} type="button" onClick={() => handleExportProjectXlsx(activeProject)} className={primaryBtn}>
                              <Download className="h-4 w-4" />
                              导出汇总 XLSX
                            </button>
                          </>
                        )}
                      </div>
                    </div>

                    {showMetrics && !isActiveStatus(activeProject.status) && activeProject.status !== 'draft' &&
                      <RunCostSummaryBar key={activeProject.id} userId={userId} metrics={activeProject.runMetrics}
                        canEditPricing={userRole === 'admin'} onPricingSaved={() => void refreshRunMetrics(activeProject)} />}
                    {isActiveStatus(activeProject.status) && (
                      <div className="space-y-2.5 rounded-xl border border-blue-200 bg-blue-50/70 px-4 py-3">
                        <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-blue-900">
                          <div className="flex items-center gap-2 font-medium">
                            <LoaderCircle className="h-4 w-4 shrink-0 animate-spin text-blue-600" />
                            <span>
                              正在并发解析与复核子图 · 当前阶段：{formatStage(activeProject.stage)}
                            </span>
                          </div>
                          <span className="font-semibold tabular-nums text-blue-700">
                            {progressPercent}%（{activeProject.completedCount}/{activeProject.itemCount}）
                          </span>
                        </div>
                        <div className="h-2 w-full overflow-hidden rounded-full bg-blue-100" role="progressbar" aria-valuenow={progressPercent} aria-valuemin={0} aria-valuemax={100}>
                          <div
                            className="h-full rounded-full bg-blue-600 transition-all duration-300"
                            style={{ width: `${Math.max(progressPercent, activeProject.completedCount > 0 ? 4 : 2)}%` }}
                          />
                        </div>
                        <div className="flex flex-wrap items-center gap-2 text-[11px]">
                          <span className="rounded-full bg-emerald-100/90 px-2 py-0.5 font-medium tabular-nums text-emerald-800">
                            已完成 {completedItemsCount}
                          </span>
                          <span className="rounded-full bg-blue-100 px-2 py-0.5 font-medium tabular-nums text-blue-800">
                            进行中 {runningItemsCount}
                          </span>
                          <span className="rounded-full bg-white/90 px-2 py-0.5 font-medium tabular-nums text-slate-600 ring-1 ring-inset ring-slate-200">
                            排队中 {queuedItemsCount}
                          </span>
                          {failedItemsCount > 0 && (
                            <span className="rounded-full bg-red-100 px-2 py-0.5 font-medium tabular-nums text-red-700">
                              失败 {failedItemsCount}
                            </span>
                          )}
                          <span className="ml-auto text-slate-500">任务在云端后台运行，可安全刷新或切页查看</span>
                        </div>
                      </div>
                    )}

                    {activeProject.error && (
                      <div role="alert" className="rounded-lg border border-amber-200 bg-amber-50 px-4 py-2.5 text-xs text-amber-900">
                        {activeProject.error}
                      </div>
                    )}

                    {activeProject.summary && (
                      <AuditAndQuestions
                        key={activeProject.id + '-' + activeProject.revisionCount}
                        summary={null}
                        questions={activeProject.summary.questions}
                        findings={activeProject.summary.auditFindings}
                        manualReview={activeProject.summary.manualReview}
                        compact
                      />
                    )}

                    <div className="flex flex-wrap items-center justify-between gap-1.5 border-b border-slate-200">
                      <div className="flex flex-wrap items-center gap-x-2 gap-y-0.5" role="group" aria-label="整套项目结果视图">
                        <button
                          type="button"
                          onClick={() => setProjectViewTab('summary')}
                          aria-pressed={projectViewTab === 'summary'}
                          className={`cursor-pointer rounded-t-md border-b-2 px-2 py-1.5 text-xs font-semibold transition-colors focus-visible:outline-2 focus-visible:outline-blue-500 sm:text-sm ${
                            projectViewTab === 'summary' ? 'border-blue-600 bg-blue-50 text-blue-800' : 'border-transparent text-slate-600 hover:bg-slate-100'
                          }`}
                        >
                          整套汇总 BOM（{activeProject.aggregatedBom.length} 种物料）
                        </button>
                        <button
                          type="button"
                          onClick={showChildItems}
                          aria-pressed={projectViewTab === 'items'}
                          className={`cursor-pointer rounded-t-md border-b-2 px-2 py-1.5 text-xs font-semibold transition-colors focus-visible:outline-2 focus-visible:outline-blue-500 sm:text-sm ${
                            projectViewTab === 'items' ? 'border-blue-600 bg-blue-50 text-blue-800' : 'border-transparent text-slate-600 hover:bg-slate-100'
                          }`}
                        >
                          逐图明细 BOM（{activeProject.items.length} 张子图）
                        </button>
                      </div>
                      {projectViewTab === 'items' && completedVisibleIds.length > 0 && (
                        <button
                          type="button"
                          onClick={() => {
                            startChildrenTransition(() => {
                              setExpandedChildIds(prev => updateExpandedKeys(prev, completedVisibleIds, !allCompletedExpanded));
                            });
                          }}
                          disabled={childrenPending}
                          aria-busy={childrenPending}
                          className={compactBtn}
                        >
                          {childrenPending && <LoaderCircle className="size-3.5 motion-safe:animate-spin" />}
                          {childrenPending ? '更新子图中…' : allCompletedExpanded ? '收起全部子图' : `展开已完成（${completedVisibleIds.length}）`}
                        </button>
                      )}
                    </div>

                    <div hidden={projectViewTab !== 'summary'}>
                      <AggregatedBomTable
                        key={activeProject.id + '-' + activeProject.revisionCount}
                        rows={activeProject.aggregatedBom}
                        setMode={activeProject.quantityMode === 'set'}
                        running={isActiveStatus(activeProject.status)}
                        completedCount={activeProject.completedCount}
                        itemCount={activeProject.itemCount}
                        onSwitchToItems={showChildItems}
                      />
                    </div>
                    {projectViewTab === 'items' && (
                      <div className="space-y-3">
                        {activeProject.items.length > 1 && (
                          <div className="flex flex-wrap items-center gap-1.5">
                            {childFilterTabs.map(tab => {
                              const active = childFilter === tab.id;
                              return (
                                <button
                                  key={tab.id}
                                  type="button"
                                  onClick={() => setChildFilter(tab.id)}
                                  className={`cursor-pointer rounded-md px-2.5 py-1 text-xs font-medium transition-colors ${
                                    active
                                      ? 'bg-slate-900 text-white shadow-2xs'
                                      : 'bg-slate-100 text-slate-600 hover:bg-slate-200/80 hover:text-slate-900'
                                  }`}
                                >
                                  {tab.label}
                                  <span className={`ml-1 tabular-nums ${active ? 'text-white/75' : 'text-slate-400'}`}>
                                    {tab.count}
                                  </span>
                                </button>
                              );
                            })}
                          </div>
                        )}

                        <div className="space-y-2">
                          {visibleChildItems.map((item: AiBomProjectItem) => {
                            const expanded = expandedChildIds.has(item.id);
                            const hasResult = Boolean(item.result);
                            const childIssueCount = item.result
                              ? item.result.auditFindings.length + item.result.questions.length
                              : 0;
                            const isRunningItem = item.status === 'running';
                            const isQueuedItem = item.status === 'queued';

                            return (
                              <div
                                key={item.id}
                                className={`overflow-hidden rounded-xl border transition-colors ${
                                  expanded
                                    ? 'border-blue-200 bg-white shadow-2xs'
                                    : isRunningItem
                                      ? 'border-blue-200/80 bg-blue-50/30'
                                      : 'border-slate-200 bg-slate-50/40 hover:border-slate-300'
                                }`}
                              >
                                <div className="flex flex-wrap items-center justify-between gap-2 px-3.5 py-2.5">
                                  <button
                                    type="button"
                                    disabled={!hasResult}
                                    onClick={() => hasResult && toggleExpandedChild(item.id, !expanded)}
                                    aria-expanded={hasResult ? expanded : undefined}
                                    className={`flex min-w-0 flex-1 flex-wrap items-center gap-x-2 gap-y-1 text-left ${
                                      hasResult ? 'cursor-pointer' : 'cursor-default'
                                    }`}
                                  >
                                    {hasResult ? (
                                      expanded ? <ChevronDown className="h-4 w-4 shrink-0 text-blue-600" /> : <ChevronRight className="h-4 w-4 shrink-0 text-slate-400" />
                                    ) : isRunningItem ? (
                                      <LoaderCircle className="h-4 w-4 shrink-0 animate-spin text-blue-600" />
                                    ) : isQueuedItem ? (
                                      <Clock className="h-3.5 w-3.5 shrink-0 text-slate-400" />
                                    ) : (
                                      <AlertTriangle className="h-3.5 w-3.5 shrink-0 text-red-500" />
                                    )}
                                    <span className="rounded bg-blue-50 px-1.5 py-0.5 font-mono text-[11px] font-semibold text-blue-700">
                                      {item.itemKey}
                                    </span>
                                    <span className="text-xs font-semibold text-slate-900 sm:text-sm">{item.partNo}</span>
                                    <span className="truncate text-xs text-slate-600">{item.title}</span>
                                    <span className={`rounded px-1.5 py-0.5 text-[11px] font-medium ${STATUS_BADGE[item.status] ?? 'bg-slate-100 text-slate-700'}`}>
                                      {item.status in AI_QUOTE_JOB_STATUS_LABELS
                                        ? AI_QUOTE_JOB_STATUS_LABELS[item.status as keyof typeof AI_QUOTE_JOB_STATUS_LABELS]
                                        : item.status}
                                    </span>
                                    {isRunningItem && item.stage && (
                                      <span className="text-[11px] text-blue-700">{formatStage(item.stage)}…</span>
                                    )}
                                    {item.result && (
                                      <>
                                        <span className={`rounded px-1.5 py-0.5 text-[11px] font-semibold ${VERDICT_META[item.result.audit.overallVerdict].badge}`}>
                                          {VERDICT_META[item.result.audit.overallVerdict].label}
                                        </span>
                                        <span className="rounded bg-slate-100 px-1.5 py-0.5 text-[11px] tabular-nums text-slate-600">
                                          {item.result.bomItems.length} 项物料
                                        </span>
                                        {childIssueCount > 0 && (
                                          <span className="rounded bg-amber-100/80 px-1.5 py-0.5 text-[11px] font-medium tabular-nums text-amber-900">
                                            {childIssueCount} 条复核提示
                                          </span>
                                        )}
                                      </>
                                    )}
                                    <span className="text-[11px] tabular-nums text-slate-400">
                                      ×{activeProject.quantityMode === 'set' ? `${item.qtyPerSet}/套` : `${item.quantity}件`}
                                    </span>
                                    {!item.included && (
                                      <span className="rounded bg-slate-200 px-1.5 py-0.5 text-[11px] text-slate-600">未计入汇总</span>
                                    )}
                                  </button>

                                  <div className="flex shrink-0 items-center gap-1.5">
                                    {!isActiveStatus(activeProject.status) && (item.status === 'failed' || item.status === 'cancelled') && (
                                      <button
                                        type="button"
                                        onClick={() => void handleProjectAction(activeProject.id, { action: 'bom-retry-project-item', jobId: item.id })}
                                        className={compactBtn}
                                      >
                                        <RotateCcw className="h-3.5 w-3.5" />
                                        重试
                                      </button>
                                    )}
                                    {item.pageCount > 0 && !isActiveStatus(item.status) && (
                                      <button
                                        type="button"
                                        onClick={() => openPagePreview(item)}
                                        className={compactBtn}
                                      >
                                        <ImageIcon className="h-3.5 w-3.5" />
                                        查看原图（{item.pageCount} 页）
                                      </button>
                                    )}
                                    <button
                                      type="button"
                                      onClick={() => setArchiveTarget({ jobId: item.id, source: 'ai_bom' })}
                                      className={compactBtn}
                                    >
                                      <FileText className="h-3.5 w-3.5" />
                                      原件
                                    </button>
                                    {item.result && (
                                      <>
                                        <button type="button" className={compactBtn} onClick={() => openDiffModal(item)}>
                                          <GitCompareArrows className="h-3.5 w-3.5" />
                                          版本对比 / 排查
                                        </button>
                                        {expanded && ['completed', 'partial_failed'].includes(activeProject.status) &&
                                          <button type="button" className={compactBtn} disabled={!!draft || !!pendingSelection}
                                            onClick={() => void beginRevision(item)}>修订 BOM</button>}
                                        <button disabled={!!draft}
                                          type="button"
                                          onClick={() => void handleCopyJson(`child-${item.id}`, buildSingleBomJsonPayload(item))}
                                          className={compactBtn}
                                        >
                                          {copiedId === `child-${item.id}` ? <Check className="h-3.5 w-3.5 text-emerald-600" /> : <Copy className="h-3.5 w-3.5" />}
                                          {copiedId === `child-${item.id}` ? '已复制' : '复制 JSON'}
                                        </button>
                                        <button disabled={!!draft} type="button" className={compactBtn} onClick={() => downloadBomJson(item.title, buildSingleBomJsonPayload(item))}>下载 JSON</button>
                                        <button disabled={!!draft}
                                          type="button"
                                          onClick={() => handleExportSingleXlsx(`${item.partNo}_${item.title}`, item.result!)}
                                          className={compactBtn}
                                        >
                                          <Download className="h-3.5 w-3.5" />
                                          导出 XLSX
                                        </button>
                                      </>
                                    )}
                                  </div>
                                </div>

                                {item.error && (
                                  <p className="border-t border-red-100 bg-red-50 px-4 py-2 text-xs text-red-700">{item.error}</p>
                                )}

                                {expanded && item.result && (
                                  <div className="space-y-3 border-t border-slate-200 bg-white p-3.5">
                                    {showMetrics && <RunCostSummaryBar userId={userId} metrics={item.runMetrics} />}
                                    {!item.included && <p className="text-sm text-amber-700">该子图未计入项目汇总</p>}
                                    {item.result.title !== item.title && <h4 className="font-semibold">{item.result.title}</h4>}
                                    {revisionPanel(item)}
                                    <BomReviewStatus result={item.result} version={item.revisionCount} />
                                    <AuditAndQuestions
                                      summary={item.result.audit.summary}
                                      questions={item.result.questions}
                                      findings={item.result.auditFindings}
                                      manualReview={item.result.manualReview}
                                    />
                                    <BomItemsTable items={item.result.bomItems} />
                                    {item.result.techRequirements.length > 0 && (
                                      <details className="rounded-lg border border-slate-200 bg-slate-50/70 px-3.5 py-2 text-xs">
                                        <summary className="cursor-pointer font-semibold text-slate-700 select-none">
                                          图纸技术要求（{item.result.techRequirements.length} 条）
                                        </summary>
                                        <ul className="mt-2 list-disc space-y-1 pl-4 leading-5 text-slate-600">
                                          {item.result.techRequirements.map((req, idx) => (
                                            <li key={`${idx}-${req}`}>{req}</li>
                                          ))}
                                        </ul>
                                      </details>
                                    )}
                                  </div>
                                )}
                              </div>
                            );
                          })}
                        </div>
                      </div>
                    )}
                  </section>
                );
  }
}
