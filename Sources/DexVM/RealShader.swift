// RealShader.swift — Shader（グラデーション・Bitmap・組み合わせ・RuntimeShader）と ColorFilter の native（本物では Skia の SkShader・SkColorFilter）。
// 作った時の中身を「文字」（RealGfx.specs）で持ち、描く時に塗り方と一緒にページ（gfx.js）へ送る。
// 文字は JSON の「,」を「;」にしたもの（塗り方の文字が「,」区切りなので）。ページは ; → , に戻して JSON.parse する。

/// Bitmap を使う shader（描く前にページへ中身を送る）
final class SShaderInfo {
    var bitmaps: [SBitmap] = []
    var children: [Int64] = []
    init() {}
}

extension RealGfx {
    nonisolated(unsafe) static var shaderInfo: [Int64: SShaderInfo] = [:]
    nonisolated(unsafe) static var lighting: [Int64: (UInt32, UInt32)] = [:]

    static func num(_ v: Float) -> String { v.isFinite ? GfxOut.f(v) : "0" }
    static func matSpec(_ h: Int64) -> String {
        guard h != 0, let m = handles[h] as? SkMat else { return "[1;0;0;0;1;0]" }
        return "[" + m.m[0..<6].map { num($0) }.joined(separator: ";") + "]"
    }
    static func colorsSpec(_ o: VMObject?) -> String {
        let v = (o as? VMArray)?.p ?? []
        return "[" + v.map { String(argb(fromLong: $0).magnitudeARGB) }.joined(separator: ";") + "]"
    }
    static func floatsSpec(_ o: VMObject?) -> String {
        guard let a = o as? VMArray else { return "null" }
        return "[" + a.p.map { num(Float(bitPattern: UInt32(truncatingIfNeeded: $0))) }.joined(separator: ";") + "]"
    }
    /// shader で使う Bitmap を先にページへ送る（描く命令の前に BI・BP が出る）
    static func sendShaderBitmaps(_ h: Int64) {
        guard let info = shaderInfo[h] else { return }
        for b in info.bitmaps { sendBitmap(b) }
        for c in info.children { sendShaderBitmaps(c) }
    }
}

extension Int32 {
    /// ARGB を符号なしで（JSON の数に）
    var magnitudeARGB: UInt32 { UInt32(bitPattern: self) }
}

