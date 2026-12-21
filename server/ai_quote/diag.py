"""Read-only, bounded inspection of local AI quote events. No application imports."""
import argparse
import heapq
import json
import math
import os
import re
import sqlite3
import stat
import sys
import tempfile
from bisect import bisect_left
from collections import Counter, defaultdict
from contextlib import closing
from datetime import datetime, timedelta, timezone
from pathlib import Path
from types import SimpleNamespace

from . import observability as obs


BUCKETS = (0,) + tuple(n * 10**i for i in range(7) for n in (1, 2, 5))
GROUPS = ('event', 'error_code', 'stage', 'channel', 'http_status', 'where')


class Parser(argparse.ArgumentParser):
    def error(self, message):
        raise ValueError


def arguments(argv):
    parser = Parser(allow_abbrev=False)
    commands = parser.add_subparsers(dest='command', required=True)
    for name in ('summary', 'errors', 'trace', 'health'):
        command = commands.add_parser(name, allow_abbrev=False)
        command.add_argument('--data-dir', type=Path)
        command.add_argument('--log-dir', type=Path)
        command.add_argument('--since', default='24h')
        command.add_argument('--format', choices=('json', 'text'), default='json')
        command.add_argument('--max-mib', type=int, default=64)
        if name in ('trace', 'errors'):
            command.add_argument('--limit', type=int, default=200 if name == 'trace' else 20)
        if name == 'trace':
            group = command.add_mutually_exclusive_group(required=True)
            for key in ('request', 'job', 'project'):
                group.add_argument('--'+key)
        if name == 'health':
            command.add_argument('--snapshot-db', type=Path)
    args = parser.parse_args(argv)
    if not 1 <= args.max_mib <= 256 or not 1 <= getattr(args, 'limit', 1) <= 1000:
        raise ValueError
    if args.command == 'trace':
        args.key = next(k for k in ('job', 'project', 'request') if getattr(args, k) is not None)
        args.identifier = getattr(args, args.key)
        if not obs.valid('', args.key+'_id', args.identifier):
            raise ValueError
    if not re.fullmatch('[1-9][0-9]{0,4}[mhd]', args.since):
        raise ValueError
    minutes = int(args.since[:-1]) * {'m': 1, 'h': 60, 'd': 1440}[args.since[-1]]
    if minutes > 43200:
        raise ValueError
    now = datetime.now(timezone.utc)
    args.window = {k: dt.isoformat(timespec='milliseconds').replace('+00:00', 'Z')
                   for k, dt in [('start', now-timedelta(minutes=minutes)), ('end', now)]}
    args.root = args.data_dir or obs.preferred()
    args.logs = args.log_dir or obs.log_directory(args.root, bool(args.data_dir))
    return args


