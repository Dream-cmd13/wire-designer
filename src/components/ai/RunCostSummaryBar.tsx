import { useEffect, useRef, useState, type SubmitEvent } from 'react';
import { ChevronDown, Settings2 } from 'lucide-react';
import {
  getAiModelPricing, saveAiModelPricing,
  type AiModelPricingConfig, type AiRunMetrics, type AiRunUsageCounts,
} from '@/lib/aiQuote';

const channels = ['gemini', 'gpt'] as const;
const names = { gemini: 'Gemini', gpt: 'GPT' };

function duration(ms: number | null | undefined) {
  if (ms == null) return '—';
  if (ms < 1000) return ms + ' 毫秒';
  const tenths = Math.round(ms / 100);
  return (tenths >= 600 ? Math.floor(tenths / 600) + ' 分 ' : '') + (tenths % 600 / 10).toFixed(1) + ' 秒';
}

function money(amount: number | null | undefined, currency?: string | null) {
  if (amount == null) return '—';
  const symbol = currency === 'USD' ? '$' : '¥';
  if (amount > 0 && amount < 0.0001) return '< ' + symbol + '0.0001';
  return symbol + amount.toFixed(amount > 0 && amount < 1 ? 4 : 2);
}

const count = (n = 0) => n.toLocaleString('zh-CN');
// Gemini cache tokens are additional input. GPT cached input and reasoning are already included.
function totalInput(usage: AiRunUsageCounts) {
  return (usage.input_tokens ?? 0) + (usage.cache_read_input_tokens ?? 0) + (usage.cache_creation_input_tokens ?? 0);
}

interface Props {
  metrics?: AiRunMetrics | null;
  userId: string;
  canEditPricing?: boolean;
  onPricingSaved?: () => void;
}

export function RunCostSummaryBar({ metrics, userId, canEditPricing, onPricingSaved }: Props) {
  const [expanded, setExpanded] = useState(false);
  const [editing, setEditing] = useState(false);
  if (!metrics && !canEditPricing) return null;
  const usage = metrics?.usage;
  const cost = metrics?.estimatedCost;
  const input = usage ? totalInput(usage) : 0;
  const output = usage?.output_tokens ?? 0;
  const active = channels.filter(key => metrics?.byChannel[key]);
  return <section aria-label="本次运行统计" className="my-2 rounded-lg border border-slate-200 bg-slate-50 text-xs text-slate-700 tabular-nums">
    <div className="flex flex-wrap items-center gap-x-4 gap-y-2 px-3 py-2">
      <span>耗时 <strong>{duration(metrics?.wallMs)}</strong></span>
      <span>Token <strong>{usage ? count(input + output) : '—'}</strong>
        {usage && <span className="ml-1 text-slate-500">（输入 {count(input)} / 输出 {count(output)}）</span>}
      </span>
      <span>本次花费 <strong className="text-teal-800">{!usage ? '暂无用量' : !cost?.enabled ? '未配置单价' : money(cost.amount, cost.currency)}</strong></span>
      {(cost?.partial || metrics?.usagePartial) && <span className="rounded bg-amber-100 px-1.5 py-0.5 text-amber-900">部分估算</span>}
      {active.length > 0 && <button type="button" className="inline-flex items-center gap-1 text-blue-700 hover:underline"
        aria-expanded={expanded} onClick={() => setExpanded(value => !value)}>
        通道明细 <ChevronDown size={14} className={expanded ? 'rotate-180' : ''} />
      </button>}
      {canEditPricing && <button type="button" className="ml-auto inline-flex items-center gap-1 font-medium text-blue-700 hover:underline"
        onClick={() => setEditing(true)}><Settings2 size={14} />单价设置</button>}
    </div>
    {expanded && active.length > 0 && <div className="overflow-x-auto border-t border-slate-200 px-3 py-1">
      <table className="w-full whitespace-nowrap text-right [&_td]:py-1.5 [&_th]:py-1.5 [&_th]:font-medium [&_th+th]:pl-4">
        <thead className="text-slate-500"><tr>
          {['通道', '调用次数', '输入 Token', '缓存读', '缓存写', '输出 Token', '推理 Token', '模型累计耗时', '花费'].map(label => <th key={label}>{label}</th>)}
        </tr></thead>
        <tbody>{active.map(key => {
          const row = metrics!.byChannel[key]!;
          return <tr key={key}>
            <th scope="row">{names[key]}</th><td>{count(row.calls)}</td><td>{count(row.input_tokens)}</td>
            <td>{count(key === 'gemini' ? row.cache_read_input_tokens : row.cached_tokens)}</td>
            <td>{key === 'gemini' ? count(row.cache_creation_input_tokens) : '—'}</td>
            <td>{count(row.output_tokens)}</td><td>{key === 'gpt' ? count(row.reasoning_tokens) : '—'}</td>
            <td>{duration(row.model_elapsed_ms)}</td><td>{money(cost?.by_channel[key], cost?.currency)}</td>
          </tr>;
        })}</tbody>
      </table>
      <p className="py-1 text-slate-500">Gemini 缓存读写另计入总输入。GPT 缓存命中和推理已包含在输入和输出中。</p>
    </div>}
    {editing && canEditPricing && <PricingDialog userId={userId} onClose={() => setEditing(false)} onSaved={onPricingSaved} />}
  </section>;
}

