import { aiRequestError } from './aiRequestError';
import { supabase } from './supabaseClient';

export const AI_QUOTE_MODEL_LABELS = { gemini: 'Gemini', gpt: 'GPT' } as const;
export type AiQuoteModelKey = keyof typeof AI_QUOTE_MODEL_LABELS;

export interface AiRunUsageCounts {
  calls?: number;
  attempts?: number;
  input_tokens?: number;
  output_tokens?: number;
  cached_tokens?: number;
  reasoning_tokens?: number;
  cache_read_input_tokens?: number;
  cache_creation_input_tokens?: number;
  model_elapsed_ms?: number;
  missing_usage_attempts?: number;
}

interface ChannelPrices {
  input_tokens: number;
  output_tokens: number;
}
export interface AiModelPricingConfig {
  currency: 'CNY' | 'USD';
  pricing_version: string;
  by_channel: {
    gemini?: ChannelPrices & { cache_read_input_tokens?: number; cache_creation_input_tokens?: number };
    gpt?: ChannelPrices & { cached_tokens?: number; reasoning_tokens?: number };
  };
}
export interface AiModelPricingResponse {
  pricing: AiModelPricingConfig | null;
  canEdit: boolean;
  defaults?: AiModelPricingConfig;
}
export interface AiRunEstimatedCost {
  enabled: boolean;
  currency: AiModelPricingConfig['currency'] | null;
  pricing_version: string | null;
  amount: number | null;
  by_channel: Partial<Record<AiQuoteModelKey, number | null>>;
  partial: boolean;
}
export interface AiRunMetrics {
  wallMs: number | null;
  usage: AiRunUsageCounts | null;
  byChannel: Partial<Record<AiQuoteModelKey, AiRunUsageCounts>>;
  usagePartial: boolean;
  estimatedCost: AiRunEstimatedCost | null;
}

export const AI_QUOTE_REASONING_EFFORT_LABELS = {
  none: '关闭 (none)',
  minimal: '极简 (minimal)',
  low: '低 (low)',
  medium: '中 (medium)',
  high: '高 (high · 默认)',
  xhigh: '超高 (xhigh)',
  max: '最高 (max)',
} as const;
export type AiQuoteReasoningEffort = keyof typeof AI_QUOTE_REASONING_EFFORT_LABELS;
export const DEFAULT_AI_QUOTE_REASONING_EFFORT: AiQuoteReasoningEffort = 'high';

export function isAiQuoteReasoningEffort(value: string): value is AiQuoteReasoningEffort {
  return Object.prototype.hasOwnProperty.call(AI_QUOTE_REASONING_EFFORT_LABELS, value);
}

export const AI_QUOTE_DEPTH_LABELS = { deep: '深度复核', fast: '标准快速' } as const;
export const AI_QUOTE_CRITIC_MODEL_LABELS = { same: '同主模型独立复核', ...AI_QUOTE_MODEL_LABELS } as const;
export type AiQuoteDepth = keyof typeof AI_QUOTE_DEPTH_LABELS;
export type AiQuoteCriticModel = keyof typeof AI_QUOTE_CRITIC_MODEL_LABELS;
export const DEFAULT_AI_QUOTE_DEPTH: AiQuoteDepth = 'deep';
export const DEFAULT_AI_QUOTE_CRITIC_MODEL: AiQuoteCriticModel = 'same';
export function isAiQuoteDepth(value: string): value is AiQuoteDepth {
  return Object.hasOwn(AI_QUOTE_DEPTH_LABELS, value);
}
export function isAiQuoteCriticModel(value: string): value is AiQuoteCriticModel {
  return Object.hasOwn(AI_QUOTE_CRITIC_MODEL_LABELS, value);
}

export const AI_QUOTE_JOB_STATUS_LABELS = {
  queued: '排队中', running: '进行中', completed: '已完成', failed: '已失败', cancelled: '已取消',
} as const;
export type AiQuoteJobStatus = keyof typeof AI_QUOTE_JOB_STATUS_LABELS;

