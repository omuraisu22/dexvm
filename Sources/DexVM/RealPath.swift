// RealPath.swift — android.graphics.Path・PathMeasure・PathIterator の native（本物では Skia の SkPath・SkPathMeasure）

#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

final class SkPath {
    enum Verb: UInt8 { case move = 0, line = 1, quad = 2, conic = 3, cubic = 4, close = 5 }
    var verbs: [Verb] = []
    var pts: [(Float, Float)] = []
    var weights: [Float] = []
    var fillType: Int32 = 0           // WINDING・EVEN_ODD・INVERSE_WINDING・INVERSE_EVEN_ODD
    var gen: Int32 = 1
    var lastMoveIndex = -1
    init() {}
    func copy() -> SkPath { let p = SkPath(); p.set(self); return p }
    func set(_ o: SkPath) { verbs = o.verbs; pts = o.pts; weights = o.weights; fillType = o.fillType; lastMoveIndex = o.lastMoveIndex; gen += 1 }
    func reset() { verbs = []; pts = []; weights = []; lastMoveIndex = -1; gen += 1 }

    var last: (Float, Float) { pts.last ?? (0, 0) }
    /// 線を足す前に、閉じた後なら最後の moveTo の点から始める
    func injectMove() {
        if verbs.isEmpty { moveTo(0, 0); return }
        if verbs.last == .close { let p = lastMoveIndex >= 0 ? pts[lastMoveIndex] : (0, 0); moveTo(p.0, p.1) }
    }
    func moveTo(_ x: Float, _ y: Float) { lastMoveIndex = pts.count; verbs.append(.move); pts.append((x, y)); gen += 1 }
    func lineTo(_ x: Float, _ y: Float) { injectMove(); verbs.append(.line); pts.append((x, y)); gen += 1 }
    func quadTo(_ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float) { injectMove(); verbs.append(.quad); pts += [(x1, y1), (x2, y2)]; gen += 1 }
    func conicTo(_ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float, _ w: Float) {
        if !(w > 0) { lineTo(x2, y2); return }
        if w == 1 { quadTo(x1, y1, x2, y2); return }
        injectMove(); verbs.append(.conic); pts += [(x1, y1), (x2, y2)]; weights.append(w); gen += 1
    }
    func cubicTo(_ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float, _ x3: Float, _ y3: Float) {
        injectMove(); verbs.append(.cubic); pts += [(x1, y1), (x2, y2), (x3, y3)]; gen += 1
    }
    func close() { if let l = verbs.last, l != .close, !verbs.isEmpty { verbs.append(.close); gen += 1 } }

