// RealMatrix.swift — android.graphics.Matrix の native（本物では Skia の SkMatrix）
// 値の並び: [scaleX, skewX, transX, skewY, scaleY, transY, persp0, persp1, persp2]（Matrix.MSCALE_X など と同じ）
#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

final class SkMat: Equatable {
    var m: [Float] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
    init() {}
    init(_ o: SkMat) { m = o.m }
    static func == (a: SkMat, b: SkMat) -> Bool { a.m == b.m }

    var isIdentity: Bool { m == [1, 0, 0, 0, 1, 0, 0, 0, 1] }
    var isAffine: Bool { m[6] == 0 && m[7] == 0 && m[8] == 1 }
    var rectStaysRect: Bool {
        guard isAffine else { return false }
        let (sx, kx, ky, sy) = (m[0], m[1], m[3], m[4])
        if kx == 0 && ky == 0 { return sx != 0 && sy != 0 }
        if sx == 0 && sy == 0 { return kx != 0 && ky != 0 }
        return false
    }
    func reset() { m = [1, 0, 0, 0, 1, 0, 0, 0, 1] }

    /// a × b
    static func mul(_ a: [Float], _ b: [Float]) -> [Float] {
        var r = [Float](repeating: 0, count: 9)
        for i in 0..<3 { for j in 0..<3 {
            r[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j]
        } }
        return r
    }
    func pre(_ o: [Float]) { m = SkMat.mul(m, o) }
    func post(_ o: [Float]) { m = SkMat.mul(o, m) }

    static func translate(_ dx: Float, _ dy: Float) -> [Float] { [1, 0, dx, 0, 1, dy, 0, 0, 1] }
    static func scale(_ sx: Float, _ sy: Float, _ px: Float = 0, _ py: Float = 0) -> [Float] { [sx, 0, px - sx * px, 0, sy, py - sy * py, 0, 0, 1] }
    static func skew(_ kx: Float, _ ky: Float, _ px: Float = 0, _ py: Float = 0) -> [Float] { [1, kx, -kx * py, ky, 1, -ky * px, 0, 0, 1] }
    static func sinCos(_ s: Float, _ c: Float, _ px: Float = 0, _ py: Float = 0) -> [Float] {
        [c, -s, s * py + (1 - c) * px, s, c, -s * px + (1 - c) * py, 0, 0, 1]
    }
    /// Skia と同じく、ほぼ 0 の sin・cos は 0 にする（90 度などをきっちりに）
    static func rotate(_ deg: Float, _ px: Float = 0, _ py: Float = 0) -> [Float] {
        let r = Double(deg) * .pi / 180
        var s = Float(sinD(r)), c = Float(cosD(r))
        if abs(s) <= 1.0 / 4096 { s = 0 }
        if abs(c) <= 1.0 / 4096 { c = 0 }
        return sinCos(s, c, px, py)
    }

    func mapPoint(_ x: Float, _ y: Float) -> (Float, Float) {
        let nx = m[0] * x + m[1] * y + m[2], ny = m[3] * x + m[4] * y + m[5]
        if isAffine { return (nx, ny) }
        var w = m[6] * x + m[7] * y + m[8]
        if w != 0 { w = 1 / w }
        return (nx * w, ny * w)
    }
    func mapVector(_ x: Float, _ y: Float) -> (Float, Float) {
        let (ax, ay) = mapPoint(x, y), (ox, oy) = mapPoint(0, 0)
        return (ax - ox, ay - oy)
    }
    /// 四すみを写して囲む長方形。戻り値は rectStaysRect
    func mapRect(_ l: Float, _ t: Float, _ r: Float, _ b: Float) -> (Float, Float, Float, Float) {
        let ps = [mapPoint(l, t), mapPoint(r, t), mapPoint(r, b), mapPoint(l, b)]
        return (ps.map { $0.0 }.min()!, ps.map { $0.1 }.min()!, ps.map { $0.0 }.max()!, ps.map { $0.1 }.max()!)
    }
    func inverted() -> [Float]? {
        let a = m.map { Double($0) }
        let det = a[0] * (a[4] * a[8] - a[5] * a[7]) - a[1] * (a[3] * a[8] - a[5] * a[6]) + a[2] * (a[3] * a[7] - a[4] * a[6])
        if det == 0 || !det.isFinite || abs(det) < 1e-30 { return nil }
        let i = 1 / det
        let r: [Double] = [
            (a[4] * a[8] - a[5] * a[7]) * i, (a[2] * a[7] - a[1] * a[8]) * i, (a[1] * a[5] - a[2] * a[4]) * i,
            (a[5] * a[6] - a[3] * a[8]) * i, (a[0] * a[8] - a[2] * a[6]) * i, (a[2] * a[3] - a[0] * a[5]) * i,
            (a[3] * a[7] - a[4] * a[6]) * i, (a[1] * a[6] - a[0] * a[7]) * i, (a[0] * a[4] - a[1] * a[3]) * i,
        ]
        var out = r.map { Float($0) }
        if isAffine { out[6] = 0; out[7] = 0; out[8] = 1 }
        return out
    }

