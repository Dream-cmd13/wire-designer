"""Bounded, fail-open, local diagnostics. No Flask, database or model dependencies."""
import atexit
import contextvars
import hashlib
import hmac
import json
import logging
import math
import os
import queue
import re
import secrets
import stat
import sys
import threading
from collections import Counter
from contextlib import contextmanager, suppress
from dataclasses import dataclass, replace
from datetime import datetime, timezone
from functools import wraps
from pathlib import Path
from time import perf_counter as clock
from typing import get_args, get_origin


def utc():
    return datetime.now(timezone.utc).isoformat(timespec='milliseconds').replace('+00:00', 'Z')


BOOT = utc()
BOOT_ID = secrets.token_hex(8)
ROOT = Path(__file__).resolve().parent
MODULES = set('app jobs pipeline bom_cache bom_extract catalog_match pdf_extract pdf_archive web_search bom_rules material_identity observability'.split())
SEQ_LOCK = threading.Lock()
_seq = 0
MAX_LINE = 4096
POLL = set('get get-job get-project list list-jobs list-projects'.split())
ACTIONS = POLL | set("""create submit upload-project-item create-project remove-project-item start-project
    retry-project-item retry-project-failed rebuild-project-workbook revise-project-prices cancel-project
    delete-project download-project list-extended-rates save-extended-rates reset-extended-rates
    get-model-pricing save-model-pricing download revise cancel delete revise-job cancel-job delete-job get-page list-revisions list-pdf-archives download-original retry-pdf-archives unknown""".split())
STAGES = set('draft queued running extracting analyzing researching auditing building publishing completed failed cancelled partial_failed rendering auth revision download cleanup recovery dispatch'.split())
STATUSES = set('draft queued running completed failed partial_failed cancelled'.split())
OUTCOMES = set('ok failed rejected degraded skipped cancelled unknown'.split())
EXCEPTIONS = set("""ValueError TypeError KeyError OSError PermissionError FileNotFoundError FileExistsError
    AssertionError RuntimeError TimeoutError RecursionError MemoryError UnicodeDecodeError JSONDecodeError
    ValidationError HTTPStatusError HTTPError ReadError ConnectError ConnectTimeout ReadTimeout PoolTimeout
    WriteTimeout RemoteProtocolError TransportError RequestError TimeoutException OperationalError DatabaseError
    IntegrityError ProgrammingError InterfaceError DataError QuoteError JobCancelled StreamFailure DuplicateKey
    UnidentifiedImageError DecompressionBombError FileDataError BadZipFile CancelledError unknown""".split())
CHANNELS = {'gpt', 'gemini'}
EFFORTS = set('none minimal low medium high xhigh max'.split())
SCHEMAS = set('harness harness_audit harness_bom harness_bom_audit'.split())
REASONS = set("""missing unknown invalid config_invalid explicit auto_primary_fallback auto_critic_same fast
    no_pages legacy link size_limit prompt_truncated digest order coordinates replace cleanup io grid_check_failed
    hidden_layers no_text scan_overlay hidden_text unknown_visibility unsafe_text block_truncated no_header
    complex table_limit table_size invalid_cell slow_table no_table no_engineering_marker extraction_failed block_limit
    area clarity zoom duplicate rank dimensions single_limit total_limit count_limit quality manifest version decode
    bypass depth notes effort pages not_approved unsafe_layout header row schema rules exception internal selection
    context ineligible solid no_eligible_row metadata revalidate source_changed hit revision delete expired user global
    graphic table patch coverage length risk invalid index conflict locked evidence quantity protected frozen stale rollback
    direct cache smart visual json_decode duplicate_key pydantic recursion fence unique_object patches
    not_found status in_flight identifier items workbook_path conditional settings meta meta_type length_mismatch
    size_mismatch history invalidate recalculate parent committed parameters added idempotent order_limit move
    attempt release reserve admission dispatch submitted disabled mode matched empty partial timeout
    non_retryable max_retries delay_limit budget retry cancelled completed error truncated interrupted
    hardlink temporary restore transaction save build verify read embed publish prepare missing_image
    no_candidates filtered page_limit invalid_page format unsupported unavailable malformed config
    transport rate_limit failed file_count file_size active stage late_result callback failed_stage
    quota render open write begin commit close signal queue running finished""".split())
CODES = set("""unexpected unknown actor_unavailable sink_failure config_invalid storage_init storage_fallback
    auth_bearer auth_config auth_user auth_invalid auth_role auth_role_denied auth_settings auth_structure
    auth_transport auth_http auth_internal_token auth_caller_id settings_rows settings_fallback settings_read
    http_parameters http_duplicate http_file_count http_file_size http_too_large http_not_found http_method
    http_conflict http_unavailable http_rejected http_invalid revision_conflict revision_invalid revision_failed
    quota_user quota_global quota_internal dispatch_failed transition_lost state_unknown service_restart
    project_conflict project_order project_limit project_move project_failed project_partial job_failed
    render_open render_encrypted render_empty render_pages render_pixels render_frames render_format render_decode
    render_write render_size pdf_evidence roi_rejected cache_invalid rules_rejected critic_failed
    model_config model_http model_http_401 model_http_403 model_http_408 model_http_429 model_http_500
    model_http_502 model_http_503 model_http_504 model_http_524 model_sse_rate_limit model_sse_timeout
    model_sse_error model_transport model_connect_timeout model_read_timeout model_timeout model_queue_timeout
    model_prepare stream_truncated max_tokens_truncated incomplete_stream invalid_payload model_bad_json
    model_empty model_multiple model_text_limit model_incomplete model_invalid schema_validation
    search_http_429 search_http search_timeout search_size search_config search_failed search_partial
    catalog_failed prices_failed historical_failed dependency_failed excel_missing excel_permission excel_build
    excel_prepare excel_verify excel_save excel_read excel_embed excel_publish excel_restore excel_backup
    sqlite_busy sqlite_locked sqlite_readonly sqlite_cantopen sqlite_full sqlite_ioerr sqlite_perm sqlite_unknown
    cleanup_failed queue_depth shutdown_pending worker_exception socket_error server_other""".split())

# A field is mandatory unless it follows the separator. Unlisted fields never cross the boundary.
WORK = 'channel depth effort path page_count roi_count cache_hit critic_executed audit_status verdict manual_review bom_items finding_counts applied_count rejected_count c_grade_ratio'
PROJECT = 'item_count selected_count completed_count failed_count included_count cancelled_count critic_count critic_failures cache_hits fast_paths'
MODEL = 'channel schema_name effort'
TOKENS = ('input_tokens output_tokens cache_read_input_tokens cache_creation_input_tokens '
          'cached_tokens reasoning_tokens')
