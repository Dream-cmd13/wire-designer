"""Canonical purchasing identity. No service, workbook or model dependencies."""
import hashlib
import json
import re
import unicodedata

PREFIX = re.compile(r'^(?:(?:housing|terminal|wire|cable|jacket|plug)\s+)+(?=\S)', re.I)
AUX = re.compile(r'^(无铅焊锡丝|UV胶)\s*[（(]((?:符合)?RoHS(?:/REACH)?(?:合规|要求)?|绝缘固化用|焊接用|点胶用)[）)]$', re.I)
EMPTY = {'', '未指定', '未标注', '无', '-', '—', 'na', 'n/a', '图纸未标注'}
COLORS = {alias: group[0] for group in (
    '红 红色 rd red', '黑 黑色 bk blk black', '白 白色 wh wht white', '蓝 蓝色 bu blu blue',
    '黄 黄色 yl yel yellow', '绿 绿色 gn grn green', '橙 橙色 or org orange', '棕 棕色 br brn brown',
    '灰 灰色 gy gry grey gray', '紫 紫色 vt vio violet purple', '粉 粉色 pk pink',
) for alias in group.split()}
COLOR_TOKEN = re.compile(r'(?<![\w./+-])(' + '|'.join(sorted(COLORS, key=len, reverse=True)) + r')(?![\w./+-])')
SINGLE = re.compile(r'单芯|(?<!\d)1\s*(?:芯|c\b)|(?<![a-z0-9])ul(?:1007|1015|1061|1571|1330|1332)(?!\d)')
CABLE = re.compile(r'(?<!\d)(?:[2-9]|\d{2,})\s*(?:芯|c\b)|\d+\s*p\b|护套|外被|线被|屏蔽|同轴|网线|排线|双绞|复合缆')
PARALLEL = re.compile(r'(?<!\d)1\s*c\s*[x*✕×]\s*([2-9]|\d{2,})(?![\d.]|\s*(?:awg|mm|cm|m\b|平方))', re.I)
WIRE = {'电子线', '导线', '线材', '电线', '单芯线', '单芯电子线', 'wire'}
KEY_PREFIX = 'v2:'


def norm(value):
    return ' '.join(unicodedata.normalize('NFKC', str(value or '')).casefold().split())


def metadata(value):
    text = norm(value)
    return '' if text in EMPTY else text


def clean_material(item):
    row = dict(item)
    raw = str(row.get('spec') or '').strip()
    spec = PREFIX.sub('', raw) or raw
    if row.get('sourceTag') == '隐含辅料' and (match := AUX.fullmatch(spec)):
        spec, extra = match.groups()
        note = str(row.get('note') or '').strip()
        if extra not in note:
            row['note'] = f'{note}（{extra}）' if note else extra
    row['spec'] = spec
    if row.get('sourceTag') == '客供' or row.get('customerSupplied'):
        row.update(customerSupplied=True, sourceTag='客供', style='muted')
    elif row.get('cutQty') == 0:
        row.update(sourceTag='备选', style='muted')
    return row


def normalize_material_spec_key(spec):
    text = PREFIX.sub('', norm(spec))
    text = re.sub(r'\s*([,()])\s*', r'\1', text)
    text = re.sub(r'(?<![a-z0-9])ul\s+(?=\d{4,5}\b)', 'ul', text)
    text = re.sub(r'(?<=\d)\s+(?=(?:awg|mm2?)\b)', '', text)
    text = re.sub(r'(?<![a-z0-9-])(\d+\s*(?:c|p|芯|awg|mm2?))\s*[x×✕*]\s*(?=\d)', r'\1*', text)
    return '黑色热缩套管' if text == '黑色热缩管' else text


def color_tokens(text):
    return {COLORS[m[1]] for m in COLOR_TOKEN.finditer(norm(text))}


def cable_structure(text):
    return CABLE.search(re.sub(r'(?:不带|不含|没有|无|非|不)(?:外?护套|外被|线被|屏蔽)', '', norm(text)))


