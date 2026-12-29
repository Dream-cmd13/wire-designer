"""Content-addressed original drawing retention and optional async Edge Function archival."""
from __future__ import annotations

import hashlib
import json
import os
import re
import tempfile
from dataclasses import dataclass
from pathlib import Path

import httpx

ARCHIVE_TIMEOUT_SECONDS = 30.0
MAX_ARCHIVE_ATTEMPTS = 5
SHA256_RE = re.compile(r'^[0-9a-f]{64}$')
ORIGINAL_FORMATS: dict[str, tuple[str, str]] = {
    '.pdf': ('.pdf', 'application/pdf'),
    '.jpg': ('.jpg', 'image/jpeg'),
    '.jpeg': ('.jpg', 'image/jpeg'),
    '.png': ('.png', 'image/png'),
    '.dwg': ('.dwg', 'application/acad'),
    '.dxf': ('.dxf', 'application/dxf'),
}
CANONICAL_EXTS = {ext for ext, _ in ORIGINAL_FORMATS.values()}
PDF_SIGNATURE_RE = re.compile(rb'%PDF-\d\.\d')


@dataclass(frozen=True)
class CapturedOriginal:
    file_index: int
    original_name: str
    ext: str
    mime_type: str
    sha256: str
    size_bytes: int
    data: bytes


CapturedPdf = CapturedOriginal


def detect_original_format(filename: str | None) -> tuple[str, str] | None:
    if not isinstance(filename, str):
        return None
    stripped = filename.strip()
    if not stripped:
        return None
    _, ext = os.path.splitext(stripped)
    return ORIGINAL_FORMATS.get(ext.lower())


def detect_format_from_bytes(raw: bytes) -> tuple[str, str] | None:
    if raw[:8] == b'\x89PNG\r\n\x1a\n':
        return ('.png', 'image/png')
    if raw[:3] == b'\xff\xd8\xff':
        return ('.jpg', 'image/jpeg')
    if PDF_SIGNATURE_RE.search(raw[:1024]):
        return ('.pdf', 'application/pdf')
    return None


def is_pdf_name(filename: str | None) -> bool:
    return isinstance(filename, str) and filename.strip().lower().endswith('.pdf')


def safe_original_name(filename: str | None) -> str:
    base = (filename or 'drawing.pdf').replace('\\', '/').split('/')[-1]
    cleaned = ''.join('_' if ord(ch) < 32 or ord(ch) == 127 or ch in '<>:"/\\|?*' else ch for ch in base).strip()
    if not cleaned:
        return 'drawing.pdf'
    stem, ext = os.path.splitext(cleaned)
    if ext.lower() in ORIGINAL_FORMATS:
        if len(cleaned) <= 240:
            return cleaned
        max_stem = max(1, 240 - len(ext))
        return f'{stem[:max_stem]}{ext}'
    return f'{cleaned[:236]}.pdf'


def capture_originals(files) -> list[CapturedOriginal]:
    """Read uploaded drawing bytes for retention and rewind every stream so rendering is unaffected."""
    captured: list[CapturedOriginal] = []
    for index, upload in enumerate(files):
        name = getattr(upload, 'filename', None)
        fmt = detect_original_format(name)
        if fmt is None:
            continue
        canonical_ext, mime_type = fmt
        stream = upload.stream
        position = stream.tell()
        stream.seek(0)
        raw = stream.read()
        stream.seek(position)
        if not raw:
            continue
        if canonical_ext in ('.jpg', '.png'):
            detected = detect_format_from_bytes(raw)
            if detected in (('.png', 'image/png'), ('.jpg', 'image/jpeg')):
                canonical_ext, mime_type = detected
        captured.append(CapturedOriginal(
            file_index=index,
            original_name=safe_original_name(name),
            ext=canonical_ext,
            mime_type=mime_type,
            sha256=hashlib.sha256(raw).hexdigest(),
            size_bytes=len(raw),
            data=raw,
        ))
    return captured


capture_pdf_originals = capture_originals


