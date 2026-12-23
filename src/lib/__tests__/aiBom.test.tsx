// @vitest-environment jsdom
import * as XLSX from 'xlsx';
import { strToU8, zipSync } from 'fflate';
import { flushSync } from 'react-dom';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { act, cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import {
  buildProjectAggregatedBomWorkbook,
  buildProjectBomJsonPayload,
  buildSingleBomWorkbook,
  buildSingleBomJsonPayload,
  copyTextToClipboard,
  fetchAiBomPageBlob,
  listAiBomJobRevisions,
  listAiBomJobs,
  sanitizeExcelCell,
  type AiBomJobDetail,
  type AiBomProject,
  type AiBomResult,
} from '@/lib/aiBom';
import AiBomPage, { BomReviewStatus } from '@/pages/AiBomPage';

vi.mock('@/lib/supabaseClient', () => ({
  supabase: {
    auth: {
      getSession: async () => ({
        data: { session: { user: { id: 'eng-1' }, access_token: 'session-token' } },
      }),
    },
  },
}));

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const sampleResult: AiBomResult = {
  title: '主控线束-版本A',
  lengthMm: 1200,
  manualReview: true,
  notes: '请核对端子品牌',
  modelLabel: 'Gemini (gemini-test)',
  criticModelLabel: 'GPT (gpt-test)',
  reasoningEffort: 'high',
  analysisDepth: 'deep',
  bomItems: [
    {
      category: '线材',
      spec: '=UL1007 24AWG, "红"',
      brand: '未指定',
      colorOrCode: 'RD',
      unit: 'M',
      netQty: 1.2,
      cutQty: 1.23,
      customerSupplied: false,
      note: 'P1 线表推导\n含余量',
      drawingQty: '按需',
      sourceTag: '图纸BOM',
      style: 'normal',
      isMainMaterial: true,
      auditStatus: 'pass',
      auditSeverity: null,
    },
    {
      category: '端子',
      spec: 'VE0508',
      brand: 'MOLEX',
      colorOrCode: '50079',
      unit: 'PCS',
      netQty: 2,
      cutQty: 2,
      customerSupplied: true,
      note: '客供来料',
      drawingQty: '2PCS',
      sourceTag: '客供',
      style: 'muted',
      isMainMaterial: true,
      auditStatus: 'needs_review',
      auditSeverity: 'warning',
    },
  ],
  techRequirements: ['100% 导通测试', '符合 RoHS'],
  questions: ['请确认第 2 项端子是否允许替代'],
  auditFindings: [
    {
      severity: 'warning',
      targetType: 'material',
      targetIndex: 1,
      category: '端子匹配',
      issue: '24AWG 配 VE0508 偏松',
      evidence: '第 1 页线表标注 24AWG',
      suggestion: '建议改为 VE0308',
      suggestedQty: null,
    },
  ],
  audit: {
    status: 'completed',
    overallVerdict: 'needs_review',
    summary: '初版 BOM 完整，但端子规格存在告警需人工确认。',
  },
};

const sampleJob: AiBomJobDetail = {
  id: 'bom-job-1',
  title: '主控线束-版本A',
  pageCount: 2,
  fileNames: ['主控线束.pdf'],
  modelKey: 'gemini',
  modelLabel: 'Gemini (gemini-test)',
  criticModelKey: 'gpt',
  criticModelLabel: 'GPT (gpt-test)',
  analysisDepth: 'deep',
  reasoningEffort: 'high',
  status: 'completed',
  stage: 'completed',
  failedStage: null,
  notes: '请核对端子品牌',
  error: null,
  result: sampleResult,
  createdAt: '2026-12-17T04:00:00.000Z',
  startedAt: '2026-12-17T04:00:01.000Z',
  finishedAt: '2026-12-17T04:00:35.000Z',
  updatedAt: '2026-12-17T04:00:35.000Z',
};

const sampleProject: AiBomProject = {
  id: 'bom-proj-1',
  name: '控制柜整套线束',
  quantityMode: 'set',
  setQuantity: 10,
  notes: '全套按原厂规格',
  modelKey: 'gemini',
  modelLabel: 'Gemini (gemini-test)',
  criticModelKey: 'gpt',
  criticModelLabel: 'GPT (gpt-test)',
  analysisDepth: 'deep',
  reasoningEffort: 'high',
  status: 'completed',
  stage: 'completed',
  error: null,
  itemCount: 2,
  completedCount: 2,
  failedCount: 0,
  createdAt: '2026-12-17T04:10:00.000Z',
  startedAt: '2026-12-17T04:10:02.000Z',
  finishedAt: '2026-12-17T04:11:00.000Z',
  updatedAt: '2026-12-17T04:11:00.000Z',
  items: [
    {
      ...sampleJob,
      id: 'child-1',
      projectId: 'bom-proj-1',
      clientItemId: 'c1',
      itemKey: 'P01',
      itemOrder: 1,
      partNo: 'H01',
      title: '电源主线',
      qtyPerSet: 2,
      quantity: 20,
      included: true,
    },
  ],
  aggregatedBom: [
    {
      materialCode: 'M01',
      materialKey: '["ul1007 24awg","m",false]',
      category: '线材',
      spec: 'UL1007 24AWG 红',
      brand: '未指定',
      colorOrCode: 'RD',
      unit: 'M',
      customerSupplied: false,
      sourceTag: '图纸BOM',
      style: 'normal',
      setNetQty: 2.4,
      setCutQty: 2.46,
      orderNetQty: 24,
      orderCutQty: 24.6,
      auditStatus: 'needs_review',
      auditSeverity: 'warning',
      riskNotes: ['H01：24AWG 需核对绝缘外径'],
      itemCount: 1,
      jobIds: ['child-1'],
      partNos: ['H01'],
      breakdown: [
        { jobId: 'child-1', itemKey: 'P01', partNo: 'H01', qtyPerSet: 2, quantity: 20, netQty: 1.2, cutQty: 1.23, colorOrCode: 'RD', auditStatus: 'needs_review' },
      ],
    },
  ],
  summary: {
    aggregatedBom: [],
    questions: ['P01 H01：请确认第 2 项端子是否允许替代'],
    auditFindings: [],
    overallVerdict: 'needs_review',
    manualReview: true,
    itemCount: 2,
    completedCount: 2,
    failedCount: 0,
    includedCount: 2,
    materialCount: 1,
  },
};
sampleProject.summary!.aggregatedBom = sampleProject.aggregatedBom;

function stubProjectHistory(...projects: AiBomProject[]) {
  const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
    const parsed = JSON.parse(String(init.body)) as { action: string; projectId?: string };
    if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
    if (parsed.action === 'bom-list-projects') return Response.json({ projects });
    const project = projects.find(item => item.id === parsed.projectId);
    if (parsed.action === 'bom-get-project' && project) return Response.json(project);
    throw new Error(`Unexpected action: ${parsed.action}`);
  });
  vi.stubGlobal('fetch', fetchMock);
  return fetchMock;
}

