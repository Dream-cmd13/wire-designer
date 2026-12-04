import { create } from 'zustand';
import { clearCatalogCache, readCatalogCache, writeCatalogCache } from '@/lib/catalogCache';
import { catalogRepository } from '@/lib/catalogRepository';
import { clearCatalogSnapshot, setCatalogSnapshot } from '@/lib/catalogRuntime';
import { getUserErrorMessage } from '@/lib/userErrorMessage';
import { useUserStore } from './userStore';
import type { CatalogSnapshot } from '@/types/catalog';

type CatalogStatus = 'idle' | 'loading' | 'ready' | 'error';

interface CatalogState {
  snapshot: CatalogSnapshot | null;
  status: CatalogStatus;
  refreshing: boolean;
  error: string | null;
  /** 当前页面是否展示物料图片；自动报价等不展示图片的页面保持 false，避免下载整个目录的图片。 */
  imagesWanted: boolean;
  initialize: () => Promise<void>;
  reload: () => Promise<void>;
  refreshIfStale: (maxAgeMs?: number) => Promise<void>;
  setImagesWanted: (wanted: boolean) => void;
  /** 需要图片时为当前快照补齐图片；已补齐或无需图片时直接返回。 */
  ensureImages: () => Promise<void>;
  reset: () => void;
}

type SetState = (state: Partial<CatalogState>) => void;
type GetState = () => CatalogState;

let loadingPromise: Promise<void> | null = null;
let loadEpoch = 0;
let imagesTask: { snapshot: CatalogSnapshot; task: Promise<void> } | null = null;
const hydratedSnapshots = new WeakSet<CatalogSnapshot>();

async function hydrate(snapshot: CatalogSnapshot): Promise<CatalogSnapshot | null> {
  try {
    const hydrated = await catalogRepository.hydrateImages(snapshot);
    if (hydrated) hydratedSnapshots.add(hydrated);
    return hydrated;
  } catch {
    return null;
  }
}

async function load(
  set: SetState,
  get: GetState,
  options?: { isReload?: boolean; silentError?: boolean },
): Promise<void> {
  const epoch = loadEpoch;
  if (options?.isReload) {
    set({ refreshing: true, error: null });
  } else {
    set({ status: 'loading', error: null });
  }
  try {
    const base = await catalogRepository.loadSnapshot({ includeImages: false });
    if (epoch !== loadEpoch) return;
    // 已就绪页面的后台刷新：需要图片时先补齐再替换，避免图片先消失再出现。
    const snapshot = options?.isReload && get().imagesWanted ? (await hydrate(base)) ?? base : base;
    if (epoch !== loadEpoch) return;
    setCatalogSnapshot(snapshot);
    set({ snapshot, status: 'ready', refreshing: false, error: null });
    const activeUser = useUserStore.getState().currentUser;
    if (activeUser?.id && !activeUser.mustChangePassword) {
      writeCatalogCache(activeUser.id, base);
    }
    void get().ensureImages();
  } catch (error) {
    if (epoch !== loadEpoch) return;
    console.error('目录数据加载失败:', error);
    if (options?.silentError) {
      set({ refreshing: false });
      return;
    }
    const message = getUserErrorMessage(error, '物料暂时无法加载，请联系管理员处理。');
    set({ status: 'error', refreshing: false, error: message });
    throw error instanceof Error ? error : new Error(message);
  }
}

function startLoad(
  set: SetState,
  get: GetState,
  options?: { isReload?: boolean; silentError?: boolean },
): Promise<void> {
  if (!loadingPromise) {
    const task = load(set, get, options);
    loadingPromise = task;
    const release = () => {
      if (loadingPromise === task) {
        loadingPromise = null;
      }
    };
    task.then(release, release);
  }
  return loadingPromise;
}

export const useCatalogStore = create<CatalogState>((set, get) => ({
  snapshot: null,
  status: 'idle',
  refreshing: false,
  error: null,
  imagesWanted: false,

  initialize: async () => {
    if (get().status === 'ready') return;
    const user = useUserStore.getState().currentUser;
    if (user?.id && !user.mustChangePassword) {
      const cached = readCatalogCache(user.id);
      if (cached) {
        setCatalogSnapshot(cached);
        set({ snapshot: cached, status: 'ready', refreshing: true, error: null });
        void startLoad(set, get, { isReload: true, silentError: true }).catch(() => undefined);
        return;
      }
    }
    await startLoad(set, get);
  },

  reload: async () => {
    await startLoad(set, get, { isReload: get().status === 'ready' });
  },

  refreshIfStale: async (maxAgeMs = 55 * 60 * 1000) => {
    const snapshot = get().snapshot;
    if (!snapshot || Date.now() - snapshot.loadedAt < maxAgeMs) return;
    await get().reload();
  },

  setImagesWanted: (wanted) => {
    if (get().imagesWanted !== wanted) set({ imagesWanted: wanted });
    if (wanted) void get().ensureImages();
  },

  ensureImages: async () => {
    const { snapshot, imagesWanted } = get();
    if (!imagesWanted || !snapshot || hydratedSnapshots.has(snapshot)) return;
    if (imagesTask?.snapshot === snapshot) return imagesTask.task;
    const epoch = loadEpoch;
    const task: Promise<void> = hydrate(snapshot)
      .then((hydrated) => {
        // 快照来自本地缓存时尚无图片路径，等后台刷新完成后会再次补齐。
        if (!hydrated || epoch !== loadEpoch || get().snapshot !== snapshot) return;
        setCatalogSnapshot(hydrated);
        set({ snapshot: hydrated });
      })
      .finally(() => {
        if (imagesTask?.task === task) imagesTask = null;
      });
    imagesTask = { snapshot, task };
    return task;
  },

  reset: () => {
    loadEpoch += 1;
    loadingPromise = null;
    imagesTask = null;
    clearCatalogSnapshot();
    clearCatalogCache();
    set({ snapshot: null, status: 'idle', refreshing: false, error: null });
  },
}));