    func addRect(_ l: Float, _ t: Float, _ r: Float, _ b: Float, ccw: Bool) {
        moveTo(l, t)
        if ccw { lineTo(l, b); lineTo(r, b); lineTo(r, t) } else { lineTo(r, t); lineTo(r, b); lineTo(l, b) }
        close()
    }
    func addOval(_ l: Float, _ t: Float, _ r: Float, _ b: Float, ccw: Bool) {
        let cx = (l + r) / 2, cy = (t + b) / 2, w = Float(0.5).squareRoot()
        // Skia と同じく右の真ん中から始める
        let ps: [(Float, Float)] = [(cx, t), (r, cy), (cx, b), (l, cy)]
        let cs: [(Float, Float)] = [(r, t), (r, b), (l, b), (l, t)]   // ps[i] → ps[i+1] の角
        moveTo(ps[1].0, ps[1].1)
        if !ccw {
            for i in [1, 2, 3, 0] { let c = cs[i], e = ps[(i + 1) % 4]; conicTo(c.0, c.1, e.0, e.1, w) }
        } else {
            for i in [1, 0, 3, 2] { let c = cs[(i + 3) % 4], e = ps[(i + 3) % 4]; conicTo(c.0, c.1, e.0, e.1, w) }
        }
        close()
    }
    /// radii: 左上 x,y・右上・右下・左下
    func addRoundRect(_ l: Float, _ t: Float, _ r: Float, _ b: Float, _ radii: [Float], ccw: Bool) {
        var rd = radii
        // 本物と同じく、はみ出す半径は全体を同じ割合で縮める
        let w = r - l, h = b - t
        var scale: Float = 1
        for (a, bb, len) in [(rd[0], rd[2], w), (rd[4], rd[6], w), (rd[1], rd[7], h), (rd[3], rd[5], h)] where a + bb > len && a + bb > 0 {
            scale = min(scale, len / (a + bb))
        }
        if scale < 1 { rd = rd.map { $0 * scale } }
        if rd.allSatisfy({ $0 <= 0 }) { addRect(l, t, r, b, ccw: ccw); return }
        let wq = Float(0.5).squareRoot()
        if !ccw {
            moveTo(l + rd[0], t)
            lineTo(r - rd[2], t); conicTo(r, t, r, t + rd[3], wq)
            lineTo(r, b - rd[5]); conicTo(r, b, r - rd[4], b, wq)
            lineTo(l + rd[6], b); conicTo(l, b, l, b - rd[7], wq)
            lineTo(l, t + rd[1]); conicTo(l, t, l + rd[0], t, wq)
        } else {
            moveTo(l + rd[0], t)
            conicTo(l, t, l, t + rd[1], wq); lineTo(l, b - rd[7])
            conicTo(l, b, l + rd[6], b, wq); lineTo(r - rd[4], b)
            conicTo(r, b, r, b - rd[5], wq); lineTo(r, t + rd[3])
            conicTo(r, t, r - rd[2], t, wq); lineTo(l + rd[0], t)
        }
        close()
    }
    /// 楕円の弧（度）。forceMoveTo なら新しい線で始める
    func arcTo(_ l: Float, _ t: Float, _ r: Float, _ b: Float, _ startDeg: Float, _ sweepDeg: Float, forceMove: Bool) {
        let cx = (l + r) / 2, cy = (t + b) / 2, rx = (r - l) / 2, ry = (b - t) / 2
        if rx < 0 || ry < 0 { return }
        func pt(_ deg: Double) -> (Float, Float) {
            let a = deg * .pi / 180
            var c = Float(cos(a)), s = Float(sin(a))
            if abs(c) < 1e-6 { c = 0 }; if abs(s) < 1e-6 { s = 0 }
            return (cx + rx * c, cy + ry * s)
        }
        let p0 = pt(Double(startDeg))
        if forceMove || verbs.isEmpty || verbs.last == .close { moveTo(p0.0, p0.1) }
        else if last != p0 { lineTo(p0.0, p0.1) }
        if sweepDeg == 0 { return }
        let total = Double(max(-360, min(360, sweepDeg)))
        let segs = Int((abs(total) / 90).rounded(.up))
        let step = total / Double(segs)
        var a0 = Double(startDeg)
        for _ in 0..<segs {
            let a1 = a0 + step
            let half = (a1 - a0) / 2 * .pi / 180
            let w = Float(cos(half))
            let mid = (a0 + a1) / 2 * .pi / 180
            let k = 1 / cos(half)
            let c = (cx + rx * Float(cos(mid) * k), cy + ry * Float(sin(mid) * k))
            let e = pt(a1)
            conicTo(c.0, c.1, e.0, e.1, w)
            a0 = a1
        }
    }
    func addPath(_ o: SkPath, _ m: SkMat?) {
        var pi = 0, wi = 0
        for v in o.verbs {
            func p() -> (Float, Float) { let q = o.pts[pi]; pi += 1; return m.map { $0.mapPoint(q.0, q.1) } ?? q }
            switch v {
            case .move: let a = p(); moveTo(a.0, a.1)
            case .line: let a = p(); lineTo(a.0, a.1)
            case .quad: let a = p(), b = p(); quadTo(a.0, a.1, b.0, b.1)
            case .conic: let a = p(), b = p(); conicTo(a.0, a.1, b.0, b.1, o.weights[wi]); wi += 1
            case .cubic: let a = p(), b = p(), c = p(); cubicTo(a.0, a.1, b.0, b.1, c.0, c.1)
            case .close: close()
            }
        }
    }
    func transform(_ m: SkMat) { pts = pts.map { m.mapPoint($0.0, $0.1) }; gen += 1 }
    var bounds: (Float, Float, Float, Float) {
        guard let f = pts.first else { return (0, 0, 0, 0) }
        var b = (f.0, f.1, f.0, f.1)
        for p in pts { b = (min(b.0, p.0), min(b.1, p.1), max(b.2, p.0), max(b.3, p.1)) }
        return b
    }

