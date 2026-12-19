// dexvm.js — DexVM の Web 版（dexvm.wasm）を動かす（ブラウザでも bun/node でも）
"use strict";

// ページの主スレッドで何に時間を使ったか（step63。20 秒ごとのログ「時間の使い方」に出す）
//   add(名前, ms): 1 回分を足す。line(): 多い順に並べた文を返して、数え直す。slow: いちばん長かった 1 回の中身
var DexBusy = {
  m: new Map(), slow: null,
  add(name, ms, info) {
    let e = this.m.get(name); if (!e) { e = { n: 0, ms: 0, max: 0 }; this.m.set(name, e); }
    e.n++; e.ms += ms; if (ms > e.max) e.max = ms;
    if (info !== undefined && (!this.slow || ms > this.slow.ms)) this.slow = { name, ms, info };
  },
  total() { let t = 0; for (const e of this.m.values()) t += e.ms; return t; },
  line(top) {
    const a = [...this.m.entries()].filter(([, e]) => e.ms >= 1).sort((x, y) => y[1].ms - x[1].ms).slice(0, top || 10);
    const s = a.map(([k, e]) => k + " " + e.n + " 回 " + Math.round(e.ms) + " ms（最長 " + Math.round(e.max) + "）").join("・");
    const w = this.slow ? "。いちばん長かった 1 回: " + this.slow.name + " " + Math.round(this.slow.ms) + " ms（" + this.slow.info + "）" : "";
    this.m.clear(); this.slow = null;
    return s + w;
  }
};

class DexVMWeb {
  // 速くする（JIT）のを使うか。まだ試しなので、ページの ?jit=1 の時だけ使う（?jit=2 は変えたメソッドを書き出す）
  static JIT = false;
  constructor() { this.inst = null; this.mem = null; this.dec = new TextDecoder(); this.onOutput = null; }
  u8() { return new Uint8Array(this.mem.buffer); }
  dv() { return new DataView(this.mem.buffer); }

  wasi() {
    const self = this, ok = 0, EBADF = 8, ENOENT = 44, ESPIPE = 70;
    return {
      args_get: () => ok,
      args_sizes_get: (pc, ps) => { const d = self.dv(); d.setUint32(pc, 0, true); d.setUint32(ps, 0, true); return ok; },
      environ_get: () => ok,
      environ_sizes_get: (pc, ps) => { const d = self.dv(); d.setUint32(pc, 0, true); d.setUint32(ps, 0, true); return ok; },
      clock_res_get: (id, p) => { self.dv().setBigUint64(p, 1000n, true); return ok; },
      clock_time_get: (id, prec, p) => {
        const ns = id === 0 ? BigInt(Date.now()) * 1000000n : BigInt(Math.round(performance.now() * 1e6));
        self.dv().setBigUint64(p, ns, true); return ok;
      },
      fd_close: () => ok,
      fd_fdstat_get: (fd, p) => { if (fd > 2) return EBADF; const d = self.dv(); d.setUint8(p, 2); d.setUint16(p + 2, 0, true); d.setBigUint64(p + 8, 0n, true); d.setBigUint64(p + 16, 0n, true); return ok; },
      fd_prestat_get: () => EBADF,
      fd_prestat_dir_name: () => EBADF,
      sched_yield: () => ok,
      fd_read: (fd, iovs, n, pread) => { self.dv().setUint32(pread, 0, true); return ok; },
      fd_seek: () => ESPIPE,
      fd_write: (fd, iovs, n, pw) => {
        const d = self.dv(); let total = 0, s = "";
        for (let k = 0; k < n; k++) {
          const ptr = d.getUint32(iovs + k * 8, true), len = d.getUint32(iovs + k * 8 + 4, true);
          s += self.dec.decode(self.u8().slice(ptr, ptr + len)); total += len;
        }
        self.emit(s); d.setUint32(pw, total, true); return ok;
      },
      path_open: () => ENOENT,
      poll_oneoff: (i, o, n, pn) => { self.dv().setUint32(pn, 0, true); return ok; },
      proc_exit: (code) => { throw new Error("dexvm が終了しました: " + code); },
      random_get: (p, len) => { const b = new Uint8Array(len); crypto.getRandomValues(b); self.u8().set(b, p); return ok; },
    };
  }

  emit(s) { (this.onOutput || (t => (typeof process !== 'undefined' ? process.stdout.write(t) : console.log(t))))(s); }

