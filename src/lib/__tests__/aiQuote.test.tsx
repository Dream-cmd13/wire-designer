// @vitest-environment jsdom
import { readFileSync } from 'node:fs';
import { afterEach, expect, it, vi } from 'vitest';
import { act, cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { strToU8, zipSync } from 'fflate';
import {
  fetchAiQuotePageBlob,
  listAiQuoteJobRevisions,
  listAiQuoteJobs,
  type AiQuoteJobDetail,
  type AiQuoteResult,
  type AiQuoteRevisionPayload,
  type ExtendedLaborRateItem,
} from '@/lib/aiQuote';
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

function mockApi(handler: (query: URLSearchParams, init: RequestInit) => Response | Promise<Response>, projectRequests = false) {
  const fetchMock = vi.fn(async (url: string, init: RequestInit) => {
    expect(url).toBe('/api/ai-quote');
    expect(init.method).toBe('POST');
    expect(init).toMatchObject({ cache: 'no-store', redirect: 'error', headers: { Authorization: 'Bearer example' } });
    const params = new URLSearchParams();
    if (typeof init.body === 'string') {
      const parsed = JSON.parse(init.body) as Record<string, unknown>;
      if (typeof parsed.action === 'string') params.set('action', parsed.action);
      if (typeof parsed.jobId === 'string') params.set('jobId', parsed.jobId);
    }
    if (params.get('action') === 'list-projects' && !projectRequests) return Response.json({ projects: [] });
    return handler(params, init);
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

it('管理员保存单价后重新读取当前报价的费用', async () => {
  const prevShowModal = Object.getOwnPropertyDescriptor(HTMLDialogElement.prototype, 'showModal');
  const prevClose = Object.getOwnPropertyDescriptor(HTMLDialogElement.prototype, 'close');
  Object.defineProperty(HTMLDialogElement.prototype, 'showModal', {
    configurable: true,
    value(this: HTMLDialogElement) { this.setAttribute('open', ''); },
  });
  Object.defineProperty(HTMLDialogElement.prototype, 'close', {
    configurable: true,
    value(this: HTMLDialogElement) { this.removeAttribute('open'); },
  });
  try {
    let saved = false;
    mockApi(query => {
      switch (query.get('action')) {
        case 'list': return Response.json({ jobs: [completed()] });
        case 'get-model-pricing': return Response.json({ canEdit: true, pricing: {
          currency: 'CNY', pricing_version: 'v1', by_channel: { gemini: { input_tokens: 1, output_tokens: 2 } },
        } });
        case 'save-model-pricing':
          saved = true;
          return Response.json({ canEdit: true });
        case 'get': return Response.json(completed({ runMetrics: {
          wallMs: 1100, usage: { input_tokens: 1000 }, usagePartial: false, byChannel: {},
          estimatedCost: { enabled: true, currency: 'CNY', pricing_version: 'v1', by_channel: {},
            amount: saved ? 0.004 : 0.001, partial: false },
        } }));
        default: throw new Error('未知操作');
      }
    });
    render(<AiQuotePage userId="eng" userRole="admin" />);
    fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));
    expect(await screen.findByText('¥0.0010')).toBeTruthy();
    fireEvent.click(screen.getByText('单价设置'));
    const gemini = within(await screen.findByRole('group', { name: 'Gemini' }));
    fireEvent.change(gemini.getByLabelText('输入'), { target: { value: '4' } });
    fireEvent.click(screen.getByText('保存'));
    expect(await screen.findByText('¥0.0040')).toBeTruthy();
  } finally {
    if (prevShowModal) Object.defineProperty(HTMLDialogElement.prototype, 'showModal', prevShowModal);
    else delete (HTMLDialogElement.prototype as Partial<HTMLDialogElement>).showModal;
    if (prevClose) Object.defineProperty(HTMLDialogElement.prototype, 'close', prevClose);
    else delete (HTMLDialogElement.prototype as Partial<HTMLDialogElement>).close;
  }
});

it('uploads groups in order and resumes a partially failed project, then synchronizes prices and downloads Excel', async () => {
  const material = { materialKey: 'v2:blue', materialCode: 'M01', colorOrCode: 'BU', spec: 'UL1332 28AWG', unit: 'PCS', brand: '', customerSupplied: false,
    unitPrice: 1, confidence: 'C', sourceChannel: 'AI', partNos: ['0449'], jobIds: ['drawing-1'], orderQty: '200', setNetQty: '1', setCutQty: '1' };
  const first = { ...completed({ id: 'drawing-1' }), partNo: '0449', itemKey: 'P01', itemOrder: 1, qtyPerSet: 2, included: true };
  const second = { ...job({ id: 'drawing-2', status: 'failed', stage: 'failed', error: '模拟失败' }),
    partNo: '0450', itemKey: 'P02', itemOrder: 2, qtyPerSet: 1, included: false };
  const initial = { id: 'project-1', name: '机械臂', status: 'draft', stage: 'draft', quantityMode: 'set', setQuantity: 100,
    modelLabel: 'Gemini', createdAt: '2026-12-15T00:00:00Z', updatedAt: '2026-12-15T00:00:00Z',
    itemCount: 0, completedCount: 0, failedCount: 0, revisionCount: 0, hasWorkbook: false, items: [], summary: null, aggregatedBom: [] };
  const summary = { totals: { unitPrice: '10', totalWithExtra: '1000', hasHoldItems: false,
    totalMaterialCost: '200', totalLaborCost: '50' }, questions: [], auditFindings: [],
    evidenceSummary: { A: 0, B: 0, C: 1 }, items: [] };
  let current: Record<string, unknown> = initial;
  const forms: FormData[] = [];
  const actions: string[] = [];
  let uploads = 0;
  const createUrl = vi.fn(() => 'blob:project');
  const clicked = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => undefined);
  const testUrl = class extends URL {
    static createObjectURL = createUrl;
    static revokeObjectURL = vi.fn();
  };
  vi.stubGlobal('URL', testUrl);
  mockApi((query, init) => {
    const action = query.get('action') ?? 'upload';
    actions.push(action);
    const payload = typeof init.body === 'string' ? JSON.parse(init.body) : null;
    switch (action) {
      case 'list': return Response.json({ jobs: [] });
      case 'list-projects': return Response.json({ projects: current === initial ? [] : [current] });
      case 'get-project': return Response.json(current);
      case 'create-project':
        expect(payload).toMatchObject({ name: '机械臂', quantityMode: 'set', setQuantity: 100, reasoningEffort: 'high' });
        return Response.json(initial, { status: 201 });
      case 'upload':
        forms.push(init.body as FormData);
        uploads += 1;
        return Response.json(uploads === 1 ? first : second, { status: 201 });
      case 'start-project':
        expect(uploads).toBe(2);
        current = { ...initial, status: 'partial_failed', stage: 'partial_failed', itemCount: 2,
          completedCount: 1, failedCount: 1, items: [first, second] };
        return Response.json(current, { status: 202 });
      case 'retry-project-item':
        expect(payload.jobId).toBe(second.id);
        current = { ...current, revisionCount: 1, status: 'completed', stage: 'completed', failedCount: 0, completedCount: 2,
          items: [first, { ...second, status: 'completed', stage: 'completed', error: null, result }], summary, hasWorkbook: true, aggregatedBom: [material, { ...material, materialCode: 'M02', colorOrCode: 'WH', materialKey: 'v2:white' }] };
        return Response.json(current, { status: 202 });
      case 'revise-project-prices':
        expect(payload.updates).toHaveLength(1);
        expect(payload).toMatchObject({ projectId: 'project-1', expectedRevision: 1, updates: [{ materialKey: 'v2:blue', unitPrice: 2 }] });
        current = { ...current, revisionCount: 2, aggregatedBom: [{ ...material, unitPrice: 2, sourceChannel: '人工修订', confidence: 'A' }] };
        return Response.json(current);
      case 'download-project': return new Response('workbook', { headers: { 'Content-Type': workbookMime } });
      default: return new Response(null, { status: 400 });
    }
  }, true);
  render(<AiQuotePage userId="eng" />);
  fireEvent.click(screen.getByRole('button', { name: '项目批量' }));
  expect(screen.getByRole<HTMLSelectElement>('combobox', { name: '计价方式' }).value).toBe('set');
  expect(screen.getByLabelText<HTMLInputElement>('订单套数').value).toBe('100');
  const input = screen.getByLabelText('选择多份图纸');
  fireEvent.change(input, { target: { files: Array.from({ length: 31 }, (_, i) => new File(['drawing'], i + '.png')) } });
  expect((await screen.findByRole('alert')).textContent).toContain('31 张子图，单个项目最多 30 张');
  fireEvent.change(screen.getByLabelText('项目名称'), { target: { value: '机械臂' } });
  fireEvent.change(input, { target: { files: [new File(['drawing'], '0449+产品.png'), new File(['drawing'], '0450.png')] } });
  fireEvent.change((await screen.findAllByLabelText('追加同产品文件'))[0], { target: { files: [new File(['photo'], '近照.jpg')] } });
  fireEvent.change(screen.getAllByLabelText('每套根数')[0], { target: { value: '2' } });
  fireEvent.change(screen.getAllByLabelText('装机状态')[1], { target: { value: 'reference' } });
  fireEvent.click(screen.getByRole('button', { name: '上传并启动项目' }));
  fireEvent.click(await detail().findByRole('button', { name: '重试此图' }));
  expect(forms[0].getAll('drawings')).toHaveLength(2);
  expect(forms[0].get('qtyPerSet')).toBe('2');
  expect(forms[1].get('included')).toBe('false');
  expect(actions.filter(action => ['create-project', 'upload', 'start-project'].includes(action)))
    .toEqual(['create-project', 'upload', 'upload', 'start-project']);
  await waitFor(() => expect(detail().getByRole<HTMLButtonElement>('button', { name: '下载整套 Excel' }).disabled).toBe(false));
  fireEvent.click(detail().getByRole('button', { name: '整套汇总 BOM' }));
  fireEvent.click(detail().getByRole('button', { name: '同料一键改价' }));
  expect(detail().getByLabelText('UL1332 28AWG WH M02 客供')).toBeTruthy();
  fireEvent.change(detail().getByLabelText('UL1332 28AWG BU M01 单价'), { target: { value: '2' } });
  expect(detail().getByText('影响 1 张子图')).toBeTruthy();
  fireEvent.click(detail().getByRole('button', { name: '保存并同步重算整套 Excel' }));
  await detail().findByText('人工修订 · A');
  fireEvent.click(detail().getByRole('button', { name: '下载整套 Excel' }));
  await waitFor(() => expect(clicked).toHaveBeenCalledTimes(1));
  expect(actions).toContain('download-project');
});



it('keeps the form editable during background jobs and submits two model variants with retained inputs', async () => {
  const first = deferredResponse();
  const jobs: AiQuoteJobDetail[] = [];
  const forms: FormData[] = [];
  const gemini = job({ status: 'queued', stage: 'queued', startedAt: null, reasoningEffort: 'high' });
  const gpt = job({ id: 'job-2', title: 'GPT 任务', modelKey: 'gpt', modelLabel: 'GPT · gpt-test', mode: 'bom', reasoningEffort: 'xhigh' });
  mockApi((query, init) => {
    if (!query.get('action')) {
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
  expect(screen.getByText('请先完成：上传至少 1 份图纸')).toBeTruthy();
  expect(form.model.value).toBe('gemini');
  expect(form.effort.value).toBe('high');
  expect(Array.from(form.effort.options, option => option.value)).toEqual(['none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max']);
  upload('线束.pdf');
  expect(form.submit.disabled).toBe(false);
  expect(screen.queryByText(/请先完成/)).toBeNull();
  fireEvent.change(form.quantity, { target: { value: '350' } });
  fireEvent.change(form.notes, { target: { value: '按图纸长度裁线' } });
  expect(screen.getByText(/请确认上传资料允许用于 AI 分析/)).toBeTruthy();
  expect(screen.queryByText(/SHUAI API/)).toBeNull();
  fireEvent.change(screen.getByRole('combobox', { name: '反方复核模型' }), { target: { value: 'gpt' } });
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
  fireEvent.change(screen.getByRole('combobox', { name: '分析深度' }), { target: { value: 'fast' } });
  expect(screen.queryByRole('combobox', { name: '反方复核模型' })).toBeNull();
  fireEvent.click(form.submit);
  expect(await detail().findByRole('heading', { name: 'GPT 任务' })).toBeTruthy();
  expect(detail().getByText('推理强度：超高 (xhigh)')).toBeTruthy();
  expect(form.submit.disabled).toBe(false);
  expect(forms.map(body => body.getAll('modelKey'))).toEqual([['gemini'], ['gpt']]);
  expect(forms.map(body => body.getAll('reasoningEffort'))).toEqual([['high'], ['xhigh']]);
  expect(forms.map(body => body.get('analysisDepth'))).toEqual(['deep', 'fast']);
  expect(forms.map(body => body.get('criticModelKey'))).toEqual(['gpt', 'same']);
  expect(forms.map(body => body.get('mode'))).toEqual(['estimate', 'bom']);
  for (const body of forms) {
    expect(body.get('notes')).toBe('按图纸长度裁线');
    expect(body.get('quantity')).toBe('350');
    expect((body.get('drawings') as File).name).toBe('线束.pdf');
  }
});

it('shows the failed stage and resubmits the retained drawing at the chosen reasoning effort', async () => {
  const failed = job({
    status: 'failed', stage: 'failed', failedStage: 'analyzing', reasoningEffort: 'max', error: '模型服务响应中断。',
  });
  const forms: FormData[] = [];
  const first = deferredResponse();
  mockApi((query, init) => {
    if (init.body instanceof FormData) {
      forms.push(init.body);
      return forms.length === 1 ? first.promise : Response.json(job({ id: 'retry', reasoningEffort: 'medium' }), { status: 202 });
    }
    return Response.json(query.has('jobId') ? failed : { jobs: [failed] });
  });
  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /线束.pdf.*已失败/ }));
  expect(await detail().findByText('失败阶段：模型识别图纸')).toBeTruthy();
  expect(detail().queryByRole('button', { name: '立即重试' })).toBeNull();
  upload('保留图纸.pdf');
  expect(detail().getByRole('button', { name: '降为中等推理重试' })).toBeTruthy();
  fireEvent.change(getForm().effort, { target: { value: 'xhigh' } });
  fireEvent.change(getForm().quantity, { target: { value: '350' } });
  fireEvent.change(getForm().notes, { target: { value: '保留补充要求' } });
  fireEvent.click(detail().getByRole('button', { name: '立即重试' }));
  await waitFor(() => expect(forms).toHaveLength(1));
  expect(forms[0].get('reasoningEffort')).toBe('xhigh');
  expect(detail().queryByRole('button', { name: '降为中等推理重试' })).toBeNull();
  first.resolve(Response.json({ error: '暂时无法提交。' }, { status: 503 }));
  fireEvent.click(await detail().findByRole('button', { name: '降为中等推理重试' }));
  await waitFor(() => expect(forms).toHaveLength(2));
  expect(forms[1].get('reasoningEffort')).toBe('medium');
  expect(getForm().effort.value).toBe('medium');
  for (const form of forms) {
    expect((form.get('drawings') as File).name).toBe('保留图纸.pdf');
    expect(form.get('quantity')).toBe('350');
    expect(form.get('notes')).toBe('保留补充要求');
  }
});

it('shows the audit failure reason with the retained initial result', async () => {
  const current = completed({ result: {
    ...result,
    evidenceSummary: {
      analysisDepth: 'deep', criticModelLabel: 'GPT', catalogCount: 0, historicalCount: 0, verifiedWebCount: 0,
      materialCounts: { A: 0, B: 0, C: 0, muted: 0 }, materialCostByGrade: { A: 0, B: 0, C: 0 },
      pendingMaterialCount: 0, cGradeCostRatio: 0, cGradeRiskLevel: 'low', laborCounts: { A: 0, B: 0, C: 0 },
      webSearch: { provider: null, status: 'unconfigured', queriedCount: 0, hitCount: 0 },
      audit: { status: 'failed', overallVerdict: null, summary: '模型服务响应超时。',
        findingCounts: { blocker: 0, warning: 0, info: 0 } },
    },
  } });
  mockApi(query => Response.json(query.has('jobId') ? current : { jobs: [current] }));
  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));
  const board = await detail().findByRole('region', { name: '证据分级与风控看板' });
  const warning = within(within(board).getByRole('status'));
  expect(warning.getByText(/已保留初版拆图结果，可先人工复核或重新提交/)).toBeTruthy();
  expect(warning.getByText('模型服务响应超时。')).toBeTruthy();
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

it('shows five steps and marks the active deep review stage', async () => {
  const current = job({ analysisDepth: 'deep', stage: 'auditing' });
  mockApi(query => Response.json(query.has('jobId') ? current : { jobs: [current] }));
  render(<AiQuotePage userId="eng" />);
  await detail().findByRole('list', { name: '拆图进度' });
  const steps = within(detail().getByRole('list', { name: '拆图进度' })).getAllByRole('listitem');
  expect(steps).toHaveLength(5);
  expect(steps[2].textContent).toContain('核查物料参考行情');
  expect(steps[3].getAttribute('aria-current')).toBe('step');
  expect(steps[3].textContent).toContain('反方复核与核验');
});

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
  expect(screen.getByRole('button', { name: '重试' })).toBeTruthy();
  failList = false;
  fireEvent.click(screen.getByRole('button', { name: '重试' }));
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
  mockApi((query) => {
    const id = query.get('jobId');
    if (query.get('action') === 'delete') {
      jobs = jobs.filter(item => item.id !== id);
      return Response.json({ deleted: true });
    }
    if (query.get('action') === 'download') {
      expect(id).toBe(latest.id);
      downloads += 1;
      return downloads === 1 ? download.promise : new Response('xlsx', { headers: { 'Content-Type': workbookMime } });
    }
    return Response.json(id ? jobs.find(item => item.id === id) : { jobs });
  });
  const createObjectURL = vi.fn(() => 'blob:excel');
  const revokeObjectURL = vi.fn();
  vi.stubGlobal('URL', class extends URL {
    static createObjectURL = createObjectURL;
    static revokeObjectURL = revokeObjectURL;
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
  expect(screen.getByRole('alertdialog')).toBeTruthy();
  expect(screen.getByText('确认删除拆图记录“产品 001”？此操作不可撤销。')).toBeTruthy();
  fireEvent.click(screen.getByRole('button', { name: '取消' }));
  expect(screen.queryByRole('alertdialog')).toBeNull();
  expect(screen.getByRole('button', { name: /产品 001.*已完成/ })).toBeTruthy();
  fireEvent.click(screen.getByRole('button', { name: '删除 产品 001' }));
  fireEvent.click(screen.getByRole('button', { name: '确认删除' }));
  expect(await detail().findByText('等待上传产品图纸')).toBeTruthy();
  expect(screen.queryByRole('button', { name: /产品 001.*已完成/ })).toBeNull();
  await waitFor(() => expect(revokeObjectURL).toHaveBeenCalledWith('blob:excel'), { timeout: 2000 });
});

it('only sends a cancellation when explicitly requested and leaves other jobs active on unmount', async () => {
  const second = job({ id: 'job-2', title: '第二份图纸' });
  let first = job();
  const pending = deferredResponse();
  const fetchMock = mockApi((query) => {
    if (query.get('action') === 'cancel') {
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
  expect(screen.getByRole('alertdialog')).toBeTruthy();
  expect(fetchMock.mock.calls.filter(([, init]) => typeof init.body === 'string' && init.body.includes('"action":"cancel"'))).toHaveLength(0);
  fireEvent.click(screen.getByRole('button', { name: '继续等待' }));
  expect(screen.queryByRole('alertdialog')).toBeNull();
  expect(fetchMock.mock.calls.filter(([, init]) => typeof init.body === 'string' && init.body.includes('"action":"cancel"'))).toHaveLength(0);
  fireEvent.click(detail().getByRole('button', { name: '停止等待并取消' }));
  fireEvent.click(screen.getByRole('button', { name: '确认取消' }));
  expect(await detail().findByText('任务已取消。')).toBeTruthy();
  fireEvent.click(screen.getByRole('button', { name: /第二份图纸.*进行中/ }));
  await waitFor(() => expect(fetchMock.mock.calls.some(([, init]) => typeof init.body === 'string' && init.body.includes('"jobId":"job-2"'))).toBe(true));
  const secondQuery = fetchMock.mock.calls.find(([, init]) => typeof init.body === 'string' && init.body.includes('"jobId":"job-2"'));
  mounted.unmount();
  expect(secondQuery?.[1].signal?.aborted).toBe(true);
  pending.resolve(Response.json(second));
  expect(fetchMock.mock.calls.filter(([, init]) => typeof init.body === 'string' && init.body.includes('"action":"cancel"'))).toHaveLength(1);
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

function drawings(count: number) {
  return Array.from({ length: count }, (_, index) => new File(['drawing'], '图纸' + (index + 1) + '.pdf'));
}

function drawingZip(name: string, count: number) {
  const entries = Object.fromEntries(drawings(count).map(file => [file.name, strToU8('drawing')]));
  return new File([zipSync({ ...entries, 'readme.txt': strToU8('ignored') })], name);
}

function chooseDrawings(label: string, files: File[]) {
  fireEvent.change(screen.getByLabelText(label), { target: { files } });
}

function folderFiles(name: string, files: File[]) {
  for (const file of files) Object.defineProperty(file, 'webkitRelativePath', { value: name + '/子目录/' + file.name });
  return files;
}

function folderDrop(name: string, files: File[]) {
  const children = files.map(file => ({
    name: file.name, isFile: true, isDirectory: false, file: (receive: (value: File) => void) => receive(file),
  }));
  const reader = vi.fn()
    .mockImplementationOnce((receive: (value: typeof children) => void) => receive(children))
    .mockImplementation((receive: (value: typeof children) => void) => receive([]));
  return { files: [], items: [{
    kind: 'file',
    webkitGetAsEntry: () => ({ name, isDirectory: true, isFile: false, createReader: () => ({ readEntries: reader }) }),
  }] };
}

it('keeps supported files in single mode when a mixed drop also contains hidden and unsupported files', async () => {
  mockApi(() => Response.json({ jobs: [] }));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  const drop = screen.getByRole('group', { name: '单品图纸拖放区' });
  const files = [new File(['x'], '图纸.pdf'), new File(['x'], '.hidden.pdf'), new File(['x'], '说明.txt')];
  fireEvent.drop(drop, { dataTransfer: { files } });
  await screen.findByText('已导入 1 份图纸，跳过 2 个非图纸或隐藏文件。');
  expect(screen.getByRole('button', { name: '单品拆图', pressed: true })).toBeTruthy();
  expect(screen.getByRole('button', { name: '移除 图纸.pdf' })).toBeTruthy();
  expect(screen.queryByRole('button', { name: '移除 .hidden.pdf' })).toBeNull();
});

it.each([
  ['drop', '图纸1'],
  ['zip', '线束归档'],
  ['folder picker', '线束文件夹'],
  ['folder drop', '成套图纸'],
])('prefills eight drawings and a project name when single mode imports a %s', async (source, projectName) => {
  mockApi(() => Response.json({ jobs: [] }));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  const drop = screen.getByRole('group', { name: '单品图纸拖放区' });
  if (source === 'drop') fireEvent.drop(drop, { dataTransfer: { files: drawings(8) } });
  if (source === 'zip') chooseDrawings('上传图纸', [drawingZip(projectName + '.zip', 8)]);
  if (source === 'folder picker') {
    expect(screen.getByLabelText('上传图纸文件夹').hasAttribute('webkitdirectory')).toBe(true);
    chooseDrawings('上传图纸文件夹', folderFiles(projectName, drawings(8)));
  }
  if (source === 'folder drop') fireEvent.drop(drop, { dataTransfer: folderDrop(projectName, drawings(8)) });
  await screen.findByText(/已自动切换为项目批量模式。已导入 8 份图纸/);
  expect(screen.getByRole('button', { name: '项目批量', pressed: true })).toBeTruthy();
  expect(screen.getByLabelText<HTMLInputElement>('项目名称').value).toBe(projectName);
  expect(screen.getAllByRole('textbox', { name: '图号' })).toHaveLength(8);
  expect(screen.queryByRole('alert')).toBeNull();
});

it('switches when cumulative selections exceed five files or a combined 20 MB', async () => {
  mockApi(() => Response.json({ jobs: [] }));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  const files = drawings(6);
  chooseDrawings('上传图纸', files.slice(0, 4));
  chooseDrawings('上传图纸', files.slice(4));
  await screen.findByText(/已自动切换为项目批量模式。已导入 6 份图纸/);
  fireEvent.click(screen.getByRole('button', { name: '单品拆图' }));
  const oversizedTogether = drawings(2);
  for (const file of oversizedTogether) Object.defineProperty(file, 'size', { value: 11 * 1024 * 1024 });
  chooseDrawings('上传图纸', [oversizedTogether[0]]);
  chooseDrawings('上传图纸', [oversizedTogether[1]]);
  await screen.findByText(/已自动切换为项目批量模式。已导入 2 份图纸/);
  expect(screen.getAllByRole('textbox', { name: '图号' })).toHaveLength(8);
});

it('manually moves drawings into an existing batch and preserves its project options', async () => {
  mockApi(() => Response.json({ jobs: [] }));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  fireEvent.click(screen.getByRole('button', { name: '项目批量' }));
  fireEvent.change(screen.getByLabelText('项目名称'), { target: { value: '原有项目' } });
  fireEvent.change(screen.getByLabelText('项目备注'), { target: { value: '原有备注' } });
  chooseDrawings('选择多份图纸', [new File(['drawing'], '原有子图.pdf')]);
  await screen.findByText(/已导入 1 份图纸/);
  fireEvent.click(screen.getByRole('button', { name: '单品拆图' }));
  chooseDrawings('上传图纸', drawings(2));
  fireEvent.click(screen.getByRole('button', { name: '按多款产品转为项目批量' }));
  await screen.findByText(/已转为项目批量模式。已导入 2 份图纸/);
  expect(screen.getByLabelText<HTMLInputElement>('项目名称').value).toBe('原有项目');
  expect(screen.getByLabelText<HTMLTextAreaElement>('项目备注').value).toBe('原有备注');
  expect(screen.getAllByRole('textbox', { name: '图号' })).toHaveLength(3);
  fireEvent.click(screen.getByRole('button', { name: '单品拆图' }));
  expect(screen.queryByRole('button', { name: '移除 图纸1.pdf' })).toBeNull();
});

it('shows the combined batch count and keeps single-mode drawings if transfer exceeds 30', async () => {
  mockApi(() => Response.json({ jobs: [] }));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  fireEvent.click(screen.getByRole('button', { name: '项目批量' }));
  chooseDrawings('选择多份图纸', drawings(30));
  await screen.findByText(/已导入 30 份图纸/);
  fireEvent.click(screen.getByRole('button', { name: '单品拆图' }));
  chooseDrawings('上传图纸', drawings(2));
  fireEvent.click(screen.getByRole('button', { name: '按多款产品转为项目批量' }));
  expect((await screen.findByRole('alert')).textContent).toContain('共有 32 张子图，单个项目最多 30 张');
  expect(screen.getByRole('button', { name: '单品拆图', pressed: true })).toBeTruthy();
  expect(screen.getByRole('button', { name: '移除 图纸2.pdf' })).toBeTruthy();
});

it('imports ZIP, real 7z and a dropped directory into batch mode and names non-drawing skips', async () => {
  const api = mockApi(() => Response.json({ jobs: [] }));
  const sevenZipWasm = Uint8Array.from(readFileSync('node_modules/7z-wasm/7zz.wasm'));
  vi.stubGlobal('fetch', (url: string, init: RequestInit) =>
    url === '/ai-quote-archive/7zz.wasm' ? Promise.resolve(new Response(sevenZipWasm)) : api(url, init));
  render(<AiQuotePage userId="eng" />);
  await screen.findByText('暂无拆图记录');
  fireEvent.click(screen.getByRole('button', { name: '项目批量' }));
  chooseDrawings('上传压缩包 (ZIP/RAR/7z)', [drawingZip('主项目.zip', 2)]);
  await screen.findByText(/已导入 2 份图纸（来自「主项目」，跳过 1 个非图纸文件）/);
  const archive = 'N3q8ryccAARoO2twkgAAAAAAAAAhAAAAAAAAAAJBEwTgACYAGV0AEpQEhHCtpMcnhYKHo0XIgRkfIPHeTWQgAAAAAIEzB64P0B3SfJ8/R0EtHqDWohT7KgFKJYIKyikRVY/23/UVhQ7DB4Uo9uTv3KLdNKnWa5VWflGxdbf1J9QDFQYdy7rzg1lnvAQQAwmzG5S+ooGR+l9nWeo9YU6Qdhxw+kgQe568/41b9PguNusAABcGIQEJcQAHCwEAASMDAQEFXQAQAAAMgKIKAQsQyAAAAA==';
  const drop = screen.getByRole('group', { name: '项目图纸拖放区' });
  fireEvent.drop(drop, { dataTransfer: { files: [new File([Uint8Array.from(Buffer.from(archive, 'base64'))], '附图.7z')] } });
  await screen.findByText(/已导入 2 份图纸（来自「附图」，跳过 1 个非图纸文件）/);
  fireEvent.drop(drop, { dataTransfer: folderDrop('附加文件夹', [...drawings(1), new File(['x'], 'readme.txt')]) });
  await screen.findByText(/已导入 1 份图纸（来自「附加文件夹」，跳过 1 个非图纸文件）/);
  expect(screen.getAllByRole('textbox', { name: '图号' })).toHaveLength(5);
  expect(screen.getByLabelText<HTMLInputElement>('项目名称').value).toBe('主项目');
});

it.each([
  [503, null, '暂不可用'],
  [429, '你的拆图任务已达并发上限', '你的拆图任务已达并发上限'],
] as const)('keeps inputs after service error %s without resubmitting', async (status, error, message) => {
  const fetchMock = mockApi((query) => !query.get('action')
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
  expect(fetchMock.mock.calls.filter(([, init]) => init.body instanceof FormData)).toHaveLength(1);
});

it('rejects a mismatched authenticated session before sending any request', async () => {
  const fetchMock = mockApi(() => Response.json({ jobs: [] }));
  await expect(listAiQuoteJobs('different-user')).rejects.toThrow('请重新登录后再拆图。');
  expect(fetchMock).not.toHaveBeenCalled();
});


const materials = [{
  category: '连接器', spec: 'WL-SOCK-01', brand: '品牌 X', colorOrCode: '黑', unit: 'PCS' as const, cutQty: 1,
  netQty: 1, customerSupplied: false, unitPrice: 1.5, sourceChannel: '系统物料库（精确匹配 WL-SOCK-01）',
  sourceType: '系统物料库', confidence: 'A' as const, matchedModel: 'WL-SOCK-01', note: 'A 端',
}, {
  category: '胶壳', spec: 'WL-HOUSING', brand: '', colorOrCode: '', unit: 'PCS' as const, cutQty: 1,
  netQty: 1, customerSupplied: false, unitPrice: null, sourceChannel: '待采购询价', sourceType: '待采购询价', note: '',
}];

const reference = { name: '手工定位', unit: '组', rate: 0.123, note: '内测', isCustom: true };
const rateResponse = (rates: ExtendedLaborRateItem[]) => Response.json({
  rates, standardProcessNames: ['裁线', '电测'], baselineCount: 20,
});

it('shows purchasing sources and revises held totals while preserving a draft on failure', async () => {
  const initial: AiQuoteResult = {
    ...result, materials, lengthMm: 750,
    labor: [{ name: '裁线', points: 2, unit: '半米', rate: 0.05, source: '系统工价', desc: '按长度' }],
  };
  let current = completed({ result: initial });
  let failed = false;
  mockApi((query, init) => {
    if (query.get('action') === 'list-extended-rates') return rateResponse([reference]);
    if (query.get('action') === 'revise') {
      expect(init.headers).toMatchObject({ 'Content-Type': 'application/json' });
      const draft = JSON.parse(init.body as string) as AiQuoteRevisionPayload;
      expect(draft).toMatchObject({
        expectedRevision: 0, quantity: 80, lengthMm: 800, questions: [],
        materials: [{ unitPrice: 1.5 }, { unitPrice: 0.75, priceEdited: true }],
        labor: [{ name: '手工定位', unit: '组', rate: 0.123 }],
      });
      if (!failed) {
        failed = true;
        return Response.json({ error: '重算暂未完成。' }, { status: 503 });
      }
      current = completed({ quantity: 80, revisionCount: 1, result: {
        ...initial, quantity: 80, revisionCount: 1, questions: [],
        materials: [materials[0], { ...materials[1], unitPrice: 0.75, sourceType: '人工修订', confidence: 'A' }],
        totals: { unitPrice: '3.00', totalPrice: '240.00' },
      } });
      return Response.json(current);
    }
    return Response.json(query.has('jobId') ? current : { jobs: [current] });
  });
  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));
  expect(await detail().findByText('系统物料库 · A')).toBeTruthy();
  expect(detail().getByText('已匹配内部采购价 1/2 项')).toBeTruthy();
  expect(detail().getByText('待采购询价')).toBeTruthy();
  fireEvent.click(detail().getByRole('button', { name: '在线修订' }));
  fireEvent.change(detail().getByLabelText('修订订单数量'), { target: { value: '80' } });
  fireEvent.change(detail().getByLabelText('成品长度（mm）'), { target: { value: '800' } });
  fireEvent.click(detail().getByRole('checkbox', { name: '确认疑点 1' }));
  fireEvent.change(within(detail().getByRole('group', { name: '物料 2' })).getByLabelText('含税单价'), {
    target: { value: '0.75' },
  });
  fireEvent.click(detail().getByRole('button', { name: '删除工序 1' }));
  fireEvent.click(detail().getByRole('button', { name: '+ 添加工序' }));
  await waitFor(() => expect(document.querySelector('datalist option[value="手工定位"]')).toBeTruthy());
  fireEvent.change(detail().getByLabelText('工序名'), { target: { value: '手工定位' } });
  expect(detail().getByLabelText<HTMLInputElement>('工序单价').value).toBe('0.123');
  fireEvent.click(detail().getByRole('button', { name: '保存修订并重算' }));
  expect(await detail().findByText('重算暂未完成。')).toBeTruthy();
  expect(detail().getByLabelText<HTMLInputElement>('修订订单数量').value).toBe('80');
  fireEvent.click(detail().getByRole('button', { name: '保存修订并重算' }));
  expect(await detail().findByText('¥240.00')).toBeTruthy();
  expect(detail().getByText('人工修订 · A')).toBeTruthy();
  expect(detail().getByText('已修订 1 次')).toBeTruthy();
  expect(screen.getByRole('button', { name: /产品 001.*已完成.*80 件/ })).toBeTruthy();
});

it('shows graded market evidence and prefills a critique before confirmation', async () => {
  const sourceUrl = 'https://www.mouser.com/product';
  const initial: AiQuoteResult = {
    ...result, materials: [
      { ...materials[0], sourceType: '公开平台行情', confidence: 'B', sourceUrl,
        priceRange: '1–2 元', queryDate: '2026-12-16', auditSeverity: 'blocker' },
      { ...materials[0], sourceType: '历史成品成本库', confidence: 'A', sourceUrl: 'https://m.pinduoduo.com/item' },
      { ...materials[1], confidence: 'B', sourceUrl: 'javascript:alert(1)' },
    ],
    evidenceSummary: {
      analysisDepth: 'deep', criticModelLabel: 'GPT', catalogCount: 0, historicalCount: 1, verifiedWebCount: 1,
      materialCounts: { A: 1, B: 1, C: 1, muted: 0 }, materialCostByGrade: { A: 0.5, B: 1, C: 1 },
      pendingMaterialCount: 1, cGradeCostRatio: 0.4, cGradeRiskLevel: 'high', laborCounts: { A: 0, B: 0, C: 0 },
      webSearch: { provider: 'tavily', status: 'matched', queriedCount: 2, hitCount: 1 },
      audit: { status: 'completed', overallVerdict: 'needs_review', summary: '核查额定值',
        findingCounts: { blocker: 1, warning: 0, info: 0 } },
    },
    auditFindings: [{
      severity: 'blocker', targetType: 'price', targetIndex: 0, category: '型号',
      issue: '核查替代规格', evidence: '图纸页 2', suggestion: '调整采购基准', suggestedPrice: 2.5, suggestedQty: 3,
    }],
  };
  let saved: AiQuoteRevisionPayload | undefined;
  let current = completed({ analysisDepth: 'deep', criticModelLabel: 'GPT', result: initial });
  mockApi((query, init) => {
    if (query.get('action') === 'list-extended-rates') return rateResponse([]);
    if (query.get('action') === 'revise') {
      saved = JSON.parse(init.body as string) as AiQuoteRevisionPayload;
      current = completed({ analysisDepth: 'deep', criticModelLabel: 'GPT', result: {
        ...initial, revisionCount: 1,
        materials: [{ ...initial.materials[0], auditSeverity: undefined, auditStatus: 'resolved' }, ...initial.materials.slice(1)],
        auditFindings: initial.auditFindings?.map(finding => ({ ...finding, resolved: true })),
        evidenceSummary: initial.evidenceSummary && { ...initial.evidenceSummary, audit: {
          status: 'completed', overallVerdict: 'pass', summary: '',
          findingCounts: { blocker: 0, warning: 0, info: 0 }, resolvedCount: 1,
        } },
      } });
      return Response.json(current);
    }
    return Response.json(query.has('jobId') ? current : { jobs: [current] });
  });
  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));
  expect(await detail().findByRole('region', { name: '证据分级与风控看板' })).toBeTruthy();
  expect(detail().getByText(/C 级材料费占比 40.0% · 高风险/)).toBeTruthy();
  expect(detail().getByText('深度复核')).toBeTruthy();
  expect(detail().queryByText(/联网搜索 API/)).toBeNull();
  expect(detail().getByText('反方：GPT')).toBeTruthy();
  expect(detail().getByText('已匹配内部采购价 1/3 项')).toBeTruthy();
  expect(detail().getByText('进度条按材料费金额占比绘制')).toBeTruthy();
  const distribution = detail().getByRole('img', { name: '各级材料占比分布' });
  expect(Array.from(distribution.children, item => (item as HTMLElement).style.width)).toEqual(['20%', '40%', '40%']);
  expect(detail().getByText('反方存疑 · 阻断')).toBeTruthy();
  expect(detail().getByText('1–2 元')).toBeTruthy();
  expect(detail().getByText('查询日期 2026-12-16')).toBeTruthy();
  const link = detail().getByRole('link', { name: '查看行情来源' });
  expect(link.getAttribute('href')).toBe(sourceUrl);
  expect(link.getAttribute('target')).toBe('_blank');
  expect(link.getAttribute('rel')).toBe('noopener noreferrer');
  fireEvent.click(detail().getByRole('tab', { name: /反方挑刺/ }));
  expect(detail().getByText('核查替代规格')).toBeTruthy();
  expect(detail().getByText('建议单价 ¥2.50')).toBeTruthy();
  expect(detail().getByText('建议用量 3')).toBeTruthy();
  fireEvent.click(detail().getByRole('button', { name: '带入建议修订' }));
  const row = within(detail().getByRole('group', { name: '物料 1' }));
  expect(row.getByText('已带入反方建议')).toBeTruthy();
  expect(row.getByLabelText<HTMLInputElement>('含税单价').value).toBe('2.5');
  expect(saved).toBeUndefined();
  fireEvent.click(detail().getByRole('button', { name: '保存修订并重算' }));
  await waitFor(() => expect(saved?.materials[0]).toMatchObject({ unitPrice: 2.5, cutQty: 3, priceEdited: true }));
  expect(await detail().findByText('已修订处理')).toBeTruthy();
  expect(detail().queryByRole('button', { name: '带入建议修订' })).toBeNull();
  expect(detail().getByText(/已处理 1 项/)).toBeTruthy();
  fireEvent.click(detail().getByRole('tab', { name: /物料清单/ }));
  expect(detail().getByText('反方已处理')).toBeTruthy();
  expect(detail().queryByText('反方存疑 · 阻断')).toBeNull();
});

it('edits, adds, deletes and resets extended rates from the drawer', async () => {
  const defaultRate = { name: '压接端子', unit: '点', rate: 0.05, note: '', isCustom: false };
  const removable = { name: '待删除', unit: '端', rate: 0.1, note: '', isCustom: false };
  mockApi((query, init) => {
    expect(query.get('jobId')).toBeNull();
    if (query.get('action') === 'list-extended-rates') return rateResponse([defaultRate, removable]);
    if (query.get('action') === 'save-extended-rates') {
      expect(init.headers).toMatchObject({ 'Content-Type': 'application/json' });
      const { rates } = JSON.parse(init.body as string);
      expect(rates).toEqual([
        { name: defaultRate.name, unit: '点', rate: 0.22, note: '' },
        { name: '新工价', unit: '点', rate: 0.33, note: '复核' },
      ]);
      return rateResponse(rates.map((rate: ExtendedLaborRateItem) => ({ ...rate, isCustom: true })));
    }
    if (query.get('action') === 'reset-extended-rates') return rateResponse([defaultRate, removable]);
    return Response.json({ jobs: [] });
  });
  render(<AiQuotePage userId="eng" />);
  fireEvent.click(screen.getByRole('button', { name: '非标扩展工价' }));
  const drawer = within(screen.getByRole('dialog', { name: '非标扩展工价' }));
  const original = within(await drawer.findByRole('group', { name: '压接端子' }));
  fireEvent.change(drawer.getByLabelText('搜索工价'), { target: { value: '压接' } });
  expect(drawer.queryByRole('group', { name: '待删除' })).toBeNull();
  fireEvent.change(original.getByLabelText('扩展单价'), { target: { value: '0.22' } });
  fireEvent.change(drawer.getByLabelText('搜索工价'), { target: { value: '' } });
  fireEvent.click(drawer.getByRole('button', { name: '删除扩展工序 待删除' }));
  fireEvent.click(drawer.getByRole('button', { name: '+ 新增工序' }));
  const added = within(drawer.getByRole('group', { name: /新增工序/ }));
  fireEvent.change(added.getByLabelText('工序名称'), { target: { value: '新工价' } });
  fireEvent.change(added.getByLabelText('扩展单价'), { target: { value: '0.33' } });
  fireEvent.change(added.getByLabelText('说明'), { target: { value: '复核' } });
  fireEvent.click(drawer.getByRole('button', { name: '保存配置' }));
  expect(await drawer.findByText('扩展工价已保存。')).toBeTruthy();
  expect(drawer.getAllByText('已自定义')).toHaveLength(2);
  fireEvent.click(drawer.getByRole('button', { name: '恢复默认 20 项' }));
  expect(await drawer.findByText('已恢复默认扩展工价。')).toBeTruthy();
  expect(drawer.getByRole('group', { name: '待删除' })).toBeTruthy();
  expect(drawer.queryByLabelText('删除扩展工序 新工价')).toBeNull();
  fireEvent.click(drawer.getByRole('button', { name: '关闭' }));
  expect(screen.queryByRole('dialog')).toBeNull();
});

it('collapses long question lists, filters review sections, and displays material and labor subtotals', async () => {
  const richResult: AiQuoteResult = {
    ...result,
    questions: [
      '【阻抗冲突】请确认 90Ω 还是 120Ω',
      '【线规核对】确认 17AWG 规格书',
      '【套管选型】明确热缩管还是布基胶带',
      '【端头处理】明确电源线剥皮长度',
    ],
    materials: [
      {
        category: '连接器', spec: 'XT30(2+2)', brand: 'Amass', colorOrCode: '黑', unit: 'PCS',
        cutQty: 2, netQty: 2, unitPrice: 2, customerSupplied: false,
        sourceChannel: 'AI 类比估价', sourceType: 'AI 类比估价', note: '示例备注',
        confidence: 'C', reviewAdvice: '请复核单价',
      },
      {
        category: '线材', spec: 'UL10464', brand: '拓自达', colorOrCode: '黑/红', unit: 'M',
        cutQty: 0.45, netQty: 0.4, unitPrice: null, customerSupplied: false,
        sourceChannel: '待采购询价', sourceType: '待采购询价', note: '',
      },
    ],
    labor: [
      { name: '裁线', points: 4, unit: '半米', rate: 0.05, source: '系统工价', desc: '4根线', confidence: 'A' },
      { name: '打UV胶', points: 1, unit: '处', rate: 1, source: '非标工艺参考价', desc: 'CN1固化', confidence: 'C' },
    ],
    totals: null,
  };
  const richJob = completed({ result: richResult });
  mockApi(query => Response.json(query.has('jobId') ? richJob : { jobs: [richJob] }));

  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));

  expect(await detail().findByText('待工程确认 4 项')).toBeTruthy();
  expect(detail().getByText('待采购询价 1 项')).toBeTruthy();
  expect(detail().getByText('物料参考小计（已填价 1/2 项 · 已核 0 项）')).toBeTruthy();
  expect(detail().getByText('工艺参考小计（已填价 2/2 项 · 已核 1 项）')).toBeTruthy();
  expect(detail().getByText('¥4.00 / 件')).toBeTruthy();
  expect(detail().getByText('¥1.20 / 件')).toBeTruthy();

  const materialTable = within(detail().getAllByRole('table')[0]);
  for (const name of ['用量 / 件', '含税单价', '单件小计']) {
    expect(materialTable.getByRole('columnheader', { name }).classList.contains('whitespace-nowrap')).toBe(true);
  }
  expect(materialTable.getByText('请复核单价').parentElement?.className).toContain('ml-auto mt-1');

  expect(detail().getByText(/确认 90Ω 还是 120Ω/)).toBeTruthy();
  expect(detail().queryByText(/明确电源线剥皮长度/)).toBeNull();
  fireEvent.click(detail().getByRole('button', { name: '展开全部 4 项' }));
  expect(detail().getByText(/明确电源线剥皮长度/)).toBeTruthy();

  fireEvent.click(detail().getByRole('tab', { name: /加工工艺/ }));
  expect(detail().queryByText('物料清单 · 2')).toBeNull();
  expect(detail().getByText('加工工艺 · 2')).toBeTruthy();
  for (const name of ['计价明细与来源', '单件小计']) {
    expect(detail().getByRole('columnheader', { name }).classList.contains('whitespace-nowrap')).toBe(true);
  }
  expect(detail().getByText('¥0.20')).toBeTruthy();
  expect(detail().getByText('¥1.00')).toBeTruthy();

  fireEvent.click(detail().getByRole('button', { name: '宽屏复核' }));
  expect(detail().getByRole('button', { name: '展开资料栏' })).toBeTruthy();
});

it('counts filled and verified material and labor prices separately when totals are available', async () => {
  const richJob = completed({ result: {
    ...result,
    questions: [],
    materials: [
      { ...materials[0], confidence: 'B' },
      { ...materials[1], unitPrice: 0.75, confidence: 'C' },
    ],
    labor: [
      { name: '裁线', points: 4, unit: '半米', rate: 0.05, source: '系统工价', desc: '', confidence: 'A' },
      { name: '打UV胶', points: 1, unit: '处', rate: 1, source: '非标工艺参考价', desc: '', confidence: 'C' },
    ],
    totals: { unitPrice: '3.00', totalPrice: '240.00' },
  } });
  mockApi(query => Response.json(query.has('jobId') ? richJob : { jobs: [richJob] }));

  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));

  expect(await detail().findByText('¥240.00')).toBeTruthy();
  expect(detail().getByText('单件物料小计（已填价 2/2 · 已核 1）')).toBeTruthy();
  expect(detail().getByText('单件工艺小计（已填价 2/2 · 已核 1）')).toBeTruthy();
});

