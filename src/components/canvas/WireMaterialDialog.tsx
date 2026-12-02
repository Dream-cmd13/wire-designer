import { useEffect, useMemo, useState } from 'react';
import { geometryAwg, isValidWireGauge } from '@/lib/wireGauge';
import { Cable, Check, X, Search } from 'lucide-react';
import { useCatalogStore } from '@/stores/catalogStore';
import { getCatalogSnapshot, getCatalogWireColors, getCatalogWires } from '@/lib/catalogRuntime';
import {
  calculateCableOd,
  createDefaultWireEndTreatment,
  createDefaultWireSpec,
  getCoreColors,
  JACKET_CORE_COUNTS,
  JACKET_MATERIALS,
  JACKET_UL_NUMBERS,
  lengthMmToCanvasWidth,
  resolveColor,
} from '@/lib/canvasMaterials';
import type {
  CanvasWireMaterial,
  CanvasWireSpec,
  JacketColor,
  JacketCoreCount,
  JacketMaterial,
  JacketUlNumber,
  WireEndProcessing,
  WireEndTreatment,
} from '@/types/harness';
import { parseQuickInput } from '@/lib/wireParser';
import { applyCatalogWireSpec } from '@/lib/wireCatalog';
import { findMatchingCatalogWire, generateWireDefaultName } from '@/lib/wireCatalog';

interface WireMaterialDialogProps {
  material: CanvasWireMaterial | null;
  onCancel: () => void;
  onConfirm: (updates: Pick<CanvasWireMaterial, 'spec' | 'width' | 'name' | 'resourceItemId' | 'resourceImageUrl'>) => void;
}

const fieldClass =
  'w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm text-slate-800 outline-none transition focus:border-blue-500 focus:ring-2 focus:ring-blue-100';

function defaultJacketedSpec(): CanvasWireSpec {
  const coreCount: JacketCoreCount = 2;
  return {
    kind: 'jacketed',
    jacketMaterial: 'PVC',
    jacketColor: 'black',
    awg: 26,
    coreCount,
    shielded: false,
    odMm: calculateCableOd(26, coreCount, false),
    coreColors: getCoreColors(coreCount),
    endTreatment: createDefaultWireEndTreatment(),
    lengthMm: 300,
  };
}

function validateEnd(end: WireEndProcessing, label: string): string | null {
  if (!end.stripped) return null;
  if (!Number.isFinite(end.stripLengthMm) || (end.stripLengthMm ?? 0) <= 0) {
    return `${label}剥皮长度必须大于 0`;
  }
  if (end.termination !== 'tinned' && end.termination !== 'terminal') {
    return `${label}剥皮后请选择沾锡或打端子`;
  }
  return null;
}

function validateSpec(spec: CanvasWireSpec): string | null {
  if (!isValidWireGauge(spec)) return '线号或截面积必须大于 0，且只能填写一种';
  if (!Number.isFinite(spec.lengthMm) || spec.lengthMm <= 0) return '长度必须大于 0';
  if (spec.kind === 'jacketed' && spec.coreColors.length > 0 && spec.coreColors.length !== spec.coreCount) {
    return '芯线颜色数量必须和芯数一致';
  }

  return (
    validateEnd(spec.endTreatment.start, '左端')
    ?? validateEnd(spec.endTreatment.end, '右端')
  );
}

