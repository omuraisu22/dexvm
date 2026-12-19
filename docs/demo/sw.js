// DexVM ブラウザ版デモの Service Worker。
// iPad アプリ（DexVMView.swift の DexVMFiles）が出しているものを、ブラウザの中で代わりに出す:
//   run.html             … DexVM のページ（app/DexVMPage.swift と同じ中身）
//   file/<名前>          … 選んだフォルダのファイル（無ければ demo/files/ の同梱ファイル）
//   sys/・sysx/・sysls/・sysr/ … android17/ の中（本物モード用）。自分で選んだ物（IndexedDB）があればそれ、
//                          無ければデモに付いている demo/android17/（AOSP だけから作った物。一覧は android17/index.txt）
//   net/fs               … アプリのデータの読み書き（ブラウザの IndexedDB に置く）
//   net/export           … アプリが共有ストレージに保存したファイル（デモの画面から取り出せる）
//   net/<ほか>           … インターネット。ブラウザからは生の TCP・TLS が使えないので、DexVM のページ（run.html）に回し、
//                          ページが「中継」（tools/demo-relay の dexvm_relay.py。WebSocket）に頼む。
//                          中継が無ければ、ページが HTTP・HTTPS をブラウザの fetch で取りに行く（netfetch.js。CORS を許すサイトだけ）
// どの返事にも COOP・COEP を付けて、共有メモリ（スレッドありの dexvm-mt.wasm）を使えるようにする。
"use strict";

const DB = "dexvm-demo", VER = 1;
const ISO = { "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp", "Cross-Origin-Resource-Policy": "same-origin" };

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", e => e.waitUntil(self.clients.claim()));

function openDB() {
  return new Promise((ok, ng) => {
    const r = indexedDB.open(DB, VER);
    r.onupgradeneeded = () => { const d = r.result; for (const s of ["files", "sys", "appfs", "exports"]) if (!d.objectStoreNames.contains(s)) d.createObjectStore(s); };
    r.onsuccess = () => ok(r.result); r.onerror = () => ng(r.error);
  });
}
let dbp = null;
const db = () => (dbp = dbp || openDB());
async function idb(store, mode, fn) {
  const d = await db();
  return new Promise((ok, ng) => {
    const t = d.transaction(store, mode), s = t.objectStore(store);
    let out; const r = fn(s); if (r) r.onsuccess = () => { out = r.result; };
    t.oncomplete = () => ok(out); t.onerror = () => ng(t.error); t.onabort = () => ng(t.error);
  });
}
const get = (store, k) => idb(store, "readonly", s => s.get(k));
const put = (store, k, v) => idb(store, "readwrite", s => s.put(v, k));
const del = (store, k) => idb(store, "readwrite", s => s.delete(k));
const keys = store => idb(store, "readonly", s => s.getAllKeys());

function reply(body, status = 200, type = "application/octet-stream", extra = {}) {
  return new Response(body, { status, headers: { "Content-Type": type, ...ISO, ...extra } });
}
const prefixed = async blob => new Blob([new Uint8Array([1]), blob]);   // sysx・sysr: 先頭に 0x01（アプリと同じ）

// 静的なファイル（同じサイトの物）にも COOP・COEP を付けて返す
// DexVM のページ（run.html）は、外のサイトへつながないように CSP も付ける（iPad アプリの DexVMGuard と同じ考え）
const CSP = "default-src 'self' blob: data:; script-src 'self' 'unsafe-inline' 'unsafe-eval' 'wasm-unsafe-eval' blob:; " +
  "style-src 'self' 'unsafe-inline'; img-src 'self' blob: data:; media-src 'self' blob: data:; font-src 'self' blob: data:; " +
  "connect-src 'self' blob: data:; worker-src 'self' blob:; frame-src 'none'; object-src 'none'; base-uri 'self'; form-action 'none'";
async function passthrough(req, page) {
  const r = await fetch(req);
  const h = new Headers(r.headers); for (const [k, v] of Object.entries(ISO)) h.set(k, v);
  // 中継があればそこにだけ、無ければ https のサイト（アプリの HTTP をブラウザの fetch で取りに行く。netfetch.js）につなげるようにする
  if (page) { const ro = relayOrigin(new URL(req.url)); h.set("Content-Security-Policy", CSP.replace("connect-src 'self'", "connect-src 'self' " + (ro || "https:"))); }
  return new Response(r.body, { status: r.status, statusText: r.statusText, headers: h });
}