it('sorts and collapses critique findings and hides no-op revision buttons', async () => {
  const orderedResult: AiQuoteResult = {
    ...result,
    questions: [],
    materials: [{
      category: '连接器', spec: 'XT30(2+2)-F.G.B', brand: 'Amass', colorOrCode: '黑', unit: 'PCS',
      cutQty: 2, netQty: 2, unitPrice: 4.5, customerSupplied: false,
      sourceChannel: 'AI 类比估价，未联网', sourceType: 'AI 类比估价，未联网', note: '',
    }],
    auditFindings: [
      { severity: 'info', targetType: 'drawing', targetIndex: null, category: '基准', issue: '低优先级提示项', evidence: '', suggestion: '', suggestedPrice: null, suggestedQty: null },
      { severity: 'warning', targetType: 'material', targetIndex: 0, category: '用量无变更', issue: '当前用量保持不变', evidence: '', suggestion: '', suggestedPrice: null, suggestedQty: 2 },
      { severity: 'blocker', targetType: 'material', targetIndex: 0, category: '阻断项', issue: '必须先确认规格', evidence: '', suggestion: '', suggestedPrice: 5.2, suggestedQty: null },
      { severity: 'warning', targetType: 'drawing', targetIndex: null, category: '次要警告', issue: '第四条被折叠的警告', evidence: '', suggestion: '', suggestedPrice: null, suggestedQty: null },
    ],
  };
  const orderedJob = completed({ analysisDepth: 'deep', result: orderedResult });
  mockApi(query => Response.json(query.has('jobId') ? orderedJob : { jobs: [orderedJob] }));

  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));
  expect(await detail().findByText('必须先确认规格')).toBeTruthy();
  const articles = detail().getAllByRole('article');
  expect(articles).toHaveLength(3);
  expect(articles[0].textContent).toContain('阻断');
  expect(articles[0].textContent).toContain('带入建议修订');
  expect(articles[1].textContent).toContain('当前用量保持不变');
  expect(articles[1].textContent).not.toContain('带入建议修订');
  expect(detail().queryByText('低优先级提示项')).toBeNull();
  fireEvent.click(detail().getByRole('button', { name: '展开全部 4 项' }));
  expect(detail().getByText('低优先级提示项')).toBeTruthy();
});