TOKEN_KEYS = TOKENS.split()
ATTEMPT_KEYS = TOKEN_KEYS + ['usage_attempts', 'missing_usage_attempts', 'connect_timeouts']
USAGE_KEYS = set(ATTEMPT_KEYS) | {'calls', 'attempts', 'model_elapsed_ms', 'queue_wait_ms', 'backoff_ms'}
LEDGERS = ('usage', 'gemini_usage', 'gpt_usage')
TERMINAL = ' usage gemini_usage gpt_usage usage_partial'
SPEC = {
    'service_boot': 'pid runtime phase gpt_configured gemini_configured search_configured auth_configured internal_configured',
    'service_init': 'storage_mode worker_count project_concurrency inflight_limit user_limit global_limit internal_limit | wal recovered_jobs recovered_projects recovery_counts',
    'actor_unavailable': '',
    'server_event': 'kind | queue_depth',
    'sink_status': 'dropped write_failures recovered',
    'http_request': 'route method action http_status | content_length file_count',
    'poll_summary': 'action window_start count max_ms',
    'auth_event': 'step | attempt upstream_status mapped_status delay_ms recovered',
    'dependency_event': 'dep | op step provider attempt upstream_status mapped_status delay_ms recovered pages rows accepted skipped hits http_status reason candidate_count queued_count query_count failed_count budget_skipped',
    'channel_selected': 'reason | requested actual requested_critic actual_critic',
    'quota_rejected': 'scope active reserved limit | op',
    'quota_event': 'scope op | active reserved limit',
    'project_item': 'reason | http_status',
    'render_completed': 'page_count | pdf_count jpg_count png_count input_bytes rendered_bytes lock_wait_ms lock_held_ms',
    'render_failed': 'page_count | pdf_count jpg_count png_count input_bytes rendered_bytes lock_wait_ms lock_held_ms failed_page',
    'pdf_evidence': 'op | page_index source_kind quality graphic_risk table_count page_count reason_codes',
    'roi_event': 'op | purpose candidate_count accepted_count rejected_count roi_bytes reason_codes',
    'bom_decision': 'path direct_reason | direct_attempted cache_hit',
    'cache_event': 'op reason | evicted_count',
    'routing_decision': 'depth | requested_effort extraction_effort critic_effort critic_executed research coverage reason_codes path',
    'rules_result': 'scope | coverage finding_counts applied_count rejected_count reject_codes cross_count price_conflicts',
    'critic_degraded': 'channel mapped_status cause_code',
    'workbook_event': 'scope trigger op | page_count output_bytes reason',
    'revision_event': 'scope reason | expected_revision current_revision new_revision missing_context mapped_status',
    'storage_event': 'op | lock_wait_ms begin_ms transaction_ms storage_mode',
    'cleanup_event': 'kind attempted removed missing failed',
    'cancel_event': 'source | future_cancelled signal_set',
    'dispatch_failed': 'scope',
    'unhandled_error': 'scope op exc_type',
    'work_queued': 'scope',
    'work_started': 'scope queue_ms',
    'stage_changed': 'scope stage_ms | previous_stage',
    'transition_lost': 'scope reason',
    'state_unknown': 'scope',
    'job_finished': 'scope status origin | failed_stage timings_ms cancel_request_id ' + WORK + TERMINAL,
    'project_finished': 'scope status origin | failed_stage timings_ms cancel_request_id ' + PROJECT + TERMINAL,
    'upstream_attempt': MODEL + ' attempt phase sent | queue_wait_ms inflight inflight_limit image_count roi_count prompt_chars payload_bytes headers_ms first_event_ms http_status mapped_status stop_reason retry_after_s body_issue upstream_request_id ' + TOKENS,
    'upstream_retry': MODEL + ' attempt reason retry_after_kind | retry_after_s backoff_s remaining_s',
    'upstream_call': MODEL + ' attempts sent_count total_queue_wait_ms final_outcome recovered | cancel_phase backoff_ms ' + ' '.join(ATTEMPT_KEYS),
    'schema_validation_failed': 'schema_name reason | error_count field_errors',
    'schema_adjusted': 'schema_name reason',
}
REQUIRED = {k: set(v.partition('|')[0].split()) for k, v in SPEC.items()}
SIGNATURE = set('exc_type where sqlite_code sqlite_name sqlite_primary truncated'.split())
ALLOWED = {k: set(v.replace('|', ' ').split()) | SIGNATURE for k, v in SPEC.items()}
START = {'work_started', 'work_queued', 'service_boot'}
TOP = set('v ts level event boot_id seq data'.split())
LINKS = set('request_id call_id job_id project_id entry actor job_kind stage'.split())
OPTIONAL = LINKS | {'elapsed_ms', 'outcome', 'error_code'}
ATTEMPT_PHASES = set('prepare queue acquired connect headers stream body decode backoff'.split())
ENUM = {
    'level': {'INFO', 'WARNING', 'ERROR'}, 'entry': {'login', 'internal', 'system'},
    'job_kind': {'quote', 'bom'}, 'error_code': CODES, 'cause_code': CODES, 'outcome': OUTCOMES,
    'final_outcome': OUTCOMES, 'stage': STAGES, 'previous_stage': STAGES, 'failed_stage': STAGES,
    'status': STATUSES, 'route': {'public', 'internal', 'unmatched'}, 'action': ACTIONS,
    'method': set('GET HEAD POST DELETE PUT PATCH OPTIONS'.split()), 'exc_type': EXCEPTIONS,
    'step': set('bearer config user role settings internal_token caller_id'.split()),
    'dep': set('catalog prices historical search settings'.split()), 'provider': set('tavily serper bocha brave'.split()),
    'requested': CHANNELS | {'auto'}, 'requested_critic': CHANNELS | {'auto', 'same'},
    'actual': CHANNELS, 'actual_critic': CHANNELS, 'channel': CHANNELS, 'schema_name': SCHEMAS,
    'reason': REASONS, 'direct_reason': REASONS, 'phase': ATTEMPT_PHASES | {'pre_store', 'active'},
    'cancel_phase': ATTEMPT_PHASES, 'path': {'direct', 'cache', 'visual'},
    'source_kind': set('vector_pdf scanned_pdf pdf image raster_pdf'.split()),
    'quality': {'reliable', 'partial', 'unavailable'}, 'depth': {'smart', 'fast', 'deep'},
    'purpose': set('cache model validation'.split()), 'trigger': set('worker revise rebuild download'.split()),
    'source': set('queue running finished stage late_result callback request worker'.split()),
    'origin': {'run', 'draft', 'recovery'}, 'verdict': {'pass', 'needs_review', 'high_risk'},
    'audit_status': set('completed failed skipped auto_passed not_requested not_reviewed'.split()),
    'storage_mode': set('explicit env systemd default temp_fallback'.split()),
    'retry_after_kind': set('missing seconds date invalid overflow'.split()),
    'stop_reason': set('end_turn max_tokens completed incomplete stop_sequence'.split()),
    'body_issue': {'truncated', 'interrupted'},
    'sqlite_name': set('SQLITE_BUSY SQLITE_BUSY_SNAPSHOT SQLITE_BUSY_RECOVERY SQLITE_LOCKED SQLITE_LOCKED_SHAREDCACHE SQLITE_READONLY SQLITE_CANTOPEN SQLITE_FULL SQLITE_IOERR SQLITE_PERM SQLITE_ERROR SQLITE_CONSTRAINT unknown'.split()),
    **dict.fromkeys('effort requested_effort extraction_effort critic_effort'.split(), EFFORTS),
}
EVENT_ENUM = {
    'scope': {
        'quota_rejected': 'user global internal', 'quota_event': 'user global internal',
        'revision_event': 'quote_job quote_project quote_item bom_job bom_item',
        'workbook_event': 'single item batch', 'rules_result': 'single item project',
        'unhandled_error': 'http single item project callback cleanup',
        'job_finished': 'single item', 'project_finished': 'project',
    },
    'op': {
        'dependency_event': 'primary followup summary fetch fallback snapshot',
        'storage_event': 'open begin read write commit rollback close',
        'workbook_event': 'prepare build save verify read embed publish restore',
        'cache_event': 'key lookup publish invalidate forget', 'roi_event': 'collect publish load attach',
        'pdf_evidence': 'extract write load', 'quota_event': 'reserve release admission',
        'quota_rejected': 'reserve admission dispatch',
        'unhandled_error': 'request revision submit project callback cleanup worker dispatch',
    },
    'kind': {
        'server_event': 'queue_depth shutdown_pending worker_exception socket_error other',
        'cleanup_event': 'pending pages workbooks orphan temporary backup publish delete prune restore',
    },
}
BOOL = set("""usage_partial truncated recovered sent cache_hit critic_executed manual_review graphic_risk future_cancelled
    signal_set direct_attempted research missing_context wal gpt_configured gemini_configured
    search_configured auth_configured internal_configured""".split())
