"""Isolated P1 fixtures. No real providers or persistent service directories."""
import base64
import hashlib
import time

import httpx
import os
from concurrent.futures import ThreadPoolExecutor
import io
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Event, Lock, BoundedSemaphore
from unittest import TestCase
from unittest.mock import patch

import fitz
from PIL import Image

from . import app, bom_cache, bom_benchmark as bench, bom_extract, bom_rules, jobs, pdf_extract, pipeline


def controlled(mark='', angle=0):
    with fitz.open() as doc:
        page = doc.new_page(width=680, height=370)
        page.insert_text((40, 40), 'Harness A17 600 mm per piece')
        rows = [['No', 'Category', 'Spec', 'Brand', 'Color', 'Unit', 'Net', 'Cut'],
                ['1', 'Wire', 'UL1332 28AWG', 'ABC', 'WH', 'mm', '600', '630'],
                ['2', 'Wire', 'UL1332 28AWG', 'ABC', 'BU', 'mm', '600', '645']]
        columns = [30, 60, 125, 245, 300, 355, 400, 450, 500]
        for x in columns:
            page.draw_line((x, 70), (x, 160))
        for y in range(70, 161, 30):
            page.draw_line((30, y), (500, y))
        for y, row in enumerate(rows):
            for x, cell in zip(columns, row):
                page.insert_text((x+4, 90+y*30), cell, fontsize=10)
        if mark == 'joint':
            page.draw_circle((60, 230), 3, fill=(0, 0, 0))
        elif mark == 'wrap':
            for i in range(8):
                page.draw_line((80+i*5, 220), (95+i*5, 240))
        elif mark == 'curve':
            page.draw_bezier((40, 200), (50, 210), (120, 240), (180, 200))
        elif mark == 'image':
            page.insert_image((482, 108, 496, 120), stream=page.get_pixmap().tobytes())
        elif mark == 'cover':
            page.draw_rect((460, 105, 485, 125), fill=(1, 1, 1))
        elif mark == 'overprint':
            page.insert_text((454, 120), '630', fontsize=10)
        elif mark == 'hidden':
            page.insert_text((40, 210), 'pin', render_mode=3)
        elif mark == 'pins':
            page.insert_text((40, 210), 'wiring P1')
        page.set_rotation(angle)
        if mark == 'extra':
            doc.new_page()
        return doc.tobytes()


def channel(key='gpt'):
    return pipeline.ModelChannel(key, 'https://fixture.invalid/model', 'offline', 'fixture', 'bearer')


