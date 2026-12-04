import type { SupabaseClient } from '@supabase/supabase-js';
import { staticCatalogOptions } from '@/data/catalogOptions';
import {
  CATALOG_ITEM_COLUMNS,
  CatalogItemError,
  parseCatalogItemRow,
  type CatalogItemKind,
  type CatalogItemRow,
} from '@/lib/catalogItem';
import { supabase } from '@/lib/supabaseClient';
import { signCatalogImage, type CatalogStorageClient } from '@/lib/catalogImageUrl';
import type {
  CatalogSnapshot,
  CatalogWire,
  CatalogWireEngineeringSpec,
  CatalogWireSpec,
} from '@/types/catalog';
import type { Connector, OvermoldSpec } from '@/types/harness';

export type { CatalogWire } from '@/types/catalog';

export interface LoadCatalogSnapshotOptions {
  /** 为 false 时只返回文字目录，图片由 hydrateImages 按需补齐；默认 true。 */
  includeImages?: boolean;
}

type CatalogItemOf<K extends CatalogItemKind> = Extract<CatalogItemRow, { kind: K }>;

const SNAPSHOT_KINDS = ['connector', 'wire', 'overmold'] as const;

/** Supabase 默认单次最多返回 1000 行，目录查询按页读取直至取完。 */
const CATALOG_PAGE_SIZE = 1000;

interface CatalogImageSource {
  imagePath: string | null;
  imageVariants: Record<string, string>;
}

function mapConnectorBase(item: CatalogItemOf<'connector'>): Connector {
  return {
    id: item.code,
    resourceItemId: item.id,
    name: item.name,
    model: item.model,
    supplierNo: item.supplier_no ?? undefined,
    resourceGroup: item.resource_group,
    description: item.description,
    series: item.spec.series,
    pinCount: item.spec.pinCount,
    rowCount: item.spec.rowCount,
    pitch: item.spec.pitchMm,
    type: item.spec.connectorType,
    pinLabels: [...item.spec.pinLabels],
    imageVariants: {},
    housingMaterial: item.spec.housingMaterial,
    contactMaterial: item.spec.contactMaterial,
    nutMaterial: item.spec.nutMaterial,
    shielded: item.spec.shielded,
    ratedVoltageV: item.spec.ratedVoltageV,
    ratedCurrentA: item.spec.ratedCurrentA,
    temperatureRangeC: item.spec.temperatureRangeC
      ? { ...item.spec.temperatureRangeC }
      : undefined,
    ingressProtection: item.spec.ingressProtection,
    flammabilityRating: item.spec.flammabilityRating,
    matingCyclesMin: item.spec.matingCyclesMin,
  };
}

function mapWireBase(item: CatalogItemOf<'wire'>): CatalogWire {
  return {
    id: item.code,
    resourceItemId: item.id,
    name: item.name,
    model: item.model,
    supplierNo: item.supplier_no ?? undefined,
    resourceGroup: item.resource_group,
    description: item.description,
    spec: wireSpec(item),
  };
}

function mapOvermoldBase(item: CatalogItemOf<'overmold'>): OvermoldSpec {
  return {
    id: item.code,
    resourceItemId: item.id,
    name: item.name,
    outerMaterial: item.spec.outerMaterial,
    outerHardness: item.spec.outerHardness,
    outerForm: item.spec.outerForm,
    innerMaterial: item.spec.innerMaterial,
    innerForm: item.spec.innerForm,
  };
}

export class CatalogRepositoryError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'CatalogRepositoryError';
  }
}

export type SessionGuard = () => Promise<void>;

export async function requireCatalogSession(): Promise<void> {
  if (!supabase) return;
  const { data } = await supabase.auth.getSession();
  if (!data.session) {
    throw new CatalogRepositoryError('登录后才能访问公共物料目录。');
  }
}