it('supports checklist confirmation, undo, filtering, multiline editing, and batch actions for pending questions', async () => {
  const initial: AiQuoteResult = {
    ...result,
    materials: [{
      ...materials[0],
      note: 'P1，BOM项①（HOUSING），原文要求黑色阻燃外壳并配套防水栓，报价按MOLEX原厂基准核对。',
    }, materials[1]],
    labor: [{
      name: '压接端子', points: 4, unit: '点', rate: 0.05, source: '系统工价',
      desc: '4根导线两端压接28AWG微端子，需使用专用模具并按UL486A抽检拉力。',
    }],
    questions: [
      '【反方阻断·规格】第1页BOM项⑤标注黑色热缩套管/布基胶带二选一，请明确实际工艺与规格长度。',
      '【端子拉力】技术要求第3条要求端子拉力符合UL486A-2001，请确认28AWG压接端子适用标准。',
    ],
    totals: null,
  };
  let saved: AiQuoteRevisionPayload | undefined;
  let current = completed({ result: initial });
  mockApi((query, init) => {
    if (query.get('action') === 'list-extended-rates') return rateResponse([]);
    if (query.get('action') === 'revise') {
      saved = JSON.parse(init.body as string) as AiQuoteRevisionPayload;
      current = completed({ result: { ...initial, revisionCount: 1, questions: saved.questions } });
      return Response.json(current);
    }
    return Response.json(query.has('jobId') ? current : { jobs: [current] });
  });

  render(<AiQuotePage userId="eng" />);
  fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));
  fireEvent.click(await detail().findByRole('button', { name: '去逐项确认' }));

  const firstCard = within(detail().getByRole('article', { name: '疑点 1' }));
  expect(firstCard.getByText('反方阻断·规格')).toBeTruthy();
  expect(firstCard.getByText(/黑色热缩套管\/布基胶带二选一/)).toBeTruthy();
  expect(detail().getByText('剩余 2 / 2 项')).toBeTruthy();

  fireEvent.click(firstCard.getByRole('button', { name: '确认' }));
  expect(firstCard.getByText('已确认 · 保存后移除')).toBeTruthy();
  expect(detail().getByText('剩余 1 / 2 项 · 已确认 1 项')).toBeTruthy();

  fireEvent.click(detail().getByRole('button', { name: '隐藏已确认（1）' }));
  expect(detail().queryByRole('article', { name: '疑点 1' })).toBeNull();
  expect(detail().getByRole('article', { name: '疑点 2' })).toBeTruthy();
  fireEvent.click(detail().getByRole('button', { name: '显示已确认（1）' }));
  expect(detail().getByRole('article', { name: '疑点 1' })).toBeTruthy();

  fireEvent.click(within(detail().getByRole('article', { name: '疑点 1' })).getByRole('button', { name: '撤销确认' }));
  expect(detail().getByText('剩余 2 / 2 项')).toBeTruthy();

  expect(detail().getByRole('button', { name: '待填单价 1' })).toBeTruthy();
  expect(within(detail().getByRole('group', { name: '物料 2' })).getByText('待填单价')).toBeTruthy();

  fireEvent.click(detail().getByRole('button', { name: '全部确认' }));
  expect(detail().getByText('已全部确认 · 保存后移除')).toBeTruthy();
  expect(detail().getByText(/尚有 待填单价物料 1 项/)).toBeTruthy();
  fireEvent.click(detail().getByRole('button', { name: '全部恢复' }));
  expect(detail().getByText('剩余 2 / 2 项')).toBeTruthy();

  fireEvent.click(within(detail().getByRole('article', { name: '疑点 1' })).getByRole('checkbox', { name: '确认疑点 1' }));
  const secondCard = within(detail().getByRole('article', { name: '疑点 2' }));
  fireEvent.click(secondCard.getByRole('button', { name: '编辑疑点 2' }));
  const textarea = secondCard.getByLabelText<HTMLTextAreaElement>('疑点 2');
  expect(textarea.tagName).toBe('TEXTAREA');
  fireEvent.change(textarea, { target: { value: '【端子拉力】已补充28AWG拉力测试要求' } });
  fireEvent.click(secondCard.getByRole('button', { name: '完成编辑' }));
  expect(secondCard.getByText('【端子拉力】')).toBeTruthy();
  expect(secondCard.getByText('已补充28AWG拉力测试要求')).toBeTruthy();

  fireEvent.click(detail().getByRole('button', { name: '添加疑点' }));
  const thirdCard = within(detail().getByRole('article', { name: '疑点 3' }));
  fireEvent.change(thirdCard.getByLabelText('疑点 3'), { target: { value: '补充确认包装方式' } });
  fireEvent.click(thirdCard.getByRole('button', { name: '完成编辑' }));

  const firstMaterial = within(detail().getByRole('group', { name: '物料 1' }));
  expect(firstMaterial.getByLabelText<HTMLTextAreaElement>('备注').tagName).toBe('TEXTAREA');
  expect(firstMaterial.getByLabelText<HTMLInputElement>('规格').title).toBe(materials[0].spec);
  expect(detail().getByLabelText<HTMLInputElement>('产品名称').title).toBe(initial.title);
  const firstLabor = within(detail().getByRole('group', { name: '工序 1' }));
  expect(firstLabor.getByLabelText<HTMLTextAreaElement>('说明').tagName).toBe('TEXTAREA');

  expect(detail().getByRole('button', { name: '展开资料栏' })).toBeTruthy();
  fireEvent.click(detail().getByRole('button', { name: '展开资料栏' }));
  expect(detail().getByRole('button', { name: '宽屏复核' })).toBeTruthy();

  fireEvent.click(detail().getByRole('button', { name: '取消修订' }));
  expect(detail().getByText('放弃未保存修改？')).toBeTruthy();
  fireEvent.click(detail().getByRole('button', { name: '继续编辑' }));
  expect(detail().queryByText('放弃未保存修改？')).toBeNull();

  fireEvent.click(detail().getByRole('button', { name: '保存修订并重算' }));
  await waitFor(() => expect(saved?.questions).toEqual([
    '【端子拉力】已补充28AWG拉力测试要求',
    '补充确认包装方式',
  ]));
  expect(await detail().findByRole('button', { name: '宽屏复核' })).toBeTruthy();
});


