import { unzipSync } from 'fflate';
import type { FileSystem, SevenZipModuleFactory } from '7z-wasm';

export const SUPPORTED_DRAWING_RE = /\.(pdf|jpe?g|png)$/i;
export const SUPPORTED_ARCHIVE_RE = /\.(zip|rar|7z)$/i;
export const AI_QUOTE_ACCEPT = '.pdf,.jpg,.jpeg,.png,.zip,.rar,.7z';
export const DRAWING_ACCEPT = '.pdf,.jpg,.jpeg,.png';
export const MAX_DRAWING_BYTES = 20 * 1024 * 1024;
export const MAX_PROJECT_DRAWINGS = 30;

const MAX_ARCHIVE_BYTES = 500 * 1024 * 1024;
const MAX_EXTRACTED_BYTES = 1024 * 1024 * 1024;
const MAX_ENTRIES = 1000;
const MAX_DIRECTORY_DEPTH = 10;
const MAX_ARCHIVE_DEPTH = 2;
const utf8 = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
const gb18030 = new TextDecoder('gb18030', { ignoreBOM: true });
const droppedPaths = new WeakMap<File, string>();

interface ImportOptions {
  suggestedProjectName?: string;
  hasDirectory?: boolean;
  directoryCount?: number;
}

export interface DroppedEntries extends ImportOptions {
  files: File[];
  suggestedProjectName: string;
  hasDirectory: boolean;
  directoryCount: number;
}

export interface ImportedDrawingBundle {
  files: File[];
  suggestedProjectName: string;
  skippedCount: number;
  archiveCount: number;
  warnings: string[];
}

class ImportError extends Error {}

function ensureEntryLimit(count: number) {
  if (count > MAX_ENTRIES) throw new ImportError('单次导入最多遍历 1000 个条目，请拆分文件夹或压缩包。');
}

function ensureDirectoryDepth(depth: number) {
  if (depth > MAX_DIRECTORY_DEPTH) throw new ImportError('文件夹最多支持 10 层目录，请整理后重新导入。');
}

function pathParts(path: string) {
  const containsControl = Array.from(path).some(character => {
    const code = character.charCodeAt(0);
    return code < 32 || code === 127;
  });
  if (!path || /^[\\/]|^[a-z]:/i.test(path) || containsControl) {
    throw new ImportError('检测到不安全的文件路径，请整理后重新导入。');
  }
  const parts = path.split(/[\\/]/).filter(Boolean);
  if (parts.some(part => part === '.' || part === '..')) {
    throw new ImportError('检测到不安全的文件路径，请整理后重新导入。');
  }
  return parts;
}

function ignoredPath(parts: string[]) {
  return parts.some(part => part.startsWith('.') || /^(__MACOSX|Thumbs\.db|desktop\.ini)$/i.test(part));
}

function filePath(file: File) {
  return droppedPaths.get(file) || file.webkitRelativePath || file.name;
}

export function isAiQuoteDrawing(file: File) {
  return SUPPORTED_DRAWING_RE.test(file.name) && !ignoredPath(pathParts(filePath(file)));
}

function stem(name: string) {
  return name.replace(/\.[^.]+$/, '');
}

