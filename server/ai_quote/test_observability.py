"""Offline observability, privacy, rotation, concurrency and diag CLI tests."""
import io
import json
import logging
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

import httpx
from PIL import Image

from . import (app as app_module, bom_cache, bom_extract, catalog_match, diag,
               jobs, observability as obs, pdf_extract, pipeline, web_search)
from .app import app, reset_store
from .jobs import JobStore

REAL_CLIENT = httpx.Client
REAL_ASYNC_CLIENT = httpx.AsyncClient

TOKEN = 'obs-internal-token-secret-123456'
GEMINI_KEY = 'sk-gemini-canary-secret-9988'
GPT_KEY = 'sk-gpt-canary-secret-7766'
SEARCH_KEY = 'sk-search-canary-secret-5544'
SUPA_KEY = 'sb-publishable-canary-3322'


def make_png(size=(160, 160), color='white', line=True):
    image = Image.new('RGB', size, color)
    if line:
        for i in range(10, min(size) - 10):
            image.putpixel((i, i), (20, 20, 20))
            image.putpixel((i, min(size) - i - 1), (40, 40, 200))
    buf = io.BytesIO()
    image.save(buf, 'PNG')
    buf.seek(0)
    return buf


def sse_bytes(events):
    return ('\n\n'.join('data: ' + json.dumps(e, ensure_ascii=False) for e in events) + '\n\n').encode('utf-8')


def gpt_events(payload):
    text = json.dumps(payload, ensure_ascii=False)
    return [
        {'type': 'response.completed', 'response': {
            'status': 'completed',
            'usage': {'input_tokens': 120, 'output_tokens': 45},
            'output': [{'type': 'message', 'status': 'completed',
                        'content': [{'type': 'output_text', 'text': text}]}],
        }},
    ]


def gemini_events(payload):
    text = json.dumps(payload, ensure_ascii=False)
    return [
        {'type': 'message_start', 'message': {
            'type': 'message', 'role': 'assistant', 'error': None,
            'usage': {'input_tokens': 80, 'output_tokens': 10},
        }},
        {'type': 'content_block_delta', 'delta': {'type': 'text_delta', 'text': text}},
        {'type': 'message_delta', 'delta': {'stop_reason': 'end_turn'}, 'usage': {'output_tokens': 30}},
        {'type': 'message_stop'},
    ]


def valid_bom_payload(spec='UL1007 22AWG'):
    return {
        'title': 'CANARY_TITLE_SECRET',
        'lengthMm': 500,
        'bomItems': [{
            'category': '电线', 'spec': spec, 'brand': '未指定', 'colorOrCode': '红色',
            'unit': 'M', 'netQty': 0.5, 'cutQty': 0.55, 'customerSupplied': False,
            'note': 'CANARY_ITEM_NOTE', 'drawingQty': '500mm', 'sourceTag': '图纸BOM', 'style': 'normal',
        }],
        'questions': [], 'techRequirements': ['CANARY_TECH_REQ'], 'manualReview': False,
    }


def valid_quote_payload(spec='UL1007 22AWG'):
    return {
        **valid_bom_payload(spec),
        'bomItems': [{**valid_bom_payload(spec)['bomItems'][0], 'unitPrice': 1.2}],
        'laborItems': [{'name': '裁线', 'points': 1, 'desc': 'CANARY_LABOR_DESC'}],
    }


def valid_bom_audit(verdict='pass'):
    return {'patches': [], 'overallVerdict': verdict, 'summary': 'CANARY_AUDIT_SUMMARY', 'findings': []}


def valid_quote_audit(verdict='pass'):
    return {**valid_bom_audit(verdict), 'marketPrices': []}


class BaseObsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        env = {
            'AI_QUOTE_DATA_DIR': str(self.root),
            'AI_QUOTE_LOG_DIR': '',
            'AI_QUOTE_LOG_STDERR': '0',
            'AI_QUOTE_LOG_MAX_BYTES': '10485760',
            'AI_QUOTE_LOG_BACKUPS': '5',
            'AI_QUOTE_INTERNAL_TOKEN': TOKEN,
            'AI_QUOTE_GEMINI_ENDPOINT': 'https://gemini.invalid/v1/messages',
            'AI_QUOTE_GEMINI_MODEL': 'gemini-secret-model',
            'AI_QUOTE_GEMINI_API_KEY': GEMINI_KEY,
            'AI_QUOTE_GEMINI_AUTH': 'bearer',
            'AI_QUOTE_GPT_ENDPOINT': 'https://gpt.invalid/v1/responses',
            'AI_QUOTE_GPT_MODEL': 'gpt-secret-model',
            'AI_QUOTE_GPT_API_KEY': GPT_KEY,
            'AI_QUOTE_SEARCH_PROVIDER': 'serper',
            'AI_QUOTE_SEARCH_API_KEY': SEARCH_KEY,
            'SUPABASE_URL': 'https://supabase.invalid',
            'SUPABASE_PUBLISHABLE_KEY': SUPA_KEY,
            'AI_QUOTE_BOM_CACHE_CALLERS': 'caller-a,caller-b',
        }
        self.enterContext(patch.dict(os.environ, env))
        reset_store()
        self.addCleanup(reset_store)
        self.client = app.test_client()

    def read_events(self, root=None, event=None):
        directory = (root or self.root) / 'logs'
        store = app.extensions.get('ai_quote_jobs')
        if store is not None and getattr(store, 'sink', None):
            store.sink.flush()
        early = app.extensions.get('pre_store_events')
        if early is not None:
            early.flush()
        if not directory.exists():
            return []
        rows = []
        for path in sorted(directory.glob('events.jsonl*')):
            for raw in path.read_bytes().splitlines():
                if not raw:
                    continue
                row = json.loads(raw.decode('utf-8'))
                self.assertTrue(obs.validate(row), f'invalid event: {row}')
                rows.append(row)
        rows.sort(key=lambda r: (r['ts'], r['seq']))
        return [r for r in rows if not event or r['event'] == event]