function devPath(rest) {
  const parts = rest.split("/").filter(p => p.length).map(decodeURIComponent);
  if (parts.some(p => p === "." || p === "..")) return null;
  return parts.join("/");
}

// 自分で選んだ android17 があるか（無ければ付いている物を使う）
const useOwn = async () => !!(await get("sys", "bootclasspath.txt"));
let bundleIndex = null;   // 付いている android17 の「場所 → 大きさ」
let cacheName = "";       // 端末に残す所（Cache Storage）。名前は index.txt の中身の SHA-256 で、版が変わると別の所になる
const CACHE_PRE = "dexvm-a17-";
async function bundleList(base) {
  if (bundleIndex) return bundleIndex;
  const iu = new URL("android17/index.txt", base);
  let text = null;
  try {
    const r = await fetch(iu, { cache: "no-cache" });   // 新しい版が出ていないか、毎回確かめる（同じなら 304 で小さい）
    if (r.ok) text = await r.text();
  } catch (_) {}
  if (text === null) {   // ネットが無い: 前に残した一覧を使う
    for (const n of await caches.keys()) {
      if (!n.startsWith(CACHE_PRE)) continue;
      const r = await (await caches.open(n)).match(iu);
      if (r) { text = await r.text(); cacheName = n; break; }
    }
    if (text === null) throw new Error("android17/index.txt が読めません");
  } else {
    const h = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
    cacheName = CACHE_PRE + Array.from(h.slice(0, 8), x => x.toString(16).padStart(2, "0")).join("");
    const c = await caches.open(cacheName);
    await c.put(iu, new Response(text, { headers: { "Content-Type": "text/plain" } }));
    // 前の版の残りは消す
    for (const n of await caches.keys()) if (n.startsWith(CACHE_PRE) && n !== cacheName) await caches.delete(n);
  }
  const m = new Map();
  for (const line of text.split("\n")) { const t = line.split("\t"); if (t.length === 2) m.set(t[0], +t[1]); }
  bundleIndex = m;
  return m;
}
const bundleURL = (base, p) => new URL("android17/" + p.split("/").map(encodeURIComponent).join("/"), base);

// 端末に残した物（Blob はディスクの上のまま。切り出しは安い）
const kept = new Map();
async function keptBlob(base, p) {
  if (kept.has(p)) return kept.get(p);
  if (!cacheName) return null;
  const r = await (await caches.open(cacheName)).match(bundleURL(base, p));
  if (!r) return null;
  const b = await r.blob();
  if (b.size !== bundleIndex.get(p)) return null;
  kept.set(p, b);
  return b;
}
// ファイル全体を残していない時は、読んだ所（Range）を、その場所と長さを鍵にして残す（同じアプリは毎回同じ所を読むので、次からはネットを使わない。
// ファイル全体を落とすより、最初に落とす量が少ない）
const rangeKey = (base, p, off, len) => new URL(bundleURL(base, p).href + "?dexvm-range=" + off + "-" + len);
function keepPut(key, blob, waitUntil) {
  if (!cacheName) return;
  const put = caches.open(cacheName).then(c => c.put(key, new Response(blob, { headers: { "Content-Type": "application/octet-stream", "Content-Length": String(blob.size) } }))).catch(() => {});
  if (waitUntil) waitUntil(put);
}
async function bundleWhole(base, p, waitUntil) {
  const k = await keptBlob(base, p);
  if (k) return k;
  const r = await fetch(bundleURL(base, p));
  if (!r.ok) return null;
  const b = await r.blob();
  if (cacheName && b.size === bundleIndex.get(p)) { kept.set(p, b); keepPut(bundleURL(base, p), b, waitUntil); }
  return b;
}
async function bundleSlice(base, p, off, len, waitUntil) {
  const k = await keptBlob(base, p);
  if (k) return k.slice(off, off + len);
  const key = rangeKey(base, p, off, len);
  if (cacheName) {
    const c = await (await caches.open(cacheName)).match(key);
    if (c) { const b = await c.blob(); if (b.size === len) return b; }
  }
  const r = await fetch(bundleURL(base, p), { headers: { Range: "bytes=" + off + "-" + (off + len - 1) } });
  if (r.status === 206) { const b = await r.blob(); if (b.size === len) keepPut(key, b, waitUntil); return b; }
  if (!r.ok) return null;
  // Range が使えないサーバー: 丸ごと来たので、ファイル全体を残す
  const b = await r.blob();
  if (cacheName && b.size === bundleIndex.get(p)) { kept.set(p, b); keepPut(bundleURL(base, p), b, waitUntil); }
  return b.slice(off, off + len);
}

