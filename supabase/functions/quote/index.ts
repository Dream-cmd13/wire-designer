import { catalogFromRows, quoteForRole } from './engine.js';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Max-Age': '86400',
};

function extractLookupScope(config: unknown): { itemIds: string[]; overmoldCodes: string[] } {
  const itemIdSet = new Set<string>();
  const overmoldCodeSet = new Set<string>();
  if (config && typeof config === 'object') {
    const cfg = config as {
      connectors?: Array<{ connector?: { resourceItemId?: unknown } }>;
      materials?: Array<{ resourceItemId?: unknown }>;
      models?: Array<{ overmoldSpecId?: unknown }>;
    };
    if (Array.isArray(cfg.connectors)) {
      for (const item of cfg.connectors) {
        const id = item?.connector?.resourceItemId;
        if (typeof id === 'string' && UUID_RE.test(id)) itemIdSet.add(id);
      }
    }
    if (Array.isArray(cfg.materials)) {
      for (const item of cfg.materials) {
        const id = item?.resourceItemId;
        if (typeof id === 'string' && UUID_RE.test(id)) itemIdSet.add(id);
      }
    }
    if (Array.isArray(cfg.models)) {
      for (const item of cfg.models) {
        const code = item?.overmoldSpecId;
        if (typeof code === 'string' && code.trim()) overmoldCodeSet.add(code);
      }
    }
  }
  return { itemIds: [...itemIdSet], overmoldCodes: [...overmoldCodeSet] };
}

Deno.serve(async request => {
  const respond = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  });
  if (request.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (request.method !== 'POST') return respond({ error: 'Method not allowed' }, 405);

  const token = request.headers.get('Authorization')?.replace(/^Bearer\s+/i, '');
  if (!token) return respond({ error: '请登录' }, 401);
  if (!SUPABASE_URL || !SERVICE_ROLE_KEY) return respond({ error: '服务端配置未就绪' }, 500);

  const authRes = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { apikey: SERVICE_ROLE_KEY, Authorization: `Bearer ${token}` },
  });
  if (!authRes.ok) {
    await authRes.body?.cancel();
    return respond({ error: '登录已失效' }, 401);
  }
  const user = await authRes.json() as {
    id?: string;
    app_metadata?: { must_change_password?: boolean };
  };
  if (!user?.id) return respond({ error: '登录已失效' }, 401);
  if (user.app_metadata?.must_change_password === true) return respond({ error: '请先修改初始密码' }, 403);

  try {
    const body = await request.text();
    if (body.length > 200000) return respond({ error: '配置过大' }, 413);
    const config = JSON.parse(body).config;
    const { itemIds, overmoldCodes } = extractLookupScope(config);

    const rpcRes = await fetch(`${SUPABASE_URL}/rest/v1/rpc/quote_snapshot`, {
      method: 'POST',
      headers: {
        apikey: SERVICE_ROLE_KEY,
        Authorization: `Bearer ${SERVICE_ROLE_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        actor_id: user.id,
        item_ids: itemIds,
        overmold_codes: overmoldCodes,
      }),
    });
    if (!rpcRes.ok) {
      await rpcRes.body?.cancel();
      throw new Error('snapshot unavailable');
    }
    const snapshot = await rpcRes.json() as {
      catalog?: unknown[];
      prices?: Array<Record<string, unknown>>;
      settings?: unknown;
      role?: unknown;
    };
    if (!snapshot || !Array.isArray(snapshot.catalog) || !Array.isArray(snapshot.prices)) {
      throw new Error('snapshot unavailable');
    }

    const catalog = catalogFromRows(snapshot.catalog);
    const prices = snapshot.prices.map((p) => ({
      kind: p.kind,
      resourceId: p.resource_id,
      name: p.name,
      specification: p.specification,
      lengthMm: Number(p.length_mm),
      unit: p.unit,
      taxIncludedPrice: String(p.tax_included_price),
    }));
    return respond(quoteForRole(config, catalog, prices, snapshot.settings, snapshot.role));
  } catch {
    return respond({ error: '报价失败，请检查配置或联系工程师' }, 400);
  }
});
