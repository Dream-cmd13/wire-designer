// @vitest-environment jsdom
import { afterEach, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { listAiQuoteJobs, type AiQuoteJobDetail, type AiQuoteResult } from '@/lib/aiQuote';
import AiQuotePage from '@/pages/AiQuotePage';

vi.mock('@/lib/supabaseClient', () => ({ supabase: { auth: { getSession: async () => ({
  data: { session: { user: { id: 'eng' }, access_token: 'example' } },
}) } } }));
afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const workbookMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
const result: AiQuoteResult = {
  title: '产品 001', model: 'Gemini · gemini-test', reasoningEffort: 'high', quantity: 350, pricing: true,
  questions: ['核实端子'], materials: [], labor: [], totals: null,
};

function job(overrides: Partial<AiQuoteJobDetail> = {}): AiQuoteJobDetail {
  return {
    id: 'job-1', title: '线束.pdf', fileNames: ['线束.pdf'], pageCount: 3, quantity: 350,
    mode: 'estimate', modelKey: 'gemini', modelLabel: result.model, reasoningEffort: 'high',
    status: 'running', stage: 'analyzing', notes: '', error: null, result: null,
    createdAt: '2026-12-15T00:00:00.000Z', startedAt: '2026-12-15T00:00:02.000Z',
    finishedAt: null, updatedAt: '2026-12-15T00:00:02.000Z', ...overrides,
  };
}

function completed(overrides: Partial<AiQuoteJobDetail> = {}) {
  return job({
    title: result.title, status: 'completed', stage: 'completed', result,
    finishedAt: '2026-12-15T00:00:14.000Z', updatedAt: '2026-12-15T00:00:14.000Z', ...overrides,
  });
}

function mockApi(handler: (query: URLSearchParams, init: RequestInit) => Response | Promise<Response>) {
  const fetchMock = vi.fn(async (url: string, init: RequestInit) => {
    expect(url.split('?')[0]).toBe('/api/ai-quote');
    expect(init).toMatchObject({ cache: 'no-store', redirect: 'error', headers: { Authorization: 'Bearer example' } });
    return handler(new URLSearchParams(url.split('?')[1]), init);
  });
  vi.stubGlobal('fetch', fetchMock);
  return fetchMock;
}

function deferredResponse() {
  let resolve!: (response: Response) => void;
  const promise = new Promise<Response>(finish => { resolve = finish; });
  return { promise, resolve };
}

function upload(name: string) {
  fireEvent.change(screen.getByLabelText('上传图纸'), { target: { files: [new File(['file'], name)] } });
}

function getForm() {
  return {
    submit: screen.getByRole<HTMLButtonElement>('button', { name: '开始拆图报价' }),
    model: screen.getByRole<HTMLSelectElement>('combobox', { name: '分析模型' }),
    mode: screen.getByRole<HTMLSelectElement>('combobox', { name: '报价模式' }),
    effort: screen.getByRole<HTMLSelectElement>('combobox', { name: /推理强度/ }),
    quantity: screen.getByRole<HTMLInputElement>('spinbutton'),
    notes: screen.getByRole<HTMLTextAreaElement>('textbox'),
  };
}

const detail = () => within(screen.getByRole('region', { name: '拆图结果' }));

it('keeps the form editable during background jobs and submits two model variants with retained inputs', async () => {
  const first = deferredResponse();
  const jobs: AiQuoteJobDetail[] = [];
  const forms: FormData[] = [];
  const gemini = job({ status: 'queued', stage: 'queued', startedAt: null });
  const gpt = job({ id: 'job-2', title: 'GPT 任务', modelKey: 'gpt', modelLabel: 'GPT · gpt-test', mode: 'bom', reasoningEffort: 'xhigh' });
  mockApi((query, init) => {
    if (init.method === 'POST') {
      forms.push(init.body as FormData);
      if (forms.length === 1) return first.promise;
      jobs.unshift(gpt);
      return Response.json(gpt, { status: 202 });
    }
    const id = query.get('jobId');
    return Response.json(id ? jobs.find(item => item.id === id) : { jobs });
  });

  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  const form = getForm();
  expect(form.submit.disabled).toBe(true);
  expect(form.model.value).toBe('');
  expect(Array.from(form.effort.options, option => option.value)).toEqual(['none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max']);
  upload('线束.pdf');
  expect(form.submit.disabled).toBe(true);
  fireEvent.change(form.model, { target: { value: 'gemini' } });
  fireEvent.change(form.quantity, { target: { value: '350' } });
  fireEvent.change(form.notes, { target: { value: '按图纸长度裁线' } });
  expect(screen.getByText(/图纸、补充说明和订单数量将经 SHUAI API/).textContent).toContain('重新提交可能再次计费');
  fireEvent.click(form.submit);
  fireEvent.submit(form.submit.closest('form')!);
  await waitFor(() => expect(forms).toHaveLength(1));
  expect(form.submit.disabled).toBe(true);
  expect(form.model.disabled).toBe(false);
  jobs.unshift(gemini);
  first.resolve(Response.json(gemini, { status: 202 }));
  expect(await detail().findByText('等待模型识别')).toBeTruthy();
  expect(form.submit.disabled).toBe(false);
  expect(detail().getByText(/可安全切换其他页面或刷新浏览器/)).toBeTruthy();
  fireEvent.change(form.model, { target: { value: 'gpt' } });
  fireEvent.change(form.mode, { target: { value: 'bom' } });
  fireEvent.change(form.effort, { target: { value: 'xhigh' } });
  fireEvent.click(form.submit);
  expect(await detail().findByRole('heading', { name: 'GPT 任务' })).toBeTruthy();
  expect(detail().getByText('推理强度：超高 (xhigh)')).toBeTruthy();
  expect(form.submit.disabled).toBe(false);
  expect(forms.map(body => body.getAll('modelKey'))).toEqual([['gemini'], ['gpt']]);
  expect(forms.map(body => body.getAll('reasoningEffort'))).toEqual([['high'], ['xhigh']]);
  expect(forms.map(body => body.get('mode'))).toEqual(['estimate', 'bom']);
  for (const body of forms) {
    expect(body.get('notes')).toBe('按图纸长度裁线');
    expect(body.get('quantity')).toBe('350');
    expect((body.get('drawings') as File).name).toBe('线束.pdf');
  }
});

it('restores active jobs, ticks elapsed time, advances stages and refreshes terminal history', async () => {
  const startedAt = new Date(Date.now() - 20_000).toISOString();
  let current = job({ startedAt });
  mockApi(query => Response.json(query.has('jobId') ? current : { jobs: [current] }));
  render(<AiQuotePage userId="eng" />);
  expect(await detail().findByText(/已解析 3 页/)).toBeTruthy();
  expect(detail().getByText('00:20')).toBeTruthy();
  expect(detail().getByRole('list', { name: '拆图进度' }).querySelector('[aria-current=step]')?.textContent).toContain('模型识别图纸');
  current = job({ startedAt, stage: 'building', updatedAt: '2026-12-15T00:00:03.000Z' });
  await waitFor(() => {
    expect(detail().getByText('00:21')).toBeTruthy();
  }, { timeout: 1800 });
  await waitFor(() => {
    expect(detail().getByRole('list', { name: '拆图进度' }).querySelector('[aria-current=step]')?.textContent).toContain('匹配工价与生成 Excel');
  }, { timeout: 2500 });
  current = completed();
  expect(await detail().findByText('核实端子', {}, { timeout: 3000 })).toBeTruthy();
  expect(detail().getByText('00:12')).toBeTruthy();
  expect(screen.getByRole('button', { name: /产品 001.*已完成/ })).toBeTruthy();
}, 10000);

it('recovers from the initial list error and from an interrupted terminal detail request', async () => {
  let failList = true;
  let failDetail = false;
  let current = job();
  mockApi(query => {
    if (query.has('jobId')) {
      return failDetail ? Response.json({ error: '暂时无法读取任务' }, { status: 503 }) : Response.json(current);
    }
    return failList ? new Response(null, { status: 503 }) : Response.json({ jobs: [current] });
  });
  render(<AiQuotePage userId="eng" />);
  expect(await screen.findByRole('alert')).toBeTruthy();
  failList = false;
  fireEvent.click(screen.getByRole('button', { name: '刷新历史记录' }));
  expect(await detail().findByRole('button', { name: '停止等待并取消' })).toBeTruthy();
  current = completed();
  failDetail = true;
  expect(await detail().findByText('暂时无法读取任务', {}, { timeout: 3500 })).toBeTruthy();
  failDetail = false;
  fireEvent.click(detail().getByRole('button', { name: '重试读取任务' }));
  expect(await detail().findByText('核实端子')).toBeTruthy();
  expect(detail().queryByRole('alert')).toBeNull();
}, 7000);

it('switches between history records and downloads with authorization, loading state and error recovery', async () => {
  const latest = completed();
  const failed = job({
    id: 'failed', title: '失败样本', status: 'failed', stage: 'failed',
    error: '模型服务响应超时。', finishedAt: '2026-12-15T00:00:15.000Z',
  });
  const download = deferredResponse();
  let downloads = 0;
  let jobs = [latest, failed];
  mockApi((query, init) => {
    const id = query.get('jobId');
    if (init.method === 'DELETE') {
      jobs = jobs.filter(item => item.id !== id);
      return Response.json({ deleted: true });
    }
    if (query.get('download') === 'workbook') {
      expect(id).toBe(latest.id);
      downloads += 1;
      return downloads === 1 ? download.promise : new Response('xlsx', { headers: { 'Content-Type': workbookMime } });
    }
    return Response.json(id ? jobs.find(item => item.id === id) : { jobs });
  });
  const createObjectURL = vi.fn(() => 'blob:excel');
  vi.stubGlobal('URL', class extends URL {
    static createObjectURL = createObjectURL;
    static revokeObjectURL = vi.fn();
  });
  const filenames: string[] = [];
  vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) {
    filenames.push(this.download);
  });
  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /失败样本.*已失败/ }));
  expect(await detail().findByText('模型服务响应超时。')).toBeTruthy();
  expect(detail().getByText('00:13')).toBeTruthy();
  fireEvent.click(screen.getByRole('button', { name: /产品 001.*已完成/ }));
  fireEvent.click(await detail().findByRole('button', { name: '下载 Excel' }));
  expect(detail().getByRole<HTMLButtonElement>('button', { name: '正在下载…' }).disabled).toBe(true);
  download.resolve(Response.json({ error: '工作簿暂不可用' }, { status: 404 }));
  expect(await detail().findByRole('alert')).toBeTruthy();
  expect(filenames).toEqual([]);
  fireEvent.click(detail().getByRole('button', { name: '下载 Excel' }));
  await waitFor(() => expect(filenames).toEqual(['线束估价-内部复核-350件-gemini.xlsx']));
  expect(createObjectURL).toHaveBeenCalledOnce();
  fireEvent.click(screen.getByRole('button', { name: '删除 产品 001' }));
  expect(await detail().findByText('等待上传产品图纸')).toBeTruthy();
  expect(screen.queryByRole('button', { name: /产品 001.*已完成/ })).toBeNull();
});

