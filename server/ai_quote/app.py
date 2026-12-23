"""Same-origin HTTP endpoint for internal drawing quote jobs."""
import hmac
import os
import re
import time
from pathlib import Path
from threading import Lock
from uuid import uuid4

import httpx
from flask import Flask, request, send_file, g, has_request_context
from werkzeug.exceptions import RequestEntityTooLarge

from . import observability as obs
from . import bom_extract, catalog_match, diag, pdf_archive, pipeline
from .jobs import (
    BOM_FAILURE_ERROR,
    FAILURE_ERROR,
    STANDARD_NAMES,
    JobStore,
    build_run_metrics,
    normalize_external_project_no,
)


class QuoteApp(Flask):
    def log_exception(self, exc_info):
        record_exception(exc_info[1])


app = QuoteApp(__name__)
app.logger.addFilter(lambda record: not record.exc_info and not record.exc_text and
                     record.msg in ('AI quote project action failed (%s)', 'AI quote revision failed (%s)',
                                    'AI quote failed (%s)', 'Internal BOM request failed (%s)',
                                    'User BOM request failed (%s)', 'User BOM auth verification failed (%s)'))
app.config.update(MAX_CONTENT_LENGTH=21 * 1024 * 1024, MAX_FORM_PARTS=16)
store_lock = Lock()
WORKBOOK_MIME = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
NOT_FOUND = {'error': '未找到该拆图任务。'}
LOGIN_EXPIRED = {'error': '登录已失效，请重新登录。'}
SUPABASE_AUTH_TIMEOUT = 15
SUPABASE_AUTH_RETRY_ATTEMPTS = 3
SUPABASE_AUTH_RETRY_BACKOFF = 0.25


def output():
    with store_lock:
        store = app.extensions.get('ai_quote_jobs')
        if store is not None:
            return getattr(store, 'sink', None)
        if 'pre_store_events' not in app.extensions:
            app.extensions['pre_store_events'] = obs.acquire(obs.preferred(), pre=True)
        return app.extensions['pre_store_events']


obs.install_server_handler(output)


def record_exception(error):
    if not getattr(g, 'reported', False):
        g.reported = True
        obs.unhandled(error, 'http', 'request')


@app.before_request
def begin_request():
    g.started = obs.clock()
    g.verified_role = 'engineer'
    g.route = {'quote': 'public', 'internal_bom': 'internal'}.get(request.endpoint, 'unmatched')
    internal = g.route == 'internal'
    g.observation = obs.update(sink=obs.safe(output), request_id=obs.new_id(), job_id=None,
                               project_id=None, actor=None, stage=None, call_id=None, code=None,
                               entry='internal' if internal else 'login', file_count=None, degraded=False,
                               action='unknown', job_kind='bom' if internal else 'quote')


@app.teardown_request
def end_request(_error):
    if (token := g.pop('observation', None)) is not None:
        obs.reset(token)


def identify(user):
    if has_request_context():
        g.verified_user = user
        store = app.extensions.get('ai_quote_jobs')
        if store is not None:
            obs.update(actor=obs.safe(lambda: obs.actor(store.salt, user)))


def set_action(action):
    if action not in obs.ACTIONS:
        action = 'unknown'
    trigger = ('download' if action.startswith('download') else 'revise' if action.startswith('revise')
               else 'rebuild' if action.startswith('rebuild') else 'worker')
    obs.update(action=action, trigger=trigger)


def auth_failure(step, status, code, *, attempt=1, upstream=None, error=None, delay=None, start=None):
    obs.mark(code)
    obs.emit('auth_event', 'rejected' if delay is None else 'degraded', step=step, attempt=attempt,
             upstream_status=upstream, mapped_status=status, error_code=code, error=error,
             delay_ms=delay, start=start)



def get_store():
    with store_lock:
        if 'ai_quote_jobs' not in app.extensions:
            app.extensions['ai_quote_jobs'] = JobStore()
        store = app.extensions['ai_quote_jobs']
        previous = app.extensions.pop('pre_store_events', None)
    if has_request_context():
        obs.update(sink=getattr(store, 'sink', None))
        if user := getattr(g, 'verified_user', None):
            identify(user)
    obs.release(previous)
    return store


def reset_store(store=None):
    """Replace the store between runs and close the previous worker pool."""
    with store_lock:
        previous = app.extensions.pop('ai_quote_jobs', None)
        early = app.extensions.pop('pre_store_events', None)
        if store is not None:
            app.extensions['ai_quote_jobs'] = store
    obs.release(early)
    if previous is not None and previous is not store:
        previous.close()


def current_actor_meta():
    if not has_request_context():
        return None
    meta = getattr(g, 'verified_actor_meta', None)
    return dict(meta) if isinstance(meta, dict) else None


