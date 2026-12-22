import * as XLSX from 'xlsx';
import { aiRequestError } from './aiRequestError';
import { supabase } from '@/lib/supabaseClient';
import type { AiQuoteJobStage, AiQuoteJobStatus, AiQuoteMaterialUnit, AiQuoteReasoningEffort, AiRunMetrics, ProjectStatus } from './aiQuote';

export const AI_BOM_DEPTH_LABELS = { smart: '智能分级', deep: '深度复核', fast: '标准快速' } as const;
export type AiBomDepth = keyof typeof AI_BOM_DEPTH_LABELS;

interface Qty { netQty: number; cutQty: number }
interface BomChange {
  origin: 'rule' | 'critic';
  ruleId: string;
  location: string;
  targetIndex: number;
  fingerprint: string;
  evidenceId: string;
  reason: string;
  before: Qty;
  after: Qty;
}
export type AiBomModelKey = 'auto' | 'gemini' | 'gpt';
export type AiBomCriticModelKey = AiBomModelKey | 'same';
type Verdict = 'pass' | 'needs_review' | 'high_risk';
type Severity = 'blocker' | 'warning' | 'info';
type Source = '图纸BOM' | '隐含辅料' | '备选' | '客供';
type Style = 'normal' | 'uv' | 'warn' | 'muted';

export interface AiBomMaterialItem {
  sourceIndex?: number;
  originalSpec?: string;
  category: string;
  spec: string;
  brand: string;
  colorOrCode: string;
  unit: AiQuoteMaterialUnit;
  netQty: number;
  cutQty: number;
  customerSupplied: boolean;
  note: string;
  drawingQty: string;
  sourceTag: Source;
  style: Style;
  isMainMaterial: boolean;
  auditStatus: 'pass' | 'not_reviewed' | 'needs_review';
  auditSeverity: Severity | null;
}

export interface AiBomAuditFinding {
  origin?: 'rule' | 'critic';
  ruleId?: string;
  location?: string | null;
  severity: Severity;
  targetType: 'drawing' | 'material';
  targetIndex: number | null;
  category: string;
  issue: string;
  evidence: string;
  suggestion: string;
  suggestedQty: number | null;
}

export interface AiBomResult {
  appliedPatches?: BomChange[];
  rejectedPatches?: { targetIndex: number | null; reason: string }[];
  routing?: {
    requestedDepth: AiBomDepth;
    requestedEffort: AiQuoteReasoningEffort;
    extractionEffort: AiQuoteReasoningEffort | null;
    fastPath?: boolean;
    cacheHit?: boolean;
    criticEffort: AiQuoteReasoningEffort | null;
    criticExecuted: boolean;
    escalationReasons: string[];
    pageQuality: string[];
  };
  title: string;
  lengthMm: number | null;
  manualReview: boolean;
  notes: string;
  modelLabel: string;
  criticModelLabel: string | null;
  reasoningEffort: AiQuoteReasoningEffort;
  analysisDepth: AiBomDepth;
  bomItems: AiBomMaterialItem[];
  techRequirements: string[];
  questions: string[];
  auditFindings: AiBomAuditFinding[];
  audit: {
    status: 'completed' | 'failed' | 'skipped' | 'auto_passed';
    overallVerdict: Verdict;
    summary: string | null;
  };
}

export interface AiBomModelOptions {
  modelKey: AiBomModelKey;
  criticModelKey: AiBomCriticModelKey;
  reasoningEffort: AiQuoteReasoningEffort;
  analysisDepth: AiBomDepth;
}

export interface AiBomJobSummary extends Omit<AiBomModelOptions, 'criticModelKey'> {
  revisionCount?: number;
  externalProjectNo?: string | null;
  id: string;
  title: string;
  pageCount: number;
  fileNames: string[];
  status: AiQuoteJobStatus;
  stage: AiQuoteJobStage;
  failedStage: AiQuoteJobStage | null;
  modelLabel: string;
  criticModelLabel: string | null;
  criticModelKey: AiBomCriticModelKey | null;
  createdAt: string;
  updatedAt: string;
  startedAt: string | null;
  finishedAt: string | null;
}

