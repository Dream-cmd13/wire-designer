import { useEffect, useMemo, useState } from 'react';
import {
  Cable,
  Calculator,
  Database,
  Info,
  Layers,
  RotateCcw,
  Ruler,
  Scissors,
} from 'lucide-react';
import { useCatalogStore } from '@/stores/catalogStore';
import { useUserStore } from '@/stores/userStore';
import { useServerQuote } from '@/lib/useServerQuote';
import { canViewPricing } from '@/lib/permissions';
import {
  clearAutoQuoteDraft,
  loadAutoQuoteDraft,
  saveAutoQuoteDraft,
} from '@/lib/tabDraftStorage';
import {
  DEFAULT_AUTO_QUOTE_FORM,
  buildAutoQuoteConfig,
  type AutoQuoteEvaluation,
  deriveAutoQuoteSelection,
  isSupportedOvermold,
  type AutoQuoteEndpointBType,
  type AutoQuoteFormState,
  type AutoQuoteInnerMoldType,
} from '@/lib/autoQuote';
import { ConnectorPickerModal } from '@/components/autoQuote/ConnectorPickerModal';
import { WirePickerModal } from '@/components/autoQuote/WirePickerModal';
import { getWireConnectorMismatchHint } from '@/components/autoQuote/wirePickerFilters';
import { AutoQuotePriceCard } from '@/components/autoQuote/AutoQuotePriceCard';
import { QuoteProcessingFields } from '@/components/autoQuote/QuoteProcessingFields';
import { PageHeaderActions } from '@/components/layout/PageHeaderActions';
import type { CatalogWire } from '@/types/catalog';
import type { Connector, OvermoldSpec } from '@/types/harness';

interface AutoQuoteConfigFormProps {
  form: AutoQuoteFormState;
  effectiveForm: AutoQuoteFormState;
  selection: ReturnType<typeof deriveAutoQuoteSelection>;
  connA?: Connector;
  connB?: Connector;
  selectedWire?: CatalogWire;
  supportedOvermolds: OvermoldSpec[];
  onUpdate: <K extends keyof AutoQuoteFormState>(field: K, value: AutoQuoteFormState[K]) => void;
  onEndpointBChange: (type: AutoQuoteEndpointBType) => void;
  onOpenPicker: (type: 'connA' | 'connB' | 'wire') => void;
}

function formatConnectorCardSummary(conn: Connector): string {
  return [
    conn.model || conn.id,
    conn.series,
    `${conn.pinCount}P`,
    conn.shielded === undefined ? '屏蔽未维护' : conn.shielded ? '屏蔽' : '非屏蔽',
    conn.type === 'male' ? '公头' : conn.type === 'female' ? '母头' : '插座',
  ].filter(Boolean).join(' · ');
}

