export type Source = 'website' | 'shop';
export type ShopPriceMode = 'face' | 'floor';

export interface WebsiteRow {
  g: string;
  c: string;
  sub?: string;
  code: string;
  p: number;
  u?: string;
  a: Record<string, string[]>;
  f: [string, string][];
  photos?: [string, string][];
  detailsPics?: string[];
  shopPics?: string[];
}

export interface ShopRow {
  code: string;
  name?: string;
  cat: string;
  sub?: string;
  u?: string;
  face: number;
  floor: number;
  file?: string;
  a: Record<string, string[]>;
  photos?: [string, string][];
  detailsPics?: string[];
  shopPics?: string[];
}

export interface WebsiteSnapshot {
  rows: WebsiteRow[];
  thumbs: Record<string, string>;
  groupRows: WebsiteRow[][];
}

export interface ShopSnapshot {
  rows: ShopRow[];
  thumbs: Record<string, string>;
  counts: Record<string, number>;
  categories: string[];
}

export interface PhotoGroup {
  role: string;
  preferred: string;
  displaySrc: string;
  alternates: string[];
}

export const SNAPSHOT_DATE = '2026-11-27';

export const WEBSITE_GROUPS = ['PCB板级互连', '信号与电源接口', '工业连接器'] as const;

export const WEBSITE_GROUP_FACETS: readonly (readonly string[])[] = [
  ['间距', 'Pin数', '排数', '型式', '端接类型'],
  ['产品类别', 'Pin数', '型式', '结构', '端接类型', '角度'],
  ['编码', 'Pin数', '型式', '屏蔽结构', '结构', '接线方式'],
];

export const WEBSITE_SECONDARY_FACETS = ['额定电流', '额定电压', '工作温度'] as const;

export const SHOP_ALL_CATEGORY = '全部分类';

export const SHOP_PRIMARY_FACETS = ['细分类', '间距', '针数', '排数', '型式', '端接类型'] as const;
export const SHOP_SECONDARY_FACETS = ['角度', '产品系列', '额定电流', '额定电压', '工作温度'] as const;
export const SHOP_ALL_FACETS: readonly string[] = [
  ...SHOP_PRIMARY_FACETS,
  ...SHOP_SECONDARY_FACETS,
];

export const MIRROR_HOSTS = new Set([
  'img.dzgu.com',
  'img.wanliango.com',
  'images.jctc.com.cn',
  'img.valnk.com',
]);

let websiteSnapshotCache: WebsiteSnapshot | null = null;
let shopSnapshotCache: ShopSnapshot | null = null;
let websiteSnapshotPromise: Promise<WebsiteSnapshot> | null = null;
let shopSnapshotPromise: Promise<ShopSnapshot> | null = null;

async function decompressGzipBase64<T>(base64Text: string): Promise<T> {
  const binary = atob(base64Text);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }

  // 使用 ReadableStream 驱动 DecompressionStream，避免 jsdom 中 Blob.stream() 未定义的问题
  const sourceStream = new ReadableStream<BufferSource>({
    start(controller) {
      controller.enqueue(bytes);
      controller.close();
    },
  });
  const decompressed = sourceStream.pipeThrough(new DecompressionStream('gzip'));
  const reader = decompressed.getReader();
  const chunks: Uint8Array[] = [];
  let totalLength = 0;

  while (true) {
    const { value, done } = await reader.read();
    if (done) break;
    if (value) {
      chunks.push(value);
      totalLength += value.byteLength;
    }
  }

  const merged = new Uint8Array(totalLength);
  let offset = 0;
  for (const chunk of chunks) {
    merged.set(chunk, offset);
    offset += chunk.byteLength;
  }

  const jsonText = new TextDecoder('utf-8').decode(merged);
  return JSON.parse(jsonText) as T;
}

function extractEmbeddedPayload(rawHtml: string): string {
  const match = rawHtml.match(/<script id="data" type="text\/plain">([^<]+)<\/script>/);
  if (!match?.[1]) {
    throw new Error('选型快照内嵌数据缺失或格式无效');
  }
  return match[1].trim();
}

export function getCachedWebsiteSnapshot(): WebsiteSnapshot | null {
  return websiteSnapshotCache;
}

export function getCachedShopSnapshot(): ShopSnapshot | null {
  return shopSnapshotCache;
}

