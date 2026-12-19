// RealVector.swift — VectorDrawable と PathParser の native（本物では hwui の VectorDrawable.cpp・PathParser.cpp）
// 絵の木（グループ・道・切り抜き）を持ち、nDraw で Canvas に描く命令を出す。

#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

/// PathParser の PathData（命令の文字と数）
final class VPathData {
    var verbs: [UInt8] = []
    var sizes: [Int] = []
    var points: [Float] = []
    init() {}
    func copy() -> VPathData { let d = VPathData(); d.verbs = verbs; d.sizes = sizes; d.points = points; return d }

    /// "M10,10 l5-5.5.5z" などを読む（本物の PathParser::getPathDataFromAsciiString と同じ数の読み方）
    static func parse(_ s: [UInt8]) -> VPathData? {
        let d = VPathData()
        var i = 0
        func isCmd(_ c: UInt8) -> Bool {
            let ch = Character(UnicodeScalar(c))
            return "MmLlHhVvCcSsQqTtAaZz".contains(ch)
        }
        while i < s.count {
            while i < s.count && !isCmd(s[i]) { if s[i] > 0x20 && s[i] != 0x2C { if !(s[i] == 0x2D || s[i] == 0x2E || (s[i] >= 0x30 && s[i] <= 0x39)) { return nil } }; i += 1 }
            guard i < s.count else { break }
            let cmd = s[i]; i += 1
            var nums: [Float] = []
            // 次の命令までの数
            while i < s.count && !isCmd(s[i]) {
                let c = s[i]
                if c == 0x20 || c == 0x2C || c == 0x0A || c == 0x09 || c == 0x0D { i += 1; continue }
                // 数を 1 つ
                var j = i, seenDot = false, seenExp = false
                if s[j] == 0x2D || s[j] == 0x2B { j += 1 }
                while j < s.count {
                    let ch = s[j]
                    if ch >= 0x30 && ch <= 0x39 { j += 1; continue }
                    if ch == 0x2E && !seenDot && !seenExp { seenDot = true; j += 1; continue }
                    if (ch == 0x65 || ch == 0x45) && !seenExp { seenExp = true; j += 1; if j < s.count && (s[j] == 0x2D || s[j] == 0x2B) { j += 1 }; continue }
                    break
                }
                if j == i { return nil }
                guard let v = Float(String(decoding: s[i..<j], as: UTF8.self)) else { return nil }
                nums.append(v); i = j
            }
            d.verbs.append(cmd); d.sizes.append(nums.count); d.points += nums
        }
        return d
    }