NESTED = {**dict.fromkeys(LEDGERS, USAGE_KEYS),
          'timings_ms': set('queue extract rules search audit build publish total'.split()),
          'finding_counts': {'info', 'warning', 'blocker'}, 'recovery_counts': STATUSES}
FIELDS = set('key endpoint model api_key auth category spec brand colorOrCode unit netQty cutQty unitPrice customerSupplied note drawingQty sourceTag style name points desc title lengthMm bomItems laborItems questions techRequirements manualReview materialIndex verified priceRange sourcePlatform sourceUrl unitConversionNote rejectReason severity targetType targetIndex issue evidence suggestion suggestedPrice suggestedQty patches overallVerdict summary findings marketPrices originalIndex priceEdited rate rateEdited unitEdited expectedRevision quantity materials labor previousIndex jobId projectId op evidenceId reason proposals riskReasons coverage bindings items report initial version applied rejected [] other'.split())
TYPES = set("""missing extra_forbidden value_error literal_error string_type bool_type int_type float_type
    int_parsing float_parsing string_too_long string_too_short list_type too_short too_long greater_than
    greater_than_equal less_than less_than_equal model_type dict_type finite_number other""".split())


def integer(value):
    return type(value) is int and 0 <= value < 2**63


def timestamp(value):
    return (isinstance(value, str) and len(value) == 24 and value.endswith('Z')
            and datetime.fromisoformat(value).isoformat(timespec='milliseconds') == value[:-1] + '+00:00')


FUNCTIONS = set("""__init__ _is_meaningful_meta _merge_meta_text align_project_prices analyze apply_audit_review
apply_bom_patches apply_project_revision assert_pure audit_and_verify audit_bom audit_item
authenticated_client await_upstream baseline_extended_rates blocker_question_text box build_bom_result
build_part_number_query build_quote build_search_query cache_key call_model_json cancel cancel_bom_job
cancel_bom_project cancel_project check_cancelled check_deadline check_drawing check_project_consistency
check_quota check_upload check_usage clean_text close collect_rois collect_snippets combined_search_demand
combined_search_key compact_model compatible compile_bom_project compile_project compile_quote
compute_evidence_summary configured_int connection create_bom_project create_project data_directory
decide_routing decimal_json delete delete_bom_job delete_bom_project delete_locked delete_project digest
drawing_from_result eligible encode_pages encoded error_identifiers exact_model excel_text expires
extended_rate_response extended_rates extract extract_and_prepare extract_bom extract_item
extract_part_numbers extract_pdf_page_context fail fail_project fallback_settings fetch_catalog_prices
fetch_historical_bom_prices fetch_pages fingerprint finish finish_project finish_project_drawing flag forget
format_context_for_prompt format_match fragments get get_bom_job get_bom_project get_project get_store
graphics_risk grid_only has_price_signal historical_model_tokens historical_spec http_status_error
inflight_limit initialize inspection_digest internal_bom internal_bom_action internal_bom_upload invalidate
is_alphanumeric_model is_historical_alphanumeric_model is_object is_searchable_material iter_stream_events
job_lock json_data label labor_reference labor_row list list_bom_jobs list_bom_projects list_projects list_revisions
load_channel load_page_context load_rois load_search_config log_upstream_failure lookup mark_pending
match_historical_material match_material matches material_groups material_price_changed material_source
merge_engineering model_key name_key no_store normalize normalize_bom_items normalize_external_project_no normalized_box now
numeric_model_key numeric_token_key on_audit original_rows outside page_content parse_revision png_record
prepare_images prepare_quote project project_action project_copy_price project_evidence project_item
project_items project_models project_order_quantity project_paths project_result_hold project_row
project_snapshot project_stage project_view project_worker_active prompt prompt_page prune publish
publish_project publish_rois pure quantity quote read_actor read_internal_caller read_model_output
read_model_stream read_page read_project_workbook read_settings read_text_blocks read_workbook read_workbook_locked
rebuild_project rebuild_quote refresh_project_counts refresh_project_result release_reservation
remove_bom_project_item remove_file remove_project_item remove_workbook render_pages replace_extended_rates
request request_results reserve reset_extended_rates reset_store resolve_models retry_after_seconds revise
revise_audit_findings revise_bom_job revise_project revised_result roi_name round_qty run run_bom_job
run_bom_project run_bom_rules run_item run_project safe_domain save_extended_rates search_candidates
search_env search_materials search_meta search_one serialize start_bom_project start_project store_bom_summary
stream_error strict_schema strip_json_fence submit submit_bom_job submit_job submit_project_item
table_evidence too_large transition try_direct_bom unique_object unsafe upload_bom_project_item
upload_project_item upload_project_item_locked user_bom valid_slot validate validate_response wait_for_idle
warn wire_features wires_match workbook_path write_page_context write_rates
usage attempt_usage begin_call record_call add_call map_queued invoke
_execute_model _request_model validate_response render_locked observed _validate_response _render_pages
_build_request_payload _ensure_http_client _get_shared_client reset_http_pool _extract_upstream_request_id observe_response
current_actor_meta record_pdf_archives enqueue_pdf_archives requeue_pending_archives _sync_pdf_archive retry_pdf_archives
list_pdf_archives read_pdf_original capture_originals persist_original_file upload_archive_to_bridge detect_original_format
""".split())


