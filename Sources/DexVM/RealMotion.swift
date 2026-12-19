// RealMotion.swift — android.view.MotionEvent・VelocityTracker の native（本物では libinput の MotionEvent・VelocityTracker と
// libandroid_runtime の android_view_MotionEvent.cpp）。
// 本物と同じく、点の座標は「生の座標」で持ち、見せる時に transform（窓の中の位置ずらし・Matrix）を掛ける。
#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

/// ui::Transform（2D のアフィン。x' = a x + b y + c、y' = d x + e y + f）
struct STransform {
    var a: Float = 1, b: Float = 0, c: Float = 0, d: Float = 0, e: Float = 1, f: Float = 0
    static let identity = STransform()
    init() {}
    init(tx: Float, ty: Float) { c = tx; f = ty }
    init(_ m: [Float]) { a = m[0]; b = m[1]; c = m[2]; d = m[3]; e = m[4]; f = m[5] }
    func apply(_ x: Float, _ y: Float) -> (Float, Float) { (a * x + b * y + c, d * x + e * y + f) }
    func applyNoTranslate(_ x: Float, _ y: Float) -> (Float, Float) { (a * x + b * y, d * x + e * y) }
    /// self × o（o を先に掛ける）
    func mul(_ o: STransform) -> STransform {
        var r = STransform()
        r.a = a * o.a + b * o.d; r.b = a * o.b + b * o.e; r.c = a * o.c + b * o.f + c
        r.d = d * o.a + e * o.d; r.e = d * o.b + e * o.e; r.f = d * o.c + e * o.f + f
        return r
    }
    func inverse() -> STransform {
        let det = a * e - b * d
        guard det != 0 else { return STransform() }
        var r = STransform()
        r.a = e / det; r.b = -b / det; r.d = -d / det; r.e = a / det
        r.c = -(r.a * c + r.b * f); r.f = -(r.d * c + r.e * f)
        return r
    }
    /// 時計回りの角度（縦から）を変換する（libinput の transformAngle）
    func angle(_ rad: Float) -> Float {
        let (x, y) = applyNoTranslate(sin(rad), -cos(rad))
        if x == 0 && y == 0 { return rad }
        return atan2(x, -y)
    }
    /// 回転（Surface.ROTATION_*）。拡大・平行移動だけなら 0
    var rotation: Int32 {
        if b == 0 && d == 0 { return a >= 0 && e >= 0 ? 0 : 2 }
        if a == 0 && e == 0 { return b < 0 ? 1 : 3 }
        return -1
    }
}

/// PointerCoords（64 本の軸。bits は上の桁から: 軸 n は 1 << (63 - n)）
struct SCoords {
    var bits: UInt64 = 0
    var v = [Float](repeating: 0, count: 64)
    var resampled = false
    static func bit(_ axis: Int) -> UInt64 { UInt64(1) << UInt64(63 - axis) }
    func get(_ axis: Int) -> Float { axis >= 0 && axis < 64 && bits & SCoords.bit(axis) != 0 ? v[axis] : 0 }
    mutating func set(_ axis: Int, _ value: Float) {
        guard axis >= 0 && axis < 64 else { return }
        if bits & SCoords.bit(axis) == 0 && value == 0 { return }
        bits |= SCoords.bit(axis); v[axis] = value
    }
    /// 座標の変換（PointerCoords::transform）
    mutating func transform(_ t: STransform) {
        let (x, y) = t.apply(get(SMotion.X), get(SMotion.Y))
        set(SMotion.X, x); set(SMotion.Y, y)
        if bits & (SCoords.bit(SMotion.RELX) | SCoords.bit(SMotion.RELY)) != 0 {
            let (rx, ry) = t.applyNoTranslate(get(SMotion.RELX), get(SMotion.RELY))
            set(SMotion.RELX, rx); set(SMotion.RELY, ry)
        }
        if bits & SCoords.bit(SMotion.ORIENT) != 0 { set(SMotion.ORIENT, t.angle(get(SMotion.ORIENT))) }
    }
    mutating func scale(_ s: Float) {
        for ax in [SMotion.X, SMotion.Y, 4, 5, 6, 7, SMotion.RELX, SMotion.RELY] where bits & SCoords.bit(ax) != 0 { v[ax] *= s }
    }
}