    /// 曲線を細かい直線にする（輪郭ごと: 点の並びと、閉じているか）
    func flatten(tolerance: Float = 0.25) -> [([(Float, Float)], Bool)] {
        var out: [([(Float, Float)], Bool)] = []
        var cur: [(Float, Float)] = []
        var pi = 0, wi = 0
        func flush(_ closed: Bool) { if !cur.isEmpty { out.append((cur, closed)) }; cur = [] }
        func steps(_ ps: [(Float, Float)]) -> Int {
            var d: Float = 0
            for i in 1..<ps.count { let dx = ps[i].0 - ps[i - 1].0, dy = ps[i].1 - ps[i - 1].1; d += (dx * dx + dy * dy).squareRoot() }
            return max(1, min(100, Int((d / max(tolerance * 8, 0.5)).squareRoot().rounded(.up) * 2)))
        }
        for v in verbs {
            switch v {
            case .move: flush(false); cur = [pts[pi]]; pi += 1
            case .line: cur.append(pts[pi]); pi += 1
            case .quad:
                let p0 = cur.last ?? (0, 0), p1 = pts[pi], p2 = pts[pi + 1]; pi += 2
                let n = steps([p0, p1, p2])
                for i in 1...n { let t = Float(i) / Float(n), u = 1 - t
                    cur.append((u * u * p0.0 + 2 * u * t * p1.0 + t * t * p2.0, u * u * p0.1 + 2 * u * t * p1.1 + t * t * p2.1)) }
            case .conic:
                let p0 = cur.last ?? (0, 0), p1 = pts[pi], p2 = pts[pi + 1], w = weights[wi]; pi += 2; wi += 1
                let n = steps([p0, p1, p2])
                for i in 1...n { let t = Float(i) / Float(n), u = 1 - t
                    let d = u * u + 2 * w * u * t + t * t
                    cur.append(((u * u * p0.0 + 2 * w * u * t * p1.0 + t * t * p2.0) / d, (u * u * p0.1 + 2 * w * u * t * p1.1 + t * t * p2.1) / d)) }
            case .cubic:
                let p0 = cur.last ?? (0, 0), p1 = pts[pi], p2 = pts[pi + 1], p3 = pts[pi + 2]; pi += 3
                let n = steps([p0, p1, p2, p3])
                for i in 1...n { let t = Float(i) / Float(n), u = 1 - t
                    let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                    cur.append((a * p0.0 + b * p1.0 + c * p2.0 + d * p3.0, a * p0.1 + b * p1.1 + c * p2.1 + d * p3.1)) }
            case .close:
                let start = cur.first
                flush(true)
                if let s = start { cur = [s] ; cur = [] ; _ = s }
            }
        }
        flush(false)
        return out
    }
    var isConvex: Bool {
        let cs = flatten()
        guard cs.count == 1 else { return cs.isEmpty }
        let p = cs[0].0
        guard p.count >= 3 else { return true }
        var sign: Float = 0
        for i in 0..<p.count {
            let a = p[i], b = p[(i + 1) % p.count], c = p[(i + 2) % p.count]
            let cr = (b.0 - a.0) * (c.1 - b.1) - (b.1 - a.1) * (c.0 - b.0)
            if cr != 0 { if sign == 0 { sign = cr } else if (cr > 0) != (sign > 0) { return false } }
        }
        return true
    }
    /// 長方形の道か（Skia の isRect の簡単な版）
    func asRect() -> (Float, Float, Float, Float)? {
        var ps: [(Float, Float)] = []
        var moves = 0
        for v in verbs {
            switch v {
            case .move: moves += 1; if moves > 1 { return nil }
            case .line, .close: break
            default: return nil
            }
        }
        ps = pts
        if ps.count == 5, ps[4] == ps[0] { ps.removeLast() }
        guard ps.count == 4 else { return nil }
        let xs = Set(ps.map { $0.0 }), ys = Set(ps.map { $0.1 })
        guard xs.count == 2, ys.count == 2 else { return nil }
        for i in 0..<4 { let a = ps[i], b = ps[(i + 1) % 4]; if a.0 != b.0 && a.1 != b.1 { return nil } }
        return (xs.min()!, ys.min()!, xs.max()!, ys.max()!)
    }
}