class PageTest(TestCase):
    def render(self, *files):
        root = Path(self.enterContext(TemporaryDirectory()))
        pages = pipeline.render_pages([bench.upload(raw) for raw in files], root)
        return pages, pdf_extract.load_page_context(pages)

    def test_controlled(self):
        for mark in ('', 'joint', 'wrap', 'curve', 'image', 'hidden', 'cover', 'overprint', 'pins', 'extra'):
            with self.subTest(mark=mark):
                raw = controlled(mark)
                pages, context = self.render(raw)
                self.assertEqual(context[0]['fileDigest'], hashlib.sha256(raw).hexdigest())
                with patch.dict(bom_extract.APPROVED_TABLES, {context[0]['fileDigest']:
                        (1, context[0]['digest'])}), patch.object(pipeline, 'call_model_json', side_effect=AssertionError):
                    result = bom_extract.try_direct_bom(context, '', 'high', 'smart', Event(), 'v')
                    if mark:
                        self.assertIsNone(result)
                        self.assertTrue(bom_rules.decide_routing('bom', 'smart', 'high', context)['criticEffort'])
                        continue
                    self.assertTrue(result['routing']['fastPath'])
                    self.assertEqual(result['lengthMm'], 600)
                    self.assertEqual([(r['colorOrCode'], r['netQty'], r['cutQty'], r['drawingQty'])
                                      for r in result['bomItems']],
                                     [('WH', .6, .63, '600 / 630 mm'), ('BU', .6, .645, '600 / 645 mm')])
                    for notes, effort, depth in [('note', 'high', 'smart'), ('', 'low', 'smart'),
                                                  ('', 'high', 'fast'), ('', 'high', 'deep')]:
                        self.assertIsNone(bom_extract.try_direct_bom(context, notes, effort, depth, Event(), 'v'))
                self.assertIsNone(bom_extract.try_direct_bom(context, '', 'high', 'smart', Event(), 'v'))

    def test_rotation_roi_and_order(self):
        for wide in (False, True):
            for angle in (0, 90, 180, 270):
                raw = bench.vector_pdf(angle=angle, crop=True, wide=wide, second=True)
                pages, records = self.render(raw)
                (entry, data), = pdf_extract.load_rois(pages, records)
                with fitz.open(stream=raw, filetype='pdf') as doc, Image.open(io.BytesIO(data)) as roi:
                    self.assertLessEqual(max(roi.size), 2048)
                    page = doc[0]
                    grid = fitz.Rect(30, 70, 540, 160) * page.rotation_matrix
                    z = 2046 / 518
                    full = page.get_pixmap(matrix=fitz.Matrix(z, z), alpha=False)
                    ref = Image.frombytes('RGB', (full.width, full.height), full.samples)
                    x, y = int((grid.x0-4)*z), int((grid.y0-4)*z)
                    self.assertEqual(roi.tobytes(), ref.crop((x, y, x+roi.width, y+roi.height)).tobytes())
                    pixels = roi.convert('L').point(lambda v: 255 if v < 128 else 0)
                    for got, pt, offset in zip(pixels.getbbox(), grid, (x, y, x, y)):
                        self.assertLessEqual(abs(got - pt*z + offset), 3)
                self.assertEqual(entry['pageDigest'], hashlib.sha256(pages[0].read_bytes()).hexdigest())
        pages, context = self.render(*[controlled()] * 5)
        self.assertEqual(len(pipeline.prepare_images(pages, '')[0]), 6)
        (pages[0].parent / 'roi' / 'p000-t00.png').write_bytes(b'broken')
        self.assertEqual(pipeline.prepare_images(pages, 'text'), (pipeline.encode_pages(pages), 'text'))
        self.assertEqual(pdf_extract.load_page_context(pages), context)
        pages, _ = self.render(*[controlled()] * 6)
        self.assertEqual(len(pipeline.prepare_images(pages, '')[0]), 6)

    def test_graphic_risk_prevents_patch(self):
        _, context = self.render(controlled('joint'))
        self.assertEqual(context[0]['quality'], 'reliable')
        drawing = bom_extract.BomDrawing.model_validate(replay_table())
        drawing.bomItems[0].netQty = 600
        drawing.bomItems[0].cutQty = 630
        checked, state = bom_rules.check_drawing(drawing, context, '', 'bom', 'v')
        self.assertEqual(checked.bomItems[0].cutQty, 630)
        self.assertFalse(state.report.bindings)
        self.assertIn('unit_scale', [f['ruleId'] for f in state.report.findings])


def replay_table():
    data = bench.replay(extra=[bench.replay(color='BU', cut=.645)['bomItems'][0]])
    data.update(title='A17')
    for i, row in enumerate(data['bomItems']):
        row.update(category='Wire', brand='ABC', drawingQty=['600 / 630 mm', '600 / 645 mm'][i])
    return data


def payload(job):
    result = job['result']
    return dict(action='revise-job', jobId=job['id'], expectedRevision=job['revisionCount'],
                title='人工核对', lengthMm=result['lengthMm'], questions=[], techRequirements=[],
                bomItems=[dict(bom_rules.project(row, bom_rules.ITEM_FIELDS[:-1]), previousIndex=i)
                          for i, row in enumerate(result['bomItems'])])


