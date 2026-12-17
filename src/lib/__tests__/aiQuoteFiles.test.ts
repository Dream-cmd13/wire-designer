import { readFileSync } from 'node:fs';
import createSevenZip from '7z-wasm';
import { strToU8, zipSync } from 'fflate';
import { afterEach, expect, it, vi } from 'vitest';
import { detectProjectImportIntent, extractDroppedEntries, importAiQuoteSources, MAX_DRAWING_BYTES, projectImportReasonText } from '@/lib/aiQuoteFiles';

afterEach(() => vi.unstubAllGlobals());

function bytesFromBase64(encoded: string) {
  return Uint8Array.from(Buffer.from(encoded, 'base64'));
}

function zipFile(name: string, entries: Record<string, Uint8Array>) {
  return new File([zipSync(entries, { level: 0 })], name);
}

function mockWasmFetch() {
  vi.stubGlobal('fetch', vi.fn((url: string) => {
    const source = {
      '/ai-quote-archive/7zz.wasm': 'node_modules/7z-wasm/7zz.wasm',
      '/ai-quote-archive/unrar.wasm': 'node_modules/node-unrar-js/esm/js/unrar.wasm',
    }[url];
    if (!source) throw new Error('Unexpected WASM URL ' + url);
    return Promise.resolve(new Response(Uint8Array.from(readFileSync(source))));
  }));
}

// Stored RAR4, and RAR5 fixtures produced by WinRAR with and without header encryption.
const rar4 = 'UmFyIRoHAM+QcwAADQAAAAAAAAAbrnQAgCwAEAAAABAAAAACIS71ZgAAAAAUMAwAIAAAAGRyYXdpbmc0LnBkZiVQREYtMS40IGZpeHR1cmXEPXsAQAcA';
const rar5 = 'UmFyIRoHAQAzkrXlCgEFBgAFAQGAgABFKnYgKAIDC5AABJAAICEu9WaAAAAM5Zu+57q4MTAucGRmCgMCAUqs0L6N3QElUERGLTEuNCBmaXh0dXJlbztVnicCAwuQAASQACAhLvVmgAAAC+Wbvue6uDIucGRmCgMCRYus0L6N3QElUERGLTEuNCBmaXh0dXJlKwowaSYCAwuHAASHACDuQOUFgAAACuivtOaYji50eHQKAwJFi6zQvo3dAWZpeHR1cmUdd1ZRAwUEAA==';
const encryptedRar = 'UmFyIRoHAQCaXXdAIQQAAAEPK+w36+HyKfi/hOpE8bfDdISrLKhq27VyBLW6+GsIzq4g2p+l2kNWkBR8iONzCrSI0oWizK6sEFYPC1PhjvWXvilib3Gpomi2J+Vdyz10USKj2N1iTyfEsyOPybD/1Ye+tpGkBcuDTWOHxk5PPsKp5Io0YgFlnbe+GAzC3KzINNXNTNvhjZarcnKJWuvI6ccI9b2UbOZ+w5PW/4gDUnveyycOzgZidLpJg+x4C5cPkGZaUri06aE3fflZjZ0u4TE1FwBM1DunPo+ARGSd3tmm7FqKW5f5voB1n26+gJ2mTv/Ip0R8wJdTnHNjhfioipnbPq4HpxmP7XWO+zW7QlnMZigEStyi8im9VTbdKIrgTS7f90/EOdCVe60YtLkHAdRaICSBMzMjwchnYIB1WP89Qm/G3abxm6TWe+wHrQTL/nMnZ7yHIxdadkkOU4I8n0g6T/42mEQgICmZCOXyG19UmPFL7CJKIjdhKarLW4VbQgE5dqX9OdrqOFdDYd4=';

