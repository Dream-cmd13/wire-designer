"""Read the Wanlian shop and generate local connector import artifacts, never apply SQL."""

import json
import math
import re
import shutil
import sys
import tempfile
from collections import Counter, defaultdict
from contextlib import contextmanager
from dataclasses import dataclass
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path
from uuid import NAMESPACE_URL, uuid4, uuid5


ROOT = Path(__file__).resolve().parents[1]
ENV_PATH = Path(r'D:\wanlian\wanlian\.env')
REGISTRY_KEY = r'Software\PremiumSoft\Navicat\Servers\dzg_website正式crm'
FAMILY_CATEGORIES = {
    'DP': {1501: 'DP11', 1381: 'DP13', 1382: 'DP17', 1383: 'DP21', 1606: 'DP29'},
    'DS': {1489: 'DS16', 1490: 'DS20', 1491: 'DS24', 1492: 'DS28'},
    'DF': {1564: 'DF6', 1565: 'DF8', 1566: 'DF10', 1508: 'DF12', 1605: 'DF16', 1500: 'DF20', 1607: 'DF28'},
    'LP': {1503: 'LP12', 1504: 'LP16', 1493: 'LP20', 1505: 'LP24', 1495: 'LP28'},
}
OFFICIAL = {key: (family, series) for family, categories in FAMILY_CATEGORIES.items()
            for key, series in categories.items()}
BOUNDARY = {1671: 'DSY17', 1697: 'DSY21', 1682: 'DWF16'}
EXPECTED = {'DP': 266, 'DS': 79, 'DF': 90, 'LP': 3}
SUPPLIERS = {'A500': '禾丰电子', 'A551': '英茂', 'G50145_LS': '慈溪市迅连通连接器厂'}
SOURCE = 'wanlian_shop DP/DS/DF/LP连接器导入（最低售价×0.8）'
FILE_STEM = 'dp_ds_df_lp_connectors'
IMPORT_NAME = f'20261208_import_{FILE_STEM}.sql'
ROLLBACK_NAME = f'20261208_rollback_{FILE_STEM}.sql'
WORKBOOK_NAME = 'DP_DS_DF_LP待确认料号清单_20261208.xlsx'
TABS = ('00_汇总与确认说明', '01_面板插座待确认', '02_DP螺钉压接及特殊款', '03_DS_DF屏蔽属性确认',
        '04_LP缺价与特殊项', '05_DSY与DWF边界系列', '06_本次已导入明细(参考)')


class ValidationError(ValueError):
    """An error containing only controlled diagnostic fields."""


def text(value):
    return '' if value is None else str(value).strip()


def select_credentials(source, host):
    blocks = []
    block = None
    for line in source.splitlines():
        line = line.strip().lstrip('#;').strip()
        section = re.fullmatch(r'\[([^\]]+)\]\s*(?:[#;].*)?', line)
        if section:
            block = {} if section[1].strip().lower() == 'database' else None
            if block is not None:
                blocks.append(block)
            continue
        match = re.fullmatch(r'([A-Za-z_]+)\s*=\s*(.*)', line)
        if block is None or not match:
            continue
        key, value = match[1].upper(), match[2].strip()
        if key == 'HOSTNAME':
            key = 'HOST'
        if key not in ('HOST', 'USERNAME', 'PASSWORD'):
            continue
        if key == 'HOST' and key in block:
            block = {}
            blocks.append(block)
        quoted = re.fullmatch(r"(['\"])(.*?)\1\s*(?:[#;].*)?", value)
        value = quoted[2] if quoted else re.split(r'\s+[#;]', value, maxsplit=1)[0].rstrip()
        if key in block and block[key] != value:
            block['ambiguous'] = True
        block[key] = value
    matches = [b for b in blocks if b.get('HOST') == host]
    pairs = {(b.get('USERNAME'), b.get('PASSWORD')) for b in matches}
    if not matches or len(pairs) != 1 or any(b.get('ambiguous') for b in matches):
        raise ValidationError('匹配注册表 Host 的数据库配置不存在或不唯一。')
    username, password = pairs.pop()
    if not username or not password:
        raise ValidationError('匹配的数据库配置缺少用户名或密码。')
    return username, password