it('仅在需要排查的 HTTP 错误展示合法追踪码，保留状态且不自动重试', async () => {
  const id = '0123456789abcdef';
  for (const status of [400, 409, 429, 500, 599]) {
    const send = vi.fn(async () => Response.json({ error: '服务错误' }, { status, headers: { 'X-Request-Id': id } }));
    vi.stubGlobal('fetch', send);
    await expect(listAiQuoteJobs('eng')).rejects.toMatchObject({
      status, requestId: id, message: status === 400 ? '服务错误' : '服务错误（追踪码 0123456789abcdef）',
    });
    expect(send).toHaveBeenCalledTimes(1);
  }
  for (const raw of ['', id.toUpperCase(), id + '0', id.slice(1), id]) {
    vi.stubGlobal('fetch', async () => new Response('bad gateway', {
      status: 502, headers: raw ? { 'X-Request-Id': raw } : {},
    }));
    const error = await listAiQuoteJobs('eng').catch((cause: Error) => cause);
    expect(error).toBeInstanceOf(Error);
    if (error instanceof Error) {
      expect('requestId' in error).toBe(raw === id);
      expect(error.message.includes('追踪码')).toBe(raw === id);
    }
  }
});

it('取消与成功响应校验错误保留原语义', async () => {
  const controller = new AbortController();
  controller.abort();
  const send = vi.fn(async () => Response.json({}, { headers: { 'X-Request-Id': '0123456789abcdef' } }));
  vi.stubGlobal('fetch', send);
  await expect(listAiQuoteJobs('eng', controller.signal)).rejects.toMatchObject({ name: 'AbortError' });
  expect(send).not.toHaveBeenCalled();
  await expect(listAiQuoteJobs('eng')).rejects.toThrow('服务响应无效，请稍后再试。');
});