function deferredResponse() {
  let resolve!: (response: Response) => void;
  let reject!: (error: Error) => void;
  const promise = new Promise<Response>((finish, fail) => {
    resolve = finish;
    reject = fail;
  });
  return { promise, resolve, reject };
}

const runMetrics = {
  wallMs: 12500, usage: { input_tokens: 2468 }, byChannel: {}, usagePartial: false,
  estimatedCost: { enabled: true, currency: 'CNY', pricing_version: 'v1', amount: 9.8765, by_channel: {}, partial: false },
} as const;

describe('aiBom 导出与契约工具', () => {
  it('任务和子图账本不进入单图或整套 JSON 与 XLSX', () => {
    const job = { ...sampleJob, runMetrics };
    const project = { ...sampleProject, runMetrics, items: sampleProject.items.map(item => ({ ...item, runMetrics })) };
    expect(buildSingleBomJsonPayload(job)).toEqual(buildSingleBomJsonPayload(sampleJob));
    expect(buildProjectBomJsonPayload(project)).toEqual(buildProjectBomJsonPayload(sampleProject));
    for (const workbook of [buildSingleBomWorkbook(job.result!), buildProjectAggregatedBomWorkbook(project)]) {
      const sheet = workbook.Sheets[workbook.SheetNames[0]];
      expect(JSON.stringify(XLSX.utils.sheet_to_json(sheet, { header: 1 }))).not.toMatch(/runMetrics|estimatedCost|input_tokens|9\.8765|2468|花费/);
    }
  });
  it('sanitizeExcelCell 防止公式注入且保留纯数字与清洗控制字符', () => {
    expect(sanitizeExcelCell('=SUM(A1)')).toBe("'=SUM(A1)");
    expect(sanitizeExcelCell('+cmd')).toBe("'+cmd");
    expect(sanitizeExcelCell('@evil')).toBe("'@evil");
    expect(sanitizeExcelCell('-cmd')).toBe("'-cmd");
    expect(sanitizeExcelCell('-12.5')).toBe('-12.5');
    expect(sanitizeExcelCell(-12.5)).toBe(-12.5);
    expect(sanitizeExcelCell(1.23)).toBe(1.23);
    expect(sanitizeExcelCell(Number.NaN)).toBe('');
    expect(sanitizeExcelCell('A\u0000, "B"\nC')).toBe('A, "B"\nC');
  });

  it('buildSingleBomWorkbook 与 buildProjectAggregatedBomWorkbook 保留数值类型且无价格/工价列', () => {
    const singleBook = buildSingleBomWorkbook(sampleResult);
    expect(singleBook.SheetNames).toEqual(['单图BOM']);
    const singleBytes = XLSX.write(singleBook, { type: 'array', bookType: 'xlsx' }) as ArrayBuffer;
    const singleParsed = XLSX.read(singleBytes, { type: 'array' });
    const singleRows = XLSX.utils.sheet_to_json<unknown[]>(singleParsed.Sheets['单图BOM'], { header: 1 });
    expect(singleRows[0]).toEqual(['序号', '类别', '规格型号', '品牌', '颜色/料号', '单位', '单件净用量', '含余量用量',
      '图纸标注', '来源标签', '客供', '复核状态', '备注']);
    expect(singleRows[1]?.[0]).toBe(1);
    expect(singleRows[1]?.[2]).toBe("'=UL1007 24AWG, \"红\"");
    expect(singleRows[1]?.[9]).toBe('图纸BOM');
    expect(singleRows[1]?.[10]).toBe('否');
    expect(singleRows[1]?.[11]).toBe('通过');
    expect(singleRows[2]?.[0]).toBe(2);
    expect(typeof singleRows[2]?.[6]).toBe('number');
    expect(singleRows[2]?.[9]).toBe('客供');
    expect(singleRows[2]?.[10]).toBe('是');
    expect(singleRows[2]?.[11]).toBe('需复核');
    expect(singleRows[0]).not.toContain('单价');

    const projectBook = buildProjectAggregatedBomWorkbook(sampleProject);
    expect(projectBook.SheetNames).toEqual(['汇总BOM']);
    const projectBytes = XLSX.write(projectBook, { type: 'array', bookType: 'xlsx' }) as ArrayBuffer;
    const projectParsed = XLSX.read(projectBytes, { type: 'array' });
    const projectRows = XLSX.utils.sheet_to_json<unknown[]>(projectParsed.Sheets['汇总BOM'], { header: 1 });
    expect(projectRows[0]).toEqual(['物料编码', '类别', '规格型号', '品牌', '颜色/料号', '单位', '单套净用量', '单套含余量用量',
      '订单净用量', '订单含余量用量', '客供', '来源标签', '涉及子图数', '涉及图号', '复核状态', '风险提示']);
    expect(projectRows[1]).toEqual(['M01', '线材', 'UL1007 24AWG 红', '未指定', 'RD', 'M', 2.4, 2.46, 24, 24.6,
      '否', '图纸BOM', 1, 'H01', '需复核', 'H01：24AWG 需核对绝缘外径']);
  });

  it('JSON 导出契约仅包含纯 BOM 字段，不含报价或工价', () => {
    const single = buildSingleBomJsonPayload(sampleJob);
    expect(single.bomItems).toHaveLength(2);
    expect('labor' in single).toBe(false);
    expect('totals' in single).toBe(false);

    const project = buildProjectBomJsonPayload(sampleProject);
    expect(project.aggregatedBom).toHaveLength(1);
    expect(project.overallVerdict).toBe('needs_review');
    expect(project.items[0]?.result?.bomItems).toHaveLength(2);
  });

  it('嵌套明细、证据和修正记录按字段导出', () => {
    const project = structuredClone(sampleProject);
    const child = project.items[0].result!;
    const extra = { unitPrice: 11, pricing: true, snapshot: { totals: 1 }, sourceUrl: 'hidden' };
    Object.assign(project.aggregatedBom[0].breakdown[0], extra);
    Object.assign(child.bomItems[0], extra);
    Object.assign(child.audit, extra);
    const before = { netQty: 600, cutQty: 630, ...extra };
    child.appliedPatches = [{ origin: 'rule', ruleId: 'unit_scale', evidenceId: 'a', fingerprint: 'b',
      reason: '换算', location: '第1页', targetIndex: 0, before, after: { netQty: .6, cutQty: .63 } }];
    const exported = JSON.stringify(buildProjectBomJsonPayload(project));
    expect(exported).not.toMatch(/unitPrice|pricing|snapshot|totals|sourceUrl/);
    expect(exported).toContain('"cutQty":0.63');
  });

  it.each([
    ['auto_passed', '规则直通，未调用反方'], ['completed', '已升级复核'],
    ['failed', '复核失败'], ['skipped', '快速档未复核'],
  ] as const)('复核状态 %s', (status, label) => {
    const executed = status === 'completed' || status === 'failed';
    render(<BomReviewStatus result={{ ...sampleResult, analysisDepth: 'smart', audit: { ...sampleResult.audit, status },
      routing: { requestedDepth: 'smart', requestedEffort: 'high', extractionEffort: 'medium',
        criticEffort: executed ? 'high' : null, criticExecuted: executed, escalationReasons: [], pageQuality: [] } }} />);
    expect(screen.getByText(label)).toBeTruthy();
    expect(Boolean(screen.queryByText(/gpt-test/))).toBe(executed);
  });

  it('copyTextToClipboard 在非 HTTPS 环境下可降级到 execCommand', async () => {
    Object.defineProperty(navigator, 'clipboard', { value: undefined, configurable: true });
    const execCommand = vi.fn(() => true);
    Object.defineProperty(document, 'execCommand', { value: execCommand, configurable: true });
    await copyTextToClipboard('{"ok":true}');
    expect(execCommand).toHaveBeenCalledWith('copy');
  });
});

