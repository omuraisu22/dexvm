// Graphics.swift — 自分で絵を描く View（onDraw と Canvas）・Paint・Path・Bitmap・タッチ（MotionEvent）
//
// Canvas に描いた命令は、ためておいて「画面の命令」1 行でページへ送る:
//   d 描く先 命令…      描く先 = v<部品の番号>（View。毎回まっさらから）か b<番号>（Bitmap。上に重ねる）
//   b 番号 幅 高さ       Bitmap（まっさらな絵）を作る
// 命令は \u{1e} で区切り、命令の中は \u{1f} で区切る。座標は Android の px（ページでは半分の大きさにする）。
// ページ → Swift: dv_size(部品, 幅, 高さ)（px）・dv_touch(部品, 動き, x, y)・dv_frame()（描き直し）

#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

let RS = "\u{1e}", US = "\u{1f}"

final class VMCanvas: VMObject {
    var target = ""
    var ops: [String] = []
    var w: Int32 = 0, h: Int32 = 0
    var saves = 1
}

final class VMPaint: VMObject {
    var color: Int32 = Int32(bitPattern: 0xff00_0000)
    var style = 0            // 0 塗る 1 線 2 両方
    var strokeWidth: Float = 0
    var textSize: Float = 24
    var align = 0            // 0 左 1 中 2 右
    var bold = false, italic = false
    var family = "sans-serif"
    var cap = 0, join = 0
    var flags: Int32 = 0
    var shader: VMObject?
    var typeface: VMObject?
    var spec: String {
        "\(color),\(style),\(fs(strokeWidth)),\(fs(textSize)),\(align),\((bold ? 1 : 0) + (italic ? 2 : 0)),\(family),\(cap),\(join)"
    }
    func copy(from o: VMPaint) {
        color = o.color; style = o.style; strokeWidth = o.strokeWidth; textSize = o.textSize; align = o.align
        bold = o.bold; italic = o.italic; family = o.family; cap = o.cap; join = o.join; flags = o.flags; shader = o.shader; typeface = o.typeface
    }
}

final class VMPath: VMObject {
    var d = ""
    var evenOdd = false
    var lastX: Float = 0, lastY: Float = 0
    var startX: Float = 0, startY: Float = 0
    var empty: Bool { d.isEmpty }
}

final class VMBitmap: VMObject {
    var id = 0
    var w: Int32 = 0, h: Int32 = 0
    var spec = ""            // f:… s:…（画像から）か b:番号（まっさらな絵）
    var mutable = false
}

final class VMMotion: VMObject {
    var action: Int32 = 0
    var x: Float = 0, y: Float = 0
    var rawX: Float = 0, rawY: Float = 0
    var downTime: Int64 = 0, eventTime: Int64 = 0
}

func fs(_ f: Float) -> String {
    if f == f.rounded() && abs(f) < 1e9 { return String(Int(f)) }
    return String(f)
}

/// 文字の幅の見積もり（本物の字の形は分からないので、だいたい）
func textWidth(_ s: [UInt16], _ size: Float, bold: Bool) -> Float {
    var w: Float = 0
    for c in s {
        switch c {
        case 0x20: w += 0.25
        case 0x21, 0x27, 0x2c, 0x2e, 0x3a, 0x3b, 0x69, 0x6a, 0x6c, 0x7c: w += 0.24
        case 0x28, 0x29, 0x5b, 0x5d, 0x66, 0x72, 0x74: w += 0.33
        case 0x30...0x39: w += 0.56
        case 0x6d, 0x77: w += 0.85
        case 0x4d, 0x57: w += 0.9
        case 0x41...0x5a: w += 0.66
        case 0x61...0x7a: w += 0.53
        case 0x00...0x7f: w += 0.55
        case 0xff61...0xff9f: w += 0.5     // 半角カナ
        default: w += 1.0                  // 日本語など
        }
    }
    return w * size * (bold ? 1.05 : 1)
}

/// 画像のファイルの頭から、幅・高さ・種類を読む（PNG・JPEG・WebP・GIF・BMP）
func imageHeader(_ d: [UInt8]) -> (w: Int, h: Int, mime: String, ext: String)? {
    func be16(_ i: Int) -> Int { Int(d[i]) << 8 | Int(d[i + 1]) }
    func le16(_ i: Int) -> Int { Int(d[i]) | Int(d[i + 1]) << 8 }
    func be32(_ i: Int) -> Int { be16(i) << 16 | be16(i + 2) }
    func le24(_ i: Int) -> Int { Int(d[i]) | Int(d[i + 1]) << 8 | Int(d[i + 2]) << 16 }
    if d.count >= 24, d[0] == 0x89, d[1] == 0x50, d[2] == 0x4e, d[3] == 0x47 { return (be32(16), be32(20), "image/png", "png") }
    if d.count >= 10, d[0] == 0x47, d[1] == 0x49, d[2] == 0x46 { return (le16(6), le16(8), "image/gif", "gif") }
    if d.count >= 26, d[0] == 0x42, d[1] == 0x4d { return (le16(18), abs(Int(Int16(bitPattern: UInt16(le16(22))))), "image/bmp", "bmp") }
    if d.count >= 30, d[0] == 0x52, d[1] == 0x49, d[2] == 0x46, d[3] == 0x46, d[8] == 0x57, d[9] == 0x45, d[10] == 0x42, d[11] == 0x50 {
        let kind = String(decoding: d[12..<16], as: UTF8.self)
        if kind == "VP8 " { return (le16(26) & 0x3fff, le16(28) & 0x3fff, "image/webp", "webp") }
        if kind == "VP8L" {
            let b = Int(d[21]) | Int(d[22]) << 8 | Int(d[23]) << 16 | Int(d[24]) << 24
            return ((b & 0x3fff) + 1, ((b >> 14) & 0x3fff) + 1, "image/webp", "webp")
        }
        if kind == "VP8X" { return (le24(24) + 1, le24(27) + 1, "image/webp", "webp") }
        return nil
    }
    if d.count >= 4, d[0] == 0xff, d[1] == 0xd8 {
        var i = 2
        while i + 9 < d.count {
            guard d[i] == 0xff else { i += 1; continue }
            let m = d[i + 1]
            if m == 0xff { i += 1; continue }
            if m == 0xd8 || m == 0x01 || (0xd0...0xd7).contains(m) { i += 2; continue }
            let len = be16(i + 2)
            if (0xc0...0xcf).contains(m) && m != 0xc4 && m != 0xc8 && m != 0xcc { return (be16(i + 7), be16(i + 5), "image/jpeg", "jpg") }
            i += 2 + len
        }
    }
    return nil
}

extension VM {
    /// BitmapFactory の中身: 大きさを調べ、Options に書く。inJustDecodeBounds なら null。
    /// 絵は「f:#m/番号.拡張子」（ページが dv_asset で中身を読んで Safari に見せる）
    func decodeImage(_ bytes: [UInt8], _ opts: VMObject?) throws -> VMObject? {
        guard let info = imageHeader(bytes), info.w > 0, info.h > 0 else { return nil }
        var sample = 1, justBounds = false
        func fld(_ n: String) -> VMField? { opts?.cls.findField(n) }
        if let o = opts {
            if let f = fld("inSampleSize") { sample = max(1, Int(Int32(truncatingIfNeeded: o.fp[f.slot]))) }
            if let f = fld("inJustDecodeBounds") { justBounds = o.fp[f.slot] != 0 }
        }
        let w = max(1, info.w / sample), h = max(1, info.h / sample)
        let cfgCls = try findClass("Landroid/graphics/Bitmap$Config;"); try ensureInit(cfgCls)
        let argb = cfgCls.fields["ARGB_8888"].map { cfgCls.sr[$0.slot] } ?? nil
        if let o = opts {
            if let f = fld("outWidth") { o.fp[f.slot] = Int64(w) }
            if let f = fld("outHeight") { o.fp[f.slot] = Int64(h) }
            if let f = fld("outMimeType") { o.fr[f.slot] = str(info.mime) }
            if let f = fld("outConfig") { o.fr[f.slot] = argb }
        }
        if justBounds { return nil }
        let env = android
        let bm = VMBitmap(cls: try findClass("Landroid/graphics/Bitmap;"))
        bm.id = env.nextBitmap
        env.memImages[bm.id] = bytes
        bm.spec = "f:#m/\(bm.id).\(info.ext)"; bm.w = Int32(w); bm.h = Int32(h)
        env.emit("i", bm.spec)   // 先に読み込んでおく
        return bm
    }
}

extension AndroidEnv {
    var nextBitmap: Int { bitmapSeq += 1; return bitmapSeq }
}

extension VM {
    // MARK: Java のオブジェクトのフィールドを名前で読む（Rect など）

    func fieldI(_ o: VMObject, _ name: String) -> Int32 {
        guard let f = o.cls.findField(name) else { return 0 }
        return Int32(truncatingIfNeeded: o.fp[f.slot])
    }
    func fieldF(_ o: VMObject, _ name: String) -> Float {
        guard let f = o.cls.findField(name) else { return 0 }
        return Float(bitPattern: UInt32(truncatingIfNeeded: o.fp[f.slot]))
    }
    func fieldR(_ o: VMObject, _ name: String) -> VMObject? {
        guard let f = o.cls.findField(name) else { return nil }
        return o.fr[f.slot]
    }
    func setFieldI(_ o: VMObject, _ name: String, _ v: Int32) {
        if let f = o.cls.findField(name) { o.fp[f.slot] = Int64(v) }
    }
    func setFieldF(_ o: VMObject, _ name: String, _ v: Float) {
        if let f = o.cls.findField(name) { o.fp[f.slot] = Int64(v.bitPattern) }
    }
    /// Rect（int）か RectF（float）を 4 つの数にする
    func rect4(_ o: VMObject?) throws -> (Float, Float, Float, Float) {
        let r = try nn(o)
        if r.cls.name == "Landroid/graphics/Rect;" {
            return (Float(fieldI(r, "left")), Float(fieldI(r, "top")), Float(fieldI(r, "right")), Float(fieldI(r, "bottom")))
        }
        return (fieldF(r, "left"), fieldF(r, "top"), fieldF(r, "right"), fieldF(r, "bottom"))
    }
    func enumOrdinal(_ o: VMObject?) throws -> Int {
        guard let e = o else { return 0 }
        try invokeVirtual(e, "ordinal()I")
        return Int(Int32(truncatingIfNeeded: retP))
    }