export async function extractDroppedEntries(dataTransfer: DataTransfer): Promise<DroppedEntries> {
  const files: File[] = [];
  let suggestedProjectName = '';
  let hasDirectory = false;
  let directoryCount = 0;
  let entryCount = 0;
  const items = Array.from(dataTransfer.items ?? []).filter(item => item.kind === 'file');
  // Capture the entries and fallback files while the event still grants access to the drag data.
  const sources = items.map(item => ({
    entry: item.webkitGetAsEntry?.() ?? null,
    file: item.getAsFile?.() ?? null,
  }));
  if (!sources.some(source => source.entry)) {
    return { files: Array.from(dataTransfer.files), suggestedProjectName, hasDirectory, directoryCount };
  }

  async function visit(entry: FileSystemEntry, parents: string[]) {
    ensureEntryLimit(++entryCount);
    const parts = [...parents, entry.name];
    ensureDirectoryDepth(entry.isDirectory ? parts.length : parents.length);
    if (entry.isDirectory) {
      directoryCount++;
      if (ignoredPath(parts)) return;
      const reader = (entry as FileSystemDirectoryEntry).createReader();
      while (true) {
        const children = await new Promise<FileSystemEntry[]>((resolve, reject) => reader.readEntries(resolve, reject));
        if (!children.length) return;
        for (const child of children) await visit(child, parts);
      }
    }
    if (entry.isFile) {
      const file = await new Promise<File>((resolve, reject) => (entry as FileSystemFileEntry).file(resolve, reject));
      droppedPaths.set(file, parts.join('/'));
      files.push(file);
    }
  }

  try {
    for (const { entry, file } of sources) {
      if (entry) {
        if (entry.isDirectory) {
          hasDirectory = true;
          if (!suggestedProjectName && !ignoredPath([entry.name])) suggestedProjectName = entry.name;
        }
        await visit(entry, []);
      } else if (file) {
        ensureEntryLimit(++entryCount);
        files.push(file);
      }
    }
  } catch (problem) {
    if (problem instanceof ImportError) throw problem;
    throw new ImportError('无法读取拖入的文件或文件夹，请重新选择后重试。');
  }
  return { files, suggestedProjectName, hasDirectory, directoryCount };
}

type ArchiveEntry = { path: string; size: number; directory: boolean; encrypted: boolean };
type KeepEntry = (entry: ArchiveEntry) => boolean;
type ExtractedEntry = { path: string; data: Uint8Array<ArrayBuffer> };
const crcTable = Uint32Array.from({ length: 256 }, (_, value) => {
  for (let bit = 0; bit < 8; bit++) value = value & 1 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
  return value;
});

function crc32(data: Uint8Array) {
  let crc = -1;
  for (const byte of data) crc = crcTable[(crc ^ byte) & 255] ^ (crc >>> 8);
  return (crc ^ -1) >>> 0;
}

function decodeLegacyZipName(encoded: Uint8Array) {
  try {
    return utf8.decode(encoded);
  } catch {
    return gb18030.decode(encoded);
  }
}

function zipEntries(bytes: Uint8Array<ArrayBuffer>, initialEntries: number) {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const u16 = (offset: number) => view.getUint16(offset, true);
  const u32 = (offset: number) => view.getUint32(offset, true);
  const u64 = (offset: number) => Number(view.getBigUint64(offset, true));
  const invalid = () => new Error('Invalid ZIP directory');
  let end = bytes.length - 22;
  const firstEnd = Math.max(0, end - 0xffff);
  while (end >= firstEnd && (u32(end) !== 0x06054b50 || end + 22 + u16(end + 20) !== bytes.length)) end--;
  if (end < firstEnd || u32(end + 4) !== 0 || u16(end + 8) !== u16(end + 10)) throw invalid();
  let count = u16(end + 10);
  let offset = u32(end + 16);
  let centralSize = u32(end + 12);
  if (end >= 20 && u32(end - 20) === 0x07064b50) {
    const zip64 = u64(end - 12);
    if (zip64 + 56 > end - 20 || u32(zip64) !== 0x06064b50 || u32(zip64 + 16) || u32(zip64 + 20) ||
        u64(zip64 + 24) !== u64(zip64 + 32)) throw invalid();
    count = u64(zip64 + 32);
    centralSize = u64(zip64 + 40);
    offset = u64(zip64 + 48);
    end = zip64;
  }
  ensureEntryLimit(initialEntries + count);
  if (offset + centralSize > end) throw invalid();
  const centralEnd = offset + centralSize;
  const entries: { path: string; crc: number; directory: boolean; encrypted: boolean; flagOffset: number }[] = [];
  for (let index = 0; index < count; index++) {
    if (offset + 46 > centralEnd || u32(offset) !== 0x02014b50) throw invalid();
    const nameEnd = offset + 46 + u16(offset + 28);
    const next = nameEnd + u16(offset + 30) + u16(offset + 32);
    if (next > centralEnd) throw invalid();
    const flags = u16(offset + 8);
    const encoded = bytes.subarray(offset + 46, nameEnd);
    const path = flags & 0x0800 ? utf8.decode(encoded) : decodeLegacyZipName(encoded);
    const attributes = u32(offset + 38);
    if ((attributes >>> 28) === 0xa) throw new ImportError('压缩包含有文件链接，请移除后重新导入。');
    entries.push({
      path, crc: u32(offset + 16), flagOffset: offset + 9,
      directory: /[\\/]$/.test(path) || Boolean(attributes & 0x10),
      encrypted: Boolean(flags & 0x41),
    });
    offset = next;
  }
  return entries;
}

