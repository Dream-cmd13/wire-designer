import { timingSafeEqual } from 'node:crypto';
import { createClient } from 'npm:@supabase/supabase-js@2';
import {
  detectArchiveFormat,
  detectImageMimeFromBytes,
  downloadPdfFromGDrive,
  hasOriginalFileSignature,
  isSupportedArchiveFileName,
  ORIGINAL_ARCHIVE_FORMATS,
  PDF_ARCHIVE_MAX_BYTES,
  PDF_ARCHIVE_SOURCES,
  prepareGDriveUploadTarget,
  readGDriveConfig,
  sanitizeArchiveError,
  sanitizeArchiveFileName,
  sha256Hex,
  uploadOriginalToGDrive,
} from '../_shared/pdfArchive.ts';
import type { GDriveUploadTarget, PdfArchiveMetadata, PdfArchiveSource } from '../_shared/pdfArchive.ts';
import { QUOTE_REQUEST_BUCKET, quoteFilePath } from '../_shared/quoteRequest.ts';
import type { QuoteRequestInput } from '../_shared/quoteRequest.ts';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info, x-pdf-archive-secret',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const client = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/u;
const SHA256_PATTERN = /^[0-9a-f]{64}$/u;
const ALLOWED_MIME_TYPES = new Set(Object.values(ORIGINAL_ARCHIVE_FORMATS).map((entry) => entry.mimeType));
const MAX_ARCHIVE_ATTEMPTS = 5;

function respond(body: unknown, status = 200) {
  return Response.json(body, { status, headers: { ...cors, 'Cache-Control': 'no-store' } });
}

function hasSecret(request: Request, header: string, variable: string): boolean {
  const supplied = request.headers.get(header);
  const expected = Deno.env.get(variable);
  if (!supplied || !expected) return false;
  const encoder = new TextEncoder();
  const actual = encoder.encode(supplied);
  const secret = encoder.encode(expected);
  return actual.length === secret.length && timingSafeEqual(actual, secret);
}

function cleanText(value: unknown, max: number): string {
  return typeof value === 'string' ? value.trim().slice(0, max) : '';
}

function normalizeMimeType(originalName: string, rawMime: unknown): string {
  const candidate = cleanText(rawMime, 80).toLowerCase();
  if (candidate && ALLOWED_MIME_TYPES.has(candidate)) return candidate;
  return detectArchiveFormat(originalName)?.mimeType ?? 'application/octet-stream';
}

function parseMetadata(raw: unknown): PdfArchiveMetadata | null {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const record = raw as Record<string, unknown>;
  const source = typeof record.source === 'string' && PDF_ARCHIVE_SOURCES.includes(record.source as PdfArchiveSource)
    ? (record.source as PdfArchiveSource)
    : null;
  const refId = cleanText(record.refId, 128);
  const originalName = cleanText(record.originalName, 240);
  const sha256 = cleanText(record.sha256, 64).toLowerCase();
  const fileIndex = Number.isInteger(record.fileIndex) && Number(record.fileIndex) >= 0 ? Number(record.fileIndex) : -1;
  const sizeBytes = Number.isSafeInteger(record.sizeBytes) && Number(record.sizeBytes) > 0 ? Number(record.sizeBytes) : -1;
  const submittedAt = cleanText(record.submittedAt, 64);
  const rawUserId = cleanText(record.uploaderUserId, 64);
  if (!source || !refId || !originalName || !isSupportedArchiveFileName(originalName) || !SHA256_PATTERN.test(sha256)
      || fileIndex < 0 || sizeBytes < 1 || sizeBytes > PDF_ARCHIVE_MAX_BYTES || !Number.isFinite(Date.parse(submittedAt))) {
    return null;
  }
  return {
    source,
    refId,
    refCode: cleanText(record.refCode, 120),
    projectId: cleanText(record.projectId, 128) || null,
    fileIndex,
    originalName,
    mimeType: normalizeMimeType(originalName, record.mimeType),
    sha256,
    sizeBytes,
    uploaderUserId: UUID_PATTERN.test(rawUserId) ? rawUserId : null,
    uploaderName: cleanText(record.uploaderName, 160),
    uploaderEmail: cleanText(record.uploaderEmail, 254),
    uploaderPhone: cleanText(record.uploaderPhone, 40),
    uploaderCompany: cleanText(record.uploaderCompany, 160),
    uploaderRole: cleanText(record.uploaderRole, 80),
    submittedAt: new Date(Date.parse(submittedAt)).toISOString(),
  };
}

