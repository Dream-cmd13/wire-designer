// @vitest-environment jsdom
import { afterEach, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import type { AiQuoteResult } from '@/lib/aiQuote';
import AiQuotePage from '@/pages/AiQuotePage';

vi.mock('@/lib/supabaseClient', () => ({ supabase: { auth: { getSession: async () => ({
  data: { session: { user: { id: 'eng' }, access_token: 'example' } },
}) } } }));
afterEach(() => {
  cleanup();
  vi.useRealTimers();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

function upload(name: string) {
  fireEvent.change(screen.getByLabelText('上传图纸'), { target: { files: [new File(['file'], name)] } });
}

function quoteResponse(overrides: Partial<AiQuoteResult> = {}) {
  return Response.json({
    title: '产品 001', model: 'Gemini · gemini-mock-id', reasoningEffort: 'high', quantity: 350, pricing: true,
    questions: ['核实端子'], materials: [], labor: [], totals: null, workbook: 'YWJj',
    ...overrides,
  });
}

it.each([
  ['gemini', 'Gemini', 'estimate', ''],
  ['gemini', 'Gemini', 'bom', 'B 端只压接不插壳'],
  ['gpt', 'GPT', 'estimate', 'B 端只压接不插壳'],
  ['gpt', 'GPT', 'bom', ''],
])('submits %s with %s and %s, and retains the input after review', async (modelKey, modelLabel, mode, notes) => {
  const model = `${modelLabel} · ${modelKey}-mock-id`;
  const fetchMock = vi.fn<(path: string, request: RequestInit) => Promise<Response>>()
    .mockResolvedValue(quoteResponse({ model, pricing: mode === 'estimate' }));
  vi.stubGlobal('fetch', fetchMock);
  render(<AiQuotePage userId="eng" />);
  const button = screen.getByRole('button', { name: '开始拆图报价' });
  const modelSelect = screen.getByRole<HTMLSelectElement>('combobox', { name: '分析模型' });
  const modeSelect = screen.getByRole<HTMLSelectElement>('combobox', { name: '报价模式' });
  const effortSelect = screen.getByRole<HTMLSelectElement>('combobox', { name: /推理强度/ });
  const quantity = screen.getByRole<HTMLInputElement>('spinbutton');
  const notesField = screen.getByRole<HTMLTextAreaElement>('textbox');
  expect(button.hasAttribute('disabled')).toBe(true);
  expect(modelSelect.value).toBe('');
  expect(effortSelect.value).toBe('high');
  expect(Array.from(effortSelect.options, option => option.value)).toEqual([
    'none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max',
  ]);
  expect(Array.from(modelSelect.options, option => option.text)).toEqual(['请选择分析模型', 'Gemini', 'GPT']);
  expect(screen.getByText(/图纸、补充说明和订单数量将经 SHUAI API/).textContent).toContain('重新提交可能再次计费');
  upload('线束.pdf');
  expect(button.hasAttribute('disabled')).toBe(true);
  fireEvent.submit(button.closest('form')!);
  fireEvent.change(modelSelect, { target: { value: modelKey } });
  fireEvent.change(modeSelect, { target: { value: mode } });
  fireEvent.change(notesField, { target: { value: notes } });
  fireEvent.change(quantity, { target: { value: '350' } });
  expect(fetchMock).not.toHaveBeenCalled();
  expect(button.hasAttribute('disabled')).toBe(false);
  fireEvent.click(button);
  expect(await screen.findByText('核实端子')).toBeTruthy();
  expect(screen.getByText(`分析模型：${model}`)).toBeTruthy();
  expect(screen.getByText('推理强度：高 (high · 默认)')).toBeTruthy();
  expect(screen.getByText(mode === 'estimate' ? /暂不提供总价/ : /材料单价已留空/)).toBeTruthy();
  expect(fetchMock).toHaveBeenCalledOnce();
  const [url, init] = fetchMock.mock.calls[0];
  expect(url).toBe('/api/ai-quote');
  const body = init.body as FormData;
  expect(body.getAll('modelKey')).toEqual([modelKey]);
  expect(body.getAll('reasoningEffort')).toEqual(['high']);
  expect(body.get('mode')).toBe(mode);
  expect(body.get('notes')).toBe(notes);
  expect(body.get('quantity')).toBe('350');
  expect((body.get('drawings') as File).name).toBe('线束.pdf');
  fireEvent.click(screen.getByRole('button', { name: '返回修改资料' }));
  expect(screen.queryByText('核实端子')).toBeNull();
  expect(screen.getByText('线束.pdf')).toBeTruthy();
  expect(notesField.value).toBe(notes);
  expect(quantity.value).toBe('350');
  expect(modeSelect.value).toBe(mode);
  expect(modelSelect.value).toBe(modelKey);
  expect(effortSelect.value).toBe('high');
  expect(fetchMock).toHaveBeenCalledOnce();
});

it('locks the form during analysis and downloads the workbook for each submitted model', async () => {
  let finishFirstRequest!: (response: Response) => void;
  const firstResponse = new Promise<Response>(resolve => { finishFirstRequest = resolve; });
  const fetchMock = vi.fn<(path: string, request: RequestInit) => Promise<Response>>()
    .mockReturnValueOnce(firstResponse)
    .mockResolvedValueOnce(quoteResponse({ model: 'GPT · gpt-mock-id', reasoningEffort: 'xhigh', pricing: false, workbook: 'ZGVm' }));
  vi.stubGlobal('fetch', fetchMock);
  const createObjectURL = vi.fn<(blob: Blob) => string>()
    .mockReturnValueOnce('blob:gemini')
    .mockReturnValueOnce('blob:gpt');
  const revokeObjectURL = vi.fn();
  vi.stubGlobal('URL', class extends URL {
    static createObjectURL = createObjectURL;
    static revokeObjectURL = revokeObjectURL;
  });
  const downloads: { filename: string; url: string }[] = [];
  vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) {
    downloads.push({ filename: this.download, url: this.href });
  });

  render(<AiQuotePage userId="eng" />);
  upload('线束.pdf');
  const modelSelect = screen.getByRole<HTMLSelectElement>('combobox', { name: '分析模型' });
  const button = screen.getByRole('button', { name: '开始拆图报价' });
  const form = button.closest('form')!;
  fireEvent.change(modelSelect, { target: { value: 'gemini' } });
  fireEvent.change(screen.getByRole('spinbutton'), { target: { value: '350' } });
  fireEvent.click(button);
  fireEvent.click(button);
  fireEvent.submit(form);
  expect(screen.getByRole('status').textContent).toContain('正在使用 Gemini 分析图纸');
  expect(form.querySelector('fieldset')?.disabled).toBe(true);
  await waitFor(() => expect(fetchMock).toHaveBeenCalledOnce());
  finishFirstRequest(quoteResponse());
  expect(await screen.findByText('分析模型：Gemini · gemini-mock-id')).toBeTruthy();
  fireEvent.submit(form);

  function clickDownload() {
    vi.useFakeTimers();
    fireEvent.click(screen.getByRole('button', { name: '下载 Excel' }));
    vi.runOnlyPendingTimers();
    vi.useRealTimers();
  }

  clickDownload();
  fireEvent.click(screen.getByRole('button', { name: '返回修改资料' }));
  expect(screen.queryByRole('button', { name: '下载 Excel' })).toBeNull();
  fireEvent.change(modelSelect, { target: { value: 'gpt' } });
  fireEvent.change(screen.getByRole('combobox', { name: '报价模式' }), { target: { value: 'bom' } });
  fireEvent.change(screen.getByRole('combobox', { name: /推理强度/ }), { target: { value: 'xhigh' } });
  expect(fetchMock).toHaveBeenCalledOnce();
  fireEvent.click(screen.getByRole('button', { name: '开始拆图报价' }));
  expect(screen.getByRole('status').textContent).toContain('正在使用 GPT 分析图纸');
  expect(await screen.findByText('分析模型：GPT · gpt-mock-id')).toBeTruthy();
  expect(screen.getByText('推理强度：超高 (xhigh)')).toBeTruthy();
  clickDownload();
  expect(downloads).toEqual([
    { filename: '线束估价-内部复核-350件-gemini.xlsx', url: 'blob:gemini' },
    { filename: '线束BOM-内部复核-350件-gpt.xlsx', url: 'blob:gpt' },
  ]);
  const workbooks = await Promise.all(createObjectURL.mock.calls.map(([blob]) => new Promise<string>((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result));
    reader.onerror = () => reject(reader.error);
    reader.readAsText(blob);
  })));
  expect(workbooks).toEqual(['abc', 'def']);
  expect(fetchMock.mock.calls.map(([, init]) => (init.body as FormData).get('modelKey'))).toEqual(['gemini', 'gpt']);
  expect(fetchMock.mock.calls.map(([, init]) => (init.body as FormData).get('reasoningEffort'))).toEqual(['high', 'xhigh']);
});

