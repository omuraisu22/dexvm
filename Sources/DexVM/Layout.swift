// Layout.swift — 本物の measure・layout（アプリが onMeasure・onLayout を書いた部品のため）
//
// 考え方（まぜて使う）:
//  ・ふつうの部品（TextView・自作の LinearLayout など）の並べ方は、これまでどおりページ（CSS）に任せる
//  ・アプリが onLayout を書いた部品（CoordinatorLayout・RecyclerView など）は「jl」。子の場所は Java が決めて、
//    ページでは子を absolute で置く（p 子 pos 左,上,幅,高さ）
//  ・Java が「ふつうの部品」を measure したら、ページで本当に測る（vm.measureHook → JS の dexvm.measure）
//  ・requestLayout されたら、出来事のあと（settle）に、いちばん上の jl/jm の部品から measure → layout をやり直す
// 寸法はすべて Android の px（1dp = 2px）。ページの CSS px はその半分。
// 注意: このファイルで import Foundation をしないこと（wasm が大きくなりすぎる）

extension VM {
    static let EXACTLY: Int32 = 0x4000_0000
    static let AT_MOST: Int32 = Int32(bitPattern: 0x8000_0000)
    static let MODE_MASK: Int32 = Int32(bitPattern: 0xC000_0000)
    static let SIZE_MASK: Int32 = 0x3fff_ffff

    static func makeSpec(_ size: Int32, _ mode: Int32) -> Int32 { (max(0, size) & SIZE_MASK) | (mode & MODE_MASK) }

    /// アプリ自身のコード（自作の部品 dexvm-framework.jar ではない）
    func isAppCode(_ m: VMMethod?) -> Bool {
        guard let m = m, let d = m.owner.dex else { return false }
        if m.owner.name.hasPrefix("Ldexvm/") { return false }
        // 自作でも、本物と同じ measure・layout を Java で書いた部品
        if m.owner.name.hasPrefix("Landroid/widget/RelativeLayout") || m.owner.name.hasPrefix("Landroid/widget/Toolbar") { return true }
        if let fw = frameworkDex, fw === d { return false }
        return true
    }

    /// ViewGroup.getChildMeasureSpec と同じ
    static func childSpec(_ spec: Int32, _ padding: Int32, _ dim: Int32) -> Int32 {
        let mode = spec & MODE_MASK, size = max(0, (spec & SIZE_MASK) - padding)
        if dim >= 0 { return makeSpec(dim, EXACTLY) }
        switch mode {
        case EXACTLY: return makeSpec(size, dim == -1 ? EXACTLY : AT_MOST)
        case AT_MOST: return makeSpec(size, AT_MOST)
        default: return makeSpec(size, 0)
        }
    }

    static func resolveSizeAndState(_ size: Int32, _ spec: Int32, _ childState: Int32) -> Int32 {
        let mode = spec & MODE_MASK, ss = spec & SIZE_MASK
        var r: Int32
        switch mode {
        case AT_MOST: r = ss < size ? (ss | 0x0100_0000) : size
        case EXACTLY: r = ss
        default: r = size
        }
        return r | (childState & Int32(bitPattern: 0xff00_0000))
    }

    static func defaultSize(_ size: Int32, _ spec: Int32) -> Int32 {
        (spec & MODE_MASK) == 0 ? size : (spec & SIZE_MASK)
    }

    func isMarginLp(_ o: VMObject) -> Bool {
        guard let mc = classes["Landroid/view/ViewGroup$MarginLayoutParams;"] else { return false }
        return o.cls.isSubclass(of: mc)
    }

    /// 自作の LinearLayout・FrameLayout の LayoutParams（weight・gravity を持つ）
    func isBuiltinLp(_ o: VMObject) -> Bool {
        for n in ["Landroid/widget/LinearLayout$LayoutParams;", "Landroid/widget/FrameLayout$LayoutParams;"] {
            if let c = classes[n], o.cls.isSubclass(of: c) { return true }
        }
        return false
    }

    /// (幅, 高さ, 余白 左上右下, layout_gravity) px。-1 = match_parent, -2 = wrap_content
    func lpOfView(_ v: VMView) -> (Int32, Int32, [Int32], Int32) {
        if let o = v.layoutParams, o.fp.count >= 2 {
            let w = Int32(truncatingIfNeeded: o.fp[0]), h = Int32(truncatingIfNeeded: o.fp[1])
            var m: [Int32] = [0, 0, 0, 0]
            if o.fp.count >= 6 && isMarginLp(o) { for k in 0..<4 { m[k] = Int32(truncatingIfNeeded: o.fp[2 + k]) } }
            let g = o.fp.count >= 8 && isBuiltinLp(o) ? Int32(truncatingIfNeeded: o.fp[7]) : -1
            return (w, h, m, g)
        }
        if let x = v.xmlLp {
            func px(_ f: Float) -> Int32 { f < 0 ? Int32(f) : Int32((f * 2).rounded()) }
            return (px(x[0]), px(x[1]), [3, 4, 5, 6].map { Int32((x[$0] * 2).rounded()) }, Int32(x[7]))
        }
        return (-2, -2, [0, 0, 0, 0], -1)
    }

    // MARK: やり直しの印

    func requestLayout(_ v: VMView) {
        guard realLayout, let env = androidEnv else { return }
        var c: VMView? = v
        while let x = c { x.layoutReq = true; c = x.parent }
        env.layoutDirty.insert(v.domId)
    }

    // MARK: measure

    func measureView(_ v: VMView, _ ws: Int32, _ hs: Int32) throws {
        if !v.layoutReq && Int64(ws) == v.lastWS && Int64(hs) == v.lastHS { return }
        v.lastWS = Int64(ws); v.lastHS = Int64(hs)
        try invokeVirtual(v, "onMeasure(II)V", args: [.int(Int64(ws)), .int(Int64(hs))])
    }

