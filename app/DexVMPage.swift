// このファイルは tools/mkpage.py が web/ から作ります（手で直さない）

enum DexVMPage {
    static let html = #"""
<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no">
<style>
html, body { height:100%; margin:0; }
body { background:#1b1b1b; color:#9f9; font:13px Menlo, monospace; display:flex; gap:10px; padding:8px; box-sizing:border-box; }
#phone { flex:0 0 auto; width:400px; max-width:60%; height:100%; display:none; flex-direction:column; background:#fafafa;
         border-radius:14px; overflow:hidden; box-shadow:0 0 0 6px #333; position:relative;
         font:14px -apple-system, "Hiragino Sans", sans-serif; color:rgba(0,0,0,.87); }
#bar { flex:0 0 auto; background:#3f51b5; color:#fff; font-size:20px; font-weight:500; padding:0 4px 0 16px; min-height:56px; box-shadow:0 2px 4px rgba(0,0,0,.25);
       display:flex; align-items:center; gap:4px; z-index:1; }
#bar button { background:none; border:none; color:#fff; font-size:20px; min-width:44px; height:44px; border-radius:22px; cursor:pointer; padding:0 8px; }
#bar button:active { background:rgba(255,255,255,.2); }
#bar button img { width:24px; height:24px; display:block; margin:auto; }
#bar button.act { font:500 14px -apple-system, "Hiragino Sans", sans-serif; text-transform:uppercase; }
#bar button:disabled { opacity:.4; }
#up { margin-left:-12px; }
#tt { flex:1 1 auto; min-width:0; display:flex; flex-direction:column; }
#title { white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
#sub { font-size:14px; font-weight:400; opacity:.8; }
.dlg { position:absolute; inset:0 0 44px 0; background:rgba(0,0,0,.4); display:flex; align-items:center; justify-content:center; z-index:5; }
.dlgbox { background:#fff; border-radius:4px; width:85%; max-width:360px; max-height:80%; overflow:auto; box-shadow:0 8px 24px rgba(0,0,0,.4); display:flex; flex-direction:column; }
.dlgbox > .root { min-height:0; }
.menuov { position:absolute; inset:0 0 44px 0; z-index:6; }
.menubox { position:absolute; right:6px; top:6px; background:#fff; border-radius:4px; min-width:180px; box-shadow:0 4px 16px rgba(0,0,0,.35); padding:8px 0; }
.menuitem { padding:12px 16px; font-size:16px; cursor:pointer; display:flex; justify-content:space-between; gap:16px; }
.menuitem:active { background:rgba(0,0,0,.08); }
.menuitem.disabled { opacity:.4; }
#screen { flex:1 1 auto; overflow:auto; display:flex; flex-direction:column; position:relative; }
#nav { flex:0 0 auto; height:44px; background:#111; display:flex; justify-content:space-around; align-items:center; }
#nav button { background:none; border:none; color:#eee; font-size:22px; width:64px; height:40px; border-radius:20px; cursor:pointer; }
#nav button:active { background:rgba(255,255,255,.15); }
#ended { position:absolute; inset:0; background:rgba(250,250,250,.96); display:none; flex-direction:column; align-items:center; justify-content:center; gap:16px; color:#555; font-size:16px; }
#ended button { font-size:15px; padding:10px 20px; border-radius:20px; border:none; background:#3f51b5; color:#fff; }
#toasts { position:absolute; left:0; right:0; bottom:40px; display:flex; flex-direction:column; align-items:center; gap:6px; pointer-events:none; }
.toast { background:rgba(60,60,60,.92); color:#fff; padding:10px 18px; border-radius:20px; font-size:14px; max-width:80%; transition:opacity .4s; }
#side { flex:1 1 auto; min-width:0; overflow:auto; }
#st { color:#ff8; margin-bottom:4px; }
#copylog { float:right; position:sticky; top:0; margin:0 0 4px 8px; padding:6px 14px; border:0; border-radius:8px; background:#3ddc84; color:#06210f; font:inherit; font-weight:700; }
pre { white-space:pre-wrap; word-break:break-all; margin:0; }
/* View */
.v { box-sizing:border-box; }
.gone { display:none !important; }
.LinearLayout { display:flex; flex-direction:row; }
.FrameLayout, .ViewGroup { display:grid; grid-template-rows:minmax(0,1fr); grid-template-columns:minmax(0,1fr); } .FrameLayout > *, .ViewGroup > * { grid-area:1 / 1; }
.ScrollView { overflow:auto; }
.TextView { font-size:14px; white-space:pre-wrap; overflow-wrap:anywhere; }
button.Button { font:500 14px -apple-system, "Hiragino Sans", sans-serif; text-transform:uppercase; background:#e0e0e0; color:rgba(0,0,0,.87);
  border:none; border-radius:2px; min-height:40px; min-width:64px; padding:8px 12px; margin:4px; box-shadow:0 1px 3px rgba(0,0,0,.3); cursor:pointer; }
button.Button:active { filter:brightness(.85); box-shadow:0 3px 6px rgba(0,0,0,.35); }
button.Button.disabled { opacity:.4; }
.ListView { display:flex; flex-direction:column; overflow:auto; }
.ListView > * { flex-shrink:0; }
.ListView > * + * { border-top:1px solid rgba(0,0,0,.12); }
.ListView > [data-clk="1"]:active { background:rgba(0,0,0,.08); }
textarea.EditText { font:17px -apple-system, "Hiragino Sans", sans-serif; border:none; border-bottom:2px solid var(--primary,#3f51b5); background:transparent;
  padding:8px 4px; outline:none; min-width:0; resize:none; }
[data-lclk="1"] { -webkit-user-select:none; user-select:none; -webkit-touch-callout:none; }
input.EditText { font:18px -apple-system, "Hiragino Sans", sans-serif; border:none; border-bottom:2px solid var(--primary,#3f51b5); background:transparent;
  padding:8px 4px; outline:none; min-width:0; }
[data-clk="1"]:not(button) { cursor:pointer; }
.jl { position:relative; overflow:hidden; }
.dexvideo { display:block; width:100%; height:100%; object-fit:contain; background:#000; pointer-events:none; }
.cvhost { position:relative; overflow:hidden; min-width:0; min-height:0; isolation:isolate; }
.cvhost > canvas.cv { position:absolute; left:0; top:0; pointer-events:none; z-index:-1; }
[data-touch="1"] { touch-action:none; -webkit-user-select:none; user-select:none; }
.ImageView { position:relative; display:flex; align-items:center; justify-content:center; overflow:hidden; }
img.src { display:block; pointer-events:none; -webkit-user-drag:none; }
button.Button > img.src { margin:auto; }
button.Button.flat { box-shadow:none; }
.ConstraintLayout { position:relative; display:block; }
/* Material */
button.Button.mbtn { background:var(--primary,#6200ee); color:#fff; border-radius:4px; box-shadow:0 1px 3px rgba(0,0,0,.3); letter-spacing:.06em; }
button.Button.mbtn.outlined { background:transparent; color:var(--primary,#6200ee); border:1px solid rgba(0,0,0,.2); box-shadow:none; }
button.Button.mbtn.textbtn { background:transparent; color:var(--primary,#6200ee); box-shadow:none; }
button.Button.fab { position:relative; z-index:5; width:56px; height:56px; min-width:0; border-radius:50%; padding:0; background:var(--accent,#03dac5);
  box-shadow:0 3px 6px rgba(0,0,0,.35); display:flex; align-items:center; justify-content:center; }
button.Button.fab > img.src { width:24px !important; height:24px !important; }
.card { background:#fff; border-radius:6px; box-shadow:0 1px 3px rgba(0,0,0,.25); overflow:hidden; }
label.chip { display:inline-flex; border-radius:16px; background:#e0e0e0; padding:0 12px; min-height:32px; margin:4px; }
label.chip > input { display:none; }
label.chip:has(input:checked) { background:var(--primary,#6200ee); color:#fff; }
.chips { flex-wrap:wrap; }
.ListView.rv-h { flex-direction:row; overflow-x:auto; overflow-y:hidden; }
.ListView.rv-h > * { flex-shrink:0; }
.ListView[class*="rv-g"] { display:grid; align-content:start; }
.rv-g1 { grid-template-columns:repeat(1,minmax(0,1fr)); } .rv-g2 { grid-template-columns:repeat(2,minmax(0,1fr)); }
.rv-g3 { grid-template-columns:repeat(3,minmax(0,1fr)); } .rv-g4 { grid-template-columns:repeat(4,minmax(0,1fr)); }
.rv-g5 { grid-template-columns:repeat(5,minmax(0,1fr)); } .rv-g6 { grid-template-columns:repeat(6,minmax(0,1fr)); }
.ListView.rv:not(.rv-div) > * + * { border-top:none; }
.ListView.rv-div > * + * { border-top:1px solid rgba(0,0,0,.12); }
label.CheckBox, label.RadioButton, label.Switch { display:flex; align-items:center; gap:8px; font-size:14px; min-height:40px; cursor:pointer;
  -webkit-user-select:none; user-select:none; }
label > input { width:20px; height:20px; margin:0; accent-color:var(--accent,#ff4081); pointer-events:none; flex:0 0 auto; }
label.Switch > input { appearance:none; -webkit-appearance:none; width:36px; height:14px; border-radius:7px; background:#bbb; position:relative; order:2; margin-left:auto; }
label.Switch > input::after { content:''; position:absolute; top:-3px; left:-2px; width:20px; height:20px; border-radius:50%; background:#f1f1f1;
  box-shadow:0 1px 3px rgba(0,0,0,.4); transition:left .15s; }
label.Switch > input:checked { background:var(--accent,#ff4081); opacity:.9; }
label.Switch > input:checked::after { left:18px; background:#fff; }
</style></head>
<body>
<div id="phone"><div id="bar"><button id="up" style="display:none" title="戻る">←</button><div id="tt"><span id="title">…</span><span id="sub" style="display:none"></span></div><span id="acts"></span><button id="more" style="display:none" title="メニュー">⋮</button></div><div id="screen"></div><div id="toasts"></div>
  <div id="ended"><span id="endedText">アプリが終わりました</span><button onclick="location.reload()">もう一度ひらく</button></div>
  <div id="nav"><button id="back" title="戻る">◀</button><button onclick="location.reload()" title="ひらき直す">●</button></div></div>
<div id="side"><button id="copylog" type="button">ログをコピー</button><div id="st">読み込み中…</div><pre id="out"></pre></div>
<script>
// ログ（上の 1 行と下の全部）をワンタップでコピー。clipboard が使えない所では選んで copy
(() => {
  const b = document.getElementById('copylog');
  b.addEventListener('click', async () => {
    // ログの後ろに、画面の作り（部品の種類・番号・場所・大きさ・文字）も付ける（iPad で見えないときの手がかり）
    const dump = [], scr = document.getElementById('screen'), sr = scr ? scr.getBoundingClientRect() : null;
    const walk = (el, d) => {
      if (dump.length > 600 || !el.classList || !el.classList.contains('v')) return;
      const r = el.getBoundingClientRect(), cs = getComputedStyle(el);
      const kids = [...el.children].filter(c => c.classList && c.classList.contains('v'));
      const txt = kids.length ? '' : (el.value || el.textContent || '').replace(/\s+/g, ' ').slice(0, 24);
      const img = el.querySelector(':scope > img') ? ' img' : '';
      dump.push(' '.repeat(d) + el.dataset.kind + '#' + el.dataset.id + ' ' + Math.round(r.x - sr.x) + ',' + Math.round(r.y - sr.y) + ' ' + Math.round(r.width) + 'x' + Math.round(r.height)
        + (cs.display === 'none' ? ' 隠' : '') + (cs.visibility === 'hidden' ? ' 不可視' : '') + (+cs.opacity < 1 ? ' a' + cs.opacity : '') + img + (txt ? ' 「' + txt + '」' : ''));
      if (cs.display !== 'none') for (const c of kids) walk(c, d + 1);
    };
    if (scr) for (const c of scr.children) walk(c, 0);
    // 本物モード: 窓（canvas）の場所・重なり・中の色と、描く係の様子
    try {
      if (scr && window.dexReal) {
        for (const el of scr.querySelectorAll('[data-win]')) {
          const r = el.getBoundingClientRect(), cs = getComputedStyle(el);
          let line = '窓 ' + el.dataset.win + ' ' + el.tagName.toLowerCase() + ' ' + Math.round(r.x - sr.x) + ',' + Math.round(r.y - sr.y) + ' ' + Math.round(r.width) + 'x' + Math.round(r.height)
            + ' z' + cs.zIndex + (cs.display === 'none' ? ' 隠' : '') + (+cs.opacity < 1 ? ' a' + cs.opacity : '') + (el.style.background ? ' 色 ' + el.style.background : '');
          if (el.tagName === 'CANVAS') {
            line += ' 画素 ' + el.width + 'x' + el.height;
            try {
              const c = el.getContext('2d'), pts = [];
              for (const [fx, fy] of [[0.5, 0.03], [0.1, 0.3], [0.5, 0.5], [0.9, 0.7], [0.5, 0.95]]) {
                const d = c.getImageData(Math.floor(el.width * fx), Math.floor(el.height * fy), 1, 1).data;
                pts.push(((d[3] << 24 >>> 0) + (d[0] << 16) + (d[1] << 8) + d[2]).toString(16).padStart(8, '0'));
              }
              line += ' 色 ' + pts.join(' ');
            } catch (e) { line += ' 色が読めない: ' + e; }
          }
          dump.push(line);
        }
        if (window.dexReal.gfx && window.dexReal.gfx.report) dump.push(...window.dexReal.gfx.report());
        // いちばん多く描いた窓の、最後の 1 回分の命令を全部（原因を調べるため。長いときは 4 万字まで）
        const g = window.dexReal.gfx;
        if (g && g.surfaces) {
          let best = null;
          for (const [id, sf] of g.surfaces) if (id < 1000 && sf.lastRec && (!best || (g.frames.get(id) || 0) > (g.frames.get(best[0]) || 0))) best = [id, sf];
          if (best) {
            const all = best[1].lastRec.join(' | ').replace(/[\u001d-\u001f]/g, ' ');
            dump.push('=== 窓 ' + best[0] + ' の最後の命令（' + best[1].lastRec.length + ' 個・' + all.length + ' 字）===');
            for (let i = 0; i < Math.min(all.length, 40000); i += 200) dump.push(all.slice(i, i + 200));
          }
        }
      }
    } catch (e) { dump.push('（窓の様子が読めない: ' + e + '）'); }
    const text = document.getElementById('st').textContent + '\n\n' + document.getElementById('out').textContent + '\n\n=== 画面 ===\n' + dump.join('\n');
    let ok = false;
    try { if (navigator.clipboard && window.isSecureContext) { await navigator.clipboard.writeText(text); ok = true; } } catch (_) {}
    if (!ok) {
      const t = document.createElement('textarea');
      t.value = text; t.setAttribute('readonly', ''); t.style.cssText = 'position:fixed;left:-9999px;top:0;font-size:16px';
      document.body.appendChild(t); t.focus(); t.select(); t.setSelectionRange(0, text.length);
      try { ok = document.execCommand('copy'); } catch (_) {}
      t.remove();
    }
    b.textContent = ok ? 'コピーしました' : 'コピーできませんでした';
    setTimeout(() => { b.textContent = 'ログをコピー'; }, 1500);
  });
})();
</script>
<script>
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

// android.js — DexVM の「画面の命令」を HTML の部品にする（View 1 つ = 部品 1 つ）
"use strict";

class DroidUI {
  constructor(vm, screen, titleEl, toastEl) {
    this.vm = vm; this.screen = screen; this.titleEl = titleEl; this.toastEl = toastEl;
    this.els = new Map();     // id → 部品
    this.timer = null;
    this.saved = new Map();   // 保存した文字（名前 → 中身）
    this.onSave = null;       // 保存した文字が変わったら呼ぶ（全体の文字を渡す）
    this.onFinish = null;     // アプリが終わったら呼ぶ
    this.longFired = false;
    this.q = []; this.waiting = false;   // 画面の命令の行列（画像の読み込みを待つことがある）
    this.imgs = new Map();    // 画像の印 → { img, ready, p }
    this.bitmaps = new Map(); // Bitmap の番号 → { cv, ctx, depth }
    this.changedBm = new Set();
    this.lastDraw = new Map();// View の番号 → 最後に描いた命令
    this.raf = false;
    this.dialogs = new Map();  // 部品の番号 → ダイアログの覆い
    this.menuItems = [];
    // 題名の帯: ← と ⋮ とメニューの項目
    const bar = titleEl.closest('#bar') || titleEl.parentElement;
    this.bar = bar;
    this.upBtn = bar.querySelector('#up'); this.moreBtn = bar.querySelector('#more');
    this.acts = bar.querySelector('#acts'); this.subEl = bar.querySelector('#sub');
    if (this.upBtn) this.upBtn.onclick = () => { this.vm.x.dv_menu(-2); this.after(); };
    if (this.moreBtn) this.moreBtn.onclick = () => { this.vm.x.dv_menu(-1); this.after(); };
    this.touchEl = null;
    // 本物の layout（Layout.swift）: Java がページで部品を測る
    vm.measureHook = (id, ws, hs) => this.measure(id, ws, hs);
    // 動画・音（MediaCodec・AudioTrack → WebCodecs・Web Audio。media.js）
    if (typeof DexMediaHost !== 'undefined') { this.media = new DexMediaHost(this); vm.mediaHook = (o, i, p, n, a, b) => this.media.call(o, i, p, n, a, b); }
    this.ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(es => { for (const e of es) this.resized(e.target); this.after(); }) : null;
    window.addEventListener('resize', () => this.solveCL());
    // タッチ（onTouchEvent・OnTouchListener のある部品）
    const pos = (el, e) => { const r = el.getBoundingClientRect(); return [(e.clientX - r.left) * 2, (e.clientY - r.top) * 2]; };
    screen.addEventListener('pointerdown', e => {
      this.downTgt = e.target;   // 押した部品（親がタッチを捕まえても、クリックはここから探す）
      let el = e.target;
      while (el && el !== screen && el.dataset.touch !== '1') el = el.parentElement;
      if (!el || el === screen) return;
      const [x, y] = pos(el, e);
      if (this.vm.x.dv_touch(+el.dataset.id, 0, x, y) === 1) {
        this.touchEl = el; this.touchPtr = e.pointerId;
        try { el.setPointerCapture(e.pointerId); } catch (_) {}
        e.preventDefault();
      }
      this.after();
    });
    const tmove = (e, act) => {
      const el = this.touchEl; if (!el || e.pointerId !== this.touchPtr) return;
      const [x, y] = pos(el, e);
      this.vm.x.dv_touch(+el.dataset.id, act, x, y);
      if (act !== 2) this.touchEl = null;
      e.preventDefault();
      this.after();
    };
    screen.addEventListener('pointermove', e => tmove(e, 2));
    screen.addEventListener('pointerup', e => tmove(e, 1));
    screen.addEventListener('pointercancel', e => tmove(e, 3));
    screen.addEventListener('click', e => this.onClick(e), true);
    // 長押し（0.5 秒）
    let lt = null;
    const cancel = () => { if (lt) { clearTimeout(lt); lt = null; } };
    screen.addEventListener('pointerdown', e => {
      cancel(); this.longFired = false;
      let el = e.target;
      while (el && el !== screen && el.dataset.lclk !== '1') el = el.parentElement;
      if (!el || el === screen) return;
      lt = setTimeout(() => {
        lt = null;
        const r = this.vm.x.dv_long_click(+el.dataset.id);
        if (r === 1) { this.longFired = true; if (navigator.vibrate) navigator.vibrate(20); }
        this.after();
      }, 500);
    });
    for (const ev of ['pointerup', 'pointercancel', 'pointerleave', 'scroll']) screen.addEventListener(ev, cancel, true);
    screen.addEventListener('contextmenu', e => e.preventDefault());
    // 入力欄の Enter（ソフトキーボードの「検索」「完了」も同じ）→ アプリの OnEditorActionListener
    screen.addEventListener('keydown', e => {
      const t = e.target;
      if (e.key !== 'Enter' || e.isComposing || !t || t.tagName !== 'INPUT' || t.dataset.enter !== '1') return;
      e.preventDefault();
      this.vm.put(new TextEncoder().encode(t.value)); this.vm.x.dv_set_text(+t.dataset.id);
      this.vm.x.dv_editor_action(+t.dataset.id); this.after();
    });
    screen.addEventListener('input', e => {
      const id = e.target.dataset && e.target.dataset.id;
      if (id) { this.vm.put(new TextEncoder().encode(e.target.value)); this.vm.x.dv_set_text(+id); }
    });
  }

  // Swift を呼んだあと: 画面の命令を読んで反映し、時間が来たタイマーを動かし、次のタイマーを掛ける
  after() {
    this.drain();
    if (this.timer) { clearTimeout(this.timer); this.timer = null; }
    const next = this.vm.x.dv_tick();
    this.drain();
    if (next >= 0) this.timer = setTimeout(() => { this.timer = null; this.after(); }, Math.max(next, 4));
    // 描き直し（onDraw）は、次の画面の書きかえに合わせて
    if (!this.raf && this.vm.x.dv_dirty() > 0) {
      this.raf = true;
      requestAnimationFrame(() => { this.raf = false; this.vm.x.dv_frame(); this.after(); });
    }
  }
  drain() {
    const x = this.vm.x, n = x.dv_ui_len();
    if (n > 0) {
      const p = x.dv_ui_ptr() >>> 0;
      const text = this.vm.dec.decode(this.vm.u8().slice(p, p + n));
      x.dv_ui_clear();
      for (const line of text.split('\n')) if (line) this.q.push(line.split('\t').map(s => s.replace(/\\(.)/g, (m, c) => c === 'n' ? '\n' : c === 't' ? '\t' : c)));
      this.run();
    }
    this.vm.flush();
  }
  // 命令を順に反映する。Bitmap に描く命令で画像がまだ読めていなければ、読めるまで待つ
  run() {
    while (this.q.length && !this.waiting) {
      const a = this.q[0];
      if (a[0] === 'd' && a[1][0] === 'b') {
        const p = this.pendingImage(a[2]);
        if (p) { this.waiting = true; p.then(() => { this.waiting = false; this.run(); }); return; }
      }
      this.q.shift();
      this.apply(a);
    }
    for (const id of this.changedBm) {
      const url = this.bitmaps.get(id).cv.toDataURL();
      for (const im of this.screen.ownerDocument.querySelectorAll(`img[data-bm="${id}"]`)) im.src = url;
    }
    this.changedBm.clear();
    this.solveCL();
  }

  // MARK: ConstraintLayout（決まりに合わせて、子の場所と大きさを決める。内側の ConstraintLayout から先に）
  solveCL() {
    const all = [...this.screen.querySelectorAll('.ConstraintLayout')];
    for (const o of this.dialogs ? this.dialogs.values() : []) if (o.querySelectorAll) all.push(...o.querySelectorAll('.ConstraintLayout'));
    for (const p of all.reverse()) this.solveOne(p);
  }

  solveOne(p) {
    const cs = getComputedStyle(p);
    const pl = parseFloat(cs.paddingLeft) || 0, pt = parseFloat(cs.paddingTop) || 0;
    const pr = parseFloat(cs.paddingRight) || 0, pb = parseFloat(cs.paddingBottom) || 0;
    const W = p.clientWidth - pl - pr;
    const wrapH = p.lp && p.lp[1] === -2 && !p.classList.contains('root');
    const kids = [...p.children].filter(c => c.lp);
    const byId = new Map();
    for (const c of kids) if (c.dataset.aid) byId.set(c.dataset.aid, c);
    const box = new Map();   // 子 → {x, y, w, h}
    const gone = c => c.classList.contains('gone');
    const num = (c, k, d) => { const v = c.cons && c.cons[k]; return v === undefined ? d : parseFloat(v); };
    // 横 → 縦の順に決める。dim 0 = 横、1 = 縦
    const solveAxis = (dim, H) => {
      const done = new Set();
      const edge = (c, k, side) => {   // 決まり k の相手の辺。決まりが無ければ undefined、相手がまだなら null
        const t = c.cons && c.cons[k];
        if (t === undefined) return undefined;
        if (t === 'P') return side === 0 ? 0 : (dim === 0 ? W : (H === null ? undefined : H));   // 高さを決める前は、下の決まりは無いものとして
        const o = byId.get(t);
        if (!o || o === c) return undefined;
        if (!done.has(o)) return null;
        const b = box.get(o);
        const lo = dim === 0 ? b.x : b.y, len = dim === 0 ? b.w : b.h;
        return side === 0 ? lo : lo + len;
      };
      const names = dim === 0
        ? [['Left_toLeftOf', 0], ['Left_toRightOf', 1], ['Start_toStartOf', 0], ['Start_toEndOf', 1]]
        : [['Top_toTopOf', 0], ['Top_toBottomOf', 1], ['Baseline_toBaselineOf', 0]];
      const names2 = dim === 0
        ? [['Right_toRightOf', 1], ['Right_toLeftOf', 0], ['End_toEndOf', 1], ['End_toStartOf', 0]]
        : [['Bottom_toBottomOf', 1], ['Bottom_toTopOf', 0]];
      const pick = (c, list) => {
        for (const [k, side] of list) { const e = edge(c, k, side); if (e !== undefined) return e; }
        return undefined;
      };
      // チェーン（A の下 → B の上 と B の上 → A の下 のように、両方からつながった並び）を見つける
      const hiLinks = dim === 0 ? ['Right_toLeftOf', 'End_toStartOf'] : ['Bottom_toTopOf'];
      const loLinks = dim === 0 ? ['Left_toRightOf', 'Start_toEndOf'] : ['Top_toBottomOf'];
      const nextOf = new Map(), hasPrev = new Set(), chainOf = new Map();
      for (const c of kids) {
        if (!c.cons || c.dataset.kind === 'Guideline') continue;
        for (const k of hiLinks) {
          const o = byId.get(c.cons[k]);
          if (o && o !== c && o.cons && loLinks.some(l => byId.get(o.cons[l]) === c)) { nextOf.set(c, o); hasPrev.add(o); break; }
        }
      }
      for (const c of kids) if (nextOf.has(c) && !hasPrev.has(c)) {
        const arr = [c], seen = new Set([c]);
        for (let x = nextOf.get(c); x && !seen.has(x); x = nextOf.get(x)) { seen.add(x); arr.push(x); }
        for (const m of arr) chainOf.set(m, arr);
      }
      const chainStyle = (h) => { const v = h.cons && h.cons[dim === 0 ? 'Horizontal_chainStyle' : 'Vertical_chainStyle']; return v === undefined || v === 'P' ? 0 : parseInt(v) || 0; };
      const solveChain = (ch) => {
        const head = ch[0], tail = ch[ch.length - 1];
        let lo = pick(head, names), hi = pick(tail, names2);
        if (lo === null || hi === null) return false;
        if (dim === 1 && H === null && tail.cons && tail.cons.Bottom_toBottomOf === 'P') hi = undefined;
        const full = dim === 0 ? W : H;
        const info = ch.map(c => {
          const lp = c.lp, g = gone(c);
          const m1 = g ? 0 : (dim === 0 ? lp[3] : lp[4]), m2 = g ? 0 : (dim === 0 ? lp[5] : lp[6]);
          const spec = dim === 0 ? lp[0] : lp[1];
          let len = 0, flex = 0;
          if (g) len = 0;
          else if (spec > 0) len = spec;
          else if (spec === -1 && full !== null) len = full - m1 - m2;
          else if (spec === 0) {
            const pc = num(c, dim === 0 ? 'Width_percent' : 'Height_percent', NaN);
            if (!isNaN(pc) && full !== null) len = pc * full;
            else { flex = num(c, dim === 0 ? 'Horizontal_weight' : 'Vertical_weight', 1) || 1; len = dim === 0 ? c.offsetWidth : c.offsetHeight; }
          } else len = dim === 0 ? c.offsetWidth : c.offsetHeight;
          return { c, m1, m2, len, flex, spec, g };
        });
        const vis = info.filter(i => !i.g);
        let style = chainStyle(head);
        let pos;
        if (lo !== undefined && hi !== undefined) {
          let free = hi - lo - info.reduce((a, i) => a + i.len + i.m1 + i.m2, 0);
          const flexes = info.filter(i => i.flex > 0 && hi !== undefined);
          if (flexes.length && style !== 2) {
            const fixed = info.reduce((a, i) => a + (i.flex ? 0 : i.len) + i.m1 + i.m2, 0);
            const room = Math.max(0, hi - lo - fixed), wsum = flexes.reduce((a, i) => a + i.flex, 0);
            for (const i of flexes) i.len = room * i.flex / wsum;
            free = 0;
          }
          const n = vis.length;
          let gap = 0;
          if (free < 0 || style === 2 || n === 0) {
            const bias = num(head, dim === 0 ? 'Horizontal_bias' : 'Vertical_bias', 0.5);
            pos = lo + free * bias;
          } else if (style === 1 && n > 1) { gap = free / (n - 1); pos = lo; }
          else { gap = free / (n + 1); pos = lo + gap; }
          for (const i of info) {
            pos += i.m1; i.pos = pos; pos += i.len + i.m2;
            if (!i.g) pos += gap;
          }
        } else if (hi !== undefined) {
          pos = hi;
          for (const i of [...info].reverse()) { pos -= i.m2 + i.len; i.pos = pos; pos -= i.m1; }
        } else {
          pos = lo === undefined ? 0 : lo;
          for (const i of info) { pos += i.m1; i.pos = pos; pos += i.len + i.m2; }
        }
        for (const i of info) {
          const c = i.c, b = box.get(c) || {};
          if (dim === 0) { b.x = i.pos; b.w = i.len; c.style.left = (pl + i.pos) + 'px'; if (i.spec === 0 || i.spec === -1) c.style.width = Math.max(0, i.len) + 'px'; }
          else { b.y = i.pos; b.h = i.len; c.style.top = (pt + i.pos) + 'px'; if (i.spec === 0 || i.spec === -1) c.style.height = Math.max(0, i.len) + 'px'; }
          box.set(c, b); done.add(c);
        }
        return true;
      };
      for (let pass = 0; pass <= kids.length && done.size < kids.length; pass++) {
        for (const c of kids) {
          if (done.has(c)) continue;
          if (chainOf.has(c)) { solveChain(chainOf.get(c)); continue; }
          let lo = pick(c, names), hi = pick(c, names2);
          if (lo === null || hi === null) continue;
          if (dim === 1 && H === null && hi !== undefined && c.cons && (c.cons.Bottom_toBottomOf === 'P')) hi = undefined;
          const b = box.get(c) || {};
          const lp = c.lp, m1 = dim === 0 ? lp[3] : lp[4], m2 = dim === 0 ? lp[5] : lp[6];
          const spec = dim === 0 ? lp[0] : lp[1];
          const full = dim === 0 ? W : H;
          let len;
          if (gone(c)) len = 0;
          else if (c.dataset.kind === 'Guideline') len = 0;
          else if (spec === 0) {
            const pc = num(c, dim === 0 ? 'Width_percent' : 'Height_percent', NaN);
            if (!isNaN(pc) && full !== null) len = pc * full;
            else if (lo !== undefined && hi !== undefined) len = Math.max(0, hi - m2 - (lo + m1));
            else len = dim === 0 ? c.offsetWidth : c.offsetHeight;
          } else if (spec === -1 && full !== null) len = full - m1 - m2;
          else if (spec > 0) len = spec;
          else len = dim === 0 ? c.offsetWidth : c.offsetHeight;
          let pos;
          if (c.dataset.kind === 'Guideline') {
            const vert = c.orient === 1;
            if ((dim === 0) !== vert) pos = 0;
            else {
              const f = full === null ? 0 : full;
              const beg = num(c, 'Guide_begin', NaN), end = num(c, 'Guide_end', NaN), pc = num(c, 'Guide_percent', NaN);
              pos = !isNaN(beg) ? beg : !isNaN(end) ? f - end : !isNaN(pc) ? pc * f : 0;
            }
          } else if (lo !== undefined && hi !== undefined) {
            const bias = num(c, dim === 0 ? 'Horizontal_bias' : 'Vertical_bias', 0.5);
            pos = lo + m1 + (hi - m2 - (lo + m1) - len) * bias;
          } else if (lo !== undefined) pos = lo + m1;
          else if (hi !== undefined) pos = hi - m2 - len;
          else pos = m1;
          if (dim === 0) { b.x = pos; b.w = len; c.style.left = (pl + pos) + 'px'; if (spec === 0 || spec === -1) c.style.width = Math.max(0, len) + 'px'; }
          else { b.y = pos; b.h = len; c.style.top = (pt + pos) + 'px'; if (spec === 0 || spec === -1) c.style.height = Math.max(0, len) + 'px'; }
          box.set(c, b); done.add(c);
        }
      }
      // 輪になっていて決まらないものは左上に
      for (const c of kids) if (!done.has(c)) {
        const b = box.get(c) || {};
        if (dim === 0) { b.x = 0; b.w = c.offsetWidth; c.style.left = pl + 'px'; } else { b.y = 0; b.h = c.offsetHeight; c.style.top = pt + 'px'; }
        box.set(c, b);
      }
    };
    solveAxis(0, null);
    if (wrapH) {
      solveAxis(1, null);
      let H = 0;
      for (const c of kids) if (!gone(c)) { const b = box.get(c); H = Math.max(H, b.y + b.h + c.lp[6]); }
      p.style.height = (H + pt + pb) + 'px';
      solveAxis(1, H);
    } else solveAxis(1, p.clientHeight - pt - pb);
  }

  start() {
    this.vm.x.dv_screen(Math.round(this.screen.clientWidth * 2), Math.round(this.screen.clientHeight * 2));
    this.vm.x.dv_start(); this.after();
  }
  back() { this.vm.x.dv_back(); this.after(); }

  // 保存した文字を、まとめて 1 つの文字にする（名前 TAB 中身 の行。\ 改行 タブ は書き換える）
  savedText() {
    const esc = s => s.replace(/\\/g, '\\\\').replace(/\n/g, '\\n').replace(/\t/g, '\\t');
    return [...this.saved].map(([k, v]) => esc(k) + '\t' + esc(v)).join('\n') + '\n';
  }
  loadSaved(text) {
    for (const line of text.split('\n')) {
      const i = line.indexOf('\t'); if (i < 0) continue;
      const un = s => s.replace(/\\(.)/g, (m, c) => c === 'n' ? '\n' : c === 't' ? '\t' : c);
      this.saved.set(un(line.slice(0, i)), un(line.slice(i + 1)));
    }
    this.vm.put(new TextEncoder().encode(text)); this.vm.x.dv_set_saved();
  }

  onClick(e) {
    if (this.longFired) { this.longFired = false; e.preventDefault(); e.stopPropagation(); return; }
    let el = e.target;
    if (this.downTgt && this.downTgt !== el && el.contains && el.contains(this.downTgt)) el = this.downTgt;
    while (el && el !== this.screen) {
      if (el.dataset.clk === '1' && !el.disabled) {
        e.preventDefault();
        this.vm.x.dv_click(+el.dataset.id);
        this.after();
        return;
      }
      el = el.parentElement;
    }
  }

  color(v) {
    const c = (+v) >>> 0;
    return `rgba(${(c >>> 16) & 255},${(c >>> 8) & 255},${c & 255},${(((c >>> 24) & 255) / 255).toFixed(3)})`;
  }

  make(id, kind) {
    let el;
    if (kind === 'Button') { el = document.createElement('button'); el.dataset.clk = '1'; }
    else if (kind === 'EditText') { el = document.createElement('input'); el.type = 'text'; el.autocomplete = 'off'; }
    else if (kind === 'CheckBox' || kind === 'RadioButton' || kind === 'Switch') {
      // チェックボックスなど: 印（input）と文字。押したときの印の変化は VM が決める（checked の命令）
      el = document.createElement('label'); el.dataset.clk = '1';
      el.box = document.createElement('input'); el.box.type = kind === 'RadioButton' ? 'radio' : 'checkbox'; el.box.tabIndex = -1;
      el.txt = document.createElement('span');
      el.appendChild(el.box); el.appendChild(el.txt);
    }
    else el = document.createElement('div');
    el.className = 'v ' + kind;
    el.dataset.id = id; el.dataset.kind = kind;
    el.lp = [-2, -2, 0, 0, 0, 0, 0, -1];
    if (kind === 'LinearLayout') el.orient = 0;
    this.els.set(+id, el);
    return el;
  }

  apply(a) {
    const op = a[0];
    if (op === 'c') { this.make(a[1], a[2]); return; }
    if (op === 'T') { this.titleEl.textContent = a[1]; return; }
    if (op === 't') { this.toast(a[1], +a[2]); return; }
    if (op === 'F') { if (this.onFinish) this.onFinish(); return; }
    if (op === 'S') { this.saved.set(a[1], a[2]); if (this.onSave) this.onSave(this.savedText()); return; }
    if (op === 'R') {
      // Activity ごとの一番上の部品。前の画面の部品は消さずに取っておく（戻ったときにまた出す）
      const el = this.els.get(+a[1]);
      while (this.screen.firstChild) this.screen.removeChild(this.screen.firstChild);
      if (!el) return;
      this.screen.appendChild(el);
      el.classList.add('root'); this.layout(el); return;
    }
    if (op === 'a') {
      const p = this.els.get(+a[1]), c = this.els.get(+a[2]), i = +a[3];
      if (!p || !c) return;
      // 何番目かは部品（.v）だけで数える（自分で描く <canvas>・暗い幕などは数えない）
      const kids = [...p.children].filter(e => e.classList.contains('v') && e !== c);
      if (i >= 0 && i < kids.length) p.insertBefore(c, kids[i]); else p.appendChild(c);
      this.layout(c); return;
    }
    if (op === 'r') { const c = this.els.get(+a[2]); if (c && c.parentElement) c.parentElement.removeChild(c); return; }
    if (op === 'i') { this.image(a[1]); return; }
    if (op === 'W') { this.showDialog(+a[1]); return; }
    if (op === 'w') { const o = this.dialogs.get(+a[1]); if (o) { o.remove(); this.dialogs.delete(+a[1]); } return; }
    if (op === 'M') { this.setMenu(a[1] || ''); return; }
    if (op === 'm') { this.openMenu(); return; }
    if (op === 'H') { if (this.upBtn) this.upBtn.style.display = a[1] === '1' ? '' : 'none'; return; }
    if (op === 'B') { this.bar.style.display = a[1] === '0' ? 'none' : ''; return; }
    if (op === 'C') {
      // テーマの色: 帯の色と、目立つ色（チェックボックスなど）
      const root = this.screen.parentElement || this.screen;
      if (a[1]) { this.bar.style.background = this.color(a[1]); root.style.setProperty('--primary', this.color(a[1])); }
      else { this.bar.style.background = ''; root.style.removeProperty('--primary'); }
      if (a[2]) root.style.setProperty('--accent', this.color(a[2])); else root.style.removeProperty('--accent');
      return;
    }
    if (op === 'U') { if (this.subEl) { this.subEl.textContent = a[1] || ''; this.subEl.style.display = a[1] ? '' : 'none'; } return; }
    if (op === 'b') {
      const cv = document.createElement('canvas'); cv.width = +a[2]; cv.height = +a[3];
      this.bitmaps.set(a[1], { cv, ctx: cv.getContext('2d'), depth: 0 }); return;
    }
    if (op === 'd') { this.drawCmd(a[1], a[2]); return; }
    if (op !== 'p') return;
    const el = this.els.get(+a[1]); if (!el) return;
    const k = a[2], v = a[3];
    switch (k) {
      case 'text': if (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA') el.value = v; else if (el.txt) el.txt.textContent = v; else el.textContent = v; break;
      case 'checked': if (el.box) el.box.checked = v === '1'; break;
      case 'aid': el.dataset.aid = v; break;
      case 'cls':
        // 見た目の種類（Material など）。一覧の並べ方（rv-h・rv-v・rv-gN）は 1 つだけ
        if (/^rv-[hvg]/.test(v)) for (const c of [...el.classList]) if (/^rv-[hvg]/.test(c)) el.classList.remove(c);
        el.classList.add(v); break;
      case 'sty':
        if (/Outlined/.test(v)) el.classList.add('outlined');
        else if (/TextButton/.test(v)) el.classList.add('textbtn');
        break;
      case 'show': if (el.scrollIntoView) setTimeout(() => el.scrollIntoView({ block: 'nearest' }), 0); break;
      case 'cl': {
        // ConstraintLayout の決まり（名前=値;…）。P は親
        el.cons = {};
        for (const kv of v.split(';')) { const i = kv.indexOf('='); if (i > 0) el.cons[kv.slice(0, i).replace(/^layout_constraint/, '')] = kv.slice(i + 1); }
        break;
      }
      case 'hint': el.placeholder = v; break;
      case 'textSize': el.style.fontSize = v + 'px'; break;
      case 'textColor': el.style.color = this.color(v); break;
      case 'bg': el.style.background = this.color(v); if (el.tagName === 'BUTTON') el.classList.add('flat'); break;
      case 'bold': el.style.fontWeight = v === '1' ? 'bold' : ''; break;
      case 'caps': el.style.textTransform = v === '1' ? 'uppercase' : 'none'; break;
      case 'alpha': el.style.opacity = v; break;
      case 'enabled': el.disabled = v !== '1'; el.classList.toggle('disabled', v !== '1'); break;
      case 'clickable': el.dataset.clk = '1'; break;
      case 'longclk': el.dataset.lclk = v; break;
      case 'vis': el.style.visibility = v === '4' ? 'hidden' : ''; el.classList.toggle('gone', v === '8'); break;
      case 'pad': { const p = v.split(',').map(Number); el.style.padding = `${p[1]}px ${p[2]}px ${p[3]}px ${p[0]}px`; break; }
      case 'input': {
        const t = +v, cls = t & 0xf, vari = t & 0xff0;
        if (cls === 1 && (t & 0x20000) && el.tagName === 'INPUT') {
          // 何行も書ける入力欄（textMultiLine）は textarea に取りかえる
          const ta = document.createElement('textarea');
          for (const k of Object.keys(el.dataset)) ta.dataset[k] = el.dataset[k];
          ta.className = el.className; ta.style.cssText = el.style.cssText; ta.value = el.value; ta.placeholder = el.placeholder;
          ta.lp = el.lp; ta.grav = el.grav;
          if (el.parentElement) el.parentElement.replaceChild(ta, el);
          this.els.set(+a[1], ta);
          break;
        }
        if (el.tagName === 'INPUT') el.type = (vari === 0x80 || vari === 0x10 && cls === 2) ? 'password' : (cls === 2 || cls === 3) ? 'number' : 'text';
        break;
      }
      case 'orient':
        el.orient = +v;
        el.style.flexDirection = +v === 1 ? 'column' : 'row';
        for (const c of el.children) this.layout(c);
        this.gravity(el); break;
      case 'gravity': el.grav = +v; this.gravity(el); break;
      case 'lp': el.lp = v.split(',').map(Number); this.layout(el); this.sizeImg(el); break;
      case 'canvas': {
        // 自分で絵を描く部品: 中に <canvas> を入れる
        el.cv = document.createElement('canvas'); el.cv.className = 'cv';
        // onDraw の絵は子の下（Android と同じ順）。いちばん前に置く
        el.classList.add('cvhost'); el.insertBefore(el.cv, el.firstChild);
        this.layout(el);
        if (this.ro) this.ro.observe(el);
        break;
      }
      case 'touch': el.dataset.touch = '1'; break;
      case 'jl':   // onLayout をアプリが書いた部品: 子は Java が置く（absolute）
        el.classList.add('jl');
        for (const c of el.children) if (c.lp) this.layout(c);
        if (this.ro) this.ro.observe(el);
        break;
      case 'jm': if (this.ro) this.ro.observe(el); break;
      case 'pos': el.pos = v.split(',').map(Number); this.layout(el); break;
      case 'msize': el.msize = v.split(',').map(Number); this.layout(el); break;
      case 'tr': { const t = v.split(',').map(Number); el.style.transform = (t[0] || t[1]) ? `translate(${t[0] / 2}px,${t[1] / 2}px)` : ''; break; }
      case 'src': this.setSrc(el, v); break;
      case 'isize': el.isize = v.split(',').map(Number); this.sizeImg(el); break;
      case 'scale': el.scale = +v; this.sizeImg(el); break;
      case 'bgd': this.setBg(el, v); break;
      case 'cd0': case 'cd1': case 'cd2': case 'cd3': this.setCd(el, +k[2], v); break;
      case 'scrim': {
        // DrawerLayout の暗い幕: 中身（最初の子）のすぐ後ろ、引き出しの下に置く。押すと DrawerLayout のタッチになる（閉じる）
        let sc = el.querySelector(':scope > .scrim');
        if (!sc) { sc = document.createElement('div'); sc.className = 'scrim'; sc.style.cssText = 'position:absolute;left:0;top:0;right:0;bottom:0;z-index:0;'; }
        const first = [...el.children].find(c => c.classList.contains('v'));
        if (first && sc.previousElementSibling !== first) el.insertBefore(sc, first.nextSibling);
        sc.style.background = 'rgba(0,0,0,' + v + ')'; sc.style.pointerEvents = +v > 0 ? 'auto' : 'none';
        break;
      }
      case 'scr': el.scr = v.split(',').map(Number); for (const c of el.children) if (c.classList.contains('v') && c.pos) this.layout(c); break;
      case 'maxl': el.maxl = +v; this.applyMaxl(el); break;
      case 'enter': el.dataset.enter = v; if (el.tagName === 'INPUT') el.enterKeyHint = v === '1' ? 'search' : ''; break;
      case 'cdp': el.cdp = +v; for (const im of el.querySelectorAll(':scope > .cd')) this.cdGap(el, im); break;
    }
  }

  // gravity（中身の寄せ方）
  gravity(el) {
    if (el.cdOn) { this.cdLayout(el); return; }
    const g = el.grav; if (g === undefined) return;
    const h = g & 7, vt = g & 0x70;
    const hs = h === 1 ? 'center' : h === 5 ? 'flex-end' : 'flex-start';
    const vs = vt === 0x10 ? 'center' : vt === 0x50 ? 'flex-end' : 'flex-start';
    if (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA') { el.style.textAlign = h === 1 ? 'center' : h === 5 ? 'right' : ''; return; }
    if (el.dataset.kind === 'LinearLayout') {
      if (el.orient === 1) { el.style.alignItems = h ? hs : ''; el.style.justifyContent = vt ? vs : ''; }
      else { el.style.justifyContent = h ? hs : ''; el.style.alignItems = vt ? vs : ''; }
    } else {
      el.style.textAlign = h === 1 ? 'center' : h === 5 ? 'right' : h ? 'left' : '';
      if (vt) { el.style.display = el.classList.contains('gone') ? '' : 'flex'; el.style.flexDirection = 'column'; el.style.justifyContent = vs;
                el.style.alignItems = h === 1 ? 'center' : h === 5 ? 'flex-end' : 'stretch'; }
    }
  }

  // layout_width・layout_height・weight・margin を、親の種類に合わせて当てはめる
  layout(el) {
    let [w, h, weight, ml, mt, mr, mb, lg] = el.lp;
    if (el.cv && !el.msize) { if (w === -2) w = -1; if (h === -2) h = -1; }   // 自分で描く部品の wrap_content は、親いっぱい
    const p = el.parentElement, s = el.style;
    if (p && p.classList.contains('jl') && !el.classList.contains('root')) {
      // Java が置く: pos（左, 上, 幅, 高さ。Android の px）
      s.position = 'absolute'; s.margin = '0'; s.flex = 'none'; s.alignSelf = s.justifySelf = ''; s.minWidth = s.minHeight = '';
      const q = el.pos;
      const sc = p.scr || [0, 0];   // 親の scrollTo
      if (q) { s.left = (q[0] - sc[0]) / 2 + 'px'; s.top = (q[1] - sc[1]) / 2 + 'px'; s.width = q[2] / 2 + 'px'; s.height = q[3] / 2 + 'px'; }
      el.inJl = true;
      return;
    }
    if (el.inJl) { s.position = s.left = s.top = ''; el.inJl = false; }
    s.margin = `${mt}px ${mr}px ${mb}px ${ml}px`;
    s.width = s.height = s.flex = s.alignSelf = s.minWidth = s.minHeight = '';
    if (!p) return;
    const ms = el.msize;   // Java が測った大きさ（wrap_content のところに使う）
    if (el.classList.contains('root')) {
      s.width = '100%'; s.minHeight = '100%'; if (h > 0) s.height = h + 'px';
      if (ms && h === -2) { s.minHeight = ''; s.height = ms[1] / 2 + 'px'; }
      return;
    }
    const pk = p.dataset.kind;
    if (pk === 'ConstraintLayout') {
      // 置き場所は solveCL が決める
      s.position = 'absolute'; s.margin = '0';
      s.width = w === -1 ? '100%' : w > 0 ? w + 'px' : '';
      s.height = h === -1 ? '100%' : h > 0 ? h + 'px' : '';
      this.clDirty = true;
      return;
    }
    if (pk === 'LinearLayout') {
      const row = p.orient !== 1;
      const main = row ? w : h, cross = row ? h : w;
      const mainProp = row ? 'width' : 'height', crossProp = row ? 'height' : 'width';
      if (weight > 0) { s.flex = `${weight} 1 ${main > 0 ? main + 'px' : '0px'}`; s[row ? 'minWidth' : 'minHeight'] = '0'; }
      else if (main === -1) s.flex = '1 1 auto';
      else if (main >= 0) { s.flex = `0 0 ${main}px`; s[mainProp] = main + 'px'; }
      else s.flex = '0 0 auto';
      if (cross === -1) s.alignSelf = 'stretch';
      else {
        if (cross >= 0) s[crossProp] = cross + 'px';
        const g = lg >= 0 ? lg : -1;
        const a = row ? (g & 0x70) : (g & 7);
        s.alignSelf = g < 0 ? '' : (row ? (a === 0x10 ? 'center' : a === 0x50 ? 'flex-end' : 'flex-start')
                                         : (a === 1 ? 'center' : a === 5 ? 'flex-end' : 'flex-start'));
        if (!s.alignSelf && p.style.alignItems === '') s.alignSelf = 'flex-start';
      }
    } else {
      s.width = w === -1 ? `calc(100% - ${ml + mr}px)` : w >= 0 ? w + 'px' : '';
      s.height = h === -1 ? `calc(100% - ${mt + mb}px)` : h >= 0 ? h + 'px' : '';
      if (lg >= 0) {
        const hh = lg & 7, vv = lg & 0x70;
        s.justifySelf = hh === 1 ? 'center' : hh === 5 ? 'end' : 'start';
        s.alignSelf = vv === 0x10 ? 'center' : vv === 0x50 ? 'end' : 'start';
      }
    }
    if (ms) { if (w === -2) s.width = ms[0] / 2 + 'px'; if (h === -2) s.height = ms[1] / 2 + 'px'; }
  }

  // 本物の layout: 部品をページで測る。ws・hs は MeasureSpec（Android の px）。-1, -1 なら、いまの大きさ。
  // 答えは 横 << 16 | 縦（px）。画面に無ければ -1
  measure(id, ws, hs) {
    this.drain();
    const el = this.els.get(id); if (!el) return -1;
    const pack = (w, h) => ((Math.min(65534, Math.max(0, Math.round(w))) << 16) | Math.min(65534, Math.max(0, Math.round(h)))) | 0;
    if (ws === -1 && hs === -1) {
      if (!el.isConnected) return -1;
      const r = el.getBoundingClientRect(); return pack(r.width * 2, r.height * 2);
    }
    const wm = (ws >>> 30) & 3, wsz = (ws & 0x3fffffff) / 2, hm = (hs >>> 30) & 3, hsz = (hs & 0x3fffffff) / 2;
    if (!this.mbox) { const b = document.createElement('div'); b.className = 'mbox'; b.style.cssText = 'position:absolute;left:-20000px;top:0;visibility:hidden;width:max-content;'; this.mbox = b; }
    if (!this.mbox.isConnected) this.screen.appendChild(this.mbox);
    const par = el.parentNode, nxt = el.nextSibling, css = el.style.cssText;
    this.mbox.appendChild(el);
    const s = el.style;
    s.position = 'static'; s.margin = '0'; s.flex = 'none'; s.left = s.top = ''; s.transform = ''; s.minWidth = s.minHeight = '';
    s.width = wm === 1 ? wsz + 'px' : ''; s.maxWidth = wm === 2 ? wsz + 'px' : '';
    s.height = hm === 1 ? hsz + 'px' : ''; s.maxHeight = '';
    // ConstraintLayout は子を absolute で置くので、先にこの幅で並べないと高さが余白だけになる（内側から）
    if (el.classList.contains('ConstraintLayout')) {
      for (const c of [...el.querySelectorAll('.ConstraintLayout')].reverse()) this.solveOne(c);
      if (hm !== 1) this.solveOne(el);
    }
    const r = el.getBoundingClientRect();
    let w = Math.ceil(r.width - 0.01) * 2, h = Math.ceil(r.height - 0.01) * 2;   // 切り上げ（少しでも狭いと文字が折り返す）
    s.cssText = css;
    if (par) par.insertBefore(el, nxt); else this.mbox.removeChild(el);
    if (wm === 1) w = wsz * 2; else if (wm === 2) w = Math.min(w, wsz * 2);
    if (hm === 1) h = hsz * 2; else if (hm === 2) h = Math.min(h, hsz * 2);
    return pack(w, h);
  }

  // MARK: 画像
  // 画像の印から、画像（読み込み中なら ready=false）
  image(spec) {
    let e = this.imgs.get(spec);
    if (e) return e;
    if (spec.startsWith('b:')) return null;
    const url = this.url(spec);
    if (!url) return null;
    const img = new Image();
    e = { img, ready: false };
    e.p = new Promise(res => { img.onload = img.onerror = () => { e.ready = true; res(); }; });
    img.src = url;
    this.imgs.set(spec, e);
    e.p.then(() => { for (const [id, ops] of this.lastDraw) this.drawView(id, ops); });
    return e;
  }
  url(spec) {
    if (spec.startsWith('f:')) {
      if (!this.blobs) this.blobs = new Map();
      if (this.blobs.has(spec)) return this.blobs.get(spec);
      this.vm.put(new TextEncoder().encode(spec.slice(2)));
      const n = this.vm.x.dv_asset();
      if (n < 0) return null;
      const p = this.vm.x.dv_asset_ptr() >>> 0;
      const bytes = this.vm.u8().slice(p, p + n);
      const ext = spec.toLowerCase().split('.').pop();
      const type = { png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', webp: 'image/webp', gif: 'image/gif' }[ext] || 'image/png';
      const u = URL.createObjectURL(new Blob([bytes], { type }));
      this.blobs.set(spec, u);
      return u;
    }
    if (spec.startsWith('s:')) return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(spec.slice(2));
    if (spec.startsWith('b:')) { const b = this.bitmaps.get(spec.slice(2)); return b ? b.cv.toDataURL() : null; }
    return null;
  }
  // 描くのに使う画像（canvas か img）。まだなら null
  source(spec) {
    if (spec.startsWith('b:')) { const b = this.bitmaps.get(spec.slice(2)); return b ? b.cv : null; }
    const e = this.image(spec);
    return e && e.ready && e.img.naturalWidth > 0 ? e.img : null;
  }
  pendingImage(ops) {
    for (const o of ops.split('\x1e')) {
      const f = o.split('\x1f');
      if ((f[0] === 'B' || f[0] === 'D') && (f[1].startsWith('f:') || f[1].startsWith('s:'))) {
        const e = this.image(f[1]);
        if (e && !e.ready) return e.p;
      }
    }
    return null;
  }
  setSrc(el, spec) {
    let im = el.querySelector(':scope > img.src');
    if (!spec || spec.startsWith('c:') || spec.startsWith('k:')) {
      if (im) im.remove();
      if (spec && spec.startsWith('k:')) el.style.background = this.color(spec.slice(2));
      return;
    }
    if (!im) { im = document.createElement('img'); im.className = 'src'; im.draggable = false; el.insertBefore(im, el.firstChild); }
    if (spec.startsWith('b:')) im.dataset.bm = spec.slice(2); else delete im.dataset.bm;
    const u = this.url(spec);
    if (u) im.src = u;
    this.sizeImg(el);
  }
  // 行の数（maxLines）。1 行は折り返さずに「…」。2 行以上は、その行で切る
  applyMaxl(el) {
    if (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA') return;
    const n = el.maxl, t = el.txt || el, s = t.style;
    s.whiteSpace = s.textOverflow = s.webkitLineClamp = s.webkitBoxOrient = '';
    if (t === el.txt) s.display = '';
    if (!(n > 0) || n > 1000) { s.overflow = ''; return; }
    s.overflow = 'hidden';
    if (n === 1) { s.whiteSpace = 'nowrap'; s.textOverflow = 'ellipsis'; if (t === el.txt) s.minWidth = '0'; return; }
    if (t === el.txt || getComputedStyle(el).display !== 'flex') { s.display = '-webkit-box'; s.webkitBoxOrient = 'vertical'; s.webkitLineClamp = String(n); }
  }
  // TextView の上下左右の小さな絵（compound drawable）。i: 0=左 1=上 2=右 3=下。v: "幅,高さ;印"
  setCd(el, i, v) {
    const old = el.querySelector(':scope > .cd' + i); if (old) old.remove();
    if (!v || el.tagName === 'INPUT' || el.tagName === 'TEXTAREA') return;
    const sc = v.indexOf(';'), [w, h] = v.slice(0, sc).split(',').map(Number), spec = v.slice(sc + 1);
    if (!el.txt) {
      el.txt = document.createElement('span'); el.txt.className = 'cdtxt';
      for (const n of [...el.childNodes]) if (n.nodeType === 3) { el.txt.appendChild(n); }
      el.appendChild(el.txt);
    }
    let im;
    if (spec.startsWith('c:') || spec.startsWith('k:')) {
      im = document.createElement('span');
      if (spec.startsWith('c:')) im.style.cssText = spec.slice(2); else im.style.background = this.color(spec.slice(2));
    } else {
      const u = this.url(spec); if (!u) return;
      im = document.createElement('img'); im.draggable = false; im.src = u;
    }
    im.className = 'cd cd' + i; im.cdi = i;
    const s = im.style; s.width = (w || 24) + 'px'; s.height = (h || 24) + 'px'; s.flex = 'none'; s.pointerEvents = 'none';
    if (i === 0 || i === 2) { s.display = 'inline-block'; s.verticalAlign = 'middle'; }
    else { s.display = 'block'; s.marginLeft = s.marginRight = 'auto'; }
    if (i < 2) el.insertBefore(im, el.txt); else el.insertBefore(im, el.txt.nextSibling);
    this.cdGap(el, im);
    el.cdOn = true; this.cdLayout(el);
    if (el.maxl) this.applyMaxl(el);
  }
  // 絵と文字を横（左右の絵）か縦（上下の絵）に並べ、gravity で寄せる
  cdLayout(el) {
    const g = el.grav === undefined ? 0x33 : el.grav, h = g & 7, vt = g & 0x70, s = el.style;
    const hs = h === 1 ? 'center' : h === 5 ? 'flex-end' : 'flex-start';
    const vs = vt === 0x10 ? 'center' : vt === 0x50 ? 'flex-end' : 'flex-start';
    const col = !!el.querySelector(':scope > .cd1, :scope > .cd3') && !el.querySelector(':scope > .cd0, :scope > .cd2');
    if (!el.classList.contains('gone')) s.display = 'flex';
    s.flexDirection = col ? 'column' : 'row';
    s.justifyContent = col ? vs : hs; s.alignItems = col ? hs : (vt ? vs : 'center');
    s.textAlign = h === 1 ? 'center' : h === 5 ? 'right' : '';
    if (el.txt) el.txt.style.minWidth = '0';
  }
  cdGap(el, im) {
    const g = (el.cdp || 0) + 'px', s = im.style;
    s.marginRight = im.cdi === 0 ? g : s.marginRight; s.marginLeft = im.cdi === 2 ? g : s.marginLeft;
    if (im.cdi === 1) s.marginBottom = g; if (im.cdi === 3) s.marginTop = g;
  }
  sizeImg(el) {
    const im = el.querySelector && el.querySelector(':scope > img.src');
    if (!im) return;
    const [w, h] = el.lp, [iw, ih] = el.isize || [0, 0], s = im.style;
    const sc = el.scale === undefined ? 3 : el.scale;
    s.objectFit = ['none', 'fill', 'contain', 'contain', 'contain', 'none', 'cover', 'scale-down'][sc] || 'contain';
    s.objectPosition = sc === 0 || sc === 2 ? 'left top' : sc === 4 ? 'right bottom' : 'center';
    const wrapW = w === -2 && el.tagName !== 'BUTTON', wrapH = h === -2 && el.tagName !== 'BUTTON';
    if (!wrapW && !wrapH && el.tagName !== 'BUTTON') { s.position = 'absolute'; s.left = s.top = '0'; s.width = s.height = '100%'; return; }
    s.position = ''; 
    s.width = wrapW || el.tagName === 'BUTTON' ? (iw ? iw + 'px' : 'auto') : '100%';
    s.height = wrapH || el.tagName === 'BUTTON' ? (ih ? ih + 'px' : 'auto') : '100%';
  }
  setBg(el, spec) {
    const s = el.style;
    s.background = ''; s.borderRadius = ''; s.border = '';
    if (el.tagName === 'BUTTON') el.classList.add('flat');
    if (spec.startsWith('c:')) { s.cssText += ';' + spec.slice(2); return; }
    if (spec.startsWith('k:')) { s.background = this.color(spec.slice(2)); return; }
    const u = this.url(spec);
    if (u) s.background = `url("${u}") center / 100% 100% no-repeat`;
  }

  // MARK: 自分で描く部品（Canvas）
  resized(el) {
    if (!el.cv) {
      // Java で測る部品（jl・jm）: 大きさが変わったら知らせる
      const aw = Math.round(el.clientWidth * 2), ah = Math.round(el.clientHeight * 2);
      if (aw === el.aw && ah === el.ah) return;
      el.aw = aw; el.ah = ah;
      this.vm.x.dv_size(+el.dataset.id, aw, ah);
      return;
    }
    const w = el.clientWidth, h = el.clientHeight, dpr = window.devicePixelRatio || 1;
    const aw = Math.round(w * 2), ah = Math.round(h * 2);
    if (aw === el.aw && ah === el.ah) return;
    el.aw = aw; el.ah = ah;
    el.cv.width = Math.max(1, Math.round(w * dpr)); el.cv.height = Math.max(1, Math.round(h * dpr));
    el.cv.style.width = w + 'px'; el.cv.style.height = h + 'px';
    const last = this.lastDraw.get(+el.dataset.id);
    if (last) this.drawView(+el.dataset.id, last);
    this.vm.x.dv_size(+el.dataset.id, aw, ah);
  }
  drawCmd(target, ops) {
    if (target[0] === 'v') { const id = +target.slice(1); this.lastDraw.set(id, ops); this.drawView(id, ops); return; }
    const b = this.bitmaps.get(target.slice(1)); if (!b) return;
    this.ops(b.ctx, ops, b, b.cv.width, b.cv.height);
    this.changedBm.add(target.slice(1));
  }
  drawView(id, ops) {
    const el = this.els.get(id); if (!el || !el.cv || !el.aw) return;
    const ctx = el.cv.getContext('2d'), k = el.cv.width / el.aw;
    ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.clearRect(0, 0, el.cv.width, el.cv.height);
    ctx.save(); ctx.setTransform(k, 0, 0, k, 0, 0);
    const st = { depth: 0 };
    this.ops(ctx, ops, st, el.cv.width, el.cv.height);
    while (st.depth > 0) { ctx.restore(); st.depth--; }
    ctx.restore();
  }
  paint(ctx, p) {
    const f = p.split(',');
    const c = this.color(f[0]), style = +f[1], sw = +f[2], ts = +f[3], bi = +f[5];
    ctx.fillStyle = c; ctx.strokeStyle = c; ctx.lineWidth = sw > 0 ? sw : 1;
    ctx.font = `${bi & 2 ? 'italic ' : ''}${bi & 1 ? 'bold ' : ''}${ts}px ${f[6] === 'sans-serif' ? '-apple-system, "Hiragino Sans", sans-serif' : f[6]}`;
    ctx.textAlign = ['left', 'center', 'right'][+f[4]] || 'left';
    ctx.textBaseline = 'alphabetic';
    ctx.lineCap = ['butt', 'round', 'square'][+f[7]] || 'butt';
    ctx.lineJoin = ['miter', 'round', 'bevel'][+f[8]] || 'miter';
    return style;
  }
  paintShape(ctx, p, path, rule) {
    const st = this.paint(ctx, p);
    if (st !== 1) ctx.fill(path, rule);
    if (st !== 0) ctx.stroke(path);
  }
  ops(ctx, text, st, W, H) {
    const full = (style) => { ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.fillStyle = style; ctx.fillRect(0, 0, W, H); ctx.restore(); };
    for (const o of text.split('\x1e')) {
      const f = o.split('\x1f'), n = i => +f[i];
      switch (f[0]) {
        case 'C': full(this.color(f[1])); break;
        case 'E': ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.clearRect(0, 0, W, H); ctx.restore(); if (+f[1]) full(this.color(f[1])); break;
        case 'X': ctx.clearRect(n(1), n(2), 1, 1); ctx.fillStyle = this.color(f[3]); ctx.fillRect(n(1), n(2), 1, 1); break;
        case 'I': while (st.depth > 0) { ctx.restore(); st.depth--; } ctx.setTransform(1, 0, 0, 1, 0, 0); break;
        case 'R': { const p = new Path2D(); p.rect(n(1), n(2), n(3) - n(1), n(4) - n(2)); this.paintShape(ctx, f[5], p); break; }
        case 'O': { const p = new Path2D(); p.ellipse((n(1) + n(3)) / 2, (n(2) + n(4)) / 2, Math.abs(n(3) - n(1)) / 2, Math.abs(n(4) - n(2)) / 2, 0, 0, Math.PI * 2); this.paintShape(ctx, f[5], p); break; }
        case 'c': { const p = new Path2D(); p.arc(n(1), n(2), Math.max(0, n(3)), 0, Math.PI * 2); this.paintShape(ctx, f[4], p); break; }
        case 'Q': this.paintShape(ctx, f[7], this.rrect(n(1), n(2), n(3), n(4), n(5), n(6))); break;
        case 'A': {
          const l = n(1), t = n(2), r = n(3), b = n(4), s0 = n(5) * Math.PI / 180, sw = n(6) * Math.PI / 180;
          const p = new Path2D(), cx = (l + r) / 2, cy = (t + b) / 2;
          if (f[7] === '1') p.moveTo(cx, cy);
          p.ellipse(cx, cy, Math.abs(r - l) / 2, Math.abs(b - t) / 2, 0, s0, s0 + sw, sw < 0);
          if (f[7] === '1') p.closePath();
          this.paintShape(ctx, f[8], p); break;
        }
        case 'L': this.paint(ctx, f[5]); ctx.beginPath(); ctx.moveTo(n(1), n(2)); ctx.lineTo(n(3), n(4)); ctx.stroke(); break;
        case 'T': { const s = this.paint(ctx, f[4]); if (s !== 1) ctx.fillText(f[3], n(1), n(2)); if (s !== 0) ctx.strokeText(f[3], n(1), n(2)); break; }
        case 'p': this.paintShape(ctx, f[3], new Path2D(f[1]), f[2] === '1' ? 'evenodd' : 'nonzero'); break;
        case 'B': {
          const img = this.source(f[1]); if (!img) break;
          const bw = n(2), bh = n(3), iw = img.naturalWidth || img.width, ih = img.naturalHeight || img.height;
          ctx.save(); ctx.globalAlpha = n(13) / 255;
          if (f[4] === '-1') ctx.drawImage(img, n(8), n(9), n(10), n(11));
          else { const kx = iw / bw, ky = ih / bh; ctx.drawImage(img, n(4) * kx, n(5) * ky, n(6) * kx, n(7) * ky, n(8), n(9), n(10), n(11)); }
          ctx.restore(); break;
        }
        case 'D': this.drawSpec(ctx, f[1], n(2), n(3), n(4), n(5)); break;
        case 'S': ctx.save(); st.depth++; break;
        case 's': if (st.depth > 0) { ctx.restore(); st.depth--; } break;
        case 't': ctx.translate(n(1), n(2)); break;
        case 'z': ctx.scale(n(1), n(2)); break;
        case 'r': ctx.rotate(n(1) * Math.PI / 180); break;
        case 'M': ctx.transform(n(1), n(2), n(3), n(4), n(5), n(6)); break;
        case 'K': { const p = new Path2D(); p.rect(n(1), n(2), n(3) - n(1), n(4) - n(2)); ctx.clip(p); break; }
        case 'k': ctx.clip(new Path2D(f[1]), f[2] === '1' ? 'evenodd' : 'nonzero'); break;
      }
    }
  }
  rrect(l, t, r, b, rx, ry) {
    const p = new Path2D();
    rx = Math.min(rx, (r - l) / 2); ry = Math.min(ry, (b - t) / 2);
    p.moveTo(l + rx, t); p.lineTo(r - rx, t); p.ellipse(r - rx, t + ry, rx, ry, 0, -Math.PI / 2, 0);
    p.lineTo(r, b - ry); p.ellipse(r - rx, b - ry, rx, ry, 0, 0, Math.PI / 2);
    p.lineTo(l + rx, b); p.ellipse(l + rx, b - ry, rx, ry, 0, Math.PI / 2, Math.PI);
    p.lineTo(l, t + ry); p.ellipse(l + rx, t + ry, rx, ry, 0, Math.PI, Math.PI * 1.5);
    p.closePath(); return p;
  }
  // Drawable（画像の印）を四角に描く
  drawSpec(ctx, spec, l, t, r, b) {
    if (!spec || r <= l || b <= t) return;
    if (spec.startsWith('k:')) { ctx.fillStyle = this.color(spec.slice(2)); ctx.fillRect(l, t, r - l, b - t); return; }
    if (spec.startsWith('c:')) {
      const css = spec.slice(2);
      const bg = /background:\s*([^;]*?rgba\([^)]*\))/.exec(css), rad = /border-radius:\s*([\d.]+)px/.exec(css);
      const bd = /border:\s*([\d.]+)px solid (rgba\([^)]*\))/.exec(css);
      const k = 2, rr = rad ? +rad[1] * k : 0;
      const p = /border-radius:\s*50%/.test(css) ? (() => { const q = new Path2D(); q.ellipse((l + r) / 2, (t + b) / 2, (r - l) / 2, (b - t) / 2, 0, 0, Math.PI * 2); return q; })() : this.rrect(l, t, r, b, rr, rr);
      if (bg) { const m = /rgba\([^)]*\)/.exec(bg[1]); ctx.fillStyle = m[0]; ctx.fill(p); }
      if (bd) { ctx.lineWidth = +bd[1] * k; ctx.strokeStyle = bd[2]; ctx.stroke(p); }
      return;
    }
    const img = this.source(spec);
    if (img) ctx.drawImage(img, l, t, r - l, b - t);
  }

  // MARK: ダイアログ・メニュー
  showDialog(id) {
    const el = this.els.get(id); if (!el) return;
    const old = this.dialogs.get(id); if (old) old.remove();
    const ov = document.createElement('div'); ov.className = 'dlg';
    const box = document.createElement('div'); box.className = 'dlgbox';
    box.appendChild(el); ov.appendChild(box);
    ov.addEventListener('click', e => { if (e.target === ov) { this.vm.x.dv_dialog_out(); this.after(); } });
    // ダイアログの中の押す部品は、画面と同じ仕組みで受ける
    ov.addEventListener('click', e => this.onClick(e), true);
    (this.bar.parentElement || document.body).appendChild(ov);
    this.dialogs.set(id, ov);
    el.lp = [-1, -2, 0, 0, 0, 0, 0, -1]; el.classList.add('root'); this.layout(el);
  }
  setMenu(text) {
    this.menuItems = text ? text.split('\x1e').map((r, i) => { const f = r.split('\x1f'); return { i, title: f[0], icon: f[1], show: +f[2], enabled: f[3] === '1', check: +f[4] }; }) : [];
    if (!this.acts) return;
    this.acts.textContent = '';
    let room = 2;
    for (const it of this.menuItems) {
      it.inBar = (it.show & 2) || ((it.show & 1) && room > 0);
      if (!it.inBar) continue;
      if (!(it.show & 2)) room--;
      const b = document.createElement('button'); b.className = 'act'; b.title = it.title; b.disabled = !it.enabled;
      const u = it.icon ? this.url(it.icon) : null;
      if (u) { const im = document.createElement('img'); im.src = u; b.appendChild(im); } else b.textContent = it.title;
      b.onclick = () => { this.vm.x.dv_menu(it.i); this.after(); };
      this.acts.appendChild(b);
    }
    if (this.moreBtn) this.moreBtn.style.display = this.menuItems.some(it => !it.inBar) ? '' : 'none';
  }
  openMenu() {
    const rest = this.menuItems.filter(it => !it.inBar);
    if (!rest.length) return;
    const ov = document.createElement('div'); ov.className = 'menuov';
    const box = document.createElement('div'); box.className = 'menubox';
    for (const it of rest) {
      const b = document.createElement('div'); b.className = 'menuitem' + (it.enabled ? '' : ' disabled');
      b.textContent = it.title;
      if (it.check >= 0) { const c = document.createElement('span'); c.className = 'chk'; c.textContent = it.check ? '☑' : '☐'; b.appendChild(c); }
      if (it.enabled) b.onclick = () => { ov.remove(); this.vm.x.dv_menu(it.i); this.after(); };
      box.appendChild(b);
    }
    ov.appendChild(box);
    ov.onclick = e => { if (e.target === ov) ov.remove(); };
    (this.bar.parentElement || document.body).appendChild(ov);
  }

  toast(text, long) {
    const t = document.createElement('div');
    t.className = 'toast'; t.textContent = text;
    this.toastEl.appendChild(t);
    setTimeout(() => { t.style.opacity = '0'; setTimeout(() => t.remove(), 400); }, long ? 3500 : 2000);
  }
}

if (typeof module !== 'undefined') module.exports = DroidUI;

// 動画・音: Java の android.media.MediaCodec・AudioTrack（framework の、本物と同じ働きの部品）から頼まれて、
// ページの WebCodecs（VideoDecoder・AudioDecoder）で中身を戻し、絵は Surface の部品の <canvas> に、音は Web Audio で出す。
// Swift → JS は同期の呼び出し（dexvm.media）。WebCodecs の結果はあとで届くので、ためておいて Java が取りに来る（dequeueOutputBuffer）。

class DexCodec {
  constructor(host, id, mime) {
    this.host = host; this.id = id; this.mime = mime;
    this.video = mime.startsWith('video/');
    this.out = [];           // { kind: 0 データ / 1 形式 / 2 終わり / 3 失敗, data, timeUs, tag }
    this.frames = new Map(); // tag → VideoFrame（Java が releaseOutputBuffer するまで持つ）
    this.nextTag = 1;
    this.needKey = true;
    this.fmtSent = false;
    this.dec = null; this.cfg = null; this.view = 0;
    this.adtsInflight = 0;   // decodeAudioData に渡して、まだ戻っていないまとまりの数
    this.capDrop = 0;        // 上限を超えて捨てた数（絵・音。Java がまだ取っていない分）
    this.capDropTaken = 0;   // 最後の守りで捨てた、Java が取った絵の数（ふつうは 0）
    this.failSkip = 0;       // 同じ失敗の知らせが溜まっていたので足さなかった数
  }
  /** 上限（これを超えたら古いものから捨てる）。
   *  ふつうは Java が「待っている数」（pending）を見て入れるのを止めるので、ここまで来ない。来るのは Java が取りに来なくなった時。
   *  絵: VideoFrame は GPU のメモリを持ち、開いたままの数が多いと iPad の変換器が止まる。Java がまだ取っていない絵のうち、古い絵を閉じて捨てる（遅れた絵は見せても意味がない）。Java が取った絵は捨てない。
   *  音: 待たせても Java は取りに来ないので、古い分を捨てる（音は少し飛ぶ）。変換器を止めない方を選ぶ */
  static get MAX_FRAMES() { return 16; }
  /** Java が取った絵も含めた最後の守り（ふつうは来ない。ExoPlayer がふだん持つのは 10〜12 枚） */
  static get MAX_FRAMES_HARD() { return 32; }
  static get MAX_OUT() { return 64; }
  hex(s) { if (!s) return null; const b = new Uint8Array(s.length / 2); for (let i = 0; i < b.length; i++) b[i] = parseInt(s.substr(i * 2, 2), 16); return b; }
  fail(m) {
    // 失敗の知らせが Java に取られずに溜まっていたら、足さない（変換器の error が続けて来ても、知らせは 1 つで足りる）
    if (this.out.some(o => o.kind === 3)) { this.failSkip++; return; }
    console.log('[動画] ' + m);
    if (this.host && this.host.ui && this.host.ui.toast && !this.told) { this.told = true; this.host.ui.toast('動画・音: ' + this.mime + ' ' + m); }
    this.out.push({ kind: 3, data: new TextEncoder().encode(String(m)) }); if (this.host) this.host.bump(); }
  codecString() {
    const m = this.mime;
    if (m === 'video/avc') {
      const s = this.curSps || this.csd0;   // 00 00 00 01 67 PP CC LL …（SPS）
      let i = 0; while (s && i + 4 < s.length && !(s[i] === 0 && s[i + 1] === 0 && s[i + 2] === 1)) i++;
      if (s && i + 6 < s.length) { const h = x => x.toString(16).padStart(2, '0'); return 'avc1.' + h(s[i + 4]) + h(s[i + 5]) + h(s[i + 6]); }
      return 'avc1.4d401f';
    }
    if (m === 'video/hevc') return 'hev1.1.6.L120.90';
    if (m === 'video/x-vnd.on2.vp9') return 'vp09.00.51.08';
    if (m === 'video/x-vnd.on2.vp8') return 'vp8';
    if (m === 'video/av01') return 'av01.0.08M.08';
    if (m === 'audio/mp4a-latm') return 'mp4a.40.2';
    if (m === 'audio/opus') return 'opus';
    if (m === 'audio/vorbis') return 'vorbis';
    if (m === 'audio/mpeg') return 'mp3';
    if (m === 'audio/flac') return 'flac';
    return m;
  }
  configure(text, view) {
    const f = {};
    for (const l of text.split('\n')) { const i = l.indexOf('='); if (i > 0) f[l.slice(0, i)] = l.slice(i + 1); }
    this.f = f; this.view = view;
    this.csd0 = this.hex(f['csd-0']); this.csd1 = this.hex(f['csd-1']);
    this.curSps = null; this.curSps = this.paramSet(this.csd0); this.newSps = null;
    const codec = this.codecString();
    if (this.video) {
      if (typeof VideoDecoder === 'undefined') { this.fail('この画面では動画の変換（WebCodecs の VideoDecoder）が使えません'); return -1; }
      this.cfg = { codec };
      if (this.mime === 'video/avc' || this.mime === 'video/hevc') {
        // ExoPlayer は NAL を 00 00 00 01 で区切って（Annex B）渡す。SPS・PPS（csd）は鍵の絵の前に足す
        const parts = [this.csd0, this.csd1].filter(x => x);
        let n = 0; for (const p of parts) n += p.length;
        this.prefix = new Uint8Array(n); let o = 0; for (const p of parts) { this.prefix.set(p, o); o += p.length; }
      }
      if (+f.width > 0) this.cfg.codedWidth = +f.width;
      if (+f.height > 0) this.cfg.codedHeight = +f.height;
      this.make();
    } else {
      this.rate = +f['sample-rate'] || 48000; this.ch = +f['channel-count'] || 2;
      this.cfg = { codec, sampleRate: this.rate, numberOfChannels: this.ch };
      if (this.csd0 && this.mime !== 'audio/mpeg') this.cfg.description = this.csd0;
      if (typeof AudioDecoder === 'undefined') {
        if (this.mime === 'audio/mp4a-latm') { this.adts = true; this.adtsBuf = []; return 0; }
        this.fail('この画面では音の変換（WebCodecs の AudioDecoder）が使えません'); return -1;
      }
      this.make();
    }
    return 0;
  }
  make() {
    // 作り直す時（configure をもう一度呼ばれた・reset に失敗した）は、前の変換器を閉じる（開いたままだと iPad の変換器の数とメモリを使い続ける）。
    // 前の変換器から遅れて出てきた絵・音・失敗は、番号（gen）が違うので受け取らずに閉じる
    this.closeDec();
    const gen = this.gen = (this.gen || 0) + 1;
    const onErr = e => { if (gen === this.gen) this.fail('変換できません: ' + (e && e.message || e)); };
    if (this.video) this.dec = new VideoDecoder({ output: fr => { if (gen === this.gen) this.onFrame(fr); else { this.staleOut = (this.staleOut || 0) + 1; fr.close(); } }, error: onErr });
    else this.dec = new AudioDecoder({ output: ad => { if (gen === this.gen) this.onAudio(ad); else { this.staleOut = (this.staleOut || 0) + 1; ad.close(); } }, error: onErr });
    // 入れたものを変換器が受け取った（待ちが減った）: Java の変換器の係を起こす（次の入れ物を出せる）
    try { this.dec.addEventListener('dequeue', () => this.host.bump()); } catch (e) {}
    try { this.dec.configure(this.cfg); } catch (e) { onErr(e); }
    this.needKey = true;
  }
  onFrame(fr) {
    if (typeof DexBusy !== "undefined" && !this.inFrame) {
      const t0 = performance.now(); this.inFrame = true;
      try { return this.onFrame(fr); } finally { this.inFrame = false; DexBusy.add("動画の絵が出来た", performance.now() - t0); }
    }
    if (!this.fmtSent || fr.displayWidth !== this.w || fr.displayHeight !== this.h) {
      this.w = fr.displayWidth; this.h = fr.displayHeight; this.fmtSent = true;
      this.out.push({ kind: 1, data: new TextEncoder().encode('width=' + this.w + '\nheight=' + this.h + '\n') });
    }
    const tag = this.nextTag++;
    // 開いている絵が多すぎる時（step56b で直した）:
    // Java がもう取った絵（releaseOutputBuffer で出すのを待っている絵）は捨てない。捨てると、アプリが出そうとした絵が消えて動画がかくつく
    // （step56 は 8 枚で、取った絵まで捨てていた。iPad で 2502 枚捨てた）。まだ取られていない絵だけを、古い方から捨てる
    while (this.frames.size >= DexCodec.MAX_FRAMES) {
      const i = this.out.findIndex(o => o.kind === 0 && o.tag && this.frames.has(o.tag));
      if (i < 0) break;
      const old = this.out.splice(i, 1)[0].tag, of = this.frames.get(old);
      this.frames.delete(old); of.close(); this.capDrop++;
    }
    // それでも多すぎる（Java が取ったまま返さない）: 最後の守り。いちばん古い絵を閉じる
    while (this.frames.size >= DexCodec.MAX_FRAMES_HARD) {
      const [old, of] = this.frames.entries().next().value;
      this.frames.delete(old); of.close(); this.capDropTaken++;
    }
    this.frames.set(tag, fr);
    this.out.push({ kind: 0, data: new Uint8Array(0), timeUs: fr.timestamp, tag });
    this.host.bump();
  }
  pushPcm(pcm, rate, ch, timeUs) {
    if (!this.fmtSent || rate !== this.oRate || ch !== this.oCh) {
      this.oRate = rate; this.oCh = ch; this.fmtSent = true;
      this.out.push({ kind: 1, data: new TextEncoder().encode('sample-rate=' + rate + '\nchannel-count=' + ch + '\npcm-encoding=2\n') });
    }
    this.out.push({ kind: 0, data: new Uint8Array(pcm.buffer), timeUs, tag: 0 });
    this.trimOut();
    this.host.bump();
  }
  /** 出来た分（音）が上限を超えたら、古い分を捨てる（形・終わり・失敗の知らせは捨てない） */
  trimOut() {
    let n = 0; for (const o of this.out) if (o.kind === 0) n++;
    while (n > DexCodec.MAX_OUT) {
      const i = this.out.findIndex(o => o.kind === 0); if (i < 0) break;
      const o = this.out.splice(i, 1)[0]; if (o.tag) { const f = this.frames.get(o.tag); if (f) { f.close(); this.frames.delete(o.tag); } }
      this.capDrop++; n--;
    }
  }
  onAudio(ad) {
    if (typeof DexBusy !== "undefined" && !this.inAudio) {
      const t0 = performance.now(); this.inAudio = true;
      try { return this.onAudio(ad); } finally { this.inAudio = false; DexBusy.add("音が出来た", performance.now() - t0); }
    }
    const n = ad.numberOfFrames, ch = ad.numberOfChannels;
    const pcm = new Int16Array(n * ch);
    const plane = new Float32Array(n);
    for (let c = 0; c < ch; c++) {
      try { ad.copyTo(plane, { planeIndex: c, format: 'f32-planar' }); }
      catch (e) {
        // 形を変えられない: そのままの形から読む
        if (ad.format === 's16') { const t = new Int16Array(n * ch); ad.copyTo(t, { planeIndex: 0 }); for (let i = 0; i < n; i++) plane[i] = t[i * ch + c] / 32768; }
        else if (ad.format === 'f32') { const t = new Float32Array(n * ch); ad.copyTo(t, { planeIndex: 0 }); for (let i = 0; i < n; i++) plane[i] = t[i * ch + c]; }
        else if (ad.format === 's16-planar') { const t = new Int16Array(n); ad.copyTo(t, { planeIndex: c }); for (let i = 0; i < n; i++) plane[i] = t[i] / 32768; }
        else ad.copyTo(plane, { planeIndex: c });
      }
      for (let i = 0; i < n; i++) { const v = Math.max(-1, Math.min(1, plane[i])); pcm[i * ch + c] = v < 0 ? v * 32768 : v * 32767; }
    }
    const ts = ad.timestamp, rate = ad.sampleRate; ad.close();
    this.pushPcm(pcm, rate, ch, ts);
  }
  /** Annex B の中の最初の SPS（avc は NAL 7・hevc は NAL 33）を、始まりの印 00 00 01 から次の印の前まで返す。無ければ null */
  paramSet(d) {
    if (!d || (this.mime !== 'video/avc' && this.mime !== 'video/hevc')) return null;
    const hevc = this.mime === 'video/hevc';
    for (let i = 0; i + 3 < d.length; i++) {
      if (d[i] !== 0 || d[i + 1] !== 0 || d[i + 2] !== 1) continue;
      const t = hevc ? (d[i + 3] >> 1) & 63 : d[i + 3] & 31;
      let j = i + 3;
      while (j + 2 < d.length && !(d[j] === 0 && d[j + 1] === 0 && (d[j + 2] === 1 || (d[j + 2] === 0 && j + 3 < d.length && d[j + 3] === 1)))) j++;
      if (j + 2 >= d.length) j = d.length;
      if (t === (hevc ? 33 : 7)) return d.slice(i, j);
      i = j - 1;
    }
    return null;
  }
  /** 絵が AUD で始まっていれば、その次の NAL の始まりの位置。そうでなければ 0 */
  afterAud(d) {
    const hevc = this.mime === 'video/hevc';
    let i = 0; while (i + 3 < d.length && !(d[i] === 0 && d[i + 1] === 0 && d[i + 2] === 1)) i++;
    if (i + 3 >= d.length) return 0;
    const t = hevc ? (d[i + 3] >> 1) & 63 : d[i + 3] & 31;
    if (t !== (hevc ? 35 : 9)) return 0;
    for (let j = i + 3; j + 2 < d.length; j++) {
      if (d[j] === 0 && d[j + 1] === 0 && d[j + 2] === 1) return (j > 0 && d[j - 1] === 0) ? j - 1 : j;
    }
    return 0;
  }
  static same(a, b) { if (!a || !b || a.length !== b.length) return false; for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false; return true; }
  /** ライブ配信などで、途中から絵の大きさ・形（SPS）が変わった時: 鍵の絵の前で変換器を設定し直す（step59）。
   *  前は最初の設定のまま新しい SPS の絵を入れていたので、iPad（Safari）の変換器が「Decoder failure」で止まっていた。
   *  設定し直しは configure だけ（reset・close はしない）。それまでに入れた絵は、前の設定のまま順に出てくる */
  reconfigureFor(sps) {
    this.curSps = sps; this.newSps = null;
    this.cfg = Object.assign({}, this.cfg, { codec: this.codecString() });
    delete this.cfg.codedWidth; delete this.cfg.codedHeight;   // 大きさは新しい SPS が決める（古い大きさを言わない）
    this.reconfigs = (this.reconfigs || 0) + 1;
    if (this.reconfigs <= 5) {
      const m = '[動画] 途中で形が変わったので設定し直します（' + this.cfg.codec + '・' + this.reconfigs + ' 回目）';
      const vm = this.host && this.host.ui && this.host.ui.vm;
      if (vm && vm.emit) vm.emit('[dexvm] ' + m + '\n'); else console.log(m);
    }
    try { this.dec.configure(this.cfg); } catch (e) { this.fail('設定し直せません: ' + (e && e.message || e)); return false; }
    return true;
  }
  isKey(d) {
    const m = this.mime;
    if (!this.video) return true;
    if (m === 'video/avc') {
      for (let i = 0; i + 3 < d.length; i++) {
        if (d[i] === 0 && d[i + 1] === 0 && d[i + 2] === 1) { const t = d[i + 3] & 31; if (t === 5) return true; if (t === 1) return false; i += 2; }
      }
      return false;
    }
    if (m === 'video/hevc') {
      for (let i = 0; i + 3 < d.length; i++) {
        if (d[i] === 0 && d[i + 1] === 0 && d[i + 2] === 1) { const t = (d[i + 3] >> 1) & 63; if (t >= 16 && t <= 23) return true; if (t < 16) return false; i += 2; }
      }
      return false;
    }
    if (m === 'video/x-vnd.on2.vp9') {
      const b = d[0]; const prof = ((b >> 5) & 1) | (((b >> 4) & 1) << 1);
      const bit = prof === 3 ? 2 : 3;   // profile 3 は 1 ビット多い
      return ((b >> bit) & 1) === 0 && ((b >> (bit - 1)) & 1) === 0;
    }
    if (m === 'video/x-vnd.on2.vp8') return (d[0] & 1) === 0;
    if (m === 'video/av01') {
      for (let i = 0; i < d.length;) {
        const h = d[i]; const type = (h >> 3) & 15; const ext = (h >> 2) & 1; const has = (h >> 1) & 1;
        if (type === 1) return true;
        let p = i + 1 + ext; if (!has) break;
        let sz = 0, sh = 0; for (;;) { const x = d[p++]; sz |= (x & 127) << sh; sh += 7; if (!(x & 128)) break; }
        i = p + sz;
      }
      return false;
    }
    return this.needKey;
  }
  input(data, timeUs, flags) {
    if (flags & 2) {   // 設定のかたまり（BUFFER_FLAG_CODEC_CONFIG）: 絵ではない。avc・hevc は鍵の絵の前に足す
      if (this.prefix) this.prefix = data;
      const sps = this.paramSet(data);   // 形が変わったなら、次の鍵の絵の前で設定し直す
      if (sps && !DexCodec.same(sps, this.curSps)) this.newSps = sps;
      return 0;
    }
    if (data.length) {
      if (this.adts) this.adtsPush(data, timeUs);
      else {
        if (!this.dec || this.dec.state === 'closed') return -1;
        const key = this.isKey(data);
        if (!(this.needKey && !key)) {          // 鍵の絵まで飛ばす（変換器は鍵から始める決まり）
          this.needKey = false;
          if (key && this.video && this.dec.state === 'configured') {
            const sps = this.paramSet(data) || this.newSps;
            if (sps && this.curSps && !DexCodec.same(sps, this.curSps) && !this.reconfigureFor(sps)) return -1;
            else if (sps && !this.curSps) this.curSps = sps;
          }
          let bytes = data;
          if (key && this.prefix && this.prefix.length && !this.paramSet(data)) {
            // SPS・PPS を足すのは、絵の中に無い時だけ（step59。HLS の TS の絵は、はじめから中に持っている）。
            // 絵が「区切り」（AUD: avc は 9・hevc は 35）で始まる時は、その後ろに入れる（決まりで AUD は 1 枚の最初。
            // 前に入れると変換器は SPS・PPS だけの空の 1 枚と見て、iPad では「Decoder failure」になることがある）
            const at = this.afterAud(data);
            bytes = new Uint8Array(this.prefix.length + data.length);
            bytes.set(data.subarray(0, at)); bytes.set(this.prefix, at); bytes.set(data.subarray(at), at + this.prefix.length);
          }
          try {
            const init = { type: key ? 'key' : 'delta', timestamp: timeUs, data: bytes };
            this.dec.decode(this.video ? new EncodedVideoChunk(init) : new EncodedAudioChunk(init));
          } catch (e) { this.fail('変換できません: ' + e.message); return -1; }
        }
      }
    }
    if (flags & 4) {   // 終わり（BUFFER_FLAG_END_OF_STREAM）
      const eos = () => { this.out.push({ kind: 2, data: new Uint8Array(0), timeUs: 0, tag: 0 }); this.host.bump(); };
      if (this.adts) this.adtsFlush(true);
      else if (!this.dec) eos();
      else {
        // 終わりの知らせは、待っている間に flush（シーク）・作り直し・release が無かった時だけ出す（古い終わりで次の再生を止めない）
        const d = this.dec, g = this.gen, fg = this.flushGen || 0;
        d.flush().then(() => { if (d === this.dec && g === this.gen && fg === (this.flushGen || 0)) eos(); }, () => {});
      }
    }
    return 0;
  }
  // AudioDecoder の無い Safari: AAC を ADTS にして、まとめて decodeAudioData で戻す
  adtsPush(data, timeUs) {
    const asc = this.csd0 || new Uint8Array([0x12, 0x10]);
    const prof = (asc[0] >> 3) - 1, fi = ((asc[0] & 7) << 1) | (asc[1] >> 7), chc = (asc[1] >> 3) & 15;
    const len = data.length + 7, h = new Uint8Array(len);
    h[0] = 0xff; h[1] = 0xf1; h[2] = (prof << 6) | (fi << 2) | (chc >> 2); h[3] = ((chc & 3) << 6) | (len >> 11);
    h[4] = (len >> 3) & 255; h[5] = ((len & 7) << 5) | 0x1f; h[6] = 0xfc; h.set(data, 7);
    if (!this.adtsBuf.length) this.adtsT0 = timeUs;
    this.adtsBuf.push(h);
    if (this.adtsBuf.length >= 24) this.adtsFlush(false);
  }
  adtsFlush(eos) {
    const parts = this.adtsBuf; this.adtsBuf = [];
    const t0 = this.adtsT0, gen = this.flushGen || 0;
    const done = () => { if (eos && gen === (this.flushGen || 0)) { this.out.push({ kind: 2, data: new Uint8Array(0), timeUs: 0, tag: 0 }); this.host.bump(); } };
    let n = 0; for (const p of parts) n += p.length;
    const all = new Uint8Array(n); let o = 0; for (const p of parts) { all.set(p, o); o += p.length; }
    if (n) this.adtsInflight++;
    this.adtsChain = (this.adtsChain || Promise.resolve()).then(() => {
      if (!n) return done();
      return this.host.audioCtx().decodeAudioData(all.buffer).finally(() => { this.adtsInflight--; this.host.bump(); }).then(buf => {
        if (gen !== (this.flushGen || 0)) return;
        const ch = buf.numberOfChannels, len = buf.length, pcm = new Int16Array(len * ch);
        for (let c = 0; c < ch; c++) { const d = buf.getChannelData(c); for (let i = 0; i < len; i++) { const v = Math.max(-1, Math.min(1, d[i])); pcm[i * ch + c] = v < 0 ? v * 32768 : v * 32767; } }
        this.pushPcm(pcm, buf.sampleRate, ch, t0);
        done();
      }, e => this.fail('音を戻せません: ' + e));
    });
  }
  pending() {
    let n = this.out.length + this.frames.size;
    if (this.dec && this.dec.decodeQueueSize) n += this.dec.decodeQueueSize;
    if (this.adtsBuf) n += this.adtsBuf.length / 24;
    n += this.adtsInflight;   // 戻している途中のまとまりも「待っている」に数える（Java が入れすぎないように）
    return Math.ceil(n);
  }
  flush() {
    this.flushGen = (this.flushGen || 0) + 1;
    for (const f of this.frames.values()) f.close();
    this.frames.clear();
    this.host.unschedule(this);
    this.out = this.out.filter(o => o.kind === 1);
    this.needKey = true;
    if (this.adts) { this.adtsBuf = []; return; }
    if (this.dec && this.dec.state !== 'closed') { try { this.dec.reset(); this.dec.configure(this.cfg); } catch (e) { this.make(); } }
  }
  release() {
    for (const f of this.frames.values()) f.close();
    this.frames.clear(); this.out = [];
    this.host.unschedule(this);
    this.closeDec();
    this.gen = (this.gen || 0) + 1;
  }
  closeDec() {
    if (this.dec && this.dec.state !== 'closed') try { this.dec.close(); } catch (e) {}
    this.dec = null;
  }
  // 絵を出す（releaseOutputBuffer）: Surface の部品の中の <canvas> に描く
  // timeNs: Java が「この時刻に出して」と言った時刻（System.nanoTime の時計）。1 なら今すぐ
  render(tag, show, timeNs) {
    const fr = this.frames.get(tag);
    if (!fr) return;
    this.frames.delete(tag);
    if (!show) { this.host.st.dropped++; fr.close(); return; }
    this.host.schedule(this, fr, this.host.toPageMs(timeNs));
  }
}

class DexAudioTrack {
  constructor(host, id, rate, ch) {
    this.host = host; this.id = id; this.rate = rate; this.ch = ch;
    this.ctx = null; this.gain = null;
    this.segs = [];        // { t0, start, frames, src } まだ鳴り終わっていない分
    this.written = 0;      // 受け取ったフレームの数
    this.played0 = 0;      // segs より前に鳴り終わった数
    this.nextT = 0;
    this.playing = false; this.vol = 1;
    this.cap = Math.round(rate * 0.75);   // ためておける量（0.75 秒）
  }
  ensure() {
    if (this.ctx) return;
    const AC = window.AudioContext || window.webkitAudioContext;
    try { this.ctx = new AC({ sampleRate: this.rate }); } catch (e) { this.ctx = new AC(); }
    this.gain = this.ctx.createGain(); this.gain.gain.value = this.vol; this.gain.connect(this.ctx.destination);
    if (!this.playing) this.ctx.suspend();
    setTimeout(() => { if (this.ctx) this.host.watchUnlock(this); }, 500);
  }
  queued() { return this.written - this.position(); }
  /** 耳に届いている位置と、その時刻（ページの performance.now() の ms）。getOutputTimestamp があればそれで（スピーカーまでの遅れも入る） */
  stamp() {
    if (!this.ctx) return [this.played0, performance.now()];
    let ct = this.ctx.currentTime, pt = performance.now();
    try {
      const o = this.ctx.getOutputTimestamp && this.ctx.getOutputTimestamp();
      if (o && o.performanceTime > 0 && o.contextTime > 0 && Math.abs(o.performanceTime - pt) < 1000) { ct = o.contextTime; pt = o.performanceTime; }
      else if (this.ctx.outputLatency > 0 || this.ctx.baseLatency > 0) ct = Math.max(0, ct - (this.ctx.outputLatency || 0) - (this.ctx.baseLatency || 0));
    } catch (e) {}
    return [this.position(ct), pt];
  }
  position(at) {
    if (!this.ctx) return this.played0;
    const now = this.ctx.currentTime, t = at === undefined ? now : at;
    if (at !== undefined) {   // 前の時刻の位置（segs は消さない）
      const pg = this.prevSeg;
      if (pg && t >= pg.t0 && t < pg.t0 + pg.frames / this.rate) return pg.start + Math.floor((t - pg.t0) * this.rate);
      for (const g of this.segs) {
        if (t < g.t0) return g.start;
        if (t < g.t0 + g.frames / this.rate) return g.start + Math.floor((t - g.t0) * this.rate);
      }
      return this.segs.length ? this.segs[this.segs.length - 1].start + this.segs[this.segs.length - 1].frames : this.played0;
    }
    while (this.segs.length && this.segs[0].t0 + this.segs[0].frames / this.rate <= now) { this.played0 = this.segs[0].start + this.segs[0].frames; this.prevSeg = this.segs.shift(); }
    if (this.segs.length && this.segs[0].t0 <= now) return Math.min(this.segs[0].start + this.segs[0].frames, this.segs[0].start + Math.floor((now - this.segs[0].t0) * this.rate));
    return this.played0;
  }
  write(bytes) {
    this.ensure();
    const ch = this.ch, all = Math.floor(bytes.length / (2 * ch));
    const n = Math.min(all, Math.max(0, this.cap - this.queued()));
    if (n <= 0) return 0;
    const pcm = new Int16Array(bytes.buffer, bytes.byteOffset, n * ch);
    const buf = this.ctx.createBuffer(ch, n, this.ctx.sampleRate === this.rate ? this.rate : this.rate);
    for (let c = 0; c < ch; c++) { const d = buf.getChannelData(c); for (let i = 0; i < n; i++) d[i] = pcm[i * ch + c] / 32768; }
    const src = this.ctx.createBufferSource(); src.buffer = buf; src.connect(this.gain);
    const now = this.ctx.currentTime;
    if (this.nextT < now + 0.02) this.nextT = now + 0.02;   // 途切れた: 少し先から鳴らす
    src.start(this.nextT);
    this.segs.push({ t0: this.nextT, start: this.written, frames: n, src });
    this.nextT += n / this.rate;
    this.written += n;
    return n * ch * 2;
  }
  play() {
    this.playing = true; this.ensure(); this.ctx.resume().catch(() => {});
    // 一度だけ、音の様子をログに（iPad で音が出ない時の調べ用）
    if (!this.host.audioReported && this.host.ui.toast) setTimeout(() => {
      if (this.host.audioReported || !this.ctx) return;
      this.host.audioReported = true;
      const as = navigator.audioSession ? navigator.audioSession.type + '/' + navigator.audioSession.state : 'なし';
      this.host.ui.toast('音の様子: ' + this.ctx.state + '・時刻 ' + this.ctx.currentTime.toFixed(2) + ' 秒・' + this.ctx.sampleRate + 'Hz・受け取り ' +
        (this.written / this.rate).toFixed(2) + ' 秒・音量 ' + this.vol + '・audioSession ' + as);
    }, 2000);
  }
  pause() { this.playing = false; if (this.ctx) this.ctx.suspend(); }
  flush() {
    for (const s of this.segs) try { s.src.stop(); } catch (e) {}
    this.segs = []; this.written = 0; this.played0 = 0; this.nextT = 0; this.prevSeg = null;
  }
  release() { this.flush(); if (this.ctx) this.ctx.close(); this.ctx = null; }
  setVolume(v) { this.vol = v; if (this.gain) this.gain.gain.value = v; }
}

class DexMediaHost {
  constructor(ui) {
    this.ui = ui; this.items = new Map(); this.nextId = 1;
    window.__dexmedia = this;   // 調べもの用
    this.evCell = null;         // スレッドありの版: 知らせの番号（共有メモリ。Java の変換器の係が Worker の中で待っている）
    this.epochClock = false;    // スレッドありの版の System.nanoTime は timeOrigin を足した時計
    this.queue = [];            // 出す時刻を待っている絵 { c, fr, at }
    this.st = { shown: 0, dropped: 0, skipped: 0, early: 0, late: 0, lateMs: 0, gaps: 0, lastShow: 0, calls: 0 };
    // iPad: Web Audio を「再生」の音にする（ふつうは「まわりの音」で、消音の設定などで鳴らない）
    try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) {}
    // この画面で本当に変換できる形を先に調べる（本物の MediaCodecList のように、変換器の一覧を端末の力に合わせる）。
    // iPad の Safari は VideoDecoder があっても VP9 などを変換できないことがある
    this.support = new Map();
    const probes = [
      ['video/avc', 'avc1.42E01E'], ['video/hevc', 'hvc1.1.6.L93.B0'], ['video/x-vnd.on2.vp9', 'vp09.00.10.08'],
      ['video/x-vnd.on2.vp8', 'vp8'], ['video/av01', 'av01.0.04M.08'],
      ['audio/mp4a-latm', 'mp4a.40.2', 44100], ['audio/opus', 'opus', 48000], ['audio/mpeg', 'mp3', 44100],
    ];
    const waits = [];
    const report = () => {
      if (!this.ui.toast) return;
      const yes = [...this.support].filter(e => e[1]).map(e => e[0].replace(/^(video|audio)\/(x-vnd\.on2\.)?/, ''));
      this.ui.toast('変換できる動画・音の形: ' + (yes.join(' ') || 'なし'));
    };
    for (const [mime, codec, rate] of probes) {
      let ok = r => { this.support.set(mime, r && r.supported ? 1 : 0); };
      let no = () => this.support.set(mime, 0);
      waits.push(new Promise(res => { const o = ok, n = no; ok = r => { o(r); res(); }; no = () => { n(); res(); }; }));
      try {
        if (mime.startsWith('video/')) {
          if (typeof VideoDecoder === 'undefined' || !VideoDecoder.isConfigSupported) { no(); continue; }
          VideoDecoder.isConfigSupported({ codec, codedWidth: 640, codedHeight: 360 }).then(ok, no);
        } else {
          if (typeof AudioDecoder === 'undefined' || !AudioDecoder.isConfigSupported) { ok({ supported: mime === 'audio/mp4a-latm' }); continue; }
          AudioDecoder.isConfigSupported({ codec, sampleRate: rate, numberOfChannels: 2 }).then(ok, no);
        }
      } catch (e) { no(); }
    }
    Promise.all(waits.map(w => Promise.race([w, new Promise(r => setTimeout(r, 3000))]))).then(report);
    // iPad では、タップのあとでないと音が出ないことがある: 止まっていたら次のタップで動かす
    document.addEventListener('pointerup', () => {
      for (const t of this.items.values()) if (t instanceof DexAudioTrack && t.playing && t.ctx && t.ctx.state === 'suspended') t.ctx.resume().catch(() => {});
    }, true);
  }
  /** Java の変換器の係を起こす（出来たもの・空いた入れ物ができた） */
  bump() { this.pubAll(); const c = this.evCell; if (c) { Atomics.add(c, 0, 1); Atomics.notify(c, 0); } }
  /** スレッドありの版: 変換器ごとの「出来た数・待っている数」を共有メモリに書く（Worker がページに聞かずに済むように）
   *  1 個 3 つ: [番号, 出来た数, 待っている数]。番号の下 8 ビットで場所を決める */
  pub(id, it) {
    const t = this.stab; if (!t || !(id > 0)) return;
    const k = (id & 255) * 3;
    if (!it || !(it instanceof DexCodec)) { if (Atomics.load(t, k) === id) Atomics.store(t, k, 0); return; }
    Atomics.store(t, k + 1, it.out.length); Atomics.store(t, k + 2, it.pending()); Atomics.store(t, k, id);
  }
  pubAll() { if (this.stab) for (const [id, it] of this.items) this.pub(id, it); }
  /** System.nanoTime の時刻 → ページの performance.now() の ms（1 や変な時刻は「今」） */
  toPageMs(ns) {
    const now = performance.now();
    if (!(ns > 1)) return now;
    let ms = ns / 1e6;
    if (this.epochClock) ms -= performance.timeOrigin;
    return Math.abs(ms - now) < 2000 ? ms : now;
  }
  /** 絵を、言われた時刻の画面の更新で出す（本物の SurfaceFlinger と同じく、早すぎる絵は待たせる） */
  schedule(c, fr, at) {
    this.queue.push({ c, fr, at });
    // 待たせすぎない（ページの外のメモリを食う）: 古い順に出して捨てる
    while (this.queue.length > 6) { const q = this.queue.shift(); this.show(q, performance.now()); }
    if (!this.raf) this.raf = requestAnimationFrame(t => this.tick(t));
  }
  unschedule(c) {
    this.queue = this.queue.filter(q => { if (q.c !== c) return true; q.fr.close(); return false; });
  }
  tick() {
    this.raf = 0;
    const now = performance.now();
    // 次の画面の更新（約 16ms 後）までに出す時刻になる絵のうち、いちばん新しいものを出す。それより古いものは出さずに捨てる
    let pick = -1;
    for (let i = 0; i < this.queue.length; i++) if (this.queue[i].at <= now + 12) pick = i;
    if (pick >= 0) {
      const old = this.queue.splice(0, pick + 1), q = old.pop();
      for (const o of old) { this.st.skipped++; o.fr.close(); }
      this.show(q, now);
    }
    if (this.queue.length) this.raf = requestAnimationFrame(t => this.tick(t));
  }
  show(q, now) {
    if (typeof DexBusy !== "undefined" && !this.inShow) {
      const t0 = performance.now(); this.inShow = true;
      try { return this.show(q, now); } finally { this.inShow = false; DexBusy.add("動画の絵を出す", performance.now() - t0); }
    }
    const st = this.st, d = now - q.at;
    if (d > 40) { st.late++; st.lateMs += d; } else if (d < -20) st.early++;
    if (st.lastShow && now - st.lastShow > 100) st.gaps++;
    st.lastShow = now; st.shown++;
    this.draw(q.c.view, q.fr);
    q.fr.close();
  }
  /** ページの中で動画・音が持っているもの（wasm の外のメモリの手がかり） */
  stats() {
    let codecs = 0, frames = 0, fpx = 0, outB = 0, outN = 0, q = 0, tracks = 0, segs = 0, sB = 0, inflight = 0, capDrop = 0, capTaken = 0, failSkip = 0;
    for (const t of this.items.values()) {
      if (t instanceof DexCodec) {
        codecs++; frames += t.frames.size;
        for (const f of t.frames.values()) fpx += (f.codedWidth || 0) * (f.codedHeight || 0) * 1.5;
        for (const o of t.out) { outB += o.data ? o.data.byteLength : 0; outN++; }
        if (t.dec && t.dec.decodeQueueSize) q += t.dec.decodeQueueSize;
        inflight += (t.adtsInflight || 0) + (t.adtsBuf ? t.adtsBuf.length / 24 : 0); capDrop += t.capDrop || 0; capTaken += t.capDropTaken || 0; failSkip += t.failSkip || 0;
      } else if (t instanceof DexAudioTrack) {
        tracks++; segs += t.segs.length;
        for (const g of t.segs) sB += g.frames * t.ch * 4;
      }
    }
    const mb = b => Math.round(b / 104857.6) / 10;
    // 前の記録からの、絵の出し方（出した・Java が出さずに捨てた・重なって捨てた・遅れた）と、ページへの頼みの数
    const s = this.st, dt = Math.max(1, (performance.now() - (this.stAt || performance.now() - 1)) / 1000);
    this.stAt = performance.now();
    let show = '';
    if (s.shown || s.dropped || s.calls) {
      show = '・絵を出した ' + s.shown + ' 枚（1 秒に ' + Math.round(s.shown / dt) + '）・出さずに捨てた ' + s.dropped + '・重なって捨てた ' + s.skipped +
        '・40ms より遅れた ' + s.late + (s.late ? '（平均 ' + Math.round(s.lateMs / s.late) + 'ms）' : '') + '・早すぎた ' + s.early + '・0.1 秒より空いた ' + s.gaps +
        '・ページへの頼み 1 秒に ' + Math.round(s.calls / dt);
      const names = { 3: '入れる', 4: '出来たか', 14: '出来たか・取る', 5: '取る', 6: '出す', 9: '待ち数', 21: '音を書く', 26: '音の位置' };
      const top = Object.entries(s.byOp || {}).sort((x, y) => y[1] - x[1]).slice(0, 4);
      if (top.length) show += '（' + top.map(([k, v]) => (names[k] || '#' + k) + ' ' + Math.round(v / dt)).join('・') + '）';
      if (this.stab) show += '・Worker で済ませた 1 秒に ' + Math.round(Atomics.exchange(this.stab, 768, 0) / dt);
      Object.assign(s, { shown: 0, dropped: 0, skipped: 0, early: 0, late: 0, lateMs: 0, gaps: 0, calls: 0, byOp: {} });
    }
    return '変換器 ' + codecs + ' 個（絵 ' + frames + ' 枚 ' + mb(fpx) + ' MB・変換待ち ' + q + '・AAC を戻し中 ' + Math.ceil(inflight) + '・出来た分 ' + outN + ' 個 ' + mb(outB) + ' MB・上限で捨てた ' + capDrop + '（受け取った絵を最後の守りで捨てた ' + capTaken + '）・重ねなかった失敗 ' + failSkip + '）・絵を出す順番待ち ' + this.queue.length +
      '・音 ' + tracks + ' 個（' + segs + ' 切れ ' + mb(sB) + ' MB）' + show;
  }
  audioCtx() { if (!this.ac) { const AC = window.AudioContext || window.webkitAudioContext; this.ac = new AC(); } return this.ac; }
  watchUnlock(t) {
    if (t.ctx.state === 'suspended' && t.playing && !this.told && this.ui.toast) { this.told = true; this.ui.toast('音が出ないときは画面をタップしてください', 1); }
  }
  draw(viewId, fr) {
    // 本物モード: 描く先は Surface の層（ページの canvas。番号は層の番号）
    if (this.ui.videoCanvas) {
      const cv = this.ui.videoCanvas(viewId);
      if (!cv) return;
      const W = cv.width, H = cv.height, g = cv.getContext('2d');
      const fw = fr.displayWidth, fh = fr.displayHeight;
      const s = Math.min(W / fw, H / fh), dw = fw * s, dh = fh * s;
      g.fillStyle = '#000'; g.fillRect(0, 0, W, H);
      g.drawImage(fr, (W - dw) / 2, (H - dh) / 2, dw, dh);
      return;
    }
    const el = this.ui.els.get(viewId);
    if (!el) return;
    let cv = el.querySelector(':scope > canvas.dexvideo');
    if (!cv) {
      cv = document.createElement('canvas'); cv.className = 'dexvideo';
      el.insertBefore(cv, el.firstChild);
      el.style.overflow = 'hidden';
    }
    const W = Math.max(1, Math.round(el.clientWidth * 2)), H = Math.max(1, Math.round(el.clientHeight * 2));
    if (cv.width !== W || cv.height !== H) { cv.width = W; cv.height = H; }
    const g = cv.getContext('2d');
    const fw = fr.displayWidth, fh = fr.displayHeight;
    const s = Math.min(W / fw, H / fh), dw = fw * s, dh = fh * s;
    g.fillStyle = '#000'; g.fillRect(0, 0, W, H);
    g.drawImage(fr, (W - dw) / 2, (H - dh) / 2, dw, dh);
  }
  text(buf) { return new TextDecoder().decode(buf.slice()); }   // 共有メモリのままでは読めないので写す
  call(op, id, ptr, len, a, b) {
    const u8 = this.ui.vm.u8(); ptr >>>= 0;
    return this.callBuf(op, id, u8.subarray(ptr, ptr + len), a, b);
  }
  /** 頼みを 1 つ受ける。buf は Swift の入れ物（読み書きする）。スレッドありの版は共有メモリの写しで来る */
  callBuf(op, id, buf, a, b) {
    const r = this.callBuf0(op, id, buf, a, b);
    if (this.stab) { if (op === 1) this.pub(r, this.items.get(r)); else this.pub(id, this.items.get(id)); }
    return r;
  }
  callBuf0(op, id, buf, a, b) {
    // 100 番台は WebView（webview.js）
    if (op >= 100 && op < 200 && typeof DexWebViewHost !== 'undefined') return DexWebViewHost.shared(this.ui).call(op, id, buf, a, b);
    if (this.ui.drain) this.ui.drain();   // 絵を出す部品ができているように
    const it = this.items.get(id);
    this.st.calls++;
    const bo = this.st.byOp || (this.st.byOp = {}); bo[op] = (bo[op] || 0) + 1;
    try {
      switch (op) {
        case 1: {   // 変換器を作る（mime）。使えなければ -1
          const mime = this.text(buf);
          const v = mime.startsWith('video/');
          if (v && typeof VideoDecoder === 'undefined') return -1;
          if (!v && typeof AudioDecoder === 'undefined' && mime !== 'audio/mp4a-latm') return -1;
          const nid = this.nextId++; this.items.set(nid, new DexCodec(this, nid, mime)); return nid;
        }
        case 11: {   // この mime を変換できるか（1 / 0）
          const mime = this.text(buf);
          if (this.support.has(mime)) return this.support.get(mime);   // 先に調べた答え
          if (mime.startsWith('video/')) return typeof VideoDecoder !== 'undefined' ? 1 : 0;
          return (typeof AudioDecoder !== 'undefined' || mime === 'audio/mp4a-latm') ? 1 : 0;
        }
        case 2: return it ? it.configure(this.text(buf), b) : -1;
        case 3: return it ? it.input(buf.slice(), a, b) : -1;
        case 4: {   // 次の出力があるか: 見出し 24 バイト（種類・大きさ・時刻・札・待っている数）
          if (!it) return -1;
          const dv = buf.length >= 24 ? new DataView(buf.buffer, buf.byteOffset, 24) : null;
          if (dv) dv.setInt32(20, it.pending(), true);
          if (!it.out.length || !dv) return -1;
          const o = it.out[0];
          dv.setInt32(0, o.kind, true); dv.setInt32(4, o.data.length, true); dv.setFloat64(8, o.timeUs || 0, true); dv.setInt32(16, o.tag || 0, true);
          return 0;
        }
        case 14: {   // 4 と 5 を 1 回で: 見出し 24 バイトのあとに中身を書いて取る（入りきらなければ見出しだけで 0）
          if (!it) return -1;
          const dv = buf.length >= 24 ? new DataView(buf.buffer, buf.byteOffset, 24) : null;
          if (!dv) return -1;
          dv.setInt32(20, it.pending(), true);
          if (!it.out.length) return -1;
          const o = it.out[0];
          dv.setInt32(0, o.kind, true); dv.setInt32(4, o.data.length, true); dv.setFloat64(8, o.timeUs || 0, true); dv.setInt32(16, o.tag || 0, true);
          if (o.data.length > buf.length - 24) return 0;
          it.out.shift(); buf.set(o.data, 24); dv.setInt32(20, it.pending(), true);
          return 1;
        }
        case 5: {   // 出力を取る（中身を書く）
          if (!it || !it.out.length) return -1;
          const o = it.out.shift(); buf.set(o.data.subarray(0, Math.min(buf.length, o.data.length))); return o.data.length;
        }
        case 6: if (it) it.render(b, a !== 0, a); return 0;
        case 7: if (it) it.flush(); return 0;
        case 8: if (it) { it.release(); this.items.delete(id); } return 0;
        case 9: return it ? it.pending() : 0;
        case 10: if (it) it.view = b; return 0;
        case 20: { const nid = this.nextId++; this.items.set(nid, new DexAudioTrack(this, nid, a | 0, b)); return nid; }
        case 21: return it ? it.write(buf.slice()) : -1;
        case 22: if (it) it.play(); return 0;
        case 23: if (it) it.pause(); return 0;
        case 24: if (it) it.flush(); return 0;
        case 25: if (it) { it.release(); this.items.delete(id); } return 0;
        case 26: {   // 鳴った位置。a=1 なら、それが耳に届いた時刻（System.nanoTime の ns）も buf に書く
          if (!it) return 0;
          if (a === 1 && buf.length >= 8) {
            const [pos, pt] = it.stamp();
            const ms = this.epochClock ? performance.timeOrigin + pt : pt;
            new DataView(buf.buffer, buf.byteOffset, 8).setBigInt64(0, BigInt(Math.round(ms * 1e6)), true);
            return pos;
          }
          return it.position();
        }
        case 27: if (it) it.setVolume(a / 1000); return 0;   // 1000 倍で来る
      }
    } catch (e) { console.log('[動画] ' + op + ': ' + (e && e.stack || e)); return -1; }
    return -1;
  }
}

// webview.js — Android の WebView の中身を、iPad の本物の WKWebView にする係（ページ側）
// Java（dexvm/sys/webview/WV.java）は Sys.media の 100 番台で頼む。ページはそれを Swift（app/DexVMWebViews.swift）に渡し、
// Swift からの知らせ（読み込みの始まり・終わり・JS の結果・JS からの Java 呼び出しなど）を溜めて、Java が POLL で取りに来る。
// 重ねる WKWebView の場所は、ページの画面（canvas の並ぶ箱）の中の位置を CSS の点に直して渡す。
class DexWebViewHost {
  static shared(ui) {
    if (!DexWebViewHost.inst) DexWebViewHost.inst = new DexWebViewHost(ui);
    else if (ui && !DexWebViewHost.inst.ui.screenInfo && ui.screenInfo) DexWebViewHost.inst.ui = ui;
    return DexWebViewHost.inst;
  }
  constructor(ui) {
    this.ui = ui || {};
    this.queue = [];
    this.places = new Map();
    this.enc = new TextEncoder();
    this.dec = new TextDecoder();
    this.mst = null;      // スレッドありの版: 溜まった数を共有メモリに書く（Java の POLL がページに頼まずに済む）
    this.count = 0;
    const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.dexvm;
    this.ok = !!(window.dexvmWebViewSupport && h);
    this.handler = h;
    window.dexWVEvent = (m) => { try { for (const e of (m && m.e) || []) this.push(e.join('\x1f')); } catch (_) {} };
    window.addEventListener('resize', () => { for (const [id, p] of this.places) this.sendPlace(id, p); });
  }
  push(s) { this.queue.push(s); this.pub(); }
  pub() { if (this.mst) Atomics.store(this.mst, 776, this.queue.length); }
  text(buf) { return this.dec.decode(buf.slice()); }
  post(o) { try { this.handler.postMessage({ wv: o }); } catch (_) {} }
  /** Java の px（画面の座標）→ ページの CSS の点 */
  sendPlace(id, p) {
    if (!p) { this.post({ op: 102, id, show: 0 }); return; }
    const si = this.ui.screenInfo ? this.ui.screenInfo() : null;
    const el = si && si.el, dpr = (si && si.dpr) || window.devicePixelRatio || 1;
    const r = el ? el.getBoundingClientRect() : { left: 0, top: 0 };
    const c = (v) => v / dpr;
    this.post({ op: 102, id, show: 1,
      x: r.left + c(p[0]), y: r.top + c(p[1]), w: c(p[2]), h: c(p[3]),
      cx: r.left + c(p[4]), cy: r.top + c(p[5]), cw: c(p[6]), ch: c(p[7]) });
  }
  /** Sys.media の 100 番台。buf は Java の入れ物（POLL の時は書く） */
  call(op, id, buf, a, b) {
    this.count++;
    a = Number(a);
    switch (op) {
      case 100: return this.ok ? 1 : 0;                       // CAN
      case 110: {                                            // POLL: 知らせを 1 つ（大きすぎれば -大きさ）
        if (!this.queue.length) return 0;
        const bytes = this.enc.encode(this.queue[0]);
        if (bytes.length > buf.length) return -bytes.length;
        buf.set(bytes);
        this.queue.shift(); this.pub();
        return bytes.length;
      }
      case 102: {                                            // PLACE
        const t = this.text(buf);
        const v = t === '0' ? null : t.split(',').slice(1).map(Number);
        if (v) this.places.set(id, v); else this.places.delete(id);
        this.sendPlace(id, v);
        return 0;
      }
      case 108: this.places.delete(id); this.post({ op, id }); return 0;   // DESTROY
      default:
        if (!this.ok) return -1;
        this.post({ op, id, text: this.text(buf), a, b });
        return 0;
    }
  }
}

// gfx.js — 本物モードの絵を描く係。Swift（RealCanvas.swift など）が送る描画の命令（GfxOut）を canvas の 2D で描く。
// 命令は \u001e 区切り、1 つの命令の中は \u001f 区切り。座標は Android の px。
//  T 先 幅 高さ          描く先を変える（先 < 1000 は窓、それ以外は Bitmap）
//  M a b c d e f         行列（setTransform と同じ並び）
//  S / R                 save / restore
//  L α l t r b [塗り]    saveLayer（LR で戻すときに α で重ねる）
//  C r 演算 l t r b / C p 演算 道   切り抜き（演算 1 = 重なり、0 = 引く）
//  k 色 合成             drawColor
//  pa 塗り / pt x y 塗り / pts "x y …" 塗り / l x0 y0 x1 y1 塗り / ls "…" 塗り
//  r / o l t r b 塗り    四角・楕円      c cx cy 半径 塗り      rr l t r b rx ry 塗り
//  a l t r b 始め 角度 中心 塗り          p 道 塗り              ph …（穴、今は何もしない）
//  F 番号 場所 番号 太さ 斜体 軸          フォントを知らせる
//  g フォント 大きさ 横倍率 傾き 「x y 字」\u001d… 塗り
//  b 絵 sl st sr sb dl dt dr db 塗り      n9 絵 l t r b 横の区切り 縦の区切り 塗り
//  BI 絵 幅 高さ 鍵（画像ファイル） / BP 絵 幅 高さ 鍵（RGBA の画素）
//  P 窓 幅 高さ          窓を描き終えた
//  W 窓 x y 重なり α 見える 色   窓（層）の場所・重なり（本物の SurfaceFlinger の合成。色があれば色の層）
// 塗り: 色(ARGB 16 進),形,太さ,端,角,旗,影,shader,mask,合成,色フィルタ,線の効果,miter
"use strict";

class DexGfx {
  /**
   * host.windowCanvas(id, w, h) → 窓の canvas
   * host.blob(key) → Uint8Array（BI・BP の中身）
   * host.fontUrl(path) → フォントの URL（無ければ null）
   * host.onImageReady() → 画像が読めたので描き直してほしい
   * host.onPresent(id) → 窓を描き終えた
   * host.windowPlace(id, {x, y, z, alpha, shown, color}) → 窓の場所・重なり（color は ARGB 16 進、無ければ ""）
   */
  static get MAX_ONE_PX() { return 16777216; }
  static get MAX_TOTAL_PX() { return 33554432; }
  constructor(host) {
    this.host = host;
    this.surfaces = new Map();   // id → { canvas, ctx, layers: [] }
    this.fonts = new Map();      // id → { family, weight, italic, ready }
    this.images = new Map();     // 絵の番号 → { canvas, w, h, pending }
    this.pathCache = new Map();
    this.specCache = new Map();
    this.cur = null;
    this.layerPool = [];         // 重ね描き（saveLayer）の canvas の使い回し
    this.layerCount = 0;
    this.frames = new Map();     // 窓 → 描いた回数
    this.errors = [];            // 描けなかった命令（最初の数個）
    this.errorCount = 0;
  }
  /** 描けなかった命令を覚え、最初の数個はページのログへ */
  fail(op, e) {
    this.errorCount++;
    const msg = String(op).split("\u001f").slice(0, 4).join(" ").slice(0, 60) + ": " + (e && e.message || e);
    if (this.errors.length < 20) this.errors.push(msg);
    if (this.errorCount <= 5 && this.host.onError) this.host.onError(msg);
    else if (this.errorCount === 6 && this.host.onError) this.host.onError("（描けない命令がまだあります。これからは省きます）");
  }
  takeLayer(w, h) {
    const cv = this.layerPool.pop() || document.createElement("canvas");
    cv.width = w; cv.height = h;     // 大きさを入れ直すと中身と状態が消える
    return cv;
  }
  giveLayer(cv) {
    if (!cv) return;
    if (this.layerPool.length < 12) this.layerPool.push(cv);
    else { cv.width = 1; cv.height = 1; }   // 手放す（Safari はすぐには片付けないので小さくしておく）
  }
  /** 「ログをコピー」に付ける様子 */
  report() {
    const out = [];
    for (const [id, s] of this.surfaces) {
      if (id >= 1000) continue;
      const cv = s.canvas;
      out.push("窓 " + id + ": canvas " + cv.width + "×" + cv.height + "・描いた " + (this.frames.get(id) || 0) + " 回" + (s.ctx ? "" : "・2D が無い") + (s.layers.length ? "・重ね " + s.layers.length : ""));
    }
    out.push("重ね描き " + this.layerCount + " 回・描けない命令 " + this.errorCount + " 個・戻されなかった save " + (this.unbalanced || 0) + " 回");
    for (const e of this.errors) out.push("  " + e);
    for (const [id, s] of this.surfaces) if (id < 1000 && s.lastRec) out.push(...this.frameReport(id, s));
    return out;
  }
  /** 窓の最後の 1 回分の命令を調べる: 種類ごとの数・色・重ね描き・描き直しの試し */
  frameReport(id, s) {
    const rec = s.lastRec, out = [], kinds = {}, W = s.canvas.width, H = s.canvas.height;
    let depth = 0, maxDepth = 0, big = [], xfers = {}, layers = [], text = 0, bmp = 0, missingBmp = 0;
    for (let i = 0; i < rec.length; i++) {
      const f = rec[i].split("\u001f"), k = f[0];
      kinds[k] = (kinds[k] || 0) + 1;
      if (k === "S" || k === "L") { depth++; maxDepth = Math.max(maxDepth, depth); }
      if (k === "R" || k === "LR") depth--;
      if (k === "L") layers.push(f.slice(1, 6).join(" "));
      if (k === "g") text++;
      if (k === "b") { bmp++; const im = this.images.get(+f[1]); if (!im || im.pending) missingBmp++; }
      const paint = k === "r" ? f[5] : k === "rr" || k === "o" ? f[f.length - 1] : k === "p" ? f[2] : null;
      if (paint) { const x = paint.split(",")[9]; if (x !== undefined && x !== "" && x !== "3") xfers[x] = (xfers[x] || 0) + 1; }
      if (k === "r" && (+f[3] - +f[1]) >= W * 0.9 && (+f[4] - +f[2]) >= H * 0.5) big.push(i + ":" + (f[5] || "").split(",")[0]);
      if (k === "k" && i > 3) big.push(i + ":k " + f[1] + " " + f[2]);
    }
    out.push("窓 " + id + " の最後の 1 回: 命令 " + rec.length + " 個・入れ子 最大 " + maxDepth + "・終わりの入れ子 " + depth);
    out.push("  種類: " + Object.entries(kinds).sort((a, b) => b[1] - a[1]).map(([k, n]) => k + "=" + n).join(" "));
    out.push("  字 " + text + "・絵 " + bmp + "（まだ無い絵 " + missingBmp + "）・特別な重ね方 " + JSON.stringify(xfers) + "・大きな塗り " + big.slice(0, 8).join(" "));
    if (layers.length) out.push("  重ね描き: " + layers.slice(0, 6).join(" / ") + (layers.length > 6 ? " …ほか " + (layers.length - 6) : ""));
    // 描き直しの試し: 新しい canvas に同じ命令で描いて、色を比べる
    try {
      const cv = document.createElement("canvas");
      const g = new DexGfx({ windowCanvas: () => cv, windowPlace() {}, blob: () => null, fontUrl: () => null, onImageReady() {}, onPresent() {} });
      g.images = this.images; g.fonts = this.fonts;
      g.run("T\u001f" + id + "\u001f" + W + "\u001f" + H + "\u001e" + rec.filter(o => o[0] !== "T").join("\u001e"));
      const pts = [[0.5, 0.03], [0.5, 0.15], [0.1, 0.3], [0.5, 0.5], [0.9, 0.7], [0.5, 0.95]];
      const col = (c) => pts.map(([fx, fy]) => { try { const d = c.getContext("2d").getImageData(Math.floor(fx * W), Math.floor(fy * H), 1, 1).data; return [d[3], d[0], d[1], d[2]].map(v => v.toString(16).padStart(2, "0")).join(""); } catch (e) { return "?"; } }).join(" ");
      out.push("  描き直しの試し: " + col(cv) + (g.errorCount ? "（描けない " + g.errorCount + ": " + g.errors.slice(0, 2).join(" | ") + "）" : ""));
      out.push("  いまの窓:       " + col(s.canvas));
    } catch (e) { out.push("  描き直しの試しができない: " + e); }
    return out;
  }

  // ---- 描く先 ----
  surface(id, w, h) {
    let s = this.surfaces.get(id);
    if (id < 1000) {
      const cv = this.host.windowCanvas(id, w, h);
      if (!s || s.canvas !== cv) { s = { id, canvas: cv, ctx: cv.getContext("2d"), layers: [], base: null }; s.base = s.ctx; this.surfaces.set(id, s); }
    } else {
      if (!s) {
        const img = this.bitmapCanvas(id, w, h);
        s = { id, canvas: img.canvas, ctx: img.canvas.getContext("2d"), layers: [], base: null }; s.base = s.ctx;
        this.surfaces.set(id, s);
      }
    }
    if (w > 0 && h > 0 && (s.canvas.width !== w || s.canvas.height !== h)) {
      if (id < 1000) { s.canvas.width = w; s.canvas.height = h; } else this.sizeImage(s.canvas, w, h);
      for (const L of s.layers) this.giveLayer(L.canvas);
      s.ctx = s.base; s.layers = []; s.ox = 0; s.oy = 0;
    }
    return s;
  }
  /** 描き先を捨てる（重ねの canvas は使い回しへ返す） */
  dropSurface(id) {
    const s = this.surfaces.get(id);
    if (!s) return;
    for (const L of s.layers) this.giveLayer(L.canvas);
    s.layers = [];
    this.surfaces.delete(id);
    if (this.cur === s) this.cur = null;
  }
  /** ページが持っている絵の数と画素（メモリの手がかり） */
  imageStats() {
    let n = 0, px = 0;
    let fn = 0, fpx = 0;
    for (const im of this.images.values()) {
      n++; if (im.canvas) px += im.canvas.width * im.canvas.height;
      if (im.filtered) for (const cv of im.filtered.values()) { fn++; fpx += cv.width * cv.height; }
    }
    let wpx = 0;
    for (const s of this.surfaces.values()) if (s.base && s.base.canvas) wpx += s.base.canvas.width * s.base.canvas.height;
    return { n, mb: Math.round(px * 4 / 1048576), wins: this.surfaces.size, wmb: Math.round(wpx * 4 / 1048576), fn, fmb: Math.round(fpx * 4 / 1048576) };
  }
  /** 絵（Bitmap）の canvas の大きさを入れる。大きすぎる時は作らずに 1×1 にして、ログに出す（返り値 false）。
   *  上限: 1 枚 1600 万画素（Safari の canvas 1 枚の上限）、ページの絵の合計 3200 万画素（約 128MB）。
   *  理由: 超えて作ると Safari はページごと止めることがあり、そうなると VM 全体が終わる。
   *  捨てて作り直すことはできない（絵の中身はページへ一度しか来ない）ので、その絵が描けないことを選ぶ */
  sizeImage(cv, w, h) {
    w = Math.max(1, w | 0); h = Math.max(1, h | 0);
    const add = w * h;
    let total = 0;   // この canvas 自身は数えない（大きさを変えるので）
    for (const im of this.images.values()) if (im.canvas && im.canvas !== cv) total += im.canvas.width * im.canvas.height;
    if (add > DexGfx.MAX_ONE_PX || total + add > DexGfx.MAX_TOTAL_PX) {
      cv.width = 1; cv.height = 1;
      this.tooBig = (this.tooBig || 0) + 1;
      if (this.tooBig <= 5 && this.host.onError) this.host.onError("絵が大きすぎるので描きません: " + w + "×" + h + "（ページの絵の合計 " + Math.round(total / 1048576) + " 百万画素）");
      return false;
    }
    if (cv.width !== w || cv.height !== h) { cv.width = w; cv.height = h; }
    return true;
  }
  bitmapCanvas(id, w, h) {
    let im = this.images.get(id);
    if (!im) {
      const cv = document.createElement("canvas");
      this.sizeImage(cv, w, h);
      im = { canvas: cv, w, h, pending: false };
      this.images.set(id, im);
    }
    return im;
  }

  // ---- 塗り方 ----
  static color(hex) {
    const v = parseInt(hex, 16) >>> 0;
    const a = (v >>> 24) / 255, r = (v >>> 16) & 255, g = (v >>> 8) & 255, b = v & 255;
    return { css: `rgba(${r},${g},${b},${a})`, a };
  }
  parsePaint(spec) {
    const f = (spec || "ff000000,0,0,0,0,1").split(",");
    const c = DexGfx.color(f[0] || "ff000000");
    return {
      color: c.css, alpha: c.a, argb: parseInt(f[0] || "ff000000", 16) >>> 0, style: +f[1] || 0, width: +f[2] || 0, cap: +f[3] || 0, join: +f[4] || 0, flags: +f[5] || 0,
      shadow: f[6] || "", shader: f[7] || "", mask: f[8] || "", xfer: f[9] === undefined || f[9] === "" ? 3 : +f[9],
      cfilter: f[10] || "", effect: f[11] || "", miter: f[12] ? +f[12] : 4,
    };
  }
  static blend(mode) {
    return ["destination-out", "copy", "destination-over", "source-over", "destination-over", "source-in", "destination-in",
      "source-out", "destination-out", "source-atop", "destination-atop", "xor", "lighter", "multiply", "screen", "overlay",
      "darken", "lighten", "color-dodge", "color-burn", "hard-light", "soft-light", "difference", "exclusion", "multiply",
      "hue", "saturation", "color", "luminosity"][mode] || "source-over";
  }
  // ---- shader・色フィルタ（文字は JSON の , を ; にしたもの） ----
  spec(text) {
    let o = this.specCache.get(text);
    if (o === undefined) {
      try { o = JSON.parse(text.replace(/;/g, ",")); } catch (_) { o = null; }
      if (this.specCache.size > 2000) this.specCache.clear();
      this.specCache.set(text, o);
    }
    return o;
  }
  static css(argb) { return `rgba(${(argb >>> 16) & 255},${(argb >>> 8) & 255},${argb & 255},${((argb >>> 24) & 255) / 255})`; }
  /** 色フィルタを 1 つの色（ARGB）に掛ける（Skia の SkColorFilter と同じ計算） */
  filterColor(cf, argb) {
    const A = v => ((v >>> 24) & 255) / 255, R = v => ((v >>> 16) & 255) / 255, G = v => ((v >>> 8) & 255) / 255, B = v => (v & 255) / 255;
    const pack = (a, r, g, b) => {
      const c = x => Math.max(0, Math.min(255, Math.round(x * 255)));
      return ((c(a) << 24) | (c(r) << 16) | (c(g) << 8) | c(b)) >>> 0;
    };
    if (cf.t === "bf") {
      // 合成（あらかじめ α を掛けた値で）: s = フィルタの色、d = 元の色
      const s = cf.c >>> 0, sa = A(s), da = A(argb);
      const S = [sa, R(s) * sa, G(s) * sa, B(s) * sa], D = [da, R(argb) * da, G(argb) * da, B(argb) * da];
      const pd = (fs, fd) => S.map((v, i) => v * fs + D[i] * fd);
      let o;
      switch (cf.mode) {
        case 0: o = [0, 0, 0, 0]; break;
        case 1: o = S; break;
        case 2: o = D; break;
        case 3: o = pd(1, 1 - sa); break;
        case 4: o = pd(1 - da, 1); break;
        case 5: o = pd(da, 0); break;
        case 6: o = pd(0, sa); break;
        case 7: o = pd(1 - da, 0); break;
        case 8: o = pd(0, 1 - sa); break;
        case 9: o = pd(da, 1 - sa); break;
        case 10: o = pd(1 - da, sa); break;
        case 11: o = pd(1 - da, 1 - sa); break;
        case 12: o = S.map((v, i) => Math.min(1, v + D[i])); break;
        case 13: o = S.map((v, i) => v * D[i]); break;
        case 14: o = S.map((v, i) => v + D[i] - v * D[i]); break;
        case 24: o = S.map((v, i) => i === 0 ? v + D[0] - v * D[0] : v * (1 - da) + D[i] * (1 - sa) + v * D[i]); break;
        default: o = pd(1, 1 - sa);
      }
      const a = o[0];
      return a <= 0 ? 0 : pack(a, o[1] / a, o[2] / a, o[3] / a);
    }
    if (cf.t === "cm" && cf.v && cf.v.length >= 20) {
      const m = cf.v, r = (argb >>> 16) & 255, g = (argb >>> 8) & 255, b = argb & 255, a = (argb >>> 24) & 255;
      const ch = k => (m[k] * r + m[k + 1] * g + m[k + 2] * b + m[k + 3] * a + m[k + 4]) / 255;
      return pack(ch(15), ch(0), ch(5), ch(10));
    }
    if (cf.t === "li") {
      const ch = sh => Math.min(255, (((argb >>> sh) & 255) * ((cf.mul >>> sh) & 255)) / 255 + ((cf.add >>> sh) & 255)) / 255;
      return pack(A(argb), ch(16), ch(8), ch(0));
    }
    return argb;
  }
  /** 色フィルタを掛けた写しを全部捨てる（canvas は小さくしてから。Safari は canvas のメモリをすぐ返さないことがある） */
  dropFiltered(im) {
    const m = im.filtered;
    if (!m) return;
    for (const cv of m.values()) { try { cv.width = 1; cv.height = 1; } catch (_) {} }
    im.filtered = null;
  }
  /** 色フィルタを掛けた絵（画素ごと。結果は覚えておく） */
  filteredImage(im, cfText) {
    const cf = this.spec(cfText);
    if (!cf) return im.canvas;
    const key = cfText + "|" + (im.ver || 0);
    im.filtered = im.filtered || new Map();
    let cv = im.filtered.get(key);
    if (cv) return cv;
    cv = document.createElement("canvas");
    cv.width = im.canvas.width; cv.height = im.canvas.height;
    const c = cv.getContext("2d");
    c.drawImage(im.canvas, 0, 0);
    try {
      const d = c.getImageData(0, 0, cv.width, cv.height), px = d.data, memo = new Map();
      for (let i = 0; i < px.length; i += 4) {
        if (px[i + 3] === 0 && cf.t !== "cm") { if (cf.t !== "bf" || [5, 9, 13, 24].includes(cf.mode)) continue; }
        const v = ((px[i + 3] << 24) | (px[i] << 16) | (px[i + 1] << 8) | px[i + 2]) >>> 0;
        let o = memo.get(v);
        if (o === undefined) { o = this.filterColor(cf, v); if (memo.size < 4096) memo.set(v, o); }
        px[i] = (o >>> 16) & 255; px[i + 1] = (o >>> 8) & 255; px[i + 2] = o & 255; px[i + 3] = (o >>> 24) & 255;
      }
      c.putImageData(d, 0, 0);
    } catch (_) {}
    if (im.filtered.size >= 8) this.dropFiltered(im);
    im.filtered = im.filtered || new Map();
    im.filtered.set(key, cv);
    return cv;
  }
  /** shader → canvas の塗り（グラデーション・模様）。作れなければ null */
  shaderStyle(ctx, text) {
    const sh = this.spec(text);
    if (!sh) return null;
    const m = sh.m || [1, 0, 0, 0, 1, 0];
    const T = (x, y) => [m[0] * x + m[1] * y + m[2], m[3] * x + m[4] * y + m[5]];
    const stops = (g, colors, pos, tile, copies) => {
      const n = colors.length;
      const at = i => pos && pos.length === n ? pos[i] : (n > 1 ? i / (n - 1) : 0);
      if (!tile || copies <= 1) { for (let i = 0; i < n; i++) g.addColorStop(Math.max(0, Math.min(1, at(i))), DexGfx.css(colors[i])); return; }
      // REPEAT・MIRROR: 線を copies 倍に伸ばして、同じ並びを繰り返す
      for (let k = 0; k < copies; k++) {
        const flip = tile === 2 && (k % 2 === 1);
        for (let i = 0; i < n; i++) {
          const t = flip ? 1 - at(n - 1 - i) : at(i);
          g.addColorStop(Math.max(0, Math.min(1, (k + t) / copies)), DexGfx.css(colors[flip ? n - 1 - i : i]));
        }
      }
    };
    if (sh.t === "lg") {
      let [x0, y0] = T(sh.p[0], sh.p[1]), [x1, y1] = T(sh.p[2], sh.p[3]);
      const copies = sh.tile ? 33 : 1;
      if (copies > 1) { const dx = x1 - x0, dy = y1 - y0; x0 -= dx * 16; y0 -= dy * 16; x1 = x0 + dx * copies; y1 = y0 + dy * copies; }
      const g = ctx.createLinearGradient(x0, y0, x1, y1);
      stops(g, sh.c, sh.pos, sh.tile, copies);
      return g;
    }
    if (sh.t === "rg") {
      const k = Math.sqrt(Math.abs(m[0] * m[4] - m[1] * m[3])) || 1;
      const [x0, y0] = T(sh.p[0], sh.p[1]), [x1, y1] = T(sh.p[3], sh.p[4]);
      const copies = sh.tile ? 16 : 1;
      const r0 = Math.max(0, sh.p[2] * k), r1 = Math.max(0, sh.p[5] * k);
      const g = ctx.createRadialGradient(x0, y0, r0, x1, y1, r0 + (r1 - r0) * copies);
      stops(g, sh.c, sh.pos, sh.tile, copies);
      return g;
    }
    if (sh.t === "sg" && ctx.createConicGradient) {
      const [cx, cy] = T(sh.p[0], sh.p[1]);
      const g = ctx.createConicGradient(Math.atan2(m[3], m[0]), cx, cy);
      stops(g, sh.c, sh.pos, 0, 1);
      return g;
    }
    if (sh.t === "bm") {
      const im = this.images.get(+sh.b);
      if (!im) return null;
      const rep = (sh.tx === 0 ? "" : "x") + (sh.ty === 0 ? "" : "y");
      const pat = ctx.createPattern(im.canvas, rep === "xy" ? "repeat" : rep === "x" ? "repeat-x" : rep === "y" ? "repeat-y" : "no-repeat");
      if (pat && pat.setTransform) pat.setTransform(new DOMMatrix([m[0], m[3], m[1], m[4], m[2], m[5]]));
      return pat;
    }
    if (sh.t === "cs") {
      // 組み合わせ: 上に重ねる方（src）を使う（無ければ下）
      const pick = sh.s || sh.d;
      return pick ? this.shaderStyle(ctx, JSON.stringify(pick).replace(/,/g, ";")) : null;
    }
    return null;
  }

  applyPaint(ctx, p) {
    let col = p.color;
    if (p.cfilter && !p.shader) { const cf = this.spec(p.cfilter); if (cf) col = DexGfx.css(this.filterColor(cf, p.argb)); }
    ctx.fillStyle = col; ctx.strokeStyle = col;
    if (p.shader) {
      const st = this.shaderStyle(ctx, p.shader);
      if (st) { ctx.fillStyle = st; ctx.strokeStyle = st; ctx.globalAlpha = p.alpha; }
    }
    ctx.lineWidth = p.width > 0 ? p.width : 1 / Math.max(1e-3, Math.hypot(ctx.getTransform().a, ctx.getTransform().b));
    ctx.lineCap = ["butt", "round", "square"][p.cap] || "butt";
    ctx.lineJoin = ["miter", "round", "bevel"][p.join] || "miter";
    ctx.miterLimit = p.miter;
    ctx.imageSmoothingEnabled = (p.flags & 2) !== 0;
    ctx.globalCompositeOperation = p.xfer === 3 ? "source-over" : DexGfx.blend(p.xfer);
    if (p.xfer === 0) { ctx.fillStyle = ctx.strokeStyle = "#000"; }
    if (p.shadow) {
      const [rad, dx, dy, col] = p.shadow.split(" ");
      const sigma = (+rad) > 0 ? (+rad) * 0.57735 + 0.5 : 0;
      ctx.shadowBlur = sigma * 2; ctx.shadowOffsetX = +dx; ctx.shadowOffsetY = +dy; ctx.shadowColor = DexGfx.color(col).css;
    } else { ctx.shadowColor = "rgba(0,0,0,0)"; ctx.shadowBlur = 0; ctx.shadowOffsetX = 0; ctx.shadowOffsetY = 0; }
    if ('filter' in ctx) {
      // ぼかし（BlurMaskFilter: "blur 半径 種類"）。半径 → sigma は Skia と同じ
      const mk = p.mask ? p.mask.split(" ") : null;
      ctx.filter = mk && mk[0] === "blur" ? "blur(" + ((+mk[1]) * 0.57735 + 0.5).toFixed(2) + "px)" : "none";
    }
    if (p.effect) {
      // dash 間隔… 位相
      const d = p.effect.split(" ");
      if (d[0] === "dash") { ctx.setLineDash(d.slice(1, -1).map(Number)); ctx.lineDashOffset = +d[d.length - 1]; } else ctx.setLineDash([]);
    } else ctx.setLineDash([]);
  }
  /** 塗り方で描く: fill / stroke を形で分ける */
  /** canvas の合成のうち、形の外まで消してしまうもの（Skia では形の中だけが変わる） */
  static unbounded(x) { return x === 1 || x === 5 || x === 6 || x === 7 || x === 10; }
  paintShape(ctx, p, fillFn, strokeFn, shape) {
    ctx.save();
    if (shape && p.style === 0 && DexGfx.unbounded(p.xfer)) ctx.clip(shape.p || shape, shape.rule || "nonzero");
    this.applyPaint(ctx, p);
    if (p.style === 0 || p.style === 2) fillFn();
    if (p.style === 1 || p.style === 2) strokeFn();
    ctx.restore();
  }
  path(spec) {
    let e = this.pathCache.get(spec);
    if (e) return e;
    const parts = spec.split(" ");
    const even = parts[0] === "e";
    let d = "";
    for (let i = 1; i < parts.length; i++) d += parts[i] + " ";
    let p2;
    try { p2 = new Path2D(d); } catch (_) { p2 = new Path2D(); }
    e = { p: p2, rule: even ? "evenodd" : "nonzero" };
    if (this.pathCache.size > 4000) this.pathCache.clear();
    this.pathCache.set(spec, e);
    return e;
  }

  // ---- フォント ----
  font(f) {
    const [, id, path, index, weight, italic] = f;
    if (this.fonts.has(+id)) return;
    const rec = { family: "dexf" + id, weight: +weight || 400, italic: italic === "1", ready: false, fallback: false };
    this.fonts.set(+id, rec);
    const url = path.endsWith(".ttc") ? null : this.host.fontUrl(path);
    if (!url || typeof FontFace === "undefined") { rec.fallback = true; return; }
    const ff = new FontFace(rec.family, `url(${url})`, { weight: String(rec.weight), style: rec.italic ? "italic" : "normal" });
    rec.promise = ff.load().then(x => { document.fonts.add(x); rec.ready = true; this.host.onImageReady && this.host.onImageReady(); })
      .catch(() => { rec.fallback = true; });
  }
  fontCss(id, size) {
    const r = this.fonts.get(+id);
    const fam = r && r.ready ? `${r.family}, sans-serif` : "sans-serif";
    return `${r && r.italic ? "italic " : ""}${r ? r.weight : 400} ${size}px ${fam}`;
  }

  // ---- 絵 ----
  bitmapImage(f, raw) {
    const id = +f[1], w = +f[2], h = +f[3];
    const im = this.bitmapCanvas(id, w, h);
    // 中身はページへ一度だけ来る（描き直しで同じ命令をもう一度読んだ時は、前の絵のまま）
    const bytes = this.host.blob(f[4]);
    if (!bytes) return;
    im.ver = (im.ver || 0) + 1; this.dropFiltered(im);
    im.canvas.width = 1; im.canvas.height = 1;   // 中身を消してから大きさを確かめる
    if (!this.sizeImage(im.canvas, w, h)) return;
    if (raw) {
      const data = new ImageData(new Uint8ClampedArray(bytes.buffer, bytes.byteOffset, w * h * 4), w, h);
      im.canvas.getContext("2d").putImageData(data, 0, 0);
      return;
    }
    im.pending = true; im.drawnWhilePending = false;
    const blob = new Blob([bytes]);
    createImageBitmap(blob).then(bmp => {
      const c = im.canvas.getContext("2d");
      c.save(); c.setTransform(1, 0, 0, 1, 0, 0);
      // 読んでいる間にこの絵へ描いていたら、その絵の下に置く
      if (im.drawnWhilePending) c.globalCompositeOperation = "destination-over"; else c.clearRect(0, 0, w, h);
      c.drawImage(bmp, 0, 0, w, h);
      c.restore();
      im.pending = false; im.ver = (im.ver || 0) + 1; this.dropFiltered(im);
      this.host.onImageReady && this.host.onImageReady();
    }).catch(() => { im.pending = false; });
  }
  drawBitmap(ctx, f) {
    const im = this.images.get(+f[1]);
    if (!im) return;
    const n = f.slice(2, 10).map(Number);
    const p = this.parsePaint(f[10]);
    ctx.save();
    this.applyPaint(ctx, p);
    ctx.globalAlpha = p.alpha;
    const sw = n[2] - n[0], sh = n[3] - n[1];
    if (DexGfx.unbounded(p.xfer)) { const cp = new Path2D(); cp.rect(n[4], n[5], n[6] - n[4], n[7] - n[5]); ctx.clip(cp); }
    const src = p.cfilter ? this.filteredImage(im, p.cfilter) : im.canvas;
    if (sw > 0 && sh > 0) ctx.drawImage(src, n[0], n[1], sw, sh, n[4], n[5], n[6] - n[4], n[7] - n[5]);
    ctx.restore();
  }
  /** 9 パッチ: 区切りの中（偶数番 → 奇数番）が伸びる所 */
  drawNinePatch(ctx, f) {
    const im = this.images.get(+f[1]);
    if (!im) return;
    const l = +f[2], t = +f[3], r = +f[4], b = +f[5];
    const xd = f[6] ? f[6].split(" ").map(Number) : [], yd = f[7] ? f[7].split(" ").map(Number) : [];
    const p = this.parsePaint(f[8]);
    const segs = (divs, size, dst) => {
      const s = []; let pos = 0;
      for (let i = 0; i + 1 < divs.length; i += 2) {
        if (divs[i] > pos) s.push([pos, divs[i], false]);
        s.push([divs[i], divs[i + 1], true]); pos = divs[i + 1];
      }
      if (pos < size) s.push([pos, size, false]);
      if (!s.length) s.push([0, size, true]);
      let fixed = 0, stretch = 0;
      for (const [a, e, st] of s) { if (st) stretch += e - a; else fixed += e - a; }
      const free = Math.max(0, dst - fixed), k = fixed > dst && fixed > 0 ? dst / fixed : 1;
      let at = 0;
      return s.map(([a, e, st]) => {
        const len = st ? (stretch > 0 ? (e - a) / stretch * free : 0) : (e - a) * k;
        const o = [a, e - a, at, len]; at += len; return o;
      });
    };
    const xs = segs(xd, im.w, r - l), ys = segs(yd, im.h, b - t);
    ctx.save();
    this.applyPaint(ctx, p);
    ctx.globalAlpha = p.alpha;
    const src = p.cfilter ? this.filteredImage(im, p.cfilter) : im.canvas;
    for (const y of ys) for (const x of xs) {
      if (x[1] <= 0 || y[1] <= 0 || x[3] <= 0 || y[3] <= 0) continue;
      ctx.drawImage(src, x[0], y[0], x[1], y[1], l + x[2], t + y[2], x[3], y[3]);
    }
    ctx.restore();
  }

  // ---- 文字 ----
  drawGlyphs(ctx, f) {
    const size = +f[2], sx = +f[3] || 1, skew = +f[4] || 0;
    const p = this.parsePaint(f[6]);
    ctx.save();
    this.applyPaint(ctx, p);
    ctx.font = this.fontCss(f[1], size);
    ctx.textAlign = "left"; ctx.textBaseline = "alphabetic";
    for (const item of f[5].split("\u001d")) {
      const a = item.indexOf(" "), b2 = item.indexOf(" ", a + 1);
      if (a < 0 || b2 < 0) continue;
      const x = +item.slice(0, a), y = +item.slice(a + 1, b2), s = item.slice(b2 + 1);
      if (!s) continue;
      ctx.save();
      ctx.translate(x, y);
      if (sx !== 1 || skew !== 0) ctx.transform(sx, 0, skew, 1, 0, 0);
      if (p.style === 0 || p.style === 2) ctx.fillText(s, 0, 0);
      if (p.style === 1 || p.style === 2) ctx.strokeText(s, 0, 0);
      ctx.restore();
    }
    ctx.restore();
  }

  // ---- 命令を全部動かす ----
  run(text, replay) {
    if (!text) return;
    const ops = text.split("\u001e");
    for (const op of ops) {
      if (!op) continue;
      const f = op.split("\u001f");
      // 描き直し（画像が後から読めた時）では、絵の中身（BI・BP・BC）は送り直さない（後で描いた絵を古い中身で消すため）
      if (replay && (f[0] === "BI" || f[0] === "BP" || f[0] === "BC" || f[0] === "BX")) continue;
      const t0 = performance.now();
      try { this.op(f); } catch (e) { this.fail(op, e); }
      if (typeof DexBusy !== "undefined") {
        const d = performance.now() - t0, s = this.cur;
        DexBusy.add("描く " + f[0], d, d >= 8 ? (s ? "描き先 " + s.id + "・" + (s.base ? s.base.canvas.width + "×" + s.base.canvas.height : "?") : "描き先なし") + "・命令 " + op.slice(0, 60).replace(/[\u001d-\u001f]/g, " ") : undefined);
      }
      // 窓に描いた命令を、1 回分（T から P まで）ずつ覚える（「ログをコピー」で中身を調べるため）
      const c = this.cur;
      if (c && c.id < 1000 && f[0] !== "P") { if (!c.rec) c.rec = []; if (c.rec.length < 20000) c.rec.push(op); }
    }
  }
  op(f) {
    const k = f[0];
    if (k === "T") {
      this.cur = this.surface(+f[1], +f[2], +f[3]);
      if (!this.cur.base) this.fail("T", new Error("canvas " + f[1] + " の 2D が作れません（" + f[2] + "×" + f[3] + "）"));
      return;
    }
    if (k === "F") { this.font(f); return; }
    if (k === "BI") { this.bitmapImage(f, false); return; }
    if (k === "BP") { this.bitmapImage(f, true); return; }
    if (k === "BX") {
      // 使い終わった絵（Bitmap.recycle）: canvas を小さくしてから捨てる（Safari は canvas のメモリをすぐ返さないことがある）
      const im = this.images.get(+f[1]);
      if (im) {
        if (im.canvas) { im.canvas.width = 1; im.canvas.height = 1; }
        this.dropFiltered(im);   // 色フィルタを掛けた写しも小さくして捨てる（step55 までは Map の .width を見ていて、何も縮んでいなかった）
        this.images.delete(+f[1]);
      }
      this.dropSurface(+f[1]);   // その絵に描いていた時の描き先も捨てる（残すと数が増え続ける）
      return;
    }
    if (k === "WX") {
      // 使われなくなった窓の層（SurfaceControl が全部 release された）: canvas と描き先を捨てる
      const id = +f[1];
      this.dropSurface(id);
      if (this.host.windowRemove) this.host.windowRemove(id);
      return;
    }
    if (k === "BC") {
      // 絵の写し（Bitmap.copy）: 元の中身はページの canvas にある
      const src = this.images.get(+f[2]), w = +f[3], h = +f[4];
      const im = this.bitmapCanvas(+f[1], w, h);
      im.canvas.width = 1; im.canvas.height = 1;
      if (src && this.sizeImage(im.canvas, w, h)) im.canvas.getContext("2d").drawImage(src.canvas, 0, 0);
      im.ver = (im.ver || 0) + 1; this.dropFiltered(im);
      return;
    }
    if (k === "P") {
      // 窓を描き終えた: 戻されなかった重ね描きは捨てる（本物も lockCanvas で状態は最初から）
      const ps = this.surfaces.get(+f[1]);
      if (ps) {
        while (ps.layers.length) this.giveLayer(ps.layers.pop().canvas);
        ps.ctx = ps.base; ps.ox = 0; ps.oy = 0;
        // 戻されなかった save は戻す（次の回に切り抜きなどが残らないように）
        if ((ps.bd || 0) > 0) { this.unbalanced = (this.unbalanced || 0) + 1; while (ps.bd > 0) { ps.base.restore(); ps.bd--; } }
        if (ps.rec) { ps.lastRec = ps.rec; ps.rec = null; }
      }
      this.frames.set(+f[1], (this.frames.get(+f[1]) || 0) + 1);
      this.host.onPresent && this.host.onPresent(+f[1]);
      return;
    }
    if (k === "K") { this.host.ime && this.host.ime(f[1] === "1", +f[2] || 0, +f[3] || 0); return; }
    if (k === "W") { this.host.windowPlace && this.host.windowPlace(+f[1], { x: +f[2], y: +f[3], z: +f[4], alpha: +f[5], shown: f[6] === "1", color: f[7] || "", w: +(f[8] || 0), h: +(f[9] || 0), dw: +(f[10] || 0), dh: +(f[11] || 0) }); return; }
    const s = this.cur;
    if (!s) return;
    const ctx = s.ctx;
    const N = i => +f[i];
    if (s.id >= 1000) {
      // 絵（Bitmap）に描いた: 読み込み中の画像が後から来ても、この絵を消さないように
      const im = this.images.get(s.id);
      if (im) { if (im.pending) im.drawnWhilePending = true; im.ver = (im.ver || 0) + 1; this.dropFiltered(im); }
    }
    switch (k) {
      case "M": ctx.setTransform(N(1), N(2), N(3), N(4), N(5) - (s.ox || 0), N(6) - (s.oy || 0)); return;
      case "S": ctx.save(); if (ctx === s.base) s.bd = (s.bd || 0) + 1; return;
      case "R":
        if (ctx !== s.base) { ctx.restore(); return; }
        if ((s.bd || 0) > 0) { ctx.restore(); s.bd--; }
        return;
      case "L": {
        // saveLayer: 重ねる範囲（l t r b）だけの canvas に描き、LR で親に重ねる。canvas は使い回す
        // （前は 1 回ごとに窓と同じ大きさの canvas を作っていた。iPad の Safari は canvas のメモリに上限があり、すぐ超える）
        const ox = s.ox || 0, oy = s.oy || 0, m = ctx.getTransform();
        const W = s.canvas.width, H = s.canvas.height;
        let x0 = 0, y0 = 0, x1 = W, y1 = H;
        const l = N(2), t = N(3), r = N(4), b = N(5);
        if (r > l && b > t && isFinite(l + t + r + b)) {
          const xs = [], ys = [];
          for (const [X, Y] of [[l, t], [r, t], [l, b], [r, b]]) { xs.push(m.a * X + m.c * Y + m.e + ox); ys.push(m.b * X + m.d * Y + m.f + oy); }
          x0 = Math.max(0, Math.floor(Math.min(...xs)) - 1); y0 = Math.max(0, Math.floor(Math.min(...ys)) - 1);
          x1 = Math.min(W, Math.ceil(Math.max(...xs)) + 1); y1 = Math.min(H, Math.ceil(Math.max(...ys)) + 1);
        }
        const w = Math.max(1, x1 - x0), h = Math.max(1, y1 - y0);
        const cv = this.takeLayer(w, h), lc = cv && cv.getContext("2d");
        if (!lc) {
          // 作れない: 重ねずにそのまま描く（LR は restore になる）
          this.fail("L", new Error("重ね描きの canvas が作れません（" + w + "×" + h + "）"));
          ctx.save();
          s.layers.push({ ctx, failed: true, ox, oy });
          return;
        }
        lc.setTransform(m.a, m.b, m.c, m.d, m.e + ox - x0, m.f + oy - y0);
        s.layers.push({ ctx, alpha: N(1) / 255, paint: f[6] ? this.parsePaint(f[6]) : null, canvas: cv, ox, oy, lx: x0, ly: y0, w, h });
        s.ctx = lc; s.ox = x0; s.oy = y0;
        this.layerCount++;
        return;
      }
      case "LR": {
        const L = s.layers.pop();
        if (!L) { ctx.restore(); return; }
        s.ctx = L.ctx; s.ox = L.ox; s.oy = L.oy;
        if (L.failed) { L.ctx.restore(); return; }
        const pc = L.ctx;
        pc.save();
        pc.setTransform(1, 0, 0, 1, 0, 0);
        pc.globalAlpha = L.alpha;
        if (L.paint && L.paint.xfer !== 3) pc.globalCompositeOperation = DexGfx.blend(L.paint.xfer);
        pc.drawImage(L.canvas, 0, 0, L.w, L.h, L.lx - L.ox, L.ly - L.oy, L.w, L.h);
        pc.restore();
        this.giveLayer(L.canvas);
        return;
      }
      case "C": {
        const op = +f[2];
        if (f[1] === "r") {
          const p = new Path2D();
          if (op === 0) {   // 引く: 大きな四角から抜く
            p.rect(-1e6, -1e6, 2e6, 2e6);
            p.rect(N(3), N(4), N(5) - N(3), N(6) - N(4));
            ctx.clip(p, "evenodd");
          } else { p.rect(N(3), N(4), N(5) - N(3), N(6) - N(4)); ctx.clip(p); }
        } else if (f[1] === "p") {
          const e = this.path(f[3]);
          if (op === 0) { const p = new Path2D(); p.rect(-1e6, -1e6, 2e6, 2e6); p.addPath(e.p); ctx.clip(p, "evenodd"); }
          else ctx.clip(e.p, e.rule);
        }
        return;
      }
      case "k": {
        const c = DexGfx.color(f[1]), mode = f[2] === undefined ? 3 : +f[2];
        ctx.save();
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        if (mode === 0 || mode === 1) ctx.clearRect(0, 0, s.canvas.width, s.canvas.height);
        if (mode !== 0) { ctx.globalCompositeOperation = mode === 1 ? "source-over" : DexGfx.blend(mode); ctx.fillStyle = c.css; ctx.fillRect(0, 0, s.canvas.width, s.canvas.height); }
        ctx.restore();
        return;
      }
      case "pa": {
        const p = this.parsePaint(f[1]);
        ctx.save(); this.applyPaint(ctx, p); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.fillRect(0, 0, s.canvas.width, s.canvas.height); ctx.restore();
        return;
      }
      case "r": {
        const p = this.parsePaint(f[5]), x = N(1), y = N(2), w = N(3) - x, h = N(4) - y;
        let sh = null;
        if (DexGfx.unbounded(p.xfer)) { sh = new Path2D(); sh.rect(x, y, w, h); }
        this.paintShape(ctx, p, () => ctx.fillRect(x, y, w, h), () => ctx.strokeRect(x, y, w, h), sh);
        return;
      }
      case "o": case "c": case "a": case "rr": {
        const pp = new Path2D();
        let spec;
        if (k === "o") { pp.ellipse((N(1) + N(3)) / 2, (N(2) + N(4)) / 2, Math.abs(N(3) - N(1)) / 2, Math.abs(N(4) - N(2)) / 2, 0, 0, Math.PI * 2); spec = f[5]; }
        else if (k === "c") { pp.arc(N(1), N(2), Math.max(0, N(3)), 0, Math.PI * 2); spec = f[4]; }
        else if (k === "rr") { pp.roundRect(N(1), N(2), N(3) - N(1), N(4) - N(2), [{ x: N(5), y: N(6) }]); spec = f[7]; }
        else {
          const cx = (N(1) + N(3)) / 2, cy = (N(2) + N(4)) / 2, rx = Math.abs(N(3) - N(1)) / 2, ry = Math.abs(N(4) - N(2)) / 2;
          const a0 = N(5) * Math.PI / 180, sw = N(6) * Math.PI / 180, center = f[7] === "1";
          if (center) pp.moveTo(cx, cy);
          pp.ellipse(cx, cy, rx, ry, 0, a0, a0 + sw, sw < 0);
          if (center) pp.closePath();
          spec = f[8];
        }
        const p = this.parsePaint(spec);
        this.paintShape(ctx, p, () => ctx.fill(pp), () => ctx.stroke(pp), pp);
        return;
      }
      case "p": {
        const e = this.path(f[1]), p = this.parsePaint(f[2]);
        this.paintShape(ctx, p, () => ctx.fill(e.p, e.rule), () => ctx.stroke(e.p), e);
        return;
      }
      case "l": case "ls": {
        const v = k === "l" ? [N(1), N(2), N(3), N(4)] : f[1].split(" ").filter(x => x).map(Number);
        const p = this.parsePaint(k === "l" ? f[5] : f[2]);
        ctx.save(); this.applyPaint(ctx, p);
        ctx.beginPath();
        for (let i = 0; i + 3 < v.length; i += 4) { ctx.moveTo(v[i], v[i + 1]); ctx.lineTo(v[i + 2], v[i + 3]); }
        ctx.stroke(); ctx.restore();
        return;
      }
      case "pt": case "pts": {
        const v = k === "pt" ? [N(1), N(2)] : f[1].split(" ").filter(x => x).map(Number);
        const p = this.parsePaint(k === "pt" ? f[3] : f[2]);
        const w = p.width > 0 ? p.width : 1;
        ctx.save(); this.applyPaint(ctx, p);
        for (let i = 0; i + 1 < v.length; i += 2) {
          if (p.cap === 1) { ctx.beginPath(); ctx.arc(v[i], v[i + 1], w / 2, 0, Math.PI * 2); ctx.fill(); }
          else ctx.fillRect(v[i] - w / 2, v[i + 1] - w / 2, w, w);
        }
        ctx.restore();
        return;
      }
      case "g": this.drawGlyphs(ctx, f); return;
      case "b": this.drawBitmap(ctx, f); return;
      case "n9": this.drawNinePatch(ctx, f); return;
      // punchHole（SurfaceView の穴。Skia は黒 × alpha を DstOut で塗る = その分だけ透明にする）
      case "ph": {
        const l = N(1), t = N(2), r = N(3), b = N(4), rx = N(5), ry = N(6), a = f.length > 7 ? N(7) : 1;
        ctx.save();
        ctx.globalCompositeOperation = "destination-out";
        ctx.fillStyle = "rgba(0,0,0," + Math.max(0, Math.min(1, a)) + ")";
        ctx.beginPath();
        if ((rx > 0 || ry > 0) && ctx.roundRect) ctx.roundRect(l, t, r - l, b - t, Math.max(rx, ry)); else ctx.rect(l, t, r - l, b - t);
        ctx.fill();
        ctx.restore();
        return;
      }
    }
  }
}
if (typeof module !== "undefined") module.exports = { DexGfx };

// ───────── キーボード（本物モードの IME 役） ─────────
// 右下の ⌨ ボタンはいつも出ていて、押せばアプリが頼んでいなくてもキーボードが出る。
// アプリの文字の欄が「キーボードを出して」と頼む（dexvm.sys.Ime → 描画の命令 K）と、見えない textarea に入って
// iPad のキーボード（日本語の変換も）を出す。打った文字は Android の InputConnection の形（確定・変換中・消す・決定）で VM に送る。
// send(op, text, a, b): 0 確定・1 変換中・2 変換を終える・3 消す（a 前・b 後）・4 決定・5 キー（a キーの番号）・6 キーボードの高さ（a px）
class DexIme {
  constructor(screen, send, log) {
    this.screen = screen; this.send = send; this.log = log || (() => {});
    this.on = false; this.composing = false;
    const ta = this.ta = document.createElement("textarea");
    ta.setAttribute("autocomplete", "off"); ta.setAttribute("autocorrect", "off");
    ta.spellcheck = false;
    // ⌨ の丸いボタンは、この textarea そのもの（iPad は指で直接さわった入力欄にしかキーボードを出さないことがあるため）。
    // 入力中は 2px の見えない大きさにする（16px より小さい字だと iPad が拡大する）
    ta.placeholder = "⌨";
    this.hiddenCss = "position:absolute;left:0;top:0;width:2px;height:2px;opacity:0;border:0;padding:0;margin:0;resize:none;font-size:16px;z-index:2147483000;caret-color:transparent;color:transparent;background:transparent;outline:none;overflow:hidden";
    this.buttonCss = "position:absolute;right:10px;bottom:10px;width:48px;height:48px;opacity:1;border:0;border-radius:24px;padding:10px 0 0;margin:0;resize:none;font-size:22px;line-height:28px;text-align:center;z-index:2147483000;caret-color:transparent;color:transparent;background:rgba(60,60,60,.6);outline:none;overflow:hidden;-webkit-user-select:text;user-select:text";
    // ⌨ のボタンはいつも見せる（アプリが頼まない時も、押せばキーボードが出る）。入力中だけ隠す
    ta.style.cssText = this.buttonCss;
    const st = document.createElement("style");
    st.textContent = "textarea.dexime::placeholder{color:#fff;opacity:1}";
    document.head.appendChild(st);
    ta.className = "dexime";
    const host = screen.parentElement || document.body;
    if (getComputedStyle(host).position === "static") host.style.position = "relative";
    host.appendChild(ta);
    ta.addEventListener("compositionstart", () => { this.composing = true; });
    ta.addEventListener("compositionupdate", e => { this.send(1, e.data || "", 0, 0); });
    ta.addEventListener("compositionend", e => {
      this.composing = false;
      if (e.data) this.send(0, e.data, 0, 0); else this.send(2, "", 0, 0);
      setTimeout(() => { if (!this.composing) ta.value = ""; }, 0);
    });
    ta.addEventListener("keydown", e => {
      if (e.isComposing || e.keyCode === 229 || this.composing) return;
      const k = { Backspace: -1, Delete: -2, Enter: -3, ArrowLeft: 21, ArrowRight: 22, ArrowUp: 19, ArrowDown: 20, Tab: 61, Escape: -4 }[e.key];
      if (k === undefined) return;
      e.preventDefault();
      if (k === -1) this.send(3, "", 1, 0);
      else if (k === -2) this.send(3, "", 0, 1);
      else if (k === -3) this.send(4, "", 0, 0);
      else if (k === -4) this.send(5, "", 4, 0);     // 戻る
      else this.send(5, "", k, 0);
    });
    ta.addEventListener("beforeinput", e => {
      if (e.isComposing || this.composing || /Composition/.test(e.inputType)) return;
      switch (e.inputType) {
        case "insertText": case "insertReplacementText": case "insertFromPaste": case "insertFromDrop": {
          const t = e.data != null ? e.data : (e.dataTransfer ? e.dataTransfer.getData("text/plain") : "");
          if (t) this.send(0, t, 0, 0);
          break;
        }
        case "insertLineBreak": case "insertParagraph": this.send(4, "", 0, 0); break;
        case "deleteContentBackward": case "deleteWordBackward": this.send(3, "", 1, 0); break;
        case "deleteContentForward": this.send(3, "", 0, 1); break;
        default: return;
      }
      e.preventDefault();
    });
    ta.addEventListener("input", () => { if (!this.composing) ta.value = ""; });
    ta.addEventListener("blur", () => { this.log("入力欄から出た"); ta.style.cssText = this.buttonCss; });
    ta.addEventListener("focus", () => {
      this.log(this.on ? "入力欄に入った" : "⌨ でキーボードを出した（アプリは頼んでいない。打った字はキーとして送る）");
      if (!this.on) { ta.inputMode = "text"; ta.setAttribute("autocapitalize", "off"); ta.setAttribute("enterkeyhint", "enter"); }
      ta.style.cssText = this.hiddenCss;
    });
    // キーボードが画面のどれだけをふさいでいるか（iPad は見える高さ visualViewport が縮む）を Android に知らせる（op 6、px）。
    // 本物の Android の IME の窓の高さにあたり、アプリは自分でずらす（adjustPan）か縮む（adjustResize）
    this.scale = 2; this.cover = 0;
    if (window.visualViewport) {
      const report = () => {
        const vv = visualViewport, r = screen.getBoundingClientRect();
        let c = Math.max(0, Math.min(r.height, r.bottom - (vv.offsetTop + vv.height)));
        if (c < 40) c = 0;   // 小さなずれ（予測の帯だけなど）は無視
        const px = Math.round(c * this.scale);
        if (Math.abs(px - this.cover) < 4) return;
        this.log(px > 0 ? "キーボードが画面の下 " + Math.round(c) + "px をふさいでいる（見える高さ " + Math.round(vv.height) + "）" : "キーボードがしまわれた");
        this.cover = px;
        this.send(6, "", px, 0);
      };
      visualViewport.addEventListener("resize", report);
      visualViewport.addEventListener("scroll", report);
      window.addEventListener("resize", report);
    }
    // 画面を押した時（ユーザーの操作の中）なら、iPad でもキーボードを出せる
    screen.addEventListener("pointerup", () => { if (this.on && document.activeElement !== ta) this.focus(); });
  }

  focus() {
    try { this.ta.focus({ preventScroll: true }); } catch (e) { this.ta.focus(); }
  }

  /** アプリから: 出す・しまう（inputType・imeOptions は Android の EditorInfo） */
  show(on, inputType, imeOptions) {
    this.on = on;
    const ta = this.ta;
    if (!on) {
      if (document.activeElement === ta) ta.blur();
      ta.style.cssText = this.buttonCss;
      return;
    }
    // キーボードの種類（EditorInfo.inputType → inputmode・大文字）
    const cls = inputType & 0xf, vari = inputType & 0xff0;
    ta.inputMode = cls === 2 ? ((inputType & 0x2000) ? "decimal" : "numeric") : cls === 3 ? "tel" : (cls === 1 && (vari === 0x20 || vari === 0xd0)) ? "email" : (cls === 1 && vari === 0x10) ? "url" : "text";
    ta.setAttribute("autocapitalize", (inputType & 0x1000) ? "characters" : (inputType & 0x2000) && cls === 1 ? "words" : (inputType & 0x4000) ? "sentences" : "off");
    const act = imeOptions & 0xff;
    ta.setAttribute("enterkeyhint", ({ 2: "go", 3: "search", 4: "send", 5: "next", 6: "done", 7: "previous" })[act] || ((inputType & 0x20000) ? "enter" : "done"));
    ta.value = "";
    this.focus();
    // iPad は操作の外からはキーボードを出さないので、出ていなければボタンを見せる
    setTimeout(() => { if (this.on && document.activeElement !== ta) ta.style.cssText = this.buttonCss; }, 50);
  }
}

// real.js — 本物モードのページ側: Android 17 の framework.jar をそのまま動かす
// 端末のファイルは、フォルダの android17/ の中（端末と同じ並び: android17/system/framework/framework.jar など）。
//   dexvm://app/sys/<端末の場所>   … そのままの中身（非同期の fetch・フォント）
//   dexvm://app/sysx/<端末の場所>  … 先頭に 0x01 を付けた中身（同期 XHR 用。BOM で先頭が消えないように）
//   dexvm://app/sysls/<端末の場所> … フォルダの中身（名前 TAB 大きさ の行）
// 読み込む Java のライブラリの順は android17/bootclasspath.txt（/ で始まれば端末の場所、そうでなければフォルダのファイル）
"use strict";

class DexReal {
  /**
   * vm: DexVMWeb（load の前）、screen: 絵を出す要素、status: 状態の文字を出す関数
   */
  constructor(vm, screen, status) {
    this.vm = vm; this.screen = screen; this.status = status || (() => {});
    this.cache = new Map();     // 先に読んでおいた端末のファイル（同期で頼まれたら渡して消す）
    this.timer = null;
    this.ended = false;
    this.lastOps = "";
    this.redrawQueued = false;
    // 本物の Roboto だけは形も入っている（ほかのフォントは幅の表だけ。字は iPad の字で描く）
    this.fullFonts = new Set(["Roboto-Regular.ttf", "RobotoFlex-Regular.ttf"]);
  }

  /** アプリが自分を終わらせた（System.exit・Process.killProcess）時に VM が出す「終わり方」の行を読む。
   *  形: [dexvm] 終わり方: code=番号 kind=exit|restart|crash restart=パッケージ/クラス か -（RealExit.swift）
   *  開き直す画面は「パッケージ/クラス」の形だけ受ける（次の起動で、sysjar がこのアプリの Activity か確かめる） */
  static parseExit(s) {
    const m = /\[dexvm\] 終わり方: code=(-?\d+) kind=(exit|restart|crash) restart=(\S+)/.exec(s);
    if (!m) return null;
    let comp = m[3] === "-" ? null : m[3];
    if (comp && !/^[A-Za-z0-9_.$]{1,200}\/[A-Za-z0-9_.$]{1,200}$/.test(comp)) comp = null;
    return { code: +m[1], kind: comp || m[2] !== "restart" ? m[2] : "exit", restart: comp };
  }
  /** ログに流れる文字を見て、「終わり方」の行が来たら終わりの扱いをする（wasm の中の数が 1 の時だけ。アプリが同じ字をログに書いても、だまされない） */
  watchExit() {
    if (this.exitWatched) return;
    this.exitWatched = true;
    const vm = this.vm, emit0 = vm.emit.bind(vm);
    vm.emit = s => {
      emit0(s);
      if (!this.exitInfo && typeof s === "string" && s.indexOf("終わり方: ") >= 0) this.exitLine(s);
    };
  }
  /** wasm の中の「終わった」の数（スレッドなし: このページの wasm のメモリ） */
  exitCellNow() {
    const x = this.vm.x, mem = this.vm.mem;
    if (!x || !x.dv_exit_cell || !mem) return 0;
    return new Int32Array(mem.buffer, x.dv_exit_cell() >>> 0, 1)[0];
  }
  exitLine(s) {
    if (this.exitInfo || this.exitCellNow() !== 1) return;
    const info = DexReal.parseExit(s);
    if (!info) return;
    this.exitInfo = info; this.ended = true;
    clearTimeout(this.timer); this.timer = null;
    this.status(info.kind === "crash" ? "アプリが落ちて終わりました（ログを見てください）"
      : info.kind === "restart" ? "アプリが自分を終わらせて、起動し直しを頼みました" : "アプリが自分を終わらせました（終わりの番号 " + info.code + "）");
    this.afterExit();
    if (this.onExit) this.onExit(info); else if (this.onEnd) this.onEnd();
  }
  /** 終わった後の片付け（スレッドありは Worker を全部閉じる） */
  afterExit() {}

  async get(url) {
    const r = await fetch(url);
    if (!r.ok) throw new Error(url + " が読めません（" + r.status + "）");
    return new Uint8Array(await r.arrayBuffer());
  }
  sysUrl(kind, path) { return kind + path.split("/").map(encodeURIComponent).join("/"); }

  /** 同期で端末のファイルを読む（Swift の VM.systemFileLoader から） */
  sysfile(path, list, mode) {
    if (mode === 2) {
      // 一部だけ: 「場所:長さ:端末の場所」→ sysr/場所/長さ/端末の場所（古いアプリは 404 → null。Swift が全部読む方に戻る）
      const m = /^(\d+):(\d+):(.*)$/.exec(path);
      if (!m || this.noRange) return null;
      const x = new XMLHttpRequest();
      x.open("GET", "sysr/" + m[1] + "/" + m[2] + this.sysUrl("", m[3]), false);
      x.overrideMimeType("text/plain; charset=x-user-defined");
      try { x.send(); } catch (e) { return null; }
      if (x.status === 404) this.noRange = true;
      const t = x.responseText || "", n = +m[2];
      if (x.status !== 200 || t.length !== n + 1) return null;
      const b = new Uint8Array(n);
      for (let i = 0; i < n; i++) b[i] = t.charCodeAt(i + 1) & 255;
      return b;
    }
    if (!list && this.cache.has(path)) { const b = this.cache.get(path); this.cache.delete(path); return b; }
    const x = new XMLHttpRequest();
    x.open("GET", this.sysUrl(list ? "sysls" : "sysx", path), false);
    x.overrideMimeType("text/plain; charset=x-user-defined");
    try { x.send(); } catch (e) { return null; }
    if (x.status !== 200) return null;
    const t = x.responseText || "";
    if (list) return new TextEncoder().encode(t);
    const n = Math.max(0, t.length - 1), b = new Uint8Array(n);
    for (let i = 0; i < n; i++) b[i] = t.charCodeAt(i + 1) & 255;
    return b;
  }

  async start(wasmBytes, apkBytes) {
    const vm = this.vm, t0 = performance.now();
    vm.sysfileHook = (p, l, mode) => this.sysfile(p, l, mode);
    vm.presentHook = w => this.present(w);
    await vm.load(wasmBytes, { real: true });
    const x = vm.x;

    // 画面の大きさ: 表示の大きさ（CSS の px）を dp に、iPad の画素の倍率を dpi に（2 倍 = 320）
    const r = this.screen.getBoundingClientRect();
    const dpr = Math.max(1, Math.round(window.devicePixelRatio || 2));
    this.wdp = Math.max(320, Math.floor(r.width)); this.hdp = Math.max(480, Math.floor(r.height)); this.dpr = dpr;
    vm.str("screen\t" + this.wdp + "x" + this.hdp + "@" + (160 * dpr)); x.dv_app_info();
    // 起動し直し: 前の起動でアプリが終わる直前に開くよう頼んだ画面（ページが DexReal.START に入れる）
    if (DexReal.START) { vm.str("start\t" + DexReal.START); x.dv_app_info(); }
    this.watchExit();

    // Java のライブラリ（本物の BOOTCLASSPATH の順）
    const list = new TextDecoder().decode(await this.get(this.sysUrl("sys", "/bootclasspath.txt")))
      .split("\n").map(s => s.trim()).filter(s => s && !s.startsWith("#"));
    let n = 0, dexes = 0;
    for (const item of list) {
      n++;
      this.status("Android 17 の部品を読み込み中 " + n + "/" + list.length + "（" + item.split("/").pop() + "）");
      await new Promise(r => setTimeout(r, 0));
      // 端末の部品は、まず「使う所だけ読む」形で（大きな dex を全部は持たない。古いアプリでは -1 → 前と同じく全部運ぶ）
      if (item.startsWith("/") && x.dv_add_lib_path && !this.noRange) {
        vm.str(item);
        const k = x.dv_add_lib_path();
        vm.flush();
        if (k >= 0) { dexes += k; continue; }
      }
      const bytes = item.startsWith("/") ? await this.get(this.sysUrl("sys", item)) : await this.get("file/" + encodeURIComponent(item));
      dexes += vm.addLib(bytes);
    }
    vm.emit("[dexvm] ライブラリ " + list.length + " 個（dex " + dexes + " 個）" + Math.round(performance.now() - t0) + " ms\n");
    // 大きくて必ず使うファイルは、先に（非同期で）読んでおく
    // （framework-res.apk は、アプリが一部だけ読める /sysr/ を持っていれば先に読まない）
    for (const p of ["/system/framework/framework-res.apk"]) {
      try { const r = await fetch("sysr/0/4" + this.sysUrl("", p)); if (r.ok && (await r.arrayBuffer()).byteLength === 5) continue; } catch (_) {}
      this.noRange = true;
      try { this.cache.set(p, await this.get(this.sysUrl("sys", p))); } catch (e) { vm.emit("[dexvm] " + e + "\n"); }
    }

    vm.put(apkBytes);
    if (!x.dv_real_apk()) { vm.flush(); throw new Error("APK を開けませんでした"); }
    vm.flush();

    this.gfx = new DexGfx({
      windowCanvas: (id, w, h) => this.windowCanvas(id, w, h),
      windowPlace: (id, pl) => this.windowPlace(id, pl),
      windowRemove: (id) => this.windowRemove(id),
      ime: (on, type, opts) => this.imeShow(on, type, opts),
      blob: k => {
        vm.str(k);
        const len = x.dv_gfx_blob();
        if (len < 0) return null;
        const p = x.dv_asset_ptr() >>> 0;
        return vm.u8().slice(p, p + len);
      },
      fontUrl: p => {
        const name = p.split("/").pop();
        return this.fullFonts.has(name) ? this.sysUrl("sys", p) : null;
      },
      onImageReady: () => this.queueRedraw(),
      onPresent: () => {},
      onError: (m) => this.vm.emit("[gfx] 描けない: " + m + "\n"),
    });

    // 動画・音（本物の MediaCodec・AudioTrack → media.js）
    vm.mediaHook = (o, i, p, n, a, b) => this.mediaHost().call(o, i, p, n, a, b);
    this.mediaHost();   // 変換できる動画・音の形を先に調べておく
    this.hookTouch();
    this.imeShow(false, 0, 0);   // ⌨ のボタンを最初から出しておく
    this.status("起動中…");
    await new Promise(r => setTimeout(r, 0));
    this.after(x.dv_real_start());
    vm.flush();
  }

  windowCanvas(id, w, h) {
    // 消した層にまだ描かれたら、画面に出さない canvas に描かせる（1 つを使い回す）
    if (this.goneWins && this.goneWins.has(id)) return this.deadCanvas || (this.deadCanvas = document.createElement("canvas"));
    let cv = this.screen.querySelector("canvas[data-win='" + id + "']");
    if (!cv) {
      cv = document.createElement("canvas");
      cv.dataset.win = id;
      cv.style.position = "absolute";
      this.screen.appendChild(cv);
    }
    if (w > 0 && h > 0) { cv.style.width = (w / this.dpr) + "px"; cv.style.height = (h / this.dpr) + "px"; }
    this.applyPlace(cv, id);
    return cv;
  }
  /** 動画・音の係（media.js）。描く先は Surface の層の canvas */
  mediaHost() {
    if (!this.media) {
      this.media = new DexMediaHost({
        vm: this.vm,
        toast: (m) => this.vm.emit("[dexvm] " + m + "\n"),
        videoCanvas: (id) => this.videoCanvas(id),
        screenInfo: () => ({ el: this.screen, dpr: this.dpr }),
      });
    }
    return this.media;
  }
  /** 動画を描く canvas（層の大きさ。層がまだ知らされていなければ null） */
  videoCanvas(id) {
    const pl = this.places && this.places.get(id);
    if (!pl || !(pl.w > 0) || !(pl.h > 0)) return null;
    const cv = this.windowCanvas(id, pl.dw || pl.w, pl.dh || pl.h);   // 画面の大きさ（setDestinationFrame・setMatrix）
    if (cv.width !== pl.w || cv.height !== pl.h) { cv.width = pl.w; cv.height = pl.h; }
    return cv;
  }
  /** 使われなくなった窓の層を消す（Swift の SurfaceControl.release から） */
  windowRemove(id) {
    (this.goneWins || (this.goneWins = new Set())).add(id);
    if (this.places) this.places.delete(id);
    for (const el of this.screen.querySelectorAll("[data-win='" + id + "']")) {
      if (el.tagName === "CANVAS") { el.width = 1; el.height = 1; }   // Safari は canvas のメモリをすぐ返さないことがある
      el.remove();
    }
    this.removedWins = (this.removedWins || 0) + 1;
  }
  /** 窓（層）の場所・重なり（Swift の SurfaceControl.Transaction の apply から） */
  windowPlace(id, pl) {
    if (this.goneWins && this.goneWins.has(id)) return;
    (this.places || (this.places = new Map())).set(id, pl);
    let el = this.screen.querySelector("[data-win='" + id + "']");
    if (!el && pl.color) {
      el = document.createElement("div");
      el.dataset.win = id;
      el.style.cssText = "position:absolute;left:0;top:0;width:100%;height:100%;";
      this.screen.appendChild(el);
    }
    if (el) this.applyPlace(el, id);
  }
  applyPlace(el, id) {
    const pl = this.places && this.places.get(id);
    if (!pl) { el.style.left = "0px"; el.style.top = "0px"; return; }
    el.style.left = (pl.x / this.dpr) + "px"; el.style.top = (pl.y / this.dpr) + "px";
    el.style.zIndex = String(pl.z);
    el.style.opacity = String(pl.alpha);
    el.style.display = pl.shown ? "" : "none";
    if (pl.color) {
      const v = parseInt(pl.color, 16) >>> 0;
      el.style.background = `rgba(${(v >>> 16) & 255},${(v >>> 8) & 255},${v & 255},${((v >>> 24) & 255) / 255})`;
    }
  }

  /** 窓を描き終えた（Swift の Surface.unlockCanvasAndPost から） */
  present(w) {
    if (w < 0) return;   // スレッドありの版の「待つだけ」（この版では来ない）
    const x = this.vm.x;
    const n = x.dv_gfx_take();
    if (n <= 0) return;
    const p = x.dv_gfx_ptr() >>> 0;
    const ops = new TextDecoder().decode(this.vm.u8().subarray(p, p + n));
    this.lastOps = ops;
    try { this.gfx.run(ops); } catch (e) { this.vm.emit("[gfx] " + e + "\n"); }
  }
  /** 画像やフォントが後から読めた: 最後の絵をもう一度描く */
  queueRedraw() {
    if (this.redrawQueued) return;
    this.redrawQueued = true;
    requestAnimationFrame(() => { this.redrawQueued = false; if (this.lastOps) { try { this.gfx.run(this.lastOps, true); } catch (e) {} } });
  }

  /** 画面のタッチ（指・マウス・ペン）→ 本物の MotionEvent（タッチ画面・指） */
  hookTouch() {
    const el = this.screen, ids = new Map();
    el.style.touchAction = "none";
    el.style.webkitUserSelect = "none"; el.style.userSelect = "none";
    const send = (kind, e) => {
      if (this.ended) return;
      let id = ids.get(e.pointerId);
      if (id === undefined) {
        if (kind !== 0) return;
        id = 0; while ([...ids.values()].includes(id)) id++;
        ids.set(e.pointerId, id);
      }
      if (kind === 1 || kind === 3) ids.delete(e.pointerId);
      const r = el.getBoundingClientRect();
      // 画面を拡大・縮小して見せている時（ブラウザ版デモ）は、その倍率を戻す
      const k = r.width > 0 && el.offsetWidth > 0 ? el.offsetWidth / r.width : 1;
      const px = (e.clientX - r.left) * k * this.dpr, py = (e.clientY - r.top) * k * this.dpr;
      e.preventDefault();
      const res = this.vm.x.dv_real_touch(kind, id, px, py);
      this.vm.flush();
      this.after(res);
    };
    el.addEventListener("pointerdown", e => { try { el.setPointerCapture(e.pointerId); } catch (_) {} send(0, e); });
    el.addEventListener("pointermove", e => { if (ids.has(e.pointerId)) send(2, e); });
    el.addEventListener("pointerup", e => send(1, e));
    el.addEventListener("pointercancel", e => send(3, e));
  }

  /** キーボード（ime.js）を出す・しまう（アプリの EditText が頼んだ時） */
  imeShow(on, type, opts) {
    if (!this.ime) this.ime = new DexIme(this.screen, (op, text, a, b) => this.imeSend(op, text, a, b), m => this.vm.emit("[キーボード] " + m + "\n"));
    this.ime.scale = this.dpr;
    this.ime.show(on, type, opts);
  }
  /** キーボードの文字を VM へ（スレッドなし: すぐ呼ぶ） */
  imeSend(op, text, a, b) {
    if (this.ended || !this.vm.x) return;
    this.vm.str(text);
    const r = this.vm.x.dv_real_ime(op, a, b); this.vm.flush(); this.after(r);
  }

  /** キー（Android のキー番号。戻る = 4）: 押して離す */
  key(code) {
    if (this.ended || !this.vm.x) return;
    for (const a of [0, 1]) { const r = this.vm.x.dv_real_key(a, code); this.vm.flush(); this.after(r); }
  }

  /** Looper の戻り値: 次に回すまでの ms（-1 = 知らせが来るまで、-2 = 終わった） */
  after(r) {
    clearTimeout(this.timer); this.timer = null;
    // -3: アプリが自分を終わらせた（「終わり方」の行は flush でもう届いている。届いていなければ、ふつうの終わりと同じ）
    if (r === -3) { if (!this.exitInfo) { this.ended = true; this.status("アプリが自分を終わらせました"); if (this.onEnd) this.onEnd(); } return; }
    if (r === -2) { this.ended = true; this.status("止まりました（ログを見てください）"); if (this.onEnd) this.onEnd(); return; }
    this.status("動いています");
    if (r >= 0) this.timer = setTimeout(() => this.loop(), r);
  }
  loop() {
    if (this.ended) return;
    const r = this.vm.x.dv_real_loop();
    this.vm.flush();
    this.after(r);
  }
}

if (typeof module !== "undefined") module.exports = DexReal;

// realmt.js — 本物モードの「スレッドあり」版（dexvm-mt.wasm）
// VM は Worker の中で動く（ページは止まらない）。Java のスレッド 1 本ごとに Worker を 1 つ使い、メモリは全員で共有する。
// 使えるのは crossOriginIsolated のページだけ（アプリの中の小さな Web サーバー 127.0.0.1 から出したページ）。
//   ページ（DexRealMT）: 画面・タッチ・Worker を作る係
//   VM の Worker      : ライブラリを読んで ActivityThread.main を動かす（戻らない）
//   スレッドの Worker : wasi_thread_start(tid, arg) を動かす
"use strict";

// ───────── Worker の中身（文字にして Blob の Worker にする） ─────────
function dexvmWorkerMain() {
  let mem = null, x = null, base = "", ring = null, counter = null, pflag = null, mev = null, mst = null, role = "", cache = new Map(), keep = false, noRange = false;
  // スレッドの数の表（ページと共有）: [0] 生きている Java スレッド（主を除く）・[1] 上限で断った数・[2] 止まったスレッドの番号の輪の書いた数・[3] 読んだ数・[8〜71] 輪
  let tinfo = null, tmax = 0, curTid = 0, lastSpawn = 0;
  const dec = new TextDecoder(), enc = new TextEncoder();
  let netBytes = new Uint8Array(0);
  const jitFns = new Map();
  let jitFailed = 0;
  // JIT の Module は Worker ごとに作る（Worker の間で分けられない）。Worker が多いと iPad のメモリが足りなくなるので、
  // 主の Java スレッド（VM の Worker）は JIT_VM_MAX 個まですぐ作る。ほかのスレッドの Worker は、その Worker で JIT_THREAD_CALLS 回呼ばれたものだけ、JIT_THREAD_MAX 個まで作る。
  // 作らない時は -4 を返す（Swift はそのまま解釈する。変えたものは捨てない）
  const JIT_VM_MAX = 400, JIT_THREAD_MAX = 24, JIT_THREAD_CALLS = 300;
  const jitSeen = new Map();
  let jitMods = 0, jitBytes = 0, jitMs = 0, jitSkip = 0, jitLast = 0;
  const MEDIA_WAIT_MS = 15000;   // 動画・音の頼みの返事を待つ最長（監査 7）
  let mediaTimeouts = 0;
  const u8 = () => new Uint8Array(mem.buffer);
  const dv = () => new DataView(mem.buffer);
  const str = (p, n) => dec.decode(u8().slice(p >>> 0, (p >>> 0) + n));
  const post = (m, tr) => self.postMessage(m, tr || []);
  const log = s => post({ t: "log", s });
  const sleepCell = new Int32Array(new SharedArrayBuffer(4));
  const nowNs = () => BigInt(Math.round((performance.timeOrigin + performance.now()) * 1e6));

  function wasi() {
    const ok = 0, EBADF = 8, ENOENT = 44, ESPIPE = 70;
    return {
      args_get: () => ok,
      args_sizes_get: (pc, ps) => { const d = dv(); d.setUint32(pc, 0, true); d.setUint32(ps, 0, true); return ok; },
      environ_get: () => ok,
      environ_sizes_get: (pc, ps) => { const d = dv(); d.setUint32(pc, 0, true); d.setUint32(ps, 0, true); return ok; },
      clock_res_get: (id, p) => { dv().setBigUint64(p, 1000n, true); return ok; },
      // どの Worker でも同じ時計になるように timeOrigin を足す
      clock_time_get: (id, prec, p) => { dv().setBigUint64(p, nowNs(), true); return ok; },
      fd_close: () => ok,
      fd_fdstat_get: (fd, p) => { if (fd > 2) return EBADF; const d = dv(); d.setUint8(p, 2); d.setUint16(p + 2, 0, true); d.setBigUint64(p + 8, 0n, true); d.setBigUint64(p + 16, 0n, true); return ok; },
      fd_prestat_get: () => EBADF,
      fd_prestat_dir_name: () => EBADF,
      sched_yield: () => ok,
      fd_read: (fd, iovs, n, pread) => { dv().setUint32(pread, 0, true); return ok; },
      fd_seek: () => ESPIPE,
      fd_write: (fd, iovs, n, pw) => {
        const d = dv(); let total = 0, s = "";
        for (let k = 0; k < n; k++) {
          const ptr = d.getUint32(iovs + k * 8, true), len = d.getUint32(iovs + k * 8 + 4, true);
          s += str(ptr, len); total += len;
        }
        log(s); d.setUint32(pw, total, true); return ok;
      },
      path_open: () => ENOENT,
      // 時計の待ち（nanosleep）だけ本当に待つ
      poll_oneoff: (inp, outp, n, pn) => {
        const d = dv(); let wait = -1, got = 0;
        for (let i = 0; i < n; i++) {
          const s = inp + i * 48;
          if (d.getUint8(s + 8) !== 0) continue;
          let t = Number(d.getBigUint64(s + 24, true)) / 1e6;
          if (d.getUint16(s + 40, true) & 1) t = t - (performance.timeOrigin + performance.now());
          wait = wait < 0 ? t : Math.min(wait, t);
        }
        if (wait > 0) Atomics.wait(sleepCell, 0, 0, wait);
        for (let i = 0; i < n; i++) {
          const s = inp + i * 48, e = outp + got * 32;
          d.setBigUint64(e, d.getBigUint64(s, true), true); d.setUint16(e + 8, 0, true); d.setUint8(e + 10, d.getUint8(s + 8)); got++;
        }
        d.setUint32(pn, got, true); return ok;
      },
      proc_exit: (code) => { throw new Error("dexvm が終了しました: " + code); },
      random_get: (p, len) => { const b = new Uint8Array(len); crypto.getRandomValues(b); u8().set(b, p); return ok; },
    };
  }

  // 同期 XHR（バイト列で受ける）。sysx は先頭の 0x01 を外す
  // 主のスレッド（VM の Worker）がページを待った回数と時間を共有の表に足す（770 から 2 つずつ: 絵を出す・動画音・ファイルと通信）
  function tm(slot, t0) { if (mst && role === "vm") { Atomics.add(mst, slot, 1); Atomics.add(mst, slot + 1, Math.round((performance.now() - t0) * 1000)); } }
  function xhr(method, url, body, skip1) {
    const r = new XMLHttpRequest();
    r.open(method, base + url, false);
    r.overrideMimeType("text/plain; charset=x-user-defined");
    r.send(body || null);
    const t = r.responseText || "", off = skip1 ? 1 : 0, n = Math.max(0, t.length - off), b = new Uint8Array(n);
    for (let i = 0; i < n; i++) b[i] = t.charCodeAt(i + off) & 255;
    return [r.status, b];
  }
  const sysUrl = (kind, path) => kind + path.split("/").map(encodeURIComponent).join("/");

  function imports() {
    return {
      wasi_snapshot_preview1: wasi(),
      env: { memory: mem },
      wasi: {
        // pthread_create → ページに新しい Worker を頼む（すぐ番号を返す。動き出すのは少しあと）
        // 生きているスレッドが上限（tmax）に届いていたら作らない: -6（EAGAIN）を返すと pthread_create が失敗し、
        // Java には本物の Android と同じ OutOfMemoryError（pthread_create failed）が投げられる。待たせると、作ろうとしたスレッドを join で待つ時に永久に止まるので、待たせない
        "thread-spawn": (arg) => {
          if (tinfo && tmax > 0) {
            const live = Atomics.add(tinfo, 0, 1) + 1;
            if (live > tmax) {
              Atomics.sub(tinfo, 0, 1);
              const n = Atomics.add(tinfo, 1, 1) + 1;
              // ログは 1 回目と、そのあと 50 回ごとだけ（作り続けるアプリでログが埋まらないように）
              if (n === 1 || n % 50 === 0) log("[dexvm] スレッドを作れません: 同時に動かせる Java のスレッドは " + tmax + " 本までです（OutOfMemoryError になります。断ったのは " + n + " 回目）\n");
              return -6;
            }
          }
          const tid = Atomics.add(counter, 0, 1) + 1; lastSpawn = tid; post({ t: "spawn", tid, arg }); return tid;
        },
      },
      dexvm: {
        // ネット: 鍵（GIL）を手放して待つ。返事はこの Worker が持ち、net_len・net_take で写す
        net: (rp, rl, bp, bl) => {
          const req = str(rp, rl), body = bl > 0 ? u8().slice(bp >>> 0, (bp >>> 0) + bl) : null;
          const t0 = performance.now();
          try { const [s, b] = xhr("POST", "net/" + req, body, false); netBytes = b; tm(774, t0); return s || 503; }
          catch (e) { netBytes = enc.encode("通信できません: " + e); return 503; }
        },
        net_len: () => netBytes.length,
        // 今 pthread_create で頼んだスレッドの番号（この Worker が今出した番号。Swift が JThread に覚える）
        spawned_tid: () => lastSpawn,
        // 動けなくなった（Worker を作れなかった・止まった）スレッドの番号を 1 つ取る。無ければ 0（Swift が鍵を持って呼ぶ）
        dead_tid: () => {
          if (!tinfo) return 0;
          const w = Atomics.load(tinfo, 2), r = Atomics.load(tinfo, 3);
          if (r === w) return 0;
          const v = Atomics.load(tinfo, 8 + (r & 63)); Atomics.store(tinfo, 3, r + 1); return v;
        },
        net_take: (p) => { u8().set(netBytes, p >>> 0); netBytes = new Uint8Array(0); },
        measure: () => -1,
        // 動画・音: ページの media.js に頼んで返事を待つ（Swift 側は鍵を放してから呼ぶ）
        media: (op, id, p, n, a, b) => {
          // 12: ページの知らせを待つ（a = 前に見た番号・b = 最長 ms）。番号を返す。Worker の中だけで済む（ページへ頼まない）
          if (op === 12) {
            if (!mev) return -1;
            const seen = a | 0;
            if (seen >= 0 && b > 0 && Atomics.load(mev, 0) === seen) Atomics.wait(mev, 0, seen, b);
            return Atomics.load(mev, 0) & 0x7fffffff;
          }
          // 13: 待っている変換器の係を起こす（Java の側で入れ物が返された・入れられた）
          if (op === 13) { if (mev) { Atomics.add(mev, 0, 1); Atomics.notify(mev, 0); } return 0; }
          // 6: 絵を出す（返事は要らない。ページの答えを待たずに戻る）
          if (op === 6) { post({ t: "media", op, id, a, b, sab: null, n: 0 }); return 0; }
          // 110: WebView の知らせ。溜まっていなければページに頼まない（ページが数を共有メモリの 776 に書く）
          if (op === 110 && mst && Atomics.load(mst, 776) === 0) return 0;
          n = Math.max(0, n | 0); p >>>= 0;
          // ページが共有メモリに書いた変換器の様子で答えられるものは、ページに頼まない
          if (mst && (op === 4 || op === 9 || op === 14)) {
            const k = (id & 255) * 3;
            if (Atomics.load(mst, k) === id) {
              if (op === 9) { Atomics.add(mst, 768, 1); return Atomics.load(mst, k + 2); }
              if (Atomics.load(mst, k + 1) === 0) {   // 出来たものは無い: 待っている数だけ見出しの 20 バイト目に書く
                if (n >= 24) new DataView(mem.buffer).setInt32(p + 20, Atomics.load(mst, k + 2), true);
                Atomics.add(mst, 768, 1);
                return -1;
              }
            }
          }
          // 3: 入れる（失敗はあとで「出来たもの」の誤りとして届くので、返事を待たない。順番は postMessage が守る）
          if (op === 3 && mst) {
            const data = u8().slice(p, p + n);
            post({ t: "media", op, id, a, b, sab: null, n, data }, [data.buffer]);
            Atomics.add(mst, 768, 1);
            return 0;
          }
          const sab = new SharedArrayBuffer(8 + n), flag = new Int32Array(sab, 0, 2), data = new Uint8Array(sab, 8, n);
          if (n > 0 && op !== 4 && op !== 5 && op !== 14 && op !== 110) data.set(u8().subarray(p, p + n));   // 4・5・14 は書いてもらうだけ
          post({ t: "media", op, id, a, b, sab, n });
          const t0 = performance.now();
          // ページの返事を待つ。上限 MEDIA_WAIT_MS（step59 監査 7）: Java の側は鍵（synchronized）を持ったままここへ来ることがあるので、
          // ページが答えないと、同じ鍵を待つ別のスレッドまで止まり続ける。時間切れは「失敗（-1）」として返す（嘘の成功は返さない）。
          // 遅れて来た返事はこの呼び出し専用の共有メモリに書かれるだけで、誰も読まない
          if (Atomics.wait(flag, 0, 0, MEDIA_WAIT_MS) === "timed-out" && Atomics.load(flag, 0) === 0) {
            tm(772, t0);
            mediaTimeouts++;
            if (mediaTimeouts <= 5) log("[動画] ページが " + (MEDIA_WAIT_MS / 1000) + " 秒答えないので、この頼み（" + op + "）は失敗にしました（" + mediaTimeouts + " 回目）\n");
            return -1;
          }
          tm(772, t0);
          if (n > 0) u8().set(data, p);
          return flag[1];
        },
        // 速くする（JIT.swift）: Swift が書いた wasm を Module にして動かす。Worker ごとに、番号ごとに一度だけ作る
        jit: (id, p, n, fp, scr, entry) => {
          let f = jitFns.get(id);
          if (f === undefined) {
            const vmw = role !== "thread";
            if (!vmw) {
              const c = (jitSeen.get(id) | 0) + 1;
              if (c < JIT_THREAD_CALLS) { jitSeen.set(id, c); jitSkip++; return -4; }
            }
            if (jitMods >= (vmw ? JIT_VM_MAX : JIT_THREAD_MAX)) { jitSkip++; return -4; }
            jitSeen.delete(id);
            const t0 = performance.now();
            try {
              const bytes = u8().slice(p >>> 0, (p >>> 0) + n);
              f = new WebAssembly.Instance(new WebAssembly.Module(bytes), { e: { m: mem, h: x.dv_arm_vec } }).exports.f;
              jitMods++; jitBytes += n;
            } catch (e) {
              f = null;
              if (jitFailed++ < 5) log("[dexvm] 速くした版を作れません（" + id + "）: " + e + "\n");
            }
            jitMs += performance.now() - t0;
            jitFns.set(id, f);
            // ページに数を知らせる（ログの「wasm の外」に出す）。多すぎないように 1 秒に 1 回まで
            const now = performance.now();
            if (now - jitLast > 1000 || jitMods <= 1) { jitLast = now; post({ t: "jitstat", mods: jitMods, bytes: jitBytes, ms: Math.round(jitMs), skip: jitSkip }); }
          }
          return f ? f(fp, scr, entry) : -2;
        },
        // 端末のファイル（鍵を持ったまま呼ばれる）
        sysfile: (p, n, list) => {
          const path = str(p, n);
          let b = null;
          if (list === 2) {
            // 一部だけ: 「場所:長さ:端末の場所」→ sysr/場所/長さ/端末の場所（古いアプリは 404 → -1。Swift が全部読む方に戻る）
            const m = /^(\d+):(\d+):(.*)$/.exec(path);
            if (!m || noRange) return -1;
            const t0 = performance.now();
            try { const [s, d] = xhr("GET", "sysr/" + m[1] + "/" + m[2] + sysUrl("", m[3]), null, true); if (s === 200 && d.length === +m[2]) b = d; else if (s === 404) noRange = true; } catch (e) {}
            tm(774, t0);
          }
          else if (!list && cache.has(path)) { b = cache.get(path); cache.delete(path); }
          else {
            const t0 = performance.now();
            try { const [s, d] = xhr("GET", sysUrl(list === 1 ? "sysls" : "sysx", path), null, list !== 1); if (s === 200) b = d; } catch (e) {}
            tm(774, t0);
          }
          if (!b) return -1;
          if (b.length) { const q = x.dv_net_buf(b.length) >>> 0; u8().set(b, q); }
          return b.length;
        },
        // 窓を描き終えた（鍵を持ったまま）: 命令と新しい画像を全部ページへ
        present: (w) => {
          // ページが前の絵を描き終えるまで少し待つ（最大 50ms）。待たないと、ページが描くより速く絵が積もり、画面が更新されなくなる。
          // w < 0: 待つだけ（Swift は鍵を放してから呼ぶ。待つ間もほかの Java のスレッドが動ける）
          if (w < 0) { const t0 = performance.now(); if (pflag) Atomics.wait(pflag, 0, 1, 50); tm(770, t0); return; }
          if (pflag) { const t0 = performance.now(); Atomics.wait(pflag, 0, 1, 50); tm(770, t0); Atomics.store(pflag, 0, 1); }
          const n = x.dv_gfx_take();
          if (n <= 0) { if (pflag) Atomics.store(pflag, 0, 0); return; }
          const p = x.dv_gfx_ptr() >>> 0;
          const ops = str(p, n);
          const blobs = {}, tr = [];
          const kn = x.dv_gfx_blob_keys();
          if (kn > 0) {
            const keys = str(x.dv_asset_ptr(), kn).split("\n").filter(Boolean);
            for (const k of keys) {
              const kb = enc.encode(k), kp = x.dv_in(kb.length) >>> 0; u8().set(kb, kp);
              const len = x.dv_gfx_blob();
              if (len < 0) continue;
              const ap = x.dv_asset_ptr() >>> 0, b = u8().slice(ap, ap + len);
              blobs[k] = b; tr.push(b.buffer);
            }
          }
          post({ t: "present", w, ops, blobs }, tr);
        },
        log: (p, n) => log(str(p, n)),
        // ページからの入力（共有の輪: [0] 書いた数・[1] 読んだ数・そのあと 16 バイトずつ）
        input: (p, max) => {
          if (!ring) return 0;
          const cap = (ring.length - 2) >> 2;
          let rd = Atomics.load(ring, 1), got = 0;
          const wr = Atomics.load(ring, 0), out = new Int32Array(mem.buffer, p >>> 0, max * 4);
          while (rd !== wr && got < max) {
            const s = 2 + (rd % cap) * 4;
            for (let k = 0; k < 4; k++) out[got * 4 + k] = ring[s + k];
            rd++; got++;
          }
          Atomics.store(ring, 1, rd);
          return got;
        },
      },
    };
  }

  // step56b: 止まった時の手がかり（Swift が壊れたものを読みやすい所の直前に書いておく文。wasm のメモリの中）
  function crumbText() {
    try {
      if (!x || !x.dv_crumb) return "";
      const p = x.dv_crumb() >>> 0, b = new Uint8Array(mem.buffer, p, 512);
      let n = 0; while (n < 512 && b[n] !== 0) n++;
      return n ? "[dexvm] 止まる直前にしていたこと: " + new TextDecoder().decode(b.slice(0, n)) + "\n" : "";
    } catch (_) { return ""; }
  }

  // スレッドの Worker: 終わっても閉じずに次のスレッドを待つ（ページが使い回す。同じ wasm の実体で wasi_thread_start をもう一度呼ぶ）
  function runThread(tid, arg) {
    curTid = tid;
    try { x.wasi_thread_start(tid, arg); }
    catch (err) { log("[dexvm] スレッド " + tid + " の Worker が止まりました: " + err + "\n" + (err && err.stack ? err.stack + "\n" : "") + crumbText()); post({ t: "thread-end", tid, dead: true }); self.close(); return; }
    post({ t: "thread-end", tid, reusable: !!keep });
    if (!keep) self.close();
  }

  self.onmessage = async (e) => {
    const m = e.data;
    if (m.t === "run" && x) { runThread(m.tid, m.arg); return; }
    if (m.t === "quit") { self.close(); return; }
    if (m.t !== "init") return;
    mem = m.memory; base = m.base; ring = m.ring; counter = m.counter; pflag = m.pflag || null; mev = m.mev || null; mst = m.mst || null; role = m.role; keep = !!m.reuse;
    tinfo = m.tinfo || null; tmax = m.tmax | 0;
    if (role === "thread") {
      // スレッドの Worker が動き出せなかった時は、ページに知らせる（知らせないと、そのスレッドを join で待つ Java が永久に止まる）
      let inst;
      try { inst = await WebAssembly.instantiate(m.module, imports()); }
      catch (err) { log("[dexvm] スレッド " + m.tid + " の Worker を用意できませんでした: " + err + "\n"); post({ t: "thread-end", tid: m.tid, dead: true, never: true }); self.close(); return; }
      x = inst.exports;
      runThread(m.tid, m.arg); return;
    }
    try {
      const inst = await WebAssembly.instantiate(m.module, imports());
      x = inst.exports;
      // VM の Worker
      const get = async (u) => { const r = await fetch(base + u); if (!r.ok) throw new Error(u + " が読めません（" + r.status + "）"); return new Uint8Array(await r.arrayBuffer()); };
      const put = (b) => { const q = x.dv_in(b.length) >>> 0; u8().set(b, q); };
      const t0 = performance.now();
      x._initialize();
      // 止まったスレッドの知らせの数（wasm の中の 4 バイト）: ページが足すと、Swift が dead_tid で番号を取りに来る
      if (x.dv_dead_cell) post({ t: "deadcell", p: x.dv_dead_cell() >>> 0 });
      // アプリが自分を終わらせたかの数の場所（ページはログの「終わり方」の行を、この数が 1 の時だけ信じる）
      if (x.dv_exit_cell) post({ t: "exitcell", p: x.dv_exit_cell() >>> 0 });
      if (x.dv_lowram) { x.dv_lowram(m.lowram ? 1 : 0); if (m.lowram) log("[dexvm] Go 版（メモリの少ない端末）としてアプリに見せます: Java の上限 128MB・ro.config.low_ram = true\n"); }
      x.dv_real();
      x.dv_real_mt();
      if (m.jit !== true && m.jit !== undefined && x.dv_jit) x.dv_jit(m.jit === false ? 0 : m.jit | 0);
      // .so の速くした版が、wasm に直せない NEON 命令を 1 つだけ解釈に頼めるようにする（step64。頼み先 dv_arm_vec を渡せる時だけ）
      if (x.dv_jit_helper && x.dv_arm_vec) x.dv_jit_helper(1);
      x.dv_create();
      put(enc.encode(m.screen)); x.dv_app_info();
      // 起動し直し: 前の起動でアプリが終わる直前に開くよう頼んだ画面
      if (m.start) { put(enc.encode("start\t" + m.start)); x.dv_app_info(); }
      const list = dec.decode(await get(sysUrl("sys", "/bootclasspath.txt"))).split("\n").map(s => s.trim()).filter(s => s && !s.startsWith("#"));
      let i = 0, dexes = 0;
      for (const item of list) {
        i++;
        post({ t: "status", s: "Android 17 の部品を読み込み中 " + i + "/" + list.length + "（" + item.split("/").pop() + "）" });
        // 端末の部品は、まず「使う所だけ読む」形で（大きな dex を全部は持たない。古いアプリでは -1 → 前と同じく全部運ぶ）
        if (item.startsWith("/") && x.dv_add_lib_path && !noRange) {
          put(enc.encode(item));
          const n = x.dv_add_lib_path();
          if (n >= 0) { dexes += n; continue; }
        }
        const b = item.startsWith("/") ? await get(sysUrl("sys", item)) : await get("file/" + encodeURIComponent(item));
        put(b); dexes += x.dv_add_lib();
      }
      log("[dexvm] ライブラリ " + list.length + " 個（dex " + dexes + " 個）" + Math.round(performance.now() - t0) + " ms\n");
      // framework-res.apk（37MB）: アプリが一部だけ読める（/sysr/）なら先に読まない。古いアプリでは前と同じく先に全部読んでおく
      for (const p of ["/system/framework/framework-res.apk"]) {
        let ok = false;
        try { const [s, d] = xhr("GET", "sysr/0/4" + sysUrl("", p), null, true); ok = s === 200 && d.length === 4; } catch (_) {}
        if (ok) continue;
        noRange = true;
        try { cache.set(p, await get(sysUrl("sys", p))); } catch (err) { log("[dexvm] " + err + "\n"); }
      }
      put(m.apk);
      // この関数は dv_real_run から戻らないので、ここで APK を手放す（持ったままだと Worker の JS に APK 1 つ分が残る）
      m.apk = null;
      if (!x.dv_real_apk()) { post({ t: "end", s: "APK を開けませんでした" }); return; }
      post({ t: "status", s: "動いています（スレッドあり）" });
      x.dv_real_run();
      post({ t: "end", s: "止まりました（ログを見てください）" });
    } catch (err) {
      log("[dexvm] " + (role === "thread" ? "スレッド " + m.tid : "VM") + " の Worker が止まりました: " + err + "\n" + (err && err.stack ? err.stack + "\n" : "") + crumbText());
      if (role !== "thread") post({ t: "end", s: "止まりました（ログを見てください）" });
    }
  };
}

// ───────── ページの係 ─────────
class DexRealMT extends DexReal {
  /** スレッドありで動かせるか（共有メモリが使えるページか） */
  /** 空いたまま取っておく Worker の数の上限 */
  static get IDLE_MAX() { return 2; }
  /** 同時に動かせる Java のスレッドの数（主を除く）。超えると pthread_create が失敗し、Java は OutOfMemoryError（本物の Android も数の上限で同じになる）。
   *  理由: 1 本ごとに wasm の中でスタック 1.5MB とレジスタ約 0.3MB、wasm の外で Worker 1 個（JS の世界と JIT の Module）を使う。
   *  ページ全体で使えるのは大体 1GB という目安で割り振る: wasm 約 400MB（step54 の iPad は 390MB で止められた）、
   *  Worker 32 個 × 1 個 10MB ほど（見積もり。iPad では測れない）= 約 320MB、動画の絵 8 枚 × 1080p 約 8MB = 約 64MB、
   *  通信の受信 16MB まで。残り約 200MB を画面の canvas と Safari 自体に残す。NewPipe は多い時で 21 本なので 32 本で足りる。
   *  ページの ?tmax=数 で変えられる */
  static get TMAX() { try { const m = /[?&]tmax=(\d+)/.exec(location.search); if (m) return +m[1]; } catch (_) {} return 32; }
  /** 動いているスレッドがこの数を超えたら、新しい Worker を作る前に少しだけ（SOFT_WAIT_MS）空きを待つ。
   *  短いスレッドが次々に作られる時に、Worker を作り直さずに使い回せる。待つのは少しだけなので、join で止まり続けることはない */
  /** 入力の輪（1024 個）で、指の動きのために残しておかない空き。これ以下になったら指の動きはまとめる（置く・離す・キー・文字の場所を残す） */
  static get RESERVE() { return 128; }
  /** 輪に入りきらない置く・離す・キー・文字をページで待たせる数の上限（超えたら VM が長く止まっているので捨てて数える） */
  static get OVERFLOW_MAX() { return 4096; }
  static get SOFT() { return 24; }
  static get SOFT_WAIT_MS() { return 300; }
  /** 終わったスレッドの Worker を使い回すか（step46 から使う。空いた Worker は 10 秒で閉じる）。
   * step39m で動画が始まらなくなった時に一度やめたが、原因はほかにもあり得た（動画と NewPipe の試験では使い回しても同じに動く）。
   * ページの ?reuse=0 でやめられる */
  static get REUSE() { try { return !/[?&]reuse=0/.test(location.search); } catch (_) { return true; } }

  /** Worker 1 個あたりの実メモリの目安（測れるブラウザだけ。Safari は教えてくれない） */
  workerMem() {
    if (typeof performance === "undefined" || typeof performance.measureUserAgentSpecificMemory !== "function") return "・Worker 1 個の実メモリはこのブラウザでは測れません";
    if (!this.uaMemBusy) {
      this.uaMemBusy = true;
      performance.measureUserAgentSpecificMemory().then(r => {
        let wk = 0, n = 0;
        for (const b of r.breakdown || []) if ((b.types || []).some(t => /Worker/i.test(t))) { wk += b.bytes; n++; }
        this.uaMem = { total: r.bytes, wk, n };
      }).catch(() => {}).finally(() => { this.uaMemBusy = false; });
    }
    const u = this.uaMem; if (!u) return "";
    const mb = v => Math.round(v / 1048576);
    return "・ブラウザが測った量: 全部 " + mb(u.total) + " MB（Worker " + u.n + " 個で " + mb(u.wk) + " MB・1 個あたり約 " + (u.n ? Math.round(u.wk / u.n / 104857.6) / 10 : 0) + " MB）";
  }

  static available() {
    return typeof SharedArrayBuffer !== "undefined" && self.crossOriginIsolated === true && typeof Atomics !== "undefined";
  }

  async start(wasmBytes, apkBytes) {
    const vm = this.vm;
    this.status("dexvm-mt.wasm を準備中…");
    this.mediaHost();   // 変換できる動画・音の形を先に調べておく
    const module = await WebAssembly.compile(wasmBytes);
    // 共有メモリ（dexvm-mt.wasm が求める形: 最初 16MB・最大 4GB）
    this.memory = new WebAssembly.Memory({ initial: 256, maximum: 65536, shared: true });
    this.module = module;
    this.ring = new Int32Array(new SharedArrayBuffer(4 * (2 + 4 * 1024)));
    this.counter = new Int32Array(new SharedArrayBuffer(4));
    this.pflag = new Int32Array(new SharedArrayBuffer(4));   // 1 = ページが絵を描いている途中
    // 動画・音の知らせの番号（変換器の出来たものが届くと増える。Java の変換器の係はこれを Worker の中で待つ）
    this.mev = new Int32Array(new SharedArrayBuffer(4));
    // 変換器ごとの [番号, 出来た数, 待っている数]（256 個分）と、Worker で済ませた数
    this.mst = new Int32Array(new SharedArrayBuffer(4 * (768 + 16)));
    { const h = this.mediaHost(); h.evCell = this.mev; h.epochClock = true; h.stab = this.mst; if (typeof DexWebViewHost !== 'undefined') DexWebViewHost.shared(h.ui).mst = this.mst; this.pubTimer = setInterval(() => { const t0 = performance.now(); try { h.pubAll(); } catch (_) {} if (typeof DexBusy !== "undefined") DexBusy.add("動画の数を書く", performance.now() - t0); }, 50); }
    this.base = location.href.replace(/[^/]*$/, "");
    this.workerUrl = URL.createObjectURL(new Blob(["(" + dexvmWorkerMain.toString() + ")();"], { type: "text/javascript" }));
    this.blobs = new Map();
    this.threads = 0;
    // スレッドの数の表（Worker と共有）: [0] 生きている Java スレッド・[1] 上限で断った数・[2]・[3] 止まったスレッドの輪の書いた数・読んだ数・[8〜71] 輪
    this.tinfo = new Int32Array(new SharedArrayBuffer(4 * 72));
    this.waitq = []; this.deadN = 0; this.waitedN = 0;

    const r = this.screen.getBoundingClientRect();
    const dpr = Math.max(1, Math.round(window.devicePixelRatio || 2));
    this.wdp = Math.max(320, Math.floor(r.width)); this.hdp = Math.max(480, Math.floor(r.height)); this.dpr = dpr;

    this.gfx = new DexGfx({
      windowCanvas: (id, w, h) => this.windowCanvas(id, w, h),
      windowPlace: (id, pl) => this.windowPlace(id, pl),
      windowRemove: (id) => this.windowRemove(id),
      ime: (on, type, opts) => this.imeShow(on, type, opts),
      blob: k => this.blobs.get(k) || null,
      fontUrl: p => {
        const name = p.split("/").pop();
        return this.fullFonts.has(name) ? this.sysUrl("sys", p) : null;
      },
      onImageReady: () => this.queueRedraw(),
      onPresent: () => {},
      onError: (m) => this.vm.emit("[gfx] 描けない: " + m + "\n"),
    });
    this.hookTouch();
    this.imeShow(false, 0, 0);   // ⌨ のボタンを最初から出しておく
    // ページの中で受け取られなかった Promise の失敗も、黙って消さずにログへ（同じものは 1 回・合わせて 20 種類まで）
    if (typeof window !== "undefined" && typeof window.addEventListener === "function" && !this.rejHooked) {
      this.rejHooked = true; const seen = new Set();
      window.addEventListener("unhandledrejection", e => {
        const r = e && e.reason, m = String(r && r.message || r).slice(0, 200);
        if (seen.has(m) || seen.size >= 20) return;
        seen.add(m); vm.emit("[dexvm] ページの中で受け取られなかった失敗（Promise）: " + m + "\n");
      });
    }
    // メモリの使い方をときどきログに出す（32MB 増えるごとと、20 秒ごと。iOS はページのメモリが多すぎると止めるので、その手がかり）
    this.memLogged = 0; this.memAt = 0;
    // ページの主スレッドの詰まり: 25ms ごとの時計がどれだけ遅れたか
    { let last = performance.now(); this.lagTimer = setInterval(() => { const t = performance.now(), late = t - last - 25; last = t; if (late >= 50) { this.lagN = (this.lagN || 0) + 1; this.lagMs = (this.lagMs || 0) + late; this.lagMax = Math.max(this.lagMax || 0, late); } }, 25); }
    this.memTimer = setInterval(() => {
      const mb = Math.round(this.memory.buffer.byteLength / 1048576), now = Date.now();
      if (this.idle && this.idle.length) {
        this.idle = this.idle.filter(w => { if (now - (w.idleAt || 0) < 10000) return true; try { w.postMessage({ t: "quit" }); w.terminate(); } catch (_) {} if (this.live) this.live.delete(w); return false; });
      }
      if (mb >= this.memLogged + 32 || now - this.memAt >= 20000) {
        this.memLogged = Math.max(this.memLogged, mb); this.memAt = now;
        let pg = "";
        try { const s = this.gfx.imageStats(); pg = "・ページの絵 " + s.n + " 枚 " + s.mb + " MB・色フィルタの写し " + s.fn + " 枚 " + s.fmb + " MB・窓 " + s.wins + " 枚 " + s.wmb + " MB"; } catch (_) {}
        { let bb = 0; for (const b of this.blobs.values()) bb += b.byteLength;
          pg += "・画像の中身（blob）いま持っている " + this.blobs.size + " 個 " + Math.round(bb / 1024) + " KB（これまでに受けた " + (this.blobIn || 0) + " 個 " + Math.round((this.blobInBytes || 0) / 1048576) + " MB。描き終えたら消すので、ふだんは 0 個）"; }
        vm.emit("[dexvm] メモリ " + mb + " MB・スレッド " + this.threads + " 本" + pg + "\n");
        // wasm の外: Worker は 1 本ごとに JS の世界を 1 つ持つ。動画・音はページが持つ
        let md = "";
        try { if (this.media) md = "・" + this.media.stats(); } catch (_) {}
        const idle = this.idle ? this.idle.length : 0;
        // 時間の使い方（前の記録から）: ページが絵を描いた時間・ページの主スレッドが詰まった時間・主の Java スレッドがページを待った時間
        {
          const dt = Math.max(1, (now - (this.useAt || now - 20000)) / 1000); this.useAt = now;
          const ex = (k) => Atomics.exchange(this.mst, k, 0), ms = (us) => Math.round(us / 1000);
          const pn = ex(770), pu = ex(771), mn = ex(772), mu = ex(773), fn = ex(774), fu = ex(775);
          vm.emit("[dexvm] 時間の使い方（前の記録から " + Math.round(dt) + " 秒）: ページが絵を描いた " + (this.drawN || 0) + " 回 " + Math.round(this.drawMs || 0) + " ms（いちばん長い " + Math.round(this.drawMax || 0) + " ms）・ページが 50ms 以上詰まった " + (this.lagN || 0) + " 回（合計 " + Math.round(this.lagMs || 0) + " ms・いちばん長い " + Math.round(this.lagMax || 0) + " ms）" +
            "・主の Java スレッドがページを待った: 絵を出す前 " + pn + " 回 " + ms(pu) + " ms・動画と音 " + mn + " 回 " + ms(mu) + " ms・ファイルと通信 " + fn + " 回 " + ms(fu) + " ms\n");
          if (typeof DexBusy !== "undefined") {
            // step63: ページの主スレッドで、何に時間を使ったか（描く命令は「描く」と命令の名前。詰まった時間とくらべる手がかり）
            const tot = DexBusy.total();
            vm.emit("[dexvm] ページの主スレッドで使った時間（前の記録から " + Math.round(dt) + " 秒・わかっている分の合計 " + Math.round(tot) + " ms・詰まった合計 " + Math.round(this.lagMs || 0) + " ms）: " + (DexBusy.line(12) || "なし") + "\n");
          }
          this.drawN = 0; this.drawMs = 0; this.drawMax = 0; this.lagN = 0; this.lagMs = 0; this.lagMax = 0;
        }
        vm.emit("[dexvm] wasm の外: Worker " + (this.threads + 1 + idle) + " 個（動いている " + (this.threads + 1) + "・空き " + idle + "・これまでに作った数 " + (this.spawned || 0) + "・使い回した数 " + (this.reused || 0) +
          "・空きを待たせた " + this.waitedN + "・いま待っている " + this.waitq.length + "・上限で断った " + Atomics.load(this.tinfo, 1) + "・動けなくなった " + this.deadN + "）" + this.workerMem() + this.jitLine() + md + this.netLine() + this.inputLine() + "\n");
      }
    }, 2000);
    vm.emit("[dexvm] スレッドありの版（dexvm-mt.wasm）で動かします\n");
    vm.emit("[dexvm] スレッドの上限: 同時 " + DexRealMT.TMAX + " 本（超えると Java は OutOfMemoryError）。" + DexRealMT.SOFT + " 本を超えたら、新しい Worker を作る前に " + DexRealMT.SOFT_WAIT_MS + "ms だけ空きを待ちます。" +
      "理由: ページ全体で大体 1GB の目安のうち、Worker に約 320MB（1 個 10MB ほどの見積もり。iPad の Safari では 1 個の量を測れません）を割り当てています\n");
    this.watchExit();
    this.spawn({ role: "vm", screen: "screen\t" + this.wdp + "x" + this.hdp + "@" + (160 * dpr), apk: apkBytes, start: DexReal.START || "" });
  }

  /** 通信の受け取りバッファの量（アプリの中の Swift に聞く。答えは次のログに出す） */
  netLine() {
    if (!this.netBusy && typeof fetch === "function") {
      this.netBusy = true;
      fetch(this.base + "net/stats", { method: "POST" }).then(r => r.ok ? r.text() : "").then(t => { this.netStats = t; }).catch(() => {}).finally(() => { this.netBusy = false; });
    }
    return this.netStats ? "・" + this.netStats : "";
  }

  /** JIT が wasm の外で持つもの: Worker ごとの Module の数（Module は Worker の間で分けられない） */
  jitLine() {
    if (!this.live) return "";
    let mods = 0, kb = 0, ms = 0, skip = 0, ws = 0, max = 0;
    for (const w of this.live) { const j = w.jitStat; if (!j) continue; ws++; mods += j.mods; kb += j.bytes / 1024; ms += j.ms; skip += j.skip; max = Math.max(max, j.mods); }
    if (!ws) return "";
    return "・JIT の Module " + mods + " 個（Worker " + ws + " 個で、いちばん多い Worker は " + max + " 個・元の wasm " + Math.round(kb) + " KB・作るのにかかった " + ms + " ms・見送り " + skip + " 回）";
  }

  spawn(extra) {
    if (extra.role === "thread") {
      // 前のスレッドが終わって空いている Worker があれば、それに次のスレッドを頼む（作り直さない）
      if (this.idle && this.idle.length) {
        const w = this.idle.pop(); this.reused = (this.reused || 0) + 1;
        w.tid = extra.tid;
        w.postMessage({ t: "run", tid: extra.tid, arg: extra.arg });
        return w;
      }
      // 動いているスレッドが多い時は、少しだけ空きを待つ（その間に終わった Worker を使う。来なければ作る）
      if (!extra.waited && this.threads > DexRealMT.SOFT) {
        this.waitq.push({ extra, at: Date.now() }); this.waitedN++;
        setTimeout(() => this.flushWait(), DexRealMT.SOFT_WAIT_MS);
        return null;
      }
    }
    this.spawned = (this.spawned || 0) + 1;
    let w;
    try { w = new Worker(this.workerUrl); }
    catch (e) {
      this.vm.emit("[dexvm] Worker を作れません: " + e + "\n");
      if (extra.role === "thread") this.threadGone(extra.tid, null, "Worker を作れなかった", true);
      return null;
    }
    w.tid = extra.role === "thread" ? extra.tid : 0;
    (this.live = this.live || new Set()).add(w);
    w.onmessage = e => this.onWorker(e.data, w);
    w.onerror = e => {
      this.vm.emit("[dexvm] Worker のエラー: " + (e.message || e) + "\n");
      // スレッドを動かしている途中の Worker が止まった: そのスレッドは動けなくなったと Java に知らせる
      if (w.tid && !w.gone) this.threadGone(w.tid, w, "Worker がエラーで止まった", false);
    };
    // APK の中身は写さずに VM の Worker へ渡す（監査 11。写すとページと Worker に APK が 2 つ分残る。渡した後のページの側は空になる）
    const give = [];
    const a = extra.apk;
    if (a instanceof Uint8Array && a.buffer instanceof ArrayBuffer && a.byteOffset === 0 && a.byteLength === a.buffer.byteLength) give.push(a.buffer);
    w.postMessage(Object.assign({ t: "init", module: this.module, memory: this.memory, base: this.base, ring: this.ring, counter: this.counter, pflag: this.pflag, mev: this.mev, mst: this.mst, tinfo: this.tinfo, tmax: DexRealMT.TMAX, reuse: DexRealMT.REUSE, jit: DexRealMT.JIT === undefined ? false : DexRealMT.JIT, lowram: !!DexRealMT.LOWRAM }, extra), give);
    return w;
  }

  /** VM が終わった・止まった: 時計と Worker を片付ける（ログと画面はそのまま残す。ログはコピーできる）。
   *  最後にもう一度だけメモリの様子を出してから、20 秒ごとの記録も止める */
  /** 「終わった」の数（スレッドあり: 共有メモリ。VM の Worker が場所を知らせてくる） */
  exitCellNow() {
    if (!this.exitCell || !this.memory) return 0;
    return Atomics.load(new Int32Array(this.memory.buffer, this.exitCell, 1), 0);
  }
  /** アプリが自分を終わらせた: 本物のプロセスの終わりと同じく、Worker（スレッド）を全部閉じる（Java はもう止まって待っている） */
  afterExit() { this.stopAll(); }

  stopAll() {
    if (this.stopped) return;
    this.stopped = true;
    for (const k of ["pubTimer", "lagTimer", "inTimer"]) { if (this[k]) { clearInterval(this[k]); clearTimeout(this[k]); this[k] = null; } }
    // Worker（スレッド）は、主が止まったらもう先へ進めない。少し待って（最後の知らせを受け取ってから）閉じる
    setTimeout(() => {
      if (this.memTimer) { clearInterval(this.memTimer); this.memTimer = null; }
      const all = new Set([...(this.live || []), ...(this.idle || [])]);
      for (const w of all) { try { w.terminate(); } catch (_) {} }
      if (this.live) this.live.clear(); this.idle = [];
      this.vm.emit("[dexvm] 止まったので、ページの Worker " + all.size + " 個と時計を片付けました（ログはそのまま残っています）\n");
    }, 3000);
  }

  /** 空きを待たせたスレッドのうち、待つ時間を過ぎたものは新しい Worker で動かす */
  flushWait() {
    const now = Date.now();
    while (this.waitq.length && now - this.waitq[0].at >= DexRealMT.SOFT_WAIT_MS - 10) {
      const q = this.waitq.shift(); q.extra.waited = true; this.spawn(q.extra);
    }
  }

  /** スレッドが動けなくなった（Worker を作れない・途中で止まった）: 数を戻し、Swift に番号を知らせる。
   *  Swift はそのスレッドを終わったことにして、join で待つ Java を起こす */
  threadGone(tid, w, why, never) {
    if (w) { w.gone = true; w.tid = 0; try { w.terminate(); } catch (_) {} if (this.live) this.live.delete(w); }
    this.threads--; Atomics.sub(this.tinfo, 0, 1); this.deadN++;
    const t = this.tinfo, wr = Atomics.load(t, 2);
    Atomics.store(t, 8 + (wr & 63), tid); Atomics.store(t, 2, wr + 1);
    if (this.deadCell) { try { Atomics.add(new Int32Array(this.memory.buffer), this.deadCell >> 2, 1); } catch (_) {} }
    this.vm.emit("[dexvm] Java のスレッド（番号 " + tid + "）が動けなくなりました: " + why + "。そのスレッドを終わったことにして、join で待っている所を起こします" +
      (never ? "" : "（このスレッドが鍵を持ったまま止まっていたら、VM はもう先へ進めません）") + "\n");
  }

  onWorker(m, w) {
    if (typeof DexBusy === "undefined" || m.t === "present") return this.onWorker1(m, w);
    const t0 = performance.now();
    try { return this.onWorker1(m, w); } finally { DexBusy.add(m.t === "media" ? "動画の命令 " + m.op : "Worker から " + m.t, performance.now() - t0); }
  }
  onWorker1(m, w) {
    switch (m.t) {
      case "log": this.vm.emit(m.s); break;
      case "jitstat": if (w) w.jitStat = m; break;
      case "status": this.status(m.s); break;
      case "deadcell": this.deadCell = m.p; break;
      case "exitcell": this.exitCell = m.p; break;
      case "spawn": this.threads++; this.spawn({ role: "thread", tid: m.tid, arg: m.arg }); break;
      case "thread-end": {
        if (w && w.gone) break;   // もう片付けた Worker
        if (m.dead) { this.threadGone(m.tid, w, m.never ? "Worker が動き出せなかった" : "Worker の中で止まった", !!m.never); break; }
        this.threads--; Atomics.sub(this.tinfo, 0, 1);
        if (w) w.tid = 0;
        // 空きを待っているスレッドがあれば、この Worker で動かす
        if (m.reusable && w && this.waitq.length) {
          const q = this.waitq.shift(); this.reused = (this.reused || 0) + 1;
          w.tid = q.extra.tid; w.postMessage({ t: "run", tid: q.extra.tid, arg: q.extra.arg });
          break;
        }
        // 空いた Worker は少しだけ取っておく（多すぎる分は閉じる。Worker は 1 個ごとに JS の世界を持つ）
        this.idle = this.idle || [];
        if (m.reusable && w && this.idle.length < DexRealMT.IDLE_MAX) { w.idleAt = Date.now(); this.idle.push(w); }
        else if (w) { try { w.terminate(); } catch (_) {} if (this.live) this.live.delete(w); }
        break;
      }
      case "media": {
        if (!m.sab) { try { this.mediaHost().callBuf(m.op, m.id, m.data || new Uint8Array(0), m.a, m.b); } catch (e) { this.vm.emit("[動画] " + e + "\n"); } break; }
        const flag = new Int32Array(m.sab, 0, 2), data = new Uint8Array(m.sab, 8, m.n), buf = data.slice();
        let r = -1;
        try { r = this.mediaHost().callBuf(m.op, m.id, buf, m.a, m.b); } catch (e) { this.vm.emit("[動画] " + e + "\n"); }
        data.set(buf); flag[1] = r | 0;
        Atomics.store(flag, 0, 1); Atomics.notify(flag, 0);
        break;
      }
      case "present": {
        // 画像の中身（BI・BP）はこの回の命令を描く間だけ持つ。描き終えたら消す（step55 までは消さずに溜まり続けていた）。
        // 消してよい理由: gfx は中身を受け取るとすぐ写す（BP は canvas へ、BI は Blob へ）。
        // 描き直し（replay）は BI・BP を飛ばすので中身を使わない。Swift は同じ鍵の中身を 1 度しか送らない。
        const keys = Object.keys(m.blobs || {});
        for (const k of keys) { const b = m.blobs[k]; this.blobs.set(k, b); this.blobIn = (this.blobIn || 0) + 1; this.blobInBytes = (this.blobInBytes || 0) + b.byteLength; }
        this.lastOps = m.ops;
        { const t0 = performance.now();
          try { this.gfx.run(m.ops); } catch (e) { this.vm.emit("[gfx] " + e + "\n"); }
          const d = performance.now() - t0; this.drawN = (this.drawN || 0) + 1; this.drawMs = (this.drawMs || 0) + d; this.drawMax = Math.max(this.drawMax || 0, d); }
        // 同じ回の中で同じ鍵を何度読んでもよいように、消すのは描き終えた後
        for (const k of keys) this.blobs.delete(k);
        this.presents = (this.presents || 0) + 1;
        // 画面に出してから次の絵を受ける（VM の Worker は pflag が 0 になるのを待っている）
        if (!this.pflagQueued) {
          this.pflagQueued = true;
          requestAnimationFrame(() => { this.pflagQueued = false; Atomics.store(this.pflag, 0, 0); Atomics.notify(this.pflag, 0); });
        }
        break;
      }
      case "end":
        if (this.exitInfo) break;   // アプリが自分を終わらせた後（もう片付けている）
        this.ended = true; this.status(m.s); this.stopAll(); if (this.onEnd) this.onEnd();
        break;
    }
  }

  /** 入力を輪に入れる（VM の主スレッドが 10ms ごとに見る）
   *  輪は 1024 個。VM が詰まっていっぱいになった時の決め方（黙って捨てない）:
   *  ・指の動き（2）は、空きが少ない（RESERVE 以下）なら同じ指の最後の 1 つにまとめて、空いたら入れる（途中の位置は要らないので、まとめても嘘にならない）。
   *  ・指を置く・離す・キー・文字（それ以外）は順番どおりに必ず届ける。入らない分はページで待たせて、空いたら入れる。
   *  ・待たせる数にも上限（OVERFLOW_MAX）。それを超えたら VM が長く止まっているので、捨てて数を数え、ログに出す。 */
  pushInput(kind, id, x, y) {
    if (typeof DexBusy !== "undefined" && !this.inPush) {
      const t0 = performance.now(); this.inPush = true;
      try { return this.pushInput(kind, id, x, y); } finally { this.inPush = false; DexBusy.add("入力", performance.now() - t0); }
    }
    const st = this.inStat || (this.inStat = { merged: 0, held: 0, dropped: 0 });
    if (!this.pendMove) { this.pendMove = new Map(); this.overflow = []; }
    if (kind === 2) {
      if (this.overflow.length || this.ringFree() <= DexRealMT.RESERVE) {
        if (this.pendMove.has(id)) st.merged++;
        this.pendMove.set(id, [x, y]); this.kickInput(); return;
      }
      this.pendMove.delete(id);
    } else {
      // 置く・離す・取り消しは、その指のまとめた動きより新しい（離す時の位置は自分で持っている）
      if (kind === 0 || kind === 1 || kind === 3) this.pendMove.delete(id);
      if (this.overflow.length || this.ringFree() === 0) {
        if (this.overflow.length >= DexRealMT.OVERFLOW_MAX) { st.dropped++; return; }
        st.held++; this.overflow.push([kind, id, x, y]); this.kickInput(); return;
      }
    }
    this.ringPut(kind, id, x, y);
  }
  ringFree() {
    const ring = this.ring, cap = (ring.length - 2) >> 2;
    return cap - (Atomics.load(ring, 0) - Atomics.load(ring, 1));
  }
  ringPut(kind, id, x, y) {
    const ring = this.ring, cap = (ring.length - 2) >> 2;
    const wr = Atomics.load(ring, 0);
    const s = 2 + (wr % cap) * 4, f = new Float32Array(1), fi = new Int32Array(f.buffer);
    ring[s] = kind; ring[s + 1] = id;
    f[0] = x; ring[s + 2] = fi[0];
    f[0] = y; ring[s + 3] = fi[0];
    Atomics.store(ring, 0, wr + 1);
  }
  /** 待たせた分を、空いた所に入れる（空くまで 10ms ごとに見る） */
  kickInput() {
    if (this.inTimer) return;
    this.inTimer = setTimeout(() => {
      this.inTimer = null;
      if (this.ended) { this.overflow = []; this.pendMove.clear(); return; }
      while (this.overflow.length && this.ringFree() > 0) { const e = this.overflow.shift(); this.ringPut(e[0], e[1], e[2], e[3]); }
      if (!this.overflow.length) {
        for (const [id, p] of this.pendMove) { if (this.ringFree() <= DexRealMT.RESERVE) break; this.ringPut(2, id, p[0], p[1]); this.pendMove.delete(id); }
      }
      if (this.overflow.length || this.pendMove.size) this.kickInput();
    }, 10);
  }
  /** ログ用: 入力の輪の様子 */
  inputLine() {
    const st = this.inStat;
    if (!st || !(st.merged || st.held || st.dropped)) return "";
    return "・入力: 指の動きをまとめた " + st.merged + "・空くまで待たせた " + st.held + "・いま待っている " + ((this.overflow || []).length) + "・多すぎて捨てた " + st.dropped;
  }

  hookTouch() {
    const el = this.screen, ids = new Map();
    el.style.touchAction = "none";
    el.style.webkitUserSelect = "none"; el.style.userSelect = "none";
    const send = (kind, e) => {
      if (this.ended) return;
      let id = ids.get(e.pointerId);
      if (id === undefined) {
        if (kind !== 0) return;
        id = 0; while ([...ids.values()].includes(id)) id++;
        ids.set(e.pointerId, id);
      }
      if (kind === 1 || kind === 3) ids.delete(e.pointerId);
      const r = el.getBoundingClientRect();
      e.preventDefault();
      // 画面を拡大・縮小して見せている時（ブラウザ版デモ）は、その倍率を戻す
      const k = r.width > 0 && el.offsetWidth > 0 ? el.offsetWidth / r.width : 1;
      this.pushInput(kind, id, (e.clientX - r.left) * k * this.dpr, (e.clientY - r.top) * k * this.dpr);
    };
    el.addEventListener("pointerdown", e => { try { el.setPointerCapture(e.pointerId); } catch (_) {} send(0, e); });
    el.addEventListener("pointermove", e => { if (ids.has(e.pointerId)) send(2, e); });
    el.addEventListener("pointerup", e => send(1, e));
    el.addEventListener("pointercancel", e => send(3, e));
  }

  key(code) {
    if (this.ended) return;
    this.pushInput(100, code, 0, 0); this.pushInput(101, code, 0, 0);
  }

  /** キーボードの文字（輪に 1 字ずつ 210、最後に 200+番号（a・b）） */
  imeSend(op, text, a, b) {
    if (this.ended) return;
    // 入りきらない分は pushInput が順番どおりに待たせる（前は黙って全部捨てていた）
    for (let i = 0; i < text.length; i++) this.pushInput(210, text.charCodeAt(i), 0, 0);
    this.pushInput(200 + op, a | 0, b | 0, 0);
  }
}

if (typeof module !== "undefined") module.exports = DexRealMT;

// realws.js — 本物モードの「スレッドなし・Worker」版（dexvm.wasm を Worker の中で動かす。step65）
// スレッドなしの版（real.js）は、端末のファイルをページの主スレッドから同期 XHR で読む。
// ところが Chrome は、ページの主スレッドの同期 XHR をサービスワーカーに通さない（Worker の中の同期 XHR は通す）。
// そのためサービスワーカーがファイルを出すページ（ブラウザ版デモ）では、framework-res.apk などが読めずにアプリが落ちていた。
// ページで同期に読めない時だけ、この版を使う: VM（dexvm.wasm・共有メモリなし）を Worker 1 つの中で動かし、
// 絵の命令と画像だけをページへ送る。タッチ・キー・文字は Worker へ送る。
//   動画・音: ページの係（media.js）に同期で頼めないので、この版では使えない（-1 = 変換器が無い、とアプリに答える）
"use strict";

// ───────── Worker の中身（文字にして Blob の Worker にする。DexVMWeb のクラスの文字も一緒に入れる） ─────────
function dexvmStWorkerMain() {
  let vm = null, x = null, base = "", ended = false, timer = null, noRange = false, mediaSaid = false;
  const cache = new Map(), dec = new TextDecoder(), enc = new TextEncoder();
  const post = (m, tr) => self.postMessage(m, tr || []);
  // アプリが自分を終わらせたかの数（wasm の中の 4 バイト）。ページは「終わり方」の行を、これが 1 の時だけ信じる
  const exitNow = () => { try { return x && x.dv_exit_cell ? new Int32Array(vm.mem.buffer, x.dv_exit_cell() >>> 0, 1)[0] : 0; } catch (_) { return 0; } };
  const log = s => post({ t: "log", s, exit: exitNow() });
  const sysUrl = (kind, path) => kind + path.split("/").map(encodeURIComponent).join("/");
  // 同期 XHR（Worker の中なので、サービスワーカーも通る）。バイト列で受ける。skip1: sysx・sysr の先頭の 0x01 を外す
  function xhr(method, url, body, skip1) {
    const r = new XMLHttpRequest();
    r.open(method, base + url, false);
    r.overrideMimeType("text/plain; charset=x-user-defined");
    r.send(body || null);
    const t = r.responseText || "", off = skip1 ? 1 : 0, n = Math.max(0, t.length - off), b = new Uint8Array(n);
    for (let i = 0; i < n; i++) b[i] = t.charCodeAt(i + off) & 255;
    return [r.status, b];
  }
  async function get(url) {
    const r = await fetch(base + url);
    if (!r.ok) throw new Error(url + " が読めません（" + r.status + "）");
    return new Uint8Array(await r.arrayBuffer());
  }
  // 端末のファイル（real.js の sysfile と同じ形。mode 2 = 一部だけ「場所:長さ:端末の場所」）
  function sysfile(path, list, mode) {
    if (mode === 2) {
      const m = /^(\d+):(\d+):(.*)$/.exec(path);
      if (!m || noRange) return null;
      try { const [s, d] = xhr("GET", "sysr/" + m[1] + "/" + m[2] + sysUrl("", m[3]), null, true); if (s === 200 && d.length === +m[2]) return d; if (s === 404) noRange = true; } catch (_) {}
      return null;
    }
    if (!list && cache.has(path)) { const b = cache.get(path); cache.delete(path); return b; }
    try { const [s, d] = xhr("GET", sysUrl(list ? "sysls" : "sysx", path), null, !list); if (s === 200) return d; } catch (_) {}
    return null;
  }
  // 窓を描き終えた: 命令と新しい画像を全部ページへ（realmt.js と同じ形）
  function present(w) {
    if (w < 0) return;
    const n = x.dv_gfx_take();
    if (n <= 0) return;
    const p = x.dv_gfx_ptr() >>> 0;
    const ops = dec.decode(vm.u8().slice(p, p + n));
    const blobs = {}, tr = [];
    const kn = x.dv_gfx_blob_keys ? x.dv_gfx_blob_keys() : 0;
    if (kn > 0) {
      const ap0 = x.dv_asset_ptr() >>> 0;
      const keys = dec.decode(vm.u8().slice(ap0, ap0 + kn)).split("\n").filter(Boolean);
      for (const k of keys) {
        vm.str(k);
        const len = x.dv_gfx_blob();
        if (len < 0) continue;
        const ap = x.dv_asset_ptr() >>> 0, b = vm.u8().slice(ap, ap + len);
        blobs[k] = b; tr.push(b.buffer);
      }
    }
    post({ t: "present", ops, blobs }, tr);
  }
  // Looper の戻り値: 次に回すまでの ms（-1 = 知らせが来るまで、-2 = 止まった、-3 = アプリが自分を終わらせた）
  function after(r) {
    clearTimeout(timer); timer = null;
    if (r === -3) { ended = true; post({ t: "end", s: "アプリが自分を終わらせました", self: true }); return; }
    if (r === -2) { ended = true; post({ t: "end", s: "止まりました（ログを見てください）" }); return; }
    post({ t: "status", s: "動いています（スレッドなし）" });
    if (r >= 0) timer = setTimeout(loop, r);
  }
  function loop() {
    if (ended) return;
    const r = x.dv_real_loop(); vm.flush(); after(r);
  }

  async function init(m) {
    base = m.base;
    DexVMWeb.JIT = m.jit; DexVMWeb.LOWRAM = !!m.lowram;
    vm = new DexVMWeb();
    vm.onOutput = log;
    vm.sysfileHook = sysfile;
    vm.presentHook = present;
    // 動画・音はページの係に同期で頼めないので、無いと答える（アプリは変換器が無い端末として動く）
    vm.mediaHook = () => {
      if (!mediaSaid) { mediaSaid = true; log("[dexvm] この版（スレッドなし・Worker）では動画・音を使えません。使うにはスレッドありで動かしてください（共有メモリの使えるページ）\n"); }
      return -1;
    };
    // ネット: Blob の Worker からは相対の場所が使えないので、ページの場所を前に付ける
    vm.netHook = (req, body) => {
      try { const [s, b] = xhr("POST", "net/" + req, body || "", false); return [s || 503, b]; }
      catch (e) { return [503, enc.encode("通信できません: " + e)]; }
    };
    const t0 = performance.now();
    await vm.load(m.wasm, { real: true });
    x = vm.x;
    vm.str(m.screen); x.dv_app_info();
    if (m.start) { vm.str("start\t" + m.start); x.dv_app_info(); }
    // Java のライブラリ（本物の BOOTCLASSPATH の順）。real.js と同じ
    const list = dec.decode(await get(sysUrl("sys", "/bootclasspath.txt"))).split("\n").map(s => s.trim()).filter(s => s && !s.startsWith("#"));
    let i = 0, dexes = 0;
    for (const item of list) {
      i++;
      post({ t: "status", s: "Android 17 の部品を読み込み中 " + i + "/" + list.length + "（" + item.split("/").pop() + "）" });
      if (item.startsWith("/") && x.dv_add_lib_path && !noRange) {
        vm.str(item);
        const k = x.dv_add_lib_path();
        vm.flush();
        if (k >= 0) { dexes += k; continue; }
      }
      const bytes = item.startsWith("/") ? await get(sysUrl("sys", item)) : await get("file/" + encodeURIComponent(item));
      dexes += vm.addLib(bytes);
    }
    log("[dexvm] ライブラリ " + list.length + " 個（dex " + dexes + " 個）" + Math.round(performance.now() - t0) + " ms\n");
    // framework-res.apk: 一部だけ読めるか、Swift と同じ道（同期 XHR）で確かめる。読めなければ先に全部読んでおく
    for (const p of ["/system/framework/framework-res.apk"]) {
      let ok = false;
      try { const [s, d] = xhr("GET", "sysr/0/4" + sysUrl("", p), null, true); ok = s === 200 && d.length === 4; } catch (_) {}
      if (ok) continue;
      noRange = true;
      try { cache.set(p, await get(sysUrl("sys", p))); } catch (e) { log("[dexvm] " + e + "\n"); }
    }
    vm.put(m.apk); m.apk = null;
    if (!x.dv_real_apk()) { vm.flush(); ended = true; post({ t: "end", s: "APK を開けませんでした" }); return; }
    vm.flush();
    post({ t: "status", s: "起動中…" });
    after(x.dv_real_start());
    vm.flush();
  }

  self.onmessage = async (e) => {
    const m = e.data;
    if (m.t === "init") {
      try { await init(m); }
      catch (err) { log("[dexvm] VM の Worker が止まりました: " + err + "\n" + (err && err.stack ? err.stack + "\n" : "")); ended = true; post({ t: "end", s: "止まりました（ログを見てください）" }); }
      return;
    }
    if (!x || ended) return;
    try {
      if (m.t === "touch") { const r = x.dv_real_touch(m.k, m.id, m.x, m.y); vm.flush(); after(r); }
      else if (m.t === "key") { for (const a of [0, 1]) { const r = x.dv_real_key(a, m.code); vm.flush(); after(r); if (ended) break; } }
      else if (m.t === "ime") { vm.str(m.text); const r = x.dv_real_ime(m.op, m.a, m.b); vm.flush(); after(r); }
    } catch (err) {
      log("[dexvm] VM の Worker が止まりました: " + err + "\n" + (err && err.stack ? err.stack + "\n" : ""));
      ended = true; post({ t: "end", s: "止まりました（ログを見てください）" });
    }
  };
}

// ───────── ページの係 ─────────
class DexRealWS extends DexReal {
  /** この版が要るか: ページの主スレッドから同期 XHR で端末のファイルの一覧を読めなければ要る（Chrome でサービスワーカーがファイルを出す時） */
  static needed() {
    try {
      const r = new XMLHttpRequest();
      r.open("GET", "sysls/system/framework", false);
      r.send();
      return r.status !== 200;
    } catch (_) { return true; }
  }
  /** 「終わり方」の行を信じてよいか（Worker が wasm の中の数を一緒に送ってくる） */
  exitCellNow() { return this.wexit | 0; }
  afterExit() { const w = this.worker; if (w) setTimeout(() => { try { w.terminate(); } catch (_) {} }, 500); }

  async start(wasmBytes, apkBytes) {
    const vm = this.vm;
    this.watchExit();
    vm.emit("[dexvm] このページでは端末のファイルを主スレッドから同期で読めないので、VM を Worker の中で動かします（スレッドなし。動画・音は使えません）\n");
    const r = this.screen.getBoundingClientRect();
    const dpr = Math.max(1, Math.round(window.devicePixelRatio || 2));
    this.wdp = Math.max(320, Math.floor(r.width)); this.hdp = Math.max(480, Math.floor(r.height)); this.dpr = dpr;
    this.blobs = new Map();
    this.gfx = new DexGfx({
      windowCanvas: (id, w, h) => this.windowCanvas(id, w, h),
      windowPlace: (id, pl) => this.windowPlace(id, pl),
      windowRemove: (id) => this.windowRemove(id),
      ime: (on, type, opts) => this.imeShow(on, type, opts),
      blob: k => this.blobs.get(k) || null,
      fontUrl: p => {
        const name = p.split("/").pop();
        return this.fullFonts.has(name) ? this.sysUrl("sys", p) : null;
      },
      onImageReady: () => this.queueRedraw(),
      onPresent: () => {},
      onError: (m) => this.vm.emit("[gfx] 描けない: " + m + "\n"),
    });
    this.hookTouch();
    this.imeShow(false, 0, 0);   // ⌨ のボタンを最初から出しておく
    this.status("起動の準備中…（スレッドなし・Worker）");
    const src = "\"use strict\";\nvar DexBusy = { add() {} };\n" + DexVMWeb.toString() + "\n(" + dexvmStWorkerMain.toString() + ")();\n";
    this.workerUrl = URL.createObjectURL(new Blob([src], { type: "text/javascript" }));
    this.worker = new Worker(this.workerUrl);
    this.worker.onmessage = e => this.onWorker(e.data);
    this.worker.onerror = e => { this.vm.emit("[dexvm] VM の Worker のエラー: " + (e && e.message) + "\n"); if (!this.ended) { this.ended = true; this.status("止まりました（ログを見てください）"); if (this.onEnd) this.onEnd(); } };
    const base = location.href.replace(/[^/]*$/, "");
    this.worker.postMessage({ t: "init", wasm: wasmBytes, apk: apkBytes, base,
      screen: "screen\t" + this.wdp + "x" + this.hdp + "@" + (160 * dpr), start: DexReal.START || "",
      jit: DexVMWeb.JIT, lowram: !!DexVMWeb.LOWRAM });
  }

  onWorker(m) {
    switch (m.t) {
      case "log": this.wexit = m.exit | 0; this.vm.emit(m.s); break;
      case "status": if (!this.ended) this.status(m.s); break;
      case "present": {
        const keys = Object.keys(m.blobs || {});
        for (const k of keys) this.blobs.set(k, m.blobs[k]);
        this.lastOps = m.ops;
        try { this.gfx.run(m.ops); } catch (e) { this.vm.emit("[gfx] " + e + "\n"); }
        for (const k of keys) this.blobs.delete(k);
        break;
      }
      case "end":
        if (this.exitInfo || this.ended) return;
        this.ended = true; this.status(m.s);
        if (this.onEnd) this.onEnd();
        break;
    }
  }

  /** 画面のタッチ → Worker へ（real.js の hookTouch と同じ数え方） */
  hookTouch() {
    const el = this.screen, ids = new Map();
    el.style.touchAction = "none";
    el.style.webkitUserSelect = "none"; el.style.userSelect = "none";
    const send = (kind, e) => {
      if (this.ended || !this.worker) return;
      let id = ids.get(e.pointerId);
      if (id === undefined) {
        if (kind !== 0) return;
        id = 0; while ([...ids.values()].includes(id)) id++;
        ids.set(e.pointerId, id);
      }
      if (kind === 1 || kind === 3) ids.delete(e.pointerId);
      const r = el.getBoundingClientRect();
      // 画面を拡大・縮小して見せている時（ブラウザ版デモ）は、その倍率を戻す
      const k = r.width > 0 && el.offsetWidth > 0 ? el.offsetWidth / r.width : 1;
      e.preventDefault();
      this.worker.postMessage({ t: "touch", k: kind, id, x: (e.clientX - r.left) * k * this.dpr, y: (e.clientY - r.top) * k * this.dpr });
    };
    el.addEventListener("pointerdown", e => { try { el.setPointerCapture(e.pointerId); } catch (_) {} send(0, e); });
    el.addEventListener("pointermove", e => { if (ids.has(e.pointerId)) send(2, e); });
    el.addEventListener("pointerup", e => send(1, e));
    el.addEventListener("pointercancel", e => send(3, e));
  }
  imeSend(op, text, a, b) { if (!this.ended && this.worker) this.worker.postMessage({ t: "ime", op, text, a, b }); }
  key(code) { if (!this.ended && this.worker) this.worker.postMessage({ t: "key", code }); }
}

if (typeof module !== "undefined") module.exports = { DexRealWS, dexvmStWorkerMain };


(async () => {
  const st = document.getElementById('st'), out = document.getElementById('out');
  const q = new URLSearchParams(location.search);
  if (q.get('go') === '1') { DexVMWeb.LOWRAM = true; if (typeof DexRealMT !== 'undefined') DexRealMT.LOWRAM = true; }
  if (q.get('jit')) { const j = q.get('jit') === '2' ? 2 : q.get('jit') === '1'; DexVMWeb.JIT = j; if (typeof DexRealMT !== 'undefined') DexRealMT.JIT = j; }
  const name = q.get('file') || '', cls = q.get('cls') || '';
  const vm = new DexVMWeb();
  // ログを Swift（アプリ）にも送って残す。ページが iOS に止められても（メモリ不足など）、アプリの「ログをコピー」で取り出せる
  const toApp = (() => {
    const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.dexvm;
    let buf = '', timer = 0;
    const send = o => { if (h) try { h.postMessage(o); } catch (_) {} };
    const flush = () => { if (timer) { clearTimeout(timer); timer = 0; } if (buf) { send({ log: buf }); buf = ''; } };
    return {
      log(s) { if (!h) return; buf += s; if (buf.length > 16384) flush(); else if (!timer) timer = setTimeout(flush, 200); },
      status(s) { flush(); send({ status: s }); },
    };
  })();
  new MutationObserver(() => toApp.status(st.textContent)).observe(st, { childList: true, characterData: true, subtree: true });
  // ログは長くなりすぎないように、古い方を捨てる（30 万字まで）
  // 同じ 1 行が何度も出る（本物の RippleDrawable の「ソフトウェア描画では波紋を省く」など）ときは 3 回まで出して、あとは省く
  const seenLines = new Map();
  // 字だけのトースト（本物ではシステムが描く）は、ログの「[sys] トースト: …」の行を見てページが画面の下に出す
  function showToast(text, long) {
    const box = document.getElementById('toasts'); if (!box) return;
    const d = document.createElement('div'); d.className = 'toast'; d.textContent = text;
    box.appendChild(d);
    while (box.children.length > 3) box.removeChild(box.firstChild);
    setTimeout(() => { d.style.opacity = '0'; setTimeout(() => d.remove(), 450); }, long ? 3500 : 2000);
  }
  vm.onOutput = s => {
    for (const m of s.matchAll(/\[sys\] トースト(（長め）)?: ([^\n]*)/g)) showToast(m[2], !!m[1]);
    s = s.split('\n').map((ln, i, arr) => {
      if (i === arr.length - 1 || ln.length < 20) return ln;
      const c = (seenLines.get(ln) || 0) + 1;
      if (seenLines.size > 5000) seenLines.clear();
      seenLines.set(ln, c);
      if (c <= 3) return ln;
      if (c === 4) return '[dexvm] （同じログが何度も出るので、これからは省きます: ' + ln.slice(0, 60) + '…）';
      return null;
    }).filter(x => x !== null).join('\n');
    if (!s) return;
    toApp.log(s);
    let t = out.textContent + s;
    if (t.length > 300000) t = '…（前のログは省きました）\n' + t.slice(t.length - 250000);
    out.textContent = t; document.getElementById('side').scrollTop = 1e9;
  };
  window.onerror = (m) => { if (String(m).includes('ResizeObserver')) return true; st.textContent = 'エラー: ' + m; };
  try {
    const get = async u => { const r = await fetch(u); if (!r.ok) throw new Error(u + " が読めません（" + r.status + "）"); return new Uint8Array(await r.arrayBuffer()); };
    const t0 = performance.now();
    if (q.get('real') !== '1') await vm.load(await get('dexvm.wasm'));
    if (q.get('trace') && vm.x && vm.x.dv_trace) vm.x.dv_trace(1);
    const data = await get('file/' + encodeURIComponent(name));
    // Android 17 の Java ライブラリ（libcore）と、DexVM の自前 Android 部品（フォルダにあれば読む）
    const loadLibs = async () => {
    const tl = performance.now();
    let libs = 0;
    for (const lib of ['core-oj.jar', 'core-libart.jar', 'dexvm-framework.jar']) {
      const r = await fetch('file/' + lib);
      if (r.ok) { libs += vm.addLib(new Uint8Array(await r.arrayBuffer())); }
      else vm.emit('[dexvm] ' + lib + ' がフォルダにありません（使えない機能があります）\n');
    }
    vm.emit('[dexvm] ライブラリ ' + libs + ' 個の dex を読み込み（' + Math.round(performance.now() - tl) + ' ms）\n');
    };

    // 本物モード: Android 17 の framework.jar をそのまま動かす（フォルダの android17/ を使う）
    if (q.get('real') === '1' && name.toLowerCase().endsWith('.apk')) {
      const phone = document.getElementById('phone');
      phone.style.display = 'flex';
      document.getElementById('bar').style.display = 'none';
      const scr = document.getElementById('screen');
      scr.style.overflow = 'hidden';
      // スレッドあり（dexvm-mt.wasm）: 共有メモリが使えるページ（アプリの中の Web サーバー）で、フォルダに dexvm-mt.wasm があるとき
      let wasm = null, mt = false;
      if (q.get('mt') === '1') {
        if (!DexRealMT.available()) vm.emit('[dexvm] このページでは共有メモリが使えないので、スレッドなしで動かします（crossOriginIsolated = ' + self.crossOriginIsolated + '）\n');
        else {
          const r = await fetch('dexvm-mt.wasm');
          if (r.ok) { wasm = new Uint8Array(await r.arrayBuffer()); mt = true; }
          else vm.emit('[dexvm] フォルダに dexvm-mt.wasm が無いので、スレッドなしで動かします\n');
        }
      }
      // 起動し直しの続き: 前のページでアプリが自分を終わらせて、画面を開くよう頼んでいた（sessionStorage は、このタブの中だけで残る）
      const ss = (() => { try { return window.sessionStorage; } catch (_) { return null; } })();
      if (ss) {
        try {
          const prev = ss.getItem('dexvm:prevlog'), start = ss.getItem('dexvm:start');
          ss.removeItem('dexvm:prevlog'); ss.removeItem('dexvm:start');
          if (prev) { out.textContent = prev + '\n──── ここから起動し直した後のログ ────\n' + out.textContent; }
          if (start) { DexReal.START = start; vm.emit('[dexvm] 起動し直しです: アプリが頼んだ画面（' + start + '）を開きます\n'); }
        } catch (_) {}
      }
      // スレッドなし: ページの主スレッドから同期で端末のファイルを読めない時（Chrome でサービスワーカーがファイルを出すページ）は、VM を Worker の中で動かす
      const ws = !mt && typeof DexRealWS !== 'undefined' && DexRealWS.needed();
      const real = mt ? new DexRealMT(vm, scr, s => { st.textContent = s; }) : ws ? new DexRealWS(vm, scr, s => { st.textContent = s; }) : new DexReal(vm, scr, s => { st.textContent = s; });
      window.dexReal = real;
      const showEnded = text => { document.getElementById('endedText').textContent = text; document.getElementById('ended').style.display = 'flex'; };
      real.onEnd = () => showEnded('アプリが終わりました');
      // アプリが自分を終わらせた（System.exit・killProcess）。直前に自分の画面を開くよう頼んでいたら（本物ではシステムが新しいプロセスで開く）、
      // ページを読み込み直して起動し直す。繰り返しを防ぐため、1 分の間に 3 回まで。落ちて終わった時は起動し直さない（本物と同じ）
      real.onExit = info => {
        if (info.kind === 'restart' && ss) {
          let list = [];
          try { list = JSON.parse(ss.getItem('dexvm:restarts') || '[]').filter(t => typeof t === 'number'); } catch (_) {}
          const now = Date.now(); list = list.filter(t => now - t >= 0 && now - t < 60000);
          if (list.length < 3) {
            list.push(now);
            try {
              ss.setItem('dexvm:restarts', JSON.stringify(list));
              ss.setItem('dexvm:start', info.restart || '');
              vm.emit('[dexvm] 1 秒後にページを読み込み直して、アプリを起動し直します（1 分の間の ' + list.length + ' 回目）\n');
              ss.setItem('dexvm:prevlog', out.textContent.slice(-150000));
              // アプリへのログの送りが済むのを待ってから（送りは 0.2 秒ごと）
              setTimeout(() => location.reload(), 1000);
              return;
            } catch (e) { vm.emit('[dexvm] 起動し直しの準備ができませんでした（' + e + '）\n'); }
          } else {
            vm.emit('[dexvm] 1 分の間に 3 回、アプリが起動し直しを頼んだので、続けては起動し直しません（同じことの繰り返しを止めます）\n');
            showEnded('アプリが何度も起動し直しを頼んだので、止めました'); return;
          }
        } else if (info.kind === 'restart') {
          vm.emit('[dexvm] このページでは起動し直しの印を残せないので、自動では起動し直しません\n');
        }
        showEnded(info.kind === 'crash' ? 'アプリが落ちて終わりました（ログを見てください）' : 'アプリが終わりました');
      };
      document.getElementById('back').onclick = () => real.key(4);
      if (!wasm) wasm = await get('dexvm.wasm');
      await real.start(wasm, data);
      return;
    }
    st.textContent = 'dexvm.wasm の準備 ' + Math.round(performance.now() - t0) + ' ms。' + name + ' を実行中…';
    await new Promise(r => setTimeout(r, 30));   // 画面に出してから動かす
    if (name.toLowerCase().endsWith('.apk')) {
      vm.put(data);
      const ok = vm.x.dv_load_apk(); vm.flush();
      if (ok !== 1) { st.textContent = 'APK を開けませんでした'; return; }
      await loadLibs();
      document.getElementById('phone').style.display = 'flex';
      const ui = new DroidUI(vm, document.getElementById('screen'), document.getElementById('title'), document.getElementById('toasts'));
      window.droid = ui;
      // 保存した文字（SharedPreferences）は「APK の名前.save.txt」としてフォルダに置く（アプリが書く）
      const saveName = name + '.save.txt';
      const sr = await fetch('file/' + encodeURIComponent(saveName));
      if (sr.ok) ui.loadSaved(await sr.text());
      ui.onSave = text => {
        const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.dexvm;
        if (h) h.postMessage({ save: saveName, data: text });
        else { try { localStorage.setItem('dexvm:' + saveName, text); } catch (e) {} }
      };
      if (!sr.ok) { try { const t = localStorage.getItem('dexvm:' + saveName); if (t) ui.loadSaved(t); } catch (e) {} }
      ui.onFinish = () => { document.getElementById('ended').style.display = 'flex'; };
      document.getElementById('back').onclick = () => ui.back();
      ui.start();
      st.textContent = name + ' を動かしています（左の画面をさわってください）';
    } else {
      if (vm.addLib(data) > 0) { await loadLibs(); vm.runMain(cls); }
      st.textContent = '終わりました（' + name + '）';
    }
  } catch (e) {
    st.textContent = 'エラー: ' + e;
    if (vm.x) vm.flush();
  }
})();
</script></body></html>

"""#
}