async function archiveBinary(
  meta: PdfArchiveMetadata,
  bytes: Uint8Array,
  supabaseRef?: { bucket: string; path: string },
  precomputedTarget?: GDriveUploadTarget,
) {
  const { data: existing, error: lookupError } = await client
    .from('pdf_archives')
    .select('id, archive_status, external_file_id, external_path, archived_at, attempts')
    .eq('source', meta.source)
    .eq('ref_id', meta.refId)
    .eq('file_index', meta.fileIndex)
    .maybeSingle();
  if (lookupError) throw new Error('pdf_archive_lookup_failed');

  if (existing?.archive_status === 'archived' && existing.external_file_id) {
    return {
      id: existing.id,
      archived: true,
      deduplicated: true,
      status: 'archived',
      externalFileId: existing.external_file_id,
      externalPath: existing.external_path,
    };
  }

  const mimeType = meta.mimeType || detectArchiveFormat(meta.originalName)?.mimeType || 'application/octet-stream';
  const baseRow = {
    source: meta.source,
    ref_id: meta.refId,
    ref_code: meta.refCode,
    project_id: meta.projectId ?? null,
    file_index: meta.fileIndex,
    original_name: meta.originalName,
    sha256: meta.sha256,
    size_bytes: bytes.length,
    mime_type: mimeType,
    uploader_user_id: meta.uploaderUserId ?? null,
    uploader_name: meta.uploaderName ?? '',
    uploader_email: meta.uploaderEmail ?? '',
    uploader_phone: meta.uploaderPhone ?? '',
    uploader_company: meta.uploaderCompany ?? '',
    uploader_role: meta.uploaderRole ?? '',
    submitted_at: meta.submittedAt,
    storage_provider: supabaseRef ? 'supabase' : 'local_server',
    supabase_bucket: supabaseRef?.bucket ?? null,
    supabase_path: supabaseRef?.path ?? null,
    updated_at: new Date().toISOString(),
  };

  const { data: upserted, error: upsertError } = await client
    .from('pdf_archives')
    .upsert(baseRow, { onConflict: 'source,ref_id,file_index' })
    .select('id, attempts')
    .single();
  if (upsertError || !upserted) throw new Error('pdf_archive_upsert_failed');
  const nextAttempts = Number(upserted.attempts ?? existing?.attempts ?? 0) + 1;

  // 内容哈希去重：同一份原件已有归档时直接复用 external_file_id，仍保留当前提交人的独立追溯记录
  const { data: duplicate } = await client
    .from('pdf_archives')
    .select('external_file_id, external_path')
    .eq('sha256', meta.sha256)
    .eq('archive_status', 'archived')
    .not('external_file_id', 'is', null)
    .limit(1)
    .maybeSingle();

  if (duplicate?.external_file_id) {
    const archivedAt = new Date().toISOString();
    await client.from('pdf_archives').update({
      storage_provider: 'gdrive',
      external_file_id: duplicate.external_file_id,
      external_path: duplicate.external_path,
      archive_status: 'archived',
      archived_at: archivedAt,
      attempts: nextAttempts,
      last_error: null,
      updated_at: archivedAt,
    }).eq('id', upserted.id);
    return {
      id: upserted.id,
      archived: true,
      deduplicated: true,
      status: 'archived',
      externalFileId: duplicate.external_file_id,
      externalPath: duplicate.external_path,
    };
  }

  const gdrive = readGDriveConfig((name) => Deno.env.get(name));
  if (!gdrive) {
    await client.from('pdf_archives').update({
      archive_status: 'pending',
      last_error: 'Google Drive credentials not configured',
      updated_at: new Date().toISOString(),
    }).eq('id', upserted.id);
    return { id: upserted.id, archived: false, deduplicated: false, status: 'pending' };
  }

  try {
    const uploaded = await uploadOriginalToGDrive(
      fetch,
      gdrive,
      { ...meta, mimeType, sizeBytes: bytes.length },
      bytes,
      precomputedTarget,
    );
    const archivedAt = new Date().toISOString();
    await client.from('pdf_archives').update({
      storage_provider: 'gdrive',
      external_file_id: uploaded.fileId,
      external_path: uploaded.externalPath,
      archive_status: 'archived',
      archived_at: archivedAt,
      attempts: nextAttempts,
      last_error: null,
      updated_at: archivedAt,
    }).eq('id', upserted.id);
    return {
      id: upserted.id,
      archived: true,
      deduplicated: false,
      status: 'archived',
      externalFileId: uploaded.fileId,
      externalPath: uploaded.externalPath,
    };
  } catch (error) {
    const safeError = sanitizeArchiveError(error);
    await client.from('pdf_archives').update({
      archive_status: 'failed',
      attempts: nextAttempts,
      last_error: safeError,
      updated_at: new Date().toISOString(),
    }).eq('id', upserted.id);
    throw new Error(safeError, { cause: error });
  }
}