    // MARK: 描き直し・大きさ・タッチ

    /// View の大きさが決まった・変わった（ページから）
    public func viewSized(_ domId: Int, _ w: Int32, _ h: Int32) throws {
        guard let v = android.views[domId] else { return }
        if realLayout && (v.jl || v.jm || v.laidOut) {
            // Java で大きさを決める部品: ページに置かれた一番上なら、やり直す（Java が置いた子は無視）
            if v.parent?.jl != true && (w != v.width || h != v.height) { requestLayout(v); try settle() }
            return
        }
        let ow = v.width, oh = v.height
        if ow == w && oh == h { return }
        v.width = w; v.height = h
        try invokeVirtual(v, "onSizeChanged(IIII)V", args: [.int(Int64(w)), .int(Int64(h)), .int(Int64(ow)), .int(Int64(oh))])
        if v.drawsSelf { android.dirty.insert(domId) }
        try settle()
    }

    /// 描き直しの要る View の onDraw を呼んで、描いた命令をページへ送る。まだ描き直しの要る数を返す
    public func frame() throws -> Int {
        let env = android
        let sc = env.scrolling.sorted()
        env.scrolling.removeAll()
        for id in sc { if let v = env.views[id] { try invokeVirtual(v, "computeScroll()V") } }
        if !sc.isEmpty { try settle() }
        let ids = env.dirty.sorted()
        env.dirty.removeAll()
        for id in ids {
            guard let v = env.views[id], v.width > 0, v.height > 0 else { continue }
            let c = VMCanvas(cls: try findClass("Landroid/graphics/Canvas;"))
            c.target = "v\(id)"; c.w = v.width; c.h = v.height
            try invokeVirtual(v, "onDraw(Landroid/graphics/Canvas;)V", args: [.ref(c)])
            env.emit("d", c.target, c.ops.joined(separator: RS))
        }
        try settle()
        return env.dirty.count + env.scrolling.count
    }

    /// タッチ（動き 0 押した 1 離した 2 動かした 3 取り消し）。受け止めたら true
    public func touch(_ domId: Int, _ action: Int32, _ x: Float, _ y: Float) throws -> Bool {
        guard let v = android.views[domId] else { return false }
        let e = VMMotion(cls: try findClass("Landroid/view/MotionEvent;"))
        let now = javaNanos() / 1_000_000
        if action == 0 { v.downTime = now }
        e.action = action; e.x = x; e.y = y; e.rawX = x; e.rawY = y; e.downTime = v.downTime; e.eventTime = now
        var done = false
        if let l = v.onTouch {
            try invokeVirtual(l, "onTouch(Landroid/view/View;Landroid/view/MotionEvent;)Z", args: [.ref(v), .ref(e)])
            done = retP != 0
        }
        if !done {
            try invokeVirtual(v, "onTouchEvent(Landroid/view/MotionEvent;)Z", args: [.ref(e)])
            done = retP != 0
        }
        try settle()
        return done
    }

    func invalidate(_ v: VMView) {
        if v.drawsSelf { android.dirty.insert(v.domId) }
        // computeScroll を持つ部品（DrawerLayout・ViewPager・ScrollView など）は、次の画面の書きかえで動きを進める
        if let m = v.cls.findVirtual("computeScroll()V"), m.code != nil {
            android.scrolling.insert(v.domId)
        }
    }
}