export const AI_QUOTE_JOB_STAGE_LABELS = {
  queued: '等待模型识别', analyzing: '模型识别图纸', researching: '核查物料参考行情',
  auditing: '反方复核与核验', building: '匹配工价与生成 Excel',
  completed: '已完成', failed: '已失败', cancelled: '已取消',
} as const;
export type AiQuoteJobStage = keyof typeof AI_QUOTE_JOB_STAGE_LABELS;

export interface AiQuoteJobSummary {
  id: string;
  title: string;
  fileNames: string[];
  pageCount: number;
  quantity: number;
  mode: 'estimate' | 'bom';
  modelKey: AiQuoteModelKey;
  modelLabel: string;
  analysisDepth?: AiQuoteDepth;
  criticModelKey?: AiQuoteCriticModel;
  criticModelLabel?: string | null;
  reasoningEffort: AiQuoteReasoningEffort;
  status: AiQuoteJobStatus;
  stage: AiQuoteJobStage;
  failedStage?: AiQuoteJobStage | null;
  createdAt: string;
  startedAt: string | null;
  finishedAt: string | null;
  updatedAt: string;
  revisionCount?: number;
}

export interface AiQuoteJobDetail extends AiQuoteJobSummary {
  runMetrics?: AiRunMetrics | null;
  notes: string;
  error: string | null;
  result: AiQuoteResult | null;
}

export function isActiveAiQuoteJob(job: AiQuoteJobSummary) {
  return job.status === 'queued' || job.status === 'running';
}

export const AI_QUOTE_MATERIAL_UNITS = ['M', 'PCS', 'SET', 'G', 'ML'] as const;
export type AiQuoteMaterialUnit = typeof AI_QUOTE_MATERIAL_UNITS[number];

export interface AiQuoteAuditFinding {
  origin?: 'rule' | 'critic';
  ruleId?: string;
  severity: 'blocker' | 'warning' | 'info';
  targetType: 'drawing' | 'material' | 'labor' | 'price';
  targetIndex: number | null;
  category: string;
  issue: string;
  evidence: string;
  suggestion: string;
  suggestedPrice: number | null;
  suggestedQty: number | null;
  resolved?: boolean;
}

export interface AiQuoteEvidenceSummary {
  analysisDepth: AiQuoteDepth;
  criticModelLabel: string | null;
  catalogCount: number;
  historicalCount: number;
  verifiedWebCount: number;
  materialCounts: Record<'A' | 'B' | 'C' | 'muted', number>;
  materialCostByGrade: Record<'A' | 'B' | 'C', number>;
  pendingMaterialCount: number;
  cGradeCostRatio: number;
  cGradeRiskLevel: 'low' | 'medium' | 'high';
  laborCounts: Record<'A' | 'B' | 'C', number>;
  webSearch: { status: string; provider: string | null; queriedCount: number; hitCount: number };
  audit: {
    status: string; overallVerdict: 'pass' | 'needs_review' | 'high_risk' | null;
    summary: string; findingCounts: Record<AiQuoteAuditFinding['severity'], number>;
    resolvedCount?: number;
  };
}

interface AuditFlag {
  auditStatus?: 'passed' | 'flagged' | 'resolved';
  auditSeverity?: AiQuoteAuditFinding['severity'];
}

export interface AiQuoteMaterialItem extends AuditFlag {
  category: string;
  spec: string;
  brand: string;
  colorOrCode: string;
  unit: AiQuoteMaterialUnit;
  netQty?: number;
  cutQty: number;
  unitPrice: number | null;
  customerSupplied?: boolean;
  note: string;
  sourceChannel: string;
  sourceType?: string;
  confidence?: 'A' | 'B' | 'C';
  matchedName?: string;
  matchedModel?: string;
  priceRange?: string;
  sourceUrl?: string;
  queryDate?: string;
  reviewAdvice?: string;
}

export interface AiQuoteLaborItem extends AuditFlag {
  name: string;
  points: number;
  unit: string;
  rate: number;
  source: string;
  desc: string;
  confidence?: 'A' | 'B' | 'C';
  status?: string;
}

