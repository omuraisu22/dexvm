import "fake-indexeddb/auto";
import fs from "node:fs";
import vm from "node:vm";
const code = fs.readFileSync(process.argv[2], "utf8");
const listeners = {};
const statics = { "files/dexvm-sys.jar": "SYSJAR", "run.html": "<html>page</html>",
  "android17/index.txt": "bootclasspath.txt\t11\nsystem/framework/framework.jar\t10\nsystem/fonts/a b.ttf\t3\napex/com.android.art/javalib/core-oj.jar\t2\n",
  "android17/bootclasspath.txt": "dexvm-sys\nX", "android17/system/framework/framework.jar": "ABCDEFGHIJ", "android17/system/fonts/a%20b.ttf": "TTF",
  "android17/apex/com.android.art/javalib/core-oj.jar": "OJ" };
let rangeOK = true, rangeAsked = 0, fakePages = [];
// Cache Storage の代わり（メモリだけ）
const store = new Map();
const fakeCaches = {
  keys: async () => [...store.keys()], delete: async n => store.delete(n),
  open: async n => { if (!store.has(n)) store.set(n, new Map()); const m = store.get(n);
    return { put: async (k, r) => { m.set(String(k), new Uint8Array(await r.arrayBuffer())); },
             match: async k => m.has(String(k)) ? new Response(m.get(String(k))) : undefined,
             keys: async () => [...m.keys()].map(u => new Request(u)) }; } };
const ctx = { caches: fakeCaches, crypto: globalThis.crypto, MessageChannel, URLSearchParams, setTimeout, clearTimeout, console, indexedDB, Response, Request, Headers, Blob, URL, TextDecoder, TextEncoder, Uint8Array, Promise, Date, Math, Object, String, Number, JSON, Set, Map, parseInt,
  self: { addEventListener: (n, f) => (listeners[n] = f), skipWaiting() {}, clients: { claim() {}, matchAll: async () => fakePages }, registration: { scope: "https://x.github.io/dexvm/demo/" } },
  fetch: async (r, init) => {
    const u = new URL(r instanceof Request ? r.url : String(r)); const k = u.pathname.replace("/dexvm/demo/", "");
    if (!(k in statics)) return new Response("", { status: 404 });
    const range = init && init.headers && init.headers.Range;
    if (range) { rangeAsked++; if (rangeOK) { const [, a, b] = range.match(/bytes=(\d+)-(\d+)/); return new Response(statics[k].slice(+a, +b + 1), { status: 206 }); } }
    return new Response(statics[k], { headers: { "Content-Type": "text/html" } });
  } };
ctx.addEventListener = ctx.self.addEventListener;
vm.createContext(ctx); vm.runInContext(code, ctx);
const call = async (path, method = "GET", body) => {
  let p; const e = { request: new Request("https://x.github.io/dexvm/demo/" + path, { method, body }), respondWith: x => (p = x), waitUntil: () => {} };
  listeners.fetch(e); if (!p) return null;
  const r = await p; return { s: r.status, h: r.headers, b: new Uint8Array(await r.arrayBuffer()) };
};
const txt = r => new TextDecoder().decode(r.b);
// put files into IDB like the launcher does
const db = await new Promise(ok => { const r = indexedDB.open("dexvm-demo", 1); r.onupgradeneeded = () => { for (const s of ["files", "sys", "appfs", "exports"]) r.result.createObjectStore(s); }; r.onsuccess = () => ok(r.result); });
await new Promise(ok => { const t = db.transaction(["files", "sys"], "readwrite"); t.objectStore("files").put(new Blob(["APKDATA"]), "my app.apk"); t.objectStore("sys").put(new Blob(["FW0123456789"]), "system/framework/framework.jar"); t.objectStore("sys").put(new Blob(["a.jar\n"]), "bootclasspath.txt"); t.oncomplete = ok; });
const ok = (c, m) => { console.log((c ? "OK  " : "NG  ") + m); if (!c) process.exitCode = 1; };
let r;
r = await call("run.html"); ok(r.s === 200 && r.h.get("cross-origin-embedder-policy") === "require-corp" && r.h.get("content-security-policy"), "run.html coep+csp");
r = await call("dexvm.wasm"); ok(r.s === 404 && !r.h.get("content-security-policy"), "wasm passthrough");
r = await call("file/my%20app.apk"); ok(txt(r) === "APKDATA", "file from idb");
r = await call("file/dexvm-sys.jar"); ok(txt(r) === "SYSJAR", "file fallback static");
r = await call("file/..%2Fx"); ok(r.s === 404, "file bad name");
r = await call("sys/bootclasspath.txt"); ok(txt(r) === "a.jar\n", "sys");
r = await call("sysx/system/framework/framework.jar"); ok(r.b[0] === 1 && txt({ b: r.b.slice(1) }) === "FW0123456789", "sysx prefix");
r = await call("sysls/system/framework"); ok(txt(r) === "framework.jar\t12", "sysls");
r = await call("sysls/system"); ok(txt(r) === "", "sysls no dirs");
r = await call("sysr/2/4/system/framework/framework.jar"); ok(r.b.length === 5 && r.b[0] === 1 && txt({ b: r.b.slice(1) }) === "0123", "sysr");
r = await call("sysr/0/4/system/framework/framework-res.apk"); ok(r.s === 404, "sysr missing");
r = await call("sysr/10/4/system/framework/framework.jar"); ok(r.s === 416, "sysr past end");
r = await call("sys/system/../x"); ok(r.s === 404, "sys dotdot");
const hex = s => Buffer.from(s, "utf8").toString("hex");
r = await call("net/connect?h=x", "POST", "x"); ok(r.s === 503, "net without page");
fakePages = [{ url: "https://x.github.io/dexvm/demo/run.html?relay=ws://127.0.0.1:8099", focused: true,
  postMessage: (m, [port]) => port.postMessage({ code: 200, body: new TextEncoder().encode(m.op + m.search + ":" + new TextDecoder().decode(m.body)).buffer }) }];