async function serveSys(kind, rest, base, waitUntil) {
  const p = devPath(rest);
  if (p === null) return reply("", 404, "text/plain");
  const own = await useOwn();
  if (kind === "sysls") {
    const pre = p ? p + "/" : "", lines = [], seen = new Set();
    if (own) {
      for (const k of await keys("sys")) {
        if (!k.startsWith(pre)) continue;
        const n = k.slice(pre.length);
        if (!n || n.includes("/") || seen.has(n)) continue;
        const f = await get("sys", k); seen.add(n); lines.push(n + "\t" + f.size);
      }
    } else {
      for (const [k, size] of await bundleList(base)) {
        if (!k.startsWith(pre)) continue;
        const n = k.slice(pre.length);
        if (!n || n.includes("/") || seen.has(n)) continue;
        seen.add(n); lines.push(n + "\t" + size);
      }
    }
    lines.sort();
    return reply(lines.join("\n"), 200, "text/plain; charset=utf-8");
  }
  let f = null;
  if (own) f = await get("sys", p);
  else if ((await bundleList(base)).has(p)) f = await bundleWhole(base, p, waitUntil);
  if (!f) return reply("", 404, "text/plain");
  if (kind === "sysx") return reply(await prefixed(f));
  return reply(f, 200, /\.(ttf|otf)$/i.test(p) ? "font/ttf" : "application/octet-stream");
}

async function serveRange(rest, base, waitUntil) {
  const m = rest.match(/^(\d+)\/(\d+)\/(.*)$/);
  if (!m) return reply("", 400, "text/plain");
  const off = +m[1], len = +m[2];
  if (len > 64 << 20) return reply("", 400, "text/plain");
  const p = devPath(m[3]);
  if (p === null) return reply("", 404, "text/plain");
  if (await useOwn()) {
    const f = await get("sys", p);
    if (!f) return reply("", 404, "text/plain");
    if (off + len > f.size) return reply("", 416, "text/plain");
    return reply(await prefixed(f.slice(off, off + len)));
  }
  const size = (await bundleList(base)).get(p);
  if (size === undefined) return reply("", 404, "text/plain");
  if (off + len > size) return reply("", 416, "text/plain");
  if (len === 0) return reply(new Uint8Array([1]));
  const b = await bundleSlice(base, p, off, len, waitUntil);
  if (!b || b.size !== len) return reply("", 502, "text/plain");
  return reply(await prefixed(b));
}

async function serveFile(base, name, req, waitUntil) {
  name = decodeURIComponent(name);
  if (!name || name.includes("/") || name === "." || name === "..") return reply("", 404, "text/plain");
  const f = await get("files", name);
  if (f) return reply(f);
  // 自前部品モードの core-oj.jar・core-libart.jar は、android17/ の中の物を使う（選んだ物か、付いている物）
  const inArt = { "core-oj.jar": 1, "core-libart.jar": 1, "okhttp.jar": 1, "bouncycastle.jar": 1, "apache-xml.jar": 1 };
  if (inArt[name]) {
    const k = "apex/com.android.art/javalib/" + name;
    if (await useOwn()) { const g = await get("sys", k); if (g) return reply(g); }
    else if ((await bundleList(base)).has(k)) { const b = await bundleWhole(base, k, waitUntil); if (b) return reply(b); }
  }
  // 選んだフォルダに無ければ、デモに付いている物（dexvm-sys.jar・dexvm-framework.jar・試しのアプリ）
  const r = await fetch(new URL("files/" + encodeURIComponent(name), base));
  if (r.ok) return reply(await r.blob());
  return reply("", 404, "text/plain");
}