export interface AiQuoteRevisionMaterial extends Omit<AiQuoteMaterialItem,
  'sourceChannel' | 'sourceType' | 'confidence' | 'matchedModel' | 'matchedName' | 'priceRange' | 'sourceUrl' | 'queryDate' | 'reviewAdvice' | keyof AuditFlag> {
  originalIndex?: number;
  netQty: number;
  customerSupplied: boolean;
  priceEdited?: boolean;
}

export interface AiQuoteRevisionLabor extends Omit<AiQuoteLaborItem, 'rate' | 'source' | 'confidence' | 'status' | keyof AuditFlag> {
  originalIndex?: number;
  rate: number | null;
  rateEdited?: boolean;
  unitEdited?: boolean;
}

export interface AiQuoteRevisionPayload {
  expectedRevision?: number;
  title: string;
  quantity: number;
  lengthMm: number | null;
  materials: AiQuoteRevisionMaterial[];
  labor: AiQuoteRevisionLabor[];
  questions: string[];
}

export interface ExtendedLaborRateInput {
  name: string;
  unit: string;
  rate: number;
  note: string;
}

export interface ExtendedLaborRateItem extends ExtendedLaborRateInput {
  isCustom: boolean;
}

interface ExtendedLaborRates {
  rates: ExtendedLaborRateItem[];
  standardProcessNames: string[];
  baselineCount: number;
}

export interface AiQuoteResult {
  title: string;
  model: string;
  reasoningEffort?: AiQuoteReasoningEffort;
  quantity: number;
  pricing: boolean;
  materials: AiQuoteMaterialItem[];
  labor: AiQuoteLaborItem[];
  lengthMm?: number | null;
  techRequirements?: string[];
  revisionCount?: number;
  questions: string[];
  evidenceSummary?: AiQuoteEvidenceSummary;
  auditFindings?: AiQuoteAuditFinding[];
  totals: { unitPrice: string; totalPrice: string } | null;
}

async function requestQuote(userId: string, options: RequestInit) {
  const session = await supabase?.auth.getSession();
  const userSession = session?.data.session;
  if (!userSession || session?.error || userSession.user.id !== userId) throw new Error('请重新登录后再拆图。');
  options.signal?.throwIfAborted();
  let response: Response;
  try {
    response = await fetch('/api/ai-quote', {
      ...options, cache: 'no-store', redirect: 'error',
      headers: {
        Authorization: `Bearer ${userSession.access_token}`,
        ...(typeof options.body === 'string' ? { 'Content-Type': 'application/json' } : {}),
      },
    });
  } catch (error) {
    if (options.signal?.aborted) throw error;
    throw new Error('连接拆图服务失败，请稍后再试。', { cause: error });
  }
  if (!response.ok) {
    const body = await response.json().catch(() => null);
    throw aiRequestError(response, body?.error || '拆图服务暂不可用，请联系管理员检查云端服务。');
  }
  return response;
}

function postJsonAction(userId: string, payload: Record<string, unknown>, signal?: AbortSignal) {
  return requestQuote(userId, { method: 'POST', body: JSON.stringify(payload), signal });
}

async function readQuoteJson<T>(response: Response, key: keyof T, isValid: (value: unknown) => boolean): Promise<T> {
  const body = await response.json().catch(() => null);
  if (!body || !isValid(body[key])) throw new Error('拆图服务响应无效，请稍后再试。');
  return body;
}

const isJobId = (value: unknown) => typeof value === 'string' && value.length > 0;

export async function getAiModelPricing(userId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'get-model-pricing' }, signal);
  return readQuoteJson<AiModelPricingResponse>(response, 'canEdit', value => typeof value === 'boolean');
}

export async function saveAiModelPricing(userId: string, pricing: AiModelPricingConfig, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'save-model-pricing', pricing }, signal);
  return readQuoteJson<AiModelPricingResponse>(response, 'canEdit', value => value === true);
}

