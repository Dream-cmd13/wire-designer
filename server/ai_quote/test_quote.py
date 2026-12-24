import asyncio
import base64
import io
import json
import os
import sqlite3
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import BoundedSemaphore, Event
from concurrent.futures import ThreadPoolExecutor
from unittest import TestCase
from unittest.mock import Mock, patch

import fitz
import httpx
import openpyxl
from PIL import Image

from server.ai_quote import catalog_match, pipeline, web_search
from server.ai_quote.app import app, reset_store
from server.ai_quote.jobs import JobStore, RESTART_ERROR
from server.ai_quote.pipeline import BASELINE


def image():
    data = io.BytesIO()
    Image.new('RGB', (500, 300), 'white').save(data, format='PNG')
    data.seek(0)
    return data, '示例.png'


def pdf(count):
    with fitz.open() as doc:
        for _ in range(count):
            page = doc.new_page(width=300, height=100)
            page.insert_text((20, 30), 'Cable 750mm')
        return io.BytesIO(doc.tobytes()), '示例.pdf'


def sse(events):
    content = ''.join(f'data: {json.dumps(event)}\n\n' for event in events)
    return httpx.Response(200, headers={'content-type': 'text/event-stream'}, text=content)


class ChunkStream(httpx.AsyncByteStream):
    def __init__(self, chunks):
        self.chunks = chunks

    async def __aiter__(self):
        for chunk in self.chunks:
            yield chunk


class WaitingStream(httpx.AsyncByteStream):
    def __init__(self, first_chunk):
        self.first_chunk = first_chunk
        self.waiting = Event()
        self.closed = Event()

    async def __aiter__(self):
        yield self.first_chunk
        self.waiting.set()
        await asyncio.Event().wait()

    async def aclose(self):
        self.closed.set()


