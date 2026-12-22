import { useState, type ReactNode } from 'react';
import {
  AI_QUOTE_JOB_STAGE_LABELS, PROJECT_STATUS_LABELS, isActiveProject,
  type ProjectItem, type ProjectMaterial, type ProjectRevision, type QuoteProject,
} from '@/lib/aiQuote';
import { projectButton, projectInput } from './ProjectBatchPanel';

const tabs = ['整套总览', '整套汇总 BOM', '逐图明细与修订', '全项目疑点与反方挑刺'] as const;
const stages: Record<string, string> = { ...AI_QUOTE_JOB_STAGE_LABELS, extracting: '逐图提取', draft: '草稿',
  partial_failed: '部分失败' };
const money = (value: string | null | undefined) => value == null ? '待核价' : '¥' + Number(value).toFixed(2);
const retryable = (item: ProjectItem) => item.status === 'failed' || item.status === 'cancelled';

export function ProjectReview({ project, busy, wide, toggleWide, onRetry, onCancel, onRebuild, onStart,
  onDownload, onRevise, onRemove, onViewItemPages, renderItem, runSummary }: {
  runSummary?: ReactNode;
  project: QuoteProject; busy: boolean; wide: boolean; toggleWide: () => void;
  onRetry: (jobId?: string) => void; onCancel: () => void; onRebuild: () => void; onStart: () => void;
  onDownload: () => void; onRevise: (revision: ProjectRevision) => void; onRemove: (id: string) => void;
  onViewItemPages?: (item: ProjectItem) => void;
  renderItem: (item: ProjectItem) => ReactNode;
}) {
  const [tab, setTab] = useState<typeof tabs[number]>(tabs[0]);
  const [itemId, setItemId] = useState('');
  const [issueItem, setIssueItem] = useState('');
  const [severity, setSeverity] = useState('');
  const complete = project.items.filter(item => item.result);
  const active = isActiveProject(project);
  const hasFailed = project.items.some(retryable);
  const requested = complete.find(item => item.id === itemId) ?? complete[0];
  const summary = project.summary;
  const totals = summary?.totals;
  const editable = !active && project.status !== 'draft' && !!summary;
  const disabled = busy || !editable;
  const finishedCount = project.items.filter(item => item.status === 'completed' || retryable(item)).length;

  function open(id: string) { setItemId(id); setTab(tabs[2]); }

  return <div className="min-h-0 flex-1 overflow-y-auto">
    <div className="sticky top-0 z-10 flex flex-wrap items-center gap-2 border-b bg-white p-3">
      <h2 className="mr-auto text-lg font-semibold">{project.name}</h2>
      <button type="button" className={projectButton} onClick={toggleWide}>{wide ? '展开资料栏' : '宽屏复核'}</button>
      <button type="button" className={projectButton} disabled={busy || !project.hasWorkbook} onClick={onDownload}>下载整套 Excel</button>
    </div>
    <div className="space-y-4 p-4">
      {runSummary}
      <div className="flex flex-wrap items-center gap-2 text-sm">
        <span>{PROJECT_STATUS_LABELS[project.status]} · {stages[project.stage] ?? project.stage}</span>
        <progress aria-label="项目总进度" value={finishedCount} max={project.itemCount || 1} />
        <span>{project.completedCount}/{project.itemCount} 图完成</span>
        {active && <button type="button" className={projectButton} disabled={busy} onClick={onCancel}>取消项目</button>}
        {!active && hasFailed && <button type="button" className={projectButton} disabled={busy} onClick={() => onRetry()}>重试全部失败项</button>}
        {!active && !project.hasWorkbook && complete.length > 0 && <button type="button" className={projectButton}
          disabled={busy} onClick={onRebuild}>重试生成 Excel</button>}
        {!active && project.hasWorkbook && project.aggregatedBom.some(row => !row.materialKey.startsWith('v2:')) &&
          <button type="button" className={projectButton} disabled={busy} onClick={onRebuild}>
            旧版物料需重建工作簿并核对分色单价
          </button>}
        {project.status === 'draft' && <button type="button" className={projectButton} disabled={busy || !project.itemCount} onClick={onStart}>启动草稿项目</button>}
      </div>
      {project.error && <p role="alert" className="text-sm text-red-700">{project.error}</p>}
      <div className="flex flex-wrap gap-1 border-b" aria-label="项目复核分区">
        {tabs.map(name => <button type="button" key={name} aria-pressed={tab === name}
          className={'px-3 py-2 text-sm ' + (tab === name ? 'border-b-2 border-blue-600 font-semibold text-blue-700' : '')}
          onClick={() => setTab(name)}>{name}</button>)}
      </div>
      {tab === tabs[0] && <>
        {totals && <div className="grid gap-2 rounded-lg border bg-white p-3 text-sm sm:grid-cols-3">
          {project.quantityMode === 'set' && <p>整套单价 {money(totals.unitPrice)}</p>}
          <p>订单总价 {money(totals.totalWithExtra)}</p>
          {totals.hasHoldItems && <p className="text-amber-800">完整报价已锁定 · 已核参考小计 {money(totals.knownSubtotal)}</p>}
          <p>订单材料费 {money(totals.totalMaterialCost)}</p><p>订单加工费 {money(totals.totalLaborCost)}</p>
          <p>物料置信度 A {summary.evidenceSummary.A} · B {summary.evidenceSummary.B} · C {summary.evidenceSummary.C}</p>
          <p>疑点 {summary.questions.length} · 未处理阻断 {summary.auditFindings.filter(finding => finding.severity === 'blocker' && !finding.resolved).length}</p>
        </div>}
        {!totals && <p className="text-sm text-slate-600">项目报价尚待汇总，可先打开已完成子图。</p>}
        <form key={project.revisionCount} className="flex flex-wrap items-end gap-2 text-sm" onSubmit={event => {
          event.preventDefault();
          const form = new FormData(event.currentTarget);
          onRevise({ expectedRevision: project.revisionCount, quantityMode: form.get('mode') === 'set' ? 'set' : 'independent',
            setQuantity: Number(form.get('quantity')) });
        }}>
          <label>计价方式<select name="mode" className={projectInput} defaultValue={project.quantityMode} disabled={disabled}>
            <option value="set">整套模式</option><option value="independent">各图独立数量</option>
          </select></label>
          <label>订单套数<input name="quantity" className={projectInput} defaultValue={project.setQuantity} type="number"
            min={1} max={1000000} required disabled={disabled} /></label>
          <button className={projectButton} disabled={disabled}>保存项目数量</button>
        </form>
        {editable && <p className="text-xs text-slate-600">数量变更后，请核对批量阶梯价。</p>}
        <div className="overflow-x-auto"><table className="w-full border bg-white text-left text-sm">
          <thead><tr>{['子图', '状态 / 阶段', '耗时', '装机状态', project.quantityMode === 'set' ? '每套根数' : '订单根数',
            '单根材料费', '单根工费', '单根报价', '操作'].map(label => <th key={label} className="p-2">{label}</th>)}</tr></thead>
          <tbody>{project.items.map(item => {
            const itemTotal = summary?.items.find(row => row.jobId === item.id);
            const seconds = item.startedAt ? Math.max(0, Math.round((Date.parse(item.finishedAt ?? project.updatedAt) - Date.parse(item.startedAt)) / 1000)) + ' 秒' : '—';
            return <tr className="border-t" key={item.id}>
              <td className="p-2">{item.result ? <button type="button" className="text-blue-700 underline" onClick={() => open(item.id)}>{item.partNo}</button> : item.partNo}
                <span className="block text-xs text-slate-500">{item.title}</span></td>
              <td className="p-2">{PROJECT_STATUS_LABELS[item.status]} · {stages[item.stage] ?? item.stage}
                {item.error && <span className="block text-xs text-red-700">{item.error}</span>}</td>
              <td className="p-2">{seconds}</td>
              <td className="p-2"><button type="button" className={projectButton} disabled={disabled}
                aria-label={item.partNo + ' 切换装机状态'} onClick={() => onRevise({ expectedRevision: project.revisionCount,
                  itemSettings: [{ jobId: item.id, included: !item.included }] })}>{item.included ? '计入' : '仅参考'}</button></td>
              <td className="p-2"><form key={project.revisionCount} className="flex gap-1" onSubmit={event => {
                event.preventDefault();
                const quantity = Number(new FormData(event.currentTarget).get('quantity'));
                onRevise({ expectedRevision: project.revisionCount, itemSettings: [{ jobId: item.id,
                  [project.quantityMode === 'set' ? 'qtyPerSet' : 'quantity']: quantity }] });
              }}>
                <input name="quantity" aria-label={item.partNo + ' 数量'} className={projectInput + ' max-w-24'} type="number" min={1} max={1000000}
                  required defaultValue={project.quantityMode === 'set' ? item.qtyPerSet : item.quantity} disabled={disabled} />
                <button className={projectButton} disabled={disabled}>保存</button>
              </form></td>
              <td className="p-2">{itemTotal ? money(itemTotal.materialCost) : '—'}</td>
              <td className="p-2">{itemTotal ? money(itemTotal.laborCost) : '—'}</td>
              <td className="p-2">{itemTotal ? money(itemTotal.unitPrice) : '—'}</td>
              <td className="p-2">
                <div className="flex flex-wrap gap-1">
                  {onViewItemPages && !active && item.pageCount > 0 && (
                    <button type="button" className={projectButton} onClick={() => onViewItemPages(item)}>查看原图</button>
                  )}
                  {!active && retryable(item) && <button type="button" className={projectButton} disabled={busy} onClick={() => onRetry(item.id)}>重试此图</button>}
                  {project.status === 'draft' && <button type="button" className={projectButton} disabled={busy} onClick={() => onRemove(item.id)}>移除子图</button>}
                </div>
              </td>
            </tr>;
          })}</tbody>
        </table></div>
      </>}
      {tab === tabs[1] && <MaterialReview key={project.revisionCount} project={project} disabled={disabled} onRevise={onRevise} />}
      {tab === tabs[2] && <>
        <div className="flex flex-wrap gap-1">{complete.map(item => <button type="button" className={projectButton} key={item.id}
          aria-pressed={requested?.id === item.id} onClick={() => setItemId(item.id)}>{item.partNo}</button>)}</div>
        {requested ? renderItem(requested) : <p className="text-sm">暂无已完成子图。</p>}
      </>}
      {tab === tabs[3] && <>
        <div className="flex flex-wrap gap-2 text-sm">
          <label>筛选图号<select className={projectInput} value={issueItem} onChange={event => setIssueItem(event.target.value)}>
            <option value="">所有子图</option>{project.items.map(item => <option key={item.id} value={item.id}>{item.partNo}</option>)}
          </select></label>
          <label>筛选严重度<select className={projectInput} value={severity} onChange={event => setSeverity(event.target.value)}>
            <option value="">全部严重度</option><option value="blocker">阻断</option><option value="warning">警告</option><option value="info">提示</option>
          </select></label>
        </div>
        <ul className="space-y-2 text-sm">
          {[...(summary?.questions ?? []), ...(summary?.auditFindings ?? []).map(finding => ({
            ...finding, question: (finding.resolved ? '已处理 · ' : '') + (finding.origin === 'rule' ? '规则提示 · ' : '反方复核 · ') + finding.issue,
          }))].filter(issue => (!issueItem || issue.jobId === issueItem) && (!severity || (issue.severity ?? 'info') === severity))
            .map((issue, index) => <li key={index} className="rounded border bg-white p-2">
              <span>{issue.partNo ?? '项目'} · {issue.question}</span>
              {issue.jobId && complete.some(item => item.id === issue.jobId) && <button type="button" className="ml-2 text-blue-700 underline"
                onClick={() => { if (issue.jobId) open(issue.jobId); }}>查看子图修订</button>}
            </li>)}
        </ul>
      </>}
    </div>
  </div>;
}

