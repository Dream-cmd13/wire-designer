import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';
import { WirePickerModal } from '@/components/autoQuote/WirePickerModal';
import {
  DEFAULT_WIRE_PICKER_FILTERS,
  filterPickerWires,
  getWireConnectorMismatchHint,
  getWirePickerOptions,
  rankPickerWires,
} from '@/components/autoQuote/wirePickerFilters';
import type { CatalogWire } from '@/types/catalog';
import type { Connector } from '@/types/harness';

const conn4Shielded: Connector = {
  id: 'm12a04-07-068',
  name: 'M12 A编码 4芯公头 屏蔽',
  series: 'M12 A-Coded',
  pinCount: 4,
  type: 'male',
  shielded: true,
  pinLabels: ['1', '2', '3', '4'],
};

const conn5Unshielded: Connector = {
  id: 'm12a05-08-085',
  name: 'M12 A编码 5芯母头 非屏蔽',
  series: 'M12 A-Coded',
  pinCount: 5,
  type: 'female',
  shielded: false,
  pinLabels: ['1', '2', '3', '4', '5'],
};

const connUnknownShield: Connector = {
  id: 'm12a04-unknown',
  name: 'M12 A编码 4芯公头',
  series: 'M12 A-Coded',
  pinCount: 4,
  type: 'male',
  pinLabels: ['1', '2', '3', '4'],
};

const sampleWires: CatalogWire[] = [
  {
    id: 'w-8c-ns',
    resourceItemId: 'res-8c-ns',
    name: '8C*0.2平方 非屏蔽PVC护套线',
    model: 'PVC-8C-0.2MM2-NS',
    spec: {
      kind: 'jacketed',
      jacketMaterial: 'PVC',
      jacketColor: 'black',
      conductorAreaMm2: 0.2,
      coreCount: 8,
      shielded: false,
      coreColors: [],
      outerDiameterMm: 5.5,
    },
  },
  {
    id: 'w-5c-sh-drag',
    resourceItemId: 'res-5c-sh-drag',
    name: 'UL20549 5芯屏蔽拖链线',
    model: 'TPU-5C-DRAG',
    spec: {
      kind: 'jacketed',
      jacketMaterial: 'TPU',
      awg: 22,
      coreCount: 5,
      shielded: true,
      coreColors: [],
      ulNumber: 'UL20549',
      dragChainCycles: '拖链1000万次',
      outerDiameterMm: 5.7,
    },
  },
  {
    id: 'w-4c-ns-pvc',
    resourceItemId: 'res-4c-ns-pvc',
    name: 'UL2464 4芯非屏蔽线',
    model: 'WL-HTX-PVC-037',
    spec: {
      kind: 'jacketed',
      jacketMaterial: 'PVC',
      jacketColor: 'black',
      awg: 22,
      coreCount: 4,
      shielded: false,
      coreColors: ['棕色', '白色', '蓝色', '黑色'],
      ulNumber: 'UL2464',
      outerDiameterMm: 5.0,
    },
  },
  {
    id: 'w-8c-sh-cat',
    resourceItemId: 'res-8c-sh-cat',
    name: 'CAT.5E 8芯屏蔽网线',
    model: 'CAT5E-8C-TPU',
    spec: {
      kind: 'jacketed',
      jacketMaterial: 'TPU',
      conductorAreaMm2: 0.14,
      coreCount: 8,
      shielded: true,
      coreColors: [],
      cableStandard: 'CAT.5E',
      outerDiameterMm: 6.5,
    },
  },
  {
    id: 'w-4c-sh-cat-pur',
    resourceItemId: 'res-4c-sh-cat-pur',
    name: 'CAT.5E 4芯屏蔽PUR网线',
    model: 'CAT5E-4C-PUR',
    spec: {
      kind: 'jacketed',
      jacketMaterial: 'PUR',
      conductorAreaMm2: 0.3,
      coreCount: 4,
      shielded: true,
      coreColors: [],
      cableStandard: 'CAT.5E',
      outerDiameterMm: 5.8,
    },
  },
  {
    id: 'w-4c-sh-pvc',
    resourceItemId: 'res-4c-sh-pvc',
    name: 'UL2464 4芯屏蔽线',
    model: 'WL-HTX-PVC-033',
    spec: {
      kind: 'jacketed',
      jacketMaterial: 'PVC',
      jacketColor: 'black',
      awg: 22,
      coreCount: 4,
      shielded: true,
      coreColors: ['棕色', '白色', '蓝色', '黑色'],
      ulNumber: 'UL2464',
      outerDiameterMm: 5.2,
    },
  },
  {
    id: 'w-5c-ns-pvc',
    resourceItemId: 'res-5c-ns-pvc',
    name: '5C*0.3平方 非屏蔽PVC线',
    model: 'PVC-5C-0.3MM2-NS',
    spec: {
      kind: 'jacketed',
      jacketMaterial: 'PVC',
      conductorAreaMm2: 0.3,
      coreCount: 5,
      shielded: false,
      coreColors: [],
      outerDiameterMm: 5.0,
    },
  },
];