class QuoteTest(TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.role = 'engineer'
        self.result = {
            'title': '试算', 'lengthMm': 750, 'manualReview': False,
            'bomItems': [{'category': '线材', 'spec': '=1+1', 'unit': 'M', 'netQty': 0.75, 'cutQty': 0.8,
                          'colorOrCode': '黑', 'brand': '未指定', 'customerSupplied': False, 'note': '图 1',
                          'unitPrice': 2, 'drawingQty': '2PCS', 'sourceTag': '图纸BOM', 'style': 'normal'}],
            'laborItems': [{'name': '裁线', 'points': 2, 'desc': '每半米一次'},
                           {'name': '电测', 'points': 1, 'desc': '每件一次'}],
            'questions': [], 'techRequirements': ['=1+2'],
        }
        self.enterContext(patch.dict(os.environ, SUPABASE_URL='https://example.invalid', SUPABASE_PUBLISHABLE_KEY='test',
                                     AI_QUOTE_GPT_ENDPOINT='https://gpt.invalid/v1/responses',
                                     AI_QUOTE_GPT_MODEL='gpt-test', AI_QUOTE_GPT_API_KEY='mock-gpt',
                                     AI_QUOTE_GEMINI_ENDPOINT='https://gemini.invalid/v1/messages',
                                     AI_QUOTE_GEMINI_MODEL='gemini-test', AI_QUOTE_GEMINI_API_KEY='mock-gemini',
                                     AI_QUOTE_GEMINI_AUTH='bearer'))
        client = httpx.Client
        self.enterContext(patch('httpx.Client', side_effect=lambda **kwargs: client(
            transport=httpx.MockTransport(self.database), **kwargs)))
        self.model = Mock(side_effect=self.stream_respond)
        async_client = httpx.AsyncClient
        self.async_client = self.enterContext(patch('httpx.AsyncClient', side_effect=lambda **kwargs: async_client(
            transport=httpx.MockTransport(self.upstream), **kwargs)))
        self.enterContext(patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 0))
        self.directory = Path(self.enterContext(TemporaryDirectory()))
        self.store = JobStore(self.directory)
        reset_store(self.store)
        self.addCleanup(reset_store)
        self.settings_reads = 0
        self.audit = {'patches': [], 'overallVerdict': 'pass', 'summary': '审核通过', 'findings': [], 'marketPrices': []}
        self.historical_rows = []
        self.market_response = lambda request: httpx.Response(503)
        self.catalog_rows = []
        self.price_rows = []
        self.catalog_ranges = []
        self.catalog_unavailable = False

    def database(self, request):
        if request.url.path == '/auth/v1/user':
            token = request.headers['authorization'].removeprefix('Bearer ')
            if token == 'expired':
                return httpx.Response(403)
            return httpx.Response(200, json={'id': token})
        if request.url.path == '/rest/v1/rpc/current_app_role':
            return httpx.Response(200, json=self.role)
        if request.url.path in ('/rest/v1/catalog_items', '/rest/v1/material_prices'):
            range_header = request.headers['range']
            self.catalog_ranges.append((request.url.path, range_header))
            if self.catalog_unavailable:
                return httpx.Response(503)
            start, end = map(int, range_header.split('-'))
            rows = self.catalog_rows if request.url.path.endswith('catalog_items') else self.price_rows
            return httpx.Response(200, json=rows[start:end + 1])
        if request.url.path == '/rest/v1/finished_harness_cost_analyses':
            return httpx.Response(200, json=self.historical_rows)
        self.assertEqual(request.url.path, '/rest/v1/pricing_settings')
        self.settings_reads += 1
        settings = {**BASELINE['formulaDefaults'], 'laborRates': {'裁线': '0.12'},
                    'finishingLaborRates': BASELINE['finishingByLengthMm']}
        return httpx.Response(200, json=[{'settings': settings}])

    def model_result(self, key, payload=None):
        encoded = json.dumps(self.result if payload is None else payload)
        if key == 'gemini':
            return {
                'type': 'message', 'role': 'assistant', 'stop_reason': 'end_turn',
                'content': [{'type': 'text', 'text': encoded}],
            }
        output = {'type': 'output_text', 'text': encoded}
        return {'status': 'completed', 'output': [{'type': 'message', 'content': [output]}]}

    def model_events(self, key, payload=None):
        if key == 'gemini':
            text = self.model_result(key, payload)['content'][0]['text']
            midpoint = len(text) // 2
            return [
                {'type': 'message_start', 'message': {'type': 'message', 'role': 'assistant'}},
                {'type': 'content_block_delta', 'delta': {'type': 'thinking_delta', 'thinking': 'ignore me'}},
                {'type': 'content_block_delta', 'delta': {'type': 'text_delta', 'text': text[:midpoint]}},
                {'type': 'content_block_delta', 'delta': {'type': 'text_delta', 'text': text[midpoint:]}},
                {'type': 'message_delta', 'delta': {'stop_reason': 'end_turn'}},
                {'type': 'message_stop'},
            ]
        return [
            {'type': 'response.created', 'response': {'status': 'in_progress'}},
            {'type': 'response.output_text.delta', 'delta': '{"partial":'},
            {'type': 'response.completed', 'response': self.model_result(key, payload)},
        ]

    def upstream(self, request):
        if request.url.host in ('gemini.invalid', 'gpt.invalid'):
            return self.model(request.method, str(request.url), json=json.loads(request.content),
                              headers=request.headers, timeout=request.extensions['timeout'])
        self.assertIn(request.url.host, {httpx.URL(url).host for url in web_search.DEFAULT_ENDPOINTS.values()})
        return self.market_response(request)

    def stream_respond(self, method, url, **kwargs):
        self.assertEqual(method, 'POST')
        self.assertIn(url, ('https://gemini.invalid/v1/messages', 'https://gpt.invalid/v1/responses'))
        key = 'gemini' if url == 'https://gemini.invalid/v1/messages' else 'gpt'
        body = kwargs['json']
        is_audit = ('overallVerdict' in (body['system'][0]['text'] if isinstance(body['system'], list) else body['system'])
                    if key == 'gemini' else body['text']['format']['name'] == 'harness_audit')
        return sse(self.model_events(key, self.audit if is_audit else None))

    def request(self, method='GET', token='test', **query):
        return self.client.open('/api/ai-quote', method=method, query_string=query,
                                headers={'Authorization': f'Bearer {token}'})

    def submit(self, token='test', **changes):
        return self.client.post('/api/ai-quote', headers={'Authorization': f'Bearer {token}'}, data={
            'drawings': [image()], 'quantity': '100', 'mode': 'estimate', 'modelKey': 'gpt', 'analysisDepth': 'fast', **changes,
        })

    def complete(self, **changes):
        response = self.submit(**changes)
        if response.status_code != 202:
            return response
        self.assertTrue(self.store.wait_for_idle())
        return self.request(jobId=response.json['id'], token=changes.get('token', 'test'))

    def download(self, job_id, token='test'):
        return self.request(jobId=job_id, download='workbook', token=token)

    def post_json(self, payload=None, token='test', **query):
        return self.client.post('/api/ai-quote', query_string=query, json=payload,
                                headers={'Authorization': f'Bearer {token}'})

    def add_price(self, resource, model, name, kind='wire', price=2.457, spec=None, specification=None):
        catalog_kind = 'overmold' if kind in ('inner-mold', 'outer-mold') else kind
        if not any(row['id'] == resource for row in self.catalog_rows):
            self.catalog_rows.append({'id': resource, 'kind': catalog_kind, 'code': model, 'model': model,
                                      'name': name, 'spec': spec or {}})
        self.price_rows.append({'resource_id': resource, 'kind': kind, 'name': name,
                                'specification': json.dumps(specification or []),
                                'unit': '元/米' if kind == 'wire' else '元/个',
                                'tax_included_price': price, 'source_name': '采购底表'})

    def draft(self, job, **changes):
        result = job['result']
        material_fields = ('category', 'spec', 'brand', 'colorOrCode', 'unit', 'netQty', 'cutQty',
                           'unitPrice', 'customerSupplied', 'note')
        labor_fields = ('name', 'points', 'unit', 'rate', 'desc')
        return {'title': job['title'], 'quantity': job['quantity'], 'lengthMm': result.get('lengthMm'),
                'expectedRevision': job['revisionCount'],
                'materials': [{'originalIndex': index, **{key: row[key] for key in material_fields}}
                              for index, row in enumerate(result['materials'])],
                'labor': [{'originalIndex': index, **{key: row[key] for key in labor_fields}}
                          for index, row in enumerate(result['labor'])],
                'questions': result['questions'], **changes}

    def project_action(self, action, project_id=None, token='test', **data):
        if project_id:
            data['projectId'] = project_id
        response = self.post_json({'action': action, **data}, token=token)
        return response

    def project_upload(self, project_id, index, token='test', **data):
        return self.client.post('/api/ai-quote', headers={'Authorization': f'Bearer {token}'}, data={
            'drawings': [image()], 'projectId': project_id, 'clientItemId': f'item-{index}',
            'itemOrder': str(index), 'partNo': f'04{48+index}', **data,
        })

    def test_model_pricing_roles_and_live_quote_cost_match_diag(self):
        os.environ.pop('AI_QUOTE_DIAG_PRICING_JSON', None)
        get = dict(action='get-model-pricing')
        pricing = dict(currency='CNY', pricing_version='v1', by_channel={
            'gpt': dict(input_tokens=10, output_tokens=20, cached_tokens=2, reasoning_tokens=25)})
        save = dict(action='save-model-pricing', pricing=pricing)
        self.assertEqual(self.request(action=get['action']).status_code, 400)
        self.assertEqual(self.post_json(get, extra='x').status_code, 400)
        self.assertEqual(self.post_json(get, token='expired').status_code, 401)
        self.role = 'sales'
        self.assertEqual(self.post_json(get).status_code, 403)
        self.role = 'engineer'
        response = self.post_json(get).json
        self.assertEqual((response['canEdit'], response['pricing'], response['defaults']['currency']),
                         (False, None, 'CNY'))
        self.assertEqual(self.post_json(save).status_code, 403)
        self.assertFalse((self.directory / 'diag-pricing.json').exists())
        events = self.model_events('gpt')
        events[-1]['response']['usage'] = dict(input_tokens=120, output_tokens=30,
                                              input_tokens_details=dict(cached_tokens=20),
                                              output_tokens_details=dict(reasoning_tokens=5))
        with patch.object(self, 'model_events', return_value=events):
            detail = self.complete().json
        self.assertFalse(detail['runMetrics']['estimatedCost']['enabled'])
        self.role = 'admin'
        self.assertTrue(self.post_json(get).json['canEdit'])
        self.assertEqual(self.post_json(dict(save, pricing=dict(pricing, extra=True))).status_code, 400)
        self.assertEqual(self.post_json(save).json, dict(pricing=pricing, canEdit=True))
        self.role = 'engineer'
        self.assertEqual(self.post_json(get).json['pricing'], pricing)
        metrics = self.post_json(dict(action='get', jobId=detail['id'])).json['runMetrics']
        self.assertEqual(metrics['usage']['input_tokens'], 120)
        self.assertEqual(metrics['byChannel']['gpt']['cached_tokens'], 20)
        self.assertAlmostEqual(metrics['estimatedCost']['amount'], 1665 / 1_000_000)
        self.store.sink.flush()
        report = subprocess.check_output([sys.executable, '-B', '-m', 'server.ai_quote.diag', 'summary',
                                          '--data-dir', str(self.directory)])
        self.assertEqual(json.loads(report)['result']['estimated_cost'], metrics['estimatedCost'])

    def test_project_combined_demand_revisions_and_workbook(self):
        self.result['bomItems'] = [
            {**self.result['bomItems'][0], 'spec': spec, 'unit': 'PCS', 'netQty': qty, 'cutQty': qty, 'unitPrice': 1}
            for spec, qty in [('XT30(2+2)-F.G.B', 2), ('503948051', 4)]
        ]
        project = self.project_action('create-project', name='七轴臂', modelKey='gpt')
        self.assertEqual(project.status_code, 201, project.json)
        self.assertEqual((project.json['quantityMode'], project.json['setQuantity'], project.json['reasoningEffort']),
                         ('set', 100, 'high'))
        project_id = project.json['id']
        jobs = [self.project_upload(project_id, index) for index in range(1, 9)]
        self.assertEqual([row.status_code for row in jobs], [201] * 8, [row.json for row in jobs])
        ids = [row.json['id'] for row in jobs]
        duplicate = self.project_upload(project_id, 1)
        self.assertEqual((duplicate.status_code, duplicate.json['id']), (200, ids[0]))
        self.assertEqual(self.project_action('get-project', project_id, token='other').status_code, 404)
        self.assertEqual(self.project_upload(project_id, 9, token='other').status_code, 404)
        self.assertEqual(self.post_json({'action': 'get', 'jobId': ids[0]}, token='other').status_code, 404)
        self.assertEqual(self.post_json({'action': 'get-project', 'projectId': project_id}, query='x').status_code, 400)
        with patch.object(web_search, 'search_materials', return_value=({}, web_search.search_meta('no_results'))) as search:
            started = self.project_action('start-project', project_id)
            self.assertEqual(started.status_code, 202, started.json)
            self.assertTrue(self.store.wait_for_idle(25))
        search.assert_called_once()
        self.assertEqual([row['orderDemand'] for row in search.call_args.args[0]], [1600, 3200])
        current = self.project_action('get-project', project_id).json
        self.assertEqual(current['status'], 'completed', current['error'])
        self.assertGreaterEqual(current['runMetrics']['wallMs'], 0)
        self.assertTrue(all(item['runMetrics']['usage']['calls'] for item in current['items']))
        self.assertEqual(self.post_json({'action': 'list'}).json['jobs'], [])
        self.assertEqual([float(row['orderQty']) for row in current['aggregatedBom']], [1600, 3200])

        def revise(project, **data):
            response = self.project_action('revise-project-prices', project_id,
                                           expectedRevision=project['revisionCount'], **data)
            self.assertEqual(response.status_code, 200, response.json)
            return response.json

        current = revise(current, itemSettings=[{'jobId': ids[5], 'included': False}])
        self.assertEqual([float(row['orderQty']) for row in current['aggregatedBom']], [1400, 2800])
        current = revise(current, itemSettings=[{'jobId': ids[5], 'included': True}, {'jobId': ids[0], 'qtyPerSet': 2}])
        self.assertEqual([float(row['orderQty']) for row in current['aggregatedBom']], [1800, 3600])
        current = revise(current, quantityMode='independent', itemSettings=[
            {'jobId': job_id, 'included': index < 2, 'quantity': 20 if index == 0 else 30}
            for index, job_id in enumerate(ids)])
        self.assertIsNone(current['summary']['totals']['unitPrice'])
        self.assertEqual([float(row['orderQty']) for row in current['aggregatedBom']], [100, 200])
        key = current['aggregatedBom'][0]['materialKey']
        before = float(current['summary']['totals']['totalMaterialCost'])
        old = current
        current = revise(current, updates=[{'materialKey': key, 'unitPrice': 2}])
        self.assertEqual(float(current['summary']['totals']['totalMaterialCost']) - before, 100)
        self.assertEqual(self.project_action('revise-project-prices', project_id,
                                            expectedRevision=old['revisionCount']).status_code, 409)
        child = current['items'][0]
        response = self.post_json({'action': 'revise', 'jobId': child['id'], **self.draft(child, title='子图已修订')})
        self.assertEqual(response.status_code, 200, response.json)
        revised = self.project_action('get-project', project_id).json
        self.assertGreater(revised['revisionCount'], current['revisionCount'])
        self.assertEqual(revised['items'][0]['title'], '子图已修订')
        download = self.project_action('download-project', project_id)
        self.assertEqual(download.status_code, 200)
        book = openpyxl.load_workbook(io.BytesIO(download.data))
        self.assertEqual(len(book.sheetnames), 7)
        quote, bom, detail = book.worksheets[:3]
        self.assertIn('SUMIFS', bom['J4'].value)
        self.assertEqual(bom['K4'].value, 2)
        self.assertIn('INDEX(整套汇总BOM!$K$', detail['N4'].value)
        self.assertIn('MATCH(C4', detail['N4'].value)
        self.assertIn('INDEX(整套报价汇总!$F$', detail['Q4'].value)
        self.assertIn('IF(D7=', quote['F7'].value)
        self.assertEqual(self.project_action('download-project', project_id, token='other').status_code, 404)

    def test_default_depth_and_quote_smart_rejected(self):
        self.assertEqual(self.submit(analysisDepth='smart').status_code, 400)
        self.assertEqual(self.project_action('create-project', name='报价', analysisDepth='smart').status_code, 400)
        job = self.client.post('/api/ai-quote', headers={'Authorization': 'Bearer test'}, data={
            'drawings': [image()], 'quantity': '100', 'mode': 'bom', 'modelKey': 'gpt'})
        self.assertEqual(job.status_code, 202)
        self.assertTrue(self.store.wait_for_idle())
        detail = self.request(jobId=job.json['id']).json
        self.assertEqual(detail['analysisDepth'], 'deep')
        self.assertEqual(detail['result']['evidenceSummary']['audit']['status'], 'completed')

    def test_multicolor_legacy_rebuild_and_publication_rollback(self):
        from contextlib import contextmanager
        base = self.result['bomItems'][0]
        self.result['bomItems'] = [dict(base, spec='UL1332 28AWG', colorOrCode=color, unitPrice=value)
                                   for color, value in [('WH', 2), ('BU', 3)]]
        project = self.project_action('create-project', name='分色', modelKey='gpt', analysisDepth='fast').json['id']
        self.project_upload(project, 1)
        self.project_upload(project, 2, included='false')
        self.project_action('start-project', project)
        self.assertTrue(self.store.wait_for_idle(20))

        def get():
            return self.project_action('get-project', project).json

        def update(version, key):
            return self.project_action('revise-project-prices', project, expectedRevision=version,
                                       updates=[{'materialKey': key, 'unitPrice': 9}])

        current = get()
        self.assertEqual([(r['colorOrCode'], r['unitPrice']) for r in current['aggregatedBom']], [('WH', 2), ('BU', 3)])
        old = current['summary']
        old['aggregatedBom'][0]['materialKey'] = 'legacy'
        with self.store.connection() as conn:
            conn.execute('UPDATE ai_quote_projects SET summary_json=? WHERE id=?', (json.dumps(old), project))
        version = current['revisionCount']
        self.assertEqual(update(version, 'legacy').status_code, 409)
        rebuilt = self.project_action('rebuild-project-workbook', project).json
        self.assertEqual(rebuilt['revisionCount'], version + 1)
        self.assertTrue(rebuilt['summary']['totals']['hasHoldItems'])
        self.assertEqual(update(version + 1, 'legacy').status_code, 409)
        key = rebuilt['aggregatedBom'][1]['materialKey']
        self.assertTrue(key.startswith('v2:'))
        previous = self.project_action('download-project', project).data
        connection = self.store.connection

        @contextmanager
        def fail_commit():
            with connection() as conn:
                yield conn
                if conn.in_transaction:
                    raise sqlite3.OperationalError('injected commit failure')

        with patch.object(self.store, 'connection', fail_commit):
            response = update(version + 1, key)
        self.assertGreaterEqual(response.status_code, 500)
        self.assertEqual(get(), rebuilt)
        self.assertEqual(self.project_action('download-project', project).data, previous)
        revised = update(version + 1, key).json
        self.assertEqual([[r['unitPrice'] for r in child['result']['materials']] for child in revised['items']],
                         [[2, 9], [2, 3]])
        book = openpyxl.load_workbook(io.BytesIO(self.project_action('download-project', project).data))
        self.assertEqual((book['整套汇总BOM']['F5'].value, book['整套汇总BOM']['K5'].value), ('BU', 9))
        self.assertEqual(book['单图明细BOM']['N7'].value, 3)
        book.close()

    def test_project_retry_cancel_quota_and_rollback(self):
        project_id = self.project_action('create-project', name='恢复', modelKey='gpt', analysisDepth='fast').json['id']
        first = self.project_upload(project_id, 1, notes='fail-once').json['id']
        second = self.project_upload(project_id, 2).json['id']
        extract = pipeline.extract_and_prepare

        def fail_once(pages, notes, *args):
            if 'fail-once' in notes:
                raise pipeline.QuoteError('fixture failure')
            return extract(pages, notes, *args)

        with patch.object(pipeline, 'extract_and_prepare', side_effect=fail_once):
            self.assertEqual(self.project_action('start-project', project_id).status_code, 202)
            self.assertTrue(self.store.wait_for_idle(20))
        partial = self.project_action('get-project', project_id).json
        self.assertEqual((partial['status'], partial['completedCount']), ('partial_failed', 1), partial)
        self.assertIsNone(partial['summary']['totals']['totalPrice'])
        self.assertTrue((self.store.pages / first / 'page-1.png').is_file() or list((self.store.pages / first).glob('*.png')))
        self.assertEqual(self.project_action('retry-project-item', project_id, jobId=first).status_code, 202)
        self.assertTrue(self.store.wait_for_idle(20))
        completed = self.project_action('get-project', project_id).json
        self.assertEqual(completed['status'], 'completed', completed['error'])
        self.assertEqual(completed['items'][1]['id'], second)
        contents = self.project_action('download-project', project_id).data
        with patch.object(pipeline, 'compile_project', side_effect=ValueError('fixture write failure')):
            failed = self.project_action('revise-project-prices', project_id,
                                         expectedRevision=completed['revisionCount'], setQuantity=321)
        self.assertEqual(failed.status_code, 500)
        self.assertEqual(self.project_action('get-project', project_id).json, completed)
        self.assertEqual(self.project_action('download-project', project_id).data, contents)

        active = self.project_action('create-project', name='取消', modelKey='gpt', analysisDepth='fast').json['id']
        self.project_upload(active, 1)
        entered, release = Event(), Event()

        def block(*args):
            entered.set()
            release.wait(10)
            pipeline.check_cancelled(args[-1])

        self.store.user_limit = 1
        with patch.object(pipeline, 'extract_and_prepare', side_effect=block):
            try:
                self.assertEqual(self.project_action('start-project', active).status_code, 202)
                self.assertTrue(entered.wait(5))
                self.assertEqual(self.submit().status_code, 429)
                self.assertEqual(self.project_action('delete-project', active).status_code, 409)
                self.assertEqual(self.project_action('cancel-project', active).json['status'], 'cancelled')
            finally:
                release.set()
            self.assertTrue(self.store.wait_for_idle(20))
        self.assertEqual(self.project_action('get-project', active).json['items'][0]['status'], 'cancelled')

    def test_project_limit_and_restart_retains_pages(self):
        project_id = self.project_action('create-project', name='限制', modelKey='gpt').json['id']
        for index in range(1, 31):
            uploaded = self.project_upload(project_id, index)
            self.assertEqual(uploaded.status_code, 201, uploaded.json)
        self.assertEqual(self.project_upload(project_id, 31).status_code, 400)
        with self.store.connection() as connection:
            connection.execute("UPDATE ai_quote_projects SET status='running' WHERE id=?", (project_id,))
            connection.execute("UPDATE ai_quote_jobs SET status='running' WHERE project_id=?", (project_id,))
        reset_store(JobStore(self.directory))
        recovered = self.project_action('get-project', project_id).json
        self.assertEqual((recovered['status'], recovered['failedCount']), ('failed', 30))
        self.assertEqual(sum(bool(list((self.directory / 'pages' / item['id']).glob('*.png')))
                             for item in recovered['items']), 30)

    def test_batch_decimal_independent_price_delta_and_jpeg(self):
        from decimal import Decimal
        with TemporaryDirectory() as directory:
            path = Path(directory) / 'page.png'
            Image.new('RGB', (2200, 100), 'white').save(path)
            materials = [{'spec': 'XT30*', 'unit': 'PCS', 'netQty': 2, 'cutQty': 2, 'unitPrice': 1}]
            spec = {'mode': 'batch', 'batchSummaryIsSet': False,
                    'params': dict(materialLossRate=0, processingLossRate=0, marginRate=0, freightRate=0),
                    'drawings': [{'partNo': '0449*', 'quantity': 20, 'bomItems': materials},
                                 {'partNo': '0450?', 'quantity': 30, 'bomItems': materials}],
                    'sources': [{'path': str(path)}] * 9}
            totals = []
            for price in (1, 2):
                materials[0]['unitPrice'] = price
                book, meta = pipeline.excel.build_batch_workbook(spec, directory)
                buffer = io.BytesIO()
                book.save(buffer)
                with patch('builtins.print') as report:
                    totals.append(pipeline.excel.verify_workbook(buffer, meta, report=False))
                report.assert_not_called()
            self.assertIsNone(totals[1]['unitPrice'])
            self.assertEqual(totals[1]['totalPrice'] - totals[0]['totalPrice'], Decimal('100.00'))

    def test_material_metadata_is_required_in_drawing_schema(self):
        schema = pipeline.Drawing.model_json_schema()['$defs']['Material']
        self.assertCountEqual(schema['required'], schema['properties'])
        self.assertFalse(schema['additionalProperties'])
        self.assertEqual(schema['properties']['drawingQty']['type'], 'string')
        self.assertCountEqual(schema['properties']['sourceTag']['enum'], ('图纸BOM', '隐含辅料', '备选', '客供'))
        self.assertCountEqual(schema['properties']['style']['enum'], ('normal', 'uv', 'warn', 'muted'))

    def test_material_metadata_reaches_workbook_and_survives_revision(self):
        main = self.result['bomItems'][0]
        main.update(spec='端子', netQty=2, cutQty=2, unit='PCS', style='muted')
        self.result['bomItems'] += [
            {**main, 'spec': '屏蔽线', 'drawingQty': '4PCS', 'style': 'warn'},
            {**main, 'spec': 'UV 胶', 'unit': 'G', 'drawingQty': '图纸未列', 'sourceTag': '隐含辅料', 'style': 'uv'},
            {**main, 'spec': '备选端子', 'netQty': 0, 'cutQty': 0, 'drawingQty': '图纸未列',
             'sourceTag': '备选', 'style': 'normal'},
        ]
        job = self.complete().json
        self.assertEqual(job['status'], 'completed', job.get('error'))
        result = job['result']
        self.assertIsNotNone(result['totals'])
        self.assertEqual(result['evidenceSummary']['materialCounts'], {'A': 0, 'B': 0, 'C': 3, 'muted': 1})
        self.assertEqual(result['evidenceSummary']['materialCostByGrade']['C'], 12)
        expected = [('2PCS', '图纸BOM', 'normal'), ('4PCS', '图纸BOM', 'warn'),
                    ('图纸未列', '隐含辅料', 'uv'), ('图纸未列', '备选', 'muted')]
        self.assertEqual([(r['drawingQty'], r['sourceTag'], r['style']) for r in result['materials']], expected)

        workbook = openpyxl.load_workbook(io.BytesIO(self.download(job['id']).data))
        self.addCleanup(workbook.close)
        bom = workbook['单图BOM表']
        self.assertEqual([
            (row[6].value, row[9].value, row[6].fill.fgColor.rgb)
            for row in bom.iter_rows() if row[2].value in ('端子', '屏蔽线', 'UV 胶', '备选端子')
        ], [
            (qty, source, pipeline.excel.row_style_for_tag(style, index)[0].fgColor.rgb)
            for index, (qty, source, style) in enumerate(expected)
        ])

        draft = self.draft(job)
        draft['materials'][-1].update(netQty=1, cutQty=1, unitPrice=1)
        draft['materials'].append({**draft['materials'][0], 'originalIndex': None, 'spec': '人工补入端子'})
        response = self.post_json({'action': 'revise', 'jobId': job['id'], **draft})
        self.assertEqual(response.status_code, 200, response.json)
        rows = response.json['result']['materials']
        self.assertEqual([(r['drawingQty'], r['sourceTag'], r['style']) for r in rows],
                         expected[:3] + [('图纸未列', '图纸BOM', 'normal'), ('人工新增', '人工新增', 'normal')])

    def test_extraction_and_audit_prompts_cover_metadata_and_business_wording(self):
        channel = Mock()
        with patch.object(pipeline, 'call_model_json', return_value=json.dumps(self.result)) as model:
            drawing = pipeline.extract([], '', 1, True, channel)
        instructions = model.call_args.args[2]
        for phrase in ('drawingQty 原样抄录', '图纸未列', '隐含辅料', 'style="warn"', 'style="muted"',
                       '不得虚构用量', '保留原单位', '版本A'):
            self.assertIn(phrase, instructions)

        with patch.object(pipeline, 'call_model_json', return_value=json.dumps(self.audit)) as model:
            pipeline.audit_and_verify([], drawing, [], [], {}, '', 1, True, channel)
        instructions = model.call_args.args[2]
        for phrase in ('targetIndex、marketPrices[].materialIndex 从 0 开始',
                       'summary、issue、evidence、suggestion、rejectReason', '严禁出现从 0 开始的编号',
                       '严禁出现任何内部字段或变量名', 'marketSnippets', '物料 #9', '未获取到公开平台行情证据',
                       '禁止仅因展示样式提出问题'):
            self.assertIn(phrase, instructions)

    def test_deep_cross_model_pipeline_evidence_lock_and_revision(self):
        first = self.result['bomItems'][0]
        first.update(spec='WL-HIST-01 线材')
        self.result['bomItems'] += [
            {**first, 'spec': 'WL-MARKET-02 线材'},
            {**first, 'spec': 'WL-ESTIMATE-03 线材'},
        ]
        self.historical_rows = [{'platform_no': 'WL-100', 'source_excel_file': 'cost.xlsx',
                                 'bom_items': [{'spec': 'WL-HIST-01', 'unit': '米', 'unitPrice': 3}]}]
        url = 'https://www.mouser.com/product'
        self.audit.update(overallVerdict='needs_review', findings=[
            {'severity': 'blocker', 'targetType': 'material', 'targetIndex': 1, 'category': '规格',
             'issue': '核对耐压', 'evidence': '图 1', 'suggestion': '确认额定值',
             'suggestedPrice': 5, 'suggestedQty': None},
        ], marketPrices=[
            {'materialIndex': 1, 'verified': True, 'unitPrice': 4, 'sourceUrl': url,
             'sourcePlatform': 'Mouser', 'priceRange': '3–5 元/米', 'unitConversionNote': '含税', 'rejectReason': ''},
        ])
        stages = []
        transition = self.store.transition

        def record(row, current, assignments, values=()):
            stages.append(assignments.split("stage = '")[1].split("'")[0])
            return transition(row, current, assignments, values)

        def market(request):
            self.assertEqual(request.url.host, 'api.tavily.com')
            self.assertNotIn('WL-HIST-01', json.loads(request.content)['query'])
            return httpx.Response(200, json={'results': [
                {'url': url, 'title': 'Mouser', 'content': '4 元/米 含税'},
                {'url': 'https://m.yangkeduo.com/item', 'title': '拒绝'},
                {'url': 'http://www.mouser.com/http', 'title': '拒绝'},
            ]})

        self.market_response = market
        with patch.object(self.store, 'transition', side_effect=record), patch.dict(
            os.environ, AI_QUOTE_SEARCH_PROVIDER='tavily', AI_QUOTE_SEARCH_API_KEY='test',
            AI_QUOTE_SEARCH_ENDPOINT='',
        ):
            response = self.complete(analysisDepth='deep', modelKey='gemini', criticModelKey='gpt')
        self.assertEqual(response.json['status'], 'completed', response.json.get('error'))
        self.assertEqual(stages, ['analyzing', 'researching', 'auditing', 'building', 'completed'])
        self.assertEqual([call.args[1].split('.')[0] for call in self.model.call_args_list],
                         ['https://gemini', 'https://gpt'])
        job = response.json
        result = job['result']
        self.assertEqual([row['confidence'] for row in result['materials']], ['A', 'B', 'C'])
        self.assertEqual(result['materials'][1]['sourceUrl'], url)
        self.assertEqual(result['materials'][1]['auditSeverity'], 'blocker')
        self.assertIsNone(result['totals'])
        self.assertIn('【反方阻断·规格】', result['questions'][0])
        summary = result['evidenceSummary']
        self.assertEqual(summary['materialCounts'], {'A': 1, 'B': 1, 'C': 1, 'muted': 0})
        self.assertEqual(summary['materialCostByGrade'], {'A': 2.4, 'B': 3.2, 'C': 1.6})
        self.assertEqual(summary['audit']['findingCounts']['blocker'], 1)
        with io.BytesIO(self.download(job['id']).data) as data:
            workbook = openpyxl.load_workbook(data)
            cells = [str(cell.value) for row in workbook['价格数据来源说明'] for cell in row]
            self.assertTrue(any('四、AI 反方挑刺' in value for value in cells))
            self.assertTrue(any(url in value for value in cells))
            workbook.close()
        draft = self.draft(job)
        draft['materials'][1].update(unitPrice=5, priceEdited=True)
        draft['materials'][2].update(unitPrice=2.5, priceEdited=True)
        draft['questions'] = [question for question in draft['questions'] if not question.startswith('【反方阻断·')]
        edited = self.post_json({'action': 'revise', 'jobId': job['id'], **draft}).json['result']
        self.assertEqual(edited['evidenceSummary']['cGradeCostRatio'], 0)
        self.assertEqual(edited['evidenceSummary']['materialCounts']['A'], 3)
        self.assertNotIn('sourceUrl', edited['materials'][1])
        self.assertEqual(edited['auditFindings'], [{**result['auditFindings'][0], 'resolved': True}])
        self.assertEqual(edited['materials'][1]['auditStatus'], 'resolved')
        self.assertNotIn('auditSeverity', edited['materials'][1])
        self.assertEqual(edited['evidenceSummary']['audit']['findingCounts']['blocker'], 0)
        self.assertEqual(edited['evidenceSummary']['audit']['resolvedCount'], 1)
        self.assertEqual(edited['evidenceSummary']['audit']['overallVerdict'], 'pass')

    def test_historical_exact_models_preserve_purchasing_part_boundaries(self):
        source = self.result['bomItems'][0]

        def row(spec):
            return pipeline.Material.model_validate({**source, 'category': '连接器', 'spec': spec, 'unit': 'PCS'})

        def entry(spec, category=''):
            return catalog_match.HistoricalPriceEntry('WL-1', '成本.xlsx', category, spec, '', 'PCS', 1)

        models = {
            'M12D04-07-068 公头': 'M12D04-07-068', 'DF12K510 母头': 'DF12K510',
            'DP1310/P2': 'DP1310/P2', 'DP1310/P9': 'DP1310/P9', 'SPH-002T-P0.5L': 'SPH-002T-P0.5L',
            'TGG.0B.306.CLAD52Z': 'TGG.0B.306.CLAD52Z', 'PAP-05V-S': 'PAP-05V-S',
            'VHR-6N': 'VHR-6N', 'XHP-5': 'XHP-5', 'WL-N-MGB16-10': 'WL-N-MGB16-10',
        }
        for spec, token in models.items():
            with self.subTest(spec=spec):
                hits = [candidate for candidate in models
                        if catalog_match.exact_model(row(f'{token} 采购件'), entry(candidate))]
                self.assertEqual(hits, [spec])
        for spec, token in (
            ('100mm×80mm 白', '100MM'), ('标签 250MM', '250MM'), ('3C*0.75mm²+B', '75MM2'),
            ('绞距 254TS', '254TS'), ('CAT5e网线', 'CAT5E'), ('DF12J512 公座+VE0308', 'DF12J512'),
            ('φ5 黑色热缩管L90mm', 'L90MM'), ('XHB2.54-5P 客供', '54-5P'),
            ('DP1310/P2', 'DP1310'), ('DP1310', 'DP1310/P2'), ('SPH-002T-P0.5L', 'SPH-002T-P0'),
            ('TGG.0B.306.CLAD52Z', 'CLAD52Z'), ('XHB2.54-5P', '54-5P'), ('DF12J512', 'DF12J512 公座+VE0308'),
        ):
            with self.subTest(spec=spec, token=token):
                self.assertIsNone(catalog_match.match_historical_material(row(token), [entry(spec)]))
        self.assertEqual(catalog_match.match_historical_material(
            row('CAT5e 网线'), [entry('CAT5e网线', '线材')],
        ).price, 1)
        with patch.object(catalog_match, 'fetch_pages', return_value=[{'bom_items': [
            {'spec': 'XHB2.54-5P', 'category': '客供连接器', 'unit': '个', 'unitPrice': 2},
            {'spec': 'DF12K510', 'type': '连接器', 'unit': '个', 'unitPrice': 3},
        ]}]):
            entries = catalog_match.fetch_historical_bom_prices(None)
        self.assertEqual([(item.spec, item.category) for item in entries], [('DF12K510', '连接器')])

    def test_numeric_part_numbers_match_in_both_catalogs_with_full_token_boundaries(self):
        source = self.result['bomItems'][0]

        def row(spec):
            return pipeline.Material.model_validate({**source, 'category': '连接器', 'spec': spec, 'unit': 'PCS'})

        def historical(spec):
            return catalog_match.HistoricalPriceEntry('WL-1', '成本.xlsx', '连接器', spec, '', 'PCS', 1)

        def purchasing(model='', code=''):
            return catalog_match.CatalogPriceEntry(
                '1', 'connector', code, '连接器', model, {}, '元/个', 1, '采购',
            )

        for drawing, stored in (
            ('503948051', '50394-8051'), ('50394-8051', '503948051'),
            ('５０３９４－８０５１', '503948051'), ('510210400', '51021-0400'), ('2820801', '282080-1'),
        ):
            with self.subTest(drawing=drawing, stored=stored):
                item = row(f'规格 {drawing} 公头')
                self.assertEqual(catalog_match.match_historical_material(item, [historical(f'{stored} 公头')]).confidence, 'A')
                for entry in (purchasing(model=stored), purchasing(code=stored)):
                    self.assertEqual(catalog_match.match_material(item, [entry]).confidence, 'A')

        for spec in (
            '5039480510', '1503948051', '50394-8051-0', '503948051MM', '503948051 mm',
            '503948051毫米', '¥503948051', '503948051/2', '503948051 / 2', '2 / 503948051',
        ):
            with self.subTest(spec=spec):
                self.assertIsNone(catalog_match.match_historical_material(row(spec), [historical('50394-8051')]))
                self.assertIsNone(catalog_match.match_material(row(spec), [purchasing(model='50394-8051')]))
                self.assertIsNone(catalog_match.match_historical_material(row('50394-8051'), [historical(spec)]))

        for date in ('20261216', '2026-12-16'):
            with self.subTest(date=date):
                self.assertIsNone(catalog_match.match_historical_material(row(date), [historical(date)]))
                self.assertIsNone(catalog_match.match_material(row(date), [purchasing(model=date)]))

    def test_revision_spec_changes_require_repricing_until_price_is_confirmed(self):
        job = self.complete().json
        initial = job['result']['materials'][0]
        self.assertEqual(initial['confidence'], 'C')
        draft = self.draft(job)
        draft['materials'][0].update(brand='新品牌', spec='新规格', priceEdited=False)
        revised = self.post_json(draft, jobId=job['id'], action='revise').json
        row = revised['result']['materials'][0]
        self.assertEqual(row['unitPrice'], initial['unitPrice'])
        self.assertEqual(row['confidence'], 'C')
        self.assertEqual(row['sourceType'], '规格已修订，待核价')
        self.assertEqual(row['sourceChannel'], '规格已修订，请复核单价')
        self.assertNotIn('matchedModel', row)
        self.assertNotIn('sourceUrl', row)
        draft = self.draft(revised)
        draft['materials'][0]['priceEdited'] = True
        confirmed = self.post_json(draft, jobId=job['id'], action='revise').json['result']['materials'][0]
        self.assertEqual((confirmed['unitPrice'], confirmed['confidence'], confirmed['sourceType']),
                         (initial['unitPrice'], 'A', '人工修订'))

    def test_search_empty_provider_payloads_and_query_syntax(self):
        row = {'spec': 'DP1310/P2 插头', 'brand': '未指定', 'colorOrCode': 'dp1310/p2',
               'cutQty': 1, 'unit': 'PCS', 'customerSupplied': False, 'confidence': 'C'}
        payloads = {'bocha': {'data': {'webPages': None}}, 'brave': {'web': None},
                    'serper': {'organic': None}, 'tavily': {'results': None}}
        search_terms = {
            'serper': '价格 OR 单价 立创商城 OR 1688 OR szlcsc OR Mouser OR DigiKey',
            'brave': '(含税 OR 单价 OR 价格 OR price) (立创 OR szlcsc OR Mouser OR DigiKey)',
        }
        for provider, payload in payloads.items():
            with self.subTest(provider=provider):
                queries = []

                def respond(request):
                    data = None if provider == 'brave' else json.loads(request.content)
                    query = request.url.params['q'] if data is None else data.get('query') or data['q']
                    queries.append(query)
                    self.assertEqual(query.casefold().count('dp1310/p2'), 1)
                    if provider in ('bocha', 'tavily'):
                        self.assertNotIn(' OR ', query)
                        self.assertNotIn('-site:', query)
                    if provider == 'tavily':
                        self.assertEqual(data['exclude_domains'], list(web_search.BLOCKED_DOMAINS))
                    return httpx.Response(200, json=payload)

                config = web_search.SearchConfig(provider, 'test', web_search.DEFAULT_ENDPOINTS[provider])
                self.market_response = respond
                matches, meta = web_search.search_materials([row], 1, config)
                self.assertEqual(matches, {})
                self.assertEqual(meta, web_search.search_meta('no_results', provider, 1))
                if provider in search_terms:
                    exclusions = '-site:pinduoduo.com -site:yangkeduo.com'
                    self.assertEqual(queries, [
                        f'DP1310/P2 插头 {search_terms[provider]} {exclusions}',
                        f'DP1310/P2 price 价格 {exclusions}',
                    ])
                else:
                    self.assertTrue(queries[0].startswith('DP1310/P2 插头 含税 单价'))
                    self.assertEqual(queries[1:], ['DP1310/P2 price 价格'])

    def test_search_trims_long_specs_and_merges_price_evidence_from_part_number_followup(self):
        row = {
            'spec': f'50394-8051 连接器（{"冗长备注" * 20}） {"尾部描述" * 20}',
            'brand': 'Molex', 'colorOrCode': '', 'cutQty': 1, 'unit': 'PCS',
            'customerSupplied': False, 'confidence': 'C',
        }
        config = web_search.SearchConfig('serper', 'test', web_search.DEFAULT_ENDPOINTS['serper'])
        urls = [f'https://www.mouser.com/{index}' for index in range(5)]
        initial = [{'link': url, 'snippet': '技术规格'} for url in urls[:4]]
        followup = [
            {'link': urls[0], 'snippet': 'Unit price USD 0.25'},
            {'link': urls[4], 'snippet': '阶梯单价 ¥1.80'},
        ]
        with patch.object(web_search, 'request_results', side_effect=[initial, followup]) as request:
            matches, meta = web_search.search_materials([row], 1, config)
        self.assertEqual(request.await_count, 2)
        first, second = [call.args for call in request.await_args_list]
        self.assertTrue(first[2].startswith('Molex 50394-8051 连接器'))
        self.assertNotIn('冗长备注', first[2])
        self.assertLessEqual(len(first[2].split(' 价格 OR 单价', 1)[0].removeprefix('Molex ')), 60)
        self.assertEqual(second[2], 'Molex 50394-8051 price 价格 -site:pinduoduo.com -site:yangkeduo.com')
        self.assertEqual(first[3], second[3])
        self.assertEqual([(snippet.url, snippet.snippet) for snippet in matches[0]], [
            (urls[0], 'Unit price USD 0.25'), (urls[4], '阶梯单价 ¥1.80'),
            (urls[1], '技术规格'), (urls[2], '技术规格'),
        ])
        self.assertEqual(meta, web_search.search_meta('matched', 'serper', 1, 1))

        with patch.object(web_search, 'request_results', side_effect=[initial, TimeoutError]) as request:
            matches, meta = web_search.search_materials([row], 1, config)
        self.assertEqual(request.await_count, 2)
        self.assertEqual([snippet.url for snippet in matches[0]], urls[:4])
        self.assertEqual(meta, web_search.search_meta('matched', 'serper', 1, 1))

        with patch.object(web_search, 'request_results', side_effect=[initial, pipeline.JobCancelled]) as request:
            with self.assertRaises(pipeline.JobCancelled):
                web_search.search_materials([row], 1, config, Event())
        self.assertEqual(request.await_count, 2)

        for spec, snippets in (('50394-8051', followup), ('20261216', initial), ('503948051 mm', initial)):
            with self.subTest(spec=spec), patch.object(web_search, 'request_results', return_value=snippets) as request:
                web_search.search_materials([{**row, 'spec': spec}], 1, config)
                request.assert_awaited_once()

    def test_search_config_unquotes_values_and_logs_only_invalid_fields(self):
        config_env = {'AI_QUOTE_SEARCH_PROVIDER': '  " SeRpeR "  ',
                      'AI_QUOTE_SEARCH_API_KEY': " ' test-key ' ",
                      'AI_QUOTE_SEARCH_ENDPOINT': " ' https://google.serper.dev/search ' "}
        with patch.dict(os.environ, config_env):
            self.assertEqual(web_search.load_search_config(),
                             web_search.SearchConfig('serper', 'test-key', 'https://google.serper.dev/search'))
        for env_name, value, field in (
            ('AI_QUOTE_SEARCH_PROVIDER', 'invalid-provider', 'provider'),
            ('AI_QUOTE_SEARCH_API_KEY', 'invalid key', 'api_key'),
            ('AI_QUOTE_SEARCH_ENDPOINT', 'https://mock.invalid/search?key=test-key#invalid', 'endpoint'),
        ):
            with self.subTest(field=field), patch.dict(os.environ, {**config_env, env_name: value}):
                with self.assertLogs(web_search.logger, 'WARNING') as captured:
                    self.assertIsNone(web_search.load_search_config())
                self.assertEqual(captured.output, [
                    f'WARNING:server.ai_quote.web_search:AI quote search configuration is invalid (field={field})',
                ])

    def test_exact_search_prefers_compact_connector_and_accepts_narrow_short_specs(self):
        exclusions = web_search.SITE_EXCLUSIONS
        for spec, code, brand, terms in (
            ('适配 ABC123 XT30(2+2)-F.G.B 母头', '', 'Amass', 'Amass XT30(2+2)-F.G.B price 价格'),
            ('ABC123', 'XYZ987 XT30（2+2）-F.G.B', '', 'XT30(2+2)-F.G.B price 价格'),
            ('XT30(2+2)-F.G.B', 'ABC123', '', 'ABC123 price 价格'),
            ('XH2.54-4P 插头', '', '', 'XH2.54-4P price 价格'),
            ('UL1332 28AWG（这是远长于规格本身的图纸补充备注）', '', '未指定', 'UL1332 28AWG 单价 价格'),
            ('GB/T 818', '', '', 'GB/T 818 单价 价格'),
            ('20261216', '', '', None),
            ('503948051 mm', '', '', None),
            ('500mm 3PIN', '', '', None),
            ('连接器 黑色', '', '', None),
        ):
            with self.subTest(spec=spec, code=code):
                row = {'spec': spec, 'brand': brand, 'colorOrCode': code}
                self.assertEqual(web_search.build_part_number_query(row, 'serper'),
                                 f'{terms} {exclusions}' if terms else None)

    def test_search_http_status_log_excludes_request_details(self):
        config = web_search.SearchConfig('serper', 'test-key', 'https://google.serper.dev/search?secret=example')
        row = {'spec': 'WL-PUBLIC-01'}
        self.market_response = lambda request: httpx.Response(429)
        with self.assertLogs(web_search.logger, 'WARNING') as captured:
            results, meta = asyncio.run(web_search.search_candidates([(0, row)], config, None))
        self.assertEqual(captured.output, [
            'WARNING:server.ai_quote.web_search:AI quote market search unavailable '
            '(provider=serper error_type=HTTPStatusError status=429)',
        ])
        self.assertEqual(results, {})
        self.assertEqual(meta, web_search.search_meta('error', 'serper', 1))

    def test_search_limits_concurrency_and_preserves_first_eight_in_input_order(self):
        config = web_search.SearchConfig('serper', 'test', web_search.DEFAULT_ENDPOINTS['serper'])
        candidates = [(i, {'spec': f'ITEM-{i}'}) for i in reversed(range(10))]

        async def run():
            active = set()
            peak = 0
            first_batch = asyncio.Event()
            completed = []

            async def request(client, config, query, deadline, cancel_event):
                nonlocal peak
                index = int(query.split()[0].split('-')[-1])
                active.add(index)
                peak = max(peak, len(active))
                if len(active) == 4:
                    first_batch.set()
                if index == 9:
                    await first_batch.wait()
                    await asyncio.sleep(0)
                else:
                    await asyncio.sleep(0)
                active.remove(index)
                completed.append(index)
                return [{'link': f'https://www.mouser.com/{index}', 'snippet': '单价 1 元'}]

            with patch.object(web_search, 'request_results', side_effect=request) as search:
                results, meta = await asyncio.wait_for(web_search.search_candidates(candidates, config, None), 2)
            self.assertEqual(peak, 4)
            self.assertNotEqual(completed[0], 9)
            self.assertEqual(list(results), list(range(9, 1, -1)))
            self.assertEqual(meta, web_search.search_meta('matched', 'serper', 8, 8))
            self.assertEqual(len({call.args[3] for call in search.await_args_list}), 1)
            self.assertEqual(len({id(call.args[0]) for call in search.await_args_list}), 1)

        asyncio.run(run())

    def test_search_deadline_skips_queued_queries_and_keeps_partial_results(self):
        config = web_search.SearchConfig('serper', 'test', web_search.DEFAULT_ENDPOINTS['serper'])
        candidates = [(i, {'spec': f'ITEM-{i}'}) for i in range(8)]

        async def run():
            clock = Mock()
            clock.monotonic.return_value = 100
            active = 0
            elapsed = asyncio.Event()

            async def request(client, config, query, deadline, cancel_event):
                nonlocal active
                active += 1
                self.assertEqual(deadline, 145)
                if active == 4:
                    clock.monotonic.return_value = deadline
                    elapsed.set()
                await elapsed.wait()
                return [{'link': 'https://www.mouser.com/spec', 'snippet': '技术规格'}]

            with patch.object(web_search, 'time', clock), patch.object(web_search, 'request_results',
                                                                       side_effect=request) as search:
                results, meta = await asyncio.wait_for(web_search.search_candidates(candidates, config, None), 2)
            self.assertEqual(search.await_count, 4)
            self.assertEqual(list(results), [0, 1, 2, 3])
            self.assertEqual(meta, web_search.search_meta('matched', 'serper', 4, 4))

        asyncio.run(run())

    def test_search_joins_cancelled_siblings_before_closing_client(self):
        config = web_search.SearchConfig('serper', 'test', web_search.DEFAULT_ENDPOINTS['serper'])
        candidates = [(i, {'spec': f'ITEM-{i}'}) for i in range(8)]

        async def run():
            cancel_event = Event()
            started = asyncio.Event()
            active = set()
            closed = []

            class Client:
                async def __aenter__(self):
                    return self

                async def __aexit__(self, *error):
                    self_test.assertFalse(active)
                    closed.append(error[0])

            async def request(client, config, query, deadline, cancel_event):
                index = int(query.split()[0].split('-')[-1])
                active.add(index)
                if len(active) == 4:
                    started.set()
                try:
                    await started.wait()
                    if index == 0:
                        cancel_event.set()
                        raise pipeline.JobCancelled
                    await asyncio.Future()
                finally:
                    await asyncio.sleep(0)
                    active.remove(index)

            self_test = self
            with patch.object(web_search.httpx, 'AsyncClient', return_value=Client()), patch.object(
                web_search, 'request_results', side_effect=request,
            ) as search:
                with self.assertRaises(pipeline.JobCancelled):
                    await asyncio.wait_for(web_search.search_candidates(candidates, config, cancel_event), 2)
            self.assertEqual(search.await_count, 4)
            self.assertEqual(closed, [pipeline.JobCancelled])

        asyncio.run(run())

    def test_search_failure_and_unconfigured_degrade_and_fast_skips_calls(self):
        self.result['bomItems'][0]['spec'] = 'WL-PUBLIC-01'
        with patch.dict(os.environ, AI_QUOTE_SEARCH_PROVIDER='', AI_QUOTE_SEARCH_API_KEY=''):
            job = self.complete(analysisDepth='deep').json
        self.assertEqual(job['result']['evidenceSummary']['webSearch']['status'], 'unconfigured')
        with patch.dict(os.environ, AI_QUOTE_SEARCH_PROVIDER='tavily', AI_QUOTE_SEARCH_API_KEY='test',
                        AI_QUOTE_SEARCH_ENDPOINT=''), patch.object(
            web_search, 'request_results', side_effect=TimeoutError,
        ):
            job = self.complete(analysisDepth='deep').json
        self.assertEqual(job['result']['evidenceSummary']['webSearch']['status'], 'error')
        self.model.reset_mock()
        with patch.object(web_search, 'search_materials') as search, patch.object(pipeline, 'audit_and_verify') as audit:
            job = self.complete(analysisDepth='fast', criticModelKey='gemini').json
        self.assertEqual(job['result']['evidenceSummary']['webSearch']['status'], 'skipped_fast_mode')
        self.model.assert_called_once()
        search.assert_not_called()
        audit.assert_not_called()
        with patch.dict(os.environ, AI_QUOTE_GPT_API_KEY=''):
            self.assertEqual(self.submit(analysisDepth='deep', modelKey='gemini', criticModelKey='gpt').status_code, 503)

    def test_audit_cannot_change_a_prices_or_accept_unrelated_urls(self):
        rows = [{'style': 'normal', 'cutQty': 1, 'customerSupplied': False,
                 'confidence': grade, 'unitPrice': price, 'sourceType': source}
                for grade, price, source in [('A', 2, '系统物料库'), ('A', 3, '历史成品成本库'),
                                            ('C', 4, 'AI 类比估价，未联网'), ('C', 5, 'AI 类比估价，未联网')]]
        valid = 'https://www.mouser.com/valid'
        blocked = 'https://s.pinduoduo.com/product'
        snippets = {i: [web_search.SearchSnippet('', url, '', '', '', '')]
                    for i, url in enumerate([valid, valid, valid, blocked])}
        audit = pipeline.AuditReview.model_validate({**self.audit, 'marketPrices': [
            {'materialIndex': i, 'verified': True, 'unitPrice': 9, 'priceRange': '', 'sourcePlatform': '',
             'sourceUrl': url, 'unitConversionNote': '', 'rejectReason': ''}
            for i, url in enumerate([valid, valid, 'https://www.mouser.com/forged', blocked])
        ]})
        *_, verified = pipeline.apply_audit_review(rows, [], [], audit, snippets, True, '')
        self.assertEqual(verified, 0)
        self.assertEqual([row['unitPrice'] for row in rows], [2, 3, 4, 5])

    def test_catalog_model_pagination_and_bom_workbook(self):
        self.add_price('a', 'WL-REF-01', '库存线1')
        self.add_price('b', 'WL-REF-02', '库存线2', price=0)
        self.add_price('c', 'WL-REF-03', '库存线3', price=4.125)
        self.result['bomItems'][0]['spec'] = '采购料号 WL-REF-03 黑色'
        self.result['bomItems'].append({**self.result['bomItems'][0], 'spec': 'WLREF02'})
        self.result['bomItems'].append({**self.result['bomItems'][0], 'spec': 'WL-REF-030'})
        with patch.object(catalog_match, 'PAGE_SIZE', 2):
            job = self.complete(mode='bom').json
        self.assertEqual({(path, bounds) for path, bounds in self.catalog_ranges},
                         {(f'/rest/v1/{table}', bounds) for table in ('catalog_items', 'material_prices')
                          for bounds in ('0-1', '2-3')})
        result = job['result']
        self.assertEqual([item['unitPrice'] for item in result['materials']], [4.125, 0, None])
        self.assertEqual(result['materials'][0]['confidence'], 'A')
        self.assertEqual(result['materials'][0]['matchedModel'], 'WL-REF-03')
        self.assertIsNone(result['totals'])
        book = openpyxl.load_workbook(io.BytesIO(self.download(job['id']).data))
        sheet = book['成本分析与报价']
        self.assertEqual([sheet[f'G{row}'].value for row in (7, 8, 9)], [4.125, 0, None])
        self.assertEqual(sheet['H7'].data_type, 'f')

    def test_catalog_features_generic_words_and_exact_collision(self):
        self.add_price('wire-a', 'WL-SPEC-01', '四芯非屏蔽线',
                       specification=['jacketed', 22, 4, False, 'PVC', 'black', 5, 'UL2464', [], 0.3])
        self.add_price('wire-b', 'WL-SPEC-01', '四芯屏蔽线',
                       specification=['jacketed', 22, 4, True, 'PVC', 'black', 5, 'UL2464', [], 0.3])
        self.add_price('mold-a', '', '甲厂家弯模', kind='outer-mold', spec={'outerForm': 'bent'})
        self.add_price('mold-b', '', '乙厂家直头模', kind='outer-mold', spec={'outerForm': 'straight'})
        self.add_price('connector', 'ABC-456', '唯一接头', kind='connector')
        source = self.result['bomItems'][0]
        self.result['bomItems'] = [{**source, 'spec': spec, 'unit': unit, 'unitPrice': None}
                                  for spec, unit in (
                                      ('4C UL2464 非屏蔽 PVC 22AWG 0.3mm2', 'M'),
                                      ('4 芯 UL2464 非屏蔽 WL-SPEC-01', 'M'),
                                      ('线材 PVC UL2464', 'M'), ('ABC-456', 'M'),
                                      ('外模直头', 'PCS'), ('唯 一接头', 'SET'),
                                      ('ABC-456', 'G'),
                                  )]
        rows = self.complete().json['result']['materials']
        self.assertEqual([row['confidence'] for row in rows], ['B', 'C', 'C', 'C', 'B', 'B', 'C'])
        self.assertEqual(rows[0]['matchedName'], '四芯非屏蔽线')
        self.assertEqual(rows[4]['matchedName'], '乙厂家直头模')
        self.assertEqual(rows[5]['matchedName'], '唯一接头')
        self.add_price('connector', 'ABC-456', '唯一接头另一规格', kind='connector', specification=['right'])
        self.result['bomItems'] = [{**source, 'spec': '唯一接头 ABC-456', 'unit': 'PCS', 'unitPrice': None}]
        self.assertIsNone(self.complete().json['result']['materials'][0]['unitPrice'])

    def test_catalog_failure_falls_back_to_model_or_procurement(self):
        self.catalog_unavailable = True
        with self.assertLogs(catalog_match.logger, 'WARNING') as log:
            estimated = self.complete().json['result']['materials'][0]
            unpriced = self.complete(mode='bom').json['result']['materials'][0]
        self.assertEqual(estimated['sourceType'], 'AI 类比估价，未联网')
        self.assertEqual(estimated['unitPrice'], 2)
        self.assertEqual((unpriced['sourceType'], unpriced['unitPrice']), ('待采购询价', None))
        self.assertTrue(all('HTTPStatusError' in entry for entry in log.output))

    def test_revision_unlocks_bom_after_prices_and_questions_and_keeps_original_drawing(self):
        self.result['lengthMm'] = 20100
        self.result['laborItems'] = self.result['laborItems'][:1]
        job = self.complete(mode='bom').json
        job_id = job['id']
        pages = self.store.pages / job_id
        self.assertTrue((pages / 'page-0.png').is_file())
        payload = self.draft(job, quantity=25)
        self.assertEqual(self.post_json(payload, token='other', jobId=job_id, action='revise').status_code, 404)
        self.assertEqual(self.post_json({**payload, 'quantity': '25'}, jobId=job_id, action='revise').status_code, 400)
        payload['materials'][0]['unitPrice'] = 1.35
        first = self.post_json(payload, jobId=job_id, action='revise').json
        self.assertEqual(first['result']['materials'][0]['sourceType'], '人工修订')
        self.assertIsNone(first['result']['totals'])
        self.assertEqual(self.post_json(payload, jobId=job_id, action='revise').status_code, 409)
        second_draft = self.draft(first, questions=[], title='修订版')
        second_draft['materials'].append({**second_draft['materials'][0], 'spec': '新物料', 'unitPrice': 0.55})
        del second_draft['materials'][-1]['originalIndex']
        second_draft['materials'].pop(0)
        second_draft['labor'] = [{'name': '现场复核', 'points': 3, 'rate': 0.42, 'unit': '组', 'desc': '=1+1'}]
        second = self.post_json(second_draft, jobId=job_id, action='revise').json
        self.assertEqual(second['revisionCount'], 2)
        self.assertEqual(second['mode'], 'bom')
        self.assertEqual(second['title'], '修订版')
        self.assertEqual(second['quantity'], 25)
        self.assertIsNotNone(second['result']['totals'])
        self.assertEqual(second['result']['labor'][0]['source'], '人工修订')
        self.assertEqual(self.settings_reads, 1)
        workbook = self.download(job_id)
        self.assertIn('-25', workbook.headers['Content-Disposition'])
        book = openpyxl.load_workbook(io.BytesIO(workbook.data))
        self.assertEqual(len(book['原始图纸']._images), 1)
        self.assertEqual(book['成本分析与报价']['G7'].value, 0.55)
        self.assertEqual(book['成本分析与报价']['H7'].data_type, 'f')
        self.assertEqual(self.request(method='DELETE', jobId=job_id).status_code, 200)
        self.assertFalse(pages.exists())

    def test_revision_uses_current_rate_on_rename_and_keeps_explicit_units(self):
        job = self.complete().json
        request = self.draft(job)
        row = request['labor'][0]
        row['unit'] = '组'
        first = self.post_json(request, jobId=job['id'], action='revise').json
        second = self.post_json(self.draft(first), jobId=job['id'], action='revise').json
        self.assertEqual(second['result']['labor'][0]['unit'], '组')
        renamed = self.draft(second)
        renamed['labor'][0]['name'] = '裁线特殊'
        third = self.post_json(renamed, jobId=job['id'], action='revise').json
        self.assertEqual(third['result']['labor'][0]['source'], '待人工核价')
        self.assertIsNone(third['result']['totals'])
        known = self.draft(third)
        known['labor'][0]['name'] = '电测'
        fourth = self.post_json(known, jobId=job['id'], action='revise').json
        self.assertEqual(fourth['result']['labor'][0]['rate'], 0.20)
        self.assertEqual(fourth['result']['labor'][0]['unit'], '条')
        self.assertIsNotNone(fourth['result']['totals'])

    def test_failed_transition_after_moving_pages_cleans_originals(self):
        transition = self.store.transition

        def intercept(row, current, assignments, values=()):
            if "status = 'completed'" in assignments:
                self.assertTrue((self.store.pages / row['id'] / 'page-0.png').exists())
                raise OSError('test failure')
            return transition(row, current, assignments, values)

        with patch.object(self.store, 'transition', side_effect=intercept):
            with self.assertLogs('server.ai_quote.jobs', 'ERROR'):
                job = self.complete().json
        self.assertEqual(job['status'], 'failed')
        self.assertEqual(self.post_json({}, jobId=job['id'], action='revise').status_code, 409)
        self.assertEqual(list(self.store.pages.iterdir()), [])
        self.assertEqual(list(self.store.workbooks.iterdir()), [])

    def test_extended_rates_write_affects_task_and_reset_restores_baseline(self):
        response = self.request(resource='extended-rates')
        self.assertEqual(response.json['baselineCount'], 20)
        self.assertEqual(len(response.json['rates']), 20)
        self.assertEqual(len(response.json['standardProcessNames']), 11)
        entry = {'name': '压接端子', 'unit': '组', 'rate': 0.125001, 'note': '现场'}
        added = {**entry, 'name': '手工定位', 'rate': 0}
        for invalid in ([entry, entry], [{**entry, 'name': ' 电测 '}], [{**entry, 'rate': 0.0000003}],
                        [{**entry, 'rate': True}], [{**entry, 'rate': -1}]):
            self.assertEqual(self.post_json({'rates': invalid}, action='save-extended-rates').status_code, 400)
        saved = self.post_json({'rates': [entry, added]}, action='save-extended-rates')
        self.assertEqual(len(saved.json['rates']), 2)
        self.assertTrue(all(row['isCustom'] for row in saved.json['rates']))
        self.result['laborItems'] = [{'name': '压接端子', 'points': 2, 'desc': '压接'}]
        job = self.complete().json
        labor = job['result']['labor'][0]
        self.assertEqual((labor['rate'], labor['unit'], labor['source'], labor['confidence']),
                         (0.125001, '组', '扩展工价库', 'B'))
        prompt = self.model.call_args.kwargs['json']['instructions']
        self.assertIn('手工定位', prompt)
        self.assertNotIn('压管型端子', prompt)
        self.assertEqual(self.post_json({'rates': []}, action='save-extended-rates').json['rates'], [])
        with TemporaryDirectory() as folder:
            empty_store = JobStore(folder)
            empty_store.save_extended_rates('test', {'rates': []})
            empty_store.close()
            reopened = JobStore(folder)
            self.addCleanup(reopened.close)
            self.assertEqual(reopened.extended_rates(), {})
            reopened.close()
        restored = self.post_json(action='reset-extended-rates').json['rates']
        self.assertEqual(len(restored), 20)
        self.assertFalse(any(row['isCustom'] for row in restored))

    def test_legacy_job_can_revise_using_current_settings_and_no_retained_pages(self):
        job = self.complete().json
        pages = self.store.pages / job['id']
        for page in pages.iterdir():
            page.unlink()
        pages.rmdir()
        with self.store.connection() as connection:
            connection.execute('UPDATE ai_quote_jobs SET settings_json = NULL, meta_json = NULL WHERE id = ?', (job['id'],))
        payload = self.draft(job)
        revised = self.post_json(payload, jobId=job['id'], action='revise')
        self.assertEqual(revised.status_code, 200)
        self.assertEqual(self.settings_reads, 2)
        book = openpyxl.load_workbook(io.BytesIO(self.download(job['id']).data))
        self.assertNotIn('原始图纸', book.sheetnames)

    def test_image_only_uses_system_rates_and_rounds_unit_first(self):
        result = self.complete()
        self.assertEqual(result.status_code, 200, result.json.get('error'))
        self.assertEqual(result.json['result']['totals'], {'unitPrice': '2.72', 'totalPrice': '272.00'})
        self.assertEqual(result.json['result']['labor'][0]['rate'], 0.12)
        self.assertEqual(result.json['result']['materials'][0]['confidence'], 'C')
        book = openpyxl.load_workbook(io.BytesIO(self.download(result.json['id']).data))
        self.assertEqual(len(book['原始图纸']._images), 1)
        text = [cell.value for row in book.worksheets[0] for cell in row]
        self.assertIn("'=1+1", text)
        self.assertIn("'=1+2", text)
        self.assertNotIn('=1+1', text)
        formulas = [cell.value for row in book.worksheets[1] for cell in row if cell.data_type == 'f']
        self.assertTrue(any(value.startswith('=ROUND(') for value in formulas))
        self.assertFalse(any(value.startswith('= ') for value in formulas))

    def test_admin_pdf_and_notes_keep_conflicts_in_workbook(self):
        self.role = 'admin'
        self.result['questions'] = ['图纸和备注长度不一致']
        result = self.complete(drawings=[pdf(2), image()], notes='改 800 mm')
        self.assertEqual(result.status_code, 200, result.json.get('error'))
        body = self.model.call_args.kwargs['json']
        self.assertEqual(body['model'], 'gpt-test')
        self.assertFalse(body['store'])
        content = body['input'][0]['content']
        self.assertIn('改 800 mm', content[0]['text'])
        self.assertEqual(len(content), 4)
        self.assertIsNone(result.json['result']['totals'])
        book = openpyxl.load_workbook(io.BytesIO(self.download(result.json['id']).data))
        self.assertEqual(len(book['原始图纸']._images), 3)
        self.assertIn('补充要求：改 800 mm', [cell.value for row in book.worksheets[0] for cell in row])
        self.assertEqual(sum(cell.value == '待核价' for row in book.worksheets[1] for cell in row), 4)

    def test_alternating_models_share_pricing_and_label_each_workbook(self):
        for mode in ('estimate', 'bom'):
            for key, name in [('gemini', 'Gemini'), ('gpt', 'GPT')]:
                with self.subTest(key=key, mode=mode):
                    self.model.reset_mock()
                    result = self.complete(modelKey=key, mode=mode, drawings=[pdf(2)], notes='核对两页')
                    self.assertEqual(result.status_code, 200, result.json.get('error'))
                    self.model.assert_called_once()
                    label = f'{name} ({key}-test)'
                    self.assertEqual(result.json['result']['model'], label)
                    self.assertEqual(result.json['reasoningEffort'], 'high')
                    book = openpyxl.load_workbook(io.BytesIO(self.download(result.json['id']).data))
                    sheet_values = [cell.value for row in book.worksheets[0] for cell in row]
                    self.assertIn(label, sheet_values)
                    self.assertIn('high', sheet_values)
                    self.assertEqual(len(book['原始图纸']._images), 2)
                    self.assertEqual(result.json['result']['labor'][0]['rate'], 0.12)
                    self.assertEqual(result.json['result']['totals'], {'unitPrice': '2.72', 'totalPrice': '272.00'}
                                     if mode == 'estimate' else None)
                    self.assertEqual(result.json['result']['materials'][0]['unitPrice'], 2 if mode == 'estimate' else None)
                    request = self.model.call_args.kwargs
                    headers = httpx.Headers(request['headers'])
                    self.assertEqual(headers['authorization'], f'Bearer mock-{key}')
                    body = request['json']
                    self.assertEqual(body['model'], f'{key}-test')
                    self.assertIs(body.get('stream'), True)
                    self.assertEqual(request['timeout'], pipeline.MODEL_TIMEOUT.as_dict())
                    self.assertFalse(self.async_client.call_args.kwargs['follow_redirects'])
                    self.assertNotIn('laborRates', json.dumps(body))
                    if key == 'gemini':
                        self.assertIn('anthropic-version', headers)
                        self.assertIsInstance(body['system'], list)
                        self.assertEqual(body['system'][0]['type'], 'text')
                        self.assertEqual(body['system'][0]['cache_control'], {'type': 'ephemeral'})
                        self.assertIn('bomItems', body['system'][0]['text'])
                        self.assertEqual(body['thinking'], {'type': 'adaptive'})
                        self.assertEqual(body['output_config'], {'effort': 'high'})
                        self.assertEqual(body['max_tokens'], 24000)
                        content = body['messages'][0]['content']
                        self.assertIn('核对两页', content[0]['text'])
                        self.assertEqual(len(content), 3)
                        for block in content[1:]:
                            self.assertEqual(block['type'], 'image')
                            self.assertEqual(block['source']['media_type'], 'image/png')
                            self.assertTrue(base64.b64decode(block['source']['data']).startswith(b'\x89PNG'))
                    else:
                        self.assertEqual(body['prompt_cache_key'], 'ai-quote:harness:v1')
                        self.assertEqual(body['reasoning'], {'effort': 'high'})
                        self.assertEqual(body['max_output_tokens'], 24000)
                        self.assertTrue(body['text']['format']['strict'])
                        self.assertEqual(len(body['input'][0]['content']), 3)

    def test_reasoning_effort_options_and_validation(self):
        for key in ('gemini', 'gpt'):
            for effort in ('none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'):
                with self.subTest(key=key, effort=effort):
                    self.model.reset_mock()
                    result = self.complete(modelKey=key, reasoningEffort=effort)
                    self.assertEqual(result.status_code, 200, result.json.get('error'))
                    self.assertEqual(result.json['reasoningEffort'], effort)
                    body = self.model.call_args.kwargs['json']
                    if key == 'gemini':
                        self.assertEqual(body['thinking'], {'type': 'adaptive'})
                        self.assertEqual(body['output_config'], {'effort': effort})
                    else:
                        self.assertEqual(body['reasoning'], {'effort': effort})
                    book = openpyxl.load_workbook(io.BytesIO(self.download(result.json['id']).data))
                    self.assertIn(effort, [cell.value for row in book.worksheets[0] for cell in row])
        self.model.reset_mock()
        for invalid in ('ultra', ['low', 'high'], (io.BytesIO(b'x'), 'effort.txt')):
            with self.subTest(invalid=invalid):
                self.assertEqual(self.complete(reasoningEffort=invalid).status_code, 400)
        self.model.assert_not_called()

    def test_only_selected_channel_is_required(self):
        with patch.dict(os.environ, AI_QUOTE_GPT_API_KEY='', AI_QUOTE_GEMINI_AUTH='x-api-key'):
            self.assertEqual(self.complete().status_code, 503)
            self.model.assert_not_called()
            self.assertEqual(self.complete(modelKey='gemini').status_code, 200)
            headers = httpx.Headers(self.model.call_args.kwargs['headers'])
            self.assertEqual(headers['x-api-key'], 'mock-gemini')
            self.assertNotIn('authorization', headers)
        with patch.dict(os.environ, AI_QUOTE_GEMINI_ENDPOINT='http://example.invalid'):
            self.assertEqual(self.complete(modelKey='gemini').status_code, 503)
            self.assertEqual(self.complete().status_code, 200)
        self.assertEqual(self.model.call_count, 2)

    def test_invalid_selection_does_not_call_model(self):
        for key in (None, '', 'unknown', ['gpt', 'gemini'], ['gpt', 'gpt']):
            with self.subTest(key=key):
                self.assertEqual(self.complete(modelKey=key).status_code, 400)
        self.model.assert_not_called()

    def test_connect_retry_limits_and_independent_delays(self):
        self.assertEqual(pipeline.MODEL_TIMEOUT.as_dict(),
                         dict(connect=8.0, read=180.0, write=60.0, pool=30.0))
        channel = pipeline.load_channel('gpt')
        args = (channel, 'high', 'i', 't', [], {}, 'harness')
        for faults, delays, recover in (
                (['connect'] * 2, [1.75, 3.25], True),
                (['connect'] * 4, [1.75, 3.25, 6.25], False),
                (['connect', 'connect', 'read', 'read'], [1.75, 3.25, 1.5], False),
                (['connect', 'connect', 429], [1.75, 3.25, 1.75], True),
                ([503, 'connect', 'connect', 'connect'], [1.5, 1.75, 3.25, 6.25], True)):
            with (self.subTest(faults=faults), self.assertLogs(pipeline.logger, 'WARNING'),
                  patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 1.5),
                  patch.object(pipeline.random, 'uniform', return_value=.25),
                  patch.object(pipeline.time, 'sleep') as sleep):
                self.model.reset_mock()
                responses = [httpx.ConnectTimeout('') if x == 'connect' else
                             httpx.ReadTimeout('') if x == 'read' else httpx.Response(x) for x in faults]
                self.model.side_effect = [*responses, sse(self.model_events('gpt'))]
                if recover:
                    self.assertEqual(json.loads(pipeline.call_model_json(*args)), self.result)
                else:
                    with self.assertRaises(pipeline.QuoteError) as failure:
                        pipeline.call_model_json(*args)
                    self.assertEqual(failure.exception.status, 504)
                self.assertEqual(self.model.call_count, len(delays) + 1)
                self.assertEqual([call.args[0] for call in sleep.call_args_list], delays)

    def test_connect_backoff_and_stagger_cancel_without_permit(self):
        permit = BoundedSemaphore(1)
        signal, waiting = Event(), Event()
        cancel = Mock(wraps=signal)

        def wait(delay):
            waiting.set()
            return signal.wait(5)

        cancel.wait.side_effect = wait
        self.model.side_effect = [httpx.ConnectTimeout('')]
        self.store.project_concurrency = 4
        rows = [dict(id=str(i), status='queued') for i in range(2)]
        with (patch.object(pipeline, 'UPSTREAM', permit), self.assertLogs(pipeline.logger, 'WARNING'),
              patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 60),
              ThreadPoolExecutor(2) as pool):
            future = pool.submit(pipeline.call_model_json, pipeline.load_channel('gpt'), 'high',
                                 'i', 't', [], {}, 'harness', cancel_event=cancel)
            for phase in ('backoff', 'stagger'):
                if phase == 'stagger':
                    waiting.clear()
                    signal.clear()
                    worker = Mock()
                    results = self.store.map_queued(pool, rows, worker, cancel)
                    next(results)
                try:
                    self.assertTrue(waiting.wait(2))
                    self.assertTrue(permit.acquire(blocking=False))
                    permit.release()
                finally:
                    signal.set()
                with self.assertRaises(pipeline.JobCancelled):
                    future.result(timeout=2) if phase == 'backoff' else next(results)
            worker.assert_called_once_with(rows[0])
            self.model.assert_called_once()

    def test_stagger_only_first_queued_batch(self):
        rows = [dict(id=str(i), status='queued') for i in range(6)]
        rows[1]['status'] = 'completed'
        self.store.project_concurrency = 4
        cancel = Mock(wraps=Event())
        cancel.wait.return_value = False
        with ThreadPoolExecutor(4) as pool:
            result = list(self.store.map_queued(pool, rows, lambda row: row['id'], cancel))
            self.assertEqual(result, ['0', '2', '3', '4', '5'])
            self.assertEqual(sorted(round(c.args[0], 2) for c in cancel.wait.call_args_list), [.35, .7, 1.05])
            cancel.wait.reset_mock()
            list(self.store.map_queued(pool, rows[:1], lambda row: row, cancel))
            self.store.project_concurrency = 1
            list(self.store.map_queued(pool, rows, lambda row: row, cancel))
            cancel.wait.assert_not_called()

    def test_transient_network_failures_retry_and_invalid_payload_does_not(self):
        for key in ('gemini', 'gpt'):
            for failures, message in [
                ([httpx.ReadTimeout('private detail')] * 2, pipeline.MODEL_TIMEOUT_MESSAGE),
                ([httpx.ConnectError('private detail')] * 2, '暂时无法连接模型服务，请稍后重新提交。'),
                ([httpx.Response(200, text='private detail')], pipeline.MODEL_INCOMPLETE_MESSAGE),
            ]:
                with self.subTest(key=key, message=message), self.assertLogs(pipeline.logger, 'WARNING') as logs:
                    self.model.reset_mock()
                    self.model.side_effect = failures
                    result = self.complete(modelKey=key)
                    self.assertEqual(result.json['status'], 'failed')
                    self.assertEqual(result.json['failedStage'], 'analyzing')
                    self.assertEqual(message, result.json['error'])
                    self.assertNotIn('private detail', result.json['error'])
                    self.assertNotIn('private detail', '\n'.join(logs.output))
                    self.assertNotIn('workbook', result.json)
                    self.assertEqual(self.model.call_count, len(failures))

    def test_truncated_response_is_rejected_even_if_json_is_valid(self):
        for key in ('gemini', 'gpt'):
            with self.subTest(key=key):
                body = self.model_result(key)
                if key == 'gemini':
                    body['stop_reason'] = 'max_tokens'
                else:
                    body['status'] = 'incomplete'
                self.model.reset_mock()
                self.model.side_effect = [httpx.Response(200, json=body)]
                result = self.complete(modelKey=key)
                self.assertEqual(result.json['status'], 'failed')
                self.assertEqual(result.json['error'], pipeline.MODEL_TRUNCATED_MESSAGE)
                self.assertNotIn('workbook', result.json)
                self.model.assert_called_once()

    def test_conflicting_error_or_missing_message_identity_blocks_quote(self):
        for key, field in [('gemini', 'error'), ('gpt', 'error'), ('gemini', 'role'), ('gemini', 'type')]:
            with self.subTest(key=key, field=field):
                body = self.model_result(key)
                if field == 'error':
                    body['error'] = {'message': 'private detail'}
                else:
                    del body[field]
                self.model.reset_mock()
                self.model.side_effect = [httpx.Response(200, json=body)]
                result = self.complete(modelKey=key)
                self.assertEqual(result.json['status'], 'failed')
                self.assertNotIn('workbook', result.json)
                self.assertNotIn('private detail', result.json['error'])
                self.model.assert_called_once()

    def extract_model(self, key, *responses):
        self.model.reset_mock()
        self.model.side_effect = responses
        try:
            return pipeline.extract([], '', 1, True, pipeline.load_channel(key))
        finally:
            self.assertEqual(self.model.call_count, len(responses))
            self.assertTrue(all(response.is_closed for response in responses))

    def test_gemini_framing_preserves_multiline_events_and_fenced_text_at_eof(self):
        events = self.model_events('gemini')
        events[2]['delta']['text'] = '```json\n' + events[2]['delta']['text']
        events[3]['delta']['text'] += '\n```'
        lines = ['\ufeff: heartbeat', 'id: 1', 'retry: 1000', '', 'data: [DONE]', '']
        for event in events[:-1]:
            lines.extend((f"event: {event['type']}", *('data: ' + line for line in json.dumps(event, indent=2).splitlines()), ''))
        lines.append('data:' + json.dumps(events[-1]))
        response = httpx.Response(200, headers={'content-type': 'text/event-stream; charset=utf-8'},
                                  text='\r\n'.join(lines))
        self.assertEqual(self.extract_model('gemini', response).model_dump(), self.result)

    def test_gpt_completed_event_is_dispatched_at_eof(self):
        events = self.model_events('gpt')
        lines = ['data: ' + json.dumps(event) + '\n\n' for event in events[:-1]]
        lines.extend('data: ' + line + '\n' for line in json.dumps(events[-1], indent=2).splitlines())
        response = httpx.Response(200, headers={'content-type': 'text/event-stream'}, text=''.join(lines).rstrip('\n'))
        self.assertEqual(self.extract_model('gpt', response).model_dump(), self.result)

    def test_json_fence_and_surrounding_prose(self):
        candidate = json.dumps({'outer': {'text': '文字中有 }、{、\\" 和反斜杠 \\'}})
        for output in (
            f'```\n{candidate}\n```',
            f'提取结果如下\n```json\r\n{candidate}\r\n```\n请复核',
            f'提取结果 {{无效示例}}：{candidate}。请复核',
        ):
            with self.subTest(output=output):
                self.assertEqual(pipeline.strip_json_fence(output), candidate)
        incomplete = '提取结果：{"outer": {"text": "未完成"}'
        self.assertEqual(pipeline.strip_json_fence(incomplete), incomplete)

    def test_json_fallback_for_both_channels(self):
        for key in ('gemini', 'gpt'):
            with self.subTest(key=key):
                result = self.extract_model(key, httpx.Response(200, json=self.model_result(key)))
                self.assertEqual(result.model_dump(), self.result)

    def test_http_status_classification_and_safe_logging(self):
        cases = [
            (408, 504, pipeline.MODEL_TIMEOUT_MESSAGE),
            (504, 504, pipeline.MODEL_TIMEOUT_MESSAGE),
            (524, 504, pipeline.MODEL_TIMEOUT_MESSAGE),
            (429, 429, pipeline.MODEL_RATE_LIMIT_MESSAGE),
            (502, 502, pipeline.MODEL_UPSTREAM_ERROR_MESSAGE),
            (503, 502, pipeline.MODEL_UPSTREAM_ERROR_MESSAGE),
            (401, 502, '分析服务当前不可用'),
            (403, 502, '分析服务当前不可用'),
            (500, 502, pipeline.MODEL_UPSTREAM_ERROR_MESSAGE),
            (302, 502, '分析服务请求失败'),
            (400, 502, '分析服务请求失败'),
        ]
        for upstream, status, message in cases:
            with self.subTest(upstream=upstream), self.assertLogs(pipeline.logger, 'WARNING') as logs:
                attempts = 2 if upstream in (408, 429, 502, 503, 504, 524) else 1
                responses = [httpx.Response(upstream, json={'error': {
                    'type': 'upstream_error', 'message': 'private detail mock-gpt'}}) for _ in range(attempts)]
                with self.assertRaises(pipeline.QuoteError) as caught:
                    self.extract_model('gpt', *responses)
                self.assertEqual(caught.exception.status, status)
                self.assertIn(message, str(caught.exception))
                self.assertNotIn('private detail', str(caught.exception))
                self.assertEqual(len(logs.output), attempts)
                for entry in logs.output:
                    self.assertIn(f'status={upstream} error_type=upstream_error', entry)
                    self.assertNotIn('private detail', entry)
                    self.assertNotIn('mock-gpt', entry)

    def test_http_error_prefix_is_bounded(self):
        def chunks():
            yield b'{"type": "private_identifier", "message": "' + b'x' * pipeline.MAX_ERROR_BODY_BYTES
            self.fail('the rest of the HTTP error body was read')

        response = httpx.Response(500, stream=ChunkStream(chunks()))
        with self.assertLogs(pipeline.logger, 'WARNING') as logs, self.assertRaises(pipeline.QuoteError) as caught:
            self.extract_model('gpt', response)
        self.assertEqual(caught.exception.status, 502)
        self.assertIn('error_type=unknown', logs.output[0])
        self.assertNotIn('private_identifier', logs.output[0])

    def test_sse_errors_use_nested_or_top_level_codes(self):
        cases = [
            ('gemini', {'type': 'error', 'error': {'type': 'overloaded_error'}}, 502,
             pipeline.MODEL_UPSTREAM_ERROR_MESSAGE, 'overloaded_error'),
            ('gemini', {'type': 'error', 'error': {'type': 'request_timeout'}}, 504,
             pipeline.MODEL_TIMEOUT_MESSAGE, 'request_timeout'),
            ('gpt', {'type': 'response.failed', 'response': {'error': {
                'type': 'server_error', 'code': 'request_timeout'}}}, 504,
             pipeline.MODEL_TIMEOUT_MESSAGE, 'request_timeout'),
            ('gpt', {'type': 'error', 'code': 'rate_limit_exceeded'}, 429,
             pipeline.MODEL_RATE_LIMIT_MESSAGE, 'rate_limit_exceeded'),
            ('gpt', {'type': 'response.failed', 'response': {'error': {'code': 'rate_limit_exceeded'}}}, 429,
             pipeline.MODEL_RATE_LIMIT_MESSAGE, 'rate_limit_exceeded'),
        ]
        for key, event, status, message, identifier in cases:
            with self.subTest(event=event), self.assertLogs(pipeline.logger, 'WARNING') as logs:
                response = sse([{**event, 'message': 'private detail'}])
                with self.assertRaises(pipeline.QuoteError) as caught:
                    self.extract_model(key, response)
                self.assertEqual(caught.exception.status, status)
                self.assertEqual(str(caught.exception), message)
                self.assertEqual(len(logs.output), 1)
                self.assertIn(f'status=200 error_type={identifier}', logs.output[0])
                self.assertNotIn('private detail', logs.output[0])

    def test_configured_keys_in_error_identifiers_are_redacted(self):
        responses = [
            httpx.Response(401, json={'type': 'error.mock-gpt.detail'}),
            httpx.Response(500, json={'code': 'error.mock-gemini.detail'}),
            sse([{'type': 'response.failed', 'response': {'error': {'code': 'timeout.mock-gpt'}}}]),
            sse([{'type': 'error', 'code': 'rate_limit.mock-gemini'}]),
        ]
        for response, status in zip(responses, (502, 502, 504, 429), strict=True):
            with self.subTest(status=status), self.assertLogs(pipeline.logger, 'WARNING') as logs:
                with self.assertRaises(pipeline.QuoteError) as caught:
                    self.extract_model('gpt', response)
                self.assertEqual(caught.exception.status, status)
                self.assertIn('error_type=unknown', logs.output[0])
                for key in ('mock-gpt', 'mock-gemini'):
                    self.assertNotIn(key, logs.output[0])
                    self.assertNotIn(key, str(caught.exception))

    def test_invalid_sse_results_are_rejected(self):
        gemini = self.model_events('gemini')
        gpt = self.model_events('gpt')
        cases = [
            ('gemini', sse([*gemini[:-2], {'type': 'message_delta', 'delta': {'stop_reason': 'max_tokens'}},
                            gemini[-1]]), pipeline.MODEL_TRUNCATED_MESSAGE),
            ('gemini', sse([{'type': 'message_start', 'message': {'type': 'message'}}, *gemini[1:]]),
             pipeline.MODEL_INCOMPLETE_MESSAGE),
            ('gemini', sse([*gemini[:-2], {'type': 'message_delta', 'delta': {'stop_reason': 'stop_sequence'}},
                            gemini[-1]]), pipeline.MODEL_INCOMPLETE_MESSAGE),
            ('gpt', sse([*gpt[:-1], {'type': 'response.incomplete'}]), pipeline.MODEL_TRUNCATED_MESSAGE),
            ('gpt', httpx.Response(200, headers={'content-type': 'text/event-stream'}, text='data: private detail'),
             pipeline.MODEL_INCOMPLETE_MESSAGE),
        ]
        for key, response, message in cases:
            with self.subTest(key=key), self.assertRaises(pipeline.QuoteError) as caught:
                self.extract_model(key, response)
            self.assertEqual(caught.exception.status, 502)
            self.assertEqual(str(caught.exception), message)
            self.assertNotIn('private detail', str(caught.exception))

    def test_interrupted_stream_retries_once_and_logs_only_safe_metadata(self):
        for key in ('gpt', 'gemini'):
            events = self.model_events(key)
            partial = [*events[:-1], {'type': 'ignored', 'text': 'private prompt mock-gpt'}]
            for recovered in (True, False):
                with self.subTest(key=key, recovered=recovered), self.assertLogs(pipeline.logger, 'WARNING') as logs:
                    responses = (sse(partial), sse(events if recovered else partial))
                    if recovered:
                        self.assertEqual(self.extract_model(key, *responses).model_dump(), self.result)
                    else:
                        with self.assertRaises(pipeline.QuoteError) as caught:
                            self.extract_model(key, *responses)
                        self.assertEqual(str(caught.exception), pipeline.MODEL_STREAM_INTERRUPTED_MESSAGE)
                    self.assertEqual(len(logs.output), 1 if recovered else 2)
                    for entry in logs.output:
                        self.assertIn('status=200 error_type=stream_truncated', entry)
                        self.assertNotIn('private prompt', entry)
                        self.assertNotIn('mock-gpt', entry)

    def test_critic_failure_preserves_initial_quote_and_marks_workbook(self):
        self.model.side_effect = [
            sse(self.model_events('gpt')),
            httpx.Response(401, json={'error': {'message': 'private upstream detail'}}),
        ]
        with self.assertLogs('server.ai_quote.jobs', 'WARNING') as logs:
            job = self.complete(analysisDepth='deep').json
        self.assertEqual(job['status'], 'completed')
        self.assertIsNone(job['failedStage'])
        self.assertEqual(self.model.call_count, 2)
        result = job['result']
        self.assertEqual(result['materials'][0]['spec'], self.result['bomItems'][0]['spec'])
        self.assertEqual(result['labor'][0]['name'], self.result['laborItems'][0]['name'])
        audit = result['evidenceSummary']['audit']
        self.assertEqual(audit['status'], 'failed')
        self.assertEqual(audit['summary'], '分析服务当前不可用，请联系管理员处理。')
        self.assertIsNone(audit['overallVerdict'])
        self.assertIn('critic audit degraded (status=502)', logs.output[0])
        download = self.download(job['id'])
        self.assertEqual(download.status_code, 200)
        with io.BytesIO(download.data) as contents:
            workbook = openpyxl.load_workbook(contents, read_only=True)
            try:
                values = [cell for sheet in workbook for row in sheet.values for cell in row]
                self.assertIn('反方复核未完成（已保留初版结果）', values)
            finally:
                workbook.close()

    def test_gemini_stream_text_limit_applies_across_fragments(self):
        with patch.object(pipeline, 'MAX_STREAM_TEXT_CHARS', len(json.dumps(self.result)) - 1):
            with self.assertRaises(pipeline.QuoteError) as caught:
                self.extract_model('gemini', sse(self.model_events('gemini')))
        self.assertEqual(caught.exception.status, 502)
        self.assertIn('模型未返回完整结果', str(caught.exception))

    def test_wall_clock_deadline_during_reads(self):
        for status, content_type, content in [
            (200, 'text/event-stream', b': heartbeat\n\n'),
            (200, 'text/event-stream', b''),
            (200, 'application/json', json.dumps(self.model_result('gpt')).encode()),
            (524, 'application/json', b'{"type":"upstream_error"}'),
        ]:
            with self.subTest(status=status, content_type=content_type, content=bool(content)):
                with patch.object(pipeline, 'time') as clock:
                    clock.monotonic.return_value = 0

                    def chunks():
                        clock.monotonic.return_value = pipeline.MODEL_TOTAL_TIMEOUT_SECONDS + 1
                        if content:
                            yield content

                    response = httpx.Response(status, headers={'content-type': content_type},
                                              stream=ChunkStream(chunks()))
                    with self.assertRaises(pipeline.QuoteError) as caught:
                        self.extract_model('gpt', response)
                self.assertEqual(caught.exception.status, 504)
                self.assertEqual(str(caught.exception), pipeline.MODEL_TIMEOUT_MESSAGE)

    def test_inconsistent_usage_rejected_for_both_models(self):
        self.result['bomItems'][0]['cutQty'] = 0.2
        for key in ('gemini', 'gpt'):
            self.assertEqual(self.complete(modelKey=key).json['status'], 'failed')

    def test_bom_only(self):
        result = self.complete(mode='bom')
        self.assertIsNone(result.json['result']['materials'][0]['unitPrice'])
        self.assertIsNone(result.json['result']['totals'])

    def test_missing_prices(self):
        self.result['bomItems'][0]['unitPrice'] = None
        result = self.complete()
        self.assertIsNone(result.json['result']['totals'])

    def test_long_wire(self):
        self.result['lengthMm'] = 20000
        within_limit = self.complete()
        self.assertFalse(any('20 米' in q for q in within_limit.json['result']['questions']))
        self.result['lengthMm'] = 20100
        result = self.complete()
        self.assertIsNone(result.json['result']['totals'])
        self.assertIn('20 米', result.json['result']['questions'][0])

    def test_model_cannot_set_local_file_paths(self):
        self.result['sources'] = [{'path': 'not-allowed'}]
        self.assertEqual(self.complete().json['status'], 'failed')

    def test_anonymous_and_sales_denied(self):
        self.assertEqual(self.client.post('/api/ai-quote').status_code, 401)
        self.role = 'sales'
        self.assertEqual(self.complete().status_code, 403)
        self.model.assert_not_called()

    def test_rejects_too_many_pages(self):
        self.assertEqual(self.complete(drawings=[pdf(7)]).status_code, 422)
        self.model.assert_not_called()

    def test_rejects_invalid_files(self):
        self.assertEqual(self.complete(drawings=[(io.BytesIO(b'bad'), 'bad.png')]).status_code, 422)
        self.model.assert_not_called()

    def test_rejects_encrypted_pdf_without_creating_history(self):
        with fitz.open() as doc:
            doc.new_page()
            encrypted = doc.tobytes(encryption=fitz.PDF_ENCRYPT_AES_256, user_pw='example')
        response = self.submit(drawings=[(io.BytesIO(encrypted), '加密.pdf')])
        self.assertEqual(response.status_code, 422)
        self.assertEqual(self.request().json, {'jobs': []})
        self.assertEqual(list(self.store.pending.iterdir()), [])
        self.model.assert_not_called()

    def test_requires_drawing(self):
        self.assertEqual(self.complete(drawings=[], notes='仅文字').status_code, 400)
        self.model.assert_not_called()

    def test_async_workers_overlap_and_enforce_active_quotas(self):
        entered = {key: Event() for key in ('gpt', 'gemini')}
        release = Event()
        self.store.active_limit = 2
        self.store.user_limit = 1

        def blocking(method, url, **kwargs):
            entered['gpt' if 'gpt.invalid' in url else 'gemini'].set()
            self.assertTrue(release.wait(10))
            return self.stream_respond(method, url, **kwargs)

        self.model.side_effect = blocking
        try:
            first = self.submit()
            self.assertEqual(first.status_code, 202)
            self.assertEqual(first.json['status'], 'queued')
            self.assertEqual(first.json['pageCount'], 1)
            self.assertIsNone(first.json['result'])
            self.assertTrue(entered['gpt'].wait(5))
            first_id = first.json['id']
            analyzing = self.request(jobId=first_id).json
            self.assertEqual(analyzing['stage'], 'analyzing')
            self.assertIsNotNone(analyzing['startedAt'])
            self.assertEqual(self.submit().status_code, 429)
            second = self.submit(token='other', modelKey='gemini')
            self.assertEqual(second.status_code, 202)
            self.assertTrue(entered['gemini'].wait(5))
            self.assertEqual(self.submit(token='third').status_code, 429)
            self.assertEqual(self.download(first_id).status_code, 404)
            self.assertEqual(self.request(method='DELETE', jobId=first_id).status_code, 409)
        finally:
            release.set()
        self.assertTrue(self.store.wait_for_idle())
        self.assertEqual(self.model.call_count, 2)
        self.assertEqual(self.request(jobId=first_id).json['status'], 'completed')
        self.assertEqual(self.request(token='other', jobId=second.json['id']).json['status'], 'completed')
        self.assertEqual(list(self.store.pending.iterdir()), [])

    def test_download_and_history_are_scoped_to_verified_user(self):
        job = self.complete()
        job_id = job.json['id']
        self.assertEqual(job.json['status'], 'completed')
        self.assertNotIn('workbook', job.json['result'])
        self.assertEqual(self.request().json['jobs'][0]['id'], job_id)
        self.assertNotIn('result', self.request().json['jobs'][0])
        self.assertEqual(self.request(token='other').json, {'jobs': []})
        self.assertEqual(self.request(jobId=job_id, token='other').status_code, 404)
        self.assertEqual(self.download(job_id, token='other').status_code, 404)
        self.assertEqual(self.request(method='POST', action='cancel', jobId=job_id, token='other').status_code, 404)
        self.assertEqual(self.request(method='DELETE', jobId=job_id, token='other').status_code, 404)
        self.assertEqual(self.request(token='expired').status_code, 401)
        response = self.download(job_id)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.mimetype, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
        self.assertIn("filename*=UTF-8''%E7%BA%BF", response.headers['Content-Disposition'])
        self.assertEqual(response.headers['Cache-Control'], 'private, no-store')
        self.assertEqual(self.settings_reads, 1)
        with self.store.connection() as connection:
            connection.execute("UPDATE ai_quote_jobs SET workbook_name = '../jobs.db' WHERE id = ?", (job_id,))
        self.assertEqual(self.download(job_id).status_code, 404)
        with self.store.connection() as connection:
            connection.execute("UPDATE ai_quote_jobs SET workbook_name = ? WHERE id = ?", (f'{job_id}.xlsx', job_id))
        self.assertEqual(self.request(method='DELETE').status_code, 400)
        self.assertEqual(self.request(method='DELETE', jobId=job_id).json, {'deleted': True})
        self.assertEqual(self.request(jobId=job_id).status_code, 404)
        self.assertEqual(list(self.store.workbooks.iterdir()), [])

    def test_cancel_queued_and_running_without_extracting_or_retaining_workbooks(self):
        self.store.close()
        with patch.dict(os.environ, AI_QUOTE_MAX_CONCURRENT_JOBS='1'):
            self.store = JobStore(self.directory)
            reset_store(self.store)
        stream = WaitingStream(b': waiting for upstream\n\n')
        self.model.side_effect = [httpx.Response(200, headers={'content-type': 'text/event-stream'}, stream=stream)]
        with (patch('server.ai_quote.pipeline.build_quote') as build,
              patch.object(web_search, 'search_materials') as search,
              patch.object(pipeline, 'audit_and_verify') as audit):
            running = self.submit(analysisDepth='deep')
            running_id = running.json['id']
            try:
                self.assertTrue(stream.waiting.wait(5))
                queued = self.submit()
                for job in (queued, running):
                    job_id = job.json['id']
                    cancelled = self.request(method='POST', jobId=job_id, action='cancel')
                    self.assertEqual(cancelled.json['status'], 'cancelled')
                    self.assertIsNotNone(cancelled.json['finishedAt'])
                self.assertTrue(stream.closed.wait(2))
                self.assertTrue(self.store.wait_for_idle(2))
                self.assertEqual(self.request(jobId=running_id).json['status'], 'cancelled')
                self.assertEqual(self.request(method='DELETE', jobId=running_id).status_code, 200)
                self.assertEqual(self.settings_reads, 2)
            finally:
                self.store.cancel('test', running_id)
            build.assert_not_called()
            search.assert_not_called()
            audit.assert_not_called()
        self.model.assert_called_once()
        self.assertEqual(self.request(jobId=queued.json['id']).json['status'], 'cancelled')
        self.assertEqual(list(self.store.pending.iterdir()), [])
        self.assertEqual(list(self.store.workbooks.iterdir()), [])
        self.assertEqual(self.store.cancel_events, {})

    def test_cancel_during_retry_backoff_stops_before_next_request(self):
        waiting = Event()
        signal = Event()
        first_attempt = httpx.Response(503, stream=ChunkStream([b'{}']))

        def wait(seconds):
            self.assertEqual(seconds, 60)
            self.assertTrue(first_attempt.is_closed)
            waiting.set()
            return signal.wait(5)

        cancel_event = Mock(wraps=signal)
        cancel_event.wait.side_effect = wait
        self.model.side_effect = [first_attempt]
        with (patch('server.ai_quote.jobs.Event', return_value=cancel_event),
              patch.object(pipeline, 'MODEL_RETRY_BACKOFF_SECONDS', 60)):
            job_id = self.submit().json['id']
            try:
                self.assertTrue(waiting.wait(5))
                cancelled = self.request(method='POST', jobId=job_id, action='cancel').json
                self.assertEqual(cancelled['status'], 'cancelled')
                self.assertTrue(self.store.wait_for_idle(2))
                cancel_event.set.assert_called_once_with()
                self.model.assert_called_once()
                self.assertEqual(self.request(jobId=job_id).json['status'], 'cancelled')
            finally:
                self.store.cancel('test', job_id)
                signal.set()

    def test_cancel_during_search_closes_connection_without_audit(self):
        self.result['bomItems'][0]['spec'] = 'UL1007 24AWG'
        stream = WaitingStream(b'{"results":')
        self.market_response = lambda request: httpx.Response(200, stream=stream)
        config = web_search.SearchConfig('tavily', 'offline-key', web_search.DEFAULT_ENDPOINTS['tavily'])
        with patch.object(web_search, 'load_search_config', return_value=config):
            job_id = self.submit(analysisDepth='deep').json['id']
            try:
                self.assertTrue(stream.waiting.wait(5))
                self.assertEqual(self.request(jobId=job_id).json['stage'], 'researching')
                self.assertEqual(self.request(method='POST', jobId=job_id, action='cancel').json['status'], 'cancelled')
                self.assertTrue(stream.closed.wait(2))
                self.assertTrue(self.store.wait_for_idle(2))
                self.assertEqual(self.request(jobId=job_id).json['status'], 'cancelled')
                self.model.assert_called_once()
            finally:
                self.store.cancel('test', job_id)

    def test_cancel_during_build_discards_workbook_and_preserves_cancelled_state(self):
        entered = Event()
        release = Event()

        def build(*_args, **_kwargs):
            entered.set()
            self.assertTrue(release.wait(10))
            return {'title': '不应保留'}, b'workbook'

        with patch('server.ai_quote.pipeline.build_quote', side_effect=build):
            try:
                job_id = self.submit().json['id']
                self.assertTrue(entered.wait(5))
                self.assertEqual(self.request(jobId=job_id).json['stage'], 'building')
                self.assertEqual(self.request(method='POST', jobId=job_id, action='cancel').status_code, 200)
            finally:
                release.set()
            self.assertTrue(self.store.wait_for_idle())
        job = self.request(jobId=job_id).json
        self.assertEqual(job['status'], 'cancelled')
        self.assertIsNone(job['result'])
        self.assertEqual(list(self.store.workbooks.iterdir()), [])

    def test_startup_marks_active_rows_failed_and_removes_abandoned_files(self):
        completed = self.complete().json
        self.store.close()
        abandoned = self.store.pending / 'ai_quote_abandoned'
        abandoned.mkdir()
        (abandoned / 'page-0.png').touch()
        with self.store.connection() as connection:
            for job_id, state in [('queued-id', 'queued'), ('running-id', 'running')]:
                connection.execute("""
                    INSERT INTO ai_quote_jobs (id, user_id, title, file_names_json, page_count,
                      notes, quantity, mode, model_key, model_label, reasoning_effort,
                      status, stage, created_at, updated_at)
                    VALUES (?, 'test', '中断任务', '[]', 1, '', 100, 'estimate', 'gpt',
                      'GPT', 'high', ?, 'queued', '2000-01-01', '2000-01-01')
                """, (job_id, state))
                (self.store.workbooks / f'{job_id}.tmp').touch()
        reset_store(JobStore(self.directory))
        for job_id in ('queued-id', 'running-id'):
            job = self.request(jobId=job_id).json
            self.assertEqual((job['status'], job['stage'], job['error']), ('failed', 'failed', RESTART_ERROR))
            self.assertIsNotNone(job['finishedAt'])
        self.assertEqual(self.request(jobId=completed['id']).json['status'], 'completed')
        self.assertEqual(self.download(completed['id']).status_code, 200)
        self.assertEqual(list(self.store.pending.iterdir()), [])
        self.assertEqual(list(self.store.workbooks.glob('*.tmp')), [])
        self.model.assert_called_once()

    def test_readonly_state_directory_uses_fallback_and_limits_worker_count(self):
        initialize = JobStore.initialize
        preferred = self.directory / 'configured'

        def readonly(store):
            if store.directory == preferred:
                error = sqlite3.OperationalError('read-only state directory')
                error.sqlite_errorcode = sqlite3.SQLITE_READONLY_DIRECTORY
                raise error
            initialize(store)

        with patch.dict(os.environ, AI_QUOTE_DATA_DIR=str(preferred),
                        STATE_DIRECTORY=str(self.directory / 'systemd'), AI_QUOTE_MAX_CONCURRENT_JOBS='99'), \
                patch.object(JobStore, 'initialize', readonly), \
                patch('server.ai_quote.jobs.tempfile.gettempdir', return_value=str(self.directory)), \
                self.assertLogs('server.ai_quote.jobs', level='WARNING'):
            fallback = JobStore()
        self.addCleanup(fallback.close)
        self.assertEqual(fallback.directory, self.directory / 'wire-harness-ai-quote')
        self.assertEqual(fallback.worker_count, 8)
        self.assertTrue((fallback.directory / 'jobs.db').is_file())

    def test_idle_wait_includes_pruning_and_cleanup(self):
        entered = Event()
        release = Event()
        prune = self.store.prune

        def blocking_prune(user_id):
            entered.set()
            self.assertTrue(release.wait(10))
            prune(user_id)

        with self.store.connection() as connection:
            for index in range(50):
                name = f'old-{index}.xlsx'
                connection.execute("""
                    INSERT INTO ai_quote_jobs (id, user_id, title, file_names_json, page_count,
                      notes, quantity, mode, model_key, model_label, reasoning_effort,
                      status, stage, workbook_name, created_at, updated_at)
                    VALUES (?, 'test', '旧任务', '[]', 1, '', 100, 'estimate', 'gpt',
                      'GPT', 'high', 'completed', 'completed', ?, ?, '2000-01-01')
                """, (f'old-{index}', name, f'2000-01-01T00:00:{index:02d}'))
                (self.store.workbooks / name).touch()

        with patch.object(self.store, 'prune', side_effect=blocking_prune):
            try:
                job_id = self.submit().json['id']
                self.assertTrue(entered.wait(5))
                self.assertFalse(self.store.wait_for_idle(timeout=0.01))
            finally:
                release.set()
            self.assertTrue(self.store.wait_for_idle())
        jobs = self.request(limit=120).json['jobs']
        self.assertEqual(len(jobs), 50)
        self.assertEqual(jobs[0]['id'], job_id)
        self.assertEqual(self.request(jobId='old-0').status_code, 404)
        self.assertFalse((self.store.workbooks / 'old-0.xlsx').exists())
        self.assertEqual(list(self.store.pending.iterdir()), [])

    def test_post_action_endpoints_work_when_proxy_only_allows_post(self):
        completed = self.complete().json
        job_id = completed['id']
        listed = self.post_json({'action': 'list', 'limit': 10})
        self.assertEqual(listed.status_code, 200)
        self.assertEqual([item['id'] for item in listed.json['jobs']], [job_id])
        detail = self.post_json({'action': 'get', 'jobId': job_id})
        self.assertEqual(detail.status_code, 200)
        self.assertEqual(detail.json['result']['title'], '试算')
        rates = self.post_json({'action': 'list-extended-rates'})
        self.assertEqual(rates.status_code, 200)
        self.assertEqual(rates.json['baselineCount'], len(BASELINE['extendedProcesses']))
        saved_rates = self.post_json({
            'action': 'save-extended-rates',
            'rates': [{'name': '压接端子', 'unit': '点', 'rate': 0.15, 'note': '无查询串保存'}],
        })
        self.assertEqual(saved_rates.status_code, 200)
        self.assertEqual(saved_rates.json['rates'][0]['rate'], 0.15)
        revised = self.post_json({
            'action': 'revise',
            'jobId': job_id,
            'expectedRevision': 0,
            'title': '试算修订',
            'quantity': 120,
            'lengthMm': 750,
            'materials': [{
                'originalIndex': 0, 'category': '线材', 'spec': '=1+1', 'brand': '未指定',
                'colorOrCode': '黑', 'unit': 'M', 'netQty': 0.75, 'cutQty': 0.8,
                'unitPrice': 2.5, 'customerSupplied': False, 'note': '图 1', 'priceEdited': True,
            }],
            'labor': [{'originalIndex': 0, 'name': '裁线', 'points': 2, 'unit': '半米', 'rate': 0.12, 'desc': '每半米一次'}],
            'questions': [],
        })
        self.assertEqual(revised.status_code, 200)
        self.assertEqual(revised.json['revisionCount'], 1)
        workbook = self.post_json({'action': 'download', 'jobId': job_id})
        self.assertEqual(workbook.status_code, 200)
        self.assertTrue(workbook.mimetype.startswith('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'))
        self.assertEqual(self.post_json({'action': 'delete', 'jobId': job_id}).json, {'deleted': True})
        self.assertEqual(self.post_json({'action': 'get', 'jobId': job_id}).status_code, 404)

    def test_manual_review_skips_generic_question_when_specific_questions_exist(self):
        self.result['manualReview'] = True
        self.result['questions'] = ['核实端子拉力标准']
        done = self.complete(analysisDepth='fast')
        self.assertEqual(done.json['result']['questions'], ['核实端子拉力标准'])
        self.result['questions'] = []
        fallback = self.complete(analysisDepth='fast')
        self.assertEqual(fallback.json['result']['questions'], ['存在关键疑点，请工程师核实后再报价。'])

    def test_quote_revisions_and_get_page_lifecycle(self):
        done = self.complete(analysisDepth='fast')
        job_id = done.json['id']
        page_resp = self.post_json({'action': 'get-page', 'jobId': job_id, 'pageIndex': 0})
        self.assertEqual(page_resp.status_code, 200)
        self.assertEqual(page_resp.mimetype, 'image/png')
        self.assertTrue(page_resp.data.startswith(b'\x89PNG'))
        self.assertEqual(self.post_json({'action': 'get-page', 'jobId': job_id, 'pageIndex': True}).status_code, 400)
        self.assertEqual(self.post_json({'action': 'get-page', 'jobId': job_id, 'pageIndex': 9}).status_code, 400)
        self.assertEqual(self.post_json({'action': 'get-page', 'jobId': job_id, 'pageIndex': done.json['pageCount']}).status_code, 404)
        self.assertEqual(
            self.client.get('/api/ai-quote', query_string={'action': 'get-page', 'jobId': job_id}).status_code,
            400,
        )

        # Revise twice -> revisions v0 and v1 should be saved
        original_title = done.json['result']['title']
        mat = done.json['result']['materials'][0]
        labor = done.json['result']['labor'][0]
        for rev, next_title in ((0, '修订标题一'), (1, '修订标题二')):
            res = self.post_json({
                'action': 'revise',
                'jobId': job_id,
                'expectedRevision': rev,
                'title': next_title,
                'quantity': 120,
                'lengthMm': 750,
                'materials': [{
                    'originalIndex': 0, 'category': mat['category'], 'spec': mat['spec'],
                    'brand': mat['brand'], 'colorOrCode': mat['colorOrCode'], 'unit': mat['unit'],
                    'netQty': mat.get('netQty', mat['cutQty']), 'cutQty': mat['cutQty'],
                    'unitPrice': 2.5, 'customerSupplied': False, 'note': '修订', 'priceEdited': True,
                }],
                'labor': [{
                    'originalIndex': 0, 'name': labor['name'], 'points': labor['points'],
                    'unit': labor['unit'], 'rate': labor['rate'], 'desc': labor['desc'],
                }],
                'questions': [],
            })
            self.assertEqual(res.status_code, 200, res.json)

        history = self.post_json({'action': 'list-revisions', 'jobId': job_id})
        self.assertEqual(history.status_code, 200, history.json)
        self.assertEqual(history.json['currentRevision'], 2)
        self.assertEqual([r['revision'] for r in history.json['revisions']], [0, 1])
        self.assertEqual(history.json['revisions'][0]['result']['title'], original_title)
        self.assertEqual(history.json['revisions'][1]['result']['title'], '修订标题一')

        # Cross-user denied
        self.assertEqual(self.post_json({'action': 'get-page', 'jobId': job_id, 'pageIndex': 0}, token='other').status_code, 404)
        self.assertEqual(self.post_json({'action': 'list-revisions', 'jobId': job_id}, token='other').status_code, 404)

        # Delete removes ai_quote_revisions rows and pages
        self.assertEqual(self.post_json({'action': 'delete', 'jobId': job_id}).status_code, 200)
        with self.store.connection() as conn:
            left = conn.execute('SELECT COUNT(*) FROM ai_quote_revisions WHERE job_id=?', (job_id,)).fetchone()[0]
        self.assertEqual(left, 0)
        self.assertFalse((self.store.pages / job_id).exists())

    def test_quote_project_revision_writes_snapshots_and_deletes_them(self):
        created = self.project_action('create-project', name='快照测试项目', mode='estimate', modelKey='gemini', analysisDepth='fast')
        self.assertEqual(created.status_code, 201, created.json)
        project_id = created.json['id']
        uploaded = self.project_upload(project_id, 1)
        self.assertEqual(uploaded.status_code, 201, uploaded.json)
        item_id = uploaded.json['id']
        self.assertEqual(self.project_action('start-project', project_id).status_code, 202)
        self.assertTrue(self.store.wait_for_idle(15))
        detail = self.project_action('get-project', project_id).json
        mat_key = detail['aggregatedBom'][0]['materialKey']
        prev_rev = detail['items'][0]['revisionCount']
        revised = self.project_action(
            'revise-project-prices',
            project_id,
            expectedRevision=detail['revisionCount'],
            updates=[{'materialKey': mat_key, 'unitPrice': 9.9}],
        )
        self.assertEqual(revised.status_code, 200, revised.json)
        history = self.post_json({'action': 'list-revisions', 'jobId': item_id}).json
        self.assertGreater(history['currentRevision'], prev_rev)
        self.assertTrue(any(entry['revision'] == prev_rev for entry in history['revisions']))
        child_page = self.post_json({'action': 'get-page', 'jobId': item_id, 'pageIndex': 0})
        self.assertEqual(child_page.status_code, 200)
        self.assertEqual(child_page.mimetype, 'image/png')
        self.assertEqual(self.project_action('delete-project', project_id).status_code, 200)
        with self.store.connection() as conn:
            left = conn.execute('SELECT COUNT(*) FROM ai_quote_revisions WHERE job_id=?', (item_id,)).fetchone()[0]
        self.assertEqual(left, 0)
