"""Local HTTP and SQLite regression coverage for the pure BOM service."""
import io
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Event
from unittest import TestCase
from unittest.mock import patch

import httpx
from PIL import Image
from werkzeug.datastructures import MultiDict

from . import app as app_module, bom_extract, pipeline
from .app import app, reset_store
from .jobs import JobStore


TOKEN = 'test-internal-token-123'
ROUTE = '/api/internal/bom'


class BomApiTest(TestCase):
    def setUp(self):
        env = {
            'AI_QUOTE_INTERNAL_TOKEN': TOKEN,
            'AI_QUOTE_INTERNAL_MAX_ACTIVE_JOBS': '1',
            'AI_QUOTE_MAX_USER_ACTIVE_JOBS': '1',
        }
        for key in ('GEMINI', 'GPT'):
            env.update({f'AI_QUOTE_{key}_ENDPOINT': f'https://{key.lower()}.invalid/v1/model',
                        f'AI_QUOTE_{key}_MODEL': f'{key.lower()}-test',
                        f'AI_QUOTE_{key}_API_KEY': 'fixture-key'})
        self.enterContext(patch.dict(os.environ, env))
        self.read_actor_mock = self.enterContext(patch('server.ai_quote.app.read_actor', side_effect=AssertionError('read_actor called')))
        self.enterContext(patch('server.ai_quote.app.authenticated_client', side_effect=AssertionError('DB called')))
        self.enterContext(patch('server.ai_quote.jobs.web_search.search_materials', side_effect=AssertionError('search called')))
        self.enterContext(patch('server.ai_quote.pipeline.build_quote', side_effect=AssertionError('Excel called')))
        self.path = Path(self.enterContext(TemporaryDirectory()))
        self.store = JobStore(self.path)
        reset_store(self.store)
        self.addCleanup(reset_store)
        self.client = app.test_client()
        self.token = {'X-Internal-Token': TOKEN}
        self.fail_notes = set()
        self.fail_critic = False
        self.invalid_extraction = False
        self.calls = []
        self.enterContext(patch.object(pipeline, 'call_model_json', side_effect=self.model))

    def model(self, channel, effort, instructions, text, images, schema, *, schema_name, cancel_event):
        self.calls.append((schema_name, channel.key, effort, text))
        self.assertTrue(images)
        self.assertIsInstance(schema, dict)
        self.assertFalse(schema['additionalProperties'])
        self.assert_pure(schema)
        if schema_name == 'harness_bom_audit':
            if self.fail_critic:
                raise pipeline.QuoteError('分析服务暂时异常。', 502)
            return json.dumps({
                'patches': [], 'overallVerdict': 'needs_review', 'summary': '需核对线材',
                'findings': [{'severity': 'blocker', 'targetType': 'material', 'targetIndex': 0,
                              'category': '规格', 'issue': '线材规格字迹模糊', 'evidence': '图框 B1',
                              'suggestion': '请核对原图', 'suggestedQty': None}],
            })
        self.assertEqual(schema_name, 'harness_bom')
        note = text.split('：', 1)[1]
        if note in self.fail_notes:
            raise pipeline.QuoteError('图纸暂未解析。', 502)
        material = {'category': '线材', 'spec': 'UL 1007', 'brand': '图纸未标注', 'colorOrCode': '红色',
                    'unit': 'M', 'netQty': 0.1, 'cutQty': 0.2, 'customerSupplied': False,
                    'note': '按图', 'drawingQty': '100 mm', 'sourceTag': '图纸BOM', 'style': 'normal'}
        if self.invalid_extraction:
            material['cutQty'] = 0
        return json.dumps({
            'title': '样例线束', 'lengthMm': 100, 'bomItems': [material], 'questions': [],
            'techRequirements': ['线序按图'], 'manualReview': False,
        })

    @staticmethod
    def drawing():
        content = io.BytesIO()
        Image.new('RGB', (10, 10), 'white').save(content, 'PNG')
        content.seek(0)
        return content, 'X01+样例.png'

    def upload(self, **fields):
        return self.client.post(ROUTE, data={'drawings': self.drawing(), **fields}, headers=self.token)

    def action(self, action, caller=None, **body):
        headers = dict(self.token)
        if caller is not None:
            headers['X-Caller-Id'] = caller
        return self.client.post(ROUTE, json={'action': action, **body}, headers=headers)

    def project(self, **fields):
        response = self.action('create-project', name='测试整套', **fields)
        self.assertEqual(response.status_code, 201, response.json)
        return response.json['id']

    def item(self, project_id, **fields):
        response = self.upload(projectId=project_id, **fields)
        self.assertEqual(response.status_code, 201, response.json)
        return response.json

    def get_project(self, project_id):
        return self.action('get-project', projectId=project_id).json

    def wait(self):
        self.assertTrue(self.store.wait_for_idle(timeout=15))

    def assert_pure(self, value):
        if isinstance(value, dict):
            for key, nested in value.items():
                self.assertNotRegex(key, r'(?i)price|labor|workbook|xlsx|^mode$')
                self.assert_pure(nested)
        elif isinstance(value, list):
            for nested in value:
                self.assert_pure(nested)

    def test_auth_and_malformed_requests(self):
        for token in ('', 'short', 'this is not a token', '测试' * 9):
            with patch.dict(os.environ, {'AI_QUOTE_INTERNAL_TOKEN': token}):
                self.assertEqual(self.action('list-jobs').status_code, 503)
        for headers in ({}, {'X-Internal-Token': 'bad-token'}):
            self.assertEqual(self.client.post(ROUTE, json={'action': 'list-jobs'}, headers=headers).status_code, 401)
        self.assertEqual(self.action('list-jobs', caller='invalid/caller').status_code, 400)
        self.assertEqual(self.client.get(ROUTE).status_code, 405)
        response = self.client.post(f'{ROUTE}?extra=1', json={'action': 'list-jobs'}, headers=self.token)
        self.assertEqual(response.status_code, 400)
        self.assertEqual(response.headers['Cache-Control'], 'private, no-store')
        for body in ([], {'action': []}, {'action': 'list-jobs', 'limit': True},
                     {'action': 'get-job', 'jobId': []}, {'action': 'list-jobs', 'extra': 'invalid'},
                     {'action': 'create-project', 'name': '测试', 'mode': 'bom'}):
            with self.subTest(body=body):
                self.assertEqual(self.client.post(ROUTE, json=body, headers=self.token).status_code, 400)
        self.assertEqual(self.upload(criticModelKey='bad').status_code, 400)
        self.assertEqual(self.upload(quantity='2').status_code, 400)
        duplicated = MultiDict([('drawings', self.drawing()), ('notes', 'a'), ('notes', 'b')])
        self.assertEqual(self.client.post(ROUTE, data=duplicated, headers=self.token).status_code, 400)
        self.assertEqual(self.calls, [])

    def test_deep_cross_model_isolation_and_cleanup(self):
        response = self.upload()
        self.assertEqual(response.status_code, 202, response.json)
        job_id = response.json['id']
        self.wait()
        self.assertEqual([call[:3] for call in self.calls],
                         [('harness_bom', 'gpt', 'high'), ('harness_bom_audit', 'gpt', 'high')])
        self.assertEqual(self.calls[0][3], '补充说明：无')
        job = self.action('get-job', jobId=job_id).json
        self.assertEqual((job['modelKey'], job['criticModelKey']), ('gpt', 'gpt'))
        self.assertEqual(job['status'], 'completed')
        self.assertEqual(job['result']['audit']['overallVerdict'], 'high_risk')
        self.assertEqual(job['result']['bomItems'][0]['auditSeverity'], 'blocker')
        self.assertTrue(job['result']['questions'])
        self.assert_pure(job)
        bom_extract.assert_pure(job)
        self.assertNotIn('runMetrics', json.dumps(job))
        self.assertFalse(list(self.store.pending.iterdir()))
        self.assertTrue((self.store.pages / job_id / 'page-0.png').is_file())
        page_resp = self.action('get-page', jobId=job_id, pageIndex=0)
        self.assertEqual(page_resp.status_code, 200)
        self.assertEqual(page_resp.mimetype, 'image/png')
        self.assertTrue(page_resp.data.startswith(b'\x89PNG'))
        self.assertEqual(self.action('get-page', caller='other', jobId=job_id, pageIndex=0).status_code, 404)
        self.assertEqual(self.action('get-page', jobId=job_id, pageIndex=True).status_code, 400)
        self.assertEqual(self.action('get-page', jobId=job_id, pageIndex=9).status_code, 400)
        self.assertEqual(self.action('get-page', jobId=job_id, pageIndex=1).status_code, 404)
        self.assertFalse(list(self.store.workbooks.iterdir()))
        self.assertEqual(self.action('list-jobs', caller='other').json, {'jobs': []})
        self.assertEqual(self.action('get-job', caller='other', jobId=job_id).status_code, 404)
        with patch('server.ai_quote.app.read_actor', return_value=('internal:crm-ai', None, None)):
            quote = self.client.get('/api/ai-quote', query_string={'jobId': job_id})
            self.assertEqual(quote.status_code, 404)
            self.assertEqual(self.client.get('/api/ai-quote').json, {'jobs': []})
        self.assertEqual(self.action('delete-job', jobId=job_id).json, {'deleted': True})
        self.assertFalse((self.store.pages / job_id).exists())
        self.assertEqual(self.action('get-job', jobId=job_id).status_code, 404)

    def test_same_channel_fast_and_audit_failure(self):
        with patch.dict(os.environ, {'AI_QUOTE_GPT_API_KEY': ''}):
            response = self.upload()
            self.assertEqual(response.status_code, 202, response.json)
            self.wait()
        job = self.action('get-job', jobId=response.json['id']).json
        self.assertEqual((job['modelKey'], job['criticModelKey']), ('gemini', 'gemini'))
        with patch.dict(os.environ, {'AI_QUOTE_GEMINI_API_KEY': '', 'AI_QUOTE_GPT_API_KEY': ''}):
            self.assertEqual(self.upload().status_code, 503)
        self.fail_critic = True
        response = self.upload()
        self.wait()
        job = self.action('get-job', jobId=response.json['id']).json
        self.assertEqual(job['result']['audit']['status'], 'failed')
        self.assertEqual(len(job['result']['bomItems']), 1)
        self.assertTrue(job['result']['manualReview'])
        self.calls.clear()
        response = self.upload(analysisDepth='fast', modelKey='gpt', reasoningEffort='low')
        self.wait()
        job = self.action('get-job', jobId=response.json['id']).json
        self.assertIsNone(job['criticModelKey'])
        self.assertEqual(job['result']['audit']['status'], 'skipped')
        self.assertEqual([call[:3] for call in self.calls], [('harness_bom', 'gpt', 'low')])

    def test_invalid_model_usage_is_rejected(self):
        self.invalid_extraction = True
        response = self.upload()
        self.assertEqual(response.status_code, 202, response.json)
        self.wait()
        job = self.action('get-job', jobId=response.json['id']).json
        self.assertEqual(job['status'], 'failed')
        self.assertEqual(job['failedStage'], 'analyzing')
        self.assertIsNone(job['result'])
        self.assertEqual(len(self.calls), 1)

    def test_project_decimal_demand_exclusion_and_retries(self):
        project = self.project(setQuantity=7, analysisDepth='fast')
        first = self.item(project, clientItemId='first')
        second = self.item(project, qtyPerSet='2', notes='later')
        third = self.item(project, qtyPerSet='99', included='false')
        self.assertEqual([first['itemOrder'], second['itemOrder'], third['itemOrder']], [1, 2, 3])
        duplicate = self.upload(projectId=project, clientItemId='first')
        self.assertEqual((duplicate.status_code, duplicate.json['id']), (200, first['id']))
        self.assertEqual(self.action('get-job', jobId=first['id']).status_code, 404)
        self.fail_notes = {'later'}
        self.assertEqual(self.action('start-project', projectId=project, reasoningEffort='medium').status_code, 202)
        self.wait()
        detail = self.get_project(project)
        self.assertEqual(detail['status'], 'partial_failed')
        self.assertEqual((detail['completedCount'], detail['failedCount']), (2, 1))
        self.assertEqual(detail['reasoningEffort'], 'medium')
        self.assertEqual(detail['summary']['aggregatedBom'][0]['setCutQty'], 0.2)
        self.assertEqual(detail['items'][0]['reasoningEffort'], 'medium')
        self.assertEqual(self.action('retry-project-item', projectId=project, jobId=second['id']).status_code, 202)
        self.wait()
        self.assertEqual(self.get_project(project)['status'], 'partial_failed')
        self.fail_notes.clear()
        self.assertEqual(self.action('retry-project-failed', projectId=project).status_code, 202)
        self.wait()
        detail = self.get_project(project)
        self.assertEqual(detail['status'], 'completed')
        row, = detail['summary']['aggregatedBom']
        self.assertEqual((row['setNetQty'], row['setCutQty'], row['orderNetQty'], row['orderCutQty']), (0.3, 0.6, 2.1, 4.2))
        self.assertEqual(row['jobIds'], [first['id'], second['id']])
        self.assertEqual(row['itemCount'], 2)
        self.assertEqual([(b['jobId'], b['sourceIndex']) for b in row['breakdown']],
                         [(first['id'], 0), (second['id'], 0)])
        self.assertFalse(detail['items'][2]['included'])
        self.assert_pure(detail)
        bom_extract.assert_pure(detail)
        self.assertNotIn('runMetrics', json.dumps(detail))
        self.assertEqual(self.action('delete-project', projectId=project).json, {'deleted': True})
        self.assertFalse(list(self.store.pages.iterdir()))

    def test_project_limit_independent_and_remove(self):
        project = self.project(quantityMode='independent', analysisDepth='fast')
        self.assertEqual(self.action('start-project', projectId=project).status_code, 400)
        removed = self.item(project)
        self.assertEqual(self.action('remove-project-item', projectId=project, jobId=removed['id']).status_code, 200)
        self.assertFalse((self.store.pages / removed['id']).exists())
        for index in range(30):
            self.item(project, included='true' if index < 2 else 'false', quantity=str(index + 1))
        self.assertEqual(self.upload(projectId=project).status_code, 400)
        self.assertEqual(self.action('start-project', projectId=project).status_code, 202)
        self.wait()
        row, = self.get_project(project)['summary']['aggregatedBom']
        self.assertEqual((row['setNetQty'], row['setCutQty'], row['orderNetQty'], row['orderCutQty']), (None, None, 0.3, 0.6))

    def test_active_quota_cancellation_and_restart(self):
        project = self.project(analysisDepth='fast')
        first = self.item(project)
        second = self.item(project)
        entered, release = Event(), Event()
        original = bom_extract.extract_bom

        def block(*args):
            entered.set()
            if not release.wait(10):
                raise AssertionError('test timeout')
            return original(*args)

        with patch.object(bom_extract, 'extract_bom', side_effect=block):
            response = self.upload(analysisDepth='fast')
            self.assertEqual(response.status_code, 202, response.json)
            job_id = response.json['id']
            try:
                self.assertTrue(entered.wait(5))
                self.assertEqual(self.action('start-project', projectId=project).status_code, 429)
                with self.store.connection() as connection:
                    self.store.check_quota(connection, 'internal:crm-ai')
                self.assertEqual(self.action('delete-job', jobId=job_id).status_code, 409)
                self.assertEqual(self.action('cancel-job', jobId=job_id).json['status'], 'cancelled')
            finally:
                release.set()
            self.wait()
        self.assertEqual(self.action('delete-job', jobId=job_id).status_code, 200)
        self.assertEqual(self.action('start-project', projectId=project).status_code, 202)
        self.wait()
        with self.store.connection() as connection:
            connection.execute("UPDATE ai_quote_projects SET status='running',summary_json=NULL WHERE id=?", (project,))
            connection.execute("UPDATE ai_quote_jobs SET status='running',result_json=NULL WHERE id=?", (second['id'],))
        reset_store()
        self.store = JobStore(self.path)
        reset_store(self.store)
        detail = self.get_project(project)
        self.assertEqual(detail['status'], 'partial_failed')
        self.assertEqual(detail['completedCount'], 1)
        self.assertEqual(detail['items'][1]['status'], 'failed')
        self.assertNotIn('Excel', detail['error'])
        self.assertEqual(detail['summary']['aggregatedBom'][0]['jobIds'], [first['id']])
        self.assertTrue((self.store.pages / second['id']).exists())
        self.assertEqual(self.action('retry-project-failed', projectId=project).status_code, 202)
        self.wait()
        self.assertEqual(self.get_project(project)['status'], 'completed')
        with self.store.connection() as connection:
            connection.execute("UPDATE ai_quote_projects SET status='running',summary_json=NULL WHERE id=?", (project,))
        reset_store()
        self.store = JobStore(self.path)
        reset_store(self.store)
        detail = self.get_project(project)
        self.assertEqual(detail['status'], 'completed')
        self.assertEqual(detail['summary']['aggregatedBom'][0]['jobIds'], [first['id'], second['id']])

    def test_project_cancel_delete_and_quote_kind_migration(self):
        project = self.project(analysisDepth='fast')
        item = self.item(project)
        with self.store.connection() as connection:
            connection.execute("UPDATE ai_quote_projects SET job_kind='quote' WHERE id=?", (project,))
            connection.execute("UPDATE ai_quote_jobs SET job_kind='quote' WHERE id=?", (item['id'],))
            connection.execute('DROP INDEX IF EXISTS idx_ai_quote_jobs_external_no')
            connection.execute('DROP INDEX IF EXISTS idx_ai_quote_projects_external_no')
            connection.execute('ALTER TABLE ai_quote_jobs DROP COLUMN job_kind')
            connection.execute('ALTER TABLE ai_quote_projects DROP COLUMN job_kind')
            for table in ('ai_quote_jobs', 'ai_quote_projects'):
                connection.execute(f'ALTER TABLE {table} DROP COLUMN usage_json')
                connection.execute(f'ALTER TABLE {table} DROP COLUMN external_project_no')
        reset_store()
        self.store = JobStore(self.path)
        self.store.initialize()
        with self.store.connection() as connection:
            for table in ('ai_quote_jobs', 'ai_quote_projects'):
                self.assertEqual(connection.execute(f'SELECT usage_json FROM {table}').fetchall()[0][0], None)
        reset_store(self.store)
        self.assertEqual(self.action('get-project', projectId=project).status_code, 404)
        self.assertEqual(self.action('delete-project', projectId=project).status_code, 404)
        self.assertEqual(self.store.get_project('internal:crm-ai', project)['items'][0]['id'], item['id'])
        self.assertTrue((self.store.pages / item['id']).exists())
        project = self.project(analysisDepth='fast')
        item = self.item(project)
        self.assertEqual(self.action('cancel-project', projectId=project).json['status'], 'cancelled')
        self.assertEqual(self.action('delete-project', projectId=project).json, {'deleted': True})
        self.assertFalse((self.store.pages / item['id']).exists())

    def test_running_project_cancel_keeps_pages_until_delete(self):
        project = self.project(analysisDepth='fast')
        item = self.item(project)
        entered, release = Event(), Event()
        original = bom_extract.extract_bom

        def block(*args):
            entered.set()
            if not release.wait(10):
                raise AssertionError('test timeout')
            return original(*args)

        with patch.object(bom_extract, 'extract_bom', side_effect=block):
            self.assertEqual(self.action('start-project', projectId=project).status_code, 202)
            try:
                self.assertTrue(entered.wait(5))
                cancelled = self.action('cancel-project', projectId=project).json
                self.assertEqual(cancelled['status'], 'cancelled')
                self.assertEqual(cancelled['items'][0]['status'], 'cancelled')
                self.assertEqual(self.action('delete-project', projectId=project).status_code, 409)
            finally:
                release.set()
            self.wait()
        self.assertTrue((self.store.pages / item['id']).exists())
        self.assertEqual(self.action('delete-project', projectId=project).status_code, 200)
        self.assertFalse((self.store.pages / item['id']).exists())

    def test_internal_token_redacted_from_upstream_log(self):
        channel = pipeline.load_channel('gemini')
        with self.assertLogs(pipeline.logger, level='WARNING') as recorded:
            pipeline.log_upstream_failure(channel, 503, TOKEN.upper(), 0)
        line, = recorded.output
        self.assertNotIn(TOKEN.casefold(), line.casefold())
        self.assertIn('error_type=unknown', line)

    def test_external_project_no_one_to_many_filtering_and_validation(self):
        bad_ctrl = self.upload(analysisDepth='fast', externalProjectNo='XM\x001')
        self.assertEqual(bad_ctrl.status_code, 400)
        bad_len = self.upload(analysisDepth='fast', externalProjectNo='X' * 101)
        self.assertEqual(bad_len.status_code, 400)

        j1 = self.upload(analysisDepth='fast', externalProjectNo='  XM261222A3F2  ')
        self.assertEqual(j1.status_code, 202, j1.json)
        self.wait()
        self.assertEqual(j1.json['externalProjectNo'], 'XM261222A3F2')
        j2 = self.upload(analysisDepth='fast', externalProjectNo='XM261222OTHER')
        self.assertEqual(j2.status_code, 202, j2.json)
        self.wait()
        filtered_jobs = self.action('list-jobs', externalProjectNo='XM261222A3F2').json['jobs']
        self.assertEqual([row['id'] for row in filtered_jobs], [j1.json['id']])
        for blank in ('', '   '):
            self.assertEqual(self.action('list-jobs', externalProjectNo=blank).status_code, 400)
        self.assertEqual({row['id'] for row in self.action('list-jobs').json['jobs']}, {j1.json['id'], j2.json['id']})
        self.assertEqual({row['id'] for row in self.action('list-jobs', externalProjectNo=None).json['jobs']},
                         {j1.json['id'], j2.json['id']})

        p1 = self.project(analysisDepth='fast', externalProjectNo='XM261222A3F2')
        p2 = self.project(analysisDepth='fast', externalProjectNo='XM261222A3F2')
        p_other = self.project(analysisDepth='fast', externalProjectNo='XM261222OTHER')
        child = self.item(p1)
        self.assertEqual(child['externalProjectNo'], 'XM261222A3F2')
        self.assertEqual(self.upload(projectId=p1, externalProjectNo='XM261222A3F2').status_code, 400)
        child_page = self.action('get-page', jobId=child['id'], pageIndex=0)
        self.assertEqual(child_page.status_code, 200)
        self.assertEqual(child_page.mimetype, 'image/png')
        filtered_projects = self.action('list-projects', externalProjectNo='XM261222A3F2').json['projects']
        self.assertEqual({row['id'] for row in filtered_projects}, {p1, p2})
        self.assertNotIn(p_other, {row['id'] for row in filtered_projects})
        for blank in ('', '   '):
            self.assertEqual(self.action('list-projects', externalProjectNo=blank).status_code, 400)
        self.assertEqual({row['id'] for row in self.action('list-projects').json['projects']}, {p1, p2, p_other})
        self.assertEqual({row['id'] for row in self.action('list-projects', externalProjectNo=None).json['projects']},
                         {p1, p2, p_other})

    def test_get_page_returns_409_while_single_job_active(self):
        job_id = 'a' * 32
        ts = '2026-12-22T08:00:00.000+00:00'
        for status in ('queued', 'running'):
            with self.subTest(status=status):
                with self.store.connection() as conn:
                    conn.execute('DELETE FROM ai_quote_jobs WHERE id = ?', (job_id,))
                    conn.execute("""
                        INSERT INTO ai_quote_jobs (
                            id, user_id, title, file_names_json, page_count, notes, quantity, mode,
                            model_key, model_label, reasoning_effort, status, stage, created_at, updated_at, job_kind
                        ) VALUES (?, 'internal:crm-ai', '解析中图纸', '["a.png"]', 1, '', 1, 'bom', 'gpt', 'GPT', 'high', ?, ?, ?, ?, 'bom')
                    """, (job_id, status, 'analyzing' if status == 'running' else 'queued', ts, ts))
                resp = self.action('get-page', jobId=job_id, pageIndex=0)
                self.assertEqual(resp.status_code, 409)
                self.assertIn('解析中', resp.json['error'])

    def test_internal_bom_jobs_are_never_auto_pruned_and_login_bom_prunes(self):
        with self.store.connection() as conn:
            for idx in range(52):
                jid = f'{idx:032x}'
                ts = f'2026-12-01T00:{idx:02d}:00.000+00:00'
                (self.store.pages / jid).mkdir(parents=True, exist_ok=True)
                (self.store.pages / jid / 'page-0.png').write_bytes(b'\x89PNG')
                conn.execute("""
                    INSERT INTO ai_quote_jobs (
                        id, user_id, title, file_names_json, page_count, notes, quantity, mode,
                        model_key, model_label, reasoning_effort, status, stage, created_at, updated_at, job_kind
                    ) VALUES (?, 'internal:crm-ai', ?, '["a.png"]', 1, '', 1, 'bom', 'gpt', 'GPT', 'high', 'completed', 'completed', ?, ?, 'bom')
                """, (jid, f'j-{idx}', ts, ts))
        resp = self.upload(analysisDepth='fast')
        self.assertEqual(resp.status_code, 202)
        self.wait()
        with self.store.connection() as conn:
            internal_count = conn.execute(
                "SELECT COUNT(*) FROM ai_quote_jobs WHERE user_id='internal:crm-ai' AND job_kind='bom' AND project_id IS NULL"
            ).fetchone()[0]
        self.assertEqual(internal_count, 53)
        self.assertTrue((self.store.pages / f'{0:032x}' / 'page-0.png').is_file())

        with self.store.connection() as conn:
            for idx in range(52):
                jid = f'{idx + 1000:032x}'
                ts = f'2026-12-01T01:{idx:02d}:00.000+00:00'
                (self.store.pages / jid).mkdir(parents=True, exist_ok=True)
                (self.store.pages / jid / 'page-0.png').write_bytes(b'\x89PNG')
                conn.execute("""
                    INSERT INTO ai_quote_jobs (
                        id, user_id, title, file_names_json, page_count, notes, quantity, mode,
                        model_key, model_label, reasoning_effort, status, stage, created_at, updated_at, job_kind
                    ) VALUES (?, 'user-eng', ?, '["a.png"]', 1, '', 1, 'bom', 'gpt', 'GPT', 'high', 'completed', 'completed', ?, ?, 'bom')
                """, (jid, f'u-{idx}', ts, ts))
        self.store.prune('user-eng', kind='bom')
        with self.store.connection() as conn:
            user_count = conn.execute(
                "SELECT COUNT(*) FROM ai_quote_jobs WHERE user_id='user-eng' AND job_kind='bom' AND project_id IS NULL"
            ).fetchone()[0]
        self.assertEqual(user_count, 50)
        self.assertFalse((self.store.pages / f'{1000:032x}').exists())
        self.assertFalse((self.store.pages / f'{1001:032x}').exists())
        self.assertTrue((self.store.pages / f'{1002:032x}' / 'page-0.png').is_file())

    def test_bom_list_revisions_returns_pure_history(self):
        resp = self.upload(analysisDepth='fast')
        self.assertEqual(resp.status_code, 202)
        self.wait()
        job = self.action('get-job', jobId=resp.json['id']).json
        item = job['result']['bomItems'][0]
        revised = self.action(
            'revise-job',
            jobId=job['id'],
            expectedRevision=0,
            title='修订后标题',
            lengthMm=job['result']['lengthMm'],
            questions=[],
            techRequirements=[],
            bomItems=[{
                'previousIndex': 0,
                'category': item['category'],
                'spec': item['spec'],
                'brand': item['brand'],
                'colorOrCode': item['colorOrCode'],
                'unit': item['unit'],
                'netQty': item['netQty'],
                'cutQty': item['cutQty'],
                'customerSupplied': item['customerSupplied'],
                'note': '人工修订',
                'drawingQty': item['drawingQty'],
                'sourceTag': item['sourceTag'],
            }],
        )
        self.assertEqual(revised.status_code, 200, revised.json)
        history = self.action('list-revisions', jobId=job['id'])
        self.assertEqual(history.status_code, 200, history.json)
        self.assertEqual(history.json['currentRevision'], 1)
        self.assertEqual(len(history.json['revisions']), 1)
        self.assertEqual(history.json['revisions'][0]['revision'], 0)
        bom_extract.assert_pure(history.json)
        self.assertEqual(self.action('list-revisions', caller='other', jobId=job['id']).status_code, 404)
        self.assertEqual(self.action('delete-job', jobId=job['id']).status_code, 200)
        with self.store.connection() as conn:
            left = conn.execute('SELECT COUNT(*) FROM ai_bom_revisions WHERE job_id=?', (job['id'],)).fetchone()[0]
        self.assertEqual(left, 0)
        self.assertFalse((self.store.pages / job['id']).exists())


