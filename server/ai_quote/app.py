"""Same-origin HTTP endpoint for internal drawing quote jobs."""
import os
import re
from pathlib import Path
from threading import Lock

import httpx
from flask import Flask, request, send_file
from werkzeug.exceptions import RequestEntityTooLarge

from . import catalog_match, pipeline
from .jobs import FAILURE_ERROR, STANDARD_NAMES, JobStore

app = Flask(__name__)
app.config.update(MAX_CONTENT_LENGTH=21 * 1024 * 1024, MAX_FORM_PARTS=16)
store_lock = Lock()
WORKBOOK_MIME = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
NOT_FOUND = {'error': '未找到该拆图任务。'}
LOGIN_EXPIRED = {'error': '登录已失效，请重新登录。'}


def get_store():
    with store_lock:
        if 'ai_quote_jobs' not in app.extensions:
            app.extensions['ai_quote_jobs'] = JobStore()
        return app.extensions['ai_quote_jobs']


def reset_store(store=None):
    """Replace the store between runs and close the previous worker pool."""
    with store_lock:
        previous = app.extensions.pop('ai_quote_jobs', None)
        if store is not None:
            app.extensions['ai_quote_jobs'] = store
    if previous is not None and previous is not store:
        previous.close()


def read_actor(authorization, include_settings=False):
    if not authorization.startswith('Bearer ') or not authorization[7:].strip():
        return None, None, ({'error': '请登录后再拆图。'}, 401)
    url = os.getenv('SUPABASE_URL', '').rstrip('/')
    public_key = os.getenv('SUPABASE_PUBLISHABLE_KEY')
    if not url or not public_key:
        return None, None, ({'error': '请先配置报价服务的 Supabase 连接。'}, 503)
    headers = {'apikey': public_key, 'Authorization': authorization}
    with httpx.Client(base_url=url, headers=headers, timeout=10) as client:
        actor = client.get('/auth/v1/user')
        if actor.status_code in (401, 403):
            return None, None, (LOGIN_EXPIRED, 401)
        actor.raise_for_status()
        user_id = actor.json()['id']
        if not isinstance(user_id, str) or not user_id.strip():
            return None, None, (LOGIN_EXPIRED, 401)
        role = client.post('/rest/v1/rpc/current_app_role', json={})
        if role.status_code in (401, 403):
            return None, None, (LOGIN_EXPIRED, 401)
        role.raise_for_status()
        if role.json() not in ('engineer', 'admin'):
            return None, None, ({'error': '仅管理员和工程师可以拆图报价。'}, 403)
        if not include_settings:
            return user_id, None, None
        return user_id, read_settings(client), None


def read_settings(client):
    response = client.get('/rest/v1/pricing_settings', params={'id': 'eq.1', 'select': 'settings'})
    response.raise_for_status()
    rows = response.json()
    if len(rows) != 1:
        raise pipeline.QuoteError('当前无法读取系统报价参数。', 503)
    return rows[0]['settings']


def authenticated_client():
    headers = {'apikey': os.environ['SUPABASE_PUBLISHABLE_KEY'],
               'Authorization': request.headers.get('Authorization', '')}
    return httpx.Client(base_url=os.environ['SUPABASE_URL'].rstrip('/'), headers=headers, timeout=10)


def fallback_settings():
    try:
        with authenticated_client() as client:
            return read_settings(client)
    except (httpx.HTTPError, ValueError, TypeError, KeyError):
        raise pipeline.QuoteError('当前无法读取系统报价参数。', 503) from None


def extended_rate_response(rates):
    return {'rates': rates, 'standardProcessNames': list(STANDARD_NAMES),
            'baselineCount': len(pipeline.BASELINE['extendedProcesses'])}


@app.after_request
def no_store(response):
    response.headers['Cache-Control'] = 'private, no-store'
    return response


@app.errorhandler(RequestEntityTooLarge)
def too_large(_error):
    return {'error': '请将文件总大小控制在 20 MB 内，最多 5 份。'}, 413


PROJECT_ACTIONS = {
    'create-project', 'list-projects', 'get-project', 'remove-project-item', 'start-project',
    'retry-project-item', 'retry-project-failed', 'rebuild-project-workbook', 'revise-project-prices',
    'cancel-project', 'delete-project', 'download-project',
}


def project_snapshot():
    with authenticated_client() as client:
        return (read_settings(client), catalog_match.fetch_catalog_prices(client),
                catalog_match.fetch_historical_bom_prices(client))


