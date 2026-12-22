"""Private, tenant-scoped index of unmodified visual BOM results."""
import hashlib
import json
import logging
import os
import sqlite3
from datetime import datetime, timedelta, timezone
from urllib.parse import urlsplit

from PIL import Image

from . import observability as obs
from . import bom_extract as bom, bom_rules, pdf_extract, pipeline

logger = logging.getLogger(__name__)
VERSIONS = dict(cache=1, prompts=2, rules=1, identity=1, routing=2, render=1, roi=1, channel=1)


def digest(value):
    raw = json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(',', ':'), allow_nan=False)
    return hashlib.sha256(raw.encode()).hexdigest()


def model_key(channel):
    if channel is None:
        return None
    url = urlsplit(channel.endpoint)
    return [channel.key, channel.model, channel.auth, digest([url.scheme, url.hostname, url.port, url.path]),
            os.getenv(f'AI_QUOTE_{channel.key.upper()}_CHANNEL_VERSION', '1')]


def event_log(op, reason, error=None, evicted_count=None):
    degraded = error is not None or reason in ('metadata', 'digest', 'revalidate', 'source_changed')
    outcome = 'degraded' if degraded else 'ok' if reason in ('hit', 'completed', 'expired', 'user', 'global', 'bypass') else 'skipped'
    obs.emit('cache_event', outcome, op=op, reason=reason, error=error,
             error_code='cache_invalid' if degraded else None, evicted_count=evicted_count)



def cache_key(user, selection, channel, critic, depth, effort, notes, pages, context):
    internal = user.startswith('internal:')
    if internal and user[9:] not in os.getenv('AI_QUOTE_BOM_CACHE_CALLERS', '').split(','):
        event_log('key', 'internal')
        return None
    if not context or not selection or not all(selection) or len(context) != len(pages):
        event_log('key', 'context' if not context or len(context) != len(pages) else 'selection')
        return None
    try:
        for page, path in zip(context, pages):
            if (min(page['width'], page['height']) < 128 or page['inspectionVersion'] != 1
                    or not page['fileDigest'] or not page['inspectionDigest'] or type(page['graphicRisk']) is not bool
                    or not {'rotation', 'cropBox', 'imageCount'} <= page.keys()
                    or set(page['reasons']) - {'no_header', 'no_table', 'no_engineering_marker', 'no_text'}):
                event_log('key', 'ineligible')
                return None
            with Image.open(path) as image:
                if all(a == b for a, b in image.convert('RGB').getextrema()):
                    event_log('key', 'solid')
                    return None
        route = bom_rules.decide_routing('bom', depth, effort, context, notes,
                                         critic_key=critic.key if critic else None)
        with obs.bind_context(purpose='cache'):
            key = digest(dict(user=user, entry='internal' if internal else 'login', kind='bom',
                               policy=VERSIONS, approvals=[bom.TABLE_VERSION, bom.APPROVED_TABLES],
                               schema=[bom.BomDrawing.model_json_schema(), bom.BomAuditReview.model_json_schema()],
                               prompts=[pipeline.AUDIT, bom_rules.ENGINEERING, bom_rules.PATCH_PROMPT],
                               selection=selection, channel=model_key(channel), critic=model_key(critic),
                               notes=notes, route=route,
                               pages=[{k: v for k, v in p.items() if k not in ('elapsedMs', 'png')} for p in context],
                               rois=[entry for entry, _ in pdf_extract.load_rois(pages, context)]))
        event_log('key', 'completed')
        return key
    except (KeyError, TypeError, ValueError, OSError, ArithmeticError, AttributeError, RecursionError) as error:
        event_log('key', 'exception', error)
        return None


def eligible(result, context):
    bom.assert_pure(result)
    route, audit = result['routing'], result['audit']
    depth, effort = result['analysisDepth'], result['reasoningEffort']
    if (result['manualReview'] is not False or result['questions'] != [] or result['appliedPatches'] != []
            or result['rejectedPatches'] != [] or result['auditFindings'] != []
            or audit['overallVerdict'] != 'pass' or not isinstance(result['modelLabel'], str)):
        return False
    if (set(result) != set('title lengthMm bomItems questions techRequirements manualReview notes modelLabel '
                           'reasoningEffort analysisDepth criticModelLabel routing appliedPatches rejectedPatches '
                           'auditFindings audit'.split()) or set(audit) != {'status', 'summary', 'overallVerdict'}
            or not isinstance(result['notes'], str) or depth not in bom.ANALYSIS_DEPTHS
            or effort not in pipeline.REASONING_EFFORTS
            or any(set(m) != set(bom_rules.ITEM_FIELDS + ['sourceIndex', 'originalSpec', 'isMainMaterial',
                                                           'auditSeverity', 'auditStatus']) for m in result['bomItems'])):
        return False
    drawing = bom.drawing_from_result(result)
    report = bom_rules.run_bom_rules(drawing, result['bomItems'], page_context=context, notes=result['notes'])
    state = bom_rules.ReviewState(result['bomItems'], report, report.riskReasons, '')
    critic_label = result.get('criticModelLabel')
    critic_key = ('gemini' if isinstance(critic_label, str) and critic_label.startswith('Gemini (') else
                  'gpt' if isinstance(critic_label, str) and critic_label.startswith('GPT (') else None)
    expected = bom_rules.decide_routing('bom', depth, effort, context, result['notes'], state, drawing,
                                        critic_key=critic_key)
    reviewed = expected['criticEffort'] is not None
    expected['criticExecuted'] = reviewed
    if (report.findings or report.proposals or digest(route) != digest(expected)
            or audit['status'] != ('completed' if reviewed else 'skipped' if depth == 'fast' else 'auto_passed')
            or reviewed and (not isinstance(audit['summary'], str) or not audit['summary']
                or not isinstance(result['criticModelLabel'], str))):
        return False
    if not reviewed and (audit['summary'] is not None or result['criticModelLabel'] is not None):
        return False
    return all(m['auditSeverity'] is None and m['auditStatus'] == ('pass' if reviewed else 'not_reviewed')
               and m['style'] != 'warn' for m in result['bomItems'])


