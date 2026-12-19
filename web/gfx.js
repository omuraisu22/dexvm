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
