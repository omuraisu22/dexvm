// RealRegion.swift — android.graphics.Region の native（本物では Skia の SkRegion）
// 重ならない長方形の集まり。組み合わせ（op）は、全部の辺で区切ったます目ごとに決めてからまとめる。

final class SRegion: Equatable {
    var rects: [(Int32, Int32, Int32, Int32)] = []
    init() {}
    init(_ r: (Int32, Int32, Int32, Int32)) { set(r) }
    static func == (a: SRegion, b: SRegion) -> Bool {
        a.rects.count == b.rects.count && zip(a.rects, b.rects).allSatisfy { $0 == $1 }
    }
    func set(_ r: (Int32, Int32, Int32, Int32)) { rects = (r.2 > r.0 && r.3 > r.1) ? [r] : [] }
    var isEmpty: Bool { rects.isEmpty }
    var bounds: (Int32, Int32, Int32, Int32) {
        guard let f = rects.first else { return (0, 0, 0, 0) }
        return rects.reduce(f) { (min($0.0, $1.0), min($0.1, $1.1), max($0.2, $1.2), max($0.3, $1.3)) }
    }
    func contains(_ x: Int32, _ y: Int32) -> Bool { rects.contains { x >= $0.0 && x < $0.2 && y >= $0.1 && y < $0.3 } }

    /// Region.Op: 0 DIFFERENCE・1 INTERSECT・2 UNION・3 XOR・4 REVERSE_DIFFERENCE・5 REPLACE
    static func op(_ a: SRegion, _ b: SRegion, _ op: Int32) -> SRegion {
        if op == 5 { let r = SRegion(); r.rects = b.rects; return r }
        var xs = Set<Int32>(), ys = Set<Int32>()
        for r in a.rects + b.rects { xs.insert(r.0); xs.insert(r.2); ys.insert(r.1); ys.insert(r.3) }
        let X = xs.sorted(), Y = ys.sorted()
        let out = SRegion()
        guard X.count > 1, Y.count > 1 else { return out }
        var prevRow: [(Int32, Int32)] = []
        var open: [Int: (Int32, Int32, Int32)] = [:]   // 横の区間 → 始まりの y
        var rows: [(Int32, Int32, [(Int32, Int32)])] = []
        for j in 0..<(Y.count - 1) {
            let y0 = Y[j], y1 = Y[j + 1]
            var spans: [(Int32, Int32)] = []
            var cur: Int32? = nil
            for i in 0..<(X.count - 1) {
                let cx = X[i], cy = y0
                let inA = a.contains(cx, cy), inB = b.contains(cx, cy)
                let on: Bool
                switch op {
                case 0: on = inA && !inB
                case 1: on = inA && inB
                case 2: on = inA || inB
                case 3: on = inA != inB
                default: on = inB && !inA
                }
                if on { if cur == nil { cur = X[i] } } else if let s = cur { spans.append((s, X[i])); cur = nil }
            }
            if let s = cur { spans.append((s, X[X.count - 1])) }
            rows.append((y0, y1, spans))
        }
        _ = prevRow; _ = open
        // 同じ横の区間が続く行はまとめる（Skia の帯と同じ形）
        var i = 0
        while i < rows.count {
            var k = i
            while k + 1 < rows.count && rows[k + 1].0 == rows[k].1 && rows[k + 1].2.elementsEqual(rows[i].2, by: { $0 == $1 }) { k += 1 }
            for s in rows[i].2 { out.rects.append((s.0, rows[i].0, s.1, rows[k].1)) }
            i = k + 1
        }
        return out
    }
}

extension RealGfx {
    static func region(_ h: Int64) -> SRegion { handles[h] as? SRegion ?? SRegion() }
}

