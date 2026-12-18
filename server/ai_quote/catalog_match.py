"""Read purchasing prices with the caller's RLS and match only unique candidates."""
import json
import logging
import math
import re
import unicodedata
from dataclasses import dataclass

import httpx

from .material_identity import (COLORS, SINGLE, color_tokens, material_variant, metadata,
                                normalize_material_spec_key)

logger = logging.getLogger(__name__)
PAGE_SIZE = 1000
MAX_PAGES = 10
MODEL_TOKEN = re.compile(r'[A-Z0-9]+(?:[-_/.][A-Z0-9]+)*')
GENERIC_MODEL = re.compile(r'^(?:UL\d+|\d+AWG(?:X\d+C?)?|\d+WAG|L?\d+(?:\.\d+)?'
                           r'(?:MM2?|CM|M|TS|V|A|C|PIN|P)|CAT\d+E?|IP\d+|OD\d.*)$')
DATE_MODEL = re.compile(r'(?:19|20)[0-9]{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12][0-9]|3[01])')
NUMERIC_MODEL_PREFIX = re.compile(r'[/._+%¥$€£Ω±ΦØ×-]\s*$')
NUMERIC_MODEL_SUFFIX = re.compile(
    r'^[._-]|^\s*(?:[/+%¥$€£Ω×]|(?:MM2?|CM|KM|M|AWG|WAG|TS|V|A|C|PIN|P|PCS|SET|KG|MG|G|MA|MV|W|'
    r'KΩ|OHM|HZ|KHZ|MHZ|USD|RMB|CNY)(?![A-Z0-9])|毫米|厘米|米(?!制)|千克|克|平方|伏|安培|欧姆|元|芯|个|件|只|套)'
)


@dataclass(frozen=True)
class CatalogPriceEntry:
    resource_id: str
    kind: str
    code: str
    name: str
    model: str
    spec: dict
    unit: str
    price: float
    source_name: str
    specification: list | dict | None = None
    price_name: str = ''


@dataclass(frozen=True)
class MaterialMatch:
    price: float
    confidence: str
    source_channel: str
    source_type: str
    review_advice: str
    model: str
    name: str


@dataclass(frozen=True)
class HistoricalPriceEntry:
    platform_no: str
    source_excel_file: str
    category: str
    spec: str
    brand: str
    unit: str
    price: float
    color: str = ''


from . import observability as obs


def fetch_pages(client, table, params):
    dep = {'catalog_items': 'catalog', 'material_prices': 'prices'}.get(table, 'historical')
    started, reason, status, pages = obs.clock(), 'empty', None, 0
    try:
        rows = []
        for index in range(MAX_PAGES):
            start = index * PAGE_SIZE
            reason, pages, status = 'transport', index+1, None
            response = client.get(f'/rest/v1/{table}', params={**params, 'order': 'id.asc'},
                                  headers={'Range': f'{start}-{start + PAGE_SIZE - 1}', 'Prefer': 'count=exact'})
            status = response.status_code
            response.raise_for_status()
            reason = 'invalid_page'
            page = response.json()
            if not isinstance(page, list) or any(not isinstance(row, dict) for row in page):
                raise ValueError('invalid catalog response')
            rows.extend(page)
            reason = 'completed' if rows else 'empty'
            total = response.headers.get('Content-Range', '').rsplit('/', 1)[-1]
            if total.isdecimal():
                if len(rows) >= int(total):
                    return rows
            elif len(page) < PAGE_SIZE:
                return rows
        # Never use a partial index to prove that a match is unique.
        reason = 'page_limit'
        raise ValueError('catalog pagination limit reached')
    except Exception as error:
        obs.emit('dependency_event', 'degraded', dep=dep, op='fetch', reason=reason, pages=pages,
                 rows=len(rows), http_status=status, error_code=dep+'_failed', error=error, start=started)
        raise
    finally:
        if reason in ('completed', 'empty'):
            obs.emit('dependency_event', dep=dep, op='fetch', reason=reason, pages=pages, rows=len(rows),
                     http_status=status, start=started)


