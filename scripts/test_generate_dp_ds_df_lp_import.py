import runpy
import unittest
from decimal import Decimal
from pathlib import Path
from unittest.mock import patch


generator = runpy.run_path(str(Path(__file__).with_name('generate-dp-ds-df-lp-import.py')))


class ConnectorImportTests(unittest.TestCase):
    def test_credentials_match_exact_host_and_do_not_mix_blocks(self):
        source = '''[database]
HOST=other
USERNAME=wrong
PASSWORD=wrong
; HOSTNAME=target
; USERNAME="test-user"
; PASSWORD="a#b;c"
# [database]
# HOST=target.example
# USERNAME=wrong
# PASSWORD=wrong
'''
        self.assertEqual(generator['select_credentials'](source, 'target'), ('test-user', 'a#b;c'))
        with self.assertRaises(ValueError):
            generator['select_credentials']('[database]\nHOST=target\nUSERNAME=a\nHOST=other\nPASSWORD=b', 'target')

    def test_classification(self):
        classify = generator['classify']
        self.assertTrue(classify('法兰 电缆对接 6芯 焊线', {}).eligible)
        self.assertFalse(classify('前螺母 公插头 6芯 焊线', {}).eligible)
        self.assertFalse(classify('电缆公插头 6芯 焊线 L=3M', {}).eligible)
        self.assertFalse(classify('电缆母插头 6芯 焊线', {'端接类型': {'PCB式'}}).eligible)

    def test_mapping_and_exact_decimal(self):
        make_item = generator['make_item']
        row = dict(family='DP', series='DP13', platform_no=' DP1312/S6-BK-1 ', son_name='6芯  电缆 焊线',
                   supplier_no='A523', supplier='', son_price_low=Decimal('6.317'), goods_no='DP13', son_id=1)
        item = make_item(row, {'额定电流': {'10A/5A'}, '工作温度': {'-40~+85℃'}})
        self.assertEqual(item['code'], 'dp1312-s6-bk-1')
        self.assertEqual(item['purchase'], Decimal('5.0536'))
        self.assertEqual(item['spec']['connectorType'], 'female')
        self.assertEqual(item['spec']['temperatureRangeC'], {'min': -40, 'max': 85})
        self.assertNotIn('ratedCurrentA', item['spec'])
        self.assertIs(item['spec']['shielded'], False)
        self.assertNotIn('shielded', make_item(dict(row, family='DS', series='DS16'), {'型式': {'Male'}})['spec'])

    def test_sql_string_escaping(self):
        self.assertEqual(generator['sql_string']("a'b\\c"), "E'a''b\\\\c'")

    def test_unknown_suppliers_are_not_reassigned_or_blanked(self):
        row = dict(family='DS', series='DS20', platform_no='DS-TEST', son_name='公头 6芯 电缆 焊线',
                   supplier_no='A999', supplier='测试供应商', son_price_low=Decimal('4'), goods_no='TEST', son_id=1)
        with self.assertRaisesRegex(ValueError, 'supplier_id'):
            generator['make_item'](row, {})

    def test_non_family_prefix_only_appears_in_boundary(self):
        row = dict(cat_id=1500, platform_no='SF2010S12', son_name='母插头 12芯 电缆 焊线',
                   son_price_low=Decimal('4'), son_id=196824)
        panel = dict(row, cat_id=1381, platform_no='XX-TEST', son_name='法兰 公插头 螺钉压接', son_id=1)
        matching = dict(row, platform_no=' df20-test ', son_id=2)
        report, live, priced = generator['collect']([row, panel, matching], {})
        self.assertEqual([item['son_id'] for item in report['selected']], [2])
        self.assertEqual([item['son_id'] for item in report['boundary']], [1, 196824])
        self.assertEqual(report['boundary'][1]['boundary_reason'],
                         '商城误挂在 DF20 类目下的非 DF 料号（SF2010S12）')
        self.assertFalse(report['panel'] or report['dp_special'])
        self.assertEqual(live, {'DF': 1})
        self.assertEqual(priced, {'DF': 1})

    def test_batch_requires_438_connectors_and_nine_boundary_rows(self):
        rows = []
        attrs = {}

        def add(cat_id, model, name='公插头 6芯 电缆 焊线', supplier_no='A523', price=Decimal('4')):
            son_id = len(rows) + 1
            rows.append(dict(cat_id=cat_id, platform_no=model, son_name=name, supplier_no=supplier_no,
                             supplier='海福葳科技' if not supplier_no else '测试供应商',
                             son_price_low=price, goods_no='TEST', son_id=son_id))
            attrs[son_id] = {'屏蔽': {'是'}}

        for family, count, category in [('DP', 266, 1381), ('DS', 79, 1490), ('DF', 90, 1500), ('LP', 3, 1503)]:
            for index in range(count):
                if family == 'DS' and index == 0:
                    add(category, 'DS20J6TS', supplier_no='G50145_LS')
                else:
                    add(category, f'{family}-TEST-{index}', supplier_no='' if family == 'LP' else 'A523')
        for index in range(22):
            add(1503, f'LP-NO-PRICE-{index}', price=None)
        for index in range(3):
            add(1505, f'LP24-HARNESS-{index}', name='LP24 成品线束')
        for index in range(7):
            add(1671 if index < 5 else 1697, f'DSY-TEST-{index}')
        add(1682, 'DF16J4TV')
        add(1500, 'SF2010S12', supplier_no='A562')

        report, _, _ = generator['collect'](rows, attrs)
        self.assertEqual(generator['sheet_counts'](report), [10, 0, 0, 169, 28, 9, 438])
        items = generator['validate_batch'](report, attrs)
        self.assertEqual(len(items), 438)
        self.assertEqual(next(item for item in items if item['model'] == 'DS20J6TS')['supplier_no'], 'G50145_LS')
        self.assertNotIn('SF2010S12', {item['model'] for item in items})
        report['boundary'].pop()
        with self.assertRaisesRegex(ValueError, '边界'):
            generator['validate_batch'](report, attrs)

    def test_sql_and_workbook_publish_fixture(self):
        from openpyxl import load_workbook

        row = dict(cat_id=1381, family='DP', series='DP13', platform_no='DP-TEST/P6',
                   son_name='=公头 6芯 电缆 焊线', supplier_no='A523', supplier='测试供应商',
                   son_price_low=Decimal('4'), goods_no='TEST', son_id=1)
        report, live, priced = generator['collect']([row], {})
        items = [generator['make_item'](report['selected'][0], {})]
        publish = generator['publish_files']
        with generator['workspace_staging'](generator['ROOT']) as root:
            with patch.dict(publish.__globals__, ROOT=root):
                publish(report, (live, priced), items, {})
            migration = (root / 'supabase/updates' / generator['IMPORT_NAME']).read_text(encoding='utf-8')
            rollback = (root / 'backups' / generator['ROLLBACK_NAME']).read_text(encoding='utf-8')
            self.assertTrue(migration.startswith('begin;\n') and migration.endswith('commit;\n'))
            self.assertTrue(rollback.startswith('begin;\n') and rollback.endswith('commit;\n'))
            self.assertEqual(migration.count('insert into public.suppliers'), 3)
            self.assertIn("supplier_no in ('A523', 'A500', 'A551', 'G50145_LS')) <> 4", migration)
            self.assertIn("supplier_no in ('A500', 'A551', 'G50145_LS')", rollback)
            self.assertEqual(migration.count('insert into public.catalog_items'), 1)
            self.assertEqual(migration.count('insert into public.material_prices'), 1)
            item_id = generator['import_uuid']('connector', items[0]['code'])
            self.assertIn(item_id, migration)
            self.assertIn(item_id, rollback)
            self.assertIn('and id in (', rollback)
            workbook = load_workbook(root / 'output' / generator['WORKBOOK_NAME'])
            try:
                self.assertEqual(tuple(workbook.sheetnames), generator['TABS'])
                self.assertEqual([ws.max_row - 1 for ws in workbook], [10, 0, 0, 0, 0, 0, 1])
                detail = workbook.worksheets[-1]
                self.assertEqual(detail.freeze_panes, 'A2')
                self.assertEqual(detail.auto_filter.ref, 'A1:L2')
                self.assertEqual(detail['D2'].data_type, 's')
                self.assertEqual(detail['L2'].value, 3.2)
            finally:
                workbook.close()


if __name__ == '__main__':
    unittest.main()