extension VM {
    func installRealShader() {
        func n(_ c: String, _ sig: String, _ f: @escaping NativeFn) { natives["Landroid/graphics/\(c);", default: [:]][sig] = f }
        func put(_ spec: String, _ info: SShaderInfo? = nil) -> Int64 {
            let h = RealGfx.newHandle(spec)
            RealGfx.specs[h] = spec
            if let i = info { RealGfx.shaderInfo[h] = i }
            return h
        }
        n("Shader", "nativeGetFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n("ColorFilter", "nativeGetFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n("RuntimeShader", "nativeGetFinalizer()J") { vm, _ in vm.ret(Int64(0)) }

        // LinearGradient(matrix, x0, y0, x1, y1, colors, positions, tileMode, colorSpace)
        n("LinearGradient", "nativeCreate(JFFFF[J[FIJ)J") { vm, a in
            let s = "{\"t\":\"lg\";\"m\":\(RealGfx.matSpec(vm.aJ(a, 0)));\"p\":[\(RealGfx.num(vm.aF(a, 2)));\(RealGfx.num(vm.aF(a, 3)));\(RealGfx.num(vm.aF(a, 4)));\(RealGfx.num(vm.aF(a, 5)))];"
                + "\"c\":\(RealGfx.colorsSpec(vm.aR(a, 6)));\"pos\":\(RealGfx.floatsSpec(vm.aR(a, 7)));\"tile\":\(vm.aI(a, 8))}"
            vm.ret(put(s))
        }
        // RadialGradient(matrix, startX, startY, startRadius, endX, endY, endRadius, colors, positions, tileMode, colorSpace)
        n("RadialGradient", "nativeCreate(JFFFFFF[J[FIJ)J") { vm, a in
            let f = (2...7).map { RealGfx.num(vm.aF(a, $0)) }.joined(separator: ";")
            let s = "{\"t\":\"rg\";\"m\":\(RealGfx.matSpec(vm.aJ(a, 0)));\"p\":[\(f)];\"c\":\(RealGfx.colorsSpec(vm.aR(a, 8)));\"pos\":\(RealGfx.floatsSpec(vm.aR(a, 9)));\"tile\":\(vm.aI(a, 10))}"
            vm.ret(put(s))
        }
        // SweepGradient(matrix, cx, cy, colors, positions, colorSpace)
        n("SweepGradient", "nativeCreate(JFF[J[FJ)J") { vm, a in
            let s = "{\"t\":\"sg\";\"m\":\(RealGfx.matSpec(vm.aJ(a, 0)));\"p\":[\(RealGfx.num(vm.aF(a, 2)));\(RealGfx.num(vm.aF(a, 3)))];\"c\":\(RealGfx.colorsSpec(vm.aR(a, 4)));\"pos\":\(RealGfx.floatsSpec(vm.aR(a, 5)))}"
            vm.ret(put(s))
        }
        // BitmapShader(matrix, bitmap, tileX, tileY, maxAniso, filter, isDirectSampled, overrideGainmap)
        n("BitmapShader", "nativeCreate(JJIIIZZJ)J") { vm, a in
            let info = SShaderInfo()
            var id: Int64 = 0
            if let b = RealGfx.bitmap(vm.aJ(a, 2)) { info.bitmaps.append(b); id = b.id }
            let s = "{\"t\":\"bm\";\"m\":\(RealGfx.matSpec(vm.aJ(a, 0)));\"b\":\(id);\"tx\":\(vm.aI(a, 4));\"ty\":\(vm.aI(a, 5));\"f\":\(vm.aI(a, 7))}"
            vm.ret(put(s, info))
        }
        // ComposeShader(matrix, dst, src, blendMode)
        n("ComposeShader", "nativeCreate(JJJI)J") { vm, a in
            let dst = vm.aJ(a, 2), src = vm.aJ(a, 4)
            let info = SShaderInfo(); info.children = [dst, src]
            let s = "{\"t\":\"cs\";\"m\":\(RealGfx.matSpec(vm.aJ(a, 0)));\"d\":\(RealGfx.shaderSpec(dst).isEmpty ? "null" : RealGfx.shaderSpec(dst));"
                + "\"s\":\(RealGfx.shaderSpec(src).isEmpty ? "null" : RealGfx.shaderSpec(src));\"mode\":\(vm.aI(a, 6))}"
            vm.ret(put(s, info))
        }
        // RuntimeShader（AGSL）: ページでは動かせないので、印だけ（ページは塗りの色で描く）
        n("RuntimeShader", "nativeCreateBuilder(Ljava/lang/String;)J") { vm, _ in vm.ret(RealGfx.newHandle(SShaderInfo())) }
        n("RuntimeShader", "nativeCreateShader(JJ)J") { vm, a in vm.ret(put("{\"t\":\"rt\";\"m\":\(RealGfx.matSpec(vm.aJ(a, 2)))}")) }
        n("RuntimeShader", "nativeCreateShader(JJJ)J") { vm, a in vm.ret(put("{\"t\":\"rt\";\"m\":\(RealGfx.matSpec(vm.aJ(a, 2)))}")) }
        for sig in ["nativeUpdateChild(JLjava/lang/String;J)V", "nativeUpdateColorFilter(JLjava/lang/String;J)V", "nativeUpdateShader(JLjava/lang/String;J)V",
                    "nativeUpdateUniforms(JLjava/lang/String;FFFFI)V", "nativeUpdateUniforms(JLjava/lang/String;IIIII)V",
                    "nativeUpdateUniforms(JLjava/lang/String;[FZ)V", "nativeUpdateUniforms(JLjava/lang/String;[I)V"] {
            n("RuntimeShader", sig) { _, _ in }
        }

        // PathEffect: ページ（gfx.js applyPaint）は点線（"dash 長さ… 始まり"）だけ描ける。ほかは印だけ（ふつうの線で描く）
        n("PathEffect", "nativeDestructor(J)V") { vm, a in RealGfx.specs[vm.aJ(a, 0)] = nil }
        n("DashPathEffect", "nativeCreate([FF)J") { vm, a in
            let iv = (vm.aR(a, 0) as? VMArray)?.p.map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) } ?? []
            var parts = ["dash"]
            for v in iv { parts.append(GfxOut.f(v)) }
            parts.append(GfxOut.f(vm.aF(a, 1)))
            // 本物（SkDashPathEffect）は長さが偶数個で、合計が 0 より大きいときだけ点線にする
            vm.ret(put(iv.count >= 2 && iv.count % 2 == 0 && iv.reduce(0, +) > 0 ? parts.joined(separator: " ") : ""))
        }
        n("CornerPathEffect", "nativeCreate(F)J") { vm, _ in vm.ret(put("")) }
        n("DiscretePathEffect", "nativeCreate(FF)J") { vm, _ in vm.ret(put("")) }
        n("PathDashPathEffect", "nativeCreate(JFFI)J") { vm, _ in vm.ret(put("")) }
        // 2 つ重ね: 点線が入っていればそれを使う
        let pair: NativeFn = { vm, a in
            let x = RealGfx.specs[vm.aJ(a, 0)] ?? "", y = RealGfx.specs[vm.aJ(a, 2)] ?? ""
            vm.ret(put(x.hasPrefix("dash") ? x : y))
        }
        n("ComposePathEffect", "nativeCreate(JJ)J", pair)
        n("SumPathEffect", "nativeCreate(JJ)J", pair)

