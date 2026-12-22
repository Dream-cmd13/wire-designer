import { useEffect, useMemo, useState } from 'react';
import {
  AlertTriangle,
  GitCompareArrows,
  Image as ImageIcon,
  LoaderCircle,
  X,
} from 'lucide-react';
import type { AiBomResult, AiBomRevisionHistory } from '@/lib/aiBom';
import type { AiQuoteResult, AiQuoteRevisionHistory } from '@/lib/aiQuote';
import {
  diffBomResults,
  diffQuoteResults,
  type RevisionDiffResult,
  type RevisionFieldChange,
} from '@/lib/aiRevisionDiff';

interface BaseProps {
  title: string;
  currentRevision: number;
  currentUpdatedAt: string;
  suspended?: boolean;
  onClose: () => void;
  onOpenPages?: () => void;
}

export type RevisionDiffModalProps = BaseProps & (
  | {
      mode: 'bom';
      currentResult: AiBomResult;
      loadRevisions: (signal: AbortSignal) => Promise<AiBomRevisionHistory>;
    }
  | {
      mode: 'quote';
      currentResult: AiQuoteResult;
      loadRevisions: (signal: AbortSignal) => Promise<AiQuoteRevisionHistory>;
    }
);

type VersionEntry = {
  revision: number;
  label: string;
  timestamp: string;
  result: AiBomResult | AiQuoteResult;
};

type LoadState =
  | { status: 'loading' }
  | { status: 'error'; message: string }
  | { status: 'ready'; entries: VersionEntry[] };

const VERDICT_LABELS: Record<string, string> = {
  pass: '复核通过',
  needs_review: '建议人工复核',
  high_risk: '高风险',
};

const ROW_STATUS_META = {
  added: { label: '新增', badge: 'bg-emerald-100 text-emerald-800', row: 'bg-emerald-50/50' },
  removed: { label: '删除', badge: 'bg-red-100 text-red-800', row: 'bg-red-50/50' },
  modified: { label: '修改', badge: 'bg-amber-100 text-amber-900', row: 'bg-amber-50/40' },
  unchanged: { label: '未变', badge: 'bg-slate-100 text-slate-600', row: 'bg-white' },
} as const;

const timeFormatter = new Intl.DateTimeFormat('zh-CN', {
  month: '2-digit',
  day: '2-digit',
  hour: '2-digit',
  minute: '2-digit',
  hour12: false,
});

function formatTime(iso: string) {
  const parsed = Date.parse(iso);
  return Number.isFinite(parsed) ? timeFormatter.format(parsed) : iso;
}

function versionLabel(revision: number, currentRevision: number) {
  if (revision === 0 && currentRevision === 0) return 'v0（AI 初版 / 当前）';
  if (revision === 0) return 'v0（AI 初版）';
  if (revision === currentRevision) return `v${revision}（当前版）`;
  return `v${revision}（人工修订）`;
}

function ChangePills({ changes }: { changes: RevisionFieldChange[] }) {
  return (
    <div className="flex flex-wrap gap-1.5">
      {changes.map(change => (
        <span
          key={change.field}
          className="inline-flex flex-wrap items-center gap-1 rounded bg-white px-2 py-0.5 text-[11px] ring-1 ring-inset ring-slate-200"
        >
          <span className="font-medium text-slate-600">{change.label}:</span>
          <span className="text-red-700 line-through">{change.before}</span>
          <span className="text-slate-400">→</span>
          <span className="font-semibold text-emerald-800">{change.after}</span>
        </span>
      ))}
    </div>
  );
}