export async function submitAiQuoteJob(userId: string, form: FormData, signal?: AbortSignal) {
  const response = await requestQuote(userId, { method: 'POST', body: form, signal });
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function listAiQuoteJobs(userId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'list' }, signal);
  const { jobs } = await readQuoteJson<{ jobs: AiQuoteJobSummary[] }>(response, 'jobs', Array.isArray);
  return jobs;
}

export async function getAiQuoteJob(userId: string, jobId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'get', jobId }, signal);
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function cancelAiQuoteJob(userId: string, jobId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'cancel', jobId }, signal);
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function deleteAiQuoteJob(userId: string, jobId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'delete', jobId }, signal);
  await readQuoteJson<{ deleted: boolean }>(response, 'deleted', value => value === true);
}

export async function reviseAiQuoteJob(userId: string, jobId: string, payload: AiQuoteRevisionPayload, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'revise', jobId, ...payload }, signal);
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function listExtendedLaborRates(userId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'list-extended-rates' }, signal);
  return readQuoteJson<ExtendedLaborRates>(response, 'rates', Array.isArray);
}

export async function saveExtendedLaborRates(userId: string, rates: ExtendedLaborRateInput[], signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'save-extended-rates', rates }, signal);
  return readQuoteJson<ExtendedLaborRates>(response, 'rates', Array.isArray);
}

export async function resetExtendedLaborRates(userId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'reset-extended-rates' }, signal);
  return readQuoteJson<ExtendedLaborRates>(response, 'rates', Array.isArray);
}


export type QuantityMode = 'set' | 'independent';
export type ProjectStatus = AiQuoteJobStatus | 'draft' | 'partial_failed';
export interface ProjectOptions {
  name: string;
  quantityMode: QuantityMode;
  setQuantity: number;
  notes: string;
  mode: 'estimate' | 'bom';
  modelKey: AiQuoteModelKey;
  reasoningEffort: AiQuoteReasoningEffort;
  analysisDepth: AiQuoteDepth;
  criticModelKey: AiQuoteCriticModel;
}
export interface ProjectItem extends Omit<AiQuoteJobDetail, 'status' | 'stage'> {
  status: ProjectStatus;
  stage: AiQuoteJobStage | 'draft';
  partNo: string;
  itemKey: string;
  itemOrder: number;
  qtyPerSet: number;
  included: boolean;
}
export interface ProjectMaterial {
  colorOrCode?: string;
  sourceType?: string;
  materialKey: string;
  materialCode: string;
  spec: string;
  unit: string;
  brand: string;
  customerSupplied: boolean;
  unitPrice: number | null;
  sourceChannel: string;
  confidence: string;
  partNos: string[];
  jobIds: string[];
  setNetQty: string;
  setCutQty: string;
  orderQty: string;
}
export interface ProjectSummary {
  totals: {
    unitPrice: string | null; totalPrice: string | null; totalWithExtra: string | null;
    hasHoldItems: boolean; knownSubtotal: string; totalMaterialCost: string; totalLaborCost: string;
  };
  questions: { jobId?: string; partNo?: string; question: string; severity?: string }[];
  auditFindings: (AiQuoteAuditFinding & { jobId: string; partNo: string })[];
  evidenceSummary: Record<'A' | 'B' | 'C', number>;
  items: { jobId: string; orderQuantity: number; materialCost: string; laborCost: string; unitPrice: string | null; totalPrice: string | null }[];
}
export interface QuoteProject extends ProjectOptions {
  runMetrics?: AiRunMetrics | null;
  id: string;
  status: ProjectStatus;
  stage: string;
  modelLabel: string;
  itemCount: number;
  completedCount: number;
  failedCount: number;
  revisionCount: number;
  createdAt: string;
  updatedAt: string;
  startedAt: string | null;
  finishedAt: string | null;
  error: string | null;
  hasWorkbook: boolean;
  items: ProjectItem[];
  summary: ProjectSummary | null;
  aggregatedBom: ProjectMaterial[];
}
export type AiQuoteProject = QuoteProject;
export type AiQuoteProjectItem = ProjectItem;
export type QuoteProjectHistory = Omit<QuoteProject, 'items' | 'summary' | 'aggregatedBom' | 'notes' | 'runMetrics'>;
export interface ProjectRevision {
  expectedRevision: number;
  quantityMode?: QuantityMode;
  setQuantity?: number;
  itemSettings?: ({jobId: string} & Partial<Pick<ProjectItem, 'included' | 'quantity' | 'qtyPerSet'>>)[];
  updates?: ({materialKey: string; note?: string} & Partial<Pick<ProjectMaterial, 'unitPrice' | 'customerSupplied'>>)[];
}

