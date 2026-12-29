import { hasQuoteFileSignature } from './quoteRequest.ts';

export const PDF_ARCHIVE_ROOT_FOLDER = 'wire-harness-pdf-archive';
export const PDF_ARCHIVE_MAX_BYTES = 20 * 1024 * 1024;
export const PDF_ARCHIVE_SOURCES = ['quote_request', 'ai_quote', 'ai_bom', 'internal_bom'] as const;

export const ORIGINAL_ARCHIVE_FORMATS: Record<string, { ext: string; mimeType: string }> = {
  '.pdf': { ext: '.pdf', mimeType: 'application/pdf' },
  '.jpg': { ext: '.jpg', mimeType: 'image/jpeg' },
  '.jpeg': { ext: '.jpg', mimeType: 'image/jpeg' },
  '.png': { ext: '.png', mimeType: 'image/png' },
  '.dwg': { ext: '.dwg', mimeType: 'application/acad' },
  '.dxf': { ext: '.dxf', mimeType: 'application/dxf' },
};

export type PdfArchiveSource = typeof PDF_ARCHIVE_SOURCES[number];

export interface GDriveConfig {
  clientId: string;
  clientSecret: string;
  refreshToken: string;
  rootFolderId?: string;
}

export interface GDriveUploadTarget {
  accessToken: string;
  monthId: string;
  folderPath: string;
}

export interface PdfArchiveMetadata {
  source: PdfArchiveSource;
  refId: string;
  refCode: string;
  projectId?: string | null;
  fileIndex: number;
  originalName: string;
  mimeType?: string;
  sha256: string;
  sizeBytes: number;
  uploaderUserId?: string | null;
  uploaderName?: string;
  uploaderEmail?: string;
  uploaderPhone?: string;
  uploaderCompany?: string;
  uploaderRole?: string;
  submittedAt: string;
}

export interface GDriveUploadResult {
  fileId: string;
  fileName: string;
  folderPath: string;
  externalPath: string;
}

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const DRIVE_FILES_URL = 'https://www.googleapis.com/drive/v3/files';
const DRIVE_UPLOAD_URL = 'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name';
const FOLDER_MIME = 'application/vnd.google-apps.folder';
const PDF_SIGNATURE = /%PDF-\d\.\d/u;

export function detectArchiveFormat(name: string): { ext: string; mimeType: string } | null {
  if (typeof name !== 'string') return null;
  const trimmed = name.trim();
  const dot = trimmed.lastIndexOf('.');
  if (dot <= 0) return null;
  return ORIGINAL_ARCHIVE_FORMATS[trimmed.slice(dot).toLowerCase()] ?? null;
}

export function isSupportedArchiveFileName(name: string): boolean {
  return detectArchiveFormat(name) !== null;
}

export function isPdfFileName(name: string): boolean {
  return typeof name === 'string' && name.trim().toLowerCase().endsWith('.pdf');
}

export function detectImageMimeFromBytes(bytes: Uint8Array): 'image/png' | 'image/jpeg' | null {
  if ([137, 80, 78, 71, 13, 10, 26, 10].every((value, index) => bytes[index] === value)) {
    return 'image/png';
  }
  if (bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255) {
    return 'image/jpeg';
  }
  return null;
}

export function hasOriginalFileSignature(name: string, bytes: Uint8Array): boolean {
  const fmt = detectArchiveFormat(name);
  if (!fmt) return false;
  if (fmt.ext === '.jpg' || fmt.ext === '.png') {
    return detectImageMimeFromBytes(bytes) !== null;
  }
  return hasQuoteFileSignature(name.trim(), bytes);
}

export function hasPdfSignature(bytes: Uint8Array): boolean {
  return PDF_SIGNATURE.test(new TextDecoder().decode(bytes.subarray(0, 1024)));
}

function splitFileExtension(fileName: string): { stem: string; ext: string } {
  const dot = fileName.lastIndexOf('.');
  if (dot <= 0) return { stem: fileName, ext: '' };
  return { stem: fileName.slice(0, dot), ext: fileName.slice(dot) };
}