def extract():
    import winreg
    import pymysql

    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, REGISTRY_KEY) as key:
        host = winreg.QueryValueEx(key, 'Host')[0]
        port = int(winreg.QueryValueEx(key, 'Port')[0])
    username, password = select_credentials(ENV_PATH.read_text(encoding='utf-8-sig'), host)
    phase = '建立连接'
    try:
        with pymysql.connect(host=host, port=port, user=username, password=password,
                             database='wanlian_shop', charset='utf8mb4', autocommit=True,
                             cursorclass=pymysql.cursors.DictCursor,
                             connect_timeout=10, read_timeout=45, write_timeout=10) as connection:
            with connection.cursor() as cursor:
                phase = '开启只读事务'
                cursor.execute('START TRANSACTION WITH CONSISTENT SNAPSHOT, READ ONLY')
                phase = '检查类目'
                ids = (*OFFICIAL, *BOUNDARY)
                placeholders = ','.join(['%s'] * len(ids))
                cursor.execute(f'SELECT id, class_name FROM gyx_shop_goods_class WHERE pid = 1011 '
                               f'AND id IN ({placeholders})', ids)
                categories = {row['id']: text(row['class_name']).removesuffix('系列') for row in cursor.fetchall()}
                if categories != {**{key: pair[1] for key, pair in OFFICIAL.items()}, **BOUNDARY}:
                    raise ValidationError('商城类目 ID、名称或父级与预期不一致。')
                phase = '读取上架 SKU'
                cursor.execute(f'''
                    SELECT g.id, g.goods_no, g.goods_name, g.goods_state, g.gc_id, g.gc_id_3,
                           gc.id AS cat_id, gc.class_name, s.id AS son_id, s.son_no,
                           s.platform_no, s.son_name, s.son_state, s.son_price_low, s.supplier, s.supplier_no
                    FROM gyx_shop_goods AS g
                    JOIN gyx_shop_goods_class AS gc ON gc.id = g.gc_id_3
                    JOIN gyx_shop_goods_son AS s ON s.goods_id = g.id
                    WHERE gc.pid = 1011 AND gc.id IN ({placeholders})
                      AND g.goods_state = 1 AND s.son_state = 1
                      AND (gc.id <> 1682 OR s.platform_no = %s OR g.goods_no = %s)
                    ORDER BY gc.id, s.id
                ''', (*ids, 'DF16J4TV', 'DF16JXTV'))
                rows = cursor.fetchall()
                phase = '读取 SKU 属性'
                son_ids = [row['son_id'] for row in rows]
                if len(son_ids) != len(set(son_ids)):
                    raise ValidationError('商城查询返回重复的 SKU ID。')
                attrs = defaultdict(lambda: defaultdict(set))
                for offset in range(0, len(son_ids), 500):
                    batch = son_ids[offset:offset + 500]
                    placeholders = ','.join(['%s'] * len(batch))
                    cursor.execute(f'SELECT son_id, attr_name, attr_value FROM gyx_shop_goods_son_attr '
                                   f'WHERE son_id IN ({placeholders})', batch)
                    for attr in cursor.fetchall():
                        name, value = text(attr['attr_name']), text(attr['attr_value'])
                        if name and value:
                            attrs[attr['son_id']][name].add(value)
                connection.rollback()
    except pymysql.MySQLError as error:
        code = error.args[0] if error.args and type(error.args[0]) is int else '未知'
        raise ValidationError(f'商城只读抽取失败：{phase}（MySQL 错误码 {code}）。') from None
    return rows, attrs


def values(attrs, key):
    return attrs.get(key, set())


def attr_text(attrs, key):
    return ' / '.join(sorted(values(attrs, key)))


def contains(name, keywords):
    return any(keyword in name for keyword in keywords)


@dataclass(frozen=True)
class Classification:
    cable: bool
    panel: bool
    solder: bool
    harness: bool
    non_solder: bool

    @property
    def eligible(self):
        return self.cable and not self.panel and self.solder and not self.harness and not self.non_solder