it('only sends a cancellation when explicitly requested and leaves other jobs active on unmount', async () => {
  const second = job({ id: 'job-2', title: '第二份图纸' });
  let first = job();
  const pending = deferredResponse();
  const fetchMock = mockApi((query, init) => {
    if (init.method === 'POST') {
      expect(query.get('action')).toBe('cancel');
      expect(query.get('jobId')).toBe(first.id);
      first = job({ status: 'cancelled', stage: 'cancelled', finishedAt: '2026-12-15T00:00:13.000Z' });
      return Response.json(first);
    }
    const id = query.get('jobId');
    if (id === second.id) return pending.promise;
    return Response.json(id ? first : { jobs: [first, second] });
  });
  const mounted = render(<AiQuotePage userId="eng" />);
  fireEvent.click(await detail().findByRole('button', { name: '停止等待并取消' }));
  expect(await detail().findByText(/任务已取消.*上游仍可能计费/)).toBeTruthy();
  fireEvent.click(screen.getByRole('button', { name: /第二份图纸.*进行中/ }));
  await waitFor(() => expect(fetchMock.mock.calls.some(([url]) => url.includes('jobId=job-2'))).toBe(true));
  const secondQuery = fetchMock.mock.calls.find(([url]) => url.includes('jobId=job-2'));
  mounted.unmount();
  expect(secondQuery?.[1].signal?.aborted).toBe(true);
  pending.resolve(Response.json(second));
  expect(fetchMock.mock.calls.filter(([, init]) => init.method === 'POST')).toHaveLength(1);
});