    /// Matrix.ScaleToFit: FILL 0・START 1・CENTER 2・END 3
    func setRectToRect(_ s: (Float, Float, Float, Float), _ d: (Float, Float, Float, Float), _ fit: Int32) -> Bool {
        let sw = s.2 - s.0, sh = s.3 - s.1
        if sw <= 0 || sh <= 0 { reset(); return false }
        let dw = d.2 - d.0, dh = d.3 - d.1
        var sx = dw / sw, sy = dh / sh
        var tx = d.0 - s.0 * sx, ty = d.1 - s.1 * sy
        if fit != 0 {
            var diff: Float
            if sx > sy { sx = sy; diff = dw - sw * sy; tx = d.0 - s.0 * sx; ty = d.1 - s.1 * sy
                if fit == 2 { diff /= 2 }
                if fit != 1 { tx += diff }
            } else { sy = sx; diff = dh - sh * sx; tx = d.0 - s.0 * sx; ty = d.1 - s.1 * sy
                if fit == 2 { diff /= 2 }
                if fit != 1 { ty += diff }
            }
        }
        m = [sx, 0, tx, 0, sy, ty, 0, 0, 1]
        return true
    }

    /// Skia の Poly2Proc・Poly3Proc・Poly4Proc
    static func polyProc(_ p: [(Float, Float)]) -> [Float]? {
        switch p.count {
        case 2:
            return [p[1].1 - p[0].1, p[1].0 - p[0].0, p[0].0, p[0].0 - p[1].0, p[1].1 - p[0].1, p[0].1, 0, 0, 1]
        case 3:
            return [p[2].0 - p[0].0, p[1].0 - p[0].0, p[0].0, p[2].1 - p[0].1, p[1].1 - p[0].1, p[0].1, 0, 0, 1]
        case 4:
            let x0 = p[2].0 - p[0].0, y0 = p[2].1 - p[0].1
            let x1 = p[2].0 - p[1].0, y1 = p[2].1 - p[1].1
            let x2 = p[2].0 - p[3].0, y2 = p[2].1 - p[3].1
            func zero(_ v: Float) -> Bool { v * v == 0 }
            var a1: Float, a2: Float
            if x2 > 0 ? (y2 > 0 ? x2 > y2 : x2 > -y2) : (y2 > 0 ? -x2 > y2 : x2 < y2) {
                let den = x1 * y2 / x2 - y1; if zero(den) { return nil }
                a1 = ((x0 - x1) * y2 / x2 - y0 + y1) / den
            } else {
                let den = x1 - y1 * x2 / y2; if zero(den) { return nil }
                a1 = (x0 - x1 - (y0 - y1) * x2 / y2) / den
            }
            if x1 > 0 ? (y1 > 0 ? x1 > y1 : x1 > -y1) : (y1 > 0 ? -x1 > y1 : x1 < y1) {
                let den = y2 - x2 * y1 / x1; if zero(den) { return nil }
                a2 = (y0 - y2 - (x0 - x2) * y1 / x1) / den
            } else {
                let den = y2 * x1 / y1 - x2; if zero(den) { return nil }
                a2 = ((y0 - y2) * x1 / y1 - x0 + x2) / den
            }
            return [a2 * p[3].0 + p[3].0 - p[0].0, a1 * p[1].0 + p[1].0 - p[0].0, p[0].0,
                    a2 * p[3].1 + p[3].1 - p[0].1, a1 * p[1].1 + p[1].1 - p[0].1, p[0].1, a2, a1, 1]
        default: return nil
        }
    }
    func setPolyToPoly(_ src: [(Float, Float)], _ dst: [(Float, Float)]) -> Bool {
        if src.isEmpty { reset(); return true }
        if src.count == 1 { m = SkMat.translate(dst[0].0 - src[0].0, dst[0].1 - src[0].1); return true }
        guard let ps = SkMat.polyProc(src), let pd = SkMat.polyProc(dst) else { return false }
        let t = SkMat(); t.m = ps
        guard let inv = t.inverted() else { return false }
        m = SkMat.mul(pd, inv)
        return true
    }
}