    /// 自作の部品の onMeasure（View.onMeasure）
    func builtinMeasure(_ v: VMView, _ ws: Int32, _ hs: Int32) throws {
        if v.jl, let g = classes["Landroid/view/ViewGroup;"], v.cls.isSubclass(of: g) { try groupMeasure(v, ws, hs); return }
        // ページで測る前に、中にある「Java で並べる部品」を先に measure・layout する（本物の親も子を先に測る）。
        // しないと、その部品のページでの大きさがまだ 0 で、親が余白だけの高さになる（設定の行が重なった）
        if measureHook != nil && !v.children.isEmpty { try premeasureJl(in: v, ws, hs) }
        let (w, h) = domMeasure(v, ws, hs)
        v.mw = w; v.mh = h
    }

    func premeasureJl(in v: VMView, _ ws: Int32, _ hs: Int32) throws {
        // 幅 0 の仮の測り（親の大きさがまだ決まっていない）では、中の部品を置かない（0 の幅で置かれたままになる）
        if (ws & VM.MODE_MASK) != 0 && (ws & VM.SIZE_MASK) == 0 { return }
        for c in v.children where c.visibility != 8 {
            let (lw, lh, m, _) = lpOfView(c)
            let cws = VM.childSpec(ws, v.pad[0] + v.pad[2] + m[0] + m[2], lw)
            let chs = VM.childSpec(hs, v.pad[1] + v.pad[3] + m[1] + m[3], lh)
            if c.jl || c.jm {
                if c.laidOut { continue }   // 一度置かれた部品は、ページにもう大きさがある（あとの直しは performLayouts）
                try measureView(c, cws, chs)
                let mw = c.mw & 0xffffff, mh = c.mh & 0xffffff
                try layoutView(c, 0, 0, mw, mh)
                if lw == -2 || lh == -2 { android.emit("p", String(c.domId), "msize", "\(mw),\(mh)") }
            } else if !c.children.isEmpty {
                try premeasureJl(in: c, cws, chs)
            }
        }
    }

    /// ページで測る
    func domMeasure(_ v: VMView, _ ws: Int32, _ hs: Int32) -> (Int32, Int32) {
        let wm = ws & VM.MODE_MASK, hm = hs & VM.MODE_MASK, wsz = ws & VM.SIZE_MASK, hsz = hs & VM.SIZE_MASK
        if wm == VM.EXACTLY && hm == VM.EXACTLY { return (wsz, hsz) }
        if v.visibility == 8 { return (0, 0) }
        var w: Int32, h: Int32
        if let hook = measureHook, let r = hook(v.domId, ws, hs) { (w, h) = r }
        else {
            // dexrun: だいたいの大きさ（1 行 48dp）
            w = wm == 0 ? 320 : wsz
            h = max(96, v.minH) + v.pad[1] + v.pad[3]
        }
        w = max(w, v.minW); h = max(h, v.minH)
        if let m = v.tvInts["#maxW"], m >= 0 { w = min(w, m) }
        if let m = v.tvInts["#maxH"], m >= 0 { h = min(h, m) }
        if wm == VM.EXACTLY { w = wsz } else if wm == VM.AT_MOST { w = min(w, wsz) }
        if hm == VM.EXACTLY { h = hsz } else if hm == VM.AT_MOST { h = min(h, hsz) }
        return (w, h)
    }

    /// LinearLayout の weight（残りを分ける割合）
    func weightOf(_ v: VMView) -> Float {
        if let o = v.layoutParams, o.fp.count >= 8, isBuiltinLp(o), let c = classes["Landroid/widget/LinearLayout$LayoutParams;"], o.cls.isSubclass(of: c) {
            return Float(bitPattern: UInt32(truncatingIfNeeded: o.fp[6]))
        }
        if v.layoutParams == nil, let x = v.xmlLp { return x[2] }
        return 0
    }

