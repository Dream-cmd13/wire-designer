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

export interface AiQuoteResult {
  title: string;
  model: string;
  reasoningEffort?: AiQuoteReasoningEffort;
  quantity: number;
  pricing: boolean;
  materials: Array<{
    category: string; spec: string; brand: string; colorOrCode: string; unit: string; cutQty: number;
    unitPrice: number | null; sourceChannel: string; note: string;
  }>;
  labor: Array<{ name: string; points: number; unit: string; rate: number; source: string; desc: string }>;
  questions: string[];
  totals: { unitPrice: string; totalPrice: string } | null;
  workbook: string;
}

export async function analyzeDrawings(userId: string, form: FormData, signal: AbortSignal): Promise<AiQuoteResult> {
  const session = await supabase?.auth.getSession();
  const userSession = session?.data.session;
  if (!userSession || session?.error || userSession.user.id !== userId) throw new Error('请重新登录后再拆图。');
  const response = await fetch('/api/ai-quote', {
    method: 'POST', signal, body: form, cache: 'no-store', redirect: 'error',
    headers: { Authorization: `Bearer ${userSession.access_token}` },
  });
  const result = await response.json().catch(() => null);
  if (!response.ok || !result?.workbook) {
    throw new Error(result?.error || '拆图服务暂不可用，请联系管理员检查云端服务。');
  }
  return result;
}

export function downloadWorkbook(result: AiQuoteResult, modelKey: AiQuoteModelKey) {
  const bytes = Uint8Array.from(atob(result.workbook), char => char.charCodeAt(0));
  const url = URL.createObjectURL(new Blob([bytes], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' }));
  const link = document.createElement('a');
  link.href = url;
  link.download = `线束${result.pricing ? '估价' : 'BOM'}-内部复核-${result.quantity}件-${modelKey}.xlsx`;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