def classify(name, attrs):
    name = name.upper()
    terminations = values(attrs, '接线方式') | values(attrs, '端接类型')
    return Classification(
        contains(name, ('电缆', '对接', '直式插头', '弯式插头', '公插头', '母插头'))
        or '电缆连接用' in values(attrs, '安装方式'),
        contains(name, ('法兰', '面板', '前锁', '后锁', '前螺母', '后螺母', '方座', '圆座'))
        and not contains(name, ('电缆对接', '电缆公', '电缆母', '电缆插头')),
        '焊' in name or '焊线式' in terminations,
        contains(name, ('线束', 'L=1M', 'L=3M')),
        contains(name, ('螺钉', '螺丝压', 'PCB', '冷压')) or bool(terminations & {'螺钉压接', 'PCB式'}),
    )


NUMBER = r'(?:\d+(?:\.\d+)?|\.\d+)'


def numeric(match):
    value = Decimal(match)
    result = int(value) if value == value.to_integral_value() else float(value)
    return result if isinstance(result, int) or math.isfinite(result) else None


def parse_positive(raw, unit, integer=False):
    number = r'\d+' if integer else NUMBER
    match = re.fullmatch(rf'\s*(?:≥|>=|不少于)?\s*\+?({number})\s*(?:{unit})?\s*', raw, re.I)
    if match:
        value = numeric(match[1])
        if value is not None and value > 0:
            return value
    return None


def parse_temperature(raw):
    signed = rf'[+\-−]?{NUMBER}'
    match = re.fullmatch(rf'\s*({signed})\s*(?:°\s*C|℃)?\s*(?:~|～|至|到|—|–|－|-)'
                         rf'\s*({signed})\s*(?:°\s*C|℃)?\s*', raw, re.I)
    if match:
        low, high = [numeric(part.replace('−', '-')) for part in match.groups()]
        if low is not None and high is not None and low <= high:
            return {'min': low, 'max': high}
    return None


def single_parsed(attrs, key, parser):
    candidates = values(attrs, key)
    parsed = [parser(value) for value in candidates]
    if parsed and parsed[0] is not None and all(item == parsed[0] for item in parsed):
        return parsed[0]
    return None


def purchase_price(price):
    return (Decimal(str(price)) * Decimal('0.8')).quantize(Decimal('0.000001'), rounding=ROUND_HALF_UP).normalize()


def decimal_sql(value):
    return format(value, 'f')


def compact_json(value):
    return json.dumps(value, ensure_ascii=False, separators=(',', ':'), allow_nan=False)


def make_item(row, attrs):
    family, series = row['family'], row['series']
    model = text(row['platform_no'])
    name = ' '.join(text(row['son_name']).split())
    code = re.sub(r'-+', '-', re.sub(r'[^a-z0-9_-]', '-', model.lower())).strip('-')
    supplier_no = text(row['supplier_no'])
    description = text(row['goods_no'])

    def invalid(field):
        raise ValidationError(f"SKU ID {row['son_id']}：{field} 无法解析或不满足约束。")

    if (not re.fullmatch(r'[a-z0-9][a-z0-9_-]{0,99}', code) or not 1 <= len(model) <= 200
            or not 1 <= len(name) <= 200 or any('\x00' in item for item in (name, model, description))):
        invalid('code/model/name/description')
    gender = {v.lower() for v in values(attrs, '型式') if v in ('Male', 'Female')}
    if not gender:
        gender = {key for key, words in {'male': ('公插头', '公头', '公插座', '公针'),
                                         'female': ('母插头', '母头', '母插座', '母针')}.items()
                  if contains(name, words)}
    if not gender and family == 'DP':
        gender = {'male' if match == 'P' else 'female' for match in re.findall(r'/([PS])\d', model.upper())}
    if len(gender) != 1:
        invalid('connectorType')
    pins = single_parsed(attrs, 'pin数', lambda value: parse_positive(value, r'芯|PIN|P', integer=True))
    if pins is None:
        match = re.search(r'(\d+)\s*[A-Za-z]?\s*(?:芯|PIN|P\b)', name, re.I)
        pins = int(match[1]) if match else None
    if not pins:
        invalid('pinCount')
    if supplier_no not in {'A523', *SUPPLIERS} and not (
            family == 'LP' and not supplier_no and text(row['supplier']) == '海福葳科技'):
        invalid('supplier_id')
    spec = dict(connectorType=gender.pop(), series=series, pinCount=pins, rowCount=1)
    if family == 'DP':
        spec['shielded'] = False
    elif family == 'LP':
        shield = values(attrs, '屏蔽')
        if shield not in ({'是'}, {'否'}):
            invalid('shielded')
        spec['shielded'] = shield == {'是'}
    for key, label, parser in (
        ('ratedVoltageV', '额定电压', lambda value: parse_positive(value, r'(?:AC|DC)?\s*V(?:AC|DC)?')),
        ('ratedCurrentA', '额定电流', lambda value: parse_positive(value, 'A')),
        ('temperatureRangeC', '工作温度', parse_temperature),
        ('matingCyclesMin', '插拔次数', lambda value: parse_positive(value, '次|cycles?', integer=True)),
    ):
        parsed = single_parsed(attrs, label, parser)
        if parsed is not None:
            spec[key] = parsed
    material = attr_text(attrs, '端子材质')
    plating = attr_text(attrs, '端子电镀')
    for key, value in (
        ('ingressProtection', attr_text(attrs, '防水等级')),
        ('housingMaterial', attr_text(attrs, '外壳材质') or attr_text(attrs, '壳体材质')),
        ('contactMaterial', '，'.join(filter(None, (material, plating))) if material else ''),
    ):
        if value and '\x00' not in value:
            spec[key] = value
    specification = compact_json([model, series, pins, spec['connectorType']])
    purchase = purchase_price(row['son_price_low'])
    if not 1 <= len(specification) <= 1000 or not 0 <= purchase < 1_000_000_000:
        invalid('material_prices')
    return dict(row, model=model, code=code, name=name, supplier_no=supplier_no, description=description,
                spec=spec, specification=specification, purchase=purchase)


