import { staticCatalogOptions } from '@/data/catalogOptions';
import type { CatalogSnapshot, CatalogWire } from '@/types/catalog';
import type { Connector, OvermoldSpec } from '@/types/harness';

const CATALOG_CACHE_KEY = 'whd_catalog_cache_v1';
const CATALOG_CACHE_VERSION = 1;
const CATALOG_CACHE_TTL_MS = 24 * 60 * 60 * 1000;

interface StoredCatalogCache {
  v: number;
  userId: string;
  loadedAt: number;
  connectors: Connector[];
  wires: CatalogWire[];
  overmolds: OvermoldSpec[];
}

function getStorage(): Storage | null {
  try {
    if (typeof window !== 'undefined' && window.localStorage) {
      return window.localStorage;
    }
    if (typeof globalThis !== 'undefined' && 'localStorage' in globalThis && globalThis.localStorage) {
      return globalThis.localStorage;
    }
  } catch {
    return null;
  }
  return null;
}

function stripConnectorMedia(connector: Connector): Connector {
  const rest = { ...connector };
  delete rest.image;
  delete rest.imageVariants;
  return rest;
}

function stripWireMedia(wire: CatalogWire): CatalogWire {
  const rest = { ...wire };
  delete rest.image;
  return rest;
}

function stripOvermoldMedia(overmold: OvermoldSpec): OvermoldSpec {
  const rest = { ...overmold };
  delete rest.image;
  return rest;
}

export function readCatalogCache(userId: string): CatalogSnapshot | null {
  if (!userId) return null;
  const storage = getStorage();
  if (!storage) return null;
  try {
    const raw = storage.getItem(CATALOG_CACHE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<StoredCatalogCache>;
    if (
      parsed.v !== CATALOG_CACHE_VERSION
      || parsed.userId !== userId
      || typeof parsed.loadedAt !== 'number'
      || !Number.isFinite(parsed.loadedAt)
      || Date.now() - parsed.loadedAt > CATALOG_CACHE_TTL_MS
      || !Array.isArray(parsed.connectors)
      || !Array.isArray(parsed.wires)
      || !Array.isArray(parsed.overmolds)
    ) {
      return null;
    }
    return {
      connectors: parsed.connectors,
      wires: parsed.wires,
      overmolds: parsed.overmolds,
      ...staticCatalogOptions(),
      loadedAt: parsed.loadedAt,
    };
  } catch {
    return null;
  }
}

export function writeCatalogCache(userId: string, snapshot: CatalogSnapshot): void {
  if (!userId) return;
  const storage = getStorage();
  if (!storage) return;
  try {
    const payload: StoredCatalogCache = {
      v: CATALOG_CACHE_VERSION,
      userId,
      loadedAt: snapshot.loadedAt,
      connectors: snapshot.connectors.map(stripConnectorMedia),
      wires: snapshot.wires.map(stripWireMedia),
      overmolds: snapshot.overmolds.map(stripOvermoldMedia),
    };
    storage.setItem(CATALOG_CACHE_KEY, JSON.stringify(payload));
  } catch {
    // 忽略配额限制或隐私模式写入异常
  }
}

export function clearCatalogCache(): void {
  const storage = getStorage();
  if (!storage) return;
  try {
    storage.removeItem(CATALOG_CACHE_KEY);
  } catch {
    // 忽略读取/删除异常
  }
}
