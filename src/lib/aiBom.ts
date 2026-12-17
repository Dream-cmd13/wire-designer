import { supabase } from '@/lib/supabaseClient';
import type { AiQuoteDepth, AiQuoteJobStage, AiQuoteJobStatus, AiQuoteMaterialUnit, AiQuoteReasoningEffort, ProjectStatus } from './aiQuote';

export type AiBomModelKey = 'auto' | 'gemini' | 'gpt';
export type AiBomCriticModelKey = AiBomModelKey | 'same';
type Verdict = 'pass' | 'needs_review' | 'high_risk';
type Severity = 'blocker' | 'warning' | 'info';
type Source = '图纸BOM' | '隐含辅料' | '备选' | '客供';
type Style = 'normal' | 'uv' | 'warn' | 'muted';

export interface AiBomMaterialItem {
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
  title: string;
  lengthMm: number | null;
  manualReview: boolean;
  notes: string;
  modelLabel: string;
  criticModelLabel: string | null;
  reasoningEffort: AiQuoteReasoningEffort;
  analysisDepth: AiQuoteDepth;
  bomItems: AiBomMaterialItem[];
  techRequirements: string[];
  questions: string[];
  auditFindings: AiBomAuditFinding[];
  audit: {
    status: 'completed' | 'failed' | 'skipped';
    overallVerdict: Verdict;
    summary: string | null;
  };
}

export interface AiBomModelOptions {
  modelKey: AiBomModelKey;
  criticModelKey: AiBomCriticModelKey;
  reasoningEffort: AiQuoteReasoningEffort;
  analysisDepth: AiQuoteDepth;
}

export interface AiBomJobSummary extends Omit<AiBomModelOptions, 'criticModelKey'> {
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
  notes: string;
  error: string | null;
  result: AiBomResult | null;
}

export interface AiBomProjectOptions extends AiBomModelOptions {
  name: string;
  quantityMode: 'set' | 'independent';
  setQuantity: number;
  notes: string;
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
    Pick<AiBomMaterialItem, 'netQty' | 'cutQty'> & {
      jobId: string;
      colorOrCode?: string;
      auditStatus?: AiBomMaterialItem['auditStatus'];
    })[];
}

type ProjectFinding = AiBomAuditFinding & Pick<AiBomProjectItem, 'partNo' | 'itemKey'> & { jobId: string };