    /// onLayout を書いた部品の、自作の onMeasure（FrameLayout・LinearLayout と同じ並べ方で子を測る）
    func groupMeasure(_ v: VMView, _ ws: Int32, _ hs: Int32) throws {
        let vertical = v.kind == "LinearLayout" && v.orientation == 1
        let horizontal = v.kind == "LinearLayout" && v.orientation != 1
        let ph = v.pad[0] + v.pad[2], pv = v.pad[1] + v.pad[3]
        var mw: Int32 = 0, mh: Int32 = 0, usedW: Int32 = 0, usedH: Int32 = 0, state: Int32 = 0
        let mainSpec = horizontal ? ws : hs
        let mainMode = mainSpec & VM.MODE_MASK
        var weighted: [(VMView, Float)] = []
        var totalWeight: Float = 0
        for c in v.children where c.visibility != 8 {
            let (lw, lh, m, _) = lpOfView(c)
            let wt = (vertical || horizontal) ? weightOf(c) : 0
            if wt > 0 {
                weighted.append((c, wt)); totalWeight += wt
                // 大きさ 0 で親が決まっているときは、あとで残りを分けて測る（本物と同じ）
                if mainMode == VM.EXACTLY && (horizontal ? lw : lh) == 0 {
                    if horizontal { usedW += m[0] + m[2] } else { usedH += m[1] + m[3] }
                    continue
                }
            }
            let cws = VM.childSpec(ws, ph + m[0] + m[2] + (horizontal ? usedW : 0), lw)
            let chs = VM.childSpec(hs, pv + m[1] + m[3] + (vertical ? usedH : 0), lh)
            try measureView(c, cws, chs)
            let cw = (c.mw & 0xffffff) + m[0] + m[2], ch = (c.mh & 0xffffff) + m[1] + m[3]
            state |= (c.mw & Int32(bitPattern: 0xff00_0000)) | ((c.mh >> 16) & 0xff00)
            if vertical { usedH += ch; mw = max(mw, cw) }
            else if horizontal { usedW += cw; mh = max(mh, ch) }
            else { mw = max(mw, cw); mh = max(mh, ch) }
        }
        if !weighted.isEmpty && mainMode != 0 {
            let total = (mainSpec & VM.SIZE_MASK) - (horizontal ? ph : pv)
            var remain = total - (horizontal ? usedW : usedH)
            var wLeft = totalWeight
            for (c, wt) in weighted {
                let (lw, lh, m, _) = lpOfView(c)
                let share = wLeft > 0 ? Int32(Float(remain) * wt / wLeft) : 0
                remain -= share; wLeft -= wt
                let skipped = mainMode == VM.EXACTLY && (horizontal ? lw : lh) == 0
                let base = skipped ? 0 : (horizontal ? c.mw : c.mh) & 0xffffff
                let size = max(0, base + share)
                if horizontal {
                    try measureView(c, VM.makeSpec(size, VM.EXACTLY), VM.childSpec(hs, pv + m[1] + m[3], lh))
                    if skipped { usedW += size } else { usedW += share }
                    mh = max(mh, (c.mh & 0xffffff) + m[1] + m[3])
                } else {
                    try measureView(c, VM.childSpec(ws, ph + m[0] + m[2], lw), VM.makeSpec(size, VM.EXACTLY))
                    if skipped { usedH += size } else { usedH += share }
                    mw = max(mw, (c.mw & 0xffffff) + m[0] + m[2])
                }
            }
        }
        if vertical { mh = usedH }
        if horizontal { mw = usedW }
        mw = max(mw + ph, v.minW); mh = max(mh + pv, v.minH)
        v.mw = VM.resolveSizeAndState(mw, ws, state)
        v.mh = VM.resolveSizeAndState(mh, hs, state << 16)
    }

    // MARK: layout

    func layoutView(_ v: VMView, _ l: Int32, _ t: Int32, _ r: Int32, _ b: Int32) throws {
        let changed = !v.laidOut || l != v.left || t != v.top || r != v.right || b != v.bottom
        let old = (v.left, v.top, v.right, v.bottom)
        v.left = l; v.top = t; v.right = r; v.bottom = b; v.laidOut = true
        emitPos(v)
        let w = r - l, h = b - t
        if w != v.width || h != v.height {
            let pw = v.width, ph = v.height
            v.width = w; v.height = h
            try invokeVirtual(v, "onSizeChanged(IIII)V", args: [.int(Int64(w)), .int(Int64(h)), .int(Int64(pw)), .int(Int64(ph))])
            if v.drawsSelf { android.dirty.insert(v.domId) }
        }
        if changed || v.layoutReq {
            try invokeVirtual(v, "onLayout(ZIIII)V", args: [.int(changed ? 1 : 0), .int(Int64(l)), .int(Int64(t)), .int(Int64(r)), .int(Int64(b))])
        }
        v.layoutReq = false
        if changed && !v.layoutListeners.isEmpty {
            let args: [VM.Arg] = [.ref(v)] + [l, t, r, b, old.0, old.1, old.2, old.3].map { .int(Int64($0)) }
            for x in v.layoutListeners { try invokeVirtual(x, "onLayoutChange(Landroid/view/View;IIIIIIII)V", args: args) }
        }
    }

    /// jl の部品の子なら、ページの置き場所を送る
    func emitPos(_ v: VMView) {
        guard let p = v.parent, p.jl else { return }
        let s = "\(v.left),\(v.top),\(v.right - v.left),\(v.bottom - v.top)"
        if s != v.posSent { v.posSent = s; android.emit("p", String(v.domId), "pos", s); updateScrim(p) }
    }

    /// DrawerLayout の引き出しの後ろの暗い幕（本物は drawChild で描く）。引き出しの出ている割合で濃さを決める
    func updateScrim(_ dl: VMView) {
        var c: VMClass? = dl.cls, isDL = false
        while let k = c { if k.name == "Landroidx/drawerlayout/widget/DrawerLayout;" { isDL = true; break }; c = k.superClass }
        guard isDL else { return }
        let W = dl.right - dl.left
        var f: Float = 0
        for ch in dl.children.dropFirst() {
            let w = ch.right - ch.left
            guard w > 0, w < W, ch.visibility != 8 else { continue }
            let vis = max(0, min(ch.right, W) - max(ch.left, 0))
            f = max(f, Float(vis) / Float(w))
        }
        let a = Int32(f * 600)   // 0x99 の黒（0.6）× 割合。1000 分の 1
        if dl.tvInts["#scrim"] != a { dl.tvInts["#scrim"] = a; android.emit("p", String(dl.domId), "scrim", String(Float(a) / 1000)) }
    }