    /// SkPath にする（本物の VectorDrawableUtils::verbsToPath）
    func toPath(_ p: SkPath) {
        var cx: Float = 0, cy: Float = 0, sx: Float = 0, sy: Float = 0   // 今の点・輪郭の始まり
        var ctrlX: Float = 0, ctrlY: Float = 0
        var prev: UInt8 = 0x6D
        var pi = 0
        for (k, cmd) in verbs.enumerated() {
            let n = sizes[k]
            let v = Array(points[pi..<(pi + n)]); pi += n
            let c = Character(UnicodeScalar(cmd))
            let step: Int
            switch c {
            case "z", "Z": p.close(); cx = sx; cy = sy; ctrlX = cx; ctrlY = cy; prev = cmd; continue
            case "m", "M", "l", "L", "t", "T": step = 2
            case "h", "H", "v", "V": step = 1
            case "c", "C": step = 6
            case "s", "S", "q", "Q": step = 4
            case "a", "A": step = 7
            default: step = 2
            }
            var j = 0
            while j + step <= v.count {
                let rel = c.isLowercase
                switch c {
                case "m", "M":
                    let x = rel ? cx + v[j] : v[j], y = rel ? cy + v[j + 1] : v[j + 1]
                    if j == 0 { p.moveTo(x, y); sx = x; sy = y } else { p.lineTo(x, y) }
                    cx = x; cy = y
                case "l", "L":
                    let x = rel ? cx + v[j] : v[j], y = rel ? cy + v[j + 1] : v[j + 1]
                    p.lineTo(x, y); cx = x; cy = y
                case "h", "H": let x = rel ? cx + v[j] : v[j]; p.lineTo(x, cy); cx = x
                case "v", "V": let y = rel ? cy + v[j] : v[j]; p.lineTo(cx, y); cy = y
                case "c", "C":
                    let o: (Float, Float) = rel ? (cx, cy) : (0, 0)
                    p.cubicTo(o.0 + v[j], o.1 + v[j + 1], o.0 + v[j + 2], o.1 + v[j + 3], o.0 + v[j + 4], o.1 + v[j + 5])
                    ctrlX = o.0 + v[j + 2]; ctrlY = o.1 + v[j + 3]; cx = o.0 + v[j + 4]; cy = o.1 + v[j + 5]
                case "s", "S":
                    var rx = cx, ry = cy
                    if "cCsS".contains(Character(UnicodeScalar(prev))) { rx = 2 * cx - ctrlX; ry = 2 * cy - ctrlY }
                    let o: (Float, Float) = rel ? (cx, cy) : (0, 0)
                    p.cubicTo(rx, ry, o.0 + v[j], o.1 + v[j + 1], o.0 + v[j + 2], o.1 + v[j + 3])
                    ctrlX = o.0 + v[j]; ctrlY = o.1 + v[j + 1]; cx = o.0 + v[j + 2]; cy = o.1 + v[j + 3]
                case "q", "Q":
                    let o: (Float, Float) = rel ? (cx, cy) : (0, 0)
                    p.quadTo(o.0 + v[j], o.1 + v[j + 1], o.0 + v[j + 2], o.1 + v[j + 3])
                    ctrlX = o.0 + v[j]; ctrlY = o.1 + v[j + 1]; cx = o.0 + v[j + 2]; cy = o.1 + v[j + 3]
                case "t", "T":
                    var rx = cx, ry = cy
                    if "qQtT".contains(Character(UnicodeScalar(prev))) { rx = 2 * cx - ctrlX; ry = 2 * cy - ctrlY }
                    let x = rel ? cx + v[j] : v[j], y = rel ? cy + v[j + 1] : v[j + 1]
                    p.quadTo(rx, ry, x, y)
                    ctrlX = rx; ctrlY = ry; cx = x; cy = y
                case "a", "A":
                    let x = rel ? cx + v[j + 5] : v[j + 5], y = rel ? cy + v[j + 6] : v[j + 6]
                    VPathData.arc(p, cx, cy, x, y, v[j], v[j + 1], v[j + 2], v[j + 3] != 0, v[j + 4] != 0)
                    cx = x; cy = y; ctrlX = cx; ctrlY = cy
                default: break
                }
                if !"cCsSqQtT".contains(c) { ctrlX = cx; ctrlY = cy }
                prev = cmd
                j += step
            }
            prev = cmd
        }
    }

    /// SVG の弧 → 3 次ベジェ（本物の PathParser の drawArc・arcToBezier）
    static func arc(_ p: SkPath, _ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ a0: Float, _ b0: Float, _ theta: Float, _ largeArc: Bool, _ sweep: Bool) {
        var a = Double(a0), b = Double(b0)
        let thetaD = Double(theta) * .pi / 180
        let cosT = cos(thetaD), sinT = sin(thetaD)
        let X0 = Double(x0), Y0 = Double(y0), X1 = Double(x1), Y1 = Double(y1)
        let x0p = (X0 * cosT + Y0 * sinT) / a, y0p = (-X0 * sinT + Y0 * cosT) / b
        let x1p = (X1 * cosT + Y1 * sinT) / a, y1p = (-X1 * sinT + Y1 * cosT) / b
        let dx = x0p - x1p, dy = y0p - y1p
        let xm = (x0p + x1p) / 2, ym = (y0p + y1p) / 2
        let dsq = dx * dx + dy * dy
        if dsq == 0 { return }
        let disc = 1.0 / dsq - 1.0 / 4.0
        if disc < 0 {
            let adjust = Float(sqrt(dsq) / 1.99999)
            arc(p, x0, y0, x1, y1, a0 * adjust, b0 * adjust, theta, largeArc, sweep)
            return
        }
        let s = sqrt(disc), sdx = s * dx, sdy = s * dy
        var cx: Double, cy: Double
        if largeArc == sweep { cx = xm - sdy; cy = ym + sdx } else { cx = xm + sdy; cy = ym - sdx }
        let eta0 = atan2(y0p - cy, x0p - cx)
        let eta1 = atan2(y1p - cy, x1p - cx)
        var sweepA = eta1 - eta0
        if sweep != (sweepA >= 0) { sweepA += sweepA > 0 ? -2 * .pi : 2 * .pi }
        cx *= a; cy *= b
        let tcx = cx
        cx = cx * cosT - cy * sinT
        cy = tcx * sinT + cy * cosT
        // arcToBezier
        let segs = Int(ceil(abs(sweepA * 4 / .pi)))
        var eta1b = eta0
        let cosTh = cos(thetaD), sinTh = sin(thetaD)
        let cosE = cos(eta1b), sinE = sin(eta1b)
        var ep1x = (-a * cosTh * sinE) - (b * sinTh * cosE)
        var ep1y = (-a * sinTh * sinE) + (b * cosTh * cosE)
        var e1x = X0, e1y = Y0
        let anglePer = sweepA / Double(segs)
        for _ in 0..<segs {
            let eta2 = eta1b + anglePer
            let sinE2 = sin(eta2), cosE2 = cos(eta2)
            let e2x = cx + (a * cosTh * cosE2) - (b * sinTh * sinE2)
            let e2y = cy + (a * sinTh * cosE2) + (b * cosTh * sinE2)
            let ep2x = -a * cosTh * sinE2 - b * sinTh * cosE2
            let ep2y = -a * sinTh * sinE2 + b * cosTh * cosE2
            let tanD = tan((eta2 - eta1b) / 2)
            let alpha = sin(eta2 - eta1b) * (sqrt(4 + 3 * tanD * tanD) - 1) / 3
            let q1x = e1x + alpha * ep1x, q1y = e1y + alpha * ep1y
            let q2x = e2x - alpha * ep2x, q2y = e2y - alpha * ep2y
            p.cubicTo(Float(q1x), Float(q1y), Float(q2x), Float(q2y), Float(e2x), Float(e2y))
            eta1b = eta2; e1x = e2x; e1y = e2y; ep1x = ep2x; ep1y = ep2y
        }
        _ = a; _ = b
        a = 0; b = 0
    }

