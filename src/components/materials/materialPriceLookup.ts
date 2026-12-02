import { materialPriceKey, type QuoteMaterial } from '@/lib/quoteMaterials';
import { applyCatalogWireSpec } from '@/lib/wireCatalog';
import type { MaterialPrice } from '@/repositories/priceRepository';
import type { CatalogWire } from '@/types/catalog';
import type { Connector, OvermoldSpec } from '@/types/harness';

export const BASE_WIRE_SPEC = {
  kind: 'electronic' as const,
  awg: 24,
  color: '黑色',
  ulNumber: '1007' as const,
  lengthMm: 1000,
  endTreatment: {
    start: { stripped: false, termination: 'none' as const },
    end: { stripped: false, termination: 'none' as const },
  },
};

export interface MaterialPriceIndex {
  connMap: Map<string, MaterialPrice>;
  moldMap: Map<string, MaterialPrice>;
  wireMap: Map<string, MaterialPrice>;
}

export interface MoldRow {
  candidate: QuoteMaterial;
  parent: OvermoldSpec;
}

/**
 * 构建连接器、模具与线材的精确价格索引。
 */
export function buildMaterialPriceIndex(prices: readonly MaterialPrice[]): MaterialPriceIndex {
  const connMap = new Map<string, MaterialPrice>();
  const moldMap = new Map<string, MaterialPrice>();
  const wireMap = new Map<string, MaterialPrice>();

  for (const price of prices) {
    const key = materialPriceKey(price);
    if (price.kind === 'connector') {
      connMap.set(key, price);
    } else if (price.kind === 'outer-mold' || price.kind === 'inner-mold') {
      moldMap.set(key, price);
    } else if (price.kind === 'wire') {
      wireMap.set(key, price);
    }
  }

  return { connMap, moldMap, wireMap };
}

/**
 * 按连接器资源 ID 与规格精准查找单价记录。
 */
export function getConnectorPriceFromIndex(
  index: MaterialPriceIndex,
  connector: Connector,
): MaterialPrice | undefined {
  const resId = connector.resourceItemId || connector.id;
  const spec = JSON.stringify([connector.model || '', connector.series || '', connector.pinCount, connector.type]);
  const key = JSON.stringify(['connector', resId, spec, 0, '元/个']);
  return index.connMap.get(key);
}

/**
 * 按线缆资源 ID 与工程规格精准查找按米含税单价。
 */
export function getWirePriceFromIndex(
  index: MaterialPriceIndex,
  wire: CatalogWire,
): MaterialPrice | undefined {
  const resId = wire.resourceItemId || wire.id;
  const s = applyCatalogWireSpec(BASE_WIRE_SPEC, wire.spec);
  const specification =
    s.kind === 'jacketed'
      ? [
          s.kind,
          s.awg ?? null,
          s.coreCount,
          s.shielded,
          s.jacketMaterial,
          s.jacketColor ?? '',
          s.odMm,
          s.ulNumber || '',
          s.coreColors,
          ...(s.conductorAreaMm2 === undefined ? [] : [s.conductorAreaMm2]),
        ]
      : [s.kind, s.awg, s.color, s.ulNumber];
  const key = JSON.stringify(['wire', resId, JSON.stringify(specification), 0, '元/米']);
  return index.wireMap.get(key);
}