    /// onLayout を書いた部品の、自作の onLayout（super.onLayout で来る）
    func groupLayout(_ v: VMView) throws {
        guard v.jl else { return }
        let W = v.right - v.left, H = v.bottom - v.top
        let vertical = v.kind == "LinearLayout" && v.orientation == 1
        let horizontal = v.kind == "LinearLayout" && v.orientation != 1
        var x = v.pad[0], y = v.pad[1]
        let iw = W - v.pad[0] - v.pad[2], ih = H - v.pad[1] - v.pad[3]
        for c in v.children where c.visibility != 8 {
            let (_, _, m, g) = lpOfView(c)
            let cw = c.mw & 0xffffff, ch = c.mh & 0xffffff
            let hg = g < 0 ? 3 : g & 7, vg = g < 0 ? 0x30 : g & 0x70
            func hpos() -> Int32 { hg == 1 ? v.pad[0] + (iw - cw) / 2 + m[0] - m[2] : hg == 5 ? W - v.pad[2] - cw - m[2] : v.pad[0] + m[0] }
            func vpos() -> Int32 { vg == 0x10 ? v.pad[1] + (ih - ch) / 2 + m[1] - m[3] : vg == 0x50 ? H - v.pad[3] - ch - m[3] : v.pad[1] + m[1] }
            var cl: Int32, ct: Int32
            if vertical { ct = y + m[1]; cl = hpos(); y = ct + ch + m[3] }
            else if horizontal { cl = x + m[0]; ct = vpos(); x = cl + cw + m[2] }
            else { cl = hpos(); ct = vpos() }
            try layoutView(c, cl, ct, cl + cw, ct + ch)
        }
    }

    /// いまの大きさ（Java で置いていない部品はページに聞く）
    func curSize(_ v: VMView) -> (Int32, Int32) {
        if v.laidOut { return (v.right - v.left, v.bottom - v.top) }
        if v.width > 0 || v.height > 0 { return (v.width, v.height) }
        if let hook = measureHook, let r = hook(v.domId, -1, -1) { return r }
        return (0, 0)
    }

    // MARK: 出来事のあとのやり直し

    func performLayouts() throws {
        guard realLayout, let env = androidEnv, !env.inLayout, !env.layoutDirty.isEmpty else { return }
        env.inLayout = true
        defer { env.inLayout = false }
        var round = 0
        while !env.layoutDirty.isEmpty && round < 3 {
            round += 1
            let ids = env.layoutDirty.sorted()
            env.layoutDirty.removeAll()
            var roots: [(Int, VMView)] = []
            var seen = Set<Int>()
            for id in ids {
                guard let v = env.views[id] else { continue }
                var chain: [VMView] = []
                var c: VMView? = v
                while let x = c { chain.append(x); c = x.parent }
                for (depth, x) in chain.reversed().enumerated() where (x.jl || x.jm) && x.parent?.jl != true {
                    if seen.insert(x.domId).inserted { roots.append((depth, x)) }
                }
            }
            for (_, r) in roots.sorted(by: { $0.0 < $1.0 }) { try layoutRoot(r) }
        }
    }

    /// ページに置かれた jl/jm の部品を、ページでの大きさで measure → layout
    func layoutRoot(_ v: VMView) throws {
        let (lw, lh, _, _) = lpOfView(v)
        var W: Int32, H: Int32, PW: Int32, PH: Int32
        if let hook = measureHook {
            guard let b = hook(v.domId, -1, -1) else { return }   // 画面に出ていない
            (W, H) = b
            if let p = v.parent, let pb = hook(p.domId, -1, -1) { (PW, PH) = (pb.0 - p.pad[0] - p.pad[2], pb.1 - p.pad[1] - p.pad[3]) } else { (PW, PH) = (W, H) }
            if W <= 0 && (lw != -2 || PW <= 0) { return }
        } else {
            W = lw > 0 ? lw : v.width > 0 ? v.width : 720; H = lh > 0 ? lh : v.height > 0 ? v.height : 1280
            PW = W; PH = H
        }
        // 親もページで wrap_content のときは、親の大きさは子で決まる → 制限なし（UNSPECIFIED）で測る
        let (pw, ph, _, _) = v.parent.map { lpOfView($0) } ?? (-1, -1, [], -1)
        let ws = lw == -2 ? (pw == -2 && measureHook != nil ? VM.makeSpec(0, 0) : VM.makeSpec(PW, VM.AT_MOST)) : VM.makeSpec(W, VM.EXACTLY)
        let hs = lh == -2 ? (ph == -2 && measureHook != nil ? VM.makeSpec(0, 0) : VM.makeSpec(PH, VM.AT_MOST)) : VM.makeSpec(H, VM.EXACTLY)
        try measureView(v, ws, hs)
        let mw = v.mw & 0xffffff, mh = v.mh & 0xffffff
        try layoutView(v, 0, 0, mw, mh)
        if lw == -2 || lh == -2 { android.emit("p", String(v.domId), "msize", "\(mw),\(mh)") }
    }

    // MARK: LayoutParams をアプリの部品に合わせる

    func fillLp(_ o: VMObject, from v: VMView) {
        guard let x = v.xmlLp, o.fp.count >= 2 else { return }
        func px(_ f: Float) -> Int64 { f < 0 ? Int64(f) : Int64((f * 2).rounded()) }
        o.fp[0] = px(x[0]); o.fp[1] = px(x[1])
        if o.fp.count >= 6 && isMarginLp(o) { for k in 0..<4 { o.fp[2 + k] = Int64((x[3 + k] * 2).rounded()) } }
    }

    /// 親がアプリの部品で、自分の LayoutParams を作る（generateDefaultLayoutParams）なら、それを使う
    func appLp(for c: VMView, in p: VMView) throws -> VMObject? {
        guard let m = p.cls.findVirtual("generateDefaultLayoutParams()Landroid/view/ViewGroup$LayoutParams;"), isAppCode(m) else { return nil }
        try invoke(m, args: [.ref(p)])
        guard let o = retR else { return nil }
        fillLp(o, from: c)
        return o
    }