    func canMorph(_ o: VPathData) -> Bool { verbs == o.verbs && sizes == o.sizes }
    func interpolate(_ from: VPathData, _ to: VPathData, _ t: Float) -> Bool {
        guard from.canMorph(to) else { return false }
        verbs = from.verbs; sizes = from.sizes
        points = zip(from.points, to.points).map { $0 + ($1 - $0) * t }
        return true
    }
}

/// 木の部品
class VNode { var name = "" }
final class VGroup: VNode {
    var rotate: Float = 0, pivotX: Float = 0, pivotY: Float = 0, scaleX: Float = 1, scaleY: Float = 1, transX: Float = 0, transY: Float = 0
    var children: [VNode] = []
    func copy() -> VGroup {
        let g = VGroup(); g.name = name
        (g.rotate, g.pivotX, g.pivotY, g.scaleX, g.scaleY, g.transX, g.transY) = (rotate, pivotX, pivotY, scaleX, scaleY, transX, transY)
        return g
    }
    var matrix: [Float] {
        // 本物: translate(-pivot) → scale → rotate → translate(trans + pivot)
        let m = SkMat()
        m.post(SkMat.translate(-pivotX, -pivotY))
        m.post(SkMat.scale(scaleX, scaleY))
        m.post(SkMat.rotate(rotate))
        m.post(SkMat.translate(transX + pivotX, transY + pivotY))
        return m.m
    }
}
final class VPath: VNode {
    var data = VPathData()
    var isClip = false
    var strokeWidth: Float = 0, strokeColor: Int32 = 0, strokeAlpha: Float = 1
    var fillColor: Int32 = 0, fillAlpha: Float = 1
    var trimStart: Float = 0, trimEnd: Float = 1, trimOffset: Float = 0
    var cap: Int32 = 0, join: Int32 = 0, miter: Float = 4, fillType: Int32 = 0
    var fillShader: Int64 = 0, strokeShader: Int64 = 0
    func copy() -> VPath {
        let p = VPath(); p.name = name; p.data = data.copy(); p.isClip = isClip
        (p.strokeWidth, p.strokeColor, p.strokeAlpha, p.fillColor, p.fillAlpha) = (strokeWidth, strokeColor, strokeAlpha, fillColor, fillAlpha)
        (p.trimStart, p.trimEnd, p.trimOffset, p.cap, p.join, p.miter, p.fillType) = (trimStart, trimEnd, trimOffset, cap, join, miter, fillType)
        (p.fillShader, p.strokeShader) = (fillShader, strokeShader)
        return p
    }
    /// trim（線の一部だけ）を当てた SkPath
    func skPath() -> SkPath {
        let p = SkPath(); data.toPath(p); p.fillType = fillType
        if trimStart == 0 && trimEnd == 1 || isClip { return p }
        let m = SkMeasure(p, false)
        var lens: [Float] = []
        var total: Float = 0
        repeat { lens.append(m.length); total += m.length; m.idx += 1 } while m.idx < m.contours.count
        let out = SkPath()
        var s = (trimStart + trimOffset).truncatingRemainder(dividingBy: 1) * total
        var e = (trimEnd + trimOffset).truncatingRemainder(dividingBy: 1) * total
        if s < 0 { s += total }; if e < 0 { e += total }
        func seg(_ a: Float, _ b: Float) {
            var acc: Float = 0
            for (i, l) in lens.enumerated() {
                let lo = max(a, acc), hi = min(b, acc + l)
                if hi > lo { m.idx = i; _ = m.segment(lo - acc, hi - acc, out, moveTo: true) }
                acc += l
            }
        }
        if s > e { seg(s, total); seg(0, e) } else { seg(s, e) }
        return out
    }
}
final class VTree {
    var root: VGroup
    var vw: Float = 0, vh: Float = 0
    var rootAlpha: Float = 1
    var antiAlias = true
    init(_ r: VGroup) { root = r }
}