it('rejects unsupported files and allows removing accepted files', async () => {
  mockApi(() => Response.json({ jobs: [] }));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  upload('产品.dwg');
  expect(screen.getByRole('alert').textContent).toContain('PDF');
  upload('产品.jpg');
  const form = getForm();
  fireEvent.change(form.model, { target: { value: 'gemini' } });
  expect(form.submit.disabled).toBe(false);
  fireEvent.click(screen.getByRole('button', { name: '移除 产品.jpg' }));
  expect(form.submit.disabled).toBe(true);
});

it.each([
  [503, null, '暂不可用'],
  [429, '你的拆图任务已达并发上限', '你的拆图任务已达并发上限'],
] as const)('keeps inputs after service error %s without resubmitting', async (status, error, message) => {
  const fetchMock = mockApi((_query, init) => init.method === 'POST'
    ? error ? Response.json({ error }, { status }) : new Response('<html>missing service</html>', { status })
    : Response.json({ jobs: [] }));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  upload('照片.png');
  const form = getForm();
  fireEvent.change(form.model, { target: { value: 'gpt' } });
  fireEvent.change(form.mode, { target: { value: 'bom' } });
  fireEvent.change(form.quantity, { target: { value: '350' } });
  fireEvent.change(form.notes, { target: { value: '按图纸长度裁线' } });
  fireEvent.click(form.submit);
  expect((await screen.findByRole('alert')).textContent).toContain(message);
  expect(screen.getByText('照片.png')).toBeTruthy();
  expect(form.model.value).toBe('gpt');
  expect(form.mode.value).toBe('bom');
  expect(form.quantity.value).toBe('350');
  expect(form.notes.value).toBe('按图纸长度裁线');
  expect(form.submit.disabled).toBe(false);
  expect(fetchMock.mock.calls.filter(([, init]) => init.method === 'POST')).toHaveLength(1);
});

it('rejects a mismatched authenticated session before sending any request', async () => {
  const fetchMock = mockApi(() => Response.json({ jobs: [] }));
  await expect(listAiQuoteJobs('different-user')).rejects.toThrow('请重新登录后再拆图。');
  expect(fetchMock).not.toHaveBeenCalled();
});
