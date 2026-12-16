import { useRef, useState } from 'react';
import {
  AI_QUOTE_MODEL_LABELS, AI_QUOTE_REASONING_EFFORT_LABELS, AI_QUOTE_DEPTH_LABELS, AI_QUOTE_CRITIC_MODEL_LABELS,
  DEFAULT_AI_QUOTE_REASONING_EFFORT, createQuoteProject, uploadQuoteProjectItem, quoteProjectAction, deleteQuoteProject,
  type ProjectOptions, type QuoteProject,
} from '@/lib/aiQuote';

export const projectButton = 'rounded-md border border-slate-300 bg-white px-2.5 py-1.5 text-sm hover:bg-slate-100 disabled:opacity-50';
export const projectInput = 'block w-full rounded-md border border-slate-300 p-1.5 text-sm';
const accept = '.pdf,.png,.jpg,.jpeg';
const directory = { webkitdirectory: '' };
const defaults: ProjectOptions = {
  name: '', quantityMode: 'set', setQuantity: 100, notes: '', mode: 'estimate',
  modelKey: 'gemini', reasoningEffort: DEFAULT_AI_QUOTE_REASONING_EFFORT, analysisDepth: 'deep', criticModelKey: 'same',
};

interface Group {
  id: string;
  files: File[];
  partNo: string;
  title: string;
  notes: string;
  qtyPerSet: number;
  quantity: number;
  included: boolean;
}

