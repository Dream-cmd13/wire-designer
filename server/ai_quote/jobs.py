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
from threading import Condition, Lock
from uuid import uuid4

from . import pipeline

logger = logging.getLogger(__name__)
render_lock = Lock()
ACTIVE = ('queued', 'running')
RESTART_ERROR = '服务重启导致任务中断，请核对中转站用量后再决定是否重新提交。'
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
        'reasoningEffort': 'reasoning_effort', 'status': 'status', 'stage': 'stage',
        'createdAt': 'created_at', 'startedAt': 'started_at', 'finishedAt': 'finished_at',
        'updatedAt': 'updated_at',
    }
    result = {key: row[column] for key, column in fields.items()}
    result['fileNames'] = json.loads(row['file_names_json'])
    if detail:
        result.update(notes=row['notes'], error=row['error'],
                      result=json.loads(row['result_json']) if row['result_json'] else None)
    return result


class JobStore:
    def __init__(self, directory=None):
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

    @contextmanager
    def connection(self):
        with closing(sqlite3.connect(self.directory / 'jobs.db', timeout=30)) as connection:
            connection.row_factory = sqlite3.Row
            with connection:
                yield connection

    def initialize(self):
        self.workbooks = self.directory / 'workbooks'
        self.pending = self.directory / 'pending'
        self.directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.workbooks.mkdir(mode=0o700, exist_ok=True)
        self.pending.mkdir(mode=0o700, exist_ok=True)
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
            timestamp = now()
            recovered = connection.execute("""
                UPDATE ai_quote_jobs SET status = 'failed', stage = 'failed', error = ?,
                    finished_at = ?, updated_at = ? WHERE status IN ('queued', 'running')
                RETURNING id, user_id
            """, (RESTART_ERROR, timestamp, timestamp)).fetchall()
        for folder in self.pending.glob('ai_quote_*'):
            shutil.rmtree(folder, ignore_errors=True)
        for row in recovered:
            job_id = row['id']
            if path := self.workbook_path(f'{job_id}.xlsx', job_id):
                self.remove_file(path)
                self.remove_file(path.with_suffix('.tmp'))
        for user_id in {row['user_id'] for row in recovered}:
            self.prune(user_id)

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

    def submit(self, user_id, files, model_key, channel, reasoning_effort, notes, quantity, mode, settings):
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
                            model_key, model_label, reasoning_effort, status, stage, created_at, updated_at
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'queued', 'queued', ?, ?)
                        RETURNING *
                    """, (job_id, user_id, file_names[0], json.dumps(file_names), len(pages), notes,
                          quantity, mode, model_key, channel.label, reasoning_effort, timestamp,
                          timestamp)).fetchone()
                self.release_reservation(user_id)
                reserved = False
            try:
                with self.futures_changed:
                    future = self.executor.submit(self.run, row, pages, channel, settings)
                    self.futures[job_id] = future
            except RuntimeError:
                self.fail(row, FAILURE_ERROR)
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

    def fail(self, row, message):
        for status in ACTIVE:
            if self.transition(row, status, "status = 'failed', stage = 'failed', error = ?, finished_at = ?",
                               (message, now())):
                break

    def run(self, row, pages, channel, settings):
        job_id = row['id']
        workbook = self.workbooks / f'{job_id}.xlsx'
        temporary = workbook.with_suffix('.tmp')
        try:
            if not self.transition(row, 'queued', "status = 'running', stage = 'analyzing', started_at = ?", (now(),)):
                return
            notes, quantity, effort = row['notes'], row['quantity'], row['reasoning_effort']
            pricing = row['mode'] == 'estimate'
            drawing = pipeline.extract(pages, notes, quantity, pricing, channel, effort)
            if not self.transition(row, 'running', "stage = 'building'"):
                return
            result, contents = pipeline.build_quote(drawing, pages, notes, quantity, pricing, settings,
                                                    channel.label, effort)
            temporary.write_bytes(contents)
            os.replace(temporary, workbook)
            completed = self.transition(
                row, 'running',
                "status = 'completed', stage = 'completed', title = ?, result_json = ?, workbook_name = ?, finished_at = ?",
                (result['title'], json.dumps(result, ensure_ascii=False), workbook.name, now()),
            )
            if not completed:
                self.remove_file(workbook)
        except pipeline.QuoteError as error:
            self.fail(row, str(error))
        except Exception as error:
            logger.error('AI quote processing failed (%s)', type(error).__name__)
            self.remove_file(workbook)
            self.fail(row, FAILURE_ERROR)
        finally:
            self.remove_file(temporary)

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
        if future is not None:
            future.cancel()
        return serialize(row, detail=True)

    def workbook_path(self, name, job_id):
        if not name or name != f'{job_id}.xlsx' or Path(name).name != name:
            return None
        candidate = self.workbooks / name
        return candidate if candidate.resolve().parent == self.workbooks.resolve() else None

    def read_workbook(self, user_id, job_id):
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

    def delete(self, user_id, job_id):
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
                DELETE FROM ai_quote_jobs WHERE user_id = ? AND id IN (
                    SELECT id FROM ai_quote_jobs WHERE user_id = ? AND status NOT IN ('queued', 'running')
                    ORDER BY created_at DESC, rowid DESC LIMIT -1 OFFSET 50
                ) RETURNING id, workbook_name
            """, (user_id, user_id)).fetchall()
        for row in rows:
            self.remove_workbook(row)

    def remove_workbook(self, row):
        path = self.workbook_path(row['workbook_name'], row['id'])
        if path:
            self.remove_file(path)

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