        // MaskFilter: ぼかし（"blur 半径 種類"）だけページで描く（ctx.filter）。浮き彫り・表は印だけ
        n("MaskFilter", "nativeDestructor(J)V") { vm, a in RealGfx.specs[vm.aJ(a, 0)] = nil }
        n("BlurMaskFilter", "nativeConstructor(FI)J") { vm, a in
            let r = vm.aF(a, 0)
            // 本物（SkMaskFilter::MakeBlur）は半径が 0 以下なら null を返し、Java は 0 を持つ
            vm.ret(r > 0 ? put("blur \(GfxOut.f(r)) \(vm.aI(a, 1))") : Int64(0))
        }
        n("EmbossMaskFilter", "nativeConstructor([FFFF)J") { vm, _ in vm.ret(put("")) }
        n("TableMaskFilter", "nativeNewTable([B)J") { vm, _ in vm.ret(put("")) }
        n("TableMaskFilter", "nativeNewClip(II)J") { vm, _ in vm.ret(put("")) }
        n("TableMaskFilter", "nativeNewGamma(F)J") { vm, _ in vm.ret(put("")) }
        // DrawFilter（PaintFlagsDrawFilter: 描くときの旗を足し引きする。ページは旗をほとんど使わないので印だけ）
        n("DrawFilter", "nativeDestructor(J)V") { _, _ in }
        n("PaintFlagsDrawFilter", "nativeConstructor(II)J") { vm, a in vm.ret(RealGfx.newHandle((vm.aI(a, 0), vm.aI(a, 1)))) }
        // Color の HSV（SkColor.cpp の SkRGBToHSV・SkHSVToColor と同じ計算）
        n("Color", "nativeRGBToHSV(III[F)V") { vm, a in
            let r = Int(vm.aI(a, 0) & 255), g = Int(vm.aI(a, 1) & 255), b = Int(vm.aI(a, 2) & 255)
            guard let out = vm.aR(a, 3) as? VMArray, out.count >= 3 else { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", nil) }
            let mx = max(r, g, b), mn = min(r, g, b), delta = mx - mn
            let v = Float(mx) / 255
            var h: Float = 0, sat: Float = 0
            if delta != 0 {
                sat = Float(delta) / Float(mx)
                let dr = Float(mx - r) / Float(delta), dg = Float(mx - g) / Float(delta), db = Float(mx - b) / Float(delta)
                if r == mx { h = db - dg } else if g == mx { h = 2 + dr - db } else { h = 4 + dg - dr }
                h *= 60
                if h < 0 { h += 360 }
            }
            out.p[0] = Int64(h.bitPattern); out.p[1] = Int64(sat.bitPattern); out.p[2] = Int64(v.bitPattern)
        }
        n("Color", "nativeHSVToColor(I[F)I") { vm, a in
            guard let arr = vm.aR(a, 1) as? VMArray, arr.count >= 3 else { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", nil) }
            func fv(_ i: Int) -> Float { Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[i])) }
            let alpha = UInt32(vm.aI(a, 0) & 255)
            let s = min(max(fv(1), 0), 1), v = min(max(fv(2), 0), 1)
            let vb = UInt32((v * 255).rounded())
            func argb(_ r: UInt32, _ g: UInt32, _ b: UInt32) -> Int32 { Int32(bitPattern: alpha << 24 | r << 16 | g << 8 | b) }
            if s <= 1.0 / 4096 { vm.ret(argb(vb, vb, vb)); return }   // SkScalarNearlyZero
            var hx = fv(0)
            if hx < 0 || hx >= 360 { hx = 0 } else { hx /= 60 }
            let w = hx.rounded(.down), f = hx - w
            let p = UInt32(((1 - s) * v * 255).rounded())
            let q = UInt32(((1 - s * f) * v * 255).rounded())
            let t = UInt32(((1 - s * (1 - f)) * v * 255).rounded())
            switch Int(w) {
            case 0: vm.ret(argb(vb, t, p))
            case 1: vm.ret(argb(q, vb, p))
            case 2: vm.ret(argb(p, vb, t))
            case 3: vm.ret(argb(p, q, vb))
            case 4: vm.ret(argb(t, p, vb))
            default: vm.ret(argb(vb, p, q))
            }
        }

