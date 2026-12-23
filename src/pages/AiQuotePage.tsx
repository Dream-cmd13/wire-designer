import { ProjectBatchPanel, type ProjectBatchImport } from '@/components/aiQuote/ProjectBatchPanel';
import { ProjectReview } from '@/components/aiQuote/ProjectReview';
import { DrawingPagePreviewModal } from '@/components/ai/DrawingPagePreviewModal';
import { OriginalArchivesDrawer } from '@/components/ai/OriginalArchivesDrawer';
import { RevisionDiffModal } from '@/components/ai/RevisionDiffModal';
import { RunCostSummaryBar } from '@/components/ai/RunCostSummaryBar';
import { ConfirmToast } from '@/components/shared/ConfirmToast';
import { DeleteConfirmToast } from '@/components/shared/DeleteConfirmToast';
import { useCallback, useEffect, useRef, useState, type ReactNode, type RefObject, type SubmitEvent } from 'react';
import {
  AlertTriangle,
  Check,
  CheckCheck,
  ChevronDown,
  ChevronUp,
  Download,
  Eye,
  EyeOff,
  FileSpreadsheet,
  FileText,
  GitCompareArrows,
  Image as ImageIcon,
  LoaderCircle,
  PanelLeftClose,
  PanelLeftOpen,
  Pencil,
  Plus,
  RefreshCw,
  RotateCcw,
  ScanLine,
  Trash2,
  UploadCloud,
  X,
} from 'lucide-react';
import {
  AI_QUOTE_DEPTH_LABELS, AI_QUOTE_CRITIC_MODEL_LABELS,
  DEFAULT_AI_QUOTE_DEPTH, DEFAULT_AI_QUOTE_CRITIC_MODEL,
  isAiQuoteDepth, isAiQuoteCriticModel,
  type AiQuoteDepth, type AiQuoteCriticModel, type AiQuoteAuditFinding, type AiQuoteEvidenceSummary,
  AI_QUOTE_JOB_STAGE_LABELS,
  AI_QUOTE_JOB_STATUS_LABELS,
  AI_QUOTE_MODEL_LABELS,
  AI_QUOTE_MATERIAL_UNITS,
  AI_QUOTE_REASONING_EFFORT_LABELS,
  DEFAULT_AI_QUOTE_REASONING_EFFORT,
  cancelAiQuoteJob,
  deleteAiQuoteJob,
  downloadAiQuoteWorkbook,
  fetchAiQuotePageBlob,
  getAiQuoteJob,
  isActiveAiQuoteJob,
  isAiQuoteReasoningEffort,
  listAiQuoteJobRevisions,
  listAiQuoteJobs,
  listExtendedLaborRates,
  resetExtendedLaborRates,
  reviseAiQuoteJob,
  saveExtendedLaborRates,
  submitAiQuoteJob,
  type AiQuoteJobDetail,
  type AiQuoteJobSummary,
  type AiQuoteLaborItem,
  type AiQuoteMaterialItem,
  type AiQuoteModelKey,
  type AiQuoteReasoningEffort,
  type AiQuoteResult,
  type AiQuoteMaterialUnit,
  type AiQuoteRevisionPayload,
  type ExtendedLaborRateItem,
  type OriginalArchiveSource,
  type ProjectItem, type ProjectRevision, type QuoteProject, type QuoteProjectHistory,
  PROJECT_STATUS_LABELS, isActiveProject, listQuoteProjects, quoteProjectAction, deleteQuoteProject, downloadQuoteProject,
} from '@/lib/aiQuote';
import {
  AI_QUOTE_ACCEPT, MAX_DRAWING_BYTES,
  detectProjectImportIntent, extractDroppedEntries, importAiQuoteSources, isAiQuoteDrawing, type DroppedEntries,
} from '@/lib/aiQuoteFiles';

const action = 'inline-flex items-center justify-center gap-1.5 rounded-lg bg-blue-600 px-3.5 py-2 text-sm font-medium text-white shadow-xs transition-colors hover:bg-blue-700 disabled:cursor-not-allowed disabled:bg-slate-300';
const secondary = 'inline-flex items-center justify-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 transition-colors hover:bg-slate-50 disabled:cursor-not-allowed disabled:opacity-50';
const field = 'mt-1.5 block w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-normal text-slate-900 outline-none transition-colors focus:border-blue-500 focus:ring-2 focus:ring-blue-100 disabled:bg-slate-50 disabled:text-slate-400';

const modeLabels = { estimate: 'AI 参考估价', bom: '留空采购价' };
const statusColors = {
  queued: 'bg-slate-100 text-slate-700',
  running: 'bg-blue-100 text-blue-800',
  completed: 'bg-emerald-100 text-emerald-800',
  failed: 'bg-red-100 text-red-800',
  cancelled: 'bg-slate-100 text-slate-700',
};
const dateFormat = new Intl.DateTimeFormat('zh-CN', {
  month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hour12: false,
});
const currencyFormat = new Intl.NumberFormat('zh-CN', {
  minimumFractionDigits: 2,
  maximumFractionDigits: 4,
});

const DEFAULT_VISIBLE_QUESTIONS = 3;
const DEFAULT_VISIBLE_FINDINGS = 3;
const FINDING_ORDER = { blocker: 0, warning: 1, info: 2 } as const;

function elapsed(job: AiQuoteJobSummary, currentTime: number) {
  const from = Date.parse(job.startedAt ?? job.createdAt);
  const to = job.finishedAt ? Date.parse(job.finishedAt) : currentTime;
  const seconds = Math.max(0, Math.floor((to - from) / 1000));
  return [Math.floor(seconds / 60), seconds % 60].map(value => String(value).padStart(2, '0')).join(':');
}

function message(problem: unknown) {
  return problem instanceof Error ? problem.message : '拆图服务暂不可用，请稍后再试。';
}

function formatCurrency(value: number) {
  const normalized = Math.abs(value) < 1e-9 ? 0 : Number(value.toFixed(4));
  return `¥${currencyFormat.format(normalized)}`;
}