it('rejects unsupported files and allows removing accepted files', () => {
  render(<AiQuotePage userId="eng" />);
  upload('产品.dwg');
  expect(screen.getByRole('alert').textContent).toContain('PDF');
  upload('产品.jpg');
  fireEvent.change(screen.getByRole('combobox', { name: '分析模型' }), { target: { value: 'gemini' } });
  const button = screen.getByRole('button', { name: '开始拆图报价' });
  expect(button.hasAttribute('disabled')).toBe(false);
  fireEvent.click(screen.getByRole('button', { name: '移除 产品.jpg' }));
  expect(button.hasAttribute('disabled')).toBe(true);
});

it.each([
  [503, null, '暂不可用'],
  [504, '模型服务响应超时。', '模型服务响应超时。'],
] as const)('keeps inputs after service error %s and does not retry or switch models', async (status, error, message) => {
  const fetchMock = vi.fn<(path: string, request: RequestInit) => Promise<Response>>().mockResolvedValue(
    error ? Response.json({ error }, { status }) : new Response('<html>missing service</html>', { status }),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<AiQuotePage userId="eng" />);
  upload('照片.png');
  const modelSelect = screen.getByRole<HTMLSelectElement>('combobox', { name: '分析模型' });
  const modeSelect = screen.getByRole<HTMLSelectElement>('combobox', { name: '报价模式' });
  const quantity = screen.getByRole<HTMLInputElement>('spinbutton');
  const notes = screen.getByRole<HTMLTextAreaElement>('textbox');
  const button = screen.getByRole('button', { name: '开始拆图报价' });
  fireEvent.change(modelSelect, { target: { value: 'gpt' } });
  fireEvent.change(modeSelect, { target: { value: 'bom' } });
  fireEvent.change(quantity, { target: { value: '350' } });
  fireEvent.change(notes, { target: { value: '按图纸长度裁线' } });
  fireEvent.click(button);
  expect((await screen.findByRole('alert')).textContent).toContain(message);
  expect(screen.getByText('照片.png')).toBeTruthy();
  expect(modelSelect.value).toBe('gpt');
  expect(modeSelect.value).toBe('bom');
  expect(quantity.value).toBe('350');
  expect(notes.value).toBe('按图纸长度裁线');
  expect(button.hasAttribute('disabled')).toBe(false);
  expect(screen.queryByRole('button', { name: '下载 Excel' })).toBeNull();
  expect(fetchMock).toHaveBeenCalledOnce();
  expect((fetchMock.mock.calls[0][1].body as FormData).get('modelKey')).toBe('gpt');
});