export interface AiBomJobDetail extends AiBomJobSummary {
  runMetrics?: AiRunMetrics | null;
  notes: string;
  error: string | null;
  result: AiBomResult | null;
}

export interface AiBomProjectOptions extends AiBomModelOptions {
  name: string;
  quantityMode: 'set' | 'independent';
  setQuantity: number;
  notes: string;
  externalProjectNo?: string | null;
}

export interface AiBomProjectItem extends Omit<AiBomJobDetail, 'status' | 'stage'> {
  projectId: string;
  clientItemId: string;
  itemKey: string;
  itemOrder: number;
  partNo: string;
  qtyPerSet: number;
  quantity: number;
  included: boolean;
  status: AiQuoteJobStatus | 'draft' | 'excluded';
  stage: string;
}

export interface AiBomAggregatedMaterial extends Pick<AiBomMaterialItem,
  'category' | 'spec' | 'brand' | 'colorOrCode' | 'unit' | 'customerSupplied' | 'sourceTag' | 'style'> {
  materialCode: string;
  materialKey: string;
  setNetQty: number | null;
  setCutQty: number | null;
  orderNetQty: number;
  orderCutQty: number;
  auditStatus?: AiBomMaterialItem['auditStatus'];
  auditSeverity?: Severity | null;
  riskNotes?: string[];
  itemCount: number;
  jobIds: string[];
  partNos: string[];
  breakdown: (Pick<AiBomProjectItem, 'itemKey' | 'partNo' | 'qtyPerSet' | 'quantity'> &
    Pick<AiBomMaterialItem, 'netQty' | 'cutQty' | 'sourceIndex' | 'originalSpec'> & {
      jobId: string;
      colorOrCode?: string;
      auditStatus?: AiBomMaterialItem['auditStatus'];
    })[];
}

type ProjectFinding = AiBomAuditFinding & Pick<AiBomProjectItem, 'partNo' | 'itemKey'> & { jobId: string };

export interface AiBomProjectSummary {
  criticCount?: number;
  criticFailureCount?: number;
  aggregatedBom: AiBomAggregatedMaterial[];
  questions: string[];
  auditFindings: ProjectFinding[];
  overallVerdict: Verdict;
  manualReview: boolean;
  itemCount: number;
  completedCount: number;
  failedCount: number;
  includedCount: number;
  materialCount: number;
}

export interface AiBomProjectHistory extends Omit<AiBomProjectOptions, 'notes' | 'criticModelKey'> {
  revisionCount?: number;
  externalProjectNo?: string | null;
  id: string;
  status: ProjectStatus;
  stage: string;
  error: string | null;
  itemCount: number;
  completedCount: number;
  failedCount: number;
  modelLabel: string;
  criticModelLabel: string | null;
  criticModelKey: AiBomCriticModelKey | null;
  createdAt: string;
  startedAt: string | null;
  updatedAt: string;
  finishedAt: string | null;
}

export interface AiBomProject extends AiBomProjectHistory {
  runMetrics?: AiRunMetrics | null;
  notes: string;
  items: AiBomProjectItem[];
  summary: AiBomProjectSummary | null;
  aggregatedBom: AiBomAggregatedMaterial[];
}

const stringId = (value: unknown) => typeof value === 'string' && value.length > 0;
const deleted = (value: unknown) => value === true;

async function requestBom<T>(userId: string, data: FormData | Record<string, unknown>, key: keyof T,
  validate: (value: unknown) => boolean, signal?: AbortSignal): Promise<T> {
  const session = await supabase?.auth.getSession();
  const current = session?.data.session;
  signal?.throwIfAborted();
  if (session?.error || !current || current.user.id !== userId) throw new Error('请重新登录后再拆图。');
  const multipart = data instanceof FormData;
  if (multipart) data.set('channel', 'bom');
  const headers = new Headers({ Authorization: 'Bearer ' + current.access_token });
  if (!multipart) headers.set('Content-Type', 'application/json');
  let response: Response;
  try {
    response = await fetch('/api/ai-quote', {
      method: 'POST', body: multipart ? data : JSON.stringify(data), headers,
      signal, cache: 'no-store', redirect: 'error',
    });
  } catch (error) {
    if (signal?.aborted) throw error;
    throw new Error('连接 BOM 服务失败，请稍后再试。', { cause: error });
  }
  const body = await response.json().catch(() => null);
  if (!response.ok) throw aiRequestError(response, body?.error || 'BOM 服务暂不可用。');
  if (!body || !validate(body[key])) throw new Error('BOM 服务响应无效，请稍后再试。');
  return body;
}