/// libinput の MotionEvent
final class SMotion {
    static let X = 0, Y = 1, ORIENT = 8, RELX = 27, RELY = 28
    nonisolated(unsafe) static var nextId: Int32 = 0x1000

    var id: Int32 = 0, deviceId: Int32 = 0, source: Int32 = 0, displayId: Int32 = 0
    var action: Int32 = 0, actionButton: Int32 = 0, flags: Int32 = 0, edgeFlags: Int32 = 0
    var metaState: Int32 = 0, buttonState: Int32 = 0, classification: Int32 = 0
    var transform = STransform(), rawTransform = STransform()
    var xPrecision: Float = 1, yPrecision: Float = 1
    var rawXCursor: Float = .nan, rawYCursor: Float = .nan
    var downTime: Int64 = 0
    var props: [(id: Int32, tool: Int32)] = []
    var times: [Int64] = []
    /// 試料（時刻）ごとに、点の数だけ
    var coords: [SCoords] = []

    var pointerCount: Int { props.count }
    var historySize: Int { max(0, times.count - 1) }

    func copy(from s: SMotion, keepHistory: Bool) {
        id = s.id; deviceId = s.deviceId; source = s.source; displayId = s.displayId
        action = s.action; actionButton = s.actionButton; flags = s.flags; edgeFlags = s.edgeFlags
        metaState = s.metaState; buttonState = s.buttonState; classification = s.classification
        transform = s.transform; rawTransform = s.rawTransform; xPrecision = s.xPrecision; yPrecision = s.yPrecision
        rawXCursor = s.rawXCursor; rawYCursor = s.rawYCursor; downTime = s.downTime; props = s.props
        if keepHistory { times = s.times; coords = s.coords } else {
            times = s.times.last.map { [$0] } ?? []
            coords = Array(s.coords.suffix(s.pointerCount))
        }
    }
    /// 試料 h（-1 = いま）の i 番の点
    func raw(_ i: Int, _ h: Int) -> SCoords? {
        guard i >= 0 && i < pointerCount else { return nil }
        let sample = h < 0 ? times.count - 1 : h
        guard sample >= 0 && sample < times.count else { return nil }
        return coords[sample * pointerCount + i]
    }
    /// calculateTransformedAxisValue
    static func axisValue(_ axis: Int, _ source: Int32, _ t: STransform, _ c: SCoords) -> Float {
        // 指す道具（画面のタッチ・マウスなど）でなければ変換しない
        if source & 0x2 == 0 { return c.get(axis) }
        switch axis {
        case X, Y:
            let (x, y) = t.apply(c.get(X), c.get(Y)); return axis == X ? x : y
        case RELX, RELY:
            let (x, y) = t.applyNoTranslate(c.get(RELX), c.get(RELY)); return axis == RELX ? x : y
        case ORIENT:
            return t.angle(c.get(ORIENT))
        default:
            return c.get(axis)
        }
    }
    static func isTouch(_ source: Int32, _ action: Int32) -> Bool {
        guard source & 0x2 == 0x2 else { return false }
        switch action & 0xff { case 0, 1, 2, 3, 4, 5, 6: return true; default: return false }
    }
}

/// VelocityTracker（本物の既定: 最小二乗法 2 次、100ms の中の 20 個まで）
final class SVelocity {
    struct Move { var time: Int64; var pos: [Int32: (Float, Float)] }
    var moves: [Move] = []
    var velocity: [Int32: (Float, Float)] = [:]
    let strategy: Int32
    init(_ s: Int32) { strategy = s }

