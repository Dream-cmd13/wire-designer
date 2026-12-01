import { useEffect, useState } from 'react';
import { Globe, Store } from 'lucide-react';

const sources = {
  website: { label: '官网选型', icon: Globe, load: () => import('./connector-selector.html?raw') },
  shop: { label: '商城选型', icon: Store, load: () => import('./shop-connector-selector.html?raw') },
};
type Source = keyof typeof sources;

function Snapshot({ source }: { source: Source }) {
  const [html, setHtml] = useState('');
  const [failed, setFailed] = useState(false);
  useEffect(() => {
    let active = true;
    sources[source].load().then(module => { if (active) setHtml(module.default); })
      .catch(() => { if (active) setFailed(true); });
    return () => { active = false; };
  }, [source]);
  if (failed) return <p role="alert" className="p-4 text-red-700">选型快照未能加载，请刷新页面重试。</p>;
  if (!html) return <p role="status" className="p-4 text-slate-600">正在加载选型快照…</p>;
  return <iframe title={sources[source].label} className="min-h-0 w-full flex-1 border-0 bg-white"
    referrerPolicy="no-referrer" sandbox="allow-scripts allow-popups allow-popups-to-escape-sandbox" srcDoc={html} />;
}

export default function ConnectorPreview() {
  const [source, setSource] = useState<Source>('website');
  return <section aria-label="接插件选型" className="flex h-full flex-col">
    <div className="flex flex-wrap items-center gap-2 border-b border-slate-200 bg-white px-3 py-2">
      <div role="group" aria-label="选型来源" className="flex rounded-md bg-slate-100 p-0.5">
        {(['website', 'shop'] as const).map(key => {
          const { label, icon: Icon } = sources[key];
          return <button key={key} type="button" aria-pressed={source === key} onClick={() => setSource(key)}
            className={`flex items-center gap-1.5 rounded px-3 py-1 text-sm ${source === key ? 'bg-white font-semibold text-blue-700 shadow-sm' : 'text-slate-600 hover:text-slate-900'}`}>
            <Icon size={15} aria-hidden="true" />{label}
          </button>;
        })}
      </div>
      <span className="text-xs text-slate-500">数据快照：2026-11-27 · 非实时报价</span>
    </div>
    <Snapshot key={source} source={source} />
  </section>;
}