function wireSpec(item: CatalogItemOf<'wire'>): CatalogWireSpec {
  const spec = item.spec;
  return spec.kind === 'electronic'
    ? {
        kind: spec.kind,
        color: spec.conductorColor,
        awg: spec.awg,
        ulNumber: spec.ulNumber,
        ...engineeringWireFields(spec),
      }
    : {
        kind: spec.kind,
        jacketMaterial: spec.jacketMaterial,
        ...(spec.jacketColor === undefined ? {} : { jacketColor: spec.jacketColor }),
        awg: spec.awg,
        coreCount: spec.coreCount,
        ...(spec.conductorAreaMm2 === undefined ? {} : { conductorAreaMm2: spec.conductorAreaMm2 }),
        shielded: spec.shielded,
        coreColors: [...spec.coreColors],
        ...(spec.ulNumber ? { ulNumber: spec.ulNumber } : {}),
        ...engineeringWireFields(spec),
      };
}

function engineeringWireFields(spec: CatalogItemOf<'wire'>['spec']): CatalogWireEngineeringSpec {
  return {
    ...(spec.ratedVoltageV === undefined ? {} : { ratedVoltageV: spec.ratedVoltageV }),
    ...(spec.temperatureRangeC === undefined ? {} : { temperatureRangeC: { ...spec.temperatureRangeC } }),
    ...(spec.flameTest === undefined ? {} : { flameTest: spec.flameTest }),
    ...(spec.rohsCompliant === undefined ? {} : { rohsCompliant: spec.rohsCompliant }),
    ...(spec.conductorMaterial === undefined ? {} : { conductorMaterial: spec.conductorMaterial }),
    ...(spec.conductorStructure === undefined ? {} : { conductorStructure: spec.conductorStructure }),
    ...(spec.insulationMaterial === undefined ? {} : { insulationMaterial: spec.insulationMaterial }),
    ...(spec.insulationDiameterMm === undefined ? {} : { insulationDiameterMm: spec.insulationDiameterMm }),
    ...(spec.insulationDiameterToleranceMm === undefined ? {} : { insulationDiameterToleranceMm: spec.insulationDiameterToleranceMm }),
    ...(spec.braidStructure === undefined ? {} : { braidStructure: spec.braidStructure }),
    ...(spec.braidStructureDescription === undefined ? {} : { braidStructureDescription: spec.braidStructureDescription }),
    ...(spec.shieldCoverageRatio === undefined ? {} : { shieldCoverageRatio: spec.shieldCoverageRatio }),
    ...(spec.shieldCoverageDescription === undefined ? {} : { shieldCoverageDescription: spec.shieldCoverageDescription }),
    ...(spec.jacketHardnessP === undefined ? {} : { jacketHardnessP: spec.jacketHardnessP }),
    ...(spec.outerDiameterMm === undefined ? {} : { outerDiameterMm: spec.outerDiameterMm }),
    ...(spec.outerDiameterToleranceMm === undefined ? {} : { outerDiameterToleranceMm: spec.outerDiameterToleranceMm }),
    ...(spec.tensileStrengthPsi === undefined ? {} : { tensileStrengthPsi: spec.tensileStrengthPsi }),
    ...(spec.elongationPercent === undefined ? {} : { elongationPercent: spec.elongationPercent }),
    ...(spec.conductorResistanceOhmPerKmAt20C === undefined ? {} : { conductorResistanceOhmPerKmAt20C: spec.conductorResistanceOhmPerKmAt20C }),
    ...(spec.insulationResistanceMOhmKm === undefined ? {} : { insulationResistanceMOhmKm: spec.insulationResistanceMOhmKm }),
    ...(spec.coreColorDescription === undefined ? {} : { coreColorDescription: spec.coreColorDescription }),
    ...(spec.ingressProtection === undefined ? {} : { ingressProtection: spec.ingressProtection }),
    ...(spec.cableStandard === undefined ? {} : { cableStandard: spec.cableStandard }),
    ...(spec.dragChainCycles === undefined ? {} : { dragChainCycles: spec.dragChainCycles }),
    ...(spec.certificationNote === undefined ? {} : { certificationNote: spec.certificationNote }),
    ...(spec.referencePartNos === undefined ? {} : { referencePartNos: [...spec.referencePartNos] }),
    ...(spec.compositeSpec === undefined ? {} : { compositeSpec: spec.compositeSpec }),
  };
}