extension VM {
    func installRealVector() {
        let VD = "Landroid/graphics/drawable/VectorDrawable;", PP = "Landroid/util/PathParser;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[VD, default: [:]][sig] = f }
        func pp(_ sig: String, _ f: @escaping NativeFn) { natives[PP, default: [:]][sig] = f }
        func H<T>(_ vm: VM, _ a: Int, _ i: Int = 0) -> T? { RealGfx.handles[vm.aJ(a, i)] as? T }

        // VirtualRefBasePtr（C++ の参照の数。Swift の表は ARC 以外で消さないので何もしない）
        natives["Lcom/android/internal/util/VirtualRefBasePtr;", default: [:]]["nIncStrong(J)V"] = { _, _ in }
        natives["Lcom/android/internal/util/VirtualRefBasePtr;", default: [:]]["nDecStrong(J)V"] = { _, _ in }
        // PathParser
        pp("nCreateEmptyPathData()J") { vm, _ in vm.ret(RealGfx.newHandle(VPathData())) }
        pp("nCreatePathData(J)J") { vm, a in vm.ret(RealGfx.newHandle((H(vm, a) as VPathData?)?.copy() ?? VPathData())) }
        pp("nCreatePathDataFromString(Ljava/lang/String;I)J") { vm, a in
            let s = Array((try vm.nnS(vm.aR(a, 0))).string.utf8)
            guard let d = VPathData.parse(s) else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Failed to parse path string: " + String(decoding: s, as: UTF8.self)) }
            vm.ret(RealGfx.newHandle(d))
        }
        pp("nParseStringForPath(JLjava/lang/String;I)V") { vm, a in
            let s = Array((try vm.nnS(vm.aR(a, 2))).string.utf8)
            guard let d = VPathData.parse(s) else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Failed to parse path string: " + String(decoding: s, as: UTF8.self)) }
            let p = RealGfx.path(vm.aJ(a, 0)); d.toPath(p)
        }
        pp("nCreatePathFromPathData(JJ)V") { vm, a in
            let p = RealGfx.path(vm.aJ(a, 0))
            if let d = RealGfx.handles[vm.aJ(a, 2)] as? VPathData { d.toPath(p) }
        }
        pp("nSetPathData(JJ)V") { vm, a in
            if let d: VPathData = H(vm, a), let s = RealGfx.handles[vm.aJ(a, 2)] as? VPathData { d.verbs = s.verbs; d.sizes = s.sizes; d.points = s.points }
        }
        pp("nCanMorph(JJ)Z") { vm, a in
            guard let x: VPathData = H(vm, a), let y = RealGfx.handles[vm.aJ(a, 2)] as? VPathData else { vm.ret(false); return }
            vm.ret(x.canMorph(y))
        }
        pp("nInterpolatePathData(JJJF)Z") { vm, a in
            guard let out: VPathData = H(vm, a), let f = RealGfx.handles[vm.aJ(a, 2)] as? VPathData, let t = RealGfx.handles[vm.aJ(a, 4)] as? VPathData else { vm.ret(false); return }
            vm.ret(out.interpolate(f, t, vm.aF(a, 6)))
        }
        pp("nFinalize(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }

        // AnimatedVectorDrawable の RenderThread 側の動き（本物は hwui の PropertyValuesAnimatorSet）。
        // ソフトウェアの Canvas では、本物も AnimatedVectorDrawable.draw が UI スレッドの動き（Java の ObjectAnimator）に切り替える。
        // ここでは入れ物（番号）だけ作り、中身は覚えておく
        let AVD = "Landroid/graphics/drawable/AnimatedVectorDrawable;"
        func av(_ sig: String, _ f: @escaping NativeFn) { natives[AVD, default: [:]][sig] = f }
        final class AVDSet { var animators: [(holder: Int64, interp: Int64, delay: Int64, dur: Int64, rep: Int32, mode: Int32)] = []; var target: Int64 = 0 }
        final class AVDHolder { var kind: String; var ptr: Int64; var prop: Int32; var a: Double; var b: Double; var data: [Int64] = []
            init(_ k: String, _ p: Int64, _ pr: Int32, _ a: Double, _ b: Double) { kind = k; ptr = p; prop = pr; self.a = a; self.b = b } }
        // NativeInterpolatorFactory（RenderThread で使う動きの曲線。本物は hwui の Interpolator.cpp）。種類と数を持つ
        final class SInterp { let kind: String; let args: [Float]; let xs: [Float]; init(_ k: String, _ a: [Float] = [], _ x: [Float] = []) { kind = k; args = a; xs = x } }
        let NIF = "Landroid/graphics/animation/NativeInterpolatorFactory;"
        func ni(_ sig: String, _ f: @escaping NativeFn) { natives[NIF, default: [:]][sig] = f }
        func floats(_ o: VMObject?) -> [Float] { ((o as? VMArray)?.p ?? []).map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) } }
        ni("createAccelerateDecelerateInterpolator()J") { vm, _ in vm.ret(RealGfx.newHandle(SInterp("accdec"))) }
        ni("createBounceInterpolator()J") { vm, _ in vm.ret(RealGfx.newHandle(SInterp("bounce"))) }
        ni("createLinearInterpolator()J") { vm, _ in vm.ret(RealGfx.newHandle(SInterp("linear"))) }
        for k in ["Accelerate", "Anticipate", "AnticipateOvershoot", "Cycle", "Decelerate", "Overshoot"] {
            ni("create\(k)Interpolator(F)J") { vm, a in vm.ret(RealGfx.newHandle(SInterp(k, [vm.aF(a, 0)]))) }
        }
        ni("createLutInterpolator([F)J") { vm, a in vm.ret(RealGfx.newHandle(SInterp("lut", floats(vm.aR(a, 0))))) }
        ni("createPathInterpolator([F[F)J") { vm, a in vm.ret(RealGfx.newHandle(SInterp("path", floats(vm.aR(a, 1)), floats(vm.aR(a, 0))))) }
        av("nCreateAnimatorSet()J") { vm, _ in vm.ret(RealGfx.newHandle(AVDSet())) }
        av("nSetVectorDrawableTarget(JJ)V") { vm, a in (RealGfx.handles[vm.aJ(a, 0)] as? AVDSet)?.target = vm.aJ(a, 2) }
        av("nAddAnimator(JJJJJII)V") { vm, a in
            (RealGfx.handles[vm.aJ(a, 0)] as? AVDSet)?.animators.append((vm.aJ(a, 2), vm.aJ(a, 4), vm.aJ(a, 6), vm.aJ(a, 8), vm.aI(a, 10), vm.aI(a, 11)))
        }
        av("nCreateGroupPropertyHolder(JIFF)J") { vm, a in vm.ret(RealGfx.newHandle(AVDHolder("group", vm.aJ(a, 0), vm.aI(a, 2), Double(vm.aF(a, 3)), Double(vm.aF(a, 4))))) }
        av("nCreatePathDataPropertyHolder(JJJ)J") { vm, a in vm.ret(RealGfx.newHandle(AVDHolder("pathData", vm.aJ(a, 0), 0, Double(vm.aJ(a, 2)), Double(vm.aJ(a, 4))))) }
        av("nCreatePathColorPropertyHolder(JIII)J") { vm, a in vm.ret(RealGfx.newHandle(AVDHolder("pathColor", vm.aJ(a, 0), vm.aI(a, 2), Double(vm.aI(a, 3)), Double(vm.aI(a, 4))))) }
        av("nCreatePathPropertyHolder(JIFF)J") { vm, a in vm.ret(RealGfx.newHandle(AVDHolder("path", vm.aJ(a, 0), vm.aI(a, 2), Double(vm.aF(a, 3)), Double(vm.aF(a, 4))))) }
        av("nCreateRootAlphaPropertyHolder(JFF)J") { vm, a in vm.ret(RealGfx.newHandle(AVDHolder("rootAlpha", vm.aJ(a, 0), 0, Double(vm.aF(a, 2)), Double(vm.aF(a, 3))))) }
        av("nSetPropertyHolderData(J[FI)V") { vm, a in (RealGfx.handles[vm.aJ(a, 0)] as? AVDHolder)?.data = (vm.aR(a, 2) as? VMArray).map { Array($0.p) } ?? [] }
        av("nSetPropertyHolderData(J[II)V") { vm, a in (RealGfx.handles[vm.aJ(a, 0)] as? AVDHolder)?.data = (vm.aR(a, 2) as? VMArray).map { Array($0.p) } ?? [] }
        av("nStart(JLandroid/graphics/drawable/AnimatedVectorDrawable$VectorDrawableAnimatorRT;I)V") { _, _ in }
        av("nReverse(JLandroid/graphics/drawable/AnimatedVectorDrawable$VectorDrawableAnimatorRT;I)V") { _, _ in }
        av("nEnd(J)V") { _, _ in }
        av("nReset(J)V") { _, _ in }