/// PathMeasure（輪郭ごとの長さ）
final class SkMeasure {
    var contours: [([(Float, Float)], Bool)] = []
    var idx = 0
    var forceClosed = false
    init(_ p: SkPath?, _ fc: Bool) { set(p, fc) }
    func set(_ p: SkPath?, _ fc: Bool) {
        forceClosed = fc
        contours = (p?.flatten(tolerance: 0.1) ?? []).map { c in
            var pts = c.0
            if (c.1 || fc), let f = pts.first, pts.last! != f { pts.append(f) }
            return (pts, c.1 || fc)
        }.filter { $0.0.count > 1 }
        idx = 0
    }
    var cur: [(Float, Float)] { idx < contours.count ? contours[idx].0 : [] }
    var length: Float {
        var d: Float = 0; let p = cur
        if p.count > 1 { for i in 1..<p.count { d += hyp(p[i], p[i - 1]) } }
        return d
    }
    func hyp(_ a: (Float, Float), _ b: (Float, Float)) -> Float { let dx = a.0 - b.0, dy = a.1 - b.1; return (dx * dx + dy * dy).squareRoot() }
    func posTan(_ dist: Float) -> ((Float, Float), (Float, Float))? {
        let p = cur
        guard p.count > 1 else { return nil }
        let len = length
        let d = max(0, min(len, dist))
        var acc: Float = 0
        for i in 1..<p.count {
            let seg = hyp(p[i], p[i - 1])
            if acc + seg >= d || i == p.count - 1 {
                let t = seg > 0 ? (d - acc) / seg : 0
                let pos = (p[i - 1].0 + (p[i].0 - p[i - 1].0) * t, p[i - 1].1 + (p[i].1 - p[i - 1].1) * t)
                let tan = seg > 0 ? ((p[i].0 - p[i - 1].0) / seg, (p[i].1 - p[i - 1].1) / seg) : (1, 0)
                return (pos, tan)
            }
            acc += seg
        }
        return nil
    }
    func segment(_ s: Float, _ e: Float, _ dst: SkPath, moveTo: Bool) -> Bool {
        let p = cur, len = length
        let a = max(0, s), b = min(len, e)
        guard a < b, p.count > 1 else { return false }
        guard let (sp, _) = posTan(a) else { return false }
        if moveTo { dst.moveTo(sp.0, sp.1) } else { dst.lineTo(sp.0, sp.1) }
        var acc: Float = 0
        for i in 1..<p.count {
            acc += hyp(p[i], p[i - 1])
            if acc > a && acc < b { dst.lineTo(p[i].0, p[i].1) }
        }
        if let (ep, _) = posTan(b) { dst.lineTo(ep.0, ep.1) }
        return true
    }
}