describe('AiBomPage 页面交互', () => {
  it('提交单图纯 BOM 并支持复制 JSON 与导出 XLSX', async () => {
    const writeText = vi.fn(async (text: string) => {
      void text;
    });
    Object.defineProperty(navigator, 'clipboard', { value: { writeText }, configurable: true });
    const createObjectURL = vi.fn(() => 'blob:mock-xlsx');
    const revokeObjectURL = vi.fn();
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL, revokeObjectURL }));
    const clickSpy = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => undefined);

    const fetchMock = vi.fn(async (url: string, init: RequestInit) => {
      expect(url).toBe('/api/ai-quote');
      expect(init.method).toBe('POST');
      if (init.body instanceof FormData) {
        expect(init.body.get('channel')).toBe('bom');
        expect(init.body.get('analysisDepth')).toBe('smart');
        expect(init.body.get('criticModelKey')).toBe('auto');
        expect(init.body.get('notes')).toBe('请核对端子品牌');
        return Response.json({ ...sampleJob, runMetrics }, { status: 202 });
      }
      const parsed = JSON.parse(String(init.body)) as { action: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [] });
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" userRole="engineer" />);
    await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));

    const fileInput = document.querySelector('input[type="file"]') as HTMLInputElement;
    fireEvent.change(fileInput, { target: { files: [new File(['png'], '主控线束.png', { type: 'image/png' })] } });
    expect(await screen.findByText('主控线束.png')).toBeTruthy();
    fireEvent.change(screen.getByPlaceholderText(/例如：客户指定压接端子/), { target: { value: '请核对端子品牌' } });
    fireEvent.click(screen.getByRole('button', { name: '开始纯 BOM 拆解' }));

    expect(await screen.findByRole('heading', { name: '主控线束-版本A' })).toBeTruthy();
    expect(screen.getByText('¥9.88')).toBeTruthy();
    expect(screen.queryByText('单价设置')).toBeNull();
    expect(screen.getByText('24AWG 配 VE0508 偏松')).toBeTruthy();
    expect(screen.getByText('VE0508')).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: '复制 JSON' }));
    await waitFor(() => expect(writeText).toHaveBeenCalledTimes(1));
    expect(JSON.parse(writeText.mock.calls[0][0] as string).title).toBe('主控线束-版本A');
    expect(writeText.mock.calls[0][0]).not.toMatch(/runMetrics|estimatedCost|input_tokens/);

    fireEvent.click(screen.getByRole('button', { name: '导出 XLSX' }));
    expect(createObjectURL).toHaveBeenCalledTimes(1);
    expect(clickSpy).toHaveBeenCalledTimes(1);
  });

  it('加载整套项目汇总 BOM 并展开子图 breakdown', async () => {
    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string; projectId?: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [sampleProject] });
      if (parsed.action === 'bom-get-project' && parsed.projectId === 'bom-proj-1') {
        return Response.json({ ...sampleProject, runMetrics });
      }
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" userRole="admin" />);
    fireEvent.click(await screen.findByRole('button', { name: /整套项目（1）/ }));
    fireEvent.click(await screen.findByText('控制柜整套线束'));

    expect(await screen.findByText('M01')).toBeTruthy();
    expect(screen.getByText('¥9.88')).toBeTruthy();
    expect(screen.getByRole('button', { name: '单价设置' })).toBeTruthy();
    expect(screen.getByText('UL1007 24AWG 红')).toBeTruthy();
    expect(screen.getByText('需复核')).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: '展开 UL1007 24AWG 红 子图来源' }));
    expect(await screen.findByText('P01 · H01')).toBeTruthy();
    expect(screen.getByText('风险提示：H01：24AWG 需核对绝缘外径')).toBeTruthy();
    expect(screen.getByText(/净 1.2 \/ 含余量 1.23/)).toBeTruthy();
  });

  it('汇总来源可独立展开，筛选内批量操作保留其他物料的展开状态', async () => {
    const wire = sampleProject.aggregatedBom[0];
    const terminal = {
      ...wire, materialKey: 'terminal', materialCode: 'M02', category: '端子', spec: 'VE0508',
      auditStatus: 'pass' as const, auditSeverity: null, riskNotes: [],
      partNos: ['LONG-625214120046123456'],
      breakdown: wire.breakdown.map(part => ({ ...part, itemKey: 'P02', partNo: 'LONG-625214120046123456', colorOrCode: '红 / 白 / 绿 / 黑' })),
    };
    const project = { ...sampleProject, aggregatedBom: [wire, terminal] };
    const fetchMock = stubProjectHistory(project);

    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByRole('button', { name: '整套项目（1）' }));
    fireEvent.click(await screen.findByText(project.name));
    await screen.findByText('M02');
    const requestsBeforeClicks = fetchMock.mock.calls.length;

    const terminalRow = screen.getByRole('row', { name: /M02.*VE0508/ });
    const terminalSource = within(terminalRow).getByRole('button', { name: /子图来源.*1 张/ });
    fireEvent.click(terminalSource);
    expect(terminalSource.getAttribute('aria-expanded')).toBe('true');
    expect(screen.getByText('P02 · LONG-625214120046123456')).toBeTruthy();
    expect(screen.getByText('红 / 白 / 绿 / 黑')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '展开 UL1007 24AWG 红 子图来源' }));
    expect(screen.getByText('P01 · H01')).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: /逐图明细 BOM/ }));
    fireEvent.click(screen.getByRole('button', { name: /整套汇总 BOM/ }));
    expect(screen.getByText('P02 · LONG-625214120046123456')).toBeTruthy();
    expect(screen.getByText('P01 · H01')).toBeTruthy();

    const category = screen.getByRole('combobox', { name: '物料类别' });
    const wireCategory = within(category).getByRole<HTMLOptionElement>('option', { name: '线材（1）' });
    fireEvent.change(category, { target: { value: wireCategory.value } });
    fireEvent.click(screen.getByRole('button', { name: '收起全部来源' }));
    await screen.findByRole('button', { name: '展开全部来源' });
    expect(screen.queryByText('P01 · H01')).toBeNull();

    await act(async () => {
      const expand = screen.getByRole<HTMLButtonElement>('button', { name: '展开全部来源' });
      flushSync(() => { expand.click(); });
      expect(expand.getAttribute('aria-busy')).toBe('true');
      expect(expand.disabled).toBe(true);
      expect(screen.queryByText('P01 · H01')).toBeNull();
      flushSync(() => { fireEvent.change(category, { target: { value: '端子' } }); });
      expect(screen.getByText('P02 · LONG-625214120046123456')).toBeTruthy();
      flushSync(() => { fireEvent.click(screen.getByRole('button', { name: '收起 VE0508 子图来源（1 张）' })); });
      expect(screen.queryByText('P02 · LONG-625214120046123456')).toBeNull();
    });
    fireEvent.change(category, { target: { value: wireCategory.value } });
    expect(await screen.findByText('P01 · H01')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '收起全部来源' }));
    await screen.findByRole('button', { name: '展开全部来源' });
    fireEvent.click(screen.getByRole('button', { name: '清空筛选' }));
    expect(screen.queryByText('P02 · LONG-625214120046123456')).toBeNull();
    expect(screen.queryByText('P01 · H01')).toBeNull();

    fireEvent.click(screen.getByRole('checkbox', { name: '只看需复核' }));
    expect(screen.queryByText('M02')).toBeNull();
    fireEvent.change(category, { target: { value: wireCategory.value } });
    const search = screen.getByRole<HTMLInputElement>('textbox', { name: '筛选汇总物料' });
    fireEvent.change(search, { target: { value: 'missing' } });
    fireEvent.click(screen.getByRole('button', { name: '清除搜索' }));
    expect(search.value).toBe('');
    expect((category as HTMLSelectElement).value).toBe(wireCategory.value);
    expect(screen.getByRole<HTMLInputElement>('checkbox', { name: '只看需复核' }).checked).toBe(true);
    expect(screen.getByText('M01')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '清空筛选' }));
    fireEvent.change(screen.getByRole('textbox', { name: '筛选汇总物料' }), { target: { value: 'long-625214' } });
    expect(screen.queryByText('M01')).toBeNull();
    const source = screen.getByRole('button', { name: '展开 VE0508 子图来源（1 张）' });
    expect(source.getAttribute('aria-expanded')).toBe('false');
    expect(fetchMock.mock.calls.length).toBe(requestsBeforeClicks);
  });

  it('切换项目会重置筛选和展开，独立用量来源保留客供和件数', async () => {
    const wire = sampleProject.aggregatedBom[0];
    const independent: AiBomProject = {
      ...sampleProject,
      id: 'bom-independent',
      name: '独立子图订单',
      quantityMode: 'independent',
      aggregatedBom: [{ ...wire, sourceTag: '客供', customerSupplied: true, setNetQty: null, setCutQty: null }],
    };
    stubProjectHistory(sampleProject, independent);

    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByRole('button', { name: '整套项目（2）' }));
    fireEvent.click(await screen.findByText(sampleProject.name));
    const toggle = await screen.findByRole('button', { name: '展开 UL1007 24AWG 红 子图来源' });
    fireEvent.click(toggle);
    fireEvent.click(screen.getByRole('checkbox', { name: '只看需复核' }));
    fireEvent.change(screen.getByRole('textbox', { name: '筛选汇总物料' }), { target: { value: '不存在的型号' } });
    expect(screen.getByText('没有匹配的物料')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '清空筛选' }));
    expect(screen.getByRole('button', { name: '收起 UL1007 24AWG 红 子图来源' })).toBeTruthy();
    fireEvent.click(screen.getByRole('checkbox', { name: '只看需复核' }));
    fireEvent.change(screen.getByRole('textbox', { name: '筛选汇总物料' }), { target: { value: '不存在的型号' } });

    fireEvent.click(screen.getByText(independent.name));
    const independentToggle = await screen.findByRole('button', { name: '展开 UL1007 24AWG 红 子图来源' });
    expect(independentToggle.getAttribute('aria-expanded')).toBe('false');
    expect((screen.getByRole('textbox', { name: '筛选汇总物料' }) as HTMLInputElement).value).toBe('');
    expect((screen.getByRole('checkbox', { name: '只看需复核' }) as HTMLInputElement).checked).toBe(false);
    expect(screen.queryByRole('columnheader', { name: '单套用量' })).toBeNull();
    expect(screen.getByRole('columnheader', { name: '订单用量' })).toBeTruthy();
    expect(screen.getByText('客供')).toBeTruthy();
    fireEvent.click(independentToggle);
    expect(screen.getByText(/含余量 1.23 × 20 件/)).toBeTruthy();
  });

  it('历史详情仅标记最后一次选择，失败后可重试', async () => {
    const another = { ...sampleProject, id: 'bom-proj-2', name: '备用项目' };
    const fetchMock = stubProjectHistory(sampleProject, another);
    const slow = deferredResponse();
    const pending = deferredResponse();
    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByRole('button', { name: '整套项目（2）' }));
    const first = await screen.findByRole('button', { name: /^控制柜整套线束/ });
    const second = screen.getByRole('button', { name: /^备用项目/ });

    fetchMock.mockImplementationOnce(() => slow.promise).mockImplementationOnce(() => pending.promise);
    fireEvent.click(first);
    expect(first.getAttribute('aria-busy')).toBe('true');
    fireEvent.click(second);
    expect(first.getAttribute('aria-busy')).toBe('false');
    expect(second.getAttribute('aria-busy')).toBe('true');
    await waitFor(() => expect(fetchMock.mock.calls).toHaveLength(4));
    await act(async () => { slow.resolve(Response.json(sampleProject)); });
    expect(second.getAttribute('aria-busy')).toBe('true');
    expect(screen.queryByRole('heading', { name: sampleProject.name })).toBeNull();
    pending.reject(new Error('历史请求失败'));
    expect((await screen.findByRole('alert')).textContent).toContain('连接 BOM 服务失败');
    expect(second.getAttribute('aria-busy')).toBe('false');
    expect(screen.queryByRole('heading', { name: sampleProject.name })).toBeNull();

    fireEvent.click(second);
    expect(await screen.findByRole('heading', { name: another.name })).toBeTruthy();
    expect(second.getAttribute('aria-current')).toBe('true');
  });

  it('窄屏历史栏可重新展开，选中记录后自动收起', async () => {
    const query = Object.assign(new EventTarget(), { matches: false });
    vi.stubGlobal('matchMedia', vi.fn(() => query));
    const fetchMock = stubProjectHistory(sampleProject);
    render(<AiBomPage userId="eng-1" />);

    const history = () => screen.queryByRole('complementary', { name: '纯 BOM 历史记录' });
    const openHistory = () => fireEvent.click(screen.getByRole('button', { name: '展开历史栏' }));
    expect(history()).toBeNull();
    openHistory();
    expect(history()).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '收起历史栏' }));
    expect(history()).toBeNull();
    openHistory();
    fireEvent.click(await screen.findByRole('button', { name: '整套项目（1）' }));
    fetchMock.mockRejectedValueOnce(new Error('历史请求失败'));
    fireEvent.click(await screen.findByRole('button', { name: /^控制柜整套线束/ }));
    expect((await within(history()!).findByRole('alert')).textContent).toContain('可再次点击记录重试');
    fireEvent.click(await screen.findByRole('button', { name: /^控制柜整套线束/ }));
    expect(await screen.findByRole('heading', { name: sampleProject.name })).toBeTruthy();
    expect(history()).toBeNull();

    openHistory();
    expect(screen.getByRole('button', { name: /^控制柜整套线束/, current: true })).toBeTruthy();
  });

  it('历史草稿项目支持直接点击启动拆解', async () => {
    const draftProject: AiBomProject = {
      ...sampleProject,
      id: 'bom-draft-1',
      name: '待启动草稿',
      status: 'draft',
      stage: 'draft',
      completedCount: 0,
      summary: null,
      aggregatedBom: [],
    };
    const startedProject: AiBomProject = {
      ...draftProject,
      status: 'running',
      stage: 'analyzing',
    };
    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string; projectId?: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [draftProject] });
      if (parsed.action === 'bom-get-project' && parsed.projectId === 'bom-draft-1') return Response.json(draftProject);
      if (parsed.action === 'bom-start-project' && parsed.projectId === 'bom-draft-1') return Response.json(startedProject, { status: 202 });
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByRole('button', { name: /整套项目（1）/ }));
    fireEvent.click(await screen.findByText('待启动草稿'));

    const startBtn = await screen.findByRole('button', { name: '启动拆解' });
    fireEvent.click(startBtn);

    await waitFor(() => {
      expect(fetchMock).toHaveBeenCalledWith(
        '/api/ai-quote',
        expect.objectContaining({
          body: JSON.stringify({ action: 'bom-start-project', projectId: 'bom-draft-1' }),
        }),
      );
    });
  });

  it('在单图模式拖入压缩包（即使 ≤5 张）自动切换至整套项目并支持去重与清空列表', async () => {
    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [] });
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));

    const archive = new File(
      [zipSync({
        '6252141200460+X1电池通讯线.pdf': strToU8('pdf-1'),
        '6252141200461+3588电源线.pdf': strToU8('pdf-2'),
      })],
      '2D图纸-1.zip',
    );
    const singleDrop = screen.getByRole('group', { name: '单图纯 BOM 拖放区' });
    fireEvent.drop(singleDrop, { dataTransfer: { files: [archive] } });

    expect(await screen.findByText(/检测到压缩包，已自动切换至「整套项目」/)).toBeTruthy();
    expect(screen.getByRole('tab', { name: /整套项目/, selected: true })).toBeTruthy();
    expect((screen.getByLabelText('项目名称') as HTMLInputElement).value).toBe('2D图纸-1');
    expect((screen.getByLabelText('子图 P01 图号') as HTMLInputElement).value).toBe('6252141200460');
    expect((screen.getByLabelText('子图 P02 图号') as HTMLInputElement).value).toBe('6252141200461');

    // 重复拖入同一压缩包应自动去重，不叠加重复行
    const projectDrop = screen.getByRole('group', { name: '整套项目图纸拖放区' });
    fireEvent.drop(projectDrop, { dataTransfer: { files: [archive] } });
    expect(await screen.findByText(/均已在当前列表中，已跳过重复导入/)).toBeTruthy();
    expect(screen.queryByLabelText('子图 P03 图号')).toBeNull();

    // 追加附件页并支持单个移除
    const plusPageInputs = document.querySelectorAll('input[type="file"][accept=".pdf,.jpg,.jpeg,.png"]');
    fireEvent.change(plusPageInputs[0], {
      target: { files: [new File(['extra'], '附页2.png', { type: 'image/png' })] },
    });
    expect(await screen.findByText('附页2.png')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '移除附件 附页2.png' }));
    expect(screen.queryByText('附页2.png')).toBeNull();

    // 一键清空列表
    fireEvent.click(screen.getByRole('button', { name: '清空列表' }));
    expect(screen.queryByLabelText('子图 P01 图号')).toBeNull();
  });

  it('在单图模式拖入不同图号多图自动切整套项目，普通多页图留在单图且可一键转入项目', async () => {
    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [] });
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));

    // 普通多页图留在单图模式
    const singleDrop = screen.getByRole('group', { name: '单图纯 BOM 拖放区' });
    fireEvent.drop(singleDrop, {
      dataTransfer: {
        files: [
          new File(['p1'], '主控线束-正面.png', { type: 'image/png' }),
          new File(['p2'], '主控线束-背面.png', { type: 'image/png' }),
        ],
      },
    });
    expect(await screen.findByText('主控线束-正面.png')).toBeTruthy();
    expect(screen.getByRole('tab', { name: /单图纯 BOM/, selected: true })).toBeTruthy();

    // 可手动一键转为整套项目
    fireEvent.click(screen.getByRole('button', { name: /转为整套项目（2 张）/ }));
    expect(await screen.findByText(/已转为「整套项目」批量模式/)).toBeTruthy();
    expect(screen.getByRole('tab', { name: /整套项目/, selected: true })).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '清空列表' }));

    // 切回单图模式，拖入不同图号的多张图纸 -> 自动切换整套项目
    fireEvent.click(screen.getByRole('tab', { name: /单图纯 BOM/ }));
    const dropAgain = screen.getByRole('group', { name: '单图纯 BOM 拖放区' });
    fireEvent.drop(dropAgain, {
      dataTransfer: {
        files: [
          new File(['a'], '6252141200460+X1电池通讯线.pdf', { type: 'application/pdf' }),
          new File(['b'], '6252141200461+3588电源线.pdf', { type: 'application/pdf' }),
        ],
      },
    });
    expect(await screen.findByText(/检测到多款不同图号子图，已自动切换至「整套项目」/)).toBeTruthy();
    expect(screen.getByRole('tab', { name: /整套项目/, selected: true })).toBeTruthy();
  });

  it('导入超过 30 张子图时严格拦截并给出错误提示', async () => {
    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [] });
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));

    const entries = Object.fromEntries(
      Array.from({ length: 31 }, (_, i) => [`P${String(i + 1).padStart(2, '0')}+线束${i + 1}.pdf`, strToU8(`pdf-${i}`)]),
    );
    const oversizedArchive = new File([zipSync(entries)], '超大项目.zip');
    fireEvent.drop(screen.getByRole('group', { name: '单图纯 BOM 拖放区' }), {
      dataTransfer: { files: [oversizedArchive] },
    });

    expect((await screen.findByRole('alert')).textContent).toContain('单项目最多支持 30 张');
    expect(screen.getByRole('tab', { name: /单图纯 BOM/, selected: true })).toBeTruthy();
  });

  it('进行中项目展示进度条与逐图状态筛选，长篇反方复核默认折叠以便直接查看 BOM 表', async () => {
    const denseQuestions = [
      '问题 1：核对线径规格',
      '问题 2：核对端子品牌',
      '问题 3：核对热缩管长度',
      '问题 4：核对号码管字样',
    ];
    const runningProject: AiBomProject = {
      ...sampleProject,
      id: 'bom-running-1',
      name: '2D图纸-1',
      status: 'running',
      stage: 'analyzing',
      itemCount: 3,
      completedCount: 1,
      failedCount: 0,
      summary: null,
      aggregatedBom: [],
      items: [
        {
          ...sampleProject.items[0],
          id: 'child-done',
          itemKey: 'P01',
          partNo: '6252141200461',
          title: '3588电源线',
          status: 'completed',
          result: {
            ...sampleResult,
            questions: denseQuestions,
          },
        },
        {
          ...sampleProject.items[0],
          id: 'child-run',
          itemKey: 'P02',
          partNo: '6252141200462',
          title: 'J19-CAN通讯线',
          status: 'running',
          stage: 'analyzing',
          result: null,
        },
        {
          ...sampleProject.items[0],
          id: 'child-queue',
          itemKey: 'P03',
          partNo: '6252141200463',
          title: '急停开关线',
          status: 'queued',
          stage: 'queued',
          result: null,
        },
      ],
    };

    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string; projectId?: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [runningProject] });
      if (parsed.action === 'bom-get-project' && parsed.projectId === 'bom-running-1') {
        return Response.json(runningProject);
      }
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByRole('button', { name: /整套项目（1）/ }));
    fireEvent.click(await screen.findByText('2D图纸-1'));

    // 进行中且汇总为空时自动定位到逐图明细并显示进度条
    expect(await screen.findByRole('progressbar')).toBeTruthy();
    expect(screen.getByText('33%（1/3）')).toBeTruthy();
    expect(screen.getByText('2 项物料')).toBeTruthy();

    // 批量展开已完成子图后，长篇复核仍默认折叠，BOM 表直接可见
    fireEvent.click(screen.getByRole('button', { name: '展开已完成（1）' }));
    expect(await screen.findByText('VE0508')).toBeTruthy();
    expect(screen.queryByText('问题 4：核对号码管字样')).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /展开复核详情（5 项）/ }));
    expect(screen.getByText('问题 4：核对号码管字样')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '收起全部子图' }));
    await screen.findByRole('button', { name: '展开已完成（1）' });
    expect(screen.queryByText('VE0508')).toBeNull();

    // 按状态筛选“排队中”仅保留 P03
    fireEvent.click(screen.getByRole('button', { name: /排队中\s*1/ }));
    expect(screen.getByText('6252141200463')).toBeTruthy();
    expect(screen.queryByText('6252141200461')).toBeNull();

    // 取消项目需经过统一 ConfirmToast 二次确认
    let cancelCalls = 0;
    const cancelMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string; projectId?: string };
      if (parsed.action === 'bom-cancel-project' && parsed.projectId === 'bom-running-1') {
        cancelCalls += 1;
        return Response.json({ ...runningProject, status: 'cancelled', stage: 'cancelled' });
      }
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', cancelMock);

    fireEvent.click(screen.getByRole('button', { name: '取消项目' }));
    expect(screen.getByRole('alertdialog')).toBeTruthy();
    expect(screen.getByText('确认取消项目')).toBeTruthy();
    expect(cancelCalls).toBe(0);
    fireEvent.click(screen.getByRole('button', { name: '暂不取消' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(cancelCalls).toBe(0);

    fireEvent.click(screen.getByRole('button', { name: '取消项目' }));
    fireEvent.keyDown(window, { key: 'Escape' });
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(cancelCalls).toBe(0);

    fireEvent.click(screen.getByRole('button', { name: '取消项目' }));
    fireEvent.click(screen.getByRole('button', { name: '确认取消' }));
    await waitFor(() => expect(cancelCalls).toBe(1));
  });

  it('项目汇总折叠态阻断提示会显示物料序号以区分同图多行同类规则', async () => {
    const projectWithBlockers: AiBomProject = {
      ...sampleProject,
      id: 'bom-proj-blockers',
      name: '同图多行并线阻断',
      summary: {
        ...sampleProject.summary!,
        overallVerdict: 'high_risk',
        auditFindings: [
          {
            origin: 'rule', ruleId: 'parallel', severity: 'blocker', targetType: 'material', targetIndex: 2,
            category: '工程校验', issue: '并线根数及逐根用量未落实，禁止按单根计算。',
            evidence: '1C*2', suggestion: '请核对原图', suggestedQty: null,
            jobId: 'child-1', partNo: '6252141200467', itemKey: 'P08',
          },
          {
            origin: 'rule', ruleId: 'parallel', severity: 'blocker', targetType: 'material', targetIndex: 3,
            category: '工程校验', issue: '并线根数及逐根用量未落实，禁止按单根计算。',
            evidence: '1C*2', suggestion: '请核对原图', suggestedQty: null,
            jobId: 'child-1', partNo: '6252141200467', itemKey: 'P08',
          },
        ],
      },
    };
    stubProjectHistory(projectWithBlockers);
    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByRole('button', { name: /整套项目（1）/ }));
    fireEvent.click(await screen.findByText('同图多行并线阻断'));
    expect(await screen.findByText('物料 #3')).toBeTruthy();
    expect(screen.getByText('物料 #4')).toBeTruthy();
  });

  it('整套项目支持折叠策略摘要、子图队列筛选以及上传态精准进度按钮文案', async () => {
    const uploadDeferred = deferredResponse();
    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      if (init.body instanceof FormData) {
        return uploadDeferred.promise;
      }
      const parsed = JSON.parse(String(init.body)) as { action: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [] });
      if (parsed.action === 'bom-create-project') {
        return Response.json({ ...sampleProject, id: 'proj-upload-1', status: 'draft', stage: 'draft', items: [] });
      }
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));

    const entries = Object.fromEntries(
      Array.from({ length: 6 }, (_, i) => [
        `625214120046${i}+子图名称${i + 1}.pdf`,
        strToU8(`pdf-${i}`),
      ]),
    );
    const archive = new File([zipSync(entries)], '2D图纸-测试.zip');
    fireEvent.drop(screen.getByRole('group', { name: '单图纯 BOM 拖放区' }), {
      dataTransfer: { files: [archive] },
    });

    // 大模型配置默认折叠，展开填写后收起显示「已填公共说明」
    expect(await screen.findByLabelText('子图 P01 图号')).toBeTruthy();
    expect(screen.queryByPlaceholderText(/所有连接器统一按原厂品牌提取/)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /大模型配置修改/ }));
    fireEvent.change(screen.getByPlaceholderText(/所有连接器统一按原厂品牌提取/), {
      target: { value: '全部采用原厂连接器' },
    });
    fireEvent.click(screen.getByRole('button', { name: /大模型配置修改/ }));
    expect(screen.getByText('已填公共说明')).toBeTruthy();

    // 超过 6 张子图支持快速筛选与清除
    const filterInput = screen.getByRole('textbox', { name: '筛选子图队列' });
    fireEvent.change(filterInput, { target: { value: '6252141200465' } });
    expect(screen.queryByLabelText('子图 P01 图号')).toBeNull();
    expect(screen.getByLabelText('子图 P06 图号')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: '清除子图筛选' }));
    expect(screen.getByLabelText('子图 P01 图号')).toBeTruthy();

    // 提交上传中，主按钮显示真实上传进度而非误导性的「继续上传并启动」
    fireEvent.click(screen.getByRole('button', { name: '提交整套拆解（6 张子图）' }));
    expect(await screen.findByRole('button', { name: /正在上传（1\/6）/ })).toBeTruthy();
    expect(screen.queryByRole('button', { name: '继续上传并启动' })).toBeNull();

    // 清理挂起的请求，避免测试泄漏
    await act(async () => {
      uploadDeferred.reject(new Error('模拟中断'));
    });
    expect(await screen.findByRole('button', { name: '继续上传并启动' })).toBeTruthy();
  });
});


