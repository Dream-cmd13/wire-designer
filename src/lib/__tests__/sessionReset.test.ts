import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { getCatalogSnapshot } from '@/lib/catalogRuntime';
import { readCatalogCache, writeCatalogCache } from '@/lib/catalogCache';

const mocks = vi.hoisted(() => ({
  loadSnapshot: vi.fn(),
  hydrateImages: vi.fn(),
  priceLoad: vi.fn(),
  priceMerge: vi.fn(),
  priceSave: vi.fn(),
  finishedList: vi.fn(),
}));

vi.mock('@/lib/catalogRepository', () => ({
  catalogRepository: { loadSnapshot: mocks.loadSnapshot, hydrateImages: mocks.hydrateImages },
}));

vi.mock('@/repositories/priceRepository', () => ({
  priceRepository: { load: mocks.priceLoad, merge: mocks.priceMerge, saveEdits: mocks.priceSave },
}));

vi.mock('@/repositories/finishedHarnessMaterialRepository', () => ({
  finishedHarnessMaterialRepository: { list: mocks.finishedList },
}));

import { useCatalogStore } from '@/stores/catalogStore';
import { useFinishedHarnessStore } from '@/stores/finishedHarnessStore';
import { usePriceStore } from '@/stores/priceStore';
import { useUserStore } from '@/stores/userStore';

function deferred<T>() {
  let resolve!: (value: T) => void;
  const promise = new Promise<T>((res) => {
    resolve = res;
  });
  return { promise, resolve };
}