it('拉取报价图页与修订历史，并可在复核页打开原图预览与版本对比弹窗', async () => {
  const prevCreate = URL.createObjectURL;
  const prevRevoke = URL.revokeObjectURL;
  Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: vi.fn(() => 'blob:quote-page-0') });
  Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: vi.fn() });
  try {
    mockApi(query => {
      switch (query.get('action')) {
        case 'list': return Response.json({ jobs: [completed({ revisionCount: 1 })] });
        case 'get': return Response.json(completed({ revisionCount: 1 }));
        case 'get-page':
          return new Response(new Uint8Array([0x89, 0x50, 0x4e, 0x47]), {
            status: 200,
            headers: { 'Content-Type': 'image/png' },
          });
        case 'list-revisions':
          return Response.json({
            jobId: 'job-1',
            currentRevision: 1,
            revisions: [{
              revision: 0,
              revisedAt: '2026-12-15T00:00:10.000Z',
              result: { ...result, title: '产品 001 初版' },
            }],
          });
        default: throw new Error(`unexpected action: ${query.get('action')}`);
      }
    });

    const blob = await fetchAiQuotePageBlob('eng', 'job-1', 0);
    expect(blob.type).toBe('image/png');
    const history = await listAiQuoteJobRevisions('eng', 'job-1');
    expect(history.revisions).toHaveLength(1);

    render(<AiQuotePage userId="eng" />);
    fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));

    fireEvent.click(await detail().findByRole('button', { name: '查看原图（3 页）' }));
    const imgDialog = await screen.findByRole('dialog', { name: /原图预览/ });
    expect(await within(imgDialog).findByRole('img')).toBeTruthy();
    fireEvent.click(within(imgDialog).getByRole('button', { name: '关闭原图预览' }));

    fireEvent.click(detail().getByRole('button', { name: '版本对比 / 排查' }));
    const diffDialog = await screen.findByRole('dialog', { name: /版本对比与排查/ });
    expect(await within(diffDialog).findByText('图面信息变更')).toBeTruthy();
    expect(within(diffDialog).getByText('产品 001 初版')).toBeTruthy();
  } finally {
    Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: prevCreate });
    Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: prevRevoke });
  }
});

