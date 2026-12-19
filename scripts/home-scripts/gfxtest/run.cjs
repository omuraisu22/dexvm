// gfx.js を偽の canvas で動かし、窓（surfaces）の数と windowRemove の回数を見る
const fs = require('fs');
const noop = new Proxy(function () {}, { get: (t, k) => k === 'measureText' ? () => ({ width: 10, actualBoundingBoxAscent: 8, actualBoundingBoxDescent: 2 }) : (k === 'canvas' ? undefined : noop), apply: () => noop, set: () => true });
function mkCanvas() { const c = { width: 1, height: 1, style: {}, dataset: {}, getContext: () => { const x = new Proxy({}, { get: (t, k) => k === 'canvas' ? c : (k in t ? t[k] : (k === 'measureText' ? () => ({ width: 10, actualBoundingBoxAscent: 8, actualBoundingBoxDescent: 2 }) : (k === 'getImageData' || k === 'createImageData' ? (a,b,w,h) => ({ data: new Uint8ClampedArray(4) }) : noop))), set: (t, k, v) => { t[k] = v; return true; } }); return x; }, remove() {}, setAttribute() {} }; return c; }
global.document = { createElement: () => mkCanvas(), fonts: { add() {} } };
global.ImageData = function (d, w, h) { this.data = d; this.width = w; this.height = h; };
global.createImageBitmap = () => new Promise(() => {});
global.Path2D = function () { return noop; };
global.DOMMatrix = function () { return noop; };
global.FontFace = function () { return { load: () => new Promise(() => {}) }; };
const { DexGfx } = require(process.argv[2]);
let removed = 0, created = new Set();
const g = new DexGfx({ windowCanvas: (id, w, h) => { created.add(id); return mkCanvas(); }, windowPlace() {}, windowRemove: () => { removed++; }, ime() {}, blob: () => null, onError: (m) => console.log('err', m) });
const frames = fs.readFileSync(process.argv[3], 'utf8').split('\x1e\x1e').length > 1 ? null : null;
const raw = fs.readFileSync(process.argv[3], 'utf8');
// ハーネスは 1 回の present ごとの命令を \x1e で並べるが、命令の区切りも \x1e。そのまま 1 回で流す
let errs = 0;
try { g.run(raw); } catch (e) { errs++; console.log('ex', String(e).slice(0, 200)); }
console.log('surfaces', g.surfaces.size, 'windowRemove', removed, 'windowCanvas ids', created.size, 'images', g.images.size, 'errs', errs);