extension VM {
    func installRealRegion() {
        let RG = "Landroid/graphics/Region;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[RG, default: [:]][sig] = f }
        func R(_ vm: VM, _ a: Int) -> SRegion { RealGfx.region(vm.aJ(a, 0)) }
        /// インスタンスのメソッド: this.mNativeRegion
        func Me(_ vm: VM, _ o: VMObject?) -> SRegion {
            guard let o = o, let f = o.cls.findField("mNativeRegion") else { return SRegion() }
            return RealGfx.region(o.fp[f.slot])
        }
        func rectOf(_ vm: VM, _ o: VMObject) -> (Int32, Int32, Int32, Int32) {
            (vm.fieldI(o, "left"), vm.fieldI(o, "top"), vm.fieldI(o, "right"), vm.fieldI(o, "bottom"))
        }
        func setRect(_ vm: VM, _ o: VMObject?, _ r: (Int32, Int32, Int32, Int32)) {
            guard let o = o else { return }
            vm.setFieldI(o, "left", r.0); vm.setFieldI(o, "top", r.1); vm.setFieldI(o, "right", r.2); vm.setFieldI(o, "bottom", r.3)
        }
        n("nativeConstructor()J") { vm, _ in vm.ret(RealGfx.newHandle(SRegion())) }
        n("nativeDestructor(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n("nativeEquals(JJ)Z") { vm, a in vm.ret(R(vm, a) == RealGfx.region(vm.aJ(a, 2))) }
        n("nativeSetRegion(JJ)V") { vm, a in R(vm, a).rects = RealGfx.region(vm.aJ(a, 2)).rects }
        n("nativeSetRect(JIIII)Z") { vm, a in let r = R(vm, a); r.set((vm.aI(a, 2), vm.aI(a, 3), vm.aI(a, 4), vm.aI(a, 5))); vm.ret(!r.isEmpty) }
        n("nativeSetPath(JJJ)Z") { vm, a in
            let r = R(vm, a), p = RealGfx.path(vm.aJ(a, 2)), clip = RealGfx.region(vm.aJ(a, 4))
            let b = p.asRect() ?? p.bounds
            let pr = SRegion((Int32(b.0.rounded()), Int32(b.1.rounded()), Int32(b.2.rounded()), Int32(b.3.rounded())))
            r.rects = SRegion.op(pr, clip, 1).rects
            vm.ret(!r.isEmpty)
        }
        n("nativeGetBounds(JLandroid/graphics/Rect;)Z") { vm, a in let r = R(vm, a); setRect(vm, vm.aR(a, 2), r.bounds); vm.ret(!r.isEmpty) }
        n("nativeGetBoundaryPath(JJ)Z") { vm, a in
            let r = R(vm, a), p = RealGfx.path(vm.aJ(a, 2))
            p.reset()
            for x in r.rects { p.addRect(Float(x.0), Float(x.1), Float(x.2), Float(x.3), ccw: false) }
            vm.ret(!r.isEmpty)
        }
        // nativeOp(dst, l, t, r, b, op)・nativeOp(dst, region1, region2, op)・nativeOp(dst, Rect, region, op)
        n("nativeOp(JIIIII)Z") { vm, a in
            let d = R(vm, a)
            d.rects = SRegion.op(d, SRegion((vm.aI(a, 2), vm.aI(a, 3), vm.aI(a, 4), vm.aI(a, 5))), vm.aI(a, 6)).rects
            vm.ret(!d.isEmpty)
        }
        n("nativeOp(JJJI)Z") { vm, a in
            let d = R(vm, a)
            d.rects = SRegion.op(RealGfx.region(vm.aJ(a, 2)), RealGfx.region(vm.aJ(a, 4)), vm.aI(a, 6)).rects
            vm.ret(!d.isEmpty)
        }
        n("nativeOp(JLandroid/graphics/Rect;JI)Z") { vm, a in
            let d = R(vm, a)
            d.rects = SRegion.op(SRegion(rectOf(vm, try vm.nn(vm.aR(a, 2)))), RealGfx.region(vm.aJ(a, 3)), vm.aI(a, 5)).rects
            vm.ret(!d.isEmpty)
        }
        n("nativeToString(J)Ljava/lang/String;") { vm, a in
            let r = R(vm, a)
            var s = "SkRegion("
            for x in r.rects { s += "(\(x.0),\(x.1),\(x.2),\(x.3))" }
            vm.ret(s + ")")
        }
        // Parcel: 長方形の数と、left・top・right・bottom
        n("nativeWriteToParcel(JLandroid/os/Parcel;)Z") { vm, a in
            let r = R(vm, a), p = try vm.nn(vm.aR(a, 2))
            try vm.invokeVirtual(p, "writeInt(I)V", args: [.int(Int64(r.rects.count))])
            for x in r.rects { for v in [x.0, x.1, x.2, x.3] { try vm.invokeVirtual(p, "writeInt(I)V", args: [.int(Int64(v))]) } }
            vm.ret(true)
        }
        n("nativeCreateFromParcel(Landroid/os/Parcel;)J") { vm, a in
            let p = try vm.nn(vm.aR(a, 0))
            func rd() throws -> Int32 { try vm.invokeVirtual(p, "readInt()I", args: []); return Int32(truncatingIfNeeded: vm.retP) }
            let r = SRegion()
            let n = try rd()
            for _ in 0..<max(0, n) { r.rects.append((try rd(), try rd(), try rd(), try rd())) }
            vm.ret(RealGfx.newHandle(r))
        }
        // インスタンスのメソッド（this が 0 番）
        n("contains(II)Z") { vm, a in vm.ret(Me(vm, vm.aR(a, 0)).contains(vm.aI(a, 1), vm.aI(a, 2))) }
        n("isEmpty()Z") { vm, a in vm.ret(Me(vm, vm.aR(a, 0)).isEmpty) }
        n("isRect()Z") { vm, a in vm.ret(Me(vm, vm.aR(a, 0)).rects.count == 1) }
        n("isComplex()Z") { vm, a in vm.ret(Me(vm, vm.aR(a, 0)).rects.count > 1) }
        n("quickContains(IIII)Z") { vm, a in
            let r = Me(vm, vm.aR(a, 0))
            guard r.rects.count == 1 else { vm.ret(false); return }
            let b = r.rects[0]
            vm.ret(vm.aI(a, 1) >= b.0 && vm.aI(a, 2) >= b.1 && vm.aI(a, 3) <= b.2 && vm.aI(a, 4) <= b.3)
        }
        n("quickReject(IIII)Z") { vm, a in
            let r = Me(vm, vm.aR(a, 0)), b = r.bounds
            vm.ret(r.isEmpty || vm.aI(a, 3) <= b.0 || vm.aI(a, 1) >= b.2 || vm.aI(a, 4) <= b.1 || vm.aI(a, 2) >= b.3)
        }
        n("quickReject(Landroid/graphics/Region;)Z") { vm, a in
            let r = Me(vm, vm.aR(a, 0)), o = Me(vm, vm.aR(a, 1))
            vm.ret(SRegion.op(r, o, 1).isEmpty)
        }
        n("translate(IILandroid/graphics/Region;)V") { vm, a in
            let r = Me(vm, vm.aR(a, 0)), dx = vm.aI(a, 1), dy = vm.aI(a, 2)
            let moved = r.rects.map { ($0.0 + dx, $0.1 + dy, $0.2 + dx, $0.3 + dy) }
            if let dst = vm.aR(a, 3) { Me(vm, dst).rects = moved } else { r.rects = moved }
        }
        n("scale(FLandroid/graphics/Region;)V") { vm, a in
            let r = Me(vm, vm.aR(a, 0)), s = vm.aF(a, 1)
            let sc = r.rects.map { (Int32((Float($0.0) * s).rounded()), Int32((Float($0.1) * s).rounded()), Int32((Float($0.2) * s).rounded()), Int32((Float($0.3) * s).rounded())) }
            if let dst = vm.aR(a, 2) { Me(vm, dst).rects = sc } else { r.rects = sc }
        }
        // RegionIterator
        let RI = "Landroid/graphics/RegionIterator;"
        natives[RI, default: [:]]["nativeConstructor(J)J"] = { vm, a in vm.ret(RealGfx.newHandle(RegionIter(RealGfx.region(vm.aJ(a, 0))))) }
        natives[RI, default: [:]]["nativeDestructor(J)V"] = { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        natives[RI, default: [:]]["nativeNext(JLandroid/graphics/Rect;)Z"] = { vm, a in
            guard let it = RealGfx.handles[vm.aJ(a, 0)] as? RegionIter, it.i < it.rects.count else { vm.ret(false); return }
            setRect(vm, vm.aR(a, 2), it.rects[it.i]); it.i += 1; vm.ret(true)
        }
    }
}

final class RegionIter {
    let rects: [(Int32, Int32, Int32, Int32)]
    var i = 0
    init(_ r: SRegion) { rects = r.rects }
}
