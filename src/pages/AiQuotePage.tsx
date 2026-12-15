import { useCallback, useEffect, useRef, useState, type SubmitEvent } from 'react';
import { Check, Download, FileSpreadsheet, FileText, LoaderCircle, RefreshCw, ScanLine, Trash2, UploadCloud, X } from 'lucide-react';
import {
  AI_QUOTE_JOB_STAGE_LABELS,
  AI_QUOTE_JOB_STATUS_LABELS,
  AI_QUOTE_MODEL_LABELS,
  AI_QUOTE_REASONING_EFFORT_LABELS,
  DEFAULT_AI_QUOTE_REASONING_EFFORT,
  cancelAiQuoteJob,
  deleteAiQuoteJob,
  downloadAiQuoteWorkbook,
  getAiQuoteJob,
  isActiveAiQuoteJob,
  isAiQuoteReasoningEffort,
  listAiQuoteJobs,
  submitAiQuoteJob,
  type AiQuoteJobDetail,
  type AiQuoteJobSummary,
  type AiQuoteModelKey,
  type AiQuoteReasoningEffort,
  type AiQuoteResult,
} from '@/lib/aiQuote';

const panel = 'min-w-0 bg-white';
const action = 'inline-flex items-center justify-center gap-2 rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-blue-700 disabled:cursor-not-allowed disabled:bg-slate-300';
const field = 'mt-2 block w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-normal outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-100';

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

function elapsed(job: AiQuoteJobSummary, currentTime: number) {
  const from = Date.parse(job.startedAt ?? job.createdAt);
  const to = job.finishedAt ? Date.parse(job.finishedAt) : currentTime;
  const seconds = Math.max(0, Math.floor((to - from) / 1000));
  return [Math.floor(seconds / 60), seconds % 60].map(value => String(value).padStart(2, '0')).join(':');
}

function message(problem: unknown) {
  return problem instanceof Error ? problem.message : '拆图服务暂不可用，请稍后再试。';
}

function Status({ job }: { job: AiQuoteJobSummary }) {
  return <span className={`shrink-0 rounded-full px-2 py-0.5 text-xs font-medium ${statusColors[job.status]}`}>
    {AI_QUOTE_JOB_STATUS_LABELS[job.status]}
  </span>;
}

function JobHeading({ job, currentTime }: { job: AiQuoteJobSummary; currentTime: number }) {
  return <div className="min-w-0">
    <div className="flex flex-wrap items-center gap-2">
      <h2 className="font-semibold wrap-anywhere">{job.title}</h2><Status job={job} />
    </div>
    <p className="mt-2 text-xs text-slate-600">{job.quantity} 件 · {modeLabels[job.mode]} · 已解析 {job.pageCount} 页</p>
    <p className="mt-1 text-xs text-slate-600 wrap-anywhere">分析模型：{job.modelLabel}</p>
    <p className="mt-1 text-xs text-slate-600">推理强度：{AI_QUOTE_REASONING_EFFORT_LABELS[job.reasoningEffort]}</p>
    <p className="mt-1 text-xs text-slate-600">已耗时 <time className="font-medium tabular-nums">{elapsed(job, currentTime)}</time></p>
  </div>;
}

function Progress({ job, currentTime, cancelling, onCancel }: {
  job: AiQuoteJobSummary; currentTime: number; cancelling: boolean; onCancel: () => void;
}) {
  const stages = ['解析图纸', AI_QUOTE_JOB_STAGE_LABELS.analyzing, AI_QUOTE_JOB_STAGE_LABELS.building];
  const step = job.stage === 'queued' ? 0 : job.stage === 'building' ? 2 : 1;
  return <div className="space-y-5 p-5 sm:p-6">
    <JobHeading job={job} currentTime={currentTime} />
    <ol aria-label="拆图进度" className="grid gap-2 sm:grid-cols-3">
      {stages.map((label, index) => {
        const done = index === 0 || index < step;
        const current = !done && index === step;
        return <li key={label} aria-current={current ? 'step' : undefined}
          className={`flex items-center gap-2 rounded-lg p-3 text-xs ${current ? 'bg-blue-100 font-semibold text-blue-900' : 'bg-slate-50 text-slate-600'}`}>
          {done ? <Check size={16} className="shrink-0 text-emerald-600" /> : current
            ? <LoaderCircle size={16} className="shrink-0 animate-spin" /> : <span>{index + 1}</span>}
          {label}<span className="sr-only">{done ? '，已完成' : current ? '，进行中' : '，待开始'}</span>
        </li>;
      })}
    </ol>
    {job.stage === 'queued' && <p className="text-sm text-blue-800">{AI_QUOTE_JOB_STAGE_LABELS.queued}</p>}
    <p className="rounded-lg bg-blue-50 p-3 text-sm leading-6 text-blue-900">任务已在云端后台运行，可安全切换其他页面或刷新浏览器，稍后在左侧历史记录中查看结果。</p>
    <div>
      <button type="button" disabled={cancelling} onClick={onCancel}
        className="rounded-lg border border-slate-300 px-3 py-2 text-sm font-medium text-slate-800 hover:bg-slate-50 disabled:opacity-50">
        {cancelling ? '正在取消…' : '停止等待并取消'}
      </button>
      <p className="mt-2 text-xs leading-5 text-slate-600">取消后不再接收本次结果；若请求已送达中转站，上游仍可能计费。</p>
    </div>
  </div>;
}