export const submitAiBomJob = (userId: string, form: FormData, signal?: AbortSignal) =>
  requestBom<AiBomJobDetail>(userId, form, 'id', stringId, signal);

export async function listAiBomJobs(userId: string, signal?: AbortSignal) {
  const { jobs } = await requestBom<{ jobs: AiBomJobSummary[] }>(
    userId, { action: 'bom-list-jobs', limit: 50 }, 'jobs', Array.isArray, signal,
  );
  return jobs;
}

export const getAiBomJob = (userId: string, jobId: string, signal?: AbortSignal) =>
  requestBom<AiBomJobDetail>(userId, { action: 'bom-get-job', jobId }, 'id', stringId, signal);
export const cancelAiBomJob = (userId: string, jobId: string) =>
  requestBom<AiBomJobDetail>(userId, { action: 'bom-cancel-job', jobId }, 'id', stringId);
export const deleteAiBomJob = (userId: string, jobId: string) =>
  requestBom<{ deleted: true }>(userId, { action: 'bom-delete-job', jobId }, 'deleted', deleted);

export async function listAiBomProjects(userId: string, signal?: AbortSignal) {
  const { projects } = await requestBom<{ projects: AiBomProjectHistory[] }>(
    userId, { action: 'bom-list-projects', limit: 50 }, 'projects', Array.isArray, signal,
  );
  return projects;
}

export const createAiBomProject = (userId: string, options: AiBomProjectOptions, signal?: AbortSignal) =>
  requestBom<AiBomProject>(userId, { ...options, action: 'bom-create-project' }, 'id', stringId, signal);
export const uploadAiBomProjectItem = (userId: string, form: FormData, signal?: AbortSignal) =>
  requestBom<AiBomProjectItem>(userId, form, 'id', stringId, signal);
export const getAiBomProject = (userId: string, projectId: string, signal?: AbortSignal) =>
  requestBom<AiBomProject>(userId, { action: 'bom-get-project', projectId }, 'id', stringId, signal);

type ProjectAction =
  | { action: 'bom-start-project'; bypassCache?: boolean }
  | { action: 'bom-cancel-project' | 'bom-retry-project-failed' }
  | { action: 'bom-remove-project-item' | 'bom-retry-project-item'; jobId: string };

export const runAiBomProjectAction = (userId: string, projectId: string, operation: ProjectAction, signal?: AbortSignal) =>
  requestBom<AiBomProject>(userId, { ...operation, projectId }, 'id', stringId, signal);
export const deleteAiBomProject = (userId: string, projectId: string) =>
  requestBom<{ deleted: true }>(userId, { action: 'bom-delete-project', projectId }, 'deleted', deleted);

export interface AiBomRevisionEntry {
  revision: number;
  revisedAt: string;
  result: AiBomResult;
}

export interface AiBomRevisionHistory {
  jobId: string;
  currentRevision: number;
  revisions: AiBomRevisionEntry[];
}

export async function fetchAiBomPageBlob(
  userId: string,
  jobId: string,
  pageIndex: number,
  signal?: AbortSignal,
): Promise<Blob> {
  const session = await supabase?.auth.getSession();
  const current = session?.data.session;
  signal?.throwIfAborted();
  if (session?.error || !current || current.user.id !== userId) throw new Error('请重新登录后再查看原图。');
  let response: Response;
  try {
    response = await fetch('/api/ai-quote', {
      method: 'POST',
      body: JSON.stringify({ action: 'bom-get-page', jobId, pageIndex }),
      headers: {
        Authorization: 'Bearer ' + current.access_token,
        'Content-Type': 'application/json',
      },
      signal,
      cache: 'no-store',
      redirect: 'error',
    });
  } catch (error) {
    if (signal?.aborted) throw error;
    throw new Error('连接 BOM 服务失败，请稍后再试。', { cause: error });
  }
  if (!response.ok) {
    const body = await response.json().catch(() => null);
    throw aiRequestError(response, body?.error || '未能加载该图页（可能为旧版历史记录）。');
  }
  if (!response.headers.get('Content-Type')?.startsWith('image/png')) {
    throw new Error('图页响应格式无效，请稍后再试。');
  }
  const blob = await response.blob();
  signal?.throwIfAborted();
  return blob;
}