extension Builtins {
    static func installGraphics(_ vm: VM) {
        let P = "Landroid/graphics/Paint;", C = "Landroid/graphics/Canvas;", PA = "Landroid/graphics/Path;"
        let B = "Landroid/graphics/Bitmap;", RF = "Landroid/graphics/RectF;", R = "Landroid/graphics/Rect;", S = "Ljava/lang/String;"
        let CS = "Ljava/lang/CharSequence;", M = "Landroid/view/MotionEvent;"

        // --- Paint ---
        let pc = vm.defineClass(P) { b in
            func me(_ vm: VM, _ a: Int) -> VMPaint { vm.aR(a, 0) as! VMPaint }
            b.method("<init>", "()V") { _, _ in }
            b.method("<init>", "(I)V") { vm, a in me(vm, a).flags = vm.aI(a, 1) }
            b.method("<init>", "(\(P))V") { vm, a in if let o = vm.aR(a, 1) as? VMPaint { me(vm, a).copy(from: o) } }
            b.method("set", "(\(P))V") { vm, a in if let o = vm.aR(a, 1) as? VMPaint { me(vm, a).copy(from: o) } }
            b.method("reset", "()V") { vm, a in me(vm, a).copy(from: VMPaint(cls: me(vm, a).cls)) }
            b.method("setColor", "(I)V") { vm, a in me(vm, a).color = vm.aI(a, 1) }
            b.method("getColor", "()I") { vm, a in vm.ret(me(vm, a).color) }
            b.method("setColor", "(J)V") { vm, a in me(vm, a).color = Int32(truncatingIfNeeded: vm.aJ(a, 1) >> 32) }
            b.method("setARGB", "(IIII)V") { vm, a in
                me(vm, a).color = (vm.aI(a, 1) & 255) << 24 | (vm.aI(a, 2) & 255) << 16 | (vm.aI(a, 3) & 255) << 8 | (vm.aI(a, 4) & 255)
            }
            b.method("setAlpha", "(I)V") { vm, a in
                let p = me(vm, a); p.color = (p.color & 0x00ff_ffff) | (vm.aI(a, 1) & 255) << 24
            }
            b.method("getAlpha", "()I") { vm, a in vm.ret((me(vm, a).color >> 24) & 255) }
            b.method("setStyle", "(Landroid/graphics/Paint$Style;)V") { vm, a in me(vm, a).style = try vm.enumOrdinal(vm.aR(a, 1)) }
            b.method("setStrokeWidth", "(F)V") { vm, a in me(vm, a).strokeWidth = vm.aF(a, 1) }
            b.method("getStrokeWidth", "()F") { vm, a in vm.ret(me(vm, a).strokeWidth) }
            b.method("setStrokeCap", "(Landroid/graphics/Paint$Cap;)V") { vm, a in me(vm, a).cap = try vm.enumOrdinal(vm.aR(a, 1)) }
            b.method("setStrokeJoin", "(Landroid/graphics/Paint$Join;)V") { vm, a in me(vm, a).join = try vm.enumOrdinal(vm.aR(a, 1)) }
            b.method("setTextSize", "(F)V") { vm, a in me(vm, a).textSize = vm.aF(a, 1) }
            b.method("getTextSize", "()F") { vm, a in vm.ret(me(vm, a).textSize) }
            b.method("setTextAlign", "(Landroid/graphics/Paint$Align;)V") { vm, a in me(vm, a).align = try vm.enumOrdinal(vm.aR(a, 1)) }
            b.method("setFakeBoldText", "(Z)V") { vm, a in me(vm, a).bold = vm.aI(a, 1) != 0 }
            b.method("setTypeface", "(Landroid/graphics/Typeface;)Landroid/graphics/Typeface;") { vm, a in
                let p = me(vm, a)
                p.typeface = vm.aR(a, 1)
                if let t = vm.aR(a, 1) {
                    let st = vm.fieldI(t, "dexvmStyle")
                    p.bold = st & 1 != 0; p.italic = st & 2 != 0
                    let f = (vm.fieldR(t, "dexvmFamily") as? VMString)?.string ?? "sans-serif"
                    p.family = f.contains("mono") ? "monospace" : (f.contains("serif") && !f.contains("sans") ? "serif" : "sans-serif")
                } else { p.bold = false; p.italic = false; p.family = "sans-serif" }
                vm.ret(vm.aR(a, 1))
            }
            b.method("getTypeface", "()Landroid/graphics/Typeface;") { vm, a in vm.ret(me(vm, a).typeface) }
            b.method("setShader", "(Landroid/graphics/Shader;)Landroid/graphics/Shader;") { vm, a in
                let p = me(vm, a); p.shader = vm.aR(a, 1)
                if let s = vm.aR(a, 1) { p.color = vm.fieldI(s, "dexvmColor") }
                vm.ret(vm.aR(a, 1))
            }
            for (n, d) in [("setAntiAlias", "(Z)V"), ("setDither", "(Z)V"), ("setFilterBitmap", "(Z)V"), ("setSubpixelText", "(Z)V"),
                           ("setLinearText", "(Z)V"), ("setUnderlineText", "(Z)V"), ("setStrikeThruText", "(Z)V"), ("setTextSkewX", "(F)V"),
                           ("setTextScaleX", "(F)V"), ("setLetterSpacing", "(F)V"), ("setStrokeMiter", "(F)V"), ("setFlags", "(I)V")] {
                b.method(n, d) { _, _ in }
            }
            b.method("setShadowLayer", "(FFFI)V") { _, _ in }
            b.method("clearShadowLayer", "()V") { _, _ in }
            b.method("setColorFilter", "(Landroid/graphics/ColorFilter;)Landroid/graphics/ColorFilter;") { vm, a in vm.ret(vm.aR(a, 1)) }
            b.method("setXfermode", "(Landroid/graphics/Xfermode;)Landroid/graphics/Xfermode;") { vm, a in vm.ret(vm.aR(a, 1)) }
            b.method("setMaskFilter", "(Landroid/graphics/MaskFilter;)Landroid/graphics/MaskFilter;") { vm, a in vm.ret(vm.aR(a, 1)) }
            b.method("setPathEffect", "(Landroid/graphics/PathEffect;)Landroid/graphics/PathEffect;") { vm, a in vm.ret(vm.aR(a, 1)) }
            b.method("getFlags", "()I") { vm, a in vm.ret(me(vm, a).flags) }
            b.method("isAntiAlias", "()Z") { vm, _ in vm.ret(true) }
            func chars(_ vm: VM, _ o: VMObject?) throws -> [UInt16] { try vm.chars(o) }
            b.method("measureText", "(\(S))F") { vm, a in let p = me(vm, a); vm.ret(textWidth(try chars(vm, vm.aR(a, 1)), p.textSize, bold: p.bold)) }
            b.method("measureText", "(\(S)II)F") { vm, a in
                let p = me(vm, a), s = try chars(vm, vm.aR(a, 1))
                let st = max(0, Int(vm.aI(a, 2))), en = min(s.count, Int(vm.aI(a, 3)))
                vm.ret(textWidth(st < en ? Array(s[st..<en]) : [], p.textSize, bold: p.bold))
            }
            b.method("measureText", "(\(CS)II)F") { vm, a in
                let p = me(vm, a), s = try chars(vm, vm.aR(a, 1))
                let st = max(0, Int(vm.aI(a, 2))), en = min(s.count, Int(vm.aI(a, 3)))
                vm.ret(textWidth(st < en ? Array(s[st..<en]) : [], p.textSize, bold: p.bold))
            }
            b.method("measureText", "([CII)F") { vm, a in
                let p = me(vm, a), arr = try vm.nn(vm.aR(a, 1)) as! VMArray
                let st = Int(vm.aI(a, 2)), n = Int(vm.aI(a, 3))
                vm.ret(textWidth(arr.p[st..<(st + n)].map { UInt16(truncatingIfNeeded: $0) }, p.textSize, bold: p.bold))
            }
            b.method("getTextBounds", "(\(S)II\(R))V") { vm, a in
                let p = me(vm, a), s = try chars(vm, vm.aR(a, 1))
                let st = max(0, Int(vm.aI(a, 2))), en = min(s.count, Int(vm.aI(a, 3)))
                let w = textWidth(st < en ? Array(s[st..<en]) : [], p.textSize, bold: p.bold)
                let r = try vm.nn(vm.aR(a, 4))
                vm.setFieldI(r, "left", 0); vm.setFieldI(r, "top", Int32(-p.textSize * 0.72))
                vm.setFieldI(r, "right", Int32(w.rounded())); vm.setFieldI(r, "bottom", Int32(p.textSize * 0.02))
            }
            b.method("getTextWidths", "(\(S)[F)I") { vm, a in
                let p = me(vm, a), s = try chars(vm, vm.aR(a, 1)), arr = try vm.nn(vm.aR(a, 2)) as! VMArray
                for (i, c) in s.enumerated() where i < arr.count { arr.p[i] = Int64(textWidth([c], p.textSize, bold: p.bold).bitPattern) }
                vm.ret(Int32(s.count))
            }
            b.method("breakText", "(\(S)ZF[F)I") { vm, a in
                let p = me(vm, a), s = try chars(vm, vm.aR(a, 1)), maxW = vm.aF(a, 3)
                var w: Float = 0, n = 0
                for c in s { let cw = textWidth([c], p.textSize, bold: p.bold); if w + cw > maxW { break }; w += cw; n += 1 }
                if let arr = vm.aR(a, 4) as? VMArray, arr.count > 0 { arr.p[0] = Int64(w.bitPattern) }
                vm.ret(Int32(n))
            }
            b.method("ascent", "()F") { vm, a in vm.ret(-me(vm, a).textSize * 0.928) }
            b.method("descent", "()F") { vm, a in vm.ret(me(vm, a).textSize * 0.244) }
            b.method("getFontSpacing", "()F") { vm, a in vm.ret(me(vm, a).textSize * 1.172) }
            func fillMetrics(_ vm: VM, _ p: VMPaint, _ o: VMObject, int: Bool) {
                let ts = p.textSize
                let vals: [(String, Float)] = [("top", -ts * 1.056), ("ascent", -ts * 0.928), ("descent", ts * 0.244), ("bottom", ts * 0.271), ("leading", 0)]
                for (n, v) in vals { if int { vm.setFieldI(o, n, Int32(v.rounded(.up))) } else { vm.setFieldF(o, n, v) } }
            }
            b.method("getFontMetrics", "()Landroid/graphics/Paint$FontMetrics;") { vm, a in
                let o = vm.newObject(try vm.findClass("Landroid/graphics/Paint$FontMetrics;"))
                fillMetrics(vm, me(vm, a), o, int: false); vm.ret(o)
            }
            b.method("getFontMetrics", "(Landroid/graphics/Paint$FontMetrics;)F") { vm, a in
                if let o = vm.aR(a, 1) { fillMetrics(vm, me(vm, a), o, int: false) }
                vm.ret(me(vm, a).textSize * 1.172)
            }
            b.method("getFontMetricsInt", "()Landroid/graphics/Paint$FontMetricsInt;") { vm, a in
                let o = vm.newObject(try vm.findClass("Landroid/graphics/Paint$FontMetricsInt;"))
                fillMetrics(vm, me(vm, a), o, int: true); vm.ret(o)
            }
            b.method("getFontMetricsInt", "(Landroid/graphics/Paint$FontMetricsInt;)I") { vm, a in
                if let o = vm.aR(a, 1) { fillMetrics(vm, me(vm, a), o, int: true) }
                vm.ret(Int32((me(vm, a).textSize * 1.172).rounded()))
            }
        }
        pc.factory = { cls in VMPaint(cls: cls) }

        // --- Path ---
        let pathc = vm.defineClass(PA) { b in
            func me(_ vm: VM, _ a: Int) -> VMPath { vm.aR(a, 0) as! VMPath }
            func add(_ p: VMPath, _ s: String) { p.d += (p.d.isEmpty ? "" : " ") + s }
            b.method("<init>", "()V") { _, _ in }
            b.method("<init>", "(\(PA))V") { vm, a in if let o = vm.aR(a, 1) as? VMPath { me(vm, a).d = o.d; me(vm, a).evenOdd = o.evenOdd } }
            b.method("set", "(\(PA))V") { vm, a in if let o = vm.aR(a, 1) as? VMPath { me(vm, a).d = o.d; me(vm, a).evenOdd = o.evenOdd } }
            b.method("reset", "()V") { vm, a in me(vm, a).d = "" }
            b.method("rewind", "()V") { vm, a in me(vm, a).d = "" }
            b.method("isEmpty", "()Z") { vm, a in vm.ret(me(vm, a).empty) }
            b.method("moveTo", "(FF)V") { vm, a in
                let p = me(vm, a); p.lastX = vm.aF(a, 1); p.lastY = vm.aF(a, 2); p.startX = p.lastX; p.startY = p.lastY
                add(p, "M\(fs(p.lastX)) \(fs(p.lastY))")
            }
            b.method("rMoveTo", "(FF)V") { vm, a in
                let p = me(vm, a); p.lastX += vm.aF(a, 1); p.lastY += vm.aF(a, 2); p.startX = p.lastX; p.startY = p.lastY
                add(p, "M\(fs(p.lastX)) \(fs(p.lastY))")
            }
            b.method("lineTo", "(FF)V") { vm, a in
                let p = me(vm, a); if p.d.isEmpty { add(p, "M0 0") }
                p.lastX = vm.aF(a, 1); p.lastY = vm.aF(a, 2); add(p, "L\(fs(p.lastX)) \(fs(p.lastY))")
            }
            b.method("rLineTo", "(FF)V") { vm, a in
                let p = me(vm, a); if p.d.isEmpty { add(p, "M0 0") }
                p.lastX += vm.aF(a, 1); p.lastY += vm.aF(a, 2); add(p, "L\(fs(p.lastX)) \(fs(p.lastY))")
            }
            b.method("quadTo", "(FFFF)V") { vm, a in
                let p = me(vm, a); if p.d.isEmpty { add(p, "M0 0") }
                p.lastX = vm.aF(a, 3); p.lastY = vm.aF(a, 4)
                add(p, "Q\(fs(vm.aF(a, 1))) \(fs(vm.aF(a, 2))) \(fs(p.lastX)) \(fs(p.lastY))")
            }
            b.method("cubicTo", "(FFFFFF)V") { vm, a in
                let p = me(vm, a); if p.d.isEmpty { add(p, "M0 0") }
                p.lastX = vm.aF(a, 5); p.lastY = vm.aF(a, 6)
                add(p, "C\(fs(vm.aF(a, 1))) \(fs(vm.aF(a, 2))) \(fs(vm.aF(a, 3))) \(fs(vm.aF(a, 4))) \(fs(p.lastX)) \(fs(p.lastY))")
            }
            b.method("close", "()V") { vm, a in let p = me(vm, a); add(p, "Z"); p.lastX = p.startX; p.lastY = p.startY }
            func ellipse(_ p: VMPath, _ l: Float, _ t: Float, _ r: Float, _ bt: Float) {
                let rx = (r - l) / 2, ry = (bt - t) / 2, cx = l + rx, cy = t + ry
                add(p, "M\(fs(cx + rx)) \(fs(cy)) A\(fs(rx)) \(fs(ry)) 0 1 1 \(fs(cx - rx)) \(fs(cy)) A\(fs(rx)) \(fs(ry)) 0 1 1 \(fs(cx + rx)) \(fs(cy)) Z")
            }
            b.method("addCircle", "(FFFLandroid/graphics/Path$Direction;)V") { vm, a in
                let x = vm.aF(a, 1), y = vm.aF(a, 2), r = vm.aF(a, 3)
                ellipse(me(vm, a), x - r, y - r, x + r, y + r)
            }
            b.method("addOval", "(\(RF)Landroid/graphics/Path$Direction;)V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); ellipse(me(vm, a), l, t, r, bt)
            }
            b.method("addOval", "(FFFFLandroid/graphics/Path$Direction;)V") { vm, a in
                ellipse(me(vm, a), vm.aF(a, 1), vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4))
            }
            func rect(_ p: VMPath, _ l: Float, _ t: Float, _ r: Float, _ bt: Float) {
                add(p, "M\(fs(l)) \(fs(t)) L\(fs(r)) \(fs(t)) L\(fs(r)) \(fs(bt)) L\(fs(l)) \(fs(bt)) Z")
            }
            b.method("addRect", "(FFFFLandroid/graphics/Path$Direction;)V") { vm, a in rect(me(vm, a), vm.aF(a, 1), vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4)) }
            b.method("addRect", "(\(RF)Landroid/graphics/Path$Direction;)V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); rect(me(vm, a), l, t, r, bt)
            }
            func rrect(_ p: VMPath, _ l: Float, _ t: Float, _ r: Float, _ bt: Float, _ rx0: Float, _ ry0: Float) {
                let rx = min(rx0, (r - l) / 2), ry = min(ry0, (bt - t) / 2)
                add(p, "M\(fs(l + rx)) \(fs(t)) L\(fs(r - rx)) \(fs(t)) A\(fs(rx)) \(fs(ry)) 0 0 1 \(fs(r)) \(fs(t + ry)) L\(fs(r)) \(fs(bt - ry)) " +
                       "A\(fs(rx)) \(fs(ry)) 0 0 1 \(fs(r - rx)) \(fs(bt)) L\(fs(l + rx)) \(fs(bt)) A\(fs(rx)) \(fs(ry)) 0 0 1 \(fs(l)) \(fs(bt - ry)) " +
                       "L\(fs(l)) \(fs(t + ry)) A\(fs(rx)) \(fs(ry)) 0 0 1 \(fs(l + rx)) \(fs(t)) Z")
            }
            b.method("addRoundRect", "(\(RF)FFLandroid/graphics/Path$Direction;)V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); rrect(me(vm, a), l, t, r, bt, vm.aF(a, 2), vm.aF(a, 3))
            }
            b.method("addRoundRect", "(FFFFFFLandroid/graphics/Path$Direction;)V") { vm, a in
                rrect(me(vm, a), vm.aF(a, 1), vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5), vm.aF(a, 6))
            }
            func arc(_ vm: VM, _ p: VMPath, _ l: Float, _ t: Float, _ r: Float, _ bt: Float, _ start: Float, _ sweep: Float, move: Bool) {
                let rx = (r - l) / 2, ry = (bt - t) / 2, cx = l + rx, cy = t + ry
                func pt(_ deg: Float) -> (Float, Float) { let rad = Double(deg) * .pi / 180; return (cx + rx * Float(cos(rad)), cy + ry * Float(sin(rad))) }
                let (x0, y0) = pt(start)
                add(p, (move || p.d.isEmpty ? "M" : "L") + "\(fs(x0)) \(fs(y0))")
                // 大きな弧は 2 つに分ける（360 度ちょうどは SVG で描けないため）
                var s = start, left = sweep
                while abs(left) > 0.001 {
                    let step = left > 0 ? min(left, 180) : max(left, -180)
                    let (x1, y1) = pt(s + step)
                    add(p, "A\(fs(rx)) \(fs(ry)) 0 0 \(step > 0 ? 1 : 0) \(fs(x1)) \(fs(y1))")
                    s += step; left -= step
                    p.lastX = x1; p.lastY = y1
                }
            }
            b.method("arcTo", "(\(RF)FFZ)V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); arc(vm, me(vm, a), l, t, r, bt, vm.aF(a, 2), vm.aF(a, 3), move: vm.aI(a, 4) != 0)
            }
            b.method("arcTo", "(\(RF)FF)V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); arc(vm, me(vm, a), l, t, r, bt, vm.aF(a, 2), vm.aF(a, 3), move: false)
            }
            b.method("arcTo", "(FFFFFFZ)V") { vm, a in
                arc(vm, me(vm, a), vm.aF(a, 1), vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5), vm.aF(a, 6), move: vm.aI(a, 7) != 0)
            }
            b.method("addArc", "(\(RF)FF)V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); arc(vm, me(vm, a), l, t, r, bt, vm.aF(a, 2), vm.aF(a, 3), move: true)
            }
            b.method("addArc", "(FFFFFF)V") { vm, a in
                arc(vm, me(vm, a), vm.aF(a, 1), vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5), vm.aF(a, 6), move: true)
            }
            b.method("addPath", "(\(PA))V") { vm, a in if let o = vm.aR(a, 1) as? VMPath, !o.d.isEmpty { add(me(vm, a), o.d) } }
            b.method("setFillType", "(Landroid/graphics/Path$FillType;)V") { vm, a in me(vm, a).evenOdd = try vm.enumOrdinal(vm.aR(a, 1)) % 2 == 1 }
            b.method("offset", "(FF)V") { vm, a in
                // 簡単のため、M・L などの後ろの座標だけをずらす（A の半径はずらさない）
                let p = me(vm, a), dx = vm.aF(a, 1), dy = vm.aF(a, 2)
                var out: [String] = [], cmd = "", idx = 0
                for tok in p.d.split(separator: " ") {
                    var t = String(tok)
                    if let f = t.first, f.isLetter { cmd = String(f); t.removeFirst(); idx = 0 }
                    guard let v = Float(t) else { out.append(cmd + t); continue }
                    var nv = v
                    if cmd == "A" { if idx == 5 { nv += dx } else if idx == 6 { nv += dy } }
                    else if cmd != "Z" { nv += idx % 2 == 0 ? dx : dy }
                    out.append((idx == 0 ? cmd : "") + fs(nv)); idx += 1
                }
                p.d = out.joined(separator: " ")
            }
            b.method("computeBounds", "(\(RF)Z)V") { vm, a in
                // だいたい（座標の最小・最大）
                let p = me(vm, a)
                var xs: [Float] = [], ys: [Float] = [], cmd = "", idx = 0
                for tok in p.d.split(separator: " ") {
                    var t = String(tok)
                    if let f = t.first, f.isLetter { cmd = String(f); t.removeFirst(); idx = 0 }
                    guard let v = Float(t) else { continue }
                    if cmd == "A" { if idx == 5 { xs.append(v) } else if idx == 6 { ys.append(v) } } else if idx % 2 == 0 { xs.append(v) } else { ys.append(v) }
                    idx += 1
                }
                let r = try vm.nn(vm.aR(a, 1))
                vm.setFieldF(r, "left", xs.min() ?? 0); vm.setFieldF(r, "top", ys.min() ?? 0)
                vm.setFieldF(r, "right", xs.max() ?? 0); vm.setFieldF(r, "bottom", ys.max() ?? 0)
            }
        }
        pathc.factory = { cls in VMPath(cls: cls) }

        // --- Bitmap ---
        let bc = vm.defineClass(B) { b in
            func me(_ vm: VM, _ a: Int) -> VMBitmap { vm.aR(a, 0) as! VMBitmap }
            b.method("getWidth", "()I") { vm, a in vm.ret(me(vm, a).w) }
            b.method("getHeight", "()I") { vm, a in vm.ret(me(vm, a).h) }
            b.method("getScaledWidth", "(I)I") { vm, a in vm.ret(me(vm, a).w) }
            b.method("getScaledHeight", "(I)I") { vm, a in vm.ret(me(vm, a).h) }
            b.method("getByteCount", "()I") { vm, a in vm.ret(me(vm, a).w &* me(vm, a).h &* 4) }
            b.method("getRowBytes", "()I") { vm, a in vm.ret(me(vm, a).w &* 4) }
            b.method("isMutable", "()Z") { vm, a in vm.ret(me(vm, a).mutable) }
            b.method("isRecycled", "()Z") { vm, _ in vm.ret(false) }
            b.method("recycle", "()V") { _, _ in }
            b.method("hasAlpha", "()Z") { vm, _ in vm.ret(true) }
            b.method("setHasAlpha", "(Z)V") { _, _ in }
            b.method("setDensity", "(I)V") { _, _ in }
            b.method("getDensity", "()I") { vm, _ in vm.ret(Int32(320)) }
            b.method("prepareToDraw", "()V") { _, _ in }
            b.method("dexvmSpec", "()\(S)") { vm, a in vm.ret(me(vm, a).spec) }
            b.method("getConfig", "()Landroid/graphics/Bitmap$Config;") { vm, _ in
                let c = try vm.findClass("Landroid/graphics/Bitmap$Config;")
                try vm.ensureInit(c)
                vm.ret(c.fields["ARGB_8888"].map { c.sr[$0.slot] } ?? nil)
            }
            b.method("eraseColor", "(I)V") { vm, a in
                let bm = me(vm, a)
                vm.android.emit("d", "b\(bm.id)", "E" + US + String(vm.aI(a, 1)))
            }
            b.method("setPixel", "(III)V") { vm, a in
                let bm = me(vm, a)
                vm.android.emit("d", "b\(bm.id)", ["X", String(vm.aI(a, 1)), String(vm.aI(a, 2)), String(vm.aI(a, 3))].joined(separator: US))
            }
            b.method("getPixel", "(II)I") { vm, _ in vm.ret(Int32(0)) }   // ページの絵は読めない
            b.method("compress", "(Landroid/graphics/Bitmap$CompressFormat;ILjava/io/OutputStream;)Z") { vm, _ in vm.ret(false) }
            func make(_ vm: VM, _ w: Int32, _ h: Int32) throws -> VMBitmap {
                let bm = VMBitmap(cls: try vm.findClass(B))
                bm.id = vm.android.nextBitmap; bm.w = max(1, w); bm.h = max(1, h); bm.mutable = true; bm.spec = "b:\(bm.id)"
                vm.android.emit("b", String(bm.id), String(bm.w), String(bm.h))
                return bm
            }
            func blit(_ vm: VM, _ dst: VMBitmap, _ src: VMBitmap, _ sx: Int32, _ sy: Int32, _ sw: Int32, _ sh: Int32) {
                vm.android.emit("d", "b\(dst.id)", ["B", src.spec, String(src.w), String(src.h), String(sx), String(sy), String(sw), String(sh), "0", "0", String(dst.w), String(dst.h), "255"].joined(separator: US))
            }
            b.staticMethod("createBitmap", "(IILandroid/graphics/Bitmap$Config;)\(B)") { vm, a in vm.ret(try make(vm, vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("createBitmap", "(IILandroid/graphics/Bitmap$Config;Z)\(B)") { vm, a in vm.ret(try make(vm, vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("createBitmap", "(Landroid/util/DisplayMetrics;IILandroid/graphics/Bitmap$Config;)\(B)") { vm, a in vm.ret(try make(vm, vm.aI(a, 1), vm.aI(a, 2))) }
            b.staticMethod("createBitmap", "(\(B))\(B)") { vm, a in
                let s = try vm.nn(vm.aR(a, 0)) as! VMBitmap
                let d = try make(vm, s.w, s.h); blit(vm, d, s, 0, 0, s.w, s.h); d.mutable = false; vm.ret(d)
            }
            b.staticMethod("createBitmap", "(\(B)IIII)\(B)") { vm, a in
                let s = try vm.nn(vm.aR(a, 0)) as! VMBitmap
                let d = try make(vm, vm.aI(a, 3), vm.aI(a, 4)); blit(vm, d, s, vm.aI(a, 1), vm.aI(a, 2), vm.aI(a, 3), vm.aI(a, 4)); vm.ret(d)
            }
            b.staticMethod("createBitmap", "(\(B)IIIILandroid/graphics/Matrix;Z)\(B)") { vm, a in
                let s = try vm.nn(vm.aR(a, 0)) as! VMBitmap
                let w = vm.aI(a, 3), h = vm.aI(a, 4)
                // 行列（回転・拡大）は、絵の命令で当てる
                if let m = vm.aR(a, 5) {
                    try vm.invokeVirtual(m, "dexvmAffine()[F")
                    var f = (vm.retR as! VMArray).p.map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) }
                    // 変形したあとの四隅から、新しい絵の大きさを決める
                    let pts = [(Float(0), Float(0)), (Float(w), Float(0)), (Float(0), Float(h)), (Float(w), Float(h))].map { (x, y) in
                        (f[0] * x + f[2] * y + f[4], f[1] * x + f[3] * y + f[5]) }
                    let minX = pts.map { $0.0 }.min()!, maxX = pts.map { $0.0 }.max()!
                    let minY = pts.map { $0.1 }.min()!, maxY = pts.map { $0.1 }.max()!
                    f[4] -= minX; f[5] -= minY
                    let d = try make(vm, Int32((maxX - minX).rounded()), Int32((maxY - minY).rounded()))
                    vm.android.emit("d", "b\(d.id)", (["M"] + f.map(fs)).joined(separator: US) + RS +
                        ["B", s.spec, String(s.w), String(s.h), String(vm.aI(a, 1)), String(vm.aI(a, 2)), String(w), String(h), "0", "0", String(w), String(h), "255"].joined(separator: US) + RS + "I")
                    vm.ret(d); return
                }
                let d = try make(vm, w, h)
                blit(vm, d, s, vm.aI(a, 1), vm.aI(a, 2), w, h)
                vm.ret(d)
            }
            b.staticMethod("createScaledBitmap", "(\(B)IIZ)\(B)") { vm, a in
                let s = try vm.nn(vm.aR(a, 0)) as! VMBitmap
                let w = vm.aI(a, 1), h = vm.aI(a, 2)
                if !s.mutable && !s.spec.hasPrefix("b:") {
                    // 画像から作ったものは、大きさだけ変える（ページで拡大して描く）
                    let d = VMBitmap(cls: s.cls); d.id = vm.android.nextBitmap; d.w = w; d.h = h; d.spec = s.spec
                    vm.ret(d); return
                }
                let d = try make(vm, w, h); blit(vm, d, s, 0, 0, s.w, s.h); vm.ret(d)
            }
            b.method("copy", "(Landroid/graphics/Bitmap$Config;Z)\(B)") { vm, a in
                let s = me(vm, a)
                let d = try make(vm, s.w, s.h); blit(vm, d, s, 0, 0, s.w, s.h); d.mutable = vm.aI(a, 2) != 0; vm.ret(d)
            }
        }
        bc.factory = { cls in VMBitmap(cls: cls) }

        // BitmapFactory: 画像のリソースから
        vm.defineClass("Landroid/graphics/BitmapFactory;") { b in
            func fromRes(_ vm: VM, _ id: Int32) throws -> VMBitmap? {
                guard let spec = vm.android.drawable(.ref(UInt32(bitPattern: id))), !spec.code.hasPrefix("c:") else { return nil }
                let bm = VMBitmap(cls: try vm.findClass(B))
                bm.id = vm.android.nextBitmap; bm.spec = spec.code
                bm.w = Int32((spec.width * 2).rounded()); bm.h = Int32((spec.height * 2).rounded())
                vm.android.emit("i", spec.code)   // 先に読み込んでおく
                return bm
            }
            b.staticMethod("decodeResource", "(Landroid/content/res/Resources;I)\(B)") { vm, a in vm.ret(try fromRes(vm, vm.aI(a, 1))) }
            // 画像のファイルの中身から（ネットの画像など）。中身はページ（Safari）が読むので、ここでは大きさだけ調べる
            let O = "Landroid/graphics/BitmapFactory$Options;"
            func bytesOf(_ arr: VMArray, _ off: Int, _ len: Int) -> [UInt8] {
                var out = [UInt8](repeating: 0, count: max(0, len))
                for i in 0..<out.count { out[i] = UInt8(truncatingIfNeeded: arr.p[off + i]) }
                return out
            }
            func readAll(_ vm: VM, _ stream: VMObject) throws -> [UInt8] {
                let buf = try vm.newArray("[B", 65536)
                var out: [UInt8] = []
                while true {
                    try vm.invokeVirtual(stream, "read([BII)I", args: [.ref(buf), .int(0), .int(65536)])
                    let n = Int(Int32(truncatingIfNeeded: vm.retP))
                    if n < 0 { break }
                    if n > 0 { out += bytesOf(buf, 0, n) }
                }
                return out
            }
            b.staticMethod("decodeByteArray", "([BII)\(B)") { vm, a in
                let arr = try vm.nn(vm.aR(a, 0)) as! VMArray
                vm.ret(try vm.decodeImage(bytesOf(arr, Int(vm.aI(a, 1)), Int(vm.aI(a, 2))), nil))
            }
            b.staticMethod("decodeByteArray", "([BII\(O))\(B)") { vm, a in
                let arr = try vm.nn(vm.aR(a, 0)) as! VMArray
                vm.ret(try vm.decodeImage(bytesOf(arr, Int(vm.aI(a, 1)), Int(vm.aI(a, 2))), vm.aR(a, 3)))
            }
            b.staticMethod("decodeStream", "(Ljava/io/InputStream;)\(B)") { vm, a in
                guard let st = vm.aR(a, 0) else { vm.ret(nil as VMObject?); return }
                vm.ret(try vm.decodeImage(readAll(vm, st), nil))
            }
            b.staticMethod("decodeStream", "(Ljava/io/InputStream;Landroid/graphics/Rect;\(O))\(B)") { vm, a in
                guard let st = vm.aR(a, 0) else { vm.ret(nil as VMObject?); return }
                vm.ret(try vm.decodeImage(readAll(vm, st), vm.aR(a, 2)))
            }
            let fileFn: NativeFn = { vm, a in
                let p = VFS.norm(try vm.nnS(vm.aR(a, 0)).string)
                guard let d = vm.vfs.files[p] else { vm.ret(nil as VMObject?); return }
                vm.ret(try vm.decodeImage(d, nil))
            }
            b.staticMethod("decodeFile", "(Ljava/lang/String;)\(B)", fileFn)
            b.staticMethod("decodeFile", "(Ljava/lang/String;\(O))\(B)") { vm, a in
                let p = VFS.norm(try vm.nnS(vm.aR(a, 0)).string)
                guard let d = vm.vfs.files[p] else { vm.ret(nil as VMObject?); return }
                vm.ret(try vm.decodeImage(d, vm.aR(a, 1)))
            }
            b.staticMethod("decodeResource", "(Landroid/content/res/Resources;ILandroid/graphics/BitmapFactory$Options;)\(B)") { vm, a in
                vm.ret(try fromRes(vm, vm.aI(a, 1)))
            }
        }
        vm.defineClass("Landroid/graphics/BitmapFactory$Options;") { b in
            b.field("inMutable", "Z"); b.field("inScaled", "Z"); b.field("inJustDecodeBounds", "Z"); b.field("inSampleSize", "I")
            b.field("outWidth", "I"); b.field("outHeight", "I"); b.field("inDensity", "I"); b.field("inTargetDensity", "I")
            b.field("inPreferredConfig", "Landroid/graphics/Bitmap$Config;")
            b.field("outMimeType", "Ljava/lang/String;"); b.field("outConfig", "Landroid/graphics/Bitmap$Config;")
            b.field("inPremultiplied", "Z"); b.field("inDither", "Z"); b.field("inBitmap", "Landroid/graphics/Bitmap;")
            b.field("inPreferredColorSpace", "Landroid/graphics/ColorSpace;"); b.field("outColorSpace", "Landroid/graphics/ColorSpace;")
            b.field("inTempStorage", "[B"); b.field("inScreenDensity", "I"); b.field("inPurgeable", "Z"); b.field("inInputShareable", "Z")
            b.method("<init>", "()V") { _, _ in }
        }

        // --- Canvas ---
        let cc = vm.defineClass(C) { b in
            func me(_ vm: VM, _ a: Int) -> VMCanvas { vm.aR(a, 0) as! VMCanvas }
            func paint(_ vm: VM, _ o: VMObject?) -> String { (o as? VMPaint)?.spec ?? VMPaint.defaultSpec }
            func op(_ c: VMCanvas, _ f: [String]) {
                c.ops.append(f.joined(separator: US))
                // Bitmap に描くものは、すぐ送る（View は onDraw の終わりにまとめて送る）
            }
            func flushIfBitmap(_ vm: VM, _ c: VMCanvas) {
                if c.target.hasPrefix("b"), !c.ops.isEmpty {
                    vm.android.emit("d", c.target, c.ops.joined(separator: RS)); c.ops.removeAll()
                }
            }
            func draw(_ vm: VM, _ a: Int, _ f: [String]) { let c = me(vm, a); op(c, f); flushIfBitmap(vm, c) }
            b.method("<init>", "()V") { _, _ in }
            b.method("<init>", "(\(B))V") { vm, a in
                let c = me(vm, a), bm = try vm.nn(vm.aR(a, 1)) as! VMBitmap
                c.target = "b\(bm.id)"; c.w = bm.w; c.h = bm.h
                vm.android.emit("d", c.target, "I")
            }
            b.method("setBitmap", "(\(B))V") { vm, a in
                let c = me(vm, a)
                if let bm = vm.aR(a, 1) as? VMBitmap { c.target = "b\(bm.id)"; c.w = bm.w; c.h = bm.h; vm.android.emit("d", c.target, "I") } else { c.target = "" }
            }
            b.method("getWidth", "()I") { vm, a in vm.ret(me(vm, a).w) }
            b.method("getHeight", "()I") { vm, a in vm.ret(me(vm, a).h) }
            b.method("getDensity", "()I") { vm, _ in vm.ret(Int32(320)) }
            b.method("isHardwareAccelerated", "()Z") { vm, _ in vm.ret(false) }
            b.method("drawColor", "(I)V") { vm, a in draw(vm, a, ["C", String(vm.aI(a, 1))]) }
            b.method("drawColor", "(ILandroid/graphics/PorterDuff$Mode;)V") { vm, a in
                // CLEAR（0 番）は透明に消す
                let mode = try vm.enumOrdinal(vm.aR(a, 2))
                draw(vm, a, mode == 0 ? ["E", "0"] : ["C", String(vm.aI(a, 1))])
            }
            b.method("drawARGB", "(IIII)V") { vm, a in
                let c = (vm.aI(a, 1) & 255) << 24 | (vm.aI(a, 2) & 255) << 16 | (vm.aI(a, 3) & 255) << 8 | (vm.aI(a, 4) & 255)
                draw(vm, a, ["C", String(c)])
            }
            b.method("drawRGB", "(III)V") { vm, a in
                let c = Int32(bitPattern: 0xff00_0000) | (vm.aI(a, 1) & 255) << 16 | (vm.aI(a, 2) & 255) << 8 | (vm.aI(a, 3) & 255)
                draw(vm, a, ["C", String(c)])
            }
            b.method("drawPaint", "(\(P))V") { vm, a in draw(vm, a, ["C", String((vm.aR(a, 1) as? VMPaint)?.color ?? 0)]) }
            b.method("drawRect", "(FFFF\(P))V") { vm, a in
                draw(vm, a, ["R", fs(vm.aF(a, 1)), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), fs(vm.aF(a, 4)), paint(vm, vm.aR(a, 5))])
            }
            for rc in [RF, R] {
                b.method("drawRect", "(\(rc)\(P))V") { vm, a in
                    let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); draw(vm, a, ["R", fs(l), fs(t), fs(r), fs(bt), paint(vm, vm.aR(a, 2))])
                }
            }
            b.method("drawCircle", "(FFF\(P))V") { vm, a in
                draw(vm, a, ["c", fs(vm.aF(a, 1)), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), paint(vm, vm.aR(a, 4))])
            }
            b.method("drawOval", "(\(RF)\(P))V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); draw(vm, a, ["O", fs(l), fs(t), fs(r), fs(bt), paint(vm, vm.aR(a, 2))])
            }
            b.method("drawOval", "(FFFF\(P))V") { vm, a in
                draw(vm, a, ["O", fs(vm.aF(a, 1)), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), fs(vm.aF(a, 4)), paint(vm, vm.aR(a, 5))])
            }
            b.method("drawRoundRect", "(\(RF)FF\(P))V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1))
                draw(vm, a, ["Q", fs(l), fs(t), fs(r), fs(bt), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), paint(vm, vm.aR(a, 4))])
            }
            b.method("drawRoundRect", "(FFFFFF\(P))V") { vm, a in
                draw(vm, a, ["Q", fs(vm.aF(a, 1)), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), fs(vm.aF(a, 4)), fs(vm.aF(a, 5)), fs(vm.aF(a, 6)), paint(vm, vm.aR(a, 7))])
            }
            b.method("drawArc", "(\(RF)FFZ\(P))V") { vm, a in
                let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1))
                draw(vm, a, ["A", fs(l), fs(t), fs(r), fs(bt), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), String(vm.aI(a, 4)), paint(vm, vm.aR(a, 5))])
            }
            b.method("drawArc", "(FFFFFFZ\(P))V") { vm, a in
                draw(vm, a, ["A", fs(vm.aF(a, 1)), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), fs(vm.aF(a, 4)), fs(vm.aF(a, 5)), fs(vm.aF(a, 6)),
                             String(vm.aI(a, 7)), paint(vm, vm.aR(a, 8))])
            }
            b.method("drawLine", "(FFFF\(P))V") { vm, a in
                draw(vm, a, ["L", fs(vm.aF(a, 1)), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), fs(vm.aF(a, 4)), paint(vm, vm.aR(a, 5))])
            }
            b.method("drawLines", "([F\(P))V") { vm, a in
                let pts = (try vm.nn(vm.aR(a, 1)) as! VMArray).p.map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) }
                let p = paint(vm, vm.aR(a, 2)), c = me(vm, a)
                var i = 0
                while i + 3 < pts.count { op(c, ["L", fs(pts[i]), fs(pts[i + 1]), fs(pts[i + 2]), fs(pts[i + 3]), p]); i += 4 }
                flushIfBitmap(vm, c)
            }
            b.method("drawPoint", "(FF\(P))V") { vm, a in
                let p = vm.aR(a, 3) as? VMPaint
                let r = max(1, (p?.strokeWidth ?? 1)) / 2
                let x = vm.aF(a, 1), y = vm.aF(a, 2)
                let fill = VMPaint(cls: p?.cls ?? pc); if let p = p { fill.copy(from: p) }; fill.style = 0
                draw(vm, a, (p?.cap ?? 0) == 1 ? ["c", fs(x), fs(y), fs(r), fill.spec] : ["R", fs(x - r), fs(y - r), fs(x + r), fs(y + r), fill.spec])
            }
            b.method("drawPoints", "([F\(P))V") { vm, a in
                let pts = (try vm.nn(vm.aR(a, 1)) as! VMArray).p.map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) }
                let p = vm.aR(a, 2) as? VMPaint, c = me(vm, a)
                let r = max(1, (p?.strokeWidth ?? 1)) / 2
                let fill = VMPaint(cls: p?.cls ?? pc); if let p = p { fill.copy(from: p) }; fill.style = 0
                var i = 0
                while i + 1 < pts.count { op(c, ["R", fs(pts[i] - r), fs(pts[i + 1] - r), fs(pts[i] + r), fs(pts[i + 1] + r), fill.spec]); i += 2 }
                flushIfBitmap(vm, c)
            }
            func text(_ vm: VM, _ a: Int, _ s: [UInt16], _ x: Float, _ y: Float, _ p: VMObject?) {
                draw(vm, a, ["T", fs(x), fs(y), String(decoding: s, as: UTF16.self), paint(vm, p)])
            }
            b.method("drawText", "(\(S)FF\(P))V") { vm, a in text(vm, a, try vm.chars(vm.aR(a, 1)), vm.aF(a, 2), vm.aF(a, 3), vm.aR(a, 4)) }
            b.method("drawText", "(\(S)IIFF\(P))V") { vm, a in
                let s = try vm.chars(vm.aR(a, 1)), st = Int(vm.aI(a, 2)), en = Int(vm.aI(a, 3))
                text(vm, a, Array(s[max(0, st)..<min(s.count, en)]), vm.aF(a, 4), vm.aF(a, 5), vm.aR(a, 6))
            }
            b.method("drawText", "(\(CS)IIFF\(P))V") { vm, a in
                let s = try vm.chars(vm.aR(a, 1)), st = Int(vm.aI(a, 2)), en = Int(vm.aI(a, 3))
                text(vm, a, Array(s[max(0, st)..<min(s.count, en)]), vm.aF(a, 4), vm.aF(a, 5), vm.aR(a, 6))
            }
            b.method("drawText", "([CIIFF\(P))V") { vm, a in
                let arr = try vm.nn(vm.aR(a, 1)) as! VMArray, st = Int(vm.aI(a, 2)), n = Int(vm.aI(a, 3))
                text(vm, a, arr.p[st..<(st + n)].map { UInt16(truncatingIfNeeded: $0) }, vm.aF(a, 4), vm.aF(a, 5), vm.aR(a, 6))
            }
            b.method("drawPath", "(\(PA)\(P))V") { vm, a in
                guard let p = vm.aR(a, 1) as? VMPath, !p.d.isEmpty else { return }
                draw(vm, a, ["p", p.d, p.evenOdd ? "1" : "0", paint(vm, vm.aR(a, 2))])
            }
            func alpha(_ p: VMObject?) -> String { String(((p as? VMPaint)?.color ?? -1) >> 24 & 255) }
            b.method("drawBitmap", "(\(B)FF\(P))V") { vm, a in
                guard let bm = vm.aR(a, 1) as? VMBitmap else { return }
                let x = vm.aF(a, 2), y = vm.aF(a, 3)
                draw(vm, a, ["B", bm.spec, String(bm.w), String(bm.h), "-1", "0", "0", "0", fs(x), fs(y), String(bm.w), String(bm.h), alpha(vm.aR(a, 4))])
            }
            for (sr, dr) in [(R, R), (R, RF)] {
                b.method("drawBitmap", "(\(B)\(sr)\(dr)\(P))V") { vm, a in
                    guard let bm = vm.aR(a, 1) as? VMBitmap else { return }
                    let (dl, dt, drr, db) = try vm.rect4(vm.aR(a, 3))
                    var src = ["-1", "0", "0", "0"]
                    if vm.aR(a, 2) != nil {
                        let (sl, st, srr, sb) = try vm.rect4(vm.aR(a, 2))
                        src = [fs(sl), fs(st), fs(srr - sl), fs(sb - st)]
                    }
                    draw(vm, a, ["B", bm.spec, String(bm.w), String(bm.h)] + src + [fs(dl), fs(dt), fs(drr - dl), fs(db - dt), alpha(vm.aR(a, 4))])
                }
            }
            b.method("drawBitmap", "(\(B)Landroid/graphics/Matrix;\(P))V") { vm, a in
                guard let bm = vm.aR(a, 1) as? VMBitmap, let m = vm.aR(a, 2) else { return }
                try vm.invokeVirtual(m, "dexvmAffine()[F")
                let f = (vm.retR as! VMArray).p.map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) }
                let c = me(vm, a)
                op(c, ["S"]); op(c, ["M"] + f.map(fs))
                op(c, ["B", bm.spec, String(bm.w), String(bm.h), "-1", "0", "0", "0", "0", "0", String(bm.w), String(bm.h), alpha(vm.aR(a, 3))]); op(c, ["s"])
                flushIfBitmap(vm, c)
            }
            b.method("dexvmDrawSpec", "(\(S)IIII)V") { vm, a in
                guard let s = (vm.aR(a, 1) as? VMString)?.string else { return }
                draw(vm, a, ["D", s, String(vm.aI(a, 2)), String(vm.aI(a, 3)), String(vm.aI(a, 4)), String(vm.aI(a, 5))])
            }
            // 変形・保存
            b.method("save", "()I") { vm, a in let c = me(vm, a); draw(vm, a, ["S"]); c.saves += 1; vm.ret(Int32(c.saves - 1)) }
            b.method("save", "(I)I") { vm, a in let c = me(vm, a); draw(vm, a, ["S"]); c.saves += 1; vm.ret(Int32(c.saves - 1)) }
            b.method("saveLayer", "(\(RF)\(P))I") { vm, a in let c = me(vm, a); draw(vm, a, ["S"]); c.saves += 1; vm.ret(Int32(c.saves - 1)) }
            b.method("saveLayer", "(FFFF\(P))I") { vm, a in let c = me(vm, a); draw(vm, a, ["S"]); c.saves += 1; vm.ret(Int32(c.saves - 1)) }
            b.method("saveLayerAlpha", "(\(RF)I)I") { vm, a in let c = me(vm, a); draw(vm, a, ["S"]); c.saves += 1; vm.ret(Int32(c.saves - 1)) }
            b.method("saveLayerAlpha", "(FFFFI)I") { vm, a in let c = me(vm, a); draw(vm, a, ["S"]); c.saves += 1; vm.ret(Int32(c.saves - 1)) }
            b.method("restore", "()V") { vm, a in
                let c = me(vm, a)
                guard c.saves > 1 else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "Underflow in restore") }
                c.saves -= 1; draw(vm, a, ["s"])
            }
            b.method("restoreToCount", "(I)V") { vm, a in
                let c = me(vm, a), n = max(1, Int(vm.aI(a, 1)))
                while c.saves > n { c.saves -= 1; op(c, ["s"]) }
                flushIfBitmap(vm, c)
            }
            b.method("getSaveCount", "()I") { vm, a in vm.ret(Int32(me(vm, a).saves)) }
            b.method("translate", "(FF)V") { vm, a in draw(vm, a, ["t", fs(vm.aF(a, 1)), fs(vm.aF(a, 2))]) }
            b.method("scale", "(FF)V") { vm, a in draw(vm, a, ["z", fs(vm.aF(a, 1)), fs(vm.aF(a, 2))]) }
            b.method("scale", "(FFFF)V") { vm, a in
                let px = vm.aF(a, 3), py = vm.aF(a, 4), c = me(vm, a)
                op(c, ["t", fs(px), fs(py)]); op(c, ["z", fs(vm.aF(a, 1)), fs(vm.aF(a, 2))]); op(c, ["t", fs(-px), fs(-py)]); flushIfBitmap(vm, c)
            }
            b.method("rotate", "(F)V") { vm, a in draw(vm, a, ["r", fs(vm.aF(a, 1))]) }
            b.method("rotate", "(FFF)V") { vm, a in
                let px = vm.aF(a, 2), py = vm.aF(a, 3), c = me(vm, a)
                op(c, ["t", fs(px), fs(py)]); op(c, ["r", fs(vm.aF(a, 1))]); op(c, ["t", fs(-px), fs(-py)]); flushIfBitmap(vm, c)
            }
            b.method("skew", "(FF)V") { vm, a in draw(vm, a, ["M", "1", fs(vm.aF(a, 2)), fs(vm.aF(a, 1)), "1", "0", "0"]) }
            b.method("concat", "(Landroid/graphics/Matrix;)V") { vm, a in
                guard let m = vm.aR(a, 1) else { return }
                try vm.invokeVirtual(m, "dexvmAffine()[F")
                let f = (vm.retR as! VMArray).p.map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) }
                draw(vm, a, ["M"] + f.map(fs))
            }
            b.method("clipRect", "(FFFF)Z") { vm, a in draw(vm, a, ["K", fs(vm.aF(a, 1)), fs(vm.aF(a, 2)), fs(vm.aF(a, 3)), fs(vm.aF(a, 4))]); vm.ret(true) }
            b.method("clipRect", "(IIII)Z") { vm, a in draw(vm, a, ["K", String(vm.aI(a, 1)), String(vm.aI(a, 2)), String(vm.aI(a, 3)), String(vm.aI(a, 4))]); vm.ret(true) }
            for rc in [RF, R] {
                b.method("clipRect", "(\(rc))Z") { vm, a in
                    let (l, t, r, bt) = try vm.rect4(vm.aR(a, 1)); draw(vm, a, ["K", fs(l), fs(t), fs(r), fs(bt)]); vm.ret(true)
                }
            }
            b.method("clipPath", "(\(PA))Z") { vm, a in
                if let p = vm.aR(a, 1) as? VMPath { draw(vm, a, ["k", p.d, p.evenOdd ? "1" : "0"]) }
                vm.ret(true)
            }
            b.method("getClipBounds", "(\(R))Z") { vm, a in
                let c = me(vm, a), r = try vm.nn(vm.aR(a, 1))
                vm.setFieldI(r, "left", 0); vm.setFieldI(r, "top", 0); vm.setFieldI(r, "right", c.w); vm.setFieldI(r, "bottom", c.h)
                vm.ret(true)
            }
        }
        cc.factory = { cls in VMCanvas(cls: cls) }

        // --- MotionEvent（タッチ）---
        let mc = vm.defineClass(M) { b in
            func me(_ vm: VM, _ a: Int) -> VMMotion { vm.aR(a, 0) as! VMMotion }
            b.method("getAction", "()I") { vm, a in vm.ret(me(vm, a).action) }
            b.method("getActionMasked", "()I") { vm, a in vm.ret(me(vm, a).action) }
            b.method("getActionIndex", "()I") { vm, _ in vm.ret(Int32(0)) }
            b.method("getX", "()F") { vm, a in vm.ret(me(vm, a).x) }
            b.method("getY", "()F") { vm, a in vm.ret(me(vm, a).y) }
            b.method("getX", "(I)F") { vm, a in vm.ret(me(vm, a).x) }
            b.method("getY", "(I)F") { vm, a in vm.ret(me(vm, a).y) }
            b.method("getRawX", "()F") { vm, a in vm.ret(me(vm, a).rawX) }
            b.method("getRawY", "()F") { vm, a in vm.ret(me(vm, a).rawY) }
            b.method("getPointerCount", "()I") { vm, _ in vm.ret(Int32(1)) }
            b.method("getPointerId", "(I)I") { vm, _ in vm.ret(Int32(0)) }
            b.method("findPointerIndex", "(I)I") { vm, a in vm.ret(vm.aI(a, 1) == 0 ? Int32(0) : Int32(-1)) }
            b.method("getEventTime", "()J") { vm, a in vm.ret(me(vm, a).eventTime) }
            b.method("getDownTime", "()J") { vm, a in vm.ret(me(vm, a).downTime) }
            b.method("getPressure", "()F") { vm, _ in vm.ret(Float(1)) }
            b.method("getSize", "()F") { vm, _ in vm.ret(Float(0.1)) }
            b.method("getHistorySize", "()I") { vm, _ in vm.ret(Int32(0)) }
            b.method("getToolType", "(I)I") { vm, _ in vm.ret(Int32(1)) }
            b.method("getSource", "()I") { vm, _ in vm.ret(Int32(0x1002)) }
            b.method("setLocation", "(FF)V") { vm, a in me(vm, a).x = vm.aF(a, 1); me(vm, a).y = vm.aF(a, 2) }
            b.method("offsetLocation", "(FF)V") { vm, a in me(vm, a).x += vm.aF(a, 1); me(vm, a).y += vm.aF(a, 2) }
            b.method("recycle", "()V") { _, _ in }
            b.method("setAction", "(I)V") { vm, a in me(vm, a).action = vm.aI(a, 1) }
            b.staticMethod("obtain", "(\(M))\(M)") { vm, a in
                let o = try vm.nn(vm.aR(a, 0)) as! VMMotion, e = VMMotion(cls: o.cls)
                e.action = o.action; e.x = o.x; e.y = o.y; e.rawX = o.rawX; e.rawY = o.rawY; e.downTime = o.downTime; e.eventTime = o.eventTime
                vm.ret(e)
            }
            b.staticMethod("obtain", "(JJIFFI)\(M)") { vm, a in
                let e = VMMotion(cls: try vm.findClass(M))
                e.downTime = vm.aJ(a, 0); e.eventTime = vm.aJ(a, 2); e.action = vm.aI(a, 4); e.x = vm.aF(a, 5); e.y = vm.aF(a, 6)
                e.rawX = e.x; e.rawY = e.y
                vm.ret(e)
            }
        }
        mc.factory = { cls in VMMotion(cls: cls) }
    }
}