def read_actor(authorization, include_settings=False):
    if not authorization.startswith('Bearer ') or not authorization[7:].strip():
        auth_failure('bearer', 401, 'auth_bearer')
        return None, None, ({'error': '请登录后再拆图。'}, 401)
    url = os.getenv('SUPABASE_URL', '').rstrip('/')
    public_key = os.getenv('SUPABASE_PUBLISHABLE_KEY')
    if not url or not public_key:
        auth_failure('config', 503, 'auth_config')
        return None, None, ({'error': '请先配置报价服务的 Supabase 连接。'}, 503)
    headers = {'apikey': public_key, 'Authorization': authorization}
    attempts = max(1, int(SUPABASE_AUTH_RETRY_ATTEMPTS))
    for attempt in range(attempts):
        start, step, upstream = obs.clock(), 'user', None
        try:
            with httpx.Client(base_url=url, headers=headers, timeout=SUPABASE_AUTH_TIMEOUT) as client:
                actor = client.get('/auth/v1/user')
                upstream = actor.status_code
                if actor.status_code in (401, 403):
                    auth_failure(step, 401, 'auth_user', attempt=attempt+1, upstream=upstream, start=start)
                    return None, None, (LOGIN_EXPIRED, 401)
                actor.raise_for_status()
                actor_json = actor.json()
                user_id = actor_json['id']
                if not isinstance(user_id, str) or not user_id.strip() or user_id.startswith('internal:'):
                    auth_failure(step, 401, 'auth_invalid', attempt=attempt+1, upstream=upstream, start=start)
                    return None, None, (LOGIN_EXPIRED, 401)
                step, upstream = 'role', None
                role = client.post('/rest/v1/rpc/current_app_role', json={})
                upstream = role.status_code
                if role.status_code in (401, 403):
                    auth_failure(step, 401, 'auth_role', attempt=attempt+1, upstream=upstream, start=start)
                    return None, None, (LOGIN_EXPIRED, 401)
                role.raise_for_status()
                role_value = role.json()
                if role_value not in ('engineer', 'admin'):
                    auth_failure(step, 403, 'auth_role_denied', attempt=attempt+1, upstream=upstream, start=start)
                    return None, None, ({'error': '仅管理员和工程师可以拆图报价。'}, 403)
                if has_request_context():
                    g.verified_role = role_value
                    raw_meta = actor_json.get('user_metadata') if isinstance(actor_json.get('user_metadata'), dict) else {}
                    actor_name = next(
                        (str(raw_meta[key]).strip() for key in ('full_name', 'name', 'display_name')
                         if isinstance(raw_meta.get(key), str) and raw_meta[key].strip()),
                        '',
                    )
                    actor_email = actor_json.get('email') if isinstance(actor_json.get('email'), str) else ''
                    g.verified_actor_meta = {'name': actor_name, 'email': actor_email.strip(), 'role': role_value}
                identify(user_id)
                settings = None
                if include_settings:
                    step, upstream = 'settings', None
                    settings = read_settings(client)
                if attempt:
                    obs.update(code=None)
                    obs.emit('auth_event', step=step, attempt=attempt+1, recovered=True, start=start)
                return user_id, settings, None
        except httpx.TransportError as error:
            retry = attempt + 1 < attempts
            delay = max(0, SUPABASE_AUTH_RETRY_BACKOFF * (attempt + 1))
            auth_failure(step, 503, 'auth_transport', attempt=attempt+1, error=error,
                         delay=int(delay * 1000) if retry else None, start=start)
            if not retry:
                raise
            if delay:
                time.sleep(delay)
        except (httpx.HTTPError, ValueError, TypeError, KeyError, pipeline.QuoteError) as error:
            code = 'settings_rows' if isinstance(error, pipeline.QuoteError) else (
                'auth_http' if isinstance(error, httpx.HTTPError) else 'auth_structure')
            auth_failure(step, 503, code, attempt=attempt+1, error=error, start=start,
                         upstream=error.response.status_code if isinstance(error, httpx.HTTPStatusError) else upstream)
            raise


def read_settings(client):
    response = client.get('/rest/v1/pricing_settings', params={'id': 'eq.1', 'select': 'settings'})
    response.raise_for_status()
    rows = response.json()
    if len(rows) != 1:
        obs.mark('settings_rows')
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
    except (httpx.HTTPError, ValueError, TypeError, KeyError) as error:
        obs.emit('dependency_event', 'failed', dep='settings', op='fallback', error=error,
                 error_code=obs.mark('settings_fallback'), mapped_status=503)
        raise pipeline.QuoteError('当前无法读取系统报价参数。', 503) from None


def extended_rate_response(rates):
    return {'rates': rates, 'standardProcessNames': list(STANDARD_NAMES),
            'baselineCount': len(pipeline.BASELINE['extendedProcesses'])}


