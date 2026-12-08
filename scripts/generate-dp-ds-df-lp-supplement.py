"""Read Wanlian shop and generate DP/DS/DF/LP cleanup, shield completion, and supplement SQL + Excel."""

import json
import math
import re
import shutil
import sys
import tempfile
from collections import Counter, defaultdict
from contextlib import contextmanager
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
OFFICIAL = {cat_id: (family, series) for family, cats in FAMILY_CATEGORIES.items() for cat_id, series in cats.items()}
BOUNDARY = {1671: 'DSY17', 1697: 'DSY21', 1682: 'DWF16'}

EXPECTED_ELIGIBLE = {'DP': 806, 'DS': 160, 'DF': 159, 'LP': 6}
EXPECTED_SUPPLEMENT = {'DP': 541, 'DS': 81, 'DF': 69, 'LP': 3}
EXPECTED_CLEANUP_CODES = {'dp2110-s7-zt'}

FIRST_ROUND_SQL = ROOT / 'supabase' / 'updates' / '20261208_import_dp_ds_df_lp_connectors.sql'
SUPPLEMENT_NAME = '202612081400_clean_and_complete_dp_ds_df_lp_connectors.sql'
ROLLBACK_NAME = '202612081400_rollback_dp_ds_df_lp_cleanup.sql'
WORKBOOK_NAME = 'DP_DS_DF_LP清洗补全与剔除清单_20261208.xlsx'
SOURCE_NAME = 'wanlian_shop DP/DS/DF/LP连接器清洗补全导入（最低售价×0.8）'

TABS = (
    '00_清洗补全汇总',
    '01_本次补导明细(694条)',
    '02_屏蔽补全与半成品清理',
    '03_永久剔除与边界未导清单',
)

NUMBER = r'(?:\d+(?:\.\d+)?|\.\d+)'


class ValidationError(ValueError):
    """Controlled validation failure without leaking secrets or connection info."""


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


def load_first_round_codes(sql_path=FIRST_ROUND_SQL):
    content = sql_path.read_text(encoding='utf-8')
    mapping = {}
    for m in re.finditer(r"values \('([0-9a-f-]+)'::uuid, 'connector', E'([^']+)'", content):
        uid, code = m.group(1), m.group(2)
        if code in mapping:
            raise ValidationError(f'首轮 SQL 中存在重复 code：{code}')
        mapping[code] = uid
    if len(mapping) != 438:
        raise ValidationError(f'首轮 SQL 解析条数应为 438，实际为 {len(mapping)}。')
    return mapping


def extract():
    import winreg
    import pymysql

    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, REGISTRY_KEY) as key:
        host = winreg.QueryValueEx(key, 'Host')[0]
        port = int(winreg.QueryValueEx(key, 'Port')[0])
    username, password = select_credentials(ENV_PATH.read_text(encoding='utf-8-sig'), host)
    phase = '建立连接'
    try:
        with pymysql.connect(
            host=host, port=port, user=username, password=password,
            database='wanlian_shop', charset='utf8mb4', autocommit=True,
            cursorclass=pymysql.cursors.DictCursor,
            connect_timeout=10, read_timeout=45, write_timeout=10,
        ) as connection:
            with connection.cursor() as cursor:
                phase = '开启只读事务'
                cursor.execute('START TRANSACTION WITH CONSISTENT SNAPSHOT, READ ONLY')
                phase = '检查类目'
                ids = (*OFFICIAL, *BOUNDARY)
                placeholders = ','.join(['%s'] * len(ids))
                cursor.execute(
                    f'SELECT id, class_name FROM gyx_shop_goods_class WHERE pid = 1011 AND id IN ({placeholders})',
                    ids,
                )
                categories = {row['id']: text(row['class_name']).removesuffix('系列') for row in cursor.fetchall()}
                if categories != {**{k: v[1] for k, v in OFFICIAL.items()}, **BOUNDARY}:
                    raise ValidationError('商城类目 ID、名称或父级与预期不一致。')
                phase = '读取上架 SKU'
                cursor.execute(
                    f'''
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
                    ''',
                    (*ids, 'DF16J4TV', 'DF16JXTV'),
                )
                rows = cursor.fetchall()
                phase = '读取 SKU 属性'
                son_ids = [row['son_id'] for row in rows]
                if len(son_ids) != len(set(son_ids)):
                    raise ValidationError('商城查询返回重复的 SKU ID。')
                attrs = defaultdict(lambda: defaultdict(set))
                for offset in range(0, len(son_ids), 500):
                    batch = son_ids[offset:offset + 500]
                    ph = ','.join(['%s'] * len(batch))
                    cursor.execute(
                        f'SELECT son_id, attr_name, attr_value FROM gyx_shop_goods_son_attr WHERE son_id IN ({ph})',
                        batch,
                    )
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
    match = re.fullmatch(
        rf'\s*({signed})\s*(?:°\s*C|℃)?\s*(?:~|～|至|到|—|–|－|-)\s*({signed})\s*(?:°\s*C|℃)?\s*',
        raw,
        re.I,
    )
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