/// PathIterator
final class SkPathIter {
    let path: SkPath
    var vi = 0, pi = 0, wi = 0
    var lastMove: (Float, Float) = (0, 0)
    init(_ p: SkPath) { path = p.copy() }
    /// 次の区切り。points に [前の点, …] を入れる（conic の重みは 6 番目）
    func next(_ out: inout [Float]) -> Int32 {
        guard vi < path.verbs.count else { return 6 }
        let v = path.verbs[vi]; vi += 1
        let prev = pi > 0 ? path.pts[pi - 1] : (0, 0)
        func put(_ ps: [(Float, Float)]) { out = []; for p in ps { out += [p.0, p.1] } }
        switch v {
        case .move: lastMove = path.pts[pi]; put([path.pts[pi]]); pi += 1
        case .line: put([prev, path.pts[pi]]); pi += 1
        case .quad: put([prev, path.pts[pi], path.pts[pi + 1]]); pi += 2
        case .conic: put([prev, path.pts[pi], path.pts[pi + 1]]); while out.count < 6 { out.append(0) }; out.append(path.weights[wi]); wi += 1; pi += 2
        case .cubic: put([prev, path.pts[pi], path.pts[pi + 1], path.pts[pi + 2]]); pi += 3
        case .close: put([prev, lastMove])
        }
        return Int32(v.rawValue)
    }
    var peek: Int32 { vi < path.verbs.count ? Int32(path.verbs[vi].rawValue) : 6 }
}

extension RealGfx {
    static func path(_ h: Int64) -> SkPath { handles[h] as? SkPath ?? SkPath() }
}