    func add(_ ev: SMotion) {
        let act = ev.action & 0xff
        // 押した・離した・指が増えた時は、前のものを消す（本物の addMovement と同じ）
        if act == 0 || act == 9 { moves.removeAll() }
        if act == 1 || act == 3 || act == 6 { return }
        if act != 0 && act != 2 && act != 5 && act != 7 && act != 9 { return }
        for h in 0...ev.historySize {
            var pos: [Int32: (Float, Float)] = [:]
            for i in 0..<ev.pointerCount {
                guard let c = ev.raw(i, h) else { continue }
                pos[ev.props[i].id] = (SMotion.axisValue(SMotion.X, ev.source, ev.rawTransform, c), SMotion.axisValue(SMotion.Y, ev.source, ev.rawTransform, c))
            }
            let t = ev.times[h]
            // 40ms 以上あいたら前のものは使わない
            if let last = moves.last, t - last.time > 40_000_000 { moves.removeAll() }
            moves.append(Move(time: t, pos: pos))
            if moves.count > 20 { moves.removeFirst() }
        }
    }
    /// 2 次の最小二乗（重みなし）で、いまの時刻での傾き
    func solve(_ id: Int32, _ pick: ((Float, Float)) -> Float) -> Float? {
        guard let newest = moves.last else { return nil }
        var xs: [Double] = [], ys: [Double] = []
        for m in moves.reversed() {
            if newest.time - m.time > 100_000_000 { break }
            guard let p = m.pos[id] else { break }
            xs.append(Double(m.time - newest.time) / 1e9); ys.append(Double(pick(p)))
        }
        let n = xs.count
        if n < 2 { return 0 }
        if n == 2 { return xs[0] == xs[1] ? 0 : Float((ys[0] - ys[1]) / (xs[0] - xs[1])) }
        // y = b0 + b1 x + b2 x^2 の正規方程式
        var s = [Double](repeating: 0, count: 5), t = [Double](repeating: 0, count: 3)
        for i in 0..<n {
            var p = 1.0
            for k in 0..<5 { s[k] += p; if k < 3 { t[k] += p * ys[i] }; p *= xs[i] }
        }
        let m = [[s[0], s[1], s[2]], [s[1], s[2], s[3]], [s[2], s[3], s[4]]]
        func det(_ a: [[Double]]) -> Double {
            a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0]) + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0])
        }
        let D = det(m)
        if abs(D) < 1e-12 {
            // 2 次が解けない時は 1 次
            let mx = xs.reduce(0, +) / Double(n), my = ys.reduce(0, +) / Double(n)
            var num = 0.0, den = 0.0
            for i in 0..<n { num += (xs[i] - mx) * (ys[i] - my); den += (xs[i] - mx) * (xs[i] - mx) }
            return den == 0 ? 0 : Float(num / den)
        }
        var m1 = m
        for r in 0..<3 { m1[r][1] = t[r] }
        return Float(det(m1) / D)
    }
    func compute(units: Int32, max: Float) {
        velocity.removeAll()
        guard let newest = moves.last else { return }
        for id in newest.pos.keys {
            // 単位: px/秒 × units/1000
            let vx = (solve(id) { $0.0 } ?? 0) * Float(units) / 1000
            let vy = (solve(id) { $0.1 } ?? 0) * Float(units) / 1000
            velocity[id] = (Swift.max(-max, Swift.min(max, vx)), Swift.max(-max, Swift.min(max, vy)))
        }
    }
}