def frame(value):
    if not isinstance(value, str):
        return False
    match = re.fullmatch(r'([a-z_]+)\.py:[1-9][0-9]{0,5}:([A-Za-z_]\w{0,63})', value, re.ASCII)
    return bool(match and match[1] in MODULES and match[2] in FUNCTIONS)


def choices(event, key):
    if key in EVENT_ENUM:
        return set(EVENT_ENUM[key].get(event, 'single project item').split())
    return ENUM.get(key)


def valid(event, key, value):
    allowed = choices(event, key)
    if allowed is not None:
        return isinstance(value, str) and (value in allowed or value == 'other')
    if key in BOOL:
        return type(value) is bool
    if key in ('request_id', 'boot_id', 'call_id', 'cancel_request_id', 'job_id', 'project_id'):
        return isinstance(value, str) and len(value) == (32 if key in ('job_id', 'project_id') else 16) and bool(re.fullmatch('[a-f0-9]+', value))
    if key == 'upstream_request_id':
        return isinstance(value, str) and bool(re.fullmatch(r'[A-Za-z0-9._:-]{1,96}', value, re.ASCII))
    if key == 'actor':
        return isinstance(value, str) and bool(re.fullmatch('[ui]:[a-f0-9]{24}', value))
    if key == 'runtime':
        return isinstance(value, str) and bool(re.fullmatch(r'\d{1,2}\.\d{1,2}\.\d{1,3}', value, re.ASCII))
    if key in ('ts', 'window_start'):
        return timestamp(value)
    if key in ('backoff_s', 'remaining_s', 'retry_after_s', 'coverage', 'c_grade_ratio'):
        return type(value) in (int, float) and math.isfinite(value) and 0 <= value <= (1 if key in ('coverage', 'c_grade_ratio') else 10**12)
    if key in NESTED:
        return isinstance(value, dict) and value.keys() <= NESTED[key] and all(map(integer, value.values()))
    if key == 'where':
        return isinstance(value, list) and 1 <= len(value) <= 3 and all(map(frame, value))
    if key in ('reason_codes', 'reject_codes'):
        return isinstance(value, list) and len(value) == len(set(value)) <= 12 and set(value) <= REASONS | {'other'}
    if key == 'field_errors':
        return isinstance(value, list) and len(value) <= 5 and all(
            isinstance(x, dict) and x.keys() == {'loc', 'type'} and x['type'] in TYPES
            and isinstance(x['loc'], list) and len(x['loc']) <= 6 and set(x['loc']) <= FIELDS for x in value)
    if key in ('http_status', 'mapped_status', 'upstream_status'):
        return integer(value) and 100 <= value <= 599
    return integer(value) and (key not in ('attempt', 'seq') or value > 0)


def validate(row):
    try:
        event, data = row['event'], row['data']
        outcome = row.get('outcome')
        return (type(row['v']) is int and row['v'] == 1 and TOP <= row.keys() <= TOP | OPTIONAL
                and REQUIRED[event] <= data.keys() <= ALLOWED[event]
                and (outcome is None) == (event in START)
                and (outcome not in ('failed', 'rejected', 'degraded') or 'error_code' in row)
                and all(valid(event, k, v) for k, v in row.items() if k not in ('data', 'event', 'v'))
                and all(valid(event, k, v) for k, v in data.items()))
    except Exception:
        return False


def safe(fn, default=None):
    try:
        return fn()
    except Exception:
        return default


def new_id():
    return safe(lambda: secrets.token_hex(8))


def ms(start):
    return safe(lambda: max(0, int((clock() - start) * 1000)), 0)


def legacy(value, allowed, *extra):
    try:
        if not isinstance(value, str) or value not in allowed:
            return 'unknown'
        names = ('AI_QUOTE_GEMINI_API_KEY', 'AI_QUOTE_GPT_API_KEY', 'AI_QUOTE_INTERNAL_TOKEN',
                 'AI_QUOTE_SEARCH_API_KEY', 'SUPABASE_PUBLISHABLE_KEY')
        for secret in (*extra, *(os.getenv(name, '').strip() for name in names)):
            if secret and secret.casefold() in value.casefold():
                return 'unknown'
        return value
    except Exception:
        return 'unknown'


def exception_type(error, *extra):
    return legacy(type(error).__name__, EXCEPTIONS, *extra)


def signature(error):
    fields = dict(exc_type=exception_type(error))
    frames = []
    tb = error.__traceback__
    while tb:
        code = tb.tb_frame.f_code
        path = Path(code.co_filename)
        item = f'{path.name}:{tb.tb_lineno}:{code.co_name}'
        if path.is_absolute() and frame(item) and path.resolve() == ROOT / path.name and path.is_file():
            frames.append(item)
        tb = tb.tb_next
    if frames:
        fields['where'] = frames[-3:]
    number = getattr(error, 'sqlite_errorcode', None)
    if integer(number):
        fields.update(sqlite_code=number, sqlite_primary=number & 255,
                      sqlite_name=legacy(getattr(error, 'sqlite_errorname', None), ENUM['sqlite_name']))
    return fields


def schema_fields(error, model):
    count = error.error_count()
    if count > 100:
        return {'error_count': count}
    errors = []
    for item in error.errors(include_input=False, include_context=False, include_url=False)[:5]:
        loc, node = [], model
        for key in item['loc'][:6]:
            fields = getattr(node, 'model_fields', {})
            if type(key) is int and get_origin(node) is list:
                loc.append('[]')
                node = get_args(node)[0]
            elif key in fields and key in FIELDS:
                loc.append(key)
                node = fields[key].annotation
            else:
                loc.append('other')
                break
        errors.append(dict(loc=loc, type=item['type'] if item['type'] in TYPES else 'other'))
    return dict(error_count=count, field_errors=errors)


@dataclass(frozen=True)
class Context:
    sink: object = None
    request_id: str = None
    job_id: str = None
    project_id: str = None
    job_kind: str = None
    entry: str = None
    actor: str = None
    stage: str = None
    call_id: str = None
    schema_name: str = None
    degraded: bool = False
    code: str = None
    file_count: int = None
    input_bytes: int = None
    rendered_bytes: int = None
    roi_count: int = None
    action: str = 'unknown'
    trigger: str = 'worker'
    purpose: str = 'model'
    direct_reason: str = None
    revision_reason: str = None
    current_revision: int = None
    rules_ms: int = 0
    work: object = None


_context = contextvars.ContextVar('ai_quote_observation', default=Context())


def capture_context(**changes):
    ctx = _context.get()
    return replace(ctx, **changes) if changes else ctx


def update(**changes):
    return _context.set(capture_context(**changes))


