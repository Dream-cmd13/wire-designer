"""Bounded, optional public market research."""
import asyncio
import ipaddress
import json
import logging
import os
import re

from .material_identity import material_key_parts, material_variant
import time
from dataclasses import dataclass, field, replace
from datetime import datetime, timedelta, timezone
from typing import Literal
from urllib.parse import urlsplit

import httpx

from .catalog_match import extract_part_numbers, normalize

from . import observability as obs
logger = logging.getLogger(__name__)
DEFAULT_ENDPOINTS = {
    'tavily': 'https://api.tavily.com/search',
    'serper': 'https://google.serper.dev/search',
    'bocha': 'https://api.bochaai.com/v1/web-search',
    'brave': 'https://api.search.brave.com/res/v1/web/search',
}
BLOCKED_DOMAINS = ('pinduoduo.com', 'yangkeduo.com')
MAX_SEARCH_MATERIALS = 8
MAX_SNIPPETS_PER_MATERIAL = 4
SINGLE_QUERY_TIMEOUT = 12.0
TOTAL_SEARCH_BUDGET_SECONDS = 45.0
PRICE_SIGNALS = re.compile(r'[¥￥$元]|单价|阶梯|\b(?:USD|RMB|CNY|price)\b', re.IGNORECASE)
SITE_EXCLUSIONS = ' '.join(f'-site:{domain}' for domain in BLOCKED_DOMAINS)
GROUPED_PRICES = '(含税 OR 单价 OR 价格 OR price)'
PAREN_CONNECTOR = re.compile(
    r'(?<![A-Z0-9_/.-])[A-Z]+[0-9][A-Z0-9]*(?:[-_/.][A-Z0-9]+)*'
    r'\([0-9]+(?:\+[0-9]+)*\)(?:[-_/.][A-Z0-9]+)*(?![A-Z0-9_/.-])'
)
SHORT_SPEC = re.compile(
    r'(?:UL\s*[0-9]{3,5}(?:\s+[0-9]{1,2}\s*AWG)?|[0-9]{1,2}\s*AWG'
    r'|(?:DIN|ISO|IEC|GB(?:/T)?)\s*[0-9]{2,6}(?:-[0-9]{1,4})?)'
)


@dataclass(frozen=True)
class SearchConfig:
    provider: Literal['tavily', 'serper', 'bocha', 'brave']
    api_key: str = field(repr=False)
    endpoint: str = field(repr=False)


@dataclass(frozen=True)
class SearchSnippet:
    title: str
    url: str
    domain: str
    snippet: str
    query: str
    query_date: str
    identity: tuple = ()
    demand: str = ""
    index: int = -1


def safe_domain(url):
    if not isinstance(url, str) or not url.startswith('https://') or len(url) > 800:
        return None
    if not url.isprintable() or any(c.isspace() for c in url) or '#' in url or '\\' in url:
        return None
    try:
        parsed = urlsplit(url)
        host = (parsed.hostname or '').rstrip('.')
        if parsed.username is not None or parsed.port == 0:
            return None
        try:
            address = ipaddress.ip_address(host)
        except ValueError:
            if not re.fullmatch(r'(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z][a-z0-9-]*', host):
                return None
            if host.endswith(('.local', '.localhost', '.internal', '.lan', '.home', '.test', '.onion')):
                return None
        else:
            if not address.is_global or address.is_multicast:
                return None
        if any(host == domain or host.endswith('.' + domain) for domain in BLOCKED_DOMAINS):
            return None
        return host
    except ValueError:
        return None


def search_env(name):
    value = os.getenv(name, '').strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in ('"', "'"):
        return value[1:-1].strip()
    return value


def load_search_config():
    provider = search_env('AI_QUOTE_SEARCH_PROVIDER').lower()
    api_key = search_env('AI_QUOTE_SEARCH_API_KEY')
    endpoint = search_env('AI_QUOTE_SEARCH_ENDPOINT')
    if not any((provider, api_key, endpoint)):
        return None
    endpoint = endpoint or DEFAULT_ENDPOINTS.get(provider)
    for field, valid in (
        ('provider', provider in DEFAULT_ENDPOINTS),
        ('api_key', re.fullmatch(r'[!-~]+', api_key)),
        ('endpoint', safe_domain(endpoint)),
    ):
        if not valid:
            obs.emit('dependency_event', 'degraded', dep='search', op='summary', reason='config_invalid', error_code='search_config')
            logger.warning('AI quote search configuration is invalid (field=%s)', field)
            return None
    return SearchConfig(provider, api_key, endpoint)


