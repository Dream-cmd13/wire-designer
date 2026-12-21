// @vitest-environment jsdom
import { afterEach, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, within } from '@testing-library/react';
import type { AiRunMetrics } from '@/lib/aiQuote';
import { RunCostSummaryBar } from '../RunCostSummaryBar';

vi.mock('@/lib/supabaseClient', () => ({ supabase: { auth: { getSession: async () => ({
  data: { session: { user: { id: 'user' }, access_token: 'test' } },
}) } } }));

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const metrics: AiRunMetrics = {
  wallMs: 75200, usage: { input_tokens: 1200, output_tokens: 120, cached_tokens: 75, reasoning_tokens: 12,
    cache_read_input_tokens: 23, cache_creation_input_tokens: 7 },
  byChannel: {
    gemini: { calls: 2, input_tokens: 200, output_tokens: 20, cached_tokens: 0, cache_read_input_tokens: 23,
      cache_creation_input_tokens: 7, model_elapsed_ms: 40100 },
    gpt: { calls: 1, input_tokens: 1000, output_tokens: 100, cached_tokens: 75, reasoning_tokens: 12, model_elapsed_ms: 50000 },
  },
  usagePartial: false,
  estimatedCost: { enabled: true, currency: 'CNY', pricing_version: 'v1', amount: 2.1251,
    by_channel: { gemini: 0.0051, gpt: 2.12 }, partial: false },
};

it('工程师可展开通道数据，缓存与推理不重复计入总量', () => {
  render(<RunCostSummaryBar metrics={metrics} userId="user" canEditPricing={false} />);
  expect(screen.getByText('1 分 15.2 秒')).toBeTruthy();
  expect(screen.getByText('1,350')).toBeTruthy();
  expect(screen.getByText(/输入 1,230 \/ 输出 120/)).toBeTruthy();
  expect(screen.getByText('¥2.13')).toBeTruthy();
  expect(screen.queryByText('单价设置')).toBeNull();
  expect(screen.queryByRole('table')).toBeNull();
  fireEvent.click(screen.getByRole('button', { name: '通道明细' }));
  const gemini = within(screen.getByRole('row', { name: /Gemini/ }));
  for (const value of ['23', '7', '¥0.0051']) expect(gemini.getByText(value)).toBeTruthy();
  const gpt = within(screen.getByRole('row', { name: /GPT/ }));
  for (const value of ['75', '12', '50.0 秒', '¥2.12']) expect(gpt.getByText(value)).toBeTruthy();
});

it('区分未配置、部分估算、美元和无用量历史记录', () => {
  const { rerender } = render(<RunCostSummaryBar userId="user" metrics={{ ...metrics, estimatedCost: null }} />);
  expect(screen.getByText('未配置单价')).toBeTruthy();
  rerender(<RunCostSummaryBar userId="user" metrics={{ ...metrics, estimatedCost: {
    ...metrics.estimatedCost!, amount: 0.0312, currency: 'USD', partial: true,
  } }} />);
  expect(screen.getByText('$0.0312')).toBeTruthy();
  expect(screen.getByText('部分估算')).toBeTruthy();
  rerender(<RunCostSummaryBar userId="user" metrics={{ ...metrics, usage: null, byChannel: {}, estimatedCost: null }} />);
  expect(screen.getByText('暂无用量')).toBeTruthy();
  expect(screen.queryByText('¥0.00')).toBeNull();
});

it('管理员读取单价并通过无查询参数的 POST 保存，只有成功才通知刷新', async () => {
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
    const saved = vi.fn();
    const fetchMock = vi.fn(async (url: string, init: RequestInit) => {
      expect(url).toBe('/api/ai-quote');
      expect(init.method).toBe('POST');
      const body = JSON.parse(String(init.body));
      if (body.action === 'get-model-pricing') return Response.json({ pricing: null, canEdit: true,
        defaults: { currency: 'CNY', pricing_version: 'v1', by_channel: {} } });
      return Response.json({ canEdit: true, pricing: body.pricing });
    });
    vi.stubGlobal('fetch', fetchMock);
    render(<RunCostSummaryBar metrics={metrics} userId="user" canEditPricing onPricingSaved={saved} />);
    fireEvent.click(screen.getByRole('button', { name: '单价设置' }));
    const dialog = within(await screen.findByRole('dialog', { name: '模型单价设置' }));
    expect((await dialog.findByRole<HTMLSelectElement>('combobox')).value).toBe('CNY');
    const gpt = within(dialog.getByRole('group', { name: 'GPT' }));
    fireEvent.change(gpt.getByLabelText('输入'), { target: { value: '1.2' } });
    fireEvent.click(dialog.getByText('保存'));
    expect(dialog.getByRole('alert').textContent).toContain('请补全 GPT');
    expect(saved).not.toHaveBeenCalled();
    fireEvent.change(gpt.getByLabelText('输出'), { target: { value: '4' } });
    fireEvent.change(gpt.getByLabelText('推理输出'), { target: { value: '4' } });
    fireEvent.change(gpt.getByLabelText('缓存命中'), { target: { value: '0' } });
    fireEvent.click(dialog.getByText('保存'));
    await vi.waitFor(() => expect(saved).toHaveBeenCalledTimes(1));
    expect(JSON.parse(String(fetchMock.mock.calls[1][1].body))).toEqual({
      action: 'save-model-pricing', pricing: { currency: 'CNY', pricing_version: 'v1',
        by_channel: { gpt: { input_tokens: 1.2, output_tokens: 4, reasoning_tokens: 4, cached_tokens: 0 } } },
    });
    expect(screen.queryByRole('dialog')).toBeNull();
  } finally {
    if (prevShowModal) Object.defineProperty(HTMLDialogElement.prototype, 'showModal', prevShowModal);
    else delete (HTMLDialogElement.prototype as Partial<HTMLDialogElement>).showModal;
    if (prevClose) Object.defineProperty(HTMLDialogElement.prototype, 'close', prevClose);
    else delete (HTMLDialogElement.prototype as Partial<HTMLDialogElement>).close;
  }
});