def fetch_catalog_prices(client):
    try:
        catalog = fetch_pages(client, 'catalog_items', {
            'select': 'id,kind,code,name,model,description,spec',
            'kind': 'in.(connector,wire,overmold)',
        })
        prices = fetch_pages(client, 'material_prices', {
            'select': 'resource_id,kind,name,specification,unit,tax_included_price,source_name,quote_date,moq_note',
        })
        by_id = {row['id']: row for row in catalog}
        entries = []
        for row in prices:
            item = by_id.get(row['resource_id'])
            raw_price = row['tax_included_price']
            if not item or raw_price is None or isinstance(raw_price, bool):
                continue
            price = float(raw_price)
            if not math.isfinite(price) or price < 0:
                continue
            kind = row['kind']
            if item['kind'] != ('overmold' if kind in ('inner-mold', 'outer-mold') else kind):
                continue
            specification = row.get('specification')
            if isinstance(specification, str):
                specification = json.loads(specification)
            entries.append(CatalogPriceEntry(
                row['resource_id'], kind, item.get('code') or '', item.get('name') or '',
                item.get('model') or '', item.get('spec') or {}, row['unit'], price,
                row.get('source_name') or '', specification, row.get('name') or '',
            ))
        obs.emit('dependency_event', dep='prices', op='summary', accepted=len(entries),
                 skipped=len(prices)-len(entries), reason='filtered' if len(entries) < len(prices) else 'completed')
        return entries
    except (httpx.HTTPError, AttributeError, KeyError, TypeError, ValueError, OverflowError) as error:
        if 'prices' in locals():
            obs.emit('dependency_event', 'degraded', dep='prices', reason='format', error=error, error_code='prices_failed')
        logger.warning('AI quote purchasing catalog unavailable (%s)', obs.exception_type(error))
        return []


def fetch_historical_bom_prices(client):
    units = {'M': 'M', '米': 'M', 'PCS': 'PCS', '个': 'PCS', '件': 'PCS', '只': 'PCS',
             'SET': 'SET', '套': 'SET'}
    try:
        rows = fetch_pages(client, 'finished_harness_cost_analyses', {
            'select': 'platform_no,source_excel_file,bom_items',
        })
    except (httpx.HTTPError, AttributeError, TypeError, ValueError) as error:
        logger.warning('AI quote historical catalog unavailable (%s)', obs.exception_type(error))
        return []
    entries = []
    candidates = 0
    for row in rows:
        items = row.get('bom_items')
        if not isinstance(items, list):
            continue
        for item in items:
            candidates += 1
            if not isinstance(item, dict) or isinstance(item.get('unitPrice'), bool):
                continue
            try:
                price = float(item.get('unitPrice'))
            except (ValueError, TypeError, OverflowError):
                continue
            spec = str(item.get('spec') or '').strip()
            category = str(item.get('category') or item.get('type') or '')
            unit = units.get(normalize(str(item.get('unit') or '')))
            if item.get('customerSupplied') is True or '客供' in category + spec + str(item.get('note') or ''):
                continue
            if spec and unit and math.isfinite(price) and price > 0:
                entries.append(HistoricalPriceEntry(
                    str(row.get('platform_no') or ''), str(row.get('source_excel_file') or ''),
                    category, spec, str(item.get('brand') or ''), unit, price, str(item.get('colorOrCode') or ''),
                ))
    obs.emit('dependency_event', dep='historical', op='summary', accepted=len(entries), skipped=candidates-len(entries))
    return entries


def normalize(value):
    return unicodedata.normalize('NFKC', value).strip().upper()


def compact_model(value):
    return re.sub(r'[-_]', '', value)


def numeric_model_key(token):
    if not re.fullmatch(r'[0-9]+(?:-[0-9]+)*', token):
        return None
    digits = token.replace('-', '')
    return digits if len(digits) >= 7 and not DATE_MODEL.fullmatch(digits) else None


def is_alphanumeric_model(token):
    return len(token) >= 5 and re.search('[A-Z]', token) is not None and re.search('[0-9]', token) is not None


def is_historical_alphanumeric_model(token):
    return (is_alphanumeric_model(token) and not GENERIC_MODEL.fullmatch(token)
            and (token[0].isalpha() or re.search('[A-Z]{2}', token) is not None))


def numeric_token_key(text, match):
    key = numeric_model_key(match.group())
    if key and not NUMERIC_MODEL_PREFIX.search(text[:match.start()]) and not NUMERIC_MODEL_SUFFIX.match(text[match.end():]):
        return key
    return None


def extract_part_numbers(value):
    text = normalize(value)
    for match in MODEL_TOKEN.finditer(text):
        token = match.group()
        if is_historical_alphanumeric_model(token) or numeric_token_key(text, match):
            yield token


def historical_model_tokens(entry):
    spec = normalize(entry.spec)
    non_model_categories = ('电线', '线材', '网线', '热缩管', '号码管', '套管', '标签',
                            '胶带', '防水袋', '纸箱', '紙箱', '外箱', '客供')
    if '+' in spec or any(label in entry.category + spec for label in non_model_categories):
        return []
    return list(extract_part_numbers(spec))