it('仅在需要排查的 HTTP 错误展示合法追踪码，保留状态且不自动重试', async () => {
  const id = '0123456789abcdef';
  for (const status of [400, 409, 429, 500, 599]) {
    const send = vi.fn(async () => Response.json({ error: '服务错误' }, { status, headers: { 'X-Request-Id': id } }));
    vi.stubGlobal('fetch', send);
    await expect(listAiBomJobs('eng-1')).rejects.toMatchObject({
      status, requestId: id, message: status === 400 ? '服务错误' : '服务错误（追踪码 0123456789abcdef）',
    });
    expect(send).toHaveBeenCalledTimes(1);
  }
  for (const raw of ['', id.toUpperCase(), id + '0', id.slice(1), id]) {
    vi.stubGlobal('fetch', async () => new Response('bad gateway', {
      status: 502, headers: raw ? { 'X-Request-Id': raw } : {},
    }));
    const error = await listAiBomJobs('eng-1').catch((cause: Error) => cause);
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
  await expect(listAiBomJobs('eng-1', controller.signal)).rejects.toMatchObject({ name: 'AbortError' });
  expect(send).not.toHaveBeenCalled();
  await expect(listAiBomJobs('eng-1')).rejects.toThrow('服务响应无效，请稍后再试。');
});

it('拉取 BOM 图页与修订历史，并可在页面打开原图预览与版本对比弹窗', async () => {
  const prevCreate = URL.createObjectURL;
  const prevRevoke = URL.revokeObjectURL;
  Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: vi.fn(() => 'blob:bom-page-0') });
  Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: vi.fn() });
  try {
    const fetchMock = vi.fn(async (_url: string, init?: RequestInit) => {
      const body = typeof init?.body === 'string' ? JSON.parse(init.body) as Record<string, unknown> : {};
      switch (body.action) {
        case 'bom-list-jobs': return Response.json({ jobs: [{ ...sampleJob, externalProjectNo: 'XM261222A3F2' }] });
        case 'bom-list-projects': return Response.json({ projects: [] });
        case 'bom-get-job': return Response.json({ ...sampleJob, revisionCount: 1, externalProjectNo: 'XM261222A3F2' });
        case 'bom-get-page':
          return new Response(new Uint8Array([0x89, 0x50, 0x4e, 0x47]), {
            status: 200,
            headers: { 'Content-Type': 'image/png' },
          });
        case 'bom-list-revisions':
          return Response.json({
            jobId: sampleJob.id,
            currentRevision: 1,
            revisions: [{
              revision: 0,
              revisedAt: '2026-12-17T04:01:00.000Z',
              result: { ...sampleResult, title: '主控线束-初版' },
            }],
          });
        default: throw new Error(`unexpected action: ${String(body.action)}`);
      }
    });
    vi.stubGlobal('fetch', fetchMock);

    const blob = await fetchAiBomPageBlob('eng-1', sampleJob.id, 0);
    expect(blob.type).toBe('image/png');
    const history = await listAiBomJobRevisions('eng-1', sampleJob.id);
    expect(history.currentRevision).toBe(1);

    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByText('主控线束-版本A'));
    expect(await screen.findByText('项目 XM261222A3F2')).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: '查看原图（2 页）' }));
    const imgDialog = await screen.findByRole('dialog', { name: /原图预览/ });
    expect(await within(imgDialog).findByRole('img')).toBeTruthy();
    fireEvent.click(within(imgDialog).getByRole('button', { name: '关闭原图预览' }));

    fireEvent.click(screen.getByRole('button', { name: '版本对比 / 排查' }));
    const diffDialog = await screen.findByRole('dialog', { name: /版本对比与排查/ });
    expect(await within(diffDialog).findByText('图面信息变更')).toBeTruthy();
    expect(within(diffDialog).getByText('主控线束-初版')).toBeTruthy();
  } finally {
    Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: prevCreate });
    Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: prevRevoke });
  }
});