def sql_string(value):
    return "E'" + value.replace('\\', '\\\\').replace("'", "''") + "'"


def collect(rows, attrs):
    report = defaultdict(list)
    live_counts = Counter()
    priced_counts = Counter()
    for source in rows:
        category = source['cat_id']
        if category in BOUNDARY:
            report['boundary'].append(dict(source, series=BOUNDARY[category]))
            continue
        family, series = OFFICIAL[category]
        row = dict(source, family=family, series=series)
        model = text(row['platform_no'])
        if not re.sub(r'\s+', '', model).upper().startswith(family):
            report['boundary'].append(dict(row, boundary_reason=f'商城误挂在 {series} 类目下的非 {family} 料号（{model}）'))
            continue
        live_counts[family] += 1
        a = attrs.get(row['son_id'], {})
        flags = classify(text(row['son_name']), a)
        price = row['son_price_low']
        if price is None or price <= 0:
            if family == 'LP':
                report['lp_missing'].append(row)
            continue
        priced_counts[family] += 1
        if flags.eligible:
            report['selected'].append(row)
        if flags.panel and not flags.harness:
            report['panel'].append(row)
        if family == 'DP' and not flags.eligible and not flags.harness:
            reason = dp_special_reason(row, a, flags)
            if reason:
                report['dp_special'].append(dict(row, reason=reason, cable=flags.cable, panel=flags.panel))
        if family == 'LP' and series == 'LP24' and flags.harness:
            report['lp_harness'].append(row)
    for entries in report.values():
        entries.sort(key=lambda row: (list(EXPECTED).index(row['family']) if 'family' in row else 4,
                                      row['series'], text(row['platform_no']).lower(), row['son_id']))
    return report, live_counts, priced_counts


def dp_special_reason(row, attrs, flags):
    name = text(row['son_name']).upper()
    termination = values(attrs, '接线方式') | values(attrs, '端接类型')
    if contains(name, ('螺釘', '螺钉', '螺丝压')) or '螺钉压接' in termination:
        return '螺钉压接'
    if '冷压' in name or any('冷压' in item for item in termination):
        return '冷压式'
    if 'PCB' in name or any('PCB' in item.upper() for item in termination):
        return 'PCB板端'
    if contains(name, ('防尘盖', '保护盖', '配件')):
        return '防尘盖/配件'
    if not termination and not flags.solder:
        return '未标明接线方式'
    if not flags.panel:
        return '其他未符合电缆焊线条件'
    return ''


def sheet_counts(report):
    selected = report['selected']
    return [len(EXPECTED) + 1 + 5, len(report['panel']), len(report['dp_special']),
            sum(row['family'] in ('DS', 'DF') for row in selected),
            len(report['lp_missing']) + len(report['lp_harness']) + sum(
                row['family'] == 'LP' and not text(row['supplier_no']) for row in selected),
            len(report['boundary']), len(selected)]


