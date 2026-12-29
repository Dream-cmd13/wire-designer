"""Process-local workers and durable AI quote job history."""
import io
import json
import logging
import os
import re
import shutil
import sqlite3
import tempfile
import sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing, contextmanager
from dataclasses import replace
from datetime import datetime, timezone
from decimal import Decimal
from pathlib import Path
from typing import Literal
from threading import Condition, Event, Lock, local
from uuid import uuid4

from pydantic import Field, ValidationError

from . import diag, observability as obs
from . import bom_extract, bom_cache, pipeline, web_search, bom_rules, pdf_extract, material_identity, pdf_archive

logger = logging.getLogger(__name__)
render_lock = Lock()
_fail_probe = local()
ACTIVE = ('queued', 'running')
PROJECT_STAGGER_SECONDS = 0.35
RESTART_ERROR = '服务重启导致任务中断，请重新提交。'
FAILURE_ERROR = '报价生成或校验失败，请联系管理员检查服务。'
BOM_FAILURE_ERROR = 'BOM 解析或校验失败，请联系管理员检查服务。'


def now():
    return datetime.now(timezone.utc).isoformat(timespec='milliseconds')


def configured_int(name, default, maximum=None):
    try:
        value = int(os.getenv(name, str(default)))
    except ValueError:
        value = default
    return max(1, value if maximum is None else min(maximum, value))


def data_directory():
    if explicit := os.getenv('AI_QUOTE_DATA_DIR'):
        return Path(explicit)
    preferred = os.getenv('STATE_DIRECTORY')
    # systemd can supply a colon-separated list of state directories.
    if preferred and os.name != 'nt':
        preferred = preferred.split(':', 1)[0]
    return Path(preferred) if preferred else Path(__file__).resolve().parent / '.data'


def read_usage_ledger(row):
    raw = row['usage_json']
    ledger = obs.safe(lambda: json.loads(raw)) if raw else None
    if isinstance(ledger, dict):
        return {key: ledger[key] for key in ('timings_ms', *obs.LEDGERS, 'usage_partial')
                if key in ledger and obs.valid('', key, ledger[key])}
    return {}


def build_run_metrics(row, pricing):
    ledger = read_usage_ledger(row)
    wall = ledger.get('timings_ms', {}).get('total')
    if wall is None and row['started_at'] and row['finished_at']:
        wall = obs.safe(lambda: max(0, round((datetime.fromisoformat(row['finished_at']) -
                                              datetime.fromisoformat(row['started_at'])).total_seconds() * 1000)))
    usage = ledger.get('usage')
    if wall is None and not usage:
        return None
    channels = {name: ledger[name + '_usage'] for name in sorted(obs.CHANNELS) if name + '_usage' in ledger}
    partial = bool(ledger.get('usage_partial') or usage and (
        usage.get('missing_usage_attempts') or any(
            usage.get(k, 0) != sum(c.get(k, 0) for c in channels.values()) for k in obs.TOKEN_KEYS)))
    cost = diag.estimate_usage_cost(pricing, dict(by_channel=channels, usage_partial=partial)) if usage else None
    return dict(wallMs=wall, usage=usage, byChannel=channels, usagePartial=partial, estimatedCost=cost)


def normalize_external_project_no(value, *, allow_blank=True):
    if value is None:
        return None
    if not isinstance(value, str):
        raise pipeline.QuoteError('外部项目编号必须为文本。', 400)
    cleaned = value.strip()
    if not cleaned:
        if allow_blank:
            return None
        raise pipeline.QuoteError('筛选外部项目编号不能为空。', 400)
    if len(cleaned) > 100 or re.search(r'[\x00-\x1f\x7f]', cleaned):
        raise pipeline.QuoteError('外部项目编号长度不能超过 100 个字符且不能包含控制字符。', 400)
    return cleaned


def serialize(row, detail=False):
    fields = {
        'id': 'id', 'title': 'title', 'pageCount': 'page_count', 'quantity': 'quantity',
        'mode': 'mode', 'modelKey': 'model_key', 'modelLabel': 'model_label',
        'analysisDepth': 'analysis_depth', 'criticModelKey': 'critic_model_key',
        'criticModelLabel': 'critic_model_label', 'reasoningEffort': 'reasoning_effort', 'status': 'status', 'stage': 'stage',
        'createdAt': 'created_at', 'startedAt': 'started_at', 'finishedAt': 'finished_at',
        'updatedAt': 'updated_at', 'revisionCount': 'revision_count', 'failedStage': 'failed_stage',
        'externalProjectNo': 'external_project_no',
    }
    result = {key: row[column] for key, column in fields.items()}
    if row['job_kind'] == 'bom':
        result.pop('mode')
        if not row['critic_model_label']:
            result['criticModelKey'] = None
        if row['project_id'] is None:
            result.pop('quantity')
    result['fileNames'] = json.loads(row['file_names_json'])
    if detail:
        result.update(notes=row['notes'], error=row['error'],
                      result=json.loads(row['result_json']) if row['result_json'] else None)
    return bom_extract.pure(result) if row['job_kind'] == 'bom' else result


FINISHING_NAMES = tuple(pipeline.BASELINE['finishingByLengthMm']['1000'])
STANDARD_NAMES = (*pipeline.BASELINE['standardProcesses'], *FINISHING_NAMES)


class ExtendedRate(pipeline.RevisionFields):
    name: str = Field(min_length=1, max_length=60)
    unit: str = Field(min_length=1, max_length=16)
    rate: float = Field(ge=0, le=10000)
    note: str = Field(default='', max_length=200)


class ExtendedRates(pipeline.Fields):
    rates: list[ExtendedRate] = Field(max_length=100)


PROJECT_FIELDS = {
    'quantityMode': 'quantity_mode', 'setQuantity': 'set_quantity', 'modelKey': 'model_key',
    'modelLabel': 'model_label', 'reasoningEffort': 'reasoning_effort', 'analysisDepth': 'analysis_depth',
    'criticModelKey': 'critic_model_key', 'criticModelLabel': 'critic_model_label',
    'itemCount': 'item_count', 'completedCount': 'completed_count', 'failedCount': 'failed_count',
    'revisionCount': 'revision_count', 'createdAt': 'created_at', 'startedAt': 'started_at',
    'finishedAt': 'finished_at', 'updatedAt': 'updated_at',
    'externalProjectNo': 'external_project_no',
}
PROJECT_NOT_FOUND = '未找到该报价项目或子图。'
BOM_PROJECT_NOT_FOUND = '未找到该 BOM 项目或子图。'


def json_data(value):
    return json.dumps(value, ensure_ascii=False, default=decimal_json)


def decimal_json(value):
    if isinstance(value, Decimal):
        return str(value)
    raise TypeError(f'Unsupported JSON type: {type(value).__name__}')


def project_item(row):
    item = {**serialize(row, detail=True), 'projectId': row['project_id'],
            'partNo': row['part_no'], 'itemKey': f"P{row['item_order']:02}", 'itemOrder': row['item_order'],
            'qtyPerSet': row['qty_per_set'], 'included': bool(row['included'])}
    if row['job_kind'] == 'bom':
        item['clientItemId'] = row['client_item_id']
    return bom_extract.pure(item) if row['job_kind'] == 'bom' else item


class ProjectDemand(pipeline.RevisionFields):
    name: str = Field(min_length=1, max_length=160)
    quantityMode: Literal['set', 'independent'] = 'set'
    setQuantity: int = Field(default=100, strict=True, ge=1, le=1000000)
    notes: str = Field(default='', max_length=2000)
    reasoningEffort: str = pipeline.DEFAULT_REASONING_EFFORT


class ProjectOptions(ProjectDemand):
    analysisDepth: Literal['deep', 'fast'] = 'deep'
    mode: Literal['estimate', 'bom'] = 'estimate'
    modelKey: Literal['gemini', 'gpt'] = 'gemini'
    criticModelKey: Literal['same', 'gemini', 'gpt'] = 'same'


class BomProjectOptions(ProjectDemand):
    analysisDepth: bom_extract.AnalysisDepth = 'smart'
    modelKey: bom_extract.ModelKey = 'auto'
    criticModelKey: bom_extract.CriticModelKey = 'auto'
    externalProjectNo: str | None = None


class ProjectPrice(pipeline.RevisionFields):
    materialKey: str = Field(min_length=1, max_length=1200)
    unitPrice: float | None = Field(default=None, ge=0, le=1000000)
    customerSupplied: bool | None = None
    note: str | None = Field(default=None, max_length=800)


class ItemSettings(pipeline.RevisionFields):
    jobId: str
    qtyPerSet: int | None = Field(default=None, strict=True, ge=1, le=1000000)
    quantity: int | None = Field(default=None, strict=True, ge=1, le=1000000)
    included: bool | None = Field(default=None, strict=True)


class ProjectRevision(pipeline.RevisionFields):
    expectedRevision: int = Field(strict=True, ge=0)
    setQuantity: int | None = Field(default=None, strict=True, ge=1, le=1000000)
    quantityMode: Literal['set', 'independent'] | None = None
    updates: list[ProjectPrice] = Field(default_factory=list, max_length=3000)
    itemSettings: list[ItemSettings] = Field(default_factory=list, max_length=30)



def cleanup(kind, removed=0, missing=0, failed=0, error=None):
    obs.emit('cleanup_event', 'degraded' if failed else 'ok', kind=kind,
             attempted=removed+missing+failed, removed=removed, missing=missing, failed=failed,
             error=error, error_code='cleanup_failed' if failed else None)


def remove_tree(path, kind):
    errors = []

    def failed(_fn, _path, error):
        errors.append(error)

    shutil.rmtree(path, onexc=failed)
    if not errors:
        cleanup(kind, removed=1)
    elif len(errors) == 1 and isinstance(errors[0], FileNotFoundError):
        cleanup(kind, missing=1)
    else:
        cleanup(kind, failed=1, error=errors[0])


def begin_write(connection):
    start = obs.clock()
    try:
        connection.execute('BEGIN IMMEDIATE')
    except sqlite3.Error as error:
        obs.emit('storage_event', 'failed', op='begin', error=error, error_code=obs.sqlite_code(error),
                 begin_ms=obs.ms(start))
        obs.annotate(error, obs.sqlite_code(error))
        raise
    if obs.ms(start) >= 500:
        obs.emit('storage_event', 'degraded', op='begin', error_code='sqlite_busy', begin_ms=obs.ms(start))


@contextmanager
def measured_lock(lock):
    start = obs.clock()
    with lock:
        if obs.ms(start) >= 500:
            obs.emit('storage_event', 'degraded', op='begin', error_code='sqlite_busy', lock_wait_ms=obs.ms(start))
        yield


def quota(scope, active, reserved, limit, op):
    obs.emit('quota_rejected', 'rejected', scope=scope, active=active, reserved=reserved, limit=limit,
             error_code=obs.mark('quota_' + scope), op=op)



