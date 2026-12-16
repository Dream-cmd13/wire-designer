"""Process-local workers and durable AI quote job history."""
import io
import json
import logging
import os
import shutil
import sqlite3
import tempfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing, contextmanager
from datetime import datetime, timezone
from pathlib import Path
from threading import Condition, Event, Lock
from uuid import uuid4

from pydantic import Field, ValidationError

from . import pipeline, web_search

logger = logging.getLogger(__name__)
render_lock = Lock()
ACTIVE = ('queued', 'running')
RESTART_ERROR = '服务重启导致任务中断，请重新提交。'
FAILURE_ERROR = '报价生成或校验失败，请联系管理员检查服务。'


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
    result['fileNames'] = json.loads(row['file_names_json'])
    if detail:
        result.update(notes=row['notes'], error=row['error'],
                      result=json.loads(row['result_json']) if row['result_json'] else None)
    return result


FINISHING_NAMES = tuple(pipeline.BASELINE['finishingByLengthMm']['500'])
STANDARD_NAMES = (*pipeline.BASELINE['standardProcesses'], *FINISHING_NAMES)


class ExtendedRate(pipeline.RevisionFields):
    name: str = Field(min_length=1, max_length=60)
    unit: str = Field(min_length=1, max_length=16)
    rate: float = Field(ge=0, le=10000)
    note: str = Field(default='', max_length=200)


