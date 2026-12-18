"""Process-local workers and durable AI quote job history."""
import io
import json
import logging
import os
import re
import shutil
import sqlite3
import tempfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing, contextmanager
from dataclasses import replace
from datetime import datetime, timezone
from decimal import Decimal
from pathlib import Path
from typing import Literal
from threading import Condition, Event, Lock
from uuid import uuid4

from pydantic import Field, ValidationError

from . import bom_extract, bom_cache, pipeline, web_search, bom_rules, pdf_extract, material_identity

logger = logging.getLogger(__name__)
render_lock = Lock()
ACTIVE = ('queued', 'running')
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


def serialize(row, detail=False):
    fields = {
        'id': 'id', 'title': 'title', 'pageCount': 'page_count', 'quantity': 'quantity',
        'mode': 'mode', 'modelKey': 'model_key', 'modelLabel': 'model_label',
        'analysisDepth': 'analysis_depth', 'criticModelKey': 'critic_model_key',
        'criticModelLabel': 'critic_model_label', 'reasoningEffort': 'reasoning_effort', 'status': 'status', 'stage': 'stage',
        'createdAt': 'created_at', 'startedAt': 'started_at', 'finishedAt': 'finished_at',
        'updatedAt': 'updated_at', 'revisionCount': 'revision_count', 'failedStage': 'failed_stage',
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


FINISHING_NAMES = tuple(pipeline.BASELINE['finishingByLengthMm']['500'])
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


class JobStore:
    def __init__(self, directory=None):
        self.job_locks = [Lock() for _ in range(64)]
        self.directory = Path(directory) if directory is not None else data_directory()
        try:
            self.initialize()
        except (OSError, sqlite3.OperationalError) as error:
            code = getattr(error, 'sqlite_errorcode', 0) & 0xff
            write_errors = (sqlite3.SQLITE_READONLY, sqlite3.SQLITE_CANTOPEN, sqlite3.SQLITE_PERM,
                            sqlite3.SQLITE_FULL, sqlite3.SQLITE_IOERR)
            if directory is not None or (isinstance(error, sqlite3.OperationalError) and code not in write_errors):
                raise
            logger.warning('AI quote state directory is unavailable; using temporary storage')
            self.directory = Path(tempfile.gettempdir()) / 'wire-harness-ai-quote'
            self.initialize()

        self.worker_count = configured_int('AI_QUOTE_MAX_CONCURRENT_JOBS', 4, 8)
        self.project_concurrency = configured_int('AI_QUOTE_PROJECT_MAX_CONCURRENCY', 2, 8)
        self.user_limit = configured_int('AI_QUOTE_MAX_USER_ACTIVE_JOBS', 2)
        self.active_limit = configured_int('AI_QUOTE_MAX_ACTIVE_JOBS', 8)
        self.internal_active_limit = configured_int('AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS', 4)
        self.executor = ThreadPoolExecutor(max_workers=self.worker_count, thread_name_prefix='ai-quote')
        self.admission_lock = Lock()
        self.futures_changed = Condition()
        self.reserved = Counter()
        self.internal_reserved = 0
        self.futures = {}
        self.cancel_events = {}

    @contextmanager
    def connection(self):
        with closing(sqlite3.connect(self.directory / 'jobs.db', timeout=30)) as connection:
            connection.row_factory = sqlite3.Row
            with connection:
                yield connection

    def initialize(self):
        self.workbooks = self.directory / 'workbooks'
        self.pending = self.directory / 'pending'
        self.pages = self.directory / 'pages'
        self.directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.workbooks.mkdir(mode=0o700, exist_ok=True)
        self.pending.mkdir(mode=0o700, exist_ok=True)
        self.pages.mkdir(mode=0o700, exist_ok=True)
        with tempfile.TemporaryFile(dir=self.workbooks):
            pass
        with self.connection() as connection:
            connection.execute('PRAGMA journal_mode=WAL')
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
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_quote_projects_user_created ON ai_quote_projects(user_id, created_at DESC)')
            connection.execute('CREATE INDEX IF NOT EXISTS idx_ai_quote_jobs_project_order ON ai_quote_jobs(project_id, item_order)')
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
            connection.execute('CREATE TABLE IF NOT EXISTS ai_quote_kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)')
            if connection.execute("""
                INSERT OR IGNORE INTO ai_quote_kv (key, value) VALUES ('extended_rates_seeded', '1')
            """).rowcount:
                self.write_rates(connection, pipeline.baseline_extended_rates().values(), None)
            timestamp = now()
            recovered = connection.execute("""
                UPDATE ai_quote_jobs SET status = 'failed', failed_stage = stage, stage = 'failed', error = ?,
                    finished_at = ?, updated_at = ? WHERE status IN ('queued', 'running')
                RETURNING id, user_id, project_id, job_kind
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
            for project in restarted_projects:
                if project['job_kind'] == 'bom':
                    summary = self.store_bom_summary(connection, project)
                    if summary['itemCount'] > 0 and summary['completedCount'] == summary['itemCount']:
                        connection.execute("""
                            UPDATE ai_quote_projects SET status='completed', stage='completed', error=NULL
                            WHERE id=? AND job_kind='bom'
                        """, (project['id'],))
            retained = {row[0] for row in connection.execute('SELECT id FROM ai_quote_jobs WHERE project_id IS NOT NULL')}
            project_revisions = {f"project-{row['id']}": row['revision_count'] for row in connection.execute(
                "SELECT id, revision_count FROM ai_quote_projects WHERE job_kind = 'quote'")}
            completed = {row['id']: row['revision_count'] for row in connection.execute(
                "SELECT id, revision_count FROM ai_quote_jobs WHERE status = 'completed' AND job_kind = 'quote'"
            )}
        for folder in self.pages.iterdir():
            if folder.is_dir() and folder.name not in completed and folder.name not in retained:
                shutil.rmtree(folder, ignore_errors=True)
        revisions = {**completed, **project_revisions}
        for backup in self.workbooks.glob('*.revision-*.bak'):
            job_id, revision = backup.stem.split('.revision-', 1)
            if job_id in revisions and revision.isdecimal() and revisions[job_id] < int(revision):
                os.replace(backup, self.workbooks / f'{job_id}.xlsx')
            else:
                self.remove_file(backup)
        for temporary in self.workbooks.glob('*.revision-*.tmp'):
            self.remove_file(temporary)
        for folder in self.pending.glob('ai_quote_*'):
            shutil.rmtree(folder, ignore_errors=True)
        for row in recovered:
            if row['project_id'] is not None or row['job_kind'] != 'quote':
                continue
            job_id = row['id']
            if path := self.workbook_path(f'{job_id}.xlsx', job_id):
                self.remove_file(path)
                self.remove_file(path.with_suffix('.tmp'))
        for user_id in {row['user_id'] for row in recovered if row['project_id'] is None and row['job_kind'] == 'quote'}:
            self.prune(user_id)

    def job_lock(self, job_id):
        return self.job_locks[hash(job_id) % len(self.job_locks)]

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

    def list_projects(self, user_id, limit, *, kind='quote'):
        with self.connection() as connection:
            rows = connection.execute("""
                SELECT * FROM ai_quote_projects WHERE user_id = ? AND job_kind = ? ORDER BY created_at DESC, rowid DESC LIMIT ?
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
        resolve = bom_extract.resolve_models if bom else self.project_models
        channel, critic = resolve(options.modelKey, options.analysisDepth, options.criticModelKey)
        model_key = channel.key if bom else options.modelKey
        critic_key = (critic.key if critic else options.criticModelKey) if bom else options.criticModelKey
        project_id, timestamp = uuid4().hex, now()
        with self.connection() as connection:
            row = connection.execute("""
                INSERT INTO ai_quote_projects (id,user_id,name,quantity_mode,set_quantity,notes,mode,model_key,
                    model_label,reasoning_effort,analysis_depth,critic_model_key,critic_model_label,
                    status,stage,created_at,updated_at,job_kind,settings_json)
                VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,'draft','draft',?,?,?,?) RETURNING *
            """, (project_id, user_id, name, options.quantityMode, options.setQuantity, options.notes.strip(),
                  'bom' if bom else options.mode, model_key, channel.label, options.reasoningEffort, options.analysisDepth,
                  critic_key, critic.label if critic else None, timestamp, timestamp, kind,
                  json_data({'modelKey': options.modelKey, 'criticModelKey': options.criticModelKey,
                             'reasoningEffort': options.reasoningEffort}) if bom else None)).fetchone()
        return self.project_view(row, [])

    @staticmethod
    def project_models(model, depth, critic_key):
        channel = pipeline.load_channel(model)
        critic = None
        if depth == 'deep':
            critic = channel if critic_key == 'same' else pipeline.load_channel(critic_key)
        return channel, critic

    def upload_project_item(self, user_id, project_id, files, metadata, *, kind='quote'):
        with self.job_lock(project_id):
            return self.upload_project_item_locked(user_id, project_id, files, metadata, kind=kind)

    def upload_project_item_locked(self, user_id, project_id, files, metadata, *, kind='quote'):
        client_id, order, part, title, notes, per_set, quantity, included = metadata
        job_id = uuid4().hex
        target = self.pages / job_id
        moved = False

        def check_upload(connection):
            order = metadata[1]
            project = self.project_row(connection, user_id, project_id, kind)
            items = self.project_items(connection, project)
            if existing := next((row for row in items if row['client_item_id'] == client_id), None):
                return project, items, order, existing
            if project['status'] != 'draft':
                raise pipeline.QuoteError('仅草稿项目可以上传子图。', 409)
            if len(items) >= 30:
                raise pipeline.QuoteError('每个项目最多上传 30 张子图。', 400)
            if order is None:
                greatest = max((row['item_order'] for row in items), default=0)
                if greatest >= 1000000:
                    raise pipeline.QuoteError('请指定有效的子图顺序。', 400)
                order = greatest + 1
            if any(row['item_order'] == order for row in items):
                raise pipeline.QuoteError('该子图顺序已被占用。', 409)
            if not files:
                raise pipeline.QuoteError('请上传至少一份子图文件。', 400)
            return project, items, order, None

        try:
            with self.connection() as connection:
                *_, existing = check_upload(connection)
                if existing:
                    return project_item(existing), 200
            with tempfile.TemporaryDirectory(prefix='ai_quote_', dir=self.pending) as folder:
                rendered = Path(folder) / 'rendered'
                rendered.mkdir()
                with render_lock:
                    pages = pipeline.render_pages(files, rendered)
                with self.connection() as connection:
                    connection.execute('BEGIN IMMEDIATE')
                    project, items, order, existing = check_upload(connection)
                    if existing:
                        return project_item(existing), 200
                    rendered.replace(target)
                    moved = True
                    timestamp = now()
                    row = connection.execute("""
                        INSERT INTO ai_quote_jobs (id,user_id,title,file_names_json,page_count,notes,quantity,mode,
                            model_key,model_label,reasoning_effort,analysis_depth,critic_model_key,critic_model_label,
                            status,stage,created_at,updated_at,project_id,item_order,part_no,qty_per_set,included,client_item_id,job_kind)
                        VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,'draft','draft',?,?,?,?,?,?,?,?,?) RETURNING *
                    """, (job_id,user_id,title,json_data([upload.filename for upload in files]),len(pages),notes,
                          quantity,project['mode'],project['model_key'],project['model_label'],project['reasoning_effort'],
                          project['analysis_depth'],project['critic_model_key'],project['critic_model_label'],
                          timestamp,timestamp,project_id,order,part,per_set,included,client_id,kind)).fetchone()
                    connection.execute('UPDATE ai_quote_projects SET item_count = ?, updated_at = ? WHERE id = ? AND job_kind = ?',
                                       (len(items) + 1, timestamp, project_id, kind))
            return project_item(row), 201
        except BaseException:
            if moved:
                shutil.rmtree(target, ignore_errors=True)
            raise

    def remove_project_item(self, user_id, project_id, job_id, *, kind='quote'):
        with self.job_lock(project_id):
            with self.connection() as connection:
                connection.execute('BEGIN IMMEDIATE')
                project = self.project_row(connection, user_id, project_id, kind)
                if job_id not in {item['id'] for item in self.project_items(connection, project)}:
                    raise pipeline.QuoteError(BOM_PROJECT_NOT_FOUND if kind == 'bom' else PROJECT_NOT_FOUND, 404)
                if project['status'] != 'draft':
                    raise pipeline.QuoteError('仅草稿项目可以移除子图。', 409)
                if kind == 'bom':
                    bom_cache.forget(connection, user_id, job_id)
                connection.execute('DELETE FROM ai_quote_jobs WHERE id = ? AND project_id = ? AND user_id = ? AND job_kind = ?',
                                   (job_id, project_id, user_id, kind))
                connection.execute('UPDATE ai_quote_projects SET item_count = item_count - 1, updated_at = ? WHERE id = ? AND job_kind = ?',
                                   (now(), project_id, kind))
            shutil.rmtree(self.pages / job_id, ignore_errors=True)
            return self.get_project(user_id, project_id, kind=kind)

    def check_quota(self, connection, user_id, kind='quote'):
        internal_bom = kind == 'bom' and user_id.startswith('internal:')
        total, own = connection.execute("""
            SELECT COUNT(*), COUNT(CASE WHEN user_id = ? THEN 1 END) FROM (
                SELECT user_id, job_kind FROM ai_quote_jobs WHERE project_id IS NULL AND status IN ('queued','running')
                UNION ALL SELECT user_id, job_kind FROM ai_quote_projects WHERE status IN ('queued','running')
            ) WHERE (job_kind = 'bom' AND user_id GLOB 'internal:*') = ?
        """, (user_id, internal_bom)).fetchone()
        if internal_bom:
            if total + self.internal_reserved >= self.internal_active_limit:
                raise pipeline.QuoteError('内部 BOM 任务队列已满，请稍后再提交。', 429)
            return
        if own + self.reserved[user_id] >= self.user_limit:
            raise pipeline.QuoteError('你的拆图任务已达并发上限，请等待完成或取消后再提交。', 429)
        if total + self.reserved.total() >= self.active_limit:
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
            with self.admission_lock, self.connection() as connection:
                connection.execute('BEGIN IMMEDIATE')
                current = self.project_row(connection, user_id, project_id, kind)
                current_items = self.project_items(connection, current)
                if current['status'] != project['status'] or [tuple(row) for row in current_items] != [tuple(row) for row in items]:
                    raise pipeline.QuoteError('项目已更新，请刷新后重试。', 409)
                self.check_quota(connection, user_id, kind)
                timestamp = now()
                connection.execute("""
                    UPDATE ai_quote_projects SET status='queued',stage='queued',error=NULL,finished_at=NULL,
                        settings_json=?,updated_at=?, started_at=NULL, workbook_name=NULL, summary_json=NULL,
                        failed_count=failed_count-? WHERE id=? AND job_kind=?
                """, (settings_json, timestamp, sum(row['status'] == 'failed' for row in selected), project_id, kind))
                connection.executemany("""
                    UPDATE ai_quote_jobs SET status='queued',stage='queued',reasoning_effort=?,error=NULL,
                        result_json=NULL,failed_stage=NULL,started_at=NULL,finished_at=NULL,updated_at=?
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
            try:
                with self.futures_changed:
                    self.cancel_events[project_id] = event
                    future = self.executor.submit(worker, user_id, project_id, *args, event)
                    self.futures[project_id] = future
                future.add_done_callback(lambda finished: self.finish_project(finished, project_id))
            except RuntimeError:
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
            logger.error('AI quote project worker failed (%s)', type(error).__name__)

    def project_stage(self, user_id, project_id, stage, *, kind='quote'):
        with self.connection() as connection:
            return connection.execute("""
                UPDATE ai_quote_projects SET stage=?, status='running', started_at=COALESCE(started_at,?), updated_at=?
                WHERE id=? AND user_id=? AND job_kind=? AND status IN ('queued','running')
            """, (stage, now(), now(), project_id, user_id, kind)).rowcount == 1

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
                    return None
                except Exception as error:
                    self.fail(row, str(error) if isinstance(error, pipeline.QuoteError) else FAILURE_ERROR, 'analyzing')
                    self.refresh_project_counts(project_id)
                    return None

            with ThreadPoolExecutor(max_workers=self.project_concurrency) as pool:
                for extracted in pool.map(extract_item, [row for row in items if row['status'] == 'queued']):
                    if extracted:
                        prepared[extracted[0]['id']] = extracted
                if not self.project_stage(user_id, project_id, 'researching'):
                    return
                combined, search = {}, None
                route = bom_rules.decide_routing('quote', project['analysis_depth'], project['reasoning_effort'], pricing=pricing)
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
                        self.transition(row, 'running', """status='completed',stage='completed',
                            result_json=?,settings_json=?,finished_at=?""",
                            (json_data(result), json_data(settings), now()))
                    except pipeline.JobCancelled:
                        return
                    except Exception as error:
                        self.fail(row, str(error) if isinstance(error, pipeline.QuoteError) else FAILURE_ERROR, 'auditing')
                    self.refresh_project_counts(project_id)

                list(pool.map(audit_item, prepared.values()))
            pipeline.check_cancelled(event)
            if self.project_stage(user_id, project_id, 'building'):
                with self.job_lock(project_id):
                    self.publish_project(user_id, project_id, worker=True)
        except pipeline.JobCancelled:
            return
        except Exception as error:
            logger.error('AI quote project processing failed (%s)', type(error).__name__)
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
                list(pool.map(run_item, [row for row in items if row['status'] == 'queued']))
            pipeline.check_cancelled(event)
            with self.job_lock(project_id), self.connection() as connection:
                connection.execute('BEGIN IMMEDIATE')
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
        except pipeline.JobCancelled:
            return
        except Exception as error:
            logger.error('Internal BOM project worker failed (%s)', type(error).__name__)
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
            connection.execute("""
                UPDATE ai_quote_jobs SET status='failed',failed_stage=stage,stage='failed',error=?,finished_at=?,updated_at=?
                WHERE project_id=? AND user_id=? AND job_kind=? AND status IN ('queued','running')
            """, (error, timestamp, timestamp, project_id, user_id, kind))
            connection.execute("""
                UPDATE ai_quote_projects SET
                    status=CASE WHEN EXISTS (SELECT 1 FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='completed')
                                  THEN 'partial_failed' ELSE 'failed' END,
                    stage='failed',error=?,finished_at=?,updated_at=?,
                    completed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='completed'),
                    failed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='failed')
                WHERE id=? AND user_id=? AND job_kind=? AND status IN ('queued','running')
            """, (project_id, kind, error, timestamp, timestamp, project_id, kind, project_id, kind, project_id, user_id, kind))

    def cancel_project(self, user_id, project_id, *, kind='quote'):
        with self.job_lock(project_id):
            with self.connection() as connection:
                connection.execute('BEGIN IMMEDIATE')
                project = self.project_row(connection, user_id, project_id, kind)
                if project['status'] not in (*ACTIVE, 'draft'):
                    return self.project_view(project, self.project_items(connection, project))
                timestamp = now()
                connection.execute("""
                    UPDATE ai_quote_jobs SET status='cancelled',stage='cancelled',finished_at=?,updated_at=?
                    WHERE project_id=? AND user_id=? AND job_kind=? AND status IN ('draft','queued','running')
                """, (timestamp, timestamp, project_id, user_id, kind))
                connection.execute("""
                    UPDATE ai_quote_projects SET status='cancelled',stage='cancelled',finished_at=?,updated_at=?,
                        completed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='completed'),
                        failed_count=(SELECT COUNT(*) FROM ai_quote_jobs WHERE project_id=? AND job_kind=? AND status='failed')
                    WHERE id=? AND user_id=? AND job_kind=?
                """, (timestamp, timestamp, project_id, kind, project_id, kind, project_id, user_id, kind))
                if kind == 'bom' and project['status'] in ACTIVE:
                    self.store_bom_summary(connection, project)
            with self.futures_changed:
                future = self.futures.get(project_id)
                if event := self.cancel_events.get(project_id):
                    event.set()
            if future:
                future.cancel()
            return self.get_project(user_id, project_id, kind=kind)

    def delete_project(self, user_id, project_id, *, kind='quote'):
        with self.job_lock(project_id):
            with self.connection() as connection:
                connection.execute('BEGIN IMMEDIATE')
                project = self.project_row(connection, user_id, project_id, kind)
                if project['status'] in ACTIVE or self.project_worker_active(project_id):
                    raise pipeline.QuoteError('请等待项目停止后再删除。', 409)
                rows = self.project_items(connection, project)
                if kind == 'bom':
                    for item in rows:
                        bom_cache.forget(connection, user_id, item['id'])
                connection.execute('DELETE FROM ai_quote_jobs WHERE project_id=? AND user_id=? AND job_kind=?',
                                   (project_id, user_id, kind))
                connection.execute('DELETE FROM ai_quote_projects WHERE id=? AND user_id=? AND job_kind=?',
                                   (project_id, user_id, kind))
            for row in rows:
                if kind == 'bom':
                    shutil.rmtree(self.pages / row['id'], ignore_errors=True)
                else:
                    self.remove_workbook(row)
            if kind == 'quote':
                self.remove_file(self.workbooks / f'project-{project_id}.xlsx')
            return {'deleted': True}

    def create_bom_project(self, user_id, payload):
        return self.create_project(user_id, payload, kind='bom')

    def upload_bom_project_item(self, user_id, project_id, files, metadata):
        return self.upload_project_item(user_id, project_id, files, metadata, kind='bom')

    def remove_bom_project_item(self, user_id, project_id, job_id):
        return self.remove_project_item(user_id, project_id, job_id, kind='bom')

    def start_bom_project(self, user_id, project_id, retry=False, job_id=None, effort=None, *, bypass_cache=False):
        return self.start_project(user_id, project_id, retry=retry, job_id=job_id, effort=effort, kind='bom',
                                  bypass_cache=bypass_cache)

    def list_bom_projects(self, user_id, limit):
        return self.list_projects(user_id, limit, kind='bom')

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
                raise pipeline.QuoteError('项目工作簿尚未生成。', 404)
            try:
                data = (self.workbooks / f'project-{project_id}.xlsx').read_bytes()
            except FileNotFoundError:
                raise pipeline.QuoteError('未找到该项目工作簿。', 404) from None
            name = re.sub(r'[\\/:*?"<>|\x00-\x1f]', '_', project['name'])
            quantity = f"_{project['setQuantity']}套" if project['quantityMode'] == 'set' else ''
            return io.BytesIO(data), f"{name}{quantity}_内部复核_v{project['revisionCount']}.xlsx"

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
                connection.execute('BEGIN IMMEDIATE')
                project = dict(self.project_row(connection, user_id, project_id))
                if worker and project['status'] != 'running':
                    return None
                if not worker and (project['status'] in (*ACTIVE,'draft') or self.project_worker_active(project_id)):
                    raise pipeline.QuoteError('请等待项目结束后再操作。', 409)
                items = [dict(row) for row in self.project_items(connection, project)]
                if revision and revision.expectedRevision != project['revision_count']:
                    raise pipeline.QuoteError('项目已更新，请刷新后重试。', 409)
                if not project['settings_json']:
                    raise pipeline.QuoteError('项目尚未完成拆图。', 409)
                settings = json.loads(project['settings_json'])
                pages = self.project_paths(items)
                results = {row['id']: json.loads(row['result_json']) for row in items if row['result_json']}
                previous = {job_id: json_data(result) for job_id, result in results.items()}
                snapshot = json.loads(project['summary_json'] or '{}')
                visible = {g.get('materialKey') for g in snapshot.get('aggregatedBom', [])}
                if revision and any(p.materialKey not in visible for p in revision.updates):
                    raise pipeline.QuoteError('物料列表已变化，请刷新后重试。', 409)
                if any(not g.get('materialKey', '').startswith(material_identity.KEY_PREFIX)
                       for g in snapshot.get('aggregatedBom', [])):
                    if revision or child_revision:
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
                        raise pipeline.QuoteError('只有已完成的子图可以修订。', 409)
                    child = next(item for item in items if item['id'] == job_id)
                    result = results[job_id]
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
                        pipeline.refresh_project_result(result, qty, pages[item['id']], settings)
                summary, contents = pipeline.compile_project(project, items, results, pages, settings)
                version = project['revision_count'] + 1
                temporary = target.with_suffix(f'.revision-{version}.tmp')
                backup = target.with_suffix(f'.revision-{version}.bak')
                temporary.write_bytes(contents)
                if target.exists():
                    os.link(target, backup)
                timestamp = now()
                for item in items:
                    result = results.get(item['id'])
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
                os.replace(temporary, target)
                replaced = True
        except BaseException:
            if replaced:
                if backup.exists():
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
        with self.admission_lock, self.connection() as connection:
            self.check_quota(connection, user_id, kind)
            if kind == 'bom' and user_id.startswith('internal:'):
                self.internal_reserved += 1
            else:
                self.reserved[user_id] += 1

    def submit(self, user_id, files, model_key, channel, reasoning_effort, notes, quantity, mode, settings,
               catalog_prices=(), extended_rates=None, analysis_depth=pipeline.DEFAULT_ANALYSIS_DEPTH,
               critic_model_key=pipeline.DEFAULT_CRITIC_MODEL_KEY, critic_channel=None, historical_prices=(), *, kind='quote',
               selection=None, bypass_cache=False):
        critic_channel = (critic_channel or channel) if analysis_depth != 'fast' else None
        bom = kind == 'bom'
        self.reserve(user_id, kind)
        reserved = True
        folder = future = None
        try:
            folder = Path(tempfile.mkdtemp(prefix='ai_quote_', dir=self.pending))
            with render_lock:
                pages = pipeline.render_pages(files, folder)
            job_id = uuid4().hex
            file_names = [str(upload.filename) for upload in files]
            timestamp = now()
            with self.admission_lock:
                with self.connection() as connection:
                    row = connection.execute("""
                        INSERT INTO ai_quote_jobs (
                            id, user_id, title, file_names_json, page_count, notes, quantity, mode,
                            model_key, model_label, reasoning_effort, analysis_depth, critic_model_key, critic_model_label,
                            status, stage, created_at, updated_at, job_kind
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'queued', 'queued', ?, ?, ?)
                        RETURNING *
                    """, (job_id, user_id, file_names[0], json.dumps(file_names), len(pages), notes,
                          quantity, mode, model_key, channel.label, reasoning_effort, analysis_depth,
                          critic_model_key, critic_channel.label if critic_channel else None, timestamp, timestamp, kind)).fetchone()
                self.release_reservation(user_id, kind)
                reserved = False
            try:
                cancel_event = Event()
                with self.futures_changed:
                    self.cancel_events[job_id] = cancel_event
                    if bom:
                        future = self.executor.submit(self.run_bom_job, row, pages, channel, critic_channel, cancel_event,
                                                      selection=selection, bypass_cache=bypass_cache)
                    else:
                        future = self.executor.submit(self.run, row, pages, channel, settings, catalog_prices,
                                                      extended_rates, critic_channel, historical_prices, cancel_event)
                    self.futures[job_id] = future
            except RuntimeError:
                with self.futures_changed:
                    self.cancel_events.pop(job_id, None)
                self.fail(row, BOM_FAILURE_ERROR if bom else FAILURE_ERROR, failed_stage='queued')
                return self.get(user_id, job_id, kind=kind)
            if bom:
                future.add_done_callback(lambda finished: self.finish(finished, user_id, job_id, folder, kind=kind))
            else:
                future.add_done_callback(lambda finished: self.finish(finished, user_id, job_id, folder))
        finally:
            if reserved:
                with self.admission_lock:
                    self.release_reservation(user_id, kind)
            if folder is not None and future is None:
                shutil.rmtree(folder, ignore_errors=True)
        return serialize(row, detail=True)

    def submit_bom_job(self, caller_user_id, files, notes, model_key, channel, reasoning_effort,
                       analysis_depth, critic_model_key, critic_channel, *, selection=None, bypass_cache=False):
        return self.submit(caller_user_id, files, model_key, channel, reasoning_effort, notes, 1, 'bom', None,
                           analysis_depth=analysis_depth, critic_model_key=critic_model_key or 'auto',
                           critic_channel=critic_channel, kind='bom', selection=selection, bypass_cache=bypass_cache)

    def release_reservation(self, user_id, kind='quote'):
        if kind == 'bom' and user_id.startswith('internal:'):
            self.internal_reserved -= 1
            return
        self.reserved[user_id] -= 1
        if not self.reserved[user_id]:
            del self.reserved[user_id]

    def transition(self, row, current, assignments, values=()):
        with self.connection() as connection:
            return connection.execute(f"""
                UPDATE ai_quote_jobs SET {assignments}, updated_at = ?
                WHERE id = ? AND user_id = ? AND status = ? AND job_kind = ?
            """, (*values, now(), row['id'], row['user_id'], current, row['job_kind'])).rowcount == 1

    def fail(self, row, message, failed_stage=None):
        for status in ACTIVE:
            if self.transition(row, status,
                               "status = 'failed', stage = 'failed', error = ?, finished_at = ?, failed_stage = ?",
                               (message, now(), failed_stage)):
                logger.warning('AI quote job failed (stage=%s)', failed_stage or 'unknown')
                break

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
            temporary.write_bytes(contents)
            os.replace(temporary, workbook)
            completed = self.transition(
                row, 'running',
                """status = 'completed', stage = 'completed', title = ?, result_json = ?, workbook_name = ?,
                   finished_at = ?, settings_json = ?, meta_json = ?""",
                (result['title'], json.dumps(result, ensure_ascii=False), workbook.name, now(), json.dumps(settings),
                 json.dumps({'techRequirements': result.get('techRequirements', [])}, ensure_ascii=False)),
            )
        except pipeline.JobCancelled:
            return
        except pipeline.QuoteError as error:
            self.fail(row, str(error), failed_stage=current_stage)
        except Exception as error:
            logger.error('AI quote processing failed (%s)', type(error).__name__)
            self.fail(row, FAILURE_ERROR, failed_stage=current_stage)
        finally:
            self.remove_file(temporary)
            if not completed:
                self.remove_file(workbook)
                shutil.rmtree(page_directory, ignore_errors=True)

    def run_bom_job(self, row, pages, channel, critic, cancel_event, *, notes=None, selection=None, bypass_cache=False):
        stage = 'analyzing'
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
            result = None if bypass_cache else bom_extract.try_direct_bom(
                context, notes, effort, depth, cancel_event, row['id'])
            key = bom_cache.cache_key(user, selection, channel, critic, depth, effort, notes, pages, context)
            pipeline.check_cancelled(cancel_event)
            if result is None:
                result = bom_cache.lookup(self, user, key, bypass_cache, context, now())
            pipeline.check_cancelled(cancel_event)
            meta = dict(cacheKey=key, manual=False)
            visual = result is None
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
            completed = self.transition(row, 'running', """status='completed',stage='completed',title=?,result_json=?,
                                        finished_at=?,critic_model_label=?,meta_json=?""",
                                        (result['title'] if row['project_id'] is None else row['title'], json_data(result),
                                         now(), result['criticModelLabel'], json_data(meta)))
            if completed and key and visual:
                pipeline.check_cancelled(cancel_event)
                bom_cache.publish(self, row, key, context, now(), cancel_event)
        except pipeline.JobCancelled:
            return
        except pipeline.QuoteError as error:
            self.fail(row, str(error), failed_stage=stage)
        except Exception as error:
            logger.error('Internal BOM processing failed (%s)', type(error).__name__)
            self.fail(row, BOM_FAILURE_ERROR, failed_stage=stage)

    def finish(self, future, user_id, job_id, folder, *, kind='quote'):
        try:
            shutil.rmtree(folder, ignore_errors=True)
            if kind == 'quote':
                self.prune(user_id)
            elif not user_id.startswith('internal:'):
                self.prune(user_id, kind='bom')
            if not future.cancelled() and (error := future.exception()) is not None:
                logger.error('AI quote worker failed (%s)', type(error).__name__)
        except Exception as error:
            logger.error('AI quote cleanup failed (%s)', type(error).__name__)
        finally:
            with self.futures_changed:
                self.futures.pop(job_id, None)
                self.cancel_events.pop(job_id, None)
                self.futures_changed.notify_all()

    def list(self, user_id, limit, *, kind='quote'):
        with self.connection() as connection:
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
            return job if job and not job.get('projectId') else None
        with self.futures_changed:
            future = self.futures.get(job_id)
            if cancel_event := self.cancel_events.get(job_id):
                cancel_event.set()
        if future is not None:
            future.cancel()
        return serialize(row, detail=True)

    def revise_bom_job(self, user_id, revision):
        job_id, parent = revision.jobId, revision.projectId
        conflict = '任务状态或版本已更新，请刷新后重新修订。'
        with self.job_lock(parent or job_id), self.connection() as db:
            db.execute('BEGIN IMMEDIATE')
            project = self.project_row(db, user_id, parent, 'bom') if parent else None
            row = db.execute("""SELECT * FROM ai_quote_jobs WHERE id=? AND user_id=? AND job_kind='bom'
                                AND project_id IS ?""", (job_id, user_id, parent)).fetchone()
            if row is None:
                raise pipeline.QuoteError(BOM_PROJECT_NOT_FOUND, 404)
            if (row['status'] != 'completed' or not row['result_json']
                    or row['revision_count'] != revision.expectedRevision
                    or parent and (project['status'] not in ('completed', 'partial_failed')
                                   or self.project_worker_active(parent))):
                raise pipeline.QuoteError(conflict, 409)
            previous = bom_extract.assert_pure(json.loads(row['result_json']))
            try:
                meta = json.loads(row['meta_json'] or '{}')
                if not isinstance(meta, dict):
                    meta = {}
            except (ValueError, RecursionError):
                meta = {}
            context = []
            notes = row['notes']
            if parent:
                notes = '\n'.join(filter(None, (project['notes'], notes)))
                context = pdf_extract.load_page_context(self.project_paths([row])[job_id])
            elif meta.get('contextVersion') == 1:
                try:
                    saved = meta['context']
                    if (isinstance(saved, list) and len(saved) == row['page_count']
                            and len(pdf_extract.encoded(saved).encode()) <= pdf_extract.LIMIT
                            and bom_cache.digest(saved) == meta['contextDigest']):
                        context = saved
                except (ValueError, TypeError, KeyError, RecursionError):
                    pass
            if len(context) != row['page_count']:
                context = []
            result = bom_extract.revised_result(previous, revision, context, notes,
                                                f'{job_id}:{revision.expectedRevision+1}',
                                                meta.get('manual', previous['manualReview']))
            timestamp = now()
            db.execute('INSERT INTO ai_bom_revisions VALUES (?,?,?,?,?)',
                       (user_id, job_id, revision.expectedRevision, row['result_json'], timestamp))
            if isinstance(meta.get('cacheKey'), str):
                bom_cache.invalidate(db, user_id, meta['cacheKey'])
            else:
                db.execute('DELETE FROM ai_bom_result_cache WHERE user_id=? AND source_job_id=?', (user_id, job_id))
            updated = db.execute("""UPDATE ai_quote_jobs SET result_json=?,title=?,revision_count=revision_count+1,
                                    updated_at=? WHERE id=? AND user_id=? AND job_kind='bom' AND project_id IS ?
                                    AND status='completed' AND revision_count=?""",
                                 (json_data(result), row['title'] if parent else result['title'], timestamp,
                                  job_id, user_id, parent, revision.expectedRevision))
            if updated.rowcount != 1:
                raise pipeline.QuoteError(conflict, 409)
            if parent:
                self.store_bom_summary(db, project)
                if db.execute("""UPDATE ai_quote_projects SET revision_count=revision_count+1,updated_at=?
                                 WHERE id=? AND user_id=? AND job_kind='bom' AND revision_count=?""",
                              (timestamp, parent, user_id, project['revision_count'])).rowcount != 1:
                    raise pipeline.QuoteError(conflict, 409)
                project = self.project_row(db, user_id, parent, 'bom')
                response = self.project_view(project, self.project_items(db, project))
            else:
                response = serialize(db.execute('SELECT * FROM ai_quote_jobs WHERE id=?', (job_id,)).fetchone(), True)
            bom_extract.assert_pure(response)
        return response

    def list_bom_jobs(self, caller_user_id, limit):
        return self.list(caller_user_id, limit, kind='bom')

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
                contents = io.BytesIO(path.read_bytes())
            except FileNotFoundError:
                return None
            kind = '估价' if row['mode'] == 'estimate' else 'BOM'
            return contents, f"线束{kind}-内部复核-{row['quantity']}件-{row['model_key']}.xlsx"
        return None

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
            if row['status'] != 'completed':
                raise pipeline.QuoteError('只有已完成的拆图任务可以修订。', 409)
            if not (workbook := self.workbook_path(row['workbook_name'], job_id)):
                raise pipeline.QuoteError('该任务的工作簿路径无效。', 409)
            settings = json.loads(row['settings_json']) if row['settings_json'] else fallback_settings()
            original = json.loads(row['result_json'])
            original['revisionCount'] = row['revision_count']
            if row['meta_json']:
                original.update(json.loads(row['meta_json']))
            pages = sorted((self.pages / job_id).glob('page-*.png'))
            result, contents = pipeline.rebuild_quote(payload, original, pages, settings, self.extended_rates())
            revision = result['revisionCount']
            temporary = workbook.with_suffix(f'.revision-{revision}.tmp')
            backup = workbook.with_suffix(f'.revision-{revision}.bak')
            replaced = False
            try:
                temporary.write_bytes(contents)
                if workbook.exists():
                    os.link(workbook, backup)
                with self.connection() as connection:
                    updated = connection.execute("""
                        UPDATE ai_quote_jobs SET title = ?, quantity = ?, result_json = ?, revision_count = ?,
                            updated_at = ?, settings_json = ?
                        WHERE id = ? AND user_id = ? AND job_kind = 'quote' RETURNING *
                    """, (result['title'], result['quantity'], json.dumps(result, ensure_ascii=False),
                          revision, now(), json.dumps(settings), job_id, user_id)).fetchone()
                    os.replace(temporary, workbook)
                    replaced = True
            except Exception:
                if replaced:
                    if backup.exists():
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
        if kind == 'quote':
            self.remove_workbook(row)
        return 200

    def prune(self, user_id, *, kind='quote'):
        with self.connection() as connection:
            rows = connection.execute("""
                SELECT id FROM ai_quote_jobs WHERE user_id = ? AND job_kind = ? AND project_id IS NULL
                AND status NOT IN ('queued', 'running')
                ORDER BY created_at DESC, rowid DESC LIMIT -1 OFFSET 50
            """, (user_id, kind)).fetchall()
        for row in rows:
            self.delete(user_id, row['id'], kind=kind)

    def remove_workbook(self, row):
        path = self.workbook_path(row['workbook_name'], row['id'])
        if path:
            self.remove_file(path)
        shutil.rmtree(self.pages / row['id'], ignore_errors=True)

    @staticmethod
    def remove_file(path):
        try:
            path.unlink(missing_ok=True)
        except OSError as error:
            logger.error('AI quote file cleanup failed (%s)', type(error).__name__)

    def wait_for_idle(self, timeout=10):
        with self.futures_changed:
            return self.futures_changed.wait_for(lambda: not self.futures, timeout)

    def close(self):
        self.executor.shutdown(wait=True)