function extractZip(bytes: Uint8Array<ArrayBuffer>, initialEntries: number, keep: KeepEntry): ExtractedEntry[] {
  const entries = zipEntries(bytes, initialEntries);
  // Decode once from the real flags, then use numeric ZIP keys so identical names survive extraction.
  for (const entry of entries) bytes[entry.flagOffset] &= ~0x08;
  let nextName = 0;
  const filenameDecoder = () => String(nextName++);
  const selected = new Map<number, number>();
  unzipSync(bytes, { filenameDecoder, filter: info => {
    const index = Number(info.name);
    const entry = entries[index];
    if (keep({ ...entry, size: info.originalSize })) selected.set(index, info.originalSize);
    return false;
  } });
  if (nextName !== entries.length) throw new Error('Inconsistent ZIP directory');
  if (!selected.size) return [];
  nextName = 0;
  const extracted = unzipSync(bytes, { filenameDecoder, filter: info => selected.has(Number(info.name)) });
  return [...selected].map(([index, size]) => {
    const data = extracted[index];
    const { path, crc } = entries[index];
    if (data?.length !== size || crc32(data) !== crc) throw new Error('Invalid ZIP file data');
    return { path, data: new Uint8Array(data.buffer, data.byteOffset, data.byteLength) as Uint8Array<ArrayBuffer> };
  });
}

function readBytes(file: File): Promise<ArrayBuffer> {
  if (typeof file.arrayBuffer === 'function') return file.arrayBuffer();
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result as ArrayBuffer);
    reader.onerror = () => reject(reader.error);
    reader.readAsArrayBuffer(file);
  });
}

type WasmName = 'unrar.wasm' | '7zz.wasm';
const wasmUrl = (name: WasmName) => '/ai-quote-archive/' + name;

async function fetchWasm(name: WasmName) {
  try {
    const response = await fetch(wasmUrl(name));
    if (!response.ok) throw new Error('Missing archive WASM');
    return await response.arrayBuffer();
  } catch {
    throw new ImportError('无法加载解压组件，请刷新页面后重试。');
  }
}

const encryptedArchive = () => new ImportError('压缩包已加密，请先解密后重新导入。');
let rarQueue: Promise<unknown> = Promise.resolve();
let rarWasm: ArrayBuffer | undefined;

function closeInterruptedRarArchive(extractor: unknown) {
  // node-unrar-js 2.0.2 closes its native archive only after full iteration or its own error.
  // An importer limit stops the generator early, so release the handle through its emitted method.
  const archive = extractor as { closeArc?: () => void };
  if (typeof archive.closeArc === 'function') archive.closeArc();
}