def reset(token):
    _context.reset(token)


@contextmanager
def bind_context(snapshot=None, **fields):
    token = _context.set(replace(snapshot or capture_context(), **fields))
    try:
        yield capture_context()
    finally:
        reset(token)


def run_bound(snapshot, function, *args, **kwargs):
    def run():
        with bind_context(snapshot):
            return function(*args, **kwargs)
    return contextvars.Context().run(run)


def bound(snapshot, function):
    return lambda *a, **kw: run_bound(snapshot, function, *a, **kw)


def encode(event, ctx, outcome, error_code, level, elapsed_ms, fields):
    global _seq
    with SEQ_LOCK:
        _seq += 1
        seq = _seq
    data = {}
    row = dict(v=1, ts=BOOT if event == 'service_boot' else utc(), boot_id=BOOT_ID, seq=seq, event=event, level=level, data=data)
    fields = {**{k: getattr(ctx, k) for k in LINKS}, 'elapsed_ms': elapsed_ms,
              'outcome': outcome, 'error_code': error_code, **fields}
    for key, value in fields.items():
        if value is None or (key not in OPTIONAL and key not in ALLOWED[event]):
            continue
        if key in ('reason_codes', 'reject_codes'):
            reasons = list(dict.fromkeys(x if x in REASONS else 'other' for x in value))
            if len(reasons) > 12:
                data['truncated'] = True
            value = reasons[:12]
        if not valid(event, key, value):
            if choices(event, key) is None:
                continue
            value = 'other'
        (row if key in OPTIONAL else data)[key] = value
    if not validate(row):
        raise ValueError
    for trim in (('where', 'field_errors', 'reason_codes', 'reject_codes'), LEDGERS[1:], ()):
        raw = (json.dumps(row, separators=(',', ':'), allow_nan=False) + '\n').encode()
        if len(raw) <= MAX_LINE:
            return raw
        for key in trim:
            if data.pop(key, None) is not None and key in LEDGERS:
                data['usage_partial'] = True
        data['truncated'] = True
    raise ValueError


def emit(event, outcome='ok', *, error_code=None, level=None, elapsed_ms=None, start=None,
         error=None, details=None, context=None, **fields):
    ctx = context or capture_context()
    try:
        if outcome in ('degraded', 'failed', 'rejected'):
            error_code = error_code or 'unexpected'
            if context is None:
                update(degraded=True)
        if not ctx.sink:
            return
        if event in START:
            outcome = None
        if level is None:
            level = ('ERROR' if event in ('unhandled_error', 'state_unknown') or
                     (outcome == 'failed' and event in ('job_finished', 'project_finished', 'storage_event'))
                     else 'WARNING' if outcome in ('degraded', 'failed', 'rejected', 'unknown') else 'INFO')
        if error is not None:
            fields.update(safe(lambda: signature(error), {'exc_type': 'unknown'}))
        if details:
            fields.update(details())
        raw = encode(event, ctx, outcome, error_code, level, ms(start) if start is not None else elapsed_ms, fields)
        ctx.sink.send(raw, level)
    except Exception:
        safe(lambda: ctx.sink.loss('encoding'))


def mark(code):
    update(code=code)
    return code


def code_of(error, default='unexpected'):
    return getattr(error, 'observation_code', None) or default


def annotate(error, code):
    with suppress(Exception):
        error.observation_code = code
        error.observation_call = capture_context().call_id
    return error


def unhandled(error, scope, op):
    emit('unhandled_error', 'failed', error=error, scope=scope, op=op, error_code=code_of(error))


@contextmanager
def timer(event, **fields):
    start = clock()
    try:
        yield fields
    except Exception as error:
        emit(event, 'failed', start=start, error=error, error_code=code_of(error), **fields)
        raise
    else:
        emit(event, start=start, **fields)


_warn_lock = threading.Lock()
_warnings = {}
_registry = {}
_registry_lock = threading.RLock()
_salt_lock = threading.Lock()


def warn(code):
    with suppress(Exception):
        with _warn_lock:
            now = clock()
            if now - _warnings.get(code, -100) < 60:
                return
            _warnings[code] = now
        sys.stderr.write('ai_quote diagnostic: ' + code + '\n')


def option(name, default, low, high):
    try:
        value = int(os.getenv('AI_QUOTE_LOG_' + name, str(default)))
        if low <= value <= high:
            return value
    except ValueError:
        pass
    warn('config_invalid')
    return default


def preferred():
    if value := os.getenv('AI_QUOTE_DATA_DIR'):
        return Path(value)
    if value := os.getenv('STATE_DIRECTORY'):
        return Path(value if os.name == 'nt' else value.split(':')[0])
    return ROOT / '.data'


def log_directory(root, explicit=False):
    if not explicit and (custom := os.getenv('AI_QUOTE_LOG_DIR')):
        path = Path(custom)
        if (path.is_absolute() and path != root.absolute() and not any(
                path.is_relative_to(root.absolute() / part) for part in ('workbooks', 'pages', 'pending', 'originals'))
                and '..' not in path.parts):
            return path
        warn('config_invalid')
    return root / 'logs'


def check_path(path, directory=False, private=True):
    info = path.lstat()
    if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
        raise PermissionError
    if directory:
        if not stat.S_ISDIR(info.st_mode):
            raise PermissionError
    elif not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
        raise PermissionError
    if private and os.name != 'nt' and (info.st_mode & 0o077 or info.st_uid != os.getuid()):
        raise PermissionError
    return info


def check_parents(path):
    for part in path.absolute().parents:
        check_path(part, directory=True, private=False)


def ensure_logs(path):
    check_parents(path)
    path.mkdir(mode=0o700, exist_ok=True)
    check_path(path, directory=True)


def actor_salt(root):
    path = root / 'logs' / '.actor-salt'
    with _salt_lock:
        ensure_logs(path.parent)
        try:
            fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY | getattr(os, 'O_BINARY', 0), 0o600)
        except FileExistsError:
            pass
        else:
            with os.fdopen(fd, 'wb') as output:
                output.write(secrets.token_bytes(32))
        info = check_path(path)
        if info.st_size != 32:
            raise ValueError
        with path.open('rb') as source:
            if not os.path.samestat(info, os.fstat(source.fileno())):
                raise PermissionError
            salt = source.read(33)
        if len(salt) != 32:
            raise ValueError
        return salt


def actor(salt, user):
    if not salt:
        return None
    internal = user.startswith('internal:')
    domain = 'internal' if internal else 'login'
    message = domain + '\0' + (user[9:] if internal else user)
    return ('i:' if internal else 'u:') + hmac.digest(salt, message.encode(), 'sha256').hex()[:24]


class Mirror(logging.Handler):
    def emit(self, record):
        with suppress(Exception):
            if type(record.msg) is bytes:
                sys.stderr.write(record.msg.decode('ascii'))


