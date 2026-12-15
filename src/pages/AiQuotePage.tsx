import { useEffect, useRef, useState, type SubmitEvent } from 'react';
import { Download, FileSpreadsheet, FileText, LoaderCircle, ScanLine, UploadCloud, X } from 'lucide-react';
import {
  AI_QUOTE_MODEL_LABELS,
  AI_QUOTE_REASONING_EFFORT_LABELS,
  DEFAULT_AI_QUOTE_REASONING_EFFORT,
  analyzeDrawings,
  downloadWorkbook,
  isAiQuoteReasoningEffort,
  type AiQuoteModelKey,
  type AiQuoteReasoningEffort,
  type AiQuoteResult,
} from '@/lib/aiQuote';

const panel = 'min-w-0 bg-white';
const action = 'inline-flex items-center justify-center gap-2 rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-blue-700 disabled:cursor-not-allowed disabled:bg-slate-300';
const field = 'mt-2 block w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-normal outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-100';

type QuoteReview = { result: AiQuoteResult; modelKey: AiQuoteModelKey };

function Review({ result, modelKey }: QuoteReview) {
  const { materials, labor, questions, totals } = result;
  return <div className="space-y-5 p-5">
    <div className="flex flex-wrap items-center justify-between gap-3">
      <div className="min-w-0"><h2 className="font-semibold wrap-anywhere">{result.title}</h2>
        <p className="mt-1 text-xs text-slate-500">{result.quantity} 件 · 内部复核稿</p>
        <p className="mt-1 text-xs text-slate-500 wrap-anywhere">分析模型：{result.model}</p>
        {result.reasoningEffort && <p className="mt-1 text-xs text-slate-500">推理强度：{AI_QUOTE_REASONING_EFFORT_LABELS[result.reasoningEffort]}</p>}</div>
      <button type="button" className={action} onClick={() => downloadWorkbook(result, modelKey)}><Download size={16} />下载 Excel</button>
    </div>
    {totals ? <div className="grid grid-cols-2 gap-3 rounded-lg bg-blue-50 p-4 text-xs text-blue-800">
      {[['参考含税含运单价', totals.unitPrice], ['订单参考总价', totals.totalPrice]].map(([label, value]) =>
        <div key={label}>{label}<strong className="mt-1 block text-lg tabular-nums wrap-anywhere">¥{value}</strong></div>)}
    </div> : <p className="rounded-lg bg-amber-50 p-3 text-sm text-amber-900">{result.pricing ? '有待核价或待确认项，暂不提供总价。' : '材料单价已留空，供采购询价。'}</p>}
    {questions.length > 0 && <section className="rounded-lg border border-amber-200 p-4 text-sm text-amber-900">
      <h3 className="font-semibold">待工程确认 · {questions.length}</h3>
      <ol className="mt-2 list-decimal space-y-1 pl-5 wrap-anywhere">{questions.map((q, i) => <li key={i}>{q}</li>)}</ol>
    </section>}
    <section><h3 className="mb-2 text-sm font-semibold">物料清单 · {materials.length}</h3>
      <div className="overflow-x-auto"><table className="w-full text-left text-xs tabular-nums">
        <thead className="bg-slate-50 text-slate-600"><tr><th className="p-2">物料与规格</th><th>用量 / 件</th><th>含税单价</th></tr></thead>
        <tbody>{materials.map((item, i) => <tr key={i} className="border-b border-slate-100">
          <td className="min-w-36 p-2 wrap-anywhere">{item.category} · {item.spec}<p className="mt-1 text-slate-500">{item.brand} · {item.colorOrCode} · {item.note}</p></td>
          <td className="whitespace-nowrap pr-3">{item.cutQty} {item.unit}</td>
          <td className="whitespace-nowrap">{item.unitPrice == null ? '—' : `¥${item.unitPrice}`}<p className="mt-1 text-slate-500">{item.sourceChannel}</p></td>
        </tr>)}</tbody>
      </table></div>
    </section>
    <section><h3 className="mb-2 text-sm font-semibold">加工工艺 · {labor.length}</h3>
      {labor.map((item, i) => <div key={i} className="flex justify-between gap-3 border-b border-slate-100 p-2 text-xs">
        <div className="wrap-anywhere">{item.name}<p className="mt-1 text-slate-500">{item.desc}</p></div>
        <div className="shrink-0 text-right">{item.points} {item.unit} × {item.source === '待人工核价' ? '—' : `¥${item.rate}`}<p className="mt-1 text-slate-500">{item.source}</p></div>
      </div>)}
    </section>
    <p className="text-xs text-slate-500">请在离开页面前下载。工作簿含内部成本和原图，仅供工程复核。</p>
  </div>;
}