class RequestAndPrivacyTest(BaseObsTest):
    def test_contract_validation(self):
        sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, sink)
        with obs.bind_context(obs.Context(sink, entry='login', job_kind='quote', request_id=obs.new_id())):
            obs.emit('work_started', scope='single', queue_ms=0, secret='never-print')
        sink.flush()
        row, = self.read_events(event='work_started')
        self.assertEqual(row['data'], {'scope': 'single', 'queue_ms': 0})
        self.assertFalse(obs.validate({**row, 'seq': True}))
        self.assertFalse(obs.validate({**row, 'data': {**row['data'], 'secret': 'x'}}))

    def test_cold_start_auth_does_not_create_db_and_sets_request_id(self):
        cold = self.root / 'cold-state'
        with patch.dict(os.environ, {'AI_QUOTE_DATA_DIR': str(cold)}):
            reset_store()
            resp401 = self.client.post('/api/ai-quote', json={'action': 'list'})
            self.assertEqual(resp401.status_code, 401)
            rid = resp401.headers.get('X-Request-Id', '')
            self.assertRegex(rid, r'^[0-9a-f]{16}$')
            self.assertFalse((cold / 'jobs.db').exists())
            self.assertFalse((cold / 'logs' / '.actor-salt').exists())

            resp_int = self.client.post('/api/internal/bom', json={'action': 'list-jobs'},
                                        headers={'X-Internal-Token': 'wrong-token-value'})
            self.assertEqual(resp_int.status_code, 401)
            self.assertRegex(resp_int.headers.get('X-Request-Id', ''), r'^[0-9a-f]{16}$')
            self.assertFalse((cold / 'jobs.db').exists())

    def test_auth_retry_recovery_and_role_denied(self):
        store = JobStore(self.root)
        reset_store(store)
        state = {'calls': 0, 'role': 'engineer'}

        def handler(request):
            state['calls'] += 1
            if state['calls'] == 1:
                raise httpx.ConnectError('network blip')
            if request.url.path == '/auth/v1/user':
                return httpx.Response(200, json={'id': 'user-retry-1'})
            if request.url.path == '/rest/v1/rpc/current_app_role':
                return httpx.Response(200, json=state['role'])
            return httpx.Response(404)

        with patch('server.ai_quote.app.SUPABASE_AUTH_RETRY_BACKOFF', 0), \
             patch('server.ai_quote.app.httpx.Client',
                   side_effect=lambda **kw: REAL_CLIENT(transport=httpx.MockTransport(handler), **kw)):
            resp_ok = self.client.post('/api/ai-quote', json={'action': 'list'},
                                       headers={'Authorization': 'Bearer tok-1'})
            state['role'] = 'viewer'
            resp_403 = self.client.post('/api/ai-quote', json={'action': 'list'},
                                        headers={'Authorization': 'Bearer tok-1'})
        self.assertEqual(resp_ok.status_code, 200)
        self.assertEqual(resp_403.status_code, 403)
        self.assertRegex(resp_403.headers.get('X-Request-Id', ''), r'^[0-9a-f]{16}$')
        auth_events = self.read_events(event='auth_event')
        self.assertTrue(any(e['data'].get('step') == 'user' and e['outcome'] == 'degraded' for e in auth_events))
        self.assertTrue(any(e['data'].get('recovered') is True for e in auth_events))
        self.assertTrue(any(e.get('error_code') == 'auth_role_denied' for e in auth_events))

    def test_actor_salt_consistency_domains_and_corrupt_salt(self):
        s1 = obs.actor_salt(self.root)
        s2 = obs.actor_salt(self.root)
        self.assertEqual(s1, s2)
        login_id = obs.actor(s1, 'same-principal')
        internal_id = obs.actor(s1, 'internal:same-principal')
        self.assertTrue(login_id.startswith('u:'))
        self.assertTrue(internal_id.startswith('i:'))
        self.assertNotEqual(login_id[2:], internal_id[2:])

        bad_root = self.root / 'bad-salt'
        (bad_root / 'logs').mkdir(parents=True)
        salt_file = bad_root / 'logs' / '.actor-salt'
        salt_file.write_bytes(b'short-bad-salt')
        sink = obs.acquire(bad_root, True)
        self.addCleanup(obs.release, sink)
        self.assertIsNone(sink.salt(bad_root))
        self.assertIsNone(sink.salt(bad_root))
        self.assertEqual(salt_file.read_bytes(), b'short-bad-salt')
        sink.flush()
        rows = self.read_events(root=bad_root, event='actor_unavailable')
        self.assertEqual(len(rows), 1)

    def test_zero_sensitive_data_leak_across_logs_and_stderr(self):
        store = JobStore(self.root)
        reset_store(store)
        canaries = [
            TOKEN, GEMINI_KEY, GPT_KEY, SEARCH_KEY, SUPA_KEY,
            'CANARY_FILE_SECRET', 'CANARY_PART_SECRET', 'CANARY_NOTE_SECRET',
            'CANARY_SPEC_SECRET', 'CANARY_TITLE_SECRET', 'UPSTREAM_PRIVATE_SECRET',
            'CANARY_UNKNOWN_FIELD_KEY', 'CANARY_RAW_EXCEPTION_MSG',
        ]
        stderr_buf = io.StringIO()

        def model_transport(request):
            return httpx.Response(500, json={'error': {
                'type': f'err.{GPT_KEY}.bad',
                'message': 'UPSTREAM_PRIVATE_SECRET detail',
            }})

        with patch.dict(os.environ, {'AI_QUOTE_LOG_STDERR': '1'}), \
             patch.object(sys, 'stderr', stderr_buf), \
             patch('server.ai_quote.pipeline.httpx.AsyncClient',
                   side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=httpx.MockTransport(model_transport), **kw)):
            store.sink.stderr = 1
            resp = self.client.post(
                '/api/internal/bom',
                data={
                    'drawings': (make_png(), 'CANARY_PART_SECRET+CANARY_FILE_SECRET.png'),
                    'notes': 'CANARY_NOTE_SECRET',
                    'modelKey': 'gpt', 'analysisDepth': 'fast',
                },
                headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'},
            )
            self.assertEqual(resp.status_code, 202)
            self.assertTrue(store.wait_for_idle(10))

            # Trigger an unhandled exception with sensitive text in str(error)
            with patch.object(store, 'list_bom_jobs', side_effect=RuntimeError('CANARY_RAW_EXCEPTION_MSG')):
                resp500 = self.client.post('/api/internal/bom', json={'action': 'list-jobs'},
                                           headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
                self.assertEqual(resp500.status_code, 500)

        store.sink.flush()
        all_text = stderr_buf.getvalue()
        for path in (self.root / 'logs').glob('events.jsonl*'):
            all_text += '\n' + path.read_text('utf-8')
        for canary in canaries:
            self.assertNotIn(canary, all_text)
            self.assertNotIn(canary.casefold(), all_text.casefold())
        self.assertTrue(self.read_events(event='unhandled_error'))
        self.assertEqual(self.read_events(event='transition_lost'), [])
        unhandled = self.read_events(event='unhandled_error')[-1]
        self.assertEqual(unhandled['data']['exc_type'], 'RuntimeError')
        self.assertTrue(unhandled['data'].get('where'))


class ConcurrencyAndCancelTest(BaseObsTest):
    def test_interleaved_actors_and_projects_do_not_crosstalk(self):
        store = JobStore(self.root)
        reset_store(store)

        def fake_model(channel, effort, instructions, text, images, schema, *, schema_name, cancel_event):
            ctx = obs.capture_context()
            obs.record_call(channel.key, dict(input_tokens=11 if ctx.project_id == p1 else 31))
            time.sleep(0.02)
            return json.dumps(valid_bom_payload() if schema_name == 'harness_bom' else valid_bom_audit())

        with patch.object(pipeline, 'call_model_json', side_effect=fake_model):
            p1 = self.client.post('/api/internal/bom', json={'action': 'create-project', 'name': 'P1',
                                                             'analysisDepth': 'fast', 'modelKey': 'gpt'},
                                  headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'}).get_json()['id']
            p2 = self.client.post('/api/internal/bom', json={'action': 'create-project', 'name': 'P2',
                                                             'analysisDepth': 'fast', 'modelKey': 'gpt'},
                                  headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-b'}).get_json()['id']
            items = {}
            for caller, pid in (('caller-a', p1), ('caller-b', p2)):
                items[pid] = []
                for idx in (1, 2):
                    r = self.client.post('/api/internal/bom', data={
                        'projectId': pid, 'itemOrder': str(idx), 'drawings': (make_png(), f'P{idx}.png'),
                    }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': caller})
                    self.assertEqual(r.status_code, 201)
                    items[pid].append(r.get_json()['id'])
            s1 = self.client.post('/api/internal/bom', json={'action': 'start-project', 'projectId': p1},
                                  headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            s2 = self.client.post('/api/internal/bom', json={'action': 'start-project', 'projectId': p2},
                                  headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-b'})
            self.assertEqual((s1.status_code, s2.status_code), (202, 202))
            self.assertTrue(store.wait_for_idle(15))

        finished_jobs = self.read_events(event='job_finished')
        self.assertEqual(len(finished_jobs), 4)
        by_job = {e['job_id']: e for e in finished_jobs}
        for pid, jids in items.items():
            for jid in jids:
                self.assertEqual(by_job[jid]['project_id'], pid)
        finished_projects = self.read_events(event='project_finished')
        self.assertEqual({e['project_id'] for e in finished_projects}, {p1, p2})
        self.assertNotEqual(finished_projects[0]['actor'], finished_projects[1]['actor'])
        for project in finished_projects:
            pid = project['project_id']
            usage = project['data']['usage']
            self.assertEqual(usage['input_tokens'], usage['calls'] * (11 if pid == p1 else 31))
            self.assertEqual(usage['calls'], sum(by_job[j]['data'].get('usage', {}).get('calls', 0)
                                                for j in items[pid]))
        with store.connection() as db:
            persisted = {row['id']: json.loads(row['usage_json']) for table in ('ai_quote_projects', 'ai_quote_jobs')
                         for row in db.execute(f'SELECT id, usage_json FROM {table}')}
            for event in finished_jobs + finished_projects:
                ledger = persisted[event.get('job_id') or event['project_id']]
                self.assertEqual(ledger.get('usage'), event['data'].get('usage'))
                self.assertEqual(ledger['timings_ms'], event['data']['timings_ms'])
            db.execute('UPDATE ai_quote_projects SET usage_json=NULL WHERE id=?', (p1,))
            db.execute('UPDATE ai_quote_jobs SET usage_json=NULL WHERE project_id=?', (p1,))
            db.execute("UPDATE ai_quote_projects SET usage_json='{}' WHERE id=?", (p2,))
        store.initialize()
        store.initialize()
        with store.connection() as db:
            for table in ('ai_quote_jobs', 'ai_quote_projects'):
                for key, raw in db.execute(f'SELECT id,usage_json FROM {table}'):
                    self.assertEqual(json.loads(raw), {} if key == p2 else persisted[key])

    def test_upstream_semaphore_inflight_cap_and_cleanup_on_cancel_and_timeout(self):
        sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, sink)
        sem = threading.BoundedSemaphore(2)
        gate = threading.Event()
        entered = threading.Barrier(2)
        peak = {'max': 0, 'cur': 0}
        lock = threading.Lock()

        def transport(request):
            with lock:
                peak['cur'] += 1
                peak['max'] = max(peak['max'], peak['cur'])
            try:
                if peak['max'] <= 2:
                    with patch.dict(os.environ):
                        pass
                try:
                    entered.wait(timeout=1.5)
                except threading.BrokenBarrierError:
                    pass
                gate.wait(timeout=2)
                return httpx.Response(200, headers={'content-type': 'text/event-stream'},
                                      content=sse_bytes(gpt_events(valid_bom_payload())))
            finally:
                with lock:
                    peak['cur'] -= 1

        ch = pipeline.load_channel('gpt')
        schema = bom_extract.BomDrawing.model_json_schema()

        def call_one(cancel=None):
            with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())):
                return pipeline.call_model_json(ch, 'low', 'inst', 'txt', [], schema,
                                                schema_name='harness_bom', cancel_event=cancel)

        with patch.object(pipeline, 'UPSTREAM', sem), \
             patch.object(pipeline, 'UPSTREAM_LIMIT', 2), \
             patch.object(pipeline, '_inflight', 0), \
             patch('server.ai_quote.pipeline.httpx.AsyncClient',
                   side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=httpx.MockTransport(transport), **kw)):
            with ThreadPoolExecutor(max_workers=3) as pool:
                f1 = pool.submit(call_one)
                f2 = pool.submit(call_one)
                cancel = threading.Event()
                f3 = pool.submit(call_one, cancel)
                time.sleep(0.1)
                cancel.set()
                gate.set()
                self.assertTrue(f1.result(timeout=5))
                self.assertTrue(f2.result(timeout=5))
                with self.assertRaises(pipeline.JobCancelled):
                    f3.result(timeout=5)
            self.assertLessEqual(peak['max'], 2)
            self.assertEqual(pipeline._inflight, 0)
            # Verify both permits can be reacquired cleanly
            self.assertTrue(sem.acquire(blocking=False))
            self.assertTrue(sem.acquire(blocking=False))
            sem.release()
            sem.release()

    def test_cancel_running_job_records_unique_terminal_and_cancel_request_id(self):
        store = JobStore(self.root)
        reset_store(store)
        started = threading.Event()

        def slow_model(channel, effort, instructions, text, images, schema, *, schema_name, cancel_event):
            started.set()
            cancel_event.wait(5)
            pipeline.check_cancelled(cancel_event)
            return json.dumps(valid_bom_payload())

        with patch.object(pipeline, 'call_model_json', side_effect=slow_model):
            r = self.client.post('/api/internal/bom', data={
                'drawings': (make_png(), 'a.png'), 'modelKey': 'gpt', 'analysisDepth': 'fast',
            }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            job_id = r.get_json()['id']
            self.assertTrue(started.wait(5))
            c1 = self.client.post('/api/internal/bom', json={'action': 'cancel-job', 'jobId': job_id},
                                  headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            cancel_rid = c1.headers['X-Request-Id']
            c2 = self.client.post('/api/internal/bom', json={'action': 'cancel-job', 'jobId': job_id},
                                  headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            self.assertEqual((c1.status_code, c2.status_code), (200, 200))
            self.assertTrue(store.wait_for_idle(10))

        finished = [e for e in self.read_events(event='job_finished') if e.get('job_id') == job_id]
        self.assertEqual(len(finished), 1)
        self.assertEqual(finished[0]['data']['status'], 'cancelled')
        self.assertEqual(finished[0]['data']['cancel_request_id'], cancel_rid)


class ModelAndSchemaTest(BaseObsTest):
    def test_429_retry_recovery_overflow_delay_limit_and_sse_rate_limit(self):
        sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, sink)
        ch = pipeline.load_channel('gpt')
        schema = bom_extract.BomDrawing.model_json_schema()

        # 1) 429 with Retry-After=0 then 200 recovery
        seq = iter([
            httpx.Response(429, headers={'retry-after': '0'}, json={'error': {'type': 'rate_limit'}}),
            httpx.Response(200, headers={'content-type': 'text/event-stream'},
                           content=sse_bytes(gpt_events(valid_bom_payload()))),
        ])
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
             patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 0), \
             patch('server.ai_quote.pipeline.httpx.AsyncClient',
                   side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=httpx.MockTransport(lambda _r: next(seq)), **kw)):
            out = pipeline.call_model_json(ch, 'low', 'i', 't', [], schema, schema_name='harness_bom')
            self.assertTrue(out)

        # 2) Retry-After=16 -> delay_limit abort (only 1 attempt)
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
             patch('server.ai_quote.pipeline.httpx.AsyncClient',
                   side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=httpx.MockTransport(
                       lambda _r: httpx.Response(429, headers={'retry-after': '16'})), **kw)):
            with self.assertRaises(pipeline.QuoteError) as err:
                pipeline.call_model_json(ch, 'low', 'i', 't', [], schema, schema_name='harness_bom')
            self.assertEqual(err.exception.status, 429)

        # 3) Retry-After=999 -> overflow
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
             patch('server.ai_quote.pipeline.httpx.AsyncClient',
                   side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=httpx.MockTransport(
                       lambda _r: httpx.Response(429, headers={'retry-after': '999'})), **kw)):
            with self.assertRaises(pipeline.QuoteError):
                pipeline.call_model_json(ch, 'low', 'i', 't', [], schema, schema_name='harness_bom')

        # 4) SSE 200 rate_limit_exceeded -> model_sse_rate_limit, non_retryable
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
             patch('server.ai_quote.pipeline.httpx.AsyncClient',
                   side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=httpx.MockTransport(
                       lambda _r: httpx.Response(200, headers={'content-type': 'text/event-stream'},
                                                 content=sse_bytes([{'type': 'error', 'code': 'rate_limit_exceeded'}]))), **kw)):
            with self.assertRaises(pipeline.QuoteError) as err:
                pipeline.call_model_json(ch, 'low', 'i', 't', [], schema, schema_name='harness_bom')
            self.assertEqual(err.exception.status, 429)

        # 5) SSE 200 gateway 504 timeout before any output -> retries once and recovers
        seq_sse = iter([
            httpx.Response(200, headers={'content-type': 'text/event-stream'},
                           content=sse_bytes([{'type': 'error', 'error': {
                               'type': 'api_error', 'message': 'status_code=504, 等待首个响应超时'}}])),
            httpx.Response(200, headers={'content-type': 'text/event-stream'},
                           content=sse_bytes(gpt_events(valid_bom_payload()))),
        ])
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
             patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 0), \
             patch('server.ai_quote.pipeline.httpx.AsyncClient',
                   side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=httpx.MockTransport(lambda _r: next(seq_sse)), **kw)):
            out_sse = pipeline.call_model_json(ch, 'low', 'i', 't', [], schema, schema_name='harness_bom')
            self.assertTrue(out_sse)

        sink.flush()
        calls = self.read_events(event='upstream_call')
        self.assertEqual(sum(1 for c in calls if c['data']['recovered'] is True and c['data']['sent_count'] == 2), 2)
        retries = self.read_events(event='upstream_retry')
        self.assertTrue(any(r['data']['reason'] == 'retry' and r['error_code'] == 'model_sse_timeout' for r in retries))
        self.assertTrue(any(r['data']['reason'] == 'retry' and r['error_code'] == 'model_http_429' for r in retries))
        self.assertTrue(any(r['data']['reason'] == 'delay_limit' and r['data']['retry_after_kind'] == 'seconds' for r in retries))
        self.assertTrue(any(r['data']['retry_after_kind'] == 'overflow' for r in retries))
        self.assertTrue(any(r['error_code'] == 'model_sse_rate_limit' and r['data']['reason'] == 'non_retryable' for r in retries))

    def test_schema_validation_drift_duplicate_key_and_critic_degraded(self):
        sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, sink)
        ch = pipeline.load_channel('gemini')
        page = self.root / 'page-0.png'
        page.write_bytes(make_png().getvalue())

        # Duplicate key
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
             patch.object(pipeline, 'call_model_json', return_value='{"title":"A","title":"B"}'):
            with self.assertRaises(pipeline.QuoteError):
                bom_extract.extract_bom([page], '', ch)

        # Pydantic drift with unknown extra field (must sanitize field name to 'other')
        bad = {**valid_bom_payload(), 'secretDynamicKey': 'SHOULD_NOT_LEAK'}
        bad['bomItems'][0]['netQty'] = 10
        bad['bomItems'][0]['cutQty'] = 1
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
             patch.object(pipeline, 'call_model_json', return_value=json.dumps(bad)):
            with self.assertRaises(pipeline.QuoteError):
                bom_extract.extract_bom([page], '', ch)

        # BOM critic degradation preserves initial result
        store = JobStore(self.root)
        reset_store(store)

        def bom_model(channel, effort, instructions, text, images, schema, *, schema_name, cancel_event):
            if schema_name == 'harness_bom_audit':
                raise pipeline.QuoteError('分析服务暂时异常。', 502)
            return json.dumps(valid_bom_payload())

        with patch.object(pipeline, 'call_model_json', side_effect=bom_model):
            r = self.client.post('/api/internal/bom', data={
                'drawings': (make_png(), 'x.png'), 'modelKey': 'gpt', 'analysisDepth': 'deep',
            }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            self.assertEqual(r.status_code, 202)
            self.assertTrue(store.wait_for_idle(10))

        sink.flush()
        sv = self.read_events(event='schema_validation_failed')
        self.assertTrue(any(e['data']['reason'] == 'duplicate_key' for e in sv))
        pyd = [e for e in sv if e['data']['reason'] == 'pydantic']
        self.assertTrue(pyd)
        self.assertNotIn('secretDynamicKey', json.dumps(pyd))
        self.assertTrue(self.read_events(event='critic_degraded'))


class UsageLedgerTest(BaseObsTest):
    def setUp(self):
        super().setUp()
        self.sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, self.sink)
        self.work = obs.Work()
        self.enterContext(patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 0))
        self.enterContext(patch.object(pipeline.random, 'uniform', return_value=0))

    def queue(self, project, job):
        ctx = obs.Context(self.sink, request_id=obs.new_id(), project_id=project, work=self.work)
        self.work.queue(ctx, 'project', dict(id=project, item_count=1), 1)
        with obs.bind_context(ctx, job_id=job) as child:
            self.work.queue(child, 'item', dict(id=job, page_count=1, model_key='gemini',
                                                reasoning_effort='high', analysis_depth='deep'))
            return child

    def call(self, channel, *responses):
        sequence = iter(responses)

        def transport(request):
            response = next(sequence)
            if isinstance(response, Exception):
                raise response
            return response

        with patch.object(httpx, 'AsyncClient', side_effect=lambda **kw: REAL_ASYNC_CLIENT(
                transport=httpx.MockTransport(transport), **kw)):
            return pipeline.call_model_json(pipeline.load_channel(channel), 'high', 'i', 't', [], {}, 'harness')

    def test_stream_and_json_usage_across_retries_and_terminals(self):
        project, job = 'a' * 32, 'b' * 32
        ctx = self.queue(project, job)
        gemini = gemini_events({})
        gemini[0]['message']['usage'].update(cache_read_input_tokens=23, cache_creation_input_tokens=9)
        gemini[2]['usage'].update(input_tokens=-1, cache_read_input_tokens=True)
        gpt = gpt_events({})
        gpt[0]['response']['usage'].update(input_tokens_details=dict(cached_tokens=60),
                                           output_tokens_details=dict(reasoning_tokens=8))
        headers = {'content-type': 'text/event-stream'}
        with obs.bind_context(ctx), self.assertLogs(pipeline.logger, 'WARNING'):
            self.call('gemini', httpx.ConnectTimeout(''), httpx.Response(200, headers=headers,
                      content=sse_bytes(gemini[:1])), httpx.Response(200, headers=headers, content=sse_bytes(gemini)))
            self.call('gpt', httpx.Response(503), httpx.Response(200, headers=headers, content=sse_bytes(gpt)))
            self.call('gpt', httpx.Response(200, json=gpt[0]['response']))
            self.work.finish(job, 'completed', parent=project)
            self.work.finish(project, 'completed', project=True)
        self.sink.flush()
        attempts = self.read_events(event='upstream_attempt')
        self.assertEqual(len(attempts), 6)
        self.assertEqual(attempts[2]['data']['output_tokens'], 30)
        calls = self.read_events(event='upstream_call')
        self.assertEqual(len(calls), 3)
        first = calls[0]['data']
        self.assertEqual((first['input_tokens'], first['output_tokens'], first['cache_read_input_tokens'],
                          first['cache_creation_input_tokens']), (160, 40, 46, 18))
        self.assertEqual((first['usage_attempts'], first['missing_usage_attempts'], first['connect_timeouts']),
                         (2, 0, 1))
        self.assertEqual(calls[1]['data']['missing_usage_attempts'], 1)
        for row in calls[1:]:
            self.assertEqual((row['data']['cached_tokens'], row['data']['reasoning_tokens']), (60, 8))
        for event in ('job_finished', 'project_finished'):
            terminal, = self.read_events(event=event)
            data = terminal['data']
            self.assertTrue(data['usage_partial'])
            self.assertEqual(data['usage'], dict(calls=3, attempts=6, usage_attempts=4, missing_usage_attempts=1,
                connect_timeouts=1, input_tokens=400, output_tokens=130, cache_creation_input_tokens=18,
                cache_read_input_tokens=46, cached_tokens=120, reasoning_tokens=16,
                model_elapsed_ms=sum(c['elapsed_ms'] for c in calls),
                queue_wait_ms=sum(c['data']['total_queue_wait_ms'] for c in calls),
                backoff_ms=sum(c['data']['backoff_ms'] for c in calls)))
            self.assertEqual(data['gemini_usage']['calls'], 1)
            self.assertEqual(data['gpt_usage']['calls'], 2)

    def test_cancel_late_calls_and_retry_isolation(self):
        pid, jid = '1' * 32, '2' * 32
        old = self.queue(pid, jid)
        with obs.bind_context(old):
            obs.begin_call()
        self.work.finish(jid, 'cancelled', parent=pid, cancel=obs.new_id())
        self.work.finish(jid, 'cancelled', parent=pid, cancel=obs.new_id())
        self.work.finish(pid, 'cancelled', project=True)
        self.work.finish(pid, 'cancelled', project=True)
        retry = self.queue(pid, jid)
        with obs.bind_context(old):
            obs.record_call('gemini', dict(input_tokens=999))
            self.work.finish(jid, 'failed', parent=pid)
        with obs.bind_context(retry):
            obs.record_call('gpt', dict(input_tokens=7))
            self.work.finish(jid, 'completed', parent=pid)
            self.work.finish(pid, 'completed', project=True)
        self.sink.flush()
        for event in ('job_finished', 'project_finished'):
            cancelled, completed = self.read_events(event=event)
            self.assertTrue(cancelled['data']['usage_partial'])
            self.assertNotIn('usage', cancelled['data'])
            self.assertFalse(completed['data']['usage_partial'])
            self.assertEqual(completed['data']['usage']['input_tokens'], 7)
            self.assertNotIn('gemini_usage', completed['data'])

    def test_terminal_whitelist_and_line_limit(self):
        usage = dict.fromkeys(obs.USAGE_KEYS, 2**63 - 1)
        fields = dict(scope='project', origin='run', status='completed', usage=usage, gemini_usage=usage,
                      gpt_usage=usage, usage_partial=False, timings_ms=dict.fromkeys(obs.NESTED['timings_ms'], 10))
        ctx = obs.Context(self.sink, project_id='a' * 32, request_id=obs.new_id(), job_kind='bom')
        raw = obs.encode('project_finished', ctx, 'ok', None, 'INFO', 10, fields)
        self.assertLessEqual(len(raw), 4096)
        row = json.loads(raw)
        self.assertTrue(obs.validate(row))
        self.assertEqual(row['data']['usage'], usage)
        for invalid in ({'price': 3}, {'input_tokens': False}, {'calls': -1}, {'cached_tokens': TOKEN}):
            fields['usage'] = invalid
            self.assertFalse(obs.validate(dict(row, data=fields)))
            clean = obs.encode('project_finished', ctx, 'ok', None, 'INFO', 10, fields)
            self.assertNotIn('usage', json.loads(clean)['data'])
            self.assertNotIn(TOKEN.encode(), clean)


