// @vitest-environment jsdom
import { strToU8, zipSync } from 'fflate';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import {
  buildProjectAggregatedBomCsv,
  buildProjectBomJsonPayload,
  buildSingleBomCsv,
  buildSingleBomJsonPayload,
  copyTextToClipboard,
  escapeCsvCell,
  type AiBomJobDetail,
  type AiBomProject,
  type AiBomResult,
} from '@/lib/aiBom';
import AiBomPage from '@/pages/AiBomPage';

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

describe('aiBom 导出与契约工具', () => {
  it('escapeCsvCell 防止公式注入且保留纯数字与 RFC 4180 转义', () => {
    expect(escapeCsvCell('=SUM(A1)')).toBe("'=SUM(A1)");
    expect(escapeCsvCell('+cmd')).toBe("'+cmd");
    expect(escapeCsvCell('@evil')).toBe("'@evil");
    expect(escapeCsvCell('-cmd')).toBe("'-cmd");
    expect(escapeCsvCell('-12.5')).toBe('-12.5');
    expect(escapeCsvCell(1.23)).toBe('1.23');
    expect(escapeCsvCell('A, "B"\nC')).toBe('"A, ""B""\nC"');
  });

  it('buildSingleBomCsv 与 buildProjectAggregatedBomCsv 输出 UTF-8 BOM 且无价格/工价列', () => {
    const singleCsv = buildSingleBomCsv(sampleResult);
    expect(singleCsv.startsWith('\uFEFF序号,类别,规格型号,品牌,颜色/料号,单位,单件净用量,含余量用量')).toBe(true);
    expect(singleCsv).toContain('"\'=UL1007 24AWG, ""红"""');
    expect(singleCsv).toContain('客供,是,需复核');
    expect(singleCsv).not.toContain('单价');

    const projectCsv = buildProjectAggregatedBomCsv(sampleProject);
    expect(projectCsv.startsWith('\uFEFF物料编码,类别,规格型号,品牌,颜色/料号,单位,单套净用量,单套含余量用量,订单净用量,订单含余量用量,客供,来源标签,涉及子图数,涉及图号,复核状态,风险提示')).toBe(true);
    expect(projectCsv).toContain('M01,线材,UL1007 24AWG 红,未指定,RD,M,2.4,2.46,24,24.6,否,图纸BOM,1,H01,需复核,H01：24AWG 需核对绝缘外径');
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

  it('copyTextToClipboard 在非 HTTPS 环境下可降级到 execCommand', async () => {
    Object.defineProperty(navigator, 'clipboard', { value: undefined, configurable: true });
    const execCommand = vi.fn(() => true);
    Object.defineProperty(document, 'execCommand', { value: execCommand, configurable: true });
    await copyTextToClipboard('{"ok":true}');
    expect(execCommand).toHaveBeenCalledWith('copy');
  });
});

describe('AiBomPage 页面交互', () => {
  it('提交单图纯 BOM 并支持复制 JSON 与导出 CSV', async () => {
    const writeText = vi.fn(async (text: string) => {
      void text;
    });
    Object.defineProperty(navigator, 'clipboard', { value: { writeText }, configurable: true });
    const createObjectURL = vi.fn(() => 'blob:mock-csv');
    const revokeObjectURL = vi.fn();
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL, revokeObjectURL }));
    const clickSpy = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => undefined);

    const fetchMock = vi.fn(async (url: string, init: RequestInit) => {
      expect(url).toBe('/api/ai-quote');
      expect(init.method).toBe('POST');
      if (init.body instanceof FormData) {
        expect(init.body.get('channel')).toBe('bom');
        expect(init.body.get('analysisDepth')).toBe('deep');
        expect(init.body.get('criticModelKey')).toBe('auto');
        expect(init.body.get('notes')).toBe('请核对端子品牌');
        return Response.json(sampleJob, { status: 202 });
      }
      const parsed = JSON.parse(String(init.body)) as { action: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [] });
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));

    const fileInput = document.querySelector('input[type="file"]') as HTMLInputElement;
    fireEvent.change(fileInput, { target: { files: [new File(['png'], '主控线束.png', { type: 'image/png' })] } });
    expect(await screen.findByText('主控线束.png')).toBeTruthy();
    fireEvent.change(screen.getByPlaceholderText(/例如：客户指定压接端子/), { target: { value: '请核对端子品牌' } });
    fireEvent.click(screen.getByRole('button', { name: '开始纯 BOM 拆解' }));

    expect(await screen.findByRole('heading', { name: '主控线束-版本A' })).toBeTruthy();
    expect(screen.getByText('24AWG 配 VE0508 偏松')).toBeTruthy();
    expect(screen.getByText('VE0508')).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: '复制 JSON' }));
    await waitFor(() => expect(writeText).toHaveBeenCalledTimes(1));
    expect(JSON.parse(writeText.mock.calls[0][0] as string).title).toBe('主控线束-版本A');

    fireEvent.click(screen.getByRole('button', { name: '导出 CSV' }));
    expect(createObjectURL).toHaveBeenCalledTimes(1);
    expect(clickSpy).toHaveBeenCalledTimes(1);
  });

  it('加载整套项目汇总 BOM 并展开子图 breakdown', async () => {
    const fetchMock = vi.fn(async (_url: string, init: RequestInit) => {
      const parsed = JSON.parse(String(init.body)) as { action: string; projectId?: string };
      if (parsed.action === 'bom-list-jobs') return Response.json({ jobs: [] });
      if (parsed.action === 'bom-list-projects') return Response.json({ projects: [sampleProject] });
      if (parsed.action === 'bom-get-project' && parsed.projectId === 'bom-proj-1') {
        return Response.json(sampleProject);
      }
      throw new Error(`Unexpected action: ${parsed.action}`);
    });
    vi.stubGlobal('fetch', fetchMock);

    render(<AiBomPage userId="eng-1" />);
    fireEvent.click(await screen.findByRole('button', { name: /整套项目（1）/ }));
    fireEvent.click(await screen.findByText('控制柜整套线束'));

    expect(await screen.findByText('M01')).toBeTruthy();
    expect(screen.getByText('UL1007 24AWG 红')).toBeTruthy();
    expect(screen.getByText('需复核')).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: '展开 UL1007 24AWG 红 子图来源' }));
    expect(await screen.findByText('P01 · H01')).toBeTruthy();
    expect(screen.getByText('风险提示：H01：24AWG 需核对绝缘外径')).toBeTruthy();
    expect(screen.getByText(/净 1.2 \/ 含余量 1.23/)).toBeTruthy();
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

    // 展开已完成子图：反方复核（1 警告 + 4 问题 = 5 项）默认折叠，BOM 表直接可见
    fireEvent.click(screen.getByRole('button', { name: /6252141200461/ }));
    expect(await screen.findByText('VE0508')).toBeTruthy();
    expect(screen.queryByText('问题 4：核对号码管字样')).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /展开复核详情（5 项）/ }));
    expect(screen.getByText('问题 4：核对号码管字样')).toBeTruthy();

    // 按状态筛选“排队中”仅保留 P03
    fireEvent.click(screen.getByRole('button', { name: /排队中\s*1/ }));
    expect(screen.getByText('6252141200463')).toBeTruthy();
    expect(screen.queryByText('6252141200461')).toBeNull();
  });
});