r = await call("net/open?ip=01020304&port=80", "POST", "B"); ok(r.s === 200 && txt(r) === "open?ip=01020304&port=80:B", "net to page " + txt(r));
fakePages = [];
r = await call("run.html?relay=ws://127.0.0.1:8099"); ok(r.h.get("content-security-policy").includes("connect-src 'self' ws://127.0.0.1:8099 "), "csp relay");
r = await call("run.html?file=a.apk"); ok(r.h.get("content-security-policy").includes("connect-src 'self' https: "), "csp fetch mode");
r = await call("run.html?relay=ws://a;script-src%20*"); ok(!r.h.get("content-security-policy").includes("script-src *"), "csp relay injection");
r = await call("net/fs?op=put&root=app&p=" + hex("pkg/data/a.txt"), "POST", "hello"); ok(r.s === 200, "put");
r = await call("net/fs?op=write&root=app&p=" + hex("pkg/data/a.txt") + "&off=3", "POST", "LO!"); ok(r.s === 200, "write");
r = await call("net/fs?op=read&root=app&p=" + hex("pkg/data/a.txt") + "&off=0&len=100", "POST"); ok(txt(r) === "helLO!", "read " + txt(r));
r = await call("net/fs?op=write&root=app&p=" + hex("pkg/data/a.txt") + "&off=0&size=2", "POST"); r = await call("net/fs?op=read&root=app&p=" + hex("pkg/data/a.txt") + "&off=0&len=100", "POST"); ok(txt(r) === "he", "truncate");
r = await call("net/fs?op=ls&root=app&p=", "POST"); const ls = txt(r).split("\n").map(l => l.split("\t").slice(0, 3).join(" ")).sort(); ok(JSON.stringify(ls) === JSON.stringify(["d pkg", "d pkg/data", "f pkg/data/a.txt 2"]), "ls " + JSON.stringify(ls));
r = await call("net/fs?op=mv&root=app&p=" + hex("pkg/data") + "&root2=shared&p2=" + hex("Download/d"), "POST"); ok(r.s === 200, "mv dir");
r = await call("net/fs?op=read&root=shared&p=" + hex("Download/d/a.txt") + "&off=0&len=9", "POST"); ok(txt(r) === "he", "after mv");
r = await call("net/fs?op=rm&root=shared&p=" + hex("Download/d"), "POST"); ok(r.s === 409, "rm nonempty dir");
r = await call("net/fs?op=rm&root=shared&p=" + hex("Download/d/a.txt"), "POST"); ok(r.s === 200, "rm file");
r = await call("net/fs?op=read&root=shared&p=" + hex("x/../y") + "&off=0&len=1", "POST"); ok(r.s === 400, "fs dotdot");
r = await call("net/fs?op=mkdir&root=app&p=" + hex("q/r"), "POST"); r = await call("net/fs?op=ls&root=app&p=" + hex("q"), "POST"); ok(txt(r) === "d\tq/r", "mkdir+ls sub " + txt(r));
r = await call("net/export?name=Download%2Fv.mp4", "POST", "VID"); ok(r.s === 200, "export");
r = await call("net/fs?op=ls&root=app&p=", "GET"); ok(r.s === 405, "net GET refused");
// 付いている android17（自分の物を消した後）
await new Promise(ok => { const t = db.transaction("sys", "readwrite"); t.objectStore("sys").clear(); t.oncomplete = ok; });
r = await call("sys/bootclasspath.txt"); ok(txt(r) === "dexvm-sys\nX", "bundled sys");
r = await call("sysls/system/framework"); ok(txt(r) === "framework.jar\t10", "bundled sysls");
r = await call("sysls/"); ok(txt(r) === "bootclasspath.txt\t11", "bundled sysls root");
r = await call("sysx/system/fonts/a%20b.ttf"); ok(r.b[0] === 1 && txt({ b: r.b.slice(1) }) === "TTF", "bundled sysx encoded name");
r = await call("sysr/2/4/system/framework/framework.jar"); ok(txt({ b: r.b.slice(1) }) === "CDEF" && r.b[0] === 1 && rangeAsked === 1, "bundled sysr range");
r = await call("sysr/8/4/system/framework/framework.jar"); ok(r.s === 416, "bundled sysr past end");
r = await call("sysr/0/1/system/framework/nothere.jar"); ok(r.s === 404, "bundled sysr missing");
r = await call("sysr/2/4/system/framework/framework.jar"); ok(txt({ b: r.b.slice(1) }) === "CDEF" && rangeAsked === 1, "bundled sysr kept range (no download)");
ok([...store.keys()].some(n => n.startsWith("dexvm-a17-")), "kept in cache storage");
rangeOK = false;
r = await call("sysr/1/3/system/framework/framework.jar"); ok(txt({ b: r.b.slice(1) }) === "BCD", "bundled sysr no-range server");
r = await call("sysr/5/2/system/framework/framework.jar"); ok(txt({ b: r.b.slice(1) }) === "FG" && rangeAsked === 2, "bundled sysr reuses whole file");
r = await call("sys/system/framework/framework.jar"); ok(txt(r) === "ABCDEFGHIJ", "bundled sys whole from kept");
r = await call("file/core-oj.jar"); ok(txt(r) === "OJ", "core-oj from bundle");
process.exit(process.exitCode || 0);