def validate_batch(report, attrs):
    counts = Counter(row['family'] for row in report['selected'])
    if counts != EXPECTED:
        raise ValidationError('导入候选数量与预期不符：' + compact_json(counts))
    boundary = report['boundary']
    dsy_count = sum(row['cat_id'] in (1671, 1697) for row in boundary)
    dwf_count = sum(row['cat_id'] == 1682 for row in boundary)
    misplaced_count = sum(bool(row.get('boundary_reason')) for row in boundary)
    if (len(boundary), dsy_count, dwf_count, misplaced_count) != (9, 7, 1, 1):
        raise ValidationError(f'边界 SKU 数量与预期不一致：DSY {dsy_count}、DWF {dwf_count}、误挂 {misplaced_count}。')
    if sheet_counts(report)[4] != 28 or len(report['lp_missing']) != 22 or len(report['lp_harness']) != 3:
        raise ValidationError('LP 缺价、缺内部供应商编号或线束数量与预期不一致。')
    errors, items = [], []
    for row in report['selected']:
        try:
            items.append(make_item(row, attrs.get(row['son_id'], {})))
        except ValidationError as error:
            errors.append(str(error))
    if errors:
        raise ValidationError(f'{len(errors)} 条字段校验失败：' + '；'.join(errors))
    duplicates = sum(count - 1 for count in Counter(item['code'] for item in items).values())
    if duplicates:
        raise ValidationError(f'批次中存在 {duplicates} 个重复 code。')
    return sorted(items, key=lambda item: (list(EXPECTED).index(item['family']), item['series'], item['code']))


def import_uuid(group, key):
    return str(uuid5(NAMESPACE_URL, f'wire-harness-designer/{IMPORT_NAME}/{group}/{key}'))


def build_sql(items):
    item_ids = {item['code']: import_uuid('connector', item['code']) for item in items}
    supplier_ids = {key: import_uuid('supplier', key) for key in SUPPLIERS}
    supplier_numbers = ', '.join(f"'{number}'" for number in SUPPLIERS)
    supplier_uuids = ', '.join(f"'{uid}'::uuid" for uid in supplier_ids.values())
    codes = ',\n  '.join(sql_string(code) for code in item_ids)
    uuids = ',\n  '.join(f"'{uid}'::uuid" for uid in item_ids.values())
    inserts = ['begin;', '', '-- 编号已存在时沿用目标库供应商；不覆盖现有资料。']
    for number, name in SUPPLIERS.items():
        inserts.append(
            'insert into public.suppliers (id, supplier_name, supplier_no)\n'
            f"select '{supplier_ids[number]}'::uuid, {sql_string(name)}, '{number}'\n"
            f"where not exists (select 1 from public.suppliers where supplier_no = '{number}')\n"
            'on conflict (supplier_name) do nothing;')
    inserts.append(f'''
-- 不允许将本批次报价挂到来源不明的同 code 记录上。
do $validate_batch$
begin
  if (select count(*) from public.suppliers where supplier_no in ('A523', {supplier_numbers})) <> {1 + len(SUPPLIERS)} then
    raise exception 'Required supplier numbers are missing';
  end if;
  if exists (
    select 1 from public.catalog_items
    where kind = 'connector' and code in (
  ''' + codes + '''
    ) and id not in (
  ''' + uuids + '''
    )
  ) then
    raise exception 'An import code already belongs to a different catalog item';
  end if;
end;
$validate_batch$;
''')
    for index, item in enumerate(items):
        code, name = (sql_string(item[key]) for key in ('code', 'name'))
        uid = f"'{item_ids[item['code']]}'::uuid"
        supplier = (f"(select id from public.suppliers where supplier_no = '{item['supplier_no']}')"
                    if item['supplier_no'] else 'null')
        inserts.append('insert into public.catalog_items (id, kind, code, name, model, resource_group, description, '
                       'image_path, image_variants, sort_order, supplier_id, spec)\n'
                       f"values ({uid}, 'connector', {code}, {name}, {sql_string(item['model'])}, '圆形连接器', "
                       f"{sql_string(item['description'])}, null, '{{}}'::jsonb, {5000 + index * 10}, {supplier}, "
                       f"{sql_string(compact_json(item['spec']))}::jsonb)\n"
                       'on conflict (kind, code) do nothing;')
        inserts.append('insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, '
                       'tax_included_price, source_name)\n'
                       f"select c.id, 'connector', {name}, {sql_string(item['specification'])}, 0, '元/个', "
                       f"{decimal_sql(item['purchase'])}, {sql_string(SOURCE)}\n"
                       f"from public.catalog_items c where c.kind = 'connector' and c.code = {code} and c.id = {uid}\n"
                       'on conflict (kind, resource_id, specification, length_mm, unit) do nothing;\n')
    inserts.append('commit;\n')
    rollback = f'''begin;

-- 执行前：查询是否已有项目或图纸引用本批次连接器。若返回记录，先人工处理，不要执行删除。
-- 仅针对本批次生成的 UUID；项目/图纸将连接器资料保存在 JSONB 中。
-- with batch(item_id) as (select unnest(array[
{',\n'.join(' -- ' + line for line in uuids.split(',\n'))}
-- ]))
-- select 'project' as source, p.id::text, batch.item_id from public.projects p cross join batch
-- where p.config::text like '%' || batch.item_id::text || '%'
-- union all
-- select 'drawing', d.id, batch.item_id from public.drawings d cross join batch
-- where d.document::text like '%' || batch.item_id::text || '%';

delete from public.catalog_items where kind = 'connector' and code in (
  {codes}
) and id in (
  {uuids}
);

-- material_prices 由外键级联删除；只清理本批插入且无人引用的供应商。
delete from public.suppliers
where supplier_no in ({supplier_numbers})
  and id in ({supplier_uuids})
  and not exists (select 1 from public.catalog_items where supplier_id = suppliers.id);

commit;
'''
    return '\n'.join(inserts), rollback


