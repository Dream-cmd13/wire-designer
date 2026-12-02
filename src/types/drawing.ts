import type { TemperatureRangeC } from '@/types/harness';

export type DrawingPage = {
  size: 'A4';
  orientation: 'landscape';
  width: 1200;
  height: 800;
};

export type DrawingLineDash = 'solid' | 'dashed' | 'dotted' | 'dash-dot';

export type DrawingObjectStyle = {
  fill: string;
  stroke: string;
  strokeWidth: number;
  fontSize: number;
  color: string;
  dash?: DrawingLineDash;
};

export type DrawingObjectBase = {
  id: string;
  kind: DrawingObjectKind;
  x: number;
  y: number;
  width: number;
  height: number;
  rotation: number;
  zIndex: number;
  locked: boolean;
  visible: boolean;
  style: DrawingObjectStyle;
};

export type DrawingObjectKind =
  | 'connector'
  | 'wire-bundle'
  | 'accessory'
  | 'text'
  | 'label'
  | 'dimension'
  | 'line'
  | 'polyline'
  | 'curve'
  | 'freehand'
  | 'table'
  | 'bom-table'
  | 'wiring-table'
  | 'tech-requirements'
  | 'group'
  | 'icon'
  | 'title-block';

export type DrawingPoint = { x: number; y: number };

export type DrawingTableRow = Record<string, string>;
export type DrawingTableTextOffsets = Record<string, DrawingPoint>;
export type DrawingTableTextSize = { width: number; height: number; fontSize: number };
export type DrawingTableRole = 'bom' | 'revision' | 'title-block';
export type DrawingTableMerge = { rowIndex: number; columnIndex: number; rowSpan: number; columnSpan: number };
export type DrawingTableLayoutFields = {
  showTitleRow?: boolean;
  columnWidths?: number[];
  titleRowHeight?: number;
  headerRowHeight?: number;
  rowHeights?: number[];
  textSizes?: Record<string, DrawingTableTextSize>;
  columnKeys?: string[];
  tableRole?: DrawingTableRole;
  mergedCells?: DrawingTableMerge[];
  projectionCellKey?: string;
};
export type DrawingTableLocalTarget = {
  kind: 'table-cell' | 'table-text';
  objectId: string;
  key: string;
  rowIndex?: number;
  columnIndex?: number;
};

export type DrawingConnectorObject = DrawingObjectBase & {
  kind: 'connector';
  label: string;
  pinCount: number;
  gender: 'male' | 'female' | 'receptacle';
  side: 'left' | 'right' | 'none';
  showPinGrid?: boolean;
};

export type DrawingWireBundleObject = DrawingObjectBase & {
  kind: 'wire-bundle';
  label: string;
  wireCount: number;
  wireKind: 'electronic' | 'twisted' | 'ribbon' | 'parallel' | 'shielded';
};

export type DrawingAccessoryObject = DrawingObjectBase & {
  kind: 'accessory';
  label: string;
  accessoryType: 'sleeve' | 'packaging' | 'specification' | 'model';
  svgGraphic?: string;
};

export type DrawingTextObject = DrawingObjectBase & {
  kind: 'text' | 'label';
  text: string;
};

export type DrawingDimensionVariant =
  | 'horizontal'
  | 'vertical'
  | 'horizontal-inward'
  | 'vertical-inward'
  | 'diameter'
  | 'radius';

export type DrawingDimensionObject = DrawingObjectBase & {
  kind: 'dimension';
  label: string;
  start: DrawingPoint;
  end: DrawingPoint;
  variant?: DrawingDimensionVariant;
};

export type DrawingLineObject = DrawingObjectBase & {
  kind: 'line' | 'polyline' | 'curve' | 'freehand';
  name?: string;
  points: DrawingPoint[];
  orthogonal: boolean;
};

export type DrawingTableObject = DrawingObjectBase & DrawingTableLayoutFields & {
  kind: 'table';
  title: string;
  columns: string[];
  rows: DrawingTableRow[];
  textOffsets?: DrawingTableTextOffsets;
};

export type DrawingBomTableObject = DrawingObjectBase & DrawingTableLayoutFields & {
  kind: 'bom-table';
  title: string;
  columns: string[];
  rows: DrawingTableRow[];
  textOffsets?: DrawingTableTextOffsets;
};

export type DrawingWiringTableObject = DrawingObjectBase & DrawingTableLayoutFields & {
  kind: 'wiring-table';
  title: string;
  columns: string[];
  rows: DrawingTableRow[];
  textOffsets?: DrawingTableTextOffsets;
};

export type DrawingTechRequirementsObject = DrawingObjectBase & {
  kind: 'tech-requirements';
  requirements: string[];
};

export type DrawingTitleBlockObject = DrawingObjectBase & {
  kind: 'title-block';
  title: string;
  drawingNo: string;
  revision: string;
};

export type DrawingGroupObject = DrawingObjectBase & {
  kind: 'group';
  groupKind: 'wire-bundle' | 'wire-core';
  children: DrawingObject[];
};

export type DrawingIconObject = DrawingObjectBase & {
  kind: 'icon';
  name: string;
  svgPath: string;
};

export type DrawingObject =
  | DrawingConnectorObject
  | DrawingWireBundleObject
  | DrawingAccessoryObject
  | DrawingTextObject
  | DrawingDimensionObject
  | DrawingLineObject
  | DrawingTableObject
  | DrawingBomTableObject
  | DrawingWiringTableObject
  | DrawingTechRequirementsObject
  | DrawingGroupObject
  | DrawingIconObject
  | DrawingTitleBlockObject;

