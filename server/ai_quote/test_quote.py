import base64
import io
import json
import os
from unittest import TestCase
from unittest.mock import patch

import fitz
import httpx
import openpyxl
from PIL import Image

from server.ai_quote.app import app, busy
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


class QuoteTest(TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.role = 'engineer'
        self.result = {
            'title': '试算', 'lengthMm': 750, 'manualReview': False,
            'bomItems': [{'category': '线材', 'spec': '=1+1', 'unit': 'M', 'netQty': 0.75, 'cutQty': 0.8,
                          'colorOrCode': '黑', 'brand': '未指定', 'customerSupplied': False, 'note': '图 1', 'unitPrice': 2}],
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
        self.model = self.enterContext(patch('httpx.post', side_effect=self.respond))

    def database(self, request):
        if request.url.path == '/rest/v1/rpc/current_app_role':
            return httpx.Response(200, json=self.role)
        self.assertEqual(request.url.path, '/rest/v1/pricing_settings')
        settings = {**BASELINE['formulaDefaults'], 'laborRates': {'裁线': '0.12'},
                    'finishingLaborRates': BASELINE['finishingByLengthMm']}
        return httpx.Response(200, json=[{'settings': settings}])

    def respond(self, url, **kwargs):
        if url == 'https://gemini.invalid/v1/messages':
            return httpx.Response(200, request=httpx.Request('POST', url), json={
                'type': 'message', 'role': 'assistant', 'stop_reason': 'end_turn',
                'content': [{'type': 'text', 'text': json.dumps(self.result)}]})
        self.assertEqual(url, 'https://gpt.invalid/v1/responses')
        output = {'type': 'output_text', 'text': json.dumps(self.result)}
        return httpx.Response(200, request=httpx.Request('POST', url), json={
            'status': 'completed', 'output': [{'type': 'message', 'content': [output]}]})

    def submit(self, **changes):
        return self.client.post('/api/ai-quote', headers={'Authorization': 'Bearer test'}, data={
            'drawings': [image()], 'quantity': '100', 'mode': 'estimate', 'modelKey': 'gpt', **changes,
        })

    def test_image_only_uses_system_rates_and_rounds_unit_first(self):
        result = self.submit()
        self.assertEqual(result.status_code, 200, result.json.get('error'))
        self.assertEqual(result.json['totals'], {'unitPrice': '2.58', 'totalPrice': '258.00'})
        self.assertEqual(result.json['labor'][0]['rate'], 0.12)
        self.assertEqual(result.json['materials'][0]['confidence'], 'C')
        book = openpyxl.load_workbook(io.BytesIO(base64.b64decode(result.json['workbook'])))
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
        result = self.submit(drawings=[pdf(2), image()], notes='改 800 mm')
        self.assertEqual(result.status_code, 200, result.json.get('error'))
        body = self.model.call_args.kwargs['json']
        self.assertEqual(body['model'], 'gpt-test')
        self.assertFalse(body['store'])
        content = body['input'][0]['content']
        self.assertIn('改 800 mm', content[0]['text'])
        self.assertEqual(len(content), 4)
        self.assertIsNone(result.json['totals'])
        book = openpyxl.load_workbook(io.BytesIO(base64.b64decode(result.json['workbook'])))
        self.assertEqual(len(book['原始图纸']._images), 3)
        self.assertIn('补充要求：改 800 mm', [cell.value for row in book.worksheets[0] for cell in row])
        self.assertEqual(sum(cell.value == '待核价' for row in book.worksheets[1] for cell in row), 4)

    def test_alternating_models_share_pricing_and_label_each_workbook(self):
        for mode in ('estimate', 'bom'):
            for key, name in [('gemini', 'Gemini'), ('gpt', 'GPT')]:
                with self.subTest(key=key, mode=mode):
                    self.model.reset_mock()
                    result = self.submit(modelKey=key, mode=mode, drawings=[pdf(2)], notes='核对两页')
                    self.assertEqual(result.status_code, 200, result.json.get('error'))
                    self.model.assert_called_once()
                    label = f'{name} ({key}-test)'
                    self.assertEqual(result.json['model'], label)
                    self.assertEqual(result.json['reasoningEffort'], 'high')
                    book = openpyxl.load_workbook(io.BytesIO(base64.b64decode(result.json['workbook'])))
                    sheet_values = [cell.value for row in book.worksheets[0] for cell in row]
                    self.assertIn(label, sheet_values)
                    self.assertIn('high', sheet_values)
                    self.assertEqual(len(book['原始图纸']._images), 2)
                    self.assertEqual(result.json['labor'][0]['rate'], 0.12)
                    self.assertEqual(result.json['totals'], {'unitPrice': '2.58', 'totalPrice': '258.00'}
                                     if mode == 'estimate' else None)
                    self.assertEqual(result.json['materials'][0]['unitPrice'], 2 if mode == 'estimate' else None)
                    request = self.model.call_args.kwargs
                    headers = httpx.Headers(request['headers'])
                    self.assertEqual(headers['authorization'], f'Bearer mock-{key}')
                    body = request['json']
                    self.assertEqual(body['model'], f'{key}-test')
                    self.assertNotIn('laborRates', json.dumps(body))
                    if key == 'gemini':
                        self.assertIn('anthropic-version', headers)
                        self.assertIn('bomItems', body['system'])
                        self.assertFalse(body.get('stream', False))
                        self.assertEqual(body['thinking'], {'type': 'adaptive'})
                        self.assertEqual(body['output_config'], {'effort': 'high'})
                        content = body['messages'][0]['content']
                        self.assertIn('核对两页', content[0]['text'])
                        self.assertEqual(len(content), 3)
                        for block in content[1:]:
                            self.assertEqual(block['type'], 'image')
                            self.assertEqual(block['source']['media_type'], 'image/png')
                            self.assertTrue(base64.b64decode(block['source']['data']).startswith(b'\x89PNG'))
                    else:
                        self.assertEqual(body['reasoning'], {'effort': 'high'})
                        self.assertTrue(body['text']['format']['strict'])
                        self.assertEqual(len(body['input'][0]['content']), 3)

    def test_reasoning_effort_options_and_validation(self):
        for key in ('gemini', 'gpt'):
            for effort in ('none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'):
                with self.subTest(key=key, effort=effort):
                    self.model.reset_mock()
                    result = self.submit(modelKey=key, reasoningEffort=effort)
                    self.assertEqual(result.status_code, 200, result.json.get('error'))
                    self.assertEqual(result.json['reasoningEffort'], effort)
                    body = self.model.call_args.kwargs['json']
                    if key == 'gemini':
                        self.assertEqual(body['thinking'], {'type': 'adaptive'})
                        self.assertEqual(body['output_config'], {'effort': effort})
                    else:
                        self.assertEqual(body['reasoning'], {'effort': effort})
                    book = openpyxl.load_workbook(io.BytesIO(base64.b64decode(result.json['workbook'])))
                    self.assertIn(effort, [cell.value for row in book.worksheets[0] for cell in row])
        self.model.reset_mock()
        for invalid in ('ultra', ['low', 'high'], (io.BytesIO(b'x'), 'effort.txt')):
            with self.subTest(invalid=invalid):
                self.assertEqual(self.submit(reasoningEffort=invalid).status_code, 400)
        self.model.assert_not_called()

    def test_only_selected_channel_is_required(self):
        with patch.dict(os.environ, AI_QUOTE_GPT_API_KEY='', AI_QUOTE_GEMINI_AUTH='x-api-key'):
            self.assertEqual(self.submit().status_code, 503)
            self.model.assert_not_called()
            self.assertEqual(self.submit(modelKey='gemini').status_code, 200)
            headers = httpx.Headers(self.model.call_args.kwargs['headers'])
            self.assertEqual(headers['x-api-key'], 'mock-gemini')
            self.assertNotIn('authorization', headers)
        with patch.dict(os.environ, AI_QUOTE_GEMINI_ENDPOINT='http://example.invalid'):
            self.assertEqual(self.submit(modelKey='gemini').status_code, 503)
            self.assertEqual(self.submit().status_code, 200)
        self.assertEqual(self.model.call_count, 2)

    def test_invalid_selection_and_busy_do_not_call_model(self):
        for key in (None, '', 'unknown', ['gpt', 'gemini'], ['gpt', 'gpt']):
            with self.subTest(key=key):
                self.assertEqual(self.submit(modelKey=key).status_code, 400)
        with busy:
            self.assertEqual(self.submit(modelKey='gemini').status_code, 429)
        self.model.assert_not_called()

    def test_upstream_failures_do_not_retry_or_return_raw_errors(self):
        request = httpx.Request('POST', 'https://example.invalid')
        for key in ('gemini', 'gpt'):
            for failure, status in [(httpx.ReadTimeout('private detail'), 504),
                                    (httpx.Response(429, text='private detail', request=request), 502),
                                    (httpx.Response(200, text='private detail', request=request), 502)]:
                with self.subTest(key=key, status=status):
                    self.model.reset_mock()
                    self.model.side_effect = [failure]
                    result = self.submit(modelKey=key)
                    self.assertEqual(result.status_code, status)
                    self.assertNotIn('private detail', result.json['error'])
                    self.assertNotIn('workbook', result.json)
                    self.model.assert_called_once()

    def test_truncated_response_is_rejected_even_if_json_is_valid(self):
        for key in ('gemini', 'gpt'):
            with self.subTest(key=key):
                request = httpx.Request('POST', 'https://example.invalid')
                body = self.respond(os.environ[f'AI_QUOTE_{key.upper()}_ENDPOINT']).json()
                if key == 'gemini':
                    body['stop_reason'] = 'max_tokens'
                else:
                    body['status'] = 'incomplete'
                self.model.reset_mock()
                self.model.side_effect = [httpx.Response(200, json=body, request=request)]
                result = self.submit(modelKey=key)
                self.assertEqual(result.status_code, 502)
                self.assertNotIn('workbook', result.json)
                self.model.assert_called_once()

    def test_conflicting_error_or_missing_message_identity_blocks_quote(self):
        for key, field in [('gemini', 'error'), ('gpt', 'error'), ('gemini', 'role'), ('gemini', 'type')]:
            with self.subTest(key=key, field=field):
                response = self.respond(os.environ[f'AI_QUOTE_{key.upper()}_ENDPOINT'])
                body = response.json()
                if field == 'error':
                    body['error'] = {'message': 'private detail'}
                else:
                    del body[field]
                self.model.reset_mock()
                self.model.side_effect = [httpx.Response(200, json=body, request=response.request)]
                result = self.submit(modelKey=key)
                self.assertEqual(result.status_code, 502)
                self.assertNotIn('workbook', result.json)
                self.assertNotIn('private detail', result.json['error'])
                self.model.assert_called_once()

    def test_inconsistent_usage_rejected_for_both_models(self):
        self.result['bomItems'][0]['cutQty'] = 0.2
        for key in ('gemini', 'gpt'):
            self.assertEqual(self.submit(modelKey=key).status_code, 422)

    def test_bom_only(self):
        result = self.submit(mode='bom')
        self.assertIsNone(result.json['materials'][0]['unitPrice'])
        self.assertIsNone(result.json['totals'])

    def test_missing_prices(self):
        self.result['bomItems'][0]['unitPrice'] = None
        result = self.submit()
        self.assertIsNone(result.json['totals'])

    def test_long_wire(self):
        self.result['lengthMm'] = 5100
        result = self.submit()
        self.assertIsNone(result.json['totals'])
        self.assertIn('5 米', result.json['questions'][0])

    def test_model_cannot_set_local_file_paths(self):
        self.result['sources'] = [{'path': 'not-allowed'}]
        self.assertEqual(self.submit().status_code, 422)

    def test_anonymous_and_sales_denied(self):
        self.assertEqual(self.client.post('/api/ai-quote').status_code, 401)
        self.role = 'sales'
        self.assertEqual(self.submit().status_code, 403)
        self.model.assert_not_called()

    def test_rejects_too_many_pages(self):
        self.assertEqual(self.submit(drawings=[pdf(7)]).status_code, 422)
        self.model.assert_not_called()

    def test_rejects_invalid_files(self):
        self.assertEqual(self.submit(drawings=[(io.BytesIO(b'bad'), 'bad.png')]).status_code, 422)
        self.model.assert_not_called()

    def test_requires_drawing(self):
        self.assertEqual(self.submit(drawings=[], notes='仅文字').status_code, 400)
        self.model.assert_not_called()