it('decodes ZIP UTF-8 and legacy GBK names, sorts naturally, and keeps duplicate drawing basenames', async () => {
  const pdf = strToU8('drawing');
  const archive = zipSync({
    '测试10.pdf': pdf,
    'ABCD2.pdf': pdf,
    'a/重名.pdf': strToU8('first'),
    'b/重名.pdf': strToU8('second'),
    '__MACOSX/._文件.pdf': pdf,
    '.hidden/图纸.pdf': pdf,
    '说明.txt': pdf,
    'Thumbs.db': pdf,
    'desktop.ini': pdf,
  });
  for (let offset = 0; offset < archive.length - 4; offset++) {
    if (String.fromCharCode(...archive.subarray(offset, offset + 4)) === 'ABCD') {
      archive.set([0xb2, 0xe2, 0xca, 0xd4], offset);
    }
  }
  const result = await importAiQuoteSources([new File([archive], '机械臂.ZIP')]);
  expect(result).toMatchObject({ suggestedProjectName: '机械臂', skippedCount: 3, archiveCount: 1, warnings: [] });
  expect(result.files.filter(file => file.name.startsWith('测试')).map(file => file.name)).toEqual(['测试2.pdf', '测试10.pdf']);
  expect(await Promise.all(result.files.filter(file => file.name === '重名.pdf').map(file => file.text())))
    .toEqual(['first', 'second']);
});

it('accepts mixed ZIP sources and up to two archive levels', async () => {
  const inner = zipSync({ '图纸3.pdf': strToU8('drawing') });
  const outer = zipFile('项目.zip', { 'sub/内部.zip': inner, '图纸1.pdf': strToU8('drawing') });
  const result = await importAiQuoteSources([new File(['drawing'], '图纸2.pdf'), outer]);
  expect(result).toMatchObject({ suggestedProjectName: '项目', archiveCount: 2 });
  expect(result.files.map(file => file.name)).toEqual(['图纸1.pdf', '图纸2.pdf', '图纸3.pdf']);
  await expect(importAiQuoteSources([zipFile('外层.zip', { '中层.zip': zipSync({ '三层.zip': inner }) })]))
    .rejects.toThrow(/三层\.zip.*2 层/);
});

it('reports ZIP encryption, data corruption, invalid paths, empty drawings, and resource limits', async () => {
  const zip = zipSync({ 'drawing.pdf': strToU8('file') }, { level: 0 });
  const view = new DataView(zip.buffer);
  const central = view.getUint32(zip.length - 6, true);
  zip[central + 8] |= 1;
  await expect(importAiQuoteSources([new File([zip], '加密.zip')])).rejects.toThrow(/加密\.zip.*已加密/);
  zip[central + 8] &= ~1;
  zip[41] ^= 1;
  await expect(importAiQuoteSources([new File([zip], '坏.zip')])).rejects.toThrow(/坏\.zip.*损坏/);
  await expect(importAiQuoteSources([zipFile('路径.zip', { '../drawing.pdf': strToU8('file') })]))
    .rejects.toThrow(/路径\.zip.*不安全/);
  await expect(importAiQuoteSources([new File([], '空图.pdf')])).rejects.toThrow(/空图\.pdf.*空文件/);
  const largeDrawing = new File(['x'], '大图.pdf');
  Object.defineProperty(largeDrawing, 'size', { value: MAX_DRAWING_BYTES + 1 });
  await expect(importAiQuoteSources([largeDrawing])).rejects.toThrow(/大图\.pdf.*20 MB/);
  const largeZip = new File(['x'], '压缩包.zip');
  Object.defineProperty(largeZip, 'size', { value: 500 * 1024 * 1024 + 1 });
  await expect(importAiQuoteSources([largeZip])).rejects.toThrow(/压缩包\.zip.*500 MB/);
  const budgetZip = zipSync({ 'readme.txt': strToU8('x') }, { level: 0 });
  const budgetView = new DataView(budgetZip.buffer);
  budgetView.setUint32(budgetView.getUint32(budgetZip.length - 6, true) + 24, 600 * 1024 * 1024, true);
  await expect(importAiQuoteSources([new File([budgetZip], '一.zip'), new File([budgetZip], '二.zip')]))
    .rejects.toThrow(/二\.zip.*1 GB/);
  const sources = Array.from({ length: 999 }, (_, at) => new File(['x'], at + '.pdf'));
  await expect(importAiQuoteSources([...sources, zipFile('过多.zip', { 'drawing.pdf': strToU8('x') })]))
    .rejects.toThrow(/过多\.zip.*1000/);
});