@app.after_request
def no_store(response):
    response.headers['Cache-Control'] = 'private, no-store'
    response.headers['X-Request-Id'] = obs.capture_context().request_id or ''
    if not getattr(g, 'ended', False):
        g.ended = True
        obs.safe(lambda: obs.http_end(g.route, request.method, response.status_code, request.content_length, g.started))
    return response


@app.errorhandler(RequestEntityTooLarge)
def too_large(_error):
    return {'error': '请将文件总大小控制在 20 MB 内，最多 5 份。'}, 413


PRICING_ACTIONS = {'get-model-pricing', 'save-model-pricing'}


def model_pricing(action, body):
    editable = g.verified_role == 'admin'
    if action == 'save-model-pricing' and not editable:
        return {'error': '仅管理员可修改模型单价配置。'}, 403
    root = get_store().directory
    if action == 'get-model-pricing':
        if body.keys() != {'action'}:
            return {'error': '模型单价查询参数无效。'}, 400
        return dict(pricing=obs.safe(lambda: diag.read_pricing(root)), canEdit=editable,
                    defaults=dict(currency='CNY', pricing_version='v1', by_channel={}))
    try:
        if body.keys() != {'action', 'pricing'}:
            raise ValueError
        return dict(pricing=diag.write_pricing(root, body['pricing']), canEdit=True)
    except ValueError:
        return {'error': '模型单价格式无效，请检查币种、版本及各通道单价。'}, 400
    except OSError:
        return {'error': '无法保存模型单价，请检查配置文件和目录权限。'}, 503


def with_run_metrics(user_id, detail):
    # Only decorate public detail responses after BOM purity checks and ownership checks.
    if not isinstance(detail, dict) or 'id' not in detail or user_id.startswith('internal:'):
        return detail
    store = get_store()
    pricing = obs.safe(lambda: diag.read_pricing(store.directory))
    fields = 'id,usage_json,started_at,finished_at'
    with store.connection() as connection:
        def metrics(row):
            return obs.safe(lambda: build_run_metrics(row, pricing))

        table = 'ai_quote_projects' if 'items' in detail else 'ai_quote_jobs'
        row = connection.execute(f'SELECT {fields} FROM {table} WHERE id=? AND user_id=?',
                                 (detail['id'], user_id)).fetchone()
        detail['runMetrics'] = metrics(row)
        if 'items' in detail:
            rows = connection.execute(f'SELECT {fields} FROM ai_quote_jobs WHERE project_id=? AND user_id=?',
                                      (detail['id'], user_id))
            children = {item['id']: metrics(item) for item in rows}
            for item in detail['items']:
                item['runMetrics'] = children.get(item['id'])
    return detail


PROJECT_ACTIONS = {
    'create-project', 'list-projects', 'get-project', 'remove-project-item', 'start-project',
    'retry-project-item', 'retry-project-failed', 'rebuild-project-workbook', 'revise-project-prices',
    'cancel-project', 'delete-project', 'download-project',
}