function extractRar(data: ArrayBuffer, keep: KeepEntry) {
  // node-unrar-js stores the active extractor in a shared WASM instance.
  const extraction = rarQueue.then(async () => {
    const { createExtractorFromData } = await import('node-unrar-js');
    rarWasm ??= await fetchWasm('unrar.wasm');
    const extractor = await createExtractorFromData({ wasmBinary: rarWasm, data });
    const list = extractor.getFileList();
    if (list.arcHeader.flags.headerEncrypted) {
      closeInterruptedRarArchive(extractor);
      throw encryptedArchive();
    }
    const selected = new Set<string>();
    for (const header of list.fileHeaders) {
      try {
        if (keep({ path: header.name, size: header.unpSize, ...header.flags })) selected.add(header.name);
      } catch (problem) {
        closeInterruptedRarArchive(extractor);
        throw problem;
      }
    }
    if (!selected.size) return [];
    const extracted: ExtractedEntry[] = [];
    for (const { fileHeader, extraction } of extractor.extract({ files: header => selected.has(header.name) }).files) {
      if (extraction?.byteLength !== fileHeader.unpSize) {
        closeInterruptedRarArchive(extractor);
        throw new Error('Invalid RAR file data');
      }
      extracted.push({ path: fileHeader.name, data: extraction as Uint8Array<ArrayBuffer> });
    }
    return extracted;
  });
  rarQueue = extraction.catch(() => undefined);
  return extraction;
}

function clearSevenZipOutput(fs: FileSystem, path: string) {
  for (const name of fs.readdir(path)) {
    if (name === '.' || name === '..') continue;
    const child = path + '/' + name;
    if (fs.isDir(fs.lstat(child).mode)) clearSevenZipOutput(fs, child);
    else fs.unlink(child);
  }
  fs.rmdir(path);
}

function readSevenZipListing(lines: string[], initialEntries: number): ArchiveEntry[] {
  const marker = lines.indexOf('----------');
  if (marker === -1) throw new Error('Invalid 7z listing');
  const records = lines.slice(marker + 1).join('\n').replace(/(?:\r?\n)+$/, '').split(/\r?\n\r?\n/).filter(Boolean);
  ensureEntryLimit(initialEntries + records.length);
  return records.map(record => {
    const fields = new Map<string, string>();
    for (const line of record.split(/\r?\n/)) {
      const boundary = line.indexOf(' = ');
      const key = line.slice(0, boundary);
      if (boundary < 1 || fields.has(key)) throw new Error('Invalid 7z record');
      fields.set(key, line.slice(boundary + 3));
    }
    const path = fields.get('Path');
    const size = fields.get('Size');
    const attributes = fields.get('Attributes') ?? '';
    const encrypted = fields.get('Encrypted');
    if (!path || !/^\d+$/.test(size ?? '') || !/^[+-]$/.test(encrypted ?? '')) throw new Error('Invalid 7z record');
    if (fields.has('Symbolic Link') || fields.has('Hard Link') || /(?:^|\s)[lbcps][rwxst-]{9}(?:\s|$)/i.test(attributes)) {
      throw new ImportError('压缩包含有文件链接或特殊文件，请移除后重新导入。');
    }
    return { path, size: Number(size), directory: /^[A-Z]*D[A-Z]*(?:\s|$)|(?:^|\s)d[rwxst-]{9}$/i.test(attributes),
      encrypted: encrypted === '+' };
  });
}