export default function AiQuotePage({ userId }: { userId: string }) {
  const [files, setFiles] = useState<File[]>([]);
  const [modelKey, setModelKey] = useState<AiQuoteModelKey | ''>('');
  const [reasoningEffort, setReasoningEffort] = useState<AiQuoteReasoningEffort>(DEFAULT_AI_QUOTE_REASONING_EFFORT);
  const [error, setError] = useState('');
  const [pending, setPending] = useState(false);
  const [review, setReview] = useState<QuoteReview | null>(null);
  const request = useRef<AbortController | null>(null);
  useEffect(() => () => request.current?.abort(), []);

  function updateFiles(next: File[]) {
    if (pending) return;
    if (next.length > 5 || next.reduce((sum, file) => sum + file.size, 0) > 20 * 1024 * 1024) {
      setError('最多上传 5 份图纸，总大小不能超过 20 MB。');
      return;
    }
    if (next.some(file => !file.size || !/\.(pdf|jpe?g|png)$/i.test(file.name))) {
      setError('请上传非空的 PDF、JPG 或 PNG 文件。');
      return;
    }
    setError('');
    setFiles(next);
  }

  async function submit(event: SubmitEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!files.length || !modelKey || request.current || review) return;
    const form = new FormData(event.currentTarget);
    form.set('modelKey', modelKey);
    form.set('reasoningEffort', reasoningEffort);
    files.forEach(file => form.append('drawings', file));
    const controller = new AbortController();
    request.current = controller;
    setPending(true);
    setError('');
    try {
      const result = await analyzeDrawings(userId, form, controller.signal);
      setReview({ result, modelKey });
    } catch (problem) {
      if (!controller.signal.aborted) setError(problem instanceof Error && !(problem instanceof TypeError) ? problem.message : '连接拆图服务失败，请稍后再试。');
    } finally {
      request.current = null;
      setPending(false);
    }
  }

  return <div className="h-full overflow-y-auto bg-white">
    <div className="mx-auto grid min-h-full max-w-7xl lg:grid-cols-[minmax(320px,2fr)_minmax(0,3fr)]">
      <form className={`${panel} border-b border-slate-200 p-4 sm:p-6 lg:border-r lg:border-b-0`} onSubmit={submit}>
        <h2 className="text-base font-semibold">产品资料</h2>
        <p className="mt-1 text-xs leading-5 text-slate-500">每次分析一个产品，可合并同一产品的图纸、照片和询价截图。</p>
        <fieldset disabled={pending || !!review} className="mt-5 min-w-0 space-y-4 disabled:opacity-70">
          <label className="flex cursor-pointer flex-col items-center gap-2 rounded-lg border border-dashed border-blue-300 bg-blue-50/50 p-5 text-center hover:bg-blue-50 focus-within:ring-2 focus-within:ring-blue-500"
            onDragOver={e => e.preventDefault()} onDrop={e => { e.preventDefault(); if (!review) updateFiles([...files, ...e.dataTransfer.files]); }}>
            <UploadCloud className="text-blue-600" size={27} />
            <span className="text-sm font-medium text-blue-700">选择或拖入图纸</span>
            <span className="text-xs leading-5 text-slate-500">PDF、JPG、PNG · 最多 5 份<br />合计不超过 6 页、20 MB</span>
            <input type="file" multiple aria-label="上传图纸" accept=".pdf,.jpg,.jpeg,.png" className="sr-only"
              onChange={e => { updateFiles([...files, ...Array.from(e.target.files ?? [])]); e.target.value = ''; }} />
          </label>
          {files.length > 0 && <ul className="space-y-2">{files.map((file, i) => <li key={i} className="flex items-center gap-2 rounded-md bg-slate-50 px-2 py-1 text-xs">
            <FileText size={15} className="shrink-0 text-slate-500" /><span className="flex-1 truncate" title={file.name}>{file.name}</span>
            <button type="button" aria-label={`移除 ${file.name}`} className="p-1 hover:text-red-600" onClick={() => updateFiles(files.filter((_, index) => i !== index))}><X size={16} /></button>
          </li>)}</ul>}
          <label className="block text-sm font-medium">补充说明（可选）
            <textarea name="notes" rows={4} maxLength={2000} className={field} placeholder="例如：A 端连接器由客户提供，B 端只压接不插壳，随线包装。" />
          </label>
          <label className="block text-sm font-medium">订单数量（件）<input name="quantity" className={field} type="number" min={1} max={1000000} required defaultValue={100} /></label>
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="text-sm font-medium">报价模式<select name="mode" className={field}><option value="estimate">AI 参考估价</option><option value="bom">留空采购价</option></select></label>
            <label className="text-sm font-medium">分析模型
              <select name="modelKey" className={field} required value={modelKey}
                onChange={e => {
                  const value = e.target.value;
                  setModelKey(value === 'gemini' || value === 'gpt' ? value : '');
                }}>
                <option value="" disabled>请选择分析模型</option>
                {Object.entries(AI_QUOTE_MODEL_LABELS).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
              </select>
            </label>
          </div>
          <label className="block text-sm font-medium">推理强度（可选，默认 high）
            <select name="reasoningEffort" className={field} value={reasoningEffort}
              onChange={e => {
                const value = e.target.value;
                if (isAiQuoteReasoningEffort(value)) setReasoningEffort(value);
              }}>
              {Object.entries(AI_QUOTE_REASONING_EFFORT_LABELS).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
            </select>
          </label>
          <p className="text-xs leading-5 text-slate-500">图纸、补充说明和订单数量将经 SHUAI API 转交所选模型服务处理。请确认资料允许外发。材料估价未经查库或联网核实，结果仅供内部复核。重新提交可能再次计费。</p>
          {!review && <button type="submit" disabled={!files.length || !modelKey || pending} className={`${action} w-full`}><ScanLine size={17} />{pending ? '正在分析图纸…' : '开始拆图报价'}</button>}
        </fieldset>
        {review && <button type="button" className={`${action} mt-4 w-full`} onClick={() => setReview(null)}>返回修改资料</button>}
        {error && <p role="alert" className="mt-3 text-sm text-red-700">{error}</p>}
      </form>
      <section aria-label="拆图结果" className={panel}>
        {review ? <Review {...review} /> : <div role="status" className="flex min-h-72 flex-col items-center justify-center gap-3 p-6 text-center lg:min-h-[480px]">
          <div className="rounded-xl bg-blue-50 p-4 text-blue-600">{pending ? <LoaderCircle size={30} className="animate-spin" /> : <FileSpreadsheet size={30} />}</div>
          <h2 className="font-semibold">{pending && modelKey ? `正在使用 ${AI_QUOTE_MODEL_LABELS[modelKey]} 分析图纸` : files.length ? '等待提交拆图分析' : '等待上传产品图纸'}</h2>
          {pending && <p className="text-sm text-slate-500">识别和核价可能需要几分钟，请保持页面打开。</p>}
        </div>}
      </section>
    </div>
  </div>;
}