mirror = logging.getLogger('server.ai_quote.events')
mirror.handlers[:] = [Mirror()]
mirror.propagate = False
mirror.setLevel(logging.WARNING)


class Sink:
    def __init__(self, directory):
        self.directory = directory
        self.limit = option('MAX_BYTES', 10485760, 4096, 16777216)
        self.backups = option('BACKUPS', 5, 1, 10)
        self.stderr = option('STDERR', 1, 0, 1)
        self.queue = queue.Queue(1024)
        self.lock = threading.Lock()
        self.refs = self.dropped = self.write_failures = 0
        self.polls = {}
        self.closed = self.booted = self.bad_salt = False
        self.window = utc()
        self.tick = clock()
        self.worker = threading.Thread(target=self._run, name='ai-quote-events', daemon=True)
        self.worker.start()

    def boot(self, phase):
        with self.lock:
            if self.booted:
                return
            self.booted = True
        emit('service_boot', context=Context(self, entry='system'), phase=phase, pid=os.getpid(),
             runtime='.'.join(map(str, sys.version_info[:3])),
             **{key + '_configured': bool(os.getenv(name)) for key, name in (
                 ('gpt', 'AI_QUOTE_GPT_API_KEY'), ('gemini', 'AI_QUOTE_GEMINI_API_KEY'),
                 ('internal', 'AI_QUOTE_INTERNAL_TOKEN'), ('search', 'AI_QUOTE_SEARCH_API_KEY'),
                 ('auth', 'SUPABASE_PUBLISHABLE_KEY'))})

    def salt(self, root):
        salt = safe(lambda: actor_salt(root))
        if not salt:
            with self.lock:
                if self.bad_salt:
                    return None
                self.bad_salt = True
            emit('actor_unavailable', 'degraded', context=Context(self), error_code='actor_unavailable')
        return salt

    def loss(self, code):
        with self.lock:
            self.dropped += 1
            self.write_failures += int(code == 'write')
        warn(code)

    def send(self, raw, level):
        if self.stderr and level != 'INFO':
            safe(lambda: mirror.log(getattr(logging, level), raw))
        if self.directory is None:
            return
        try:
            if self.closed:
                raise queue.Full
            self.queue.put_nowait(raw)
        except queue.Full:
            self.loss('queue_full')

    def poll(self, ctx, duration):
        with self.lock:
            key = ctx.entry, ctx.job_kind, ctx.action
            count, maximum = self.polls.get(key, (0, 0))
            self.polls[key] = count + 1, max(duration, maximum)

    def summaries(self, force=False):
        with self.lock:
            if not force and clock() - self.tick < 60:
                return
            polls, start = self.polls, self.window
            self.polls, self.window, self.tick = {}, utc(), clock()
        for (entry, kind, action), (count, maximum) in polls.items():
            emit('poll_summary', context=Context(self, entry=entry, job_kind=kind), action=action,
                 count=count, max_ms=maximum, window_start=start)

    def _append(self, raw):
        ensure_logs(self.directory)
        path = self.directory / 'events.jsonl'
        size = 0
        separator = b''
        try:
            size = check_path(path).st_size
        except FileNotFoundError:
            pass
        if size:
            with path.open('rb') as f:
                f.seek(-1, 2)
                if f.read(1) != b'\n':
                    separator = b'\n'
        if size + len(raw) + len(separator) > self.limit:
            files = [path] + [path.with_name(path.name + '.' + str(i)) for i in range(1, self.backups + 1)]
            existing = set()
            for file in files:
                with suppress(FileNotFoundError):
                    check_path(file)
                    existing.add(file)
            for src, dst in reversed(list(zip(files, files[1:]))):
                if src in existing:
                    os.replace(src, dst)
            separator = b''
        flags = os.O_WRONLY | os.O_CREAT | os.O_APPEND | getattr(os, 'O_NOFOLLOW', 0) | getattr(os, 'O_BINARY', 0)
        with os.fdopen(os.open(path, flags, 0o600), 'ab') as out:
            info = check_path(path)
            if not os.path.samestat(info, os.fstat(out.fileno())) or info.st_size + len(separator) + len(raw) > self.limit:
                raise PermissionError
            out.write(separator + raw)

    def _recover(self):
        with self.lock:
            dropped, failed = self.dropped, self.write_failures
        if dropped:
            raw = encode('sink_status', Context(), 'degraded', 'sink_failure', 'WARNING', None,
                         dict(dropped=dropped, write_failures=failed, recovered=True))
            self._append(raw)
            with self.lock:
                self.dropped -= dropped
                self.write_failures -= failed

    def _run(self):
        while not self.closed or not self.queue.empty():
            safe(self.summaries)
            try:
                raw = self.queue.get(timeout=.1)
            except queue.Empty:
                continue
            try:
                if isinstance(raw, threading.Event):
                    raw.set()
                else:
                    self._append(raw)
                    self._recover()
            except Exception:
                self.loss('write')
                threading.Event().wait(.05)
            finally:
                self.queue.task_done()

    def flush(self, timeout=2):
        if self.closed:
            return
        barrier = threading.Event()
        start = clock()
        with suppress(queue.Full):
            self.queue.put(barrier, timeout=timeout)
            return barrier.wait(max(0, timeout - (clock() - start)))

    def close(self, timeout=2):
        if not self.closed:
            safe(lambda: self.summaries(True))
            self.closed = True
            self.worker.join(timeout)


def acquire(root, explicit=False, pre=False):
    try:
        path = None if pre and not root.is_dir() else log_directory(root, explicit).absolute()
        with _registry_lock:
            sink = _registry.get(path)
            if sink is None:
                sink = _registry[path] = Sink(path)
            sink.refs += 1
        sink.boot('pre_store' if pre else 'active')
        return sink
    except Exception:
        warn('sink_init')
        return None


def release(sink):
    if sink is None:
        return
    with _registry_lock:
        sink.refs -= 1
        if sink.refs <= 0:
            _registry.pop(sink.directory, None)
            safe(sink.close)


@atexit.register
def shutdown():
    deadline = clock() + 2
    for sink in list(_registry.values()):
        safe(lambda: sink.close(max(0, deadline - clock())))


class ServerHandler(logging.Handler):
    def __init__(self, provider):
        super().__init__(logging.WARNING)
        self.provider = provider

    def emit(self, record):
        try:
            kind, depth = 'other', None
            if type(record.msg) is str:
                if (record.name == 'waitress.queue' and record.msg == 'Task queue depth is %d'
                        and type(record.args) is tuple and len(record.args) == 1 and integer(record.args[0])):
                    kind, depth = 'queue_depth', record.args[0]
                elif record.msg in ('Canceling %d pending task(s)', '%d thread(s) still running'):
                    kind = 'shutdown_pending'
                elif record.msg == 'Socket error':
                    kind = 'socket_error'
                elif record.msg == 'Exception when servicing %r' or record.msg.startswith('Exception while serving '):
                    kind = 'worker_exception'
            emit('server_event', 'degraded', context=Context(self.provider(), entry='system'),
                 kind=kind, queue_depth=depth, error_code=kind if kind != 'other' else 'server_other',
                 level='ERROR' if record.levelno >= logging.ERROR else 'WARNING')
        except Exception:
            warn('server_event')