def material_variant(row):
    spec = normalize_material_spec_key(row.get('spec'))
    category = norm(row.get('category'))
    code = metadata(row.get('colorOrCode'))
    wire = norm(row.get('unit')) == 'm' and (category in WIRE or '线缆' in category or '电缆' in category)
    colors = color_tokens(spec)
    if wire and PARALLEL.search(spec) and not re.search('已逐根|已按根数|逐根合计|已计入', row.get('note', '')):
        return spec, code, True
    if wire and cable_structure(category + ' ' + spec) and '单根采购' not in row.get('note', ''):
        if re.search(r'线序|芯色|内芯', code) or (
                re.search(r'[/、,]', code) and all(c in COLORS for c in re.split(r'[/、,]', code))):
            code = ''
        return spec, COLORS.get(code, code), False
    if wire and (SINGLE.search(spec + ' ' + category) or PARALLEL.search(spec)):
        if re.fullmatch(r'(?:黄绿|yg|[红黑白蓝黄绿橙棕灰紫粉]/[红黑白蓝黄绿橙棕灰紫粉])', code) and re.search(
                r'双色绝缘|色条|条纹', spec + row.get('note', '')):
            return spec, '黄绿' if code == 'yg' else code, bool(colors)
        if code in COLORS:
            colors.add(COLORS[code])
        ambiguous = len(colors) != 1 or bool(code and code not in COLORS) or bool(
            re.search(r'红[/、]黑|黄绿|色条|条纹|\b(?:bl|yg|red-\d+)\b', spec))
        base = spec if ambiguous else norm(COLOR_TOKEN.sub('', spec))
        return base, code if ambiguous else next(iter(colors)), ambiguous
    if re.fullmatch(r'(?:cn|j|p|x|con)\d+', code) or code == '无铅' and '无铅' in spec:
        code = ''
    if '号码管' in category + spec and '底' in code and '字' in code:
        code = code.split('字')[0] + '字'
    if wire and code and code not in COLORS and re.search(r'[/、]|^bl$|^未知', code):
        return spec, code, True
    return spec, COLORS.get(code, code), False


def material_key_parts(row, item_key='single', index=0):
    row = clean_material(row)
    category = norm(row.get('category'))
    spec, variant, ambiguous = material_variant(row)
    if ambiguous:
        variant = ('?', item_key, index, variant)
    return ('线材' if category in WIRE else category, spec, norm(row.get('unit', 'PCS')),
            bool(row.get('customerSupplied')), metadata(row.get('brand')), variant,
            bool(row.get('cutQty', row.get('netQty', 1))))


def material_key(row, item_key='single', index=0):
    encoded = json.dumps(material_key_parts(row, item_key, index), ensure_ascii=False, separators=(',', ':'))
    return KEY_PREFIX + hashlib.sha256(encoded.encode()).hexdigest()


def display_color(row):
    _, variant, unknown = material_variant(row)
    raw = row.get('colorOrCode')
    return raw if metadata(raw) else '未分配' if unknown else variant


def project_price_rank(row):
    if row.get('unitPrice') is None or row.get('requiresRepricing'):
        return -1
    source = row.get('sourceType', '')
    if source == '人工修订':
        return 5
    if source == '系统物料库':
        return 4
    if '历史' in source:
        return 3
    return {'A': 4, 'B': 2, 'C': 1}.get(row.get('confidence'), 0)


def select_price(rows):
    """Never promote an unresolved tie to a group price."""
    winner = max(rows, key=project_price_rank)
    rank = project_price_rank(winner)
    prices = {r.get('unitPrice') for r in rows if project_price_rank(r) == rank}
    conflict = len(prices) > 1 and (rank in (0, 5) or any(
        not r.get('sourceType') for r in rows if project_price_rank(r) == rank))
    pending = any(r.get('requiresRepricing') for r in rows)
    if conflict or pending:
        return {**winner, 'unitPrice': None, 'confidence': 'C', 'sourceChannel': '待统一核价',
                'reviewAdvice': '请核定同组单价', 'sourceType': '待采购询价', 'sourceUrl': '',
                'matchedModel': '', 'matchedName': '', 'priceRange': '', 'queryDate': ''}, True
    return winner, False