class LoginBomApiTest(BomApiTest):
    """登录态纯 BOM 请求必须复用用户鉴权，但不读取报价参数。"""

    ROUTE = '/api/ai-quote'

    def setUp(self):
        super().setUp()
        self.user_id = 'user-engineer'
        self.login_headers = {'Authorization': 'Bearer session-token'}
        self.settings_reads = 0

        def read_actor(_authorization, include_settings=False):
            self.settings_reads += int(include_settings)
            return self.user_id, None, None

        self.read_actor_mock.side_effect = read_actor

    def login_upload(self, **fields):
        return self.client.post(self.ROUTE, data={'drawings': self.drawing(), 'channel': 'bom', **fields},
                                headers=self.login_headers)

    def login_action(self, action, **body):
        return self.client.post(self.ROUTE, json={'action': 'bom-' + action, **body}, headers=self.login_headers)

    def test_login_single_bom_uses_auth_and_skips_pricing_settings(self):
        response = self.login_upload(analysisDepth='fast')
        self.assertEqual(response.status_code, 202, response.json)
        self.wait()
        detail = self.login_action('get-job', jobId=response.json['id'])
        self.assertEqual(detail.status_code, 200, detail.json)
        self.assertEqual(detail.json['result']['bomItems'][0]['category'], '线材')
        self.assertGreaterEqual(detail.json['runMetrics']['wallMs'], 0)
        bom_extract.assert_pure(detail.json['result'])
        self.assertEqual(self.client.post(self.ROUTE, json={'action': 'save-model-pricing'},
                                          headers=self.login_headers).status_code, 403)
        self.assertEqual(self.settings_reads, 0)

    def test_login_project_supports_full_bom_lifecycle(self):
        created = self.login_action('create-project', name='登录整套', quantityMode='set', setQuantity=1,
                                    notes='', modelKey='auto', criticModelKey='auto',
                                    reasoningEffort='high', analysisDepth='fast')
        self.assertEqual(created.status_code, 201, created.json)
        project_id = created.json['id']
        uploaded = self.login_upload(projectId=project_id, clientItemId='client-1', partNo='X01', title='主图',
                                     qtyPerSet='1', quantity='1', included='true')
        self.assertEqual(uploaded.status_code, 201, uploaded.json)
        started = self.login_action('start-project', projectId=project_id)
        self.assertEqual(started.status_code, 202, started.json)
        self.wait()
        project = self.login_action('get-project', projectId=project_id)
        self.assertEqual(project.status_code, 200, project.json)
        self.assertEqual(project.json['status'], 'completed')
        self.assertEqual(project.json['summary']['aggregatedBom'][0]['partNos'], ['X01'])
        self.assertGreaterEqual(project.json['runMetrics']['wallMs'], 0)
        self.assertGreaterEqual(project.json['items'][0]['runMetrics']['wallMs'], 0)
        bom_extract.assert_pure(project.json['summary'])
        bom_extract.assert_pure(project.json['items'][0]['result'])
        with self.store.connection() as db:
            self.assertNotIn('runMetrics', db.execute('SELECT summary_json FROM ai_quote_projects').fetchone()[0])
            self.assertNotIn('runMetrics', db.execute('SELECT result_json FROM ai_quote_jobs').fetchone()[0])
        self.assertEqual(self.settings_reads, 0)

    def test_login_bom_isolated_from_quote_and_internal_jobs(self):
        bom = self.login_upload(analysisDepth='fast')
        self.assertEqual(bom.status_code, 202, bom.json)
        self.wait()
        internal = self.upload(analysisDepth='fast')
        self.assertEqual(internal.status_code, 202, internal.json)
        self.wait()
        with self.store.connection() as connection:
            connection.execute("""
                INSERT INTO ai_quote_jobs (
                    id, user_id, title, file_names_json, page_count, notes, quantity, mode,
                    model_key, model_label, reasoning_effort, analysis_depth, critic_model_key,
                    status, stage, created_at, updated_at, job_kind
                ) VALUES (
                    'quote-job-1', 'user-engineer', '报价任务', '["a.png"]', 1, '', 100, 'estimate',
                    'gemini', 'Gemini (gemini-test)', 'high', 'fast', 'same',
                    'completed', 'completed', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z', 'quote'
                )
            """)
        login_jobs = self.login_action('list-jobs')
        self.assertEqual(login_jobs.status_code, 200)
        self.assertEqual([item['id'] for item in login_jobs.json['jobs']], [bom.json['id']])
        internal_jobs = self.action('list-jobs')
        self.assertEqual(internal_jobs.status_code, 200)
        self.assertEqual([item['id'] for item in internal_jobs.json['jobs']], [internal.json['id']])
        self.assertEqual([item['id'] for item in self.store.list('user-engineer', 20)], ['quote-job-1'])
        self.assertEqual(self.login_action('get-job', jobId=internal.json['id']).status_code, 404)
        self.assertEqual(self.login_action('get-job', jobId='quote-job-1').status_code, 404)

    def test_login_bom_rejects_sales_and_query_parameters(self):
        self.read_actor_mock.side_effect = lambda _authorization, include_settings=False: (
            None, None, ({'error': '仅管理员和工程师可以拆图报价。'}, 403))
        self.assertEqual(self.login_action('list-jobs').status_code, 403)
        self.assertEqual(self.login_upload().status_code, 403)
        self.read_actor_mock.side_effect = lambda _authorization, include_settings=False: ('user-engineer', None, None)
        response = self.client.post(self.ROUTE + '?extra=1', json={'action': 'bom-list-jobs'}, headers=self.login_headers)
        self.assertEqual(response.status_code, 400)

    def test_login_bom_auth_network_failure_returns_503(self):
        self.read_actor_mock.side_effect = httpx.ConnectError('supabase unreachable')
        response = self.login_action('list-jobs')
        self.assertEqual(response.status_code, 503)
        self.assertIn('登录权限', response.json['error'])

    def test_bom_normalization_target_bounds_and_warn_propagation(self):
        drawing = bom_extract.BomDrawing.model_validate({
            'title': '校验样本', 'lengthMm': 600, 'manualReview': False, 'questions': [], 'techRequirements': [],
            'bomItems': [
                {'category': '线材', 'spec': 'UL1007 24AWG', 'brand': '未指定', 'colorOrCode': '红', 'unit': 'M',
                 'netQty': 0.6, 'cutQty': 0.63, 'customerSupplied': False, 'note': 'P1', 'drawingQty': '按需',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '端子', 'spec': '备选端子', 'brand': '未指定', 'colorOrCode': '无', 'unit': 'PCS',
                 'netQty': 0, 'cutQty': 0, 'customerSupplied': False, 'note': '二选一', 'drawingQty': '0PCS',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
            ],
        })
        review = bom_extract.BomAuditReview.model_validate({
            'patches': [], 'overallVerdict': 'needs_review', 'summary': '存在越界索引测试',
            'findings': [{
                'severity': 'warning', 'targetType': 'material', 'targetIndex': 99, 'category': '规格',
                'issue': '越界索引测试', 'evidence': '图1', 'suggestion': '核对', 'suggestedQty': None,
            }],
        })
        result = bom_extract.build_bom_result(drawing, '', 'Gemini (test)', 'high', 'deep', 'GPT (test)', review)
        self.assertEqual(result['bomItems'][1]['sourceTag'], '备选')
        self.assertEqual(result['bomItems'][1]['style'], 'muted')
        self.assertIsNone(result['auditFindings'][0]['targetIndex'])

        warn_item = {**result['bomItems'][0], 'style': 'warn'}
        summary = bom_extract.compile_bom_project(
            {'quantity_mode': 'set', 'set_quantity': 2},
            [
                {'id': 'j1', 'part_no': 'A1', 'item_order': 1, 'qty_per_set': 1, 'quantity': 2, 'included': 1, 'status': 'completed'},
                {'id': 'j2', 'part_no': 'A2', 'item_order': 2, 'qty_per_set': 1, 'quantity': 2, 'included': 1, 'status': 'completed'},
            ],
            {
                'j1': {**result, 'bomItems': [result['bomItems'][0]]},
                'j2': {**result, 'bomItems': [warn_item]},
            },
        )
        self.assertEqual(summary['aggregatedBom'][0]['style'], 'warn')

    def test_bom_spec_cleaning_dedup_color_merge_and_risk_aggregation(self):
        d1 = bom_extract.BomDrawing.model_validate({
            'title': '子图1', 'lengthMm': 100, 'manualReview': False, 'questions': [], 'techRequirements': [],
            'bomItems': [
                {'category': '胶壳', 'spec': 'HOUSING PAP-02V-S', 'brand': 'JST', 'colorOrCode': 'CN1', 'unit': 'PCS',
                 'netQty': 1, 'cutQty': 1, 'customerSupplied': False, 'note': 'P1', 'drawingQty': '1PCS',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '电线', 'spec': 'UL1332 28AWG', 'brand': '未指定', 'colorOrCode': '白', 'unit': 'M',
                 'netQty': 0.25, 'cutQty': 0.31, 'customerSupplied': False, 'note': 'P1', 'drawingQty': '按需',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '电线', 'spec': 'UL1332 28AWG', 'brand': '未指定', 'colorOrCode': '蓝', 'unit': 'M',
                 'netQty': 0.25, 'cutQty': 0.31, 'customerSupplied': False, 'note': 'P1', 'drawingQty': '按需',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '套管', 'spec': 'JACKET 黑色热缩套管', 'brand': '未指定', 'colorOrCode': '黑色', 'unit': 'PCS',
                 'netQty': 2, 'cutQty': 2, 'customerSupplied': False, 'note': 'P1', 'drawingQty': '2PCS',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '号码管', 'spec': '热缩号码管, 字体按图纸(白底黑字)', 'brand': '未指定',
                 'colorOrCode': '白底黑字(电源J2)', 'unit': 'PCS', 'netQty': 2, 'cutQty': 2, 'customerSupplied': False,
                 'note': 'P1', 'drawingQty': '2PCS', 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '辅料', 'spec': '无铅焊锡丝（RoHS合规）', 'brand': '未指定', 'colorOrCode': '无铅', 'unit': 'G',
                 'netQty': 1.0, 'cutQty': 1.5, 'customerSupplied': False, 'note': '焊接补列', 'drawingQty': '图纸未列',
                 'sourceTag': '隐含辅料', 'style': 'uv'},
                {'category': '辅料', 'spec': 'UV胶（绝缘固化用）', 'brand': '未指定', 'colorOrCode': '未指定', 'unit': 'G',
                 'netQty': 0.5, 'cutQty': 0.8, 'customerSupplied': False, 'note': 'UV点胶', 'drawingQty': '图纸未列',
                 'sourceTag': '隐含辅料', 'style': 'uv'},
            ],
        })
        d2 = bom_extract.BomDrawing.model_validate({
            'title': '子图2', 'lengthMm': 120, 'manualReview': False, 'questions': [], 'techRequirements': [],
            'bomItems': [
                {'category': '电线', 'spec': 'UL1332 28AWG', 'brand': '拓自达', 'colorOrCode': '红、黑', 'unit': 'M',
                 'netQty': 0.2, 'cutQty': 0.26, 'customerSupplied': False, 'note': 'P1', 'drawingQty': '按需',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '套管', 'spec': '黑色热缩管', 'brand': '未指定', 'colorOrCode': '黑', 'unit': 'PCS',
                 'netQty': 2, 'cutQty': 2, 'customerSupplied': False, 'note': 'P1', 'drawingQty': '2PCS',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '号码管', 'spec': 'JACKET 热缩号码管，字体按图纸(白底黑字)', 'brand': '未指定',
                 'colorOrCode': '白底黑字(电池)', 'unit': 'PCS', 'netQty': 1, 'cutQty': 1, 'customerSupplied': False,
                 'note': 'P1', 'drawingQty': '1PCS', 'sourceTag': '图纸BOM', 'style': 'normal'},
                {'category': '辅料', 'spec': '无铅焊锡丝（符合RoHS/REACH要求）', 'brand': '未指定', 'colorOrCode': '未指定',
                 'unit': 'G', 'netQty': 0.8, 'cutQty': 1.2, 'customerSupplied': False, 'note': '焊接补列',
                 'drawingQty': '图纸未列', 'sourceTag': '隐含辅料', 'style': 'uv'},
                {'category': '辅料', 'spec': 'UV胶', 'brand': '未指定', 'colorOrCode': '未指定', 'unit': 'G',
                 'netQty': 1.5, 'cutQty': 2.0, 'customerSupplied': False, 'note': '原图BOM', 'drawingQty': '按需',
                 'sourceTag': '图纸BOM', 'style': 'normal'},
            ],
        })
        review1 = bom_extract.BomAuditReview.model_validate({
            'patches': [], 'overallVerdict': 'pass', 'summary': '正常', 'findings': [],
        })
        review2 = bom_extract.BomAuditReview.model_validate({
            'patches': [], 'overallVerdict': 'needs_review', 'summary': '线径需核实',
            'findings': [{
                'severity': 'warning', 'targetType': 'material', 'targetIndex': 0, 'category': '线径',
                'issue': '接线表标注1C*12请核实是否12根并线', 'evidence': 'P1 接线表', 'suggestion': '确认根数',
                'suggestedQty': None,
            }],
        })
        res1 = bom_extract.build_bom_result(d1, '', 'Gemini', 'high', 'deep', 'GPT', review1)
        res2 = bom_extract.build_bom_result(d2, '', 'Gemini', 'high', 'deep', 'GPT', review2)
        self.assertEqual(res1['bomItems'][0]['spec'], 'PAP-02V-S')
        self.assertEqual(res1['bomItems'][5]['spec'], '无铅焊锡丝')
        self.assertIn('RoHS合规', res1['bomItems'][5]['note'])
        self.assertEqual(res1['bomItems'][6]['spec'], 'UV胶')

        summary = bom_extract.compile_bom_project(
            {'quantity_mode': 'set', 'set_quantity': 1},
            [
                {'id': 'j1', 'part_no': 'P460', 'item_order': 1, 'qty_per_set': 1, 'quantity': 1, 'included': 1, 'status': 'completed'},
                {'id': 'j2', 'part_no': 'P469', 'item_order': 2, 'qty_per_set': 1, 'quantity': 1, 'included': 1, 'status': 'completed'},
            ],
            {'j1': res1, 'j2': res2},
        )
        rows = summary['aggregatedBom']
        self.assertEqual(len(rows), 8)
        by_spec = {row['spec']: row for row in rows if row['spec'] != 'UL1332 28AWG'}
        wires = [row for row in rows if row['spec'] == 'UL1332 28AWG']
        self.assertEqual([(w['colorOrCode'], w['setNetQty'], w['setCutQty']) for w in wires],
                         [('白', .25, .31), ('蓝', .25, .31), ('红、黑', .2, .26)])
        self.assertEqual(len({w['materialKey'] for w in wires}), 3)
        for w in wires[:2]:
            self.assertEqual((w['brand'], w['riskNotes'], w['partNos']), ('未指定', [], ['P460']))
        wire = wires[2]
        self.assertEqual(wire['brand'], '拓自达')
        self.assertEqual(wire['auditStatus'], 'needs_review')
        self.assertEqual(wire['auditSeverity'], 'warning')
        self.assertIn('P469：接线表标注1C*12请核实是否12根并线', wire['riskNotes'])
        self.assertEqual([b['colorOrCode'] for b in wire['breakdown']], ['红、黑'])
        self.assertEqual(by_spec['黑色热缩套管']['setNetQty'], 4)
        self.assertEqual(by_spec['热缩号码管, 字体按图纸(白底黑字)']['setNetQty'], 3)
        self.assertEqual(by_spec['热缩号码管, 字体按图纸(白底黑字)']['colorOrCode'], '白底黑字(电源J2)；白底黑字(电池)')
        self.assertEqual(by_spec['无铅焊锡丝']['setNetQty'], 1.8)
        self.assertEqual(by_spec['UV胶']['setNetQty'], 2)
        self.assertEqual(by_spec['UV胶']['sourceTag'], '图纸BOM')


class ReadActorRetryTest(TestCase):
    def test_read_actor_retries_transient_transport_error(self):
        calls = {'count': 0}

        def handler(request):
            if request.url.path == '/auth/v1/user':
                calls['count'] += 1
                if calls['count'] == 1:
                    raise httpx.RemoteProtocolError('TLS EOF')
                return httpx.Response(200, json={'id': 'user-admin'})
            if request.url.path == '/rest/v1/rpc/current_app_role':
                return httpx.Response(200, json='admin')
            raise AssertionError(f'unexpected path {request.url.path}')

        real_client = httpx.Client
        with patch.dict(os.environ, SUPABASE_URL='https://example.invalid', SUPABASE_PUBLISHABLE_KEY='pub'), \
                patch.object(app_module, 'SUPABASE_AUTH_RETRY_BACKOFF', 0), \
                patch('httpx.Client', side_effect=lambda **kwargs: real_client(
                    transport=httpx.MockTransport(handler), **kwargs)):
            user_id, settings, error = app_module.read_actor('Bearer tok-1', include_settings=False)
        self.assertEqual((user_id, settings, error), ('user-admin', None, None))
        self.assertEqual(calls['count'], 2)


class PlanBAndRelayOptimizationTest(TestCase):
    def setUp(self):
        env = {}
        for key in ('GEMINI', 'GPT'):
            env.update({
                f'AI_QUOTE_{key}_ENDPOINT': f'https://{key.lower()}.invalid/v1/model',
                f'AI_QUOTE_{key}_MODEL': f'{key.lower()}-test',
                f'AI_QUOTE_{key}_API_KEY': f'secret-{key.lower()}-key',
            })
        self.enterContext(patch.dict(os.environ, env))
        self.addCleanup(pipeline.reset_http_pool)

    def test_plan_b_routing_and_gemini_critic_cap(self):
        from . import bom_cache, bom_rules, observability as obs

        primary, critic = bom_extract.resolve_models('auto', 'smart', 'auto')
        self.assertEqual((primary.key, critic.key), ('gpt', 'gpt'))
        explicit_primary, explicit_critic = bom_extract.resolve_models('gpt', 'deep', 'gemini')
        self.assertEqual((explicit_primary.key, explicit_critic.key), ('gpt', 'gemini'))

        for effort in ('high', 'xhigh', 'max'):
            route = bom_rules.decide_routing('bom', 'deep', effort, critic_key='gemini')
            self.assertEqual(route['criticEffort'], 'medium')
            gpt_route = bom_rules.decide_routing('bom', 'deep', effort, critic_key='gpt')
            self.assertEqual(gpt_route['criticEffort'], effort)
        self.assertEqual(bom_rules.decide_routing('bom', 'deep', 'low', critic_key='gemini')['criticEffort'], 'low')
        self.assertEqual(bom_rules.decide_routing('bom', 'smart', 'low', critic_key='gemini')['criticEffort'], 'medium')

        with patch.object(obs, 'emit') as emit_mock:
            bom_extract.resolve_models('auto', 'deep', 'auto')
            self.assertEqual(emit_mock.call_args.kwargs['reason'], 'auto_critic_same')
        with patch.dict(os.environ, AI_QUOTE_GPT_API_KEY=''), patch.object(obs, 'emit') as emit_mock:
            fallback, fallback_critic = bom_extract.resolve_models('auto', 'deep', 'auto')
            self.assertEqual((fallback.key, fallback_critic.key), ('gemini', 'gemini'))
            self.assertEqual(emit_mock.call_args.kwargs['reason'], 'auto_primary_fallback')
        self.assertGreaterEqual(bom_cache.VERSIONS['routing'], 2)
        self.assertGreaterEqual(bom_cache.VERSIONS['prompts'], 2)

    def test_concurrency_limits_relaxed_and_clamped(self):
        with TemporaryDirectory() as tmp:
            with patch.dict(os.environ, AI_QUOTE_PROJECT_MAX_CONCURRENCY='16', AI_QUOTE_MAX_UPSTREAM_INFLIGHT='24'):
                store = JobStore(Path(tmp) / 's1')
                self.addCleanup(store.close)
                self.assertEqual(store.project_concurrency, 16)
                self.assertEqual(pipeline.inflight_limit(), 24)
            with patch.dict(os.environ, AI_QUOTE_PROJECT_MAX_CONCURRENCY='99', AI_QUOTE_MAX_UPSTREAM_INFLIGHT='99'):
                store2 = JobStore(Path(tmp) / 's2')
                self.addCleanup(store2.close)
                self.assertEqual(store2.project_concurrency, 16)
                self.assertEqual(pipeline.inflight_limit(), 24)

    def test_shared_http_pool_reuse_reset_and_connect_timeout(self):
        self.assertEqual(pipeline.MODEL_TIMEOUT.connect, 8.0)
        pipeline.reset_http_pool()
        loop1, client1 = pipeline._get_shared_client()
        loop2, client2 = pipeline._get_shared_client()
        self.assertIs(loop1, loop2)
        self.assertIs(client1, client2)
        self.assertIsInstance(client1, httpx.AsyncClient)
        self.assertFalse(client1.is_closed)
        pipeline.reset_http_pool()
        self.assertTrue(client1.is_closed)
        loop3, client3 = pipeline._get_shared_client()
        self.assertIsNot(client1, client3)
        self.assertIsNot(loop1, loop3)
        self.assertFalse(client3.is_closed)
        pipeline.reset_http_pool()
        with patch.object(pipeline, '_REAL_ASYNC_CLIENT', side_effect=RuntimeError('pool boom')):
            with self.assertRaisesRegex(RuntimeError, 'pool boom'):
                pipeline._get_shared_client()

    def test_prompt_cache_payload_markers(self):
        gpt = pipeline.load_channel('gpt')
        gemini = pipeline.load_channel('gemini')
        schema = bom_extract.BomDrawing.model_json_schema()
        _, gpt_body = pipeline._build_request_payload(gpt, 'high', 'inst', 'txt', [], schema, 'harness_bom', 1024)
        self.assertEqual(gpt_body['prompt_cache_key'], 'ai-quote:harness_bom:v1')
        _, gemini_body = pipeline._build_request_payload(gemini, 'medium', 'inst', 'txt', [], schema, 'harness_bom_audit', 1024)
        self.assertIsInstance(gemini_body['system'], list)
        self.assertEqual(gemini_body['system'][0]['type'], 'text')
        self.assertEqual(gemini_body['system'][0]['cache_control'], {'type': 'ephemeral'})
        self.assertIn('inst', gemini_body['system'][0]['text'])

    def test_sse_504_retry_downgrades_effort_to_medium(self):
        ch = pipeline.load_channel('gpt')
        schema = bom_extract.BomDrawing.model_json_schema()
        seen_efforts = []
        valid_json = json.dumps({
            'title': '线束', 'lengthMm': 100, 'questions': [], 'techRequirements': [], 'manualReview': False,
            'bomItems': [{'category': '线材', 'spec': 'UL1007 22AWG', 'brand': '未指定', 'colorOrCode': '红',
                          'unit': 'M', 'netQty': 0.1, 'cutQty': 0.2, 'customerSupplied': False,
                          'note': 'p1', 'drawingQty': '1PCS', 'sourceTag': '图纸BOM', 'style': 'normal'}],
        })

        def sse_bytes(events):
            return b''.join(f'data: {json.dumps(e, ensure_ascii=False)}\n\n'.encode() for e in events)

        def handler(request):
            body = json.loads(request.content)
            seen_efforts.append(body['reasoning']['effort'])
            if len(seen_efforts) == 1:
                return httpx.Response(200, headers={'content-type': 'text/event-stream'},
                                      content=sse_bytes([{'type': 'error', 'error': {
                                          'type': 'api_error', 'message': 'status_code=504, 等待首个响应超时'}}]))
            return httpx.Response(200, headers={'content-type': 'text/event-stream'},
                                  content=sse_bytes([{'type': 'response.completed', 'response': {
                                      'status': 'completed',
                                      'output': [{'type': 'message', 'content': [{'type': 'output_text', 'text': valid_json}]}]}}]))

        real_client = httpx.AsyncClient
        with patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 0), \
                patch('server.ai_quote.pipeline.httpx.AsyncClient',
                      side_effect=lambda **kw: real_client(transport=httpx.MockTransport(handler), **kw)):
            out = pipeline.call_model_json(ch, 'high', 'inst', 'txt', [], schema, schema_name='harness_bom')
        self.assertEqual(seen_efforts, ['high', 'medium'])
        self.assertEqual(json.loads(out)['title'], '线束')

    def test_gemini_critic_timeout_falls_back_to_gpt(self):
        with TemporaryDirectory() as tmp:
            page = Path(tmp) / 'page-0.png'
            content = io.BytesIO()
            Image.new('RGB', (16, 16), 'white').save(content, 'PNG')
            page.write_bytes(content.getvalue())

            gpt = pipeline.load_channel('gpt')
            gemini = pipeline.load_channel('gemini')
            calls = []

            def fake_model(channel, effort, instructions, text, images, schema, *, schema_name, cancel_event):
                calls.append((schema_name, channel.key, effort))
                if schema_name == 'harness_bom':
                    return json.dumps({
                        'title': '线束', 'lengthMm': 100, 'questions': [], 'techRequirements': [], 'manualReview': False,
                        'bomItems': [{'category': '线材', 'spec': 'UL1007 22AWG', 'brand': '未指定', 'colorOrCode': '红',
                                      'unit': 'M', 'netQty': 0.1, 'cutQty': 0.2, 'customerSupplied': False,
                                      'note': 'p1', 'drawingQty': '1PCS', 'sourceTag': '图纸BOM', 'style': 'normal'}],
                    })
                if channel.key == 'gemini':
                    raise pipeline.QuoteError(pipeline.MODEL_TIMEOUT_MESSAGE, 504)
                return json.dumps({'patches': [], 'overallVerdict': 'pass', 'summary': 'GPT 容灾复核通过', 'findings': []})

            with patch.object(pipeline, 'call_model_json', side_effect=fake_model):
                result = bom_extract.analyze([page], '', gpt, gemini, 'high', 'deep', Event(), 'v1', lambda: None)

            self.assertEqual(calls, [
                ('harness_bom', 'gpt', 'high'),
                ('harness_bom_audit', 'gemini', 'medium'),
                ('harness_bom_audit', 'gpt', 'high'),
            ])
            self.assertEqual(result['criticModelLabel'], gpt.label)
            self.assertEqual(result['audit']['status'], 'completed')
            self.assertEqual(result['audit']['summary'], 'GPT 容灾复核通过')