def install_server_handler(provider):
    handler = ServerHandler(provider)
    for name in ('waitress', 'waitress.queue'):
        logger = logging.getLogger(name)
        logger.handlers[:] = [handler]
        logger.propagate = False


POLL_FAST_MS = 2000


def http_end(route, method, status, size, start):
    ctx = capture_context()
    duration = ms(start)
    if ctx.action in POLL and status == 200 and duration < POLL_FAST_MS and not ctx.degraded and ctx.sink:
        try:
            ctx.sink.poll(ctx, duration)
            return
        except Exception:
            pass
    code = {400: 'http_parameters', 401: 'auth_invalid', 403: 'auth_role_denied', 404: 'http_not_found',
            405: 'http_method', 409: 'http_conflict', 413: 'http_too_large', 422: 'http_invalid',
            429: 'http_rejected', 500: 'unexpected', 503: 'http_unavailable'}.get(status, 'http_rejected')
    emit('http_request', 'failed' if status >= 500 else 'rejected' if status >= 400 else 'ok',
         error_code=(ctx.code or code) if status >= 400 else None, action=ctx.action, route=route,
         method=method, http_status=status, content_length=size, elapsed_ms=duration, file_count=ctx.file_count,
         level='ERROR' if status == 500 else None)


def selection(model, critic_key, channel, critic, depth):
    reason = ('auto_primary_fallback' if model == 'auto' and channel.key != 'gpt' else
              'fast' if depth == 'fast' else 'auto_critic_same' if critic_key == 'auto'
              and critic and critic.key == channel.key else 'explicit')
    emit('channel_selected', reason=reason, requested=model, requested_critic=critic_key,
         actual=channel.key, actual_critic=critic.key if critic else None)


def findings(items):
    return dict(Counter(item.get('severity') for item in items if item.get('severity') in NESTED['finding_counts']))


def rules(state, start=None):
    if start is not None:
        update(rules_ms=capture_context().rules_ms + ms(start))
    emit('rules_result', 'degraded' if state.rejected else 'ok',
         scope='item' if capture_context().project_id else 'single',
         error_code='rules_rejected' if state.rejected else None, start=start,
         details=lambda: dict(coverage=int(state.report.coverage), finding_counts=findings(state.report.findings),
                              applied_count=len(state.applied), rejected_count=len(state.rejected),
                              reject_codes=[p['reason'] for p in state.rejected]))


def routing(route, path='visual', state=None):
    reasons = {'存在装配图形或无法排除图形风险': 'graphic', '缺少单页可靠矢量表格': 'table',
               '图纸包含复杂要求': 'complex', '有补充说明': 'notes', '保留指定强度复核': 'effort',
               '存在用量修正或拒绝项': 'patch', '未完全核实表格': 'coverage', '无法核实成品长度、用途或技术要求': 'length'}
    emit('routing_decision', details=lambda: dict(
        depth=route['requestedDepth'], requested_effort=route['requestedEffort'],
        extraction_effort=route.get('extractionEffort') if path == 'visual' else None,
        critic_effort=route.get('criticEffort'), critic_executed=route.get('criticExecuted'),
        research=route.get('research'), path=path, coverage=int(state.report.coverage) if state else None,
        reason_codes=[reasons.get(reason, 'risk') for reason in route.get('escalationReasons', [])]))


def critic(error, channel):
    code = code_of(error, 'critic_failed')
    emit('critic_degraded', 'degraded', error_code=code, cause_code=code, error=error,
         channel=channel.key, mapped_status=error.status, call_id=getattr(error, 'observation_call', None))


def result_fields(result, path):
    evidence = result.get('evidenceSummary', {})
    audit = result.get('audit', evidence.get('audit', {}))
    route = result.get('routing') or {}
    return dict(path=path, cache_hit=path == 'cache', critic_executed=route.get('criticExecuted'),
                audit_status=audit.get('status'), verdict=audit.get('overallVerdict'),
                manual_review=result.get('manualReview'), bom_items=len(result.get('bomItems', result.get('materials', []))),
                finding_counts=findings(result.get('auditFindings', [])),
                applied_count=len(result.get('appliedPatches', [])), rejected_count=len(result.get('rejectedPatches', [])),
                c_grade_ratio=evidence.get('cGradeCostRatio'))


def attempt_usage(metrics, outcome, code):
    """Use identical accounting for live attempts and historical v1 events."""
    connected = code == 'model_connect_timeout'
    values = dict(connect_timeouts=int(connected))
    if 'input_tokens' in metrics or 'output_tokens' in metrics:
        values.update(usage_attempts=1)
        values.update((k, metrics[k]) for k in TOKEN_KEYS if k in metrics)
    elif not connected and (outcome == 'ok' or metrics.get('phase') in ('headers', 'stream', 'body', 'decode')
                            or 'http_status' in metrics):
        values['missing_usage_attempts'] = 1
    return values


def begin_call():
    ctx = capture_context()
    if ctx.work and ctx.job_id:
        ctx.work.begin_call(ctx.job_id, ctx.request_id)


def record_call(channel, summary):
    ctx = capture_context()
    if ctx.work and ctx.job_id:
        ctx.work.add_call(ctx.job_id, channel, summary, parent=ctx.project_id, request_id=ctx.request_id)