function MaterialReview({ project, disabled, onRevise }: {
  project: QuoteProject; disabled: boolean; onRevise: (revision: ProjectRevision) => void;
}) {
  const [editing, setEditing] = useState(false);
  const [changes, setChanges] = useState<Record<string, Partial<Pick<ProjectMaterial, 'unitPrice' | 'customerSupplied'>>>>({});
  const count = new Set(project.aggregatedBom.filter(row => changes[row.materialKey]).flatMap(row => row.jobIds)).size;
  function change(key: string, patch: typeof changes[string]) {
    setChanges(previous => ({ ...previous, [key]: { ...previous[key], ...patch } }));
  }
  return <form className="space-y-2 text-sm" onSubmit={event => {
    event.preventDefault();
    onRevise({ expectedRevision: project.revisionCount,
      updates: Object.entries(changes).map(([materialKey, value]) => ({ materialKey, ...value })) });
  }}>
    {editing ? <div className="flex flex-wrap items-center gap-2">
      <span>影响 {count} 张子图</span><button className={projectButton} disabled={disabled || !count}>保存并同步重算整套 Excel</button>
      <button type="button" className={projectButton} onClick={() => { setEditing(false); setChanges({}); }}>取消改价</button>
    </div> : <button type="button" className={projectButton} disabled={disabled || !project.aggregatedBom.length || project.aggregatedBom.some(row => !row.materialKey.startsWith('v2:'))}
      onClick={() => setEditing(true)}>同料一键改价</button>}
    <div className="overflow-x-auto"><table className="w-full border bg-white text-left">
      <thead><tr>{['物料', '适用图号', '单套净量 / 下料', '订单总采购量', '含税采购单价', '客供', '来源 / 置信度'].map(label =>
        <th key={label} className="p-2">{label}</th>)}</tr></thead>
      <tbody>{project.aggregatedBom.map(row => {
        const patch = changes[row.materialKey];
        const color = row.colorOrCode && row.colorOrCode !== '未指定' ? row.colorOrCode : '未分配';
        const label = row.spec + ' ' + color + ' ' + row.materialCode;
        const locked = disabled || Number(row.orderQty) === 0;
        const customer = patch?.customerSupplied ?? row.customerSupplied;
        const price = patch && 'unitPrice' in patch ? patch.unitPrice : row.unitPrice;
        return <tr key={row.materialKey} className="border-t">
          <td className="p-2">{row.materialCode} · {row.spec} · <strong>{color}</strong> {row.brand}</td><td className="p-2">{row.partNos.join('、')}</td>
          <td className="p-2">{project.quantityMode === 'set' ? row.setNetQty + ' / ' + row.setCutQty + ' ' + row.unit : '—'}</td>
          <td className="p-2">{row.orderQty} {row.unit}</td>
          <td className="p-2">{editing ? <input className={projectInput} aria-label={label + ' 单价'} type="number" min={0}
            max={1000000} step="any" value={customer ? 0 : price ?? ''} disabled={locked || customer}
            onChange={event => change(row.materialKey, { unitPrice: event.target.value === '' ? null : Number(event.target.value) })} />
            : money(row.unitPrice?.toString())}</td>
          <td className="p-2">{editing ? <input type="checkbox" aria-label={label + ' 客供'} checked={customer} disabled={locked}
            onChange={event => change(row.materialKey, { customerSupplied: event.target.checked,
              ...(!event.target.checked && row.customerSupplied ? { unitPrice: null } : {}) })} /> : customer ? '客供' : '自购'}</td>
          <td className="p-2">{row.sourceChannel} · {row.confidence}</td>
        </tr>;
      })}</tbody>
    </table></div>
  </form>;
}