const inputClass = 'mt-1 block w-full rounded-md border border-slate-300 bg-white px-2 py-1.5 text-sm text-slate-900';
function priceField(name: string, label: string, value?: number) {
  return <label>{label}
    <input className={inputClass} type="number" min="0" max="1000000000000" step="any" name={name} defaultValue={value} placeholder="未配置" />
  </label>;
}

function PricingDialog({ userId, onClose, onSaved }: { userId: string; onClose: () => void; onSaved?: () => void }) {
  const ref = useRef<HTMLDialogElement>(null);
  const [config, setConfig] = useState<AiModelPricingConfig>();
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);
  useEffect(() => {
    const dialog = ref.current;
    dialog?.showModal();
    const controller = new AbortController();
    const { signal } = controller;
    void getAiModelPricing(userId, signal).then(response => {
      if (signal.aborted) return;
      if (!response.canEdit) throw new Error('仅管理员可修改模型单价配置。');
      setConfig(response.pricing ?? response.defaults ?? { currency: 'CNY', pricing_version: 'v1', by_channel: {} });
    }).catch(problem => {
      if (!signal.aborted) setError(problem instanceof Error ? problem.message : '读取模型单价失败。');
    });
    return () => { controller.abort(); dialog?.close(); };
  }, [userId]);

  async function submit(event: SubmitEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!config || saving) return;
    const form = new FormData(event.currentTarget);
    const by_channel: AiModelPricingConfig['by_channel'] = {};
    for (const key of channels) {
      const prices: Record<string, number> = {};
      for (const [name, value] of form.entries()) {
        if (name.startsWith(key + '.') && value !== '') prices[name.split('.')[1]] = Number(value);
      }
      if (!Object.keys(prices).length) continue;
      if (prices.input_tokens == null || prices.output_tokens == null) {
        setError('请补全 ' + names[key] + ' 的输入和输出单价。');
        return;
      }
      by_channel[key] = { input_tokens: prices.input_tokens, output_tokens: prices.output_tokens, ...prices };
    }
    if (!Object.keys(by_channel).length) {
      setError('请至少配置一个通道的输入和输出单价。');
      return;
    }
    setError('');
    setSaving(true);
    try {
      await saveAiModelPricing(userId, { ...config, currency: form.get('currency') === 'USD' ? 'USD' : 'CNY', by_channel });
      onClose();
      onSaved?.();
    } catch (problem) {
      setError(problem instanceof Error ? problem.message : '保存模型单价失败。');
      setSaving(false);
    }
  }

  const { gemini, gpt } = config?.by_channel ?? {};
  return <dialog ref={ref} aria-label="模型单价设置" onCancel={event => { event.preventDefault(); if (!saving) onClose(); }}
    className="m-auto max-h-[90dvh] w-[min(92vw,32rem)] overflow-y-auto rounded-xl bg-white p-5 text-sm text-slate-800 shadow-xl backdrop:bg-slate-950/40">
    <form className="space-y-4" onSubmit={submit}>
      <h2 className="text-base font-semibold">模型单价设置</h2>
      {!config && !error && <p>正在读取单价…</p>}
      {config && <>
        <div className="flex flex-wrap items-center justify-between gap-2">
          <span>每 100 万（1M）Tokens 单价</span>
          <select aria-label="币种" name="currency" defaultValue={config.currency} className="rounded border border-slate-300 px-2 py-1">
            <option value="CNY">人民币 CNY</option><option value="USD">美元 USD</option>
          </select>
        </div>
        <fieldset className="grid grid-cols-2 gap-3" disabled={saving}>
          <legend className="mb-2 font-semibold">Gemini</legend>
          {priceField('gemini.input_tokens', '输入', gemini?.input_tokens)}
          {priceField('gemini.output_tokens', '输出', gemini?.output_tokens)}
          {priceField('gemini.cache_read_input_tokens', '缓存读取', gemini?.cache_read_input_tokens)}
          {priceField('gemini.cache_creation_input_tokens', '缓存写入', gemini?.cache_creation_input_tokens)}
        </fieldset>
        <fieldset className="grid grid-cols-2 gap-3" disabled={saving}>
          <legend className="mb-2 font-semibold">GPT</legend>
          {priceField('gpt.input_tokens', '输入', gpt?.input_tokens)}
          {priceField('gpt.output_tokens', '输出', gpt?.output_tokens)}
          {priceField('gpt.cached_tokens', '缓存命中', gpt?.cached_tokens)}
          {priceField('gpt.reasoning_tokens', '推理输出', gpt?.reasoning_tokens)}
        </fieldset>
        <p className="text-xs leading-5 text-slate-500">推理输出可填与输出相同的单价。留空表示未配置，免费请填 0。保存后历史任务也会按新单价计算。</p>
      </>}
      {error && <p role="alert" className="text-red-700">{error}</p>}
      <div className="flex justify-end gap-3">
        <button type="button" disabled={saving} onClick={onClose} className="rounded-md border px-4 py-2">取消</button>
        <button type="submit" disabled={!config || saving} className="rounded-md bg-blue-600 px-4 py-2 text-white disabled:opacity-50">{saving ? '保存中…' : '保存'}</button>
      </div>
    </form>
  </dialog>;
}
