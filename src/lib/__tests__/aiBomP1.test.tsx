// @vitest-environment jsdom
import * as XLSX from 'xlsx';
import { afterEach, expect, it, vi } from 'vitest';
import { act, cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import AiBomPage from '@/pages/AiBomPage';
import { reviseAiBomJob, type AiBomRevision } from '@/lib/aiBom';

vi.mock('@/lib/supabaseClient', () => ({
  supabase: { auth: { getSession: async () => ({
    data: { session: { user: { id: 'user' }, access_token: 'fixture' } },
  }) } },
}));

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const row = {
  category: '端子', spec: '=MX-5421', brand: 'ABC', colorOrCode: 'WH', unit: 'PCS' as const,
  netQty: 1, cutQty: 2, customerSupplied: false, note: '按图', drawingQty: '2PCS', sourceTag: '图纸BOM' as const,
};
const job = {
  id: 'j1', revisionCount: 0, title: '样例 A', status: 'completed', stage: 'completed', fileNames: ['A.pdf'],
  modelLabel: 'GPT', pageCount: 1, analysisDepth: 'smart', reasoningEffort: 'high', createdAt: '2026-12-01T00:00:00Z',
  result: {
    title: '样例 A', lengthMm: 100, questions: [], techRequirements: [], manualReview: false, notes: '',
    bomItems: [{ ...row, originalSpec: row.spec, sourceIndex: 0, style: 'normal', auditStatus: 'not_reviewed', price: 8 }],
    audit: { status: 'auto_passed', overallVerdict: 'pass', summary: null }, auditFindings: [],
    routing: { fastPath: false, cacheHit: true, criticExecuted: false, escalationReasons: [], pageQuality: [] },
  },
};
const revised = { ...job, revisionCount: 1, title: '修订 A', result: { ...job.result, title: '修订 A',
  bomItems: [{ ...job.result.bomItems[0], cutQty: 3 }] } };
const other = { ...job, id: 'j2', title: '样例 B', result: { ...job.result, title: '样例 B' } };

async function open(save: (body: AiBomRevision) => Promise<Response>) {
  const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
    expect(init.cache).toBe('no-store');
    expect(new Headers(init.headers).get('Authorization')).toBe('Bearer fixture');
    const body = JSON.parse(String(init.body));
    if (body.action === 'bom-list-jobs') return Response.json({ jobs: [job, other] });
    if (body.action === 'bom-list-projects') return Response.json({ projects: [] });
    if (body.action === 'bom-get-job') return Response.json(body.jobId === job.id ? job : other);
    if (body.action === 'bom-revise-job') return save(body);
    throw new Error(body.action);
  });
  vi.stubGlobal('fetch', fetchMock);
  render(<AiBomPage userId="user" />);
  fireEvent.click(await screen.findByText('样例 A'));
  fireEvent.click(await screen.findByText('修订 BOM'));
  return fetchMock;
}

it('validates drafts, synchronizes supply, and cancels without changing saved rows', async () => {
  await open(async () => Response.error());
  expect(screen.getByText('复用历史分析，本次未调用模型')).toBeTruthy();
  expect((screen.getByText('下载 JSON') as HTMLButtonElement).disabled).toBe(true);
  fireEvent.change(screen.getByLabelText('含余量'), { target: { value: '' } });
  expect((screen.getByText('保存并复验') as HTMLButtonElement).disabled).toBe(true);
  fireEvent.click(screen.getByLabelText('客供'));
  expect((screen.getByLabelText('来源') as HTMLSelectElement).value).toBe('客供');
  fireEvent.click(screen.getByText('新增行'));
  fireEvent.click(screen.getAllByText('删除行')[0]);
  expect((screen.getByLabelText('规格') as HTMLInputElement).value).toBe('');
  fireEvent.click(screen.getByText('取消'));
  expect(screen.getByText(row.spec)).toBeTruthy();
});

it('preserves a conflicting draft until explicit reload', async () => {
  await open(async () => Response.json({ error: '冲突' }, { status: 409, headers: { 'X-Request-Id': '0123456789abcdef' } }));
  fireEvent.change(screen.getByLabelText('标题'), { target: { value: '修改中' } });
  fireEvent.click(screen.getByText('保存并复验'));
  const warning = await screen.findByText('版本冲突，草稿已保留。重新加载将放弃当前修改。（追踪码 0123456789abcdef）');
  expect(warning.textContent?.match(/追踪码/g)).toHaveLength(1);
  expect(screen.getByDisplayValue('修改中')).toBeTruthy();
  fireEvent.click(screen.getByText('重新加载'));
  expect(await screen.findByDisplayValue('样例 A')).toBeTruthy();
});