class JobStore:
    def __init__(self, directory=None):
        self.job_locks = [Lock() for _ in range(64)]
        self.directory = Path(directory) if directory is not None else data_directory()
        self.work = obs.Work()
        self.sink = self.salt = None
        self.mode = ('explicit' if directory is not None else 'env' if os.getenv('AI_QUOTE_DATA_DIR')
                     else 'systemd' if os.getenv('STATE_DIRECTORY') else 'default')
        self.recovery = {}
        for attempt in range(2):
            self.sink = obs.acquire(self.directory, directory is not None)
            try:
                with obs.bind_context(obs.Context(self.sink, entry='system')):
                    self.initialize()
                break
            except BaseException as error:
                code = getattr(error, 'sqlite_errorcode', 0) & 0xff
                write_errors = (sqlite3.SQLITE_READONLY, sqlite3.SQLITE_CANTOPEN, sqlite3.SQLITE_PERM,
                                sqlite3.SQLITE_FULL, sqlite3.SQLITE_IOERR)
                fallback = (not attempt and directory is None and
                            (isinstance(error, OSError) or isinstance(error, sqlite3.OperationalError) and code in write_errors))
                reason = 'storage_fallback' if fallback else 'storage_init'
                obs.warn(reason)
                obs.emit('storage_event', 'failed', context=obs.Context(self.sink), op='open',
                         error_code=reason, error=error, storage_mode=self.mode)
                obs.release(self.sink)
                if not fallback:
                    raise
                logger.warning('AI quote state directory is unavailable; using temporary storage')
                self.mode = 'temp_fallback'
                self.directory = Path(tempfile.gettempdir()) / 'wire-harness-ai-quote'
        if self.sink is None or self.sink.directory is None:
            obs.release(self.sink)
            self.sink = obs.acquire(self.directory, directory is not None)
        self.salt = obs.safe(lambda: self.sink.salt(self.directory))

        self.worker_count = configured_int('AI_QUOTE_MAX_CONCURRENT_JOBS', 4, 8)
        self.project_concurrency = configured_int('AI_QUOTE_PROJECT_MAX_CONCURRENCY', 2, 16)
        self.user_limit = configured_int('AI_QUOTE_MAX_USER_ACTIVE_JOBS', 2)
        self.active_limit = configured_int('AI_QUOTE_MAX_ACTIVE_JOBS', 8)
        self.internal_active_limit = configured_int('AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS', 4)
        self.executor = ThreadPoolExecutor(max_workers=self.worker_count, thread_name_prefix='ai-quote')
        self.archive_executor = ThreadPoolExecutor(max_workers=1, thread_name_prefix='pdf-archive')
        self.admission_lock = Lock()
        self.futures_changed = Condition()
        self.reserved = Counter()
        self.internal_reserved = 0
        self.futures = {}
        self.cancel_events = {}
        obs.emit('service_init', context=obs.Context(self.sink, entry='system'), storage_mode=self.mode,
                 worker_count=self.worker_count, project_concurrency=self.project_concurrency,
                 inflight_limit=pipeline.UPSTREAM_LIMIT, user_limit=self.user_limit, global_limit=self.active_limit,
                 internal_limit=self.internal_active_limit, **self.recovery)
        obs.safe(self.requeue_pending_archives)

    @contextmanager
    def connection(self):
        start, op = obs.clock(), 'open'
        try:
            with closing(sqlite3.connect(self.directory / 'jobs.db', timeout=30)) as connection:
                connection.row_factory = sqlite3.Row
                op = 'read'
                with connection:
                    try:
                        yield connection
                    except BaseException:
                        if connection.in_transaction:
                            op = 'write'
                        raise
                    else:
                        op = 'commit' if connection.in_transaction else 'read'
                finished_op, op = op, 'close'
        except BaseException as error:
            if isinstance(error, sqlite3.Error) or op in ('open', 'commit', 'close'):
                code = obs.sqlite_code(error)
                if not obs.code_of(error, None):
                    obs.emit('storage_event', 'failed', error=error, error_code=code, op=op,
                             transaction_ms=obs.ms(start))
                    obs.annotate(error, code)
                if op == 'commit':
                    obs.emit('state_unknown', 'unknown', error_code=code, scope=self.scope())
            elif op == 'write' and obs.ms(start) >= 500:
                obs.emit('storage_event', op='rollback', transaction_ms=obs.ms(start))
            raise
        else:
            if obs.ms(start) >= 500:
                obs.emit('storage_event', op=finished_op, transaction_ms=obs.ms(start))

    @staticmethod
    def scope():
        ctx = obs.capture_context()
        return 'item' if ctx.project_id and ctx.job_id else 'project' if ctx.project_id else 'single'

    def schedule(self, user, kind, row, selected=None):
        project = selected is not None
        ctx = obs.capture_context()
        snapshot = obs.Context(self.sink, work=self.work, request_id=ctx.request_id or obs.new_id(),
                               entry='internal' if user.startswith('internal:') else 'login',
                               actor=obs.safe(lambda: obs.actor(self.salt, user)), stage='queued', job_kind=kind,
                               job_id=None if project else row['id'], project_id=row['id'] if project else None)
        obs.safe(lambda: self.work.queue(snapshot, 'project' if project else 'single', row,
                                         len(selected) if project else None))
        for child in selected or ():
            obs.safe(lambda: self.work.queue(replace(snapshot, job_id=child['id']), 'item', child))
        return snapshot

    def worker(self, ctx, fn):
        def invoke(*args, **kw):
            obs.safe(lambda: self.work.started(ctx.job_id or ctx.project_id))
            return fn(*args, **kw)
        return obs.bound(ctx, invoke)

    def item_worker(self, fn, audit=False):
        ctx = obs.capture_context()
        def invoke(item):
            row = item[0] if audit else item
            child = replace(ctx, job_id=row['id'], stage='researching' if audit else 'queued')
            return self.worker(child, fn)(item)
        return invoke

    def map_queued(self, pool, items, fn, event):
        queued = [row for row in items if row['status'] == 'queued']
        worker = self.item_worker(fn)

        def invoke(idx, row):
            if 0 < idx < self.project_concurrency:
                event.wait(idx * PROJECT_STAGGER_SECONDS)
            pipeline.check_cancelled(event)
            return worker(row)

        return pool.map(invoke, range(len(queued)), queued)

    def terminal(self, key, status, *, project=False, **kwargs):
        def persist():
            ledger = self.work.finish(key, status, project=project, **kwargs)
            if ledger:
                table = 'ai_quote_projects' if project else 'ai_quote_jobs'
                with self.connection() as connection:
                    connection.execute(f'UPDATE {table} SET usage_json=? WHERE id=? AND status=? AND usage_json IS NULL',
                                       (json_data(ledger), key, status))
        obs.safe(persist)

    def backfill_usage(self):
        eligible = "usage_json IS NULL AND status NOT IN ('draft','queued','running')"
        tables = ('ai_quote_jobs', 'ai_quote_projects')
        with self.connection() as connection:
            targets = [{row[0] for row in connection.execute(f'SELECT id FROM {table} WHERE {eligible}')}
                       for table in tables]
        if not any(targets):
            return
        ledgers = diag.extract_historical_ledgers(self.directory, *targets)
        with self.connection() as connection:
            for table, rows in zip(tables, ledgers):
                connection.executemany(f'UPDATE {table} SET usage_json=? WHERE id=? AND {eligible}',
                                       ((json_data(value), key) for key, value in rows.items()))

    def initialize(self):
        self.workbooks = self.directory / 'workbooks'
        self.pending = self.directory / 'pending'
        self.pages = self.directory / 'pages'
        self.originals = self.directory / 'originals'
        self.directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.workbooks.mkdir(mode=0o700, exist_ok=True)
        self.pending.mkdir(mode=0o700, exist_ok=True)
        self.pages.mkdir(mode=0o700, exist_ok=True)
        self.originals.mkdir(mode=0o700, exist_ok=True)
        with tempfile.TemporaryFile(dir=self.workbooks):
            pass
        with self.connection() as connection:
            wal = connection.execute('PRAGMA journal_mode=WAL').fetchone()
            connection.execute("""
                CREATE TABLE IF NOT EXISTS ai_bom_result_cache (
                    user_id TEXT NOT NULL, cache_key TEXT NOT NULL, source_job_id TEXT NOT NULL,
                    created_at TEXT NOT NULL, last_hit_at TEXT NOT NULL, PRIMARY KEY (user_id, cache_key)
                )
            """)
            connection.execute("""
                CREATE TABLE IF NOT EXISTS ai_bom_revisions (
                    user_id TEXT NOT NULL, job_id TEXT NOT NULL, revision INTEGER NOT NULL,
                    previous_result_json TEXT NOT NULL, revised_at TEXT NOT NULL, PRIMARY KEY (user_id, job_id, revision)
                )
            """)
            connection.execute("""
                CREATE TABLE IF NOT EXISTS ai_quote_revisions (
                    user_id TEXT NOT NULL, job_id TEXT NOT NULL, revision INTEGER NOT NULL,
                    previous_result_json TEXT NOT NULL, revised_at TEXT NOT NULL, PRIMARY KEY (user_id, job_id, revision)
                )
            """)
            connection.execute("""
                CREATE TABLE IF NOT EXISTS ai_quote_jobs (
                    id TEXT PRIMARY KEY, user_id TEXT NOT NULL, title TEXT NOT NULL,
                    file_names_json TEXT NOT NULL, page_count INTEGER NOT NULL,
                    notes TEXT NOT NULL, quantity INTEGER NOT NULL, mode TEXT NOT NULL,
                    model_key TEXT NOT NULL, model_label TEXT NOT NULL, reasoning_effort TEXT NOT NULL,
                    status TEXT NOT NULL, stage TEXT NOT NULL, error TEXT, result_json TEXT,
                    workbook_name TEXT, created_at TEXT NOT NULL, started_at TEXT,
                    finished_at TEXT, updated_at TEXT NOT NULL
                )
            """)
            connection.execute("""
                CREATE INDEX IF NOT EXISTS idx_ai_quote_jobs_user_created
                ON ai_quote_jobs (user_id, created_at DESC)
            """)
            columns = {row['name'] for row in connection.execute('PRAGMA table_info(ai_quote_jobs)')}
            for name, definition in (
                ('analysis_depth', "TEXT NOT NULL DEFAULT 'deep'"),
                ('critic_model_key', "TEXT NOT NULL DEFAULT 'same'"), ('critic_model_label', 'TEXT'),
                ('settings_json', 'TEXT'), ('meta_json', 'TEXT'), ('revision_count', 'INTEGER NOT NULL DEFAULT 0'),
                ('failed_stage', 'TEXT'), ('project_id', 'TEXT'), ('part_no', 'TEXT'),
                ('item_order', 'INTEGER NOT NULL DEFAULT 0'), ('qty_per_set', 'INTEGER NOT NULL DEFAULT 1'),
                ('included', 'INTEGER NOT NULL DEFAULT 1'), ('client_item_id', 'TEXT'),
                ('job_kind', "TEXT NOT NULL DEFAULT 'quote'"),
                ('usage_json', 'TEXT'),
                ('external_project_no', 'TEXT'),
            ):
                if name not in columns:
                    connection.execute(f'ALTER TABLE ai_quote_jobs ADD COLUMN {name} {definition}')
            connection.execute("""
                CREATE TABLE IF NOT EXISTS ai_quote_projects (
                    id TEXT PRIMARY KEY, user_id TEXT NOT NULL, name TEXT NOT NULL,
                    quantity_mode TEXT NOT NULL, set_quantity INTEGER NOT NULL, notes TEXT NOT NULL,
                    mode TEXT NOT NULL, model_key TEXT NOT NULL, model_label TEXT NOT NULL,
                    reasoning_effort TEXT NOT NULL, analysis_depth TEXT NOT NULL, critic_model_key TEXT NOT NULL,
                    critic_model_label TEXT, status TEXT NOT NULL, stage TEXT NOT NULL,
                    item_count INTEGER NOT NULL DEFAULT 0, completed_count INTEGER NOT NULL DEFAULT 0,
                    failed_count INTEGER NOT NULL DEFAULT 0, error TEXT, summary_json TEXT, workbook_name TEXT,
                    settings_json TEXT, revision_count INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL, started_at TEXT, finished_at TEXT, updated_at TEXT NOT NULL
                )
            """)
            project_columns = {row['name'] for row in connection.execute('PRAGMA table_info(ai_quote_projects)')}
            if 'job_kind' not in project_columns:
                connection.execute("ALTER TABLE ai_quote_projects ADD COLUMN job_kind TEXT NOT NULL DEFAULT 'quote'")
            if 'usage_json' not in project_columns:
                connection.execute('ALTER TABLE ai_quote_projects ADD COLUMN usage_json TEXT')
            if 'external_project_no' not in project_columns:
                connection.execute('ALTER TABLE ai_quote_projects ADD COLUMN external_project_no TEXT')
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_quote_projects_user_created ON ai_quote_projects(user_id, created_at DESC)')
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_quote_jobs_project_order ON ai_quote_jobs(project_id, item_order)')
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_quote_jobs_external_no ON ai_quote_jobs(user_id, job_kind, external_project_no)')
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_quote_projects_external_no ON ai_quote_projects(user_id, job_kind, external_project_no)')
            connection.execute("""
                CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_quote_jobs_project_client_item
                ON ai_quote_jobs(project_id, client_item_id) WHERE project_id IS NOT NULL AND client_item_id IS NOT NULL
            """)
            connection.execute("""
                CREATE TABLE IF NOT EXISTS ai_quote_extended_rates (
                    name TEXT PRIMARY KEY, unit TEXT NOT NULL, rate REAL NOT NULL,
                    note TEXT NOT NULL DEFAULT '', is_custom INTEGER NOT NULL DEFAULT 0,
                    updated_at TEXT NOT NULL, updated_by TEXT
                )
            """)
            connection.execute("""
                CREATE TABLE IF NOT EXISTS ai_quote_pdf_archives (
                    id TEXT PRIMARY KEY, source TEXT NOT NULL, job_id TEXT NOT NULL,
                    project_id TEXT, ref_code TEXT NOT NULL DEFAULT '', file_index INTEGER NOT NULL,
                    original_name TEXT NOT NULL, mime_type TEXT NOT NULL DEFAULT 'application/pdf',
                    sha256 TEXT NOT NULL, size_bytes INTEGER NOT NULL,
                    local_path TEXT NOT NULL, uploader_user_id TEXT NOT NULL,
                    uploader_name TEXT NOT NULL DEFAULT '', uploader_email TEXT NOT NULL DEFAULT '',
                    uploader_role TEXT NOT NULL DEFAULT '', submitted_at TEXT NOT NULL,
                    archive_status TEXT NOT NULL DEFAULT 'pending',
                    remote_file_id TEXT, remote_path TEXT, archived_at TEXT,
                    attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT, updated_at TEXT NOT NULL,
                    UNIQUE (source, job_id, file_index)
                )
            """)
            archive_columns = {row['name'] for row in connection.execute('PRAGMA table_info(ai_quote_pdf_archives)')}
            if 'mime_type' not in archive_columns:
                connection.execute("ALTER TABLE ai_quote_pdf_archives ADD COLUMN mime_type TEXT NOT NULL DEFAULT 'application/pdf'")
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_pdf_archives_sha256 ON ai_quote_pdf_archives(sha256)')
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_pdf_archives_submitted ON ai_quote_pdf_archives(submitted_at DESC)')
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_pdf_archives_status ON ai_quote_pdf_archives(archive_status, attempts)')
            connection.execute('CREATE TABLE IF NOT EXISTS ai_quote_kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)')
            if connection.execute("""
                INSERT OR IGNORE INTO ai_quote_kv (key, value) VALUES ('extended_rates_seeded', '1')
            """).rowcount:
                self.write_rates(connection, pipeline.baseline_extended_rates().values(), None)
            timestamp = now()
            recovered = connection.execute("""
                UPDATE ai_quote_jobs SET status = 'failed', failed_stage = stage, stage = 'failed', error = ?,
                    finished_at = ?, updated_at = ? WHERE status IN ('queued', 'running')
                RETURNING id, user_id, project_id, job_kind, failed_stage
            """, (RESTART_ERROR, timestamp, timestamp)).fetchall()
            restarted_projects = connection.execute("""
                UPDATE ai_quote_projects SET
                    status = CASE WHEN EXISTS (SELECT 1 FROM ai_quote_jobs j WHERE j.project_id = ai_quote_projects.id
                                              AND j.job_kind = ai_quote_projects.job_kind AND j.status = 'completed')
                                  THEN 'partial_failed' ELSE 'failed' END,
                    stage = 'failed', error = CASE job_kind WHEN 'bom' THEN ? ELSE ? END, finished_at = ?, updated_at = ?,
                    completed_count = (SELECT COUNT(*) FROM ai_quote_jobs j WHERE j.project_id = ai_quote_projects.id
                                       AND j.job_kind = ai_quote_projects.job_kind AND j.status = 'completed'),
                    failed_count = (SELECT COUNT(*) FROM ai_quote_jobs j WHERE j.project_id = ai_quote_projects.id
                                    AND j.job_kind = ai_quote_projects.job_kind AND j.status = 'failed')
                WHERE status IN ('queued', 'running')
                RETURNING *
            """, ('BOM 项目因服务重启中断，可重试未完成子图。',
                  '项目因服务重启中断，可重试未完成子图或重新生成 Excel。', timestamp, timestamp)).fetchall()
            recovery_status = {p['id']: p['status'] for p in restarted_projects}
            for project in restarted_projects:
                if project['job_kind'] == 'bom':
                    summary = self.store_bom_summary(connection, project)
                    if summary['itemCount'] > 0 and summary['completedCount'] == summary['itemCount']:
                        connection.execute("""
                            UPDATE ai_quote_projects SET status='completed', stage='completed', error=NULL
                            WHERE id=? AND job_kind='bom'
                        """, (project['id'],))
                        recovery_status[project['id']] = 'completed'
            retained = {row[0] for row in connection.execute('SELECT id FROM ai_quote_jobs WHERE project_id IS NOT NULL')}
            project_revisions = {f"project-{row['id']}": row['revision_count'] for row in connection.execute(
                "SELECT id, revision_count FROM ai_quote_projects WHERE job_kind = 'quote'")}
            completed_pages = {row['id'] for row in connection.execute(
                "SELECT id FROM ai_quote_jobs WHERE status = 'completed' AND job_kind IN ('quote', 'bom')"
            )}
            completed = {row['id']: row['revision_count'] for row in connection.execute(
                "SELECT id, revision_count FROM ai_quote_jobs WHERE status = 'completed' AND job_kind = 'quote'"
            )}
        self.recovery = dict(wal=bool(wal and wal[0] == 'wal'), recovered_jobs=len(recovered),
                             recovered_projects=len(restarted_projects), recovery_counts=dict(Counter(recovery_status.values())))
        for row in recovered:
            with obs.bind_context(job_kind=row['job_kind']):
                self.terminal(row['id'], 'failed', parent=row['project_id'], origin='recovery',
                              code='service_restart', failed_stage=row['failed_stage'])
        for project in restarted_projects:
            status = recovery_status[project['id']]
            with obs.bind_context(job_kind=project['job_kind']):
                self.terminal(project['id'], status, project=True, origin='recovery',
                              code='service_restart' if status != 'completed' else None,
                              item_count=project['item_count'], completed_count=project['completed_count'],
                              failed_count=project['failed_count'])
        for folder in self.pages.iterdir():
            if folder.is_dir() and folder.name not in completed_pages and folder.name not in retained:
                remove_tree(folder, 'orphan')
        revisions = {**completed, **project_revisions}
        for backup in self.workbooks.glob('*.revision-*.bak'):
            job_id, revision = backup.stem.split('.revision-', 1)
            if job_id in revisions and revision.isdecimal() and revisions[job_id] < int(revision):
                os.replace(backup, self.workbooks / f'{job_id}.xlsx')
                cleanup('restore', removed=1)
            else:
                self.remove_file(backup)
        for temporary in self.workbooks.glob('*.revision-*.tmp'):
            self.remove_file(temporary)
        for folder in self.pending.glob('ai_quote_*'):
            remove_tree(folder, 'pending')
        for row in recovered:
            if row['project_id'] is not None or row['job_kind'] != 'quote':
                continue
            job_id = row['id']
            if path := self.workbook_path(f'{job_id}.xlsx', job_id):
                self.remove_file(path)
                self.remove_file(path.with_suffix('.tmp'))
        for user_id in {row['user_id'] for row in recovered if row['project_id'] is None and row['job_kind'] == 'quote'}:
            self.prune(user_id)
        obs.safe(self.backfill_usage)

    def job_lock(self, job_id):
        return measured_lock(self.job_locks[hash(job_id) % len(self.job_locks)])

    @staticmethod
    def write_rates(connection, rates, user_id):
        timestamp = now()
        connection.execute('DELETE FROM ai_quote_extended_rates')
        connection.executemany("""
            INSERT INTO ai_quote_extended_rates (name, unit, rate, note, is_custom, updated_at, updated_by)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, [(row['name'], row['unit'], row['rate'], row['note'], row['isCustom'], timestamp, user_id)
              for row in rates])

    def extended_rates(self):
        with self.connection() as connection:
            rows = connection.execute('SELECT * FROM ai_quote_extended_rates ORDER BY name').fetchall()
        return {row['name']: {'name': row['name'], 'unit': row['unit'], 'rate': row['rate'], 'note': row['note'],
                              'isCustom': bool(row['is_custom'])} for row in rows}

    def save_extended_rates(self, user_id, payload):
        try:
            entries = ExtendedRates.model_validate(payload).rates
        except ValidationError:
            raise pipeline.QuoteError('扩展工价无效，请检查名称、单位、单价和说明。', 400) from None
        baseline = pipeline.baseline_extended_rates()
        rates = {}
        for item in entries:
            if item.name in rates or item.name in STANDARD_NAMES:
                raise pipeline.QuoteError(f'工序名称重复或属于系统工价：{item.name}', 400)
            if round(item.rate, 6) != item.rate:
                raise pipeline.QuoteError('扩展工价最多保留 6 位小数。', 400)
            default = baseline.get(item.name)
            rates[item.name] = {**item.model_dump(), 'isCustom': not default or
                                item.unit != default['unit'] or item.rate != default['rate']}
        return self.replace_extended_rates(user_id, rates)

    def replace_extended_rates(self, user_id, rates):
        ordered = [rates[name] for name in sorted(rates)]
        with self.connection() as connection:
            self.write_rates(connection, ordered, user_id)
        return ordered

    def reset_extended_rates(self, user_id):
        return self.replace_extended_rates(user_id, pipeline.baseline_extended_rates())

    @staticmethod
    def project_row(connection, user_id, project_id, kind='quote'):
        row = connection.execute('SELECT * FROM ai_quote_projects WHERE user_id = ? AND id = ? AND job_kind = ?',
                                 (user_id, project_id, kind)).fetchone()
        if row is None:
            raise pipeline.QuoteError(BOM_PROJECT_NOT_FOUND if kind == 'bom' else PROJECT_NOT_FOUND, 404)
        obs.update(project_id=row['id'])
        return row

    @staticmethod
    def project_items(connection, project):
        return connection.execute("""
            SELECT * FROM ai_quote_jobs WHERE user_id = ? AND project_id = ? AND job_kind = ? ORDER BY item_order
        """, (project['user_id'], project['id'], project['job_kind'])).fetchall()

    @staticmethod
    def project_view(row, items=None):
        view = {field: row[field] for field in ('id', 'name', 'status', 'stage', 'mode', 'error')}
        view.update({key: row[column] for key, column in PROJECT_FIELDS.items()})
        if row['job_kind'] == 'bom':
            view.pop('mode')
            if not row['critic_model_label']:
                view['criticModelKey'] = None
        else:
            view['hasWorkbook'] = bool(row['workbook_name']) and row['status'] not in (*ACTIVE, 'draft')
        if items is not None:
            view['items'] = [project_item(item) for item in items]
            view['notes'] = row['notes']
            view['summary'] = json.loads(row['summary_json']) if row['summary_json'] and row['status'] not in ACTIVE else None
            view['aggregatedBom'] = view['summary']['aggregatedBom'] if view['summary'] else []
        return bom_extract.pure(view) if row['job_kind'] == 'bom' else view

    def list_projects(self, user_id, limit, *, kind='quote', external_project_no=None):
        ext_no = normalize_external_project_no(external_project_no, allow_blank=False)
        with self.connection() as connection:
            if ext_no is not None:
                rows = connection.execute("""
                    SELECT * FROM ai_quote_projects WHERE user_id = ? AND job_kind = ? AND external_project_no = ?
                    ORDER BY created_at DESC, rowid DESC LIMIT ?
                """, (user_id, kind, ext_no, limit)).fetchall()
            else:
                rows = connection.execute("""
                    SELECT * FROM ai_quote_projects WHERE user_id = ? AND job_kind = ?
                    ORDER BY created_at DESC, rowid DESC LIMIT ?
                """, (user_id, kind, limit)).fetchall()
        return [self.project_view(row) for row in rows]

    def get_project(self, user_id, project_id, *, kind='quote'):
        with self.connection() as connection:
            connection.execute('BEGIN')
            row = self.project_row(connection, user_id, project_id, kind)
            return self.project_view(row, self.project_items(connection, row))

    def create_project(self, user_id, payload, *, kind='quote'):
        bom = kind == 'bom'
        try:
            options = (BomProjectOptions if bom else ProjectOptions).model_validate(payload)
        except ValidationError:
            raise pipeline.QuoteError('项目名称、数量或模型配置无效。', 400) from None
        name = options.name.strip()
        if not name or options.reasoningEffort not in pipeline.REASONING_EFFORTS:
            raise pipeline.QuoteError('请填写项目名称并选择有效的推理强度。', 400)
        external_project_no = normalize_external_project_no(options.externalProjectNo) if bom else None
        resolve = bom_extract.resolve_models if bom else self.project_models
        channel, critic = resolve(options.modelKey, options.analysisDepth, options.criticModelKey)
        model_key = channel.key if bom else options.modelKey
        critic_key = (critic.key if critic else options.criticModelKey) if bom else options.criticModelKey
        project_id, timestamp = uuid4().hex, now()
        with self.connection() as connection:
            row = connection.execute("""
                INSERT INTO ai_quote_projects (id,user_id,name,quantity_mode,set_quantity,notes,mode,model_key,
                    model_label,reasoning_effort,analysis_depth,critic_model_key,critic_model_label,
                    status,stage,created_at,updated_at,job_kind,settings_json,external_project_no)
                VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,'draft','draft',?,?,?,?,?) RETURNING *
            """, (project_id, user_id, name, options.quantityMode, options.setQuantity, options.notes.strip(),
                  'bom' if bom else options.mode, model_key, channel.label, options.reasoningEffort, options.analysisDepth,
                  critic_key, critic.label if critic else None, timestamp, timestamp, kind,
                  json_data({'modelKey': options.modelKey, 'criticModelKey': options.criticModelKey,
                             'reasoningEffort': options.reasoningEffort}) if bom else None,
                  external_project_no)).fetchone()
        obs.update(project_id=project_id)
        return self.project_view(row, [])

    @staticmethod
    def project_models(model, depth, critic_key):
        channel = pipeline.load_channel(model)
        critic = None
        if depth == 'deep':
            critic = channel if critic_key == 'same' else pipeline.load_channel(critic_key)
        obs.selection(model, critic_key, channel, critic, depth)
        return channel, critic

    def upload_project_item(self, user_id, project_id, files, metadata, *, kind='quote', actor_meta=None):
        try:
            with self.job_lock(project_id):
                item, status = self.upload_project_item_locked(
                    user_id, project_id, files, metadata, kind=kind, actor_meta=actor_meta,
                )
        except Exception as error:
            obs.emit('project_item', 'rejected' if isinstance(error, pipeline.QuoteError) else 'failed',
                     error=error, error_code=obs.capture_context().code or obs.code_of(error, 'project_conflict'),
                     reason=obs.capture_context().revision_reason or 'status', http_status=getattr(error, 'status', 500))
            raise
        obs.update(job_id=item['id'])
        obs.emit('project_item', reason='idempotent' if status == 200 else 'added', http_status=status)
        return item, status

    def upload_project_item_locked(self, user_id, project_id, files, metadata, *, kind='quote', actor_meta=None):
        client_id, order, part, title, notes, per_set, quantity, included = metadata
        job_id = uuid4().hex
        target = self.pages / job_id
        moved = False
        archived_ids = []

        def check_upload(connection):
            order = metadata[1]
            project = self.project_row(connection, user_id, project_id, kind)
            items = self.project_items(connection, project)
            if existing := next((row for row in items if row['client_item_id'] == client_id), None):
                return project, items, order, existing
            if project['status'] != 'draft':
                raise pipeline.QuoteError('仅草稿项目可以上传子图。', 409)
            if len(items) >= 30:
                obs.update(code='project_limit', revision_reason='order_limit')
                raise pipeline.QuoteError('每个项目最多上传 30 张子图。', 400)
            if order is None:
                greatest = max((row['item_order'] for row in items), default=0)
                if greatest >= 1000000:
                    obs.update(code='project_order', revision_reason='order')
                    raise pipeline.QuoteError('请指定有效的子图顺序。', 400)
                order = greatest + 1
            if any(row['item_order'] == order for row in items):
                obs.update(code='project_order', revision_reason='order')
                raise pipeline.QuoteError('该子图顺序已被占用。', 409)
            if not files:
                raise pipeline.QuoteError('请上传至少一份子图文件。', 400)
            return project, items, order, None

        try:
            with self.connection() as connection:
                *_, existing = check_upload(connection)
                if existing:
                    return project_item(existing), 200
            captured_pdfs = pdf_archive.capture_originals(files)
            with tempfile.TemporaryDirectory(prefix='ai_quote_', dir=self.pending) as folder:
                rendered = Path(folder) / 'rendered'
                rendered.mkdir()
                pages = pipeline.render_locked(render_lock, files, rendered)
                with self.connection() as connection:
                    begin_write(connection)
                    project, items, order, existing = check_upload(connection)
                    if existing:
                        return project_item(existing), 200
                    try:
                        rendered.replace(target)
                    except OSError:
                        obs.update(code='project_move', revision_reason='move')
                        raise
                    moved = True
                    timestamp = now()
                    row = connection.execute("""
                        INSERT INTO ai_quote_jobs (id,user_id,title,file_names_json,page_count,notes,quantity,mode,
                            model_key,model_label,reasoning_effort,analysis_depth,critic_model_key,critic_model_label,
                            status,stage,created_at,updated_at,project_id,item_order,part_no,qty_per_set,included,client_item_id,job_kind,external_project_no)
                        VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,'draft','draft',?,?,?,?,?,?,?,?,?,?) RETURNING *
                    """, (job_id,user_id,title,json_data([upload.filename for upload in files]),len(pages),notes,
                          quantity,project['mode'],project['model_key'],project['model_label'],project['reasoning_effort'],
                          project['analysis_depth'],project['critic_model_key'],project['critic_model_label'],
                          timestamp,timestamp,project_id,order,part,per_set,included,client_id,kind,project['external_project_no'])).fetchone()
                    connection.execute('UPDATE ai_quote_projects SET item_count = ?, updated_at = ? WHERE id = ? AND job_kind = ?',
                                       (len(items) + 1, timestamp, project_id, kind))
                    source = 'ai_quote' if kind == 'quote' else ('internal_bom' if user_id.startswith('internal:') else 'ai_bom')
                    ref_code = project['external_project_no'] or part or project['name']
                    archived_ids = self.record_pdf_archives(
                        connection, captured_pdfs, source=source, job_id=job_id, project_id=project_id,
                        ref_code=ref_code, user_id=user_id, actor_meta=actor_meta, submitted_at=timestamp,
                    )
            self.enqueue_pdf_archives(archived_ids)
            return project_item(row), 201
        except BaseException:
            if moved:
                remove_tree(target, 'publish')
            raise

    def remove_project_item(self, user_id, project_id, job_id, *, kind='quote'):
        with self.job_lock(project_id):
            with self.connection() as connection:
                begin_write(connection)
                project = self.project_row(connection, user_id, project_id, kind)
                if job_id not in {item['id'] for item in self.project_items(connection, project)}:
                    raise pipeline.QuoteError(BOM_PROJECT_NOT_FOUND if kind == 'bom' else PROJECT_NOT_FOUND, 404)
                if project['status'] != 'draft':
                    raise pipeline.QuoteError('仅草稿项目可以移除子图。', 409)
                if kind == 'bom':
                    bom_cache.forget(connection, user_id, job_id)
                    connection.execute('DELETE FROM ai_bom_revisions WHERE user_id = ? AND job_id = ?', (user_id, job_id))
                else:
                    connection.execute('DELETE FROM ai_quote_revisions WHERE user_id = ? AND job_id = ?', (user_id, job_id))
                connection.execute('DELETE FROM ai_quote_jobs WHERE id = ? AND project_id = ? AND user_id = ? AND job_kind = ?',
                                   (job_id, project_id, user_id, kind))
                connection.execute('UPDATE ai_quote_projects SET item_count = item_count - 1, updated_at = ? WHERE id = ? AND job_kind = ?',
                                   (now(), project_id, kind))
            obs.update(job_id=job_id)
            if kind == 'bom':
                obs.emit('cache_event', op='forget', reason='delete')
            remove_tree(self.pages / job_id, 'delete')
            return self.get_project(user_id, project_id, kind=kind)

    def check_quota(self, connection, user_id, kind='quote', op='reserve'):
        internal_bom = kind == 'bom' and user_id.startswith('internal:')
        total, own = connection.execute("""
            SELECT COUNT(*), COUNT(CASE WHEN user_id = ? THEN 1 END) FROM (
                SELECT user_id, job_kind FROM ai_quote_jobs WHERE project_id IS NULL AND status IN ('queued','running')
                UNION ALL SELECT user_id, job_kind FROM ai_quote_projects WHERE status IN ('queued','running')
            ) WHERE (job_kind = 'bom' AND user_id GLOB 'internal:*') = ?
        """, (user_id, internal_bom)).fetchone()
        if internal_bom:
            if total + self.internal_reserved >= self.internal_active_limit:
                quota('internal', total, self.internal_reserved, self.internal_active_limit, op)
                raise pipeline.QuoteError('内部 BOM 任务队列已满，请稍后再提交。', 429)
            return
        if own + self.reserved[user_id] >= self.user_limit:
            quota('user', own, self.reserved[user_id], self.user_limit, op)
            raise pipeline.QuoteError('你的拆图任务已达并发上限，请等待完成或取消后再提交。', 429)
        if total + self.reserved.total() >= self.active_limit:
            quota('global', total, self.reserved.total(), self.active_limit, op)
            raise pipeline.QuoteError('拆图任务队列已满，请稍后再提交。', 429)

    def start_project(self, user_id, project_id, snapshot=None, retry=False, job_id=None, effort=None, *, kind='quote', bypass_cache=False):
        bom = kind == 'bom'
        with self.job_lock(project_id):
            with self.connection() as connection:
                project = self.project_row(connection, user_id, project_id, kind)
                items = self.project_items(connection, project)
            if job_id and job_id not in {item['id'] for item in items}:
                raise pipeline.QuoteError(BOM_PROJECT_NOT_FOUND if bom else PROJECT_NOT_FOUND, 404)
            if project['status'] in ACTIVE:
                if not retry:
                    return self.get_project(user_id, project_id, kind=kind)
                raise pipeline.QuoteError('项目正在运行。', 409)
            if retry and project['status'] not in ('failed', 'partial_failed', 'cancelled'):
                raise pipeline.QuoteError('当前项目没有可重试的子图。', 409)
            if not retry and project['status'] != 'draft':
                raise pipeline.QuoteError('项目已启动。', 409)
            selected = [item for item in items if item['status'] in (('failed', 'cancelled') if retry else ('draft',))
                        and (not job_id or item['id'] == job_id)]
            if not selected:
                raise pipeline.QuoteError('请选择可重试的子图。' if retry else '请至少上传 1 张子图。', 400)
            if self.project_worker_active(project_id):
                raise pipeline.QuoteError('项目仍在结束上一轮任务，请稍后重试。', 409)
            bom_options = json.loads(project['settings_json']) if bom and project['settings_json'] else {}
            effort = effort or bom_options.get('reasoningEffort', project['reasoning_effort'])
            if effort not in pipeline.REASONING_EFFORTS:
                raise pipeline.QuoteError('无效的推理强度。', 400)
            resolve = bom_extract.resolve_models if bom else self.project_models
            model_key = bom_options.get('modelKey', project['model_key'])
            critic_key = bom_options.get('criticModelKey', project['critic_model_key'])
            channel, critic = resolve(model_key, project['analysis_depth'], critic_key)
            settings_json = None
            if bom:
                settings_json = project['settings_json']
                worker, args = self.run_bom_project, (channel, critic, retry or bypass_cache)
            else:
                settings, catalog, historical = snapshot()
                if project['settings_json']:
                    settings = json.loads(project['settings_json'])
                settings_json = json_data(settings)
                worker, args = self.run_project, (channel, critic, settings, catalog, historical, self.extended_rates())
            event = Event()
            with measured_lock(self.admission_lock), self.connection() as connection:
                begin_write(connection)
                current = self.project_row(connection, user_id, project_id, kind)
                current_items = self.project_items(connection, current)
                if current['status'] != project['status'] or [tuple(row) for row in current_items] != [tuple(row) for row in items]:
                    raise pipeline.QuoteError('项目已更新，请刷新后重试。', 409)
                self.check_quota(connection, user_id, kind, 'admission')
                timestamp = now()
                connection.execute("""
                    UPDATE ai_quote_projects SET status='queued',stage='queued',error=NULL,finished_at=NULL,
                        settings_json=?,updated_at=?, started_at=NULL, workbook_name=NULL, summary_json=NULL, usage_json=NULL,
                        failed_count=failed_count-? WHERE id=? AND job_kind=?
                """, (settings_json, timestamp, sum(row['status'] == 'failed' for row in selected), project_id, kind))
                connection.executemany("""
                    UPDATE ai_quote_jobs SET status='queued',stage='queued',reasoning_effort=?,error=NULL,
                        result_json=NULL,usage_json=NULL,failed_stage=NULL,started_at=NULL,finished_at=NULL,updated_at=?
                    WHERE id=? AND job_kind=?
                """, [(effort, timestamp, item['id'], kind) for item in selected])
                if bom:
                    model_fields = (channel.key, channel.label, critic.key if critic else 'auto',
                                    critic.label if critic else None, effort)
                    connection.execute("""
                        UPDATE ai_quote_projects SET model_key=?,model_label=?,critic_model_key=?,critic_model_label=?,
                            reasoning_effort=?
                        WHERE id=? AND job_kind='bom'
                    """, (*model_fields, project_id))
                    connection.executemany("""
                        UPDATE ai_quote_jobs SET model_key=?,model_label=?,critic_model_key=?,critic_model_label=?,
                            reasoning_effort=?
                        WHERE id=? AND job_kind='bom'
                    """, [(*model_fields, row['id']) for row in selected])
            snapshot_ctx = self.schedule(user_id, kind, current, [dict(item, reasoning_effort=effort, model_key=channel.key) for item in selected])
            obs.emit('quota_event', scope='internal' if user_id.startswith('internal:') else 'user', op='admission')
            try:
                with self.futures_changed:
                    self.cancel_events[project_id] = event
                    future = self.executor.submit(self.worker(snapshot_ctx, worker), user_id, project_id, *args, event)
                    self.futures[project_id] = future
                future.add_done_callback(obs.bound(snapshot_ctx, lambda finished: self.finish_project(finished, project_id)))
            except RuntimeError as error:
                obs.emit('dispatch_failed', 'failed', context=snapshot_ctx, scope='project',
                         error_code='dispatch_failed', error=error)
                obs.annotate(error, 'dispatch_failed')
                with self.futures_changed:
                    self.cancel_events.pop(project_id, None)
                self.fail_project(user_id, project_id, BOM_FAILURE_ERROR if bom else FAILURE_ERROR, kind=kind)
            return self.get_project(user_id, project_id, kind=kind)

    def project_worker_active(self, project_id):
        with self.futures_changed:
            return project_id in self.futures

    def finish_project(self, future, project_id):
        with self.futures_changed:
            self.cancel_events.pop(project_id, None)
            self.futures.pop(project_id, None)
            self.futures_changed.notify_all()
        if not future.cancelled() and (error := future.exception()) is not None:
            obs.unhandled(error, 'callback', 'callback')
            obs.emit('state_unknown', 'unknown', scope='project', error_code='state_unknown')
            logger.error('AI quote project worker failed (%s)', obs.exception_type(error))

    def project_stage(self, user_id, project_id, stage, *, kind='quote'):
        with self.connection() as connection:
            changed = connection.execute("""
                UPDATE ai_quote_projects SET stage=?, status='running', started_at=COALESCE(started_at,?), updated_at=?
                WHERE id=? AND user_id=? AND job_kind=? AND status IN ('queued','running')
            """, (stage, now(), now(), project_id, user_id, kind)).rowcount == 1
        if changed:
            obs.safe(lambda: self.work.change(project_id, stage))
        else:
            obs.emit('transition_lost', 'unknown', scope='project', reason='unknown', error_code='transition_lost')
        return changed

    def project_paths(self, items):
        return {item['id']: sorted((self.pages / item['id']).glob('page-*.png')) for item in items}

    def run_project(self, user_id, project_id, channel, critic, settings, catalog, historical, rates, event):
        try:
            if not self.project_stage(user_id, project_id, 'extracting'):
                return
            with self.connection() as connection:
                project = self.project_row(connection, user_id, project_id)
                items = self.project_items(connection, project)
            pages = self.project_paths(items)
            pricing = project['mode'] == 'estimate'
            prepared = {}

            def extract_item(row):
                if not self.transition(row, 'queued', "status='running',stage='analyzing',started_at=?", (now(),)):
                    return None
                try:
                    pipeline.check_cancelled(event)
                    paths = pages[row['id']]
                    if not paths:
                        raise pipeline.QuoteError('找不到子图原始图页。')
                    notes = '\n'.join(filter(None, (project['notes'], row['notes'])))
                    qty = pipeline.project_order_quantity(project, row)
                    drawing, preparation = pipeline.extract_and_prepare(
                        paths, notes, qty, pricing, channel, row['reasoning_effort'], settings,
                        catalog, rates, historical, event)
                    self.transition(row, 'running', "stage='researching'")
                    return row, drawing, preparation, notes, qty
                except pipeline.JobCancelled:
                    obs.emit('cancel_event', 'cancelled', source='stage')
                    return None
                except Exception as error:
                    self.fail(row, str(error) if isinstance(error, pipeline.QuoteError) else FAILURE_ERROR, 'analyzing')
                    self.refresh_project_counts(project_id)
                    return None

            with ThreadPoolExecutor(max_workers=self.project_concurrency) as pool:
                for extracted in self.map_queued(pool, items, extract_item, event):
                    if extracted:
                        prepared[extracted[0]['id']] = extracted
                if not self.project_stage(user_id, project_id, 'researching'):
                    return
                combined, search = {}, None
                route = bom_rules.decide_routing('quote', project['analysis_depth'], project['reasoning_effort'], pricing=pricing)
                obs.routing(route)
                if route['research'] and prepared:
                    demand = []
                    for row in items:
                        if not row['included']:
                            continue
                        if row['id'] in prepared:
                            demand.append((prepared[row['id']][2][0], prepared[row['id']][4]))
                        elif row['result_json']:
                            demand.append((json.loads(row['result_json'])['materials'], pipeline.project_order_quantity(project, row)))
                    combined, search = web_search.combined_search_demand(demand, event)
                if not self.project_stage(user_id, project_id, 'auditing'):
                    return

                def audit_item(entry):
                    row, drawing, preparation, notes, qty = entry
                    if not self.transition(row, 'running', "stage='auditing'"):
                        return
                    try:
                        snippets = {}
                        for i, material in enumerate(preparation[0]):
                            key = web_search.combined_search_key(material)
                            if row['included'] and web_search.is_searchable_material(material) and combined.get(key):
                                snippets[i] = [replace(s, index=i) for s in combined[key]]
                                material['orderDemand'] = snippets[i][0].demand
                        result, _ = pipeline.finish_project_drawing(
                            drawing, preparation, pages[row['id']], notes, qty, pricing, settings, channel.label,
                            row['reasoning_effort'], project['analysis_depth'], critic, snippets, search, event)
                        obs.safe(lambda: self.work.record(row['id'], result, 'visual'))
                        self.transition(row, 'running', """status='completed',stage='completed',
                            result_json=?,settings_json=?,finished_at=?""",
                            (json_data(result), json_data(settings), now()))
                    except pipeline.JobCancelled:
                        obs.emit('cancel_event', 'cancelled', source='stage')
                        return
                    except Exception as error:
                        self.fail(row, str(error) if isinstance(error, pipeline.QuoteError) else FAILURE_ERROR, 'auditing')
                    self.refresh_project_counts(project_id)

                list(pool.map(self.item_worker(audit_item, True), prepared.values()))
            pipeline.check_cancelled(event)
            if self.project_stage(user_id, project_id, 'building'):
                with self.job_lock(project_id):
                    self.publish_project(user_id, project_id, worker=True)
        except pipeline.JobCancelled:
            obs.emit('cancel_event', 'cancelled', source='stage')
            return
        except Exception as error:
            logger.error('AI quote project processing failed (%s)', obs.exception_type(error))
            self.fail_project(user_id, project_id, FAILURE_ERROR)

    def run_bom_project(self, user_id, project_id, channel, critic, bypass_cache, event):
        try:
            if not self.project_stage(user_id, project_id, 'analyzing', kind='bom'):
                return
            with self.connection() as connection:
                project = self.project_row(connection, user_id, project_id, 'bom')
                items = self.project_items(connection, project)
            paths = self.project_paths(items)
            options = json.loads(project['settings_json'] or '{}')
            selection = options.get('modelKey'), options.get('criticModelKey')

            def run_item(row):
                notes = '\n'.join(filter(None, (project['notes'], row['notes'])))
                self.run_bom_job(row, paths[row['id']], channel, critic, event, notes=notes,
                                 selection=selection, bypass_cache=bypass_cache)
                self.refresh_project_counts(project_id, kind='bom')

            with ThreadPoolExecutor(max_workers=self.project_concurrency) as pool:
                list(self.map_queued(pool, items, run_item, event))
            pipeline.check_cancelled(event)
            with self.job_lock(project_id), self.connection() as connection:
                begin_write(connection)
                project = self.project_row(connection, user_id, project_id, 'bom')
                if project['status'] not in ACTIVE:
                    return
                summary = self.store_bom_summary(connection, project)
                if summary['completedCount'] == summary['itemCount']:
                    status, error = 'completed', None
                else:
                    status = 'partial_failed' if summary['completedCount'] else 'failed'
                    error = ('部分子图解析失败，可重试未完成子图。' if summary['completedCount']
                             else '全部子图解析失败，请重试。')
                timestamp = now()
                connection.execute("""
                    UPDATE ai_quote_projects SET status=?,stage=?,completed_count=?,failed_count=?,
                        error=?,finished_at=?,updated_at=? WHERE id=? AND user_id=? AND job_kind='bom'
                """, (status, status, summary['completedCount'], summary['failedCount'],
                      error, timestamp, timestamp, project_id, user_id))
            self.terminal(project_id, status, project=True, item_count=summary['itemCount'],
                          completed_count=summary['completedCount'], failed_count=summary['failedCount'],
                          included_count=summary.get('includedCount'))
        except pipeline.JobCancelled:
            return
        except Exception as error:
            logger.error('Internal BOM project worker failed (%s)', obs.exception_type(error))
            self.fail_project(user_id, project_id, BOM_FAILURE_ERROR, kind='bom')

    def store_bom_summary(self, connection, project):
        items = self.project_items(connection, project)
        results = {row['id']: json.loads(row['result_json']) for row in items
                   if row['status'] == 'completed' and row['result_json']}
        summary = bom_extract.compile_bom_project(project, items, results)
        connection.execute("UPDATE ai_quote_projects SET summary_json=? WHERE id=? AND job_kind='bom'",
                           (json_data(summary), project['id']))
        return summary

    def refresh_project_counts(self, project_id, *, kind='quote'):
        with self.connection() as connection:
            connection.execute("""
                UPDATE ai_quote_projects SET
                    completed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='completed'),
                    failed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='failed'),
                    updated_at=? WHERE id=? AND job_kind=? AND status IN ('queued','running')
            """, (project_id, kind, project_id, kind, now(), project_id, kind))

    def fail_project(self, user_id, project_id, error, *, kind='quote'):
        with self.connection() as connection:
            timestamp = now()
            jobs = connection.execute("""
                UPDATE ai_quote_jobs SET status='failed',failed_stage=stage,stage='failed',error=?,finished_at=?,updated_at=?
                WHERE project_id=? AND user_id=? AND job_kind=? AND status IN ('queued','running')
                RETURNING id, failed_stage
            """, (error, timestamp, timestamp, project_id, user_id, kind)).fetchall()
            changed = connection.execute("""
                UPDATE ai_quote_projects SET
                    status=CASE WHEN EXISTS (SELECT 1 FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='completed')
                                  THEN 'partial_failed' ELSE 'failed' END,
                    stage='failed',error=?,finished_at=?,updated_at=?,
                    completed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='completed'),
                    failed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='failed')
                WHERE id=? AND user_id=? AND job_kind=? AND status IN ('queued','running')
                RETURNING status, item_count, completed_count, failed_count
            """, (project_id, kind, error, timestamp, timestamp, project_id, kind, project_id, kind, project_id, user_id, kind)).fetchone()
        cause = sys.exception()
        code = obs.code_of(cause, 'project_failed')
        for job in jobs:
            self.terminal(job['id'], 'failed', parent=project_id, code=code, failed_stage=job['failed_stage'])
        if changed:
            self.terminal(project_id, changed['status'], project=True, code=code, error=cause,
                          item_count=changed['item_count'], completed_count=changed['completed_count'],
                          failed_count=changed['failed_count'])

    def cancel_project(self, user_id, project_id, *, kind='quote'):
        with self.job_lock(project_id):
            with self.connection() as connection:
                begin_write(connection)
                project = self.project_row(connection, user_id, project_id, kind)
                if project['status'] not in (*ACTIVE, 'draft'):
                    obs.emit('cancel_event', 'skipped', source='finished')
                    return self.project_view(project, self.project_items(connection, project))
                timestamp = now()
                cancelled = connection.execute("""
                    UPDATE ai_quote_jobs SET status='cancelled',stage='cancelled',finished_at=?,updated_at=?
                    WHERE project_id=? AND user_id=? AND job_kind=? AND status IN ('draft','queued','running')
                    RETURNING id
                """, (timestamp, timestamp, project_id, user_id, kind)).fetchall()
                changed = connection.execute("""
                    UPDATE ai_quote_projects SET status='cancelled',stage='cancelled',finished_at=?,updated_at=?,
                        completed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='completed'),
                        failed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='failed')
                    WHERE id=? AND user_id=? AND job_kind=?
                    RETURNING completed_count, failed_count
                """, (timestamp, timestamp, project_id, kind, project_id, kind, project_id, user_id, kind)).fetchone()
                if kind == 'bom' and project['status'] in ACTIVE:
                    self.store_bom_summary(connection, project)
            cancel = obs.capture_context().request_id
            origin = 'draft' if project['status'] == 'draft' else 'run'
            for job in cancelled:
                self.terminal(job['id'], 'cancelled', parent=project_id, cancel=cancel, origin=origin)
            self.terminal(project_id, 'cancelled', project=True, cancel=cancel, origin=origin,
                          item_count=project['item_count'], completed_count=changed['completed_count'],
                          failed_count=changed['failed_count'], cancelled_count=len(cancelled))
            with self.futures_changed:
                future = self.futures.get(project_id)
                if event := self.cancel_events.get(project_id):
                    event.set()
            stopped = future.cancel() if future else False
            obs.emit('cancel_event', 'cancelled', source='queue' if stopped else 'running' if event else 'request',
                     future_cancelled=stopped, signal_set=event is not None)
            return self.get_project(user_id, project_id, kind=kind)

    def delete_project(self, user_id, project_id, *, kind='quote'):
        with self.job_lock(project_id):
            with self.connection() as connection:
                begin_write(connection)
                project = self.project_row(connection, user_id, project_id, kind)
                if project['status'] in ACTIVE or self.project_worker_active(project_id):
                    raise pipeline.QuoteError('请等待项目停止后再删除。', 409)
                rows = self.project_items(connection, project)
                if kind == 'bom':
                    for item in rows:
                        bom_cache.forget(connection, user_id, item['id'])
                    connection.execute("""
                        DELETE FROM ai_bom_revisions WHERE user_id=? AND job_id IN (
                            SELECT id FROM ai_quote_jobs WHERE project_id=? AND user_id=? AND job_kind='bom'
                        )
                    """, (user_id, project_id, user_id))
                else:
                    connection.execute("""
                        DELETE FROM ai_quote_revisions WHERE user_id=? AND job_id IN (
                            SELECT id FROM ai_quote_jobs WHERE project_id=? AND user_id=? AND job_kind='quote'
                        )
                    """, (user_id, project_id, user_id))
                connection.execute('DELETE FROM ai_quote_jobs WHERE project_id=? AND user_id=? AND job_kind=?',
                                   (project_id, user_id, kind))
                connection.execute('DELETE FROM ai_quote_projects WHERE id=? AND user_id=? AND job_kind=?',
                                   (project_id, user_id, kind))
            for row in rows:
                if kind == 'bom':
                    obs.emit('cache_event', op='forget', reason='delete', job_id=row['id'])
                    remove_tree(self.pages / row['id'], 'delete')
                else:
                    self.remove_workbook(row)
            if kind == 'quote':
                self.remove_file(self.workbooks / f'project-{project_id}.xlsx')
            return {'deleted': True}

    def create_bom_project(self, user_id, payload):
        return self.create_project(user_id, payload, kind='bom')

    def upload_bom_project_item(self, user_id, project_id, files, metadata, *, actor_meta=None):
        return self.upload_project_item(user_id, project_id, files, metadata, kind='bom', actor_meta=actor_meta)

    def remove_bom_project_item(self, user_id, project_id, job_id):
        return self.remove_project_item(user_id, project_id, job_id, kind='bom')

    def start_bom_project(self, user_id, project_id, retry=False, job_id=None, effort=None, *, bypass_cache=False):
        return self.start_project(user_id, project_id, retry=retry, job_id=job_id, effort=effort, kind='bom',
                                  bypass_cache=bypass_cache)

    def list_bom_projects(self, user_id, limit, *, external_project_no=None):
        return self.list_projects(user_id, limit, kind='bom', external_project_no=external_project_no)

    def get_bom_project(self, user_id, project_id):
        return self.get_project(user_id, project_id, kind='bom')

    def cancel_bom_project(self, user_id, project_id):
        return self.cancel_project(user_id, project_id, kind='bom')

    def delete_bom_project(self, user_id, project_id):
        return self.delete_project(user_id, project_id, kind='bom')

    def read_project_workbook(self, user_id, project_id):
        with self.job_lock(project_id):
            project = self.get_project(user_id, project_id)
            if not project['hasWorkbook']:
                with obs.workbook('read', 'batch', reason='missing'):
                    pass
                raise pipeline.QuoteError('项目工作簿尚未生成。', 404)
            try:
                with obs.workbook('read', 'batch'):
                    data = (self.workbooks / f'project-{project_id}.xlsx').read_bytes()
            except FileNotFoundError:
                raise pipeline.QuoteError('未找到该项目工作簿。', 404) from None
            name = re.sub(r'[\\/:*?"<>|\x00-\x1f]', '_', project['name'])
            quantity = f"_{project['setQuantity']}套" if project['quantityMode'] == 'set' else ''
            return io.BytesIO(data), f"{name}{quantity}_内部复核_v{project['revisionCount']}.xlsx"

    @obs.revision('quote_project')
    def revise_project(self, user_id, project_id, payload):
        try:
            revision = ProjectRevision.model_validate(payload)
        except ValidationError:
            raise pipeline.QuoteError('无效的项目修订内容。', 400) from None
        with self.job_lock(project_id):
            return self.publish_project(user_id, project_id, revision=revision)

    def rebuild_project(self, user_id, project_id):
        with self.job_lock(project_id):
            return self.publish_project(user_id, project_id)

    def publish_project(self, user_id, project_id, revision=None, child_revision=None, worker=False):
        target = self.workbooks / f'project-{project_id}.xlsx'
        replaced = False
        temporary = backup = None
        try:
            with self.connection() as connection:
                begin_write(connection)
                project = dict(self.project_row(connection, user_id, project_id))
                if worker and project['status'] != 'running':
                    return None
                if not worker and (project['status'] in (*ACTIVE,'draft') or self.project_worker_active(project_id)):
                    obs.update(revision_reason='in_flight')
                    raise pipeline.QuoteError('请等待项目结束后再操作。', 409)
                items = [dict(row) for row in self.project_items(connection, project)]
                if revision:
                    obs.update(current_revision=project['revision_count'])
                if revision and revision.expectedRevision != project['revision_count']:
                    raise pipeline.QuoteError('项目已更新，请刷新后重试。', 409)
                if not project['settings_json']:
                    obs.update(revision_reason='settings')
                    raise pipeline.QuoteError('项目尚未完成拆图。', 409)
                settings = json.loads(project['settings_json'])
                pages = self.project_paths(items)
                results = {row['id']: json.loads(row['result_json']) for row in items if row['result_json']}
                original_snapshots = {
                    item['id']: (item['revision_count'], item['result_json'])
                    for item in items if item.get('result_json')
                }
                previous = {job_id: json_data(result) for job_id, result in results.items()}
                snapshot = json.loads(project['summary_json'] or '{}')
                visible = {g.get('materialKey') for g in snapshot.get('aggregatedBom', [])}
                if revision and any(p.materialKey not in visible for p in revision.updates):
                    obs.update(revision_reason='items')
                    raise pipeline.QuoteError('物料列表已变化，请刷新后重试。', 409)
                if any(not g.get('materialKey', '').startswith(material_identity.KEY_PREFIX)
                       for g in snapshot.get('aggregatedBom', [])):
                    if revision or child_revision:
                        obs.update(revision_reason='identifier')
                        raise pipeline.QuoteError('旧项目须先重建工作簿并核对分色单价。', 409)
                    for result in results.values():
                        for row in result['materials']:
                            if row['cutQty'] and not row['customerSupplied'] and row.get('colorOrCode'):
                                pipeline.mark_pending(row)
                if revision:
                    self.apply_project_revision(project, items, results, revision)
                if child_revision:
                    job_id, payload = child_revision
                    if job_id not in results:
                        obs.update(revision_reason='status')
                        raise pipeline.QuoteError('只有已完成的子图可以修订。', 409)
                    child = next(item for item in items if item['id'] == job_id)
                    result = results[job_id]
                    obs.update(current_revision=child['revision_count'])
                    if not isinstance(payload, dict) or payload.get('expectedRevision') != child['revision_count']:
                        raise pipeline.QuoteError('子图复核稿已更新，请刷新后重试。', 409)
                    if type(payload.get('expectedRevision')) is not int:
                        raise pipeline.QuoteError('子图复核稿版本无效。', 400)
                    if project['quantity_mode'] == 'independent':
                        quantity = payload.get('quantity')
                        if type(quantity) is not int or not 1 <= quantity <= 1000000:
                            raise pipeline.QuoteError('订单数量必须为 1 至 1000000 的整数。', 400)
                        child['quantity'] = quantity
                    quantity = pipeline.project_order_quantity(project, child)
                    revision_payload = {**payload, 'quantity': min(quantity, 1000000)}
                    revised, _ = pipeline.rebuild_quote(revision_payload, result, pages[job_id], settings,
                                                        self.extended_rates(), order_quantity=quantity)
                    results[job_id] = revised
                    child['title'] = revised['title']
                for group in self.material_groups(items, results).values():
                    demand = sum(Decimal(str(row['cutQty'])) * pipeline.project_order_quantity(project, item)
                                 for item, _, row in group)
                    for _, _, row in group:
                        if (row.get('sourceType') == '公开平台行情'
                                and Decimal(str(row.get('orderDemand') or 0)) != demand):
                            pipeline.mark_pending(row)
                self.align_project_prices(items, results)
                for item in items:
                    if (result := results.get(item['id'])) is None:
                        continue
                    qty = pipeline.project_order_quantity(project, item)
                    old = previous[item['id']]
                    if json_data(result) != old or result['quantity'] != qty:
                        if not child_revision or child_revision[0] != item['id']:
                            result['revisionCount'] += 1
                        with obs.bind_context(job_id=item['id']):
                            pipeline.refresh_project_result(result, qty, pages[item['id']], settings)
                summary, contents = pipeline.compile_project(project, items, results, pages, settings)
                version = project['revision_count'] + 1
                temporary = target.with_suffix(f'.revision-{version}.tmp')
                backup = target.with_suffix(f'.revision-{version}.bak')
                with obs.workbook('save', 'batch', reason='temporary'):
                    temporary.write_bytes(contents)
                if target.exists():
                    with obs.workbook('publish', 'batch', reason='hardlink'):
                        os.link(target, backup)
                timestamp = now()
                for item in items:
                    result = results.get(item['id'])
                    if (result is not None and item['id'] in original_snapshots
                            and result['revisionCount'] > original_snapshots[item['id']][0]):
                        prev_rev, prev_json = original_snapshots[item['id']]
                        connection.execute("""
                            INSERT OR IGNORE INTO ai_quote_revisions
                                (user_id, job_id, revision, previous_result_json, revised_at)
                            VALUES (?, ?, ?, ?, ?)
                        """, (user_id, item['id'], prev_rev, prev_json, timestamp))
                    connection.execute("""
                        UPDATE ai_quote_jobs SET title=?,quantity=?,qty_per_set=?,included=?,
                            result_json=?,revision_count=?,updated_at=? WHERE id=? AND project_id=? AND user_id=? AND job_kind='quote'
                    """, (item['title'],item['quantity'],item['qty_per_set'],item['included'],
                          json_data(result) if result else None,result['revisionCount'] if result else item['revision_count'],
                          timestamp,item['id'],project_id,user_id))
                failed = sum(row['status'] == 'failed' for row in items)
                complete = len(results)
                status = project['status'] if project['status'] == 'cancelled' else (
                    'completed' if complete == len(items) else 'partial_failed' if complete else 'failed')
                connection.execute("""
                    UPDATE ai_quote_projects SET quantity_mode=?,set_quantity=?,status=?,stage=?,completed_count=?,
                        failed_count=?,summary_json=?,workbook_name=?,revision_count=?,finished_at=?,updated_at=?,error=NULL
                    WHERE id=? AND user_id=? AND job_kind='quote'
                """, (project['quantity_mode'],project['set_quantity'],status,status,complete,failed,json_data(summary),
                      target.name,version,timestamp,timestamp,project_id,user_id))
                with obs.workbook('publish', 'batch'):
                    os.replace(temporary, target)
                replaced = True
            if worker:
                self.terminal(project_id, status, project=True, item_count=len(items),
                              completed_count=complete, failed_count=failed,
                              included_count=sum(bool(item['included']) for item in items))
        except BaseException:
            if replaced:
                if backup.exists():
                    with obs.workbook('restore', 'batch'):
                        os.replace(backup, target)
                else:
                    self.remove_file(target)
            raise
        finally:
            if temporary:
                self.remove_file(temporary)
            if backup:
                self.remove_file(backup)
        if child_revision:
            return self.get(user_id, child_revision[0])
        return self.get_project(user_id, project_id)

    @staticmethod
    def material_groups(items, results):
        groups = {}
        for item in items:
            if (item['included'] and item.get('status', 'completed') == 'completed'
                    and (result := results.get(item['id']))):
                for index, row in enumerate(result['materials']):
                    if not row['cutQty']:
                        continue
                    key = pipeline.project_material_key(row, f"P{item['item_order']:02}", index)
                    groups.setdefault(key, []).append((item, index, row))
        return groups

    @staticmethod
    def align_project_prices(items, results):
        for group in JobStore.material_groups(items, results).values():
            rows = [r for _, _, r in group]
            if len(rows) == 1 or rows[0]['customerSupplied']:
                continue
            winner, conflict = material_identity.select_price(rows)
            if conflict or winner.get('unitPrice') is None:
                continue
            for row in rows:
                if row is not winner and row.get('sourceType') != '人工修订':
                    pipeline.project_copy_price(row, winner)

    @staticmethod
    def apply_project_revision(project, items, results, revision):
        frozen = JobStore.material_groups(items, results)
        for field, value in [('set_quantity', revision.setQuantity), ('quantity_mode', revision.quantityMode)]:
            if value is not None:
                project[field] = value
        by_job = {item['id']: item for item in items}
        for patch in revision.itemSettings:
            if patch.jobId not in by_job:
                raise pipeline.QuoteError(PROJECT_NOT_FOUND, 404)
            for field, value in [('included', patch.included), ('qty_per_set', patch.qtyPerSet), ('quantity', patch.quantity)]:
                if value is not None:
                    by_job[patch.jobId][field] = value
        updates = {patch.materialKey: patch for patch in revision.updates}
        if len(updates) != len(revision.updates):
            raise pipeline.QuoteError('同一物料只能修改一次。', 400)
        seen = set()
        for key, patch in updates.items():
            for item, index, row in frozen.get(key, []):
                if not item['included']:
                    continue
                result = results[item['id']]
                seen.add(key)
                was_customer = row['customerSupplied']
                if patch.customerSupplied is not None:
                    row['customerSupplied'] = patch.customerSupplied
                    if was_customer and not patch.customerSupplied:
                        row['unitPrice'] = None
                        if row['cutQty'] and row['style'] == 'muted':
                            row['style'] = 'normal'
                        if row.get('sourceTag') == '客供':
                            row['sourceTag'] = '图纸BOM'
                if patch.note is not None:
                    row['note'] = patch.note
                if 'unitPrice' not in patch.model_fields_set and was_customer == row['customerSupplied']:
                    continue
                for name in ('matchedModel', 'matchedName', 'orderDemand', 'requiresRepricing'):
                    row.pop(name, None)
                if 'unitPrice' in patch.model_fields_set:
                    row['unitPrice'] = patch.unitPrice
                if row['customerSupplied']:
                    row.update(unitPrice=0, style='muted', sourceTag='客供', sourceType='人工修订',
                               sourceChannel='客供', confidence='A', sourceUrl='', priceRange='', queryDate='', reviewAdvice='')
                elif row['unitPrice'] is None:
                    row.update(requiresRepricing=True, sourceType='待采购询价', sourceChannel='待采购询价', confidence='C',
                               sourceUrl='', priceRange='', queryDate='', reviewAdvice='待采购确认含税单价')
                else:
                    row.update(sourceType='人工修订', sourceChannel='人工修订', confidence='A',
                               sourceUrl='', priceRange='', queryDate='', reviewAdvice='工程师人工核定')
                if row['unitPrice'] is not None:
                    for finding in result['auditFindings']:
                        if finding['targetType'] == 'price' and finding['targetIndex'] == index:
                            prompt = pipeline.blocker_question_text(finding)
                            result['questions'] = [question for question in result['questions'] if question != prompt]
                            finding['resolved'] = True
                    if not any(not finding.get('resolved') and finding['targetIndex'] == index
                               and finding['targetType'] in ('price','material') for finding in result['auditFindings']):
                        row.pop('auditSeverity', None)
                        row['auditStatus'] = 'resolved'
        if seen != set(updates):
            raise pipeline.QuoteError('物料列表已变化，请刷新后重试。', 409)

    def reserve(self, user_id, kind='quote'):
        with measured_lock(self.admission_lock), self.connection() as connection:
            self.check_quota(connection, user_id, kind)
            if kind == 'bom' and user_id.startswith('internal:'):
                self.internal_reserved += 1
            else:
                self.reserved[user_id] += 1
            obs.emit('quota_event', scope='internal' if user_id.startswith('internal:') else 'user', op='reserve')

    def submit(self, user_id, files, model_key, channel, reasoning_effort, notes, quantity, mode, settings,
               catalog_prices=(), extended_rates=None, analysis_depth=pipeline.DEFAULT_ANALYSIS_DEPTH,
               critic_model_key=pipeline.DEFAULT_CRITIC_MODEL_KEY, critic_channel=None, historical_prices=(), *, kind='quote',
               selection=None, bypass_cache=False, external_project_no=None, actor_meta=None):
        critic_channel = (critic_channel or channel) if analysis_depth != 'fast' else None
        bom = kind == 'bom'
        normalized_external_no = normalize_external_project_no(external_project_no)
        self.reserve(user_id, kind)
        reserved = True
        folder = future = None
        archived_ids = []
        try:
            captured_pdfs = pdf_archive.capture_originals(files)
            folder = Path(tempfile.mkdtemp(prefix='ai_quote_', dir=self.pending))
            pages = pipeline.render_locked(render_lock, files, folder)
            job_id = uuid4().hex
            file_names = [str(upload.filename) for upload in files]
            timestamp = now()
            with measured_lock(self.admission_lock):
                with self.connection() as connection:
                    row = connection.execute("""
                        INSERT INTO ai_quote_jobs (
                            id, user_id, title, file_names_json, page_count, notes, quantity, mode,
                            model_key, model_label, reasoning_effort, analysis_depth, critic_model_key, critic_model_label,
                            status, stage, created_at, updated_at, job_kind, external_project_no
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'queued', 'queued', ?, ?, ?, ?)
                        RETURNING *
                    """, (job_id, user_id, file_names[0], json.dumps(file_names), len(pages), notes,
                          quantity, mode, model_key, channel.label, reasoning_effort, analysis_depth,
                          critic_model_key, critic_channel.label if critic_channel else None, timestamp, timestamp, kind,
                          normalized_external_no)).fetchone()
                    source = 'ai_quote' if kind == 'quote' else ('internal_bom' if user_id.startswith('internal:') else 'ai_bom')
                    default_ref = Path((file_names[0] or '').replace('\\', '/')).stem[:80] if file_names else ''
                    archived_ids = self.record_pdf_archives(
                        connection, captured_pdfs, source=source, job_id=job_id, project_id=None,
                        ref_code=normalized_external_no or default_ref or job_id[:8], user_id=user_id,
                        actor_meta=actor_meta, submitted_at=timestamp,
                    )
                self.release_reservation(user_id, kind)
                reserved = False
            self.enqueue_pdf_archives(archived_ids)
            obs.update(job_id=job_id)
            snapshot = self.schedule(user_id, kind, row)
            try:
                cancel_event = Event()
                with self.futures_changed:
                    self.cancel_events[job_id] = cancel_event
                    if bom:
                        future = self.executor.submit(self.worker(snapshot, self.run_bom_job), row, pages, channel, critic_channel, cancel_event,
                                                      selection=selection, bypass_cache=bypass_cache)
                    else:
                        future = self.executor.submit(self.worker(snapshot, self.run), row, pages, channel, settings, catalog_prices,
                                                      extended_rates, critic_channel, historical_prices, cancel_event)
                    self.futures[job_id] = future
            except RuntimeError as error:
                obs.emit('dispatch_failed', 'failed', context=snapshot, scope='single', error_code='dispatch_failed', error=error)
                obs.annotate(error, 'dispatch_failed')
                with self.futures_changed:
                    self.cancel_events.pop(job_id, None)
                self.fail(row, BOM_FAILURE_ERROR if bom else FAILURE_ERROR, failed_stage='queued')
                return self.get(user_id, job_id, kind=kind)
            if bom:
                future.add_done_callback(obs.bound(snapshot, lambda finished: self.finish(finished, user_id, job_id, folder, kind=kind)))
            else:
                future.add_done_callback(obs.bound(snapshot, lambda finished: self.finish(finished, user_id, job_id, folder)))
        finally:
            if reserved:
                with measured_lock(self.admission_lock):
                    self.release_reservation(user_id, kind)
            if folder is not None and future is None:
                remove_tree(folder, 'pending')
        return serialize(row, detail=True)

    def submit_bom_job(self, caller_user_id, files, notes, model_key, channel, reasoning_effort,
                       analysis_depth, critic_model_key, critic_channel, *, selection=None, bypass_cache=False,
                       external_project_no=None, actor_meta=None):
        return self.submit(caller_user_id, files, model_key, channel, reasoning_effort, notes, 1, 'bom', None,
                           analysis_depth=analysis_depth, critic_model_key=critic_model_key or 'auto',
                           critic_channel=critic_channel, kind='bom', selection=selection, bypass_cache=bypass_cache,
                           external_project_no=external_project_no, actor_meta=actor_meta)

    def release_reservation(self, user_id, kind='quote'):
        obs.emit('quota_event', scope='internal' if user_id.startswith('internal:') else 'user', op='release')
        if kind == 'bom' and user_id.startswith('internal:'):
            self.internal_reserved -= 1
            return
        self.reserved[user_id] -= 1
        if not self.reserved[user_id]:
            del self.reserved[user_id]

    def transition(self, row, current, assignments, values=()):
        with self.connection() as connection:
            changed = connection.execute(f"""
                UPDATE ai_quote_jobs SET {assignments}, updated_at = ?
                WHERE id = ? AND user_id = ? AND status = ? AND job_kind = ?
            """, (*values, now(), row['id'], row['user_id'], current, row['job_kind'])).rowcount == 1
        scope = 'item' if row['project_id'] else 'single'
        if not changed:
            if not getattr(_fail_probe, 'active', False):
                obs.emit('transition_lost', 'unknown', error_code='transition_lost', scope=scope, reason='unknown')
            if 'completed' in assignments:
                obs.emit('cancel_event', 'skipped', source='late_result')
            return False
        # Only service-owned assignment literals are inspected, never SQL values.
        stage = re.search(r"stage\s*=\s*'([a-z]+)'", assignments)
        if stage:
            stage = stage[1]
            obs.safe(lambda: self.work.change(row['id'], stage))
            if stage in ('failed', 'completed'):
                cause = sys.exception() if stage == 'failed' else None
                self.terminal(row['id'], stage, parent=row['project_id'], error=cause,
                              code=obs.code_of(cause, 'job_failed') if stage == 'failed' else None,
                              failed_stage=values[-1] if stage == 'failed' else None)
        return True

    def fail(self, row, message, failed_stage=None):
        _fail_probe.active = True
        updated = False
        try:
            for status in ACTIVE:
                if self.transition(row, status,
                                   "status = 'failed', stage = 'failed', error = ?, finished_at = ?, failed_stage = ?",
                                   (message, now(), failed_stage)):
                    logger.warning('AI quote job failed (stage=%s)', obs.legacy(failed_stage, obs.STAGES))
                    updated = True
                    break
        finally:
            _fail_probe.active = False
        if not updated:
            scope = 'item' if row['project_id'] else 'single'
            obs.emit('transition_lost', 'unknown', error_code='transition_lost', scope=scope, reason='unknown')

    def run(self, row, pages, channel, settings, catalog_prices, extended_rates, critic_channel, historical_prices,
            cancel_event):
        job_id = row['id']
        workbook = self.workbooks / f'{job_id}.xlsx'
        temporary = workbook.with_suffix('.tmp')
        page_directory = self.pages / job_id
        completed = False
        current_stage = 'analyzing'
        try:
            if not self.transition(row, 'queued', "status = 'running', stage = 'analyzing', started_at = ?", (now(),)):
                return
            notes, quantity, effort = row['notes'], row['quantity'], row['reasoning_effort']
            pricing = row['mode'] == 'estimate'
            depth = row['analysis_depth']
            route = bom_rules.decide_routing('quote', depth, effort, pricing=pricing)
            obs.routing(route)
            drawing, prepared = pipeline.extract_and_prepare(
                pages, notes, quantity, pricing, channel, route['extractionEffort'], settings,
                catalog_prices, extended_rates, historical_prices, cancel_event)
            review = search = audit_error = None
            snippets = {}
            if route['criticEffort']:
                if not self.transition(row, 'running', "stage = 'researching'"):
                    return
                current_stage = 'researching'
                if route['research']:
                    snippets, search = web_search.search_materials(prepared[0], quantity, cancel_event=cancel_event)
                if not self.transition(row, 'running', "stage = 'auditing'"):
                    return
                current_stage = 'auditing'
                try:
                    review = pipeline.audit_and_verify(pages, drawing, *prepared[:2], snippets, notes, quantity,
                                                       pricing, critic_channel, effort, cancel_event=cancel_event, state=prepared[3])
                except pipeline.QuoteError as error:
                    pipeline.check_cancelled(cancel_event)
                    obs.critic(error, critic_channel)
                    logger.warning('AI quote critic audit degraded (status=%s)', error.status)
                    audit_error = str(error)
            if not self.transition(row, 'running', "stage = 'building'"):
                return
            current_stage = 'building'
            result, contents = pipeline.build_quote(drawing, pages, notes, quantity, pricing, settings,
                                                    channel.label, effort, catalog_prices, extended_rates,
                                                    historical_prices=historical_prices, analysis_depth=depth,
                                                    critic_model_label=row['critic_model_label'],
                                                    web_snippets_by_index=snippets, search_meta=search,
                                                    audit_review=review, prepared=prepared, audit_error=audit_error)
            pipeline.check_cancelled(cancel_event)
            page_directory.mkdir(mode=0o700)
            if pdf_extract.load_page_context(pages):
                (pages[0].parent / pdf_extract.FILE).replace(page_directory / pdf_extract.FILE)
            for page in pages:
                page.replace(page_directory / page.name)
            with obs.workbook('save', 'single', reason='temporary'):
                temporary.write_bytes(contents)
            with obs.workbook('publish', 'single'):
                os.replace(temporary, workbook)
            obs.safe(lambda: self.work.record(job_id, result, 'visual'))
            completed = self.transition(
                row, 'running',
                """status = 'completed', stage = 'completed', title = ?, result_json = ?, workbook_name = ?,
                   finished_at = ?, settings_json = ?, meta_json = ?""",
                (result['title'], json.dumps(result, ensure_ascii=False), workbook.name, now(), json.dumps(settings),
                 json.dumps({'techRequirements': result.get('techRequirements', [])}, ensure_ascii=False)),
            )
        except pipeline.JobCancelled:
            obs.emit('cancel_event', 'cancelled', source='stage')
            return
        except pipeline.QuoteError as error:
            self.fail(row, str(error), failed_stage=current_stage)
        except Exception as error:
            logger.error('AI quote processing failed (%s)', obs.exception_type(error))
            self.fail(row, FAILURE_ERROR, failed_stage=current_stage)
        finally:
            self.remove_file(temporary)
            if not completed:
                self.remove_file(workbook)
                remove_tree(page_directory, 'publish')

    def run_bom_job(self, row, pages, channel, critic, cancel_event, *, notes=None, selection=None, bypass_cache=False):
        stage = 'analyzing'
        page_directory = self.pages / row['id']
        moved_pages = False
        completed = False
        try:
            if not self.transition(row, 'queued', "status='running',stage='analyzing',started_at=?", (now(),)):
                return
            pipeline.check_cancelled(cancel_event)
            if not pages or len(pages) != row['page_count'] or any(
                    page.is_symlink() or not page.is_file() or page.name != f'page-{i}.png'
                    for i, page in enumerate(pages)):
                raise pipeline.QuoteError('图纸原始图页不完整。')
            notes = row['notes'] if notes is None else notes
            effort = row['reasoning_effort']
            def on_audit():
                nonlocal stage
                if not self.transition(row, 'running', "stage='auditing'"):
                    raise pipeline.JobCancelled
                stage = 'auditing'

            context = pdf_extract.load_page_context(pages)
            depth, user = row['analysis_depth'], row['user_id']
            obs.update(direct_reason='bypass' if bypass_cache else 'exception')
            result = None if bypass_cache else bom_extract.try_direct_bom(
                context, notes, effort, depth, cancel_event, row['id'])
            key = bom_cache.cache_key(user, selection, channel, critic, depth, effort, notes, pages, context)
            pipeline.check_cancelled(cancel_event)
            if result is None:
                result = bom_cache.lookup(self, user, key, bypass_cache, context, now())
            pipeline.check_cancelled(cancel_event)
            meta = dict(cacheKey=key, manual=False)
            visual = result is None
            path = 'visual' if visual else 'cache' if result.get('routing', {}).get('cacheHit') else 'direct'
            obs.emit('bom_decision', path=path, direct_reason=obs.capture_context().direct_reason,
                     direct_attempted=not bypass_cache, cache_hit=path == 'cache')
            if not visual:
                obs.routing(result['routing'], path)
            if visual:
                result = bom_extract.analyze(pages, notes, channel, critic, effort, depth,
                                             cancel_event, row['id'], on_audit, private=meta)
            bom_extract.assert_pure(result)
            if not self.transition(row, 'running', "stage='building'"):
                return
            stage = 'building'
            if key and visual:
                meta['visualDigest'] = bom_cache.digest(result)
            if row['project_id'] is None and context:
                meta.update(contextVersion=1, context=context, contextDigest=bom_cache.digest(context))
            pipeline.check_cancelled(cancel_event)
            if row['project_id'] is None:
                page_directory.mkdir(mode=0o700, exist_ok=True)
                moved_pages = True
                context_file = pages[0].parent / pdf_extract.FILE
                if context_file.is_file():
                    context_file.replace(page_directory / pdf_extract.FILE)
                for page in pages:
                    page.replace(page_directory / page.name)
            obs.safe(lambda: self.work.record(row['id'], result, path))
            completed = self.transition(row, 'running', """status='completed',stage='completed',title=?,result_json=?,
                                        finished_at=?,critic_model_label=?,meta_json=?""",
                                        (result['title'] if row['project_id'] is None else row['title'], json_data(result),
                                         now(), result['criticModelLabel'], json_data(meta)))
            if completed and key and visual:
                pipeline.check_cancelled(cancel_event)
                bom_cache.publish(self, row, key, context, now(), cancel_event)
        except pipeline.JobCancelled:
            obs.emit('cancel_event', 'cancelled', source='stage')
            return
        except pipeline.QuoteError as error:
            self.fail(row, str(error), failed_stage=stage)
        except Exception as error:
            logger.error('Internal BOM processing failed (%s)', obs.exception_type(error))
            self.fail(row, BOM_FAILURE_ERROR, failed_stage=stage)
        finally:
            if moved_pages and not completed:
                remove_tree(page_directory, 'publish')

    def finish(self, future, user_id, job_id, folder, *, kind='quote'):
        try:
            remove_tree(folder, 'pending')
            if kind == 'quote':
                self.prune(user_id)
            elif not user_id.startswith('internal:'):
                self.prune(user_id, kind='bom')
            if not future.cancelled() and (error := future.exception()) is not None:
                obs.unhandled(error, 'callback', 'callback')
                obs.emit('state_unknown', 'unknown', scope='single', error_code='state_unknown')
                logger.error('AI quote worker failed (%s)', obs.exception_type(error))
        except Exception as error:
            obs.unhandled(error, 'cleanup', 'cleanup')
            if not future.cancelled() and (worker_error := future.exception()) is not None:
                obs.unhandled(worker_error, 'callback', 'worker')
            logger.error('AI quote cleanup failed (%s)', obs.exception_type(error))
        finally:
            with self.futures_changed:
                self.futures.pop(job_id, None)
                self.cancel_events.pop(job_id, None)
                self.futures_changed.notify_all()

    def list(self, user_id, limit, *, kind='quote', external_project_no=None):
        ext_no = normalize_external_project_no(external_project_no, allow_blank=False)
        with self.connection() as connection:
            if ext_no is not None:
                rows = connection.execute("""
                    SELECT * FROM ai_quote_jobs WHERE user_id = ? AND job_kind = ? AND project_id IS NULL
                    AND external_project_no = ? ORDER BY created_at DESC, rowid DESC LIMIT ?
                """, (user_id, kind, ext_no, limit)).fetchall()
            else:
                rows = connection.execute("""
                    SELECT * FROM ai_quote_jobs WHERE user_id = ? AND job_kind = ? AND project_id IS NULL
                    ORDER BY created_at DESC, rowid DESC LIMIT ?
                """, (user_id, kind, limit)).fetchall()
        return [serialize(row) for row in rows]

    def get(self, user_id, job_id, *, kind='quote'):
        with self.connection() as connection:
            row = connection.execute(
                'SELECT * FROM ai_quote_jobs WHERE id = ? AND user_id = ? AND job_kind = ?', (job_id, user_id, kind),
            ).fetchone()
        if row and kind == 'bom' and row['project_id']:
            return None
        if row:
            obs.update(job_id=row['id'], project_id=row['project_id'])
        return (project_item(row) if row['project_id'] else serialize(row, detail=True)) if row else None

    def cancel(self, user_id, job_id, *, kind='quote'):
        with self.connection() as connection:
            timestamp = now()
            row = connection.execute("""
                UPDATE ai_quote_jobs SET status = 'cancelled', stage = 'cancelled',
                    finished_at = ?, updated_at = ?
                WHERE id = ? AND user_id = ? AND job_kind = ? AND project_id IS NULL
                AND status IN ('queued', 'running') RETURNING *
            """, (timestamp, timestamp, job_id, user_id, kind)).fetchone()
        if not row:
            job = self.get(user_id, job_id, kind=kind)
            obs.emit('cancel_event', 'skipped', source='finished')
            return job if job and not job.get('projectId') else None
        obs.update(job_id=row['id'])
        self.terminal(job_id, 'cancelled', cancel=obs.capture_context().request_id)
        with self.futures_changed:
            future = self.futures.get(job_id)
            if cancel_event := self.cancel_events.get(job_id):
                cancel_event.set()
        stopped = future.cancel() if future is not None else False
        obs.emit('cancel_event', 'cancelled', source='queue' if stopped else 'running' if cancel_event else 'request',
                 future_cancelled=stopped, signal_set=cancel_event is not None)
        return serialize(row, detail=True)

    @obs.revision('bom_job')
    def revise_bom_job(self, user_id, revision):
        job_id, parent = revision.jobId, revision.projectId
        conflict = '任务状态或版本已更新，请刷新后重新修订。'
        with self.job_lock(parent or job_id), self.connection() as db:
            begin_write(db)
            project = self.project_row(db, user_id, parent, 'bom') if parent else None
            row = db.execute("""SELECT * FROM ai_quote_jobs WHERE id=? AND user_id=? AND job_kind='bom'
                                AND project_id IS ?""", (job_id, user_id, parent)).fetchone()
            if row is None:
                raise pipeline.QuoteError(BOM_PROJECT_NOT_FOUND, 404)
            obs.update(job_id=row['id'], current_revision=row['revision_count'])
            if (row['status'] != 'completed' or not row['result_json']
                    or row['revision_count'] != revision.expectedRevision
                    or parent and (project['status'] not in ('completed', 'partial_failed')
                                   or self.project_worker_active(parent))):
                obs.update(revision_reason='version' if row['revision_count'] != revision.expectedRevision else
                           'in_flight' if parent and project['status'] in ACTIVE else 'status')
                raise pipeline.QuoteError(conflict, 409)
            previous = bom_extract.assert_pure(json.loads(row['result_json']))
            try:
                meta = json.loads(row['meta_json'] or '{}')
                if not isinstance(meta, dict):
                    obs.missing('bom_job', 'meta_type')
                    meta = {}
            except (ValueError, RecursionError):
                obs.missing('bom_job', 'meta')
                meta = {}
            context = []
            notes = row['notes']
            if parent:
                notes = '\n'.join(filter(None, (project['notes'], notes)))
                context = pdf_extract.load_page_context(self.project_paths([row])[job_id])
            elif meta.get('contextVersion') == 1:
                try:
                    saved = meta['context']
                    if not isinstance(saved, list) or len(saved) != row['page_count']:
                        obs.missing('bom_job', 'length_mismatch')
                    elif len(pdf_extract.encoded(saved).encode()) > pdf_extract.LIMIT:
                        obs.missing('bom_job', 'size_mismatch')
                    elif bom_cache.digest(saved) != meta['contextDigest']:
                        obs.missing('bom_job', 'digest')
                    else:
                        context = saved
                except (ValueError, TypeError, KeyError, RecursionError):
                    obs.missing('bom_job', 'meta')
            else:
                obs.missing('bom_job', 'version')
            if len(context) != row['page_count']:
                if parent:
                    obs.missing('bom_job', 'pages')
                context = []
            obs.update(revision_reason='recalculate')
            result = bom_extract.revised_result(previous, revision, context, notes,
                                                f'{job_id}:{revision.expectedRevision+1}',
                                                meta.get('manual', previous['manualReview']))
            timestamp = now()
            obs.update(revision_reason='history')
            db.execute('INSERT INTO ai_bom_revisions VALUES (?,?,?,?,?)',
                       (user_id, job_id, revision.expectedRevision, row['result_json'], timestamp))
            obs.update(revision_reason='invalidate')
            if isinstance(meta.get('cacheKey'), str):
                bom_cache.invalidate(db, user_id, meta['cacheKey'])
            else:
                db.execute('DELETE FROM ai_bom_result_cache WHERE user_id=? AND source_job_id=?', (user_id, job_id))
            obs.update(revision_reason='conditional')
            updated = db.execute("""UPDATE ai_quote_jobs SET result_json=?,title=?,revision_count=revision_count+1,
                                    updated_at=? WHERE id=? AND user_id=? AND job_kind='bom' AND project_id IS ?
                                    AND status='completed' AND revision_count=?""",
                                 (json_data(result), row['title'] if parent else result['title'], timestamp,
                                  job_id, user_id, parent, revision.expectedRevision))
            if updated.rowcount != 1:
                obs.update(revision_reason='conditional')
                raise pipeline.QuoteError(conflict, 409)
            if parent:
                obs.update(revision_reason='recalculate')
                self.store_bom_summary(db, project)
                obs.update(revision_reason='parent')
                if db.execute("""UPDATE ai_quote_projects SET revision_count=revision_count+1,updated_at=?
                                 WHERE id=? AND user_id=? AND job_kind='bom' AND revision_count=?""",
                              (timestamp, parent, user_id, project['revision_count'])).rowcount != 1:
                    obs.update(revision_reason='parent')
                    raise pipeline.QuoteError(conflict, 409)
                project = self.project_row(db, user_id, parent, 'bom')
                response = self.project_view(project, self.project_items(db, project))
            else:
                response = serialize(db.execute('SELECT * FROM ai_quote_jobs WHERE id=?', (job_id,)).fetchone(), True)
            obs.update(revision_reason='transaction')
            bom_extract.assert_pure(response)
        obs.emit('cache_event', op='invalidate', reason='revision')
        return response

    def list_bom_jobs(self, caller_user_id, limit, *, external_project_no=None):
        return self.list(caller_user_id, limit, kind='bom', external_project_no=external_project_no)

    def get_bom_job(self, caller_user_id, job_id):
        return self.get(caller_user_id, job_id, kind='bom')

    def cancel_bom_job(self, caller_user_id, job_id):
        return self.cancel(caller_user_id, job_id, kind='bom')

    def delete_bom_job(self, caller_user_id, job_id):
        return self.delete(caller_user_id, job_id, kind='bom')

    def workbook_path(self, name, job_id):
        if not name or name != f'{job_id}.xlsx' or Path(name).name != name:
            return None
        candidate = self.workbooks / name
        return candidate if candidate.resolve().parent == self.workbooks.resolve() else None

    def read_workbook(self, user_id, job_id):
        job = self.get(user_id, job_id)
        if job and (project_id := job.get('projectId')):
            with self.job_lock(project_id), self.connection() as connection:
                project = self.project_row(connection, user_id, project_id)
                row = next((item for item in self.project_items(connection, project) if item['id'] == job_id), None)
                if not row or not row['result_json'] or not project['settings_json']:
                    return None
                result = json.loads(row['result_json'])
                pages = self.project_paths([row])[job_id]
                _, contents = pipeline.refresh_project_result(result, result['quantity'], pages, json.loads(project['settings_json']))
                return io.BytesIO(contents), f'子图-{job_id}-内部复核.xlsx'
        with self.job_lock(job_id):
            return self.read_workbook_locked(user_id, job_id)

    def read_workbook_locked(self, user_id, job_id):
        with self.connection() as connection:
            row = connection.execute("""
                SELECT workbook_name, quantity, mode, model_key FROM ai_quote_jobs
                WHERE id = ? AND user_id = ? AND job_kind = 'quote' AND status = 'completed'
            """, (job_id, user_id)).fetchone()
        if row and (path := self.workbook_path(row['workbook_name'], job_id)):
            try:
                # Release the file handle before sending so history can be deleted on Windows.
                with obs.workbook('read', 'single'):
                    contents = io.BytesIO(path.read_bytes())
            except FileNotFoundError:
                return None
            kind = '估价' if row['mode'] == 'estimate' else 'BOM'
            return contents, f"线束{kind}-内部复核-{row['quantity']}件-{row['model_key']}.xlsx"
        with obs.workbook('read', 'single', reason='missing'):
            pass
        return None

    @obs.revision('quote_job')
    def revise(self, user_id, job_id, payload, fallback_settings):
        job = self.get(user_id, job_id)
        if job and (project_id := job.get('projectId')):
            with self.job_lock(project_id):
                return self.publish_project(user_id, project_id, child_revision=(job_id, payload))
        with self.job_lock(job_id):
            with self.connection() as connection:
                row = connection.execute(
                    "SELECT * FROM ai_quote_jobs WHERE id = ? AND user_id = ? AND job_kind = 'quote'", (job_id, user_id),
                ).fetchone()
            if not row:
                raise pipeline.QuoteError('未找到该拆图任务。', 404)
            obs.update(current_revision=row['revision_count'])
            if row['status'] != 'completed':
                obs.update(revision_reason='status')
                raise pipeline.QuoteError('只有已完成的拆图任务可以修订。', 409)
            if not (workbook := self.workbook_path(row['workbook_name'], job_id)):
                obs.update(revision_reason='workbook_path')
                raise pipeline.QuoteError('该任务的工作簿路径无效。', 409)
            if not row['settings_json']:
                obs.missing('quote_job', 'settings')
            settings = json.loads(row['settings_json']) if row['settings_json'] else fallback_settings()
            original = json.loads(row['result_json'])
            original['revisionCount'] = row['revision_count']
            if row['meta_json']:
                original.update(json.loads(row['meta_json']))
            pages = sorted((self.pages / job_id).glob('page-*.png'))
            if not pages:
                obs.missing('quote_job', 'pages')
            result, contents = pipeline.rebuild_quote(payload, original, pages, settings, self.extended_rates())
            revision = result['revisionCount']
            temporary = workbook.with_suffix(f'.revision-{revision}.tmp')
            backup = workbook.with_suffix(f'.revision-{revision}.bak')
            replaced = False
            try:
                with obs.workbook('save', 'single', reason='temporary'):
                    temporary.write_bytes(contents)
                if workbook.exists():
                    with obs.workbook('publish', 'single', reason='hardlink'):
                        os.link(workbook, backup)
                timestamp = now()
                with self.connection() as connection:
                    connection.execute("""
                        INSERT OR IGNORE INTO ai_quote_revisions
                            (user_id, job_id, revision, previous_result_json, revised_at)
                        VALUES (?, ?, ?, ?, ?)
                    """, (user_id, job_id, row['revision_count'], row['result_json'], timestamp))
                    updated = connection.execute("""
                        UPDATE ai_quote_jobs SET title = ?, quantity = ?, result_json = ?, revision_count = ?,
                            updated_at = ?, settings_json = ?
                        WHERE id = ? AND user_id = ? AND job_kind = 'quote' RETURNING *
                    """, (result['title'], result['quantity'], json.dumps(result, ensure_ascii=False),
                          revision, timestamp, json.dumps(settings), job_id, user_id)).fetchone()
                    with obs.workbook('publish', 'single'):
                        os.replace(temporary, workbook)
                    replaced = True
            except Exception:
                if replaced:
                    if backup.exists():
                        with obs.workbook('restore', 'single'):
                            os.replace(backup, workbook)
                    else:
                        self.remove_file(workbook)
                self.remove_file(backup)
                raise
            finally:
                self.remove_file(temporary)
            self.remove_file(backup)
            return serialize(updated, detail=True)

    def delete(self, user_id, job_id, *, kind='quote'):
        with self.job_lock(job_id):
            return self.delete_locked(user_id, job_id, kind=kind)

    def delete_locked(self, user_id, job_id, *, kind='quote'):
        with self.connection() as connection:
            row = connection.execute("""
                DELETE FROM ai_quote_jobs WHERE id = ? AND user_id = ? AND job_kind = ? AND project_id IS NULL
                AND status NOT IN ('queued', 'running') RETURNING id, workbook_name
            """, (job_id, user_id, kind)).fetchone()
            if not row:
                return 409 if connection.execute("""
                    SELECT 1 FROM ai_quote_jobs WHERE id = ? AND user_id = ? AND job_kind = ? AND project_id IS NULL
                """, (job_id, user_id, kind)).fetchone() else 404
            if kind == 'bom':
                bom_cache.forget(connection, user_id, job_id)
                connection.execute('DELETE FROM ai_bom_revisions WHERE user_id = ? AND job_id = ?', (user_id, job_id))
            else:
                connection.execute('DELETE FROM ai_quote_revisions WHERE user_id = ? AND job_id = ?', (user_id, job_id))
        obs.update(job_id=row['id'])
        if kind == 'bom':
            obs.emit('cache_event', op='forget', reason='delete')
            remove_tree(self.pages / row['id'], 'pages')
        if kind == 'quote':
            self.remove_workbook(row)
        return 200

    def read_page(self, user_id, job_id, page_index, *, kind='quote'):
        if not isinstance(job_id, str) or not re.fullmatch(r'[a-f0-9]{32}', job_id):
            return None
        if type(page_index) is not int or not 0 <= page_index < pipeline.MAX_PAGES:
            raise pipeline.QuoteError('页码无效。', 400)
        with self.connection() as connection:
            row = connection.execute(
                'SELECT id, page_count, status, project_id FROM ai_quote_jobs WHERE id = ? AND user_id = ? AND job_kind = ?',
                (job_id, user_id, kind),
            ).fetchone()
        if not row:
            return None
        if page_index >= row['page_count']:
            raise pipeline.QuoteError('页码超出该任务总页数。', 404)
        with self.job_lock(row['id']):
            folder = self.pages / row['id']
            target = folder / f'page-{page_index}.png'
            if target.is_symlink() or not target.is_file() or target.resolve().parent != folder.resolve():
                if row['project_id'] is None and row['status'] in ACTIVE:
                    raise pipeline.QuoteError('任务仍在解析中，请稍后查看渲染图页。', 409)
                raise pipeline.QuoteError('未找到该任务的渲染图页（可能为旧版历史记录）。', 404)
            data = target.read_bytes()
        return io.BytesIO(data), f'page-{page_index + 1}.png'

    def list_revisions(self, user_id, job_id, *, kind='quote'):
        if not isinstance(job_id, str) or not re.fullmatch(r'[a-f0-9]{32}', job_id):
            return None
        table = 'ai_bom_revisions' if kind == 'bom' else 'ai_quote_revisions'
        with self.connection() as connection:
            row = connection.execute(
                'SELECT id, revision_count FROM ai_quote_jobs WHERE id = ? AND user_id = ? AND job_kind = ?',
                (job_id, user_id, kind),
            ).fetchone()
            if not row:
                return None
            rows = connection.execute(
                f'SELECT revision, previous_result_json, revised_at FROM {table} WHERE user_id = ? AND job_id = ? ORDER BY revision ASC',
                (user_id, job_id),
            ).fetchall()
        revisions = []
        for entry in rows:
            parsed = json.loads(entry['previous_result_json'])
            if kind == 'bom':
                parsed = bom_extract.assert_pure(bom_extract.pure(parsed))
            revisions.append({
                'revision': entry['revision'],
                'revisedAt': entry['revised_at'],
                'result': parsed,
            })
        response = {
            'jobId': row['id'],
            'currentRevision': row['revision_count'],
            'revisions': revisions,
        }
        return bom_extract.assert_pure(response) if kind == 'bom' else response

    def prune(self, user_id, *, kind='quote'):
        with self.connection() as connection:
            rows = connection.execute("""
                SELECT id FROM ai_quote_jobs WHERE user_id = ? AND job_kind = ? AND project_id IS NULL
                AND status NOT IN ('queued', 'running')
                ORDER BY created_at DESC, rowid DESC LIMIT -1 OFFSET 50
            """, (user_id, kind)).fetchall()
        for row in rows:
            with obs.bind_context(job_id=row['id']):
                removed = self.delete(user_id, row['id'], kind=kind) == 200
                cleanup('prune', removed=int(removed), failed=int(not removed))

    def remove_workbook(self, row):
        path = self.workbook_path(row['workbook_name'], row['id'])
        if path:
            self.remove_file(path)
        remove_tree(self.pages / row['id'], 'pages')

    @staticmethod
    def remove_file(path):
        kind = 'temporary' if path.suffix == '.tmp' else 'backup' if path.suffix == '.bak' else 'workbooks'
        try:
            path.unlink()
        except FileNotFoundError:
            cleanup(kind, missing=1)
        except OSError as error:
            cleanup(kind, failed=1, error=error)
            logger.error('AI quote file cleanup failed (%s)', obs.exception_type(error))
        else:
            cleanup(kind, removed=1)

    def wait_for_idle(self, timeout=10):
        with self.futures_changed:
            return self.futures_changed.wait_for(lambda: not self.futures, timeout)

    def record_pdf_archives(self, connection, captured_pdfs, *, source, job_id, project_id, ref_code,
                            user_id, actor_meta, submitted_at):
        if not captured_pdfs:
            return []
        meta = actor_meta if isinstance(actor_meta, dict) else {}
        uploader_name = str(meta.get('name') or '').strip()[:160]
        uploader_email = str(meta.get('email') or '').strip()[:254]
        uploader_role = str(meta.get('role') or (user_id if user_id.startswith('internal:') else '')).strip()[:80]
        archive_ids = []
        for item in captured_pdfs:
            local_path = pdf_archive.persist_original_file(self.originals, item)
            archive_id = uuid4().hex
            row = connection.execute("""
                INSERT INTO ai_quote_pdf_archives (
                    id, source, job_id, project_id, ref_code, file_index, original_name, mime_type,
                    sha256, size_bytes, local_path, uploader_user_id, uploader_name,
                    uploader_email, uploader_role, submitted_at, archive_status, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', ?)
                ON CONFLICT (source, job_id, file_index) DO NOTHING
                RETURNING id
            """, (
                archive_id, source, job_id, project_id, str(ref_code or '')[:120], item.file_index,
                item.original_name, item.mime_type, item.sha256, item.size_bytes, local_path,
                user_id, uploader_name, uploader_email, uploader_role, submitted_at, submitted_at,
            )).fetchone()
            if row:
                archive_ids.append(row['id'])
        return archive_ids

    def enqueue_pdf_archives(self, archive_ids):
        if not archive_ids or pdf_archive.remote_archive_config() is None:
            return
        for archive_id in archive_ids:
            try:
                self.archive_executor.submit(self._sync_pdf_archive, archive_id)
            except RuntimeError as error:
                logger.warning('PDF archive enqueue skipped (%s)', type(error).__name__)

    def requeue_pending_archives(self):
        if pdf_archive.remote_archive_config() is None:
            return 0
        with self.connection() as connection:
            rows = connection.execute("""
                SELECT id FROM ai_quote_pdf_archives
                WHERE archive_status IN ('pending', 'failed') AND attempts < ?
                ORDER BY submitted_at ASC LIMIT 50
            """, (pdf_archive.MAX_ARCHIVE_ATTEMPTS,)).fetchall()
        archive_ids = [row['id'] for row in rows]
        self.enqueue_pdf_archives(archive_ids)
        return len(archive_ids)

    def retry_pdf_archives(self, archive_id=None):
        timestamp = now()
        if archive_id is not None:
            if not isinstance(archive_id, str) or not re.fullmatch(r'[a-f0-9]{32}', archive_id):
                return None
            with self.connection() as connection:
                row = connection.execute(
                    'SELECT id, archive_status FROM ai_quote_pdf_archives WHERE id = ?',
                    (archive_id,),
                ).fetchone()
                if not row:
                    return None
                if row['archive_status'] == 'archived':
                    return {'queued': 0, 'alreadyArchived': True}
                connection.execute("""
                    UPDATE ai_quote_pdf_archives
                    SET attempts = 0, archive_status = 'pending', last_error = NULL, updated_at = ?
                    WHERE id = ?
                """, (timestamp, archive_id))
            self.enqueue_pdf_archives([archive_id])
            return {'queued': 1}
        with self.connection() as connection:
            rows = connection.execute("""
                SELECT id FROM ai_quote_pdf_archives
                WHERE archive_status IN ('pending', 'failed')
                ORDER BY attempts ASC, submitted_at ASC LIMIT 50
            """).fetchall()
            archive_ids = [row['id'] for row in rows]
            if archive_ids:
                placeholders = ','.join('?' for _ in archive_ids)
                connection.execute(
                    f"""UPDATE ai_quote_pdf_archives
                        SET attempts = 0, archive_status = 'pending', last_error = NULL, updated_at = ?
                        WHERE id IN ({placeholders})""",
                    (timestamp, *archive_ids),
                )
        self.enqueue_pdf_archives(archive_ids)
        return {'queued': len(archive_ids)}

    def _sync_pdf_archive(self, archive_id):
        config = pdf_archive.remote_archive_config()
        if config is None:
            return
        endpoint, secret = config
        with self.connection() as connection:
            row = connection.execute('SELECT * FROM ai_quote_pdf_archives WHERE id = ?', (archive_id,)).fetchone()
        if not row or row['archive_status'] == 'archived' or row['attempts'] >= pdf_archive.MAX_ARCHIVE_ATTEMPTS:
            return
        file_path = self.originals / row['local_path']
        if not file_path.is_file():
            with self.connection() as connection:
                connection.execute(
                    "UPDATE ai_quote_pdf_archives SET archive_status='failed', attempts=attempts+1, last_error=?, updated_at=? WHERE id=?",
                    ('local_original_missing', now(), archive_id),
                )
            return
        try:
            result = pdf_archive.upload_archive_to_bridge(endpoint, secret, dict(row), file_path)
            timestamp = now()
            if result.get('archived') is True:
                with self.connection() as connection:
                    connection.execute("""
                        UPDATE ai_quote_pdf_archives
                        SET archive_status='archived', remote_file_id=?, remote_path=?, archived_at=?,
                            attempts=attempts+1, last_error=NULL, updated_at=?
                        WHERE id=?
                    """, (result.get('externalFileId'), result.get('externalPath'), timestamp, timestamp, archive_id))
            else:
                with self.connection() as connection:
                    connection.execute("""
                        UPDATE ai_quote_pdf_archives
                        SET archive_status='pending', attempts=attempts+1, last_error=?, updated_at=?
                        WHERE id=?
                    """, ('remote_pending_config', timestamp, archive_id))
        except Exception as error:
            with self.connection() as connection:
                connection.execute("""
                    UPDATE ai_quote_pdf_archives
                    SET archive_status='failed', attempts=attempts+1, last_error=?, updated_at=?
                    WHERE id=?
                """, (pdf_archive.sanitize_error(error), now(), archive_id))
            logger.warning('PDF archive sync failed (%s)', type(error).__name__)

    def list_pdf_archives(self, user_id, *, is_admin=False, limit=50, source=None, job_id=None,
                          project_id=None, ref_code=None, query=None, status=None):
        capped = max(1, min(100, int(limit)))
        clauses = []
        params = []
        if not is_admin:
            clauses.append('uploader_user_id = ?')
            params.append(user_id)
        if source is not None and source != '':
            if source not in ('ai_quote', 'ai_bom', 'internal_bom'):
                raise pipeline.QuoteError('原件来源筛选参数无效。', 400)
            clauses.append('source = ?')
            params.append(source)
        if status is not None and status != '':
            if status not in ('pending', 'archived', 'failed'):
                raise pipeline.QuoteError('归档状态筛选参数无效。', 400)
            clauses.append('archive_status = ?')
            params.append(status)
        if job_id is not None and job_id.strip():
            clauses.append('job_id = ?')
            params.append(job_id.strip())
        if project_id is not None and project_id.strip():
            clauses.append('project_id = ?')
            params.append(project_id.strip())
        if ref_code is not None and ref_code.strip():
            clauses.append('ref_code = ?')
            params.append(ref_code.strip())
        if query is not None and query.strip():
            escaped = query.strip().replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_')
            pattern = f'%{escaped}%'
            clauses.append(
                "(LOWER(original_name) LIKE LOWER(?) ESCAPE '\\' "
                "OR LOWER(uploader_name) LIKE LOWER(?) ESCAPE '\\' "
                "OR LOWER(uploader_email) LIKE LOWER(?) ESCAPE '\\' "
                "OR LOWER(ref_code) LIKE LOWER(?) ESCAPE '\\' "
                "OR LOWER(sha256) LIKE LOWER(?) ESCAPE '\\')"
            )
            params.extend([pattern] * 5)
        where_sql = f"WHERE {' AND '.join(clauses)}" if clauses else ''
        params.append(capped)
        with self.connection() as connection:
            rows = connection.execute(
                f'SELECT * FROM ai_quote_pdf_archives {where_sql} ORDER BY submitted_at DESC, id DESC LIMIT ?',
                tuple(params),
            ).fetchall()
        items = []
        for row in rows:
            file_path = self.originals / row['local_path']
            items.append({
                'id': row['id'],
                'source': row['source'],
                'jobId': row['job_id'],
                'projectId': row['project_id'],
                'refCode': row['ref_code'],
                'fileIndex': row['file_index'],
                'originalName': row['original_name'],
                'mimeType': row['mime_type'],
                'sha256': row['sha256'],
                'sizeBytes': row['size_bytes'],
                'uploaderUserId': row['uploader_user_id'],
                'uploaderName': row['uploader_name'],
                'uploaderEmail': row['uploader_email'],
                'uploaderRole': row['uploader_role'],
                'submittedAt': row['submitted_at'],
                'archiveStatus': row['archive_status'],
                'remoteFileId': row['remote_file_id'],
                'remotePath': row['remote_path'],
                'archivedAt': row['archived_at'],
                'attempts': row['attempts'],
                'lastError': row['last_error'],
                'hasLocalOriginal': file_path.is_file(),
            })
        return items

    def read_pdf_original(self, user_id, archive_id, *, is_admin=False):
        if not isinstance(archive_id, str) or not re.fullmatch(r'[a-f0-9]{32}', archive_id):
            return None
        with self.connection() as connection:
            if is_admin:
                row = connection.execute('SELECT * FROM ai_quote_pdf_archives WHERE id = ?', (archive_id,)).fetchone()
            else:
                row = connection.execute(
                    'SELECT * FROM ai_quote_pdf_archives WHERE id = ? AND uploader_user_id = ?',
                    (archive_id, user_id),
                ).fetchone()
        if not row:
            return None
        target = self.originals / row['local_path']
        if target.is_symlink() or target.resolve().parent != self.originals.resolve():
            return None
        if target.is_file():
            return io.BytesIO(target.read_bytes()), row['original_name'], row['mime_type']
        if row['archive_status'] == 'archived' and row['remote_file_id']:
            config = pdf_archive.remote_archive_config()
            if config is not None:
                endpoint, secret = config
                try:
                    remote_bytes = pdf_archive.download_archive_from_bridge(endpoint, secret, dict(row))
                    return io.BytesIO(remote_bytes), row['original_name'], row['mime_type']
                except Exception as error:
                    logger.warning('PDF archive remote fetch failed (%s)', type(error).__name__)
        return None

    def close(self):
        self.executor.shutdown(wait=True)
        self.archive_executor.shutdown(wait=True)
        obs.release(self.sink)
        self.sink = None