def sql_string(value):
    return "E'" + value.replace('\\', '\\\\').replace("'", "''") + "'"


def normalize_code(platform_no):
    return re.sub(r'-+', '-', re.sub(r'[^a-z0-9_-]', '-', text(platform_no).lower())).strip('-')


def parse_pin_count(name, model, attrs):
    pins = single_parsed(attrs, 'pin数', lambda value: parse_positive(value, r'芯|PIN|P', integer=True))
    if pins is not None:
        return pins
    match = re.search(r'(\d+)\s*[A-Za-z]?\s*(?:芯|PIN|P\b)', name, re.I)
    if match:
        return int(match[1])
    match = re.search(r'/[PS](\d+)', model, re.I)
    if match:
        return int(match[1])
    return None


def classify_exclusion(family, series, model, name, attrs):
    if not model.upper().startswith(family):
        return '误挂非本系列', f'挂在 {series} 类目下但料号前缀非 {family}（{model}），永久不导入'
    if any(k in name for k in ('线束', 'L=1M', 'L=3M')):
        return '非连接器(成品线束)', '成品线束非单个连接器，永久剔除'
    if '链条' in name or re.search(r'(?:^|[-/])(FCG|LM|FSQ|DZ|PJ)(?:$|[-/])', model, re.I):
        return '非连接器(防尘盖/螺母等配件)', '纯配件非连接器本体，永久剔除'
    if re.search(r'(?:^|[-/])ZT(?:$|[-/])', model, re.I) or any(
        k in name for k in ('无外壳', '主体无螺母', '无六角无防尘盖无防水圈', '半成品')
    ):
        return '半成品/缺件主体', '无外壳/无螺母等半成品主体，永久剔除'
    if parse_pin_count(name, model, attrs) is None:
        return '非连接器(无法识别芯数)', '无法识别有效连接器芯数，永久剔除'
    return None