CONFIRM_IMPORT = '是否需要导入(是/否)'
CONFIRM_SHIELD = '屏蔽属性确认(屏蔽/非屏蔽)'
NOTES = '工程师备注'


def build_workbook(report, counts, items, attrs):
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.utils import get_column_letter
    from openpyxl.worksheet.datavalidation import DataValidation

    workbook = Workbook()
    workbook.remove(workbook.active)
    for title in TABS:
        workbook.create_sheet(title)
    selected = Counter(item['family'] for item in items)
    panels = Counter(row['family'] for row in report['panel'])
    live, priced = counts

    def write(index, headers, rows):
        ws = workbook.worksheets[index]
        ws.append(headers)
        for row in rows:
            ws.append(row)
        ws.freeze_panes = 'A2'
        ws.auto_filter.ref = ws.dimensions
        ws.sheet_view.showGridLines = False
        ws.row_dimensions[1].height = 32
        for col, header in enumerate(headers, 1):
            letter = get_column_letter(col)
            width = (65 if header in ('产品名称', '填写说明') else 36 if header in (NOTES, '处理建议', '问题分类', '归类说明')
                     else 26 if header in ('平台料号', '系统code', CONFIRM_IMPORT, CONFIRM_SHIELD) else 17)
            ws.column_dimensions[letter].width = width
            cell = ws.cell(1, col)
            cell.font = Font(color='FFFFFF', bold=True)
            cell.fill = PatternFill('solid', fgColor='17365D')
            cell.alignment = Alignment(vertical='center', wrap_text=True)
            choices = {CONFIRM_IMPORT: '是,否', CONFIRM_SHIELD: '屏蔽,非屏蔽'}.get(header)
            if choices and ws.max_row > 1:
                validation = DataValidation(type='list', formula1=f'"{choices}"', allow_blank=True,
                                            showErrorMessage=True, errorTitle='无效的选项', error='请从下拉选项中选择。')
                ws.add_data_validation(validation)
                validation.add(f'{letter}2:{letter}{ws.max_row}')
            for row_number in range(2, ws.max_row + 1):
                cell = ws.cell(row_number, col)
                cell.alignment = Alignment(vertical='center', wrap_text=True)
                # Force imported strings to remain literal, including values starting with '='.
                if isinstance(cell.value, str):
                    cell.data_type = 's'
                if isinstance(cell.value, Decimal):
                    cell.number_format = '#,##0.######'
                if row_number % 2 == 0 or header in (CONFIRM_IMPORT, CONFIRM_SHIELD, NOTES):
                    cell.fill = PatternFill('solid', fgColor='FFF2CC' if header in (
                        CONFIRM_IMPORT, CONFIRM_SHIELD, NOTES) else 'EEF4FA')
                ws.row_dimensions[row_number].height = 48 if index == 0 and row_number == 6 else 30 if index == 0 else 28

    summary = [('系列统计', f, live[f], priced[f], panels[f], selected[f], '') for f in EXPECTED]
    summary.append(('合计', 'DP/DS/DF/LP', sum(live.values()), sum(priced.values()), sum(panels.values()), len(items),
                    f'“本批入选数”对应已写入本批导入 SQL 的 {len(items)} 条高确定性电缆焊线款。'
                    '误挂在 DF20 下的威浦 SF2010S12 转入边界表。01–05 为待确认项，06 为入选明细；未执行写库。'))
    detail_counts = sheet_counts(report)
    for index, (topic, instruction) in enumerate((
        ('面板安装件', '确认是否补入面板/法兰/前后螺母插座，并填写屏蔽和备注。'),
        ('DP 压接和特殊款', '确认压接、PCB、配件或接线方式缺失项是否纳入。'),
        ('DS/DF 屏蔽属性', '逐条确认屏蔽或非屏蔽；未确认时保留空白。'),
        ('LP 缺价和特殊项', '补最低售价或内部供应商编号，并确认成品线束的归类。'),
        ('DSY/DWF 与误挂料号', '确认 DSY/DWF 的归属，并核对误挂料号；备注拟采用的系列与物料归类。'),
    ), 1):
        summary.append(('待确认', topic, detail_counts[index], None, None, None,
                        f'{TABS[index]}：{instruction}'))
    write(0, ('分类', '系列或问题', '上架数/待确认行数', '有价数', '面板数', '本批入选数', '填写说明'), summary)

    def product(row):
        return (row['series'], text(row['platform_no']), ' '.join(text(row['son_name']).split()), text(row['supplier']))

    def engineering(row):
        a = attrs.get(row['son_id'], {})
        termination = ' / '.join(filter(None, [attr_text(a, '接线方式'), attr_text(a, '端接类型')]))
        return termination, attr_text(a, '外壳材质') or attr_text(a, '壳体材质')

    def prices(row):
        price = row['son_price_low']
        return price, purchase_price(price) if price is not None and price > 0 else None

    write(1, ('系列', '子系列', '平台料号', '产品名称', '供应商', '接线方式', '外壳材质', '最低售价',
              '采购价(×0.8)', '当前状态', CONFIRM_IMPORT, CONFIRM_SHIELD, NOTES),
          ((row['family'], *product(row), *engineering(row), *prices(row), '暂未导入', None, None, None)
           for row in report['panel']))
    write(2, ('子系列', '平台料号', '产品名称', '供应商', '归类原因', '电缆端', '面板端', '接线方式', '外壳材质',
              '最低售价', '采购价(×0.8)', CONFIRM_IMPORT, CONFIRM_SHIELD, NOTES),
          ((*product(row), row['reason'], '是' if row['cable'] else '否', '是' if row['panel'] else '否',
            *engineering(row), *prices(row), None, None, None) for row in report['dp_special']))

    def gender(item):
        return {'male': '公', 'female': '母'}[item['spec']['connectorType']]

    def shield(item):
        value = item['spec'].get('shielded')
        return '屏蔽' if value is True else '非屏蔽' if value is False else '未维护/留空'

    write(3, ('系统code', '平台料号', '产品名称', '系列', '针数', '公母', '外壳材质', '当前屏蔽属性', CONFIRM_SHIELD, NOTES),
          ((item['code'], item['model'], item['name'], item['series'], item['spec']['pinCount'], gender(item),
            item['spec'].get('housingMaterial', ''), shield(item), None, None)
           for item in items if item['family'] in ('DS', 'DF')))

    lp_groups = (
        ('缺最低售价', '补录商城最低售价后重新筛选。', report['lp_missing']),
        ('本批入选、缺内部供应商编号', '确认海福葳科技的内部编号；本批供应商 ID 留空。',
         [item for item in items if item['family'] == 'LP' and not item['supplier_no']]),
        ('LP24 成品线束', '不作为裸连接器导入；确认成品线束资源分类。', report['lp_harness']),
    )
    write(4, ('问题分类', '子系列', '平台料号', '产品名称', '供应商', '供应商编号', '最低售价', '采购价(×0.8)',
              '处理建议', CONFIRM_IMPORT, NOTES),
          ((label, *product(row), text(row['supplier_no']), *prices(row), suggestion, None, None)
           for label, suggestion, group in lp_groups for row in group))
    write(5, ('类目 ID', '子系列', '平台料号', '产品名称', '供应商', '商城商品编号', '接线方式', '外壳材质',
              '最低售价', '采购价(×0.8)', '归类说明', CONFIRM_IMPORT, CONFIRM_SHIELD, NOTES),
          ((row['cat_id'], *product(row), text(row['goods_no']), *engineering(row), *prices(row),
            row.get('boundary_reason', '边界系列，暂不导入'), None, None, None)
           for row in report['boundary']))
    write(6, ('序号', '系统code', '平台料号', '产品名称', '系列', '针数', '公母', '屏蔽属性', '供应商名称',
              '供应商编号', '商城最低售价', '折算采购价(×0.8)'),
          ((index, item['code'], item['model'], item['name'], item['series'], item['spec']['pinCount'], gender(item),
            shield(item), text(item['supplier']), item['supplier_no'], item['son_price_low'], item['purchase'])
           for index, item in enumerate(items, 1)))
    return workbook