  async load(wasmBytes, opts) {
    const mod = await WebAssembly.compile(wasmBytes);
    this.mem = new WebAssembly.Memory({ initial: 256, maximum: 65536 });
    this.inst = await WebAssembly.instantiate(mod, { wasi_snapshot_preview1: this.wasi(), env: { memory: this.mem }, dexvm: { net: (a, b, c, d) => this.net(a, b, c, d), measure: (i, w, h) => (this.measureHook ? this.measureHook(i, w, h) : -1), media: (o, i, p, n, a, b) => (this.mediaHook ? this.mediaHook(o, i, p, n, a, b) : -1), sysfile: (p, n, l) => this.sysfile(p, n, l), present: w => { if (this.presentHook) this.presentHook(w); }, jit: DexVMWeb.jitImport(() => this.mem, s => this.emit(s), () => this.x) } });
    this.x = this.inst.exports;
    this.x._initialize();
    // Go 版（メモリの少ない端末）としてアプリに見せる（ページの ?go=1。VM を作る前に決める）
    if (this.x.dv_lowram) { this.x.dv_lowram(DexVMWeb.LOWRAM ? 1 : 0); if (DexVMWeb.LOWRAM) this.emit("[dexvm] Go 版（メモリの少ない端末）としてアプリに見せます: Java の上限 128MB・ro.config.low_ram = true\n"); }
    if (opts && opts.real) this.x.dv_real();   // 本物モードは VM を作る前に決める
    this.x.dv_create();
    if (DexVMWeb.JIT !== true && this.x.dv_jit) this.x.dv_jit(DexVMWeb.JIT === false ? 0 : DexVMWeb.JIT | 0);
    // .so の速くした版が、wasm に直せない NEON 命令を 1 つだけ解釈に頼めるようにする（step64）
    if (this.x.dv_jit_helper && this.x.dv_arm_vec) this.x.dv_jit_helper(1);
  }

  // 速くする（JIT.swift）: Swift が書いた wasm（メモリの p から n バイト）を Module にして動かす。
  // 番号ごとに一度だけ作る。返り値は wasm の答え（-1 = return・それ以外は Swift が読む）。作れなければ -2
  static jitImport(getMem, emit, getX) {
    const fns = new Map();
    let failed = 0;
    return (id, p, n, fp, scr, entry) => {
      let f = fns.get(id);
      if (f === undefined) {
        try {
          const bytes = new Uint8Array(getMem().buffer, p >>> 0, n).slice();
          f = new WebAssembly.Instance(new WebAssembly.Module(bytes), { e: { m: getMem(), h: getX && getX() ? getX().dv_arm_vec : undefined } }).exports.f;
        } catch (e) {
          f = null;
          if (failed++ < 5) emit("[dexvm] 速くした版を作れません（" + id + "）: " + e + "\n");
        }
        fns.set(id, f);
      }
      return f ? f(fp, scr, entry) : -2;
    };
  }

  // インターネット: Java → Swift → ここ → アプリ（dexvm://app/net/<頼み>）。同期 XHR なので返事まで待つ
  net(reqPtr, reqLen, bodyPtr, bodyLen) {
    const req = this.dec.decode(this.u8().slice(reqPtr >>> 0, (reqPtr >>> 0) + reqLen));
    const body = bodyLen > 0 ? this.u8().slice(bodyPtr >>> 0, (bodyPtr >>> 0) + bodyLen) : null;
    let status = 0, bytes = null;
    if (this.netHook) { [status, bytes] = this.netHook(req, body); }
    else if (typeof XMLHttpRequest !== 'undefined') {
      try {
        const x = new XMLHttpRequest();
        x.open('POST', 'net/' + req, false);
        x.overrideMimeType('text/plain; charset=x-user-defined');
        x.send(body || '');
        status = x.status || 503;
        const t = x.responseText || '';
        bytes = new Uint8Array(t.length);
        for (let i = 0; i < t.length; i++) bytes[i] = t.charCodeAt(i) & 255;
      } catch (e) { status = 503; bytes = new TextEncoder().encode('通信できません: ' + e); }
    } else { status = 501; bytes = new TextEncoder().encode('ネットはありません'); }
    if (bytes && bytes.length) {
      const p = this.x.dv_net_buf(bytes.length) >>> 0;
      this.u8().set(bytes, p);
    }
    return status | 0;
  }

  // 本物モード: 端末のファイル（/system/… /apex/…）を読む。list = 1 ならフォルダの中身（名前 TAB 大きさ の行）
  sysfile(p, n, list) {
    const path = this.dec.decode(this.u8().slice(p >>> 0, (p >>> 0) + n));
    const b = this.sysfileHook ? this.sysfileHook(path, list === 1, list) : null;
    if (!b) return -1;
    if (b.length) { const q = this.x.dv_net_buf(b.length) >>> 0; this.u8().set(b, q); }
    return b.length;
  }
  str(s) { this.put(new TextEncoder().encode(s)); }

  put(bytes) { const p = this.x.dv_in(bytes.length) >>> 0; this.u8().set(bytes, p); }
  flush() {
    const n = this.x.dv_out_len();
    if (n > 0) { const p = this.x.dv_out_ptr() >>> 0; this.emit(this.dec.decode(this.u8().slice(p, p + n))); this.x.dv_out_clear(); }
  }
  addLib(bytes) { this.put(bytes); const r = this.x.dv_add_lib(); this.flush(); return r; }
  addDex(bytes) { this.put(bytes); const r = this.x.dv_add_dex(); this.flush(); return r === 1; }
  runMain(cls) { this.put(new TextEncoder().encode(cls)); this.x.dv_run_main(); this.flush(); }
}

if (typeof module !== 'undefined') module.exports = DexVMWeb;