def make_item(row, attrs):
    family, series = row['family'], row['series']
    model = text(row['platform_no'])
    name = ' '.join(text(row['son_name']).split())
    code = normalize_code(model)
    supplier_no = text(row['supplier_no'])
    description = text(row['goods_no'])

    def invalid(field):
        raise ValidationError(f"SKU ID {row['son_id']}（{model}）：{field} 无法解析或不满足约束。")

    if (
        not re.fullmatch(r'[a-z0-9][a-z0-9_-]{0,99}', code)
        or not 1 <= len(model) <= 200
        or not 1 <= len(name) <= 200
        or any('\x00' in item for item in (name, model, description))
    ):
        invalid('code/model/name/description')

    gender = {v.lower() for v in values(attrs, '型式') if v in ('Male', 'Female')}
    if not gender:
        gender = {
            key
            for key, words in {
                'male': ('公插头', '公头', '公插座', '公针'),
                'female': ('母插头', '母头', '母插座', '母针'),
            }.items()
            if any(word in name for word in words)
        }
    if not gender and family == 'DP':
        gender = {'male' if match == 'P' else 'female' for match in re.findall(r'/([PS])\d', model.upper())}
    if len(gender) != 1:
        invalid('connectorType')

    pins = parse_pin_count(name, model, attrs)
    if not pins or pins <= 0:
        invalid('pinCount')

    if supplier_no not in {'A523', 'A500', 'A551', 'G50145_LS'} and not (
        family == 'LP' and not supplier_no and text(row['supplier']) == '海福葳科技'
    ):
        invalid('supplier_id')

    spec = dict(connectorType=gender.pop(), series=series, pinCount=pins, rowCount=1)
    if family == 'DP':
        spec['shielded'] = False
    elif family in ('DS', 'DF'):
        spec['shielded'] = True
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

    return dict(
        row,
        model=model,
        code=code,
        name=name,
        supplier_no=supplier_no,
        description=description,
        spec=spec,
        specification=specification,
        purchase=purchase,
    )


def collect_and_reconcile(rows, attrs, first_round_map):
    priced_counts = Counter()
    eligible_items = []
    excluded_rows = []
    lp_missing = []
    boundary_rows = []

    for source in rows:
        cat_id = source['cat_id']
        if cat_id in BOUNDARY:
            series = BOUNDARY[cat_id]
            boundary_rows.append((
                f'边界系列({series})',
                series,
                text(source['platform_no']),
                ' '.join(text(source['son_name']).split()),
                text(source['supplier']),
                source['son_price_low'],
                '属于边界待确认系列（未纳入本批 DP/DS/DF/LP 导入）',
            ))
            continue

        family, series = OFFICIAL[cat_id]
        row = dict(source, family=family, series=series)
        price = row['son_price_low']
        if price is None or price <= 0:
            if family == 'LP':
                lp_missing.append((
                    'LP缺最低售价',
                    series,
                    text(row['platform_no']),
                    ' '.join(text(row['son_name']).split()),
                    text(row['supplier']),
                    None,
                    '商城无最低售价（按规则不导入）',
                ))
            else:
                raise ValidationError(f"非 LP 系列存在缺价上架 SKU：{text(row['platform_no'])}")
            continue

        priced_counts[family] += 1
        model = text(row['platform_no'])
        name = ' '.join(text(row['son_name']).split())
        row_attrs = attrs.get(row['son_id'], {})
        excl = classify_exclusion(family, series, model, name, row_attrs)
        if excl is not None:
            reason, note = excl
            excluded_rows.append((reason, series, model, name, text(row['supplier']), price, note))
            continue

        eligible_items.append(make_item(row, row_attrs))

    duplicates = sum(c - 1 for c in Counter(item['code'] for item in eligible_items).values())
    if duplicates:
        raise ValidationError(f'合规连接器集合中存在 {duplicates} 个重复 code。')

    eligible_counts = Counter(item['family'] for item in eligible_items)
    if eligible_counts != EXPECTED_ELIGIBLE:
        raise ValidationError('合规连接器数量与预期不符：' + compact_json(eligible_counts))

    eligible_by_code = {item['code']: item for item in eligible_items}
    cleanup_codes = set(first_round_map) - set(eligible_by_code)
    if cleanup_codes != EXPECTED_CLEANUP_CODES:
        raise ValidationError('首轮待清理半成品 code 集合与预期不符：' + compact_json(sorted(cleanup_codes)))

    retained_items = [item for item in eligible_items if item['code'] in first_round_map]
    supplement_items = [item for item in eligible_items if item['code'] not in first_round_map]
    shield_update_items = [item for item in retained_items if item['family'] in ('DS', 'DF')]

    supp_counts = Counter(item['family'] for item in supplement_items)
    if supp_counts != EXPECTED_SUPPLEMENT:
        raise ValidationError('本批补导数量与预期不符：' + compact_json(supp_counts))

    order_map = {'DP': 0, 'DS': 1, 'DF': 2, 'LP': 3}
    supplement_items.sort(key=lambda it: (order_map[it['family']], it['series'], it['code']))
    shield_update_items.sort(key=lambda it: (order_map[it['family']], it['series'], it['code']))

    return {
        'priced_counts': priced_counts,
        'eligible_items': eligible_items,
        'retained_items': retained_items,
        'shield_update_items': shield_update_items,
        'supplement_items': supplement_items,
        'cleanup_codes': sorted(cleanup_codes),
        'excluded_rows': excluded_rows,
        'lp_missing': lp_missing,
        'boundary_rows': boundary_rows,
    }


