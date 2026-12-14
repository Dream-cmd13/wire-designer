// @vitest-environment jsdom
import { afterEach, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import AiQuotePage from '@/pages/AiQuotePage';

vi.mock('@/lib/supabaseClient', () => ({ supabase: { auth: { getSession: async () => ({
  data: { session: { user: { id: 'eng' }, access_token: 'example' } },
}) } } }));
afterEach(() => { cleanup(); vi.unstubAllGlobals(); });

function upload(name: string) {
  fireEvent.change(screen.getByLabelText('上传图纸'), { target: { files: [new File(['file'], name)] } });
}

it.each(['', 'B 端只压接不插壳'])('submits the drawing with optional notes %s and shows an unpriced review', async notes => {
  const fetchMock = vi.fn<(path: string, request: RequestInit) => Promise<Response>>().mockResolvedValue(Response.json({
    title: '产品 001', model: 'test', quantity: 350, pricing: true, questions: ['核实端子'],
    materials: [], labor: [], totals: null, workbook: 'YWJj',
  }));
  vi.stubGlobal('fetch', fetchMock);
  render(<AiQuotePage userId="eng" />);
  const button = screen.getByRole('button', { name: '开始拆图报价' });
  expect(button.hasAttribute('disabled')).toBe(true);
  upload('线束.pdf');
  fireEvent.change(screen.getByRole('textbox'), { target: { value: notes } });
  fireEvent.change(screen.getByRole('spinbutton'), { target: { value: '350' } });
  fireEvent.click(button);
  expect(await screen.findByText('核实端子')).toBeTruthy();
  expect(screen.getByText(/暂不提供总价/)).toBeTruthy();
  expect(screen.getByRole('button', { name: '下载 Excel' })).toBeTruthy();
  const [url, init] = fetchMock.mock.calls[0];
  expect(url).toBe('/api/ai-quote');
  const body = init.body as FormData;
  expect(body.get('notes')).toBe(notes);
  expect(body.get('quantity')).toBe('350');
  expect((body.get('drawings') as File).name).toBe('线束.pdf');
  fireEvent.click(screen.getByRole('button', { name: '返回修改资料' }));
  expect(screen.queryByText('核实端子')).toBeNull();
  expect((screen.getByRole('textbox') as HTMLTextAreaElement).value).toBe(notes);
});

it('rejects unsupported files and allows removing accepted files', () => {
  render(<AiQuotePage userId="eng" />);
  upload('产品.dwg');
  expect(screen.getByRole('alert').textContent).toContain('PDF');
  upload('产品.jpg');
  fireEvent.click(screen.getByRole('button', { name: '移除 产品.jpg' }));
  expect(screen.getByRole('button', { name: '开始拆图报价' }).hasAttribute('disabled')).toBe(true);
});

it('keeps inputs after an unavailable service and does not retry automatically', async () => {
  const fetchMock = vi.fn(async () => new Response('<html>missing service</html>', { status: 503 }));
  vi.stubGlobal('fetch', fetchMock);
  render(<AiQuotePage userId="eng" />);
  upload('照片.png');
  fireEvent.click(screen.getByRole('button', { name: '开始拆图报价' }));
  expect((await screen.findByRole('alert')).textContent).toContain('暂不可用');
  expect(screen.getByText('照片.png')).toBeTruthy();
  expect(fetchMock).toHaveBeenCalledOnce();
});