def expires():
    return (datetime.now(timezone.utc) - timedelta(days=7)).isoformat(timespec='milliseconds')


def invalidate(connection, user, key):
    if key:
        connection.execute('DELETE FROM ai_bom_result_cache WHERE user_id=? AND cache_key=?', (user, key))


def lookup(store, user, key, bypass, context, timestamp):
    if not key:
        return None
    try:
        with store.connection() as db:
            db.execute('BEGIN IMMEDIATE')
            if bypass:
                invalidate(db, user, key)
                result, reason = None, 'bypass'
            else:
                row = db.execute("""
                    SELECT j.result_json, j.meta_json FROM ai_bom_result_cache c
                    JOIN ai_quote_jobs j ON j.id=c.source_job_id AND j.user_id=c.user_id
                    WHERE c.user_id=? AND c.cache_key=? AND c.created_at>? AND j.job_kind='bom'
                    AND j.status='completed' AND j.revision_count=0
                """, (user, key, expires())).fetchone()
                result, reason = None, 'no_eligible_row'
                if row:
                    candidate, meta = json.loads(row['result_json']), json.loads(row['meta_json'])
                    if meta['cacheKey'] != key:
                        reason = 'metadata'
                    elif meta['visualDigest'] != digest(candidate):
                        reason = 'digest'
                    elif not eligible(candidate, context):
                        reason = 'revalidate'
                    else:
                        result, reason = candidate, 'hit'
                        db.execute('UPDATE ai_bom_result_cache SET last_hit_at=? WHERE user_id=? AND cache_key=?',
                                   (timestamp, user, key))
                        result['routing'].update(cacheHit=True, criticExecuted=False)
        event_log('invalidate' if bypass else 'lookup', reason)
        return result
    except Exception as error:
        event_log('invalidate' if bypass else 'lookup', 'exception', error)
        logger.info('BOM cache unavailable (lookup)')
        return None


def publish(store, row, key, context, timestamp, event):
    try:
        with store.connection() as db:
            db.execute('BEGIN IMMEDIATE')
            user = row['user_id']
            current = db.execute("""SELECT result_json,meta_json FROM ai_quote_jobs WHERE id=? AND user_id=?
                                 AND job_kind='bom' AND status='completed' AND revision_count=0""",
                                 (row['id'], user)).fetchone()
            if not current:
                event_log('publish', 'source_changed')
                return
            result, meta = json.loads(current['result_json']), json.loads(current['meta_json'])
            if meta.get('cacheKey') != key:
                event_log('publish', 'metadata')
                return
            if meta.get('visualDigest') != digest(result):
                event_log('publish', 'digest')
                return
            if not eligible(result, context):
                event_log('publish', 'ineligible')
                return
            pipeline.check_cancelled(event)
            expired = db.execute('DELETE FROM ai_bom_result_cache WHERE created_at<=?', (expires(),))
            db.execute("""INSERT INTO ai_bom_result_cache VALUES (?,?,?,?,?)
                          ON CONFLICT(user_id,cache_key) DO UPDATE SET source_job_id=excluded.source_job_id,
                          created_at=excluded.created_at,last_hit_at=excluded.last_hit_at""",
                       (user, key, row['id'], timestamp, timestamp))
            per_user = db.execute("""DELETE FROM ai_bom_result_cache WHERE rowid IN
                          (SELECT rowid FROM ai_bom_result_cache WHERE user_id=?
                           ORDER BY last_hit_at DESC, cache_key LIMIT -1 OFFSET 50)""", (user,))
            global_rows = db.execute("""DELETE FROM ai_bom_result_cache WHERE rowid IN
                          (SELECT rowid FROM ai_bom_result_cache
                           ORDER BY last_hit_at DESC, cache_key, user_id LIMIT -1 OFFSET 500)""")
            pipeline.check_cancelled(event)
        event_log('publish', 'completed')
        for reason, cursor in (('expired', expired), ('user', per_user), ('global', global_rows)):
            if cursor.rowcount > 0:
                event_log('publish', reason, evicted_count=cursor.rowcount)
    except pipeline.JobCancelled:
        raise
    except Exception as error:
        event_log('publish', 'exception', error)
        logger.info('BOM cache unavailable (publish)')


def forget(db, user, job):
    db.execute('DELETE FROM ai_bom_revisions WHERE user_id=? AND job_id=?', (user, job))
    try:
        db.execute('DELETE FROM ai_bom_result_cache WHERE user_id=? AND source_job_id=?', (user, job))
    except sqlite3.OperationalError as error:
        event_log('forget', 'exception', error)
        if 'no such table' not in str(error):
            raise