export async function loadWebsiteSnapshot(): Promise<WebsiteSnapshot> {
  if (websiteSnapshotCache) return websiteSnapshotCache;
  if (!websiteSnapshotPromise) {
    websiteSnapshotPromise = import('./connector-selector.html?raw')
      .then(async (mod) => {
        const payload = extractEmbeddedPayload(mod.default);
        const [rows, thumbs] = await decompressGzipBase64<[WebsiteRow[], Record<string, string>]>(payload);
        const groupRows = WEBSITE_GROUPS.map((groupName) => rows.filter((row) => row.g === groupName));
        const snapshot: WebsiteSnapshot = { rows, thumbs, groupRows };
        websiteSnapshotCache = snapshot;
        return snapshot;
      })
      .catch((error) => {
        websiteSnapshotPromise = null;
        throw error;
      });
  }
  return websiteSnapshotPromise;
}

export async function loadShopSnapshot(): Promise<ShopSnapshot> {
  if (shopSnapshotCache) return shopSnapshotCache;
  if (!shopSnapshotPromise) {
    shopSnapshotPromise = import('./shop-connector-selector.html?raw')
      .then(async (mod) => {
        const payload = extractEmbeddedPayload(mod.default);
        const [rows, thumbs, counts] = await decompressGzipBase64<
          [ShopRow[], Record<string, string>, Record<string, number>]
        >(payload);
        const categories = [
          SHOP_ALL_CATEGORY,
          ...Object.keys(counts).sort((a, b) => counts[b] - counts[a]),
        ];
        const snapshot: ShopSnapshot = { rows, thumbs, counts, categories };
        shopSnapshotCache = snapshot;
        return snapshot;
      })
      .catch((error) => {
        shopSnapshotPromise = null;
        throw error;
      });
  }
  return shopSnapshotPromise;
}

export function formatCount(value: number): string {
  return value.toLocaleString('zh-CN');
}

export function formatWebsitePrice(price: number): string {
  if (!(price > 0)) return '待询价';
  return `¥${price.toFixed(4).replace(/(\.\d*?)0+$/, '$1').replace(/\.$/, '')}`;
}

export function formatShopPrice(price: number): string {
  if (!(price > 0)) return '未提供';
  return `¥${price.toLocaleString('zh-CN', { maximumFractionDigits: 6 })}`;
}

export function formatFacetValue(value: string): string {
  if (value === 'Male') return '公头 (Male)';
  if (value === 'Female') return '母头 (Female)';
  return value;
}

export function getWebsiteFacetValues(row: WebsiteRow, key: string): string[] {
  return key === '产品分类' ? [row.c] : (row.a[key] ?? []);
}

export function getShopFacetValues(row: ShopRow, key: string): string[] {
  return key === '细分类' ? (row.sub ? [row.sub] : []) : (row.a[key] ?? []);
}

export function groupPhotos(
  photos: [string, string][] | undefined,
  thumbs: Record<string, string>,
): PhotoGroup[] {
  if (!photos?.length) return [];
  const grouped = new Map<string, { role: string; urls: string[] }>();

  for (const [role, url] of photos) {
    let key = url;
    try {
      const parsed = new URL(url);
      if (MIRROR_HOSTS.has(parsed.hostname) && !parsed.search) {
        key = parsed.pathname;
      }
    } catch {
      key = url;
    }

    let bucket = grouped.get(key);
    if (!bucket) {
      bucket = { role, urls: [] };
      grouped.set(key, bucket);
    }
    if (!bucket.urls.includes(url)) {
      bucket.urls.push(url);
    }
  }

  return Array.from(grouped.values()).map(({ role, urls }) => {
    const preferred =
      urls.find((url) => Boolean(thumbs[url])) ??
      urls.find((url) => url.startsWith('https:')) ??
      urls[0];
    const alternates = urls.filter((url) => url !== preferred);
    return {
      role,
      preferred,
      displaySrc: thumbs[preferred] || preferred,
      alternates,
    };
  });
}

export function extractFilenameFromUrl(url: string, fallback = '二维图纸'): string {
  try {
    const parsed = new URL(url);
    const segment = parsed.pathname.split('/').pop();
    return segment ? decodeURIComponent(segment) : fallback;
  } catch {
    return fallback;
  }
}

export function extractHostFromUrl(url: string): string {
  try {
    return new URL(url).host || url;
  } catch {
    return url;
  }
}