extension VM {
    func installRealPath() {
        let PA = "Landroid/graphics/Path;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[PA, default: [:]][sig] = f }
        func P(_ vm: VM, _ a: Int) -> SkPath { RealGfx.path(vm.aJ(a, 0)) }
        func f(_ vm: VM, _ a: Int, _ i: Int) -> Float { vm.aF(a, i) }
        n("nGetFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n("nInit()J") { vm, _ in vm.ret(RealGfx.newHandle(SkPath())) }
        n("nInit(J)J") { vm, a in vm.ret(RealGfx.newHandle(P(vm, a).copy())) }
        n("nReset(J)V") { vm, a in let p = P(vm, a); let ft = p.fillType; p.reset(); p.fillType = ft }
        n("nRewind(J)V") { vm, a in P(vm, a).reset() }
        n("nSet(JJ)V") { vm, a in P(vm, a).set(RealGfx.path(vm.aJ(a, 2))) }
        n("nGetFillType(J)I") { vm, a in vm.ret(P(vm, a).fillType) }
        n("nSetFillType(JI)V") { vm, a in P(vm, a).fillType = vm.aI(a, 2) }
        n("nGetGenerationID(J)I") { vm, a in vm.ret(P(vm, a).gen) }
        n("nIncReserve(JI)V") { _, _ in }
        n("nIsEmpty(J)Z") { vm, a in vm.ret(P(vm, a).verbs.isEmpty) }
        n("nIsConvex(J)Z") { vm, a in vm.ret(P(vm, a).isConvex) }
        n("nIsRect(JLandroid/graphics/RectF;)Z") { vm, a in
            guard let r = P(vm, a).asRect() else { vm.ret(false); return }
            if let o = vm.aR(a, 2) { vm.setFieldF(o, "left", r.0); vm.setFieldF(o, "top", r.1); vm.setFieldF(o, "right", r.2); vm.setFieldF(o, "bottom", r.3) }
            vm.ret(true)
        }
        n("nComputeBounds(JLandroid/graphics/RectF;)V") { vm, a in
            let r = P(vm, a).bounds
            if let o = vm.aR(a, 2) { vm.setFieldF(o, "left", r.0); vm.setFieldF(o, "top", r.1); vm.setFieldF(o, "right", r.2); vm.setFieldF(o, "bottom", r.3) }
        }
        n("nMoveTo(JFF)V") { vm, a in P(vm, a).moveTo(f(vm, a, 2), f(vm, a, 3)) }
        n("nLineTo(JFF)V") { vm, a in P(vm, a).lineTo(f(vm, a, 2), f(vm, a, 3)) }
        n("nQuadTo(JFFFF)V") { vm, a in P(vm, a).quadTo(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5)) }
        n("nConicTo(JFFFFF)V") { vm, a in P(vm, a).conicTo(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), f(vm, a, 6)) }
        n("nCubicTo(JFFFFFF)V") { vm, a in P(vm, a).cubicTo(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), f(vm, a, 6), f(vm, a, 7)) }
        // 相対（最後の点から）
        n("nRMoveTo(JFF)V") { vm, a in let p = P(vm, a), l = p.last; p.moveTo(l.0 + f(vm, a, 2), l.1 + f(vm, a, 3)) }
        n("nRLineTo(JFF)V") { vm, a in let p = P(vm, a); p.injectMove(); let l = p.last; p.lineTo(l.0 + f(vm, a, 2), l.1 + f(vm, a, 3)) }
        n("nRQuadTo(JFFFF)V") { vm, a in let p = P(vm, a); p.injectMove(); let l = p.last
            p.quadTo(l.0 + f(vm, a, 2), l.1 + f(vm, a, 3), l.0 + f(vm, a, 4), l.1 + f(vm, a, 5)) }
        n("nRConicTo(JFFFFF)V") { vm, a in let p = P(vm, a); p.injectMove(); let l = p.last
            p.conicTo(l.0 + f(vm, a, 2), l.1 + f(vm, a, 3), l.0 + f(vm, a, 4), l.1 + f(vm, a, 5), f(vm, a, 6)) }
        n("nRCubicTo(JFFFFFF)V") { vm, a in let p = P(vm, a); p.injectMove(); let l = p.last
            p.cubicTo(l.0 + f(vm, a, 2), l.1 + f(vm, a, 3), l.0 + f(vm, a, 4), l.1 + f(vm, a, 5), l.0 + f(vm, a, 6), l.1 + f(vm, a, 7)) }
        n("nClose(J)V") { vm, a in P(vm, a).close() }
        n("nSetLastPoint(JFF)V") { vm, a in
            let p = P(vm, a)
            if p.pts.isEmpty { p.moveTo(f(vm, a, 2), f(vm, a, 3)) } else { p.pts[p.pts.count - 1] = (f(vm, a, 2), f(vm, a, 3)); p.gen += 1 }
        }
        n("nAddRect(JFFFFI)V") { vm, a in P(vm, a).addRect(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), ccw: vm.aI(a, 6) != 0) }
        n("nAddOval(JFFFFI)V") { vm, a in P(vm, a).addOval(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), ccw: vm.aI(a, 6) != 0) }
        n("nAddCircle(JFFFI)V") { vm, a in
            let x = f(vm, a, 2), y = f(vm, a, 3), r = f(vm, a, 4)
            P(vm, a).addOval(x - r, y - r, x + r, y + r, ccw: vm.aI(a, 5) != 0)
        }
        n("nAddRoundRect(JFFFFFFI)V") { vm, a in
            let rx = f(vm, a, 6), ry = f(vm, a, 7)
            P(vm, a).addRoundRect(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), [rx, ry, rx, ry, rx, ry, rx, ry], ccw: vm.aI(a, 8) != 0)
        }
        n("nAddRoundRect(JFFFF[FI)V") { vm, a in
            let arr = try vm.nn(vm.aR(a, 6)) as! VMArray
            let radii = (0..<8).map { Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[$0])) }
            P(vm, a).addRoundRect(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), radii, ccw: vm.aI(a, 7) != 0)
        }
        n("nAddArc(JFFFFFF)V") { vm, a in
            let sw = f(vm, a, 7)
            if abs(sw) >= 360 { P(vm, a).addOval(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), ccw: sw < 0); return }
            P(vm, a).arcTo(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), f(vm, a, 6), sw, forceMove: true)
        }
        n("nArcTo(JFFFFFFZ)V") { vm, a in
            P(vm, a).arcTo(f(vm, a, 2), f(vm, a, 3), f(vm, a, 4), f(vm, a, 5), f(vm, a, 6), f(vm, a, 7), forceMove: vm.aI(a, 8) != 0)
        }
        n("nAddPath(JJ)V") { vm, a in P(vm, a).addPath(RealGfx.path(vm.aJ(a, 2)), nil) }
        n("nAddPath(JJFF)V") { vm, a in let m = SkMat(); m.m = SkMat.translate(f(vm, a, 4), f(vm, a, 5)); P(vm, a).addPath(RealGfx.path(vm.aJ(a, 2)), m) }
        n("nAddPath(JJJ)V") { vm, a in P(vm, a).addPath(RealGfx.path(vm.aJ(a, 2)), RealGfx.mat(vm.aJ(a, 4))) }
        n("nOffset(JFF)V") { vm, a in let m = SkMat(); m.m = SkMat.translate(f(vm, a, 2), f(vm, a, 3)); P(vm, a).transform(m) }
        n("nTransform(JJ)V") { vm, a in P(vm, a).transform(RealGfx.mat(vm.aJ(a, 2))) }
        n("nTransform(JJJ)V") { vm, a in
            let d = RealGfx.path(vm.aJ(a, 4)); d.set(P(vm, a)); d.transform(RealGfx.mat(vm.aJ(a, 2)))
        }
        // 2 つの道の組み合わせ（Skia の pathops）。今は形の組み合わせを計算せず、近い結果にする
        n("nOp(JJIJ)Z") { vm, a in
            let p1 = P(vm, a), p2 = RealGfx.path(vm.aJ(a, 2)), op = vm.aI(a, 4), r = RealGfx.path(vm.aJ(a, 5))
            let res = SkPath()
            switch op {
            case 0: res.set(p1)                          // DIFFERENCE
            case 1: res.set(p2)                          // INTERSECT
            case 2, 3: res.set(p1); res.addPath(p2, nil); res.fillType = op == 3 ? 1 : 0   // UNION・XOR
            default: res.set(p2)                         // REVERSE_DIFFERENCE
            }
            r.set(res)
            vm.ret(true)
        }
        n("nIsInterpolatable(JJ)Z") { vm, a in
            let x = P(vm, a), y = RealGfx.path(vm.aJ(a, 2))
            vm.ret(x.verbs == y.verbs && x.weights == y.weights)
        }
        n("nInterpolate(JJFJ)Z") { vm, a in
            let x = P(vm, a), y = RealGfx.path(vm.aJ(a, 2)), t = f(vm, a, 4), out = RealGfx.path(vm.aJ(a, 5))
            guard x.verbs == y.verbs else { vm.ret(false); return }
            out.set(x)
            out.pts = zip(x.pts, y.pts).map { (p, q) in (q.0 + (p.0 - q.0) * t, q.1 + (p.1 - q.1) * t) }
            vm.ret(true)
        }
        // approximate: [割合, x, y] の並び。飛び（moveTo）は同じ割合の点が 2 つ
        n("nApproximate(JF)[F") { vm, a in
            let cs = P(vm, a).flatten(tolerance: max(0.01, f(vm, a, 2)))
            var segs: [[(Float, Float)]] = cs.map { c in var p = c.0; if c.1, let s = p.first { p.append(s) }; return p }
            if segs.isEmpty { segs = [[(0, 0)]] }
            var total: Float = 0
            for s in segs where s.count > 1 { for i in 1..<s.count { let dx = s[i].0 - s[i - 1].0, dy = s[i].1 - s[i - 1].1; total += (dx * dx + dy * dy).squareRoot() } }
            var out: [Float] = []
            var acc: Float = 0
            for s in segs {
                for (i, p) in s.enumerated() {
                    if i > 0 { let dx = p.0 - s[i - 1].0, dy = p.1 - s[i - 1].1; acc += (dx * dx + dy * dy).squareRoot() }
                    out += [total > 0 ? acc / total : 0, p.0, p.1]
                }
            }
            let arr = try vm.newArray("[F", out.count)
            for (i, v) in out.enumerated() { arr.p[i] = Int64(v.bitPattern) }
            vm.ret(arr)
        }

        // PathMeasure
        let PM = "Landroid/graphics/PathMeasure;"
        func m(_ sig: String, _ f: @escaping NativeFn) { natives[PM, default: [:]][sig] = f }
        func M(_ vm: VM, _ a: Int) -> SkMeasure { RealGfx.handles[vm.aJ(a, 0)] as? SkMeasure ?? SkMeasure(nil, false) }
        m("native_create(JZ)J") { vm, a in
            let h = vm.aJ(a, 0)
            vm.ret(RealGfx.newHandle(SkMeasure(h != 0 ? RealGfx.path(h) : nil, vm.aI(a, 2) != 0)))
        }
        m("native_destroy(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        m("native_setPath(JJZ)V") { vm, a in let h = vm.aJ(a, 2); M(vm, a).set(h != 0 ? RealGfx.path(h) : nil, vm.aI(a, 4) != 0) }
        m("native_getLength(J)F") { vm, a in vm.ret(M(vm, a).length) }
        m("native_isClosed(J)Z") { vm, a in let x = M(vm, a); vm.ret(x.idx < x.contours.count && x.contours[x.idx].1) }
        m("native_nextContour(J)Z") { vm, a in let x = M(vm, a); x.idx += 1; vm.ret(x.idx < x.contours.count) }
        m("native_getPosTan(JF[F[F)Z") { vm, a in
            guard let (p, t) = M(vm, a).posTan(vm.aF(a, 2)) else { vm.ret(false); return }
            if let pa = vm.aR(a, 3) as? VMArray { pa.p[0] = Int64(p.0.bitPattern); pa.p[1] = Int64(p.1.bitPattern) }
            if let ta = vm.aR(a, 4) as? VMArray { ta.p[0] = Int64(t.0.bitPattern); ta.p[1] = Int64(t.1.bitPattern) }
            vm.ret(true)
        }
        m("native_getMatrix(JFJI)Z") { vm, a in
            guard let (p, t) = M(vm, a).posTan(vm.aF(a, 2)) else { vm.ret(false); return }
            let flags = vm.aI(a, 5), mx = RealGfx.mat(vm.aJ(a, 3))
            mx.reset()
            if flags & 2 != 0 { mx.m = SkMat.sinCos(t.1, t.0) }
            if flags & 1 != 0 { mx.post(SkMat.translate(p.0, p.1)) }
            vm.ret(true)
        }
        m("native_getSegment(JFFJZ)Z") { vm, a in
            vm.ret(M(vm, a).segment(vm.aF(a, 2), vm.aF(a, 3), RealGfx.path(vm.aJ(a, 4)), moveTo: vm.aI(a, 6) != 0))
        }

        // PathIterator
        let PI = "Landroid/graphics/PathIterator;"
        func it(_ sig: String, _ f: @escaping NativeFn) { natives[PI, default: [:]][sig] = f }
        func I(_ vm: VM, _ a: Int) -> SkPathIter { RealGfx.handles[vm.aJ(a, 0)] as! SkPathIter }
        it("nGetFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        it("nCreate(J)J") { vm, a in vm.ret(RealGfx.newHandle(SkPathIter(RealGfx.path(vm.aJ(a, 0))))) }
        it("nPeek(J)I") { vm, a in vm.ret(I(vm, a).peek) }
        it("nNextHost(J[F)I") { vm, a in
            var out: [Float] = []
            let v = I(vm, a).next(&out)
            if let arr = vm.aR(a, 2) as? VMArray { for (i, x) in out.enumerated() where i < arr.count { arr.p[i] = Int64(x.bitPattern) } }
            vm.ret(v)
        }
        it("nNext(JJ)I") { vm, a in
            var out: [Float] = []
            let v = I(vm, a).next(&out)
            let addr = vm.aJ(a, 2)
            for (i, x) in out.enumerated() { _ = NativeMem.writeLE(addr + Int64(i * 4), 4, UInt64(x.bitPattern)) }
            vm.ret(v)
        }
    }
}