class PipelineAndStorageTest(BaseObsTest):
    def test_render_failure_cache_hit_quota_rejection_and_revision_conflict(self):
        store = JobStore(self.root)
        reset_store(store)

        # Render failure
        bad_file = io.BytesIO(b'not-a-valid-png')
        r_bad = self.client.post('/api/internal/bom', data={
            'drawings': (bad_file, 'broken.png'), 'modelKey': 'gpt', 'analysisDepth': 'fast',
        }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
        self.assertEqual(r_bad.status_code, 422)
        self.assertTrue(self.read_events(event='render_failed'))

        # Cache miss -> publish -> cache hit
        png_bytes = make_png().getvalue()
        with patch.object(pipeline, 'call_model_json', return_value=json.dumps(valid_bom_payload())):
            r1 = self.client.post('/api/internal/bom', data={
                'drawings': (io.BytesIO(png_bytes), 'a.png'), 'modelKey': 'gpt', 'analysisDepth': 'fast',
            }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            self.assertEqual(r1.status_code, 202)
            job1 = r1.get_json()['id']
            self.assertTrue(store.wait_for_idle(10))

            r2 = self.client.post('/api/internal/bom', data={
                'drawings': (io.BytesIO(png_bytes), 'b.png'), 'modelKey': 'gpt', 'analysisDepth': 'fast',
            }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            self.assertEqual(r2.status_code, 202)
            self.assertTrue(store.wait_for_idle(10))

        cache_events = self.read_events(event='cache_event')
        self.assertTrue(any(e['data']['op'] == 'lookup' and e['data']['reason'] == 'hit' for e in cache_events))
        self.assertTrue(any(e['data']['op'] == 'publish' and e['outcome'] == 'ok' for e in cache_events))

        # Revision success + 409 conflict
        rev_body = {
            'action': 'revise-job', 'jobId': job1, 'expectedRevision': 0,
            'title': '新标题', 'lengthMm': 500, 'questions': [], 'techRequirements': [],
            'bomItems': [{
                'previousIndex': 0, 'category': '电线', 'spec': 'UL1007 22AWG', 'brand': '未指定',
                'colorOrCode': '红色', 'unit': 'M', 'netQty': 0.5, 'cutQty': 0.6,
                'customerSupplied': False, 'note': '人工调整', 'drawingQty': '500mm', 'sourceTag': '图纸BOM',
            }],
        }
        ok_rev = self.client.post('/api/internal/bom', json=rev_body,
                                  headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
        self.assertEqual(ok_rev.status_code, 200)
        conflict_rev = self.client.post('/api/internal/bom', json=rev_body,
                                        headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
        self.assertEqual(conflict_rev.status_code, 409)
        revs = self.read_events(event='revision_event')
        self.assertTrue(any(e['data']['reason'] == 'committed' for e in revs))
        self.assertTrue(any(e.get('error_code') == 'revision_conflict' for e in revs))

        # Quota rejection
        store.internal_active_limit = 1
        store.internal_reserved = 1
        r_quota = self.client.post('/api/internal/bom', data={
            'drawings': (io.BytesIO(png_bytes), 'q.png'), 'modelKey': 'gpt', 'analysisDepth': 'fast',
        }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
        self.assertEqual(r_quota.status_code, 429)
        store.internal_reserved = 0
        self.assertTrue(any(e.get('error_code') == 'quota_internal' for e in self.read_events(event='quota_rejected')))

    def test_dependency_degradation_and_restart_recovery(self):
        store = JobStore(self.root)
        reset_store(store)
        with obs.bind_context(obs.Context(store.sink, entry='login', job_kind='quote', request_id=obs.new_id())):
            client = REAL_CLIENT(base_url='https://supabase.invalid',
                                 transport=httpx.MockTransport(lambda _r: httpx.Response(503)))
            with self.assertLogs(catalog_match.logger, 'WARNING'):
                self.assertEqual(catalog_match.fetch_catalog_prices(client), [])
                self.assertEqual(catalog_match.fetch_historical_bom_prices(client), [])
            client.close()

            with patch('server.ai_quote.web_search.httpx.AsyncClient',
                       side_effect=lambda **kw: REAL_ASYNC_CLIENT(
                           transport=httpx.MockTransport(lambda _r: httpx.Response(429)), **kw)), \
                 self.assertLogs(web_search.logger, 'WARNING'):
                _, meta = web_search.search_materials([{
                    'category': '连接器', 'spec': 'PHR-4', 'brand': 'JST', 'colorOrCode': 'PHR-4',
                    'unit': 'PCS', 'cutQty': 2, 'customerSupplied': False, 'confidence': 'C',
                }], 100)
                self.assertEqual(meta['status'], 'error')

        deps = self.read_events(event='dependency_event')
        self.assertTrue(any(e['data']['dep'] == 'catalog' and e['outcome'] == 'degraded' for e in deps))
        self.assertTrue(any(e['data']['dep'] == 'historical' and e['outcome'] == 'degraded' for e in deps))
        self.assertTrue(any(e['data']['dep'] == 'search' and e['error_code'] == 'search_http_429' for e in deps))

        # Seed a running job and re-initialize store to verify restart recovery telemetry
        with store.connection() as db:
            ts = jobs.now()
            db.execute("""INSERT INTO ai_quote_jobs (id,user_id,title,file_names_json,page_count,notes,quantity,mode,
                          model_key,model_label,reasoning_effort,analysis_depth,critic_model_key,status,stage,
                          created_at,updated_at,job_kind)
                          VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?, 'running','analyzing',?,?,'bom')""",
                       ('a' * 32, 'internal:caller-a', 't', '["a.png"]', 1, '', 1, 'bom',
                        'gpt', 'GPT', 'high', 'fast', 'auto', ts, ts))
        reset_store()
        store2 = JobStore(self.root)
        reset_store(store2)
        inits = self.read_events(event='service_init')
        self.assertTrue(any(e['data']['recovered_jobs'] >= 1 for e in inits))


class OpsRotationNoiseTest(BaseObsTest):
    def test_rotation_half_line_recovery_and_fail_open(self):
        with patch.dict(os.environ, {'AI_QUOTE_LOG_MAX_BYTES': '4096', 'AI_QUOTE_LOG_BACKUPS': '2'}):
            sink = obs.acquire(self.root, True)
            self.addCleanup(obs.release, sink)
            (self.root / 'logs').mkdir(exist_ok=True)
            (self.root / 'logs' / 'events.jsonl').write_bytes(b'{"half":true')
            with obs.bind_context(obs.Context(sink, entry='system', request_id=obs.new_id())):
                for _ in range(40):
                    obs.emit('work_started', scope='single', queue_ms=1)
            sink.flush()
            files = sorted((self.root / 'logs').glob('events.jsonl*'))
            self.assertLessEqual(len(files), 3)
            self.assertGreaterEqual(len(files), 2)
            for f in files:
                self.assertLessEqual(f.stat().st_size, 4096)

        # Fail-open when write fails
        bad_dir = self.root / 'unwritable-file'
        bad_dir.write_text('not-a-dir', encoding='utf-8')
        sink2 = obs.Sink(bad_dir)
        self.addCleanup(sink2.close)
        with obs.bind_context(obs.Context(sink2, entry='system', request_id=obs.new_id())):
            obs.emit('work_started', scope='single', queue_ms=0)
        sink2.flush()
        self.assertGreaterEqual(sink2.write_failures, 1)

    def test_polling_noise_aggregation_and_waitress_sanitization(self):
        sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, sink)
        with obs.bind_context(obs.Context(sink, entry='login', job_kind='bom', action='get-job',
                                          request_id=obs.new_id())):
            now = obs.clock()
            for _ in range(1000):
                obs.http_end('public', 'POST', 200, 32, now)
            # Poll under 2000ms (e.g. 1200ms overseas auth RTT) still aggregates
            obs.http_end('public', 'POST', 200, 32, now - 1.2)
            # Slow poll (>=2000ms) must emit individual http_request
            obs.http_end('public', 'POST', 200, 32, now - 2.2)
            # Failed poll must emit individual http_request
            obs.http_end('public', 'POST', 500, 32, now)
        sink.summaries(force=True)
        sink.flush()

        polls = self.read_events(event='poll_summary')
        self.assertEqual(len(polls), 1)
        self.assertEqual(polls[0]['data']['count'], 1001)
        reqs = self.read_events(event='http_request')
        self.assertEqual(len(reqs), 2)
        self.assertEqual({r['data']['http_status'] for r in reqs}, {200, 500})

        # Waitress sanitized server_event
        obs.install_server_handler(lambda: sink)
        logging.getLogger('waitress.queue').warning('Task queue depth is %d', 12)
        logging.getLogger('waitress').error('Exception while serving /secret/path')
        sink.flush()
        srv = self.read_events(event='server_event')
        self.assertTrue(any(e['data']['kind'] == 'queue_depth' and e['data']['queue_depth'] == 12 for e in srv))
        self.assertTrue(any(e['data']['kind'] == 'worker_exception' for e in srv))
        self.assertNotIn('/secret/path', json.dumps(srv))


class DiagCliTest(BaseObsTest):
    def run_diag(self, *args):
        return subprocess.run(
            [sys.executable, '-B', '-m', 'server.ai_quote.diag', *args],
            capture_output=True, text=True, check=False,
            env={**os.environ, 'AI_QUOTE_DATA_DIR': str(self.root), 'AI_QUOTE_LOG_DIR': ''},
        )

    def test_cli_summary_errors_trace_health_snapshot_and_readonly(self):
        store = JobStore(self.root)
        reset_store(store)
        with patch.object(pipeline, 'call_model_json', return_value=json.dumps(valid_bom_payload())):
            resp = self.client.post('/api/internal/bom', data={
                'drawings': (make_png(), 'diag.png'), 'modelKey': 'gpt', 'analysisDepth': 'fast',
            }, headers={'X-Internal-Token': TOKEN, 'X-Caller-Id': 'caller-a'})
            rid = resp.headers['X-Request-Id']
            jid = resp.get_json()['id']
            self.assertTrue(store.wait_for_idle(10))
        store.sink.flush()
        reset_store()

        # Append one corrupt line and one unknown version line
        log_file = self.root / 'logs' / 'events.jsonl'
        with log_file.open('ab') as fh:
            fh.write(b'not-json-at-all\n{"v":99,"ts":"2026-12-18T00:00:00.000Z"}\n')

        before_files = {p.name: (p.stat().st_size, p.stat().st_mtime_ns) for p in self.root.iterdir()}

        for cmd in (
            ('summary', '--data-dir', str(self.root), '--since', '24h'),
            ('errors', '--data-dir', str(self.root), '--since', '24h', '--format', 'text'),
            ('trace', '--data-dir', str(self.root), '--request', rid),
            ('trace', '--data-dir', str(self.root), '--job', jid),
            ('health', '--data-dir', str(self.root)),
        ):
            proc = self.run_diag(*cmd)
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)

        trace_json = json.loads(self.run_diag('trace', '--data-dir', str(self.root), '--job', jid).stdout)
        self.assertEqual(trace_json['result']['status'], 'matched')
        self.assertGreaterEqual(trace_json['coverage']['corrupt_lines'], 1)
        self.assertGreaterEqual(trace_json['coverage']['unknown_versions'], 1)

        summary_json = json.loads(self.run_diag('summary', '--data-dir', str(self.root), '--since', '24h').stdout)
        self.assertIsNone(summary_json['result']['rates']['recovery']['rate'])

        # Strictly read-only on state directory
        after_files = {p.name: (p.stat().st_size, p.stat().st_mtime_ns) for p in self.root.iterdir()}
        self.assertEqual(before_files, after_files)

        # Snapshot DB checks: reject active jobs.db, reject sidecar, accept standalone static copy
        active_snap = json.loads(self.run_diag('health', '--data-dir', str(self.root),
                                               '--snapshot-db', str(self.root / 'jobs.db')).stdout)
        self.assertEqual(active_snap['result']['snapshot']['status'], 'active')

        snap_path = self.root / 'offline-copy.db'
        with closing(sqlite3.connect(self.root / 'jobs.db')) as src, closing(sqlite3.connect(snap_path)) as dst:
            src.backup(dst)
        for ext in ('-wal', '-shm', '-journal'):
            Path(str(snap_path) + ext).unlink(missing_ok=True)
        ok_snap = self.run_diag('health', '--data-dir', str(self.root), '--snapshot-db', str(snap_path))
        self.assertEqual(ok_snap.returncode, 0)
        self.assertEqual(json.loads(ok_snap.stdout)['result']['snapshot']['status'], 'ok')

        # Sidecar rejection
        Path(str(snap_path) + '-wal').write_bytes(b'wal')
        bad_snap = self.run_diag('health', '--data-dir', str(self.root), '--snapshot-db', str(snap_path))
        self.assertEqual(bad_snap.returncode, 1)
        self.assertEqual(json.loads(bad_snap.stdout)['result']['snapshot']['status'], 'sidecar')

        # Missing dir -> exit 1; invalid args -> exit 2 without echoing bad value
        miss = self.run_diag('health', '--data-dir', str(self.root / 'does-not-exist'))
        self.assertEqual(miss.returncode, 1)
        bad_arg = self.run_diag('trace', '--request', 'BAD_SECRET_ARG_VALUE')
        self.assertEqual(bad_arg.returncode, 2)
        self.assertNotIn('BAD_SECRET_ARG_VALUE', bad_arg.stdout + bad_arg.stderr)

    def test_usage_window_project_snapshots_and_trace_before_truncation(self):
        pid, jid = 'a' * 32, 'b' * 32
        old, new = '1' * 16, '2' * 16
        path = self.root / 'logs' / 'events.jsonl'
        path.parent.mkdir(exist_ok=True)
        model = dict(channel='gpt', schema_name='harness_bom', effort='high')
        with path.open('wb') as stream:
            def write(event, elapsed=None, outcome='ok', code=None, **fields):
                stream.write(obs.encode(event, ctx, outcome, code, 'INFO', elapsed, fields))

            ctx = obs.Context(project_id=pid, request_id=old, job_kind='bom', job_id=jid)
            write('upstream_attempt', 15, 'failed', 'model_connect_timeout', attempt=1, sent=True,
                  phase='connect', **model)
            write('upstream_attempt', 26, attempt=2, sent=True, phase='stream', input_tokens=80, output_tokens=25,
                  first_event_ms=10, queue_wait_ms=8, **model)
            write('upstream_call', 50, attempts=2, sent_count=2, total_queue_wait_ms=9, recovered=True,
                  final_outcome='ok', **model)
            write('job_finished', status='completed', scope='item', origin='run')
            ctx = obs.Context(project_id=pid, request_id=old)
            write('project_finished', status='partial_failed', scope='project', origin='run',
                  timings_ms=dict(total=77))
            ctx = obs.Context(project_id=pid, request_id=new, job_kind='bom', job_id=jid)
            write('upstream_attempt', 20, 'failed', 'model_http_503', attempt=1, sent=True, phase='headers', **model)
            write('upstream_attempt', 30, attempt=2, sent=True, phase='stream', input_tokens=30, output_tokens=10,
                  cached_tokens=8, reasoning_tokens=4, first_event_ms=18, **model)
            write('upstream_call', 70, attempts=2, sent_count=2, total_queue_wait_ms=3, recovered=True,
                  final_outcome='ok', backoff_ms=17, input_tokens=30, output_tokens=10, **model)
            write('job_finished', status='failed', scope='item', origin='run', usage=dict(input_tokens=30))
            ctx = obs.Context(project_id=pid, request_id=new)
            write('project_finished', status='failed', scope='project', origin='run', timings_ms=dict(total=81),
                  usage=dict(input_tokens=95, model_elapsed_ms=100), gpt_usage=dict(input_tokens=95))
            for _ in range(210):
                write('work_started', outcome=None, scope='item', queue_ms=1)

        with patch.dict(os.environ):
            os.environ.pop('AI_QUOTE_DIAG_PRICING_JSON', None)
            summary = json.loads(self.run_diag('summary').stdout)['result']
        self.assertEqual(summary['estimated_cost'], dict(enabled=False, amount=None, currency=None,
                                                        pricing_version=None, by_channel={}, partial=False))
        model = summary['models']['gpt/harness_bom']
        self.assertEqual((model['attempts'], model['calls'], model['input_tokens'], model['output_tokens'],
                          model['usage_attempts'], model['missing_usage_attempts'], model['connect_timeouts']),
                         (4, 2, 110, 35, 2, 1, 1))
        self.assertEqual((model['call_elapsed_ms'], model['queue_wait_ms'], model['backoff_ms']), (120, 12, 17))
        timing = summary['timings_ms']['upstream_attempt/first_event']
        self.assertEqual((timing['sum_ms'], timing['mean_ms'], timing['min_ms'], timing['max_ms']), (28, 14, 10, 18))
        self.assertEqual(summary['totals']['project_wall_ms_sum'], 158)
        recent, previous = summary['projects']
        self.assertEqual((recent['request_id'], recent['from_terminal'], recent['usage']['input_tokens']),
                         (new, True, 95))
        self.assertEqual((previous['request_id'], previous['from_terminal'], previous['usage']['input_tokens'],
                          previous['model_elapsed_ms'], previous['usage_partial']), (old, False, 80, 50, True))
        trace = json.loads(self.run_diag('trace', '--project', pid).stdout)['result']
        self.assertEqual(len(trace['events']), 200)
        totals = trace['totals']
        self.assertEqual(totals['events_matched'], 220)
        self.assertEqual(totals['usage'], summary['totals']['usage'])
        self.assertEqual((totals['by_channel']['gpt']['input_tokens'], totals['completed_jobs'],
                          totals['failed_jobs'], totals['wall_ms'], totals['backoff_ms']), (110, 1, 1, 158, 17))
        self.assertTrue(totals['usage_partial'])
        signals = json.loads(self.run_diag('health').stdout)['result']['signals']
        self.assertEqual((signals['connect_timeouts'], signals['missing_usage_attempts']), (1, 1))

    def test_pricing_exclusive_units_and_fail_closed(self):
        usage = diag.Usage()
        usage.channels['gpt'].update(attempts=1, input_tokens=100, output_tokens=30, cached_tokens=20,
                                     reasoning_tokens=5)
        prices = dict(input_tokens=2, output_tokens=4, cached_tokens=1, reasoning_tokens=6)
        config = dict(currency='USD', pricing_version='2026-12-18', by_channel=dict(gpt=prices))
        path = self.root / 'diag-pricing.json'
        with patch.dict(os.environ):
            os.environ.pop('AI_QUOTE_DIAG_PRICING_JSON', None)
            diag.write_pricing(self.root, config)
            result = diag.estimated_cost(self.root, usage.result())
            self.assertTrue(result['enabled'])
            self.assertFalse(result['partial'])
            self.assertAlmostEqual(result['amount'], 310 / 1_000_000)
            usage.channels['gemini'].update(attempts=1, input_tokens=10, cache_read_input_tokens=20,
                                            cache_creation_input_tokens=30)
            result = diag.estimated_cost(self.root, usage.result())
            self.assertTrue(result['partial'])
            self.assertIsNone(result['by_channel']['gemini'])
            config['by_channel']['gemini'] = dict(input_tokens=2, output_tokens=3, cache_read_input_tokens=1,
                                                  cache_creation_input_tokens=5)
            os.environ['AI_QUOTE_DIAG_PRICING_JSON'] = json.dumps(config)
            usage.total['missing_usage_attempts'] = 1
            self.assertAlmostEqual(diag.estimated_cost(self.root, usage.result())['amount'], 310 / 1_000_000)
            with tempfile.TemporaryDirectory() as empty:
                result = diag.estimated_cost(Path(empty), usage.result())
            self.assertAlmostEqual(result['amount'], 500 / 1_000_000)
            self.assertTrue(result['partial'])
            os.environ.pop('AI_QUOTE_DIAG_PRICING_JSON')
            for raw in ('{' + TOKEN, json.dumps(config) + ' ' * 16384, json.dumps(dict(config, secret=TOKEN)),
                        json.dumps(dict(config, pricing_version=TOKEN)), json.dumps(config).replace('2,', '-2,')):
                path.write_text(raw, encoding='utf-8')
                result = diag.estimated_cost(self.root, usage.result())
                self.assertFalse(result['enabled'])
                self.assertNotIn(TOKEN, json.dumps(result))

    def test_atomic_private_price_file_and_validation(self):
        config = dict(currency='CNY', pricing_version='v1', by_channel=dict(gpt=dict(input_tokens=1, output_tokens=2)))
        diag.write_pricing(self.root, config)
        path = self.root / 'diag-pricing.json'
        if os.name != 'nt':
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)
        for bad in (dict(config, currency='EUR'), dict(config, by_channel={'gpt': dict(input_tokens=True, output_tokens=1)}),
                    dict(config, by_channel={'gemini': dict(input_tokens=1, output_tokens=1, cached_tokens=1)})):
            with self.assertRaises(ValueError):
                diag.write_pricing(self.root, bad)
        with patch.object(os, 'replace', side_effect=OSError), self.assertRaises(OSError):
            diag.write_pricing(self.root, dict(config, currency='USD'))
        self.assertEqual(diag.read_pricing(self.root), config)
        path.write_bytes(b' ' * (diag.PRICE_LIMIT + 1))
        with self.assertRaises(PermissionError):
            diag.write_pricing(self.root, config)

    def test_project_limit_and_reused_project_id(self):
        report = diag.Report(diag.arguments(['summary']))
        for i in range(35):
            ctx = obs.Context(project_id='f' * 32, request_id=f'{i:016x}')
            row = json.loads(obs.encode('project_finished', ctx, 'ok', None, 'INFO', i,
                                        dict(scope='project', status='completed', origin='run')))
            report.summary(row, row['event'], row['data'])
        projects = report.result()['projects']
        self.assertEqual([p['wall_ms'] for p in projects], list(range(34, 4, -1)))

    def test_cli_byte_limit_truncates_cleanly(self):
        logs_dir = self.root / 'big-logs'
        logs_dir.mkdir()
        sample = json.dumps({
            'v': 1, 'ts': obs.utc(), 'boot_id': obs.BOOT_ID, 'seq': 1,
            'event': 'work_started', 'level': 'INFO', 'data': {'scope': 'single', 'queue_ms': 1},
        }, separators=(',', ':')).encode() + b'\n'
        with (logs_dir / 'events.jsonl').open('wb') as fh:
            for _ in range((1500 * 1024) // len(sample) + 50):
                fh.write(sample)
        proc = self.run_diag('summary', '--log-dir', str(logs_dir), '--max-mib', '1')
        self.assertEqual(proc.returncode, 0)
        payload = json.loads(proc.stdout)
        self.assertTrue(payload['coverage']['truncated'])
        self.assertIn('byte_limit', payload['coverage']['reasons'])
        self.assertLessEqual(payload['coverage']['bytes_scanned'], 1024 * 1024)


class UpstreamRequestIdTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.dict(os.environ, {
            'AI_QUOTE_GPT_ENDPOINT': 'https://gpt.invalid/v1/responses',
            'AI_QUOTE_GPT_MODEL': 'gpt-test',
            'AI_QUOTE_GPT_API_KEY': 'super-secret-gpt-key',
        }))

    def tearDown(self):
        reset_store()

    def test_upstream_request_id_captured_and_sanitized(self):
        sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, sink)
        ch = pipeline.load_channel('gpt')
        schema = bom_extract.BomDrawing.model_json_schema()

        def make_transport(headers):
            def handler(_request):
                return httpx.Response(
                    200,
                    headers={'content-type': 'application/json', **headers},
                    json={'status': 'completed', 'output': [
                        {'type': 'message', 'content': [{'type': 'output_text', 'text': json.dumps(valid_bom_payload())}]}
                    ]},
                )
            return httpx.MockTransport(handler)

        cases = [
            ({'x-request-id': '  req_abc-123.45:ok  '}, 'req_abc-123.45:ok'),
            ({'x-oneapi-request-id': 'oneapi-2026'}, 'oneapi-2026'),
            ({'x-request-id': 'bad value with spaces'}, None),
            ({'x-request-id': 'prefix-super-secret-gpt-key-suffix'}, None),
            ({'x-request-id': 'a' * 97}, None),
        ]
        for hdrs, expected in cases:
            with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id())), \
                    patch('server.ai_quote.pipeline.httpx.AsyncClient',
                          side_effect=lambda **kw: REAL_ASYNC_CLIENT(transport=make_transport(hdrs), **kw)):
                pipeline.call_model_json(ch, 'low', 'inst', 'txt', [], schema, schema_name='harness_bom')
        sink.flush()
        log_path = self.root / 'logs' / 'events.jsonl'
        events = [json.loads(line) for line in log_path.read_text(encoding='utf-8').splitlines() if line.strip()]
        attempts = [e for e in events if e['event'] == 'upstream_attempt']
        self.assertEqual(len(attempts), len(cases))
        for attempt, (_, expected) in zip(attempts, cases):
            self.assertTrue(obs.validate(attempt), attempt)
            self.assertEqual(attempt['data'].get('upstream_request_id'), expected)
        self.assertFalse(obs.valid('upstream_attempt', 'upstream_request_id', 'has space'))
        self.assertFalse(obs.valid('upstream_attempt', 'upstream_request_id', 'x' * 97))
        self.assertTrue(obs.valid('upstream_attempt', 'upstream_request_id', 'req_1:a-b.c'))

    def test_get_page_and_list_revisions_actions_whitelisted_without_external_no_leak(self):
        self.assertIn('get-page', obs.ACTIONS)
        self.assertIn('list-revisions', obs.ACTIONS)
        self.assertIn('normalize_external_project_no', obs.FUNCTIONS)
        self.assertIn('read_page', obs.FUNCTIONS)
        self.assertIn('list_revisions', obs.FUNCTIONS)
        sink = obs.acquire(self.root, True)
        self.addCleanup(obs.release, sink)
        canary_no = 'XM_CANARY_SECRET_NO_999'
        with obs.bind_context(obs.Context(sink, entry='internal', job_kind='bom', request_id=obs.new_id(), action='list-revisions')):
            obs.emit('http_request', route='internal', method='POST', action='list-revisions', http_status=200,
                     externalProjectNo=canary_no)
        with obs.bind_context(obs.Context(sink, entry='login', job_kind='quote', request_id=obs.new_id(), action='get-page')):
            obs.emit('http_request', route='public', method='POST', action='get-page', http_status=200,
                     externalProjectNo=canary_no)
        sink.flush()
        raw = (self.root / 'logs' / 'events.jsonl').read_text(encoding='utf-8')
        self.assertNotIn(canary_no, raw)
        events = [json.loads(line) for line in raw.splitlines() if line.strip()]
        actions = {e['data']['action'] for e in events if e['event'] == 'http_request'}
        self.assertTrue({'get-page', 'list-revisions'} <= actions)
        for event in events:
            self.assertTrue(obs.validate(event), event)

    def test_pdf_archive_whitelist_and_originals_log_dir_guard(self):
        self.assertIn('pdf_archive', obs.MODULES)
        self.assertIn('retry-pdf-archives', obs.ACTIONS)
        for name in (
            'current_actor_meta', 'record_pdf_archives', 'enqueue_pdf_archives',
            'requeue_pending_archives', '_sync_pdf_archive', 'retry_pdf_archives',
            'list_pdf_archives', 'read_pdf_original', 'capture_originals',
            'persist_original_file', 'upload_archive_to_bridge', 'detect_original_format',
        ):
            self.assertIn(name, obs.FUNCTIONS)
        with patch.dict(os.environ, {'AI_QUOTE_LOG_DIR': str(self.root / 'originals')}):
            self.assertEqual(obs.log_directory(self.root, explicit=False), self.root / 'logs')