class StoreTest(TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.store = jobs.JobStore(self.root)
        app.reset_store(self.store)
        self.addCleanup(app.reset_store)
        self.client = app.app.test_client()
        self.enterContext(patch.dict(os.environ, AI_QUOTE_INTERNAL_TOKEN='fixture-token-internal',
                                    AI_QUOTE_BOM_CACHE_CALLERS='A,B'))
        self.enterContext(patch.object(bom_extract, 'resolve_models', return_value=(channel(), channel())))
        self.model = self.enterContext(patch.object(pipeline, 'call_model_json',
            side_effect=lambda *a, **kw: json.dumps(bench.review() if kw['schema_name'].endswith('audit') else self.data)))
        self.raw = bench.vector_pdf()
        self.data = bench.replay()

    def request(self, body, caller='A', status=200):
        response = self.client.post('/api/internal/bom', json=body,
                                    headers={'X-Internal-Token': 'fixture-token-internal', 'X-Caller-Id': caller})
        self.assertEqual(response.status_code, status, response.json)
        return response.json

    def submit(self, user='internal:A', bypass=False, notes='', depth='smart'):
        job = self.store.submit_bom_job(user, [bench.upload(self.raw)], notes, 'gpt', channel(), 'high',
                                        depth, 'gpt', channel(), selection=('auto', 'auto'), bypass_cache=bypass)
        self.assertTrue(self.store.wait_for_idle())
        saved = self.store.get_bom_job(user, job['id'])
        self.assertEqual(saved['status'], 'completed', saved['error'])
        return saved

    def test_cache_tenant_and_force(self):
        for user in ('internal:A', 'internal:B', 'A', 'B', 'internal:crm-ai'):
            for i in range(2):
                job = self.submit(user)
                self.assertEqual(job['result']['routing']['cacheHit'], bool(i and user != 'internal:crm-ai'))
        self.assertEqual(self.model.call_count, 6)
        self.assertFalse(self.submit(bypass=True)['result']['routing']['cacheHit'])
        self.assertTrue(self.submit()['result']['routing']['cacheHit'])
        self.assertFalse(self.submit(notes='A B')['result']['routing']['cacheHit'])
        self.assertFalse(self.submit(notes='A  B')['result']['routing']['cacheHit'])
        self.assertFalse(self.submit(depth='deep')['result']['routing']['cacheHit'])
        hit = self.submit(depth='deep')['result']
        self.assertTrue(hit['routing']['cacheHit'])
        self.assertFalse(hit['routing']['criticExecuted'])
        self.assertEqual(hit['audit']['status'], 'completed')

    def test_cache_pollution_and_version(self):
        job = self.submit()
        with self.store.connection() as db:
            db.execute('UPDATE ai_quote_jobs SET result_json=? WHERE id=?',
                       (json.dumps(dict(job['result'], title={'price': 5})), job['id']))
        self.assertFalse(self.submit()['result']['routing']['cacheHit'])
        with patch.dict(bom_cache.VERSIONS, rules=98):
            self.assertFalse(self.submit()['result']['routing']['cacheHit'])
        with self.store.connection() as db:
            db.execute("UPDATE ai_bom_result_cache SET created_at='2000'")
        self.assertFalse(self.submit()['result']['routing']['cacheHit'])

    def test_snapshot_revision_conflict_and_cleanup(self):
        source = self.submit()
        job = self.submit()
        body = payload(job)
        self.assertFalse(list(self.store.pending.iterdir()))
        self.assertTrue((self.store.pages / job['id'] / 'page-0.png').is_file())
        self.request(body, 'B', 404)
        for bad in (True, None, -1, '0', .5):
            self.request(dict(body, expectedRevision=bad), status=400)
        for bad in (dict(spec={'brand': 'x'}), dict(price=1), dict(netQty=-1), dict(customerSupplied=True),
                    dict(previousIndex=4), dict(sourceTag='备选'), dict(unit='PCS')):
            self.request(dict(body, bomItems=[dict(body['bomItems'][0], **bad)]), status=400)
        body['bomItems'][0].update(netQty=600, cutQty=630)
        saved = self.request(body)
        self.assertEqual(saved['revisionCount'], 1)
        self.assertEqual(saved['result']['bomItems'][0]['cutQty'], 630)
        self.assertEqual(saved['result']['audit']['overallVerdict'], 'high_risk')
        self.assertEqual(saved['result']['appliedPatches'], [])
        self.assertNotIn('meta_json', saved)
        self.request(body, status=409)
        self.assertEqual(self.model.call_count, 1)
        self.assertFalse(self.submit()['result']['routing']['cacheHit'])
        with self.store.connection() as db:
            old = db.execute('SELECT previous_result_json FROM ai_bom_revisions').fetchone()[0]
            self.assertEqual(json.loads(old), job['result'])
            db.execute("UPDATE ai_quote_jobs SET meta_json='{}' WHERE id=?", (source['id'],))
        self.assertIn('缺原图证据', str(self.request(payload(source))['result']['auditFindings']))
        for item in (source, job):
            self.request(dict(action='delete-job', jobId=item['id']))
        with self.store.connection() as db:
            self.assertFalse(db.execute('SELECT * FROM ai_bom_revisions').fetchall())

    def test_login_and_concurrent_conflict(self):
        job = self.submit('user')
        body = dict(payload(job), action='bom-revise-job')
        def save(_):
            return app.app.test_client().post('/api/ai-quote', json=body).status_code
        with patch.object(app, 'read_actor', return_value=('user', None, None)), ThreadPoolExecutor(2) as pool:
            self.assertEqual(sorted(pool.map(save, range(2))), [200, 409])
        with patch.object(app, 'read_actor', return_value=('internal:A', None, None)):
            self.assertEqual(save(0), 401)

    def test_cache_key_dependencies_and_eviction(self):
        pages = pipeline.render_pages([bench.upload(self.raw)], self.root)
        context = pdf_extract.load_page_context(pages)
        def key(**options):
            return bom_cache.cache_key(**dict(dict(user='A', selection=('auto', 'auto'), channel=channel(),
                                                   critic=channel(), depth='smart', effort='high', notes='X',
                                                   pages=pages, context=context), **options))
        original = key()
        self.assertTrue(original)
        context[0]['elapsedMs'] += 123
        self.assertEqual(key(), original)
        for options in (dict(selection=('gpt', 'auto')), dict(effort='low'), dict(depth='deep'), dict(notes='x'),
                        dict(critic=channel('gemini')), dict(channel=channel('gemini')), dict(user='B')):
            self.assertNotEqual(key(**options), original)
        with patch.object(bom_rules, 'PATCH_PROMPT', 'changed'):
            self.assertNotEqual(key(), original)
        with patch.dict(os.environ, AI_QUOTE_GPT_CHANNEL_VERSION='other'):
            self.assertNotEqual(key(), original)
        with patch.object(pdf_extract, 'load_rois', return_value=[]):
            self.assertNotEqual(key(), original)
        context[0]['tables'][0]['rows'][0][1] = 'TEST'
        self.assertNotEqual(key(), original)
        with self.store.connection() as db:
            db.executemany('INSERT INTO ai_bom_result_cache VALUES (?,?,?,?,?)',
                           [('internal:A' if i < 60 else str(i), str(i), 'old', jobs.now(), '2020')
                            for i in range(520)])
        self.submit()
        with self.store.connection() as db:
            self.assertEqual(db.execute('SELECT COUNT(*) FROM ai_bom_result_cache').fetchone()[0], 500)
            self.assertLessEqual(db.execute("SELECT COUNT(*) FROM ai_bom_result_cache WHERE user_id='internal:A'").fetchone()[0], 50)
            self.assertEqual(db.execute('SELECT COUNT(*) FROM ai_quote_jobs').fetchone()[0], 1)

    def test_cross_project_hit_independent_quantity_and_login_revision(self):
        self.submit('user')
        with patch.object(app, 'read_actor', return_value=('user', None, None)):
            for n in (3, 11):
                project = self.store.create_bom_project('user', dict(name='订单', quantityMode='independent'))
                pid = project['id']
                self.store.upload_bom_project_item('user', pid, [bench.upload(self.raw)],
                                                   ('1', 1, 'A17', '子图', '', 1, n, True))
                self.store.start_bom_project('user', pid)
                self.assertTrue(self.store.wait_for_idle())
                detail = self.store.get_bom_project('user', pid)
                item = detail['items'][0]
                self.assertTrue(item['result']['routing']['cacheHit'])
                self.assertIsNone(detail['aggregatedBom'][0]['setCutQty'])
                self.assertEqual(detail['aggregatedBom'][0]['orderCutQty'], round(n*.63, 6))
            body = dict(payload(item), projectId=pid, action='bom-revise-job')
            response = self.client.post('/api/ai-quote', json=body)
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response.json['items'][0]['revisionCount'], 1)
            self.assertEqual(self.model.call_count, 1)

    def test_api_bypass_contract(self):
        for value in ('True', '0', '1', 'yes', ''):
            response = self.client.post('/api/internal/bom', data={'bypassCache': value,
                                        'drawings': (io.BytesIO(self.raw), 'test.pdf')},
                                        headers={'X-Internal-Token': 'fixture-token-internal'})
            self.assertEqual(response.status_code, 400)
        for action in ('start-project', 'retry-project-failed', 'retry-project-item'):
            self.request(dict(action=action, projectId='x', bypassCache=0), status=400)
            if action.startswith('retry'):
                self.request(dict(action=action, projectId='x', bypassCache=False), status=400)
        self.request(dict(action='revise-job', projectId=None), status=400)
        for value in ({'brand': {'title': 'x'}}, {'questions': [{'spec': 'x'}]}, {'price': 1}):
            with self.assertRaises(ValueError):
                bom_extract.assert_pure(value)

    def test_reordered_critic_history_and_missing_evidence(self):
        self.raw = controlled()
        self.data = replay_table()
        warning = dict(severity='warning', targetType='material', targetIndex=0, category='原料',
                       issue='颜色存疑', evidence='第 1 页', suggestion='请核对', suggestedQty=None)
        self.model.side_effect = [json.dumps(self.data), json.dumps(dict(bench.review(), findings=[warning]))]
        job = self.submit(depth='deep')
        body = payload(job)
        body['bomItems'].reverse()
        edited = self.request(body)
        findings = edited['result']['auditFindings']
        self.assertIn('identity', {entry['ruleId'] for entry in findings})
        self.assertEqual(next(entry for entry in findings if entry['origin'] == 'critic')['targetIndex'], 1)
        again = payload(edited)
        again['bomItems'][1]['brand'] = 'Other'
        again['bomItems'].append(dict(again['bomItems'][0], previousIndex=None, spec='MX-12345'))
        saved = self.request(again)
        old = next(f for f in saved['result']['auditFindings'] if f['origin'] == 'critic')
        self.assertIsNone(old['targetIndex'])
        self.assertEqual(old['targetType'], 'drawing')
        self.assertEqual(saved['result']['bomItems'][-1]['auditStatus'], 'not_reviewed')
        self.assertEqual(saved['result']['bomItems'][-1]['originalSpec'], 'MX-12345')
        self.assertEqual(self.model.call_count, 2)

    def test_project_revision_atomic(self):
        self.raw = bench.vector_pdf(title_only=True)
        self.data = bench.replay(net=.1, cut=.2)
        project = self.request(dict(action='create-project', name='套装', quantityMode='set', setQuantity=7), status=201)
        pid = project['id']
        for n in (1, 2):
            self.store.upload_bom_project_item('internal:A', pid, [bench.upload(self.raw)],
                                                (str(n), n, f'A{n}', '图纸', '', n, 1, True))
        self.request(dict(action='start-project', projectId=pid), status=202)
        self.assertTrue(self.store.wait_for_idle())
        query = dict(action='get-project', projectId=pid)
        project = self.request(query)
        self.assertEqual(project['aggregatedBom'][0]['orderCutQty'], 4.2)
        body = payload(project['items'][1])
        self.request(body, status=404)
        body.update(projectId=pid)
        body['bomItems'][0]['cutQty'] = .25
        for table, operation in [('ai_bom_revisions', 'INSERT'), ('ai_quote_projects', 'UPDATE OF revision_count')]:
            with self.store.connection() as db:
                db.execute(f"""CREATE TRIGGER abort_save BEFORE {operation} ON {table}
                              BEGIN SELECT RAISE(ABORT, 'fixture'); END""")
            self.request(body, status=500)
            self.assertEqual(project, self.request(query))
            with self.store.connection() as db:
                db.execute('DROP TRIGGER abort_save')
                self.assertFalse(db.execute('SELECT * FROM ai_bom_revisions').fetchall())
                self.assertTrue(db.execute('SELECT * FROM ai_bom_result_cache').fetchall())
        with patch.object(self.store, 'store_bom_summary', side_effect=RuntimeError):
            self.request(body, status=500)
        self.assertEqual(project, self.request(query))
        with self.store.connection() as db:
            self.assertFalse(db.execute('SELECT * FROM ai_bom_revisions').fetchall())
        updated = self.request(body)
        row, = updated['aggregatedBom']
        self.assertEqual((row['setCutQty'], row['orderCutQty'], len(row['breakdown'])), (.7, 4.9, 2))
        self.assertEqual(updated['revisionCount'], 1)
        self.assertEqual(updated['items'][1]['title'], '图纸')
        self.assertEqual(updated['items'][1]['result']['title'], '人工核对')
        self.request(body, status=409)
        self.request(dict(action='delete-project', projectId=pid))
        with self.store.connection() as db:
            self.assertFalse(db.execute('SELECT * FROM ai_bom_revisions').fetchall())
            self.assertFalse(db.execute('SELECT * FROM ai_bom_result_cache').fetchall())


