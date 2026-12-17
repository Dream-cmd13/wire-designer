import { Fragment, useCallback, useEffect, useRef, useState, type FormEvent } from 'react';
import {
  AlertTriangle,
  ArrowDown,
  ArrowUp,
  Check,
  ChevronDown,
  ChevronRight,
  Copy,
  Download,
  FileSpreadsheet,
  FolderOpen,
  Layers,
  LoaderCircle,
  PanelLeftClose,
  PanelLeftOpen,
  Play,
  RefreshCw,
  RotateCcw,
  Trash2,
  UploadCloud,
  X,
} from 'lucide-react';
import {
  AI_QUOTE_DEPTH_LABELS,
  AI_QUOTE_JOB_STAGE_LABELS,
  AI_QUOTE_JOB_STATUS_LABELS,
  AI_QUOTE_REASONING_EFFORT_LABELS,
  DEFAULT_AI_QUOTE_REASONING_EFFORT,
  PROJECT_STATUS_LABELS,
  type AiQuoteDepth,
  type AiQuoteJobStage,
  type AiQuoteReasoningEffort,
} from '@/lib/aiQuote';
import {
  BOM_AUDIT_STATUS_LABELS,
  buildProjectAggregatedBomCsv,
  buildProjectBomJsonPayload,
  buildSingleBomCsv,
  buildSingleBomJsonPayload,
  cancelAiBomJob,
  copyTextToClipboard,
  createAiBomProject,
  deleteAiBomJob,
  deleteAiBomProject,
  downloadCsvText,
  getAiBomJob,
  getAiBomProject,
  listAiBomJobs,
  listAiBomProjects,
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
  SUPPORTED_ARCHIVE_RE,
  SUPPORTED_DRAWING_RE,
  drawingImportMessage,
  extractDroppedEntries,
  importAiQuoteSources,
  type DroppedEntries,
  type ImportedDrawingBundle,
} from '@/lib/aiQuoteFiles';

const primaryBtn = 'inline-flex cursor-pointer items-center justify-center gap-1.5 rounded-lg bg-blue-600 px-3.5 py-2 text-sm font-medium text-white shadow-xs transition-colors hover:bg-blue-700 disabled:cursor-not-allowed disabled:bg-slate-300';
const secondaryBtn = 'inline-flex cursor-pointer items-center justify-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 transition-colors hover:bg-slate-50 disabled:cursor-not-allowed disabled:opacity-50';
const fieldCls = 'mt-1 block w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm text-slate-900 outline-none transition-colors focus:border-blue-500 focus:ring-2 focus:ring-blue-100 disabled:bg-slate-50 disabled:text-slate-400';

