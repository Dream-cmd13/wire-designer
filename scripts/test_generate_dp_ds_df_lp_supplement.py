import importlib.util
import json
import sys
import unittest
from decimal import Decimal
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().with_name('generate-dp-ds-df-lp-supplement.py')
SPEC = importlib.util.spec_from_file_location('dp_ds_df_lp_supplement', MODULE_PATH)
mod = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = mod
SPEC.loader.exec_module(mod)


class SupplementScriptTests(unittest.TestCase):
    def test_first_round_sql_has_438_codes_including_cleanup_target(self):
        mapping = mod.load_first_round_codes()
        self.assertEqual(len(mapping), 438)
        self.assertIn('dp2110-s7-zt', mapping)
        self.assertNotIn('dp1310-p6-bk', mapping)

    def test_classify_exclusion_catches_accessories_semifinished_and_misfiled(self):
        cases = [
            ('DF', 'DF20', 'SF2010S12', '威浦SF20系列 航空插头 12芯', {}),
            ('DP', 'DP13', 'DP1312-FCG', 'DP13系列后螺母防尘盖+链条', {}),
            ('DP', 'DP17', 'DP1712-LM-001', 'DP17系列 航空插座 后螺母插座 螺母', {}),
            ('DP', 'DP13', 'DP1310/P6-BK', 'DP1310/P6-6 全黑色6芯主体插头 焊线式 灌胶(无外壳)', {}),
            ('DP', 'DP21', 'DP2110/S7-ZT', 'DP2110/S7 7芯主体母插头 焊线式 灌胶(无外壳)', {}),
            ('DP', 'DP17', 'DP1712/S4-2-A', 'DP17系列 航空插座 4芯 后螺母插座 螺丝压接 主体无螺母', {}),
            ('DP', 'DP21', 'DP2112/S2-2-1', 'DP21系列 航空插座 2芯 后螺母母插座 螺钉压接 无六角无防尘盖无防水圈', {}),
            ('LP', 'LP24', 'LP24-HDMI-MP-MP-1M-001', 'LP24-HDMI公头+线束+HDMI公头L=1M4K60HZ', {}),
        ]
        for fam, ser, pno, name, attrs in cases:
            self.assertIsNotNone(mod.classify_exclusion(fam, ser, pno, name, attrs), pno)

    def test_make_item_sets_expected_shielded_and_fallback_pins(self):
        dp_row = {
            'family': 'DP', 'series': 'DP21', 'cat_id': 1383, 'son_id': 1,
            'platform_no': 'DP2112/S12-6', 'son_name': 'DP2112/S12 后螺母插座 焊线式(带防尘盖)',
            'goods_no': 'DP2112/SX', 'supplier': '浙江泰肯电子科技有限公司', 'supplier_no': 'A523',
            'son_price_low': Decimal('8.380000'),
        }
        dp_item = mod.make_item(dp_row, {})
        self.assertEqual(dp_item['spec']['pinCount'], 12)
        self.assertEqual(dp_item['spec']['connectorType'], 'female')
        self.assertIs(dp_item['spec']['shielded'], False)

        ds_row = {
            'family': 'DS', 'series': 'DS16', 'cat_id': 1489, 'son_id': 2,
            'platform_no': 'DS16J2Z', 'son_name': 'DS16系列 航空插座 2芯公头 方形法兰插座 面板安装 焊线式',
            'goods_no': 'DS16JXZ', 'supplier': '禾丰电子', 'supplier_no': 'A500',
            'son_price_low': Decimal('5.005000'),
        }
        ds_item = mod.make_item(ds_row, {})
        self.assertIs(ds_item['spec']['shielded'], True)
        self.assertEqual(json.loads(ds_item['specification']), ['DS16J2Z', 'DS16', 2, 'male'])
        self.assertEqual(mod.decimal_sql(ds_item['purchase']), '4.004')


if __name__ == '__main__':
    unittest.main()