class Work:
    """Per-store scheduling ledger. Only immutable Context instances cross executor boundaries."""
    def __init__(self):
        self.lock = threading.Lock()
        self.active = {}

    def queue(self, ctx, scope, row, selected=None):
        key = row['id']
        data = {}
        if scope != 'project':
            data.update(page_count=row['page_count'], channel=row['model_key'],
                        effort=row['reasoning_effort'], depth=row['analysis_depth'])
        else:
            data.update(item_count=row['item_count'], selected_count=selected,
                        critic_count=0, critic_failures=0, cache_hits=0, fast_paths=0)
        start = clock()
        with self.lock:
            self.active[key] = dict(ctx=ctx, scope=scope, start=start, changed=start, stage='queued',
                                    times={}, data=data, pending=0)
        emit('work_queued', scope=scope, context=ctx)

    def started(self, key):
        with self.lock:
            item = self.active.get(key)
            if not item or 'queue' in item['times']:
                return
            wait = item['times']['queue'] = ms(item['start'])
            scope = item['scope']
        emit('work_started', scope=scope, queue_ms=wait)

    def change(self, key, stage):
        with self.lock:
            item = self.active.get(key)
            if not item:
                return
            prior = item['stage']
            if prior == stage:
                return
            duration = ms(item['changed'])
            timing = {'analyzing': 'extract', 'extracting': 'extract', 'researching': 'search',
                      'auditing': 'audit', 'building': 'build'}.get(prior)
            if timing and not (timing == 'search' and item['scope'] == 'item'):
                item['times'][timing] = duration
            item.update(stage=stage, changed=clock())
            scope = item['scope']
        update(stage=stage)
        emit('stage_changed', scope=scope, stage_ms=duration, previous_stage=prior)

    def record(self, key, result, path):
        fields = result_fields(result, path)
        ctx = capture_context()
        with self.lock:
            item = self.active.get(key)
            if item:
                item['data'].update(fields, roi_count=ctx.roi_count)
                item['times']['rules'] = ctx.rules_ms

    def begin_call(self, key, request_id):
        with self.lock:
            item = self.active.get(key)
            if item and item['ctx'].request_id == request_id:
                item['pending'] += 1

    def add_call(self, key, channel, summary, *, parent=None, request_id=None):
        values = {k: v for k, v in summary.items() if k in USAGE_KEYS and integer(v)}
        values.update(calls=1, model_elapsed_ms=summary.get('elapsed_ms', 0))
        with self.lock:
            item = self.active.get(key)
            if not item:
                project = self.active.get(parent)
                if project and (request_id is None or project['ctx'].request_id == request_id):
                    project['data']['usage_partial'] = True
                return
            if request_id is not None and item['ctx'].request_id != request_id:
                return
            item['pending'] = max(0, item['pending'] - 1)
            data = item['data']
            data.setdefault('usage', Counter()).update(values)
            if channel in CHANNELS:
                data.setdefault(channel + '_usage', Counter()).update(values)
            if values.get('missing_usage_attempts'):
                data['usage_partial'] = True

    def forget(self, key):
        with self.lock:
            self.active.pop(key, None)

    def finish(self, key, status, *, project=False, parent=None, origin='run', code=None,
               cancel=None, error=None, failed_stage=None, **data):
        ctx = capture_context()
        with self.lock:
            item = self.active.get(key)
            if item and ctx.work is self and ctx.request_id != item['ctx'].request_id:
                return
            if item:
                self.active.pop(key)
                ctx = item['ctx']
                data = {**item['data'], **data}
                data['timings_ms'] = dict(item['times'], total=ms(item['start']))
                if item['pending'] or (project and any(
                        child['ctx'].project_id == key and child['ctx'].request_id == ctx.request_id
                        for child in self.active.values())):
                    data['usage_partial'] = True
                if 'usage' in data:
                    data.setdefault('usage_partial', False)
                if parent in self.active and self.active[parent]['ctx'].request_id == ctx.request_id:
                    totals = self.active[parent]['data']
                    for field in LEDGERS:
                        if field in data:
                            totals.setdefault(field, Counter()).update(data[field])
                    if data.get('usage_partial'):
                        totals['usage_partial'] = True
                    totals['critic_count'] += int(bool(data.get('critic_executed')))
                    totals['critic_failures'] += int(data.get('audit_status') == 'failed')
                    totals['cache_hits'] += int(bool(data.get('cache_hit')))
                    totals['fast_paths'] += int(data.get('path') == 'direct')
            elif origin != 'run':
                ctx = replace(ctx, request_id=None)
            else:
                return
        outcome = {'completed': 'ok', 'cancelled': 'cancelled', 'partial_failed': 'degraded'}.get(status, 'failed')
        if outcome == 'degraded':
            code = code or 'project_partial'
        emit('project_finished' if project else 'job_finished', outcome, context=ctx, stage=status,
             scope='project' if project else 'item' if parent else 'single', origin=origin, status=status,
             error_code=code, error=error, failed_stage=failed_stage, cancel_request_id=cancel,
             job_id=None if project else key, project_id=key if project else parent, **data)
        if data.get('timings_ms') or data.get('usage'):
            return {k: data[k] for k in ('timings_ms', *LEDGERS, 'usage_partial') if k in data}


def sqlite_code(error):
    code = getattr(error, 'sqlite_errorcode', 0) or 0
    return {5: 'sqlite_busy', 6: 'sqlite_locked', 8: 'sqlite_readonly', 14: 'sqlite_cantopen',
            13: 'sqlite_full', 10: 'sqlite_ioerr', 3: 'sqlite_perm'}.get(code & 255, 'sqlite_unknown')


@contextmanager
def workbook(op, scope=None, **fields):
    ctx = capture_context()
    scope = scope or ('item' if ctx.project_id and ctx.job_id else 'single')
    start = clock()
    try:
        yield fields
    except Exception as error:
        code = ('excel_permission' if isinstance(error, PermissionError) else
                'excel_missing' if isinstance(error, FileNotFoundError) else
                'excel_backup' if fields.get('reason') == 'hardlink' else 'excel_' + op)
        annotate(error, code)
        emit('workbook_event', 'failed', error_code=code, error=error, start=start,
             scope=scope, trigger=ctx.trigger, op=op, **fields)
        raise
    else:
        missing = fields.get('page_count') == 0 or fields.get('reason') == 'missing'
        emit('workbook_event', 'degraded' if missing else 'ok', start=start, op=op, scope=scope,
             trigger=ctx.trigger, error_code='excel_missing' if missing else None, **fields)


def revision(scope):
    def decorate(fn):
        @wraps(fn)
        def observed(store, user, *args, **kw):
            start = clock()
            payload = args[-1] if args else None
            if scope == 'quote_job' and len(args) > 1:
                payload = args[1]
            expected = safe(lambda: payload.get('expectedRevision') if isinstance(payload, dict)
                            else payload.expectedRevision)
            update(revision_reason=None, current_revision=None, trigger='revise')
            try:
                result = fn(store, user, *args, **kw)
            except Exception as error:
                status = getattr(error, 'status', 500)
                reason = capture_context().revision_reason or {
                    400: 'parameters', 404: 'not_found', 409: 'version'}.get(status, 'rollback')
                code = 'revision_conflict' if status == 409 else 'revision_invalid' if status < 500 else 'revision_failed'
                emit('revision_event', 'rejected' if status < 500 else 'failed', start=start, error=error,
                     error_code=mark(code), scope=revision_scope(scope), reason=reason, mapped_status=status,
                     expected_revision=expected, current_revision=capture_context().current_revision)
                raise
            ctx = capture_context()
            emit('revision_event', scope=revision_scope(scope), reason='committed', start=start,
                 expected_revision=expected, current_revision=ctx.current_revision,
                 new_revision=ctx.current_revision+1 if ctx.current_revision is not None else
                 safe(lambda: result['revisionCount']))
            return result
        return observed
    return decorate


def revision_scope(scope):
    if scope.endswith('_job') and capture_context().project_id:
        return scope[:-3] + 'item'
    return scope


def missing(scope, reason):
    emit('revision_event', 'degraded', scope=revision_scope(scope), reason=reason,
         missing_context=True, error_code='revision_invalid')