// ---- アプリのデータ（net/fs）: root（app / shared）ごとに「場所 → {d: true} か {data, ms}」 ----
const fsKey = (root, p) => root + "\t" + p;
function unhex(s) {
  if (s == null || s.length % 2) return null;
  const b = new Uint8Array(s.length / 2);
  for (let i = 0; i < b.length; i++) { const v = parseInt(s.substr(i * 2, 2), 16); if (Number.isNaN(v)) return null; b[i] = v; }
  return new TextDecoder().decode(b);
}
function cleanRel(rel) {
  const parts = rel.split("/").filter(x => x.length);
  if (parts.some(x => x === "." || x === "..")) return null;
  return parts.join("/");
}
async function ensureDirs(root, rel) {
  const parts = rel.split("/"); parts.pop();
  for (let i = 1; i <= parts.length; i++) {
    const k = fsKey(root, parts.slice(0, i).join("/"));
    const e = await get("appfs", k);
    if (e && !e.d) return false;
    if (!e) await put("appfs", k, { d: true });
  }
  return true;
}
async function fsOp(q, body) {
  const roots = ["app", "shared"];
  const root = q.get("root"), raw = unhex(q.get("p"));
  if (!roots.includes(root) || raw === null) return [400, ""];
  const rel = cleanRel(raw);
  if (rel === null) return [400, ""];
  const k = fsKey(root, rel), e = rel ? await get("appfs", k) : { d: true };
  const now = Date.now();
  switch (q.get("op")) {
    case "ls": {
      if (!e || !e.d) return [200, ""];
      const pre = rel ? k + "/" : root + "\t", out = [];
      for (const kk of await keys("appfs")) {
        if (!kk.startsWith(pre)) continue;
        const v = await get("appfs", kk), r = kk.slice(root.length + 1);
        out.push(v.d ? "d\t" + r : "f\t" + r + "\t" + v.data.byteLength + "\t" + v.ms);
      }
      return [200, out.join("\n")];
    }
    case "read": {
      const off = +(q.get("off") || 0), len = +(q.get("len") || 0);
      if (!e) return [404, ""];
      if (e.d) return [409, "フォルダは読めません"];
      return [200, new Uint8Array(e.data).slice(off, off + len)];
    }
    case "write": case "put": {
      if (!rel) return [403, ""];
      if (e && e.d) return [409, "同じ名前のフォルダがあります"];
      if (!(await ensureDirs(root, rel))) return [409, ""];
      const b = new Uint8Array(body);
      let data;
      if (q.get("op") === "put") data = b;
      else {
        const off = +(q.get("off") || 0), size = q.has("size") ? +q.get("size") : null;
        const old = e ? new Uint8Array(e.data) : new Uint8Array(0);
        let n = Math.max(old.length, b.length ? off + b.length : old.length);
        if (size !== null) n = Math.max(size, 0);
        data = new Uint8Array(Math.max(n, b.length ? off + b.length : 0));
        data.set(old.subarray(0, Math.min(old.length, data.length)));
        if (b.length) data.set(b, off);
        if (size !== null) data = data.slice(0, size);
      }
      await put("appfs", k, { data: data.buffer, ms: now });
      return [200, ""];
    }
    case "rm": {
      if (!rel) return [403, ""];
      if (!e) return [404, ""];
      if (e.d && (await keys("appfs")).some(kk => kk.startsWith(k + "/"))) return [409, ""];
      await del("appfs", k); return [200, ""];
    }
    case "mkdir": {
      if (e && !e.d) return [409, "同じ名前のファイルがあります"];
      if (rel && !(await ensureDirs(root, rel + "/x"))) return [409, ""];
      return [200, ""];
    }
    case "mv": {
      if (!rel) return [403, ""];
      const root2 = q.get("root2"), raw2 = unhex(q.get("p2"));
      if (!roots.includes(root2) || raw2 === null) return [400, ""];
      const rel2 = cleanRel(raw2);
      if (!rel2) return [403, ""];
      if (!e) return [404, ""];
      const k2 = fsKey(root2, rel2);
      if (k2 === k) return [200, ""];
      if (e.d && k2.startsWith(k + "/")) return [400, ""];
      const e2 = await get("appfs", k2);
      if (e2 && (e2.d || e.d)) return [409, "同じ名前のものがあり、置き換えられません"];
      if (!(await ensureDirs(root2, rel2))) return [409, ""];
      const moves = [[k, k2]];
      if (e.d) for (const kk of await keys("appfs")) if (kk.startsWith(k + "/")) moves.push([kk, k2 + kk.slice(k.length)]);
      for (const [a, b] of moves) { await put("appfs", b, await get("appfs", a)); await del("appfs", a); }
      return [200, ""];
    }
  }
  return [400, ""];
}