export const listAiBomJobRevisions = (userId: string, jobId: string, signal?: AbortSignal) =>
  requestBom<AiBomRevisionHistory>(
    userId,
    { action: 'bom-list-revisions', jobId },
    'revisions',
    Array.isArray,
    signal,
  );

// Never forward an object, even when a legacy response puts it in a scalar slot.
function fields<T extends object, K extends keyof T>(source: T, ...keys: K[]): Pick<T, K> {
  const values: Partial<Pick<T, K>> = {};
  for (const key of keys) {
    const value = source[key];
    if (value === null || ['boolean', 'number', 'string'].includes(typeof value)) values[key] = value;
  }
  return values as Pick<T, K>;
}
const strings = (values?: string[]) => values?.filter(value => typeof value === 'string') ?? [];
const findingPayload = (row: AiBomAuditFinding) => fields(row, 'origin', 'ruleId', 'location', 'severity',
  'targetType', 'targetIndex', 'category', 'issue', 'evidence', 'suggestion', 'suggestedQty');

export type AiBomRevisionRow = Pick<AiBomMaterialItem, 'category' | 'spec' | 'brand' | 'colorOrCode' | 'unit'
  | 'netQty' | 'cutQty' | 'customerSupplied' | 'note' | 'drawingQty' | 'sourceTag'> & { previousIndex: number | null };

export type AiBomRevision = Pick<AiBomResult, 'title' | 'lengthMm' | 'questions' | 'techRequirements'> & {
  jobId: string;
  expectedRevision: number;
  bomItems: AiBomRevisionRow[];
};

export function reviseAiBomJob(userId: string, draft: AiBomRevision & { projectId: string }): Promise<AiBomProject>;
export function reviseAiBomJob(userId: string, draft: AiBomRevision & { projectId?: never }): Promise<AiBomJobDetail>;
export async function reviseAiBomJob(userId: string, draft: AiBomRevision & { projectId?: string }) {
  const { jobId, projectId, expectedRevision } = draft;
  const payload = {
    action: 'bom-revise-job', jobId, projectId, expectedRevision,
    ...fields(draft, 'title', 'lengthMm'),
    questions: strings(draft.questions), techRequirements: strings(draft.techRequirements),
    bomItems: draft.bomItems.map(row => fields(row, 'previousIndex', 'category', 'spec', 'brand',
      'colorOrCode', 'unit', 'netQty', 'cutQty', 'customerSupplied', 'note', 'drawingQty', 'sourceTag')),
  };
  if (projectId !== undefined) {
    const project = await requestBom<AiBomProject>(userId, payload, 'id', id => id === projectId);
    const item = project.items?.find(row => row.id === jobId && row.projectId === projectId);
    if (item?.result && item.revisionCount === expectedRevision + 1 && project.summary
      && Array.isArray(project.aggregatedBom) && Number.isInteger(project.revisionCount)) return project;
  } else {
    const detail = await requestBom<AiBomJobDetail>(userId, payload, 'id', id => id === jobId);
    if (detail.result && detail.revisionCount === expectedRevision + 1 && !('projectId' in detail)) return detail;
  }
  throw new Error('修订响应版本或任务不匹配，请重新加载。');
}

