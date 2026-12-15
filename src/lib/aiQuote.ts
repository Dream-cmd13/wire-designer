import { supabase } from './supabaseClient';

export const AI_QUOTE_MODEL_LABELS = { gemini: 'Gemini', gpt: 'GPT' } as const;
export type AiQuoteModelKey = keyof typeof AI_QUOTE_MODEL_LABELS;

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

export const AI_QUOTE_JOB_STATUS_LABELS = {
  queued: '排队中', running: '进行中', completed: '已完成', failed: '已失败', cancelled: '已取消',
} as const;
export type AiQuoteJobStatus = keyof typeof AI_QUOTE_JOB_STATUS_LABELS;

export const AI_QUOTE_JOB_STAGE_LABELS = {
  queued: '等待模型识别', analyzing: '模型识别图纸', building: '匹配工价与生成 Excel',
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
  reasoningEffort: AiQuoteReasoningEffort;
  status: AiQuoteJobStatus;
  stage: AiQuoteJobStage;
  createdAt: string;
  startedAt: string | null;
  finishedAt: string | null;
  updatedAt: string;
  revisionCount?: number;
}

export interface AiQuoteJobDetail extends AiQuoteJobSummary {
  notes: string;
  error: string | null;
  result: AiQuoteResult | null;
}

export function isActiveAiQuoteJob(job: AiQuoteJobSummary) {
  return job.status === 'queued' || job.status === 'running';
}

export const AI_QUOTE_MATERIAL_UNITS = ['M', 'PCS', 'SET', 'G', 'ML'] as const;
export type AiQuoteMaterialUnit = typeof AI_QUOTE_MATERIAL_UNITS[number];

export interface AiQuoteMaterialItem {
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
}

export interface AiQuoteLaborItem {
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
  'sourceChannel' | 'sourceType' | 'confidence' | 'matchedModel' | 'matchedName'> {
  originalIndex?: number;
  netQty: number;
  customerSupplied: boolean;
  priceEdited?: boolean;
}

export interface AiQuoteRevisionLabor extends Omit<AiQuoteLaborItem, 'rate' | 'source' | 'confidence' | 'status'> {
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
  totals: { unitPrice: string; totalPrice: string } | null;
}

async function requestQuote(userId: string, query: Record<string, string>, options: RequestInit) {
  const session = await supabase?.auth.getSession();
  const userSession = session?.data.session;
  if (!userSession || session?.error || userSession.user.id !== userId) throw new Error('请重新登录后再拆图。');
  options.signal?.throwIfAborted();
  const params = new URLSearchParams(query).toString();
  let response: Response;
  try {
    response = await fetch(params ? `/api/ai-quote?${params}` : '/api/ai-quote', {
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
    throw new Error(body?.error || '拆图服务暂不可用，请联系管理员检查云端服务。');
  }
  return response;
}

async function readQuoteJson<T>(response: Response, key: keyof T, isValid: (value: unknown) => boolean): Promise<T> {
  const body = await response.json().catch(() => null);
  if (!body || !isValid(body[key])) throw new Error('拆图服务响应无效，请稍后再试。');
  return body;
}

const isJobId = (value: unknown) => typeof value === 'string' && value.length > 0;

export async function submitAiQuoteJob(userId: string, form: FormData, signal?: AbortSignal) {
  const response = await requestQuote(userId, {}, { method: 'POST', body: form, signal });
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function listAiQuoteJobs(userId: string, signal?: AbortSignal) {
  const response = await requestQuote(userId, { action: 'list' }, { method: 'POST', signal });
  const { jobs } = await readQuoteJson<{ jobs: AiQuoteJobSummary[] }>(response, 'jobs', Array.isArray);
  return jobs;
}

export async function getAiQuoteJob(userId: string, jobId: string, signal?: AbortSignal) {
  const response = await requestQuote(userId, { action: 'get', jobId }, { method: 'POST', signal });
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function cancelAiQuoteJob(userId: string, jobId: string, signal?: AbortSignal) {
  const response = await requestQuote(userId, { jobId, action: 'cancel' }, { method: 'POST', signal });
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function deleteAiQuoteJob(userId: string, jobId: string, signal?: AbortSignal) {
  const response = await requestQuote(userId, { action: 'delete', jobId }, { method: 'POST', signal });
  await readQuoteJson<{ deleted: boolean }>(response, 'deleted', value => value === true);
}

export async function reviseAiQuoteJob(userId: string, jobId: string, payload: AiQuoteRevisionPayload, signal?: AbortSignal) {
  const response = await requestQuote(userId, { jobId, action: 'revise' }, {
    method: 'POST', body: JSON.stringify(payload), signal,
  });
  return readQuoteJson<AiQuoteJobDetail>(response, 'id', isJobId);
}

export async function listExtendedLaborRates(userId: string, signal?: AbortSignal) {
  const response = await requestQuote(userId, { action: 'list-extended-rates' }, { method: 'POST', signal });
  return readQuoteJson<ExtendedLaborRates>(response, 'rates', Array.isArray);
}

export async function saveExtendedLaborRates(userId: string, rates: ExtendedLaborRateInput[], signal?: AbortSignal) {
  const response = await requestQuote(userId, { action: 'save-extended-rates' }, {
    method: 'POST', body: JSON.stringify({ rates }), signal,
  });
  return readQuoteJson<ExtendedLaborRates>(response, 'rates', Array.isArray);
}

export async function resetExtendedLaborRates(userId: string, signal?: AbortSignal) {
  const response = await requestQuote(userId, { action: 'reset-extended-rates' }, { method: 'POST', signal });
  return readQuoteJson<ExtendedLaborRates>(response, 'rates', Array.isArray);
}

export async function downloadAiQuoteWorkbook(userId: string, job: AiQuoteJobSummary, signal?: AbortSignal) {
  const response = await requestQuote(userId, { action: 'download', jobId: job.id }, { method: 'POST', signal });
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
