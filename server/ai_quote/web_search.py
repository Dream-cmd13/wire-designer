"""Bounded, optional public market research."""
import ipaddress
import json
import logging
import os
import re
import time
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Literal
from urllib.parse import urlsplit

import httpx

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


def load_search_config():
    provider = os.getenv('AI_QUOTE_SEARCH_PROVIDER', '').strip().lower()
    api_key = os.getenv('AI_QUOTE_SEARCH_API_KEY', '').strip()
    if not provider or not api_key:
        return None
    endpoint = os.getenv('AI_QUOTE_SEARCH_ENDPOINT', '').strip() or DEFAULT_ENDPOINTS.get(provider)
    if provider not in DEFAULT_ENDPOINTS or not safe_domain(endpoint) or not re.fullmatch(r'[!-~]+', api_key):
        logger.warning('AI quote search configuration is invalid')
        return None
    return SearchConfig(provider, api_key, endpoint)


def is_searchable_material(material):
    spec = re.sub(r'\s+', '', material['spec'])
    return (
        material['cutQty'] > 0 and not material['customerSupplied'] and material['confidence'] != 'A'
        and material['unit'] in ('M', 'PCS', 'SET') and len(spec) >= 3
        and spec not in ('线', '线材', '连接器', '胶带', '标签', '热缩管', '纸箱', '防水袋')
    )


def search_meta(status, provider=None, queried=0, hits=0):
    return {'status': status, 'provider': provider, 'queriedCount': queried, 'hitCount': hits}


def request_results(client, config, query, deadline):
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
    with client.stream(method, config.endpoint, headers=headers, timeout=timeout, **arguments) as response:
        response.raise_for_status()
        contents = bytearray()
        for chunk in response.iter_bytes():
            contents.extend(chunk)
            if len(contents) > 1024 * 1024 or time.monotonic() >= deadline:
                raise ValueError('search response exceeded budget')
    payload = json.loads(contents)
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
    terms = ' '.join(part for part in (brand, spec, code) if part and part != '未指定')
    suffixes = {
        'tavily': '含税 单价 采购 价格',
        'bocha': '含税 单价 立创 1688',
        'serper': '含税 单价 立创商城 OR 1688 OR szlcsc OR Mouser -site:pinduoduo.com -site:yangkeduo.com',
        'brave': '含税 单价 立创 OR Mouser OR DigiKey -site:pinduoduo.com -site:yangkeduo.com',
    }
    return f'{terms} {suffixes[provider]}'


def clean_text(value, limit):
    return ' '.join(value.split())[:limit] if isinstance(value, str) else ''


def search_materials(materials, quantity, config=None):
    candidates = [(index, row) for index, row in enumerate(materials) if is_searchable_material(row)]
    if not candidates:
        return {}, search_meta('skipped_all_matched')
    config = config or load_search_config()
    if config is None:
        return {}, search_meta('unconfigured')
    results = {}
    queried = errors = 0
    deadline = time.monotonic() + TOTAL_SEARCH_BUDGET_SECONDS
    date = datetime.now(timezone(timedelta(hours=8))).date().isoformat()
    with httpx.Client(timeout=SINGLE_QUERY_TIMEOUT, follow_redirects=False) as client:
        for index, row in candidates[:MAX_SEARCH_MATERIALS]:
            if time.monotonic() >= deadline:
                break
            query = build_search_query(row, config.provider)
            queried += 1
            try:
                rows = request_results(client, config, query, deadline)
                snippets = {}
                for item in rows:
                    if not isinstance(item, dict):
                        continue
                    url = item.get('url') or item.get('link')
                    if (domain := safe_domain(url)) and url not in snippets:
                        snippets[url] = SearchSnippet(
                            clean_text(item.get('title') or item.get('name'), 160), url, domain,
                            clean_text(item.get('content') or item.get('snippet') or item.get('summary')
                                       or item.get('description'), 400), query, date,
                        )
                    if len(snippets) == MAX_SNIPPETS_PER_MATERIAL:
                        break
                if snippets:
                    results[index] = list(snippets.values())
            except (httpx.HTTPError, TimeoutError, AttributeError, TypeError, KeyError, ValueError) as error:
                errors += 1
                logger.warning('AI quote market search unavailable (%s)', type(error).__name__)
    status = 'matched' if results else 'error' if errors else 'no_results'
    return results, search_meta(status, config.provider, queried, len(results))
