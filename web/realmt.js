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