export function WireMaterialDialog({ material, onCancel, onConfirm }: WireMaterialDialogProps) {
  const storeWireColors = useCatalogStore((state) => getCatalogWireColors(state.snapshot));
  const wireColors = storeWireColors.length > 0 ? storeWireColors : getCatalogWireColors(getCatalogSnapshot());
  const storeCatalogWires = useCatalogStore((state) => getCatalogWires(state.snapshot));
  const catalogWires = storeCatalogWires.length > 0 ? storeCatalogWires : getCatalogWires(getCatalogSnapshot());
  const catalogStatus = useCatalogStore((state) => state.status);
  const initializeCatalog = useCatalogStore((state) => state.initialize);
  const [spec, setSpec] = useState<CanvasWireSpec>(material?.spec ?? createDefaultWireSpec());
  const [error, setError] = useState<string | null>(null);
  const [electronicQuery, setElectronicQuery] = useState('');
  const [jacketedQuery, setJacketedQuery] = useState('');
  const [selectedCatalogWireId, setSelectedCatalogWireId] = useState(() => {
    if (material?.resourceItemId) return material.resourceItemId;
    const matched = findMatchingCatalogWire(catalogWires, material?.spec ?? createDefaultWireSpec());
    return matched?.resourceItemId ?? '';
  });
  const selectedCatalogWire = useMemo(
    () => catalogWires.find((item) => item.resourceItemId === selectedCatalogWireId),
    [catalogWires, selectedCatalogWireId],
  );

  useEffect(() => {
    if (catalogStatus === 'idle') {
      void initializeCatalog().catch(() => undefined);
    }
  }, [catalogStatus, initializeCatalog]);

  const [syncedCatalogId, setSyncedCatalogId] = useState<string | null>(() => {
    return material?.resourceItemId ? material.resourceItemId : null;
  });

  // When catalogWires finishes loading, apply initial catalog spec if not already applied
  if (selectedCatalogWireId && syncedCatalogId !== selectedCatalogWireId && catalogWires.length > 0) {
    const selected = catalogWires.find((w) => w.resourceItemId === selectedCatalogWireId);
    if (selected) {
      setSyncedCatalogId(selectedCatalogWireId);
      setSpec((current) => applyCatalogWireSpec(current, selected.spec));
    }
  }

  const handleSelectCatalogWire = (wireId: string) => {
    setSelectedCatalogWireId(wireId);
    setSyncedCatalogId(wireId || null);
    if (!wireId) return;
    const selected = catalogWires.find((w) => w.resourceItemId === wireId);
    if (selected) {
      setSpec((current) => applyCatalogWireSpec(current, selected.spec));
    }
  };

  const updateSpec = (next: CanvasWireSpec | ((current: CanvasWireSpec) => CanvasWireSpec)) => {
    setSpec((current) => {
      const resolved = typeof next === 'function' ? next(current) : next;
      const matched = findMatchingCatalogWire(catalogWires, resolved);
      setSelectedCatalogWireId(matched?.resourceItemId ?? '');
      return resolved;
    });
  };

  const handleQuickParse = (kind: 'electronic' | 'jacketed', query: string) => {
    if (!query.trim()) return;
    const parsed = parseQuickInput(query, kind);

    if (kind === 'electronic') {
      updateSpec((current) => {
        if (current.kind !== 'electronic') return current;
        return {
          ...current,
          ...(parsed.color ? { color: parsed.color } : {}),
          ...(parsed.awg !== undefined ? { awg: parsed.awg } : {}),
          ...(parsed.lengthMm !== undefined ? { lengthMm: parsed.lengthMm } : {}),
          ...(parsed.ulNumber ? { ulNumber: parsed.ulNumber as '1007' } : {}),
        };
      });
    } else {
      updateSpec((current) => {
        if (current.kind !== 'jacketed') return current;
        const nextJacketMaterial = parsed.jacketMaterial ?? current.jacketMaterial;
        const nextJacketColor = parsed.jacketColor ?? current.jacketColor;
        const nextAwg = parsed.awg ?? current.awg;
        const nextArea = parsed.awg === undefined ? current.conductorAreaMm2 : undefined;
        const nextCoreCount = parsed.coreCount ?? current.coreCount;
        const nextShielded = parsed.shielded ?? current.shielded;
        const nextLengthMm = parsed.lengthMm ?? current.lengthMm;
        const nextUlNumber = parsed.ulNumber ? (parsed.ulNumber as JacketUlNumber) : current.ulNumber;

        return {
          ...current,
          jacketMaterial: nextJacketMaterial,
          jacketColor: nextJacketColor,
          awg: nextAwg,
          conductorAreaMm2: nextArea,
          coreCount: nextCoreCount,
          shielded: nextShielded,
          lengthMm: nextLengthMm,
          ulNumber: nextUlNumber,
          coreColors: parsed.coreCount !== undefined ? getCoreColors(nextCoreCount) : current.coreColors,
          odMm: calculateCableOd(geometryAwg({ awg: nextAwg, conductorAreaMm2: nextArea }), nextCoreCount, nextShielded),
        };
      });
    }
  };

  useEffect(() => {
    if (!material) return;
    const handleKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onCancel();
    };
    window.addEventListener('keydown', handleKey);
    return () => window.removeEventListener('keydown', handleKey);
  }, [material, onCancel]);

  if (!material) return null;

  const setEndTreatment = (endTreatment: WireEndTreatment) => {
    setSpec((current) => ({ ...current, endTreatment }));
  };

  const handleSubmit = () => {
    const validationError = validateSpec(spec);
    if (validationError) {
      setError(validationError);
      return;
    }
    const selectedCatalogWire = catalogWires.find((item) => item.resourceItemId === selectedCatalogWireId);
    const wireName = selectedCatalogWire?.name
      || (material.name && material.name !== '新线材' ? material.name : generateWireDefaultName(spec));

    onConfirm({
      spec,
      width: lengthMmToCanvasWidth(spec.lengthMm),
      name: wireName,
      resourceItemId: selectedCatalogWire?.resourceItemId,
      resourceImageUrl: selectedCatalogWire?.image,
    });
  };

  return (
    <div className="fixed inset-0 z-[70] flex items-center justify-center bg-slate-950/45 p-4">
      <div className="max-h-[90vh] w-full max-w-[760px] overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-2xl">
        <div className="flex items-center justify-between border-b border-slate-200 px-5 py-4">
          <div className="flex items-center gap-3">
            <div className="rounded-xl bg-blue-50 p-2 text-blue-600">
              <Cable className="h-5 w-5" />
            </div>
            <div>
              <h2 className="text-base font-semibold text-slate-900">配置线材</h2>
              <p className="text-xs text-slate-500">可直接选标准物料或在下方配置属性自动匹配</p>
            </div>
          </div>
          <button type="button" onClick={onCancel} className="rounded-lg p-2 text-slate-400 hover:bg-slate-100">
            <X className="h-5 w-5" />
          </button>
        </div>

        <div className="max-h-[calc(90vh-132px)] space-y-5 overflow-y-auto px-5 py-4">
          <div className="rounded-xl border border-slate-200 bg-slate-50 p-3.5">
            <div className="flex items-center justify-between mb-1.5">
              <label className="block text-xs font-semibold text-slate-700">线材物料</label>
              {selectedCatalogWireId ? (
                <span className="inline-flex items-center rounded-full bg-emerald-50 px-2 py-0.5 text-[11px] font-medium text-emerald-700">
                  已关联标准物料
                </span>
              ) : (
                <span className="inline-flex items-center rounded-full bg-slate-200/70 px-2 py-0.5 text-[11px] font-medium text-slate-600">
                  自定义规格 / 未关联物料
                </span>
              )}
            </div>
            <select
              value={selectedCatalogWireId}
              onChange={(event) => handleSelectCatalogWire(event.target.value)}
              className={fieldClass}
            >
              <option value="">请选择标准线材物料（或在下方配置属性自动匹配）</option>
              {catalogWires.map((wire) => (
                <option key={wire.resourceItemId} value={wire.resourceItemId}>
                  {wire.name} {wire.model ? `(${wire.model})` : ''}
                </option>
              ))}
            </select>
            {selectedCatalogWireId && selectedCatalogWire ? (
              <div className="mt-3 space-y-3">
                {selectedCatalogWire.image && (
                  <img
                    src={selectedCatalogWire.image}
                    alt="所选线材"
                    className="h-20 w-full rounded-lg border border-slate-200 bg-white object-contain"
                  />
                )}
                <div className="rounded-lg border border-slate-200 bg-white p-3 text-xs text-slate-600 space-y-2">
                  <div className="font-semibold text-slate-700 text-xs border-b border-slate-100 pb-1.5 flex justify-between items-center">
                    <span>标准物料规格详情</span>
                    {selectedCatalogWire.model && (
                      <span className="font-mono text-blue-600 font-normal text-[11px]">{selectedCatalogWire.model}</span>
                    )}
                  </div>
                  <div className="grid grid-cols-2 gap-x-4 gap-y-1.5 text-[11px]">
                    {selectedCatalogWire.spec.ingressProtection && (
                      <div><span className="text-slate-400">防水等级：</span><span className="text-slate-700">{selectedCatalogWire.spec.ingressProtection}</span></div>
                    )}
                    {selectedCatalogWire.spec.conductorStructure && (
                      <div><span className="text-slate-400">导体结构：</span><span className="text-slate-700 font-medium">{selectedCatalogWire.spec.conductorMaterial || ''} {selectedCatalogWire.spec.conductorStructure}</span></div>
                    )}
                    {selectedCatalogWire.spec.insulationDiameterMm !== undefined && (
                      <div><span className="text-slate-400">绝缘外径：</span><span className="text-slate-700">{selectedCatalogWire.spec.insulationMaterial || ''} Φ{selectedCatalogWire.spec.insulationDiameterMm}mm</span></div>
                    )}
                    {selectedCatalogWire.spec.braidStructure && (
                      <div><span className="text-slate-400">屏蔽编织：</span><span className="text-slate-700">{selectedCatalogWire.spec.braidStructure}</span></div>
                    )}
                    {(selectedCatalogWire.spec.shieldCoverageDescription || selectedCatalogWire.spec.shieldCoverageRatio !== undefined) && (
                      <div><span className="text-slate-400">屏蔽覆盖率：</span><span className="text-slate-700">{selectedCatalogWire.spec.shieldCoverageDescription || `${Math.round((selectedCatalogWire.spec.shieldCoverageRatio ?? 0) * 100)}%`}</span></div>
                    )}
                    {selectedCatalogWire.spec.outerDiameterMm !== undefined && (
                      <div><span className="text-slate-400">名义外径：</span><span className="text-slate-700 font-semibold">{selectedCatalogWire.spec.outerDiameterMm} {selectedCatalogWire.spec.outerDiameterToleranceMm !== undefined ? `±${selectedCatalogWire.spec.outerDiameterToleranceMm}` : ''} mm</span></div>
                    )}
                    {selectedCatalogWire.spec.jacketHardnessP !== undefined && (
                      <div><span className="text-slate-400">外被硬度：</span><span className="text-slate-700">{selectedCatalogWire.spec.jacketHardnessP}P</span></div>
                    )}
                    {selectedCatalogWire.spec.ratedVoltageV !== undefined && (
                      <div><span className="text-slate-400">额定电压：</span><span className="text-slate-700">{selectedCatalogWire.spec.ratedVoltageV}V</span></div>
                    )}
                    {selectedCatalogWire.spec.temperatureRangeC && (
                      <div><span className="text-slate-400">耐温等级：</span><span className="text-slate-700">{selectedCatalogWire.spec.temperatureRangeC.max ? `最高 ${selectedCatalogWire.spec.temperatureRangeC.max}℃` : ''}</span></div>
                    )}
                    {selectedCatalogWire.spec.flameTest && (
                      <div><span className="text-slate-400">阻燃等级：</span><span className="text-slate-700">{selectedCatalogWire.spec.flameTest}</span></div>
                    )}
                    {selectedCatalogWire.spec.rohsCompliant !== undefined && (
                      <div><span className="text-slate-400">环保认证：</span><span className="text-slate-700">{selectedCatalogWire.spec.rohsCompliant ? '符合 RoHS' : '未指定'}</span></div>
                    )}
                    {selectedCatalogWire.spec.conductorResistanceOhmPerKmAt20C !== undefined && (
                      <div><span className="text-slate-400">导体电阻(20℃)：</span><span className="text-slate-700">{selectedCatalogWire.spec.conductorResistanceOhmPerKmAt20C} Ω/km</span></div>
                    )}
                    {selectedCatalogWire.spec.insulationResistanceMOhmKm !== undefined && (
                      <div><span className="text-slate-400">绝缘电阻：</span><span className="text-slate-700">≥ {selectedCatalogWire.spec.insulationResistanceMOhmKm} MΩ·km</span></div>
                    )}
                  </div>
                  {selectedCatalogWire.spec.coreColorDescription && (
                    <div className="text-[11px] bg-slate-50 rounded p-1.5 border border-slate-100 mt-1">
                      <span className="text-slate-400">芯线颜色说明：</span>
                      <span className="text-slate-700 font-medium">{selectedCatalogWire.spec.coreColorDescription}</span>
                    </div>
                  )}
                </div>
              </div>
            ) : (
              <p className="mt-2 text-xs text-slate-500">
                提示：可在下方直接配置属性，系统将自动匹配对应标准物料；若无匹配型号亦可直接确认保存。
              </p>
            )}
          </div>
          <div className="grid grid-cols-2 gap-2 rounded-xl bg-slate-100 p-1">
            <TypeButton
              active={spec.kind === 'electronic'}
              label="电子线"
              onClick={() => updateSpec(createDefaultWireSpec())}
            />
            <TypeButton
              active={spec.kind === 'jacketed'}
              label="护套线"
              onClick={() => updateSpec(defaultJacketedSpec())}
            />
          </div>

          {spec.kind === 'electronic' ? (
            <div className="grid grid-cols-2 gap-4">
              <div className="col-span-2 rounded-xl bg-slate-50 border border-slate-200/80 p-3.5">
                <span className="mb-1.5 block text-xs font-semibold text-slate-700">智能识别输入</span>
                <div className="flex gap-2">
                  <div className="relative flex-1">
                    <Search className="absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
                    <input
                      type="text"
                      placeholder="快速输入，例如：红色 22 或 1007 22"
                      className={`${fieldClass} pl-9`}
                      value={electronicQuery}
                      onChange={(e) => setElectronicQuery(e.target.value)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter') {
                          e.preventDefault();
                          handleQuickParse('electronic', electronicQuery);
                        }
                      }}
                    />
                  </div>
                  <button
                    type="button"
                    onClick={() => handleQuickParse('electronic', electronicQuery)}
                    className="shrink-0 rounded-lg bg-blue-50 px-4 py-2 text-sm font-medium text-blue-600 hover:bg-blue-100 transition duration-150"
                  >
                    识别
                  </button>
                </div>
              </div>
              <Field label="颜色">
                <select
                  value={spec.color}
                  onChange={(event) => updateSpec({ ...spec, color: event.target.value })}
                  className={fieldClass}
                >
                  {wireColors.map((color) => (
                    <option key={color.id} value={color.id}>{color.name}</option>
                  ))}
                </select>
              </Field>
              <Field label="长度 (mm)">
                <NumberInput value={spec.lengthMm} onChange={(lengthMm) => setSpec({ ...spec, lengthMm })} />
              </Field>
              <Field label="线号 (AWG)">
                <NumberInput value={spec.awg} onChange={(awg) => updateSpec({ ...spec, awg })} />
              </Field>
              <Field label="UL 号">
                <select value={spec.ulNumber} disabled className={`${fieldClass} disabled:bg-slate-50`}>
                  <option value="1007">1007</option>
                </select>
              </Field>
            </div>
          ) : (
            <div className="grid grid-cols-2 gap-4">
              <div className="col-span-2 rounded-xl bg-slate-50 border border-slate-200/80 p-3.5">
                <span className="mb-1.5 block text-xs font-semibold text-slate-700">智能识别输入</span>
                <div className="flex gap-2">
                  <div className="relative flex-1">
                    <Search className="absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
                    <input
                      type="text"
                      placeholder="快速输入，例如：pvc 22 8 或 pur 22 4芯 屏蔽"
                      className={`${fieldClass} pl-9`}
                      value={jacketedQuery}
                      onChange={(e) => setJacketedQuery(e.target.value)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter') {
                          e.preventDefault();
                          handleQuickParse('jacketed', jacketedQuery);
                        }
                      }}
                    />
                  </div>
                  <button
                    type="button"
                    onClick={() => handleQuickParse('jacketed', jacketedQuery)}
                    className="shrink-0 rounded-lg bg-blue-50 px-4 py-2 text-sm font-medium text-blue-600 hover:bg-blue-100 transition duration-150"
                  >
                    识别
                  </button>
                </div>
              </div>
              <Field label="外被材质">
                <select
                  value={spec.jacketMaterial}
                  onChange={(event) => updateSpec({ ...spec, jacketMaterial: event.target.value as JacketMaterial })}
                  className={fieldClass}
                >
                  {JACKET_MATERIALS.map((mat) => (
                    <option key={mat} value={mat}>{mat}</option>
                  ))}
                </select>
              </Field>
              <Field label="外被颜色">
                <select
                  value={spec.jacketColor ?? ''}
                  onChange={(event) => {
                    const value = event.target.value;
                    updateSpec({
                      ...spec,
                      jacketColor: value ? (value as JacketColor) : undefined,
                    });
                  }}
                  className={fieldClass}
                >
                  <option value="">未指定</option>
                  <option value="black">黑色</option>
                  <option value="green">绿色</option>
                </select>
              </Field>
              <Field label="长度 (mm)">
                <NumberInput value={spec.lengthMm} onChange={(lengthMm) => setSpec({ ...spec, lengthMm })} />
              </Field>
              <Field label="规格单位">
                <select className={fieldClass} value={spec.conductorAreaMm2 === undefined ? 'awg' : 'area'}
                  onChange={(event) => updateSpec(event.target.value === 'area'
                    ? { ...spec, awg: undefined, conductorAreaMm2: 0.3 }
                    : { ...spec, awg: 22, conductorAreaMm2: undefined })}>
                  <option value="awg">AWG</option>
                  <option value="area">mm²</option>
                </select>
              </Field>
              <Field label={spec.conductorAreaMm2 === undefined ? '线号 (AWG)' : '截面积 (mm²)'}>
                <NumberInput
                  value={spec.conductorAreaMm2 ?? spec.awg ?? 22}
                  onChange={(awg) => {
                    const gauge = spec.conductorAreaMm2 === undefined
                      ? { awg, conductorAreaMm2: undefined }
                      : { awg: undefined, conductorAreaMm2: awg };
                    updateSpec({
                      ...spec,
                      ...gauge,
                      odMm: calculateCableOd(geometryAwg(gauge), spec.coreCount, spec.shielded),
                    });
                  }}
                />
              </Field>
              <Field label="芯数">
                <select
                  value={spec.coreCount}
                  onChange={(event) => {
                    const coreCount = Number(event.target.value) as JacketCoreCount;
                    updateSpec({
                      ...spec,
                      coreCount,
                      coreColors: getCoreColors(coreCount),
                      odMm: calculateCableOd(geometryAwg(spec), coreCount, spec.shielded),
                    });
                  }}
                  className={fieldClass}
                >
                  {(JACKET_CORE_COUNTS.includes(spec.coreCount)
                    ? JACKET_CORE_COUNTS
                    : [...JACKET_CORE_COUNTS, spec.coreCount].sort((a, b) => a - b)
                  ).map((count) => (
                    <option key={count} value={count}>{count} 芯</option>
                  ))}
                </select>
              </Field>
              <Field label="是否带屏蔽">
                <label className="flex h-[38px] items-center gap-2 rounded-lg border border-slate-300 px-3 text-sm text-slate-700">
                  <input
                    type="checkbox"
                    checked={spec.shielded}
                    onChange={(event) => {
                      const shielded = event.target.checked;
                      updateSpec({
                        ...spec,
                        shielded,
                        odMm: calculateCableOd(geometryAwg(spec), spec.coreCount, shielded),
                      });
                    }}
                  />
                  带屏蔽
                </label>
              </Field>
              <Field label="UL 号（可选）">
                <select
                  value={spec.ulNumber ?? ''}
                  onChange={(event) => {
                    const value = event.target.value;
                    updateSpec({
                      ...spec,
                      ulNumber: value ? (value as JacketUlNumber) : undefined,
                    });
                  }}
                  className={fieldClass}
                >
                  <option value="">无</option>
                  {(spec.ulNumber && !JACKET_UL_NUMBERS.includes(spec.ulNumber)
                    ? [...JACKET_UL_NUMBERS, spec.ulNumber]
                    : JACKET_UL_NUMBERS
                  ).map((ul) => (
                    <option key={ul} value={ul}>{ul}</option>
                  ))}
                </select>
              </Field>
              <Field label="自动计算 OD (mm)">
                <div className="flex h-[38px] items-center rounded-lg border border-slate-300 bg-slate-50 px-3 text-sm text-slate-500">
                  {spec.odMm.toFixed(2)}
                </div>
              </Field>
              <div className="col-span-2">
                <span className="mb-1.5 block text-xs font-medium text-slate-600">芯线颜色（自动分配）</span>
                {spec.coreColors.length === 0 ? (
                  <div className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2.5 text-xs text-slate-500">
                    未指定芯线颜色（留空）
                  </div>
                ) : (
                  <div className="grid grid-cols-2 gap-2 rounded-xl border border-slate-200 bg-slate-50 p-3 md:grid-cols-3">
                    {spec.coreColors.map((color, index) => (
                      <div key={`${index + 1}`} className="block">
                        <span className="mb-1 block text-[11px] font-medium text-slate-500">芯线 {index + 1}</span>
                        <div className="flex h-[38px] items-center rounded-lg border border-slate-300 bg-slate-50 px-3 text-sm text-slate-500">
                          {resolveColor(color).name}
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>
          )}

          <EndTreatmentFields value={spec.endTreatment} onChange={setEndTreatment} />

          {error && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-600">
              {error}
            </div>
          )}
        </div>

        <div className="flex justify-end gap-2 border-t border-slate-200 bg-slate-50 px-5 py-3">
          <button type="button" onClick={onCancel} className="rounded-lg px-4 py-2 text-sm text-slate-600 hover:bg-slate-200">
            取消
          </button>
          <button type="button" onClick={handleSubmit} className="flex items-center gap-2 rounded-lg bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-700">
            <Check className="h-4 w-4" />
            确认
          </button>
        </div>
      </div>
    </div>
  );
}