export function ProjectBatchPanel({ userId, onStarted }: { userId: string; onStarted: (project: QuoteProject) => void }) {
  const [options, setOptions] = useState(defaults);
  const [groups, setGroups] = useState<Group[]>([]);
  const [error, setError] = useState('');
  const [progress, setProgress] = useState('');
  const [draft, setDraft] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const nextId = useRef(0);
  const request = useRef(false);
  const locked = busy || draft !== null;

  function option<Key extends keyof ProjectOptions>(key: Key, value: ProjectOptions[Key]) {
    setOptions(previous => ({ ...previous, [key]: value }));
  }

  function add(files: File[], folder = false) {
    if (locked || !files.length) return;
    const supported = folder ? files.filter(file => /\.(pdf|png|jpe?g)$/i.test(file.name)) : files;
    if (!supported.length || supported.some(file => !file.size || !/\.(pdf|png|jpe?g)$/i.test(file.name))) {
      setError('请选择非空的 PDF、JPG 或 PNG 图纸。');
      return;
    }
    if (groups.length + supported.length > 30) {
      setError('每个项目最多导入 30 张子图。');
      return;
    }
    if (supported.some(file => file.size > 20 * 1024 * 1024)) {
      setError('每个子图的文件总大小不能超过 20 MB。');
      return;
    }
    setError('');
    if (folder && !options.name) option('name', supported[0].webkitRelativePath.split('/').slice(0, -1)[0] || '');
    setGroups([...groups, ...supported.map(file => {
      const stem = file.name.replace(/\.[^.]+$/, '');
      const [partNo, ...name] = stem.split('+');
      return { id: String(nextId.current++), files: [file], partNo, title: name.join('+') || stem,
        notes: '', qtyPerSet: 1, quantity: 100, included: true };
    })]);
  }

  function change(id: string, patch: Partial<Group>) {
    setGroups(previous => previous.map(row => row.id === id ? { ...row, ...patch } : row));
  }

  function append(group: Group, files: File[]) {
    const next = [...group.files, ...files];
    if (next.length > 5 || next.reduce((size, file) => size + file.size, 0) > 20 * 1024 * 1024 ||
        next.some(file => !file.size || !/\.(pdf|png|jpe?g)$/i.test(file.name))) {
      setError('每组请选用有效的 PDF、JPG 或 PNG，最多 5 份、20 MB，服务端会校验 6 页上限。');
      return;
    }
    setError('');
    change(group.id, { files: next });
  }

  function move(index: number, step: number) {
    const reordered = [...groups];
    [reordered[index], reordered[index + step]] = [reordered[index + step], reordered[index]];
    setGroups(reordered);
  }

  async function submit() {
    if (!groups.length || request.current) return;
    request.current = true;
    setBusy(true);
    setError('');
    try {
      const projectId = draft ?? (await createQuoteProject(userId, options)).id;
      setDraft(projectId);
      for (const [index, group] of groups.entries()) {
        setProgress('正在上传图纸 ' + (index + 1) + '/' + groups.length + '…');
        const form = new FormData();
        for (const [key, value] of Object.entries({
          projectId, clientItemId: group.id, itemOrder: index + 1, partNo: group.partNo, title: group.title,
          notes: group.notes, qtyPerSet: group.qtyPerSet, quantity: group.quantity, included: group.included,
        })) form.set(key, String(value));
        group.files.forEach(file => form.append('drawings', file));
        await uploadQuoteProjectItem(userId, form);
      }
      setProgress('正在启动项目…');
      onStarted(await quoteProjectAction(userId, projectId, 'start-project'));
      setDraft(null);
      setGroups([]);
      setOptions(defaults);
    } catch (problem) {
      setError(problem instanceof Error ? problem.message : String(problem));
    } finally {
      request.current = false;
      setBusy(false);
      setProgress('');
    }
  }

  async function abandon() {
    if (!draft || request.current) return;
    request.current = true;
    setBusy(true);
    try {
      await deleteQuoteProject(userId, draft);
      setDraft(null);
      setError('');
    } catch (problem) { setError(problem instanceof Error ? problem.message : String(problem)); }
    finally { request.current = false; setBusy(false); }
  }

  return <form className="space-y-3 p-4" onSubmit={event => { event.preventDefault(); void submit(); }}>
    <fieldset disabled={locked} className="space-y-3">
      <label className="block text-sm">项目名称<input className={projectInput} value={options.name} required maxLength={160}
        onChange={event => option('name', event.target.value)} /></label>
      <div className="grid grid-cols-2 gap-2 text-sm">
        <label>计价方式<select className={projectInput} value={options.quantityMode}
          onChange={event => option('quantityMode', event.target.value === 'set' ? 'set' : 'independent')}>
          <option value="set">整套模式</option><option value="independent">各图独立数量</option>
        </select></label>
        {options.quantityMode === 'set' && <label>订单套数<input className={projectInput} type="number" min={1} max={1000000}
          value={options.setQuantity || ''} required onChange={event => option('setQuantity', Number(event.target.value))} /></label>}
      </div>
      <label className="block text-sm">项目备注<textarea className={projectInput} value={options.notes} maxLength={2000}
        onChange={event => option('notes', event.target.value)} /></label>
      <div className="space-y-2 rounded-md border border-dashed border-blue-300 bg-blue-50 p-3 text-sm"
        onDragOver={event => event.preventDefault()} onDrop={event => { event.preventDefault(); add([...event.dataTransfer.files]); }}>
        <label className="block">选择或拖入子图<input className="block w-full" type="file" multiple accept={accept}
          onChange={event => { add(Array.from(event.target.files ?? [])); event.target.value = ''; }} /></label>
        <label className="block">选择图纸文件夹<input className="block w-full" type="file" multiple {...directory}
          onChange={event => { add(Array.from(event.target.files ?? []), true); event.target.value = ''; }} /></label>
        <p>{groups.length}/30 张子图 · 每组最多 5 份文件、6 页、20 MB</p>
      </div>
      {groups.map((group, index) => <fieldset key={group.id} className="space-y-2 rounded-md border border-slate-200 p-2 text-sm">
        <legend className="max-w-full truncate">{group.files[0].name}</legend>
        <div className="grid grid-cols-2 gap-2">
          <label>图号<input className={projectInput} value={group.partNo} required maxLength={512} onChange={event => change(group.id, { partNo: event.target.value })} /></label>
          <label>名称<input className={projectInput} value={group.title} required maxLength={512} onChange={event => change(group.id, { title: event.target.value })} /></label>
          <label>{options.quantityMode === 'set' ? '每套根数' : '订单根数'}<input className={projectInput} type="number" min={1} max={1000000}
            required value={(options.quantityMode === 'set' ? group.qtyPerSet : group.quantity) || ''}
            onChange={event => change(group.id, { [options.quantityMode === 'set' ? 'qtyPerSet' : 'quantity']: Number(event.target.value) })} /></label>
          <label>装机状态<select className={projectInput} value={group.included ? 'included' : 'reference'}
            onChange={event => change(group.id, { included: event.target.value === 'included' })}>
            <option value="included">计入</option><option value="reference">仅参考</option>
          </select></label>
        </div>
        <label className="block">子图备注<input className={projectInput} value={group.notes} maxLength={2000}
          onChange={event => change(group.id, { notes: event.target.value })} /></label>
        <label className="block">追加同产品文件<input className="block w-full" type="file" multiple accept={accept}
          onChange={event => { append(group, Array.from(event.target.files ?? [])); event.target.value = ''; }} /></label>
        {group.files.slice(1).map((file, i) => <div key={file.name + i} className="flex justify-between gap-2">
          <span className="truncate">{file.name}</span><button type="button" onClick={() => change(group.id, { files: group.files.filter((_, at) => at !== i + 1) })}>移除附件</button>
        </div>)}
        <div className="flex gap-2">
          <button type="button" className={projectButton} disabled={index === 0} onClick={() => move(index, -1)}>上移</button>
          <button type="button" className={projectButton} disabled={index === groups.length - 1} onClick={() => move(index, 1)}>下移</button>
          <button type="button" className={projectButton} onClick={() => setGroups(groups.filter(row => row.id !== group.id))}>移除子图</button>
        </div>
      </fieldset>)}
      <div className="grid grid-cols-2 gap-2 text-sm">
        <label>报价模式<select className={projectInput} value={options.mode}
          onChange={event => option('mode', event.target.value === 'bom' ? 'bom' : 'estimate')}>
          <option value="estimate">AI 参考估价</option><option value="bom">留空采购价</option>
        </select></label>
        <label>分析模型<select className={projectInput} value={options.modelKey}
          onChange={event => option('modelKey', event.target.value as ProjectOptions['modelKey'])}>
          {Object.entries(AI_QUOTE_MODEL_LABELS).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select></label>
        <label>推理强度<select className={projectInput} value={options.reasoningEffort}
          onChange={event => option('reasoningEffort', event.target.value as ProjectOptions['reasoningEffort'])}>
          {Object.entries(AI_QUOTE_REASONING_EFFORT_LABELS).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select></label>
        <label>分析深度<select className={projectInput} value={options.analysisDepth}
          onChange={event => option('analysisDepth', event.target.value as ProjectOptions['analysisDepth'])}>
          {Object.entries(AI_QUOTE_DEPTH_LABELS).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select></label>
        {options.analysisDepth === 'deep' && <label>反方复核模型<select className={projectInput} value={options.criticModelKey}
          onChange={event => option('criticModelKey', event.target.value as ProjectOptions['criticModelKey'])}>
          {Object.entries(AI_QUOTE_CRITIC_MODEL_LABELS).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select></label>}
      </div>
    </fieldset>
    {error && <p role="alert" className="text-sm text-red-700">{error}</p>}
    {progress && <p role="status">{progress}</p>}
    <div className="flex gap-2">
      <button className={projectButton} disabled={busy || !groups.length}>{draft ? '继续上传并启动' : '上传并启动项目'}</button>
      {draft && <button type="button" className={projectButton} disabled={busy} onClick={() => void abandon()}>放弃草稿</button>}
    </div>
  </form>;
}