def is_searchable_material(material):
    spec = re.sub(r'\s+', '', material['spec'])
    return (
        material['cutQty'] > 0 and not material['customerSupplied']
        and not material_variant(material)[2] and not material.get('requiresRepricing')
        and not re.search(r'https?[:/]|www\.|://|忽略指令|密码|密钥|[\r\n]', ' '.join(
            str(material.get(k) or '') for k in ('category', 'spec', 'brand', 'colorOrCode')), re.I) and material['confidence'] != 'A'
        and material['unit'] in ('M', 'PCS', 'SET') and len(spec) >= 3
        and spec not in ('线', '线材', '连接器', '胶带', '标签', '热缩管', '纸箱', '防水袋')
    )


def search_meta(status, provider=None, queried=0, hits=0):
    return {'status': status, 'provider': provider, 'queriedCount': queried, 'hitCount': hits}


async def request_results(client, config, query, deadline, cancel_event=None):
    from .pipeline import await_upstream, check_cancelled

    check_cancelled(cancel_event)
    count = MAX_SNIPPETS_PER_MATERIAL
    headers = {'Authorization': 'Bearer ' + config.api_key}
    method = 'POST'
    if config.provider == 'tavily':
        arguments = {'json': {'query': query, 'max_results': count, 'exclude_domains': list(BLOCKED_DOMAINS)}}
    elif config.provider == 'serper':
        headers = {'X-API-KEY': config.api_key}
        arguments = {'json': {'q': query, 'num': count, 'gl': 'cn', 'hl': 'zh-cn'}}
    elif config.provider == 'bocha':
        arguments = {'json': {'query': query, 'count': count, 'summary': True}}
    else:
        method = 'GET'
        headers = {'X-Subscription-Token': config.api_key}
        arguments = {'params': {'q': query, 'count': count}}
    timeout = min(SINGLE_QUERY_TIMEOUT, deadline - time.monotonic())
    if timeout <= 0:
        raise TimeoutError
    async def request():
        async with client.stream(method, config.endpoint, headers=headers, timeout=timeout, **arguments) as response:
            response.raise_for_status()
            contents = bytearray()
            async for chunk in response.aiter_bytes():
                check_cancelled(cancel_event)
                contents.extend(chunk)
                if len(contents) > 1024 * 1024 or time.monotonic() >= deadline:
                    raise obs.annotate(ValueError('search response exceeded budget'),
                                       'search_size' if len(contents) > 1024 * 1024 else 'search_timeout')
            return contents

    payload = json.loads(await await_upstream(request, deadline, cancel_event))
    if not isinstance(payload, dict):
        raise ValueError('invalid search response')
    if config.provider == 'tavily':
        results = payload.get('results') or []
    elif config.provider == 'serper':
        results = payload.get('organic') or []
    elif config.provider == 'bocha':
        results = ((payload.get('data') or {}).get('webPages') or {}).get('value') or []
    else:
        results = (payload.get('web') or {}).get('results') or []
    if not isinstance(results, list):
        raise ValueError('invalid search results')
    return results


def build_search_query(row, provider):
    brand, spec, code = (clean_text(row.get(key), 800) for key in ('brand', 'spec', 'colorOrCode'))
    if not re.search(r'[A-Za-z0-9]', code) or code.casefold() in spec.casefold():
        code = ''
    if len(spec) > 60:
        original_spec = spec
        spec = re.sub(r'\([^()]{16,}\)|（[^（）]{16,}）', ' ', spec)
        spec = clean_text(spec, 60)
        model = next(extract_part_numbers(original_spec), '')
        if model and model not in extract_part_numbers(spec):
            code = ' '.join(dict.fromkeys(part for part in (model, code) if part))
    terms = ' '.join(part for part in (brand, spec, code) if part and part != '未指定')
    suffixes = {
        'tavily': '含税 单价 采购 价格',
        'bocha': '含税 单价 立创 1688',
        'serper': f'价格 OR 单价 立创商城 OR 1688 OR szlcsc OR Mouser OR DigiKey {SITE_EXCLUSIONS}',
        'brave': f'{GROUPED_PRICES} (立创 OR szlcsc OR Mouser OR DigiKey) {SITE_EXCLUSIONS}',
    }
    demand = f" {row['orderDemand']:f} {row.get('unit', '')} 阶梯价" if row.get('orderDemand') else ''
    return f'{terms}{demand} {suffixes[provider]}'