it('saves only editable fields, exports the latest safe version, and escapes formulas', async () => {
  const blobs: Blob[] = [];
  vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: (blob: Blob) => { blobs.push(blob); return 'blob:export'; },
    revokeObjectURL: vi.fn() }));
  vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => undefined);
  const writeText = vi.fn().mockResolvedValue(undefined);
  Object.defineProperty(navigator, 'clipboard', { configurable: true, value: { writeText } });
  const save = vi.fn(async (body: AiBomRevision) => {
    expect(body.bomItems).toEqual([{ ...row, previousIndex: 0, cutQty: 3 }]);
    expect(body.expectedRevision).toBe(0);
    return Response.json(revised);
  });
  await open(save);
  fireEvent.change(screen.getByLabelText('标题'), { target: { value: '修订 A' } });
  fireEvent.change(screen.getByLabelText('含余量'), { target: { value: '3' } });
  fireEvent.click(screen.getByText('保存并复验'));
  await screen.findByText(/人工修订，已执行/);
  expect(save).toHaveBeenCalledTimes(1);
  fireEvent.click(screen.getByText('复制 JSON'));
  fireEvent.click(screen.getByText('下载 JSON'));
  fireEvent.click(screen.getByText('导出 XLSX'));
  await waitFor(() => expect(writeText).toHaveBeenCalledTimes(1));
  const readText = (blob: Blob) => new Promise<string>(resolve => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result));
    reader.readAsText(blob);
  });
  const readBuffer = (blob: Blob) => new Promise<ArrayBuffer>(resolve => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result as ArrayBuffer);
    reader.readAsArrayBuffer(blob);
  });
  const json = JSON.parse(await readText(blobs[0]));
  expect(json).toEqual(JSON.parse(writeText.mock.calls[0][0]));
  expect(json.revisionCount).toBe(1);
  expect(json.routing.cacheHit).toBe(true);
  expect(json.bomItems[0].cutQty).toBe(3);
  expect(json.bomItems[0]).not.toHaveProperty('price');
  expect(blobs[1].type).toBe('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  const workbook = XLSX.read(await readBuffer(blobs[1]), { type: 'array' });
  const rows = XLSX.utils.sheet_to_json<unknown[]>(workbook.Sheets['单图BOM'], { header: 1 });
  expect(rows[1]?.[2]).toBe("'=MX-5421");
  expect(rows[1]?.[7]).toBe(3);
});

it('does not replace another selection when a pending save returns', async () => {
  let finish!: (response: Response) => void;
  const save = vi.fn(() => new Promise<Response>(resolve => { finish = resolve; }));
  await open(save);
  const button = screen.getByText('保存并复验');
  fireEvent.click(button);
  fireEvent.click(button);
  await waitFor(() => expect(save).toHaveBeenCalledTimes(1));
  fireEvent.click(screen.getByText('样例 B'));
  await screen.findByRole('heading', { name: '样例 B' });
  await act(async () => finish(Response.json(revised)));
  expect(screen.getByRole('heading', { name: '样例 B' })).toBeTruthy();
});

it('rejects mismatched project revisions and sessions', async () => {
  const body = { projectId: 'p', jobId: job.id, expectedRevision: 0, title: '测试', lengthMm: null,
    bomItems: [{ ...row, previousIndex: 0 }], questions: [], techRequirements: [] };
  const fetchMock = vi.fn(async () => Response.json({ id: 'p', revisionCount: 1, items: [{ ...revised, projectId: 'other' }],
    summary: {}, aggregatedBom: [] }));
  vi.stubGlobal('fetch', fetchMock);
  await expect(reviseAiBomJob('other', body)).rejects.toThrow('重新登录');
  await expect(reviseAiBomJob('user', body)).rejects.toThrow('不匹配');
  expect(fetchMock).toHaveBeenCalledTimes(1);
});


it('refreshes the edited child, its totals and its sources together', async () => {
  function project(version: number) {
    const child = { ...(version ? revised : job), projectId: 'project', partNo: 'A17', itemOrder: 1, title: '子图 A',
      itemKey: 'P01', included: true, qtyPerSet: 2, quantity: 14 };
    const aggregate = { ...row, materialKey: 'm' + version, materialCode: 'M01', itemCount: 1, jobIds: ['j1'],
      setNetQty: 2, setCutQty: version ? 6 : 4, orderNetQty: 14, orderCutQty: version ? 42 : 28,
      partNos: ['A17'], auditStatus: 'not_reviewed', riskNotes: [],
      breakdown: [{ jobId: 'j1', partNo: 'A17', itemKey: 'P01', qtyPerSet: 2, quantity: 14, sourceIndex: 0,
        netQty: 1, cutQty: version ? 3 : 2 }] };
    return { id: 'project', name: '项目样例', status: 'completed', quantityMode: 'set', setQuantity: 7,
      revisionCount: version, items: [child], itemCount: 1, failedCount: 0, completedCount: 1,
      createdAt: job.createdAt, aggregatedBom: [aggregate], summary: { aggregatedBom: [aggregate], questions: [],
        auditFindings: [], manualReview: false, overallVerdict: 'pass' } };
  }
  vi.stubGlobal('fetch', vi.fn(async (_url: string, init: RequestInit) => {
    const body = JSON.parse(String(init.body));
    if (body.action === 'bom-list-jobs') return Response.json({ jobs: [] });
    if (body.action === 'bom-list-projects') return Response.json({ projects: [project(0)] });
    if (body.action === 'bom-get-project') return Response.json(project(0));
    expect(body).toMatchObject({ action: 'bom-revise-job', jobId: 'j1', projectId: 'project', expectedRevision: 0 });
    return Response.json(project(1));
  }));
  render(<AiBomPage userId="user" />);
  fireEvent.click(await screen.findByRole('button', { name: /整套项目（1）/ }));
  fireEvent.click(await screen.findByText('项目样例'));
  fireEvent.click(await screen.findByRole('button', { name: /逐图明细 BOM/ }));
  fireEvent.click(screen.getByText('子图 A'));
  fireEvent.click(await screen.findByText('修订 BOM'));
  fireEvent.change(screen.getByLabelText('含余量'), { target: { value: '3' } });
  fireEvent.click(screen.getByText('保存并复验'));
  await screen.findByText('修订 A');
  fireEvent.click(screen.getByRole('button', { name: /整套汇总 BOM/ }));
  expect(screen.getByText('42')).toBeTruthy();
  fireEvent.click(screen.getByRole('button', { name: '展开全部来源' }));
  expect(await screen.findByText(/P01 · A17/)).toBeTruthy();
});