def supplement_uuid(group, key):
    return str(uuid5(NAMESPACE_URL, f'wire-harness-designer/{SUPPLEMENT_NAME}/{group}/{key}'))


def build_sql(reconciled, first_round_map):
    cleanup_codes = reconciled['cleanup_codes']
    shield_items = reconciled['shield_update_items']
    supp_items = reconciled['supplement_items']

    cleanup_pairs = [(code, first_round_map[code]) for code in cleanup_codes]
    cleanup_codes_sql = ',\n  '.join(sql_string(code) for code, _ in cleanup_pairs)
    cleanup_uuids_sql = ',\n  '.join(f"'{uid}'::uuid" for _, uid in cleanup_pairs)

    shield_codes_sql = ',\n  '.join(sql_string(it['code']) for it in shield_items)
    shield_uuids_sql = ',\n  '.join(f"'{first_round_map[it['code']]}'::uuid" for it in shield_items)

    supp_ids = {it['code']: supplement_uuid('connector', it['code']) for it in supp_items}
    supp_codes_sql = ',\n  '.join(sql_string(it['code']) for it in supp_items)
    supp_uuids_sql = ',\n  '.join(f"'{supp_ids[it['code']]}'::uuid" for it in supp_items)

    lines = [
        'begin;',
        '',
        '-- 1. 校验必需供应商、无项目/图纸引用半成品、首轮 DS/DF 与待补导 code 均无冲突。',
        'do $validate_cleanup_and_batch$',
        'begin',
        "  if (select count(*) from public.suppliers where supplier_no in ('A523', 'A500', 'A551', 'G50145_LS')) <> 4 then",
        "    raise exception 'Required supplier numbers are missing';",
        '  end if;',
        '',
        '  if exists (',
        '    with target(item_id) as (select unnest(array[',
        cleanup_uuids_sql,
        '    ]))',
        '    select 1 from public.projects p cross join target where p.config::text like \'%\' || target.item_id::text || \'%\'',
        '    union all',
        '    select 1 from public.drawings d cross join target where d.document::text like \'%\' || target.item_id::text || \'%\'',
        '  ) then',
        "    raise exception 'Semi-finished connectors to delete are referenced by projects or drawings';",
        '  end if;',
        '',
        '  if exists (',
        '    select 1 from public.catalog_items',
        "    where kind = 'connector' and code in (",
        supp_codes_sql,
        '    ) and id not in (',
        supp_uuids_sql,
        '    )',
        '  ) then',
        "    raise exception 'A supplement connector code already belongs to a different catalog item';",
        '  end if;',
        'end;',
        '$validate_cleanup_and_batch$;',
        '',
        '-- 2. 清理首轮误导入的无外壳半成品（material_prices 由外键级联删除）。',
        'delete from public.catalog_items',
        "where kind = 'connector'",
        f'  and code in (\n  {cleanup_codes_sql}\n  )',
        f'  and id in (\n  {cleanup_uuids_sql}\n  );',
        '',
        '-- 3. 为首轮已导入的 169 条 DS/DF 连接器补齐屏蔽属性（shielded = true）。',
    ]

    for it in shield_items:
        code_sql = sql_string(it['code'])
        uid = first_round_map[it['code']]
        lines.append(
            f"update public.catalog_items set spec = spec || '{{\"shielded\":true}}'::jsonb "
            f"where kind = 'connector' and id = '{uid}'::uuid and code = {code_sql} "
            f"and (spec->'shielded' is distinct from 'true'::jsonb);"
        )

    lines.extend(['', f'-- 4. 增量补导剩余 {len(supp_items)} 款合规 DP/DS/DF/LP 连接器及采购价（最低售价×0.8）。'])
    for index, item in enumerate(supp_items):
        code_sql = sql_string(item['code'])
        name_sql = sql_string(item['name'])
        uid = f"'{supp_ids[item['code']]}'::uuid"
        supplier_sql = (
            f"(select id from public.suppliers where supplier_no = '{item['supplier_no']}')"
            if item['supplier_no']
            else 'null'
        )
        lines.append(
            'insert into public.catalog_items (id, kind, code, name, model, resource_group, description, '
            'image_path, image_variants, sort_order, supplier_id, spec)\n'
            f"values ({uid}, 'connector', {code_sql}, {name_sql}, {sql_string(item['model'])}, '圆形连接器', "
            f"{sql_string(item['description'])}, null, '{{}}'::jsonb, {10000 + index * 10}, {supplier_sql}, "
            f"{sql_string(compact_json(item['spec']))}::jsonb)\n"
            'on conflict (kind, code) do nothing;'
        )
        lines.append(
            'insert into public.material_prices (resource_id, kind, name, specification, length_mm, unit, '
            'tax_included_price, source_name)\n'
            f"select c.id, 'connector', {name_sql}, {sql_string(item['specification'])}, 0, '元/个', "
            f"{decimal_sql(item['purchase'])}, {sql_string(SOURCE_NAME)}\n"
            f"from public.catalog_items c where c.kind = 'connector' and c.code = {code_sql} and c.id = {uid}\n"
            'on conflict (kind, resource_id, specification, length_mm, unit) do nothing;\n'
        )

    lines.append('commit;\n')

    rollback = f'''begin;

-- 执行前检查是否已有项目或图纸引用本批补导连接器。若返回记录，先人工处理，不要执行删除。
-- with batch(item_id) as (select unnest(array[
{',\n'.join(' -- ' + line for line in supp_uuids_sql.split(',\n'))}
-- ]))
-- select 'project' as source, p.id::text, batch.item_id from public.projects p cross join batch
-- where p.config::text like '%' || batch.item_id::text || '%'
-- union all
-- select 'drawing', d.id::text, batch.item_id from public.drawings d cross join batch
-- where d.document::text like '%' || batch.item_id::text || '%';

-- 1. 删除本批新增补导的 {len(supp_items)} 款连接器（对应 material_prices 级联删除）。
delete from public.catalog_items
where kind = 'connector'
  and code in (
  {supp_codes_sql}
  )
  and id in (
  {supp_uuids_sql}
  );

-- 2. 将首轮 {len(shield_items)} 条 DS/DF 连接器的 shielded 还原为更新前的留空状态。
update public.catalog_items
set spec = spec - 'shielded'
where kind = 'connector'
  and code in (
  {shield_codes_sql}
  )
  and id in (
  {shield_uuids_sql}
  );

-- 注：已清理的无外壳半成品（dp2110-s7-zt）如需还原，请使用备份快照 backups/connectors-backup-202612081400.json 恢复。
commit;
'''
    return '\n'.join(lines), rollback