def project_action(store, user_id, action, body):
    project_id = body.get('projectId')
    job_id = body.get('jobId')
    payload = {key: value for key, value in body.items() if key not in ('action', 'projectId')}
    if action == 'create-project':
        return store.create_project(user_id, payload), 201
    if action == 'list-projects':
        limit = body.get('limit', 20)
        return {'projects': store.list_projects(user_id, max(1, min(50, limit if type(limit) is int else 20)))}
    if not isinstance(project_id, str) or not project_id:
        raise pipeline.QuoteError('请指定报价项目。', 400)
    if action in ('remove-project-item', 'retry-project-item') and (not isinstance(job_id, str) or not job_id):
        raise pipeline.QuoteError('请指定子图。', 400)
    if action == 'get-project':
        return store.get_project(user_id, project_id)
    if action == 'remove-project-item':
        return store.remove_project_item(user_id, project_id, job_id)
    if action in ('start-project', 'retry-project-item', 'retry-project-failed'):
        effort = body.get('reasoningEffort')
        if effort is not None and effort not in pipeline.REASONING_EFFORTS:
            raise pipeline.QuoteError('无效的推理强度。', 400)
        return store.start_project(user_id, project_id, project_snapshot, retry=action != 'start-project',
                                   job_id=job_id if action == 'retry-project-item' else None, effort=effort), 202
    if action == 'revise-project-prices':
        return store.revise_project(user_id, project_id, payload)
    if action == 'rebuild-project-workbook':
        return store.rebuild_project(user_id, project_id)
    if action == 'cancel-project':
        return store.cancel_project(user_id, project_id)
    if action == 'delete-project':
        return store.delete_project(user_id, project_id)
    contents, name = store.read_project_workbook(user_id, project_id)
    return send_file(contents, mimetype=WORKBOOK_MIME, as_attachment=True, download_name=name, etag=False)


def submit_project_item(user_id):
    form = request.form
    fields = ('projectId', 'clientItemId', 'itemOrder', 'partNo', 'title', 'notes', 'qtyPerSet', 'quantity', 'included')
    if any(len(form.getlist(key)) > 1 or key in request.files for key in fields):
        raise pipeline.QuoteError('子图设置不能重复提交。', 400)
    project_id = form.get('projectId', '')
    client_id = form.get('clientItemId', '').strip()
    order = form.get('itemOrder', type=int)
    per_set = form.get('qtyPerSet', '1')
    quantity = form.get('quantity', '100')
    included = form.get('included', 'true').lower()
    notes = form.get('notes', '').strip()
    if (not project_id or not 1 <= len(client_id) <= 100 or order is None or not 1 <= order <= 1000000
            or included not in ('true', 'false', '1', '0') or len(notes) > 2000
            or not re.fullmatch(r'[0-9]{1,7}', per_set) or not re.fullmatch(r'[0-9]{1,7}', quantity)
            or not 1 <= int(per_set) <= 1000000 or not 1 <= int(quantity) <= 1000000):
        raise pipeline.QuoteError('子图编号、顺序、数量或备注无效。', 400)
    files = request.files.getlist('drawings')
    if not 1 <= len(files) <= 5:
        raise pipeline.QuoteError('每个子图请上传 1 至 5 份文件。', 400)
    sizes = [part.stream.seek(0, 2) for part in files]
    if not min(sizes) or sum(sizes) > 20 * 1024 * 1024:
        raise pipeline.QuoteError('文件不能为空，总大小不能超过 20 MB。', 400)
    for part in files:
        part.stream.seek(0)
    stem = Path((files[0].filename or '图纸').replace(chr(92), '/')).stem
    default_part, separator, default_title = stem.partition('+')
    part_no = form.get('partNo', '').strip() or default_part
    title = form.get('title', '').strip() or (default_title if separator and default_title else stem)
    if not part_no or not title or len(part_no) > 512 or len(title) > 512:
        raise pipeline.QuoteError('请填写有效的子图图号和名称。', 400)
    metadata = (client_id, order, part_no, title, notes, int(per_set), int(quantity), included in ('true', '1'))
    return get_store().upload_project_item(user_id, project_id, files, metadata)


