import { useEffect, useState } from 'react';
import { FolderOpen, Globe, Store, Unplug, X } from 'lucide-react';
import { canViewPricing } from '@/lib/permissions';
import { useUserStore } from '@/stores/userStore';
import { readPreview, record, type Directory, type Source } from './directory';

const labels = { website: '官网选型', shop: '商城选型（内部）' };
const style = 'inline-flex items-center gap-1.5 px-2 py-1 text-sm text-blue-700 hover:underline disabled:opacity-50';

export function ConnectorPreview() {
  const user = useUserStore(s => s.currentUser);
  return user ? <Panel key={`${user.id}:${user.role}`} id={user.id} internal={canViewPricing(user.role)} /> : null;
}

function Panel({ id, internal }: { id: string; internal: boolean }) {
  const [dir, setDir] = useState<Directory | null>(null);
  const [busy, setBusy] = useState(true);
  const [error, setError] = useState('');
  const [view, setView] = useState<{ source: Source; html: string } | null>(null);
  useEffect(() => {
    let active = true;
    record(id).then(saved => { if (active) setDir(saved); })
      .catch(() => { if (active) setError('无法读取浏览器安装记录'); })
      .finally(() => { if (active) setBusy(false); });
    return () => { active = false; };
  }, [id]);

  async function run(action: Source | 'install' | 'remove') {
    setError(''); setBusy(true);
    try {
      if (action === 'install') {
        const host = window as Window & { showDirectoryPicker?: (options: {mode: 'read'}) => Promise<Directory> };
        if (!host.showDirectoryPicker) throw new Error('请在 Edge 或 Chrome 中通过 HTTPS 或 localhost 打开');
        const folder = await host.showDirectoryPicker({mode:'read'});
        await readPreview(folder, 'website');
        if (internal) await readPreview(folder, 'shop');
        await record(id, folder); setDir(folder);
      } else if (action === 'remove') {
        await record(id, null); setView(null); setDir(null);
      } else if (dir && (action !== 'shop' || internal)) {
        if (await dir.requestPermission({mode:'read'}) !== 'granted') throw new Error('未取得目录读取权限');
        const html = await readPreview(dir, action); setView({source:action, html});
      }
    } catch (e) {
      if (!(e instanceof DOMException && e.name === 'AbortError')) setError(e instanceof DOMException ? '无法读取选型文件或安装记录，请检查目录和权限。' : e instanceof Error ? e.message : '操作失败');
    } finally { setBusy(false); }
  }

  return <section aria-label="接插件选型插件" className="border-b border-slate-200 pb-2">
    <div className="flex flex-wrap items-center gap-2"><strong className="text-sm">接插件选型</strong>
      {!dir ? <button className={style} disabled={busy} onClick={() => void run('install')}><FolderOpen size={15}/>安装本地插件</button> : <>
        <button className={style} disabled={busy} aria-pressed={view?.source==='website'} onClick={() => void run('website')}><Globe size={15}/>{labels.website}</button>
        {internal && <button className={style} disabled={busy} aria-pressed={view?.source==='shop'} onClick={() => void run('shop')}><Store size={15}/>{labels.shop}</button>}
        {view && <button className={style} disabled={busy} onClick={() => setView(null)}><X size={15}/>收起</button>}
        <button className={style} disabled={busy} onClick={() => void run('remove')}><Unplug size={15}/>卸载插件</button>
      </>}
    </div>
    {error && <p role="alert" className="text-sm text-red-700">{error}</p>}
    {view && <iframe key={view.source} className="mt-2 h-[75vh] w-full rounded border bg-white" title={labels[view.source]} referrerPolicy="no-referrer" sandbox="allow-scripts allow-popups allow-popups-to-escape-sandbox" srcDoc={view.html}/>}
  </section>;
}