function Review({ job, result, currentTime, downloading, onDownload }: {
  job: AiQuoteJobSummary; result: AiQuoteResult; currentTime: number; downloading: boolean; onDownload: () => void;
}) {
  const { materials, labor, questions, totals } = result;
  return <div className="space-y-5 p-5">
    <div className="flex flex-wrap items-center justify-between gap-3">
      <JobHeading job={job} currentTime={currentTime} />
      <button type="button" className={action} disabled={downloading} onClick={onDownload}>
        {downloading ? <LoaderCircle size={16} className="animate-spin" /> : <Download size={16} />}
        {downloading ? '正在下载…' : '下载 Excel'}
      </button>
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
    <p className="text-xs text-slate-500">工作簿含内部成本与原图，仅供内部工程复核，可在历史记录中重复下载。</p>
  </div>;
}

export default function AiQuotePage({ userId }: { userId: string }) {
  return <QuoteWorkspace key={userId} userId={userId} />;
}

function QuoteWorkspace({ userId }: { userId: string }) {
  const [files, setFiles] = useState<File[]>([]);
  const [modelKey, setModelKey] = useState<AiQuoteModelKey | ''>('');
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
  const historyRequest = useRef<AbortController | null>(null);
  const detailRequest = useRef<AbortController | null>(null);
  const actionRequest = useRef<AbortController | null>(null);

  const currentDetail = selectedId ? details[selectedId] : null;
  const summary = jobs?.find(job => job.id === selectedId);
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

  function updateFiles(next: File[]) {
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
    if (!files.length || !modelKey || submitRequest.current) return;
    const form = new FormData(event.currentTarget);
    form.set('modelKey', modelKey);
    form.set('reasoningEffort', reasoningEffort);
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
      setSelectedId(job.id);
      reloadHistory();
    } catch (problem) {
      if (!controller.signal.aborted) setError(message(problem));
    } finally {
      submitRequest.current = null;
      if (!controller.signal.aborted) setPending(false);
    }
  }

  return <div className="h-full overflow-y-auto bg-white">
    <div className="mx-auto grid min-h-full max-w-7xl lg:grid-cols-[minmax(320px,2fr)_minmax(0,3fr)]">
      <div className={`${panel} border-b border-slate-200 lg:border-r lg:border-b-0`}>
      <form className="p-4 sm:p-6" onSubmit={submit}>
        <h2 className="text-base font-semibold">产品资料</h2>
        <p className="mt-1 text-xs leading-5 text-slate-500">每次分析一个产品，可合并同一产品的图纸、照片和询价截图。</p>
        <fieldset className="mt-5 min-w-0 space-y-4">
          <label className="flex cursor-pointer flex-col items-center gap-2 rounded-lg border border-dashed border-blue-300 bg-blue-50/50 p-5 text-center hover:bg-blue-50 focus-within:ring-2 focus-within:ring-blue-500"
            onDragOver={e => e.preventDefault()} onDrop={e => { e.preventDefault(); updateFiles([...files, ...e.dataTransfer.files]); }}>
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
            <label className="text-sm font-medium">报价模式<select name="mode" className={field}><option value="estimate">{modeLabels.estimate}</option><option value="bom">{modeLabels.bom}</option></select></label>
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
          <button type="submit" disabled={!files.length || !modelKey || pending} className={`${action} w-full`}><ScanLine size={17} />{pending ? '正在上传并解析图纸…' : '开始拆图报价'}</button>
        </fieldset>
        {error && <p role="alert" className="mt-3 text-sm text-red-700">{error}</p>}
      </form>
      <section aria-labelledby="ai-quote-history" className="border-t border-slate-200 p-4 sm:p-6">
        <div className="flex items-center justify-between gap-2">
          <h2 id="ai-quote-history" className="text-base font-semibold">历史拆图记录</h2>
          <button type="button" aria-label="刷新历史记录" className="rounded-md p-2 text-slate-600 hover:bg-slate-100"
            onClick={() => { void refreshHistory(jobs === null); if (selectedId) void loadDetail(selectedId); }}>
            <RefreshCw size={16} />
          </button>
        </div>
        {historyError && <p role="alert" className="mt-2 text-sm text-red-700">{historyError}</p>}
        {!jobs && !historyError && <p role="status" className="mt-2 text-sm text-slate-500">正在读取历史记录…</p>}
        {jobs?.length === 0 && <p className="mt-2 text-sm text-slate-500">暂无拆图记录</p>}
        <ul className="mt-2 space-y-2">
          {jobs?.map(job => <li key={job.id}
            className={`flex items-center rounded-lg border ${job.id === selectedId ? 'border-blue-300 bg-blue-50' : 'border-slate-200 hover:bg-slate-50'}`}>
            <button type="button" aria-pressed={job.id === selectedId} onClick={() => { setSelectedId(job.id); setCurrentTime(Date.now()); }}
              className="min-w-0 flex-1 rounded-lg p-3 text-left">
              <span className="flex items-start justify-between gap-2">
                <span className="truncate text-sm font-medium" title={job.title}>{job.title}</span><Status job={job} />
              </span>
              <span className="mt-1 block truncate text-xs text-slate-600">{job.modelLabel} · {job.quantity} 件 · {modeLabels[job.mode]}</span>
              <span className="mt-1 block text-xs tabular-nums text-slate-600">{dateFormat.format(new Date(job.createdAt))} · {elapsed(job, currentTime)}</span>
            </button>
            {!isActiveAiQuoteJob(job) && <button type="button" aria-label={`删除 ${job.title}`} disabled={busyAction !== null}
              className="mr-2 rounded-md p-2 text-slate-500 hover:bg-red-50 hover:text-red-700 disabled:opacity-50"
              onClick={() => { void runAction(job, 'delete'); }}><Trash2 size={16} /></button>}
          </li>)}
        </ul>
      </section>
      </div>
      <section aria-label="拆图结果" className={panel}>
        {detailError && detailError.id === selectedId && <div className="flex flex-wrap items-center gap-3 px-5 pt-4 text-sm">
          <p role="alert" className="text-red-700">{detailError.message}</p>
          {selectedId && detailError.source === 'read' && <button type="button" className="font-medium text-blue-700 hover:underline"
            onClick={() => { void loadDetail(selectedId); }}>重试读取任务</button>}
        </div>}
        {selected && isActiveAiQuoteJob(selected) && <Progress job={selected} currentTime={currentTime}
          cancelling={busyAction?.id === selected.id && busyAction.type === 'cancel'} onCancel={() => { void runAction(selected, 'cancel'); }} />}
        {selected?.status === 'completed' && currentDetail?.result && <Review job={selected} result={currentDetail.result} currentTime={currentTime}
          downloading={busyAction?.id === selected.id && busyAction.type === 'download'} onDownload={() => { void runAction(selected, 'download'); }} />}
        {(selected?.status === 'failed' || selected?.status === 'cancelled') && <div className="space-y-4 p-5 sm:p-6">
          <JobHeading job={selected} currentTime={currentTime} />
          <p className="rounded-lg bg-slate-50 p-3 text-sm text-slate-700">{selected.status === 'cancelled'
            ? '任务已取消，若请求已送达中转站，上游仍可能计费。'
            : currentDetail?.error || '报价任务未能完成。'}</p>
          <p className="text-sm text-slate-600">请核对中转站用量后，在左侧调整参数并重新提交。</p>
        </div>}
        {selected?.status === 'completed' && !currentDetail?.result && detailError?.id !== selectedId
          && <p role="status" className="p-5 text-sm text-slate-500">正在读取复核稿…</p>}
        {!selectedId && <div className="flex min-h-72 flex-col items-center justify-center gap-3 p-6 text-center lg:min-h-[480px]">
          <div className="rounded-xl bg-blue-50 p-4 text-blue-600"><FileSpreadsheet size={30} /></div>
          <h2 className="font-semibold">{files.length ? '等待提交拆图分析' : '等待上传产品图纸'}</h2>
          <p className="text-sm text-slate-500">提交产品图纸，或从历史记录查看进度与复核稿。</p>
        </div>}
      </section>
    </div>
  </div>;
}
