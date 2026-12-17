import { copyFileSync, existsSync, mkdirSync, statSync } from 'node:fs';
import { resolve } from 'node:path';

const assets = [
  ['node-unrar-js/esm/js/unrar.wasm', 'unrar.wasm'],
  ['7z-wasm/7zz.wasm', '7zz.wasm'],
  ['7z-wasm/7zz.es6.js', '7zz.es6.js'],
];
const output = resolve('public/ai-quote-archive');

for (const [packagePath, name] of assets) {
  const source = resolve('node_modules', packagePath);
  if (!existsSync(source)) {
    console.error(`[ai-quote-archive] 缺少 ${source}，请先执行 npm install`);
    process.exit(1);
  }
  const target = resolve(output, name);
  const original = statSync(source);
  const existing = existsSync(target) ? statSync(target) : null;
  if (existing?.size === original.size && existing.mtimeMs >= original.mtimeMs) continue;
  mkdirSync(output, { recursive: true });
  copyFileSync(source, target);
  console.log(`[ai-quote-archive] 已复制 ${name}`);
}
