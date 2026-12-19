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