def persist_original_file(originals_dir: Path, captured: CapturedOriginal) -> str:
    """Persist original bytes atomically under <sha256><ext> so duplicate uploads consume disk only once."""
    if not SHA256_RE.match(captured.sha256):
        raise ValueError('Invalid original SHA-256 digest')
    if captured.ext not in CANONICAL_EXTS:
        raise ValueError('Unsupported original file extension')
    filename = f'{captured.sha256}{captured.ext}'
    target = originals_dir / filename
    if target.is_file() and target.stat().st_size == captured.size_bytes:
        return filename
    originals_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, temp_name = tempfile.mkstemp(prefix='.orig_', suffix='.tmp', dir=originals_dir)
    temp_path = Path(temp_name)
    try:
        with os.fdopen(fd, 'wb') as handle:
            handle.write(captured.data)
            handle.flush()
        os.replace(temp_path, target)
    except BaseException:
        temp_path.unlink(missing_ok=True)
        raise
    return filename


def remote_archive_config() -> tuple[str, str] | None:
    secret = os.getenv('PDF_ARCHIVE_SECRET', '').strip()
    if not secret:
        return None
    explicit = os.getenv('PDF_ARCHIVE_ENDPOINT', '').strip()
    if explicit:
        return explicit, secret
    supabase_url = os.getenv('SUPABASE_URL', '').strip().rstrip('/')
    if not supabase_url:
        return None
    return f'{supabase_url}/functions/v1/pdf-archive/upload', secret


def sanitize_error(error: object) -> str:
    text = str(error) if error is not None else 'archive_error'
    text = re.sub(r'ya29\.[A-Za-z0-9._-]+', '[redacted]', text)
    text = re.sub(r'Bearer\s+\S+', 'Bearer [redacted]', text, flags=re.IGNORECASE)
    return text[:240]


def remote_fetch_endpoint(upload_endpoint: str) -> str:
    stripped = upload_endpoint.rstrip('/')
    if stripped.endswith('/upload'):
        return f'{stripped[:-len("/upload")]}/fetch'
    return f'{stripped}/fetch'


def download_archive_from_bridge(upload_endpoint: str, secret: str, row: dict) -> bytes:
    """Download one archived original from the overseas Supabase pdf-archive/fetch Edge Function."""
    payload: dict[str, object] = {
        'source': row['source'],
        'refId': row['job_id'],
        'fileIndex': row['file_index'],
    }
    remote_file_id = row.get('remote_file_id')
    if isinstance(remote_file_id, str) and remote_file_id.strip():
        payload['externalFileId'] = remote_file_id.strip()
    with httpx.Client(timeout=ARCHIVE_TIMEOUT_SECONDS) as client:
        response = client.post(
            remote_fetch_endpoint(upload_endpoint),
            headers={'x-pdf-archive-secret': secret},
            json=payload,
        )
    if response.status_code != 200:
        raise RuntimeError(f'pdf_archive_fetch_http_{response.status_code}')
    raw = response.content
    if not raw:
        raise RuntimeError('pdf_archive_fetch_empty')
    return raw


def upload_archive_to_bridge(endpoint: str, secret: str, row: dict, file_path: Path) -> dict:
    """Upload one retained local original to the overseas Supabase pdf-archive Edge Function."""
    mime_type = row.get('mime_type') or 'application/pdf'
    metadata = {
        'source': row['source'],
        'refId': row['job_id'],
        'refCode': row['ref_code'] or row['job_id'][:8],
        'projectId': row['project_id'],
        'fileIndex': row['file_index'],
        'originalName': row['original_name'],
        'mimeType': mime_type,
        'sha256': row['sha256'],
        'sizeBytes': row['size_bytes'],
        'uploaderUserId': row['uploader_user_id'],
        'uploaderName': row['uploader_name'],
        'uploaderEmail': row['uploader_email'],
        'uploaderRole': row['uploader_role'],
        'submittedAt': row['submitted_at'],
    }
    raw = file_path.read_bytes()
    with httpx.Client(timeout=ARCHIVE_TIMEOUT_SECONDS) as client:
        response = client.post(
            endpoint,
            headers={'x-pdf-archive-secret': secret},
            data={'metadata': json.dumps(metadata, ensure_ascii=False)},
            files={'file': (row['original_name'], raw, mime_type)},
        )
    if response.status_code not in (200, 202):
        raise RuntimeError(f'pdf_archive_bridge_http_{response.status_code}')
    data = response.json()
    return data if isinstance(data, dict) else {}