it('报价复核页从版本对比弹窗叠加打开原图预览时置顶且 Escape 逐层关闭', async () => {
  const prevCreate = URL.createObjectURL;
  const prevRevoke = URL.revokeObjectURL;
  Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: vi.fn(() => 'blob:quote-stacked-0') });
  Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: vi.fn() });
  try {
    mockApi(query => {
      switch (query.get('action')) {
        case 'list': return Response.json({ jobs: [completed({ revisionCount: 1 })] });
        case 'get': return Response.json(completed({ revisionCount: 1 }));
        case 'get-page':
          return new Response(new Uint8Array([0x89, 0x50, 0x4e, 0x47]), {
            status: 200,
            headers: { 'Content-Type': 'image/png' },
          });
        case 'list-revisions':
          return Response.json({
            jobId: 'job-1',
            currentRevision: 1,
            revisions: [{
              revision: 0,
              revisedAt: '2026-12-15T00:00:10.000Z',
              result: { ...result, title: '产品 001 初版' },
            }],
          });
        default: throw new Error(`unexpected action: ${query.get('action')}`);
      }
    });

    render(<AiQuotePage userId="eng" />);
    fireEvent.click(await screen.findByRole('button', { name: /产品 001.*已完成/ }));
    fireEvent.click(await detail().findByRole('button', { name: '版本对比 / 排查' }));

    const diffDialog = await screen.findByRole('dialog', { name: /版本对比与排查/ });
    expect(await within(diffDialog).findByText('图面信息变更')).toBeTruthy();

    fireEvent.click(within(diffDialog).getByRole('button', { name: '查看原图' }));
    const previewDialog = await screen.findByRole('dialog', { name: /原图预览/ });
    expect(await within(previewDialog).findByRole('img')).toBeTruthy();
    expect(diffDialog.compareDocumentPosition(previewDialog) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(previewDialog.parentElement?.className).toContain('z-[60]');

    fireEvent.keyDown(window, { key: 'Escape' });
    await waitFor(() => {
      expect(screen.queryByRole('dialog', { name: /原图预览/ })).toBeNull();
    });
    expect(screen.getByRole('dialog', { name: /版本对比与排查/ })).toBeTruthy();

    fireEvent.keyDown(window, { key: 'Escape' });
    await waitFor(() => {
      expect(screen.queryByRole('dialog', { name: /版本对比与排查/ })).toBeNull();
    });
  } finally {
    Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: prevCreate });
    Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: prevRevoke });
  }
});