def exact_model(item, entry):
    fields = [normalize(value) for value in (item.spec, item.colorOrCode)]
    note = normalize(item.note)
    text = ' '.join([*fields, note])
    if isinstance(entry, HistoricalPriceEntry):
        if '+' in fields[0]:
            return False
        tokens = historical_model_tokens(entry)
        if any(is_alphanumeric_model(token) and
               re.search(rf'(?<![A-Z0-9_/.-]){re.escape(token)}(?![A-Z0-9_/.-])', text)
               for token in tokens):
            return True
    else:
        tokens = [normalize(value) for value in (entry.model, entry.code)]
        for token in tokens:
            if not is_alphanumeric_model(token) or GENERIC_MODEL.fullmatch(token):
                continue
            if re.search(rf'(?<![A-Z0-9_/.-]){re.escape(token)}(?![A-Z0-9_/.-])', text):
                return True
            if any(compact_model(field) == compact_model(token) for field in fields):
                return True

    numeric_keys = {key for token in tokens if (key := numeric_model_key(token))}
    return bool(numeric_keys) and any(
        numeric_token_key(field, match) in numeric_keys
        for field in (*fields, note) for match in MODEL_TOKEN.finditer(field)
    )


def compatible(item, entry):
    historical = isinstance(entry, HistoricalPriceEntry)
    attrs = {} if historical else dict(entry.spec)
    if not historical:
        if isinstance(entry.specification, dict):
            attrs.update(entry.specification)
        elif isinstance(entry.specification, list) and entry.kind == 'wire':
            attrs.update(zip(('kind', 'awg', 'coreCount', 'shielded', 'jacketMaterial', 'jacketColor'), entry.specification))
    label = entry.spec if historical else ' '.join((entry.model, entry.name, entry.price_name))
    brand = metadata(entry.brand if historical else attrs.get('brand'))
    if brand != metadata(item.brand):
        return False
    if historical and entry.category and item.category != entry.category:
        kinds = ('端子', '胶壳', '号码管', '胶带', '热缩管', '套管')
        if any((k in entry.category) != (k in item.category) for k in kinds):
            return False
    if '客供' in label:
        return False
    _, variant, unknown = material_variant(item.model_dump())
    if unknown:
        return False
    explicit = metadata(entry.color if historical else attrs.get('jacketColor') or attrs.get('color'))
    colors = color_tokens(label)
    if explicit in COLORS:
        colors.add(COLORS[explicit])
    if colors and (len(colors) > 1 or variant not in colors):
        return False
    if item.unit == 'M':
        single = SINGLE.search(normalize_material_spec_key(item.spec))
        if single and (not colors or variant not in colors or attrs.get('coreCount', 1) != 1):
            return False
        requested, actual = wire_features(normalize(item.spec)), wire_features(normalize(label))
        if any(actual[k] != requested[k] for k in requested.keys() & actual.keys()):
            return False
        if historical and single and any(actual.get(k) != v for k, v in requested.items()):
            return False
        if not historical and requested and not wires_match(entry, requested, label):
            return False
    return True


def match_historical_material(item, historical_entries):
    if item.customerSupplied or '客供' in item.category + item.spec + item.note:
        return None
    allowed = [entry for entry in historical_entries
               if entry.unit == item.unit and '客供' not in entry.category + entry.spec and compatible(item, entry)]
    exact = [entry for entry in allowed if exact_model(item, entry)]
    def historical_spec(text):
        return re.sub(r'(cat\d+e?)\s+(?=网线)', r'\1', normalize_material_spec_key(text))
    spec = historical_spec(item.spec)
    hits = exact or ([entry for entry in allowed if historical_spec(entry.spec) == spec]
                     if len(spec) >= 6 and not DATE_MODEL.fullmatch(spec.replace('-', ''))
                     and not GENERIC_MODEL.fullmatch(normalize(spec)) else [])
    if len({(round(e.price, 4), normalize_material_spec_key(e.spec), metadata(e.brand)) for e in hits}) != 1:
        return None
    entry = min(hits, key=lambda hit: (hit.platform_no, hit.source_excel_file, hit.spec, hit.price))
    platform = entry.platform_no
    return MaterialMatch(round(entry.price, 4), 'A', f'历史成品成本库（{platform}）',
                         '历史成品成本库', f'已命中历史实单成本（{platform}），请按当前批量复核',
                         '', entry.spec)