export interface AiBomProjectSummary {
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
  if (!response.ok) throw new Error(body?.error || 'BOM 服务暂不可用。');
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
  | { action: 'bom-start-project' | 'bom-cancel-project' | 'bom-retry-project-failed' }
  | { action: 'bom-remove-project-item' | 'bom-retry-project-item'; jobId: string };

export const runAiBomProjectAction = (userId: string, projectId: string, operation: ProjectAction, signal?: AbortSignal) =>
  requestBom<AiBomProject>(userId, { ...operation, projectId }, 'id', stringId, signal);
export const deleteAiBomProject = (userId: string, projectId: string) =>
  requestBom<{ deleted: true }>(userId, { action: 'bom-delete-project', projectId }, 'deleted', deleted);

function bomResultPayload(result: AiBomResult) {
  const { title, lengthMm, manualReview, notes, modelLabel, criticModelLabel, reasoningEffort, analysisDepth,
    bomItems, techRequirements, questions, auditFindings, audit } = result;
  return { title, lengthMm, manualReview, notes, modelLabel, criticModelLabel, reasoningEffort, analysisDepth,
    bomItems, techRequirements, questions, auditFindings, audit };
}

export function buildSingleBomJsonPayload(job: Pick<AiBomJobDetail, 'result'>) {
  if (!job.result) throw new Error('该图纸暂无 BOM 结果。');
  return bomResultPayload(job.result);
}

export function buildProjectBomJsonPayload(project: AiBomProject) {
  const { id, name, quantityMode, setQuantity, notes, status, summary, aggregatedBom, items } = project;
  return {
    id, name, quantityMode, setQuantity, notes, status, overallVerdict: summary?.overallVerdict ?? null,
    manualReview: summary?.manualReview ?? false, aggregatedBom,
    items: items.map(item => ({
      id: item.id, projectId: item.projectId, clientItemId: item.clientItemId, itemKey: item.itemKey,
      itemOrder: item.itemOrder, partNo: item.partNo, title: item.title, notes: item.notes, qtyPerSet: item.qtyPerSet,
      quantity: item.quantity, included: item.included, status: item.status, stage: item.stage, failedStage: item.failedStage,
      fileNames: item.fileNames, pageCount: item.pageCount, modelKey: item.modelKey, modelLabel: item.modelLabel,
      criticModelKey: item.criticModelKey, criticModelLabel: item.criticModelLabel, analysisDepth: item.analysisDepth,
      reasoningEffort: item.reasoningEffort, createdAt: item.createdAt, updatedAt: item.updatedAt,
      startedAt: item.startedAt, finishedAt: item.finishedAt, error: item.error,
      result: item.result && bomResultPayload(item.result),
    })),
    questions: summary?.questions ?? [], auditFindings: summary?.auditFindings ?? [],
  };
}

export function escapeCsvCell(value: unknown) {
  if (typeof value === 'number') return Number.isFinite(value) ? String(value) : '';
  const cleaned = Array.from(String(value ?? ''), character => {
    if (character === '\r' || character === '\n') return character;
    return /[\p{Cc}\p{Cf}]/u.test(character) ? '' : character;
  }).join('');
  const leading = cleaned.trimStart();
  const safe = /^[=+\-@]/.test(leading) && !/^-\d+(?:\.\d+)?$/.test(leading) ? "'" + cleaned : cleaned;
  return /[",\r\n]/.test(safe) ? '"' + safe.replaceAll('"', '""') + '"' : safe;
}

export const BOM_AUDIT_STATUS_LABELS = { pass: '通过', not_reviewed: '未复核', needs_review: '需复核' } as const;

function csv(rows: unknown[][]) {
  return '\uFEFF' + rows.map(row => row.map(escapeCsvCell).join(',')).join('\r\n') + '\r\n';
}

export function buildSingleBomCsv(result: AiBomResult) {
  return csv([
    ['序号', '类别', '规格型号', '品牌', '颜色/料号', '单位', '单件净用量', '含余量用量',
      '图纸标注', '来源标签', '客供', '复核状态', '备注'],
    ...result.bomItems.map((row, index) => [index + 1, row.category, row.spec, row.brand, row.colorOrCode, row.unit,
      row.netQty, row.cutQty, row.drawingQty, row.sourceTag, row.customerSupplied ? '是' : '否',
      BOM_AUDIT_STATUS_LABELS[row.auditStatus], row.note]),
  ]);
}

export function buildProjectAggregatedBomCsv(project: AiBomProject) {
  return csv([
    ['物料编码', '类别', '规格型号', '品牌', '颜色/料号', '单位', '单套净用量', '单套含余量用量',
      '订单净用量', '订单含余量用量', '客供', '来源标签', '涉及子图数', '涉及图号', '复核状态', '风险提示'],
    ...project.aggregatedBom.map(row => {
      const status = row.auditStatus ?? (row.style === 'warn' ? 'needs_review' : 'not_reviewed');
      return [row.materialCode, row.category, row.spec, row.brand, row.colorOrCode,
        row.unit, row.setNetQty, row.setCutQty, row.orderNetQty, row.orderCutQty, row.customerSupplied ? '是' : '否',
        row.sourceTag, row.itemCount, row.partNos.join('、'), BOM_AUDIT_STATUS_LABELS[status],
        (row.riskNotes ?? []).join('；')];
    }),
  ]);
}

export function downloadCsvText(filename: string, content: string) {
  const url = URL.createObjectURL(new Blob([content], { type: 'text/csv;charset=utf-8' }));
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
      throw new Error('当前浏览器无法访问剪贴板，请手动复制或改用导出 CSV。');
    }
  } finally {
    textarea.remove();
  }
}