async function handleUpload(request: Request) {
  const form = await request.formData().catch(() => null);
  if (!form) return respond({ error: '无效的归档上传表单。' }, 400);
  const rawMetadata = form.get('metadata');
  const file = form.get('file');
  if (typeof rawMetadata !== 'string' || !(file instanceof File)) {
    return respond({ error: '缺少归档元数据或原件文件。' }, 400);
  }
  let parsedJson: unknown;
  try {
    parsedJson = JSON.parse(rawMetadata);
  } catch {
    return respond({ error: '归档元数据不是合法 JSON。' }, 400);
  }
  const meta = parseMetadata(parsedJson);
  if (!meta) return respond({ error: '归档元数据校验失败。' }, 400);
  if (file.size < 1 || file.size > PDF_ARCHIVE_MAX_BYTES || file.size !== meta.sizeBytes) {
    return respond({ error: '原件大小与元数据不符或超过 20 MiB 上限。' }, 413);
  }
  const bytes = new Uint8Array(await file.arrayBuffer());
  if (!hasOriginalFileSignature(meta.originalName, bytes)) return respond({ error: '文件内容与扩展名不符或格式不支持。' }, 400);
  if ((await sha256Hex(bytes)) !== meta.sha256) return respond({ error: '原件 SHA-256 校验不一致。' }, 400);
  const fmt = detectArchiveFormat(meta.originalName);
  if (fmt && (fmt.ext === '.jpg' || fmt.ext === '.png')) {
    const detectedMime = detectImageMimeFromBytes(bytes);
    if (detectedMime) meta.mimeType = detectedMime;
  }
  const result = await archiveBinary(meta, bytes);
  return respond(result, result.archived ? 200 : 202);
}

async function mirrorQuoteRequestById(requestId: string) {
  const { data: row, error } = await client
    .from('quote_requests')
    .select('id, receipt, payload, submitted_at')
    .eq('id', requestId)
    .not('submitted_at', 'is', null)
    .maybeSingle();
  if (error || !row) return { processed: 0, results: [] };
  const payload = row.payload as QuoteRequestInput;
  const gdrive = readGDriveConfig((name) => Deno.env.get(name));
  let precomputedTarget: GDriveUploadTarget | undefined;
  const results = [];
  for (let index = 0; index < payload.files.length; index += 1) {
    const file = payload.files[index];
    const fmt = detectArchiveFormat(file.name);
    if (!fmt) continue;
    const storagePath = quoteFilePath(row.id, index);
    const { data: blob, error: downloadError } = await client.storage.from(QUOTE_REQUEST_BUCKET).download(storagePath);
    if (downloadError || !blob) {
      const { data: current } = await client
        .from('pdf_archives')
        .select('id, attempts')
        .eq('source', 'quote_request')
        .eq('ref_id', row.id)
        .eq('file_index', index)
        .maybeSingle();
      if (current?.id) {
        await client.from('pdf_archives').update({
          archive_status: 'failed',
          attempts: Number(current.attempts ?? 0) + 1,
          last_error: 'quote_storage_download_failed',
          updated_at: new Date().toISOString(),
        }).eq('id', current.id);
      }
      throw new Error('quote_storage_download_failed');
    }
    const bytes = new Uint8Array(await blob.arrayBuffer());
    if (gdrive && !precomputedTarget) {
      precomputedTarget = await prepareGDriveUploadTarget(fetch, gdrive, row.submitted_at);
    }
    const meta: PdfArchiveMetadata = {
      source: 'quote_request',
      refId: row.id,
      refCode: row.receipt,
      fileIndex: index,
      originalName: file.name,
      mimeType: fmt.mimeType,
      sha256: file.sha256,
      sizeBytes: file.size,
      uploaderName: payload.name,
      uploaderEmail: payload.email,
      uploaderPhone: payload.phone,
      uploaderCompany: payload.company,
      uploaderRole: 'visitor',
      submittedAt: row.submitted_at,
    };
    results.push(await archiveBinary(meta, bytes, { bucket: QUOTE_REQUEST_BUCKET, path: storagePath }, precomputedTarget));
  }
  return { processed: results.length, results };
}