func sinD(_ x: Double) -> Double { sin(x) }
func cosD(_ x: Double) -> Double { cos(x) }

extension RealGfx {
    static func mat(_ h: Int64) -> SkMat { handles[h] as! SkMat }
}

extension VM {
    func installRealMatrix() {
        let MN = "Landroid/graphics/Matrix;", EX = "Landroid/graphics/Matrix$ExtraNatives;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[MN, default: [:]][sig] = f }
        func M(_ vm: VM, _ a: Int) -> SkMat { RealGfx.mat(vm.aJ(a, 0)) }
        natives[EX, default: [:]]["nCreate(J)J"] = { vm, a in
            let src = vm.aJ(a, 0)
            vm.ret(RealGfx.newHandle(src != 0 ? SkMat(RealGfx.mat(src)) : SkMat()))
        }
        natives[EX, default: [:]]["nGetNativeFinalizer()J"] = { vm, _ in vm.ret(Int64(0)) }
        // 引数: J は 2 つぶん（0・1）、そのあと F が 2・3・4・5
        n("nIsIdentity(J)Z") { vm, a in vm.ret(M(vm, a).isIdentity) }
        n("nIsAffine(J)Z") { vm, a in vm.ret(M(vm, a).isAffine) }
        n("nRectStaysRect(J)Z") { vm, a in vm.ret(M(vm, a).rectStaysRect) }
        n("nReset(J)V") { vm, a in M(vm, a).reset() }
        n("nSet(JJ)V") { vm, a in M(vm, a).m = RealGfx.mat(vm.aJ(a, 2)).m }
        n("nEquals(JJ)Z") { vm, a in vm.ret(M(vm, a) == RealGfx.mat(vm.aJ(a, 2))) }
        n("nSetTranslate(JFF)V") { vm, a in M(vm, a).m = SkMat.translate(vm.aF(a, 2), vm.aF(a, 3)) }
        n("nSetScale(JFFFF)V") { vm, a in M(vm, a).m = SkMat.scale(vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5)) }
        n("nSetScale(JFF)V") { vm, a in M(vm, a).m = SkMat.scale(vm.aF(a, 2), vm.aF(a, 3)) }
        n("nSetRotate(JFFF)V") { vm, a in M(vm, a).m = SkMat.rotate(vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4)) }
        n("nSetRotate(JF)V") { vm, a in M(vm, a).m = SkMat.rotate(vm.aF(a, 2)) }
        n("nSetSinCos(JFFFF)V") { vm, a in M(vm, a).m = SkMat.sinCos(vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5)) }
        n("nSetSinCos(JFF)V") { vm, a in M(vm, a).m = SkMat.sinCos(vm.aF(a, 2), vm.aF(a, 3)) }
        n("nSetSkew(JFFFF)V") { vm, a in M(vm, a).m = SkMat.skew(vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5)) }
        n("nSetSkew(JFF)V") { vm, a in M(vm, a).m = SkMat.skew(vm.aF(a, 2), vm.aF(a, 3)) }
        n("nSetConcat(JJJ)V") { vm, a in M(vm, a).m = SkMat.mul(RealGfx.mat(vm.aJ(a, 2)).m, RealGfx.mat(vm.aJ(a, 4)).m) }
        for (k, pre) in [("Pre", true), ("Post", false)] {
            func ap(_ x: SkMat, _ o: [Float]) { if pre { x.pre(o) } else { x.post(o) } }
            n("n\(k)Translate(JFF)V") { vm, a in ap(M(vm, a), SkMat.translate(vm.aF(a, 2), vm.aF(a, 3))) }
            n("n\(k)Scale(JFFFF)V") { vm, a in ap(M(vm, a), SkMat.scale(vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5))) }
            n("n\(k)Scale(JFF)V") { vm, a in ap(M(vm, a), SkMat.scale(vm.aF(a, 2), vm.aF(a, 3))) }
            n("n\(k)Rotate(JFFF)V") { vm, a in ap(M(vm, a), SkMat.rotate(vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4))) }
            n("n\(k)Rotate(JF)V") { vm, a in ap(M(vm, a), SkMat.rotate(vm.aF(a, 2))) }
            n("n\(k)Skew(JFFFF)V") { vm, a in ap(M(vm, a), SkMat.skew(vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5))) }
            n("n\(k)Skew(JFF)V") { vm, a in ap(M(vm, a), SkMat.skew(vm.aF(a, 2), vm.aF(a, 3))) }
            n("n\(k)Concat(JJ)V") { vm, a in ap(M(vm, a), RealGfx.mat(vm.aJ(a, 2)).m) }
        }
        func rectF(_ vm: VM, _ o: VMObject) -> (Float, Float, Float, Float) {
            (vm.fieldF(o, "left"), vm.fieldF(o, "top"), vm.fieldF(o, "right"), vm.fieldF(o, "bottom"))
        }
        func setRectF(_ vm: VM, _ o: VMObject, _ r: (Float, Float, Float, Float)) {
            vm.setFieldF(o, "left", r.0); vm.setFieldF(o, "top", r.1); vm.setFieldF(o, "right", r.2); vm.setFieldF(o, "bottom", r.3)
        }
        n("nSetRectToRect(JLandroid/graphics/RectF;Landroid/graphics/RectF;I)Z") { vm, a in
            vm.ret(M(vm, a).setRectToRect(rectF(vm, try vm.nn(vm.aR(a, 2))), rectF(vm, try vm.nn(vm.aR(a, 3))), vm.aI(a, 4)))
        }
        func pts(_ arr: VMArray, _ off: Int, _ n: Int) -> [(Float, Float)] {
            (0..<n).map { (Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[off + $0 * 2])), Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[off + $0 * 2 + 1]))) }
        }
        n("nSetPolyToPoly(J[FI[FII)Z") { vm, a in
            let src = try vm.nn(vm.aR(a, 2)) as! VMArray, dst = try vm.nn(vm.aR(a, 4)) as! VMArray
            let cnt = Int(vm.aI(a, 6))
            guard cnt <= 4 else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;") }
            vm.ret(M(vm, a).setPolyToPoly(pts(src, Int(vm.aI(a, 3)), cnt), pts(dst, Int(vm.aI(a, 5)), cnt)))
        }
        n("nInvert(JJ)Z") { vm, a in
            guard let inv = M(vm, a).inverted() else { vm.ret(false); return }
            let d = vm.aJ(a, 2); if d != 0 { RealGfx.mat(d).m = inv }
            vm.ret(true)
        }
        // nMapPoints(matrix, dst, dstIndex, src, srcIndex, ptCount, isPts)
        n("nMapPoints(J[FI[FIIZ)V") { vm, a in
            let x = M(vm, a)
            let dst = try vm.nn(vm.aR(a, 2)) as! VMArray, src = try vm.nn(vm.aR(a, 4)) as! VMArray
            let di = Int(vm.aI(a, 3)), si = Int(vm.aI(a, 5)), cnt = Int(vm.aI(a, 6)), isPts = vm.aI(a, 7) != 0
            let input = pts(src, si, cnt)
            for (i, p) in input.enumerated() {
                let (nx, ny) = isPts ? x.mapPoint(p.0, p.1) : x.mapVector(p.0, p.1)
                dst.p[di + i * 2] = Int64(nx.bitPattern); dst.p[di + i * 2 + 1] = Int64(ny.bitPattern)
            }
        }
        n("nMapRect(JLandroid/graphics/RectF;Landroid/graphics/RectF;)Z") { vm, a in
            let x = M(vm, a)
            let r = rectF(vm, try vm.nn(vm.aR(a, 3)))
            setRectF(vm, try vm.nn(vm.aR(a, 2)), x.mapRect(r.0, r.1, r.2, r.3))
            vm.ret(x.rectStaysRect)
        }
        n("nMapRadius(JF)F") { vm, a in
            let x = M(vm, a), r = vm.aF(a, 2)
            let v0 = x.mapVector(r, 0), v1 = x.mapVector(0, r)
            let d0 = (v0.0 * v0.0 + v0.1 * v0.1).squareRoot(), d1 = (v1.0 * v1.0 + v1.1 * v1.1).squareRoot()
            vm.ret((d0 * d1).squareRoot())
        }
        n("nGetValues(J[F)V") { vm, a in
            let arr = try vm.nn(vm.aR(a, 2)) as! VMArray
            for (i, v) in M(vm, a).m.enumerated() { arr.p[i] = Int64(v.bitPattern) }
        }
        n("nSetValues(J[F)V") { vm, a in
            let arr = try vm.nn(vm.aR(a, 2)) as! VMArray
            M(vm, a).m = (0..<9).map { Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[$0])) }
        }
    }
}