        // 木
        n("nCreateTree(J)J") { vm, a in vm.ret(RealGfx.newHandle(VTree((H(vm, a) as VGroup?) ?? VGroup()))) }
        n("nCreateTreeFromCopy(JJ)J") { vm, a in
            let src: VTree? = H(vm, a)
            let t = VTree((RealGfx.handles[vm.aJ(a, 2)] as? VGroup) ?? VGroup())
            if let s = src { t.vw = s.vw; t.vh = s.vh; t.rootAlpha = s.rootAlpha; t.antiAlias = s.antiAlias }
            vm.ret(RealGfx.newHandle(t))
        }
        n("nSetRendererViewportSize(JFF)V") { vm, a in if let t: VTree = H(vm, a) { t.vw = vm.aF(a, 2); t.vh = vm.aF(a, 3) } }
        n("nSetRootAlpha(JF)Z") { vm, a in if let t: VTree = H(vm, a) { t.rootAlpha = vm.aF(a, 2) }; vm.ret(true) }
        n("nGetRootAlpha(J)F") { vm, a in vm.ret((H(vm, a) as VTree?)?.rootAlpha ?? 1) }
        n("nSetAntiAlias(JZ)V") { vm, a in (H(vm, a) as VTree?)?.antiAlias = vm.aI(a, 2) != 0 }
        n("nSetAllowCaching(JZ)V") { _, _ in }
        n("nCreateGroup()J") { vm, _ in vm.ret(RealGfx.newHandle(VGroup())) }
        n("nCreateGroup(J)J") { vm, a in vm.ret(RealGfx.newHandle((H(vm, a) as VGroup?)?.copy() ?? VGroup())) }
        n("nCreateFullPath()J") { vm, _ in vm.ret(RealGfx.newHandle(VPath())) }
        n("nCreateFullPath(J)J") { vm, a in vm.ret(RealGfx.newHandle((H(vm, a) as VPath?)?.copy() ?? VPath())) }
        n("nCreateClipPath()J") { vm, _ in let p = VPath(); p.isClip = true; vm.ret(RealGfx.newHandle(p)) }
        n("nCreateClipPath(J)J") { vm, a in let p = (H(vm, a) as VPath?)?.copy() ?? VPath(); p.isClip = true; vm.ret(RealGfx.newHandle(p)) }
        n("nSetName(JLjava/lang/String;)V") { vm, a in (H(vm, a) as VNode?)?.name = (vm.aR(a, 2) as? VMString)?.string ?? "" }
        n("nAddChild(JJ)V") { vm, a in
            if let g: VGroup = H(vm, a), let c = RealGfx.handles[vm.aJ(a, 2)] as? VNode { g.children.append(c) }
        }
        n("nSetPathString(JLjava/lang/String;I)V") { vm, a in
            guard let p: VPath = H(vm, a) else { return }
            let s = Array((try vm.nnS(vm.aR(a, 2))).string.utf8)
            guard let d = VPathData.parse(s) else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Failed to parse path string") }
            p.data = d
        }
        n("nSetPathData(JJ)V") { vm, a in
            if let p: VPath = H(vm, a), let d = RealGfx.handles[vm.aJ(a, 2)] as? VPathData { p.data = d.copy() }
        }
        // グループ: [rotate, pivotX, pivotY, scaleX, scaleY, translateX, translateY]
        n("nGetGroupProperties(J[FI)Z") { vm, a in
            guard let g: VGroup = H(vm, a), let arr = vm.aR(a, 2) as? VMArray else { vm.ret(false); return }
            let v = [g.rotate, g.pivotX, g.pivotY, g.scaleX, g.scaleY, g.transX, g.transY]
            for i in 0..<min(arr.count, v.count) { arr.p[i] = Int64(v[i].bitPattern) }
            vm.ret(true)
        }
        n("nUpdateGroupProperties(JFFFFFFF)V") { vm, a in
            guard let g: VGroup = H(vm, a) else { return }
            (g.rotate, g.pivotX, g.pivotY, g.scaleX, g.scaleY, g.transX, g.transY) = (vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5), vm.aF(a, 6), vm.aF(a, 7), vm.aF(a, 8))
        }
        let gfs: [(String, ReferenceWritableKeyPath<VGroup, Float>)] = [("Rotation", \.rotate), ("PivotX", \.pivotX), ("PivotY", \.pivotY),
            ("ScaleX", \.scaleX), ("ScaleY", \.scaleY), ("TranslateX", \.transX), ("TranslateY", \.transY)]
        for (k, kp) in gfs {
            n("nGet\(k)(J)F") { vm, a in vm.ret((H(vm, a) as VGroup?)?[keyPath: kp] ?? 0) }
            n("nSet\(k)(JF)V") { vm, a in (H(vm, a) as VGroup?)?[keyPath: kp] = vm.aF(a, 2) }
        }
        // 道の性質（本物の FullPathProperties::PrimitiveFields と同じ並び。リトルエンディアン）
        n("nGetFullPathProperties(J[BI)Z") { vm, a in
            guard let p: VPath = H(vm, a), let arr = vm.aR(a, 2) as? VMArray else { vm.ret(false); return }
            var b: [UInt8] = []
            func u32(_ v: UInt32) { b += [UInt8(v & 0xff), UInt8((v >> 8) & 0xff), UInt8((v >> 16) & 0xff), UInt8(v >> 24)] }
            u32(p.strokeWidth.bitPattern); u32(UInt32(bitPattern: p.strokeColor)); u32(p.strokeAlpha.bitPattern)
            u32(UInt32(bitPattern: p.fillColor)); u32(p.fillAlpha.bitPattern); u32(p.trimStart.bitPattern); u32(p.trimEnd.bitPattern)
            u32(p.trimOffset.bitPattern); u32(UInt32(bitPattern: p.cap)); u32(UInt32(bitPattern: p.join)); u32(p.miter.bitPattern)
            u32(UInt32(bitPattern: p.fillType))
            for i in 0..<min(arr.count, b.count) { arr.p[i] = Int64(Int8(bitPattern: b[i])) }
            vm.ret(true)
        }
        // nUpdateFullPathProperties(path, strokeWidth, strokeColor, strokeAlpha, fillColor, fillAlpha, trimStart, trimEnd, trimOffset, miter, cap, join, fillType)
        n("nUpdateFullPathProperties(JFIFIFFFFFIII)V") { vm, a in
            guard let p: VPath = H(vm, a) else { return }
            p.strokeWidth = vm.aF(a, 2); p.strokeColor = vm.aI(a, 3); p.strokeAlpha = vm.aF(a, 4)
            p.fillColor = vm.aI(a, 5); p.fillAlpha = vm.aF(a, 6)
            p.trimStart = vm.aF(a, 7); p.trimEnd = vm.aF(a, 8); p.trimOffset = vm.aF(a, 9)
            p.miter = vm.aF(a, 10); p.cap = vm.aI(a, 11); p.join = vm.aI(a, 12); p.fillType = vm.aI(a, 13)
        }
        n("nUpdateFullPathFillGradient(JJ)V") { vm, a in (H(vm, a) as VPath?)?.fillShader = vm.aJ(a, 2) }
        n("nUpdateFullPathStrokeGradient(JJ)V") { vm, a in (H(vm, a) as VPath?)?.strokeShader = vm.aJ(a, 2) }
        let pfs: [(String, ReferenceWritableKeyPath<VPath, Float>)] = [("StrokeWidth", \.strokeWidth), ("StrokeAlpha", \.strokeAlpha),
            ("FillAlpha", \.fillAlpha), ("TrimPathStart", \.trimStart), ("TrimPathEnd", \.trimEnd), ("TrimPathOffset", \.trimOffset)]
        for (k, kp) in pfs {
            n("nGet\(k)(J)F") { vm, a in vm.ret((H(vm, a) as VPath?)?[keyPath: kp] ?? 0) }
            n("nSet\(k)(JF)V") { vm, a in (H(vm, a) as VPath?)?[keyPath: kp] = vm.aF(a, 2) }
        }
        for (k, kp) in [("StrokeColor", \VPath.strokeColor), ("FillColor", \VPath.fillColor)] {
            n("nGet\(k)(J)I") { vm, a in vm.ret((H(vm, a) as VPath?)?[keyPath: kp] ?? 0) }
            n("nSet\(k)(JI)V") { vm, a in (H(vm, a) as VPath?)?[keyPath: kp] = vm.aI(a, 2) }
        }

        // nDraw(tree, canvas, colorFilter, bounds, needsMirroring, canReuseCache): 描いた画素の数を返す
        n("nDraw(JJJLandroid/graphics/Rect;ZZ)I") { vm, a in
            guard let t: VTree = H(vm, a), let r = vm.aR(a, 6) else { vm.ret(Int32(0)); return }
            let c = RealGfx.canvas(vm.aJ(a, 2))
            let l = Float(vm.fieldI(r, "left")), tp = Float(vm.fieldI(r, "top")), rr = Float(vm.fieldI(r, "right")), b = Float(vm.fieldI(r, "bottom"))
            let w = rr - l, h = b - tp
            guard w > 0, h > 0, t.vw > 0, t.vh > 0 else { vm.ret(Int32(0)); return }
            let cf = vm.aJ(a, 4)
            c.begin()
            // 本物は一度 Bitmap に描いて、rootAlpha と colorFilter（tint）を付けて重ねる → ページの重ね描き（L）で同じことをする
            _ = c.save(layer: true)
            let filt = cf != 0 ? RealGfx.colorFilterSpec(cf) : ""
            GfxOut.emit(["L", String(Int((t.rootAlpha * 255).rounded())), GfxOut.f(l), GfxOut.f(tp), GfxOut.f(rr), GfxOut.f(b),
                         filt.isEmpty ? "" : "ff000000,0,0,0,0,1,,,,,\(filt)"])
            let m = c.mat
            m.pre(SkMat.translate(l, tp))
            if vm.aI(a, 7) != 0 { m.pre(SkMat.translate(w, 0)); m.pre(SkMat.scale(-1, 1)) }
            m.pre(SkMat.scale(w / t.vw, h / t.vh))
            c.top.m = m.m
            vm.drawVGroup(t.root, c, t)
            _ = c.restore()
            vm.ret(Int32(w * h))
        }
    }

    func drawVGroup(_ g: VGroup, _ c: SCanvas, _ t: VTree) {
        _ = c.save()
        let m = c.mat; m.pre(g.matrix); c.top.m = m.m
        for ch in g.children {
            if let sub = ch as? VGroup { drawVGroup(sub, c, t); continue }
            guard let p = ch as? VPath else { continue }
            let sp = p.skPath()
            c.begin()
            if p.isClip {
                GfxOut.emit(["C", "p", "1", RealGfx.pathSpec(sp)])
                continue
            }
            func colorSpec(_ col: Int32, _ alpha: Float) -> String {
                let u = UInt32(bitPattern: col)
                let al = UInt32(max(0, min(255, (Float(u >> 24) * alpha).rounded())))
                return String((u & 0x00ffffff) | al << 24, radix: 16)
            }
            if p.fillColor != 0 || p.fillShader != 0 {
                var spec = [colorSpec(p.fillColor, p.fillAlpha), "0", "0", "0", "0", t.antiAlias ? "1" : "0", ""]
                if p.fillShader != 0 { spec.append(RealGfx.shaderSpec(p.fillShader)) }
                GfxOut.emit(["p", RealGfx.pathSpec(sp), spec.joined(separator: ",")])
            }
            if (p.strokeColor != 0 || p.strokeShader != 0) && p.strokeWidth > 0 {
                var spec = [colorSpec(p.strokeColor, p.strokeAlpha), "1", GfxOut.f(p.strokeWidth), String(p.cap), String(p.join), t.antiAlias ? "1" : "0", ""]
                spec.append(p.strokeShader != 0 ? RealGfx.shaderSpec(p.strokeShader) : "")
                spec += ["", "", "", "", GfxOut.f(p.miter)]
                GfxOut.emit(["p", RealGfx.pathSpec(sp), spec.joined(separator: ",")])
            }
        }
        _ = c.restore()
    }
}
