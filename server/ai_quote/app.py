"""Same-origin, stateless HTTP endpoint for the internal drawing evaluation tab."""
import base64
import os
import tempfile
from pathlib import Path
from threading import Lock

import httpx
from flask import Flask, request
from werkzeug.exceptions import RequestEntityTooLarge

from . import pipeline

app = Flask(__name__)
app.config.update(MAX_CONTENT_LENGTH=21 * 1024 * 1024, MAX_FORM_PARTS=12)
# PyMuPDF cannot share a process across concurrent rendering threads.
busy = Lock()


def read_settings(authorization):
    url = os.getenv('SUPABASE_URL', '').rstrip('/')
    public_key = os.getenv('SUPABASE_PUBLISHABLE_KEY')
    if not url or not public_key:
        return None, ({'error': '请先配置报价服务的 Supabase 连接。'}, 503)
    headers = {'apikey': public_key, 'Authorization': authorization}
    with httpx.Client(base_url=url, headers=headers, timeout=10) as client:
        role = client.post('/rest/v1/rpc/current_app_role', json={})
        if role.status_code in (401, 403):
            return None, ({'error': '登录已失效，请重新登录。'}, 401)
        role.raise_for_status()
        if role.json() not in ('engineer', 'admin'):
            return None, ({'error': '仅管理员和工程师可以拆图报价。'}, 403)
        response = client.get('/rest/v1/pricing_settings', params={'id': 'eq.1', 'select': 'settings'})
        response.raise_for_status()
        rows = response.json()
        if len(rows) != 1:
            return None, ({'error': '当前无法读取系统报价参数。'}, 503)
        return rows[0]['settings'], None


@app.after_request
def no_store(response):
    response.headers['Cache-Control'] = 'private, no-store'
    return response


@app.errorhandler(RequestEntityTooLarge)
def too_large(_error):
    return {'error': '请将文件总大小控制在 20 MB 内，最多 5 份。'}, 413


@app.post('/api/ai-quote')
def quote():
    auth = request.headers.get('Authorization', '')
    if not auth.startswith('Bearer ') or not auth[7:].strip():
        return {'error': '请登录后再拆图。'}, 401
    try:
        settings, error = read_settings(auth)
    except (httpx.HTTPError, ValueError, TypeError, KeyError):
        return {'error': '暂时无法验证报价权限或读取系统工价。'}, 503
    if error:
        return error
    if not os.getenv('OPENAI_API_KEY'):
        return {'error': '尚未配置云端模型，请联系管理员。'}, 503
    files = request.files.getlist('drawings')
    notes = request.form.get('notes', '').strip()
    quantity = request.form.get('quantity', type=int)
    mode = request.form.get('mode')
    if not 1 <= len(files) <= 5 or not quantity or not 1 <= quantity <= 1000000:
        return {'error': '请上传 1 至 5 份图纸，订单数量为 1 至 1000000 的整数。'}, 400
    if len(notes) > 2000 or mode not in ('estimate', 'bom'):
        return {'error': '请检查报价模式，补充说明最多 2000 字。'}, 400
    sizes = [upload.stream.seek(0, 2) for upload in files]
    if not min(sizes) or sum(sizes) > 20 * 1024 * 1024:
        return {'error': '文件不能为空，总大小不能超过 20 MB。'}, 400
    for upload in files:
        upload.stream.seek(0)
    if not busy.acquire(blocking=False):
        return {'error': '正在处理另一份图纸，请稍后再试。'}, 429
    try:
        with tempfile.TemporaryDirectory(prefix='ai_quote_') as folder:
            pages = pipeline.render_pages(files, Path(folder))
            drawing = pipeline.extract(pages, notes, quantity, mode == 'estimate')
            result, workbook = pipeline.build_quote(drawing, pages, notes, quantity, mode == 'estimate', settings)
            return {**result, 'workbook': base64.b64encode(workbook).decode('ascii')}
    except pipeline.QuoteError as error:
        return {'error': str(error)}, 422
    except Exception as error:
        # Do not log user input, model responses or request headers.
        app.logger.error('AI quote failed (%s)', type(error).__name__)
        return {'error': '报价生成或校验失败，请联系管理员检查服务。'}, 500
    finally:
        busy.release()