extension VMPaint {
    static let defaultSpec = "-16777216,0,0,24,0,0,sans-serif,0,0"
}

// MARK: - 画像を部品に出す・Drawable を作る

extension AndroidEnv {
    /// ImageView に画像を出す（大きさは dp）
    func showImage(_ v: VMView, _ d: DrawableSpec) {
        v.srcSpec = d
        if d.code.hasPrefix("f:") { emit("i", d.code) }
        emit("p", String(v.domId), "src", v.tint.map { tintSpec(d.code, $0) } ?? d.code)
        emit("p", String(v.domId), "isize", "\(d.width),\(d.height)")
    }
}

extension VM {
    /// Java の Drawable から画像の印を取り出す
    func specOf(_ d: VMObject) throws -> DrawableSpec {
        try invokeVirtual(d, "dexvmSpec()Ljava/lang/String;")
        let code = (retR as? VMString)?.string ?? ""
        try invokeVirtual(d, "getIntrinsicWidth()I")
        let w = Int32(truncatingIfNeeded: retP)
        try invokeVirtual(d, "getIntrinsicHeight()I")
        let h = Int32(truncatingIfNeeded: retP)
        var spec = code
        // アプリが自分で描く Drawable（DrawerArrowDrawable など）: Bitmap に一度描いて、その絵を使う
        if code.isEmpty, w > 0, h > 0, w <= 2048, h <= 2048, let m = d.cls.findVirtual("draw(Landroid/graphics/Canvas;)V"), m.code != nil,
           !m.owner.name.hasPrefix("Landroid/graphics/drawable/") {
            let bc = try findClass("Landroid/graphics/Bitmap;"); try ensureInit(bc)
            try invoke(bc.findMethod("createBitmap(IILandroid/graphics/Bitmap$Config;)Landroid/graphics/Bitmap;")!, args: [.int(Int64(w)), .int(Int64(h)), .ref(nil)])
            if let bm = retR as? VMBitmap {
                let cc = try findClass("Landroid/graphics/Canvas;")
                let c = newObject(cc)
                try invoke(cc.findMethod("<init>(Landroid/graphics/Bitmap;)V")!, args: [.ref(c), .ref(bm)])
                try invokeVirtual(d, "getBounds()Landroid/graphics/Rect;")
                if let r = retR, fieldI(r, "right") <= fieldI(r, "left") || fieldI(r, "bottom") <= fieldI(r, "top") {
                    try invokeVirtual(d, "setBounds(IIII)V", args: [.int(0), .int(0), .int(Int64(w)), .int(Int64(h))])
                }
                try invokeVirtual(d, "draw(Landroid/graphics/Canvas;)V", args: [.ref(c)])
                spec = bm.spec
            }
        }
        return DrawableSpec(code: spec, width: w > 0 ? Float(w) / 2 : 0, height: h > 0 ? Float(h) / 2 : 0)
    }

