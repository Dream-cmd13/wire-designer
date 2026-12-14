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

from server.ai_quote.app import app
from server.ai_quote.pipeline import BASELINE, MODEL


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
                                     OPENAI_API_KEY='test'))
        self.enterContext(patch('httpx.Client', return_value=httpx.Client(
            transport=httpx.MockTransport(self.database), base_url='https://example.invalid')))
        self.model = self.enterContext(patch('httpx.post', side_effect=self.respond))

    def database(self, request):
        if request.url.path == '/rest/v1/rpc/current_app_role':
            return httpx.Response(200, json=self.role)
        self.assertEqual(request.url.path, '/rest/v1/pricing_settings')
        settings = {**BASELINE['formulaDefaults'], 'laborRates': {'裁线': '0.12'},
                    'finishingLaborRates': BASELINE['finishingByLengthMm']}
        return httpx.Response(200, json=[{'settings': settings}])

    def respond(self, url, **kwargs):
        output = {'type': 'output_text', 'text': json.dumps(self.result)}
        return httpx.Response(200, request=httpx.Request('POST', url), json={
            'status': 'completed', 'output': [{'type': 'message', 'content': [output]}]})

    def submit(self, **changes):
        return self.client.post('/api/ai-quote', headers={'Authorization': 'Bearer test'}, data={
            'drawings': [image()], 'quantity': '100', 'mode': 'estimate', **changes,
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
        self.assertEqual(body['model'], MODEL)
        self.assertFalse(body['store'])
        content = body['input'][0]['content']
        self.assertIn('改 800 mm', content[0]['text'])
        self.assertEqual(len(content), 4)
        self.assertIsNone(result.json['totals'])
        book = openpyxl.load_workbook(io.BytesIO(base64.b64decode(result.json['workbook'])))
        self.assertEqual(len(book['原始图纸']._images), 3)
        self.assertIn('补充要求：改 800 mm', [cell.value for row in book.worksheets[0] for cell in row])
        self.assertEqual(sum(cell.value == '待核价' for row in book.worksheets[1] for cell in row), 4)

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