async function extractSevenZip(data: ArrayBuffer, initialEntries: number, keep: KeepEntry): Promise<ExtractedEntry[]> {
  // Load the vendor ESM directly in the browser. Bundling it would also copy its fallback WASM URL into dist.
  let createSevenZip: SevenZipModuleFactory;
  try {
    const module = import.meta.env.MODE === 'test'
      ? await import('7z-wasm')
      : await import(/* @vite-ignore */ new URL('/ai-quote-archive/7zz.es6.js', window.location.origin).href);
    createSevenZip = module.default;
  } catch {
    throw new ImportError('无法加载解压组件，请刷新页面后重试。');
  }
  const lines: string[] = [];
  let listing = true;
  let entryCount = initialEntries;
  let inEntries = false;
  let passwordError = false;
  const recordOutput = (line: string) => { if (/password|encrypted/i.test(line)) passwordError = true; };
  const zip = await createSevenZip({
    locateFile: () => wasmUrl('7zz.wasm'),
    wasmBinary: import.meta.env.MODE === 'test' ? await fetchWasm('7zz.wasm') : undefined,
    // Emscripten accepts null for EOF. The package declaration only lists char codes.
    stdin: () => null as unknown as number,
    print(line) {
      if (!listing) return;
      if (inEntries && line.startsWith('Path = ')) ensureEntryLimit(++entryCount);
      if (line === '----------') inEntries = true;
      lines.push(line);
    },
    printErr: recordOutput,
  });
  const { FS } = zip;
  FS.writeFile('/archive.7z', new Uint8Array(data));
  FS.mkdir('/out');
  const common = ['-t7z', '-bd', '-bsp0', '-p-', '/archive.7z'];
  function run(args: string[]) {
    try {
      const status = zip.callMain(args) as unknown as number;
      if (status) throw new Error('7z exited with an error');
    } catch (problem) {
      ensureEntryLimit(entryCount);
      if (passwordError) throw encryptedArchive();
      throw problem;
    }
    // The CLI can catch a print callback's exception while unwinding its output stream.
    ensureEntryLimit(entryCount);
  }
  try {
    run(['l', '-slt', ...common]);
    listing = false;
    const selected = readSevenZipListing(lines, initialEntries).filter(keep);
    const paths = new Set(selected.map(entry => pathParts(entry.path).join('/')));
    if (paths.size !== selected.length) throw new ImportError('压缩包含有相同路径的文件，请重命名后重新导入。');
    if (!selected.length) return [];
    run(['x', '-y', '-spd', '-o/out', ...common, ...selected.map(entry => '-i!' + entry.path)]);
    return selected.map(({ path, size }) => {
      const fullPath = '/out/' + pathParts(path).join('/');
      const stat = FS.lstat(fullPath);
      if (!FS.isFile(stat.mode) || stat.nlink > 1 || stat.size !== size) throw new Error('Invalid 7z file data');
      return { path, data: FS.readFile(fullPath) as Uint8Array<ArrayBuffer> };
    });
  } finally {
    clearSevenZipOutput(FS, '/out');
    FS.unlink('/archive.7z');
  }
}

function toDrawingFile(data: Uint8Array<ArrayBuffer>, name: string) {
  const extension = name.split('.').at(-1)?.toLowerCase();
  const type = extension === 'pdf' ? 'application/pdf' : extension === 'png' ? 'image/png'
    : /^jpe?g$/.test(extension ?? '') ? 'image/jpeg' : '';
  return new File([data], name, { type });
}

function drawingSize(name: string, bytes: number) {
  if (!bytes) throw new ImportError('图纸「' + name + '」是空文件，请重新选择。');
  if (bytes > MAX_DRAWING_BYTES) throw new ImportError('图纸「' + name + '」超过单张子图 20 MB 上限。');
}

