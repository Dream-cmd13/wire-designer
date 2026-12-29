import hashlib
import io
import json
import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import patch

import fitz
import httpx
from PIL import Image

from server.ai_quote import pdf_archive, pipeline
from server.ai_quote.app import app, reset_store
from server.ai_quote.jobs import JobStore


def make_pdf(text='Harness Drawing 500mm'):
    with fitz.open() as doc:
        page = doc.new_page(width=300, height=120)
        page.insert_text((20, 40), text)
        return doc.tobytes()


def make_image_bytes(fmt: str, color=(20, 60, 180)) -> bytes:
    image = Image.new('RGB', (48, 32), color)
    buf = io.BytesIO()
    image.save(buf, format=fmt)
    return buf.getvalue()


class PdfArchiveTest(TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.directory = Path(self.enterContext(TemporaryDirectory()))
        self.store = JobStore(self.directory)
        reset_store(self.store)
        self.addCleanup(reset_store)
        self.roles = {'eng-1': 'engineer', 'eng-2': 'engineer', 'adm-1': 'admin'}
        self.users = {
            'eng-1': {'id': 'eng-1', 'email': 'eng1@example.invalid', 'user_metadata': {'full_name': '张工'}},
            'eng-2': {'id': 'eng-2', 'email': 'eng2@example.invalid', 'user_metadata': {'name': '李工'}},
            'adm-1': {'id': 'adm-1', 'email': 'admin@example.invalid', 'user_metadata': {'full_name': '王主管'}},
        }
        self.enterContext(patch.dict(os.environ, {
            'SUPABASE_URL': 'https://example.invalid',
            'SUPABASE_PUBLISHABLE_KEY': 'test-pub',
            'AI_QUOTE_GPT_ENDPOINT': 'https://gpt.invalid/v1/responses',
            'AI_QUOTE_GPT_MODEL': 'gpt-test',
            'AI_QUOTE_GPT_API_KEY': 'mock-gpt',
            'AI_QUOTE_INTERNAL_TOKEN': 'internal-test-token-123456',
        }))
        real_client = httpx.Client
        self.enterContext(patch('httpx.Client', side_effect=lambda **kwargs: real_client(
            transport=httpx.MockTransport(self.mock_http), **kwargs)))
        self.bridge_calls = []
        self.fetch_calls = []
        self.bridge_response = lambda request: httpx.Response(200, json={
            'archived': True,
            'externalFileId': 'gdrive-file-1',
            'externalPath': 'wire-harness-pdf-archive/2026/12/sample.pdf',
        })
        self.fetch_response = lambda request: httpx.Response(404)

    def mock_http(self, request):
        if request.url.path == '/auth/v1/user':
            token = request.headers['authorization'].removeprefix('Bearer ')
            user = self.users.get(token)
            return httpx.Response(200, json=user) if user else httpx.Response(401)
        if request.url.path == '/rest/v1/rpc/current_app_role':
            token = request.headers['authorization'].removeprefix('Bearer ')
            return httpx.Response(200, json=self.roles.get(token, 'viewer'))
        if request.url.path == '/rest/v1/pricing_settings':
            return httpx.Response(200, json=[{'settings': pipeline.BASELINE}])
        if request.url.path in ('/rest/v1/catalog_items', '/rest/v1/material_prices'):
            return httpx.Response(200, json=[])
        if request.url.path == '/functions/v1/pdf-archive/upload':
            self.bridge_calls.append(request)
            return self.bridge_response(request)
        if request.url.path == '/functions/v1/pdf-archive/fetch':
            self.fetch_calls.append(request)
            return self.fetch_response(request)
        return httpx.Response(404)

    def _drain_archive_executor(self):
        self.store.archive_executor.shutdown(wait=True)
        self.store.archive_executor = ThreadPoolExecutor(max_workers=1, thread_name_prefix='pdf-archive')

    def _drain_job_executor(self):
        self.store.executor.shutdown(wait=True)
        self.store.executor = ThreadPoolExecutor(max_workers=1)

    def test_retains_deduplicated_pdf_with_uploader_metadata_and_survives_job_delete(self):
        raw = make_pdf('M12 Cable 1000mm')
        digest = hashlib.sha256(raw).hexdigest()
        channel = pipeline.load_channel('gpt')
        with patch.object(self.store, 'run', return_value=None):
            res1 = self.client.post(
                '/api/ai-quote',
                headers={'Authorization': 'Bearer eng-1'},
                data={
                    'drawings': (io.BytesIO(raw), '客户图纸A.pdf'),
                    'modelKey': 'gpt',
                    'quantity': '10',
                    'mode': 'bom',
                },
                content_type='multipart/form-data',
            )
            self.assertEqual(res1.status_code, 202, res1.get_json())
            job_id = res1.get_json()['id']
            self._drain_job_executor()

            # Second upload with identical PDF by another user creates second traceability row, single file on disk
            self.store.submit(
                'eng-2',
                [type('U', (), {'filename': '重复图纸B.pdf', 'stream': io.BytesIO(raw), 'read': lambda self: self.stream.read()})()],
                'gpt', channel, 'high', '', 1, 'bom', pipeline.BASELINE,
                actor_meta={'name': '李工', 'email': 'eng2@example.invalid', 'role': 'engineer'},
            )
            self._drain_job_executor()

        originals = list((self.directory / 'originals').glob('*.pdf'))
        self.assertEqual(len(originals), 1)
        self.assertEqual(originals[0].name, f'{digest}.pdf')
        self.assertEqual(originals[0].read_bytes(), raw)

        # Cancel and delete job: original PDF and archive metadata MUST remain
        self.assertIsNotNone(self.store.cancel('eng-1', job_id))
        self.assertEqual(self.store.delete('eng-1', job_id), 200)
        self.assertTrue(originals[0].is_file())

        eng1_list = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'list-pdf-archives'},
        )
        self.assertEqual(eng1_list.status_code, 200)
        eng1_items = eng1_list.get_json()['archives']
        self.assertEqual(len(eng1_items), 1)
        self.assertEqual(eng1_items[0]['uploaderName'], '张工')
        self.assertEqual(eng1_items[0]['uploaderEmail'], 'eng1@example.invalid')
        self.assertEqual(eng1_items[0]['uploaderRole'], 'engineer')
        self.assertEqual(eng1_items[0]['mimeType'], 'application/pdf')
        self.assertEqual(eng1_items[0]['refCode'], '客户图纸A')
        self.assertEqual(eng1_items[0]['sha256'], digest)
        self.assertTrue(eng1_items[0]['hasLocalOriginal'])

        # Admin sees both uploads
        adm_list = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer adm-1'},
            json={'action': 'list-pdf-archives'},
        )
        self.assertEqual(adm_list.status_code, 200)
        self.assertEqual(len(adm_list.get_json()['archives']), 2)

        # Eng-1 cannot download eng-2's archive row, but can download own
        eng2_archive_id = next(item['id'] for item in adm_list.get_json()['archives'] if item['uploaderUserId'] == 'eng-2')
        forbidden = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'download-original', 'archiveId': eng2_archive_id},
        )
        self.assertEqual(forbidden.status_code, 404)

        ok = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'download-original', 'archiveId': eng1_items[0]['id']},
        )
        self.assertEqual(ok.status_code, 200)
        self.assertEqual(ok.mimetype, 'application/pdf')
        self.assertEqual(ok.data, raw)

    def test_retains_jpg_and_png_originals_with_real_mime_and_download_headers(self):
        jpg_bytes = make_image_bytes('JPEG', (200, 40, 40))
        png_bytes = make_image_bytes('PNG', (40, 180, 90))
        jpg_hash = hashlib.sha256(jpg_bytes).hexdigest()
        png_hash = hashlib.sha256(png_bytes).hexdigest()

        with patch.object(self.store, 'run', return_value=None):
            res = self.client.post(
                '/api/ai-quote',
                headers={'Authorization': 'Bearer eng-1'},
                data={
                    'drawings': [
                        (io.BytesIO(jpg_bytes), '实物照片.jpeg'),
                        (io.BytesIO(png_bytes), '线序图.png'),
                    ],
                    'modelKey': 'gpt',
                    'quantity': '5',
                    'mode': 'bom',
                },
                content_type='multipart/form-data',
            )
            self.assertEqual(res.status_code, 202, res.get_json())
            self._drain_job_executor()

        jpg_file = self.directory / 'originals' / f'{jpg_hash}.jpg'
        png_file = self.directory / 'originals' / f'{png_hash}.png'
        self.assertTrue(jpg_file.is_file())
        self.assertTrue(png_file.is_file())
        self.assertEqual(jpg_file.read_bytes(), jpg_bytes)
        self.assertEqual(png_file.read_bytes(), png_bytes)

        listed = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'list-pdf-archives'},
        ).get_json()['archives']
        by_name = {item['originalName']: item for item in listed}
        self.assertEqual(by_name['实物照片.jpeg']['mimeType'], 'image/jpeg')
        self.assertEqual(by_name['线序图.png']['mimeType'], 'image/png')

        dl_jpg = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'download-original', 'archiveId': by_name['实物照片.jpeg']['id']},
        )
        self.assertEqual(dl_jpg.status_code, 200)
        self.assertEqual(dl_jpg.mimetype, 'image/jpeg')
        self.assertEqual(dl_jpg.data, jpg_bytes)

        dl_png = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'download-original', 'archiveId': by_name['线序图.png']['id']},
        )
        self.assertEqual(dl_png.status_code, 200)
        self.assertEqual(dl_png.mimetype, 'image/png')
        self.assertEqual(dl_png.data, png_bytes)

    def test_filters_archives_and_enforces_isolation(self):
        pdf_bytes = make_pdf('Filter Test')
        png_bytes = make_image_bytes('PNG')
        channel = pipeline.load_channel('gpt')
        with patch.object(self.store, 'run', return_value=None), patch.object(self.store, 'run_bom_job', return_value=None):
            res_quote = self.client.post(
                '/api/ai-quote',
                headers={'Authorization': 'Bearer eng-1'},
                data={'drawings': (io.BytesIO(pdf_bytes), 'A100_报价.pdf'), 'modelKey': 'gpt', 'quantity': '2', 'mode': 'bom'},
                content_type='multipart/form-data',
            )
            self.assertEqual(res_quote.status_code, 202)
            quote_job_id = res_quote.get_json()['id']
            self.store.submit_bom_job(
                'eng-2',
                [type('U', (), {'filename': 'B200_图纸.png', 'stream': io.BytesIO(png_bytes), 'read': lambda self: self.stream.read()})()],
                '', 'gpt', channel, 'high', 'fast', None, None,
                external_project_no='PRJ-200',
                actor_meta={'name': '李工', 'email': 'eng2@example.invalid', 'role': 'engineer'},
            )
            self._drain_job_executor()

        # Engineer cannot see eng-2 records even when filtering by source=ai_bom or query
        eng1_bom = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'list-pdf-archives', 'source': 'ai_bom'},
        )
        self.assertEqual(eng1_bom.status_code, 200)
        self.assertEqual(eng1_bom.get_json()['archives'], [])

        # Invalid source / status returns 400
        bad_source = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer adm-1'},
            json={'action': 'list-pdf-archives', 'source': 'invalid'},
        )
        self.assertEqual(bad_source.status_code, 400)

        # Admin filters by source, jobId, refCode, status and wildcard-escaped query
        by_job = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer adm-1'},
            json={'action': 'list-pdf-archives', 'jobId': quote_job_id},
        ).get_json()['archives']
        self.assertEqual(len(by_job), 1)
        self.assertEqual(by_job[0]['originalName'], 'A100_报价.pdf')

        by_ref = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer adm-1'},
            json={'action': 'list-pdf-archives', 'refCode': 'PRJ-200', 'status': 'pending'},
        ).get_json()['archives']
        self.assertEqual(len(by_ref), 1)
        self.assertEqual(by_ref[0]['originalName'], 'B200_图纸.png')

        by_query = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer adm-1'},
            json={'action': 'list-pdf-archives', 'query': '李工'},
        ).get_json()['archives']
        self.assertEqual(len(by_query), 1)
        self.assertEqual(by_query[0]['refCode'], 'PRJ-200')

        wildcard = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer adm-1'},
            json={'action': 'list-pdf-archives', 'query': '%'},
        ).get_json()['archives']
        self.assertEqual(wildcard, [])

    def test_syncs_pdf_to_bridge_when_secret_is_configured_and_records_internal_bom_caller(self):
        raw = make_pdf('Internal BOM Drawing')
        with patch.dict(os.environ, {'PDF_ARCHIVE_SECRET': 'bridge-secret-123'}):
            with patch.object(self.store, 'run_bom_job', return_value=None):
                res = self.client.post(
                    '/api/internal/bom',
                    headers={'X-Internal-Token': 'internal-test-token-123456', 'X-Caller-Id': 'crm-ai'},
                    data={'drawings': (io.BytesIO(raw), 'crm-drawing.pdf'), 'externalProjectNo': 'PRJ-9001'},
                    content_type='multipart/form-data',
                )
                self.assertEqual(res.status_code, 202, res.get_json())
            self._drain_archive_executor()

        self.assertEqual(len(self.bridge_calls), 1)
        self.assertEqual(self.bridge_calls[0].headers['x-pdf-archive-secret'], 'bridge-secret-123')
        body_text = self.bridge_calls[0].content.decode('utf-8', errors='ignore')
        self.assertIn('"mimeType": "application/pdf"', body_text)
        items = self.store.list_pdf_archives('internal:crm-ai', is_admin=True)
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]['source'], 'internal_bom')
        self.assertEqual(items[0]['refCode'], 'PRJ-9001')
        self.assertEqual(items[0]['uploaderRole'], 'internal:crm-ai')
        self.assertEqual(items[0]['archiveStatus'], 'archived')
        self.assertEqual(items[0]['remoteFileId'], 'gdrive-file-1')

    def test_requeue_on_startup_and_admin_retry_endpoint(self):
        raw = make_pdf('Retry Test Drawing')
        with patch.object(self.store, 'run', return_value=None):
            res = self.client.post(
                '/api/ai-quote',
                headers={'Authorization': 'Bearer eng-1'},
                data={'drawings': (io.BytesIO(raw), 'retry.pdf'), 'modelKey': 'gpt', 'quantity': '1', 'mode': 'bom'},
                content_type='multipart/form-data',
            )
            self.assertEqual(res.status_code, 202)
            self._drain_job_executor()

        item = self.store.list_pdf_archives('eng-1')[0]
        # Engineer cannot trigger retry-pdf-archives
        denied = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer eng-1'},
            json={'action': 'retry-pdf-archives'},
        )
        self.assertEqual(denied.status_code, 403)

        # Admin gets 400 when bridge is unconfigured
        unconfigured = self.client.post(
            '/api/ai-quote',
            headers={'Authorization': 'Bearer adm-1'},
            json={'action': 'retry-pdf-archives'},
        )
        self.assertEqual(unconfigured.status_code, 400)

        # Exhaust attempts -> startup requeue skips it, manual admin retry resets attempts and succeeds
        with self.store.connection() as conn:
            conn.execute(
                "UPDATE ai_quote_pdf_archives SET archive_status='failed', attempts=?, last_error='timeout' WHERE id=?",
                (pdf_archive.MAX_ARCHIVE_ATTEMPTS, item['id']),
            )
        with patch.dict(os.environ, {'PDF_ARCHIVE_SECRET': 'bridge-secret-123'}):
            self.assertEqual(self.store.requeue_pending_archives(), 0)
            retry_res = self.client.post(
                '/api/ai-quote',
                headers={'Authorization': 'Bearer adm-1'},
                json={'action': 'retry-pdf-archives', 'archiveId': item['id']},
            )
            self.assertEqual(retry_res.status_code, 200)
            self.assertEqual(retry_res.get_json(), {'queued': 1})
            self._drain_archive_executor()

        updated = self.store.list_pdf_archives('adm-1', is_admin=True)[0]
        self.assertEqual(updated['archiveStatus'], 'archived')
        self.assertEqual(updated['attempts'], 1)

        # Restart with a pending record under max attempts -> automatically requeued
        with self.store.connection() as conn:
            conn.execute(
                "UPDATE ai_quote_pdf_archives SET archive_status='failed', attempts=1, last_error='transient' WHERE id=?",
                (item['id'],),
            )
        reset_store()
        with patch.dict(os.environ, {'PDF_ARCHIVE_SECRET': 'bridge-secret-123'}):
            restarted = JobStore(self.directory)
            reset_store(restarted)
            restarted.archive_executor.shutdown(wait=True)
            restarted.archive_executor = ThreadPoolExecutor(max_workers=1, thread_name_prefix='pdf-archive')
            after_restart = restarted.list_pdf_archives('adm-1', is_admin=True)[0]
            self.assertEqual(after_restart['archiveStatus'], 'archived')

    def test_capture_originals_keeps_supported_formats_and_rewinds_streams(self):
        class FakeUpload:
            def __init__(self, name, content):
                self.filename = name
                self.stream = io.BytesIO(content)

        raw_pdf = make_pdf()
        uploads = [
            FakeUpload('photo.PNG', b'\x89PNG\r\n\x1a\ncontent'),
            FakeUpload('a/b/doc.pdf', raw_pdf),
            FakeUpload('cam.JPEG', b'\xff\xd8\xff\xe0jpg'),
            FakeUpload('part.dwg', b'AC1027dwg'),
            FakeUpload('flat.dxf', b'0\nSECTION\n'),
            FakeUpload('notes.txt', b'ignore me'),
        ]
        captured = pdf_archive.capture_originals(uploads)
        self.assertEqual([item.original_name for item in captured], ['photo.PNG', 'doc.pdf', 'cam.JPEG', 'part.dwg', 'flat.dxf'])
        self.assertEqual([item.ext for item in captured], ['.png', '.pdf', '.jpg', '.dwg', '.dxf'])
        self.assertEqual(
            [item.mime_type for item in captured],
            ['image/png', 'application/pdf', 'image/jpeg', 'application/acad', 'application/dxf'],
        )
        self.assertEqual(uploads[1].stream.tell(), 0)
        self.assertEqual(uploads[1].stream.read(), raw_pdf)

    def test_mismatched_png_extension_is_normalized_locally_and_for_bridge_upload(self):
        png_bytes = make_image_bytes('PNG', (10, 120, 220))
        digest = hashlib.sha256(png_bytes).hexdigest()
        with patch.dict(os.environ, {'PDF_ARCHIVE_SECRET': 'bridge-secret-123'}):
            with patch.object(self.store, 'run', return_value=None):
                res = self.client.post(
                    '/api/ai-quote',
                    headers={'Authorization': 'Bearer eng-1'},
                    data={
                        'drawings': (io.BytesIO(png_bytes), '微信截图.jpg'),
                        'modelKey': 'gpt',
                        'quantity': '1',
                        'mode': 'bom',
                    },
                    content_type='multipart/form-data',
                )
                self.assertEqual(res.status_code, 202, res.get_json())
                self._drain_job_executor()
            self._drain_archive_executor()

        stored = self.directory / 'originals' / f'{digest}.png'
        self.assertTrue(stored.is_file())
        self.assertEqual(stored.read_bytes(), png_bytes)
        self.assertFalse((self.directory / 'originals' / f'{digest}.jpg').exists())

        items = self.store.list_pdf_archives('eng-1')
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]['originalName'], '微信截图.jpg')
        self.assertEqual(items[0]['mimeType'], 'image/png')

        self.assertEqual(len(self.bridge_calls), 1)
        body_text = self.bridge_calls[0].content.decode('utf-8', errors='ignore')
        self.assertIn('"mimeType": "image/png"', body_text)

    def test_detects_and_captures_pdf_with_leading_bom_and_whitespace(self):
        class FakeUpload:
            def __init__(self, name, content):
                self.filename = name
                self.stream = io.BytesIO(content)

        raw_pdf = b'\xef\xbb\xbf   \r\n' + make_pdf('BOM Header')
        self.assertEqual(pdf_archive.detect_format_from_bytes(raw_pdf), ('.pdf', 'application/pdf'))
        captured = pdf_archive.capture_originals([FakeUpload('bom.pdf', raw_pdf)])
        self.assertEqual(len(captured), 1)
        self.assertEqual(captured[0].ext, '.pdf')
        self.assertEqual(captured[0].mime_type, 'application/pdf')
        self.assertEqual(captured[0].data, raw_pdf)

    def test_download_original_falls_back_to_remote_fetch_when_local_file_missing(self):
        raw_pdf = make_pdf('Remote Fallback')
        digest = hashlib.sha256(raw_pdf).hexdigest()
        self.fetch_response = lambda request: httpx.Response(
            200,
            headers={'Content-Type': 'application/pdf'},
            content=raw_pdf,
        )
        with patch.dict(os.environ, {'PDF_ARCHIVE_SECRET': 'bridge-secret-123'}):
            with patch.object(self.store, 'run', return_value=None):
                res = self.client.post(
                    '/api/ai-quote',
                    headers={'Authorization': 'Bearer eng-1'},
                    data={
                        'drawings': (io.BytesIO(raw_pdf), 'remote.pdf'),
                        'modelKey': 'gpt',
                        'quantity': '1',
                        'mode': 'bom',
                    },
                    content_type='multipart/form-data',
                )
                self.assertEqual(res.status_code, 202, res.get_json())
                self._drain_job_executor()
            self._drain_archive_executor()

            local_file = self.directory / 'originals' / f'{digest}.pdf'
            self.assertTrue(local_file.is_file())
            local_file.unlink()
            self.assertFalse(local_file.exists())

            item = self.store.list_pdf_archives('eng-1')[0]
            self.assertFalse(item['hasLocalOriginal'])
            self.assertEqual(item['archiveStatus'], 'archived')

            dl = self.client.post(
                '/api/ai-quote',
                headers={'Authorization': 'Bearer eng-1'},
                json={'action': 'download-original', 'archiveId': item['id']},
            )
            self.assertEqual(dl.status_code, 200)
            self.assertEqual(dl.mimetype, 'application/pdf')
            self.assertEqual(dl.data, raw_pdf)

        self.assertEqual(len(self.fetch_calls), 1)
        self.assertEqual(self.fetch_calls[0].headers['x-pdf-archive-secret'], 'bridge-secret-123')
        fetch_payload = json.loads(self.fetch_calls[0].content.decode('utf-8'))
        self.assertEqual(fetch_payload['source'], 'ai_quote')
        self.assertEqual(fetch_payload['refId'], item['jobId'])
        self.assertEqual(fetch_payload['fileIndex'], 0)
        self.assertEqual(fetch_payload['externalFileId'], 'gdrive-file-1')