function BomDiagnostics({ result, fromInitial = false }: { result: AiBomResult; fromInitial?: boolean }) {
  const applied = result.appliedPatches ?? [];
  const rejected = result.rejectedPatches ?? [];
  return (
    <div className="space-y-2 rounded-xl border border-slate-200 bg-slate-50/80 p-3.5 text-xs text-slate-700">
      <div className="flex flex-wrap items-center gap-x-4 gap-y-1">
        <span className="font-semibold text-slate-900">
          {fromInitial ? 'AI 过程排查线索（AI 初版 v0）' : 'AI 过程排查线索'}
        </span>
        <span>模型：{result.modelLabel}</span>
        <span>推理强度：{result.reasoningEffort}</span>
        <span>反方复核：{result.criticModelLabel || '未调用'}</span>
        <span>
          结论：
          <strong className="text-slate-900">
            {VERDICT_LABELS[result.audit.overallVerdict] ?? result.audit.overallVerdict}
          </strong>
        </span>
      </div>
      {result.audit.summary && <p className="leading-5 text-slate-600">反方摘要：{result.audit.summary}</p>}
      <details className="rounded-lg border border-slate-200 bg-white px-3 py-2">
        <summary className="cursor-pointer font-medium text-slate-800">
          规则自动修正补丁：{applied.length} 条 · 未采纳建议：{rejected.length} 条
        </summary>
        {applied.length === 0 && rejected.length === 0 ? (
          <p className="mt-2 text-slate-500">本次结果无自动修正或被拒建议记录。</p>
        ) : (
          <div className="mt-2 space-y-1.5">
            {applied.map(patch => (
              <div key={patch.evidenceId} className="rounded bg-emerald-50/70 px-2.5 py-1.5 text-emerald-950">
                <span className="font-medium">已修正 · 第 {patch.targetIndex + 1} 行（{patch.location}）：</span>
                净量 {patch.before.netQty} → {patch.after.netQty}，含余量 {patch.before.cutQty} → {patch.after.cutQty}
                {patch.reason ? `（${patch.reason}）` : ''}
              </div>
            ))}
            {rejected.map((item, idx) => (
              <div key={idx} className="rounded bg-amber-50/70 px-2.5 py-1.5 text-amber-950">
                <span className="font-medium">
                  未采纳 · {item.targetIndex == null ? '图纸级' : `第 ${item.targetIndex + 1} 行`}：
                </span>
                {item.reason}
              </div>
            ))}
          </div>
        )}
      </details>
    </div>
  );
}

function QuoteDiagnostics({ result }: { result: AiQuoteResult }) {
  const summary = result.evidenceSummary;
  const audit = summary?.audit;
  return (
    <div className="space-y-2 rounded-xl border border-slate-200 bg-slate-50/80 p-3.5 text-xs text-slate-700">
      <div className="flex flex-wrap items-center gap-x-4 gap-y-1">
        <span className="font-semibold text-slate-900">AI 过程排查线索</span>
        <span>模型：{result.model}</span>
        {result.reasoningEffort && <span>推理强度：{result.reasoningEffort}</span>}
        <span>反方复核：{summary?.criticModelLabel || '未调用'}</span>
        {audit?.overallVerdict && (
          <span>
            结论：
            <strong className="text-slate-900">
              {VERDICT_LABELS[audit.overallVerdict] ?? audit.overallVerdict}
            </strong>
          </span>
        )}
        {summary && (
          <span>
            C 级成本占比：{(summary.cGradeCostRatio * 100).toFixed(1)}% · 待核价 {summary.pendingMaterialCount} 项
          </span>
        )}
      </div>
      {audit?.summary && <p className="leading-5 text-slate-600">反方摘要：{audit.summary}</p>}
    </div>
  );
}