async function serveNet(op, url, req) {
  const body = await req.arrayBuffer();
  if (op === "fs") {
    const [code, data] = await fsOp(url.searchParams, body);
    return reply(data, code, "text/plain; charset=x-user-defined");
  }
  if (op === "export") {
    const name = url.searchParams.get("name") || "";
    if (!name) return reply("名前がありません", 400, "text/plain; charset=utf-8");
    await put("exports", name, new Blob([body]));
    return reply("", 200, "text/plain; charset=utf-8");
  }
  // インターネット（DexVMNet の代わり）: DexVM のページに回して、ページが中継に頼む
  const [code, data] = await askPage(op, url.search, body);
  return reply(data, code, "text/plain; charset=x-user-defined");
}

const NOSURF = "ブラウザ版の DexVM でインターネットを使うには、中継（リポジトリの tools/demo-relay/dexvm_relay.py）を動かして、デモの最初の画面で中継の場所を入れてください";
async function askPage(op, search, body) {
  const pages = (await self.clients.matchAll({ type: "window" })).filter(c => new URL(c.url).pathname.endsWith("/run.html"));
  const page = pages.find(c => c.focused) || pages[pages.length - 1];
  if (!page) return [503, NOSURF];
  const ms = Number(new URLSearchParams(search).get("timeout")) || 0;
  const limit = Math.min(Math.max(ms, 15000), 60000) + 15000;
  return await new Promise(ok => {
    const ch = new MessageChannel();
    const timer = setTimeout(() => ok([504, "中継からの返事が時間切れです"]), limit);
    ch.port1.onmessage = e => { clearTimeout(timer); ch.port1.close(); const d = e.data || {}; ok([d.code || 502, d.body || new ArrayBuffer(0)]); };
    page.postMessage({ type: "dexvm-net", op, search, body }, [ch.port2]);
  });
}
// run.html?relay=ws://… の中継の場所（ページの CSP で、そこにだけつなげるようにする）
function relayOrigin(url) {
  try {
    const r = new URL(url.searchParams.get("relay") || "");
    if ((r.protocol !== "ws:" && r.protocol !== "wss:") || !/^[A-Za-z0-9.\-\[\]:]+$/.test(r.host)) return "";
    return r.protocol + "//" + r.host;
  } catch (_) { return ""; }
}

self.addEventListener("fetch", e => {
  const url = new URL(e.request.url);
  const scope = new URL(self.registration.scope);
  if (url.origin !== scope.origin || !url.pathname.startsWith(scope.pathname)) return;
  const rest = url.pathname.slice(scope.pathname.length);
  const m = rest.match(/^(sysls|sysx|sys|sysr|file|net)\/(.*)$/);
  if (!m) { e.respondWith(passthrough(e.request, rest === "run.html")); return; }
  const [, kind, tail] = m;
  e.respondWith((async () => {
    try {
      if (kind === "net") return e.request.method === "POST" ? await serveNet(tail, url, e.request) : reply("POST だけ受けます", 405, "text/plain; charset=utf-8");
      if (e.request.method !== "GET") return reply("", 405, "text/plain");
      const wu = p => e.waitUntil(p);
      if (kind === "file") return await serveFile(scope, tail, e.request, wu);
      if (kind === "sysr") return await serveRange(tail, scope, wu);
      return await serveSys(kind, tail, scope, wu);
    } catch (err) {
      return reply(String(err), 500, "text/plain; charset=utf-8");
    }
  })());
});