def distinct(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError
    return result


def invalid(_):
    raise ValueError


def ratio(num, den):
    return dict(numerator=num, denominator=den, rate=num/den if den else None)


class Timing:
    def __init__(self):
        self.hist = Counter()
        self.total = self.maximum = 0
        self.minimum = None

    def add(self, value):
        self.hist[bisect_left(BUCKETS, value)] += 1
        self.total += value
        self.minimum = value if self.minimum is None else min(self.minimum, value)
        self.maximum = max(self.maximum, value)


def distribution(timing):
    hist = timing.hist
    count = sum(hist.values())

    def percentile(p):
        n = math.ceil(p * count)
        for i, upper in enumerate(BUCKETS):
            n -= hist[i]
            if n <= 0:
                return upper
        return None

    return dict(samples=count, approximate=True, p50=percentile(.5), p95=percentile(.95),
                overflow=hist[len(BUCKETS)], sum_ms=timing.total, mean_ms=timing.total // count,
                min_ms=timing.minimum, max_ms=timing.maximum)


def links(row):
    return {k: value for k in ('job_id', 'project_id', 'request_id', 'call_id', 'cancel_request_id')
            if (value := row.get(k, row['data'].get(k)))}


def usage_counts():
    return Counter(dict.fromkeys(sorted(obs.USAGE_KEYS), 0))


class Usage:
    """Attempts own tokens. Calls own elapsed time, queue wait and backoff."""
    def __init__(self):
        self.total = usage_counts()
        self.channels = {name: usage_counts() for name in sorted(obs.CHANNELS)}
        self.expected = 0
        self.partial = False

    def add(self, row):
        data = row['data']
        if row['event'] == 'upstream_attempt':
            delta = obs.attempt_usage(data, row['outcome'], row.get('error_code'))
            delta['attempts'] = 1
        elif row['event'] == 'upstream_call':
            delta = dict(calls=1, model_elapsed_ms=row.get('elapsed_ms', 0),
                         queue_wait_ms=data['total_queue_wait_ms'], backoff_ms=data.get('backoff_ms', 0))
            self.expected += data['attempts']
        else:
            self.partial |= data.get('usage_partial', False)
            return
        self.total.update(delta)
        channel = data['channel']
        if channel not in self.channels:
            self.channels[channel] = usage_counts()
        self.channels[channel].update(delta)
        return delta

    def result(self):
        return dict(usage=self.total, by_channel=self.channels,
                    model_elapsed_ms=self.total['model_elapsed_ms'], queue_wait_ms=self.total['queue_wait_ms'],
                    backoff_ms=self.total['backoff_ms'], connect_timeouts=self.total['connect_timeouts'],
                    usage_partial=bool(self.partial or self.total['missing_usage_attempts']
                                       or self.expected != self.total['attempts']))


def wall_ms(row):
    return row['data'].get('timings_ms', {}).get('total', row.get('elapsed_ms'))


class Project:
    def __init__(self, *, job=False):
        self.job = job
        self.latest = ()
        self.queued = False
        self.terminal = None
        self.usage = Usage()

    def add(self, row, order):
        self.latest = max(order, self.latest)
        if row['event'] == ('job_finished' if self.job else 'project_finished'):
            self.terminal = row
        elif row['event'] == 'work_queued' and (self.job or row['data']['scope'] == 'project'):
            self.queued = True
        self.usage.add(row)

    def result(self, incomplete):
        row = self.terminal
        data = row['data']
        if 'usage' in data:
            total = data['usage']
            channels = {k: data[k + '_usage'] for k in sorted(obs.CHANNELS) if k + '_usage' in data}
            result = dict(usage=total, by_channel=channels, usage_partial=bool(
                data.get('usage_partial') or total.get('missing_usage_attempts')))
            for key in ('model_elapsed_ms', 'queue_wait_ms', 'backoff_ms', 'connect_timeouts'):
                result[key] = total.get(key, 0)
        else:
            result = self.usage.result()
            result['usage_partial'] |= incomplete or not self.queued
        return dict(**links(row), ts=row['ts'], job_kind=row.get('job_kind'), status=data['status'],
                    completed_count=data.get('completed_count'), failed_count=data.get('failed_count'),
                    wall_ms=wall_ms(row), from_terminal='usage' in data, **result)


PRICE_LIMIT = 16 * 1024
PRICE_FIELDS = {
    'gemini': {'input_tokens', 'output_tokens', 'cache_read_input_tokens', 'cache_creation_input_tokens'},
    'gpt': {'input_tokens', 'output_tokens', 'cached_tokens', 'reasoning_tokens'},
}


def validate_pricing(config):
    if (not isinstance(config, dict) or config.keys() != {'currency', 'pricing_version', 'by_channel'}
            or config['currency'] not in ('CNY', 'USD') or not isinstance(config['pricing_version'], str)
            or not re.fullmatch(r'v?[0-9]{1,8}(?:[.-][0-9]{1,4}){0,3}', config['pricing_version'])):
        return
    channels = config['by_channel']
    if not isinstance(channels, dict) or not channels or not channels.keys() <= obs.CHANNELS:
        return
    for channel, prices in channels.items():
        if (not isinstance(prices, dict)
                or not {'input_tokens', 'output_tokens'} <= prices.keys() <= PRICE_FIELDS[channel]
                or not all(type(v) in (int, float) and 0 <= v <= 10**12 for v in prices.values())):
            return
    return config


def pricing_file(path):
    obs.check_parents(path)
    try:
        info = obs.check_path(path)
    except FileNotFoundError:
        return None
    if info.st_size > PRICE_LIMIT or (os.name != 'nt' and stat.S_IMODE(info.st_mode) != 0o600):
        raise PermissionError
    return info


def read_pricing(root):
    path = root / 'diag-pricing.json'
    info = pricing_file(path)
    if info is None:
        # A saved file takes precedence over the legacy environment default.
        raw = os.getenv('AI_QUOTE_DIAG_PRICING_JSON', '').encode('utf-8')
    else:
        flags = os.O_RDONLY | getattr(os, 'O_NOFOLLOW', 0) | getattr(os, 'O_NONBLOCK', 0)
        with os.fdopen(os.open(path, flags), 'rb') as stream:
            if not os.path.samestat(info, os.fstat(stream.fileno())):
                return
            raw = stream.read(PRICE_LIMIT + 1)
    if raw and len(raw) <= PRICE_LIMIT:
        return validate_pricing(json.loads(raw.decode('utf-8'), object_pairs_hook=distinct, parse_constant=invalid))


def write_pricing(root, config):
    if not validate_pricing(config):
        raise ValueError
    raw = json.dumps(config, allow_nan=False).encode('utf-8')
    if len(raw) > PRICE_LIMIT:
        raise ValueError
    path = root / 'diag-pricing.json'
    pricing_file(path)
    with tempfile.NamedTemporaryFile(dir=root, delete=False) as stream:
        temporary = Path(stream.name)
        try:
            os.chmod(temporary, 0o600)
            stream.write(raw)
            stream.flush()
            os.fsync(stream.fileno())
            stream.close()
            os.replace(temporary, path)
        finally:
            stream.close()
            temporary.unlink(missing_ok=True)
    return config


def estimated_cost(root, totals):
    return estimate_usage_cost(obs.safe(lambda: read_pricing(root)), totals)


def estimate_usage_cost(config, totals):
    if not config:
        return dict(enabled=False, currency=None, pricing_version=None, amount=None, by_channel={}, partial=False)
    amounts = {}
    partial = totals['usage_partial']
    for channel, usage in totals['by_channel'].items():
        if not usage.get('attempts') and not usage.get('calls') and not any(usage.get(k) for k in obs.TOKEN_KEYS):
            continue
        prices = config['by_channel'].get(channel, {})
        # GPT cached and reasoning tokens are subsets. Gemini cache reads/writes are additive.
        units = {k: usage.get(k, 0) for k in obs.TOKEN_KEYS}
        units['input_tokens'] -= units['cached_tokens']
        units['output_tokens'] -= units['reasoning_tokens']
        if not prices or any(n < 0 or (n and k not in prices) for k, n in units.items()):
            partial = True
            amounts[channel] = None
        else:
            amounts[channel] = sum(units[k] * price for k, price in prices.items()) / 1_000_000
    known = [value for value in amounts.values() if value is not None]
    return dict(enabled=True, currency=config['currency'], pricing_version=config['pricing_version'],
                amount=sum(known) if known or not partial else None, by_channel=amounts, partial=partial)


class Report:
    def __init__(self, args):
        self.args = args
        self.trace = []
        self.groups = {}
        self.total = self.other = 0
        self.hist = defaultdict(Timing)
        self.usage = Usage()
        self.projects = {}
        self.walls = Counter()
        self.first = self.last = None
        self.jobs = Counter()
        self.counts = defaultdict(Counter)
        self.models = defaultdict(Counter)
        self.rates = Counter()
        self.latest = {}
        self.health = Counter()
        self.coverage = dict(files_scanned=0, bytes_scanned=0, corrupt_lines=0, partial_lines=0,
                             unknown_versions=0, first_ts=None, last_ts=None, dropped=0, truncated=False,
                             partial=False, reasons=[], capacity_bytes=0)

    def gap(self, reason, truncated=False):
        c = self.coverage
        c['partial'] = True
        c['truncated'] |= truncated
        if reason not in c['reasons']:
            c['reasons'].append(reason)

    def line(self, raw):
        c = self.coverage
        try:
            row = json.loads(raw.decode('utf-8'), object_pairs_hook=distinct, parse_constant=invalid)
            if type(row['v']) is int and row['v'] != 1:
                c['unknown_versions'] += 1
                self.gap('unknown_version')
                return
            if not obs.validate(row):
                raise ValueError
        except (ValueError, KeyError, TypeError, RecursionError, OverflowError):
            c['corrupt_lines'] += 1
            self.gap('corrupt')
            return
        ts = row['ts']
        if not self.args.window['start'] <= ts <= self.args.window['end']:
            return
        c['first_ts'] = min(c['first_ts'] or ts, ts)
        c['last_ts'] = max(c['last_ts'] or ts, ts)
        if row['event'] == 'sink_status':
            c['dropped'] += row['data']['dropped']
            if c['dropped']:
                self.gap('dropped')
        event, data = row['event'], row['data']
        if self.args.command == 'trace':
            key = self.args.key+'_id'
            if self.args.identifier == row.get(key) or (key == 'request_id' and
                                                       self.args.identifier == data.get('cancel_request_id')):
                self.total += 1
                self.usage.add(row)
                self.first = min(self.first or ts, ts)
                self.last = max(self.last or ts, ts)
                if event == 'job_finished':
                    self.jobs[data['status']] += 1
                if event in ('job_finished', 'project_finished') and wall_ms(row) is not None:
                    self.walls[event] += wall_ms(row)
                heapq.heappush(self.trace, (ts, row['boot_id'], row['seq'], self.total, row))
                if len(self.trace) > self.args.limit:
                    heapq.heappop(self.trace)
        elif self.args.command == 'errors':
            if row['level'] != 'INFO':
                self.error(row, data)
        elif self.args.command == 'summary':
            self.summary(row, event, data)
        else:
            self.inspect(row, event, data)

    def error(self, row, data):
        key = (row['event'], row.get('error_code', ''), row.get('stage', ''), data.get('channel', ''),
               data.get('http_status', 0), data.get('where', [''])[-1])
        if key not in self.groups and len(self.groups) >= 2047:
            key = ('other', '', '', '', 0, '')
            self.other += 1
            self.gap('group_limit', True)
        ts = row['ts']
        group = self.groups.setdefault(key, dict(count=0, first_ts=ts, last_ts=ts))
        group['count'] += 1
        group['first_ts'] = min(group['first_ts'], ts)
        order = (ts, row['boot_id'], row['seq'])
        if order >= group.get('_order', ()):
            group.update(last_ts=ts, ids=links(row), _order=order)

    def collect_project(self, row):
        key = row['project_id'], row.get('request_id')
        order = row['ts'], row['boot_id'], row['seq']
        if key not in self.projects:
            if len(self.projects) >= 30:
                oldest = min(self.projects, key=lambda k: self.projects[k].latest)
                if order <= self.projects[oldest].latest:
                    return
                del self.projects[oldest]
            self.projects[key] = Project()
        self.projects[key].add(row, order)

    def summary(self, row, event, data):
        if event == 'project_finished':
            self.walls[event] += wall_ms(row) or 0
        if row.get('project_id') and event in ('work_queued', 'upstream_attempt', 'upstream_call',
                                                'job_finished', 'project_finished'):
            self.collect_project(row)
        code, kind = row.get('error_code'), row.get('job_kind', 'other')
        if event == 'http_request':
            self.counts['http'][f"{data['action']}/{data['http_status']}"] += 1
        elif event == 'poll_summary':
            self.counts['polls'][f"{row.get('entry')}/{kind}/{data['action']}"] += data['count']
        elif event in ('job_finished', 'project_finished'):
            self.counts[event]['/'.join((kind, data['scope'], data['origin'], data['status']))] += 1
            if data['status'] == 'partial_failed':
                self.counts['partial_failed'][kind] += 1
            if (event == 'job_finished' and data['status'] == 'completed' and data.get('path') == 'visual'
                    and data.get('depth') == 'smart' and 'critic_executed' in data):
                self.rates['smart'] += 1
                self.rates['skipped'] += int(not data['critic_executed'])
        elif event in ('upstream_attempt', 'upstream_call'):
            model = self.models[data['channel']+'/'+data['schema_name']]
            if not model:
                model.update(dict.fromkeys([*obs.ATTEMPT_KEYS, 'call_elapsed_ms', 'queue_wait_ms', 'backoff_ms'], 0))
            delta = self.usage.add(row)
            if 'model_elapsed_ms' in delta:
                delta['call_elapsed_ms'] = delta.pop('model_elapsed_ms')
            model.update(delta)
            if event == 'upstream_attempt':
                model['sent'] += int(data['sent'])
                model['failed_attempts'] += int(row['outcome'] == 'failed')
                if code in ('model_http_429', 'model_sse_rate_limit'):
                    model[code] += 1
            else:
                model['failed_calls'] += int(row['outcome'] == 'failed')
                model['recovered'] += int(data['recovered'])
                if data['sent_count'] >= 2:
                    self.rates['retried'] += 1
                    self.rates['recovered'] += int(data['recovered'])
        elif event == 'cache_event' and data['op'] == 'lookup' and data['reason'] != 'bypass':
            self.rates['lookup'] += 1
            self.rates['hit'] += int(data['reason'] == 'hit')
        elif event == 'bom_decision' and data.get('direct_attempted'):
            self.rates['attempted'] += 1
            self.rates['direct'] += int(data['path'] == 'direct')
        if event == 'quota_rejected' or code == 'search_http_429' or data.get('upstream_status') == 429:
            self.counts['limits'][code or event] += 1
        for key, value in [('elapsed', row.get('elapsed_ms')), ('queue', data.get('queue_ms')),
                           ('first_event', data.get('first_event_ms')),
                           ('queue_wait', data.get('queue_wait_ms')), ('headers', data.get('headers_ms')),
                           (row.get('stage', 'stage'), data.get('stage_ms')), *data.get('timings_ms', {}).items()]:
            if value is not None:
                self.hist[event+'/'+key].add(value)

    def inspect(self, row, event, data):
        if event == 'upstream_attempt':
            counts = obs.attempt_usage(data, row['outcome'], row.get('error_code'))
            for key in ('connect_timeouts', 'missing_usage_attempts'):
                if counts.get(key):
                    self.health[key] += counts[key]
        if event in ('service_boot', 'service_init'):
            if event not in self.latest or row['ts'] > self.latest[event]['ts']:
                self.latest[event] = dict(ts=row['ts'], boot_id=row['boot_id'], data=data)
        if event == 'storage_event' and row.get('error_code') in ('sqlite_busy', 'sqlite_locked', 'storage_fallback'):
            self.health[row['error_code']] += 1
        if event == 'server_event':
            self.health[data['kind']] += 1
        if event == 'cleanup_event':
            self.health['cleanup_failures'] += data['failed']
        if event in ('job_finished', 'project_finished') and data['origin'] == 'run':
            self.health['finished'] += 1
        if event == 'work_started':
            self.health['started'] += 1

    def result(self):
        args = self.args
        incomplete = bool(set(self.coverage['reasons']) - {'window_incomplete', 'limit'})
        if args.command == 'trace':
            totals = self.usage.result()
            span = ((datetime.fromisoformat(self.last) - datetime.fromisoformat(self.first))
                    // timedelta(milliseconds=1) if self.first else None)
            wall = self.walls.get('project_finished', span)
            if args.key != 'project' and sum(self.jobs.values()) == 1 and 'project_finished' not in self.walls:
                wall = self.walls.get('job_finished', span)
            totals.update(events_matched=self.total, wall_ms=wall, completed_jobs=self.jobs['completed'],
                          failed_jobs=self.jobs['failed'])
            totals['usage_partial'] |= incomplete
            if self.total > args.limit:
                self.gap('limit', True)
            return dict(status='matched' if self.total else 'no_match', total=self.total, totals=totals,
                        truncated=self.total > args.limit, events=[x[-1] for x in sorted(self.trace)])
        if args.command == 'errors':
            groups = sorted(self.groups.items(), key=lambda x: (-x[1]['count'], x[0]))
            if len(groups) > args.limit:
                self.gap('limit', True)
            return dict(other=self.other, groups=[{**{k: v for k, v in zip(GROUPS, key) if v},
                                                    **{k: v for k, v in group.items() if k != '_order'}}
                                                   for key, group in groups[:args.limit]])
        if args.command == 'summary':
            rates = {name: ratio(self.rates[a], self.rates[b]) for name, a, b in (
                ('recovery', 'recovered', 'retried'), ('cache', 'hit', 'lookup'),
                ('direct', 'direct', 'attempted'), ('smart_skip', 'skipped', 'smart'))}
            totals = self.usage.result()
            totals['usage_partial'] |= incomplete
            totals['project_wall_ms_sum'] = self.walls['project_finished']
            recent = sorted(self.projects.values(), key=lambda p: p.latest, reverse=True)
            projects = [p.result(self.coverage['partial']) for p in recent if p.terminal]
            return dict(counts=self.counts, models=self.models, rates=rates, totals=totals, projects=projects,
                        estimated_cost=estimated_cost(args.root, totals),
                        timings_ms={k: distribution(v) for k, v in self.hist.items()})
        last = self.coverage['last_ts']
        age = int((datetime.fromisoformat(args.window['end'])-datetime.fromisoformat(last)).total_seconds()) if last else None
        result = dict(status='incomplete' if self.health['started'] > self.health['finished'] else 'unknown',
                      latest=self.latest, signals=self.health, last_event_age_s=age, dropped=self.coverage['dropped'],
                      capacity_bytes=self.coverage['capacity_bytes'], files={})
        for name in ('jobs.db', 'jobs.db-wal', 'jobs.db-shm'):
            try:
                path = args.root / name
                obs.check_parents(path)
                result['files'][name] = dict(exists=True, size=obs.check_path(path, private=False).st_size)
            except FileNotFoundError:
                result['files'][name] = dict(exists=False)
            except OSError:
                result['files'][name] = dict(status='unknown')
        if args.snapshot_db:
            result['snapshot'] = snapshot(args.snapshot_db, args.root)
        return result


def snapshot(path, root):
    try:
        obs.check_parents(path)
        info = obs.check_path(path, private=False)
        for active in (root / 'jobs.db', obs.preferred() / 'jobs.db'):
            if active.exists() and os.path.samestat(active.stat(), info) or path.resolve() == active.resolve():
                return dict(status='active')
        if any(os.path.lexists(str(path)+ext) for ext in ('-wal', '-shm', '-journal')):
            return dict(status='sidecar')
        uri = path.resolve().as_uri() + '?mode=ro&immutable=1'
        with closing(sqlite3.connect(uri, uri=True, timeout=.1)) as db:
            deadline = obs.clock() + .25
            db.set_progress_handler(lambda: int(obs.clock() >= deadline), 100)
            db.execute('PRAGMA query_only=ON')
            result = dict(status='ok', sampled=True, tables={})
            for table in ('ai_quote_jobs', 'ai_quote_projects'):
                counts = Counter()
                rows = db.execute(f'SELECT job_kind,status,stage,updated_at FROM {table} ORDER BY rowid DESC LIMIT 1000')
                for kind, status, stage, _ in rows:
                    key = '/'.join(value if value in allowed else 'other' for value, allowed in (
                        (kind, obs.ENUM['job_kind']), (status, obs.STATUSES), (stage, obs.STAGES)))
                    counts[key] += 1
                result['tables'][table] = dict(rows=counts.total(), counts=counts)
            return result
    except (OSError, ValueError, RuntimeError, sqlite3.Error):
        return dict(status='unavailable')


def scan(report):
    args, c = report.args, report.coverage
    deadline, budget = obs.clock() + 10, args.max_mib * 1024**2
    files, seen = [], set()
    for index in range(11):
        path = args.logs / ('events.jsonl' + ('.'+str(index) if index else ''))
        try:
            obs.check_parents(path)
            info = obs.check_path(path, private=False)
        except FileNotFoundError:
            continue
        except OSError:
            report.gap('unreadable')
            continue
        identity = info.st_dev, info.st_ino
        if identity in seen:
            report.gap('rotated')
            continue
        seen.add(identity)
        c['capacity_bytes'] += info.st_size
        files.append((path, info))
    for path, info in files:
        if budget <= 0:
            report.gap('byte_limit', True)
            break
        size = min(info.st_size, budget)
        offset = info.st_size - size
        if offset:
            report.gap('byte_limit', True)
        try:
            obs.check_parents(path)
            if not os.path.samestat(info, obs.check_path(path, private=False)):
                report.gap('rotated')
                continue
            with path.open('rb') as stream:
                live = os.fstat(stream.fileno())
                if not os.path.samestat(live, info) or live.st_size < info.st_size:
                    report.gap('rotated')
                    continue
                stream.seek(offset)
                c['files_scanned'] += 1
                draining = bool(offset)
                while size:
                    if obs.clock() >= deadline:
                        report.gap('time_limit', True)
                        return
                    raw = stream.readline(min(size, obs.MAX_LINE+1))
                    if not raw:
                        report.gap('rotated')
                        break
                    c['bytes_scanned'] += len(raw)
                    budget -= len(raw)
                    size -= len(raw)
                    complete = raw.endswith(b'\n')
                    if not draining and len(raw) > obs.MAX_LINE:
                        c['corrupt_lines'] += 1
                        report.gap('oversize')
                    elif complete and not draining:
                        report.line(raw)
                    if not size and not complete:
                        c['partial_lines'] += 1
                        report.gap('partial_line')
                    draining = not complete
        except OSError:
            report.gap('rotated')
    if not c['files_scanned']:
        report.gap('no_input')
    if not c['first_ts'] or c['first_ts'] > args.window['start']:
        report.gap('window_incomplete')


class HistoricalLedgers(Report):
    """Keep only the latest run per target, even when scanning rotated files newest first."""
    def __init__(self, root, jobs, projects, max_mib):
        super().__init__(SimpleNamespace(command='history', logs=obs.log_directory(root),
                                         max_mib=max_mib, window={'start': '', 'end': '9999'}))
        self.targets = {'job': jobs, 'project': projects}
        self.runs = {}

    def inspect(self, row, event, data):
        if event not in ('work_queued', 'upstream_attempt', 'upstream_call', 'job_finished', 'project_finished'):
            return
        order = row['ts'], row['boot_id'], row['seq']
        request = row.get('request_id')
        for kind, targets in self.targets.items():
            key = row.get(kind + '_id')
            if key not in targets or (kind == 'project' and event == 'work_queued' and data['scope'] != 'project'):
                continue
            current = self.runs.get((kind, key))
            if not current or request != current[0]:
                if current and order <= current[1].latest:
                    continue
                current = self.runs[kind, key] = request, Project(job=kind == 'job')
            current[1].add(row, order)

    def ledgers(self):
        results = {'job': {}, 'project': {}}
        incomplete = bool(set(self.coverage['reasons']) - {'window_incomplete'})
        for (kind, key), (_, run) in self.runs.items():
            if not run.terminal:
                continue
            summary = run.result(incomplete)
            ledger = {}
            if summary['wall_ms'] is not None:
                ledger['timings_ms'] = dict(run.terminal['data'].get('timings_ms', {}), total=summary['wall_ms'])
            if summary['from_terminal'] or summary['usage']['attempts'] or summary['usage']['calls']:
                ledger.update(usage=summary['usage'], usage_partial=summary['usage_partial'])
                for name, counts in summary['by_channel'].items():
                    if name in obs.CHANNELS and any(counts.values()):
                        ledger[name + '_usage'] = counts
            if ledger:
                results[kind][key] = ledger
        return results['job'], results['project']


def extract_historical_ledgers(root, target_job_ids, target_project_ids, max_mib=64):
    report = HistoricalLedgers(root, target_job_ids, target_project_ids, max_mib)
    scan(report)
    return report.ledgers()


def main(argv=None):
    try:
        args = arguments(argv)
    except (ValueError, OverflowError, OSError):
        print('{"error":"invalid_arguments"}')
        return 2
    report = Report(args)
    scan(report)
    result = report.result()
    output = dict(command=args.command, window=args.window, result=result, coverage=report.coverage)
    if args.format == 'json':
        print(json.dumps(output, allow_nan=False, separators=(',', ':')))
    else:
        for key, value in output.items():
            print(key, json.dumps(value, allow_nan=False, sort_keys=True))
    return int(not report.coverage['files_scanned'] or result.get('snapshot', {}).get('status', 'ok') != 'ok')


if __name__ == '__main__':
    sys.exit(main())