    /// addView のとき、親の決まりに合わない LayoutParams を取りかえる（checkLayoutParams・generateLayoutParams）
    func fixLp(_ p: VMView, _ lp: VMObject) throws -> VMObject {
        guard let chk = p.cls.findVirtual("checkLayoutParams(Landroid/view/ViewGroup$LayoutParams;)Z"), isAppCode(chk) else { return lp }
        try invoke(chk, args: [.ref(p), .ref(lp)])
        if retP != 0 { return lp }
        guard let g = p.cls.findVirtual("generateLayoutParams(Landroid/view/ViewGroup$LayoutParams;)Landroid/view/ViewGroup$LayoutParams;") else { return lp }
        try invoke(g, args: [.ref(p), .ref(lp)])
        return retR ?? lp
    }

    /// XML から作るとき、親がアプリの部品なら generateLayoutParams(AttributeSet) で作る
    func xmlLp(for v: VMView, in p: VMView, attrs: () throws -> VMObject) throws {
        guard realLayout, let m = p.cls.findVirtual("generateLayoutParams(Landroid/util/AttributeSet;)Landroid/view/ViewGroup$LayoutParams;"), isAppCode(m) else { return }
        android.curLp = v.xmlLp
        defer { android.curLp = nil }
        try invoke(m, args: [.ref(p), .ref(try attrs())])
        if let o = retR { fillLp(o, from: v); v.layoutParams = o }
    }
}

extension VM {
    /// Android の部品（android.*）に無いメソッドを、何もしない仮のメソッドにする（Wine の stub と同じ考え）。
    /// 戻り値は 0・false・null。知らせは 1 回だけ出す
    func stubMethod(_ c: VMClass, _ key: String) -> VMMethod? {
        guard realLayout else { return nil }
        var k: VMClass? = c
        while let x = k, let d = x.dex, d !== frameworkDex { k = x.superClass }
        guard let owner = k, owner.name.hasPrefix("Landroid/"), !owner.isInterface else { return nil }
        let name = String(key[..<(key.firstIndex(of: "(") ?? key.endIndex)])
        let desc = String(key[(key.firstIndex(of: "(") ?? key.endIndex)...])
        guard !name.hasPrefix("<") else { return nil }
        warnOnce("仮のメソッド（何もしない）: \(owner.name)->\(key)")
        let m = VMMethod(name: name, desc: desc, owner: owner, access: 0x0101, code: nil, native: { vm, _ in vm.retP = 0; vm.retR = nil }, dex: nil)
        owner.methods[key] = m
        for cl in classes.values { cl.virtualCache[key] = nil }
        return m
    }
}

extension Builtins {
    private static func lv(_ vm: VM, _ a: Int) -> VMView { vm.aR(a, 0) as! VMView }