describe('WirePickerModal filtering, ranking & rendering', () => {
  it('derives scoped core counts and combined AWG/mm2 gauge options', () => {
    const allOptions = getWirePickerOptions(sampleWires);
    expect(allOptions.scopedCount).toBe(7);
    expect(allOptions.coreCounts).toEqual([4, 5, 8]);
    expect(allOptions.gauges).toEqual([
      { key: 'awg:22', label: '22 AWG' },
      { key: 'area:0.14', label: '0.14 mm²' },
      { key: 'area:0.2', label: '0.2 mm²' },
      { key: 'area:0.3', label: '0.3 mm²' },
    ]);

    const tpuOptions = getWirePickerOptions(sampleWires, { jacketMaterial: 'TPU' });
    expect(tpuOptions.scopedCount).toBe(2);
    expect(tpuOptions.coreCounts).toEqual([5, 8]);
    expect(tpuOptions.gauges).toEqual([
      { key: 'awg:22', label: '22 AWG' },
      { key: 'area:0.14', label: '0.14 mm²' },
    ]);
  });

  it('filters by jacketMaterial, coreCount, shielded, gauge, feature, and natural keywords', () => {
    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        jacketMaterial: 'PVC',
        coreCount: '4',
        shielded: 'shielded',
      }).map((w) => w.id),
    ).toEqual(['w-4c-sh-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        gauge: 'area:0.3',
      }).map((w) => w.id),
    ).toEqual(['w-4c-sh-cat-pur', 'w-5c-ns-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        feature: 'drag-chain',
      }).map((w) => w.id),
    ).toEqual(['w-5c-sh-drag']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        feature: 'cat',
      }).map((w) => w.id),
    ).toEqual(['w-8c-sh-cat', 'w-4c-sh-cat-pur']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        feature: 'ul',
      }).map((w) => w.id),
    ).toEqual(['w-5c-sh-drag', 'w-4c-ns-pvc', 'w-4c-sh-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        feature: 'non-ul',
      }).map((w) => w.id),
    ).toEqual(['w-8c-ns', 'w-8c-sh-cat', 'w-4c-sh-cat-pur', 'w-5c-ns-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        keyword: '非UL',
      }).map((w) => w.id),
    ).toEqual(['w-8c-ns', 'w-8c-sh-cat', 'w-4c-sh-cat-pur', 'w-5c-ns-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        keyword: '屏蔽',
      }).map((w) => w.id),
    ).toEqual(['w-5c-sh-drag', 'w-8c-sh-cat', 'w-4c-sh-cat-pur', 'w-4c-sh-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        keyword: '非屏蔽',
      }).map((w) => w.id),
    ).toEqual(['w-8c-ns', 'w-4c-ns-pvc', 'w-5c-ns-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        keyword: '4芯',
      }).map((w) => w.id),
    ).toEqual(['w-4c-ns-pvc', 'w-4c-sh-cat-pur', 'w-4c-sh-pvc']);

    expect(
      filterPickerWires(sampleWires, {
        ...DEFAULT_WIRE_PICKER_FILTERS,
        keyword: '0.3平方',
      }).map((w) => w.id),
    ).toEqual(['w-4c-sh-cat-pur', 'w-5c-ns-pvc']);
  });

  it('ranks wires by coreCount tier then shield tier without intra-tier fine tuning', () => {
    const ranked = rankPickerWires(sampleWires, { connectorA: conn4Shielded });
    expect(ranked.map((item) => item.wire.id)).toEqual([
      'w-4c-sh-cat-pur', // 4芯 + 屏蔽（保留原相对顺序，不因 CAT/OD 改动）
      'w-4c-sh-pvc',     // 4芯 + 屏蔽
      'w-4c-ns-pvc',     // 4芯 + 非屏蔽
      'w-5c-sh-drag',    // 5芯 + 屏蔽（距离 1）
      'w-8c-sh-cat',     // 8芯 + 屏蔽（距离 4）
      'w-5c-ns-pvc',     // 5芯 + 非屏蔽（距离 1）
      'w-8c-ns',         // 8芯 + 非屏蔽（距离 4）
    ]);
    expect(ranked[0].match?.badge?.label).toBe('完全匹配');
    expect(ranked[2].match?.badge?.label).toBe('芯数匹配');
    expect(ranked[3].match?.badge?.label).toBe('屏蔽一致');
    expect(ranked[5].match?.badge).toBeNull();
  });

  it('handles mixed dual-end connectors and unknown connector shield attribute', () => {
    const mixedRanked = rankPickerWires(sampleWires, {
      connectorA: conn5Unshielded,
      connectorB: conn4Shielded,
    });
    expect(mixedRanked.map((item) => item.wire.id)).toEqual([
      'w-5c-sh-drag',    // A端5芯 + 混配优先屏蔽
      'w-5c-ns-pvc',     // A端5芯 + 非屏蔽
      'w-4c-sh-cat-pur', // B端4芯 + 屏蔽
      'w-4c-sh-pvc',     // B端4芯 + 屏蔽
      'w-4c-ns-pvc',     // B端4芯 + 非屏蔽
      'w-8c-sh-cat',     // 其他芯数 + 屏蔽
      'w-8c-ns',         // 其他芯数 + 非屏蔽
    ]);
    expect(mixedRanked[0].match?.badge?.label).toBe('推荐匹配');
    expect(mixedRanked[2].match?.badge?.label).toBe('推荐匹配');

    const unknownShieldRanked = rankPickerWires(sampleWires, { connectorA: connUnknownShield });
    expect(unknownShieldRanked.slice(0, 3).map((item) => item.wire.id)).toEqual([
      'w-4c-ns-pvc',
      'w-4c-sh-cat-pur',
      'w-4c-sh-pvc',
    ]);
    expect(unknownShieldRanked[0].match?.badge?.label).toBe('芯数匹配');
  });

  it('builds non-blocking mismatch hints only when specs actually differ', () => {
    const wire4Sh = sampleWires.find((w) => w.id === 'w-4c-sh-pvc')!;
    const wire4Ns = sampleWires.find((w) => w.id === 'w-4c-ns-pvc')!;
    const wire5Ns = sampleWires.find((w) => w.id === 'w-5c-ns-pvc')!;

    expect(getWireConnectorMismatchHint(wire4Sh, { connectorA: conn4Shielded })).toBeNull();
    expect(getWireConnectorMismatchHint(wire4Ns, { connectorA: conn4Shielded })).toContain('4 芯非屏蔽');
    expect(getWireConnectorMismatchHint(wire5Ns, { connectorA: conn4Shielded })).toContain('5 芯非屏蔽');
    // 双端 5芯非屏蔽 + 4芯屏蔽混配时，5芯非屏蔽与 A端相同不报芯数或屏蔽冲突
    expect(
      getWireConnectorMismatchHint(wire5Ns, { connectorA: conn5Unshielded, connectorB: conn4Shielded }),
    ).toBeNull();
  });

  it('renders filter controls, recommendation banner, quick filter, and match badges in modal', () => {
    const html = renderToStaticMarkup(
      <WirePickerModal
        isOpen
        wires={sampleWires}
        selectedResourceId="res-4c-sh-pvc"
        connectorA={conn4Shielded}
        onSelect={vi.fn()}
        onClose={vi.fn()}
      />,
    );
    expect(html).toContain('按芯数筛选');
    expect(html).toContain('按屏蔽属性筛选');
    expect(html).toContain('按线规筛选');
    expect(html).toContain('按线缆特性筛选');
    expect(html).toContain('非 UL 线');
    expect(html).toContain('已按当前连接器（4芯 · 屏蔽）优先排序');
    expect(html).toContain('仅看 4芯屏蔽');
    expect(html).toContain('完全匹配');
    expect(html).toContain('title="UL2464 4芯屏蔽线"');
    expect(html).toContain('匹配 7 / 共 7 款线材');
  });
});