export async function importAiQuoteSources(rawFiles: File[], options: ImportOptions = {}): Promise<ImportedDrawingBundle> {
  const sourcePaths = rawFiles.map(filePath);
  const folderPaths = new Set<string>();
  if (options.directoryCount === undefined) {
    for (const path of sourcePaths) {
      const parts = pathParts(path);
      ensureDirectoryDepth(parts.length - 1);
      for (let count = 1; count < parts.length; count++) folderPaths.add(parts.slice(0, count).join('/'));
    }
  }
  let entryCount = rawFiles.length + (options.directoryCount ?? folderPaths.size);
  ensureEntryLimit(entryCount);
  let expandedBytes = 0;
  const result: ImportedDrawingBundle = { files: [], suggestedProjectName: options.suggestedProjectName || '', skippedCount: 0, archiveCount: 0, warnings: [] };
  if (!result.suggestedProjectName) {
    result.suggestedProjectName = sourcePaths.find(path => /[\\/]/.test(path) && !ignoredPath(pathParts(path)))?.split(/[\\/]/)[0] ?? '';
  }

  async function collect(file: File, path: string, depth: number) {
    const parts = pathParts(path);
    if (ignoredPath(parts)) {
      if (!SUPPORTED_DRAWING_RE.test(file.name)) result.skippedCount++;
      return;
    }
    if (SUPPORTED_DRAWING_RE.test(file.name)) {
      drawingSize(file.name, file.size);
      result.files.push(file);
      return;
    }
    if (!SUPPORTED_ARCHIVE_RE.test(file.name)) {
      result.skippedCount++;
      return;
    }
    if (depth >= MAX_ARCHIVE_DEPTH) throw new ImportError('压缩包「' + file.name + '」超过 2 层嵌套上限。');
    if (file.size > MAX_ARCHIVE_BYTES) throw new ImportError('压缩包「' + file.name + '」超过单个压缩包 500 MB 上限。');
    if (!result.suggestedProjectName) result.suggestedProjectName = stem(file.name);
    result.archiveCount++;

    const keep: KeepEntry = ({ path, size, directory, encrypted }) => {
      ensureEntryLimit(++entryCount);
      if (encrypted) throw encryptedArchive();
      const parts = pathParts(path);
      ensureDirectoryDepth(parts.length - (directory ? 0 : 1));
      if (directory) return false;
      if (!Number.isSafeInteger(size) || size < 0) throw new Error('Invalid archive entry size');
      expandedBytes += size;
      if (expandedBytes > MAX_EXTRACTED_BYTES) throw new ImportError('本次解压的文件总大小超过 1 GB，请拆分压缩包后重试。');
      const name = parts.at(-1) ?? path;
      if (ignoredPath(parts) || (!SUPPORTED_DRAWING_RE.test(name) && !SUPPORTED_ARCHIVE_RE.test(name))) {
        if (!SUPPORTED_DRAWING_RE.test(name)) result.skippedCount++;
        return false;
      }
      if (SUPPORTED_DRAWING_RE.test(name)) drawingSize(name, size);
      if (SUPPORTED_ARCHIVE_RE.test(name) && size > MAX_ARCHIVE_BYTES) {
        throw new ImportError('压缩包「' + name + '」超过单个压缩包 500 MB 上限。');
      }
      return true;
    };

    let extracted: ExtractedEntry[];
    try {
      const bytes = await readBytes(file);
      if (/\.zip$/i.test(file.name)) extracted = extractZip(new Uint8Array(bytes), entryCount, keep);
      else if (/\.rar$/i.test(file.name)) extracted = await extractRar(bytes, keep);
      else extracted = await extractSevenZip(bytes, entryCount, keep);
    } catch (problem) {
      const details = String(problem instanceof Error && 'reason' in problem ? problem.reason : problem);
      if (problem instanceof ImportError) throw new ImportError('「' + file.name + '」' + problem.message);
      if (/password|encrypted/i.test(details)) throw new ImportError('「' + file.name + '」' + encryptedArchive().message);
      throw new ImportError('压缩包「' + file.name + '」已损坏或格式不受支持，请重新压缩后再试。');
    }
    for (const { path, data } of extracted) {
      await collect(toDrawingFile(data, pathParts(path).at(-1) ?? path), path, depth + 1);
    }
  }

  for (const [index, file] of rawFiles.entries()) await collect(file, sourcePaths[index], 0);
  result.files.sort((left, right) => left.name.localeCompare(right.name, 'zh-CN', { numeric: true }));
  if (!result.suggestedProjectName && result.files[0]) result.suggestedProjectName = stem(result.files[0].name);
  return result;
}

export type ProjectImportReason =
  | 'archive'
  | 'directory'
  | 'file_count'
  | 'total_size'
  | 'distinct_part_numbers';

const NON_PART_PREFIXES = new Set([
  'IMG', 'DSC', 'PXL', 'DCIM', 'PHOTO', 'PIC', 'SCAN', 'PAGE', 'P', 'FIG',
  'SCREENSHOT', 'WX', 'MMEXPORT', 'TEMP', 'TMP', 'FILE', 'DOC', 'DRAWING',
  'IMAGE', 'SNAP', 'CAPTURE', 'WECHAT',
]);