describe('session data reset', () => {
  beforeEach(() => {
    mocks.loadSnapshot.mockReset();
    mocks.hydrateImages.mockReset();
    useCatalogStore.setState({ imagesWanted: false });
    mocks.priceLoad.mockReset();
    mocks.priceMerge.mockReset();
    mocks.priceSave.mockReset();
    mocks.finishedList.mockReset();
    useCatalogStore.getState().reset();
    usePriceStore.getState().reset();
    useFinishedHarnessStore.getState().reset();
    useUserStore.setState({ currentUser: { id: 'engineer', name: '工程师', email: 'engineer@test', createdAt: 1, role: 'engineer' } });
  });

  it('does not restore prices when a manual save completes after account reset', async () => {
    const pending = deferred<unknown>();
    mocks.priceSave.mockReturnValue(pending.promise);
    const task = usePriceStore.getState().saveEdits([]);
    usePriceStore.getState().reset();
    pending.resolve({ importedAt: '', sourceName: '页面编辑', prices: [] });
    await expect(task).rejects.toThrow('会话');
    expect(usePriceStore.getState().book).toBeNull();
  });
  it('rejects manual price writes for sales before calling the repository', async () => {
    useUserStore.setState({ currentUser: { id: 'sales', name: 'sales', email: 's@test', createdAt: 1, role: 'sales' } });
    await expect(usePriceStore.getState().saveEdits([])).rejects.toThrow('权限');
    expect(mocks.priceSave).not.toHaveBeenCalled();
  });
  it('does not let a stale background read overwrite a manual save', async () => {
    const pending = deferred<unknown>();
    usePriceStore.setState({ book: { importedAt: '', sourceName: 'old', prices: [] } });
    mocks.priceLoad.mockReturnValue(pending.promise);
    const read = usePriceStore.getState().load({ forceRefresh: true });
    mocks.priceSave.mockResolvedValue({ importedAt: '', sourceName: 'new', prices: [] });
    await usePriceStore.getState().saveEdits([]);
    pending.resolve({ importedAt: '', sourceName: 'old', prices: [] });
    await read;
    expect(usePriceStore.getState().book?.sourceName).toBe('new');
  });
  it('clears catalog, price and finished harness state on reset', () => {
    useCatalogStore.setState({
      snapshot: { connectors: [], wires: [], overmolds: [], loadedAt: Date.now() } as never,
      status: 'ready',
      error: '旧错误',
    });
    usePriceStore.setState({
      book: { importedAt: '', sourceName: '', prices: [] },
      loading: true,
      error: '旧错误',
    });
    useFinishedHarnessStore.setState({
      items: [{ id: 'old' } as never],
      loading: true,
      error: '旧错误',
    });

    useCatalogStore.getState().reset();
    usePriceStore.getState().reset();
    useFinishedHarnessStore.getState().reset();

    expect(useCatalogStore.getState()).toMatchObject({
      snapshot: null,
      status: 'idle',
      refreshing: false,
      error: null,
    });
    expect(getCatalogSnapshot()).toBeNull();
    expect(usePriceStore.getState()).toMatchObject({ book: null, loading: false, error: null });
    expect(useFinishedHarnessStore.getState()).toMatchObject({ items: [], loading: false, error: null });
  });

  it('drops an in-flight catalog response that resolves after reset', async () => {
    const pending = deferred<unknown>();
    mocks.loadSnapshot.mockReturnValue(pending.promise);

    const task = useCatalogStore.getState().initialize();
    useCatalogStore.getState().reset();
    pending.resolve({ connectors: [], wires: [], overmolds: [], loadedAt: Date.now() });
    await task;

    expect(useCatalogStore.getState().snapshot).toBeNull();
    expect(useCatalogStore.getState().status).toBe('idle');
    expect(getCatalogSnapshot()).toBeNull();
  });

  it('drops an in-flight price response that resolves after reset', async () => {
    const pending = deferred<unknown>();
    mocks.priceLoad.mockReturnValue(pending.promise);

    const task = usePriceStore.getState().load();
    expect(mocks.priceLoad).toHaveBeenCalledOnce();
    usePriceStore.getState().reset();
    pending.resolve({ importedAt: '', sourceName: '', prices: [] });
    await task;

    expect(usePriceStore.getState().book).toBeNull();
    expect(usePriceStore.getState().loading).toBe(false);
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('drops an in-flight finished harness response that resolves after reset', async () => {
    const pending = deferred<unknown>();
    mocks.finishedList.mockReturnValue(pending.promise);

    const task = useFinishedHarnessStore.getState().load();
    useFinishedHarnessStore.getState().reset();
    pending.resolve([{ id: 'stale' }]);
    await task;

    expect(useFinishedHarnessStore.getState().items).toEqual([]);
    expect(useFinishedHarnessStore.getState().loading).toBe(false);
  });

  it('loads the catalog without images and hydrates them only when a page wants them', async () => {
    const base = {
      connectors: [{ id: 'c1', resourceItemId: 'r1', name: '连接器', pinCount: 4, type: 'male' as const, pinLabels: ['1', '2', '3', '4'] }],
      wires: [],
      overmolds: [],
      loadedAt: Date.now(),
    };
    const hydrated = { ...base, connectors: [{ ...base.connectors[0], image: 'blob:img' }] };
    mocks.loadSnapshot.mockResolvedValue(base);
    mocks.hydrateImages.mockResolvedValue(hydrated);

    await useCatalogStore.getState().initialize();
    expect(mocks.loadSnapshot).toHaveBeenCalledWith({ includeImages: false });
    expect(mocks.hydrateImages).not.toHaveBeenCalled();
    expect(useCatalogStore.getState().snapshot).toBe(base);

    useCatalogStore.getState().setImagesWanted(true);
    await useCatalogStore.getState().ensureImages();
    expect(mocks.hydrateImages).toHaveBeenCalledTimes(1);
    expect(useCatalogStore.getState().snapshot?.connectors[0].image).toBe('blob:img');

    await useCatalogStore.getState().ensureImages();
    expect(mocks.hydrateImages).toHaveBeenCalledTimes(1);
  });

  it('hydrates immediately from cached catalog for eligible user, refreshes in background, and clears on reset', async () => {
    const store = new Map<string, string>();
    vi.stubGlobal('localStorage', {
      getItem: (key: string) => store.get(key) ?? null,
      setItem: (key: string, value: string) => { store.set(key, value); },
      removeItem: (key: string) => { store.delete(key); },
    });

    const cachedSnapshot = {
      connectors: [{ id: 'c1', name: '缓存连接器', pinCount: 4, type: 'male' as const, pinLabels: ['1', '2', '3', '4'], image: 'blob:stale' }],
      wires: [],
      overmolds: [],
      wireColors: [],
      leadTimeOptions: [],
      protectionOptions: [],
      pricingRules: [],
      quantityDiscountRules: [],
      loadedAt: Date.now(),
    };
    writeCatalogCache('engineer', cachedSnapshot);
    expect(readCatalogCache('engineer')?.connectors[0].image).toBeUndefined();

    // 强制改密用户不允许命中缓存
    useUserStore.setState({
      currentUser: { id: 'engineer', name: '工程师', email: 'engineer@test', createdAt: 1, role: 'engineer', mustChangePassword: true },
    });
    const pendingBlocked = deferred<unknown>();
    mocks.loadSnapshot.mockReturnValue(pendingBlocked.promise);
    const blockedTask = useCatalogStore.getState().initialize();
    expect(useCatalogStore.getState().status).toBe('loading');
    useCatalogStore.getState().reset();
    pendingBlocked.resolve(cachedSnapshot);
    await blockedTask;

    // 正常登录用户命中缓存秒开，并在后台刷新完成后替换快照
    writeCatalogCache('engineer', cachedSnapshot);
    useUserStore.setState({
      currentUser: { id: 'engineer', name: '工程师', email: 'engineer@test', createdAt: 1, role: 'engineer', mustChangePassword: false },
    });
    const pendingRefresh = deferred<unknown>();
    mocks.loadSnapshot.mockReturnValue(pendingRefresh.promise);

    await useCatalogStore.getState().initialize();
    expect(useCatalogStore.getState().status).toBe('ready');
    expect(useCatalogStore.getState().refreshing).toBe(true);
    expect(useCatalogStore.getState().snapshot?.connectors[0].name).toBe('缓存连接器');

    const freshSnapshot = {
      ...cachedSnapshot,
      connectors: [{ ...cachedSnapshot.connectors[0], name: '最新连接器', image: undefined }],
      loadedAt: Date.now(),
    };
    pendingRefresh.resolve(freshSnapshot);
    await Promise.resolve();
    await Promise.resolve();

    expect(useCatalogStore.getState().refreshing).toBe(false);
    expect(useCatalogStore.getState().snapshot?.connectors[0].name).toBe('最新连接器');

    // reset 后清理缓存且迟到的图片补齐不回填
    const pendingImages = deferred<unknown>();
    mocks.hydrateImages.mockReturnValue(pendingImages.promise);
    useCatalogStore.getState().setImagesWanted(true);
    const imagesTask = useCatalogStore.getState().ensureImages();
    useCatalogStore.getState().reset();
    expect(readCatalogCache('engineer')).toBeNull();
    pendingImages.resolve({
      ...freshSnapshot,
      connectors: [{ ...freshSnapshot.connectors[0], image: 'blob:late' }],
    });
    await imagesTask;
    expect(useCatalogStore.getState().snapshot).toBeNull();
  });
});