export type DrawingSelection = { objectIds: string[] };
export type DrawingLayerAction = 'front' | 'forward' | 'backward' | 'back';
export type DrawingToolMode = 'select' | 'line' | 'polyline' | 'curve' | 'freehand';
export type DrawingResourceKind = Exclude<DrawingObjectKind, 'title-block' | 'group' | 'icon'>;

export type DrawingDocument = {
  schemaVersion: 1;
  id: string;
  name: string;
  createdAt: number;
  updatedAt: number;
  page: DrawingPage;
  objects: DrawingObject[];
  titleBlock: {
    title: string;
    drawingNo: string;
    revision: string;
  };
  revisionTable: Array<{ revision: string; description: string; date: string }>;
  techRequirements: string[];
  wizardSource?: DrawingWizardDraft;
};

export type DrawingEndpointForm = 'single-end' | 'double-end';

export type DrawingConnectorResource = {
  id: string;
  name: string;
  model?: string;
  gender: 'male' | 'female' | 'receptacle';
  pinCount: number;
  category: string;
  series: string;
  rowCount: number;
  pitchMm?: number;
  scope: 'public' | 'private' | 'builtin';
};

export type DrawingWireDraft = {
  pin: number;
  color: string;
  lengthMm: number;
  wireNo: string;
  connectionNo: string;
  targetPin?: number;
};

export type DrawingWizardMode = 'internal' | 'external';
export type DrawingInternalWireStyle = 'normal' | 'shielded' | 'twisted' | 'ribbon';
export type DrawingExternalTailStyle = 'double-connector' | 'single-tinned' | 'single-crimped';

export type DrawingWizardDraft = {
  endpointForm: DrawingEndpointForm;
  wizardMode?: DrawingWizardMode;
  internalWireStyle?: DrawingInternalWireStyle;
  externalTailStyle?: DrawingExternalTailStyle;
  leftConnector?: DrawingConnectorResource;
  rightConnector?: DrawingConnectorResource;
  singleConnector?: DrawingConnectorResource;
  leftConnectorCount?: number;
  rightConnectorCount?: number;
  tailCount?: number;
  tailCoreCount?: number;
  tinningLengthMm?: number;
  tinningToleranceMm?: number;
  halfStrip?: boolean;
  hasTopView?: boolean;
  ferriteCount?: number;
  ferriteResources?: DrawingCatalogResource[];
  hasTailClamp?: boolean;
  tailClampResource?: DrawingCatalogResource;
  hasProtectiveSleeve?: boolean;
  mainWireWidthPx?: number;
  tailWireSpacingPx?: number;
  tailWireWidthPx?: number;
  includeWiringTable?: boolean;
  processNotes?: string[];
  packagingGraphic?: { id: string; name: string; svgPreview?: string };
  materialKindCountOverride?: number;
  drawingNo: string;
  totalLengthMm: number;
  toleranceMm: number;
  cableCutLengthMm?: number;
  shieldTermination?: string;
  productName?: string;
  companyName?: string;
  hasMold: boolean;
  protectiveSleeveResource?: DrawingCatalogResource;
  wires: DrawingWireDraft[];
  wireResource?: DrawingCatalogResource;
  modelResource?: DrawingCatalogResource;
  templateId?: string;
};

export type DrawingCatalogResourceType = 'connector' | 'model' | 'wire' | 'protective_sleeve' | 'accessory' | 'packaging';

export type DrawingCatalogFilters = {
  resourceType?: DrawingCatalogResourceType;
  query?: string;
  gender?: DrawingConnectorResource['gender'];
  resourceGroup?: string;
  series?: string;
  pinCount?: number;
  rowCount?: number;
  pitchMm?: number;
};

export type DrawingCatalogResource = {
  id: string;
  resourceItemId: string;
  resourceType: DrawingCatalogResourceType;
  name: string;
  model: string;
  resourceGroup: string;
  imageUrl?: string;
  imageError?: string;
  gender?: DrawingConnectorResource['gender'];
  series?: string;
  pinCount?: number;
  rowCount?: number;
  pitchMm?: number;
  shielded?: boolean;
  ratedVoltageV?: number;
  ratedCurrentA?: number;
  temperatureRangeC?: TemperatureRangeC;
  ingressProtection?: string;
  flammabilityRating?: string;
  matingCyclesMin?: number;
  wireKind?: 'electronic' | 'jacketed';
  coreColors?: string[];
  wireEngineering?: {
    ratedVoltageV?: number;
    temperatureRangeC?: TemperatureRangeC;
    flameTest?: string;
    rohsCompliant?: boolean;
    conductorMaterial?: string;
    conductorStructure?: string;
    insulationMaterial?: string;
    insulationDiameterMm?: number;
    insulationDiameterToleranceMm?: number;
    braidStructure?: string;
    braidStructureDescription?: string;
    shieldCoverageRatio?: number;
    shieldCoverageDescription?: string;
    jacketHardnessP?: number;
    outerDiameterMm?: number;
    outerDiameterToleranceMm?: number;
    tensileStrengthPsi?: number;
    elongationPercent?: number;
    conductorResistanceOhmPerKmAt20C?: number;
    insulationResistanceMOhmKm?: number;
    coreColorDescription?: string;
    cableStandard?: string;
    dragChainCycles?: string;
    certificationNote?: string;
    referencePartNos?: string[];
    compositeSpec?: string;
  };
  specification?: string;
  unit?: string;
};

export type DrawingTemplateSummary = {
  id: string;
  name: string;
  category: string;
  description: string;
  thumbnailPath?: string;
  currentVersion: number;
};

export type DrawingCommonPhrase = { id: string; category: string; phrase: string };

export type DrawingIconResource = {
  id: string;
  name: string;
  category: string;
  svgPath: string;
  defaultWidth: number;
  defaultHeight: number;
};