it('reads real RAR4 and RAR5 archives and translates password and corruption errors', async () => {
  mockWasmFetch();
  const [old, modern] = await Promise.all([
    importAiQuoteSources([new File([bytesFromBase64(rar4)], '旧版.rar')]),
    importAiQuoteSources([new File([bytesFromBase64(rar5)], '中文版.rar')]),
  ]);
  expect(old.files.map(file => file.name)).toEqual(['drawing4.pdf']);
  expect(await old.files[0].text()).toBe('%PDF-1.4 fixture');
  expect(modern.files.map(file => file.name)).toEqual(['图纸2.pdf', '图纸10.pdf']);
  expect(modern.skippedCount).toBe(1);
  await expect(importAiQuoteSources([new File([bytesFromBase64(encryptedRar)], '加密.rar')]))
    .rejects.toThrow(/加密\.rar.*已加密/);
  await expect(importAiQuoteSources([new File(['xxx'], '坏.rar')])).rejects.toThrow(/坏\.rar.*损坏/);
});

it('stops a RAR listing at the shared entry limit and opens a second archive afterward', async () => {
  mockWasmFetch();
  const ordinary = new File(['x'], 'readme.txt');
  const archive = new File([bytesFromBase64(rar4)], '小归档.rar');
  const sources = Array.from({ length: 999 }, () => ordinary);
  await expect(importAiQuoteSources([...sources, archive])).rejects.toThrow(/小归档\.rar.*1000/);
  const recovered = await importAiQuoteSources([archive]);
  expect(recovered.files.map(file => file.name)).toEqual(['drawing4.pdf']);
});

it('extracts a real in-memory 7z file and handles encryption and failed listings', async () => {
  mockWasmFetch();
  const engine = await createSevenZip({ print: () => {}, printErr: () => {} });
  engine.FS.mkdir('/甲');
  engine.FS.mkdir('/乙');
  engine.FS.writeFile('/甲/图纸2.pdf', 'drawing');
  engine.FS.writeFile('/乙/图纸2.pdf', 'another drawing');
  engine.FS.writeFile('/readme.txt', 'ignored');
  engine.callMain(['a', '/test.7z', '/甲', '/乙', '/readme.txt']);
  const normal = new File([Uint8Array.from(engine.FS.readFile('/test.7z'))], '真实归档.7z');
  const bundle = await importAiQuoteSources([normal]);
  expect(bundle).toMatchObject({ suggestedProjectName: '真实归档', skippedCount: 1, archiveCount: 1 });
  expect(bundle.files.map(file => file.name)).toEqual(['图纸2.pdf', '图纸2.pdf']);
  expect((await Promise.all(bundle.files.map(file => file.text()))).sort()).toEqual(['another drawing', 'drawing']);
  const extra = new File(['x'], 'readme.txt');
  await expect(importAiQuoteSources([...Array.from({ length: 999 }, () => extra), normal]))
    .rejects.toThrow(/真实归档\.7z.*1000/);

  engine.FS.mkdir('/空目录');
  engine.callMain(['a', '/empty.7z', '/空目录']);
  const empty = new File([Uint8Array.from(engine.FS.readFile('/empty.7z'))], '空目录.7z');
  expect((await importAiQuoteSources([empty])).files).toEqual([]);

  engine.callMain(['a', '-ppassword', '-mhe=on', '/locked.7z', '/甲']);
  const encrypted = new File([Uint8Array.from(engine.FS.readFile('/locked.7z'))], '加密.7z');
  await expect(importAiQuoteSources([encrypted])).rejects.toThrow(/加密\.7z.*已加密/);
  await expect(importAiQuoteSources([new File(['not 7z'], '坏.7z')])).rejects.toThrow(/坏\.7z.*损坏/);
});

type Entry = { name: string; isDirectory: boolean; isFile: boolean };

function fileEntry(file: File) {
  return { name: file.name, isDirectory: false, isFile: true, file: (receive: (value: File) => void) => receive(file) };
}

function directoryEntry(name: string, ...batches: Entry[][]) {
  return { name, isDirectory: true, isFile: false, createReader: () => ({
    readEntries: (receive: (items: Entry[]) => void) => receive(batches.shift() ?? []),
  }) };
}

function transfer(...entries: Entry[]) {
  return { files: [], items: entries.map(entry => ({ kind: 'file', webkitGetAsEntry: () => entry })) } as unknown as DataTransfer;
}