    /// View の中身の最後に入れる（前の仮のものを上書きする）
    static func layoutViewMethods(_ b: ClassBuilder) {
        let V = "Landroid/view/View;"
        b.method("measure", "(II)V") { vm, a in try vm.measureView(lv(vm, a), vm.aI(a, 1), vm.aI(a, 2)) }
        b.method("onMeasure", "(II)V") { vm, a in try vm.builtinMeasure(lv(vm, a), vm.aI(a, 1), vm.aI(a, 2)) }
        b.method("setMeasuredDimension", "(II)V") { vm, a in let v = lv(vm, a); v.mw = vm.aI(a, 1); v.mh = vm.aI(a, 2) }
        b.method("layout", "(IIII)V") { vm, a in try vm.layoutView(lv(vm, a), vm.aI(a, 1), vm.aI(a, 2), vm.aI(a, 3), vm.aI(a, 4)) }
        b.method("onLayout", "(ZIIII)V") { _, _ in }
        b.method("requestLayout", "()V") { vm, a in vm.requestLayout(lv(vm, a)) }
        b.method("forceLayout", "()V") { vm, a in lv(vm, a).layoutReq = true }
        b.method("isLayoutRequested", "()Z") { vm, a in vm.ret(lv(vm, a).layoutReq) }
        b.method("isInLayout", "()Z") { vm, _ in vm.ret(vm.androidEnv?.inLayout ?? false) }
        b.method("isLaidOut", "()Z") { vm, a in vm.ret(lv(vm, a).laidOut) }
        b.method("getMeasuredWidth", "()I") { vm, a in let v = lv(vm, a); vm.ret(v.mw & 0xffffff) }
        b.method("getMeasuredHeight", "()I") { vm, a in let v = lv(vm, a); vm.ret(v.mh & 0xffffff) }
        b.method("getMeasuredWidthAndState", "()I") { vm, a in vm.ret(lv(vm, a).mw) }
        b.method("getMeasuredHeightAndState", "()I") { vm, a in vm.ret(lv(vm, a).mh) }
        b.method("getMeasuredState", "()I") { vm, a in
            let v = lv(vm, a); vm.ret((v.mw & Int32(bitPattern: 0xff00_0000)) | ((v.mh >> 16) & 0xff00))
        }
        b.method("getWidth", "()I") { vm, a in vm.ret(vm.curSize(lv(vm, a)).0) }
        b.method("getHeight", "()I") { vm, a in vm.ret(vm.curSize(lv(vm, a)).1) }
        b.method("getLeft", "()I") { vm, a in vm.ret(lv(vm, a).left) }
        b.method("getTop", "()I") { vm, a in vm.ret(lv(vm, a).top) }
        b.method("getRight", "()I") { vm, a in let v = lv(vm, a); vm.ret(v.laidOut ? v.right : vm.curSize(v).0) }
        b.method("getBottom", "()I") { vm, a in let v = lv(vm, a); vm.ret(v.laidOut ? v.bottom : vm.curSize(v).1) }
        b.method("getX", "()F") { vm, a in let v = lv(vm, a); vm.ret(Float(v.left) + v.tx) }
        b.method("getY", "()F") { vm, a in let v = lv(vm, a); vm.ret(Float(v.top) + v.ty) }
        for (n, k) in [("setLeft", 0), ("setTop", 1), ("setRight", 2), ("setBottom", 3)] {
            b.method(n, "(I)V") { vm, a in
                let v = lv(vm, a), x = vm.aI(a, 1)
                switch k { case 0: v.left = x; case 1: v.top = x; case 2: v.right = x; default: v.bottom = x }
                v.width = v.right - v.left; v.height = v.bottom - v.top
                vm.emitPos(v)
            }
        }
        b.method("setLeftTopRightBottom", "(IIII)V") { vm, a in
            let v = lv(vm, a); v.left = vm.aI(a, 1); v.top = vm.aI(a, 2); v.right = vm.aI(a, 3); v.bottom = vm.aI(a, 4)
            v.width = v.right - v.left; v.height = v.bottom - v.top
            vm.emitPos(v)
        }
        b.method("offsetTopAndBottom", "(I)V") { vm, a in let v = lv(vm, a), d = vm.aI(a, 1); v.top += d; v.bottom += d; vm.emitPos(v) }
        b.method("offsetLeftAndRight", "(I)V") { vm, a in let v = lv(vm, a), d = vm.aI(a, 1); v.left += d; v.right += d; vm.emitPos(v) }
        // scrollTo: 子を見せる場所をずらす（ViewPager はこれで今のページを見せる）
        func scroll(_ vm: VM, _ v: VMView, _ x: Int32, _ y: Int32) throws {
            if x == v.sx && y == v.sy { return }
            let ox = v.sx, oy = v.sy
            v.sx = x; v.sy = y
            vm.android.emit("p", String(v.domId), "scr", "\(x),\(y)")
            if let m = v.cls.findVirtual("onScrollChanged(IIII)V"), m.code != nil {
                try vm.invokeVirtual(v, "onScrollChanged(IIII)V", args: [.int(Int64(x)), .int(Int64(y)), .int(Int64(ox)), .int(Int64(oy))])
            }
        }
        b.method("scrollTo", "(II)V") { vm, a in try scroll(vm, lv(vm, a), vm.aI(a, 1), vm.aI(a, 2)) }
        b.method("scrollBy", "(II)V") { vm, a in let v = lv(vm, a); try scroll(vm, v, v.sx + vm.aI(a, 1), v.sy + vm.aI(a, 2)) }
        b.method("setScrollX", "(I)V") { vm, a in let v = lv(vm, a); try scroll(vm, v, vm.aI(a, 1), v.sy) }
        b.method("setScrollY", "(I)V") { vm, a in let v = lv(vm, a); try scroll(vm, v, v.sx, vm.aI(a, 1)) }
        b.method("getScrollX", "()I") { vm, a in vm.ret(lv(vm, a).sx) }
        b.method("getScrollY", "()I") { vm, a in vm.ret(lv(vm, a).sy) }
        b.method("onScrollChanged", "(IIII)V") { _, _ in }
        func tr(_ vm: VM, _ v: VMView) { vm.android.emit("p", String(v.domId), "tr", "\(v.tx),\(v.ty)") }
        b.method("setTranslationX", "(F)V") { vm, a in let v = lv(vm, a); v.tx = vm.aF(a, 1); tr(vm, v) }
        b.method("setTranslationY", "(F)V") { vm, a in let v = lv(vm, a); v.ty = vm.aF(a, 1); tr(vm, v) }
        b.method("setX", "(F)V") { vm, a in let v = lv(vm, a); v.tx = vm.aF(a, 1) - Float(v.left); tr(vm, v) }
        b.method("setY", "(F)V") { vm, a in let v = lv(vm, a); v.ty = vm.aF(a, 1) - Float(v.top); tr(vm, v) }
        b.method("getTranslationX", "()F") { vm, a in vm.ret(lv(vm, a).tx) }
        b.method("getTranslationY", "()F") { vm, a in vm.ret(lv(vm, a).ty) }
        b.method("getPaddingLeft", "()I") { vm, a in vm.ret(lv(vm, a).pad[0]) }
        b.method("getPaddingTop", "()I") { vm, a in vm.ret(lv(vm, a).pad[1]) }
        b.method("getPaddingRight", "()I") { vm, a in vm.ret(lv(vm, a).pad[2]) }
        b.method("getPaddingBottom", "()I") { vm, a in vm.ret(lv(vm, a).pad[3]) }
        b.method("getPaddingStart", "()I") { vm, a in vm.ret(lv(vm, a).pad[0]) }
        b.method("getPaddingEnd", "()I") { vm, a in vm.ret(lv(vm, a).pad[2]) }
        b.method("setPaddingRelative", "(IIII)V") { vm, a in
            let v = lv(vm, a); v.pad = (1...4).map { vm.aI(a, $0) }; vm.requestLayout(v)
            vm.android.emit("p", String(v.domId), "pad", v.pad.map { String(Float($0) / 2) }.joined(separator: ","))
        }
        b.method("setMinimumWidth", "(I)V") { vm, a in lv(vm, a).minW = vm.aI(a, 1) }
        b.method("setMinimumHeight", "(I)V") { vm, a in lv(vm, a).minH = vm.aI(a, 1) }
        b.method("getMinimumWidth", "()I") { vm, a in vm.ret(lv(vm, a).minW) }
        b.method("getMinimumHeight", "()I") { vm, a in vm.ret(lv(vm, a).minH) }
        b.method("getSuggestedMinimumWidth", "()I") { vm, a in vm.ret(lv(vm, a).minW) }
        b.method("getSuggestedMinimumHeight", "()I") { vm, a in vm.ret(lv(vm, a).minH) }
        b.staticMethod("getDefaultSize", "(II)I") { vm, a in vm.ret(VM.defaultSize(vm.aI(a, 0), vm.aI(a, 1))) }
        b.staticMethod("resolveSize", "(II)I") { vm, a in vm.ret(VM.resolveSizeAndState(vm.aI(a, 0), vm.aI(a, 1), 0) & 0xffffff) }
        b.staticMethod("resolveSizeAndState", "(III)I") { vm, a in vm.ret(VM.resolveSizeAndState(vm.aI(a, 0), vm.aI(a, 1), vm.aI(a, 2))) }
        b.staticMethod("combineMeasuredStates", "(II)I") { vm, a in vm.ret(vm.aI(a, 0) | vm.aI(a, 1)) }
        b.method("getLocationInWindow", "([I)V") { vm, a in try loc(vm, a) }
        b.method("getLocationOnScreen", "([I)V") { vm, a in try loc(vm, a) }
        b.method("getHitRect", "(Landroid/graphics/Rect;)V") { vm, a in
            let v = lv(vm, a), (w, h) = vm.curSize(v)
            setRect(vm, vm.aR(a, 1), v.left, v.top, v.left + w, v.top + h)
        }
        b.method("getDrawingRect", "(Landroid/graphics/Rect;)V") { vm, a in
            let (w, h) = vm.curSize(lv(vm, a))
            setRect(vm, vm.aR(a, 1), 0, 0, w, h)
        }
        b.method("getLocalVisibleRect", "(Landroid/graphics/Rect;)Z") { vm, a in
            let (w, h) = vm.curSize(lv(vm, a))
            setRect(vm, vm.aR(a, 1), 0, 0, w, h)
            vm.ret(w > 0 && h > 0)
        }
        _ = V
    }