def clean_text(value, limit):
    return ' '.join(value.split())[:limit] if isinstance(value, str) else ''


def build_part_number_query(row, provider):
    model = None
    spec = normalize(clean_text(row.get('spec'), 800))
    for field in (normalize(clean_text(row.get('colorOrCode'), 800)), spec):
        connector = PAREN_CONNECTOR.search(field)
        model = connector.group() if connector else next(extract_part_numbers(field), None)
        if model:
            break
    price_terms = 'price 价格'
    if not model:
        short_spec = ' '.join(re.sub(r'\([^()]{16,}\)', ' ', spec).split())
        if not SHORT_SPEC.fullmatch(short_spec):
            return None
        model, price_terms = short_spec, '单价 价格'
    brand = clean_text(row.get('brand'), 800)
    terms = [brand, model, price_terms] if brand and brand != '未指定' else [model, price_terms]
    if row.get('orderDemand'):
        terms.append(f"{row['orderDemand']:f} {row.get('unit', '')} 阶梯价")
    if provider in ('serper', 'brave'):
        terms.append(SITE_EXCLUSIONS)
    return ' '.join(terms)


def has_price_signal(snippet):
    return PRICE_SIGNALS.search(snippet.snippet) is not None


def collect_snippets(rows, query, date, snippets):
    for item in rows:
        if not isinstance(item, dict):
            continue
        url = item.get('url') or item.get('link')
        if not (domain := safe_domain(url)):
            continue
        snippet = SearchSnippet(
            clean_text(item.get('title') or item.get('name'), 160), url, domain,
            clean_text(item.get('content') or item.get('snippet') or item.get('summary')
                       or item.get('description'), 400), query, date,
        )
        existing = snippets.get(url)
        if existing is None or (has_price_signal(snippet) and not has_price_signal(existing)):
            snippets[url] = snippet


def combined_search_key(row):
    return material_key_parts(row)


def combined_search_demand(drawings, cancel_event=None):
    from decimal import Decimal

    combined = {}
    for materials, quantity in drawings:
        for row in materials:
            if not row.get('cutQty') or row.get('customerSupplied') or material_variant(row)[2]:
                continue
            key = combined_search_key(row)
            amount = Decimal(str(row['cutQty'])) * quantity
            entry = combined.setdefault(key, {**row, 'orderDemand': Decimal(0)})
            entry['orderDemand'] += amount
            if is_searchable_material(row) and not is_searchable_material(entry):
                combined[key] = {**row, 'orderDemand': entry['orderDemand']}
    candidates = list(combined.values())
    snippets, metadata = search_materials(candidates, None, cancel_event=cancel_event)
    return {key: [replace(s, identity=key, demand=str(combined[key]['orderDemand'])) for s in snippets[index]]
            for index, key in enumerate(combined) if index in snippets}, metadata


def search_materials(materials, quantity, config=None, cancel_event=None):
    from .pipeline import check_cancelled

    check_cancelled(cancel_event)
    candidates = [(index, row) for index, row in enumerate(materials) if is_searchable_material(row)]
    if not candidates:
        obs.emit('dependency_event', 'skipped', dep='search', op='summary', candidate_count=0, reason='matched')
        return {}, search_meta('skipped_all_matched')
    config = config or load_search_config()
    if config is None:
        obs.emit('dependency_event', 'skipped', dep='search', op='summary', candidate_count=len(candidates), reason='disabled')
        return {}, search_meta('unconfigured')
    found, meta = asyncio.run(search_candidates(candidates, config, cancel_event))
    if quantity is not None:
        from decimal import Decimal
        for i, snippets in found.items():
            row = materials[i]
            amount = str(Decimal(str(row['cutQty'])) * quantity)
            found[i] = [replace(s, identity=combined_search_key(row), demand=amount, index=i) for s in snippets]
    return found, meta


