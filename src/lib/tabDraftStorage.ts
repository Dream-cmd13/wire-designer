import { DEFAULT_AUTO_QUOTE_FORM, type AutoQuoteFormState } from '@/lib/autoQuote';

const AUTO_QUOTE_DRAFT_KEY = 'whd_auto_quote_draft_v1';
const REQUEST_QUOTE_DRAFT_KEY = 'whd_request_quote_draft_v1';
const DRAFT_VERSION = 1;

export interface RequestQuoteDraftFields {
  name: string;
  phone: string;
  email: string;
  company: string;
  demand: string;
  kind: string;
}

export interface RequestQuoteDraft {
  fields: RequestQuoteDraftFields;
  files: File[];
}

export const EMPTY_REQUEST_QUOTE_FIELDS: RequestQuoteDraftFields = {
  name: '',
  phone: '',
  email: '',
  company: '',
  demand: '',
  kind: '',
};

interface StoredAutoQuoteDraft {
  v: number;
  userId: string;
  form: AutoQuoteFormState;
}

interface StoredRequestQuoteDraft {
  v: number;
  scopeKey: string;
  fields: RequestQuoteDraftFields;
}

const autoQuoteMemory = new Map<string, AutoQuoteFormState>();
const requestQuoteMemory = new Map<string, RequestQuoteDraft>();

function getSessionStorage(): Storage | null {
  try {
    if (typeof window !== 'undefined' && window.sessionStorage) {
      return window.sessionStorage;
    }
    if (typeof globalThis !== 'undefined' && 'sessionStorage' in globalThis && globalThis.sessionStorage) {
      return globalThis.sessionStorage;
    }
  } catch {
    return null;
  }
  return null;
}

function isNonNegativePointCount(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0 && value <= 1000;
}

function sanitizeAutoQuoteForm(raw: unknown): AutoQuoteFormState | null {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const candidate = raw as Record<string, unknown>;
  const endpointBType = candidate.endpointBType;
  if (endpointBType !== 'connector' && endpointBType !== 'cut' && endpointBType !== 'strip-tin') {
    return null;
  }
  const innerMoldType = candidate.innerMoldType;
  if (innerMoldType !== 'none' && innerMoldType !== 'pe') {
    return null;
  }
  const lengthMm = candidate.lengthMm;
  if (typeof lengthMm !== 'number' || !Number.isSafeInteger(lengthMm) || lengthMm <= 0 || lengthMm > 100000) {
    return null;
  }
  const quantity = candidate.quantity;
  if (typeof quantity !== 'number' || !Number.isSafeInteger(quantity) || quantity < 1 || quantity > 1000000) {
    return null;
  }

  return {
    ...DEFAULT_AUTO_QUOTE_FORM,
    connectorAId: typeof candidate.connectorAId === 'string' ? candidate.connectorAId : '',
    endpointBType,
    connectorBId: typeof candidate.connectorBId === 'string' ? candidate.connectorBId : '',
    outerMoldSpecId: typeof candidate.outerMoldSpecId === 'string' ? candidate.outerMoldSpecId : '',
    innerMoldType,
    wireResourceId: typeof candidate.wireResourceId === 'string' ? candidate.wireResourceId : '',
    lengthMm,
    quantity,
    ...(isNonNegativePointCount(candidate.weldingPoints) ? { weldingPoints: candidate.weldingPoints } : {}),
    ...(isNonNegativePointCount(candidate.strippingPoints) ? { strippingPoints: candidate.strippingPoints } : {}),
    ...(isNonNegativePointCount(candidate.crimpingPoints) ? { crimpingPoints: candidate.crimpingPoints } : {}),
  };
}

function sanitizeRequestQuoteFields(raw: unknown): RequestQuoteDraftFields | null {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const candidate = raw as Record<string, unknown>;
  return {
    name: typeof candidate.name === 'string' ? candidate.name : '',
    phone: typeof candidate.phone === 'string' ? candidate.phone : '',
    email: typeof candidate.email === 'string' ? candidate.email : '',
    company: typeof candidate.company === 'string' ? candidate.company : '',
    demand: typeof candidate.demand === 'string' ? candidate.demand : '',
    kind: typeof candidate.kind === 'string' ? candidate.kind : '',
  };
}

function isRequestQuoteFieldsEmpty(fields: RequestQuoteDraftFields): boolean {
  return (
    fields.name === ''
    && fields.phone === ''
    && fields.email === ''
    && fields.company === ''
    && fields.demand === ''
    && fields.kind === ''
  );
}