    private static func setRect(_ vm: VM, _ r: VMObject?, _ l: Int32, _ t: Int32, _ rr: Int32, _ b: Int32) {
        guard let r = r else { return }
        vm.setFieldI(r, "left", l); vm.setFieldI(r, "top", t); vm.setFieldI(r, "right", rr); vm.setFieldI(r, "bottom", b)
    }

    /// 画面の中の場所（Java で置いた部品だけ足し合わせる）
    private static func loc(_ vm: VM, _ a: Int) throws {
        guard let arr = vm.aR(a, 1) as? VMArray else { return }
        var x: Int32 = 0, y: Int32 = 0
        var c: VMView? = lv(vm, a)
        while let v = c { if v.laidOut { x += v.left + Int32(v.tx); y += v.top + Int32(v.ty) }; c = v.parent }
        if arr.count >= 2 { arr.p[0] = Int64(x); arr.p[1] = Int64(y) }
    }

    /// ViewGroup の中身の最後に入れる
    static func layoutGroupMethods(_ b: ClassBuilder) {
        let V = "Landroid/view/View;"
        b.method("onLayout", "(ZIIII)V") { vm, a in try vm.groupLayout(lv(vm, a)) }
        b.method("measureChild", "(\(V)II)V") { vm, a in
            let p = lv(vm, a)
            guard let c = vm.aR(a, 1) as? VMView else { return }
            let (lw, lh, _, _) = vm.lpOfView(c)
            try vm.measureView(c, VM.childSpec(vm.aI(a, 2), p.pad[0] + p.pad[2], lw), VM.childSpec(vm.aI(a, 3), p.pad[1] + p.pad[3], lh))
        }
        b.method("measureChildWithMargins", "(\(V)IIII)V") { vm, a in
            let p = lv(vm, a)
            guard let c = vm.aR(a, 1) as? VMView else { return }
            let (lw, lh, m, _) = vm.lpOfView(c)
            try vm.measureView(c, VM.childSpec(vm.aI(a, 2), p.pad[0] + p.pad[2] + m[0] + m[2] + vm.aI(a, 3), lw),
                               VM.childSpec(vm.aI(a, 4), p.pad[1] + p.pad[3] + m[1] + m[3] + vm.aI(a, 5), lh))
        }
        b.method("measureChildren", "(II)V") { vm, a in
            let p = lv(vm, a)
            for c in p.children where c.visibility != 8 {
                let (lw, lh, _, _) = vm.lpOfView(c)
                try vm.measureView(c, VM.childSpec(vm.aI(a, 1), p.pad[0] + p.pad[2], lw), VM.childSpec(vm.aI(a, 2), p.pad[1] + p.pad[3], lh))
            }
        }
        b.staticMethod("getChildMeasureSpec", "(III)I") { vm, a in vm.ret(VM.childSpec(vm.aI(a, 0), vm.aI(a, 1), vm.aI(a, 2))) }
        let LP = "Landroid/view/ViewGroup$LayoutParams;"
        b.method("generateDefaultLayoutParams", "()\(LP)") { vm, a in
            let o = vm.newObject(try vm.findClass("Landroid/view/ViewGroup$MarginLayoutParams;"))
            let full = lv(vm, a).kind == "FrameLayout"
            o.fp[0] = full ? -1 : -2; o.fp[1] = full ? -1 : -2
            vm.ret(o)
        }
        b.method("generateLayoutParams", "(\(LP))\(LP)") { vm, a in vm.ret(vm.aR(a, 1)) }
        b.method("generateLayoutParams", "(Landroid/util/AttributeSet;)\(LP)") { vm, a in
            let o = vm.newObject(try vm.findClass("Landroid/view/ViewGroup$MarginLayoutParams;"))
            o.fp[0] = -2; o.fp[1] = -2
            vm.ret(o)
        }
        b.method("checkLayoutParams", "(\(LP))Z") { vm, a in vm.ret(vm.aR(a, 1) != nil) }
    }