const PAGE_ONLY_RE = /^(?:p(?:age)?[-_.\s]?\d{1,3}|第?\d{1,3}页?|\d{1,3}|(?:正面|背面|反面|细节|局部|附件|附页|大图|小图|全图)\d*)$/i;

function extractDistinctPartCode(fileName: string): string | null {
  const base = stem(fileName).trim();
  if (!base) return null;

  const plusIdx = base.indexOf('+');
  if (plusIdx > 0) {
    const partNo = base.slice(0, plusIdx).trim();
    const rest = base.slice(plusIdx + 1).trim();
    if (partNo.length >= 3 && rest.length >= 1 && !PAGE_ONLY_RE.test(partNo)) {
      return partNo.toUpperCase();
    }
  }

  const numericMatch = base.match(/^(\d{6,})(?:[-_.\s]+|(?=[\u4e00-\u9fff]))(.+)$/);
  if (numericMatch) {
    const code = numericMatch[1];
    const rest = numericMatch[2].trim();
    if (!/^20[12]\d(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])/.test(code) && rest.length >= 1 && !PAGE_ONLY_RE.test(rest)) {
      return code;
    }
  }

  const alphaCodeMatch = base.match(/^([A-Za-z]{1,6}(?:[-_][A-Za-z0-9]{2,}|\d{3,}))(?:[-_.\s]+|(?=[\u4e00-\u9fff]))(.+)$/);
  if (alphaCodeMatch) {
    const code = alphaCodeMatch[1];
    const rest = alphaCodeMatch[2].trim();
    const prefix = code.match(/^[A-Za-z]+/)?.[0].toUpperCase() ?? '';
    if (!NON_PART_PREFIXES.has(prefix) && /\d/.test(code) && rest.length >= 1 && !PAGE_ONLY_RE.test(rest)) {
      return code.toUpperCase();
    }
  }

  return null;
}

export function detectProjectImportIntent(
  rawFiles: File[],
  options: Pick<ImportOptions, 'hasDirectory'> = {},
  existingFiles: File[] = [],
): ProjectImportReason | null {
  if (options.hasDirectory || rawFiles.some(file => /[\\/]/.test(filePath(file)))) {
    return 'directory';
  }
  const combined = [...existingFiles, ...rawFiles];
  if (combined.some(file => SUPPORTED_ARCHIVE_RE.test(file.name))) {
    return 'archive';
  }
  const drawings = combined.filter(isAiQuoteDrawing);
  if (drawings.length > 5) {
    return 'file_count';
  }
  const totalBytes = drawings.reduce((sum, file) => sum + file.size, 0);
  if (drawings.length > 1 && totalBytes > MAX_DRAWING_BYTES) {
    return 'total_size';
  }
  if (drawings.length >= 2) {
    const partCodes = drawings
      .map(file => extractDistinctPartCode(file.name))
      .filter((code): code is string => Boolean(code));
    if (partCodes.length >= 2 && new Set(partCodes).size >= 2) {
      return 'distinct_part_numbers';
    }
  }
  return null;
}

export function projectImportReasonText(reason: ProjectImportReason): string {
  switch (reason) {
    case 'archive':
      return '检测到压缩包';
    case 'directory':
      return '检测到文件夹';
    case 'file_count':
      return '检测到超过 5 份图纸';
    case 'total_size':
      return '检测到多份图纸总大小超过 20 MB';
    case 'distinct_part_numbers':
      return '检测到多款不同图号子图';
  }
}

export function drawingImportMessage(bundle: ImportedDrawingBundle) {
  const details = [
    bundle.suggestedProjectName && (bundle.archiveCount > 0 || bundle.skippedCount > 0) ? '来自「' + bundle.suggestedProjectName + '」' : '',
    bundle.skippedCount ? '跳过 ' + bundle.skippedCount + ' 个非图纸文件' : '',
  ].filter(Boolean);
  return '已导入 ' + bundle.files.length + ' 份图纸' + (details.length ? '（' + details.join('，') + '）' : '') + '。';
}