        // ColorFilter
        // BlendModeColorFilter・PorterDuffColorFilter(color, SkBlendMode)
        let blendFilter: NativeFn = { vm, a in
            vm.ret(put("{\"t\":\"bf\";\"c\":\(vm.aI(a, 0).magnitudeARGB);\"mode\":\(vm.aI(a, 1))}"))
        }
        n("BlendModeColorFilter", "native_CreateBlendModeFilter(II)J", blendFilter)
        n("PorterDuffColorFilter", "native_CreateBlendModeFilter(II)J", blendFilter)
        // ColorMatrixColorFilter（4×5。足す所は 0〜255）
        n("ColorMatrixColorFilter", "nativeColorMatrixFilter([F)J") { vm, a in vm.ret(put("{\"t\":\"cm\";\"v\":\(RealGfx.floatsSpec(vm.aR(a, 0)))}")) }
        n("ColorMatrixColorFilter", "nativeSetColorMatrix(J[F)V") { vm, a in RealGfx.specs[vm.aJ(a, 0)] = "{\"t\":\"cm\";\"v\":\(RealGfx.floatsSpec(vm.aR(a, 2)))}" }
        // LightingColorFilter(mul, add)
        n("LightingColorFilter", "native_CreateLightingFilter(II)J") { vm, a in
            let h = put("{\"t\":\"li\";\"mul\":\(vm.aI(a, 0).magnitudeARGB);\"add\":\(vm.aI(a, 1).magnitudeARGB)}")
            RealGfx.lighting[h] = (vm.aI(a, 0).magnitudeARGB, vm.aI(a, 1).magnitudeARGB)
            vm.ret(h)
        }
        func setLighting(_ vm: VM, _ h: Int64, mul: Int32?, add: Int32?) {
            var v = RealGfx.lighting[h] ?? (0xffffffff, 0)
            if let m = mul { v.0 = m.magnitudeARGB }
            if let d = add { v.1 = d.magnitudeARGB }
            RealGfx.lighting[h] = v
            RealGfx.specs[h] = "{\"t\":\"li\";\"mul\":\(v.0);\"add\":\(v.1)}"
        }
        n("LightingColorFilter", "native_SetLightingFilterAdd(JI)V") { vm, a in setLighting(vm, vm.aJ(a, 0), mul: nil, add: vm.aI(a, 2)) }
        n("LightingColorFilter", "native_SetLightingFilterMul(JI)V") { vm, a in setLighting(vm, vm.aJ(a, 0), mul: vm.aI(a, 2), add: nil) }
    }
}
