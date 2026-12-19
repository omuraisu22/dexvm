// RealInterpolator.swift — android.graphics.Interpolator の native（本物では Skia の SkInterpolator）。
// 時刻（ms）ごとの値の表（キーフレーム）を持ち、その間を 3 次ベジェの曲線でつなぐ。くり返し・折り返しもある。
// View のスクロールバーが消えていく動き（ScrollabilityCache）が使う。

final class SInterpolator {
    var count: Int, frames: Int
    var times: [Int32] = []
    var values: [Float] = []
    var blends: [[Float]] = []
    var repeatCount: Float = 1
    var mirror = false
    init(_ c: Int, _ f: Int) { count = c; frames = f; reset(c, f) }
    func reset(_ c: Int, _ f: Int) {
        count = c; frames = f
        times = [Int32](repeating: 0, count: f)
        values = [Float](repeating: 0, count: c * f)
        blends = [[Float]](repeating: [Float(1) / 3, Float(1) / 3, Float(2) / 3, Float(2) / 3], count: f)
        repeatCount = 1; mirror = false
    }

    /// SkUnitCubicInterp: (0,0)・(b0,b1)・(b2,b3)・(1,1) の曲線で、x = t の時の y
    static func unitCubic(_ t: Float, _ b: [Float]) -> Float {
        if b[0] == b[1] && b[2] == b[3] { return t }   // 直線
        func eval(_ p1: Float, _ p2: Float, _ s: Float) -> Float {
            let u = 1 - s
            return 3 * u * u * s * p1 + 3 * u * s * s * p2 + s * s * s
        }
        // x(s) = t になる s を二分法で探す（Skia も二分法）
        var lo: Float = 0, hi: Float = 1, s: Float = t
        for _ in 0..<24 {
            s = (lo + hi) / 2
            if eval(b[0], b[2], s) < t { lo = s } else { hi = s }
        }
        return eval(b[1], b[3], s)
    }

    /// 0 = ふつう、1 = 始まりで止まっている、2 = 終わりで止まっている（SkInterpolator::Result）
    func timeToValues(_ time0: Int32, _ out: inout [Float]) -> Int32 {
        guard frames > 0 else { return 0 }
        var time = Int64(time0)
        let begin = Int64(times[0]); var end = Int64(times[frames - 1])
        var result: Int32 = 0
        if repeatCount != 1 || mirror {
            let total = end - begin
            var off = time - begin
            end = Int64((repeatCount * Float(total)).rounded(.down))
            if off >= end {
                let frac = repeatCount - repeatCount.rounded(.down)
                off = (frac == 0 && repeatCount > 0) ? total : Int64((frac * Float(total)).rounded(.down))
                result = 2
            } else if total > 0 {
                let span = total << (mirror ? 1 : 0)
                off = off % span
                if off > total { off = (total << 1) - off }
            }
            time = off + begin
        }
        var idx = 0, t: Float = 0, exact = true
        if time <= Int64(times[0]) {
            if time < Int64(times[0]) { result = 1 }
        } else if time >= Int64(times[frames - 1]) {
            idx = frames - 1
            if result == 0 { result = 2 }
        } else {
            var i = 1
            while i < frames && Int64(times[i]) <= time { i += 1 }
            idx = i - 1
            let pt = Int64(times[idx]), nt = Int64(times[i])
            if time == pt { exact = true } else {
                exact = false
                t = SInterpolator.unitCubic(Float(time - pt) / Float(nt - pt), blends[idx])
            }
        }
        if out.count < count { out += [Float](repeating: 0, count: count - out.count) }
        let a = idx * count
        if exact {
            for k in 0..<count { out[k] = values[a + k] }
        } else {
            let b = a + count
            for k in 0..<count { out[k] = values[a + k] + (values[b + k] - values[a + k]) * t }
        }
        return result
    }
}

extension VM {
    func installRealInterpolator() {
        let C = "Landroid/graphics/Interpolator;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[C, default: [:]][sig] = f }
        func I(_ vm: VM, _ a: Int) -> SInterpolator? { RealGfx.handles[vm.aJ(a, 0)] as? SInterpolator }
        func floats(_ o: VMObject?) -> [Float]? { (o as? VMArray).map { $0.p.map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) } } }
        n("nativeConstructor(II)J") { vm, a in vm.ret(RealGfx.newHandle(SInterpolator(Int(vm.aI(a, 0)), Int(vm.aI(a, 1))))) }
        n("nativeDestructor(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n("nativeReset(JII)V") { vm, a in I(vm, a)?.reset(Int(vm.aI(a, 2)), Int(vm.aI(a, 3))) }
        // (ptr, index, msec, values, blend)
        n("nativeSetKeyFrame(JII[F[F)V") { vm, a in
            guard let s = I(vm, a) else { return }
            let i = Int(vm.aI(a, 2))
            guard i >= 0 && i < s.frames else { return }
            s.times[i] = vm.aI(a, 3)
            if let v = floats(vm.aR(a, 4)) { for k in 0..<min(s.count, v.count) { s.values[i * s.count + k] = v[k] } }
            if let b = floats(vm.aR(a, 5)), b.count >= 4 { s.blends[i] = Array(b[0..<4]) } else { s.blends[i] = [1.0 / 3, 1.0 / 3, 2.0 / 3, 2.0 / 3] }
        }
        n("nativeSetRepeatMirror(JFZ)V") { vm, a in
            guard let s = I(vm, a) else { return }
            let r = vm.aF(a, 2); s.repeatCount = r < 0 ? 1 : r; s.mirror = vm.aI(a, 3) != 0
        }
        n("nativeTimeToValues(JI[F)I") { vm, a in
            guard let s = I(vm, a) else { vm.ret(Int32(0)); return }
            var out = [Float](repeating: 0, count: s.count)
            let r = s.timeToValues(vm.aI(a, 2), &out)
            if let arr = vm.aR(a, 3) as? VMArray {
                for k in 0..<min(arr.count, out.count) { arr.p[k] = Int64(out[k].bitPattern) }
            }
            vm.ret(r)
        }
    }
}