export function sanitizeArchiveFileName(name: string): string {
  const base = name.replaceAll('\\', '/').split('/').pop() ?? 'drawing.pdf';
  const cleaned = Array.from(base)
    .map((char) => (char.charCodeAt(0) < 32 || char.charCodeAt(0) === 127 || /[<>:"/\\|?*]/u.test(char) ? '_' : char))
    .join('')
    .replace(/\s+/gu, ' ')
    .trim();
  const safe = cleaned || 'drawing.pdf';
  const { stem, ext } = splitFileExtension(safe);
  const supported = Boolean(ext && ORIGINAL_ARCHIVE_FORMATS[ext.toLowerCase()]);
  if (supported) {
    if (safe.length <= 120) return safe;
    const maxStem = Math.max(1, 120 - ext.length);
    return `${stem.slice(0, maxStem)}${ext}`;
  }
  const fallback = `${safe}.bin`;
  if (fallback.length <= 120) return fallback;
  return `${safe.slice(0, 116)}.bin`;
}

function shanghaiParts(iso: string): { year: string; month: string; day: string } {
  const parsed = Date.parse(iso);
  const date = Number.isFinite(parsed) ? new Date(parsed) : new Date();
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Shanghai',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const pick = (type: string) => parts.find((part) => part.type === type)?.value ?? '';
  return { year: pick('year') || '0000', month: pick('month') || '01', day: pick('day') || '01' };
}

export function buildArchiveFolderParts(submittedAt: string): [string, string] {
  const { year, month } = shanghaiParts(submittedAt);
  return [year, month];
}

export function buildArchiveDisplayName(submittedAt: string, refCode: string, originalName: string, sha256: string): string {
  const { year, month, day } = shanghaiParts(submittedAt);
  const trimmedRef = refCode.trim();
  const rawCode = (refCode || sha256.slice(0, 8)).replace(/[^A-Za-z0-9._-]+/gu, '-').replace(/^-+|-+$/gu, '').slice(0, 40);
  const cleanName = sanitizeArchiveFileName(originalName);
  const matchesStart = (token: string) => {
    if (!token || !cleanName.toLowerCase().startsWith(token.toLowerCase())) return false;
    const nextChar = cleanName.charAt(token.length);
    return !nextChar || /[^A-Za-z0-9]/u.test(nextChar);
  };
  const alreadyPrefixed = Boolean(trimmedRef) && (matchesStart(rawCode) || matchesStart(trimmedRef));
  const prefix = alreadyPrefixed ? `${year}${month}${day}_` : `${year}${month}${day}_${rawCode || sha256.slice(0, 8)}_`;
  const maxName = Math.max(16, 150 - prefix.length);
  if (cleanName.length <= maxName) return `${prefix}${cleanName}`;
  const { stem, ext } = splitFileExtension(cleanName);
  const suffix = ext || '.bin';
  const maxStem = Math.max(1, maxName - suffix.length);
  return `${prefix}${stem.slice(0, maxStem)}${suffix}`;
}

export function readGDriveConfig(getEnv: (name: string) => string | undefined): GDriveConfig | null {
  const clientId = getEnv('GDRIVE_CLIENT_ID')?.trim();
  const clientSecret = getEnv('GDRIVE_CLIENT_SECRET')?.trim();
  const refreshToken = getEnv('GDRIVE_REFRESH_TOKEN')?.trim();
  const rootFolderId = getEnv('GDRIVE_ROOT_FOLDER_ID')?.trim() || undefined;
  if (!clientId || !clientSecret || !refreshToken) return null;
  return { clientId, clientSecret, refreshToken, rootFolderId };
}

export function sanitizeArchiveError(error: unknown): string {
  const raw = error instanceof Error ? error.message : String(error ?? 'archive_error');
  return raw.replace(/ya29\.[A-Za-z0-9._-]+/gu, '[redacted]').replace(/1\/\/[A-Za-z0-9._-]+/gu, '[redacted]').slice(0, 240);
}

export function buildArchiveDescription(meta: PdfArchiveMetadata): string {
  const who = [meta.uploaderName, meta.uploaderCompany, meta.uploaderEmail, meta.uploaderPhone]
    .map((item) => item?.trim() ?? '')
    .filter(Boolean)
    .join(' | ');
  return [
    `source=${meta.source}`,
    `ref_code=${meta.refCode || meta.refId}`,
    `ref_id=${meta.refId}`,
    meta.projectId ? `project_id=${meta.projectId}` : '',
    `original_name=${meta.originalName}`,
    meta.mimeType ? `mime_type=${meta.mimeType}` : '',
    `sha256=${meta.sha256}`,
    `size_bytes=${meta.sizeBytes}`,
    `submitted_at=${meta.submittedAt}`,
    meta.uploaderRole ? `role=${meta.uploaderRole}` : '',
    meta.uploaderUserId ? `user_id=${meta.uploaderUserId}` : '',
    who ? `uploader=${who}` : '',
  ].filter(Boolean).join('\n').slice(0, 900);
}

export function buildMultipartRelatedBody(
  metadata: Record<string, unknown>,
  bytes: Uint8Array,
  mimeType: string,
  boundary = 'pdf_archive_boundary_7f3a9d2c',
): { body: Uint8Array<ArrayBuffer>; contentType: string } {
  const encoder = new TextEncoder();
  const head = encoder.encode(
    `--${boundary}\r\n` +
    'Content-Type: application/json; charset=UTF-8\r\n\r\n' +
    `${JSON.stringify(metadata)}\r\n` +
    `--${boundary}\r\n` +
    `Content-Type: ${mimeType}\r\n\r\n`,
  );
  const tail = encoder.encode(`\r\n--${boundary}--`);
  const buffer = new ArrayBuffer(head.length + bytes.length + tail.length);
  const body = new Uint8Array(buffer);
  body.set(head, 0);
  body.set(bytes, head.length);
  body.set(tail, head.length + bytes.length);
  return { body, contentType: `multipart/related; boundary=${boundary}` };
}

function escapeDriveQueryValue(value: string): string {
  return value.replaceAll('\\', '\\\\').replaceAll("'", "\\'");
}

export async function getGDriveAccessToken(fetchFn: typeof fetch, config: GDriveConfig): Promise<string> {
  const form = new URLSearchParams({
    client_id: config.clientId,
    client_secret: config.clientSecret,
    refresh_token: config.refreshToken,
    grant_type: 'refresh_token',
  });
  const response = await fetchFn(TOKEN_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: form.toString(),
    signal: AbortSignal.timeout(8000),
  });
  if (!response.ok) throw new Error(`gdrive_token_http_${response.status}`);
  const data = await response.json() as { access_token?: unknown };
  if (typeof data.access_token !== 'string' || !data.access_token) throw new Error('gdrive_token_missing');
  return data.access_token;
}

export async function ensureGDriveFolder(
  fetchFn: typeof fetch,
  accessToken: string,
  name: string,
  parentId?: string,
): Promise<string> {
  const clauses = [
    `name = '${escapeDriveQueryValue(name)}'`,
    `mimeType = '${FOLDER_MIME}'`,
    'trashed = false',
  ];
  if (parentId) clauses.push(`'${escapeDriveQueryValue(parentId)}' in parents`);
  const query = new URLSearchParams({
    q: clauses.join(' and '),
    fields: 'files(id,name)',
    orderBy: 'createdTime',
    pageSize: '1',
    spaces: 'drive',
  });
  const search = await fetchFn(`${DRIVE_FILES_URL}?${query.toString()}`, {
    method: 'GET',
    headers: { Authorization: `Bearer ${accessToken}` },
    signal: AbortSignal.timeout(8000),
  });
  if (!search.ok) throw new Error(`gdrive_folder_search_http_${search.status}`);
  const found = await search.json() as { files?: Array<{ id?: string }> };
  const existingId = found.files?.[0]?.id;
  if (existingId) return existingId;

  const created = await fetchFn(DRIVE_FILES_URL, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'Content-Type': 'application/json; charset=UTF-8',
    },
    body: JSON.stringify({
      name,
      mimeType: FOLDER_MIME,
      ...(parentId ? { parents: [parentId] } : {}),
    }),
    signal: AbortSignal.timeout(8000),
  });
  if (!created.ok) throw new Error(`gdrive_folder_create_http_${created.status}`);
  const row = await created.json() as { id?: unknown };
  if (typeof row.id !== 'string' || !row.id) throw new Error('gdrive_folder_id_missing');
  return row.id;
}