function bomResultPayload(result: AiBomResult) {
  const { routing, audit } = result;
  return {
    ...fields(result, 'title', 'lengthMm', 'manualReview', 'notes', 'modelLabel', 'criticModelLabel',
      'reasoningEffort', 'analysisDepth'),
    bomItems: result.bomItems.map(row => fields(row, 'sourceIndex', 'originalSpec', 'category', 'spec', 'brand',
      'colorOrCode', 'unit', 'netQty', 'cutQty', 'customerSupplied', 'note', 'drawingQty', 'sourceTag', 'style',
      'isMainMaterial', 'auditStatus', 'auditSeverity')),
    techRequirements: strings(result.techRequirements), questions: strings(result.questions),
    auditFindings: result.auditFindings.map(findingPayload),
    audit: fields(audit, 'status', 'overallVerdict', 'summary'),
    routing: routing && {
      ...fields(routing, 'requestedDepth', 'requestedEffort', 'extractionEffort', 'criticEffort', 'criticExecuted', 'fastPath', 'cacheHit'),
      escalationReasons: strings(routing.escalationReasons), pageQuality: strings(routing.pageQuality),
    },
    appliedPatches: result.appliedPatches?.map(change => ({
      ...fields(change, 'origin', 'ruleId', 'targetIndex', 'location', 'fingerprint', 'evidenceId', 'reason'),
      before: fields(change.before, 'netQty', 'cutQty'), after: fields(change.after, 'netQty', 'cutQty'),
    })),
    rejectedPatches: result.rejectedPatches?.map(change => fields(change, 'targetIndex', 'reason')),
  };
}

export function buildSingleBomJsonPayload(job: Pick<AiBomJobDetail, 'result' | 'revisionCount'>) {
  if (!job.result) throw new Error('该图纸暂无 BOM 结果。');
  return { ...fields(job, 'revisionCount'), ...bomResultPayload(job.result) };
}

export function buildProjectBomJsonPayload(project: AiBomProject) {
  const { summary } = project;
  return {
    ...fields(project, 'id', 'revisionCount', 'name', 'quantityMode', 'setQuantity', 'notes', 'status', 'analysisDepth', 'reasoningEffort'),
    ...(summary && fields(summary, 'criticCount', 'criticFailureCount', 'itemCount', 'completedCount',
      'includedCount', 'failedCount', 'materialCount', 'overallVerdict', 'manualReview')),
    aggregatedBom: project.aggregatedBom.map(row => ({
      ...fields(row, 'materialKey', 'materialCode', 'category', 'spec', 'brand', 'colorOrCode', 'unit',
        'customerSupplied', 'sourceTag', 'style', 'setNetQty', 'setCutQty', 'orderNetQty', 'orderCutQty',
        'auditStatus', 'auditSeverity', 'itemCount'),
      riskNotes: strings(row.riskNotes), partNos: strings(row.partNos), jobIds: strings(row.jobIds),
      breakdown: row.breakdown.map(part => fields(part, 'jobId', 'itemKey', 'partNo', 'qtyPerSet', 'quantity',
        'netQty', 'cutQty', 'colorOrCode', 'auditStatus', 'sourceIndex', 'originalSpec')),
    })),
    items: project.items.map(item => ({
      ...fields(item, 'id', 'revisionCount', 'projectId', 'clientItemId', 'itemKey', 'itemOrder', 'partNo', 'title', 'notes',
        'qtyPerSet', 'quantity', 'included', 'status', 'stage', 'failedStage', 'pageCount', 'modelKey', 'modelLabel',
        'criticModelKey', 'criticModelLabel', 'analysisDepth', 'reasoningEffort', 'createdAt', 'updatedAt',
        'startedAt', 'finishedAt', 'error'),
      fileNames: strings(item.fileNames), result: item.result && bomResultPayload(item.result),
    })),
    questions: strings(summary?.questions),
    auditFindings: summary?.auditFindings.map(row => ({
      ...findingPayload(row), ...fields(row, 'jobId', 'partNo', 'itemKey'),
    })) ?? [],
  };
}

export function downloadBomJson(name: string, payload: ReturnType<typeof buildSingleBomJsonPayload> | ReturnType<typeof buildProjectBomJsonPayload>) {
  downloadText(name + '.json', JSON.stringify(payload, null, 2), 'application/json;charset=utf-8');
}

const XLSX_MIME_TYPE = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