class ProtocolTest(TestCase):
    def transport(self, handler):
        original = httpx.AsyncClient
        self.enterContext(patch.object(httpx, 'AsyncClient', new=lambda **kw:
                                       original(transport=httpx.MockTransport(handler), **kw)))

    def test_four_entries_both_channels_workbook(self):
        from .test_bom_p0 import settings
        from .test_quote import QuoteTest
        from zipfile import ZipFile
        root = Path(self.enterContext(TemporaryDirectory()))
        pages = pipeline.render_pages([bench.upload(bench.vector_pdf()), bench.upload(controlled())], root)
        images = [p.read_bytes() for p in pages]
        rois = [raw for _, raw in pdf_extract.load_rois(pages, pdf_extract.load_page_context(pages))]
        self.assertEqual(len(rois), 2)
        calls = []
        quote = bench.replay()
        quote['bomItems'][0]['unitPrice'] = 2
        quote['laborItems'] = [dict(name='裁线', points=2, desc='两段')]

        def respond(request):
            body = json.loads(request.content)
            gemini = 'messages' in body
            blocks = body['messages' if gemini else 'input'][0]['content']
            self.assertTrue(body['stream'])
            self.assertEqual(blocks[0]['type'], 'text' if gemini else 'input_text')
            self.assertIn('勿重复计量', blocks[0]['text'])
            self.assertEqual(len(blocks), 5)
            for block, expected in zip(blocks[1:], images+rois, strict=True):
                if gemini:
                    self.assertEqual(block['source']['media_type'], 'image/png')
                    self.assertEqual(block['source']['type'], 'base64')
                    data = block['source']['data']
                else:
                    self.assertEqual(block['detail'], 'original')
                    self.assertTrue(block['image_url'].startswith('data:image/png;base64,'))
                    data = block['image_url'].split(',')[1]
                self.assertEqual(base64.b64decode(data, validate=True), expected)
                self.assertTrue(expected.startswith(b'\x89PNG'))
            calls.append(gemini)
            output = [bench.replay(), bench.review(), quote, dict(bench.review(), marketPrices=[])][(len(calls)-1)%4]
            return httpx.Response(200, json=QuoteTest().model_result('gemini' if gemini else 'gpt', output))

        self.transport(respond)
        for key in ('gemini', 'gpt'):
            model = channel(key)
            first = bom_extract.extract_bom(pages, '', model)
            bom_extract.audit_bom(pages, first, bom_extract.normalize_bom_items(first), '', model)
            drawing = pipeline.extract(pages, '', 10, False, model)
            pipeline.audit_and_verify(pages, drawing, [], [], {}, '', 10, False, model)
        self.assertEqual(calls, [True]*4+[False]*4)
        store = jobs.JobStore(root / 'store')
        self.addCleanup(store.close)
        with patch.object(pipeline, 'call_model_json', return_value=json.dumps(quote)):
            job = store.submit('u', [bench.upload(bench.vector_pdf()), bench.upload(controlled())], 'gpt',
                               channel(), 'high', '', 10, 'estimate', settings(), analysis_depth='fast')
            self.assertTrue(store.wait_for_idle())
        folder = store.pages / job['id']
        self.assertFalse((folder / 'roi').exists())
        workbook = next(store.workbooks.glob('*.xlsx'))
        with ZipFile(workbook) as book:
            self.check_media(book, images)
        result = store.get('u', job['id'])['result']
        project = dict(name='离线', quantity_mode='set', set_quantity=10)
        items = [dict(id='j', part_no='A', item_order=1, title='图', notes='', included=True, qty_per_set=1, quantity=10)]
        _, binary = pipeline.compile_project(project, items, {'j': result}, {'j': pages}, settings())
        with ZipFile(io.BytesIO(binary)) as book:
            self.check_media(book, images)

    def check_media(self, book, images):
        media = [book.read(name) for name in book.namelist() if name.startswith('xl/media/')]
        self.assertEqual(len(media), len(images))
        for raw, expected in zip(media, images):
            with Image.open(io.BytesIO(raw)) as actual, Image.open(io.BytesIO(expected)) as page:
                self.assertEqual(actual.size, page.size)
                self.assertEqual(hashlib.sha256(actual.convert('RGB').tobytes()).digest(),
                                 hashlib.sha256(page.convert('RGB').tobytes()).digest())

    def call(self, event=None):
        return pipeline.call_model_json(channel(), 'high', '', '', [], {}, 'test', cancel_event=event)

    def test_retry_after_and_capacity(self):
        attempts = []
        header = '4'
        def handler(request):
            attempts.append(True)
            return httpx.Response(429, headers={'Retry-After': header})
        self.transport(handler)
        semaphore = BoundedSemaphore(1)
        self.enterContext(patch.object(pipeline, 'UPSTREAM', semaphore))
        self.enterContext(patch.object(pipeline.random, 'uniform', return_value=.1))
        event = Event()
        def wait(delay):
            self.assertTrue(semaphore.acquire(False))
            semaphore.release()
        with patch.object(event, 'wait', side_effect=wait) as pause:
            with self.assertRaises(pipeline.QuoteError) as error:
                self.call(event)
            self.assertEqual(error.exception.status, 429)
            pause.assert_called_once_with(4.1)
            self.assertEqual(len(attempts), 2)
            for header in ('16', '9'*5000, 'Tue, 01 Jan 2097 00:00:00 GMT'):
                attempts.clear()
                with self.assertRaises(pipeline.QuoteError):
                    self.call(event)
                self.assertEqual(len(attempts), 1)
            header = '5'
            attempts.clear()
            with patch.object(pipeline, 'MODEL_TOTAL_TIMEOUT_SECONDS', 4), self.assertRaises(pipeline.QuoteError):
                self.call(event)
            self.assertEqual(len(attempts), 1)
        for raw in ('-1', '0.5', 'bad', None, 'Sun, 06 Nov 1994 08:49:37 GMT'):
            self.assertEqual(pipeline.retry_after_seconds(raw), 0)
        self.assertTrue(semaphore.acquire(False))
        semaphore.release()

    def test_queue_cancel_and_timeout(self):
        semaphore = BoundedSemaphore(1)
        self.enterContext(patch.object(pipeline, 'UPSTREAM', semaphore))
        event = Event()
        with semaphore, patch.object(httpx, 'AsyncClient') as client, ThreadPoolExecutor(1) as pool:
            future = pool.submit(self.call, event)
            time.sleep(.08)
            start = time.monotonic()
            event.set()
            with self.assertRaises(pipeline.JobCancelled):
                future.result(timeout=2)
            duration = time.monotonic()-start
            self.assertLess(duration, 2)
            print('P1 queue_cancel_ms', round(duration*1000, 2))
            with patch.object(pipeline, 'MODEL_TOTAL_TIMEOUT_SECONDS', .01), self.assertRaises(pipeline.QuoteError) as err:
                self.call()
            self.assertEqual(err.exception.status, 504)
            client.assert_not_called()
        self.assertTrue(semaphore.acquire(False))
        semaphore.release()

    def test_cancel_immediately_after_acquire(self):
        event = Event()
        class CancelAtAcquire(BoundedSemaphore):
            def acquire(self, *args, **kwargs):
                event.set()
                return super().acquire(*args, **kwargs)
        semaphore = CancelAtAcquire(1)
        with patch.object(pipeline, 'UPSTREAM', semaphore), patch.object(httpx, 'AsyncClient') as client:
            with self.assertRaises(pipeline.JobCancelled):
                self.call(event)
            client.assert_not_called()
        self.assertTrue(semaphore.acquire(False))
        semaphore.release()

    def test_mixed_peak(self):
        lock, started, release = Lock(), Event(), Event()
        limits = [0, 0]
        self.enterContext(patch.object(pipeline, 'UPSTREAM', BoundedSemaphore(2)))
        def handler(request):
            with lock:
                limits[0] += 1
                limits[1] = max(limits)
                if limits[0] == 2:
                    started.set()
            release.wait(2)
            with lock:
                limits[0] -= 1
            return httpx.Response(200, json={'status': 'completed', 'output': [
                {'type': 'message', 'content': [{'type': 'output_text', 'text': '{}'}]}]})
        self.transport(handler)
        with ThreadPoolExecutor(8) as pool:
            calls = [pool.submit(pipeline.call_model_json, channel(), 'high', '', '', [], {}, name)
                     for name in ('harness_bom', 'harness', 'harness_audit', 'harness_bom_audit')*2]
            self.assertTrue(started.wait(2))
            release.set()
            self.assertEqual([c.result() for c in calls], ['{}']*8)
        self.assertEqual(limits, [0, 2])