it('opens the shared original archives drawer, filters records and downloads an original file', async () => {
  const archive = {
    id: 'a'.repeat(32),
    source: 'ai_quote' as const,
    jobId: 'job-1',
    projectId: null,
    refCode: 'PRJ-QUOTE-1',
    fileIndex: 0,
    originalName: '报价原图.png',
    mimeType: 'image/png',
    sha256: 'b'.repeat(64),
    sizeBytes: 2048,
    uploaderUserId: 'eng',
    uploaderName: '张工',
    uploaderEmail: 'eng@example.invalid',
    uploaderRole: 'engineer',
    submittedAt: '2026-12-23T06:00:00.000Z',
    archiveStatus: 'pending' as const,
    remoteFileId: null,
    remotePath: null,
    archivedAt: null,
    attempts: 0,
    lastError: null,
    hasLocalOriginal: true,
  };
  const createUrl = vi.fn(() => 'blob:orig-png');
  const revokeUrl = vi.fn();
  const clicked: string[] = [];
  vi.stubGlobal('URL', class extends URL {
    static createObjectURL = createUrl;
    static revokeObjectURL = revokeUrl;
  });
  vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) {
    clicked.push(this.download);
  });
  const listPayloads: Record<string, unknown>[] = [];
  mockApi((query, init) => {
    const body = typeof init.body === 'string' ? JSON.parse(init.body) as Record<string, unknown> : {};
    switch (query.get('action')) {
      case 'list': return Response.json({ jobs: [completed()] });
      case 'get': return Response.json(completed());
      case 'list-pdf-archives':
        listPayloads.push(body);
        return Response.json({ archives: [archive] });
      case 'download-original':
        expect(body.archiveId).toBe(archive.id);
        return new Response(new Uint8Array([137, 80, 78, 71]), {
          status: 200,
          headers: {
            'Content-Type': 'image/png',
            'Content-Disposition': `attachment; filename="archive.png"; filename*=UTF-8''${encodeURIComponent('报价原图.png')}`,
          },
        });
      default: throw new Error(`unexpected action: ${query.get('action')}`);
    }
  });

  render(<AiQuotePage userId="eng" userRole="engineer" />);
  fireEvent.click(await screen.findByRole('button', { name: '原件追溯' }));
  const drawer = await screen.findByRole('dialog', { name: '原件追溯记录' });
  expect(await within(drawer).findByText('报价原图.png')).toBeTruthy();
  expect(within(drawer).getByText(/提交人：张工/)).toBeTruthy();
  expect(within(drawer).getByText('PNG')).toBeTruthy();

  fireEvent.change(within(drawer).getByLabelText('归档状态'), { target: { value: 'pending' } });
  await waitFor(() => expect(listPayloads.some(p => p.status === 'pending')).toBe(true));

  fireEvent.click(within(drawer).getByRole('button', { name: '下载原件' }));
  await waitFor(() => expect(clicked).toEqual(['报价原图.png']));
  await waitFor(() => expect(revokeUrl).toHaveBeenCalledWith('blob:orig-png'), { timeout: 2000 });

  fireEvent.keyDown(window, { key: 'Escape' });
  await waitFor(() => expect(screen.queryByRole('dialog', { name: '原件追溯记录' })).toBeNull());
});