def wire_features(text):
    signals = {}
    for key, pattern, parse in (
        ('coreCount', r'(?<![0-9])(\d+)\s*(?:芯|C(?![A-Z0-9]))', int),
        ('ulNumber', r'(?<![A-Z0-9])(UL\s*\d{4})(?![A-Z0-9])', lambda value: value.replace(' ', '')),
        ('awg', r'(?<![0-9])(\d+)\s*AWG(?![A-Z0-9])', int),
        ('conductorAreaMm2', r'(?<![0-9.])(\d+(?:\.\d+)?)\s*(?:平方|MM\^?2)', float),
        ('jacketMaterial', r'(?<![A-Z])(PVC|PUR|TPE|硅胶)(?![A-Z])', str),
    ):
        values = {parse(value) for value in re.findall(pattern, text)}
        if len(values) > 1:
            return {}
        if values:
            signals[key] = values.pop()
    bare = re.sub(r'(?:非|无|不)屏蔽', '', text)
    unshielded = bare != text
    shielded = '屏蔽' in bare
    if unshielded and shielded:
        return {}
    if unshielded or shielded:
        signals['shielded'] = shielded
    return signals


def wires_match(entry, features, label=None):
    keys = ('kind', 'awg', 'coreCount', 'shielded', 'jacketMaterial', 'jacketColor',
            'outerDiameterMm', 'ulNumber', 'coreColors', 'conductorAreaMm2')
    spec = entry.spec
    if isinstance(entry.specification, dict):
        spec = {**spec, **entry.specification}
    if isinstance(entry.specification, list):
        spec = {**spec, **dict(zip(keys, entry.specification))}
    parsed = wire_features(normalize(label or entry.price_name))
    for key, expected in features.items():
        actual = spec.get(key)
        if actual is None or actual == '':
            actual = parsed.get(key)
        if key == 'ulNumber':
            if normalize(str(actual)).replace(' ', '').removeprefix('UL') != expected.removeprefix('UL'):
                return False
        elif key == 'jacketMaterial':
            if normalize(str(actual)).replace('硅胶', 'SILICONE') != expected.replace('硅胶', 'SILICONE'):
                return False
        elif type(expected) is bool:
            if actual is not expected:
                return False
        elif actual != expected:
            return False
    return True


def format_match(entry, confidence):
    model = entry.model or entry.code
    label = '精确' if confidence == 'A' else '规格'
    reference = f'（{entry.source_name}）' if entry.source_name else ''
    return MaterialMatch(entry.price, confidence, f'系统物料库（{label}匹配 {model or entry.name}）',
                         '系统物料库', f'已命中系统采购价{reference}，复核用量即可', model, entry.name)


def match_material(item, entries):
    if item.customerSupplied or '客供' in item.category + item.spec + item.note:
        return None
    if item.unit == 'M':
        allowed = [entry for entry in entries if entry.unit == '元/米' and entry.kind == 'wire']
    elif item.unit in ('PCS', 'SET'):
        allowed = [entry for entry in entries if entry.unit == '元/个'
                   and entry.kind in ('connector', 'inner-mold', 'outer-mold')]
    else:
        return None

    # Preserve distinct purchasing specifications even when a resource has the same name and model.
    candidates = []
    for entry in allowed:
        if entry not in candidates:
            candidates.append(entry)
    exact = [entry for entry in candidates if exact_model(item, entry)]
    if len(exact) > 1:
        return None
    candidates = [e for e in candidates if compatible(item, e)]
    exact = [e for e in exact if e in candidates]
    if exact:
        return format_match(exact[0], 'A')

    def name_key(value):
        return re.sub(r'(?<=[\u4e00-\u9fff])\s+(?=[\u4e00-\u9fff])', '', normalize(value))
    names = {name_key(value) for value in (item.category, item.spec)}
    generic = {'线', '线材', '连接器', '外模', '内模', '插头', '端子', '电缆', '模具', '导线',
               'WIRE', 'CONNECTOR', 'CABLE', 'PVC', 'PUR', 'TPE', '硅胶'}
    named = [entry for entry in candidates if any(
        (key := name_key(label)) in names and key not in generic and not GENERIC_MODEL.fullmatch(key)
        for label in (entry.name, entry.price_name) if label
    )]
    if len(named) == 1:
        return format_match(named[0], 'B')

    text = normalize(' '.join((item.category, item.spec, item.colorOrCode, item.note)))
    if item.unit == 'M':
        features = wire_features(text)
        if not {'coreCount', 'shielded'} <= features.keys() or not {'ulNumber', 'awg', 'conductorAreaMm2'} & features.keys():
            return None
        hits = [entry for entry in candidates if wires_match(entry, features)]
    else:
        kinds = [value for value, marker in (('outer-mold', '外模'), ('inner-mold', '内模')) if marker in text]
        forms = [value for value, marker in (('straight', '直头'), ('bent', '弯头')) if marker in text]
        if len(kinds) != 1 or len(forms) != 1:
            return None
        form_name = 'outerForm' if kinds[0] == 'outer-mold' else 'innerForm'
        hits = [entry for entry in candidates if entry.kind == kinds[0] and entry.spec.get(form_name) == forms[0]]
    return format_match(hits[0], 'B') if len(hits) == 1 else None