export class CatalogRepository {
  private readonly client: SupabaseClient | null;
  private readonly requireSession: SessionGuard;
  /** 最近一次 loadSnapshot 读到的图片路径，按 resourceItemId 索引，供 hydrateImages 使用。 */
  private imageSources: Map<string, CatalogImageSource> | null = null;

  constructor(
    client: SupabaseClient | null = supabase,
    requireSession: SessionGuard = async () => {},
  ) {
    this.client = client;
    this.requireSession = requireSession;
  }

  private requireClient(): SupabaseClient {
    if (!this.client) {
      throw new CatalogRepositoryError('Supabase 尚未配置，无法加载目录数据。');
    }
    return this.client;
  }

  private parseCatalogRow(value: unknown, fallbackLabel: string): CatalogItemRow {
    try {
      return parseCatalogItemRow(value);
    } catch (cause) {
      if (cause instanceof CatalogItemError) {
        const label = value && typeof value === 'object' && 'name' in value
          ? String(value.name)
          : fallbackLabel;
        throw new CatalogRepositoryError(`目录数据无效: ${label}`);
      }
      throw cause;
    }
  }

  private async fetchCatalogRows(kinds: readonly CatalogItemKind[]): Promise<unknown[]> {
    const rows: unknown[] = [];
    for (let from = 0; ; from += CATALOG_PAGE_SIZE) {
      const { data, error } = await this.requireClient()
        .from('catalog_items')
        .select(CATALOG_ITEM_COLUMNS)
        .in('kind', [...kinds])
        .order('sort_order')
        .order('name')
        .order('id')
        .range(from, from + CATALOG_PAGE_SIZE - 1);
      if (error) throw new CatalogRepositoryError(error.message);
      const page = (data ?? []) as unknown[];
      rows.push(...page);
      if (page.length < CATALOG_PAGE_SIZE) return rows;
    }
  }

  private async items<K extends CatalogItemKind>(kind: K): Promise<Array<CatalogItemOf<K>>> {
    await this.requireSession();
    const data = await this.fetchCatalogRows([kind]);

    return data.map((value) => {
      const item = this.parseCatalogRow(value, kind);
      if (item.kind !== kind) throw new CatalogRepositoryError('目录类型与查询条件不一致。');
      return item as CatalogItemOf<K>;
    });
  }

  private async snapshotItems() {
    await this.requireSession();
    const data = await this.fetchCatalogRows(SNAPSHOT_KINDS);

    const connectors: Array<CatalogItemOf<'connector'>> = [];
    const wires: Array<CatalogItemOf<'wire'>> = [];
    const overmolds: Array<CatalogItemOf<'overmold'>> = [];
    const sources = new Map<string, CatalogImageSource>();

    for (const value of data) {
      const item = this.parseCatalogRow(value, 'snapshot');
      if (item.kind === 'connector') {
        connectors.push(item);
        sources.set(item.id, { imagePath: item.image_path, imageVariants: item.image_variants });
      } else if (item.kind === 'wire') {
        wires.push(item);
        sources.set(item.id, { imagePath: item.image_path, imageVariants: {} });
      } else if (item.kind === 'overmold') {
        overmolds.push(item);
        sources.set(item.id, { imagePath: item.image_path, imageVariants: {} });
      }
    }

    this.imageSources = sources;
    return { connectors, wires, overmolds };
  }

  private async imageUrl(path: string | null): Promise<string | undefined> {
    if (!path) return undefined;
    try {
      return await signCatalogImage(this.requireClient() as unknown as CatalogStorageClient, path);
    } catch {
      return undefined;
    }
  }

  private async imageVariants(paths: Record<string, string>): Promise<Record<string, string>> {
    const entries = await Promise.all(Object.entries(paths).map(async ([role, path]) => {
      const url = await this.imageUrl(path);
      return url ? [role, url] as const : null;
    }));
    return Object.fromEntries(entries.filter((entry): entry is readonly [string, string] => entry !== null));
  }