@app.route('/api/ai-quote', methods=['GET', 'POST', 'DELETE'])
def quote():
    payload = request.get_json(silent=True) if request.is_json else None
    body = payload if isinstance(payload, dict) else {}
    job_id = request.args.get('jobId')
    if job_id is None and isinstance(body.get('jobId'), str):
        job_id = body['jobId']
    action = request.args.get('action')
    if action is None and isinstance(body.get('action'), str):
        action = body['action']
    resource = request.args.get('resource')
    download = request.args.get('download')
    creating = (
        request.method == 'POST' and not request.is_json and not action
        and job_id is None and resource is None and download is None
    )
    project_upload = request.method == 'POST' and request.mimetype == 'multipart/form-data' and 'projectId' in request.form
    is_project_action = action in PROJECT_ACTIONS
    if (is_project_action or project_upload) and (request.method != 'POST' or request.query_string):
        return {'error': '项目操作仅支持无查询参数的 POST。'}, 400
    try:
        user_id, settings, error = read_actor(request.headers.get('Authorization', ''), creating and not project_upload)
    except pipeline.QuoteError as error:
        return {'error': str(error)}, error.status
    except (httpx.HTTPError, ValueError, TypeError, KeyError):
        return {'error': '暂时无法验证报价权限或读取系统工价。'}, 503
    if error:
        return error

    if is_project_action or project_upload:
        try:
            if project_upload:
                return submit_project_item(user_id)
            return project_action(get_store(), user_id, action, body)
        except pipeline.QuoteError as error:
            return {'error': str(error)}, error.status
        except RequestEntityTooLarge:
            raise
        except Exception as error:
            app.logger.error('AI quote project action failed (%s)', type(error).__name__)
            return {'error': FAILURE_ERROR}, 500
    if creating:
        return submit_job(user_id, settings)
    store = get_store()
    if (request.method in ('GET', 'HEAD') and job_id is None and resource == 'extended-rates') or (
        request.method == 'POST' and job_id is None and action == 'list-extended-rates'
    ):
        return extended_rate_response(list(store.extended_rates().values()))
    if request.method == 'POST' and job_id is None and action == 'list':
        raw_limit = request.args.get('limit', type=int)
        if raw_limit is None and isinstance(body.get('limit'), int) and not isinstance(body.get('limit'), bool):
            raw_limit = body['limit']
        limit = max(1, min(50, raw_limit if raw_limit is not None else 20))
        return {'jobs': store.list(user_id, limit)}
    if request.method == 'POST' and job_id is None and action in ('save-extended-rates', 'reset-extended-rates'):
        try:
            rate_payload = {'rates': body.get('rates')} if 'action' in body else payload
            rates = (store.save_extended_rates(user_id, rate_payload)
                     if action == 'save-extended-rates' else store.reset_extended_rates(user_id))
            return extended_rate_response(rates)
        except pipeline.QuoteError as error:
            return {'error': str(error)}, error.status
    if request.method not in ('GET', 'HEAD') and not job_id:
        return {'error': '请指定拆图任务。'}, 400
    if request.method in ('GET', 'HEAD'):
        if job_id is None:
            limit = max(1, min(50, request.args.get('limit', 20, type=int)))
            return {'jobs': store.list(user_id, limit)}
        if download == 'workbook':
            workbook = store.read_workbook(user_id, job_id)
            if not workbook:
                return NOT_FOUND, 404
            contents, name = workbook
            return send_file(contents, mimetype=WORKBOOK_MIME, as_attachment=True,
                             download_name=name, etag=False)
        if download is not None:
            return {'error': '不支持的下载类型。'}, 400
        job = store.get(user_id, job_id)
        return job if job else (NOT_FOUND, 404)
    if request.method == 'POST':
        if action == 'get':
            job = store.get(user_id, job_id)
            return job if job else (NOT_FOUND, 404)
        if action == 'download':
            workbook = store.read_workbook(user_id, job_id)
            if not workbook:
                return NOT_FOUND, 404
            contents, name = workbook
            return send_file(contents, mimetype=WORKBOOK_MIME, as_attachment=True,
                             download_name=name, etag=False)
        if action == 'revise':
            try:
                revision_payload = {k: v for k, v in body.items() if k not in ('action', 'jobId')} if isinstance(payload, dict) else payload
                return store.revise(user_id, job_id, revision_payload, fallback_settings)
            except pipeline.QuoteError as error:
                return {'error': str(error)}, error.status
            except Exception as error:
                app.logger.error('AI quote revision failed (%s)', type(error).__name__)
                return {'error': FAILURE_ERROR}, 500
        if action == 'cancel':
            job = store.cancel(user_id, job_id)
            return job if job else (NOT_FOUND, 404)
        if action != 'delete':
            return {'error': '不支持的任务操作。'}, 400
    status = store.delete(user_id, job_id)
    if status == 409:
        return {'error': '请先取消正在进行的任务后再删除。'}, 409
    if status == 404:
        return NOT_FOUND, 404
    return {'deleted': True}


def submit_job(user_id, settings):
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
    if any(len(form.getlist(field)) > 1 or field in request.files for field in ('analysisDepth', 'criticModelKey')):
        return {'error': '分析深度和反方复核模型不能重复提交或上传为文件。'}, 400
    depth = form.get('analysisDepth', pipeline.DEFAULT_ANALYSIS_DEPTH)
    critic_key = form.get('criticModelKey', pipeline.DEFAULT_CRITIC_MODEL_KEY)
    if depth not in pipeline.ANALYSIS_DEPTHS or critic_key not in pipeline.CRITIC_MODEL_KEYS:
        return {'error': '请选择有效的分析深度和反方复核模型。'}, 400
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
        critic = None
        if depth == 'deep':
            critic = channel if critic_key == 'same' else pipeline.load_channel(critic_key)
        store = get_store()
        with authenticated_client() as client:
            catalog = catalog_match.fetch_catalog_prices(client)
            historical = catalog_match.fetch_historical_bom_prices(client)
        return store.submit(
            user_id, files, model_keys[0], channel, reasoning_effort, notes, quantity, mode, settings,
            catalog, store.extended_rates(), analysis_depth=depth, critic_model_key=critic_key,
            critic_channel=critic, historical_prices=historical,
        ), 202
    except pipeline.QuoteError as error:
        return {'error': str(error)}, error.status
    except Exception as error:
        # Do not log user input, model responses or request headers.
        app.logger.error('AI quote failed (%s)', type(error).__name__)
        return {'error': FAILURE_ERROR}, 500