async function handleMirrorQuote(request: Request) {
  const body = await request.json().catch(() => null) as { id?: unknown } | null;
  if (!body || typeof body.id !== 'string' || !UUID_PATTERN.test(body.id)) {
    return respond({ error: '询价单 ID 无效。' }, 400);
  }
  return respond(await mirrorQuoteRequestById(body.id));
}

async function handleBackfill(request: Request) {
  const body = await request.json().catch(() => ({})) as { limit?: unknown };
  const limit = Number.isInteger(body.limit) ? Math.max(1, Math.min(25, Number(body.limit))) : 10;
  const { data: pending, error } = await client
    .from('pdf_archives')
    .select('ref_id')
    .eq('source', 'quote_request')
    .in('archive_status', ['pending', 'failed'])
    .lt('attempts', MAX_ARCHIVE_ATTEMPTS)
    .order('attempts', { ascending: true })
    .order('submitted_at', { ascending: true })
    .limit(limit);
  if (error) throw new Error('pdf_archive_backfill_lookup_failed');
  const uniqueIds = Array.from(new Set((pending ?? []).map((row) => row.ref_id as string)));
  const summary = [];
  for (const id of uniqueIds) {
    try {
      summary.push({ id, ...(await mirrorQuoteRequestById(id)) });
    } catch (err) {
      summary.push({ id, error: sanitizeArchiveError(err) });
    }
  }
  return respond({ processedRequests: summary.length, summary });
}

async function handleDownload(request: Request) {
  const authorization = request.headers.get('Authorization') ?? '';
  if (!authorization.startsWith('Bearer ') || !authorization.slice(7).trim()) {
    return respond({ error: '请先登录后再下载原件。' }, 401);
  }
  const userClient = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY') ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY')!, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData?.user) return respond({ error: '登录已失效，请重新登录。' }, 401);
  const { data: blocked } = await userClient.rpc('password_change_required');
  if (blocked === true) return respond({ error: '请先修改初始密码。' }, 403);
  const { data: canHandle } = await userClient.rpc('can_handle_quote_requests');

  const body = await request.json().catch(() => null) as { id?: unknown } | null;
  if (!body || typeof body.id !== 'string' || !UUID_PATTERN.test(body.id)) {
    return respond({ error: '归档记录 ID 无效。' }, 400);
  }
  const { data: row, error } = await client
    .from('pdf_archives')
    .select('id, original_name, mime_type, uploader_user_id, external_file_id, supabase_bucket, supabase_path')
    .eq('id', body.id)
    .maybeSingle();
  if (error || !row) return respond({ error: '未找到该原件归档记录。' }, 404);
  if (canHandle !== true && row.uploader_user_id !== userData.user.id) {
    return respond({ error: '没有权限下载该原件。' }, 403);
  }

  let bytes: Uint8Array | null = null;
  if (row.external_file_id) {
    const gdrive = readGDriveConfig((name) => Deno.env.get(name));
    if (!gdrive) return respond({ error: 'Google Drive 凭据尚未配置。' }, 503);
    bytes = await downloadPdfFromGDrive(fetch, gdrive, row.external_file_id);
  } else if (row.supabase_bucket && row.supabase_path) {
    const { data: blob } = await client.storage.from(row.supabase_bucket).download(row.supabase_path);
    if (blob) bytes = new Uint8Array(await blob.arrayBuffer());
  }
  if (!bytes) return respond({ error: '原件文件不存在或尚未完成归档。' }, 404);
  const safeName = sanitizeArchiveFileName(row.original_name);
  const fmt = detectArchiveFormat(safeName);
  const mimeType = (typeof row.mime_type === 'string' && row.mime_type.trim()) || fmt?.mimeType || 'application/octet-stream';
  const fallbackExt = fmt?.ext ?? '.bin';
  return new Response(new Uint8Array(bytes), {
    status: 200,
    headers: {
      ...cors,
      'Cache-Control': 'no-store',
      'Content-Type': mimeType,
      'Content-Disposition': `attachment; filename="archive${fallbackExt}"; filename*=UTF-8''${encodeURIComponent(safeName)}`,
    },
  });
}

