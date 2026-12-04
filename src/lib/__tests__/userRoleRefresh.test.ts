import { afterEach, beforeEach, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  callback: null as null | ((event: string, session: unknown) => void),
  rpc: vi.fn(),
}));
vi.mock('@/lib/supabaseClient', () => ({ supabase: {
  rpc: mocks.rpc,
  auth: {
    onAuthStateChange: (callback: typeof mocks.callback) => {
      mocks.callback = callback;
      return { data: { subscription: { unsubscribe: vi.fn() } } };
    },
    getSession: () => new Promise(() => {}),
  },
} }));
import { useUserStore } from '@/stores/userStore';
import { ANONYMOUS_REQUEST_QUOTE_SCOPE, clearTabDrafts, loadAutoQuoteDraft, loadRequestQuoteDraft, saveAutoQuoteDraft } from '@/lib/tabDraftStorage';
import { DEFAULT_AUTO_QUOTE_FORM } from '@/lib/autoQuote';

let cleanup: (() => void) | undefined;
beforeEach(() => {
  vi.useFakeTimers();
  vi.stubGlobal('window', { addEventListener: vi.fn(), removeEventListener: vi.fn() });
  mocks.rpc.mockReset();
  useUserStore.setState({ currentUser: { id: 'engineer', name: '工程师', email: 'e@test', role: 'engineer', createdAt: 1 } });
  cleanup = useUserStore.getState().initialize();
});
afterEach(() => { cleanup?.(); vi.useRealTimers(); vi.unstubAllGlobals(); });

it('keeps the known role during token refresh, then applies a server downgrade', async () => {
  mocks.rpc.mockResolvedValue({ data: 'sales', error: null });
  mocks.callback?.('TOKEN_REFRESHED', { user: { id: 'engineer', email: 'e@test', user_metadata: {}, created_at: '2026-01-01' } });
  expect(useUserStore.getState().currentUser?.role).toBe('engineer');
  await vi.advanceTimersByTimeAsync(0);
  expect(useUserStore.getState().currentUser?.role).toBe('sales');
});

it('does not transfer the previous account role to a different user', () => {
  mocks.callback?.('SIGNED_IN', { user: { id: 'other', email: 'other@test', user_metadata: {}, created_at: '2026-01-01' } });
  expect(useUserStore.getState().currentUser?.role).toBeUndefined();
});

it('fails closed when the server cannot confirm the role', async () => {
  mocks.rpc.mockResolvedValue({ data: null, error: new Error('offline') });
  await useUserStore.getState().refreshRole();
  expect(useUserStore.getState().currentUser?.role).toBeUndefined();
});

it('recognizes a reset from live server state even with stale token metadata', async () => {
  mocks.rpc.mockResolvedValue({ data: 'password_required', error: null });
  await useUserStore.getState().refreshRole();
  expect(useUserStore.getState().currentUser?.mustChangePassword).toBe(true);
  expect(useUserStore.getState().currentUser?.role).toBeUndefined();
});

it('clears a forced change only when the server confirms it', async () => {
  useUserStore.setState({ currentUser: { ...useUserStore.getState().currentUser!, mustChangePassword: true } });
  mocks.rpc.mockResolvedValue({ data: null, error: new Error('offline') });
  await useUserStore.getState().refreshRole();
  expect(useUserStore.getState().currentUser?.mustChangePassword).toBe(true);
  mocks.rpc.mockResolvedValue({ data: 'engineer', error: null });
  await useUserStore.getState().refreshRole();
  expect(useUserStore.getState().currentUser?.mustChangePassword).toBe(false);
});

it('reads the server-owned first-login flag from the authenticated user', () => {
  mocks.callback?.('SIGNED_IN', { user: { id: 'new', email: 'new@test', user_metadata: {}, app_metadata: { must_change_password: true }, created_at: '2026-01-01' } });
  expect(useUserStore.getState().currentUser?.mustChangePassword).toBe(true);
});

it('keeps the anonymous request-quote draft when auth initializes without a session after refresh', () => {
  const map = new Map<string, string>();
  const storage = {
    getItem: (key: string) => map.get(key) ?? null,
    setItem: (key: string, value: string) => { map.set(key, value); },
    removeItem: (key: string) => { map.delete(key); },
  };
  vi.stubGlobal('sessionStorage', storage);
  vi.stubGlobal('window', { addEventListener: vi.fn(), removeEventListener: vi.fn(), sessionStorage: storage });
  clearTabDrafts();
  saveAutoQuoteDraft('engineer', { ...DEFAULT_AUTO_QUOTE_FORM, lengthMm: 1800 });
  // 刷新后内存为空，仅 sessionStorage 中保留匿名询价草稿
  map.set('whd_request_quote_draft_v1', JSON.stringify({
    v: 1,
    scopeKey: ANONYMOUS_REQUEST_QUOTE_SCOPE,
    fields: { name: '访客', phone: '', email: '', company: '', demand: '匿名询价 20 条 M8 线', kind: '' },
  }));

  mocks.callback?.('INITIAL_SESSION', null);

  expect(useUserStore.getState().currentUser).toBeNull();
  expect(loadRequestQuoteDraft(ANONYMOUS_REQUEST_QUOTE_SCOPE)?.fields.demand).toBe('匿名询价 20 条 M8 线');
  expect(loadAutoQuoteDraft('engineer')).toBeNull();
  clearTabDrafts();
});

it('does not release the password gate on an unrecognized server response', async () => {
  useUserStore.setState({ currentUser: { ...useUserStore.getState().currentUser!, mustChangePassword: true, passwordCheckComplete: false } });
  mocks.rpc.mockResolvedValue({ data: null, error: null });
  await useUserStore.getState().refreshRole();
  expect(useUserStore.getState().currentUser?.mustChangePassword).toBe(true);
  expect(useUserStore.getState().currentUser?.passwordCheckComplete).toBe(false);
});