it('keeps remote download enabled when local original is missing and archived on cloud drive', async () => {
  const remoteOnly = {
    id: 'c'.repeat(32),
    source: 'ai_quote' as const,
    jobId: 'job-1',
    projectId: null,
    refCode: 'PRJ-CLOUD-1',
    fileIndex: 0,
    originalName: '云端原图.pdf',
    mimeType: 'application/pdf',
    sha256: 'd'.repeat(64),
    sizeBytes: 4096,
    uploaderUserId: 'eng',
    uploaderName: '张工',
    uploaderEmail: 'eng@example.invalid',
    uploaderRole: 'engineer',
    submittedAt: '2026-12-23T06:00:00.000Z',
    archiveStatus: 'archived' as const,
    remoteFileId: 'gd-1',
    remotePath: 'wire-harness-pdf-archive/2026/12/cloud.pdf',
    archivedAt: '2026-12-23T06:01:00.000Z',
    attempts: 1,
    lastError: null,
    hasLocalOriginal: false,
  };
  const missingLocal = {
    ...remoteOnly,
    id: 'e'.repeat(32),
    originalName: '缺失原图.pdf',
    archiveStatus: 'pending' as const,
    remoteFileId: null,
    remotePath: null,
    archivedAt: null,
  };
  mockApi((query) => {
    switch (query.get('action')) {
      case 'list': return Response.json({ jobs: [completed()] });
      case 'get': return Response.json(completed());
      case 'list-pdf-archives': return Response.json({ archives: [remoteOnly, missingLocal] });
      default: throw new Error(`unexpected action: ${query.get('action')}`);
    }
  });

  render(<AiQuotePage userId="eng" userRole="engineer" />);
  fireEvent.click(await screen.findByRole('button', { name: '原件追溯' }));
  const drawer = await screen.findByRole('dialog', { name: '原件追溯记录' });
  expect(await within(drawer).findByText('云端原图.pdf')).toBeTruthy();

  const items = within(drawer).getAllByRole('listitem');
  const cloudCard = within(items[0]);
  expect(cloudCard.getByText('本地原件缺失，点击下载将从云盘拉取。')).toBeTruthy();
  expect(cloudCard.getByRole<HTMLButtonElement>('button', { name: '下载原件' }).disabled).toBe(false);

  const missingCard = within(items[1]);
  expect(missingCard.getByText('本地原件文件缺失。')).toBeTruthy();
  expect(missingCard.getByRole<HTMLButtonElement>('button', { name: '下载原件' }).disabled).toBe(true);
});

it('auto-refreshes archive list 2.5s after admin retries archival', async () => {
  const pendingArchive = {
    id: 'f'.repeat(32),
    source: 'ai_quote' as const,
    jobId: 'job-1',
    projectId: null,
    refCode: 'PRJ-RETRY-1',
    fileIndex: 0,
    originalName: '待重试.pdf',
    mimeType: 'application/pdf',
    sha256: '1'.repeat(64),
    sizeBytes: 1024,
    uploaderUserId: 'eng',
    uploaderName: '张工',
    uploaderEmail: 'eng@example.invalid',
    uploaderRole: 'engineer',
    submittedAt: '2026-12-23T06:00:00.000Z',
    archiveStatus: 'pending' as const,
    remoteFileId: null,
    remotePath: null,
    archivedAt: null,
    attempts: 1,
    lastError: 'timeout',
    hasLocalOriginal: true,
  };
  let listCount = 0;
  mockApi((query) => {
    switch (query.get('action')) {
      case 'list': return Response.json({ jobs: [completed()] });
      case 'get': return Response.json(completed());
      case 'list-pdf-archives':
        listCount += 1;
        return Response.json({ archives: [listCount >= 3 ? { ...pendingArchive, archiveStatus: 'archived' as const, lastError: null, remoteFileId: 'gd-2' } : pendingArchive] });
      case 'retry-pdf-archives':
        return Response.json({ queued: 1 });
      default: throw new Error(`unexpected action: ${query.get('action')}`);
    }
  });

  vi.useFakeTimers({ shouldAdvanceTime: true });
  try {
    render(<AiQuotePage userId="eng" userRole="admin" />);
    fireEvent.click(await screen.findByRole('button', { name: '原件追溯' }));
    const drawer = await screen.findByRole('dialog', { name: '原件追溯记录' });
    expect(await within(drawer).findByText('待重试.pdf')).toBeTruthy();
    expect(listCount).toBe(1);

    fireEvent.click(within(drawer).getByRole('button', { name: '重试归档' }));
    expect(await within(drawer).findByText('已提交 1 条原件归档补传任务，后台同步中，稍后自动刷新…')).toBeTruthy();
    await waitFor(() => expect(listCount).toBe(2));

    await act(async () => {
      await vi.advanceTimersByTimeAsync(2500);
    });
    await waitFor(() => expect(listCount).toBe(3));
    expect(await within(within(drawer).getByRole('listitem')).findByText('已归档')).toBeTruthy();
  } finally {
    vi.useRealTimers();
  }
});