  private async hydrateConnectors(
    baseList: Connector[],
    rawItems: Array<CatalogItemOf<'connector'>>,
  ): Promise<{ items: Connector[]; hasImages: boolean }> {
    let hasImages = false;
    const items = await Promise.all(baseList.map(async (base, index) => {
      const raw = rawItems[index];
      const [image, imageVariants] = await Promise.all([
        this.imageUrl(raw.image_path),
        this.imageVariants(raw.image_variants),
      ]);
      if (image || Object.keys(imageVariants).length > 0) hasImages = true;
      return { ...base, imageVariants, image };
    }));
    return { items, hasImages };
  }

  private async hydrateWires(
    baseList: CatalogWire[],
    rawItems: Array<CatalogItemOf<'wire'>>,
  ): Promise<{ items: CatalogWire[]; hasImages: boolean }> {
    let hasImages = false;
    const items = await Promise.all(baseList.map(async (base, index) => {
      const image = await this.imageUrl(rawItems[index].image_path);
      if (image) hasImages = true;
      return { ...base, image };
    }));
    return { items, hasImages };
  }

  private async hydrateOvermolds(
    baseList: OvermoldSpec[],
    rawItems: Array<CatalogItemOf<'overmold'>>,
  ): Promise<{ items: OvermoldSpec[]; hasImages: boolean }> {
    let hasImages = false;
    const items = await Promise.all(baseList.map(async (base, index) => {
      const image = await this.imageUrl(rawItems[index].image_path);
      if (image) hasImages = true;
      return { ...base, image };
    }));
    return { items, hasImages };
  }

  /**
   * 按最近一次 loadSnapshot 读到的图片路径为快照补齐图片（按 resourceItemId 匹配，不修改入参）。
   * 尚未从服务端加载过目录（例如快照仅来自本地缓存）时返回 null。
   */
  async hydrateImages(snapshot: CatalogSnapshot): Promise<CatalogSnapshot | null> {
    const sources = this.imageSources;
    if (!sources) return null;
    const source = (id: string | undefined) => (id ? sources.get(id) : undefined);
    const [connectors, wires, overmolds] = await Promise.all([
      Promise.all(snapshot.connectors.map(async (connector) => {
        const item = source(connector.resourceItemId);
        if (!item) return connector;
        const [image, imageVariants] = await Promise.all([
          this.imageUrl(item.imagePath),
          this.imageVariants(item.imageVariants),
        ]);
        return { ...connector, imageVariants, image };
      })),
      Promise.all(snapshot.wires.map(async (wire) => {
        const item = source(wire.resourceItemId);
        return item ? { ...wire, image: await this.imageUrl(item.imagePath) } : wire;
      })),
      Promise.all(snapshot.overmolds.map(async (overmold) => {
        const item = source(overmold.resourceItemId);
        return item ? { ...overmold, image: await this.imageUrl(item.imagePath) } : overmold;
      })),
    ]);
    return { ...snapshot, connectors, wires, overmolds };
  }

  async listConnectors(): Promise<Connector[]> {
    const items = await this.items('connector');
    return (await this.hydrateConnectors(items.map(mapConnectorBase), items)).items;
  }

  async listWires(): Promise<CatalogWire[]> {
    const items = await this.items('wire');
    return (await this.hydrateWires(items.map(mapWireBase), items)).items;
  }

  async listOvermolds(): Promise<OvermoldSpec[]> {
    const items = await this.items('overmold');
    return (await this.hydrateOvermolds(items.map(mapOvermoldBase), items)).items;
  }

  async loadSnapshot(options?: LoadCatalogSnapshotOptions): Promise<CatalogSnapshot> {
    const grouped = await this.snapshotItems();
    const baseSnapshot: CatalogSnapshot = {
      connectors: grouped.connectors.map(mapConnectorBase),
      wires: grouped.wires.map(mapWireBase),
      overmolds: grouped.overmolds.map(mapOvermoldBase),
      ...staticCatalogOptions(),
      loadedAt: Date.now(),
    };

    if (options?.includeImages === false) return baseSnapshot;
    return (await this.hydrateImages(baseSnapshot)) ?? baseSnapshot;
  }
}

export const catalogRepository = new CatalogRepository(supabase, requireCatalogSession);