async function handleFetch(request: Request) {
  const body = await request.json().catch(() => null) as {
    source?: unknown;
    refId?: unknown;
    fileIndex?: unknown;
    externalFileId?: unknown;
  } | null;
  if (!body || typeof body !== 'object') {
    return respond({ error: '无效的原件拉取请求。' }, 400);
  }
  const source = typeof body.source === 'string' && PDF_ARCHIVE_SOURCES.includes(body.source as PdfArchiveSource)
    ? (body.source as PdfArchiveSource)
    : null;
  const rawRefId = typeof body.refId === 'string' ? body.refId.trim() : '';
  const fileIndex = Number.isInteger(body.fileIndex) && Number(body.fileIndex) >= 0 ? Number(body.fileIndex) : -1;
  const externalFileId = cleanText(body.externalFileId, 256);
  if (!source || !rawRefId || rawRefId.length > 128 || fileIndex < 0) {
    return respond({ error: '原件拉取参数无效。' }, 400);
  }
  const { data: row, error } = await client
    .from('pdf_archives')
    .select('original_name, mime_type, external_file_id')
    .eq('source', source)
    .eq('ref_id', rawRefId)
    .eq('file_index', fileIndex)
    .maybeSingle();
  if (error || !row || !row.external_file_id) {
    return respond({ error: '未找到已归档的远端原件。' }, 404);
  }
  if (externalFileId && externalFileId !== row.external_file_id) {
    return respond({ error: '未找到已归档的远端原件。' }, 404);
  }
  const gdrive = readGDriveConfig((name) => Deno.env.get(name));
  if (!gdrive) {
    return respond({ error: 'Google Drive 凭据尚未配置。' }, 503);
  }
  const bytes = await downloadPdfFromGDrive(fetch, gdrive, row.external_file_id);
  const fmt = detectArchiveFormat(row.original_name);
  const mimeType = (typeof row.mime_type === 'string' && row.mime_type.trim()) || fmt?.mimeType || 'application/octet-stream';
  return new Response(new Uint8Array(bytes), {
    status: 200,
    headers: {
      ...cors,
      'Cache-Control': 'no-store',
      'Content-Type': mimeType,
    },
  });
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (request.method !== 'POST') return respond({ error: 'Method not allowed' }, 405);
  const action = new URL(request.url).pathname.split('/').at(-1);
  try {
    if (action === 'download') return await handleDownload(request);
    if (!hasSecret(request, 'x-pdf-archive-secret', 'PDF_ARCHIVE_SECRET')) {
      return respond({ error: 'Forbidden' }, 403);
    }
    switch (action) {
      case 'upload': return await handleUpload(request);
      case 'fetch': return await handleFetch(request);
      case 'mirror-quote': return await handleMirrorQuote(request);
      case 'backfill': return await handleBackfill(request);
      default: return respond({ error: 'Not found' }, 404);
    }
  } catch (error) {
    console.error('PDF archive operation failed:', sanitizeArchiveError(error));
    return respond({ error: '原件归档服务暂时不可用。' }, 502);
  }
});
