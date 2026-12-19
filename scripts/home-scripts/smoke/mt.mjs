// スレッドありの wasm を node で読み込み、ページと同じメモリの形で instantiate → _initialize → dv_real_mt まで
import fs from 'node:fs';
import { WASI } from 'node:wasi';
const bytes = fs.readFileSync(process.argv[2]);
const mod = await WebAssembly.compile(bytes);
const memory = new WebAssembly.Memory({ initial: 256, maximum: 65536, shared: true });
const wasi = new WASI({ version: 'preview1', args: [], env: {}, returnOnExit: true });
const imports = { env: { memory }, wasi_snapshot_preview1: wasi.wasiImport };
for (const im of WebAssembly.Module.imports(mod)) {
  if (im.kind !== 'function') continue;
  imports[im.module] ??= {};
  imports[im.module][im.name] ??= (...a) => 0;
}
const inst = await WebAssembly.instantiate(mod, imports);
wasi.initialize({ exports: { ...inst.exports, memory } });
const x = inst.exports;
console.log('exports:', Object.keys(x).length, 'dv_real_mt:', typeof x.dv_real_mt, 'dv_real_run:', typeof x.dv_real_run, 'wasi_thread_start:', typeof x.wasi_thread_start);
x.dv_real_mt();
console.log('instantiate・_initialize・dv_real_mt: OK');