class CrossTest(TestCase):
    def test_cross_rules(self):
        def part(name, brand, unit='PCS', **extra):
            row = dict(bench.replay()['bomItems'][0], category='端子', spec='MX-5421', brand=brand, unit=unit)
            row.update(extra)
            return dict(jobId=name, itemOrder=1, partNo=name, itemKey=name, notes='', title='', bomItems=[row])
        a, b, c = part('A-01', 'JST'), part('A-02', 'MOLEX'), part('A-03', 'JST', 'SET')
        a['title'] = '旧总图由 A-02、A-03 替代'
        cross, risks = bom_rules.check_project_consistency([c, a, b], True)
        bom_extract.assert_pure(cross)
        self.assertEqual([x['ruleId'] for x in cross], ['cross_brand', 'cross_unit', 'cross_legacy'])
        self.assertEqual(len(risks), 3)
        self.assertEqual(len(bom_rules.check_project_consistency([a, b, c], False)[0]), 2)
        a['title'] = '旧总图未被 A-02、A-03 替代'
        for negative in (part('X', '未指定'), part('X', 'MOLEX', colorOrCode='BU'),
                         part('X', 'MOLEX', customerSupplied=True), part('X', 'MOLEX', note='可替代'),
                         part('X', 'MOLEX', spec='MX-5421-A'), part('X', 'JST', 'SET', colorOrCode='P1')):
            self.assertFalse(bom_rules.check_project_consistency([a, negative], True)[0])
        a['title'] = '旧总图由 A-020、A-03 替代'
        self.assertEqual(len(bom_rules.check_project_consistency([a, b, c], True)[0]), 2)