def build_workbook(reconciled, first_round_map):
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.utils import get_column_letter

    wb = Workbook()
    wb.remove(wb.active)
    for title in TABS:
        wb.create_sheet(title)

    def write(index, headers, rows):
        ws = wb.worksheets[index]
        ws.append(headers)
        for row in rows:
            ws.append(row)
        ws.freeze_panes = 'A2'
        ws.auto_filter.ref = ws.dimensions
        ws.sheet_view.showGridLines = False
        ws.row_dimensions[1].height = 30
        for col, header in enumerate(headers, 1):
            letter = get_column_letter(col)
            width = (
                62 if header in ('产品名称', '处理说明')
                else 28 if header in ('问题分类', '变更类型', '平台料号', '系统code')
                else 18
            )
            ws.column_dimensions[letter].width = width
            hcell = ws.cell(1, col)
            hcell.font = Font(color='FFFFFF', bold=True)
            hcell.fill = PatternFill('solid', fgColor='17365D')
            hcell.alignment = Alignment(vertical='center', wrap_text=True)
            for row_num in range(2, ws.max_row + 1):
                cell = ws.cell(row_num, col)
                cell.alignment = Alignment(vertical='center', wrap_text=True)
                if isinstance(cell.value, str):
                    cell.data_type = 's'
                if isinstance(cell.value, Decimal):
                    cell.number_format = '#,##0.######'
                if row_num % 2 == 0:
                    cell.fill = PatternFill('solid', fgColor='EEF4FA')
                ws.row_dimensions[row_num].height = 26

    priced = reconciled['priced_counts']
    retained_cnt = Counter(it['family'] for it in reconciled['retained_items'])
    shield_cnt = Counter(it['family'] for it in reconciled['shield_update_items'])
    supp_cnt = Counter(it['family'] for it in reconciled['supplement_items'])
    eligible_cnt = Counter(it['family'] for it in reconciled['eligible_items'])
    excl_cnt = Counter(row[1][:2] if row[1][:2] in EXPECTED_ELIGIBLE else 'DF' for row in reconciled['excluded_rows'])

    summary_rows = []
    for fam in ('DP', 'DS', 'DF', 'LP'):
        cleanup_n = sum(1 for c in reconciled['cleanup_codes'] if c.startswith(fam.lower()))
        summary_rows.append((
            fam,
            priced[fam],
            excl_cnt[fam],
            retained_cnt[fam],
            cleanup_n,
            shield_cnt[fam],
            supp_cnt[fam],
            eligible_cnt[fam],
            'DP非屏蔽(false)；DS/DF按屏蔽(true)；LP按源库属性',
        ))
    summary_rows.append((
        '合计',
        sum(priced.values()),
        len(reconciled['excluded_rows']),
        len(reconciled['retained_items']),
        len(reconciled['cleanup_codes']),
        len(reconciled['shield_update_items']),
        len(reconciled['supplement_items']),
        len(reconciled['eligible_items']),
        '另：LP缺价22条、DSY17/21 7条、DWF16(DF16J4TV) 1条均未导入（见第4工作表）',
    ))
    write(
        0,
        ('系列', '商城上架有价数', '剔除(非连接器/半成品/误挂)', '首轮保留数', '清理半成品数', '补全屏蔽数', '本批净补导数', '清洗后总可用数', '处理说明'),
        summary_rows,
    )

    def gender_cn(it):
        return {'male': '公', 'female': '母'}[it['spec']['connectorType']]

    def shield_cn(it):
        return '屏蔽' if it['spec']['shielded'] else '非屏蔽'

    write(
        1,
        ('序号', '系列', '子系列', '系统code', '平台料号', '产品名称', '针数', '公母', '屏蔽属性', '供应商', '最低售价', '采购价(×0.8)'),
        (
            (
                idx,
                it['family'],
                it['series'],
                it['code'],
                it['model'],
                it['name'],
                it['spec']['pinCount'],
                gender_cn(it),
                shield_cn(it),
                text(it['supplier']),
                it['son_price_low'],
                it['purchase'],
            )
            for idx, it in enumerate(reconciled['supplement_items'], 1)
        ),
    )

    change_rows = []
    for code in reconciled['cleanup_codes']:
        change_rows.append(('清理无外壳半成品(已删除)', 'DP', code, first_round_map[code], '无外壳主体半成品，从正式物料库及价格库删除'))
    for it in reconciled['shield_update_items']:
        change_rows.append(('补全屏蔽属性(false/null→true)', it['family'], it['code'], first_round_map[it['code']], f"{it['model']} | {it['name']}（外壳金属支持接屏蔽）"))
    write(2, ('变更类型', '系列', '系统code', '目标UUID', '处理说明'), change_rows)

    all_non_import = reconciled['excluded_rows'] + reconciled['lp_missing'] + reconciled['boundary_rows']
    write(3, ('问题分类', '子系列', '平台料号', '产品名称', '供应商', '最低售价', '处理说明'), all_non_import)
    return wb