const MODEL_LABELS: Record<AiBomModelKey, string> = {
  auto: '自动优选（优先 Gemini）',
  gemini: 'Gemini',
  gpt: 'GPT',
};
const CRITIC_LABELS: Record<AiBomCriticModelKey, string> = {
  auto: '自动跨模型互检（推荐）',
  same: '同主模型独立复核',
  gemini: 'Gemini 复核',
  gpt: 'GPT 复核',
};
const VERDICT_META = {
  pass: { label: '复核通过', badge: 'bg-emerald-100 text-emerald-800' },
  needs_review: { label: '建议人工复核', badge: 'bg-amber-100 text-amber-900' },
  high_risk: { label: '高风险 · 存在阻断项', badge: 'bg-red-100 text-red-800' },
} as const;
const STATUS_BADGE: Record<string, string> = {
  draft: 'bg-slate-100 text-slate-700',
  queued: 'bg-slate-100 text-slate-700',
  running: 'bg-blue-100 text-blue-800',
  completed: 'bg-emerald-100 text-emerald-800',
  partial_failed: 'bg-amber-100 text-amber-900',
  failed: 'bg-red-100 text-red-800',
  cancelled: 'bg-slate-100 text-slate-600',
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

const DEFAULT_PROJECT_OPTIONS: AiBomProjectOptions = {
  name: '',
  quantityMode: 'set',
  setQuantity: 1,
  notes: '',
  modelKey: 'auto',
  criticModelKey: 'auto',
  reasoningEffort: DEFAULT_AI_QUOTE_REASONING_EFFORT,
  analysisDepth: 'deep',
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

function AuditAndQuestions({
  summary,
  questions,
  findings,
  manualReview = false,
}: {
  summary: string | null;
  questions: string[];
  findings: (AiBomAuditFinding & { itemKey?: string; partNo?: string })[];
  manualReview?: boolean;
}) {
  if (!summary && !questions.length && !findings.length && !manualReview) return null;
  const ordered = [...findings].sort((a, b) => FINDING_ORDER[a.severity] - FINDING_ORDER[b.severity]);
  return (
    <div className="space-y-3 rounded-xl border border-amber-200 bg-amber-50/50 p-4">
      <div className="flex items-center gap-2 text-sm font-semibold text-amber-950">
        <AlertTriangle className="h-4 w-4 text-amber-600" />
        <span>反方复核与工程疑点</span>
      </div>
      {summary ? (
        <p className="text-sm text-slate-700">{summary}</p>
      ) : (
        manualReview && !questions.length && !ordered.length && (
          <p className="text-sm text-slate-700">当前结果已标记需人工复核，请对照原始图纸核实关键规格与用量。</p>
        )
      )}
      {ordered.length > 0 && (
        <div className="space-y-2">
          {ordered.map((finding, index) => (
            <div key={`${finding.category}-${finding.targetIndex ?? 'd'}-${index}`} className="rounded-lg border border-amber-200/80 bg-white px-3 py-2 text-xs">
              <div className="flex flex-wrap items-center gap-2">
                <span className={`rounded px-1.5 py-0.5 font-semibold ${FINDING_BADGE[finding.severity]}`}>
                  {FINDING_LABEL[finding.severity]}
                </span>
                <span className="font-semibold text-slate-900">{finding.category}</span>
                {finding.partNo && (
                  <span className="rounded bg-slate-100 px-1.5 py-0.5 text-slate-600">
                    {finding.itemKey ? `${finding.itemKey} · ` : ''}{finding.partNo}
                  </span>
                )}
                {finding.targetType === 'material' && finding.targetIndex !== null && (
                  <span className="text-slate-500">物料 #{finding.targetIndex + 1}</span>
                )}
              </div>
              <p className="mt-1 text-slate-800">{finding.issue}</p>
              {finding.evidence && <p className="mt-0.5 text-slate-500">依据：{finding.evidence}</p>}
              {finding.suggestion && <p className="mt-0.5 text-blue-700">建议：{finding.suggestion}</p>}
            </div>
          ))}
        </div>
      )}
      {questions.length > 0 && (
        <ul className="list-disc space-y-1 pl-5 text-xs text-slate-700">
          {questions.map((question, index) => (
            <li key={`${index}-${question}`}>{question}</li>
          ))}
        </ul>
      )}
    </div>
  );
}

function BomItemsTable({ items }: { items: AiBomMaterialItem[] }) {
  return (
    <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white">
      <table className="min-w-full divide-y divide-slate-200 text-left text-xs">
        <thead className="bg-slate-50 text-slate-600">
          <tr>
            <th className="px-3 py-2.5 font-semibold">#</th>
            <th className="px-3 py-2.5 font-semibold">类别</th>
            <th className="px-3 py-2.5 font-semibold">规格型号</th>
            <th className="px-3 py-2.5 font-semibold">品牌</th>
            <th className="px-3 py-2.5 font-semibold">颜色/料号</th>
            <th className="px-3 py-2.5 font-semibold">单位</th>
            <th className="px-3 py-2.5 text-right font-semibold">单件净用量</th>
            <th className="px-3 py-2.5 text-right font-semibold">含余量用量</th>
            <th className="px-3 py-2.5 font-semibold">图纸标注</th>
            <th className="px-3 py-2.5 font-semibold">来源</th>
            <th className="px-3 py-2.5 font-semibold">复核</th>
            <th className="px-3 py-2.5 font-semibold">备注</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {items.map((item, index) => (
            <tr key={`${item.spec}-${item.unit}-${index}`} className={materialRowClass(item)}>
              <td className="px-3 py-2 font-mono text-slate-500">{index + 1}</td>
              <td className="whitespace-nowrap px-3 py-2 font-medium text-slate-800">{item.category}</td>
              <td className="min-w-44 px-3 py-2 font-medium text-slate-900">{item.spec}</td>
              <td className="whitespace-nowrap px-3 py-2">{item.brand}</td>
              <td className="whitespace-nowrap px-3 py-2">{item.colorOrCode}</td>
              <td className="whitespace-nowrap px-3 py-2 font-mono">{item.unit}</td>
              <td className="whitespace-nowrap px-3 py-2 text-right font-mono">{item.netQty}</td>
              <td className="whitespace-nowrap px-3 py-2 text-right font-mono font-semibold text-slate-900">{item.cutQty}</td>
              <td className="whitespace-nowrap px-3 py-2">{item.drawingQty}</td>
              <td className="whitespace-nowrap px-3 py-2">
                <span className={`inline-flex rounded px-1.5 py-0.5 text-[11px] font-medium ${SOURCE_TAG_BADGE[item.sourceTag]}`}>
                  {item.sourceTag}
                </span>
              </td>
              <td className="whitespace-nowrap px-3 py-2">
                {item.auditSeverity ? (
                  <span className={`inline-flex rounded px-1.5 py-0.5 text-[11px] font-semibold ${FINDING_BADGE[item.auditSeverity]}`}>
                    {FINDING_LABEL[item.auditSeverity]}
                  </span>
                ) : (
                  <span className="text-slate-600">{BOM_AUDIT_STATUS_LABELS[item.auditStatus]}</span>
                )}
              </td>
              <td className="min-w-40 px-3 py-2 text-slate-600">{item.note}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function AggregatedBomTable({
  rows,
  setMode,
  expandedKeys,
  onToggleKey,
}: {
  rows: AiBomAggregatedMaterial[];
  setMode: boolean;
  expandedKeys: Set<string>;
  onToggleKey: (key: string) => void;
}) {
  if (!rows.length) {
    return (
      <div className="rounded-xl border border-dashed border-slate-300 bg-white p-8 text-center text-sm text-slate-500">
        暂无可汇总的物料明细。
      </div>
    );
  }
  const colSpan = setMode ? 12 : 10;
  return (
    <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white">
      <table className="min-w-full divide-y divide-slate-200 text-left text-xs">
        <thead className="bg-slate-50 text-slate-600">
          <tr>
            <th className="w-8 px-2 py-2.5" />
            <th className="px-3 py-2.5 font-semibold">编码</th>
            <th className="px-3 py-2.5 font-semibold">类别</th>
            <th className="px-3 py-2.5 font-semibold">规格型号</th>
            <th className="px-3 py-2.5 font-semibold">品牌</th>
            <th className="px-3 py-2.5 font-semibold">单位</th>
            {setMode && <th className="px-3 py-2.5 text-right font-semibold">单套净用量</th>}
            {setMode && <th className="px-3 py-2.5 text-right font-semibold">单套含余量</th>}
            <th className="px-3 py-2.5 text-right font-semibold">订单净用量</th>
            <th className="px-3 py-2.5 text-right font-semibold">订单含余量</th>
            <th className="px-3 py-2.5 font-semibold">来源</th>
            <th className="px-3 py-2.5 font-semibold">涉及子图</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {rows.map(row => {
            const expanded = expandedKeys.has(row.materialKey);
            return (
              <Fragment key={row.materialKey}>
                <tr
                  className={
                    row.customerSupplied
                      ? 'bg-slate-50/70 text-slate-500'
                      : row.style === 'warn'
                        ? 'bg-amber-50/70 hover:bg-amber-50'
                        : 'bg-white hover:bg-slate-50/70'
                  }
                >
                  <td className="px-2 py-2">
                    <button
                      type="button"
                      onClick={() => onToggleKey(row.materialKey)}
                      aria-expanded={expanded}
                      aria-label={`展开 ${row.spec} 子图来源`}
                      className="flex h-6 w-6 cursor-pointer items-center justify-center rounded text-slate-500 hover:bg-slate-200/70 hover:text-slate-900"
                    >
                      {expanded ? <ChevronDown className="h-3.5 w-3.5" /> : <ChevronRight className="h-3.5 w-3.5" />}
                    </button>
                  </td>
                  <td className="whitespace-nowrap px-3 py-2 font-mono font-semibold text-slate-700">{row.materialCode}</td>
                  <td className="whitespace-nowrap px-3 py-2">{row.category}</td>
                  <td className="min-w-48 px-3 py-2 font-medium text-slate-900">{row.spec}</td>
                  <td className="whitespace-nowrap px-3 py-2">{row.brand}</td>
                  <td className="whitespace-nowrap px-3 py-2 font-mono">{row.unit}</td>
                  {setMode && <td className="whitespace-nowrap px-3 py-2 text-right font-mono">{row.setNetQty ?? '—'}</td>}
                  {setMode && <td className="whitespace-nowrap px-3 py-2 text-right font-mono font-semibold text-slate-900">{row.setCutQty ?? '—'}</td>}
                  <td className="whitespace-nowrap px-3 py-2 text-right font-mono">{row.orderNetQty}</td>
                  <td className="whitespace-nowrap px-3 py-2 text-right font-mono font-semibold text-blue-700">{row.orderCutQty}</td>
                  <td className="whitespace-nowrap px-3 py-2">
                    <span className={`inline-flex rounded px-1.5 py-0.5 text-[11px] font-medium ${SOURCE_TAG_BADGE[row.sourceTag]}`}>
                      {row.sourceTag}
                    </span>
                  </td>
                  <td className="px-3 py-2 text-slate-600">{row.itemCount} 张（{row.partNos.join('、')}）</td>
                </tr>
                {expanded && (
                  <tr className="bg-slate-50/80">
                    <td colSpan={colSpan} className="px-8 py-3">
                      <div className="text-[11px] font-semibold text-slate-600">子图用量构成</div>
                      <div className="mt-1.5 grid gap-1.5 sm:grid-cols-2 lg:grid-cols-3">
                        {row.breakdown.map((part, idx) => (
                          <div key={`${part.jobId}-${idx}`} className="flex items-center justify-between rounded-md border border-slate-200 bg-white px-2.5 py-1.5 text-xs">
                            <span className="truncate font-medium text-slate-800">{part.itemKey} · {part.partNo}</span>
                            <span className="ml-2 shrink-0 font-mono text-slate-600">
                              净 {part.netQty} / 含余量 {part.cutQty} × {setMode ? `${part.qtyPerSet}/套` : `${part.quantity}件`}
                            </span>
                          </div>
                        ))}
                      </div>
                    </td>
                  </tr>
                )}
              </Fragment>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

export default function AiBomPage({ userId }: { userId: string }) {
  const [workspaceMode, setWorkspaceMode] = useState<'single' | 'project'>('single');
  const [historyTab, setHistoryTab] = useState<'single' | 'project'>('single');
  const [sidebarOpen, setSidebarOpen] = useState(true);

  const [jobs, setJobs] = useState<AiBomJobSummary[]>([]);
  const [projects, setProjects] = useState<AiBomProjectHistory[]>([]);
  const [activeJob, setActiveJob] = useState<AiBomJobDetail | null>(null);
  const [activeProject, setActiveProject] = useState<AiBomProject | null>(null);
  const [historyError, setHistoryError] = useState('');

  // 单图表单状态
  const [singleFiles, setSingleFiles] = useState<File[]>([]);
  const [singleNotes, setSingleNotes] = useState('');
  const [singleModel, setSingleModel] = useState<AiBomModelKey>('auto');
  const [singleDepth, setSingleDepth] = useState<AiQuoteDepth>('deep');
  const [singleCritic, setSingleCritic] = useState<AiBomCriticModelKey>('auto');
  const [singleEffort, setSingleEffort] = useState<AiQuoteReasoningEffort>(DEFAULT_AI_QUOTE_REASONING_EFFORT);
  const [singleSubmitting, setSingleSubmitting] = useState(false);
  const [singleError, setSingleError] = useState('');
  const [singleNotice, setSingleNotice] = useState('');
  const [singleDragging, setSingleDragging] = useState(false);

  // 整套项目草稿表单状态
  const [projectOptions, setProjectOptions] = useState<AiBomProjectOptions>(DEFAULT_PROJECT_OPTIONS);
  const [draftGroups, setDraftGroups] = useState<DraftGroup[]>([]);
  const [draftProjectId, setDraftProjectId] = useState<string | null>(null);
  const [projectBusy, setProjectBusy] = useState(false);
  const [projectProgress, setProjectProgress] = useState('');
  const [projectError, setProjectError] = useState('');
  const [projectNotice, setProjectNotice] = useState('');
  const [projectDragging, setProjectDragging] = useState(false);
  const [projectViewTab, setProjectViewTab] = useState<'summary' | 'items'>('summary');
  const [expandedMaterialKeys, setExpandedMaterialKeys] = useState<Set<string>>(() => new Set());
  const [expandedChildIds, setExpandedChildIds] = useState<Set<string>>(() => new Set());

  // 复制提示反馈
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [actionError, setActionError] = useState('');

  const nextDraftId = useRef(0);
  const selectionSeqRef = useRef(0);
  const singleFileInputRef = useRef<HTMLInputElement | null>(null);
  const projectFileInputRef = useRef<HTMLInputElement | null>(null);
  const projectFolderInputRef = useRef<HTMLInputElement | null>(null);
  const copyTimerRef = useRef<number | null>(null);

  const loadHistory = useCallback(async (signal?: AbortSignal) => {
    try {
      const [jobList, projectList] = await Promise.all([
        listAiBomJobs(userId, signal),
        listAiBomProjects(userId, signal),
      ]);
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
      void getAiBomJob(userId, activeJobId)
        .then(detail => {
          if (disposed) return;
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
      void getAiBomProject(userId, activeProjectId)
        .then(detail => {
          if (disposed) return;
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

  function handleExportSingleCsv(title: string, result: AiBomResult) {
    setActionError('');
    downloadCsvText(`${title || result.title || '单图BOM'}_纯BOM.csv`, buildSingleBomCsv(result));
  }

  function handleExportProjectCsv(project: AiBomProject) {
    setActionError('');
    downloadCsvText(`${project.name || '整套项目'}_汇总BOM.csv`, buildProjectAggregatedBomCsv(project));
  }

  function addDraftBundle(bundle: ImportedDrawingBundle, prefixNotice = '') {
    if (projectBusy || draftProjectId !== null) {
      throw new Error('当前有未完成的草稿上传，请先继续上传或放弃草稿。');
    }
    if (!bundle.files.length) {
      throw new Error('未找到可导入的 PDF、JPG 或 PNG 图纸。');
    }
    const nextCount = draftGroups.length + bundle.files.length;
    if (nextCount > MAX_PROJECT_DRAWINGS) {
      throw new Error(`导入后共 ${nextCount} 张子图，单项目最多支持 ${MAX_PROJECT_DRAWINGS} 张。`);
    }
    setProjectError('');
    if (!projectOptions.name.trim() && bundle.suggestedProjectName) {
      setProjectOptions(prev => ({ ...prev, name: bundle.suggestedProjectName!.slice(0, 160) }));
    }
    const added = bundle.files.map(file => {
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
    setDraftGroups(prev => [...prev, ...added]);
    setProjectNotice([prefixNotice, drawingImportMessage(bundle), ...bundle.warnings].filter(Boolean).join(' '));
  }

  async function handleSingleImport(read: () => Pick<DroppedEntries, 'files' | 'hasDirectory'> | Promise<DroppedEntries>) {
    setSingleError('');
    setSingleNotice('');
    try {
      const source = await read();
      if (!source.files.length && !source.hasDirectory) return;
      const isBatchSource = source.hasDirectory || source.files.some(file => SUPPORTED_ARCHIVE_RE.test(file.name));
      const bundle = await importAiQuoteSources(source.files, source);
      if (!bundle.files.length) {
        setSingleError('未找到有效的 PDF、JPG 或 PNG 图纸文件。');
        return;
      }
      if (isBatchSource && bundle.files.length > 5) {
        addDraftBundle(bundle, '检测到超过 5 份图纸，已自动转入「整套项目」批量队列。');
        setWorkspaceMode('project');
        return;
      }
      const next = [...singleFiles, ...bundle.files];
      if (next.length > 5) {
        setSingleError('单图任务最多上传 5 份文件；多张子图请切换到「整套项目」。');
        return;
      }
      if (next.reduce((sum, file) => sum + file.size, 0) > MAX_DRAWING_BYTES) {
        setSingleError('文件总大小不能超过 20 MB。');
        return;
      }
      setSingleFiles(next);
      setSingleNotice([drawingImportMessage(bundle), ...bundle.warnings].filter(Boolean).join(' '));
    } catch (error) {
      setSingleError(errorMessage(error));
    }
  }

  async function handleProjectImport(read: () => Pick<DroppedEntries, 'files' | 'hasDirectory'> | Promise<DroppedEntries>) {
    setProjectError('');
    setProjectNotice('');
    try {
      const source = await read();
      if (!source.files.length && !source.hasDirectory) return;
      const bundle = await importAiQuoteSources(source.files, source);
      addDraftBundle(bundle);
    } catch (error) {
      setProjectError(errorMessage(error));
    }
  }

  async function handleSingleSubmit(event: FormEvent) {
    event.preventDefault();
    if (!singleFiles.length || singleSubmitting) return;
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
      const created = await submitAiBomJob(userId, form);
      setActiveJob(created);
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
    if (!draftGroups.length || projectBusy) return;
    const trimmedName = projectOptions.name.trim() || `纯BOM项目_${new Date().toISOString().slice(0, 10)}`;
    setProjectBusy(true);
    setProjectError('');
    setActionError('');
    try {
      const projectId = draftProjectId ?? (await createAiBomProject(userId, { ...projectOptions, name: trimmedName })).id;
      setDraftProjectId(projectId);
      for (const [index, group] of draftGroups.entries()) {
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
      }
      setProjectProgress('正在启动整套纯 BOM 并发拆解…');
      const started = await runAiBomProjectAction(userId, projectId, { action: 'bom-start-project' });
      setActiveProject(started);
      setProjectViewTab('summary');
      setExpandedMaterialKeys(new Set());
      setExpandedChildIds(new Set());
      setDraftProjectId(null);
      setDraftGroups([]);
      setProjectOptions(DEFAULT_PROJECT_OPTIONS);
      setProjectNotice('');
      setHistoryTab('project');
      void loadHistory();
    } catch (error) {
      setProjectError(errorMessage(error));
    } finally {
      setProjectBusy(false);
      setProjectProgress('');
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
    setDraftGroups([]);
    setProjectNotice('');
    void loadHistory();
  }

  async function handleSelectJob(jobId: string) {
    const seq = ++selectionSeqRef.current;
    setActionError('');
    try {
      const detail = await getAiBomJob(userId, jobId);
      if (selectionSeqRef.current !== seq) return;
      setActiveJob(detail);
      setWorkspaceMode('single');
    } catch (error) {
      if (selectionSeqRef.current !== seq) return;
      setActionError(errorMessage(error));
    }
  }

  async function handleSelectProject(projectId: string) {
    const seq = ++selectionSeqRef.current;
    setActionError('');
    try {
      const detail = await getAiBomProject(userId, projectId);
      if (selectionSeqRef.current !== seq) return;
      setActiveProject(detail);
      setProjectViewTab('summary');
      setExpandedMaterialKeys(new Set());
      setExpandedChildIds(new Set());
      setWorkspaceMode('project');
    } catch (error) {
      if (selectionSeqRef.current !== seq) return;
      setActionError(errorMessage(error));
    }
  }

  async function handleCancelJob(jobId: string) {
    setActionError('');
    try {
      const updated = await cancelAiBomJob(userId, jobId);
      setActiveJob(updated);
      setJobs(prev => prev.map(row => (row.id === updated.id ? updated : row)));
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  async function handleDeleteJob(jobId: string) {
    setActionError('');
    try {
      await deleteAiBomJob(userId, jobId);
      setJobs(prev => prev.filter(row => row.id !== jobId));
      if (activeJob?.id === jobId) setActiveJob(null);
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
      const updated = await runAiBomProjectAction(userId, projectId, operation);
      setActiveProject(updated);
      setProjects(prev => prev.map(row => (row.id === updated.id ? updated : row)));
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  async function handleDeleteProject(projectId: string) {
    setActionError('');
    try {
      await deleteAiBomProject(userId, projectId);
      setProjects(prev => prev.filter(row => row.id !== projectId));
      if (activeProject?.id === projectId) setActiveProject(null);
    } catch (error) {
      setActionError(errorMessage(error));
    }
  }

  function updateDraftGroup(id: string, patch: Partial<DraftGroup>) {
    setDraftGroups(prev => prev.map(item => (item.id === id ? { ...item, ...patch } : item)));
  }

  function moveDraftGroup(index: number, delta: -1 | 1) {
    const target = index + delta;
    if (target < 0 || target >= draftGroups.length) return;
    setDraftGroups(prev => {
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

  function toggleExpandedMaterial(key: string) {
    setExpandedMaterialKeys(prev => {
      const next = new Set(prev);
      if (next.has(key)) next.delete(key);
      else next.add(key);
      return next;
    });
  }

  function toggleExpandedChild(id: string) {
    setExpandedChildIds(prev => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }

  return (
    <div className="flex h-full min-h-0 overflow-hidden bg-slate-100">
      {/* 左侧历史侧边栏 */}
      <aside
        className={`flex shrink-0 flex-col border-r border-slate-200 bg-white transition-[width] duration-200 ${
          sidebarOpen ? 'w-72' : 'w-12'
        }`}
      >
        <div className={`flex h-12 shrink-0 items-center border-b border-slate-200 px-2 ${sidebarOpen ? 'justify-between' : 'justify-center'}`}>
          {sidebarOpen && <span className="px-1 text-xs font-semibold text-slate-700">纯 BOM 历史记录</span>}
          <div className="flex items-center gap-1">
            {sidebarOpen && (
              <button
                type="button"
                onClick={() => void loadHistory()}
                title="刷新记录"
                aria-label="刷新记录"
                className="flex h-7 w-7 cursor-pointer items-center justify-center rounded-md text-slate-500 hover:bg-slate-100 hover:text-slate-900"
              >
                <RefreshCw className="h-3.5 w-3.5" />
              </button>
            )}
            <button
              type="button"
              onClick={() => setSidebarOpen(prev => !prev)}
              title={sidebarOpen ? '收起历史栏' : '展开历史栏'}
              aria-label={sidebarOpen ? '收起历史栏' : '展开历史栏'}
              className="flex h-7 w-7 cursor-pointer items-center justify-center rounded-md text-slate-500 hover:bg-slate-100 hover:text-slate-900"
            >
              {sidebarOpen ? <PanelLeftClose className="h-4 w-4" /> : <PanelLeftOpen className="h-4 w-4" />}
            </button>
          </div>
        </div>

        {sidebarOpen && (
          <>
            <div className="grid grid-cols-2 gap-1 border-b border-slate-200 bg-slate-50 p-1.5 text-xs">
              <button
                type="button"
                onClick={() => setHistoryTab('single')}
                className={`cursor-pointer rounded-md py-1.5 font-medium transition-colors ${
                  historyTab === 'single' ? 'bg-white text-blue-700 shadow-xs' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                单图（{jobs.length}）
              </button>
              <button
                type="button"
                onClick={() => setHistoryTab('project')}
                className={`cursor-pointer rounded-md py-1.5 font-medium transition-colors ${
                  historyTab === 'project' ? 'bg-white text-blue-700 shadow-xs' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                整套项目（{projects.length}）
              </button>
            </div>

            {historyError && (
              <div className="m-2 rounded-lg bg-red-50 px-2.5 py-2 text-xs text-red-700">{historyError}</div>
            )}

            <div className="min-h-0 flex-1 space-y-1.5 overflow-y-auto p-2">
              {historyTab === 'single' ? (
                jobs.length === 0 ? (
                  <p className="py-8 text-center text-xs text-slate-400">暂无单图纯 BOM 记录</p>
                ) : (
                  jobs.map(job => {
                    const selected = activeJob?.id === job.id && workspaceMode === 'single';
                    return (
                      <div
                        key={job.id}
                        className={`group rounded-lg border p-2.5 text-xs transition-colors ${
                          selected ? 'border-blue-500 bg-blue-50/50' : 'border-slate-200 bg-white hover:border-slate-300'
                        }`}
                      >
                        <div className="flex items-start justify-between gap-1.5">
                          <button
                            type="button"
                            onClick={() => void handleSelectJob(job.id)}
                            className="min-w-0 flex-1 cursor-pointer text-left"
                          >
                            <p className="truncate font-semibold text-slate-900">{job.title}</p>
                            <div className="mt-1 flex flex-wrap items-center gap-1.5">
                              <span className={`rounded px-1.5 py-0.5 text-[10px] font-medium ${STATUS_BADGE[job.status] ?? 'bg-slate-100 text-slate-700'}`}>
                                {AI_QUOTE_JOB_STATUS_LABELS[job.status]}
                              </span>
                              <span className="text-[11px] text-slate-500">{dateFormat.format(new Date(job.createdAt))}</span>
                            </div>
                          </button>
                          {!isActiveStatus(job.status) && (
                            <button
                              type="button"
                              onClick={() => void handleDeleteJob(job.id)}
                              title="删除记录"
                              aria-label={`删除 ${job.title}`}
                              className="cursor-pointer rounded p-1 text-slate-400 opacity-0 transition-opacity hover:bg-red-50 hover:text-red-600 group-hover:opacity-100 focus:opacity-100"
                            >
                              <Trash2 className="h-3.5 w-3.5" />
                            </button>
                          )}
                        </div>
                      </div>
                    );
                  })
                )
              ) : projects.length === 0 ? (
                <p className="py-8 text-center text-xs text-slate-400">暂无整套项目记录</p>
              ) : (
                projects.map(project => {
                  const selected = activeProject?.id === project.id && workspaceMode === 'project';
                  return (
                    <div
                      key={project.id}
                      className={`group rounded-lg border p-2.5 text-xs transition-colors ${
                        selected ? 'border-blue-500 bg-blue-50/50' : 'border-slate-200 bg-white hover:border-slate-300'
                      }`}
                    >
                      <div className="flex items-start justify-between gap-1.5">
                        <button
                          type="button"
                          onClick={() => void handleSelectProject(project.id)}
                          className="min-w-0 flex-1 cursor-pointer text-left"
                        >
                          <p className="truncate font-semibold text-slate-900">{project.name}</p>
                          <div className="mt-1 flex flex-wrap items-center gap-1.5">
                            <span className={`rounded px-1.5 py-0.5 text-[10px] font-medium ${STATUS_BADGE[project.status] ?? 'bg-slate-100 text-slate-700'}`}>
                              {PROJECT_STATUS_LABELS[project.status] ?? project.status}
                            </span>
                            <span className="text-[11px] text-slate-500">
                              {project.completedCount}/{project.itemCount} 图
                            </span>
                            <span className="text-[11px] text-slate-400">{dateFormat.format(new Date(project.createdAt))}</span>
                          </div>
                        </button>
                        {!isActiveStatus(project.status) && (
                          <button
                            type="button"
                            onClick={() => void handleDeleteProject(project.id)}
                            title="删除项目"
                            aria-label={`删除 ${project.name}`}
                            className="cursor-pointer rounded p-1 text-slate-400 opacity-0 transition-opacity hover:bg-red-50 hover:text-red-600 group-hover:opacity-100 focus:opacity-100"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        )}
                      </div>
                    </div>
                  );
                })
              )}
            </div>
          </>
        )}
      </aside>

      {/* 主工作区 */}
      <div className="min-w-0 flex-1 overflow-y-auto p-4 sm:p-6">
        <div className="mx-auto max-w-6xl space-y-5">
          {/* 顶部模式切换 */}
          <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-slate-200 bg-white px-4 py-3 shadow-2xs">
            <div>
              <h2 className="text-base font-semibold text-slate-900">AI 纯 BOM 拆解工作台</h2>
              <p className="text-xs text-slate-500">
                仅抽取图纸 BOM 与工程复核疑点（无价格/工价噪音），输出结构与 CRM-AI 联动契约保持一致。
              </p>
            </div>
            <div className="inline-flex rounded-lg border border-slate-200 bg-slate-100 p-0.5 text-sm" role="tablist">
              <button
                type="button"
                role="tab"
                aria-selected={workspaceMode === 'single'}
                onClick={() => setWorkspaceMode('single')}
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-md px-3 py-1.5 font-medium transition-colors ${
                  workspaceMode === 'single' ? 'bg-white text-blue-700 shadow-xs' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                <FileSpreadsheet className="h-4 w-4" />
                单图纯 BOM
              </button>
              <button
                type="button"
                role="tab"
                aria-selected={workspaceMode === 'project'}
                onClick={() => setWorkspaceMode('project')}
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-md px-3 py-1.5 font-medium transition-colors ${
                  workspaceMode === 'project' ? 'bg-white text-blue-700 shadow-xs' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                <Layers className="h-4 w-4" />
                整套项目（1~30 张子图）
              </button>
            </div>
          </div>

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
              <form onSubmit={event => void handleSingleSubmit(event)} className="space-y-4 rounded-xl border border-slate-200 bg-white p-5 shadow-2xs">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <h3 className="text-sm font-semibold text-slate-900">上传单产品图纸</h3>
                  <span className="text-xs text-slate-500">支持 PDF / JPG / PNG，1~5 份，合计 ≤ 20 MB、≤ 6 页</span>
                </div>

                <div
                  onDragOver={event => { event.preventDefault(); setSingleDragging(true); }}
                  onDragLeave={() => setSingleDragging(false)}
                  onDrop={event => {
                    event.preventDefault();
                    setSingleDragging(false);
                    void handleSingleImport(() => extractDroppedEntries(event.dataTransfer));
                  }}
                  className={`flex flex-col items-center justify-center rounded-xl border-2 border-dashed px-4 py-6 text-center transition-colors ${
                    singleDragging ? 'border-blue-500 bg-blue-50/70' : 'border-slate-300 bg-slate-50/60 hover:border-slate-400'
                  }`}
                >
                  <UploadCloud className="h-7 w-7 text-blue-500" />
                  <p className="mt-2 text-sm font-medium text-slate-700">拖拽图纸到此处，或点击选择文件</p>
                  <button
                    type="button"
                    onClick={() => singleFileInputRef.current?.click()}
                    className={`mt-3 ${secondaryBtn}`}
                  >
                    选择图纸文件
                  </button>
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
                </div>

                {singleFiles.length > 0 && (
                  <div className="flex flex-wrap gap-2">
                    {singleFiles.map((file, idx) => (
                      <span key={`${file.name}-${idx}`} className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1 text-xs text-slate-700">
                        <span className="max-w-52 truncate font-medium">{file.name}</span>
                        <span className="text-slate-400">({formatFileSize(file.size)})</span>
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

                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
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
                    <select value={singleDepth} onChange={event => setSingleDepth(event.target.value as AiQuoteDepth)} className={fieldCls}>
                      {(Object.keys(AI_QUOTE_DEPTH_LABELS) as AiQuoteDepth[]).map(key => (
                        <option key={key} value={key}>{AI_QUOTE_DEPTH_LABELS[key]}</option>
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

                {singleNotice && <p className="text-xs text-blue-700">{singleNotice}</p>}
                {singleError && <p role="alert" className="text-xs text-red-600">{singleError}</p>}

                <div className="flex items-center justify-end gap-2">
                  <button type="submit" disabled={!singleFiles.length || singleSubmitting} className={primaryBtn}>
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
                        模型：{activeJob.modelLabel}
                        {activeJob.criticModelLabel ? ` · 复核：${activeJob.criticModelLabel}` : ''}
                        {activeJob.result?.lengthMm ? ` · 成品长度：${activeJob.result.lengthMm} mm` : ''}
                        {activeJob.result ? ` · 共 ${activeJob.result.bomItems.length} 项物料` : ''}
                      </p>
                    </div>

                    <div className="flex flex-wrap items-center gap-2">
                      {isActiveStatus(activeJob.status) && (
                        <button type="button" onClick={() => void handleCancelJob(activeJob.id)} className={secondaryBtn}>
                          取消任务
                        </button>
                      )}
                      {activeJob.result && (
                        <>
                          <button
                            type="button"
                            onClick={() => void handleCopyJson(`job-${activeJob.id}`, buildSingleBomJsonPayload(activeJob))}
                            className={secondaryBtn}
                          >
                            {copiedId === `job-${activeJob.id}` ? <Check className="h-4 w-4 text-emerald-600" /> : <Copy className="h-4 w-4" />}
                            {copiedId === `job-${activeJob.id}` ? '已复制 JSON' : '复制 JSON'}
                          </button>
                          <button
                            type="button"
                            onClick={() => handleExportSingleCsv(activeJob.title, activeJob.result!)}
                            className={primaryBtn}
                          >
                            <Download className="h-4 w-4" />
                            导出 CSV
                          </button>
                        </>
                      )}
                    </div>
                  </div>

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
              <form onSubmit={event => void handleProjectSubmit(event)} className="space-y-4 rounded-xl border border-slate-200 bg-white p-5 shadow-2xs">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <h3 className="text-sm font-semibold text-slate-900">新建整套项目纯 BOM（支持 1~30 张子图批量汇总）</h3>
                    <p className="text-xs text-slate-500">支持直接拖入多张图纸、文件夹或 ZIP/RAR/7z 压缩包，按规格+单位+客供精确汇总整套 BOM。</p>
                  </div>
                  <div className="flex flex-wrap items-center gap-2">
                    <button
                      type="button"
                      disabled={projectBusy || draftProjectId !== null}
                      onClick={() => projectFileInputRef.current?.click()}
                      className={secondaryBtn}
                    >
                      <UploadCloud className="h-4 w-4" />
                      添加图纸/压缩包
                    </button>
                    <button
                      type="button"
                      disabled={projectBusy || draftProjectId !== null}
                      onClick={() => projectFolderInputRef.current?.click()}
                      className={secondaryBtn}
                    >
                      <FolderOpen className="h-4 w-4" />
                      导入文件夹
                    </button>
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
                        void handleProjectImport(() => ({ files, hasDirectory: true }));
                      }}
                    />
                  </div>
                </div>

                <div
                  onDragOver={event => { event.preventDefault(); setProjectDragging(true); }}
                  onDragLeave={() => setProjectDragging(false)}
                  onDrop={event => {
                    event.preventDefault();
                    setProjectDragging(false);
                    void handleProjectImport(() => extractDroppedEntries(event.dataTransfer));
                  }}
                  className={`rounded-xl border-2 border-dashed p-4 text-center text-xs transition-colors ${
                    projectDragging ? 'border-blue-500 bg-blue-50/70 text-blue-700' : 'border-slate-300 bg-slate-50/60 text-slate-500'
                  }`}
                >
                  拖拽子图 PDF/图片/文件夹或压缩包到此区域（当前已导入 {draftGroups.length}/{MAX_PROJECT_DRAWINGS} 张子图）
                </div>

                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                  <label className="block text-xs font-medium text-slate-700 sm:col-span-2">
                    项目名称
                    <input
                      type="text"
                      maxLength={160}
                      disabled={projectBusy || draftProjectId !== null}
                      value={projectOptions.name}
                      onChange={event => setProjectOptions(prev => ({ ...prev, name: event.target.value }))}
                      placeholder="例如：控制柜整套线束"
                      className={fieldCls}
                    />
                  </label>
                  <label className="block text-xs font-medium text-slate-700">
                    数量模式
                    <select
                      disabled={projectBusy || draftProjectId !== null}
                      value={projectOptions.quantityMode}
                      onChange={event => setProjectOptions(prev => ({ ...prev, quantityMode: event.target.value as 'set' | 'independent' }))}
                      className={fieldCls}
                    >
                      <option value="set">按套汇总（整套 BOM）</option>
                      <option value="independent">各子图独立数量</option>
                    </select>
                  </label>
                  <label className="block text-xs font-medium text-slate-700">
                    {projectOptions.quantityMode === 'set' ? '订单套数' : '默认套数'}
                    <input
                      type="number"
                      min={1}
                      max={1000000}
                      disabled={projectBusy || draftProjectId !== null || projectOptions.quantityMode !== 'set'}
                      value={projectOptions.setQuantity}
                      onChange={event => setProjectOptions(prev => ({ ...prev, setQuantity: Math.max(1, Number(event.target.value) || 1) }))}
                      className={fieldCls}
                    />
                  </label>
                </div>

                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                  <label className="block text-xs font-medium text-slate-700">
                    主解析模型
                    <select
                      disabled={projectBusy || draftProjectId !== null}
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
                      disabled={projectBusy || draftProjectId !== null}
                      value={projectOptions.analysisDepth}
                      onChange={event => setProjectOptions(prev => ({ ...prev, analysisDepth: event.target.value as AiQuoteDepth }))}
                      className={fieldCls}
                    >
                      {(Object.keys(AI_QUOTE_DEPTH_LABELS) as AiQuoteDepth[]).map(key => (
                        <option key={key} value={key}>{AI_QUOTE_DEPTH_LABELS[key]}</option>
                      ))}
                    </select>
                  </label>
                  <label className="block text-xs font-medium text-slate-700">
                    反方复核模型
                    <select
                      disabled={projectBusy || draftProjectId !== null || projectOptions.analysisDepth === 'fast'}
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
                      disabled={projectBusy || draftProjectId !== null}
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
                    disabled={projectBusy || draftProjectId !== null}
                    value={projectOptions.notes}
                    onChange={event => setProjectOptions(prev => ({ ...prev, notes: event.target.value }))}
                    placeholder="例如：所有连接器统一按原厂品牌提取，不替换国产…"
                    className={fieldCls}
                  />
                </label>

                {draftGroups.length > 0 && (
                  <div className="overflow-x-auto rounded-lg border border-slate-200">
                    <table className="min-w-full divide-y divide-slate-200 text-left text-xs">
                      <thead className="bg-slate-50 text-slate-600">
                        <tr>
                          <th className="px-2.5 py-2 font-semibold">#</th>
                          <th className="px-2.5 py-2 font-semibold">图号</th>
                          <th className="px-2.5 py-2 font-semibold">名称</th>
                          <th className="px-2.5 py-2 font-semibold">文件（可追加）</th>
                          <th className="px-2.5 py-2 font-semibold">
                            {projectOptions.quantityMode === 'set' ? '每套条数' : '独立数量'}
                          </th>
                          <th className="px-2.5 py-2 font-semibold">计入汇总</th>
                          <th className="px-2.5 py-2 font-semibold">子图备注</th>
                          <th className="px-2.5 py-2 font-semibold">操作</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100 bg-white">
                        {draftGroups.map((group, idx) => (
                          <tr key={group.id}>
                            <td className="px-2.5 py-2 font-mono text-slate-500">P{String(idx + 1).padStart(2, '0')}</td>
                            <td className="px-2.5 py-2">
                              <input
                                type="text"
                                disabled={projectBusy || draftProjectId !== null}
                                value={group.partNo}
                                onChange={event => updateDraftGroup(group.id, { partNo: event.target.value })}
                                className="w-28 rounded border border-slate-300 px-2 py-1 text-xs"
                              />
                            </td>
                            <td className="px-2.5 py-2">
                              <input
                                type="text"
                                disabled={projectBusy || draftProjectId !== null}
                                value={group.title}
                                onChange={event => updateDraftGroup(group.id, { title: event.target.value })}
                                className="w-36 rounded border border-slate-300 px-2 py-1 text-xs"
                              />
                            </td>
                            <td className="px-2.5 py-2">
                              <div className="flex flex-wrap items-center gap-1">
                                <span className="max-w-44 truncate text-slate-700" title={group.files.map(f => f.name).join('、')}>
                                  {group.files.length} 份（{group.files[0]?.name}）
                                </span>
                                {!(projectBusy || draftProjectId !== null) && (
                                  <label className="cursor-pointer rounded border border-slate-200 px-1.5 py-0.5 text-[11px] text-blue-600 hover:bg-blue-50">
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
                            </td>
                            <td className="px-2.5 py-2">
                              <input
                                type="number"
                                min={1}
                                max={1000000}
                                disabled={projectBusy || draftProjectId !== null}
                                value={projectOptions.quantityMode === 'set' ? group.qtyPerSet : group.quantity}
                                onChange={event => {
                                  const num = Math.max(1, Number(event.target.value) || 1);
                                  updateDraftGroup(
                                    group.id,
                                    projectOptions.quantityMode === 'set' ? { qtyPerSet: num } : { quantity: num },
                                  );
                                }}
                                className="w-20 rounded border border-slate-300 px-2 py-1 text-xs"
                              />
                            </td>
                            <td className="px-2.5 py-2 text-center">
                              <input
                                type="checkbox"
                                disabled={projectBusy || draftProjectId !== null}
                                checked={group.included}
                                onChange={event => updateDraftGroup(group.id, { included: event.target.checked })}
                              />
                            </td>
                            <td className="px-2.5 py-2">
                              <input
                                type="text"
                                disabled={projectBusy || draftProjectId !== null}
                                value={group.notes}
                                onChange={event => updateDraftGroup(group.id, { notes: event.target.value })}
                                placeholder="可选"
                                className="w-32 rounded border border-slate-300 px-2 py-1 text-xs"
                              />
                            </td>
                            <td className="whitespace-nowrap px-2.5 py-2">
                              <div className="inline-flex items-center gap-0.5">
                                <button
                                  type="button"
                                  disabled={projectBusy || draftProjectId !== null || idx === 0}
                                  onClick={() => moveDraftGroup(idx, -1)}
                                  className="cursor-pointer rounded p-1 text-slate-400 hover:bg-slate-100 hover:text-slate-700 disabled:opacity-30"
                                  aria-label={`上移子图 ${group.partNo}`}
                                >
                                  <ArrowUp className="h-3.5 w-3.5" />
                                </button>
                                <button
                                  type="button"
                                  disabled={projectBusy || draftProjectId !== null || idx === draftGroups.length - 1}
                                  onClick={() => moveDraftGroup(idx, 1)}
                                  className="cursor-pointer rounded p-1 text-slate-400 hover:bg-slate-100 hover:text-slate-700 disabled:opacity-30"
                                  aria-label={`下移子图 ${group.partNo}`}
                                >
                                  <ArrowDown className="h-3.5 w-3.5" />
                                </button>
                                <button
                                  type="button"
                                  disabled={projectBusy || draftProjectId !== null}
                                  onClick={() => setDraftGroups(prev => prev.filter(row => row.id !== group.id))}
                                  className="cursor-pointer rounded p-1 text-slate-400 hover:bg-red-50 hover:text-red-600 disabled:opacity-40"
                                  aria-label={`移除子图 ${group.partNo}`}
                                >
                                  <Trash2 className="h-3.5 w-3.5" />
                                </button>
                              </div>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}

                {projectNotice && <p className="text-xs text-blue-700">{projectNotice}</p>}
                {projectProgress && (
                  <p className="flex items-center gap-1.5 text-xs font-medium text-blue-700">
                    <LoaderCircle className="h-3.5 w-3.5 animate-spin" />
                    {projectProgress}
                  </p>
                )}
                {projectError && <p role="alert" className="text-xs text-red-600">{projectError}</p>}

                <div className="flex flex-wrap items-center justify-end gap-2">
                  {draftProjectId && (
                    <button type="button" disabled={projectBusy} onClick={() => void handleDiscardDraft()} className={secondaryBtn}>
                      放弃草稿
                    </button>
                  )}
                  <button type="submit" disabled={!draftGroups.length || projectBusy} className={primaryBtn}>
                    {projectBusy && <LoaderCircle className="h-4 w-4 animate-spin" />}
                    {draftProjectId ? '继续上传并启动' : `提交整套拆解（${draftGroups.length} 张子图）`}
                  </button>
                </div>
              </form>

              {/* 整套项目结果展示 */}
              {activeProject && (
                <section className="space-y-4 rounded-xl border border-slate-200 bg-white p-5 shadow-2xs">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div>
                      <div className="flex flex-wrap items-center gap-2">
                        <h3 className="text-base font-semibold text-slate-900">{activeProject.name}</h3>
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
                        {' · '}完成 {activeProject.completedCount}/{activeProject.itemCount} 张子图
                        {activeProject.failedCount > 0 ? `（失败 ${activeProject.failedCount} 张）` : ''}
                        {' · '}模型：{activeProject.modelLabel}
                        {activeProject.criticModelLabel ? ` · 复核：${activeProject.criticModelLabel}` : ''}
                      </p>
                    </div>

                    <div className="flex flex-wrap items-center gap-2">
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
                          onClick={() => void handleProjectAction(activeProject.id, { action: 'bom-cancel-project' })}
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
                          <button
                            type="button"
                            onClick={() => void handleCopyJson(`project-${activeProject.id}`, buildProjectBomJsonPayload(activeProject))}
                            className={secondaryBtn}
                          >
                            {copiedId === `project-${activeProject.id}` ? <Check className="h-4 w-4 text-emerald-600" /> : <Copy className="h-4 w-4" />}
                            {copiedId === `project-${activeProject.id}` ? '已复制整套 JSON' : '复制整套 JSON'}
                          </button>
                          <button type="button" onClick={() => handleExportProjectCsv(activeProject)} className={primaryBtn}>
                            <Download className="h-4 w-4" />
                            导出汇总 CSV
                          </button>
                        </>
                      )}
                    </div>
                  </div>

                  {isActiveStatus(activeProject.status) && (
                    <div className="flex items-center gap-2.5 rounded-lg border border-blue-200 bg-blue-50 px-4 py-3 text-sm text-blue-800">
                      <LoaderCircle className="h-4 w-4 animate-spin" />
                      <span>
                        正在并发解析与复核子图（已完成 {activeProject.completedCount}/{activeProject.itemCount}，当前阶段：{formatStage(activeProject.stage)}）…
                      </span>
                    </div>
                  )}

                  {activeProject.error && (
                    <div role="alert" className="rounded-lg border border-amber-200 bg-amber-50 px-4 py-2.5 text-xs text-amber-900">
                      {activeProject.error}
                    </div>
                  )}

                  {activeProject.summary && (
                    <AuditAndQuestions
                      summary={null}
                      questions={activeProject.summary.questions}
                      findings={activeProject.summary.auditFindings}
                      manualReview={activeProject.summary.manualReview}
                    />
                  )}

                  <div className="flex items-center gap-2 border-b border-slate-200 pb-2 text-sm">
                    <button
                      type="button"
                      onClick={() => setProjectViewTab('summary')}
                      className={`cursor-pointer rounded-md px-3 py-1.5 font-medium ${
                        projectViewTab === 'summary' ? 'bg-blue-50 text-blue-700' : 'text-slate-600 hover:bg-slate-100'
                      }`}
                    >
                      整套汇总 BOM（{activeProject.aggregatedBom.length} 种物料）
                    </button>
                    <button
                      type="button"
                      onClick={() => setProjectViewTab('items')}
                      className={`cursor-pointer rounded-md px-3 py-1.5 font-medium ${
                        projectViewTab === 'items' ? 'bg-blue-50 text-blue-700' : 'text-slate-600 hover:bg-slate-100'
                      }`}
                    >
                      逐图明细 BOM（{activeProject.items.length} 张子图）
                    </button>
                  </div>

                  {projectViewTab === 'summary' ? (
                    <AggregatedBomTable
                      rows={activeProject.aggregatedBom}
                      setMode={activeProject.quantityMode === 'set'}
                      expandedKeys={expandedMaterialKeys}
                      onToggleKey={toggleExpandedMaterial}
                    />
                  ) : (
                    <div className="space-y-3">
                      {activeProject.items.map((item: AiBomProjectItem) => {
                        const expanded = expandedChildIds.has(item.id);
                        return (
                          <div key={item.id} className="rounded-xl border border-slate-200 bg-slate-50/50">
                            <div className="flex flex-wrap items-center justify-between gap-2 px-4 py-3">
                              <button
                                type="button"
                                onClick={() => toggleExpandedChild(item.id)}
                                className="flex cursor-pointer items-center gap-2 text-left"
                              >
                                {expanded ? <ChevronDown className="h-4 w-4 text-slate-500" /> : <ChevronRight className="h-4 w-4 text-slate-500" />}
                                <span className="font-mono text-xs font-semibold text-blue-700">{item.itemKey}</span>
                                <span className="text-sm font-semibold text-slate-900">{item.partNo}</span>
                                <span className="text-xs text-slate-600">{item.title}</span>
                                <span className={`rounded px-1.5 py-0.5 text-[11px] font-medium ${STATUS_BADGE[item.status] ?? 'bg-slate-100 text-slate-700'}`}>
                                  {item.status in AI_QUOTE_JOB_STATUS_LABELS
                                    ? AI_QUOTE_JOB_STATUS_LABELS[item.status as keyof typeof AI_QUOTE_JOB_STATUS_LABELS]
                                    : item.status}
                                </span>
                                {!item.included && (
                                  <span className="rounded bg-slate-200 px-1.5 py-0.5 text-[11px] text-slate-600">未计入汇总</span>
                                )}
                              </button>

                              <div className="flex items-center gap-1.5">
                                {!isActiveStatus(activeProject.status) && (item.status === 'failed' || item.status === 'cancelled') && (
                                  <button
                                    type="button"
                                    onClick={() => void handleProjectAction(activeProject.id, { action: 'bom-retry-project-item', jobId: item.id })}
                                    className={secondaryBtn}
                                  >
                                    <RotateCcw className="h-3.5 w-3.5" />
                                    重试
                                  </button>
                                )}
                                {item.result && (
                                  <>
                                    <button
                                      type="button"
                                      onClick={() => void handleCopyJson(`child-${item.id}`, buildSingleBomJsonPayload(item))}
                                      className={secondaryBtn}
                                    >
                                      {copiedId === `child-${item.id}` ? <Check className="h-3.5 w-3.5 text-emerald-600" /> : <Copy className="h-3.5 w-3.5" />}
                                      {copiedId === `child-${item.id}` ? '已复制' : '复制 JSON'}
                                    </button>
                                    <button
                                      type="button"
                                      onClick={() => handleExportSingleCsv(`${item.partNo}_${item.title}`, item.result!)}
                                      className={secondaryBtn}
                                    >
                                      <Download className="h-3.5 w-3.5" />
                                      导出 CSV
                                    </button>
                                  </>
                                )}
                              </div>
                            </div>

                            {item.error && (
                              <p className="border-t border-red-100 bg-red-50 px-4 py-2 text-xs text-red-700">{item.error}</p>
                            )}

                            {expanded && item.result && (
                              <div className="space-y-3 border-t border-slate-200 bg-white p-4">
                                <AuditAndQuestions
                                  summary={item.result.audit.summary}
                                  questions={item.result.questions}
                                  findings={item.result.auditFindings}
                                />
                                <BomItemsTable items={item.result.bomItems} />
                              </div>
                            )}
                          </div>
                        );
                      })}
                    </div>
                  )}
                </section>
              )}
            </>
          )}
        </div>
      </div>
    </div>
  );
}
