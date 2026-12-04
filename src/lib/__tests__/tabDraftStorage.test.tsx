import { renderToStaticMarkup } from 'react-dom/server';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { DEFAULT_AUTO_QUOTE_FORM } from '@/lib/autoQuote';
import {
  clearAutoQuoteDraft,
  ANONYMOUS_REQUEST_QUOTE_SCOPE,
  clearRequestQuoteDraft,
  clearSignedInTabDrafts,
  clearTabDrafts,
  EMPTY_REQUEST_QUOTE_FIELDS,
  loadAutoQuoteDraft,
  loadRequestQuoteDraft,
  saveAutoQuoteDraft,
  saveRequestQuoteDraft,
} from '@/lib/tabDraftStorage';
import { AutoQuotePage } from '@/pages/AutoQuotePage';
import RequestQuotePage from '@/pages/RequestQuotePage';
import { useCatalogStore } from '@/stores/catalogStore';
import { useUserStore } from '@/stores/userStore';
import type { CatalogSnapshot } from '@/types/catalog';

vi.mock('@/stores/catalogStore', async (importOriginal) => {
  const actual = await importOriginal<typeof import('@/stores/catalogStore')>();
  const store = actual.useCatalogStore;
  return {
    ...actual,
    useCatalogStore: Object.assign(
      <T,>(selector: (state: ReturnType<typeof store.getState>) => T) => selector(store.getState()),
      store,
    ),
  };
});

vi.mock('@/stores/userStore', async (importOriginal) => {
  const actual = await importOriginal<typeof import('@/stores/userStore')>();
  const store = actual.useUserStore;
  return {
    ...actual,
    useUserStore: Object.assign(
      <T,>(selector: (state: ReturnType<typeof store.getState>) => T) => selector(store.getState()),
      store,
    ),
  };
});

vi.mock('@/lib/useServerQuote', () => ({
  useServerQuote: vi.fn(() => ({
    result: undefined,
    loading: false,
    error: undefined,
    retry: vi.fn(),
  })),
}));

const mockCatalog: CatalogSnapshot = {
  connectors: [
    {
      id: 'conn-m12',
      resourceItemId: 'res-m12',
      name: 'M12-4P-公头',
      model: 'M12-A-04P-M',
      series: 'M12',
      pinCount: 4,
      shielded: true,
      type: 'male',
      pinLabels: ['1', '2', '3', '4'],
    },
  ],
  wires: [
    {
      id: 'wire-1',
      resourceItemId: 'res-wire-1',
      name: 'UL2464 24AWG 4芯护套线',
      model: 'UL2464',
      spec: {
        kind: 'jacketed',
        awg: 24,
        coreCount: 4,
        jacketMaterial: 'PVC',
        jacketColor: 'black',
        shielded: true,
        coreColors: ['黑色', '棕色', '蓝色', '白色'],
        outerDiameterMm: 5.0,
      },
    },
  ],
  overmolds: [],
  wireColors: [],
  protectionOptions: [],
  leadTimeOptions: [],
  pricingRules: [],
  quantityDiscountRules: [],
  loadedAt: 1,
};

function createMemoryStorage() {
  const map = new Map<string, string>();
  return {
    map,
    getItem: (key: string) => map.get(key) ?? null,
    setItem: (key: string, value: string) => { map.set(key, value); },
    removeItem: (key: string) => { map.delete(key); },
  };
}