export const PROJECT_STATUS_LABELS: Record<ProjectStatus, string> = {
  ...AI_QUOTE_JOB_STATUS_LABELS, draft: '草稿', partial_failed: '部分失败',
};
export const isActiveProject = (project: QuoteProjectHistory) => project.status === 'queued' || project.status === 'running';

export async function listQuoteProjects(userId: string, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'list-projects' }, signal);
  return (await readQuoteJson<{ projects: QuoteProjectHistory[] }>(response, 'projects', Array.isArray)).projects;
}
export async function createQuoteProject(userId: string, options: ProjectOptions, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'create-project', ...options }, signal);
  return readQuoteJson<QuoteProject>(response, 'id', isJobId);
}
export async function uploadQuoteProjectItem(userId: string, form: FormData, signal?: AbortSignal) {
  return submitAiQuoteJob(userId, form, signal);
}
export async function quoteProjectAction(userId: string, projectId: string,
  action: 'get-project' | 'start-project' | 'retry-project-item' | 'retry-project-failed' | 'remove-project-item'
    | 'rebuild-project-workbook' | 'cancel-project' | 'revise-project-prices',
  payload: Omit<ProjectRevision, 'expectedRevision'> & { jobId?: string; expectedRevision?: number } = {}, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action, projectId, ...payload }, signal);
  return readQuoteJson<QuoteProject>(response, 'id', isJobId);
}
export async function deleteQuoteProject(userId: string, projectId: string, signal?: AbortSignal) {
  await postJsonAction(userId, { action: 'delete-project', projectId }, signal);
}
export async function downloadQuoteProject(userId: string, project: QuoteProject, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'download-project', projectId: project.id }, signal);
  if (!response.headers.get('Content-Type')?.startsWith('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')) {
    throw new Error('工作簿下载失败，请稍后再试。');
  }
  const blob = await response.blob();
  signal?.throwIfAborted();
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  const quantity = project.quantityMode === 'set' ? '_' + project.setQuantity + '套' : '';
  link.download = project.name.replace(/[\\/:*?"<>|]/g, '_') + quantity + '_内部复核_v' + project.revisionCount + '.xlsx';
  try { link.click(); } finally { setTimeout(() => URL.revokeObjectURL(url), 0); }
}

export async function downloadAiQuoteWorkbook(userId: string, job: AiQuoteJobSummary, signal?: AbortSignal) {
  const response = await postJsonAction(userId, { action: 'download', jobId: job.id }, signal);
  if (!response.headers.get('Content-Type')?.startsWith('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')) {
    throw new Error('工作簿下载失败，请稍后再试。');
  }
  const blob = await response.blob();
  signal?.throwIfAborted();
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = `线束${job.mode === 'estimate' ? '估价' : 'BOM'}-内部复核-${job.quantity}件-${job.modelKey}.xlsx`;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export interface AiQuoteRevisionEntry {
  revision: number;
  revisedAt: string;
  result: AiQuoteResult;
}

export interface AiQuoteRevisionHistory {
  jobId: string;
  currentRevision: number;
  revisions: AiQuoteRevisionEntry[];
}

export async function fetchAiQuotePageBlob(
  userId: string,
  jobId: string,
  pageIndex: number,
  signal?: AbortSignal,
): Promise<Blob> {
  const response = await postJsonAction(userId, { action: 'get-page', jobId, pageIndex }, signal);
  if (!response.headers.get('Content-Type')?.startsWith('image/png')) {
    throw new Error('图页响应格式无效，请稍后再试。');
  }
  const blob = await response.blob();
  signal?.throwIfAborted();
  return blob;
}

export async function listAiQuoteJobRevisions(
  userId: string,
  jobId: string,
  signal?: AbortSignal,
): Promise<AiQuoteRevisionHistory> {
  const response = await postJsonAction(userId, { action: 'list-revisions', jobId }, signal);
  return readQuoteJson<AiQuoteRevisionHistory>(response, 'revisions', Array.isArray);
}

export type OriginalArchiveSource = 'ai_quote' | 'ai_bom' | 'internal_bom';
export type OriginalArchiveStatus = 'pending' | 'archived' | 'failed';

export interface OriginalArchiveItem {
  id: string;
  source: OriginalArchiveSource;
  jobId: string;
  projectId: string | null;
  refCode: string;
  fileIndex: number;
  originalName: string;
  mimeType: string;
  sha256: string;
  sizeBytes: number;
  uploaderUserId: string;
  uploaderName: string;
  uploaderEmail: string;
  uploaderRole: string;
  submittedAt: string;
  archiveStatus: OriginalArchiveStatus;
  remoteFileId: string | null;
  remotePath: string | null;
  archivedAt: string | null;
  attempts: number;
  lastError: string | null;
  hasLocalOriginal: boolean;
}

export interface OriginalArchiveFilters {
  limit?: number;
  source?: OriginalArchiveSource | '';
  jobId?: string;
  projectId?: string;
  refCode?: string;
  query?: string;
  status?: OriginalArchiveStatus | '';
}

function parseDownloadFilename(header: string | null, fallbackName: string) {
  if (header) {
    const utf8Match = header.match(/filename\*=UTF-8''([^;]+)/i);
    if (utf8Match?.[1]) {
      try {
        return decodeURIComponent(utf8Match[1].trim());
      } catch {
        // Fallback to plain filename when URI decoding fails.
      }
    }
    const plainMatch = header.match(/filename="([^"]+)"/i) ?? header.match(/filename=([^;]+)/i);
    if (plainMatch?.[1]?.trim()) return plainMatch[1].trim();
  }
  return fallbackName;
}

export async function listOriginalArchives(
  userId: string,
  filters: OriginalArchiveFilters = {},
  signal?: AbortSignal,
): Promise<OriginalArchiveItem[]> {
  const payload: Record<string, unknown> = { action: 'list-pdf-archives' };
  if (typeof filters.limit === 'number') payload.limit = filters.limit;
  if (filters.source) payload.source = filters.source;
  if (filters.status) payload.status = filters.status;
  if (filters.jobId?.trim()) payload.jobId = filters.jobId.trim();
  if (filters.projectId?.trim()) payload.projectId = filters.projectId.trim();
  if (filters.refCode?.trim()) payload.refCode = filters.refCode.trim();
  if (filters.query?.trim()) payload.query = filters.query.trim();
  const response = await postJsonAction(userId, payload, signal);
  const { archives } = await readQuoteJson<{ archives: OriginalArchiveItem[] }>(response, 'archives', Array.isArray);
  return archives;
}

export async function downloadOriginalArchive(
  userId: string,
  archiveId: string,
  fallbackName = 'original',
  signal?: AbortSignal,
): Promise<void> {
  const response = await postJsonAction(userId, { action: 'download-original', archiveId }, signal);
  const blob = await response.blob();
  signal?.throwIfAborted();
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = parseDownloadFilename(response.headers.get('Content-Disposition'), fallbackName);
  try {
    link.click();
  } finally {
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
}

export async function retryOriginalArchives(
  userId: string,
  archiveId?: string,
  signal?: AbortSignal,
): Promise<{ queued: number; alreadyArchived?: boolean }> {
  const payload: Record<string, unknown> = { action: 'retry-pdf-archives' };
  if (archiveId?.trim()) payload.archiveId = archiveId.trim();
  const response = await postJsonAction(userId, payload, signal);
  return readQuoteJson<{ queued: number; alreadyArchived?: boolean }>(
    response,
    'queued',
    value => typeof value === 'number',
  );
}