export function sanitizeExcelCell(value: unknown): string | number {
  if (typeof value === 'number') return Number.isFinite(value) ? value : '';
  const cleaned = Array.from(String(value ?? ''), character => {
    if (character === '\r' || character === '\n') return character;
    return /[\p{Cc}\p{Cf}]/u.test(character) ? '' : character;
  }).join('');
  const leading = cleaned.trimStart();
  return /^[=+\-@]/.test(leading) && !/^-\d+(?:\.\d+)?$/.test(leading) ? "'" + cleaned : cleaned;
}

export const BOM_AUDIT_STATUS_LABELS = { pass: '通过', not_reviewed: '未复核', needs_review: '需复核' } as const;

function createBomWorkbook(sheetName: string, rows: unknown[][], colWidths: number[]): XLSX.WorkBook {
  const safeRows = rows.map(row => row.map(sanitizeExcelCell));
  const sheet = XLSX.utils.aoa_to_sheet(safeRows);
  sheet['!cols'] = colWidths.map(wch => ({ wch }));
  const workbook = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(workbook, sheet, sheetName);
  return workbook;
}

export function buildSingleBomWorkbook(result: AiBomResult): XLSX.WorkBook {
  return createBomWorkbook(
    '单图BOM',
    [
      ['序号', '类别', '规格型号', '品牌', '颜色/料号', '单位', '单件净用量', '含余量用量',
        '图纸标注', '来源标签', '客供', '复核状态', '备注'],
      ...result.bomItems.map((row, index) => [index + 1, row.category, row.spec, row.brand, row.colorOrCode, row.unit,
        row.netQty, row.cutQty, row.drawingQty, row.sourceTag, row.customerSupplied ? '是' : '否',
        BOM_AUDIT_STATUS_LABELS[row.auditStatus], row.note]),
    ],
    [6, 12, 30, 14, 16, 8, 12, 12, 14, 12, 8, 10, 32],
  );
}

export function buildProjectAggregatedBomWorkbook(project: AiBomProject): XLSX.WorkBook {
  return createBomWorkbook(
    '汇总BOM',
    [
      ['物料编码', '类别', '规格型号', '品牌', '颜色/料号', '单位', '单套净用量', '单套含余量用量',
        '订单净用量', '订单含余量用量', '客供', '来源标签', '涉及子图数', '涉及图号', '复核状态', '风险提示'],
      ...project.aggregatedBom.map(row => {
        const status = row.auditStatus ?? (row.style === 'warn' ? 'needs_review' : 'not_reviewed');
        return [row.materialCode, row.category, row.spec, row.brand, row.colorOrCode,
          row.unit, row.setNetQty, row.setCutQty, row.orderNetQty, row.orderCutQty, row.customerSupplied ? '是' : '否',
          row.sourceTag, row.itemCount, row.partNos.join('、'), BOM_AUDIT_STATUS_LABELS[status],
          (row.riskNotes ?? []).join('；')];
      }),
    ],
    [14, 12, 30, 14, 16, 8, 12, 14, 12, 14, 8, 12, 12, 18, 10, 36],
  );
}

export function downloadBomXlsx(filename: string, workbook: XLSX.WorkBook) {
  const data = XLSX.write(workbook, { type: 'array', bookType: 'xlsx', compression: true }) as ArrayBuffer;
  downloadBlob(filename, new Blob([data], { type: XLSX_MIME_TYPE }));
}

function downloadText(filename: string, content: string, type: string) {
  downloadBlob(filename, new Blob([content], { type }));
}

function downloadBlob(filename: string, blob: Blob) {
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename.replace(/[\\/:*?"<>|]/g, '_');
  document.body.append(link);
  try {
    link.click();
  } finally {
    link.remove();
    window.setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
}

export async function copyTextToClipboard(text: string) {
  if (navigator.clipboard?.writeText) {
    await navigator.clipboard.writeText(text);
    return;
  }
  const textarea = document.createElement('textarea');
  textarea.value = text;
  textarea.setAttribute('readonly', '');
  textarea.style.position = 'fixed';
  textarea.style.opacity = '0';
  document.body.append(textarea);
  textarea.select();
  try {
    if (!document.execCommand('copy')) {
      throw new Error('当前浏览器无法访问剪贴板，请手动复制或改用导出 XLSX。');
    }
  } finally {
    textarea.remove();
  }
}