export function RevisionDiffModal(props: RevisionDiffModalProps) {
  const {
    mode,
    title,
    currentRevision,
    currentUpdatedAt,
    currentResult,
    loadRevisions,
    suspended = false,
    onClose,
    onOpenPages,
  } = props;
  const [loadState, setLoadState] = useState<LoadState>({ status: 'loading' });
  const [selectedBase, setSelectedBase] = useState<number | null>(null);
  const [selectedTarget, setSelectedTarget] = useState<number | null>(null);
  const [changedOnly, setChangedOnly] = useState(true);

  useEffect(() => {
    if (suspended) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        event.stopPropagation();
        onClose();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [onClose, suspended]);

  useEffect(() => {
    const controller = new AbortController();
    loadRevisions(controller.signal)
      .then(history => {
        if (controller.signal.aborted) return;
        const map = new Map<number, VersionEntry>();
        for (const entry of history.revisions) {
          map.set(entry.revision, {
            revision: entry.revision,
            label: versionLabel(entry.revision, currentRevision),
            timestamp: entry.revisedAt,
            result: entry.result,
          });
        }
        map.set(currentRevision, {
          revision: currentRevision,
          label: versionLabel(currentRevision, currentRevision),
          timestamp: currentUpdatedAt,
          result: currentResult,
        });
        const entries = Array.from(map.values()).sort((a, b) => a.revision - b.revision);
        setLoadState({ status: 'ready', entries });
      })
      .catch(error => {
        if (controller.signal.aborted) return;
        setLoadState({
          status: 'error',
          message: error instanceof Error ? error.message : '加载修订历史失败，请稍后重试。',
        });
      });
    return () => controller.abort();
  }, [currentResult, currentRevision, currentUpdatedAt, loadRevisions]);

  const entries = useMemo(
    () => (loadState.status === 'ready' ? loadState.entries : []),
    [loadState],
  );
  const initialBomEntry = mode === 'bom'
    ? entries.find(e => e.revision === 0) ?? null
    : null;
  const effectiveBaseRev = selectedBase !== null && entries.some(e => e.revision === selectedBase)
    ? selectedBase
    : entries[0]?.revision ?? null;
  const effectiveTargetRev = selectedTarget !== null && entries.some(e => e.revision === selectedTarget)
    ? selectedTarget
    : entries[entries.length - 1]?.revision ?? null;

  const baseEntry = entries.find(e => e.revision === effectiveBaseRev) ?? null;
  const targetEntry = entries.find(e => e.revision === effectiveTargetRev) ?? null;
  const hasMultipleVersions = entries.length >= 2;

  const diff: RevisionDiffResult | null = useMemo(() => {
    if (!baseEntry || !targetEntry || !hasMultipleVersions) return null;
    if (mode === 'bom') {
      return diffBomResults(baseEntry.result as AiBomResult, targetEntry.result as AiBomResult);
    }
    return diffQuoteResults(baseEntry.result as AiQuoteResult, targetEntry.result as AiQuoteResult);
  }, [baseEntry, targetEntry, hasMultipleVersions, mode]);

  const visibleMaterials = diff
    ? (changedOnly ? diff.materials.filter(row => row.status !== 'unchanged') : diff.materials)
    : [];
  const visibleLabor = diff
    ? (changedOnly ? diff.labor.filter(row => row.status !== 'unchanged') : diff.labor)
    : [];

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-slate-900/70 p-3 backdrop-blur-xs sm:p-5"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label={`版本对比与排查：${title}`}
        onClick={event => event.stopPropagation()}
        className="flex h-[90vh] w-full max-w-6xl flex-col overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-2xl"
      >
        <header className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-3.5">
          <div className="flex min-w-0 items-center gap-2">
            <GitCompareArrows className="size-4 shrink-0 text-blue-600" />
            <div className="min-w-0">
              <h3 className="truncate text-sm font-semibold text-slate-900">
                版本对比与排查 · {title}
              </h3>
              <p className="text-xs text-slate-500">
                当前版本 v{currentRevision} · {formatTime(currentUpdatedAt)}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2">
            {onOpenPages && (
              <button
                type="button"
                onClick={onOpenPages}
                className="inline-flex cursor-pointer items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-100"
              >
                <ImageIcon className="size-3.5" />
                查看原图
              </button>
            )}
            <button
              type="button"
              aria-label="关闭版本对比"
              onClick={onClose}
              className="inline-flex size-8 cursor-pointer items-center justify-center rounded-lg border border-slate-200 bg-white text-slate-600 hover:bg-slate-100 hover:text-slate-900"
            >
              <X className="size-4" />
            </button>
          </div>
        </header>

        <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-5">
          {mode === 'bom' ? (
            <BomDiagnostics
              result={(initialBomEntry?.result as AiBomResult | undefined) ?? currentResult}
              fromInitial={Boolean(initialBomEntry && currentRevision > 0)}
            />
          ) : (
            <QuoteDiagnostics result={currentResult} />
          )}

          {loadState.status === 'loading' && (
            <div className="flex items-center justify-center gap-2 rounded-xl border border-slate-200 bg-slate-50 py-12 text-sm text-slate-600">
              <LoaderCircle className="size-5 animate-spin text-blue-600" />
              <span>正在加载历史修订快照…</span>
            </div>
          )}

          {loadState.status === 'error' && (
            <div role="alert" className="rounded-xl border border-red-200 bg-red-50 p-4 text-sm text-red-700">
              {loadState.message}
            </div>
          )}

          {loadState.status === 'ready' && !hasMultipleVersions && (
            <div className="flex items-start gap-2.5 rounded-xl border border-amber-200 bg-amber-50/70 p-4 text-sm text-amber-950">
              <AlertTriangle className="mt-0.5 size-4 shrink-0 text-amber-600" />
              <div className="space-y-1">
                <p className="font-medium">暂无可对比的历史修订快照</p>
                <p className="text-xs leading-5 text-amber-900/90">
                  {currentRevision === 0
                    ? '该任务当前仍为 AI 初版（v0），尚未发生人工修订。'
                    : '该任务为旧版历史记录，当时尚未保存修订前快照；后续修订将自动保留每版对比快照。'}
                </p>
              </div>
            </div>
          )}

          {loadState.status === 'ready' && hasMultipleVersions && diff && baseEntry && targetEntry && (
            <>
              <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-slate-200 bg-white px-4 py-3 text-xs">
                <div className="flex flex-wrap items-center gap-2">
                  <label className="inline-flex items-center gap-1.5 font-medium text-slate-700">
                    基线版本
                    <select
                      aria-label="基线版本"
                      value={baseEntry.revision}
                      onChange={event => setSelectedBase(Number(event.target.value))}
                      className="rounded-md border border-slate-300 bg-white px-2 py-1 text-slate-900"
                    >
                      {entries.map(entry => (
                        <option key={entry.revision} value={entry.revision}>
                          {entry.label} · {formatTime(entry.timestamp)}
                        </option>
                      ))}
                    </select>
                  </label>
                  <span className="text-slate-400">vs</span>
                  <label className="inline-flex items-center gap-1.5 font-medium text-slate-700">
                    目标版本
                    <select
                      aria-label="目标版本"
                      value={targetEntry.revision}
                      onChange={event => setSelectedTarget(Number(event.target.value))}
                      className="rounded-md border border-slate-300 bg-white px-2 py-1 text-slate-900"
                    >
                      {entries.map(entry => (
                        <option key={entry.revision} value={entry.revision}>
                          {entry.label} · {formatTime(entry.timestamp)}
                        </option>
                      ))}
                    </select>
                  </label>
                </div>

                <label className="inline-flex cursor-pointer items-center gap-1.5 font-medium text-slate-700 select-none">
                  <input
                    type="checkbox"
                    checked={changedOnly}
                    onChange={event => setChangedOnly(event.target.checked)}
                    className="size-3.5 cursor-pointer accent-blue-600"
                  />
                  仅看变更项
                </label>
              </div>

              <div className="flex flex-wrap gap-2 text-xs">
                <span className="rounded-full bg-emerald-100 px-2.5 py-1 font-medium text-emerald-800">
                  物料新增 {diff.counts.added}
                </span>
                <span className="rounded-full bg-red-100 px-2.5 py-1 font-medium text-red-800">
                  物料删除 {diff.counts.removed}
                </span>
                <span className="rounded-full bg-amber-100 px-2.5 py-1 font-medium text-amber-900">
                  物料修改 {diff.counts.modified}
                </span>
                <span className="rounded-full bg-slate-100 px-2.5 py-1 font-medium text-slate-700">
                  未变 {diff.counts.unchanged}
                </span>
                {diff.counts.headerChanges > 0 && (
                  <span className="rounded-full bg-blue-100 px-2.5 py-1 font-medium text-blue-800">
                    图面信息变更 {diff.counts.headerChanges}
                  </span>
                )}
                {diff.counts.questionChanges > 0 && (
                  <span className="rounded-full bg-amber-100 px-2.5 py-1 font-medium text-amber-900">
                    疑点变更 {diff.counts.questionChanges}
                  </span>
                )}
                {diff.counts.techChanges > 0 && (
                  <span className="rounded-full bg-sky-100 px-2.5 py-1 font-medium text-sky-800">
                    技术要求变更 {diff.counts.techChanges}
                  </span>
                )}
                {mode === 'quote' && diff.counts.laborChanges > 0 && (
                  <span className="rounded-full bg-violet-100 px-2.5 py-1 font-medium text-violet-800">
                    工序变更 {diff.counts.laborChanges}
                  </span>
                )}
              </div>

              {diff.headerChanges.length > 0 && (
                <section className="space-y-2 rounded-xl border border-slate-200 bg-white p-4">
                  <h4 className="text-xs font-semibold text-slate-900">图面信息变更</h4>
                  <ChangePills changes={diff.headerChanges} />
                </section>
              )}

              <section className="overflow-hidden rounded-xl border border-slate-200 bg-white">
                <div className="border-b border-slate-200 bg-slate-50 px-4 py-2.5 text-xs font-semibold text-slate-900">
                  物料清单对比（展示 {visibleMaterials.length} / {diff.materials.length} 行）
                </div>
                {visibleMaterials.length === 0 ? (
                  <p className="px-4 py-6 text-center text-xs text-slate-500">
                    所选两版之间无物料变更。
                  </p>
                ) : (
                  <div className="overflow-x-auto">
                    <table className="w-full divide-y divide-slate-100 text-left text-xs">
                      <thead className="bg-slate-50/70 text-slate-600">
                        <tr>
                          <th className="w-16 px-3 py-2 font-medium">状态</th>
                          <th className="w-20 px-3 py-2 font-medium">行号</th>
                          <th className="min-w-44 px-3 py-2 font-medium">物料与规格</th>
                          <th className="px-3 py-2 font-medium">字段变更明细</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100">
                        {visibleMaterials.map((row, idx) => {
                          const meta = ROW_STATUS_META[row.status];
                          const indexLabel = row.baseIndex !== null && row.targetIndex !== null
                            ? (row.baseIndex === row.targetIndex
                                ? `#${row.targetIndex + 1}`
                                : `#${row.baseIndex + 1}→#${row.targetIndex + 1}`)
                            : row.targetIndex !== null
                              ? `+ #${row.targetIndex + 1}`
                              : `- #${(row.baseIndex ?? 0) + 1}`;
                          return (
                            <tr key={`${row.status}-${row.baseIndex ?? 'n'}-${row.targetIndex ?? 'n'}-${idx}`} className={meta.row}>
                              <td className="px-3 py-2.5">
                                <span className={`inline-flex rounded px-1.5 py-0.5 text-[11px] font-semibold ${meta.badge}`}>
                                  {meta.label}
                                </span>
                              </td>
                              <td className="px-3 py-2.5 font-mono text-slate-500">{indexLabel}</td>
                              <td className="px-3 py-2.5 font-medium text-slate-900">
                                {row.label}
                                <span className="ml-1.5 font-mono text-[11px] font-normal text-slate-500">
                                  ({row.unit})
                                </span>
                              </td>
                              <td className="px-3 py-2.5">
                                {row.status === 'added' && <span className="text-emerald-800">新增物料行</span>}
                                {row.status === 'removed' && <span className="text-red-700">已删除物料行</span>}
                                {row.status === 'unchanged' && <span className="text-slate-400">无变化</span>}
                                {row.status === 'modified' && <ChangePills changes={row.changes} />}
                              </td>
                            </tr>
                          );
                        })}
                      </tbody>
                    </table>
                  </div>
                )}
              </section>

              {mode === 'quote' && visibleLabor.length > 0 && (
                <section className="overflow-hidden rounded-xl border border-slate-200 bg-white">
                  <div className="border-b border-slate-200 bg-slate-50 px-4 py-2.5 text-xs font-semibold text-slate-900">
                    加工工序对比（展示 {visibleLabor.length} / {diff.labor.length} 项）
                  </div>
                  <div className="overflow-x-auto">
                    <table className="w-full divide-y divide-slate-100 text-left text-xs">
                      <thead className="bg-slate-50/70 text-slate-600">
                        <tr>
                          <th className="w-16 px-3 py-2 font-medium">状态</th>
                          <th className="min-w-40 px-3 py-2 font-medium">工序名称</th>
                          <th className="px-3 py-2 font-medium">变更明细</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100">
                        {visibleLabor.map((row, idx) => {
                          const meta = ROW_STATUS_META[row.status];
                          return (
                            <tr key={`${row.name}-${idx}`} className={meta.row}>
                              <td className="px-3 py-2.5">
                                <span className={`inline-flex rounded px-1.5 py-0.5 text-[11px] font-semibold ${meta.badge}`}>
                                  {meta.label}
                                </span>
                              </td>
                              <td className="px-3 py-2.5 font-medium text-slate-900">{row.name}</td>
                              <td className="px-3 py-2.5">
                                {row.status === 'added' && <span className="text-emerald-800">新增工序</span>}
                                {row.status === 'removed' && <span className="text-red-700">删除工序</span>}
                                {row.status === 'unchanged' && <span className="text-slate-400">无变化</span>}
                                {row.status === 'modified' && <ChangePills changes={row.changes} />}
                              </td>
                            </tr>
                          );
                        })}
                      </tbody>
                    </table>
                  </div>
                </section>
              )}

              {(diff.questions.added.length > 0 || diff.questions.removed.length > 0) && (
                <section className="space-y-2 rounded-xl border border-slate-200 bg-white p-4 text-xs">
                  <h4 className="font-semibold text-slate-900">工程疑点变化</h4>
                  {diff.questions.removed.map((q, idx) => (
                    <div key={`qr-${idx}`} className="rounded bg-red-50 px-2.5 py-1.5 text-red-800">
                      - {q}
                    </div>
                  ))}
                  {diff.questions.added.map((q, idx) => (
                    <div key={`qa-${idx}`} className="rounded bg-emerald-50 px-2.5 py-1.5 text-emerald-800">
                      + {q}
                    </div>
                  ))}
                </section>
              )}

              {(diff.techRequirements.added.length > 0 || diff.techRequirements.removed.length > 0) && (
                <section className="space-y-2 rounded-xl border border-slate-200 bg-white p-4 text-xs">
                  <h4 className="font-semibold text-slate-900">技术要求变化</h4>
                  {diff.techRequirements.removed.map((req, idx) => (
                    <div key={`tr-${idx}`} className="rounded bg-red-50 px-2.5 py-1.5 text-red-800">
                      - {req}
                    </div>
                  ))}
                  {diff.techRequirements.added.map((req, idx) => (
                    <div key={`ta-${idx}`} className="rounded bg-emerald-50 px-2.5 py-1.5 text-emerald-800">
                      + {req}
                    </div>
                  ))}
                </section>
              )}
            </>
          )}
        </div>
      </div>
    </div>
  );
}
