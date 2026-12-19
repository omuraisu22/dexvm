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