@contextmanager
def workspace_staging(root):
    root = root.resolve(strict=True)
    path = root / f'.dp-ds-df-lp-{uuid4().hex}'
    path.mkdir()
    try:
        yield path
    finally:
        if path.resolve() == path and path.parent == root:
            shutil.rmtree(path)


def publish_files(report, counts, batch, attrs):
    from openpyxl import load_workbook

    import_sql, rollback_sql = build_sql(batch)
    targets = (ROOT / 'supabase' / 'updates' / IMPORT_NAME,
               ROOT / 'backups' / ROLLBACK_NAME,
               ROOT / 'output' / WORKBOOK_NAME)
    for target in targets:
        target.parent.mkdir(parents=True, exist_ok=True)
    with workspace_staging(ROOT) as work:
        staged = [work / target.name for target in targets]
        staged[0].write_text(import_sql, encoding='utf-8', newline='\n')
        staged[1].write_text(rollback_sql, encoding='utf-8', newline='\n')
        workbook = build_workbook(report, counts, batch, attrs)
        # openpyxl also stages worksheet XML; keep it inside the local workspace.
        previous_tempdir = tempfile.tempdir
        tempfile.tempdir = str(work)
        try:
            workbook.save(staged[2])
        finally:
            tempfile.tempdir = previous_tempdir
            workbook.close()
        check = load_workbook(staged[2], read_only=True)
        try:
            if tuple(check.sheetnames) != TABS or [ws.max_row - 1 for ws in check] != sheet_counts(report):
                raise ValidationError('Excel 回读校验失败：工作表或行数不符。')
        finally:
            check.close()
        for src, target in zip(staged, targets):
            src.replace(target)


def main():
    rows, attrs = extract()
    report, live, priced = collect(rows, attrs)
    for family in EXPECTED:
        count = sum(row['family'] == family for row in report['selected'])
        print(f'{family}：上架 {live[family]}，有价 {priced[family]}，入选 {count}')
    print('工作表候选行数（不含表头）：')
    for title, count in zip(TABS, sheet_counts(report)):
        print(f'  {title}：{count}')
    batch = validate_batch(report, attrs)
    publish_files(report, (live, priced), batch, attrs)
    print(f'校验通过：供应商语句 {len(SUPPLIERS)} 条、物料和报价插入各 {len(batch)} 条、回退删除 2 条。')
    print('已生成两份 SQL 和 Excel；未执行 SQL 或写入数据库。')


if __name__ == '__main__':
    try:
        main()
    except ValidationError as error:
        print(f'未生成本批文件：{error}', file=sys.stderr)
        sys.exit(1)
    except Exception as error:
        # Do not expose raw connection errors, exceptions, or locals.
        print(f'执行失败（{type(error).__name__}），未执行任何数据库写入。', file=sys.stderr)
        sys.exit(1)
