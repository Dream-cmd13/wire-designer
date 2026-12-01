const sources = {
  website: ['connector-selector.html', '028c330a980f2af1a2179dd44d3c821b1073bcb5ff767ac08d5d63e427602548'],
  shop: ['shop-connector-selector.html', 'a084d657fbab48b990dd2ec1904da71c0da21cd2c9432d8d6eb60a562e4d76b2'],
} as const;

export type Source = keyof typeof sources;
export interface Directory extends FileSystemDirectoryHandle {
  requestPermission(options: { mode: 'read' }): Promise<PermissionState>;
}

export async function readPreview(dir: Directory, source: Source) {
  const [name, expected] = sources[source];
  const file = await (await dir.getFileHandle(name)).getFile();
  if (file.size > 4_000_000) throw new Error('文件大小与快照不符');
  const bytes = await file.arrayBuffer();
  const hash = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
  if (Array.from(hash, n => n.toString(16).padStart(2, '0')).join('') !== expected) throw new Error('文件与当前选型快照不匹配');
  return new TextDecoder().decode(bytes);
}

// Only the local directory handle is persisted, separately for each signed-in user.
export function record(user: string, value?: Directory | null): Promise<Directory | null> {
  return new Promise((resolve, reject) => {
    const open = indexedDB.open('connector-preview', 1);
    open.onupgradeneeded = () => open.result.createObjectStore('directories');
    open.onerror = () => reject(open.error);
    open.onsuccess = () => {
      const db = open.result;
      const tx = db.transaction('directories', value === undefined ? 'readonly' : 'readwrite');
      const store = tx.objectStore('directories');
      const req = value === undefined ? store.get(user) : value ? store.put(value, user) : store.delete(user);
      tx.oncomplete = () => { db.close(); resolve(value === undefined ? req.result ?? null : value); };
      tx.onabort = () => { db.close(); reject(tx.error); };
    };
  });
}
