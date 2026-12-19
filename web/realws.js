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