class ExtendedRates(pipeline.Fields):
    rates: list[ExtendedRate] = Field(max_length=100)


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
        self.user_limit = configured_int('AI_QUOTE_MAX_USER_ACTIVE_JOBS', 2)
        self.active_limit = configured_int('AI_QUOTE_MAX_ACTIVE_JOBS', 8)
        self.executor = ThreadPoolExecutor(max_workers=self.worker_count, thread_name_prefix='ai-quote')
        self.admission_lock = Lock()
        self.futures_changed = Condition()
        self.reserved = Counter()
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
                ('failed_stage', 'TEXT'),
            ):
                if name not in columns:
                    connection.execute(f'ALTER TABLE ai_quote_jobs ADD COLUMN {name} {definition}')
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
                RETURNING id, user_id
            """, (RESTART_ERROR, timestamp, timestamp)).fetchall()
            completed = {row['id']: row['revision_count'] for row in connection.execute(
                "SELECT id, revision_count FROM ai_quote_jobs WHERE status = 'completed'"
            )}
        for folder in self.pages.iterdir():
            if folder.is_dir() and folder.name not in completed:
                shutil.rmtree(folder, ignore_errors=True)
        for backup in self.workbooks.glob('*.revision-*.bak'):
            job_id, revision = backup.stem.split('.revision-', 1)
            if job_id in completed and revision.isdecimal() and completed[job_id] < int(revision):
                os.replace(backup, self.workbooks / f'{job_id}.xlsx')
            else:
                self.remove_file(backup)
        for temporary in self.workbooks.glob('*.revision-*.tmp'):
            self.remove_file(temporary)
        for folder in self.pending.glob('ai_quote_*'):
            shutil.rmtree(folder, ignore_errors=True)
        for row in recovered:
            job_id = row['id']
            if path := self.workbook_path(f'{job_id}.xlsx', job_id):
                self.remove_file(path)
                self.remove_file(path.with_suffix('.tmp'))
        for user_id in {row['user_id'] for row in recovered}:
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

    def reserve(self, user_id):
        with self.admission_lock, self.connection() as connection:
            total, own = connection.execute("""
                SELECT COUNT(*), COUNT(CASE WHEN user_id = ? THEN 1 END)
                FROM ai_quote_jobs WHERE status IN ('queued', 'running')
            """, (user_id,)).fetchone()
            if own + self.reserved[user_id] >= self.user_limit:
                raise pipeline.QuoteError('你的拆图任务已达并发上限，请等待完成或取消后再提交。', 429)
            if total + self.reserved.total() >= self.active_limit:
                raise pipeline.QuoteError('拆图任务队列已满，请稍后再提交。', 429)
            self.reserved[user_id] += 1

    def submit(self, user_id, files, model_key, channel, reasoning_effort, notes, quantity, mode, settings,
               catalog_prices=(), extended_rates=None, analysis_depth=pipeline.DEFAULT_ANALYSIS_DEPTH,
               critic_model_key=pipeline.DEFAULT_CRITIC_MODEL_KEY, critic_channel=None, historical_prices=()):
        critic_channel = (critic_channel or channel) if analysis_depth == 'deep' else None
        self.reserve(user_id)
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
                            status, stage, created_at, updated_at
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'queued', 'queued', ?, ?)
                        RETURNING *
                    """, (job_id, user_id, file_names[0], json.dumps(file_names), len(pages), notes,
                          quantity, mode, model_key, channel.label, reasoning_effort, analysis_depth,
                          critic_model_key, critic_channel.label if critic_channel else None, timestamp, timestamp)).fetchone()
                self.release_reservation(user_id)
                reserved = False
            try:
                cancel_event = Event()
                with self.futures_changed:
                    self.cancel_events[job_id] = cancel_event
                    future = self.executor.submit(self.run, row, pages, channel, settings, catalog_prices,
                                                  extended_rates, critic_channel, historical_prices, cancel_event)
                    self.futures[job_id] = future
            except RuntimeError:
                with self.futures_changed:
                    self.cancel_events.pop(job_id, None)
                self.fail(row, FAILURE_ERROR, failed_stage='queued')
                return self.get(user_id, job_id)
            future.add_done_callback(lambda finished: self.finish(finished, user_id, job_id, folder))
        finally:
            if reserved:
                with self.admission_lock:
                    self.release_reservation(user_id)
            if folder is not None and future is None:
                shutil.rmtree(folder, ignore_errors=True)
        return serialize(row, detail=True)

    def release_reservation(self, user_id):
        self.reserved[user_id] -= 1
        if not self.reserved[user_id]:
            del self.reserved[user_id]

    def transition(self, row, current, assignments, values=()):
        with self.connection() as connection:
            return connection.execute(f"""
                UPDATE ai_quote_jobs SET {assignments}, updated_at = ?
                WHERE id = ? AND user_id = ? AND status = ?
            """, (*values, now(), row['id'], row['user_id'], current)).rowcount == 1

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
            drawing = pipeline.extract(pages, notes, quantity, pricing, channel, effort, extended_rates,
                                       cancel_event=cancel_event)
            depth = row['analysis_depth']
            prepared = review = search = audit_error = None
            snippets = {}
            if depth == 'deep':
                if not self.transition(row, 'running', "stage = 'researching'"):
                    return
                current_stage = 'researching'
                prepared = pipeline.prepare_quote(drawing, pricing, settings, catalog_prices, extended_rates,
                                                  historical_prices)
                if pricing:
                    snippets, search = web_search.search_materials(prepared[0], quantity, cancel_event=cancel_event)
                if not self.transition(row, 'running', "stage = 'auditing'"):
                    return
                current_stage = 'auditing'
                try:
                    review = pipeline.audit_and_verify(pages, drawing, *prepared[:2], snippets, notes, quantity,
                                                       pricing, critic_channel, effort, cancel_event=cancel_event)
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

    def finish(self, future, user_id, job_id, folder):
        try:
            shutil.rmtree(folder, ignore_errors=True)
            self.prune(user_id)
            if not future.cancelled() and (error := future.exception()) is not None:
                logger.error('AI quote worker failed (%s)', type(error).__name__)
        except Exception as error:
            logger.error('AI quote cleanup failed (%s)', type(error).__name__)
        finally:
            with self.futures_changed:
                self.futures.pop(job_id, None)
                self.cancel_events.pop(job_id, None)
                self.futures_changed.notify_all()

    def list(self, user_id, limit):
        with self.connection() as connection:
            rows = connection.execute("""
                SELECT * FROM ai_quote_jobs WHERE user_id = ? ORDER BY created_at DESC, rowid DESC LIMIT ?
            """, (user_id, limit)).fetchall()
        return [serialize(row) for row in rows]

    def get(self, user_id, job_id):
        with self.connection() as connection:
            row = connection.execute(
                'SELECT * FROM ai_quote_jobs WHERE id = ? AND user_id = ?', (job_id, user_id),
            ).fetchone()
        return serialize(row, detail=True) if row else None

    def cancel(self, user_id, job_id):
        with self.connection() as connection:
            timestamp = now()
            row = connection.execute("""
                UPDATE ai_quote_jobs SET status = 'cancelled', stage = 'cancelled',
                    finished_at = ?, updated_at = ?
                WHERE id = ? AND user_id = ? AND status IN ('queued', 'running') RETURNING *
            """, (timestamp, timestamp, job_id, user_id)).fetchone()
        if not row:
            return self.get(user_id, job_id)
        with self.futures_changed:
            future = self.futures.get(job_id)
            if cancel_event := self.cancel_events.get(job_id):
                cancel_event.set()
        if future is not None:
            future.cancel()
        return serialize(row, detail=True)

    def workbook_path(self, name, job_id):
        if not name or name != f'{job_id}.xlsx' or Path(name).name != name:
            return None
        candidate = self.workbooks / name
        return candidate if candidate.resolve().parent == self.workbooks.resolve() else None

    def read_workbook(self, user_id, job_id):
        with self.job_lock(job_id):
            return self.read_workbook_locked(user_id, job_id)

    def read_workbook_locked(self, user_id, job_id):
        with self.connection() as connection:
            row = connection.execute("""
                SELECT workbook_name, quantity, mode, model_key FROM ai_quote_jobs
                WHERE id = ? AND user_id = ? AND status = 'completed'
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
        with self.job_lock(job_id):
            with self.connection() as connection:
                row = connection.execute(
                    'SELECT * FROM ai_quote_jobs WHERE id = ? AND user_id = ?', (job_id, user_id),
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
                        WHERE id = ? AND user_id = ? RETURNING *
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

    def delete(self, user_id, job_id):
        with self.job_lock(job_id):
            return self.delete_locked(user_id, job_id)

    def delete_locked(self, user_id, job_id):
        with self.connection() as connection:
            row = connection.execute("""
                DELETE FROM ai_quote_jobs WHERE id = ? AND user_id = ?
                AND status NOT IN ('queued', 'running') RETURNING id, workbook_name
            """, (job_id, user_id)).fetchone()
            if not row:
                return 409 if connection.execute("""
                    SELECT 1 FROM ai_quote_jobs WHERE id = ? AND user_id = ?
                """, (job_id, user_id)).fetchone() else 404
        self.remove_workbook(row)
        return 200

    def prune(self, user_id):
        with self.connection() as connection:
            rows = connection.execute("""
                SELECT id FROM ai_quote_jobs WHERE user_id = ? AND status NOT IN ('queued', 'running')
                ORDER BY created_at DESC, rowid DESC LIMIT -1 OFFSET 50
            """, (user_id,)).fetchall()
        for row in rows:
            self.delete(user_id, row['id'])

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