def project_snapshot():
    with authenticated_client() as client:
        try:
            settings = read_settings(client)
        except Exception as error:
            obs.emit('dependency_event', 'failed', dep='settings', op='snapshot', error=error,
                     error_code=obs.mark('settings_read'))
            raise
        return (settings, catalog_match.fetch_catalog_prices(client),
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
        obs.mark('http_duplicate')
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
    obs.update(file_count=len(files))
    if not 1 <= len(files) <= 5:
        obs.mark('http_file_count' if not 1 <= len(files) <= 5 else 'http_parameters')
        raise pipeline.QuoteError('每个子图请上传 1 至 5 份文件。', 400)
    sizes = [part.stream.seek(0, 2) for part in files]
    if not min(sizes) or sum(sizes) > 20 * 1024 * 1024:
        obs.mark('http_file_size')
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
    return get_store().upload_project_item(user_id, project_id, files, metadata, actor_meta=current_actor_meta())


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
    user_bom_upload = (request.method == 'POST' and request.mimetype == 'multipart/form-data'
                       and 'bom' in request.form.getlist('channel'))
    is_user_bom_action = action in USER_BOM_ACTIONS or (
        isinstance(body.get('action'), str) and body['action'] in USER_BOM_ACTIONS
    )
    if action in PRICING_ACTIONS:
        if request.method != 'POST' or request.query_string or not request.is_json:
            return {'error': '模型单价操作仅支持无查询参数的 JSON POST。'}, 400
        set_action(action)
    if is_user_bom_action or user_bom_upload:
        obs.update(job_kind='bom')
        set_action(('upload-project-item' if project_upload else 'create') if user_bom_upload else
                   action[4:] if action in USER_BOM_ACTIONS else 'unknown')
        return user_bom(user_bom_upload, action, body)
    is_project_action = action in PROJECT_ACTIONS
    if project_upload or creating:
        set_action('upload-project-item' if project_upload else 'create')
    elif request.method in ('GET', 'HEAD'):
        set_action(('list-extended-rates' if resource == 'extended-rates' else 'list') if job_id is None else
                   'download' if download == 'workbook' else 'get' if download is None else 'unknown')
    elif request.method == 'DELETE':
        set_action('delete')
    elif action in PROJECT_ACTIONS | {'get', 'list', 'download', 'revise', 'cancel', 'delete',
                                      'get-page', 'list-revisions', 'list-pdf-archives', 'download-original',
                                      'retry-pdf-archives',
                                      'list-extended-rates', 'save-extended-rates', 'reset-extended-rates'}:
        set_action(action)
    if (is_project_action or project_upload) and (request.method != 'POST' or request.query_string):
        return {'error': '项目操作仅支持无查询参数的 POST。'}, 400
    if action in ('get-page', 'list-revisions', 'list-pdf-archives', 'download-original', 'retry-pdf-archives') and (request.method != 'POST' or request.query_string):
        return {'error': '该操作仅支持无查询参数的 POST。'}, 400
    try:
        user_id, settings, error = read_actor(request.headers.get('Authorization', ''), creating and not project_upload)
    except pipeline.QuoteError as error:
        if code := obs.code_of(error, None):
            obs.mark(code)
        return {'error': str(error)}, error.status
    except (httpx.HTTPError, ValueError, TypeError, KeyError):
        return {'error': '暂时无法验证报价权限或读取系统工价。'}, 503
    if error:
        return error

    identify(user_id)
    if action in PRICING_ACTIONS:
        if user_id.startswith('internal:'):
            return LOGIN_EXPIRED, 401
        return model_pricing(action, body)
    if is_project_action or project_upload:
        try:
            if project_upload:
                return submit_project_item(user_id)
            result = project_action(get_store(), user_id, action, body)
            if action in ('get-project', 'revise-project-prices', 'rebuild-project-workbook', 'cancel-project'):
                return with_run_metrics(user_id, result)
            return result
        except pipeline.QuoteError as error:
            if code := obs.code_of(error, None):
                obs.mark(code)
            return {'error': str(error)}, error.status
        except RequestEntityTooLarge:
            raise
        except Exception as error:
            record_exception(error)
            app.logger.error('AI quote project action failed (%s)', obs.exception_type(error, request.headers.get('Authorization', '').removeprefix('Bearer '), request.headers.get('X-Internal-Token')))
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
    if request.method == 'POST' and action == 'list-pdf-archives':
        raw_limit = body.get('limit', 50)
        if type(raw_limit) is not int:
            return {'error': '列表数量必须为整数。'}, 400
        filters = {}
        for key in ('source', 'jobId', 'projectId', 'refCode', 'query', 'status'):
            value = body.get(key)
            if value is not None:
                if not isinstance(value, str) or len(value) > 200:
                    return {'error': '原件筛选参数无效。'}, 400
                filters[key] = value
        try:
            archives = store.list_pdf_archives(
                user_id,
                is_admin=getattr(g, 'verified_role', '') == 'admin',
                limit=raw_limit,
                source=filters.get('source'),
                job_id=filters.get('jobId'),
                project_id=filters.get('projectId'),
                ref_code=filters.get('refCode'),
                query=filters.get('query'),
                status=filters.get('status'),
            )
            return {'archives': archives}
        except pipeline.QuoteError as error:
            if code := obs.code_of(error, None):
                obs.mark(code)
            return {'error': str(error)}, error.status
    if request.method == 'POST' and job_id is None and action == 'download-original':
        archive_id = body.get('archiveId')
        if not isinstance(archive_id, str) or not archive_id.strip():
            return {'error': '请指定原件归档记录。'}, 400
        found = store.read_pdf_original(user_id, archive_id, is_admin=getattr(g, 'verified_role', '') == 'admin')
        if not found:
            return {'error': '未找到该原件。'}, 404
        contents, name, mime_type = found
        return send_file(contents, mimetype=mime_type, as_attachment=True, download_name=name, etag=False)
    if request.method == 'POST' and job_id is None and action == 'retry-pdf-archives':
        if getattr(g, 'verified_role', '') != 'admin':
            return {'error': '仅管理员可触发原件归档补传。'}, 403
        if pdf_archive.remote_archive_config() is None:
            return {'error': '未配置远端原件归档服务。'}, 400
        archive_id = body.get('archiveId')
        if archive_id is not None:
            if not isinstance(archive_id, str) or not archive_id.strip():
                return {'error': '原件归档记录 ID 无效。'}, 400
            archive_id = archive_id.strip()
        result = store.retry_pdf_archives(archive_id)
        if result is None:
            return {'error': '未找到该原件归档记录。'}, 404
        return result
    if request.method == 'POST' and job_id is None and action in ('save-extended-rates', 'reset-extended-rates'):
        try:
            rate_payload = {'rates': body.get('rates')} if 'action' in body else payload
            rates = (store.save_extended_rates(user_id, rate_payload)
                     if action == 'save-extended-rates' else store.reset_extended_rates(user_id))
            return extended_rate_response(rates)
        except pipeline.QuoteError as error:
            if code := obs.code_of(error, None):
                obs.mark(code)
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
        return with_run_metrics(user_id, job) if job else (NOT_FOUND, 404)
    if request.method == 'POST':
        if action == 'get':
            job = store.get(user_id, job_id)
            return with_run_metrics(user_id, job) if job else (NOT_FOUND, 404)
        if action == 'download':
            workbook = store.read_workbook(user_id, job_id)
            if not workbook:
                return NOT_FOUND, 404
            contents, name = workbook
            return send_file(contents, mimetype=WORKBOOK_MIME, as_attachment=True,
                             download_name=name, etag=False)
        if action == 'get-page':
            page_index = body.get('pageIndex')
            if type(page_index) is not int:
                return {'error': '页码必须为整数。'}, 400
            try:
                page = store.read_page(user_id, job_id, page_index, kind='quote')
            except pipeline.QuoteError as error:
                if code := obs.code_of(error, None):
                    obs.mark(code)
                return {'error': str(error)}, error.status
            if not page:
                return NOT_FOUND, 404
            contents, name = page
            return send_file(contents, mimetype='image/png', as_attachment=False,
                             download_name=name, etag=False)
        if action == 'list-revisions':
            revisions = store.list_revisions(user_id, job_id, kind='quote')
            return revisions if revisions is not None else (NOT_FOUND, 404)
        if action == 'revise':
            try:
                revision_payload = {k: v for k, v in body.items() if k not in ('action', 'jobId')} if isinstance(payload, dict) else payload
                return with_run_metrics(user_id, store.revise(user_id, job_id, revision_payload, fallback_settings))
            except pipeline.QuoteError as error:
                if code := obs.code_of(error, None):
                    obs.mark(code)
                return {'error': str(error)}, error.status
            except Exception as error:
                record_exception(error)
                app.logger.error('AI quote revision failed (%s)', obs.exception_type(error, request.headers.get('Authorization', '').removeprefix('Bearer '), request.headers.get('X-Internal-Token')))
                return {'error': FAILURE_ERROR}, 500
        if action == 'cancel':
            job = store.cancel(user_id, job_id)
            return with_run_metrics(user_id, job) if job else (NOT_FOUND, 404)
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
    obs.update(file_count=len(files))
    form = request.form
    model_keys = form.getlist('modelKey')
    if len(model_keys) != 1 or model_keys[0] not in ('gemini', 'gpt') or 'modelKey' in request.files:
        return {'error': '请选择一个分析模型（Gemini 或 GPT）。'}, 400
    efforts = form.getlist('reasoningEffort')
    if len(efforts) > 1 or 'reasoningEffort' in request.files:
        obs.mark('http_duplicate')
        return {'error': '推理强度不能重复提交或上传为文件。'}, 400
    reasoning_effort = (efforts[0].strip() if efforts else '') or pipeline.DEFAULT_REASONING_EFFORT
    if reasoning_effort not in pipeline.REASONING_EFFORTS:
        return {'error': '请选择有效的推理强度档位。'}, 400
    if any(len(form.getlist(field)) > 1 or field in request.files for field in ('notes', 'quantity', 'mode')):
        obs.mark('http_duplicate')
        return {'error': '补充说明、订单数量和报价模式不能重复提交或上传为文件。'}, 400
    if any(len(form.getlist(field)) > 1 or field in request.files for field in ('analysisDepth', 'criticModelKey')):
        obs.mark('http_duplicate')
        return {'error': '分析深度和反方复核模型不能重复提交或上传为文件。'}, 400
    depth = form.get('analysisDepth', pipeline.DEFAULT_ANALYSIS_DEPTH)
    critic_key = form.get('criticModelKey', pipeline.DEFAULT_CRITIC_MODEL_KEY)
    if depth not in pipeline.ANALYSIS_DEPTHS or critic_key not in pipeline.CRITIC_MODEL_KEYS:
        return {'error': '请选择有效的分析深度和反方复核模型。'}, 400
    notes = form.get('notes', '').strip()
    quantity = form.get('quantity', type=int)
    mode = form.get('mode')
    if not 1 <= len(files) <= 5 or not quantity or not 1 <= quantity <= 1000000:
        obs.mark('http_file_count' if not 1 <= len(files) <= 5 else 'http_parameters')
        return {'error': '请上传 1 至 5 份图纸，订单数量为 1 至 1000000 的整数。'}, 400
    if len(notes) > 2000 or mode not in ('estimate', 'bom'):
        return {'error': '请检查报价模式，补充说明最多 2000 字。'}, 400
    sizes = [upload.stream.seek(0, 2) for upload in files]
    if not min(sizes) or sum(sizes) > 20 * 1024 * 1024:
        obs.mark('http_file_size')
        return {'error': '文件不能为空，总大小不能超过 20 MB。'}, 400
    for upload in files:
        upload.stream.seek(0)
    try:
        channel = pipeline.load_channel(model_keys[0])
        critic = None
        if depth == 'deep':
            critic = channel if critic_key == 'same' else pipeline.load_channel(critic_key)
        obs.selection(model_keys[0], critic_key, channel, critic, depth)
        store = get_store()
        with authenticated_client() as client:
            catalog = catalog_match.fetch_catalog_prices(client)
            historical = catalog_match.fetch_historical_bom_prices(client)
        return store.submit(
            user_id, files, model_keys[0], channel, reasoning_effort, notes, quantity, mode, settings,
            catalog, store.extended_rates(), analysis_depth=depth, critic_model_key=critic_key,
            critic_channel=critic, historical_prices=historical, actor_meta=current_actor_meta(),
        ), 202
    except pipeline.QuoteError as error:
        if code := obs.code_of(error, None):
            obs.mark(code)
        return {'error': str(error)}, error.status
    except Exception as error:
        # Do not log user input, model responses or request headers.
        record_exception(error)
        app.logger.error('AI quote failed (%s)', obs.exception_type(error, request.headers.get('Authorization', '').removeprefix('Bearer '), request.headers.get('X-Internal-Token')))
        return {'error': FAILURE_ERROR}, 500

INTERNAL_JOB_ACTIONS = {'revise-job', 'list-jobs', 'get-job', 'cancel-job', 'delete-job', 'get-page', 'list-revisions'}
INTERNAL_PROJECT_ACTIONS = PROJECT_ACTIONS - {
    'rebuild-project-workbook', 'revise-project-prices', 'download-project',
}
USER_BOM_ACTIONS = {f'bom-{action}' for action in INTERNAL_JOB_ACTIONS | INTERNAL_PROJECT_ACTIONS}


def user_bom(upload, action, body):
    try:
        if request.method != 'POST' or request.query_string:
            raise pipeline.QuoteError('BOM 接口仅支持无查询参数的 POST。', 400)
        try:
            user_id, _, error = read_actor(request.headers.get('Authorization', ''), include_settings=False)
        except (httpx.HTTPError, ValueError, TypeError, KeyError) as error:
            app.logger.warning('User BOM auth verification failed (%s)', obs.exception_type(error, request.headers.get('Authorization', '').removeprefix('Bearer '), request.headers.get('X-Internal-Token')))
            raise pipeline.QuoteError('暂时无法验证登录权限，请稍后再试。', 503) from None
        if error:
            return error
        if user_id.startswith('internal:'):
            return LOGIN_EXPIRED, 401
        identify(user_id)
        if upload:
            return internal_bom_upload(user_id, allow_channel_field=True)
        result = internal_bom_action(user_id, {**body, 'action': action.removeprefix('bom-')})
        if action in ('bom-get-job', 'bom-revise-job', 'bom-cancel-job', 'bom-get-project', 'bom-cancel-project'):
            return with_run_metrics(user_id, result)
        return result
    except pipeline.QuoteError as error:
        if code := obs.code_of(error, None):
            obs.mark(code)
        return {'error': str(error)}, error.status
    except RequestEntityTooLarge:
        raise
    except Exception as error:
        record_exception(error)
        app.logger.error('User BOM request failed (%s)', obs.exception_type(error, request.headers.get('Authorization', '').removeprefix('Bearer '), request.headers.get('X-Internal-Token')))
        return {'error': BOM_FAILURE_ERROR}, 500


def read_internal_caller():
    token = os.getenv('AI_QUOTE_INTERNAL_TOKEN', '').strip()
    if not re.fullmatch(r'[!-~]{16,}', token):
        auth_failure('config', 503, 'auth_config')
        raise pipeline.QuoteError('内部 BOM 服务尚未配置。', 503)
    provided = request.headers.get('X-Internal-Token', '')
    if not re.fullmatch(r'[!-~]+', provided) or not hmac.compare_digest(token, provided):
        auth_failure('internal_token', 401, 'auth_internal_token')
        raise pipeline.QuoteError('内部 BOM 服务令牌无效。', 401)
    caller_id = request.headers.get('X-Caller-Id', 'crm-ai')
    if not re.fullmatch(r'[A-Za-z0-9_.-]{1,64}', caller_id):
        auth_failure('caller_id', 400, 'auth_caller_id')
        raise pipeline.QuoteError('调用方标识无效。', 400)
    if has_request_context():
        g.verified_actor_meta = {'name': caller_id, 'email': '', 'role': f'internal:{caller_id}'}
    return f'internal:{caller_id}'


def internal_bom_upload(user_id, *, allow_channel_field=False):
    form = request.form
    project_upload = 'projectId' in form
    set_action('upload-project-item' if project_upload else 'create')
    fields = {'notes'}
    if allow_channel_field:
        fields.add('channel')
    if project_upload:
        fields.update(('projectId', 'clientItemId', 'itemOrder', 'partNo', 'title', 'qtyPerSet', 'quantity', 'included'))
    else:
        fields.update(('modelKey', 'analysisDepth', 'criticModelKey', 'reasoningEffort', 'bypassCache', 'externalProjectNo'))
        if form.get('bypassCache', 'false') not in ('true', 'false'):
            raise pipeline.QuoteError('强制重新识图参数无效。', 400)
    if (set(form) - fields or set(request.files) - {'drawings'}
            or any(len(form.getlist(field)) > 1 for field in fields)):
        obs.mark('http_duplicate')
        raise pipeline.QuoteError('上传参数无效或重复。', 400)
    files = request.files.getlist('drawings')
    notes = form.get('notes', '').strip()
    obs.update(file_count=len(files))
    if not 1 <= len(files) <= 5 or len(notes) > 2000:
        obs.mark('http_file_count' if not 1 <= len(files) <= 5 else 'http_parameters')
        raise pipeline.QuoteError('请上传 1 至 5 份图纸，补充说明最多 2000 字。', 400)
    sizes = [upload.stream.seek(0, 2) for upload in files]
    if not min(sizes) or sum(sizes) > 20 * 1024 * 1024:
        obs.mark('http_file_size')
        raise pipeline.QuoteError('文件不能为空，总大小不能超过 20 MB。', 400)
    for upload in files:
        upload.stream.seek(0)
    if project_upload:
        project_id = form['projectId']
        client_id = form.get('clientItemId', '').strip() or uuid4().hex
        order = form.get('itemOrder')
        per_set = form.get('qtyPerSet', '1')
        quantity = form.get('quantity', '100')
        included = form.get('included', 'true').lower()
        numbers = (per_set, quantity) if order is None else (per_set, quantity, order)
        if (not project_id.strip() or len(client_id) > 100 or included not in ('true', 'false', '1', '0')
                or not all(re.fullmatch(r'[0-9]{1,7}', value) and 1 <= int(value) <= 1000000 for value in numbers)):
            raise pipeline.QuoteError('子图编号、顺序或数量无效。', 400)
        stem = Path((files[0].filename or '图纸').replace(chr(92), '/')).stem
        default_part, separator, default_title = stem.partition('+')
        part_no = form.get('partNo', '').strip() or default_part
        title = form.get('title', '').strip() or (default_title if separator and default_title else stem)
        if not 1 <= len(part_no) <= 512 or not 1 <= len(title) <= 512:
            raise pipeline.QuoteError('请填写有效的子图图号和名称。', 400)
        metadata = (client_id, int(order) if order is not None else None, part_no, title,
                    notes, int(per_set), int(quantity), included in ('true', '1'))
        return get_store().upload_bom_project_item(user_id, project_id, files, metadata, actor_meta=current_actor_meta())

    model_key = form.get('modelKey', 'auto')
    depth = form.get('analysisDepth', 'smart')
    critic_key = form.get('criticModelKey', 'auto')
    effort = form.get('reasoningEffort', 'high')
    external_project_no = normalize_external_project_no(form.get('externalProjectNo'))
    if (model_key not in ('auto', 'gemini', 'gpt') or depth not in bom_extract.ANALYSIS_DEPTHS
            or critic_key not in ('auto', *pipeline.CRITIC_MODEL_KEYS) or effort not in pipeline.REASONING_EFFORTS):
        raise pipeline.QuoteError('分析模型、深度或推理强度无效。', 400)
    channel, critic = bom_extract.resolve_models(model_key, depth, critic_key)
    return get_store().submit_bom_job(
        user_id, files, notes, channel.key, channel, effort, depth, critic.key if critic else None, critic,
        selection=(model_key, critic_key), bypass_cache=form.get('bypassCache') == 'true',
        external_project_no=external_project_no, actor_meta=current_actor_meta(),
    ), 202


def internal_bom_action(user_id, body):
    action = body.get('action')
    if not isinstance(action, str) or action not in INTERNAL_JOB_ACTIONS | INTERNAL_PROJECT_ACTIONS:
        raise pipeline.QuoteError('不支持的 BOM 操作。', 400)
    set_action(action)
    if action == 'revise-job':
        try:
            revision = bom_extract.parse_revision({k: v for k, v in body.items() if k != 'action'})
        except pipeline.QuoteError as error:
            obs.emit('revision_event', 'rejected', scope='bom_job', reason='parameters',
                     error_code=obs.mark('revision_invalid'), mapped_status=error.status)
            raise
        return get_store().revise_bom_job(user_id, revision)
    if action == 'create-project':
        return get_store().create_bom_project(user_id, {key: value for key, value in body.items() if key != 'action'}), 201
    if action in ('list-jobs', 'list-projects'):
        allowed = {'limit', 'externalProjectNo'}
    elif action == 'get-page':
        allowed = {'jobId', 'pageIndex'}
    elif action in INTERNAL_JOB_ACTIONS:
        allowed = {'jobId'}
    else:
        allowed = {'projectId'}
        if action in ('remove-project-item', 'retry-project-item'):
            allowed.add('jobId')
        if action in ('start-project', 'retry-project-item', 'retry-project-failed'):
            allowed.update(('reasoningEffort', 'bypassCache'))
            if (type(body.get('bypassCache', False)) is not bool
                    or action != 'start-project' and body.get('bypassCache') is False):
                raise pipeline.QuoteError('强制重新识图参数无效，重试必须重新识图。', 400)
    if body.keys() - allowed - {'action'}:
        raise pipeline.QuoteError('BOM 操作包含未知参数。', 400)
    limit = body.get('limit', 20)
    if type(limit) is not int:
        raise pipeline.QuoteError('列表数量必须为整数。', 400)
    limit = max(1, min(50, limit))
    store = get_store()
    job_id, project_id = body.get('jobId'), body.get('projectId')
    if action == 'list-jobs':
        ext_no = normalize_external_project_no(body.get('externalProjectNo'), allow_blank=False)
        return {'jobs': store.list_bom_jobs(user_id, limit, external_project_no=ext_no)}
    if action == 'list-projects':
        ext_no = normalize_external_project_no(body.get('externalProjectNo'), allow_blank=False)
        return {'projects': store.list_bom_projects(user_id, limit, external_project_no=ext_no)}
    if action in INTERNAL_JOB_ACTIONS or action in ('remove-project-item', 'retry-project-item'):
        if not isinstance(job_id, str) or not job_id.strip():
            raise pipeline.QuoteError('请指定 BOM 任务或子图。', 400)
    if action in INTERNAL_JOB_ACTIONS:
        if action == 'get-page':
            page_index = body.get('pageIndex')
            if type(page_index) is not int:
                raise pipeline.QuoteError('页码必须为整数。', 400)
            page = store.read_page(user_id, job_id, page_index, kind='bom')
            if page is None:
                return NOT_FOUND, 404
            contents, name = page
            return send_file(contents, mimetype='image/png', as_attachment=False,
                             download_name=name, etag=False)
        if action == 'list-revisions':
            revisions = store.list_revisions(user_id, job_id, kind='bom')
            return revisions if revisions is not None else (NOT_FOUND, 404)
        if action == 'delete-job':
            status = store.delete_bom_job(user_id, job_id)
            if status == 409:
                raise pipeline.QuoteError('请先取消正在进行的任务后再删除。', 409)
            return {'deleted': True} if status == 200 else (NOT_FOUND, 404)
        job = (store.get_bom_job if action == 'get-job' else store.cancel_bom_job)(user_id, job_id)
        return job if job is not None else (NOT_FOUND, 404)
    if not isinstance(project_id, str) or not project_id.strip():
        raise pipeline.QuoteError('请指定 BOM 项目。', 400)
    if action == 'get-project':
        return store.get_bom_project(user_id, project_id)
    if action == 'remove-project-item':
        return store.remove_bom_project_item(user_id, project_id, job_id)
    if action == 'cancel-project':
        return store.cancel_bom_project(user_id, project_id)
    if action == 'delete-project':
        return store.delete_bom_project(user_id, project_id)
    effort = body.get('reasoningEffort')
    if 'reasoningEffort' in body and effort not in pipeline.REASONING_EFFORTS:
        raise pipeline.QuoteError('无效的推理强度。', 400)
    return store.start_bom_project(
        user_id, project_id, retry=action != 'start-project',
        job_id=job_id if action == 'retry-project-item' else None, effort=effort,
        bypass_cache=body.get('bypassCache', False),
    ), 202


@app.post('/api/internal/bom', provide_automatic_options=False)
def internal_bom():
    try:
        if request.query_string:
            raise pipeline.QuoteError('BOM 接口仅支持无查询参数的 POST。', 400)
        user_id = read_internal_caller()
        identify(user_id)
        if request.mimetype == 'multipart/form-data':
            return internal_bom_upload(user_id)
        body = request.get_json(silent=True) if request.is_json else None
        if not isinstance(body, dict):
            raise pipeline.QuoteError('请提交图纸表单或有效的 JSON 操作。', 400)
        return internal_bom_action(user_id, body)
    except pipeline.QuoteError as error:
        if code := obs.code_of(error, None):
            obs.mark(code)
        return {'error': str(error)}, error.status
    except RequestEntityTooLarge:
        raise
    except Exception as error:
        record_exception(error)
        app.logger.error('Internal BOM request failed (%s)', obs.exception_type(error, request.headers.get('Authorization', '').removeprefix('Bearer '), request.headers.get('X-Internal-Token')))
        return {'error': BOM_FAILURE_ERROR}, 500