it('reads consecutive drop entry batches and nested folders and uses the top-level folder name', async () => {
  const firstBatch = Array.from({ length: 100 }, (_, at) => fileEntry(new File(['x'], at + '.txt')));
  const folder = directoryEntry('装配项目', firstBatch, [
    directoryEntry('子目录', [fileEntry(new File(['drawing'], '图纸10.pdf'))]),
    fileEntry(zipFile('内层.zip', { '图纸2.pdf': strToU8('drawing') })),
  ]);
  const standalone = fileEntry(new File(['image'], '图纸1.jpg'));
  const dropped = await extractDroppedEntries(transfer(folder, standalone));
  expect(dropped).toMatchObject({ hasDirectory: true, suggestedProjectName: '装配项目', directoryCount: 2 });
  expect(dropped.files).toHaveLength(103);
  const bundle = await importAiQuoteSources(dropped.files, dropped);
  expect(bundle.files.map(file => file.name)).toEqual(['图纸1.jpg', '图纸2.pdf', '图纸10.pdf']);
  expect(bundle.skippedCount).toBe(100);
});

it('enforces folder depth and entry count, and falls back to the drag file list', async () => {
  let folder: Entry = fileEntry(new File(['x'], 'drawing.pdf'));
  for (let depth = 0; depth < 11; depth++) folder = directoryEntry(String(depth), [folder]);
  await expect(extractDroppedEntries(transfer(folder))).rejects.toThrow(/10 层/);
  const many = directoryEntry('too-many', Array.from({ length: 1000 }, (_, at) => fileEntry(new File(['x'], at + '.txt'))));
  await expect(extractDroppedEntries(transfer(many))).rejects.toThrow(/1000/);
  const file = new File(['drawing'], 'plain.png');
  await expect(extractDroppedEntries({ items: [], files: [file] } as unknown as DataTransfer))
    .resolves.toMatchObject({ files: [file], hasDirectory: false });
});

it('detects archive, folder, count, size, and distinct part-number project characteristics without false positives', () => {
  expect(detectProjectImportIntent([zipFile('2D图纸-1.zip', { 'a.pdf': strToU8('x') })])).toBe('archive');
  expect(detectProjectImportIntent([new File(['x'], 'a.pdf')], { hasDirectory: true })).toBe('directory');

  const folderChild = new File(['x'], 'a.pdf');
  Object.defineProperty(folderChild, 'webkitRelativePath', { value: '2D图纸-1/a.pdf' });
  expect(detectProjectImportIntent([folderChild])).toBe('directory');

  const sixDrawings = Array.from({ length: 6 }, (_, i) => new File(['x'], `图纸${i + 1}.pdf`));
  expect(detectProjectImportIntent(sixDrawings)).toBe('file_count');

  const big1 = new File(['x'], '图1.pdf');
  const big2 = new File(['x'], '图2.pdf');
  Object.defineProperty(big1, 'size', { value: 11 * 1024 * 1024 });
  Object.defineProperty(big2, 'size', { value: 11 * 1024 * 1024 });
  expect(detectProjectImportIntent([big2], {}, [big1])).toBe('total_size');

  // Distinct part numbers (+ convention and structured engineering prefixes)
  expect(detectProjectImportIntent([
    new File(['x'], '6252141200460+X1电池通讯线.pdf'),
    new File(['x'], '6252141200461+3588电源线.pdf'),
  ])).toBe('distinct_part_numbers');
  expect(detectProjectImportIntent([
    new File(['x'], 'WH-1001_电源线.pdf'),
    new File(['x'], 'WH-1002_信号线.pdf'),
  ])).toBe('distinct_part_numbers');
  expect(projectImportReasonText('archive')).toContain('压缩包');
  expect(projectImportReasonText('distinct_part_numbers')).toContain('多款不同图号');

  // Non-project multi-page / camera photo drawings stay in single mode
  expect(detectProjectImportIntent([
    new File(['x'], '图纸1.pdf'),
    new File(['x'], '图纸2.pdf'),
  ])).toBeNull();
  expect(detectProjectImportIntent([
    new File(['x'], 'IMG_0001_正面.jpg'),
    new File(['x'], 'IMG_0002_背面.jpg'),
  ])).toBeNull();
  expect(detectProjectImportIntent([
    new File(['x'], '20261217_正面.jpg'),
    new File(['x'], '20261218_背面.jpg'),
  ])).toBeNull();
  expect(detectProjectImportIntent([
    new File(['x'], '6252141200460_P1.pdf'),
    new File(['x'], '6252141200460_P2.pdf'),
  ])).toBeNull();
  expect(detectProjectImportIntent([
    new File(['x'], '主控线束-正面.png'),
    new File(['x'], '主控线束-背面.png'),
  ])).toBeNull();
});
