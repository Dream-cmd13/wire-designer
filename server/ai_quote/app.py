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
    files = request.files.getlist('drawings')
    form = request.form
    model_keys = form.getlist('modelKey')
    if len(model_keys) != 1 or model_keys[0] not in ('gemini', 'gpt') or 'modelKey' in request.files:
        return {'error': '请选择一个分析模型（Gemini 或 GPT）。'}, 400
    efforts = form.getlist('reasoningEffort')
    if len(efforts) > 1 or 'reasoningEffort' in request.files:
        return {'error': '推理强度不能重复提交或上传为文件。'}, 400
    reasoning_effort = (efforts[0].strip() if efforts else '') or pipeline.DEFAULT_REASONING_EFFORT
    if reasoning_effort not in pipeline.REASONING_EFFORTS:
        return {'error': '请选择有效的推理强度档位。'}, 400
    if any(len(form.getlist(field)) > 1 or field in request.files for field in ('notes', 'quantity', 'mode')):
        return {'error': '补充说明、订单数量和报价模式不能重复提交或上传为文件。'}, 400
    notes = form.get('notes', '').strip()
    quantity = form.get('quantity', type=int)
    mode = form.get('mode')
    if not 1 <= len(files) <= 5 or not quantity or not 1 <= quantity <= 1000000:
        return {'error': '请上传 1 至 5 份图纸，订单数量为 1 至 1000000 的整数。'}, 400
    if len(notes) > 2000 or mode not in ('estimate', 'bom'):
        return {'error': '请检查报价模式，补充说明最多 2000 字。'}, 400
    sizes = [upload.stream.seek(0, 2) for upload in files]
    if not min(sizes) or sum(sizes) > 20 * 1024 * 1024:
        return {'error': '文件不能为空，总大小不能超过 20 MB。'}, 400
    for upload in files:
        upload.stream.seek(0)
    try:
        channel = pipeline.load_channel(model_keys[0])
    except pipeline.QuoteError as error:
        return {'error': str(error)}, error.status
    if not busy.acquire(blocking=False):
        return {'error': '正在处理另一份图纸，请稍后再试。'}, 429
    try:
        with tempfile.TemporaryDirectory(prefix='ai_quote_') as folder:
            pages = pipeline.render_pages(files, Path(folder))
            pricing = mode == 'estimate'
            drawing = pipeline.extract(pages, notes, quantity, pricing, channel, reasoning_effort)
            result, workbook = pipeline.build_quote(
                drawing, pages, notes, quantity, pricing, settings, channel.label, reasoning_effort)
            return {**result, 'workbook': base64.b64encode(workbook).decode('ascii')}
    except pipeline.QuoteError as error:
        return {'error': str(error)}, error.status
    except Exception as error:
        # Do not log user input, model responses or request headers.
        app.logger.error('AI quote failed (%s)', type(error).__name__)
        return {'error': '报价生成或校验失败，请联系管理员检查服务。'}, 500
    finally:
        busy.release()