describe('tabDraftStorage & page draft restoration', () => {
  beforeEach(() => {
    clearTabDrafts();
    useCatalogStore.setState({ snapshot: mockCatalog, status: 'ready', error: null });
    useUserStore.setState({
      currentUser: { id: 'user-a', name: 'A', email: 'a@test', createdAt: 1, role: 'engineer' },
      authReady: true,
    });
  });

  afterEach(() => {
    clearTabDrafts();
    vi.unstubAllGlobals();
  });

  it('persists auto-quote draft per user across memory and sessionStorage, and clears on reset', () => {
    const storage = createMemoryStorage();
    vi.stubGlobal('sessionStorage', storage);

    const saved = {
      ...DEFAULT_AUTO_QUOTE_FORM,
      connectorAId: 'conn-m12',
      endpointBType: 'strip-tin' as const,
      wireResourceId: 'res-wire-1',
      lengthMm: 2500,
      weldingPoints: 9,
    };
    saveAutoQuoteDraft('user-a', saved);

    // 同一账号从内存恢复
    expect(loadAutoQuoteDraft('user-a')).toEqual(saved);
    // 不同账号隔离
    expect(loadAutoQuoteDraft('user-b')).toBeNull();

    // 模拟同标签页刷新：清空内存仅保留 sessionStorage
    const rawSession = storage.getItem('whd_auto_quote_draft_v1');
    expect(rawSession).toBeTruthy();
    clearAutoQuoteDraft('user-a');
    storage.setItem('whd_auto_quote_draft_v1', rawSession!);
    expect(loadAutoQuoteDraft('user-a')).toEqual(saved);

    clearTabDrafts();
    expect(loadAutoQuoteDraft('user-a')).toBeNull();
    expect(storage.getItem('whd_auto_quote_draft_v1')).toBeNull();
  });

  it('renders restored auto-quote draft with reset button only when modified', () => {
    const cleanHtml = renderToStaticMarkup(<AutoQuotePage />);
    expect(cleanHtml).not.toContain('重置配置');

    saveAutoQuoteDraft('user-a', {
      ...DEFAULT_AUTO_QUOTE_FORM,
      connectorAId: 'conn-m12',
      endpointBType: 'strip-tin',
      wireResourceId: 'res-wire-1',
      lengthMm: 3200,
    });

    const restoredHtml = renderToStaticMarkup(<AutoQuotePage />);
    expect(restoredHtml).toContain('3200');
    expect(restoredHtml).toContain('单头剥皮沾锡');
    expect(restoredHtml).toContain('重置配置');
  });

  it('persists request-quote text and in-memory files across tab switches and restores text from sessionStorage', () => {
    const storage = createMemoryStorage();
    vi.stubGlobal('sessionStorage', storage);

    const file = new File(['hello'], 'drawing.pdf', { type: 'application/pdf' });
    saveRequestQuoteDraft('user-a', {
      fields: {
        ...EMPTY_REQUEST_QUOTE_FIELDS,
        name: '张工',
        phone: '13800138000',
        demand: '需要 50 条 M12 线束',
        kind: '按图加工',
      },
      files: [file],
    });

    // 跨 Tab 返回：文字与附件均保留
    const memRestored = loadRequestQuoteDraft('user-a');
    expect(memRestored?.fields.name).toBe('张工');
    expect(memRestored?.files).toHaveLength(1);
    expect(memRestored?.files[0].name).toBe('drawing.pdf');

    // 渲染时展示恢复的草稿和“清空草稿”按钮
    const html = renderToStaticMarkup(<RequestQuotePage />);
    expect(html).toContain('张工');
    expect(html).toContain('需要 50 条 M12 线束');
    expect(html).toContain('drawing.pdf');
    expect(html).toContain('清空草稿');

    // 模拟刷新：仅剩 sessionStorage，保留文字草稿且附件列表为空
    const rawSession = storage.getItem('whd_request_quote_draft_v1');
    expect(rawSession).toBeTruthy();
    clearRequestQuoteDraft('user-a');
    storage.setItem('whd_request_quote_draft_v1', rawSession!);
    const sessionRestored = loadRequestQuoteDraft('user-a');
    expect(sessionRestored?.fields.demand).toBe('需要 50 条 M12 线束');
    expect(sessionRestored?.files).toEqual([]);

    // 切换为匿名态未填草稿时，不展示“清空草稿”
    useUserStore.setState({ currentUser: null, authReady: true });
    const anonHtml = renderToStaticMarkup(<RequestQuotePage />);
    expect(anonHtml).not.toContain('清空草稿');
  });

  it('keeps the anonymous request-quote draft on auth reset while clearing signed-in drafts', () => {
    const storage = createMemoryStorage();
    vi.stubGlobal('sessionStorage', storage);

    saveRequestQuoteDraft(ANONYMOUS_REQUEST_QUOTE_SCOPE, {
      fields: { ...EMPTY_REQUEST_QUOTE_FIELDS, name: '访客', demand: '匿名询价 20 条 M8 线' },
      files: [],
    });
    saveAutoQuoteDraft('user-a', { ...DEFAULT_AUTO_QUOTE_FORM, lengthMm: 1800 });

    // 模拟刷新：内存清空，仅 sessionStorage 中保留匿名草稿
    const rawAnon = storage.getItem('whd_request_quote_draft_v1');
    expect(rawAnon).toBeTruthy();
    clearRequestQuoteDraft(ANONYMOUS_REQUEST_QUOTE_SCOPE);
    storage.setItem('whd_request_quote_draft_v1', rawAnon!);

    // 认证初始化无会话时触发的清理不应抹掉匿名草稿
    clearSignedInTabDrafts();
    expect(loadAutoQuoteDraft('user-a')).toBeNull();
    expect(loadRequestQuoteDraft(ANONYMOUS_REQUEST_QUOTE_SCOPE)?.fields.demand).toBe('匿名询价 20 条 M8 线');

    // 登录用户的询价草稿在身份变化时仍被清除
    saveRequestQuoteDraft('user-a', {
      fields: { ...EMPTY_REQUEST_QUOTE_FIELDS, demand: 'A 的询价' },
      files: [],
    });
    clearSignedInTabDrafts();
    expect(loadRequestQuoteDraft('user-a')).toBeNull();
    expect(storage.getItem('whd_request_quote_draft_v1')).toBeNull();
  });
});