    /// LayoutParams の作り方を増やす（アプリの LayoutParams の super(...) から呼ばれる）
    static func layoutParamsCtors(_ vm: VM) {
        let LP = "Landroid/view/ViewGroup$LayoutParams;", MLP = "Landroid/view/ViewGroup$MarginLayoutParams;"
        let fromXml: NativeFn = { vm, a in
            let o = vm.aR(a, 0)!
            o.fp[0] = -2; o.fp[1] = -2
            if let x = vm.androidEnv?.curLp {
                func px(_ f: Float) -> Int64 { f < 0 ? Int64(f) : Int64((f * 2).rounded()) }
                o.fp[0] = px(x[0]); o.fp[1] = px(x[1])
                if o.fp.count >= 6 && vm.isMarginLp(o) { for k in 0..<4 { o.fp[2 + k] = Int64((x[3 + k] * 2).rounded()) } }
                if o.fp.count >= 8 && vm.isBuiltinLp(o) { o.fp[6] = Int64(Float(x[2]).bitPattern); o.fp[7] = Int64(Int32(x[7])) }
            }
        }
        let copy: NativeFn = { vm, a in
            let o = vm.aR(a, 0)!
            guard let s = vm.aR(a, 1) else { return }
            o.fp[0] = s.fp[0]; o.fp[1] = s.fp[1]
            if o.fp.count >= 6 && vm.isMarginLp(o) && s.fp.count >= 6 && vm.isMarginLp(s) { for k in 2..<6 { o.fp[k] = s.fp[k] } }
            if o.fp.count >= 8 && vm.isBuiltinLp(o) {
                o.fp[7] = -1
                if s.fp.count >= 8 && vm.isBuiltinLp(s) { o.fp[6] = s.fp[6]; o.fp[7] = s.fp[7] }
            }
        }
        let wh: NativeFn = { vm, a in
            let o = vm.aR(a, 0)!; o.fp[0] = vm.aJ(a, 1); o.fp[1] = vm.aJ(a, 2)
            if o.fp.count >= 8 && vm.isBuiltinLp(o) { o.fp[7] = -1 }
        }
        for cn in [LP, MLP, "Landroid/widget/LinearLayout$LayoutParams;", "Landroid/widget/FrameLayout$LayoutParams;"] {
            guard let c = vm.classes[cn] else { continue }
            func add(_ n: String, _ d: String, _ f: @escaping NativeFn) {
                if c.methods[n + d] == nil { c.methods[n + d] = VMMethod(name: n, desc: d, owner: c, access: 0x0101, code: nil, native: f, dex: nil) }
            }
            add("<init>", "(Landroid/content/Context;Landroid/util/AttributeSet;)V", fromXml)
            add("<init>", "(\(LP))V", copy)
            add("<init>", "(II)V", wh)
            if cn != LP { add("<init>", "(\(MLP))V", copy) }
            if cn.hasPrefix("Landroid/widget/") { add("<init>", "(Landroid/widget/\(cn.contains("Linear") ? "LinearLayout" : "FrameLayout")$LayoutParams;)V", copy) }
        }
        if let c = vm.classes[MLP] {
            func add(_ n: String, _ d: String, _ f: @escaping NativeFn) {
                if c.methods[n + d] == nil { c.methods[n + d] = VMMethod(name: n, desc: d, owner: c, access: 0x0101, code: nil, native: f, dex: nil) }
            }
            add("getMarginStart", "()I") { vm, a in vm.ret(Int32(truncatingIfNeeded: vm.aR(a, 0)!.fp[2])) }
            add("getMarginEnd", "()I") { vm, a in vm.ret(Int32(truncatingIfNeeded: vm.aR(a, 0)!.fp[4])) }
            add("setMarginStart", "(I)V") { vm, a in vm.aR(a, 0)!.fp[2] = vm.aJ(a, 1) }
            add("setMarginEnd", "(I)V") { vm, a in vm.aR(a, 0)!.fp[4] = vm.aJ(a, 1) }
            add("isMarginRelative", "()Z") { vm, _ in vm.ret(false) }
            add("getLayoutDirection", "()I") { vm, _ in vm.ret(Int32(0)) }
            add("setLayoutDirection", "(I)V") { _, _ in }
            add("resolveLayoutDirection", "(I)V") { _, _ in }
        }
        if let c = vm.classes[LP] {
            if c.methods["resolveLayoutDirection(I)V"] == nil {
                c.methods["resolveLayoutDirection(I)V"] = VMMethod(name: "resolveLayoutDirection", desc: "(I)V", owner: c, access: 0x0101, code: nil, native: { _, _ in }, dex: nil)
            }
        }
        _ = vm
    }

    /// View$MeasureSpec
    static func installMeasureSpec(_ vm: VM) {
        vm.defineClass("Landroid/view/View$MeasureSpec;") { b in
            b.staticMethod("makeMeasureSpec", "(II)I") { vm, a in vm.ret(VM.makeSpec(vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("makeSafeMeasureSpec", "(II)I") { vm, a in vm.ret(vm.aI(a, 1) == 0 ? 0 : VM.makeSpec(vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("getMode", "(I)I") { vm, a in vm.ret(vm.aI(a, 0) & VM.MODE_MASK) }
            b.staticMethod("getSize", "(I)I") { vm, a in vm.ret(vm.aI(a, 0) & VM.SIZE_MASK) }
            b.staticMethod("toString", "(I)Ljava/lang/String;") { vm, a in
                let s = vm.aI(a, 0), m = s & VM.MODE_MASK
                vm.ret(vm.str("MeasureSpec: " + (m == VM.EXACTLY ? "EXACTLY " : m == VM.AT_MOST ? "AT_MOST " : "UNSPECIFIED ") + String(s & VM.SIZE_MASK)))
            }
        }
    }
}