export async function prepareGDriveUploadTarget(
  fetchFn: typeof fetch,
  config: GDriveConfig,
  submittedAt: string,
): Promise<GDriveUploadTarget> {
  const accessToken = await getGDriveAccessToken(fetchFn, config);
  const rootId = config.rootFolderId || await ensureGDriveFolder(fetchFn, accessToken, PDF_ARCHIVE_ROOT_FOLDER);
  const [year, month] = buildArchiveFolderParts(submittedAt);
  const yearId = await ensureGDriveFolder(fetchFn, accessToken, year, rootId);
  const monthId = await ensureGDriveFolder(fetchFn, accessToken, month, yearId);
  return {
    accessToken,
    monthId,
    folderPath: `${PDF_ARCHIVE_ROOT_FOLDER}/${year}/${month}`,
  };
}

export async function uploadOriginalToGDrive(
  fetchFn: typeof fetch,
  config: GDriveConfig,
  meta: PdfArchiveMetadata,
  bytes: Uint8Array,
  precomputedTarget?: GDriveUploadTarget,
): Promise<GDriveUploadResult> {
  const target = precomputedTarget ?? await prepareGDriveUploadTarget(fetchFn, config, meta.submittedAt);
  const fileName = buildArchiveDisplayName(meta.submittedAt, meta.refCode, meta.originalName, meta.sha256);
  const mimeType = meta.mimeType || detectArchiveFormat(meta.originalName)?.mimeType || 'application/octet-stream';
  const metadata = {
    name: fileName,
    parents: [target.monthId],
    description: buildArchiveDescription({ ...meta, mimeType }),
    appProperties: {
      source: meta.source,
      refId: meta.refId.slice(0, 80),
      refCode: (meta.refCode || '').slice(0, 80),
      sha256: meta.sha256,
      submittedAt: meta.submittedAt.slice(0, 40),
    },
  };
  const multipart = buildMultipartRelatedBody(metadata, bytes, mimeType);
  const uploaded = await fetchFn(DRIVE_UPLOAD_URL, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${target.accessToken}`,
      'Content-Type': multipart.contentType,
    },
    body: multipart.body,
    signal: AbortSignal.timeout(25000),
  });
  if (!uploaded.ok) throw new Error(`gdrive_upload_http_${uploaded.status}`);
  const result = await uploaded.json() as { id?: unknown; name?: unknown };
  if (typeof result.id !== 'string' || !result.id) throw new Error('gdrive_upload_id_missing');
  return {
    fileId: result.id,
    fileName: typeof result.name === 'string' && result.name ? result.name : fileName,
    folderPath: target.folderPath,
    externalPath: `${target.folderPath}/${fileName}`,
  };
}

export const uploadPdfToGDrive = uploadOriginalToGDrive;

export async function downloadPdfFromGDrive(
  fetchFn: typeof fetch,
  config: GDriveConfig,
  fileId: string,
): Promise<Uint8Array> {
  const accessToken = await getGDriveAccessToken(fetchFn, config);
  const url = `${DRIVE_FILES_URL}/${encodeURIComponent(fileId)}?alt=media`;
  const response = await fetchFn(url, {
    method: 'GET',
    headers: { Authorization: `Bearer ${accessToken}` },
    signal: AbortSignal.timeout(25000),
  });
  if (!response.ok) throw new Error(`gdrive_download_http_${response.status}`);
  return new Uint8Array(await response.arrayBuffer());
}

export async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', bytes.slice().buffer);
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, '0')).join('');
}