    /// View の背景の Drawable（本物の getBackground）。XML・style・setBackground* で決まったもの。無ければ null
    func backgroundObj(_ v: VMView) throws -> VMObject? {
        if let d = v.tvRefs["#bg"] { return d }
        guard let src = v.bgSrc else { return nil }
        let env = android
        var d: VMObject?
        if let c = env.color(src) {
            let cc = try findClass("Landroid/graphics/drawable/ColorDrawable;"); try ensureInit(cc)
            d = newObject(cc)
            try invoke(cc.findMethod("<init>(I)V")!, args: [.ref(d), .int(Int64(c))])
        } else {
            var x = src, n = 0
            while case .attr(let a) = x, n < 8, let t = env.res?.themeValue(env.currentTheme, [a]) { x = t; n += 1 }
            if case .ref(let id) = x { d = try? drawableObj(Int32(bitPattern: id)) }
        }
        if let d = d { v.tvRefs["#bg"] = d }
        return d
    }

    func setBackgroundObj(_ v: VMView, _ d: VMObject?) throws {
        let env = android
        v.bgSrc = nil
        if let d = d { v.tvRefs["#bg"] = d } else { v.tvRefs["#bg"] = nil }
        guard let d = d else { env.emit("p", String(v.domId), "bg", "0"); return }
        let s = try specOf(d).code
        if s.hasPrefix("k:") { env.emit("p", String(v.domId), "bg", String(s.dropFirst(2))) }
        else { env.emit("p", String(v.domId), "bgd", s) }
    }