function AutoQuoteConfigForm({
  form,
  effectiveForm,
  selection,
  connA,
  connB,
  selectedWire,
  supportedOvermolds,
  onUpdate,
  onEndpointBChange,
  onOpenPicker,
}: AutoQuoteConfigFormProps) {
  const [lengthDraft, setLengthDraft] = useState<string | null>(null);
  const lengthInputValue = lengthDraft ?? String(form.lengthMm);
  const wireMismatchHint = getWireConnectorMismatchHint(selectedWire, {
    connectorA: connA,
    connectorB: effectiveForm.endpointBType === 'connector' ? connB : undefined,
  });
  const canCopyConnAToB = Boolean(
    connA
    && connA.id !== effectiveForm.connectorBId
    && selection.connectorsB.some((item) => item.id === connA.id),
  );
  const connASummary = connA ? formatConnectorCardSummary(connA) : '';
  const connBSummary = connB ? formatConnectorCardSummary(connB) : '';
  const wireSummary = selectedWire
    ? selectedWire.spec.kind === 'jacketed'
      ? `${selectedWire.spec.coreCount}芯 · ${selectedWire.spec.awg ? `${selectedWire.spec.awg}AWG` : `${selectedWire.spec.conductorAreaMm2}mm²`} · ${selectedWire.spec.shielded ? '屏蔽' : '非屏蔽'} · OD${selectedWire.spec.outerDiameterMm ?? '-'}mm`
      : `电子线 ${selectedWire.spec.awg}AWG`
    : '';

  return (
    <>
      {/* A 端连接器 */}
      <div className="space-y-1.5">
        <div className="flex items-center justify-between">
          <span className="font-semibold text-slate-800 flex items-center gap-1.5">
            <span className="flex h-4 w-4 items-center justify-center rounded bg-blue-100 text-[10px] font-bold text-blue-700">A</span>
            A 端连接器料号
          </span>
          <span className="text-[11px] text-slate-400">仅限 M8/M12</span>
        </div>

        {connA ? (
          <div className="flex items-center justify-between rounded-lg border border-slate-200 bg-slate-50/80 p-2.5">
            <div className="flex items-center gap-2.5 min-w-0">
              {connA.image ? (
                <img
                  src={connA.image}
                  alt={connA.name}
                  className="h-9 w-9 shrink-0 rounded border border-slate-200 bg-white object-contain p-0.5"
                />
              ) : (
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded bg-blue-100 font-bold text-blue-700">
                  A
                </div>
              )}
              <div className="min-w-0">
                <p title={connA.name} className="font-semibold text-slate-800 truncate">{connA.name}</p>
                <p title={connASummary} className="text-[11px] text-slate-500 truncate">
                  {connASummary}
                </p>
              </div>
            </div>
            <button
              type="button"
              onClick={() => onOpenPicker('connA')}
              className="shrink-0 cursor-pointer rounded-md bg-white border border-slate-200 px-2 py-1 text-xs font-medium text-blue-600 hover:bg-blue-50"
            >
              更换
            </button>
          </div>
        ) : (
          <button
            type="button"
            onClick={() => onOpenPicker('connA')}
            className="flex w-full cursor-pointer items-center justify-center gap-1.5 rounded-lg border border-dashed border-slate-300 py-3 text-slate-600 hover:border-blue-400 hover:bg-blue-50/50 hover:text-blue-600"
          >
            <Database className="h-4 w-4" />
            <span>点击选择 A 端连接器物料</span>
          </button>
        )}
      </div>

      {/* B 端形式与物料 */}
      <div className="space-y-2 border-t border-slate-100 pt-3">
        <div className="flex items-center justify-between">
          <span className="font-semibold text-slate-800 flex items-center gap-1.5">
            <span className="flex h-4 w-4 items-center justify-center rounded bg-purple-100 text-[10px] font-bold text-purple-700">B</span>
            B 端形式
          </span>
        </div>

        {/* B 端形式三选一单选 */}
        <div className="grid grid-cols-3 gap-2">
          {[
            { key: 'connector' as const, label: '连接器', note: '双端连接' },
            { key: 'cut' as const, label: '切断', note: '平齐无加工' },
            { key: 'strip-tin' as const, label: '剥皮沾锡', note: '尾端沾锡，不成型' },
          ].map((item) => {
            const active = form.endpointBType === item.key;
            return (
              <button
                type="button"
                key={item.key}
                onClick={() => onEndpointBChange(item.key)}
                className={`relative flex flex-col items-center justify-center rounded-lg border p-2 text-center transition cursor-pointer ${
                  active
                    ? 'border-blue-600 bg-blue-50/70 text-blue-700 font-semibold'
                    : 'border-slate-200 bg-white text-slate-700 hover:bg-slate-50'
                }`}
              >
                <span>{item.label}</span>
                <span className="text-[10px] text-slate-400 font-normal">{item.note}</span>
              </button>
            );
          })}
        </div>

        <p className="text-[11px] text-slate-500">
          连接器针数、线材芯数及屏蔽属性可独立选择，请按实际物料配置。
        </p>
        {/* 当 B 端为连接器时显示连接器选择 */}
        {form.endpointBType === 'connector' && (
          <div className="mt-2 space-y-1.5">
            {connB ? (
              <div className="flex items-center justify-between gap-2 rounded-lg border border-slate-200 bg-slate-50/80 p-2.5">
                <div className="flex items-center gap-2.5 min-w-0">
                  {connB.image ? (
                    <img
                      src={connB.image}
                      alt={connB.name}
                      className="h-9 w-9 shrink-0 rounded border border-slate-200 bg-white object-contain p-0.5"
                    />
                  ) : (
                    <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded bg-purple-100 font-bold text-purple-700">
                      B
                    </div>
                  )}
                  <div className="min-w-0">
                    <p title={connB.name} className="font-semibold text-slate-800 truncate">{connB.name}</p>
                    <p title={connBSummary} className="text-[11px] text-slate-500 truncate">
                      {connBSummary}
                    </p>
                  </div>
                </div>
                <div className="flex shrink-0 items-center gap-1.5">
                  {canCopyConnAToB && connA && (
                    <button
                      type="button"
                      onClick={() => onUpdate('connectorBId', connA.id)}
                      className="cursor-pointer rounded-md bg-white border border-slate-200 px-2 py-1 text-xs font-medium text-slate-700 hover:border-blue-300 hover:bg-blue-50 hover:text-blue-600"
                    >
                      同 A 端
                    </button>
                  )}
                  <button
                    type="button"
                    onClick={() => onOpenPicker('connB')}
                    className="cursor-pointer rounded-md bg-white border border-slate-200 px-2 py-1 text-xs font-medium text-blue-600 hover:bg-blue-50"
                  >
                    更换
                  </button>
                </div>
              </div>
            ) : (
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => onOpenPicker('connB')}
                  className="flex flex-1 cursor-pointer items-center justify-center gap-1.5 rounded-lg border border-dashed border-slate-300 py-3 text-slate-600 hover:border-blue-400 hover:bg-blue-50/50 hover:text-blue-600"
                >
                  <Database className="h-4 w-4" />
                  <span>点击选择 B 端连接器物料</span>
                </button>
                {canCopyConnAToB && connA && (
                  <button
                    type="button"
                    onClick={() => onUpdate('connectorBId', connA.id)}
                    className="shrink-0 cursor-pointer rounded-lg border border-slate-200 bg-white px-3 py-3 text-xs font-medium text-slate-700 hover:border-blue-300 hover:bg-blue-50 hover:text-blue-600"
                  >
                    同 A 端
                  </button>
                )}
              </div>
            )}
          </div>
        )}

        {form.endpointBType === 'cut' && (
          <div className="rounded-lg bg-slate-50 p-2.5 text-[11px] text-slate-500 flex items-center gap-2 border border-slate-200/60">
            <Scissors className="h-4 w-4 text-slate-400 shrink-0" />
            <span>切断端按单端加工计费，不对切断端产生额外焊接或成型费用。</span>
          </div>
        )}

        {form.endpointBType === 'strip-tin' && (
          <div className="rounded-lg bg-slate-50 p-2.5 text-[11px] text-slate-500 flex items-center gap-2 border border-slate-200/60">
            <Info className="h-4 w-4 text-slate-400 shrink-0" />
            <span>A 端接连接器，B 端剥皮沾锡；成型仅按已选模具计费，屏蔽线两端均计处理编织和热缩编织费用。</span>
          </div>
        )}
      </div>

      {/* 线材选择与规格 */}
      <div className="space-y-1.5 border-t border-slate-100 pt-3">
        <div className="flex items-center justify-between">
          <span className="font-semibold text-slate-800 flex items-center gap-1.5">
            <Cable className="h-4 w-4 text-blue-600" />
            线材物料
          </span>
        </div>

        {connA && selection.wires.length === 0 && (
          <p className="text-amber-700">暂无可用护套线，请补充物料目录</p>
        )}
        {selectedWire ? (
          <div className="flex items-center justify-between rounded-lg border border-slate-200 bg-slate-50/80 p-2.5">
            <div className="flex items-center gap-2.5 min-w-0">
              {selectedWire.image ? (
                <div className="flex h-9 w-12 shrink-0 items-center justify-center overflow-hidden rounded-md border border-slate-200 bg-slate-100/90 p-1">
                  <img
                    src={selectedWire.image}
                    alt={selectedWire.name}
                    className="h-full w-full object-contain scale-125"
                  />
                </div>
              ) : (
                <div className="flex h-9 w-12 shrink-0 items-center justify-center rounded-md bg-slate-200 text-slate-700">
                  <Cable className="h-5 w-5" />
                </div>
              )}
              <div className="min-w-0">
                <p title={selectedWire.name} className="font-semibold text-slate-800 truncate">{selectedWire.name}</p>
                <p title={wireSummary} className="text-[11px] text-slate-500 truncate">
                  {wireSummary}
                </p>
              </div>
            </div>
            <button
              type="button"
              onClick={() => onOpenPicker('wire')}
              className="shrink-0 cursor-pointer rounded-md bg-white border border-slate-200 px-2 py-1 text-xs font-medium text-blue-600 hover:bg-blue-50"
            >
              更换
            </button>
          </div>
        ) : (
          <button
            type="button"
            onClick={() => onOpenPicker('wire')}
            className="flex w-full cursor-pointer items-center justify-center gap-1.5 rounded-lg border border-dashed border-slate-300 py-3 text-slate-600 hover:border-blue-400 hover:bg-blue-50/50 hover:text-blue-600"
          >
            <Cable className="h-4 w-4" />
            <span>点击选择线材物料</span>
          </button>
        )}
        {wireMismatchHint && (
          <div className="rounded-lg bg-amber-50/80 px-2.5 py-2 text-[11px] text-amber-800 flex items-center justify-between gap-2 border border-amber-200/70">
            <div className="flex items-start gap-1.5 min-w-0">
              <Info className="h-3.5 w-3.5 text-amber-600 shrink-0 mt-0.5" />
              <span>{wireMismatchHint}</span>
            </div>
            <button
              type="button"
              onClick={() => onOpenPicker('wire')}
              className="shrink-0 cursor-pointer rounded bg-white border border-amber-200 px-2 py-0.5 text-[11px] font-medium text-amber-800 hover:bg-amber-100/70"
            >
              立即更换
            </button>
          </div>
        )}
      </div>

      {/* 模具配置：外模与内模 */}
      <div className="space-y-3 border-t border-slate-100 pt-3">
        <div className="flex items-center justify-between">
          <span className="font-semibold text-slate-800 flex items-center gap-1.5">
            <Layers className="h-4 w-4 text-indigo-600" />
            成型模具配置
          </span>
        </div>

        {/* 外模规格：材质随规格名称展示 */}
        <div className="space-y-1.5">
          <div className="space-y-2 rounded-lg bg-slate-50 p-2.5 border border-slate-200">
            <label className="block">
              <span className="text-[11px] text-slate-500 font-medium">外模规格（可选）</span>
              <select
                value={effectiveForm.outerMoldSpecId}
                onChange={(e) => onUpdate('outerMoldSpecId', e.target.value)}
                className="mt-1 w-full rounded border border-slate-300 bg-white p-1.5 text-xs focus:border-blue-500 outline-none"
              >
                <option value="">无外模</option>
                {supportedOvermolds.map((mold) => (
                  <option key={mold.id} value={mold.id}>
                    {mold.name} ({mold.outerForm === 'straight' ? '直头' : '弯头'})
                  </option>
                ))}
              </select>
            </label>

            <p className="text-xs text-slate-600">
              {!effectiveForm.outerMoldSpecId ? '未配置外模，不计模具材料费和成型费' : form.endpointBType === 'connector' ? 'A/B 双端成型（2 个外模）' : 'A 端成型（1 个外模）'}
            </p>
          </div>
        </div>

        {/* 内模单选 */}
        <div className="space-y-1.5">
          <p className="text-xs text-slate-500">外模和附属内模均可不选；选择外模时按连接器端数配置。</p>
          <div className="flex items-center justify-between">
            <span className="text-slate-600 font-medium">内模材质（可选）</span>
            {!effectiveForm.outerMoldSpecId && (
              <span className="text-[11px] text-slate-400">需先选择外模</span>
            )}
          </div>
          <div className="grid grid-cols-2 gap-2">
            {[
              { key: 'none' as const, label: '无内模' },
              { key: 'pe' as const, label: 'PE 内模' },
            ].map((item) => {
              const active = form.innerMoldType === item.key;
              const disabled = item.key === 'pe' && !effectiveForm.outerMoldSpecId;
              return (
                <button
                  type="button"
                  key={item.key}
                  onClick={() => onUpdate('innerMoldType', item.key as AutoQuoteInnerMoldType)}
                  disabled={disabled}
                  title={disabled ? '请先选择外模规格后再配置 PE 内模' : undefined}
                  className={`rounded-lg border p-2 text-center transition ${
                    disabled
                      ? 'cursor-not-allowed border-slate-200 bg-slate-100 text-slate-400'
                      : active
                        ? 'cursor-pointer border-blue-600 bg-blue-50/70 text-blue-700 font-semibold'
                        : 'cursor-pointer border-slate-200 bg-white text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  {item.label}
                </button>
              );
            })}
          </div>
        </div>
      </div>

      {/* 线长配置 */}
      <div className="space-y-3 border-t border-slate-100 pt-3">
        <div>
          <label className="block">
            <div className="flex items-center justify-between mb-1">
              <span className="font-semibold text-slate-700 flex items-center gap-1">
                <Ruler className="h-3.5 w-3.5 text-blue-600" />
                报价线长 (mm)
              </span>
            </div>
            <input
              type="number"
              min={1}
              max={100000}
              step={100}
              value={lengthInputValue}
              onChange={(e) => {
                const raw = e.target.value;
                if (raw === '') {
                  setLengthDraft('');
                  return;
                }
                if (!/^\d+$/.test(raw)) return;
                const val = Number(raw);
                if (val === 0) {
                  setLengthDraft(raw);
                  return;
                }
                if (Number.isSafeInteger(val) && val > 0 && val <= 100000) {
                  setLengthDraft(raw);
                  onUpdate('lengthMm', val);
                }
              }}
              onBlur={() => setLengthDraft(null)}
              className="w-full rounded-lg border border-slate-300 p-2 text-xs font-semibold focus:border-blue-500 outline-none"
            />
            {form.lengthMm > 5000 && (
              <span className="text-[10px] text-blue-600 mt-1 block">
                超过 5000mm 需转人工核价
              </span>
            )}
          </label>
        </div>

        {/* 快捷线长选择 */}
        <div className="flex flex-wrap items-center gap-1.5 text-[11px] text-slate-500">
          <span>快捷线长:</span>
          {[500, 1000, 2000, 3000, 5000].map((lengthMm) => (
            <button
              key={lengthMm}
              type="button"
              onClick={() => {
                setLengthDraft(null);
                onUpdate('lengthMm', lengthMm);
              }}
              className={`rounded px-1.5 py-0.5 border cursor-pointer ${
                form.lengthMm === lengthMm
                  ? 'bg-blue-600 text-white border-blue-600'
                  : 'bg-white border-slate-200 hover:bg-slate-50'
              }`}
            >
              {lengthMm} mm
            </button>
          ))}
        </div>
      </div>
    </>
  );
}

export function AutoQuotePage() {
  const catalog = useCatalogStore((state) => state.snapshot);
  const catalogStatus = useCatalogStore((state) => state.status);
  const catalogError = useCatalogStore((state) => state.error);
  const initializeCatalog = useCatalogStore((state) => state.initialize);

  const userId = useUserStore((state) => state.currentUser?.id);
  const role = useUserStore((state) => state.currentUser?.role);
  const canViewDetails = canViewPricing(role);

  const [form, setForm] = useState<AutoQuoteFormState>(
    loadAutoQuoteDraft(userId) ?? DEFAULT_AUTO_QUOTE_FORM,
  );
  const [pickerModal, setPickerModal] = useState<'connA' | 'connB' | 'wire' | null>(null);
  const [resetNonce, setResetNonce] = useState(0);

  // 初始化目录与价格
  useEffect(() => {
    if (catalogStatus === 'idle') {
      void initializeCatalog().catch(() => undefined);
    }
  }, [catalogStatus, initializeCatalog]);

  const selection = useMemo(() => deriveAutoQuoteSelection(form, catalog), [form, catalog]);
  const effectiveForm = selection.form;

  const built = useMemo(() => buildAutoQuoteConfig(effectiveForm, catalog), [effectiveForm, catalog]);
  const catalogLoading = catalogStatus === 'idle' || catalogStatus === 'loading';
  const quote = useServerQuote(catalogStatus === 'ready' ? built.config : null);
  const status: AutoQuoteEvaluation['status'] = catalogLoading ? 'catalog-loading'
    : catalogStatus === 'error' ? 'error'
    : !built.config ? 'incomplete'
    : quote.error ? 'error'
    : quote.loading ? 'loading'
    : quote.result?.status ?? 'waiting';
  const evaluation: AutoQuoteEvaluation = {
    ...built, config: built.config ?? undefined,
    status,
    issues: status === 'error' ? [catalogStatus === 'error' ? catalogError || '物料目录加载失败，请重试。' : quote.error!]
      : status === 'incomplete' ? built.issues
      : quote.result && quote.result.status !== 'ready' ? quote.result.issues : [],
    ...(status === 'ready' && quote.result?.status === 'ready' ? { price: quote.result.price, calculatedAt: quote.result.calculatedAt, settingsVersion: quote.result.settingsVersion, previousUnitPrice: quote.previousUnitPrice } : {}),
  };
  const retry = catalogStatus === 'error'
    ? () => { void initializeCatalog().catch(() => undefined); }
    : quote.retry;
  const statusLabels: Record<AutoQuoteEvaluation['status'], string> = {
    'catalog-loading': '正在加载物料目录', loading: '正在核算报价',
    error: catalogStatus === 'error' ? '物料目录加载失败' : '报价失败',
    incomplete: '请完善选配输入', ready: '报价已更新', waiting: '等待报价',
    manual: '需人工核价', blocked: '报价受阻',
  };

  const connA = useMemo(
    () => catalog?.connectors.find((c) => c.id === effectiveForm.connectorAId),
    [catalog, effectiveForm.connectorAId],
  );
  const connB = useMemo(
    () => catalog?.connectors.find((c) => c.id === effectiveForm.connectorBId),
    [catalog, effectiveForm.connectorBId],
  );
  const activeConnB = effectiveForm.endpointBType === 'connector' ? connB : undefined;
  const selectedWire = useMemo(
    () => catalog?.wires.find((w) => w.resourceItemId === effectiveForm.wireResourceId),
    [catalog, effectiveForm.wireResourceId],
  );
  const supportedOvermolds = useMemo(
    () => catalog?.overmolds.filter(isSupportedOvermold) || [],
    [catalog],
  );

  const commitForm = (nextForm: AutoQuoteFormState) => {
    setForm(nextForm);
    saveAutoQuoteDraft(userId, nextForm);
  };

  const handleUpdate = <K extends keyof AutoQuoteFormState>(field: K, value: AutoQuoteFormState[K]) => {
    const nextForm = { ...effectiveForm, [field]: value };
    if (field === 'outerMoldSpecId' && !value) nextForm.innerMoldType = 'none';
    if (['connectorAId', 'connectorBId', 'wireResourceId', 'endpointBType'].includes(field)) {
      nextForm.weldingPoints = undefined;
      nextForm.strippingPoints = undefined;
      nextForm.crimpingPoints = undefined;
    }
    commitForm(deriveAutoQuoteSelection(nextForm, catalog).form);
  };

  const handleEndpointBChange = (type: AutoQuoteEndpointBType) => {
    handleUpdate('endpointBType', type);
  };

  const defaultForm = useMemo(() => deriveAutoQuoteSelection(DEFAULT_AUTO_QUOTE_FORM, catalog).form, [catalog]);
  const isFormModified = (
    effectiveForm.connectorAId !== defaultForm.connectorAId
    || effectiveForm.endpointBType !== defaultForm.endpointBType
    || (effectiveForm.endpointBType === 'connector' && effectiveForm.connectorBId !== defaultForm.connectorBId)
    || effectiveForm.outerMoldSpecId !== defaultForm.outerMoldSpecId
    || effectiveForm.innerMoldType !== defaultForm.innerMoldType
    || effectiveForm.wireResourceId !== defaultForm.wireResourceId
    || effectiveForm.lengthMm !== defaultForm.lengthMm
    || effectiveForm.quantity !== defaultForm.quantity
    || effectiveForm.weldingPoints !== undefined
    || effectiveForm.strippingPoints !== undefined
    || (effectiveForm.crimpingPoints !== undefined && effectiveForm.crimpingPoints > 0)
  );

  const handleReset = () => {
    clearAutoQuoteDraft(userId);
    setForm(DEFAULT_AUTO_QUOTE_FORM);
    setResetNonce((n) => n + 1);
  };

  const configFormHeader = (
    <div className="border-b border-slate-200 px-4 py-3 bg-slate-50/70 shrink-0 flex items-center justify-between gap-2">
      <h2 className="text-xs font-bold text-slate-800 tracking-wide">
        选配参数与端部工艺
      </h2>
      {isFormModified && (
        <button
          type="button"
          onClick={handleReset}
          className="inline-flex cursor-pointer items-center gap-1 rounded px-1.5 py-0.5 text-[11px] font-medium text-slate-500 transition hover:bg-slate-200/70 hover:text-slate-800"
        >
          <RotateCcw className="h-3 w-3" />
          <span>重置配置</span>
        </button>
      )}
    </div>
  );

  const endpointSummary = effectiveForm.endpointBType === 'connector'
    ? '双头连接器'
    : effectiveForm.endpointBType === 'cut'
      ? '单头切断'
      : '单头剥皮沾锡';
  const moldSummary = effectiveForm.outerMoldSpecId
    ? effectiveForm.innerMoldType === 'pe'
      ? '含外模/PE内模'
      : '含外模'
    : null;
  const configSummary = [endpointSummary, moldSummary, `${effectiveForm.lengthMm}mm`].filter(Boolean).join(' · ');

  return (
    <div className="flex h-full flex-col bg-slate-100 overflow-hidden">
      <PageHeaderActions>
        <div className="flex items-center gap-1.5 text-xs text-slate-500">
          <span className={`flex h-2 w-2 rounded-full ${status === 'ready' ? 'bg-emerald-500' : status === 'error' ? 'bg-red-500' : 'bg-slate-400'}`} />
          <span role="status">{statusLabels[status]}</span>
        </div>
      </PageHeaderActions>

      {/* 主工作区 */}
      {canViewDetails ? (
        /* 工程师 / 管理员：桌面端双列，小屏单列 */
        <div data-testid="auto-quote-dual-column" className="flex-1 min-h-0 flex flex-col lg:flex-row overflow-y-auto lg:overflow-hidden p-3 sm:p-4 gap-3 sm:gap-4">
          {/* 左侧：业务配置表单 */}
          <div className="lg:w-[480px] xl:w-[500px] shrink-0 flex flex-col bg-white rounded-xl border border-slate-200 shadow-xs lg:overflow-hidden">
            {configFormHeader}

            <div className="flex-1 lg:overflow-y-auto p-4 space-y-4 text-xs">
              <AutoQuoteConfigForm
                key={resetNonce}
                form={form}
                effectiveForm={effectiveForm}
                selection={selection}
                connA={connA}
                connB={connB}
                selectedWire={selectedWire}
                supportedOvermolds={supportedOvermolds}
                onUpdate={handleUpdate}
                onEndpointBChange={handleEndpointBChange}
                onOpenPicker={setPickerModal}
              />
              <QuoteProcessingFields config={built.config} onChange={counts => commitForm({ ...effectiveForm, ...counts })} />
            </div>
          </div>

          {/* 右侧：成本分析与报价 */}
          <div className="flex-1 min-w-0 flex flex-col bg-white rounded-xl border border-slate-200 shadow-xs lg:overflow-hidden">
            <div className="border-b border-slate-200 px-4 py-2.5 bg-slate-50 flex items-center justify-between shrink-0">
              <h2 className="flex items-center gap-1.5 text-xs font-semibold text-slate-800">
                <Calculator className="h-4 w-4 text-blue-600" />
                实时报价
              </h2>

              <div className="text-[11px] text-slate-500 hidden sm:flex items-center gap-1">
                <span>当前配置:</span>
                <span className="font-semibold text-slate-700">{configSummary}</span>
              </div>
            </div>

            {/* 内容区 */}
            <div className="flex-1 min-h-0 lg:overflow-y-auto p-4 sm:p-5">
              <div className="max-w-2xl mx-auto">
                <AutoQuotePriceCard
                  evaluation={evaluation}
                  catalog={catalog}
                  loading={status === 'loading'}
                  exportScope="unit"
                  exportInHeader
                  onRetry={retry}
                />
              </div>
            </div>
          </div>
        </div>
      ) : (
        /* 业务员：单列选配表单 + 底部常驻完整报价操作栏（避免重复展示价格） */
        <div data-testid="auto-quote-single-column" className="flex-1 min-h-0 flex flex-col overflow-hidden">
          {/* 统一滚动区域 */}
          <div className="flex-1 overflow-y-auto p-3 sm:p-6">
            <div className="max-w-3xl mx-auto">
              {/* 业务选配表单卡片 */}
              <div className="bg-white rounded-xl border border-slate-200 shadow-xs overflow-hidden">
                {configFormHeader}
                <div className="p-4 sm:p-5 space-y-4 text-xs">
                  <AutoQuoteConfigForm
                    key={resetNonce}
                    form={form}
                    effectiveForm={effectiveForm}
                    selection={selection}
                    connA={connA}
                    connB={connB}
                    selectedWire={selectedWire}
                    supportedOvermolds={supportedOvermolds}
                    onUpdate={handleUpdate}
                    onEndpointBChange={handleEndpointBChange}
                    onOpenPicker={setPickerModal}
                  />
                  <QuoteProcessingFields config={built.config} onChange={counts => commitForm({ ...effectiveForm, ...counts })} />
                </div>
              </div>
            </div>
          </div>

          {/* 底部常驻实时报价栏：汇总单价、核价时间、重新核价与导出 */}
          <div data-testid="auto-quote-sticky-bar" className="shrink-0 border-t border-slate-200 bg-white/95 backdrop-blur-xs px-4 py-3 sm:px-6 shadow-[0_-4px_12px_rgba(0,0,0,0.05)] z-20">
            <div className="max-w-3xl mx-auto">
              <AutoQuotePriceCard
                evaluation={evaluation}
                catalog={catalog}
                loading={status === 'loading'}
                exportScope="unit"
                layout="sticky"
                configSummary={configSummary}
                onRetry={retry}
              />
            </div>
          </div>
        </div>
      )}

      {/* 连接器选择弹窗 */}
      <ConnectorPickerModal
        key={`${pickerModal}-${effectiveForm.connectorAId}`}
        isOpen={pickerModal === 'connA' || pickerModal === 'connB'}
        title={pickerModal === 'connA' ? '选择 A 端连接器' : '选择 B 端连接器'}
        connectors={pickerModal === 'connA' ? catalog?.connectors || [] : selection.connectorsB}
        selectedId={pickerModal === 'connA' ? effectiveForm.connectorAId : effectiveForm.connectorBId}
        referenceConnector={pickerModal === 'connB' ? connA : undefined}
        onSelect={(conn) => {
          if (pickerModal === 'connA') {
            handleUpdate('connectorAId', conn.id);
          } else {
            handleUpdate('connectorBId', conn.id);
          }
        }}
        onClose={() => setPickerModal(null)}
      />

      {/* 线材选择弹窗 */}
      <WirePickerModal
        key={`${effectiveForm.connectorAId}-${effectiveForm.endpointBType === 'connector' ? effectiveForm.connectorBId : effectiveForm.endpointBType}`}
        isOpen={pickerModal === 'wire'}
        wires={selection.wires}
        selectedResourceId={effectiveForm.wireResourceId}
        connectorA={connA}
        connectorB={activeConnB}
        onSelect={(wire) => {
          handleUpdate('wireResourceId', wire.resourceItemId);
        }}
        onClose={() => setPickerModal(null)}
      />
    </div>
  );
}
export default AutoQuotePage;