it('BOM 人工修订后对比弹窗优先展示 v0 排查线索，叠加原图弹窗层级置顶且 Escape 逐层关闭', async () => {
  const prevCreate = URL.createObjectURL;
  const prevRevoke = URL.revokeObjectURL;
  Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: vi.fn(() => 'blob:bom-stacked-0') });
  Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: vi.fn() });
  try {
    const revisedResult: AiBomResult = {
      ...sampleResult,
      appliedPatches: [],
      rejectedPatches: [],
      audit: {
        status: 'completed',
        overallVerdict: 'pass',
        summary: '人工修订后摘要，不应覆盖 AI 初版线索',
      },
    };
    const initialResult: AiBomResult = {
      ...sampleResult,
      title: '主控线束-初版',
      appliedPatches: [{
        origin: 'rule',
        ruleId: 'length-check',
        location: '第 1 页线表',
        targetIndex: 0,
        fingerprint: 'fp-1',
        evidenceId: 'ev-1',
        reason: '长度换算修正为米',
        before: { netQty: 1200, cutQty: 1230 },
        after: { netQty: 1.2, cutQty: 1.23 },
      }],
      rejectedPatches: [{ targetIndex: 1, reason: '端子规格待人工确认' }],
      audit: {
        status: 'completed',
        overallVerdict: 'needs_review',
        summary: 'AI 初版真实反方摘要：端子规格偏松',
      },
    };
    const revisedJob: AiBomJobDetail = {
      ...sampleJob,
      revisionCount: 1,
      result: revisedResult,
    };

    const fetchMock = vi.fn(async (_url: string, init?: RequestInit) => {
      const body = typeof init?.body === 'string' ? JSON.parse(init.body) as Record<string, unknown> : {};
      switch (body.action) {
        case 'bom-list-jobs': return Response.json({ jobs: [revisedJob] });
        case 'bom-list-projects': return Response.json({ projects: [] });
        case 'bom-get-job': return Response.json(revisedJob);
        case 'bom-get-page':
          return new Response(new Uint8Array([0x89, 0x50, 0x4e, 0x47]), {
            status: 200,
            headers: { 'Content-Type': 'image/png' },
          });
        case 'bom-list-revisions':
          return Response.json({
            jobId: revisedJob.id,
            currentRevision: 1,
            revisions: [{
              revision: 0,
              revisedAt: '2026-12-17T04:01:00.000Z',
              result: initialResult,
            }],
          });
        default: throw new Error(`unexpected action: ${String(body.action)}`);
      }
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByText('主控线束-版本A'));
    fireEvent.click(await screen.findByRole('button', { name: '版本对比 / 排查' }));

    const diffDialog = await screen.findByRole('dialog', { name: /版本对比与排查/ });
    expect(await within(diffDialog).findByText('AI 过程排查线索（AI 初版 v0）')).toBeTruthy();
    expect(within(diffDialog).getByText(/AI 初版真实反方摘要：端子规格偏松/)).toBeTruthy();
    expect(within(diffDialog).queryByText(/人工修订后摘要，不应覆盖 AI 初版线索/)).toBeNull();
    expect(within(diffDialog).getByText(/规则自动修正补丁：1 条 · 未采纳建议：1 条/)).toBeTruthy();
    expect(within(diffDialog).getByText(/长度换算修正为米/)).toBeTruthy();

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

it('打开原件追溯抽屉查看提交人与时间并支持按任务下载原件', async () => {
  const archive = {
    id: 'c'.repeat(32),
    source: 'ai_bom' as const,
    jobId: sampleJob.id,
    projectId: null,
    refCode: 'BOM-001',
    fileIndex: 0,
    originalName: '主控线束.jpg',
    mimeType: 'image/jpeg',
    sha256: 'd'.repeat(64),
    sizeBytes: 4096,
    uploaderUserId: 'eng-1',
    uploaderName: '李工',
    uploaderEmail: 'li@example.invalid',
    uploaderRole: 'engineer',
    submittedAt: '2026-12-23T06:30:00.000Z',
    archiveStatus: 'archived' as const,
    remoteFileId: 'gdrive-1',
    remotePath: 'wire-harness-pdf-archive/2026/12/demo.jpg',
    archivedAt: '2026-12-23T06:30:05.000Z',
    attempts: 1,
    lastError: null,
    hasLocalOriginal: true,
  };
  const createUrl = vi.fn(() => 'blob:bom-jpg');
  const revokeUrl = vi.fn();
  const downloaded: string[] = [];
  vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: createUrl, revokeObjectURL: revokeUrl }));
  vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) {
    downloaded.push(this.download);
  });

  const archiveRequests: Record<string, unknown>[] = [];
  const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
    const body = JSON.parse(String(init.body)) as Record<string, unknown>;
    switch (body.action) {
      case 'bom-list-jobs': return Response.json({ jobs: [sampleJob] });
      case 'bom-list-projects': return Response.json({ projects: [] });
      case 'bom-get-job': return Response.json(sampleJob);
      case 'list-pdf-archives':
        archiveRequests.push(body);
        return Response.json({ archives: [archive] });
      case 'download-original':
        return new Response(new Uint8Array([255, 216, 255, 224]), {
          status: 200,
          headers: {
            'Content-Type': 'image/jpeg',
            'Content-Disposition': `attachment; filename="archive.jpg"; filename*=UTF-8''${encodeURIComponent('主控线束.jpg')}`,
          },
        });
      default: throw new Error(`unexpected action: ${String(body.action)}`);
    }
  });
  vi.stubGlobal('fetch', fetchMock);

  render(<AiBomPage userId="eng-1" userRole="engineer" />);
  fireEvent.click(await screen.findByText('主控线束-版本A'));
  fireEvent.click(await screen.findByRole('button', { name: '原件' }));
  const drawer = await screen.findByRole('dialog', { name: '原件追溯记录' });
  expect(await within(drawer).findByText('主控线束.jpg')).toBeTruthy();
  expect(within(drawer).getByText(/提交人：李工/)).toBeTruthy();
  expect(within(drawer).getByText('当前任务筛选')).toBeTruthy();
  expect(archiveRequests[0]).toMatchObject({ source: 'ai_bom', jobId: sampleJob.id });

  fireEvent.click(within(drawer).getByRole('button', { name: '下载原件' }));
  await waitFor(() => expect(downloaded).toEqual(['主控线束.jpg']));
});
