import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';
import { ConnectorPickerModal } from '@/components/autoQuote/ConnectorPickerModal';
import {
  DEFAULT_CONNECTOR_PICKER_FILTERS,
  filterPickerConnectors,
  getConnectorFamily,
  getConnectorPickerOptions,
} from '@/components/autoQuote/connectorPickerFilters';
import type { Connector } from '@/types/harness';

const sampleConnectors: Connector[] = [
  {
    id: 'm12a04-07-093',
    resourceItemId: 'res-1',
    name: 'M12 A编码 4芯公头 非屏蔽',
    model: 'M12A04-07-093',
    series: 'M12 A-Coded',
    supplierNo: 'A227',
    description: 'M12XXX-07-093',
    pinCount: 4,
    type: 'male',
    shielded: false,
    pinLabels: ['1', '2', '3', '4'],
  },
  {
    id: 'm12d04-08-067',
    resourceItemId: 'res-2',
    name: 'M12 D编码 4芯母头 屏蔽',
    model: 'M12D04-08-067',
    series: 'M12 D-Coded',
    supplierNo: 'A458',
    description: 'M12XXX-08-067',
    pinCount: 4,
    type: 'female',
    shielded: true,
    pinLabels: ['1', '2', '3', '4'],
  },
  {
    id: 'm08a03-07-010-ms',
    resourceItemId: 'res-3',
    name: 'M8成型式 A编码 3芯 焊线式 不防呆公头 屏蔽款',
    model: 'M08A03-07-010-MS',
    series: 'M8 A-Coded',
    description: 'M08XXX-07-010-MS',
    pinCount: 3,
    type: 'male',
    shielded: true,
    pinLabels: ['1', '2', '3'],
  },
  {
    id: 'm08b05-08-011',
    resourceItemId: 'res-4',
    name: 'M8成型式 B编码 5芯 母头 非屏蔽',
    model: 'M08B05-08-011',
    series: 'M8 B-Coded',
    supplierNo: 'A227',
    description: 'M08XXX-08-011',
    pinCount: 5,
    type: 'female',
    shielded: false,
    pinLabels: ['1', '2', '3', '4', '5'],
  },
  {
    id: 'type-c-plug',
    resourceItemId: 'res-5',
    name: 'USB Type-C 公头',
    model: 'TYPE-C-24P',
    series: 'Type-C',
    supplierNo: 'A580',
    pinCount: 24,
    type: 'male',
    shielded: true,
    pinLabels: Array.from({ length: 24 }, (_, idx) => String(idx + 1)),
  },
];

describe('ConnectorPickerModal filtering & rendering', () => {
  it('identifies M12 and M8 families accurately', () => {
    expect(getConnectorFamily(sampleConnectors[0])).toBe('M12');
    expect(getConnectorFamily(sampleConnectors[2])).toBe('M8');
    expect(getConnectorFamily(sampleConnectors[4])).toBeNull();
  });

  it('derives scoped options for series, pinCounts, and suppliers including unconfigured', () => {
    const m8Options = getConnectorPickerOptions(sampleConnectors, {
      onlySupported: true,
      family: 'M8',
    });
    expect(m8Options.scopedCount).toBe(2);
    expect(m8Options.seriesList).toEqual(['M8 A-Coded', 'M8 B-Coded']);
    expect(m8Options.pinCounts).toEqual([3, 5]);
    expect(m8Options.supplierNos).toEqual(['A227', '未配置供应商']);
    expect(m8Options.hasReceptacle).toBe(false);
  });

  it('filters by family, series, gender, pinCount, shielded, supplier, and keyword', () => {
    expect(filterPickerConnectors(sampleConnectors, DEFAULT_CONNECTOR_PICKER_FILTERS)).toHaveLength(4);

    expect(
      filterPickerConnectors(sampleConnectors, {
        ...DEFAULT_CONNECTOR_PICKER_FILTERS,
        onlySupported: false,
      }),
    ).toHaveLength(5);

    expect(
      filterPickerConnectors(sampleConnectors, {
        ...DEFAULT_CONNECTOR_PICKER_FILTERS,
        family: 'M8',
        type: 'male',
        shielded: 'shielded',
      }).map((item) => item.id),
    ).toEqual(['m08a03-07-010-ms']);

    expect(
      filterPickerConnectors(sampleConnectors, {
        ...DEFAULT_CONNECTOR_PICKER_FILTERS,
        series: 'M12 D-Coded',
        pinCount: '4',
        supplierNo: 'A458',
      }).map((item) => item.id),
    ).toEqual(['m12d04-08-067']);

    expect(
      filterPickerConnectors(sampleConnectors, {
        ...DEFAULT_CONNECTOR_PICKER_FILTERS,
        supplierNo: '未配置供应商',
      }).map((item) => item.id),
    ).toEqual(['m08a03-07-010-ms']);

    expect(
      filterPickerConnectors(sampleConnectors, {
        ...DEFAULT_CONNECTOR_PICKER_FILTERS,
        keyword: 'M08XXX-08-011',
      }).map((item) => item.id),
    ).toEqual(['m08b05-08-011']);
  });

  it('renders multi-dimensional filter controls inside the modal', () => {
    const html = renderToStaticMarkup(
      <ConnectorPickerModal
        isOpen
        title="选择 A 端连接器"
        connectors={sampleConnectors}
        selectedId="m12a04-07-093"
        onSelect={vi.fn()}
        onClose={vi.fn()}
      />,
    );
    expect(html).toContain('按编码系列筛选');
    expect(html).toContain('按公母头筛选');
    expect(html).toContain('按芯数筛选');
    expect(html).toContain('按屏蔽属性筛选');
    expect(html).toContain('按供应商筛选');
    expect(html).toContain('匹配 4 / 共 4 个候选物料');
  });
});
