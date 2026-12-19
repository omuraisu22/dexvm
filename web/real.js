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
