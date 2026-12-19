// DexVM ブラウザ版デモ: 中継なしのインターネット。
// アプリの通信（DexVMNet と同じ頼み: dns・open・tls・write・read・avail・close）を受け、
// 接続に書かれた HTTP/1.1 の頼みを読み取って、ブラウザの fetch で取りに行き、返事を HTTP/1.1 の形に直して返す。
// ブラウザの決まり（CORS）で、よそのページから読むのを許しているサイトだけ読める。https のページからは http も読めない。
// https の接続には、その名前のための証明書をこのページで作って渡す（アプリの名前の確かめが通るように。本物の確かめはブラウザがする）。
"use strict";
(() => {
  const enc = new TextEncoder(), dec = new TextDecoder();
  const cat = parts => { let n = 0; for (const p of parts) n += p.length; const o = new Uint8Array(n); let i = 0; for (const p of parts) { o.set(p, i); i += p.length; } return o; };
  const textOut = (code, s) => [code, enc.encode(s).buffer];
  let say = () => {};

  // ---- 名前と IP: 名前ごとに 198.18.x.y を割り当てる（実際にはつながない、試験用の範囲） ----
  const ipOf = new Map(), hostOf = new Map();
  let nextIp = 1;
  const numericV4 = h => /^\d{1,3}(\.\d{1,3}){3}$/.test(h) ? h.split(".").map(Number) : null;
  function fakeIp(host) {
    host = host.toLowerCase();
    if (ipOf.has(host)) return ipOf.get(host);
    const n = nextIp++, ip = [198, 18 + ((n >> 16) & 1), (n >> 8) & 255, n & 255];
    ipOf.set(host, ip); hostOf.set(ip.join("."), host);
    return ip;
  }

  // ---- 証明書（ECDSA P-256 の鍵をこのページで作り、名前ごとに自分で署名した証明書を作る） ----
  let keyP = null;
  const certs = new Map();
  const len = n => n < 128 ? [n] : n < 256 ? [0x81, n] : n < 65536 ? [0x82, n >> 8, n & 255] : [0x83, n >> 16, (n >> 8) & 255, n & 255];
  const tlv = (tag, ...parts) => { const b = cat(parts.map(p => p instanceof Uint8Array ? p : Uint8Array.from(p))); return cat([Uint8Array.of(tag, ...len(b.length)), b]); };
  const SEQ = (...p) => tlv(0x30, ...p);
  const OID_ECDSA_SHA256 = [0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x04, 0x03, 0x02];
  const OID_CN = [0x06, 0x03, 0x55, 0x04, 0x03], OID_SAN = [0x06, 0x03, 0x55, 0x1d, 0x11];
  const int = b => { let i = 0; while (i < b.length - 1 && b[i] === 0) i++; b = b.slice(i); return b[0] & 0x80 ? tlv(0x02, [0], b) : tlv(0x02, b); };
  const utc = d => tlv(0x17, enc.encode(d.toISOString().replace(/[-:T]/g, "").slice(2, 14) + "Z"));
  async function certFor(host) {
    if (certs.has(host)) return certs.get(host);
    if (!keyP) keyP = crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]).then(async k => [k, new Uint8Array(await crypto.subtle.exportKey("spki", k.publicKey))]);
    const [k, spki] = await keyP;
    const name = SEQ(tlv(0x31, SEQ(OID_CN, tlv(0x0c, enc.encode(host.slice(0, 64))))));
    const now = Date.now();
    const v4 = numericV4(host);
    const san = SEQ(v4 ? tlv(0x87, v4) : tlv(0x82, enc.encode(host)));
    const tbs = SEQ(tlv(0xa0, tlv(0x02, [2])), int(crypto.getRandomValues(new Uint8Array(12))), SEQ(OID_ECDSA_SHA256), name,
      SEQ(utc(new Date(now - 86400000)), utc(new Date(now + 30 * 86400000))), name, spki, tlv(0xa3, SEQ(SEQ(OID_SAN, tlv(0x04, san)))));
    const raw = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, k.privateKey, tbs));
    const sig = SEQ(int(raw.slice(0, 32)), int(raw.slice(32)));
    const der = SEQ(tbs, SEQ(OID_ECDSA_SHA256), tlv(0x03, [0], sig));
    certs.set(host, der);
    return der;
  }
  const chainOut = der => { const o = new Uint8Array(8 + der.length); o.set(enc.encode("DXC1")); new DataView(o.buffer).setUint32(4, der.length); o.set(der, 8); return o.buffer; };

  // ---- 接続 ----
  const conns = new Map();
  class Conn {
    constructor(host, port) { this.host = host; this.port = port; this.tls = false; this.out = new Uint8Array(0); this.inq = []; this.inN = 0; this.eof = false; this.busy = false; this.waiters = []; }
    push(b) { if (b.length) { this.inq.push(b); this.inN += b.length; } this.wake(); }
    end() { this.eof = true; this.wake(); }
    wake() { const w = this.waiters; this.waiters = []; for (const f of w) f(); }
    take(max) {
      const parts = []; let n = 0;
      while (this.inq.length && n < max) {
        const h = this.inq[0];
        if (n + h.length <= max) { parts.push(h); n += h.length; this.inq.shift(); }
        else { parts.push(h.subarray(0, max - n)); this.inq[0] = h.subarray(max - n); n = max; }
      }
      this.inN -= n; return cat(parts);
    }
  }
  const findCRLF2 = b => { for (let i = 0; i + 3 < b.length; i++) if (b[i] === 13 && b[i + 1] === 10 && b[i + 2] === 13 && b[i + 3] === 10) return i; return -1; };
  const findCRLF = (b, from) => { for (let i = from; i + 1 < b.length; i++) if (b[i] === 13 && b[i + 1] === 10) return i; return -1; };

  // out に 1 つの頼みが全部そろっていれば切り出す。まだなら null、HTTP でなければ false
  function cutRequest(c) {
    const b = c.out, h = findCRLF2(b);
    if (h < 0) return b.length > 65536 ? false : null;
    const lines = dec.decode(b.subarray(0, h)).split("\r\n");
    const m = /^([A-Z]+) (\S+) HTTP\/1\.[01]$/.exec(lines[0]);
    if (!m) return false;
    const headers = [];
    for (const l of lines.slice(1)) { const i = l.indexOf(":"); if (i > 0) headers.push([l.slice(0, i).trim(), l.slice(i + 1).trim()]); }
    const get = n => { const x = headers.find(([k]) => k.toLowerCase() === n); return x ? x[1] : null; };
    let p = h + 4, body = null;
    if ((get("transfer-encoding") || "").toLowerCase().includes("chunked")) {
      const parts = [];
      for (;;) {
        const e = findCRLF(b, p); if (e < 0) return null;
        const n = parseInt(dec.decode(b.subarray(p, e)).split(";")[0], 16);
        if (Number.isNaN(n)) return false;
        p = e + 2;
        if (n === 0) { const t = findCRLF2(b.subarray(p - 2)); if (t < 0) return null; p = p - 2 + t + 4; break; }
        if (b.length < p + n + 2) return null;
        parts.push(b.subarray(p, p + n)); p += n + 2;
      }
      body = cat(parts);
    } else {
      const n = Number(get("content-length") || 0);
      if (b.length < p + n) return null;
      body = b.subarray(p, p + n); p += n;
    }
    c.out = b.slice(p);
    return { method: m[1], target: m[2], headers, body: body && body.length ? body.slice() : null, close: (get("connection") || "").toLowerCase() === "close" };
  }

  const HOP = new Set(["host", "connection", "content-length", "transfer-encoding", "keep-alive", "te", "trailer", "upgrade", "proxy-connection", "proxy-authorization", "accept-encoding"]);
  async function runRequest(c, rq) {
    const scheme = c.tls ? "https" : "http", def = c.tls ? 443 : 80;
    const url = /^https?:\/\//i.test(rq.target) ? rq.target : scheme + "://" + c.host + (c.port === def ? "" : ":" + c.port) + rq.target;
    const reply = (status, text, msg) => {
      const body = enc.encode(msg + "\n");
      c.push(enc.encode("HTTP/1.1 " + status + " " + text + "\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: " + body.length + "\r\n\r\n"));
      c.push(body);
    };
    if (!c.tls && location.protocol === "https:") {
      say("[net] 暗号なしの http は読めません（https のページから http を読むのはブラウザが断ります）: " + url);
      reply(502, "Bad Gateway", "DexVM ブラウザ版デモ: 暗号なしの http は読めません（ブラウザの決まり）。https のサイトか、中継（dexvm_relay.py）を使ってください。\nDexVM browser demo: plain http cannot be loaded from an https page. Use https, or the relay (dexvm_relay.py).");
      return;
    }
    const h = new Headers();
    for (const [k, v] of rq.headers) if (!HOP.has(k.toLowerCase())) { try { h.append(k, v); } catch (_) {} }
    let r;
    try {
      r = await fetch(url, { method: rq.method, headers: h, body: rq.method === "GET" || rq.method === "HEAD" ? undefined : rq.body, credentials: "omit", cache: "no-store", redirect: "follow" });
    } catch (e) {
      say("[net] ブラウザが読ませてくれませんでした（CORS: そのサイトが、よそのページから読むのを許していないか、つながりません）: " + url);
      reply(502, "Bad Gateway", "DexVM ブラウザ版デモ: " + c.host + " は読めませんでした。ブラウザの決まり（CORS）で、よそのページから読むのを許しているサイトしか読めません。中継（dexvm_relay.py）を使うと読めます。\nDexVM browser demo: " + c.host + " could not be loaded. Browsers only allow sites that permit cross-origin reads (CORS). Use the relay (dexvm_relay.py) for other sites.");
      return;
    }
    let head = "HTTP/1.1 " + r.status + " " + (r.statusText || "OK") + "\r\n";
    r.headers.forEach((v, k) => { if (!HOP.has(k) && k !== "content-encoding") head += k + ": " + v + "\r\n"; });
    const noBody = rq.method === "HEAD" || r.status === 204 || r.status === 304 || r.status < 200;
    if (noBody || !r.body) { c.push(enc.encode(head + "Content-Length: 0\r\n\r\n")); return; }
    c.push(enc.encode(head + "Transfer-Encoding: chunked\r\n\r\n"));
    const rd = r.body.getReader();
    for (;;) {
      let x;
      try { x = await rd.read(); } catch (_) { c.end(); return; }
      if (x.done) break;
      if (!conns.has(c.id)) { rd.cancel().catch(() => {}); return; }
      if (x.value.length) c.push(cat([enc.encode(x.value.length.toString(16) + "\r\n"), x.value, enc.encode("\r\n")]));
    }
    c.push(enc.encode("0\r\n\r\n"));
  }
  async function pump(c) {
    if (c.busy) return;
    c.busy = true;
    try {
      for (;;) {
        const rq = cutRequest(c);
        if (rq === null) break;
        if (rq === false) { say("[net] HTTP 以外の通信は、中継なしでは使えません（" + c.host + ":" + c.port + "）"); c.end(); break; }
        await runRequest(c, rq);
        if (rq.close) { c.end(); break; }
      }
    } finally { c.busy = false; }
  }

  async function handle(op, q, body) {
    switch (op) {
      case "dns": {
        const host = (q.host || "").toLowerCase();
        const ip = numericV4(host) || (host === "localhost" ? [127, 0, 0, 1] : fakeIp(host));
        return [200, Uint8Array.of(4, ...ip).buffer];
      }
      case "open": {
        if (conns.size >= 64) return textOut(503, "つなぐ数が多すぎます（同時に 64 本まで）");
        let host = q.host || "";
        if (q.ip) { const b = q.ip.match(/../g) || []; const s = b.map(x => parseInt(x, 16)).join("."); host = hostOf.get(s) || (b.length === 4 ? s : ""); }
        if (!host) return textOut(502, "つながりません（IPv6 の場所は中継なしでは使えません）");
        if (numericV4(host) && numericV4(host)[0] === 127) return textOut(502, "この機械の中にはつなぎません");
        const c = new Conn(host, Number(q.port) || 80);
        c.id = 1 + Math.floor(Math.random() * 0x7ffffffe);
        if (q.tls === "1") c.tls = true;
        conns.set(c.id, c);
        return textOut(200, String(c.id));
      }
      case "tls": {
        const c = conns.get(Number(q.id));
        if (!c) return textOut(400, "番号が違います");
        if (q.sni) c.host = q.sni;
        c.tls = true;
        return [200, chainOut(await certFor(c.host))];
      }
      case "write": {
        const c = conns.get(Number(q.id));
        if (!c) return textOut(400, "番号が違います");
        c.out = cat([c.out, new Uint8Array(body || new ArrayBuffer(0))]);
        pump(c);
        return [200, new ArrayBuffer(0)];
      }
      case "read": {
        const c = conns.get(Number(q.id));
        if (!c) return textOut(400, "番号が違います");
        const max = Number(q.max) || 65536;
        if (max <= 0) return textOut(400, "読む大きさ（max）が正しくありません");
        const ms = Number(q.timeout) || 0, limit = ms > 0 ? Math.min(ms, 60000) : 60000;
        if (!c.inN && !c.eof) await new Promise(ok => { const t = setTimeout(ok, limit); c.waiters.push(() => { clearTimeout(t); ok(); }); });
        if (c.inN) return [200, c.take(Math.min(max, 1 << 20)).buffer];
        return c.eof ? [204, new ArrayBuffer(0)] : [408, new ArrayBuffer(0)];
      }
      case "avail": { const c = conns.get(Number(q.id)); return textOut(200, String(c ? c.inN : 0)); }
      case "close": { const c = conns.get(Number(q.id)); if (c) { conns.delete(c.id); c.end(); } return [200, new ArrayBuffer(0)]; }
      case "verify": return textOut(495, "中継なしでは、アプリが自分でした暗号の証明書は確かめられません");
      case "stats": return textOut(200, "通信（ブラウザの fetch）: 接続 " + conns.size + " 本");
      default: return textOut(400, "知らない頼み: " + op);
    }
  }
  window.DexFetchNet = { handle, setLog: f => { say = f; } };
})();