extension VM {
    func installRealMotion() {
        let ME = "Landroid/view/MotionEvent;", VT = "Landroid/view/VelocityTracker;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[ME, default: [:]][sig] = f }
        func ev(_ vm: VM, _ a: Int, _ i: Int = 0) throws -> SMotion {
            guard let e = RealGfx.handles[vm.aJ(a, i)] as? SMotion else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "MotionEvent がありません") }
            return e
        }
        // Java の PointerCoords → 生の座標
        func toNative(_ vm: VM, _ o: VMObject) -> SCoords {
            var c = SCoords()
            let named: [(String, Int)] = [("x", 0), ("y", 1), ("pressure", 2), ("size", 3), ("touchMajor", 4), ("touchMinor", 5),
                                          ("toolMajor", 6), ("toolMinor", 7), ("orientation", 8), ("relativeX", 27), ("relativeY", 28)]
            for (f, ax) in named { c.set(ax, vm.fieldF(o, f)) }
            c.resampled = vm.fieldI(o, "isResampled") != 0
            if let f = o.cls.findField("mPackedAxisBits") {
                var bits = UInt64(bitPattern: o.fp[f.slot])
                let vals = (vm.fieldR(o, "mPackedAxisValues") as? VMArray)?.p ?? []
                var i = 0
                while bits != 0 {
                    let ax = bits.leadingZeroBitCount
                    bits &= ~SCoords.bit(ax)
                    if i < vals.count { c.set(ax, Float(bitPattern: UInt32(truncatingIfNeeded: vals[i]))) }
                    i += 1
                }
            }
            return c
        }
        // 生の座標 → Java の PointerCoords（transform を掛けて）
        func fromNative(_ vm: VM, _ c: SCoords, _ source: Int32, _ t: STransform, _ o: VMObject) throws {
            var bits = c.bits
            let named: [(String, Int)] = [("x", 0), ("y", 1), ("pressure", 2), ("size", 3), ("touchMajor", 4), ("touchMinor", 5),
                                          ("toolMajor", 6), ("toolMinor", 7), ("orientation", 8), ("relativeX", 27), ("relativeY", 28)]
            for (f, ax) in named {
                vm.setFieldF(o, f, SMotion.axisValue(ax, source, t, c))
                bits &= ~SCoords.bit(ax)
            }
            vm.setFieldI(o, "isResampled", c.resampled ? 1 : 0)
            guard let bf = o.cls.findField("mPackedAxisBits") else { return }
            o.fp[bf.slot] = Int64(bitPattern: bits)
            if bits != 0 {
                let cnt = bits.nonzeroBitCount
                var arr = vm.fieldR(o, "mPackedAxisValues") as? VMArray
                if arr == nil || arr!.p.count < cnt {
                    arr = try vm.newArray("[F", cnt)
                    if let f = o.cls.findField("mPackedAxisValues") { o.fr[f.slot] = arr }
                }
                var i = 0, b = bits
                while b != 0 {
                    let ax = b.leadingZeroBitCount
                    b &= ~SCoords.bit(ax)
                    arr!.p[i] = Int64(SMotion.axisValue(ax, source, t, c).bitPattern); i += 1
                }
            }
        }
        let HISTORY_CURRENT = Int32.min

        // 引数の番号: J は 2 つぶん
        n("nativeInitialize(JIIIIIIIIIFFFFJJI[Landroid/view/MotionEvent$PointerProperties;[Landroid/view/MotionEvent$PointerCoords;)J") { vm, a in
            let ptr = vm.aJ(a, 0)
            let e = (RealGfx.handles[ptr] as? SMotion) ?? SMotion()
            let count = Int(vm.aI(a, 19))
            guard count > 0, let pa = vm.aR(a, 20) as? VMArray, let ca = vm.aR(a, 21) as? VMArray, pa.r.count >= count, ca.r.count >= count else {
                throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "pointerCount must be at least 1")
            }
            let t = STransform(tx: vm.aF(a, 11), ty: vm.aF(a, 12))
            let inv = t.inverse()
            var props: [(id: Int32, tool: Int32)] = [], coords: [SCoords] = []
            for i in 0..<count {
                guard let po = pa.r[i] as? VMObject, let co = ca.r[i] as? VMObject else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "null pointer") }
                props.append((vm.fieldI(po, "id"), vm.fieldI(po, "toolType")))
                var c = toNative(vm, co); c.transform(inv); coords.append(c)
            }
            SMotion.nextId &+= 1
            e.id = SMotion.nextId
            e.deviceId = vm.aI(a, 2); e.source = vm.aI(a, 3); e.displayId = vm.aI(a, 4); e.action = vm.aI(a, 5); e.actionButton = 0
            e.flags = vm.aI(a, 6); e.edgeFlags = vm.aI(a, 7); e.metaState = vm.aI(a, 8); e.buttonState = vm.aI(a, 9); e.classification = vm.aI(a, 10)
            e.transform = t; e.rawTransform = STransform()
            e.xPrecision = vm.aF(a, 13); e.yPrecision = vm.aF(a, 14); e.rawXCursor = .nan; e.rawYCursor = .nan
            e.downTime = vm.aJ(a, 15); e.times = [vm.aJ(a, 17)]
            e.props = props; e.coords = coords
            vm.ret(ptr != 0 && RealGfx.handles[ptr] != nil ? ptr : RealGfx.newHandle(e))
        }
        n("nativeDispose(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n("nativeAddBatch(JJ[Landroid/view/MotionEvent$PointerCoords;I)V") { vm, a in
            let e = try ev(vm, a)
            guard let ca = vm.aR(a, 4) as? VMArray else { return }
            let inv = e.transform.inverse()
            for i in 0..<e.pointerCount {
                guard i < ca.r.count, let co = ca.r[i] as? VMObject else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "null pointer") }
                var c = toNative(vm, co); c.transform(inv); e.coords.append(c)
            }
            e.times.append(vm.aJ(a, 2))
            e.metaState |= vm.aI(a, 5)
        }
        n("nativeGetPointerCoords(JIILandroid/view/MotionEvent$PointerCoords;)V") { vm, a in
            let e = try ev(vm, a)
            let i = Int(vm.aI(a, 2)), h = vm.aI(a, 3)
            guard let c = e.raw(i, h == HISTORY_CURRENT ? -1 : Int(h)) else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "pointerIndex out of range") }
            try fromNative(vm, c, e.source, e.transform, try vm.nn(vm.aR(a, 4)))
        }
        n("nativeGetPointerProperties(JILandroid/view/MotionEvent$PointerProperties;)V") { vm, a in
            let e = try ev(vm, a); let i = Int(vm.aI(a, 2))
            guard i >= 0 && i < e.pointerCount, let o = vm.aR(a, 3) else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "pointerIndex out of range") }
            vm.setFieldI(o, "id", e.props[i].id); vm.setFieldI(o, "toolType", e.props[i].tool)
        }
        n("nativeGetAxisValue(JIII)F") { vm, a in
            let e = try ev(vm, a); let h = vm.aI(a, 4)
            guard let c = e.raw(Int(vm.aI(a, 3)), h == HISTORY_CURRENT ? -1 : Int(h)) else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "pointerIndex out of range") }
            vm.ret(SMotion.axisValue(Int(vm.aI(a, 2)), e.source, e.transform, c))
        }
        n("nativeGetRawAxisValue(JIII)F") { vm, a in
            let e = try ev(vm, a); let h = vm.aI(a, 4)
            guard let c = e.raw(Int(vm.aI(a, 3)), h == HISTORY_CURRENT ? -1 : Int(h)) else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "pointerIndex out of range") }
            vm.ret(SMotion.axisValue(Int(vm.aI(a, 2)), e.source, e.rawTransform, c))
        }
        n("nativeGetEventTimeNanos(JI)J") { vm, a in
            let e = try ev(vm, a); let h = vm.aI(a, 2)
            let i = h == HISTORY_CURRENT ? e.times.count - 1 : Int(h)
            guard i >= 0 && i < e.times.count else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "historyPos out of range") }
            vm.ret(e.times[i])
        }
        n("nativeCopy(JJZ)J") { vm, a in
            let dst = vm.aJ(a, 0)
            let src = try ev(vm, a, 2)
            let e = (RealGfx.handles[dst] as? SMotion) ?? SMotion()
            e.copy(from: src, keepHistory: vm.aI(a, 4) != 0)
            vm.ret(RealGfx.handles[dst] != nil && dst != 0 ? dst : RealGfx.newHandle(e))
        }
        n("nativeSplit(JJI)J") { vm, a in
            let dst = vm.aJ(a, 0)
            let src = try ev(vm, a, 2)
            let idBits = UInt32(bitPattern: vm.aI(a, 4))
            var keep: [Int] = []
            for i in 0..<src.pointerCount where src.props[i].id >= 0 && src.props[i].id < 32 && idBits & (1 << UInt32(src.props[i].id)) != 0 { keep.append(i) }
            guard !keep.isEmpty else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "idBits did not match any ids in the event") }
            let e = (RealGfx.handles[dst] as? SMotion) ?? SMotion()
            e.copy(from: src, keepHistory: true)
            e.props = keep.map { src.props[$0] }
            e.coords = []
            for s in 0..<src.times.count { for i in keep { e.coords.append(src.coords[s * src.pointerCount + i]) } }
            // 動きの種類を、分けた後の点に合わせる
            let masked = src.action & 0xff
            if masked == 5 || masked == 6 {
                let changed = Int((src.action >> 8) & 0xff)
                if let ni = keep.firstIndex(of: changed) {
                    if keep.count == 1 { e.action = masked == 5 ? 0 : 1 }
                    else { e.action = masked | Int32(ni << 8) }
                } else { e.action = 2 }
            } else { e.action = src.action }
            SMotion.nextId &+= 1; e.id = SMotion.nextId
            vm.ret(RealGfx.handles[dst] != nil && dst != 0 ? dst : RealGfx.newHandle(e))
        }
        n("nativeGetId(J)I") { vm, a in vm.ret(try ev(vm, a).id) }
        n("nativeGetDeviceId(J)I") { vm, a in vm.ret(try ev(vm, a).deviceId) }
        n("nativeGetSource(J)I") { vm, a in vm.ret(try ev(vm, a).source) }
        n("nativeSetSource(JI)V") { vm, a in try ev(vm, a).source = vm.aI(a, 2) }
        n("nativeGetDisplayId(J)I") { vm, a in vm.ret(try ev(vm, a).displayId) }
        n("nativeSetDisplayId(JI)V") { vm, a in try ev(vm, a).displayId = vm.aI(a, 2) }
        n("nativeGetAction(J)I") { vm, a in vm.ret(try ev(vm, a).action) }
        n("nativeSetAction(JI)V") { vm, a in try ev(vm, a).action = vm.aI(a, 2) }
        n("nativeGetActionButton(J)I") { vm, a in vm.ret(try ev(vm, a).actionButton) }
        n("nativeSetActionButton(JI)V") { vm, a in try ev(vm, a).actionButton = vm.aI(a, 2) }
        n("nativeIsTouchEvent(J)Z") { vm, a in let e = try ev(vm, a); vm.ret(SMotion.isTouch(e.source, e.action)) }
        n("nativeGetFlags(J)I") { vm, a in vm.ret(try ev(vm, a).flags) }
        n("nativeSetFlags(JI)V") { vm, a in try ev(vm, a).flags = vm.aI(a, 2) }
        n("nativeGetEdgeFlags(J)I") { vm, a in vm.ret(try ev(vm, a).edgeFlags) }
        n("nativeSetEdgeFlags(JI)V") { vm, a in try ev(vm, a).edgeFlags = vm.aI(a, 2) }
        n("nativeGetMetaState(J)I") { vm, a in vm.ret(try ev(vm, a).metaState) }
        n("nativeGetButtonState(J)I") { vm, a in vm.ret(try ev(vm, a).buttonState) }
        n("nativeSetButtonState(JI)V") { vm, a in try ev(vm, a).buttonState = vm.aI(a, 2) }
        n("nativeGetClassification(J)I") { vm, a in vm.ret(try ev(vm, a).classification) }
        n("nativeOffsetLocation(JFF)V") { vm, a in let e = try ev(vm, a); e.transform = STransform(tx: vm.aF(a, 2), ty: vm.aF(a, 3)).mul(e.transform) }
        n("nativeGetRawXOffset(J)F") { vm, a in vm.ret(try ev(vm, a).transform.c) }
        n("nativeGetRawYOffset(J)F") { vm, a in vm.ret(try ev(vm, a).transform.f) }
        n("nativeGetXPrecision(J)F") { vm, a in vm.ret(try ev(vm, a).xPrecision) }
        n("nativeGetYPrecision(J)F") { vm, a in vm.ret(try ev(vm, a).yPrecision) }
        n("nativeGetXCursorPosition(J)F") { vm, a in let e = try ev(vm, a); vm.ret(e.transform.apply(e.rawXCursor, e.rawYCursor).0) }
        n("nativeGetYCursorPosition(J)F") { vm, a in let e = try ev(vm, a); vm.ret(e.transform.apply(e.rawXCursor, e.rawYCursor).1) }
        n("nativeSetCursorPosition(JFF)V") { vm, a in
            let e = try ev(vm, a)
            (e.rawXCursor, e.rawYCursor) = e.transform.inverse().apply(vm.aF(a, 2), vm.aF(a, 3))
        }
        n("nativeGetDownTimeNanos(J)J") { vm, a in vm.ret(try ev(vm, a).downTime) }
        n("nativeSetDownTimeNanos(JJ)V") { vm, a in try ev(vm, a).downTime = vm.aJ(a, 2) }
        n("nativeGetPointerCount(J)I") { vm, a in vm.ret(Int32(try ev(vm, a).pointerCount)) }
        n("nativeGetPointerId(JI)I") { vm, a in
            let e = try ev(vm, a); let i = Int(vm.aI(a, 2))
            guard i >= 0 && i < e.pointerCount else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "pointerIndex out of range") }
            vm.ret(e.props[i].id)
        }
        n("nativeGetToolType(JI)I") { vm, a in
            let e = try ev(vm, a); let i = Int(vm.aI(a, 2))
            guard i >= 0 && i < e.pointerCount else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "pointerIndex out of range") }
            vm.ret(e.props[i].tool)
        }
        n("nativeFindPointerIndex(JI)I") { vm, a in
            let e = try ev(vm, a); let id = vm.aI(a, 2)
            vm.ret(Int32(e.props.firstIndex { $0.id == id } ?? -1))
        }
        n("nativeGetHistorySize(J)I") { vm, a in vm.ret(Int32(try ev(vm, a).historySize)) }
        n("nativeGetSurfaceRotation(J)I") { vm, a in vm.ret(try ev(vm, a).transform.rotation) }
        n("nativeScale(JF)V") { vm, a in
            let e = try ev(vm, a); let s = vm.aF(a, 2)
            e.transform.c *= s; e.transform.f *= s; e.rawTransform.c *= s; e.rawTransform.f *= s
            e.xPrecision *= s; e.yPrecision *= s
            if !e.rawXCursor.isNaN { e.rawXCursor *= s; e.rawYCursor *= s }
            for i in 0..<e.coords.count { e.coords[i].scale(s) }
        }
        n("nativeTransform(JLandroid/graphics/Matrix;)V") { vm, a in
            let e = try ev(vm, a)
            guard let mo = vm.aR(a, 2) else { return }
            let m = RealGfx.mat(vm.fldJ(mo, "native_instance")).m
            e.transform = STransform(m).mul(e.transform)
        }
        n("nativeApplyTransform(JLandroid/graphics/Matrix;)V") { vm, a in
            let e = try ev(vm, a)
            guard let mo = vm.aR(a, 2) else { return }
            let t = STransform(RealGfx.mat(vm.fldJ(mo, "native_instance")).m)
            for i in 0..<e.coords.count { e.coords[i].transform(t) }
            if !e.rawXCursor.isNaN { (e.rawXCursor, e.rawYCursor) = t.apply(e.rawXCursor, e.rawYCursor) }
        }
        // Parcel: 同じプロセスの中だけなので、写しを作って番号を書く
        n("nativeWriteToParcel(JLandroid/os/Parcel;)V") { vm, a in
            let e = try ev(vm, a)
            let c = SMotion(); c.copy(from: e, keepHistory: true)
            guard let p = vm.aR(a, 2) else { return }
            try vm.invokeVirtual(p, "writeLong(J)V", args: [.int(RealGfx.newHandle(c)), .int(0)])
        }
        n("nativeReadFromParcel(JLandroid/os/Parcel;)J") { vm, a in
            guard let p = vm.aR(a, 2) else { vm.ret(Int64(0)); return }
            try vm.invokeVirtual(p, "readLong()J")
            let h = vm.retP
            guard let src = RealGfx.handles[h] as? SMotion else { vm.ret(Int64(0)); return }
            let dst = vm.aJ(a, 0)
            let e = (RealGfx.handles[dst] as? SMotion) ?? SMotion()
            e.copy(from: src, keepHistory: true)
            vm.ret(RealGfx.handles[dst] != nil && dst != 0 ? dst : RealGfx.newHandle(e))
        }
        // 軸の名前（libinput の InputEventLabels: 「AXIS_」の後ろ）
        let axisNames: [Int: String] = [0: "X", 1: "Y", 2: "PRESSURE", 3: "SIZE", 4: "TOUCH_MAJOR", 5: "TOUCH_MINOR", 6: "TOOL_MAJOR",
            7: "TOOL_MINOR", 8: "ORIENTATION", 9: "VSCROLL", 10: "HSCROLL", 11: "Z", 12: "RX", 13: "RY", 14: "RZ", 15: "HAT_X", 16: "HAT_Y",
            17: "LTRIGGER", 18: "RTRIGGER", 19: "THROTTLE", 20: "RUDDER", 21: "WHEEL", 22: "GAS", 23: "BRAKE", 24: "DISTANCE", 25: "TILT",
            26: "SCROLL", 27: "RELATIVE_X", 28: "RELATIVE_Y", 48: "GESTURE_X_OFFSET", 49: "GESTURE_Y_OFFSET", 50: "GESTURE_SCROLL_X_DISTANCE",
            51: "GESTURE_SCROLL_Y_DISTANCE", 52: "GESTURE_PINCH_SCALE_FACTOR"]
        func axisName(_ i: Int) -> String? { (32...47).contains(i) ? "GENERIC_\(i - 31)" : axisNames[i] }
        n("nativeAxisToString(I)Ljava/lang/String;") { vm, a in vm.ret(axisName(Int(vm.aI(a, 0))).map { vm.str($0) }) }
        n("nativeAxisFromString(Ljava/lang/String;)I") { vm, a in
            let s = try vm.toJavaString(vm.aR(a, 0))
            vm.ret(Int32((0..<64).first { axisName($0) == s } ?? -1))
        }

        // VelocityTracker
        func vt(_ vm: VM, _ a: Int) -> SVelocity? { RealGfx.handles[vm.aJ(a, 0)] as? SVelocity }
        natives[VT, default: [:]]["nativeInitialize(I)J"] = { vm, a in vm.ret(RealGfx.newHandle(SVelocity(vm.aI(a, 0)))) }
        natives[VT, default: [:]]["nativeDispose(J)V"] = { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        natives[VT, default: [:]]["nativeClear(J)V"] = { vm, a in vt(vm, a)?.moves.removeAll(); vt(vm, a)?.velocity.removeAll() }
        natives[VT, default: [:]]["nativeAddMovement(JLandroid/view/MotionEvent;)V"] = { vm, a in
            guard let t = vt(vm, a), let eo = vm.aR(a, 2), let e = RealGfx.handles[vm.fldJ(eo, "mNativePtr")] as? SMotion else { return }
            t.add(e)
        }
        natives[VT, default: [:]]["nativeComputeCurrentVelocity(JIF)V"] = { vm, a in vt(vm, a)?.compute(units: vm.aI(a, 2), max: vm.aF(a, 3)) }
        natives[VT, default: [:]]["nativeGetVelocity(JII)F"] = { vm, a in
            guard let t = vt(vm, a) else { vm.ret(Float(0)); return }
            let axis = vm.aI(a, 2), id = vm.aI(a, 3)
            // id -1 = 最初の点
            let key = id == -1 ? (t.moves.last?.pos.keys.min() ?? 0) : id
            guard let v = t.velocity[key] else { vm.ret(Float(0)); return }
            vm.ret(axis == 0 ? v.0 : axis == 1 ? v.1 : Float(0))
        }
        natives[VT, default: [:]]["nativeIsAxisSupported(I)Z"] = { vm, a in let ax = vm.aI(a, 0); vm.ret(ax == 0 || ax == 1) }
    }
}