@contextmanager
def workspace_staging(root):
    root = root.resolve(strict=True)
    path = root / f'.dp-ds-df-lp-supp-{uuid4().hex}'
    path.mkdir()
    try:
        yield path
    finally:
        if path.resolve() == path and path.parent == root:
            shutil.rmtree(path)


def publish_files(reconciled, first_round_map):
    from openpyxl import load_workbook

    supp_sql, rollback_sql = build_sql(reconciled, first_round_map)
    targets = (
        ROOT / 'supabase' / 'updates' / SUPPLEMENT_NAME,
        ROOT / 'backups' / ROLLBACK_NAME,
        ROOT / 'output' / WORKBOOK_NAME,
    )
    for target in targets:
        target.parent.mkdir(parents=True, exist_ok=True)
    expected_rows = [
        5,
        len(reconciled['supplement_items']),
        len(reconciled['cleanup_codes']) + len(reconciled['shield_update_items']),
        len(reconciled['excluded_rows']) + len(reconciled['lp_missing']) + len(reconciled['boundary_rows']),
    ]
    with workspace_staging(ROOT) as work:
        staged = [work / target.name for target in targets]
        staged[0].write_text(supp_sql, encoding='utf-8', newline='\n')
        staged[1].write_text(rollback_sql, encoding='utf-8', newline='\n')
        wb = build_workbook(reconciled, first_round_map)
        prev_tmp = tempfile.tempdir
        tempfile.tempdir = str(work)
        try:
            wb.save(staged[2])
        finally:
            tempfile.tempdir = prev_tmp
            wb.close()
        check = load_workbook(staged[2], read_only=True)
        try:
            if tuple(check.sheetnames) != TABS or [ws.max_row - 1 for ws in check] != expected_rows:
                raise ValidationError('Excel 回读校验失败：工作表或行数不符。')
        finally:
            check.close()
        for src, target in zip(staged, targets):
            src.replace(target)


def main():
    first_round_map = load_first_round_codes()
    rows, attrs = extract()
    reconciled = collect_and_reconcile(rows, attrs, first_round_map)
    publish_files(reconciled, first_round_map)
    print('清洗补全统计：')
    print('  合规总数:', dict(Counter(it['family'] for it in reconciled['eligible_items'])))
    print('  清理半成品:', reconciled['cleanup_codes'])
    print('  DS/DF 屏蔽补全:', len(reconciled['shield_update_items']))
    print('  本批净补导:', dict(Counter(it['family'] for it in reconciled['supplement_items'])), '合计', len(reconciled['supplement_items']))
    print('  剔除项:', len(reconciled['excluded_rows']), 'LP缺价:', len(reconciled['lp_missing']), '边界系列:', len(reconciled['boundary_rows']))
    print('已生成补全迁移 SQL、精确回退 SQL 与核对 Excel。')


if __name__ == '__main__':
    try:
        main()
    except ValidationError as error:
        print(f'校验中止：{error}', file=sys.stderr)
        sys.exit(1)
    except Exception as error:
        print(f'执行失败（{type(error).__name__}）', file=sys.stderr)
        sys.exit(1)