export function loadAutoQuoteDraft(userId?: string): AutoQuoteFormState | null {
  if (!userId) return null;
  const inMemory = autoQuoteMemory.get(userId);
  if (inMemory) return { ...inMemory };

  const storage = getSessionStorage();
  if (!storage) return null;
  try {
    const raw = storage.getItem(AUTO_QUOTE_DRAFT_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<StoredAutoQuoteDraft>;
    if (parsed.v !== DRAFT_VERSION || parsed.userId !== userId) return null;
    const sanitized = sanitizeAutoQuoteForm(parsed.form);
    if (!sanitized) return null;
    autoQuoteMemory.set(userId, sanitized);
    return { ...sanitized };
  } catch {
    return null;
  }
}

export function saveAutoQuoteDraft(userId: string | undefined, form: AutoQuoteFormState): void {
  if (!userId) return;
  const copy = { ...form };
  autoQuoteMemory.set(userId, copy);
  const storage = getSessionStorage();
  if (!storage) return;
  try {
    const payload: StoredAutoQuoteDraft = {
      v: DRAFT_VERSION,
      userId,
      form: copy,
    };
    storage.setItem(AUTO_QUOTE_DRAFT_KEY, JSON.stringify(payload));
  } catch {
    // 忽略配额限制或隐私模式写入异常
  }
}

export function clearAutoQuoteDraft(userId?: string): void {
  if (userId) {
    autoQuoteMemory.delete(userId);
  } else {
    autoQuoteMemory.clear();
  }
  const storage = getSessionStorage();
  if (!storage) return;
  try {
    if (!userId) {
      storage.removeItem(AUTO_QUOTE_DRAFT_KEY);
      return;
    }
    const raw = storage.getItem(AUTO_QUOTE_DRAFT_KEY);
    if (!raw) return;
    const parsed = JSON.parse(raw) as Partial<StoredAutoQuoteDraft>;
    if (parsed.userId === userId) {
      storage.removeItem(AUTO_QUOTE_DRAFT_KEY);
    }
  } catch {
    try {
      storage.removeItem(AUTO_QUOTE_DRAFT_KEY);
    } catch {
      // ignore
    }
  }
}

export function loadRequestQuoteDraft(scopeKey: string): RequestQuoteDraft | null {
  if (!scopeKey) return null;
  const inMemory = requestQuoteMemory.get(scopeKey);
  if (inMemory) {
    return {
      fields: { ...inMemory.fields },
      files: [...inMemory.files],
    };
  }

  const storage = getSessionStorage();
  if (!storage) return null;
  try {
    const raw = storage.getItem(REQUEST_QUOTE_DRAFT_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<StoredRequestQuoteDraft>;
    if (parsed.v !== DRAFT_VERSION || parsed.scopeKey !== scopeKey) return null;
    const fields = sanitizeRequestQuoteFields(parsed.fields);
    if (!fields || isRequestQuoteFieldsEmpty(fields)) return null;
    const restored: RequestQuoteDraft = { fields, files: [] };
    requestQuoteMemory.set(scopeKey, restored);
    return {
      fields: { ...fields },
      files: [],
    };
  } catch {
    return null;
  }
}

export function saveRequestQuoteDraft(scopeKey: string, draft: RequestQuoteDraft): void {
  if (!scopeKey) return;
  const fieldsCopy = { ...draft.fields };
  const filesCopy = [...draft.files];

  if (isRequestQuoteFieldsEmpty(fieldsCopy) && filesCopy.length === 0) {
    clearRequestQuoteDraft(scopeKey);
    return;
  }

  requestQuoteMemory.set(scopeKey, { fields: fieldsCopy, files: filesCopy });
  const storage = getSessionStorage();
  if (!storage) return;
  try {
    if (isRequestQuoteFieldsEmpty(fieldsCopy)) {
      const raw = storage.getItem(REQUEST_QUOTE_DRAFT_KEY);
      if (raw) {
        const parsed = JSON.parse(raw) as Partial<StoredRequestQuoteDraft>;
        if (parsed.scopeKey === scopeKey) storage.removeItem(REQUEST_QUOTE_DRAFT_KEY);
      }
      return;
    }
    const payload: StoredRequestQuoteDraft = {
      v: DRAFT_VERSION,
      scopeKey,
      fields: fieldsCopy,
    };
    storage.setItem(REQUEST_QUOTE_DRAFT_KEY, JSON.stringify(payload));
  } catch {
    // 忽略配额限制或隐私模式写入异常
  }
}

export function clearRequestQuoteDraft(scopeKey?: string): void {
  if (scopeKey) {
    requestQuoteMemory.delete(scopeKey);
  } else {
    requestQuoteMemory.clear();
  }
  const storage = getSessionStorage();
  if (!storage) return;
  try {
    if (!scopeKey) {
      storage.removeItem(REQUEST_QUOTE_DRAFT_KEY);
      return;
    }
    const raw = storage.getItem(REQUEST_QUOTE_DRAFT_KEY);
    if (!raw) return;
    const parsed = JSON.parse(raw) as Partial<StoredRequestQuoteDraft>;
    if (parsed.scopeKey === scopeKey) {
      storage.removeItem(REQUEST_QUOTE_DRAFT_KEY);
    }
  } catch {
    try {
      storage.removeItem(REQUEST_QUOTE_DRAFT_KEY);
    } catch {
      // ignore
    }
  }
}

export function clearTabDrafts(): void {
  clearAutoQuoteDraft();
  clearRequestQuoteDraft();
}

export const ANONYMOUS_REQUEST_QUOTE_SCOPE = 'anonymous';

/**
 * 账号身份变化（初始化无会话、退出、换号、角色变化）时调用。
 * 只清除登录用户的草稿，保留匿名询价草稿：草稿读取时按 scopeKey/userId 隔离，
 * 匿名草稿不会被其他账号读到；若一并清除，匿名访客刷新时认证初始化会抹掉刚写入的草稿。
 */
export function clearSignedInTabDrafts(): void {
  clearAutoQuoteDraft();
  for (const key of [...requestQuoteMemory.keys()]) {
    if (key !== ANONYMOUS_REQUEST_QUOTE_SCOPE) requestQuoteMemory.delete(key);
  }
  const storage = getSessionStorage();
  if (!storage) return;
  try {
    const raw = storage.getItem(REQUEST_QUOTE_DRAFT_KEY);
    if (!raw) return;
    const parsed = JSON.parse(raw) as Partial<StoredRequestQuoteDraft>;
    if (parsed.scopeKey !== ANONYMOUS_REQUEST_QUOTE_SCOPE) {
      storage.removeItem(REQUEST_QUOTE_DRAFT_KEY);
    }
  } catch {
    try {
      storage.removeItem(REQUEST_QUOTE_DRAFT_KEY);
    } catch {
      // ignore
    }
  }
}