function TypeButton({ active, label, onClick }: { active: boolean; label: string; onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={`rounded-lg px-4 py-2.5 text-sm font-medium transition ${
        active ? 'bg-white text-blue-700 shadow-sm' : 'text-slate-500 hover:text-slate-800'
      }`}
    >
      {label}
    </button>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <label className="block">
      <span className="mb-1.5 block text-xs font-medium text-slate-600">{label}</span>
      {children}
    </label>
  );
}

function NumberInput({ value, onChange, min = 0 }: { value: number; onChange: (value: number) => void; min?: number }) {
  return (
    <input
      type="number"
      min={min}
      step="any"
      value={Number.isNaN(value) ? '' : value}
      onChange={(event) => onChange(event.target.value === '' ? Number.NaN : Number(event.target.value))}
      className={fieldClass}
    />
  );
}

function EndTreatmentFields({
  value,
  onChange,
}: {
  value: WireEndTreatment;
  onChange: (value: WireEndTreatment) => void;
}) {
  const currentMode =
    value.start.stripped && value.end.stripped
      ? 'both'
      : value.start.stripped
        ? 'start'
        : value.end.stripped
          ? 'end'
          : 'none';

  const setMode = (mode: 'none' | 'start' | 'end' | 'both') => {
    const strippedEnd = (previous?: WireEndProcessing): WireEndProcessing => ({
      stripped: true,
      stripLengthMm: previous?.stripLengthMm ?? 3,
      termination: previous?.termination === 'terminal' ? 'terminal' : 'tinned',
      ...(previous?.termination === 'terminal'
        ? { terminalModel: previous.terminalModel ?? 'cold-press-terminal' }
        : {}),
    });

    onChange({
      start: mode === 'start' || mode === 'both' ? strippedEnd(value.start) : { stripped: false, termination: 'none' },
      end: mode === 'end' || mode === 'both' ? strippedEnd(value.end) : { stripped: false, termination: 'none' },
    });
  };

  const updateEnd = (key: 'start' | 'end', patch: Partial<WireEndProcessing>) => {
    const current = value[key];
    onChange({
      ...value,
      [key]: {
        ...current,
        ...patch,
      },
    });
  };

  return (
    <div className="rounded-xl border border-slate-200 p-4 space-y-4">
      <div className="mb-1">
        <label className="block">
          <span className="mb-1.5 block text-xs font-medium text-slate-600">剥皮方式</span>
          <select
            value={currentMode}
            onChange={(event) => setMode(event.target.value as 'none' | 'start' | 'end' | 'both')}
            className={fieldClass}
          >
            <option value="none">不剥皮</option>
            <option value="start">左端剥皮</option>
            <option value="end">右端剥皮</option>
            <option value="both">两端剥皮</option>
          </select>
        </label>
      </div>

      {(value.start.stripped || value.end.stripped) && (
        <div className="grid gap-4 md:grid-cols-2">
          {(['start', 'end'] as const).map((key) => {
            const end = value[key];
            if (!end.stripped) {
              return (
                <div key={key} className="rounded-xl border border-dashed border-slate-200 p-4 flex items-center justify-center text-xs text-slate-400 bg-slate-50/50">
                  {key === 'start' ? '左端' : '右端'}不剥皮
                </div>
              );
            }

            return (
              <div key={key} className="rounded-xl border border-slate-200 bg-slate-50 p-4">
                <div className="mb-3 text-xs font-bold text-slate-700 tracking-wide uppercase">{key === 'start' ? '左端工艺' : '右端工艺'}</div>
                <div className="space-y-4">
                  <Field label="剥皮长度 (mm)">
                    <NumberInput
                      min={1}
                      value={end.stripLengthMm ?? 3}
                      onChange={(stripLengthMm) => updateEnd(key, { stripLengthMm })}
                    />
                  </Field>
                  <div>
                    <div className="mb-1.5 text-xs font-medium text-slate-600">后处理（二选一）</div>
                    <div className="grid grid-cols-2 gap-1 rounded-xl bg-slate-200/50 p-1">
                      <TypeButton
                        active={end.termination === 'tinned'}
                        label="沾锡"
                        onClick={() => updateEnd(key, { termination: 'tinned', terminalModel: undefined })}
                      />
                      <TypeButton
                        active={end.termination === 'terminal'}
                        label="打端子"
                        onClick={() => updateEnd(key, { termination: 'terminal', terminalModel: 'cold-press-terminal' })}
                      />
                    </div>
                  </div>
                  {end.termination === 'terminal' && (
                    <Field label="端子型号">
                      <select value={end.terminalModel ?? 'cold-press-terminal'} disabled className={`${fieldClass} disabled:bg-slate-100 disabled:text-slate-500`}>
                        <option value="cold-press-terminal">冷压端子</option>
                      </select>
                    </Field>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