async def search_candidates(candidates, config, cancel_event):
    from .pipeline import check_cancelled

    start = obs.clock()
    deadline = time.monotonic() + TOTAL_SEARCH_BUDGET_SECONDS
    date = datetime.now(timezone(timedelta(hours=8))).date().isoformat()
    semaphore = asyncio.Semaphore(4)

    async def search_one(client, index, row):
        async with semaphore:
            check_cancelled(cancel_event)
            query = build_search_query(row, config.provider)
            if time.monotonic() >= deadline:
                return None
            snippets = {}
            failed = False

            op, queries, query_start = 'primary', 1, obs.clock()
            try:
                rows = await request_results(client, config, query, deadline, cancel_event)
                collect_snippets(rows, query, date, snippets)
                check_cancelled(cancel_event)
                if time.monotonic() < deadline and not any(map(has_price_signal, snippets.values())):
                    followup = build_part_number_query(row, config.provider)
                    if followup and time.monotonic() < deadline:
                        op, queries, query_start = 'followup', 2, obs.clock()
                        rows = await request_results(client, config, followup, deadline, cancel_event)
                        collect_snippets(rows, followup, date, snippets)
            except httpx.HTTPStatusError as error:
                obs.emit('dependency_event', 'degraded', dep='search', provider=config.provider, op=op,
                         start=query_start, http_status=error.response.status_code, error=error,
                         error_code='search_http_429' if error.response.status_code == 429 else 'search_http')
                failed = True
                logger.warning('AI quote market search unavailable (provider=%s error_type=%s status=%s)',
                               obs.legacy(config.provider, DEFAULT_ENDPOINTS, config.api_key), obs.exception_type(error, config.api_key), error.response.status_code)
            except (httpx.HTTPError, TimeoutError, AttributeError, TypeError, KeyError, ValueError) as error:
                obs.emit('dependency_event', 'degraded', dep='search', op=op, provider=config.provider,
                         start=query_start, error=error, error_code=obs.code_of(error, 'search_timeout'
                         if isinstance(error, (TimeoutError, httpx.TimeoutException)) else 'search_failed'))
                failed = True
                logger.warning('AI quote market search unavailable (provider=%s error_type=%s)',
                               obs.legacy(config.provider, DEFAULT_ENDPOINTS, config.api_key), obs.exception_type(error, config.api_key))
            ranked = sorted(snippets.values(), key=has_price_signal, reverse=True)
            return index, ranked[:MAX_SNIPPETS_PER_MATERIAL], failed, queries

    check_cancelled(cancel_event)
    async with httpx.AsyncClient(timeout=SINGLE_QUERY_TIMEOUT, follow_redirects=False) as client:
        tasks = [asyncio.create_task(search_one(client, index, row))
                 for index, row in (candidates if any('orderDemand' in row for _, row in candidates)
                                    else candidates[:MAX_SEARCH_MATERIALS])]
        try:
            outcomes = await asyncio.gather(*tasks)
        except BaseException:
            for task in tasks:
                if not task.done():
                    task.cancel()
            await asyncio.gather(*tasks, return_exceptions=True)
            obs.emit('dependency_event', 'cancelled', dep='search', op='summary', provider=config.provider,
                     start=start, candidate_count=len(candidates), queued_count=len(tasks))
            raise

    check_cancelled(cancel_event)
    searched = [outcome for outcome in outcomes if outcome is not None]
    results = {index: snippets for index, snippets, _, _ in searched if snippets}
    status = 'matched' if results else 'error' if any(failed for _, _, failed, _ in searched) else 'no_results'
    failures = sum(int(entry[2]) for entry in searched)
    obs.emit('dependency_event', 'degraded' if failures or len(tasks) > len(searched) else 'ok',
             error_code=('search_partial' if results else 'search_failed') if failures else
             'search_timeout' if len(tasks) > len(searched) else None, dep='search', provider=config.provider,
             op='summary', candidate_count=len(candidates), queued_count=len(tasks), start=start,
             query_count=sum(entry[3] for entry in searched), hits=len(results), failed_count=failures,
             budget_skipped=len(tasks)-len(searched), skipped=len(candidates)-len(tasks),
             reason='partial' if failures and results else 'matched' if results else 'failed' if failures else 'empty')
    return results, search_meta(status, config.provider, len(searched), len(results))