function formatFileSize(bytes: number) {
  if (bytes >= 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  if (bytes >= 1024) return `${Math.max(1, Math.round(bytes / 1024))} KB`;
  return `${bytes} B`;
}

function isCustomerSuppliedMaterial(item: Pick<AiQuoteMaterialItem, 'customerSupplied' | 'sourceChannel'>) {
  return Boolean(item.customerSupplied || item.sourceChannel.startsWith('客供'));
}

function isPendingLaborItem(item: Pick<AiQuoteLaborItem, 'source'>) {
  return item.source === '待人工核价';
}

function materialSourceBadgeClass(item: AiQuoteMaterialItem) {
  if (item.customerSupplied || item.sourceChannel.startsWith('客供')) return 'bg-slate-100 text-slate-700';
  if (item.sourceType === '系统物料库') {
    return item.confidence === 'A' ? 'bg-emerald-100 text-emerald-800' : 'bg-cyan-100 text-cyan-900';
  }
  if (item.sourceType === '历史成品成本库') return 'bg-emerald-100 text-emerald-900';
  if (item.sourceType === '公开平台行情') return 'bg-sky-100 text-sky-900';
  if (item.sourceType === '人工修订') return 'bg-blue-100 text-blue-900';
  if (item.sourceChannel === '待采购询价') return 'bg-amber-100 text-amber-900';
  return 'bg-slate-100 text-slate-700';
}

function materialSourceBadgeLabel(item: AiQuoteMaterialItem) {
  if (item.customerSupplied) return '客供';
  if (['系统物料库', '历史成品成本库', '公开平台行情', '人工修订'].includes(item.sourceType ?? '')) {
    return `${item.sourceType} · ${item.confidence}`;
  }
  if (item.sourceChannel.startsWith('AI 类比估价')) return 'AI 类比估价 · C';
  return item.sourceChannel;
}

function laborSourceBadgeClass(source: string) {
  if (source === '待人工核价') return 'bg-amber-100 text-amber-900';
  if (source.startsWith('系统工价')) return 'bg-emerald-50 text-emerald-800 ring-1 ring-inset ring-emerald-200/80';
  if (source.startsWith('人工修订')) return 'bg-blue-100 text-blue-900';
  return 'bg-slate-100 text-slate-700';
}

function parseQuestionText(text: string) {
  const match = text.match(/^【([^】]+)】\s*([\s\S]*)$/);
  if (!match) return { tag: null as string | null, body: text, isBlocker: false };
  const tag = match[1].trim();
  return { tag, body: match[2], isBlocker: tag.startsWith('反方阻断') };
}

function renderQuestionText(text: string) {
  const { tag, body, isBlocker } = parseQuestionText(text);
  if (!tag) return text;
  return <>
    <span className={isBlocker
      ? 'mr-1.5 inline-block rounded bg-red-100 px-1.5 py-0.5 text-xs font-semibold text-red-800'
      : 'font-semibold text-amber-950'}>
      {isBlocker ? tag : `【${tag}】`}
    </span>
    {body ? (isBlocker ? body : ` ${body}`) : ''}
  </>;
}

function Status({ job }: { job: AiQuoteJobSummary }) {
  return <span className={`shrink-0 rounded-full px-2 py-0.5 text-xs font-medium ${statusColors[job.status]}`}>
    {AI_QUOTE_JOB_STATUS_LABELS[job.status]}
  </span>;
}

function JobHeading({ job, currentTime, revisionCount = 0 }: {
  job: AiQuoteJobSummary; currentTime: number; revisionCount?: number;
}) {
  return <div className="min-w-0">
    <div className="flex flex-wrap items-center gap-2">
      <h2 className="text-base font-semibold text-slate-900 wrap-anywhere">{job.title}</h2>
      <Status job={job} />
      {revisionCount > 0 && (
        <span className="shrink-0 rounded-full bg-blue-50 px-2 py-0.5 text-xs font-medium text-blue-800 ring-1 ring-inset ring-blue-200/80">
          已修订 {revisionCount} 次
        </span>
      )}
    </div>
    <div className="mt-1.5 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-slate-600">
      <span>{job.quantity} 件 · {modeLabels[job.mode]} · 已解析 {job.pageCount} 页</span>
      <span>{AI_QUOTE_DEPTH_LABELS[job.analysisDepth ?? 'fast']}</span>
      {job.analysisDepth === 'deep' && job.criticModelLabel && <span>反方：{job.criticModelLabel}</span>}
      <span className="text-slate-300" aria-hidden="true">|</span>
      <span className="wrap-anywhere">分析模型：{job.modelLabel}</span>
      <span className="text-slate-300" aria-hidden="true">|</span>
      <span>推理强度：{AI_QUOTE_REASONING_EFFORT_LABELS[job.reasoningEffort]}</span>
      <span className="text-slate-300" aria-hidden="true">|</span>
      <span>已耗时 <time className="font-medium tabular-nums text-slate-800">{elapsed(job, currentTime)}</time></span>
    </div>
  </div>;
}

function Progress({ job, currentTime, cancelling, onCancel }: {
  job: AiQuoteJobSummary; currentTime: number; cancelling: boolean; onCancel: () => void;
}) {
  const deep = job.analysisDepth === 'deep' || job.stage === 'researching' || job.stage === 'auditing';
  const stages = ['queued', 'analyzing', ...(deep ? ['researching', 'auditing'] as const : []), 'building'] as const;
  const step = stages.findIndex(stage => stage === job.stage);
  return <div className="flex-1 overflow-y-auto p-5 sm:p-6">
    <div className="mx-auto max-w-3xl space-y-5 rounded-xl border border-slate-200 bg-white p-5 shadow-xs sm:p-6">
      <JobHeading job={job} currentTime={currentTime} />
      <ol aria-label="拆图进度" className={`grid gap-2.5 ${deep ? 'sm:grid-cols-5' : 'sm:grid-cols-3'}`}>
        {stages.map((stage, index) => {
          const label = stage === 'queued' ? '解析图纸' : AI_QUOTE_JOB_STAGE_LABELS[stage];
          const done = index < step;
          const current = !done && index === step;
          return <li key={label} aria-current={current ? 'step' : undefined}
            className={`flex items-center gap-2 rounded-lg border p-3 text-xs ${
              current
                ? 'border-blue-200 bg-blue-50 font-semibold text-blue-900'
                : done
                  ? 'border-emerald-200/80 bg-emerald-50/50 text-emerald-900'
                  : 'border-slate-200 bg-slate-50 text-slate-600'
            }`}>
            {done ? <Check size={16} className="shrink-0 text-emerald-600" /> : current
              ? <LoaderCircle size={16} className="shrink-0 animate-spin text-blue-600" /> : <span className="inline-flex h-4 w-4 shrink-0 items-center justify-center rounded-full bg-slate-200 text-[11px] font-medium text-slate-600">{index + 1}</span>}
            {label}<span className="sr-only">{done ? '，已完成' : current ? '，进行中' : '，待开始'}</span>
          </li>;
        })}
      </ol>
      {job.stage === 'queued' && <p className="text-sm font-medium text-blue-800">{AI_QUOTE_JOB_STAGE_LABELS.queued}</p>}
      <p className="rounded-lg border border-blue-100 bg-blue-50/70 p-3 text-sm leading-6 text-blue-900">
        任务已在云端后台运行，可安全切换其他页面或刷新浏览器，稍后在左侧历史记录中查看结果。
      </p>
      <div className="border-t border-slate-100 pt-4">
        <button type="button" disabled={cancelling} onClick={onCancel} className={secondary}>
          {cancelling ? '正在取消…' : '停止等待并取消'}
        </button>
        <p className="mt-2 text-xs leading-5 text-slate-500">取消后将停止等待并放弃本次结果。</p>
      </div>
    </div>
  </div>;
}

type ReviewSectionFilter = 'all' | 'questions' | 'materials' | 'labor' | 'audit';

const severityLabels = { blocker: '阻断', warning: '警告', info: '提示' };
const auditTones = {
  blocker: { badge: 'bg-red-100 text-red-800', card: 'border-red-200' },
  warning: { badge: 'bg-amber-100 text-amber-900', card: 'border-amber-200' },
  info: { badge: 'bg-sky-100 text-sky-900', card: 'border-sky-200' },
  resolved: { badge: 'bg-emerald-100 text-emerald-900', card: 'border-emerald-200 bg-emerald-50/40' },
};
const riskLabels = { high: '高风险', medium: '中风险', low: '低风险' };
const verdictLabels = { pass: '通过', needs_review: '待复核', high_risk: '高风险' };

function safeMarketUrl(value?: string) {
  if (!value?.startsWith('https://') || /[\s\\#]/.test(value)) return;
  try {
    const url = new URL(value);
    const host = url.hostname.replace(/\.$/, '');
    if (url.username || url.password || !host.includes('.') ||
      ['pinduoduo.com', 'yangkeduo.com'].some(domain => host === domain || host.endsWith('.' + domain))) return;
    return url.href;
  } catch {
    return;
  }
}

function AuditFlag({ auditSeverity, auditStatus }: Pick<AiQuoteMaterialItem, 'auditSeverity' | 'auditStatus'>) {
  const state = auditSeverity ?? (auditStatus === 'resolved' ? 'resolved' : undefined);
  return state && <span className={`ml-1 rounded px-1.5 py-0.5 text-xs ${auditTones[state].badge}`}>
    {state === 'resolved' ? '反方已处理' : `反方存疑 · ${severityLabels[state]}`}
  </span>;
}

function EvidenceBoard({ summary }: { summary: AiQuoteEvidenceSummary }) {
  const grades = ['A', 'B', 'C'] as const;
  const costTotal = grades.reduce((sum, grade) => sum + summary.materialCostByGrade[grade], 0);
  const distribution = costTotal > 0 ? summary.materialCostByGrade : summary.materialCounts;
  const total = grades.reduce((sum, grade) => sum + distribution[grade], 0);
  const tones = { A: 'bg-emerald-500', B: 'bg-sky-500', C: 'bg-amber-500' };
  const { audit } = summary;
  return <section aria-label="证据分级与风控看板" className="space-y-2 rounded-xl border border-slate-200 bg-white p-4 text-sm">
    <div className="flex flex-wrap items-center justify-between gap-2">
      <h3 className="font-semibold">证据分级与风控看板</h3>
      <span className={summary.cGradeRiskLevel === 'high' ? 'font-semibold text-red-700' : 'font-medium text-slate-700'}>
        C 级材料费占比 {(summary.cGradeCostRatio * 100).toFixed(1)}% · {riskLabels[summary.cGradeRiskLevel]}
        {summary.pendingMaterialCount > 0 && <> · 待核价 {summary.pendingMaterialCount} 项</>}
      </span>
    </div>
    {audit.status === 'skipped' && <p>快速档仅执行工程规则，未调用反方。</p>}
    {audit.status === 'failed' && <div role="status" className="rounded-lg border border-amber-300 bg-amber-50 p-3 text-amber-900">
      <p className="font-medium">反方复核未完成，已保留初版拆图结果，可先人工复核或重新提交。</p>
      {audit.summary && <p className="mt-1">{audit.summary}</p>}
    </div>}
    <p className="text-xs text-slate-600">{costTotal > 0 ? '进度条按材料费金额占比绘制' : '材料费合计为零，进度条按物料项数占比绘制'}</p>
    <div className="flex h-2 overflow-hidden rounded-full bg-slate-100" role="img" aria-label="各级材料占比分布">
      {grades.map(grade => <span key={grade} className={tones[grade]} style={{ width: total ? (100 * distribution[grade] / total) + '%' : 0 }} />)}
    </div>
    <div className="flex flex-wrap gap-x-4 gap-y-1 text-xs text-slate-700">
      {grades.map(grade => <span key={grade}>{grade} 级 {summary.materialCounts[grade]} 项 · {formatCurrency(summary.materialCostByGrade[grade])} / 件</span>)}
    </div>
    <p className="text-xs text-slate-700">
      系统库 {summary.catalogCount} 项 · 历史库 {summary.historicalCount} 项
      {summary.verifiedWebCount > 0 && <> · 公开行情 {summary.verifiedWebCount} 项</>}
    </p>
    {audit.overallVerdict && <p className="text-xs text-slate-700">
      反方总评 · {verdictLabels[audit.overallVerdict]} · {audit.findingCounts.blocker} 阻断 / {audit.findingCounts.warning} 警告 / {audit.findingCounts.info} 提示
      {(audit.resolvedCount ?? 0) > 0 && <> · 已处理 {audit.resolvedCount} 项</>}
      {audit.summary && <> · {audit.summary}</>}
    </p>}
  </section>;
}

function Review({ job, result, currentTime, downloading, onDownload, userId, onRevised, sidebarCollapsed, onToggleSidebar, onSetSidebarCollapsed, allowRevision = true, quantityLocked = false, runSummary, onOpenArchives }: {
  runSummary?: ReactNode;
  allowRevision?: boolean; quantityLocked?: boolean;
  onOpenArchives?: () => void;
  job: AiQuoteJobSummary; result: AiQuoteResult; currentTime: number; downloading: boolean; onDownload: () => void;
  userId: string; onRevised: (next: AiQuoteJobDetail) => void;
  sidebarCollapsed: boolean; onToggleSidebar: () => void; onSetSidebarCollapsed: (collapsed: boolean) => void;
}) {
  const [editing, setEditing] = useState(false);
  const [previewOpen, setPreviewOpen] = useState(false);
  const [diffOpen, setDiffOpen] = useState(false);
  const [suggestion, setSuggestion] = useState<AiQuoteAuditFinding>();
  const fetchPage = useCallback(
    (pageIndex: number, signal: AbortSignal) => fetchAiQuotePageBlob(userId, job.id, pageIndex, signal),
    [userId, job.id],
  );
  const loadRevisions = useCallback(
    (signal: AbortSignal) => listAiQuoteJobRevisions(userId, job.id, signal),
    [userId, job.id],
  );
  const sidebarBeforeRevisionRef = useRef<boolean | null>(null);
  const findings = result.auditFindings ?? [];
  const auditTitle = result.evidenceSummary?.audit.status === 'skipped' ? '工程规则' : '反方挑刺';
  const unresolvedFindings = findings.filter(finding => !finding.resolved);
  const openRevision = (finding?: AiQuoteAuditFinding) => {
    if (!allowRevision) return;
    sidebarBeforeRevisionRef.current = sidebarCollapsed;
    onSetSidebarCollapsed(true);
    setSuggestion(finding);
    setEditing(true);
  };
  const closeRevision = () => {
    if (sidebarBeforeRevisionRef.current !== null) {
      onSetSidebarCollapsed(sidebarBeforeRevisionRef.current);
      sidebarBeforeRevisionRef.current = null;
    }
    setEditing(false);
  };
  const [sectionFilter, setSectionFilter] = useState<ReviewSectionFilter>('all');
  const [questionsExpanded, setQuestionsExpanded] = useState(false);
  const [findingsExpanded, setFindingsExpanded] = useState(false);
  const [expandedNotes, setExpandedNotes] = useState<Record<number, boolean>>({});
  const { materials, labor, questions, totals } = result;
  const revisionCount = result.revisionCount ?? job.revisionCount ?? 0;

  const sortedFindings = [...findings].sort((a, b) => {
    const ra = a.resolved ? 1 : 0;
    const rb = b.resolved ? 1 : 0;
    if (ra !== rb) return ra - rb;
    return FINDING_ORDER[a.severity] - FINDING_ORDER[b.severity];
  });

  const internalCount = materials.filter(item => item.cutQty && !isCustomerSuppliedMaterial(item)
    && (item.sourceType === '系统物料库' || item.sourceType === '历史成品成本库')).length;
  const purchasingCount = materials.filter(item => item.cutQty && !isCustomerSuppliedMaterial(item)).length;
  const pendingMaterialCount = materials.filter(item => item.cutQty > 0 && !isCustomerSuppliedMaterial(item) && item.unitPrice == null).length;
  const pricedMaterialItems = materials.filter(item => item.cutQty > 0 && !isCustomerSuppliedMaterial(item) && item.unitPrice != null);
  const verifiedMaterialCount = pricedMaterialItems.filter(item => item.confidence === 'A' || item.confidence === 'B').length;
  const pricedMaterialSubtotal = pricedMaterialItems.reduce((sum, item) => sum + item.cutQty * (item.unitPrice ?? 0), 0);

  const pendingLaborCount = labor.filter(isPendingLaborItem).length;
  const systemLaborCount = labor.filter(item => item.source.startsWith('系统工价')).length;
  const pricedLaborItems = labor.filter(item => !isPendingLaborItem(item));
  const verifiedLaborCount = pricedLaborItems.filter(item => item.confidence === 'A' || item.confidence === 'B').length;
  const pricedLaborSubtotal = pricedLaborItems.reduce((sum, item) => sum + item.points * item.rate, 0);

  const activeFilter: ReviewSectionFilter = sectionFilter === 'questions' && questions.length === 0 ? 'all' : sectionFilter;
  const showQuestions = questions.length > 0 && (activeFilter === 'all' || activeFilter === 'questions');
  const showMaterials = activeFilter === 'all' || activeFilter === 'materials';
  const showLabor = activeFilter === 'all' || activeFilter === 'labor';
  const effectiveQuestionsExpanded = questionsExpanded || activeFilter === 'questions' || questions.length <= DEFAULT_VISIBLE_QUESTIONS;
  const visibleQuestions = effectiveQuestionsExpanded ? questions : questions.slice(0, DEFAULT_VISIBLE_QUESTIONS);
  const effectiveFindingsExpanded = findingsExpanded || activeFilter === 'audit' || sortedFindings.length <= DEFAULT_VISIBLE_FINDINGS;
  const visibleFindings = effectiveFindingsExpanded ? sortedFindings : sortedFindings.slice(0, DEFAULT_VISIBLE_FINDINGS);

  if (editing) {
    return <>
      <RevisionEditor userId={userId} jobId={job.id} result={result} suggestion={suggestion}
        sidebarCollapsed={sidebarCollapsed} onToggleSidebar={onToggleSidebar} quantityLocked={quantityLocked}
        onViewPages={job.pageCount > 0 ? () => setPreviewOpen(true) : undefined}
        onClose={closeRevision} onSaved={next => { onRevised(next); closeRevision(); }} />
      {previewOpen && (
        <DrawingPagePreviewModal
          key={job.id}
          title={result.title || job.title}
          pageCount={job.pageCount}
          fileNames={job.fileNames}
          fetchPage={fetchPage}
          onClose={() => setPreviewOpen(false)}
        />
      )}
    </>;
  }

  const tabs: Array<{ id: ReviewSectionFilter; label: string; count?: number; tone?: 'amber' | 'slate' }> = [
    { id: 'all', label: '全部概览' },
    ...(questions.length > 0 ? [{ id: 'questions' as const, label: '待确认', count: questions.length, tone: 'amber' as const }] : []),
    { id: 'materials', label: '物料清单', count: materials.length, tone: 'slate' },
    { id: 'labor', label: '加工工艺', count: labor.length, tone: 'slate' },
    ...(result.evidenceSummary?.audit.status === 'completed' || findings.length ? [{ id: 'audit' as const, label: auditTitle, count: unresolvedFindings.length, tone: unresolvedFindings.some(f => f.severity !== 'info') ? 'amber' as const : 'slate' as const }] : []),
  ];

  const blockerTags = [
    questions.length > 0 ? `待工程确认 ${questions.length} 项` : null,
    pendingMaterialCount > 0 ? `待采购询价 ${pendingMaterialCount} 项` : null,
    pendingLaborCount > 0 ? `待核价工艺 ${pendingLaborCount} 项` : null,
  ].filter(Boolean) as string[];

  return <div className="flex min-h-0 flex-1 flex-col">
    <header className="sticky top-0 z-10 border-b border-slate-200 bg-white/95 px-5 py-3.5 backdrop-blur-sm">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0 flex-1">
          <JobHeading job={job} currentTime={currentTime} revisionCount={revisionCount} />
        </div>
        <div className="flex shrink-0 flex-wrap items-center gap-2">
          <button type="button" onClick={onToggleSidebar}
            title={sidebarCollapsed ? '展开左侧资料栏' : '收起左侧资料栏，进入宽屏复核'}
            className="hidden items-center gap-1.5 rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-2 text-xs font-medium text-slate-600 transition-colors hover:bg-slate-100 hover:text-slate-900 lg:inline-flex">
            {sidebarCollapsed ? <PanelLeftOpen size={15} /> : <PanelLeftClose size={15} />}
            {sidebarCollapsed ? '展开资料栏' : '宽屏复核'}
          </button>
          {job.pageCount > 0 && (
            <button type="button" className={secondary} onClick={() => setPreviewOpen(true)}>
              <ImageIcon size={15} />查看原图（{job.pageCount} 页）
            </button>
          )}
          {onOpenArchives && (
            <button type="button" className={secondary} onClick={onOpenArchives}>
              <FileText size={15} />下载原件
            </button>
          )}
          <button type="button" className={secondary} onClick={() => setDiffOpen(true)}>
            <GitCompareArrows size={15} />版本对比 / 排查
          </button>
          <button type="button" className={secondary} disabled={!allowRevision} onClick={() => openRevision()}>
            <Pencil size={15} />在线修订
          </button>
          <button type="button" className={action} disabled={downloading} onClick={onDownload}>
            {downloading ? <LoaderCircle size={15} className="animate-spin" /> : <Download size={15} />}
            {downloading ? '正在下载…' : '下载 Excel'}
          </button>
        </div>
      </div>
      {runSummary}
      <div className="mt-3 flex flex-wrap items-center gap-1.5" role="tablist" aria-label="复核内容分区">
        {tabs.map(tab => {
          const active = activeFilter === tab.id;
          return <button key={tab.id} type="button" role="tab" aria-selected={active}
            onClick={() => setSectionFilter(tab.id)}
            className={`inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 text-xs font-medium transition-colors ${
              active
                ? 'bg-slate-900 text-white shadow-xs'
                : 'bg-slate-100 text-slate-600 hover:bg-slate-200/80 hover:text-slate-900'
            }`}>
            <span>{tab.label}</span>
            {tab.count !== undefined && (
              <span className={`rounded-full px-1.5 py-0.2 text-[11px] tabular-nums ${
                active
                  ? 'bg-white/20 text-white'
                  : tab.tone === 'amber'
                    ? 'bg-amber-200/80 text-amber-950'
                    : 'bg-white text-slate-700'
              }`}>{tab.count}</span>
            )}
          </button>;
        })}
      </div>
    </header>

    <div className="min-h-0 flex-1 space-y-4 p-5 lg:overflow-y-auto">
      {totals ? (
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <div className="rounded-xl border border-blue-200 bg-blue-50/80 p-3.5 text-blue-900">
            <div className="text-xs font-medium text-blue-700">参考含税含运单价</div>
            <strong className="mt-1 block text-xl font-semibold tabular-nums wrap-anywhere">¥{totals.unitPrice}</strong>
          </div>
          <div className="rounded-xl border border-blue-200 bg-blue-50/80 p-3.5 text-blue-900">
            <div className="text-xs font-medium text-blue-700">订单参考总价（{result.quantity} 件）</div>
            <strong className="mt-1 block text-xl font-semibold tabular-nums wrap-anywhere">¥{totals.totalPrice}</strong>
          </div>
          <div className="rounded-xl border border-slate-200 bg-white p-3.5">
            <div className="text-xs text-slate-500">单件物料小计（已填价 {pricedMaterialItems.length}/{purchasingCount} · 已核 {verifiedMaterialCount}）</div>
            <strong className="mt-1 block text-lg font-semibold tabular-nums text-slate-900">{formatCurrency(pricedMaterialSubtotal)}</strong>
          </div>
          <div className="rounded-xl border border-slate-200 bg-white p-3.5">
            <div className="text-xs text-slate-500">单件工艺小计（已填价 {pricedLaborItems.length}/{labor.length} · 已核 {verifiedLaborCount}）</div>
            <strong className="mt-1 block text-lg font-semibold tabular-nums text-slate-900">{formatCurrency(pricedLaborSubtotal)}</strong>
          </div>
        </div>
      ) : (
        <div className="space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-amber-200 bg-amber-50/90 px-4 py-3 text-sm text-amber-950">
            <div className="flex min-w-0 items-start gap-2.5">
              <AlertTriangle size={17} className="mt-0.5 shrink-0 text-amber-600" />
              <div className="min-w-0">
                <p className="font-medium">
                  {result.pricing || revisionCount ? '有待核价或待确认项，暂不提供总价。' : '未匹配的材料单价留空，供采购询价。'}
                </p>
                {blockerTags.length > 0 && (
                  <div className="mt-1.5 flex flex-wrap gap-1.5">
                    {blockerTags.map(tag => (
                      <span key={tag} className="rounded-full bg-amber-100 px-2 py-0.5 text-xs font-medium text-amber-900">
                        {tag}
                      </span>
                    ))}
                  </div>
                )}
              </div>
            </div>
            <button type="button" onClick={() => openRevision()}
              className="shrink-0 rounded-lg border border-amber-300 bg-white px-3 py-1.5 text-xs font-medium text-amber-950 transition-colors hover:bg-amber-100/60">
              前往修订处理
            </button>
          </div>
          {(pricedMaterialItems.length > 0 || pricedLaborItems.length > 0) && (
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="flex items-center justify-between rounded-xl border border-slate-200 bg-white px-4 py-2.5">
                <span className="text-xs text-slate-600">物料参考小计（已填价 {pricedMaterialItems.length}/{purchasingCount} 项 · 已核 {verifiedMaterialCount} 项）</span>
                <strong className="text-sm font-semibold tabular-nums text-slate-900">{formatCurrency(pricedMaterialSubtotal)} / 件</strong>
              </div>
              <div className="flex items-center justify-between rounded-xl border border-slate-200 bg-white px-4 py-2.5">
                <span className="text-xs text-slate-600">工艺参考小计（已填价 {pricedLaborItems.length}/{labor.length} 项 · 已核 {verifiedLaborCount} 项）</span>
                <strong className="text-sm font-semibold tabular-nums text-slate-900">{formatCurrency(pricedLaborSubtotal)} / 件</strong>
              </div>
            </div>
          )}
        </div>
      )}

      {result.evidenceSummary && <EvidenceBoard summary={result.evidenceSummary} />}
      {(activeFilter === 'all' || activeFilter === 'audit') && (sortedFindings.length > 0 || activeFilter === 'audit') && (
        <section className="space-y-3 rounded-xl border border-slate-200 bg-white p-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h3 className="text-sm font-semibold">{auditTitle} · {sortedFindings.length}</h3>
            {sortedFindings.length > DEFAULT_VISIBLE_FINDINGS && activeFilter === 'all' && (
              <button type="button" aria-expanded={effectiveFindingsExpanded}
                onClick={() => setFindingsExpanded(prev => !prev)}
                className="inline-flex items-center gap-1 rounded-md px-2 py-1 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-100">
                {effectiveFindingsExpanded
                  ? <>收起挑刺 <ChevronUp size={14} /></>
                  : <>展开全部 {sortedFindings.length} 项 <ChevronDown size={14} /></>}
              </button>
            )}
          </div>
          {sortedFindings.length === 0 && <p className="text-sm text-slate-600">本次复核未发现问题。</p>}
          {visibleFindings.map((finding, i) => {
            const index = finding.targetIndex;
            const process = finding.targetType === 'labor';
            const material = finding.targetType === 'material' || finding.targetType === 'price';
            const laborRow = process && index != null ? labor[index] : undefined;
            const materialRow = material && index != null ? materials[index] : undefined;
            const target = laborRow?.name ?? materialRow?.spec;
            const suggestedPrice = finding.suggestedPrice;
            const suggestedQty = finding.suggestedQty;
            const priceChanged = suggestedPrice != null && (process ? laborRow?.rate !== suggestedPrice : materialRow?.unitPrice !== suggestedPrice);
            const qtyChanged = suggestedQty != null && (process
              ? Number.isInteger(suggestedQty) && suggestedQty > 0 && laborRow?.points !== suggestedQty
              : materialRow?.cutQty !== suggestedQty);
            const canApply = !finding.resolved && Boolean(target) && (priceChanged || qtyChanged);
            const tone = auditTones[finding.resolved ? 'resolved' : finding.severity];
            return <article key={i} className={`space-y-1 rounded-lg border p-3 text-sm ${tone.card}`}>
              <p className="font-medium">
                <span className={`mr-2 rounded px-1.5 py-0.5 text-xs ${tone.badge}`}>
                  {finding.resolved ? '已修订处理' : severityLabels[finding.severity]}
                </span>
                {finding.origin === 'rule' ? '规则提示' : '反方复核'} · {finding.category}{target && <> · {target}</>}
              </p>
              <p>{finding.issue}</p>
              {finding.evidence && <p className="text-slate-600">依据 · {finding.evidence}</p>}
              {finding.suggestion && <p className="text-slate-600">建议 · {finding.suggestion}</p>}
              {canApply && <div className="flex flex-wrap items-center gap-2">
                <button type="button" className={secondary} disabled={!allowRevision} onClick={() => openRevision(finding)}>带入建议修订</button>
                {priceChanged && <span className="text-xs">建议单价 {formatCurrency(suggestedPrice)}</span>}
                {qtyChanged && <span className="text-xs">建议用量 {suggestedQty}</span>}
              </div>}
            </article>;
          })}
          {!effectiveFindingsExpanded && (
            <div className="rounded-lg bg-slate-50 px-3 py-2 text-xs text-slate-600">
              已按严重度优先展示前 {DEFAULT_VISIBLE_FINDINGS} 项，折叠其余 {sortedFindings.length - DEFAULT_VISIBLE_FINDINGS} 项；点击右上角「展开全部」或切换到「{auditTitle}」标签查看完整清单。
            </div>
          )}
        </section>
      )}
      {showQuestions && (
        <section className="rounded-xl border border-amber-200/90 bg-white shadow-xs">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-amber-100 bg-amber-50/60 px-4 py-2.5">
            <h3 className="text-sm font-semibold text-amber-950">待工程确认 · {questions.length}</h3>
            <div className="flex flex-wrap items-center gap-2">
              <button type="button" onClick={() => openRevision()}
                className="inline-flex items-center gap-1 rounded-md border border-amber-300/90 bg-white px-2.5 py-1 text-xs font-medium text-amber-950 transition-colors hover:bg-amber-100/70">
                <Check size={13} />去逐项确认
              </button>
              {questions.length > DEFAULT_VISIBLE_QUESTIONS && activeFilter === 'all' && (
                <button type="button" aria-expanded={effectiveQuestionsExpanded}
                  onClick={() => setQuestionsExpanded(prev => !prev)}
                  className="inline-flex items-center gap-1 rounded-md px-2 py-1 text-xs font-medium text-amber-900 transition-colors hover:bg-amber-100/80">
                  {effectiveQuestionsExpanded
                    ? <>收起疑点 <ChevronUp size={14} /></>
                    : <>展开全部 {questions.length} 项 <ChevronDown size={14} /></>}
                </button>
              )}
            </div>
          </div>
          <ol className="list-decimal space-y-2 px-4 py-3.5 pl-9 text-sm leading-6 text-amber-950/90 wrap-anywhere">
            {visibleQuestions.map((q, i) => <li key={i} className="pl-1">{renderQuestionText(q)}</li>)}
          </ol>
          {!effectiveQuestionsExpanded && (
            <div className="border-t border-amber-100 bg-amber-50/30 px-4 py-2 text-xs text-amber-800">
              已折叠其余 {questions.length - DEFAULT_VISIBLE_QUESTIONS} 项待确认内容，点击右上角「展开全部」或切换到「待确认」标签查看完整清单。
            </div>
          )}
        </section>
      )}

      {showMaterials && (
        <section className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-xs">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50/70 px-4 py-3">
            <div className="flex flex-wrap items-center gap-2.5">
              <h3 className="text-sm font-semibold text-slate-900">物料清单 · {materials.length}</h3>
              {purchasingCount > 0 && (
                <span className="rounded-full bg-white px-2 py-0.5 text-xs text-slate-600 ring-1 ring-inset ring-slate-200">
                  已匹配内部采购价 {internalCount}/{purchasingCount} 项
                </span>
              )}
            </div>
            {pricedMaterialItems.length > 0 && (
              <span className="text-xs font-medium tabular-nums text-slate-700">
                单件物料小计 <strong className="text-slate-900">{formatCurrency(pricedMaterialSubtotal)}</strong>
              </span>
            )}
          </div>
          {materials.length === 0 ? (
            <p className="p-4 text-xs text-slate-500">暂无物料明细。</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs tabular-nums">
                <thead className="border-b border-slate-200 bg-slate-50/50 text-slate-500">
                  <tr>
                    <th className="px-4 py-2.5 font-medium">物料与规格</th>
                    <th className="whitespace-nowrap px-3 py-2.5 text-right font-medium">用量 / 件</th>
                    <th className="whitespace-nowrap px-3 py-2.5 text-right font-medium">含税单价</th>
                    <th className="whitespace-nowrap px-4 py-2.5 text-right font-medium">单件小计</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {materials.map((item, i) => {
                    const customerSupplied = isCustomerSuppliedMaterial(item);
                    const subtotal = !customerSupplied && item.unitPrice != null ? item.cutQty * item.unitPrice : null;
                    const metaText = [item.brand, item.colorOrCode].filter(Boolean).join(' · ');
                    const longNote = item.note.length > 72;
                    const noteExpanded = Boolean(expandedNotes[i]);
                    const marketUrl = item.confidence === 'B' ? safeMarketUrl(item.sourceUrl) : undefined;
                    return <tr key={i} className="align-top transition-colors hover:bg-slate-50/60">
                      <td className="min-w-52 px-4 py-3 wrap-anywhere">
                        <div className="flex flex-wrap items-baseline gap-1.5">
                          <span className="font-medium text-slate-900">{item.category} · {item.spec}</span>
                          <AuditFlag auditSeverity={item.auditSeverity} auditStatus={item.auditStatus} />
                          {metaText && <span className="text-slate-500">({metaText})</span>}
                        </div>
                        {item.note && (
                          <div className="mt-1">
                            <p className={`leading-5 text-slate-500 ${longNote && !noteExpanded ? 'line-clamp-2' : ''}`}>
                              {item.note}
                            </p>
                            {longNote && (
                              <button type="button"
                                onClick={() => setExpandedNotes(prev => ({ ...prev, [i]: !prev[i] }))}
                                className="mt-0.5 text-[11px] font-medium text-blue-600 hover:text-blue-700 hover:underline">
                                {noteExpanded ? '收起说明' : '展开说明'}
                              </button>
                            )}
                          </div>
                        )}
                      </td>
                      <td className="whitespace-nowrap px-3 py-3 text-right text-slate-800">
                        <div>{item.cutQty} {item.unit}</div>
                        {item.netQty != null && item.netQty !== item.cutQty && (
                          <div className="mt-0.5 text-[11px] text-slate-400">净 {item.netQty} {item.unit}</div>
                        )}
                      </td>
                      <td className="whitespace-nowrap px-3 py-3 text-right">
                        <div className="font-medium text-slate-900">
                          {item.unitPrice == null ? '—' : formatCurrency(item.unitPrice)}
                        </div>
                        <div className="mt-1">
                          <span title={item.sourceChannel}
                            className={`inline-block rounded-full px-2 py-0.5 text-[11px] font-medium ${materialSourceBadgeClass(item)}`}>
                            {materialSourceBadgeLabel(item)}
                          </span>
                        </div>
                        {(item.priceRange || item.queryDate || marketUrl || item.reviewAdvice) && <div className="ml-auto mt-1 max-w-56 whitespace-normal break-words text-[11px] text-slate-600">
                          {item.priceRange && <p>{item.priceRange}</p>}
                          {item.queryDate && <p>查询日期 {item.queryDate}</p>}
                          {marketUrl && <a href={marketUrl} target="_blank" rel="noopener noreferrer" className="text-blue-700 underline">查看行情来源</a>}
                          {item.reviewAdvice && <p>{item.reviewAdvice}</p>}
                        </div>}
                        {item.matchedModel && <p className="mt-1 text-[11px] text-slate-500">{item.matchedModel}</p>}
                      </td>
                      <td className="whitespace-nowrap px-4 py-3 text-right font-medium text-slate-900">
                        {customerSupplied ? <span className="text-slate-400">客供</span>
                          : subtotal != null ? formatCurrency(subtotal)
                            : <span className="text-amber-700">待核价</span>}
                      </td>
                    </tr>;
                  })}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}

      {showLabor && (
        <section className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-xs">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50/70 px-4 py-3">
            <div className="flex flex-wrap items-center gap-2.5">
              <h3 className="text-sm font-semibold text-slate-900">加工工艺 · {labor.length}</h3>
              {labor.length > 0 && (
                <span className="rounded-full bg-white px-2 py-0.5 text-xs text-slate-600 ring-1 ring-inset ring-slate-200">
                  系统工价 {systemLaborCount} · 扩展/参考 {Math.max(0, labor.length - systemLaborCount - pendingLaborCount)}
                  {pendingLaborCount > 0 ? ` · 待核价 ${pendingLaborCount}` : ''}
                </span>
              )}
            </div>
            {pricedLaborItems.length > 0 && (
              <span className="text-xs font-medium tabular-nums text-slate-700">
                单件工艺小计 <strong className="text-slate-900">{formatCurrency(pricedLaborSubtotal)}</strong>
              </span>
            )}
          </div>
          {labor.length === 0 ? (
            <p className="p-4 text-xs text-slate-500">暂无加工工艺明细。</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs tabular-nums">
                <thead className="border-b border-slate-200 bg-slate-50/50 text-slate-500">
                  <tr>
                    <th className="px-4 py-2.5 font-medium">工序与核算说明</th>
                    <th className="whitespace-nowrap px-3 py-2.5 text-right font-medium">计价明细与来源</th>
                    <th className="whitespace-nowrap px-4 py-2.5 text-right font-medium">单件小计</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {labor.map((item, i) => {
                    const pendingPrice = isPendingLaborItem(item);
                    const subtotal = pendingPrice ? null : item.points * item.rate;
                    return <tr key={i} className="align-top transition-colors hover:bg-slate-50/60">
                      <td className="min-w-52 px-4 py-3 wrap-anywhere">
                        <div className="font-medium text-slate-900">{item.name}<AuditFlag auditSeverity={item.auditSeverity} auditStatus={item.auditStatus} /></div>
                        {item.desc && <p className="mt-1 leading-5 text-slate-500">{item.desc}</p>}
                      </td>
                      <td className="whitespace-nowrap px-3 py-3 text-right">
                        <div className="text-slate-800">
                          {item.points} {item.unit} × {pendingPrice ? '—' : formatCurrency(item.rate)}
                        </div>
                        <div className="mt-1">
                          <span className={`inline-block rounded-full px-2 py-0.5 text-[11px] font-medium ${laborSourceBadgeClass(item.source)}`}>
                            {item.source}
                          </span>
                        </div>
                      </td>
                      <td className="whitespace-nowrap px-4 py-3 text-right font-medium text-slate-900">
                        {subtotal != null ? formatCurrency(subtotal) : <span className="text-amber-700">待核价</span>}
                      </td>
                    </tr>;
                  })}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}

      <p className="pb-2 text-xs text-slate-500">工作簿含内部成本与原图，仅供内部工程复核，可在历史记录中重复下载。</p>
    </div>
    {diffOpen && (
      <RevisionDiffModal
        key={`diff-${job.id}`}
        mode="quote"
        title={result.title || job.title}
        currentRevision={revisionCount}
        currentUpdatedAt={job.updatedAt}
        currentResult={result}
        loadRevisions={loadRevisions}
        suspended={previewOpen}
        onClose={() => setDiffOpen(false)}
        onOpenPages={job.pageCount > 0 ? () => setPreviewOpen(true) : undefined}
      />
    )}
    {previewOpen && (
      <DrawingPagePreviewModal
        key={`preview-${job.id}`}
        title={result.title || job.title}
        pageCount={job.pageCount}
        fileNames={job.fileNames}
        fetchPage={fetchPage}
        onClose={() => setPreviewOpen(false)}
      />
    )}
  </div>;
}


function initialRevision(result: AiQuoteResult): AiQuoteRevisionPayload {
  return {
    expectedRevision: result.revisionCount ?? 0,
    title: result.title, quantity: result.quantity, lengthMm: result.lengthMm ?? null,
    materials: result.materials.map((item, originalIndex) => ({
      originalIndex, category: item.category, spec: item.spec, brand: item.brand, colorOrCode: item.colorOrCode,
      unit: item.unit, netQty: item.netQty ?? item.cutQty, cutQty: item.cutQty, unitPrice: item.unitPrice,
      customerSupplied: item.customerSupplied ?? item.sourceChannel.startsWith('客供'), note: item.note,
    })),
    labor: result.labor.map((item, originalIndex) => ({
      originalIndex, name: item.name, points: item.points, unit: item.unit, rate: item.rate, desc: item.desc,
    })),
    questions: [...result.questions],
  };
}

function replaceRow<T>(rows: T[], index: number, row: T) {
  return rows.map((item, i) => i === index ? row : item);
}

function TextField({ label, value, onChange, max = 800, required = false, list, className = '' }: {
  label: string; value: string; onChange: (value: string) => void;
  max?: number; required?: boolean; list?: string; className?: string;
}) {
  return <label className={`block min-w-0 text-xs font-medium text-slate-700 ${className}`}>{label}<input className={field} value={value}
    title={value || undefined} maxLength={max} list={list} required={required}
    onChange={event => onChange(event.target.value)} /></label>;
}

function TextAreaField({ label, value, onChange, max = 800, rows = 2, placeholder, className = '' }: {
  label: string; value: string; onChange: (value: string) => void;
  max?: number; rows?: number; placeholder?: string; className?: string;
}) {
  const lineCount = value ? value.split('\n').length : 1;
  const estimatedRows = Math.min(6, Math.max(rows, lineCount, Math.ceil(value.length / 46)));
  return <label className={`block min-w-0 text-xs font-medium text-slate-700 ${className}`}>{label}<textarea
    className={`${field} resize-y leading-5`} rows={estimatedRows} value={value} maxLength={max} placeholder={placeholder}
    onChange={event => onChange(event.target.value)} /></label>;
}

function NumberField({ label, value, onChange, min = 0, max = 1000000, step = 1, disabled = false, required = false, className = '' }: {
  label: string; value: number | null; onChange: (value: number | null) => void; min?: number; max?: number;
  step?: number | 'any'; disabled?: boolean; required?: boolean; className?: string;
}) {
  return <label className={`block min-w-0 text-xs font-medium text-slate-700 ${className}`}>{label}<input className={field} type="number" value={value ?? ''} min={min}
    max={max} step={step} disabled={disabled} required={required}
    onChange={event => onChange(event.target.value === '' ? null : event.target.valueAsNumber)} /></label>;
}

interface DraftQuestionItem {
  id: string;
  text: string;
  confirmed: boolean;
  editing: boolean;
}

function isMissingMaterialPrice(item: AiQuoteRevisionPayload['materials'][number]) {
  return !item.customerSupplied && item.cutQty > 0 && (item.unitPrice == null || Number.isNaN(item.unitPrice));
}

function isMissingLaborPrice(item: AiQuoteRevisionPayload['labor'][number]) {
  return item.rate == null || Number.isNaN(item.rate);
}

function buildInitialDraft(result: AiQuoteResult, suggestion?: AiQuoteAuditFinding): AiQuoteRevisionPayload {
  const initial = initialRevision(result);
  if (!suggestion || suggestion.targetIndex == null) return initial;
  const { targetIndex: i, suggestedQty: qty, suggestedPrice: price, targetType } = suggestion;
  if (targetType === 'labor' && initial.labor[i]) {
    const row = initial.labor[i];
    initial.labor[i] = { ...row, ...(price != null ? { rate: price, rateEdited: true } : {}),
      ...(qty != null && Number.isInteger(qty) && qty > 0 ? { points: qty } : {}) };
  } else if ((targetType === 'material' || targetType === 'price') && initial.materials[i]) {
    const row = initial.materials[i];
    initial.materials[i] = { ...row, ...(price != null ? { unitPrice: price, priceEdited: true } : {}),
      ...(qty != null ? { cutQty: qty } : {}) };
  }
  return initial;
}

function buildInitialQuestions(questions: string[]): DraftQuestionItem[] {
  return questions.map((text, index) => ({
    id: `q-${index}`,
    text,
    confirmed: false,
    editing: false,
  }));
}

function serializeRevisionState(draft: AiQuoteRevisionPayload, questionItems: DraftQuestionItem[]) {
  return JSON.stringify({
    title: draft.title,
    quantity: draft.quantity,
    lengthMm: draft.lengthMm,
    materials: draft.materials,
    labor: draft.labor,
    questions: questionItems.map(({ text, confirmed }) => ({ text, confirmed })),
  });
}

function RevisionEditor({ jobId, userId, result, suggestion, sidebarCollapsed, onToggleSidebar, onClose, onSaved, quantityLocked = false, onViewPages }: {
  quantityLocked?: boolean;
  suggestion?: AiQuoteAuditFinding;
  jobId: string; userId: string; result: AiQuoteResult;
  sidebarCollapsed: boolean; onToggleSidebar: () => void;
  onClose: () => void; onSaved: (job: AiQuoteJobDetail) => void;
  onViewPages?: () => void;
}) {
  const [draft, setDraft] = useState(() => buildInitialDraft(result, suggestion));
  const [questionItems, setQuestionItems] = useState<DraftQuestionItem[]>(() => buildInitialQuestions(result.questions));
  const [initialSnapshot] = useState(() =>
    serializeRevisionState(initialRevision(result), buildInitialQuestions(result.questions)),
  );
  const [confirmCancel, setConfirmCancel] = useState(false);
  const [hideConfirmed, setHideConfirmed] = useState(false);
  const nextQuestionId = useRef(result.questions.length);
  const questionsSectionRef = useRef<HTMLElement | null>(null);
  const materialsSectionRef = useRef<HTMLElement | null>(null);
  const laborSectionRef = useRef<HTMLElement | null>(null);
  const materialRowRefs = useRef<Record<number, HTMLFieldSetElement | null>>({});
  const laborRowRefs = useRef<Record<number, HTMLFieldSetElement | null>>({});
  const [references, setReferences] = useState<Awaited<ReturnType<typeof listExtendedLaborRates>> | null>(null);
  const [referenceError, setReferenceError] = useState('');
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');
  const request = useRef<AbortController | null>(null);

  useEffect(() => {
    const controller = new AbortController();
    void listExtendedLaborRates(userId, controller.signal).then(data => {
      if (!controller.signal.aborted) setReferences(data);
    }).catch(problem => {
      if (!controller.signal.aborted) setReferenceError(message(problem));
    });
    return () => { controller.abort(); request.current?.abort(); };
  }, [userId]);

  useEffect(() => {
    if (!suggestion || suggestion.targetIndex == null) return;
    const target = suggestion.targetType === 'labor'
      ? laborRowRefs.current[suggestion.targetIndex]
      : (suggestion.targetType === 'material' || suggestion.targetType === 'price')
        ? materialRowRefs.current[suggestion.targetIndex]
        : null;
    target?.scrollIntoView?.({ behavior: 'smooth', block: 'center' });
  }, [suggestion]);

  const draftMaterialSubtotal = draft.materials.reduce((sum, item) => {
    if (item.customerSupplied || item.unitPrice == null || Number.isNaN(item.unitPrice) || Number.isNaN(item.cutQty)) return sum;
    return sum + item.cutQty * item.unitPrice;
  }, 0);
  const draftLaborSubtotal = draft.labor.reduce((sum, item) => {
    if (item.rate == null || Number.isNaN(item.rate) || Number.isNaN(item.points)) return sum;
    return sum + item.points * item.rate;
  }, 0);

  const totalQuestionCount = questionItems.length;
  const confirmedQuestionCount = questionItems.filter(item => item.confirmed).length;
  const remainingQuestionCount = totalQuestionCount - confirmedQuestionCount;
  const allQuestionsConfirmed = totalQuestionCount > 0 && remainingQuestionCount === 0;
  const questionProgressPercent = totalQuestionCount > 0
    ? Math.round((confirmedQuestionCount / totalQuestionCount) * 100)
    : 100;
  const indexedQuestions = questionItems.map((item, index) => ({ item, index }));
  const visibleQuestions = hideConfirmed
    ? indexedQuestions.filter(({ item }) => !item.confirmed)
    : indexedQuestions;
  const firstMissingMaterialIndex = draft.materials.findIndex(isMissingMaterialPrice);
  const missingMaterialPriceCount = draft.materials.filter(isMissingMaterialPrice).length;
  const firstMissingLaborIndex = draft.labor.findIndex(isMissingLaborPrice);
  const missingLaborPriceCount = draft.labor.filter(isMissingLaborPrice).length;
  const pendingBlockers = [
    remainingQuestionCount > 0 ? `待确认疑点 ${remainingQuestionCount} 项` : null,
    missingMaterialPriceCount > 0 ? `待填单价物料 ${missingMaterialPriceCount} 项` : null,
    missingLaborPriceCount > 0 ? `待填单价工序 ${missingLaborPriceCount} 项` : null,
  ].filter(Boolean) as string[];
  const hasUnsavedChanges = serializeRevisionState(draft, questionItems) !== initialSnapshot;
  const effectiveConfirmCancel = confirmCancel && hasUnsavedChanges;

  function toggleQuestionConfirmed(id: string) {
    setQuestionItems(prev => prev.map(item => (
      item.id === id
        ? { ...item, confirmed: !item.confirmed, editing: !item.confirmed ? false : item.editing }
        : item
    )));
  }

  function toggleQuestionEditing(id: string) {
    setQuestionItems(prev => prev.map(item => (
      item.id === id
        ? { ...item, editing: !item.editing, confirmed: !item.editing ? false : item.confirmed }
        : item
    )));
  }

  function updateQuestionText(id: string, text: string) {
    setQuestionItems(prev => prev.map(item => (item.id === id ? { ...item, text } : item)));
  }

  function removeQuestionItem(id: string) {
    setQuestionItems(prev => prev.filter(item => item.id !== id));
  }

  function addQuestionItem() {
    const id = `q-${nextQuestionId.current++}`;
    setQuestionItems(prev => [...prev, { id, text: '', confirmed: false, editing: true }]);
    setHideConfirmed(false);
  }

  function toggleAllQuestionsConfirmed() {
    const nextConfirmed = !allQuestionsConfirmed;
    setQuestionItems(prev => prev.map(item => ({
      ...item,
      confirmed: nextConfirmed,
      editing: nextConfirmed ? false : item.editing,
    })));
    if (!nextConfirmed) setHideConfirmed(false);
  }

  function scrollToSection(ref: RefObject<HTMLElement | null>) {
    ref.current?.scrollIntoView?.({ behavior: 'smooth', block: 'start' });
  }

  function scrollToMaterialRow(index: number) {
    materialRowRefs.current[index]?.scrollIntoView?.({ behavior: 'smooth', block: 'center' });
  }

  function scrollToLaborRow(index: number) {
    laborRowRefs.current[index]?.scrollIntoView?.({ behavior: 'smooth', block: 'center' });
  }

  async function save(event: SubmitEvent<HTMLFormElement>) {
    event.preventDefault();
    if (request.current) return;
    const controller = new AbortController();
    request.current = controller;
    setSaving(true);
    setError('');
    try {
      const next = await reviseAiQuoteJob(userId, jobId, {
        ...draft,
        questions: questionItems
          .filter(item => !item.confirmed)
          .map(item => item.text.trim())
          .filter(Boolean),
      }, controller.signal);
      if (!controller.signal.aborted) onSaved(next);
    } catch (problem) {
      if (!controller.signal.aborted) setError(message(problem));
    } finally {
      request.current = null;
      if (!controller.signal.aborted) setSaving(false);
    }
  }

  return <form className="flex min-h-0 flex-1 flex-col" onSubmit={event => { void save(event); }}>
    <div className="sticky top-0 z-10 flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-white/95 px-5 py-3.5 backdrop-blur-sm">
      <div>
        <h2 className="text-base font-semibold text-slate-900">在线修订</h2>
        <p className="mt-0.5 text-xs text-slate-500">
          已填物料小计 <strong className="tabular-nums text-slate-800">{formatCurrency(draftMaterialSubtotal)}</strong> · 已填工艺小计 <strong className="tabular-nums text-slate-800">{formatCurrency(draftLaborSubtotal)}</strong> / 件
        </p>
      </div>
      <div className="flex flex-wrap items-center gap-1.5">
        <button type="button" onClick={() => scrollToSection(questionsSectionRef)}
          className={`rounded-full px-2.5 py-1 text-xs font-medium transition-colors ${
            allQuestionsConfirmed
              ? 'bg-emerald-100 text-emerald-800 hover:bg-emerald-200/80'
              : remainingQuestionCount > 0
                ? 'bg-amber-100 text-amber-900 hover:bg-amber-200/80'
                : 'bg-slate-100 text-slate-600 hover:bg-slate-200/80'
          }`}>
          {allQuestionsConfirmed ? '疑点已全确认' : `待确认 ${remainingQuestionCount}`}
        </button>
        <button type="button" onClick={() => scrollToSection(materialsSectionRef)}
          className="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-medium text-slate-600 transition-colors hover:bg-slate-200/80 hover:text-slate-900">
          物料 {draft.materials.length}
        </button>
        {missingMaterialPriceCount > 0 && (
          <button type="button" onClick={() => scrollToMaterialRow(firstMissingMaterialIndex)}
            className="rounded-full bg-amber-100 px-2.5 py-1 text-xs font-medium text-amber-900 transition-colors hover:bg-amber-200/80">
            待填单价 {missingMaterialPriceCount}
          </button>
        )}
        <button type="button" onClick={() => scrollToSection(laborSectionRef)}
          className="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-medium text-slate-600 transition-colors hover:bg-slate-200/80 hover:text-slate-900">
          工序 {draft.labor.length}
        </button>
        {missingLaborPriceCount > 0 && (
          <button type="button" onClick={() => scrollToLaborRow(firstMissingLaborIndex)}
            className="rounded-full bg-amber-100 px-2.5 py-1 text-xs font-medium text-amber-900 transition-colors hover:bg-amber-200/80">
            待填工价 {missingLaborPriceCount}
          </button>
        )}
        {onViewPages && (
          <button type="button" onClick={onViewPages}
            className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1.5 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-100 hover:text-slate-900">
            <ImageIcon size={14} />查看原图
          </button>
        )}
        <button type="button" onClick={onToggleSidebar}
          title={sidebarCollapsed ? '展开左侧资料栏' : '收起左侧资料栏，进入宽屏复核'}
          className="hidden items-center gap-1.5 rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1.5 text-xs font-medium text-slate-600 transition-colors hover:bg-slate-100 hover:text-slate-900 lg:inline-flex">
          {sidebarCollapsed ? <PanelLeftOpen size={14} /> : <PanelLeftClose size={14} />}
          {sidebarCollapsed ? '展开资料栏' : '宽屏复核'}
        </button>
      </div>
    </div>

    <div className="min-h-0 flex-1 space-y-4 p-5 lg:overflow-y-auto">
      {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 px-3.5 py-2.5 text-sm text-red-700">{error}</p>}
      <fieldset disabled={saving} className="min-w-0 space-y-4">
        <div className="grid gap-3 rounded-xl border border-slate-200 bg-white p-4 shadow-xs sm:grid-cols-2 lg:grid-cols-12">
          <TextField label="产品名称" value={draft.title} required className="sm:col-span-2 lg:col-span-6" onChange={title => setDraft({ ...draft, title })} />
          <NumberField label="修订订单数量" value={draft.quantity || null} min={1} disabled={quantityLocked} required className="lg:col-span-3" onChange={quantity => setDraft({ ...draft, quantity: quantity ?? 0 })} />
          <NumberField label="成品长度（mm）" value={draft.lengthMm} min={1} className="lg:col-span-3" onChange={lengthMm => setDraft({ ...draft, lengthMm })} />
        </div>

        <section ref={questionsSectionRef} className="scroll-mt-4 space-y-3 rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-2">
              <h3 className="text-sm font-semibold text-slate-900">待工程确认</h3>
              {totalQuestionCount > 0 && (
                allQuestionsConfirmed ? (
                  <span className="inline-flex items-center gap-1 rounded-full bg-emerald-100 px-2.5 py-0.5 text-xs font-medium text-emerald-800">
                    <Check size={12} />
                    {missingMaterialPriceCount === 0 && missingLaborPriceCount === 0
                      ? '已全部确认 · 保存后解锁总价'
                      : '已全部确认 · 保存后移除'}
                  </span>
                ) : (
                  <span className="rounded-full bg-amber-100 px-2.5 py-0.5 text-xs font-medium tabular-nums text-amber-900">
                    剩余 {remainingQuestionCount} / {totalQuestionCount} 项
                    {confirmedQuestionCount > 0 && ` · 已确认 ${confirmedQuestionCount} 项`}
                  </span>
                )
              )}
            </div>
            <div className="flex flex-wrap items-center gap-1.5">
              {confirmedQuestionCount > 0 && (
                <button type="button" onClick={() => setHideConfirmed(prev => !prev)}
                  className="inline-flex items-center gap-1 rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1.5 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-100">
                  {hideConfirmed ? <><Eye size={13} />显示已确认（{confirmedQuestionCount}）</> : <><EyeOff size={13} />隐藏已确认（{confirmedQuestionCount}）</>}
                </button>
              )}
              {totalQuestionCount > 0 && (
                <button type="button" onClick={toggleAllQuestionsConfirmed}
                  className="inline-flex items-center gap-1 rounded-lg border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-50">
                  {allQuestionsConfirmed ? <><RotateCcw size={13} />全部恢复</> : <><CheckCheck size={14} />全部确认</>}
                </button>
              )}
              <button type="button" disabled={totalQuestionCount >= 300} onClick={addQuestionItem}
                className="inline-flex items-center gap-1 rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-50 disabled:cursor-not-allowed disabled:opacity-50">
                <Plus size={13} />添加疑点
              </button>
            </div>
          </div>
          {totalQuestionCount > 0 && (
            <div className="h-1.5 overflow-hidden rounded-full bg-slate-100" aria-hidden="true">
              <div className="h-full rounded-full bg-emerald-500 transition-all duration-200" style={{ width: `${questionProgressPercent}%` }} />
            </div>
          )}
          {totalQuestionCount === 0 ? (
            <p className="text-xs text-slate-500">所有工程疑点均已确认。</p>
          ) : visibleQuestions.length === 0 ? (
            <div className="rounded-lg border border-emerald-200/80 bg-emerald-50/50 px-3.5 py-3 text-xs text-emerald-900">
              所有疑点均已标记确认，点击下方「保存修订并重算」即可生效，或点击「显示已确认」复核。
            </div>
          ) : (
            <div className="space-y-2.5">
              {visibleQuestions.map(({ item, index }) => {
                const parsed = parseQuestionText(item.text);
                const cardTone = item.confirmed
                  ? 'border-emerald-200/90 bg-emerald-50/40'
                  : parsed.isBlocker
                    ? 'border-red-200/90 bg-red-50/25 hover:border-red-300'
                    : 'border-amber-200/80 bg-amber-50/20 hover:border-amber-300';
                return <article key={item.id} aria-label={`疑点 ${index + 1}`}
                  className={`rounded-lg border p-3.5 transition-colors ${cardTone}`}>
                  <div className="flex items-start gap-3">
                    <input type="checkbox" checked={item.confirmed}
                      aria-label={`确认疑点 ${index + 1}`}
                      onChange={() => toggleQuestionConfirmed(item.id)}
                      className="mt-1 h-4 w-4 shrink-0 cursor-pointer rounded border-slate-300 accent-emerald-600" />
                    <div className="min-w-0 flex-1">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span className={`text-xs font-semibold tabular-nums ${
                          item.confirmed ? 'text-slate-400' : parsed.isBlocker ? 'text-red-700' : 'text-amber-800'
                        }`}>疑点 {index + 1}</span>
                        {!item.editing && parsed.tag && (
                          parsed.isBlocker ? (
                            <span className={`rounded px-1.5 py-0.5 text-xs font-semibold ${
                              item.confirmed ? 'bg-slate-200/80 text-slate-500 line-through' : 'bg-red-100 text-red-800'
                            }`}>{parsed.tag}</span>
                          ) : (
                            <span className={`text-sm font-semibold wrap-anywhere ${
                              item.confirmed ? 'text-slate-400 line-through' : 'text-slate-900'
                            }`}>【{parsed.tag}】</span>
                          )
                        )}
                        {item.confirmed && (
                          <span className="rounded-full bg-emerald-100 px-2 py-0.5 text-[11px] font-medium text-emerald-800">
                            已确认 · 保存后移除
                          </span>
                        )}
                      </div>
                      {item.editing ? (
                        <div className="mt-2 space-y-2">
                          <textarea rows={3} maxLength={2500}
                            aria-label={`疑点 ${index + 1}`}
                            placeholder="请输入待工程确认的疑点说明，支持【主题】正文格式…"
                            className={`${field} mt-0 min-h-22 resize-y leading-6`}
                            value={item.text}
                            onChange={event => updateQuestionText(item.id, event.target.value)} />
                          <div className="flex flex-wrap items-center justify-between gap-2">
                            <span className="text-[11px] text-slate-500">支持【主题】正文格式，保存时仅保留未确认的非空疑点。</span>
                            <div className="flex items-center gap-1.5">
                              <button type="button" onClick={() => removeQuestionItem(item.id)}
                                className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2 py-1 text-xs font-medium text-slate-600 transition-colors hover:border-red-200 hover:bg-red-50 hover:text-red-700">
                                <Trash2 size={12} />移除
                              </button>
                              <button type="button" onClick={() => toggleQuestionEditing(item.id)}
                                className="inline-flex items-center gap-1 rounded-md bg-slate-900 px-2.5 py-1 text-xs font-medium text-white transition-colors hover:bg-slate-800">
                                完成编辑
                              </button>
                            </div>
                          </div>
                        </div>
                      ) : (
                        <p className={`mt-1.5 whitespace-pre-wrap text-sm leading-6 wrap-anywhere ${
                          item.confirmed ? 'text-slate-400 line-through' : 'text-slate-700'
                        }`}>
                          {parsed.tag
                            ? (parsed.body || '（暂无补充说明）')
                            : (item.text.trim() || '（空白疑点，请点击编辑或移除）')}
                        </p>
                      )}
                    </div>
                    <div className="flex shrink-0 flex-wrap items-center gap-1.5">
                      {!item.editing && !item.confirmed && (
                        <button type="button" onClick={() => toggleQuestionEditing(item.id)}
                          aria-label={`编辑疑点 ${index + 1}`}
                          className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-600 transition-colors hover:bg-slate-50 hover:text-slate-900">
                          <Pencil size={12} />编辑
                        </button>
                      )}
                      <button type="button" onClick={() => toggleQuestionConfirmed(item.id)}
                        className={`inline-flex items-center gap-1 rounded-md border px-2.5 py-1.5 text-xs font-medium transition-colors ${
                          item.confirmed
                            ? 'border-slate-300 bg-white text-slate-700 hover:bg-slate-50'
                            : 'border-emerald-300 bg-white text-emerald-800 hover:bg-emerald-50'
                        }`}>
                        {item.confirmed ? <><RotateCcw size={12} />撤销确认</> : <><Check size={13} />确认</>}
                      </button>
                    </div>
                  </div>
                </article>;
              })}
            </div>
          )}
        </section>

        <section ref={materialsSectionRef} className="scroll-mt-4 space-y-3 rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
          <div className="flex items-center justify-between gap-2">
            <h3 className="text-sm font-semibold text-slate-900">物料清单（{draft.materials.length}）</h3>
            <button type="button" className={secondary} disabled={draft.materials.length >= 100}
              onClick={() => setDraft({ ...draft, materials: [...draft.materials, {
                category: '', spec: '', brand: '', colorOrCode: '', unit: 'PCS', netQty: 1, cutQty: 1,
                unitPrice: null, customerSupplied: false, note: '',
              }] })}>+ 添加物料</button>
          </div>
          {draft.materials.map((item, index) => {
            const update = (changes: Partial<typeof item>) => setDraft({ ...draft, materials: replaceRow(draft.materials, index, { ...item, ...changes }) });
            const isSuggested = (suggestion?.targetType === 'material' || suggestion?.targetType === 'price') && suggestion.targetIndex === index;
            const missingPrice = isMissingMaterialPrice(item);
            const rowTone = isSuggested
              ? 'border-blue-300 bg-blue-50/35 ring-1 ring-blue-200/80'
              : missingPrice
                ? 'border-amber-300/90 bg-amber-50/25'
                : 'border-slate-200 bg-slate-50/50';
            return <fieldset key={index} ref={node => { materialRowRefs.current[index] = node; }}
              className={`grid min-w-0 gap-2.5 rounded-lg border p-3 sm:grid-cols-6 lg:grid-cols-12 ${rowTone}`}>
              <legend className="px-1.5 text-xs font-semibold text-slate-700">物料 {index + 1}</legend>
              {(isSuggested || missingPrice) && (
                <div className="flex flex-wrap items-center gap-1.5 sm:col-span-6 lg:col-span-12">
                  {isSuggested && (
                    <span className="rounded-full bg-blue-100 px-2 py-0.5 text-[11px] font-medium text-blue-800">
                      {suggestion?.origin === 'rule' ? '已带入规则建议' : '已带入反方建议'}
                    </span>
                  )}
                  {missingPrice && (
                    <span className="rounded-full bg-amber-100 px-2 py-0.5 text-[11px] font-medium text-amber-900">
                      待填单价
                    </span>
                  )}
                </div>
              )}
              <TextField label="品类" value={item.category} required className="sm:col-span-2 lg:col-span-3" onChange={category => update({ category })} />
              <TextField label="规格" value={item.spec} required className="sm:col-span-4 lg:col-span-6" onChange={spec => update({ spec })} />
              <TextField label="品牌" value={item.brand} className="sm:col-span-6 lg:col-span-3" onChange={brand => update({ brand })} />
              <TextField label="颜色 / 料号" value={item.colorOrCode} className="sm:col-span-3 lg:col-span-4" onChange={colorOrCode => update({ colorOrCode })} />
              <label className="block min-w-0 text-xs font-medium text-slate-700 sm:col-span-3 lg:col-span-2">计量单位<select className={field} value={item.unit}
                onChange={event => update({ unit: event.target.value as AiQuoteMaterialUnit })}>
                {AI_QUOTE_MATERIAL_UNITS.map(unit => <option key={unit}>{unit}</option>)}
              </select></label>
              <NumberField label="净用量" value={item.netQty} max={item.cutQty} step="any" required className="sm:col-span-2 lg:col-span-2" onChange={netQty => update({ netQty: netQty ?? 0 })} />
              <NumberField label="含余量用量" value={item.cutQty} max={100000} step="any" required className="sm:col-span-2 lg:col-span-2" onChange={cutQty => update({ cutQty: cutQty ?? 0 })} />
              <NumberField label="含税单价" value={item.unitPrice} step="any" disabled={item.customerSupplied || !item.cutQty} className="sm:col-span-2 lg:col-span-2"
                onChange={unitPrice => update({ unitPrice, priceEdited: true })} />
              <TextAreaField label="备注" value={item.note} className="sm:col-span-6 lg:col-span-12"
                placeholder="BOM 原文、页码、核价或工艺备注…" onChange={note => update({ note })} />
              <div className="flex flex-wrap items-center justify-between gap-2 pt-0.5 sm:col-span-6 lg:col-span-12">
                <label className="flex items-center gap-2 text-xs font-medium text-slate-700"><input type="checkbox" checked={item.customerSupplied}
                  onChange={event => update({ customerSupplied: event.target.checked, unitPrice: null, priceEdited: true })} />客供</label>
                <button type="button" className="inline-flex items-center justify-center gap-1 rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-50 disabled:cursor-not-allowed disabled:opacity-50"
                  disabled={draft.materials.length <= 1} aria-label={`删除物料 ${index + 1}`}
                  onClick={() => setDraft({ ...draft, materials: draft.materials.filter((_, i) => i !== index) })}>删除物料</button>
              </div>
            </fieldset>;
          })}
        </section>

        <section ref={laborSectionRef} className="scroll-mt-4 space-y-3 rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
          <div className="flex items-center justify-between gap-2">
            <h3 className="text-sm font-semibold text-slate-900">加工工艺（{draft.labor.length}）</h3>
            <button type="button" className={secondary} disabled={draft.labor.length >= 100}
              onClick={() => setDraft({ ...draft, labor: [...draft.labor, { name: '', points: 1, unit: '点', rate: 0, desc: '' }] })}>+ 添加工序</button>
          </div>
          {referenceError && <p className="text-xs text-amber-800">工序联想暂不可用。{referenceError}</p>}
          <datalist id="ai-quote-process-names">
            {references?.standardProcessNames?.map(name => <option key={name} value={name} />)}
            {references?.rates.map(rate => <option key={rate.name} value={rate.name} />)}
          </datalist>
          {draft.labor.map((item, index) => {
            const update = (changes: Partial<typeof item>) => setDraft({ ...draft, labor: replaceRow(draft.labor, index, { ...item, ...changes }) });
            const isSuggested = suggestion?.targetType === 'labor' && suggestion.targetIndex === index;
            const missingPrice = isMissingLaborPrice(item);
            const rowTone = isSuggested
              ? 'border-blue-300 bg-blue-50/35 ring-1 ring-blue-200/80'
              : missingPrice
                ? 'border-amber-300/90 bg-amber-50/25'
                : 'border-slate-200 bg-slate-50/50';
            return <fieldset key={index} ref={node => { laborRowRefs.current[index] = node; }}
              className={`grid min-w-0 gap-2.5 rounded-lg border p-3 sm:grid-cols-6 lg:grid-cols-12 ${rowTone}`}>
              <legend className="px-1.5 text-xs font-semibold text-slate-700">工序 {index + 1}</legend>
              {(isSuggested || missingPrice) && (
                <div className="flex flex-wrap items-center gap-1.5 sm:col-span-6 lg:col-span-12">
                  {isSuggested && (
                    <span className="rounded-full bg-blue-100 px-2 py-0.5 text-[11px] font-medium text-blue-800">
                      已带入反方建议
                    </span>
                  )}
                  {missingPrice && (
                    <span className="rounded-full bg-amber-100 px-2 py-0.5 text-[11px] font-medium text-amber-900">
                      待填工价
                    </span>
                  )}
                </div>
              )}
              <TextField label="工序名" value={item.name} list="ai-quote-process-names" required className="sm:col-span-6 lg:col-span-5" onChange={name => {
                const reference = references?.rates.find(rate => rate.name === name);
                update({ name, ...(reference && !item.rateEdited ? { unit: reference.unit, rate: reference.rate, unitEdited: false } : {}) });
              }} />
              <NumberField label="点数" value={item.points || null} min={1} max={100000} required className="sm:col-span-2 lg:col-span-2" onChange={points => update({ points: points ?? 0 })} />
              <TextField label="工序单位" value={item.unit} max={16} required className="sm:col-span-2 lg:col-span-2" onChange={unit => update({ unit, unitEdited: true })} />
              <NumberField label="工序单价" value={item.rate} step="any" className="sm:col-span-2 lg:col-span-3" onChange={rate => update({ rate, rateEdited: true })} />
              <TextAreaField label="说明" value={item.desc} className="sm:col-span-6 lg:col-span-12"
                placeholder="工序核算依据或工艺说明…" onChange={desc => update({ desc })} />
              <div className="flex items-center justify-end pt-0.5 sm:col-span-6 lg:col-span-12">
                <button type="button" className="inline-flex items-center justify-center gap-1 rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-700 transition-colors hover:bg-slate-50"
                  aria-label={`删除工序 ${index + 1}`}
                  onClick={() => setDraft({ ...draft, labor: draft.labor.filter((_, i) => i !== index) })}>删除工序</button>
              </div>
            </fieldset>;
          })}
        </section>
      </fieldset>
    </div>

    <div className="sticky bottom-0 z-10 flex flex-wrap items-center justify-between gap-3 border-t border-slate-200 bg-white/95 px-5 py-3 backdrop-blur-sm">
      <p className="text-xs text-slate-500">
        {pendingBlockers.length > 0
          ? `尚有 ${pendingBlockers.join('、')}，保存后将更新复核稿并继续暂缓总价。`
          : confirmedQuestionCount > 0
            ? `所有疑点与单价已就绪，保存后将移除已确认的 ${confirmedQuestionCount} 项疑点、重算总价并生成新版复核工作簿。`
            : '所有疑点与单价已就绪，保存后将自动重算总价并生成新版复核工作簿。'}
      </p>
      <div className="flex flex-wrap items-center gap-2">
        {effectiveConfirmCancel ? (
          <>
            <span className="text-xs font-medium text-amber-800">放弃未保存修改？</span>
            <button type="button" className={secondary} disabled={saving} onClick={() => setConfirmCancel(false)}>继续编辑</button>
            <button type="button" disabled={saving} onClick={onClose}
              className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-red-600 px-3 py-2 text-sm font-medium text-white shadow-xs transition-colors hover:bg-red-700 disabled:cursor-not-allowed disabled:opacity-50">
              确认放弃
            </button>
          </>
        ) : (
          <button type="button" className={secondary} disabled={saving}
            onClick={() => { if (hasUnsavedChanges) { setConfirmCancel(true); } else { onClose(); } }}>
            取消修订
          </button>
        )}
        <button type="submit" className={action} disabled={saving}>{saving ? '正在重算…' : '保存修订并重算'}</button>
      </div>
    </div>
  </form>;
}

type RateDraft = Omit<ExtendedLaborRateItem, 'rate'> & { rate: number | null };

function ExtendedRatesDrawer({ userId, onClose }: { userId: string; onClose: () => void }) {
  const [rates, setRates] = useState<RateDraft[] | null>(null);
  const [baselineCount, setBaselineCount] = useState(20);
  const [search, setSearch] = useState('');
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [pending, setPending] = useState(false);
  const request = useRef<AbortController | null>(null);

  const load = useCallback(async (signal: AbortSignal) => {
    try {
      const next = await listExtendedLaborRates(userId, signal);
      if (!signal.aborted) { setRates(next.rates); setBaselineCount(next.baselineCount); }
    } catch (problem) {
      if (!signal.aborted) setError(message(problem));
    }
  }, [userId]);

  useEffect(() => {
    const controller = new AbortController();
    const initial = window.setTimeout(() => { void load(controller.signal); }, 0);
    return () => {
      window.clearTimeout(initial);
      controller.abort();
      request.current?.abort();
    };
  }, [load]);

  async function updateRates(operation: 'retry' | 'save' | 'reset') {
    if (request.current) return;
    const controller = new AbortController();
    request.current = controller;
    setPending(true);
    setError('');
    setNotice('');
    try {
      if (operation === 'retry') {
        await load(controller.signal);
        return;
      }
      const data = operation === 'reset' ? await resetExtendedLaborRates(userId, controller.signal)
        : await saveExtendedLaborRates(userId, (rates ?? []).map(({ name, unit, rate, note }) => {
          if (rate === null) throw new Error('请填写每项扩展工价的单价。');
          return { name, unit, rate, note };
        }), controller.signal);
      if (!controller.signal.aborted) {
        setRates(data.rates);
        setBaselineCount(data.baselineCount);
        setNotice(operation === 'save' ? '扩展工价已保存。' : '已恢复默认扩展工价。');
      }
    } catch (problem) {
      if (!controller.signal.aborted) setError(message(problem));
    } finally {
      request.current = null;
      if (!controller.signal.aborted) setPending(false);
    }
  }

  const keyword = search.trim().toLowerCase();
  return <div className="fixed inset-0 z-50 flex justify-end bg-slate-900/40 backdrop-blur-[1px]"
    onClick={event => { if (event.target === event.currentTarget && !pending) onClose(); }}>
    <aside role="dialog" aria-modal="true" aria-labelledby="extended-rates-title"
      className="flex h-full w-full max-w-2xl flex-col bg-white shadow-2xl"
      onKeyDown={event => { if (event.key === 'Escape' && !pending) onClose(); }}>
      <div className="flex items-center justify-between gap-2 border-b border-slate-200 px-5 py-4">
        <div>
          <h2 id="extended-rates-title" className="text-base font-semibold text-slate-900">非标扩展工价</h2>
          <p className="mt-0.5 text-xs text-slate-500">管理非标加工工序参考单价，用于 AI 拆图匹配与在线修订联想。</p>
        </div>
        <button type="button" className={secondary} disabled={pending} onClick={onClose}>关闭</button>
      </div>

      {rates === null ? (
        <div className="p-5">
          {error && <p role="alert" className="mb-3 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
          {error
            ? <button type="button" className={secondary} disabled={pending} onClick={() => { void updateRates('retry'); }}>重试读取工价</button>
            : <p role="status" className="text-sm text-slate-600">正在读取扩展工价…</p>}
        </div>
      ) : (
        <form className="flex min-h-0 flex-1 flex-col" onSubmit={event => { event.preventDefault(); void updateRates('save'); }}>
          <div className="border-b border-slate-100 bg-slate-50/70 px-5 py-3">
            {error && <p role="alert" className="mb-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
            {notice && <p role="status" className="mb-2 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-sm text-emerald-800">{notice}</p>}
            <TextField label="搜索工价" value={search} onChange={setSearch} />
          </div>
          <div className="min-h-0 flex-1 overflow-y-auto px-5 py-4">
            <fieldset disabled={pending} className="space-y-3">
              {rates.map((item, index) => {
                const update = (changes: Partial<RateDraft>) => { setRates(replaceRow(rates, index, { ...item, ...changes })); setNotice(''); };
                return <fieldset key={index} hidden={!!keyword && !`${item.name} ${item.unit} ${item.note}`.toLowerCase().includes(keyword)}
                  className="min-w-0 space-y-2.5 rounded-xl border border-slate-200 bg-slate-50/40 p-3.5 text-sm">
                  <legend className="px-1.5 text-xs font-semibold text-slate-800">
                    {item.name || '新增工序'} {item.isCustom && <span className="ml-1 rounded-full bg-blue-100 px-1.5 py-0.5 text-[11px] font-medium text-blue-800">已自定义</span>}
                  </legend>
                  <div className="grid gap-2.5 sm:grid-cols-3">
                    <TextField label="工序名称" value={item.name} max={60} required onChange={name => update({ name })} />
                    <TextField label="计价单位" value={item.unit} max={16} required onChange={unit => update({ unit })} />
                    <NumberField label="扩展单价" value={item.rate} max={10000} step={0.000001} required onChange={rate => update({ rate })} />
                  </div>
                  <div className="flex items-end gap-2">
                    <div className="min-w-0 flex-1">
                      <TextField label="说明" value={item.note} max={200} onChange={note => update({ note })} />
                    </div>
                    <button type="button" className={secondary} aria-label={`删除扩展工序 ${item.name || index + 1}`}
                      onClick={() => { setRates(rates.filter((_, i) => i !== index)); setNotice(''); }}>删除</button>
                  </div>
                </fieldset>;
              })}
              {rates.length === 0 && <p className="text-sm text-slate-500">暂无扩展工价。</p>}
            </fieldset>
          </div>
          <div className="flex flex-wrap items-center justify-between gap-2 border-t border-slate-200 bg-white px-5 py-3">
            <div className="flex flex-wrap gap-2">
              <button type="button" className={secondary} disabled={pending || rates.length >= 100} onClick={() => {
                setSearch(''); setNotice(''); setRates([...rates, { name: '', unit: '点', rate: null, note: '', isCustom: true }]);
              }}>+ 新增工序</button>
              <button type="button" className={secondary} disabled={pending} onClick={() => { void updateRates('reset'); }}>
                恢复默认 {baselineCount} 项
              </button>
            </div>
            <button type="submit" className={action} disabled={pending}>保存配置</button>
          </div>
        </form>
      )}
    </aside>
  </div>;
}

type PageProps = { userId: string; userRole?: string };

export default function AiQuotePage(props: PageProps) {
  return <QuoteWorkspace key={props.userId} {...props} />;
}

function QuoteWorkspace({ userId, userRole }: PageProps) {
  const showMetrics = userRole === 'admin' || userRole === 'engineer';
  const [files, setFiles] = useState<File[]>([]);
  const [dragging, setDragging] = useState(false);
  const [importing, setImporting] = useState(false);
  const [importNotice, setImportNotice] = useState('');
  const importRequest = useRef(false);
  const projectBatch = useRef<ProjectBatchImport>(null);
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);
  const [confirmAction, setConfirmAction] = useState<
    | { kind: 'cancel-project'; id: string; name: string }
    | { kind: 'cancel-job'; job: AiQuoteJobSummary }
    | { kind: 'delete-project'; id: string; name: string }
    | { kind: 'delete-job'; job: AiQuoteJobSummary }
    | null
  >(null);
  const [projectPreviewItem, setProjectPreviewItem] = useState<ProjectItem | null>(null);
  const fetchProjectPreviewPage = useCallback(
    (pageIndex: number, signal: AbortSignal) =>
      fetchAiQuotePageBlob(userId, projectPreviewItem?.id ?? '', pageIndex, signal),
    [userId, projectPreviewItem?.id],
  );
  const [showExtendedRates, setShowExtendedRates] = useState(false);
  const [archiveTarget, setArchiveTarget] = useState<{ jobId?: string; projectId?: string; source?: OriginalArchiveSource } | null>(null);
  const [modelKey, setModelKey] = useState<AiQuoteModelKey>('gemini');
  const [analysisDepth, setAnalysisDepth] = useState<AiQuoteDepth>(DEFAULT_AI_QUOTE_DEPTH);
  const [criticModel, setCriticModel] = useState<AiQuoteCriticModel>(DEFAULT_AI_QUOTE_CRITIC_MODEL);
  const [reasoningEffort, setReasoningEffort] = useState<AiQuoteReasoningEffort>(DEFAULT_AI_QUOTE_REASONING_EFFORT);
  const [error, setError] = useState('');
  const [pending, setPending] = useState(false);
  const [jobs, setJobs] = useState<AiQuoteJobSummary[] | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [details, setDetails] = useState<Record<string, AiQuoteJobDetail>>({});
  const [historyError, setHistoryError] = useState('');
  const [detailError, setDetailError] = useState<{ id: string; message: string; source: 'read' | 'action' } | null>(null);
  const [busyAction, setBusyAction] = useState<{ id: string; type: 'cancel' | 'delete' | 'download' } | null>(null);
  const [currentTime, setCurrentTime] = useState(() => Date.now());
  const submitRequest = useRef<AbortController | null>(null);
  const quoteForm = useRef<HTMLFormElement>(null);
  const historyRequest = useRef<AbortController | null>(null);
  const detailRequest = useRef<AbortController | null>(null);
  const actionRequest = useRef<AbortController | null>(null);

  const [batch, setBatch] = useState(false);
  const [historyFilter, setHistoryFilter] = useState('all');
  const [projects, setProjects] = useState<QuoteProjectHistory[]>([]);
  const [projectId, setProjectId] = useState<string | null>(null);
  const [project, setProject] = useState<QuoteProject | null>(null);
  const [projectError, setProjectError] = useState('');
  const [projectBusy, setProjectBusy] = useState(false);
  const projectActionRequest = useRef<AbortController | null>(null);
  const activeProject = project?.id === projectId ? project : null;

  const applyProject = useCallback((value: QuoteProject) => {
    setProject(value);
    setProjects(rows => [value, ...rows.filter(row => row.id !== value.id)]
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt)));
  }, []);
  const refreshProjects = useCallback(async (signal?: AbortSignal) => {
    try {
      const list = await listQuoteProjects(userId, signal);
      if (!signal?.aborted) setProjects(list);
    } catch (problem) {
      if (!signal?.aborted) setProjectError(message(problem));
    }
  }, [userId]);
  const readProject = useCallback(async (id: string, signal?: AbortSignal) => {
    try {
      const value = await quoteProjectAction(userId, id, 'get-project', {}, signal);
      if (!signal?.aborted) applyProject(value);
    } catch (problem) {
      if (!signal?.aborted) setProjectError(message(problem));
    }
  }, [applyProject, userId]);

  const watchProject = !projectBusy && (!activeProject || isActiveProject(activeProject));
  const watchHistory = projects.some(isActiveProject);
  useEffect(() => {
    const controller = new AbortController();
    const initial = window.setTimeout(() => { void refreshProjects(controller.signal); }, 0);
    const timer = watchHistory ? window.setInterval(() => void refreshProjects(controller.signal), 2500) : undefined;
    return () => { controller.abort(); window.clearTimeout(initial); window.clearInterval(timer); };
  }, [refreshProjects, watchHistory]);
  useEffect(() => {
    if (!projectId || !watchProject) return;
    const controller = new AbortController();
    const initial = window.setTimeout(() => { void readProject(projectId, controller.signal); }, 0);
    const timer = window.setInterval(() => void readProject(projectId, controller.signal), 2000);
    return () => { controller.abort(); window.clearTimeout(initial); window.clearInterval(timer); };
  }, [projectId, readProject, watchProject]);
  useEffect(() => () => projectActionRequest.current?.abort(), []);

  function openProject(id: string) {
    setProjectError('');
    setSelectedId(null);
    setProjectId(id);
    if (id === projectId && !projectActionRequest.current) void readProject(id);
  }

  async function mutateProject(work: (signal: AbortSignal) => Promise<void>) {
    if (projectActionRequest.current) return;
    const controller = new AbortController();
    projectActionRequest.current = controller;
    setProjectBusy(true);
    setProjectError('');
    try { await work(controller.signal); }
    catch (problem) { if (!controller.signal.aborted) setProjectError(message(problem)); }
    finally {
      projectActionRequest.current = null;
      if (!controller.signal.aborted) setProjectBusy(false);
    }
  }

  function performProject(action: Parameters<typeof quoteProjectAction>[2], params?: Partial<ProjectRevision> & { jobId?: string }) {
    if (!activeProject) return;
    void mutateProject(async signal => {
      const result = await quoteProjectAction(userId, activeProject.id, action, params, signal).catch(async problem => {
        if (problem?.status === 409 && !signal.aborted) await readProject(activeProject.id);
        throw problem;
      });
      if (!signal.aborted) applyProject(result);
    });
  }

  const currentDetail = !projectId && selectedId ? details[selectedId] : null;
  const summary = projectId ? undefined : jobs?.find(job => job.id === selectedId);
  const selected = currentDetail && (!summary || currentDetail.updatedAt > summary.updatedAt) ? currentDetail : summary;
  const summaryStatus = summary?.status;
  const watching = !!(jobs?.some(isActiveAiQuoteJob) || selected && isActiveAiQuoteJob(selected));

  const refreshHistory = useCallback(async (selectActive = false) => {
    if (historyRequest.current) return;
    const controller = new AbortController();
    historyRequest.current = controller;
    try {
      const next = await listAiQuoteJobs(userId, controller.signal);
      if (controller.signal.aborted) return;
      setJobs(next);
      setHistoryError('');
      if (selectActive) {
        setCurrentTime(Date.now());
        setSelectedId(id => id ?? next.find(isActiveAiQuoteJob)?.id ?? null);
      }
    } catch (problem) {
      if (!controller.signal.aborted) setHistoryError(message(problem));
    } finally {
      if (historyRequest.current === controller) historyRequest.current = null;
    }
  }, [userId]);

  const loadDetail = useCallback(async (id: string) => {
    if (detailRequest.current) return;
    const controller = new AbortController();
    detailRequest.current = controller;
    try {
      const job = await getAiQuoteJob(userId, id, controller.signal);
      if (controller.signal.aborted) return;
      setDetails(previous => ({ ...previous, [id]: job }));
      setDetailError(previous => previous?.id === id && previous.source === 'read' ? null : previous);
    } catch (problem) {
      if (!controller.signal.aborted) setDetailError({ id, message: message(problem), source: 'read' });
    } finally {
      if (detailRequest.current === controller) detailRequest.current = null;
    }
  }, [userId]);

  useEffect(() => {
    const initial = window.setTimeout(() => { void refreshHistory(true); }, 0);
    return () => {
      window.clearTimeout(initial);
      historyRequest.current?.abort();
      historyRequest.current = null;
      submitRequest.current?.abort();
      actionRequest.current?.abort();
    };
  }, [refreshHistory]);

  useEffect(() => {
    if (!selectedId) return;
    const initial = window.setTimeout(() => { void loadDetail(selectedId); }, 0);
    return () => {
      window.clearTimeout(initial);
      detailRequest.current?.abort();
      detailRequest.current = null;
    };
  }, [loadDetail, selectedId, summaryStatus]);

  useEffect(() => {
    if (!watching) return;
    const poll = window.setInterval(() => {
      void refreshHistory();
      if (selectedId) void loadDetail(selectedId);
    }, 2000);
    const clock = window.setInterval(() => setCurrentTime(Date.now()), 1000);
    return () => { window.clearInterval(poll); window.clearInterval(clock); };
  }, [loadDetail, refreshHistory, selectedId, watching]);

  function updateJob(job: AiQuoteJobDetail) {
    setDetails(previous => ({ ...previous, [job.id]: job }));
    setJobs(previous => {
      const list = previous ?? [];
      return list.some(item => item.id === job.id)
        ? list.map(item => item.id === job.id ? job : item)
        : [job, ...list];
    });
  }

  function reloadHistory() {
    historyRequest.current?.abort();
    historyRequest.current = null;
    void refreshHistory();
  }

  async function runAction(job: AiQuoteJobSummary, type: 'cancel' | 'delete' | 'download') {
    if (actionRequest.current) return;
    const controller = new AbortController();
    actionRequest.current = controller;
    setBusyAction({ id: job.id, type });
    setDetailError(null);
    try {
      if (type === 'download') {
        await downloadAiQuoteWorkbook(userId, job, controller.signal);
      } else if (type === 'cancel') {
        const cancelled = await cancelAiQuoteJob(userId, job.id, controller.signal);
        if (controller.signal.aborted) return;
        detailRequest.current?.abort();
        detailRequest.current = null;
        updateJob(cancelled);
        reloadHistory();
      } else {
        await deleteAiQuoteJob(userId, job.id, controller.signal);
        if (controller.signal.aborted) return;
        setJobs(previous => previous?.filter(item => item.id !== job.id) ?? null);
        setSelectedId(id => id === job.id ? null : id);
        reloadHistory();
      }
    } catch (problem) {
      if (!controller.signal.aborted) {
        if (type === 'delete') setHistoryError(message(problem));
        else setDetailError({ id: job.id, message: message(problem), source: 'action' });
      }
    } finally {
      actionRequest.current = null;
      if (!controller.signal.aborted) setBusyAction(null);
    }
  }

  async function importSources(
    read: () => Pick<DroppedEntries, 'files' | 'hasDirectory'> | Promise<DroppedEntries>,
    manual = false,
  ) {
    if (importRequest.current) return;
    importRequest.current = true;
    setImporting(true);
    setError('');
    setImportNotice('');
    try {
      const source = read();
      const selected = source instanceof Promise ? await source : source;
      if (!selected.files.length && !selected.hasDirectory && !manual) return;
      const next = [...files, ...selected.files];
      const projectReason = manual ? null : detectProjectImportIntent(selected.files, selected, files);
      if (manual || projectReason) {
        const bundle = await importAiQuoteSources(next, selected);
        if (!projectBatch.current) return;
        projectBatch.current.add(bundle, manual ? '已转为项目批量模式。' : '已自动切换为项目批量模式。');
        setFiles([]);
        setBatch(true);
        return;
      }
      const drawings = selected.files.filter(isAiQuoteDrawing);
      const nextDrawings = [...files, ...drawings];
      if (!drawings.length) throw new Error('请选择非空的 PDF、JPG 或 PNG 图纸。');
      const empty = drawings.find(file => !file.size);
      if (empty) throw new Error('图纸「' + empty.name + '」是空文件，请重新选择。');
      const oversized = drawings.find(file => file.size > MAX_DRAWING_BYTES);
      if (oversized) throw new Error('图纸「' + oversized.name + '」超过单张图纸 20 MB 上限。');
      const skipped = selected.files.length - drawings.length;
      if (skipped) setImportNotice('已导入 ' + drawings.length + ' 份图纸，跳过 ' + skipped + ' 个非图纸或隐藏文件。');
      setFiles(nextDrawings);
    } catch (problem) {
      setError(message(problem));
    } finally {
      importRequest.current = false;
      setImporting(false);
    }
  }

  async function submit(formElement: HTMLFormElement, effort: AiQuoteReasoningEffort) {
    if (!files.length || submitRequest.current || importRequest.current) return;
    const form = new FormData(formElement);
    form.set('modelKey', modelKey);
    form.set('reasoningEffort', effort);
    form.set('analysisDepth', analysisDepth);
    form.set('criticModelKey', analysisDepth === 'deep' ? criticModel : DEFAULT_AI_QUOTE_CRITIC_MODEL);
    files.forEach(file => form.append('drawings', file));
    const controller = new AbortController();
    submitRequest.current = controller;
    setPending(true);
    setError('');
    try {
      const job = await submitAiQuoteJob(userId, form, controller.signal);
      if (controller.signal.aborted) return;
      setCurrentTime(Date.now());
      updateJob(job);
      setProjectId(null);
      setSelectedId(job.id);
      reloadHistory();
    } catch (problem) {
      if (!controller.signal.aborted) setError(message(problem));
    } finally {
      submitRequest.current = null;
      if (!controller.signal.aborted) setPending(false);
    }
  }

  function retry(effort: AiQuoteReasoningEffort) {
    const form = quoteForm.current;
    if (!form || !form.reportValidity()) return;
    setReasoningEffort(effort);
    void submit(form, effort);
  }

  const canReduceReasoningEffort = [reasoningEffort, selected?.reasoningEffort]
    .some(effort => effort === 'high' || effort === 'xhigh' || effort === 'max');
  const effectiveSidebarCollapsed = sidebarCollapsed && Boolean(selectedId || projectId);
  const missingRequirements = [
    !files.length ? '上传至少 1 份图纸' : null,
  ].filter(Boolean) as string[];

  return <div className="h-full overflow-y-auto bg-slate-50/70 lg:overflow-hidden">
    <div className={`grid min-h-full lg:h-full ${
      effectiveSidebarCollapsed
        ? 'lg:grid-cols-1'
        : 'lg:grid-cols-[360px_minmax(0,1fr)] xl:grid-cols-[400px_minmax(0,1fr)]'
    }`}>
      <div className={`min-w-0 border-b border-slate-200 bg-white lg:h-full lg:overflow-y-auto lg:border-r lg:border-b-0 ${
        effectiveSidebarCollapsed ? 'lg:hidden' : ''
      }`}>
        <div className="space-y-2 border-b border-slate-200 p-4 sm:px-5">
          <div className="grid grid-cols-2 gap-1 rounded-xl bg-slate-100/80 p-1" role="group" aria-label="拆图方式">
            {[
              { label: '单品拆图', value: false },
              { label: '项目批量', value: true },
            ].map(choice => <button key={choice.label} type="button" aria-pressed={batch === choice.value}
              disabled={importing} onClick={() => setBatch(choice.value)}
              className={'rounded-lg px-2 py-2.5 text-sm font-semibold transition-colors disabled:opacity-60 ' +
                (batch === choice.value ? 'bg-blue-600 text-white shadow-xs' : 'text-slate-600 hover:bg-slate-100')}>
              {choice.label}
            </button>)}
          </div>
          <p className="text-xs leading-5 text-slate-500">
            {batch ? '最多 30 张子图 · 支持文件夹 / ZIP / RAR / 7z' : '同一产品最多 5 份 · 合计不超过 20 MB'}
          </p>
        </div>
        <div hidden={!batch}><ProjectBatchPanel ref={projectBatch} userId={userId} onStarted={next => {
          openProject(next.id); applyProject(next);
        }} /></div>
        <form hidden={batch} ref={quoteForm} className="p-4 sm:p-5" onSubmit={event => {
          event.preventDefault();
          void submit(event.currentTarget, reasoningEffort);
        }}>
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h2 className="text-base font-semibold text-slate-900">产品资料</h2>
            <div className="flex flex-wrap items-center gap-2">
              <button type="button" className={secondary} onClick={() => setArchiveTarget({})}>原件追溯</button>
              <button type="button" className={secondary} onClick={() => setShowExtendedRates(true)}>非标扩展工价</button>
            </div>
          </div>
          <p className="mt-1 text-xs leading-5 text-slate-500">每次分析一个产品，可合并同一产品的图纸、照片和询价截图。</p>
          <fieldset disabled={importing} className="mt-4 min-w-0 space-y-3.5">
            <div role="group" aria-label="单品图纸拖放区"
              className={`space-y-2 rounded-xl border border-dashed p-4 text-center transition-colors ${
                dragging
                  ? 'border-blue-500 bg-blue-50 ring-2 ring-blue-100'
                  : 'border-blue-300 bg-blue-50/40 hover:bg-blue-50/80'
              }`}
              onDragEnter={e => { e.preventDefault(); if (!importing) setDragging(true); }}
              onDragOver={e => { e.preventDefault(); if (!importing) setDragging(true); }}
              onDragLeave={e => { if (!e.currentTarget.contains(e.relatedTarget as Node | null)) setDragging(false); }}
              onDrop={e => {
                e.preventDefault();
                setDragging(false);
                void importSources(() => extractDroppedEntries(e.dataTransfer));
              }}
            >
              <UploadCloud className="mx-auto text-blue-600" size={24} />
              <p className="text-sm font-medium text-blue-700">拖入图纸、文件夹或 ZIP / RAR / 7z</p>
              <div className="flex flex-wrap justify-center gap-2">
                <label className={secondary + ' cursor-pointer focus-within:ring-2 focus-within:ring-blue-500'}>
                  选择图纸或压缩包
                  <input type="file" multiple aria-label="上传图纸" accept={AI_QUOTE_ACCEPT} className="sr-only"
                    onChange={event => {
                      const files = Array.from(event.currentTarget.files ?? []);
                      event.currentTarget.value = '';
                      void importSources(() => ({ files, hasDirectory: false }));
                    }} />
                </label>
                <label className={secondary + ' cursor-pointer focus-within:ring-2 focus-within:ring-blue-500'}>
                  选择文件夹
                  <input type="file" multiple {...{ webkitdirectory: '' }} aria-label="上传图纸文件夹" className="sr-only"
                    onChange={event => {
                      const files = Array.from(event.currentTarget.files ?? []);
                      event.currentTarget.value = '';
                      if (files.length) void importSources(() => ({ files, hasDirectory: true }));
                    }} />
                </label>
              </div>
              <p className="text-xs leading-5 text-slate-500">图纸格式为 PDF、JPG、PNG · 单品合计最多 6 页</p>
            </div>

            {files.length > 0 && (
              <ul className="space-y-1.5">
                {files.map((file, i) => (
                  <li key={`${file.name}-${i}`} className="flex items-center gap-2 rounded-lg border border-slate-200/80 bg-slate-50 px-2.5 py-1.5 text-xs">
                    <FileText size={14} className="shrink-0 text-blue-600" />
                    <span className="min-w-0 flex-1 truncate font-medium text-slate-800" title={file.name}>{file.name}</span>
                    <span className="shrink-0 tabular-nums text-slate-400">{formatFileSize(file.size)}</span>
                    <button type="button" aria-label={`移除 ${file.name}`} className="rounded p-0.5 text-slate-400 hover:bg-red-50 hover:text-red-600"
                      onClick={() => { setError(''); setImportNotice(''); setFiles(files.filter((_, index) => i !== index)); }}>
                      <X size={15} />
                    </button>
                  </li>
                ))}
              </ul>
            )}
            {files.length >= 2 && <button type="button" className="text-xs font-medium text-blue-700 hover:underline"
              onClick={() => void importSources(() => ({ files: [], hasDirectory: false }), true)}>
              按多款产品转为项目批量
            </button>}

            <label className="block text-xs font-medium text-slate-700">补充说明（可选）
              <textarea name="notes" rows={3} maxLength={2000} className={field} placeholder="例如：A 端连接器由客户提供，B 端只压接不插壳，随线包装。" />
            </label>

            <div className="grid gap-3 sm:grid-cols-2">
              <label className="block text-xs font-medium text-slate-700">订单数量（件）
                <input name="quantity" className={field} type="number" min={1} max={1000000} required defaultValue={100} />
              </label>
              <label className="block text-xs font-medium text-slate-700">报价模式
                <select name="mode" className={field}>
                  <option value="estimate">{modeLabels.estimate}</option>
                  <option value="bom">{modeLabels.bom}</option>
                </select>
              </label>
            </div>

            <div className="grid gap-3 sm:grid-cols-2">
              <label className="block text-xs font-medium text-slate-700">分析模型
                <select name="modelKey" className={field} value={modelKey}
                  onChange={e => {
                    const value = e.target.value;
                    if (value === 'gemini' || value === 'gpt') setModelKey(value);
                  }}>
                  {Object.entries(AI_QUOTE_MODEL_LABELS).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
                </select>
              </label>
              <label className="block text-xs font-medium text-slate-700">推理强度
                <select name="reasoningEffort" className={field} value={reasoningEffort}
                  onChange={e => {
                    const value = e.target.value;
                    if (isAiQuoteReasoningEffort(value)) setReasoningEffort(value);
                  }}>
                  {Object.entries(AI_QUOTE_REASONING_EFFORT_LABELS).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
                </select>
              </label>
            </div>

            <div className="grid gap-3 sm:grid-cols-2">
              <label className="block text-xs font-medium text-slate-700">分析深度
                <select name="analysisDepth" className={field} value={analysisDepth} onChange={e => {
                  if (isAiQuoteDepth(e.target.value)) setAnalysisDepth(e.target.value);
                }}>
                  {Object.entries(AI_QUOTE_DEPTH_LABELS).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
                </select>
              </label>
              {analysisDepth === 'deep' && <label className="block text-xs font-medium text-slate-700">反方复核模型
                <select name="criticModelKey" className={field} value={criticModel} onChange={e => {
                  if (isAiQuoteCriticModel(e.target.value)) setCriticModel(e.target.value);
                }}>
                  {Object.entries(AI_QUOTE_CRITIC_MODEL_LABELS).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
                </select>
              </label>}
            </div>
            <p className="text-[11px] leading-5 text-slate-500">
              {analysisDepth === 'deep' ? '深度复核会补充行情核查与二次复核，耗时相对较长。' : '标准快速适合快速生成初稿。'}请确认上传资料允许用于 AI 分析，避免重复提交。
            </p>
            <div className="space-y-1.5">
              <button type="submit" disabled={!files.length || pending} className={`${action} w-full py-2.5`}>
                <ScanLine size={16} />{pending ? '正在上传并解析图纸…' : '开始拆图报价'}
              </button>
              {!pending && missingRequirements.length > 0 && (
                <p className="text-center text-[11px] text-slate-500">
                  请先完成：{missingRequirements.join(' · ')}
                </p>
              )}
            </div>
          </fieldset>
          {importing && <p role="status" className="mt-3 text-sm text-blue-700">正在解析文件夹与压缩包…</p>}
          {importNotice && <p role="status" className="mt-3 text-sm text-blue-700">{importNotice}</p>}
          {error && <p role="alert" className="mt-3 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">{error}</p>}
        </form>

        <section aria-labelledby="ai-quote-history" className="border-t border-slate-200 p-4 sm:p-5">
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <h2 id="ai-quote-history" className="text-sm font-semibold text-slate-900">历史拆图记录</h2>
              {jobs && jobs.length > 0 && (
                <span className="rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium tabular-nums text-slate-600">{jobs.length}</span>
              )}
            </div>
            <button type="button" aria-label="刷新历史记录" className="rounded-md p-1.5 text-slate-500 transition-colors hover:bg-slate-100 hover:text-slate-800"
              onClick={() => { void refreshProjects(); void refreshHistory(jobs === null); if (selectedId) void loadDetail(selectedId); }}>
              <RefreshCw size={15} />
            </button>
          </div>
          <label className="mt-2 block text-xs">历史类型<select className={field} value={historyFilter}
            onChange={event => setHistoryFilter(event.target.value)}>
            <option value="all">全部</option><option value="projects">项目</option><option value="single">单品</option>
          </select></label>
          {historyFilter !== 'single' && projects.length > 0 && <ul className="mt-2 space-y-2">
            {projects.map(row => <li key={row.id} className="rounded-lg border border-slate-200 bg-white p-2">
              <div className="flex items-start gap-2">
                <button type="button" className="min-w-0 flex-1 text-left text-sm" disabled={projectBusy}
                  aria-pressed={projectId === row.id} onClick={() => openProject(row.id)}>
                  <span className="block truncate font-medium">{row.name}</span>
                  <span className="block text-xs text-slate-600">项目 · {row.itemCount} 图 · {row.completedCount}/{row.itemCount} 完成 · {PROJECT_STATUS_LABELS[row.status]}</span>
                  <span className="block text-xs text-slate-500">{row.quantityMode === 'set' ? row.setQuantity + ' 套' : '独立数量'} · {row.modelLabel}
                    {' · ' + (row.startedAt ? Math.max(0, Math.round((Date.parse(row.finishedAt ?? row.updatedAt) - Date.parse(row.startedAt)) / 1000)) + ' 秒' : '—')}
                    {' · 修订 ' + row.revisionCount}</span>
                </button>
                {!isActiveProject(row) && <button type="button" className={secondary} disabled={projectBusy}
                  aria-label={'删除项目 ' + row.name} onClick={() => setConfirmAction({ kind: 'delete-project', id: row.id, name: row.name })}>删除</button>}
              </div>
            </li>)}
          </ul>}
          {historyFilter !== 'projects' && historyError && (
            <div className="mt-2 flex items-start justify-between gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              <p role="alert" className="min-w-0 flex-1 leading-5">{historyError}</p>
              <button type="button"
                className="shrink-0 rounded border border-red-200 bg-white px-2 py-0.5 font-medium text-red-700 transition-colors hover:bg-red-100/60"
                onClick={() => { void refreshHistory(jobs === null); }}>重试</button>
            </div>
          )}
          {historyFilter !== 'projects' && !jobs && !historyError && <p role="status" className="mt-2 text-xs text-slate-500">正在读取历史记录…</p>}
          {historyFilter !== 'projects' && jobs?.length === 0 && projects.length === 0 && <p className="mt-2 text-xs text-slate-500">暂无拆图记录</p>}
          <ul className="mt-2.5 space-y-2">
            {historyFilter !== 'projects' && jobs?.map(job => {
              const isSelected = job.id === selectedId;
              return <li key={job.id}
                className={`rounded-xl border transition-colors ${
                  isSelected
                    ? 'border-blue-400 bg-blue-50/70 ring-1 ring-blue-200/70'
                    : 'border-slate-200 bg-white hover:border-slate-300 hover:bg-slate-50/60'
                }`}>
                <div className="flex items-center">
                  <button type="button" aria-pressed={isSelected}
                    onClick={() => { setProjectId(null); setProjectError(''); setSelectedId(job.id); setConfirmAction(null); setCurrentTime(Date.now()); }}
                    className="min-w-0 flex-1 rounded-xl p-3 text-left">
                    <span className="flex items-start justify-between gap-2">
                      <span className="truncate text-sm font-medium text-slate-900" title={job.title}>{job.title}</span>
                      <Status job={job} />
                    </span>
                    <span className="mt-1 block truncate text-xs text-slate-600">{job.modelLabel} · {job.quantity} 件 · {modeLabels[job.mode]}</span>
                    <span className="mt-1 flex items-center gap-2 text-xs tabular-nums text-slate-500">
                      <span>{dateFormat.format(new Date(job.createdAt))} · {elapsed(job, currentTime)}</span>
                      {(job.revisionCount ?? 0) > 0 && (
                        <span className="rounded bg-blue-100/80 px-1.5 py-0.2 text-[11px] text-blue-800">修订 {job.revisionCount}</span>
                      )}
                    </span>
                  </button>
                  {!isActiveAiQuoteJob(job) && (
                    <button type="button" aria-label={`删除 ${job.title}`} disabled={busyAction !== null}
                      className="mr-2 rounded-md p-2 text-slate-400 transition-colors hover:bg-red-50 hover:text-red-700 disabled:opacity-50"
                      onClick={() => setConfirmAction({ kind: 'delete-job', job })}>
                      <Trash2 size={15} />
                    </button>
                  )}
                </div>
              </li>;
            })}
          </ul>
        </section>
      </div>

      <section aria-label="拆图结果" className="flex min-w-0 flex-col bg-slate-50/70 lg:h-full lg:overflow-hidden">
        {projectError && <div className="flex gap-2 border-b bg-red-50 p-3 text-sm text-red-700">
          <p role="alert">{projectError}</p>
          {projectId && <button type="button" className={secondary} onClick={() => openProject(projectId)}>刷新项目</button>}
        </div>}
        {activeProject && <ProjectReview key={activeProject.id} project={activeProject} busy={projectBusy}
          runSummary={showMetrics && !isActiveProject(activeProject) && activeProject.status !== 'draft' &&
            <RunCostSummaryBar userId={userId} metrics={activeProject.runMetrics} canEditPricing={userRole === 'admin'}
              onPricingSaved={() => void readProject(activeProject.id)} />}
          wide={effectiveSidebarCollapsed} toggleWide={() => setSidebarCollapsed(value => !value)}
          onCancel={() => setConfirmAction({ kind: 'cancel-project', id: activeProject.id, name: activeProject.name })} onStart={() => performProject('start-project')}
          onRetry={jobId => performProject(jobId ? 'retry-project-item' : 'retry-project-failed', { jobId })}
          onRebuild={() => performProject('rebuild-project-workbook')}
          onRevise={payload => performProject('revise-project-prices', payload)}
          onRemove={jobId => performProject('remove-project-item', { jobId })}
          onViewItemPages={item => setProjectPreviewItem(item)}
          onDownload={() => void mutateProject(signal => downloadQuoteProject(userId, activeProject, signal))}
          renderItem={item => item.result && <Review key={item.id} job={{ ...item, status: 'completed', stage: 'completed' }}
            runSummary={showMetrics && <RunCostSummaryBar userId={userId} metrics={item.runMetrics} />}
            onOpenArchives={() => setArchiveTarget({ jobId: item.id, source: 'ai_quote' })}
            result={item.result} currentTime={currentTime} userId={userId} sidebarCollapsed={effectiveSidebarCollapsed}
            onToggleSidebar={() => setSidebarCollapsed(value => !value)} onSetSidebarCollapsed={setSidebarCollapsed}
            downloading={projectBusy} allowRevision={!isActiveProject(activeProject)} quantityLocked={activeProject.quantityMode === 'set'}
            onDownload={() => void mutateProject(signal => downloadAiQuoteWorkbook(userId, { ...item, status: 'completed', stage: 'completed' }, signal))}
            onRevised={() => { void readProject(activeProject.id); }} />} />}
        {!projectId && detailError && detailError.id === selectedId && (
          <div className="flex flex-wrap items-center gap-3 border-b border-red-200 bg-red-50 px-5 py-3 text-sm">
            <p role="alert" className="text-red-700">{detailError.message}</p>
            {selectedId && detailError.source === 'read' && (
              <button type="button" className="font-medium text-blue-700 hover:underline"
                onClick={() => { void loadDetail(selectedId); }}>重试读取任务</button>
            )}
          </div>
        )}
        {selected && isActiveAiQuoteJob(selected) && (
          <Progress job={selected} currentTime={currentTime}
            cancelling={busyAction?.id === selected.id && busyAction.type === 'cancel'}
            onCancel={() => setConfirmAction({ kind: 'cancel-job', job: selected })} />
        )}
        {selected?.status === 'completed' && currentDetail?.result && (
          <Review key={selected.id} job={selected} result={currentDetail.result} currentTime={currentTime} userId={userId}
            onOpenArchives={() => setArchiveTarget({ jobId: selected.id, source: 'ai_quote' })}
            runSummary={showMetrics && <RunCostSummaryBar userId={userId} metrics={currentDetail.runMetrics}
              canEditPricing={userRole === 'admin'} onPricingSaved={() => void loadDetail(selected.id)} />}
            sidebarCollapsed={effectiveSidebarCollapsed}
            onToggleSidebar={() => setSidebarCollapsed(prev => !prev)}
            onSetSidebarCollapsed={setSidebarCollapsed}
            onRevised={next => {
              detailRequest.current?.abort();
              detailRequest.current = null;
              updateJob(next);
              reloadHistory();
            }}
            downloading={busyAction?.id === selected.id && busyAction.type === 'download'}
            onDownload={() => { void runAction(selected, 'download'); }} />
        )}
        {(selected?.status === 'failed' || selected?.status === 'cancelled') && (
          <div className="flex-1 overflow-y-auto p-5 sm:p-6">
            <div className="mx-auto max-w-3xl space-y-4 rounded-xl border border-slate-200 bg-white p-5 shadow-xs sm:p-6">
              <div className="flex flex-wrap items-start justify-between gap-2">
                <JobHeading job={selected} currentTime={currentTime} />
                {effectiveSidebarCollapsed && (
                  <button type="button" className={secondary} onClick={() => setSidebarCollapsed(false)}>
                    <PanelLeftOpen size={15} />展开资料栏
                  </button>
                )}
              </div>
              <p className="rounded-lg border border-slate-200 bg-slate-50 p-3.5 text-sm text-slate-700">{selected.status === 'cancelled'
                ? '任务已取消。'
                : currentDetail?.error || '报价任务未能完成。'}</p>
              {selected.status === 'failed' && selected.failedStage && Object.hasOwn(AI_QUOTE_JOB_STAGE_LABELS, selected.failedStage) && (
                <p className="text-sm text-slate-700">失败阶段：{AI_QUOTE_JOB_STAGE_LABELS[selected.failedStage]}</p>
              )}
              {selected.status === 'failed' && files.length > 0 && !pending && (
                <div className="flex flex-wrap gap-2">
                  <button type="button" className={secondary} onClick={() => retry(reasoningEffort)}>立即重试</button>
                  {canReduceReasoningEffort && (
                    <button type="button" className={secondary} onClick={() => retry('medium')}>降为中等推理重试</button>
                  )}
                </div>
              )}
              <p className="text-sm text-slate-600">可在左侧调整参数或补充说明后重新提交。</p>
            </div>
          </div>
        )}
        {selected?.status === 'completed' && !currentDetail?.result && detailError?.id !== selectedId && (
          <div className="flex flex-1 items-center justify-center p-6">
            <p role="status" className="inline-flex items-center gap-2 text-sm text-slate-500">
              <LoaderCircle size={16} className="animate-spin text-blue-600" />正在读取复核稿…
            </p>
          </div>
        )}
        {!projectId && !selectedId && (
          <div className="flex min-h-72 flex-1 flex-col items-center justify-center p-6">
            <div className="w-full max-w-xl rounded-2xl border border-slate-200/90 bg-white p-6 text-center shadow-xs sm:p-8">
              <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl border border-blue-100 bg-blue-50/70 text-blue-600">
                <FileSpreadsheet size={28} />
              </div>
              <h2 className="mt-4 text-base font-semibold text-slate-900">
                {files.length ? '等待提交拆图分析' : '等待上传产品图纸'}
              </h2>
              <p className="mx-auto mt-1.5 max-w-md text-sm text-slate-500">
                提交产品图纸，或从左侧历史记录查看进度与复核稿。
              </p>

              <ol className="mt-6 grid gap-3 text-left sm:grid-cols-3">
                {[
                  { step: '01', title: '上传图纸资料', desc: '合并同一产品的 PDF 图纸、实物照片或询价截图。' },
                  { step: '02', title: 'AI 拆解与匹配', desc: '提取 BOM、加工工艺与工程疑点，自动匹配采购价。' },
                  { step: '03', title: '修订核价导出', desc: '在线补齐待核价与确认疑点，一键下载复核 Excel。' },
                ].map(item => (
                  <li key={item.step} className="rounded-xl border border-slate-200/80 bg-slate-50/60 p-3.5">
                    <span className="inline-flex rounded-md bg-blue-100/80 px-1.5 py-0.5 text-[11px] font-semibold tabular-nums text-blue-800">
                      {item.step}
                    </span>
                    <div className="mt-2 text-xs font-semibold text-slate-900">{item.title}</div>
                    <p className="mt-1 text-[11px] leading-5 text-slate-500">{item.desc}</p>
                  </li>
                ))}
              </ol>

              <div className="mt-5 flex flex-wrap items-center justify-center gap-2 text-[11px] text-slate-500">
                <span className="rounded-full bg-slate-100 px-2.5 py-1">支持 PDF / JPG / PNG</span>
                <span className="rounded-full bg-slate-100 px-2.5 py-1">云端后台运行，可切换页面</span>
                <span className="rounded-full bg-slate-100 px-2.5 py-1">支持在线修订与重算</span>
              </div>
            </div>
          </div>
        )}
      </section>
    </div>
    {showExtendedRates && <ExtendedRatesDrawer userId={userId} onClose={() => setShowExtendedRates(false)} />}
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
    {confirmAction?.kind === 'cancel-project' && (
      <ConfirmToast
        title="确认取消项目"
        message={`取消项目“${confirmAction.name}”？正在排队与解析的子图将被中断，已完成结果会保留，后续可重试失败或已取消项。`}
        confirmLabel="确认取消"
        cancelLabel="暂不取消"
        onConfirm={() => {
          const { id } = confirmAction;
          setConfirmAction(null);
          if (projectId === id) performProject('cancel-project');
        }}
        onCancel={() => setConfirmAction(null)}
      />
    )}
    {confirmAction?.kind === 'cancel-job' && (
      <ConfirmToast
        title="确认取消任务"
        message={`停止等待并取消任务“${confirmAction.job.title}”？取消后将放弃本次解析结果。`}
        confirmLabel="确认取消"
        cancelLabel="继续等待"
        onConfirm={() => {
          const { job } = confirmAction;
          setConfirmAction(null);
          void runAction(job, 'cancel');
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
          const { id } = confirmAction;
          setConfirmAction(null);
          void mutateProject(async signal => {
            await deleteQuoteProject(userId, id, signal);
            if (signal.aborted) return;
            setProjects(list => list.filter(item => item.id !== id));
            setProjectId(current => current === id ? null : current);
          });
        }}
        onCancel={() => setConfirmAction(null)}
      />
    )}
    {confirmAction?.kind === 'delete-job' && (
      <DeleteConfirmToast
        title="确认删除记录"
        message={`确认删除拆图记录“${confirmAction.job.title}”？此操作不可撤销。`}
        confirmLabel="确认删除"
        onConfirm={() => {
          const { job } = confirmAction;
          setConfirmAction(null);
          void runAction(job, 'delete');
        }}
        onCancel={() => setConfirmAction(null)}
      />
    )}
    {projectPreviewItem && (
      <DrawingPagePreviewModal
        key={projectPreviewItem.id}
        title={`${projectPreviewItem.partNo} · ${projectPreviewItem.title}`}
        pageCount={projectPreviewItem.pageCount}
        fileNames={projectPreviewItem.fileNames}
        fetchPage={fetchProjectPreviewPage}
        onClose={() => setProjectPreviewItem(null)}
      />
    )}
  </div>;
}