    /// リソースの画像から Drawable（dexvm.Draw）を作る
    func drawableObj(_ id: Int32) throws -> VMObject? {
        let env = android
        // Android 本体の画像（android.R.drawable。APK には入っていない）
        if UInt32(bitPattern: id) >> 24 == 0x01, env.res?.values[UInt32(bitPattern: id)] == nil {
            return try frameworkDrawable(UInt32(bitPattern: id))
        }
        guard let v = env.res?.values[UInt32(bitPattern: id)], let d = env.drawable(.ref(UInt32(bitPattern: id))) ?? env.drawable(v) else {
            throw try makeThrow("Landroid/content/res/Resources$NotFoundException;", "drawable 0x" + String(UInt32(bitPattern: id), radix: 16))
        }
        if d.code.hasPrefix("f:") { env.emit("i", d.code) }
        var cn = "Ldexvm/Draw;"
        if case .string(let path)? = env.res?.resolve(v), path.hasSuffix(".xml"), let b = try? env.apk.read(path),
           let x = try? BinaryXml.parse(b), x.name == "vector" { cn = "Landroid/graphics/drawable/VectorDrawable;" }
        let c = try findClass(cn); try ensureInit(c)
        let o = newObject(c)
        try invoke(c.findMethod("<init>(Ljava/lang/String;FF)V")!, args: [.ref(o), .ref(str(d.code)), .int(Int64(d.width.bitPattern)), .int(Int64(d.height.bitPattern))])
        return o
    }

    /// android.R.drawable の画像。本体の list_selector_background などは、ふだんは透明な選択の背景
    /// （押したときの色は部品の押した表示が出す）。絵の入っていないものも透明な Drawable にする
    func frameworkDrawable(_ id: UInt32) throws -> VMObject? {
        let c = try findClass("Landroid/graphics/drawable/ColorDrawable;"); try ensureInit(c)
        let o = newObject(c)
        try invoke(c.findMethod("<init>(I)V")!, args: [.ref(o), .int(0)])
        return o
    }

    func displayMetrics() throws -> VMObject {
        let c = try findClass("Landroid/util/DisplayMetrics;"); try ensureInit(c)
        let o = newObject(c)
        try invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
        setFieldI(o, "widthPixels", Int32(android.screenW)); setFieldI(o, "heightPixels", Int32(android.screenH))
        return o
    }

    /// ページから: 画面の大きさ（px）
    public func setScreen(_ w: Int, _ h: Int) { android.screenW = w; android.screenH = h }
}
