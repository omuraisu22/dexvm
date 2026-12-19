// RealPaint.swift — android.graphics.Paint の native（本物では hwui の Paint・PaintGlue と minikin）

extension RealGfx {
    static func paint(_ h: Int64) -> SPaint { handles[h] as? SPaint ?? SPaint() }
    /// Color の long（ColorSpace 付き）→ ARGB の int
    static func argb(fromLong c: Int64) -> Int32 {
        let u = UInt64(bitPattern: c)
        if u & 0x3f == 0 { return Int32(truncatingIfNeeded: u >> 32) }
        func half(_ h: UInt16) -> Float {
            let s: Float = h & 0x8000 != 0 ? -1 : 1, e = Int((h >> 10) & 0x1f), m = Float(h & 0x3ff)
            if e == 0 { return s * m / 1024 / 16384 }
            if e == 31 { return m == 0 ? s * .infinity : .nan }
            var v = (1 + m / 1024) * s
            if e >= 15 { for _ in 0..<(e - 15) { v *= 2 } } else { for _ in 0..<(15 - e) { v /= 2 } }
            return v
        }
        func b(_ f: Float) -> UInt32 { UInt32(max(0, min(255, (f * 255).rounded()))) }
        let r = half(UInt16(truncatingIfNeeded: u >> 48)), g = half(UInt16(truncatingIfNeeded: u >> 32)), bl = half(UInt16(truncatingIfNeeded: u >> 16))
        let a = Float((u >> 6) & 0x3ff) / 1023
        return Int32(bitPattern: b(a) << 24 | b(r) << 16 | b(g) << 8 | b(bl))
    }
}

extension VM {
    /// char[] か String の中身（UTF-16）
    func utf16(_ o: VMObject?) throws -> [UInt16] {
        if let s = o as? VMString { return s.chars }
        if let a = o as? VMArray { return a.p.map { UInt16(truncatingIfNeeded: $0) } }
        throw try makeThrow("Ljava/lang/NullPointerException;")
    }

    func installRealPaint() {
        let PN = "Landroid/graphics/Paint;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[PN, default: [:]][sig] = f }
        func P(_ vm: VM, _ a: Int) -> SPaint { RealGfx.paint(vm.aJ(a, 0)) }
        n("nGetNativeFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n("nInit()J") { vm, _ in vm.ret(RealGfx.newHandle(SPaint())) }
        n("nInitWithPaint(J)J") { vm, a in vm.ret(RealGfx.newHandle(P(vm, a).copy())) }
        n("nReset(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = SPaint() }
        n("nSet(JJ)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = RealGfx.paint(vm.aJ(a, 2)).copy() }

        // 数の設定（J の後の引数は 2 番から）
        let fl: [(String, ReferenceWritableKeyPath<SPaint, Float>)] = [
            ("StrokeWidth", \.strokeWidth), ("StrokeMiter", \.strokeMiter), ("TextSize", \.textSize), ("TextScaleX", \.textScaleX),
            ("TextSkewX", \.textSkewX), ("LetterSpacing", \.letterSpacing), ("WordSpacing", \.wordSpacing),
        ]
        for (k, kp) in fl {
            n("nGet\(k)(J)F") { vm, a in vm.ret(P(vm, a)[keyPath: kp]) }
            n("nSet\(k)(JF)V") { vm, a in P(vm, a)[keyPath: kp] = vm.aF(a, 2) }
        }
        let ints: [(String, ReferenceWritableKeyPath<SPaint, Int32>)] = [
            ("Style", \.style), ("StrokeCap", \.cap), ("StrokeJoin", \.join), ("TextAlign", \.align), ("Hinting", \.hinting),
            ("StartHyphenEdit", \.startHyphen), ("EndHyphenEdit", \.endHyphen),
        ]
        for (k, kp) in ints {
            n("nGet\(k)(J)I") { vm, a in vm.ret(P(vm, a)[keyPath: kp]) }
            n("nSet\(k)(JI)V") { vm, a in P(vm, a)[keyPath: kp] = vm.aI(a, 2) }
        }
        n("nGetFlags(J)I") { vm, a in vm.ret(P(vm, a).flags) }
        n("nSetFlags(JI)V") { vm, a in P(vm, a).flags = vm.aI(a, 2) }
        // 1 ビットの設定（Paint の旗）
        for (k, bit) in [("AntiAlias", 1), ("FilterBitmap", 2), ("Dither", 4), ("UnderlineText", 8), ("StrikeThruText", 16),
                         ("FakeBoldText", 32), ("LinearText", 64), ("SubpixelText", 128)] as [(String, Int32)] {
            n("nSet\(k)(JZ)V") { vm, a in
                let p = P(vm, a)
                if vm.aI(a, 2) != 0 { p.flags |= bit } else { p.flags &= ~bit }
            }
        }
        n("nGetElegantTextHeight(J)I") { vm, a in vm.ret(Int32(P(vm, a).elegant ? 1 : 0)) }
        n("nSetElegantTextHeight(JI)V") { vm, a in P(vm, a).elegant = vm.aI(a, 2) == 1 }
        n("nSetColor(JI)V") { vm, a in let p = P(vm, a); p.color = vm.aI(a, 2); p.colorLong = Int64(UInt32(bitPattern: p.color)) << 32 }
        n("nSetColor(JJJ)V") { vm, a in let p = P(vm, a); p.colorLong = vm.aJ(a, 4); p.color = RealGfx.argb(fromLong: p.colorLong) }
        n("nSetAlpha(JI)V") { vm, a in
            let p = P(vm, a), al = UInt32(vm.aI(a, 2) & 0xff)
            p.color = Int32(bitPattern: (UInt32(bitPattern: p.color) & 0x00ffffff) | al << 24)
            p.colorLong = Int64(UInt32(bitPattern: p.color)) << 32
        }
        n("nSetTypeface(JJ)V") { vm, a in P(vm, a).typefaceId = vm.aJ(a, 2) }
        n("nSetShader(JJ)J") { vm, a in let h = vm.aJ(a, 2); P(vm, a).shader = h; vm.ret(h) }
        n("nSetColorFilter(JJ)J") { vm, a in let h = vm.aJ(a, 2); P(vm, a).colorFilter = h; vm.ret(h) }
        n("nSetMaskFilter(JJ)J") { vm, a in let h = vm.aJ(a, 2); P(vm, a).maskFilter = h; vm.ret(h) }
        n("nSetPathEffect(JJ)J") { vm, a in let h = vm.aJ(a, 2); P(vm, a).pathEffect = h; vm.ret(h) }
        n("nSetXfermode(JI)V") { vm, a in P(vm, a).xfermode = vm.aI(a, 2) }
        n("nSetXfermode(JJ)V") { vm, a in P(vm, a).xfermode = Int32(truncatingIfNeeded: vm.aJ(a, 2)) }
        // nSetShadowLayer(paint, radius, dx, dy, colorSpace, color)
        n("nSetShadowLayer(JFFFJJ)V") { vm, a in
            let p = P(vm, a), r = vm.aF(a, 2)
            p.shadow = r <= 0 ? nil : (r, vm.aF(a, 3), vm.aF(a, 4), RealGfx.argb(fromLong: vm.aJ(a, 7)))
        }
        n("nHasShadowLayer(J)Z") { vm, a in vm.ret(P(vm, a).shadow != nil) }
        n("nSetFontFeatureSettings(JLjava/lang/String;)V") { vm, a in P(vm, a).fontFeatures = (vm.aR(a, 2) as? VMString)?.string ?? "" }
        n("nSetTextLocales(JLjava/lang/String;)I") { vm, a in
            let s = (vm.aR(a, 2) as? VMString)?.string ?? ""
            let id: Int32
            if let i = RealText.localeIds[s] { id = i } else { id = Int32(RealText.locales.count); RealText.locales[id] = s; RealText.localeIds[s] = id }
            P(vm, a).localeId = id
            vm.ret(id)
        }
        n("nSetTextLocalesByMinikinLocaleListId(JI)V") { vm, a in P(vm, a).localeId = vm.aI(a, 2) }
        n("nCreateFontVariationBuilder(I)J") { vm, _ in vm.ret(RealGfx.newHandle(FontVarList())) }
        n("nAddFontVariationToBuilder(JIF)V") { vm, a in
            (RealGfx.handles[vm.aJ(a, 0)] as? FontVarList)?.list.append((UInt32(bitPattern: vm.aI(a, 2)), vm.aF(a, 3)))
        }
        n("nSetFontVariationOverride(JJ)V") { vm, a in P(vm, a).variation = (RealGfx.handles[vm.aJ(a, 2)] as? FontVarList)?.list ?? [] }
        n("nEqualsForTextMeasurement(JJ)Z") { vm, a in
            let x = P(vm, a), y = RealGfx.paint(vm.aJ(a, 2))
            vm.ret(x.textSize == y.textSize && x.textScaleX == y.textScaleX && x.textSkewX == y.textSkewX && x.typefaceId == y.typefaceId &&
                   x.letterSpacing == y.letterSpacing && x.wordSpacing == y.wordSpacing && x.fontFeatures == y.fontFeatures &&
                   x.localeId == y.localeId && x.elegant == y.elegant && x.flags == y.flags && x.startHyphen == y.startHyphen && x.endHyphen == y.endHyphen)
        }

        // フォントの上下
        func base(_ p: SPaint) -> FWFont? { p.typeface().flatMap { RealText.baseFont($0, elegant: p.elegant) } }
        func fm(_ p: SPaint) -> (top: Float, ascent: Float, descent: Float, bottom: Float, leading: Float) {
            guard let f = base(p) else { return (-p.textSize, -p.textSize * 0.93, p.textSize * 0.24, p.textSize * 0.3, 0) }
            return RealText.metrics(f, size: p.textSize)
        }
        n("nAscent(J)F") { vm, a in vm.ret(fm(P(vm, a)).ascent) }
        n("nDescent(J)F") { vm, a in vm.ret(fm(P(vm, a)).descent) }
        n("nGetFontMetrics(JLandroid/graphics/Paint$FontMetrics;Z)F") { vm, a in
            let m = fm(P(vm, a))
            if let o = vm.aR(a, 2) {
                vm.setFieldF(o, "top", m.top); vm.setFieldF(o, "ascent", m.ascent); vm.setFieldF(o, "descent", m.descent)
                vm.setFieldF(o, "bottom", m.bottom); vm.setFieldF(o, "leading", m.leading)
            }
            vm.ret(m.descent - m.ascent + m.leading)
        }
        func setFMI(_ vm: VM, _ o: VMObject, _ m: (top: Float, ascent: Float, descent: Float, bottom: Float, leading: Float)) {
            vm.setFieldI(o, "top", Int32(m.top.rounded(.down))); vm.setFieldI(o, "ascent", Int32(m.ascent.rounded()))
            vm.setFieldI(o, "descent", Int32(m.descent.rounded())); vm.setFieldI(o, "bottom", Int32(m.bottom.rounded(.up)))
            vm.setFieldI(o, "leading", Int32(m.leading.rounded()))
        }
        n("nGetFontMetricsInt(JLandroid/graphics/Paint$FontMetricsInt;Z)I") { vm, a in
            let m = fm(P(vm, a))
            if let o = vm.aR(a, 2) { setFMI(vm, o, m) }
            vm.ret(Int32(m.descent.rounded()) - Int32(m.ascent.rounded()) + Int32(m.leading.rounded()))
        }
        // 文字に使うフォント全部の上下の一番大きいもの
        let fmText: NativeFn = { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let st = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4))
            // 本物（Paint.cpp の getFontMetricsIntForText）: 上下（ascent・descent）は使うフォント全部（minikin の getFontExtent）の一番大きいもの、
            // top・bottom は主のフォントのもの（ただし ascent・descent より内側にはしない）
            var m = fm(p)
            for g in RealText.layout(p, s, st, st + cnt) {
                let x = RealText.metrics(g.font, size: p.textSize)
                m.ascent = min(m.ascent, x.ascent); m.descent = max(m.descent, x.descent)
            }
            m.top = min(m.top, m.ascent); m.bottom = max(m.bottom, m.descent)
            if let o = vm.aR(a, 8) { setFMI(vm, o, m) }
        }
        n("nGetFontMetricsIntForText(JLjava/lang/String;IIIIZLandroid/graphics/Paint$FontMetricsInt;)V", fmText)
        n("nGetFontMetricsIntForText(J[CIIIIZLandroid/graphics/Paint$FontMetricsInt;)V", fmText)
        // 下線・打ち消し線（post 表と OS/2 表。無ければ Skia の決まり）
        func lines(_ p: SPaint) -> (uPos: Float, uThick: Float, sPos: Float, sThick: Float) {
            let size = p.textSize
            guard let f = base(p) else { return (size / 9, size / 18, -size * 0.3, size / 18) }
            let s = f.sfnt, k = size / Float(s.unitsPerEm)
            var u = (size / 9, size / 18)
            if let post = s.table("post") { u = (-Float(s.s16(post + 8)) * k, Float(s.s16(post + 10)) * k) }
            var st = (-size * 0.3, u.1)
            if let os2 = s.table("OS/2") { st = (-Float(s.s16(os2 + 28)) * k, Float(s.s16(os2 + 26)) * k) }
            return (u.0, u.1, st.0, st.1)
        }
        n("nGetUnderlinePosition(J)F") { vm, a in vm.ret(lines(P(vm, a)).uPos) }
        n("nGetUnderlineThickness(J)F") { vm, a in vm.ret(lines(P(vm, a)).uThick) }
        n("nGetStrikeThruPosition(J)F") { vm, a in vm.ret(lines(P(vm, a)).sPos) }
        n("nGetStrikeThruThickness(J)F") { vm, a in vm.ret(lines(P(vm, a)).sThick) }

        // 幅を測る
        // nGetTextAdvances(paint, text, index, count, contextIndex, contextCount, bidiFlags, advances, advancesIndex)
        let adv: NativeFn = { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let st = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4))
            let ad = RealText.advances(p, s, st, st + cnt)
            if let out = vm.aR(a, 8) as? VMArray {
                let oi = Int(vm.aI(a, 9))
                for (i, v) in ad.enumerated() { out.p[oi + i] = Int64(v.bitPattern) }
            }
            vm.ret(ad.reduce(0, +))
        }
        n("nGetTextAdvances(J[CIIIII[FI)F", adv)
        n("nGetTextAdvances(JLjava/lang/String;IIIII[FI)F", adv)
        // nGetRunAdvance(paint, text, start, end, contextStart, contextEnd, isRtl, offset)
        n("nGetRunAdvance(J[CIIIIZI)F") { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let st = Int(vm.aI(a, 3)), en = Int(vm.aI(a, 4)), off = Int(vm.aI(a, 8))
            let ad = RealText.advances(p, s, st, en)
            vm.ret(ad.prefix(max(0, min(ad.count, off - st))).reduce(0, +))
        }
        // nGetRunCharacterAdvance(paint, text, start, end, contextStart, contextEnd, isRtl, offset, advances, advancesIndex, drawBounds[, runInfo])
        let runChar: NativeFn = { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let st = Int(vm.aI(a, 3)), en = Int(vm.aI(a, 4)), off = Int(vm.aI(a, 8))
            let ad = RealText.advances(p, s, st, en)
            if let out = vm.aR(a, 9) as? VMArray {
                let oi = Int(vm.aI(a, 10))
                for (i, v) in ad.enumerated() { out.p[oi + i] = Int64(v.bitPattern) }
            }
            if let r = vm.aR(a, 11) {
                let b = RealText.bounds(p, s, st, en)
                vm.setFieldF(r, "left", b.0); vm.setFieldF(r, "top", b.1); vm.setFieldF(r, "right", b.2); vm.setFieldF(r, "bottom", b.3)
            }
            if let ri = vm.aR(a, 12) { vm.setFieldI(ri, "mClusterCount", Int32(RealText.layout(p, s, st, en).count)) }
            vm.ret(ad.prefix(max(0, min(ad.count, off - st))).reduce(0, +))
        }
        n("nGetRunCharacterAdvance(J[CIIIIZI[FILandroid/graphics/RectF;)F", runChar)
        n("nGetRunCharacterAdvance(J[CIIIIZI[FILandroid/graphics/RectF;Landroid/graphics/Paint$RunInfo;)F", runChar)
        // nGetOffsetForAdvance(paint, text, start, end, contextStart, contextEnd, isRtl, advance)
        n("nGetOffsetForAdvance(J[CIIIIZF)I") { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let st = Int(vm.aI(a, 3)), en = Int(vm.aI(a, 4)), want = vm.aF(a, 8)
            var x: Float = 0, best = st
            for g in RealText.layout(p, s, st, en) {
                if x + g.advance / 2 > want { break }
                x += g.advance; best = g.start + g.count
            }
            vm.ret(Int32(best))
        }
        // nBreakText(paint, text, index, count, maxWidth, bidiFlags, measured)（count が負なら後ろから）
        func breakText(_ p: SPaint, _ s: [UInt16], _ st: Int, _ cnt: Int, _ maxW: Float) -> (Int, Float) {
            let forward = cnt >= 0, n = abs(cnt)
            let start = forward ? st : st - n + 1 < 0 ? 0 : st
            let gl = RealText.layout(p, s, forward ? st : max(0, st), forward ? st + n : min(s.count, st + n))
            var w: Float = 0, used = 0
            let ordered = forward ? gl : gl.reversed()
            for g in ordered {
                if w + g.advance > maxW { break }
                w += g.advance; used += g.count
            }
            _ = start
            return (used, w)
        }
        n("nBreakText(J[CIIFI[F)I") { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let (used, w) = breakText(p, s, Int(vm.aI(a, 3)), Int(vm.aI(a, 4)), vm.aF(a, 5))
            if let m = vm.aR(a, 7) as? VMArray, m.count > 0 { m.p[0] = Int64(w.bitPattern) }
            vm.ret(Int32(used))
        }
        n("nBreakText(JLjava/lang/String;ZFI[F)I") { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let fwd = vm.aI(a, 3) != 0
            let (used, w) = fwd ? breakText(p, s, 0, s.count, vm.aF(a, 4)) : breakText(p, s, 0, s.count, vm.aF(a, 4))
            if !fwd {
                // 後ろから: 終わりの方から入るだけ
                var ww: Float = 0, u = 0
                for g in RealText.layout(p, s, 0, s.count).reversed() { if ww + g.advance > vm.aF(a, 4) { break }; ww += g.advance; u += g.count }
                if let m = vm.aR(a, 6) as? VMArray, m.count > 0 { m.p[0] = Int64(ww.bitPattern) }
                vm.ret(Int32(u)); return
            }
            if let m = vm.aR(a, 6) as? VMArray, m.count > 0 { m.p[0] = Int64(w.bitPattern) }
            vm.ret(Int32(used))
        }
        // 囲み
        let bnd: NativeFn = { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 2))
            let st = Int(vm.aI(a, 3))
            let en = vm.aR(a, 2) is VMString ? Int(vm.aI(a, 4)) : st + Int(vm.aI(a, 4))
            let b = RealText.bounds(p, s, st, en)
            if let r = vm.aR(a, 6) {
                vm.setFieldI(r, "left", Int32(b.0.rounded(.down))); vm.setFieldI(r, "top", Int32(b.1.rounded(.down)))
                vm.setFieldI(r, "right", Int32(b.2.rounded(.up))); vm.setFieldI(r, "bottom", Int32(b.3.rounded(.up)))
            }
        }
        // nGetStringBounds(paint, String, start, end, bidi, Rect)・nGetCharArrayBounds(paint, char[], index, count, bidi, Rect)
        n("nGetStringBounds(JLjava/lang/String;IIILandroid/graphics/Rect;)V", bnd)
        n("nGetCharArrayBounds(J[CIIILandroid/graphics/Rect;)V", bnd)
        // カーソルの動き（書記素の切れ目）: nGetTextRunCursor(paint, text, contextStart, contextLength/End, dir, offset, opt)
        // step56d: これは static ではない native（Paint のオブジェクトが 0 番目）。paint は 1〜2 番目、text は 3 番目から
        //（前は static のつもりで 1 つずれて読み、text がいつも null になって NullPointerException を出していた）
        let cursor: NativeFn = { vm, a in
            let s = try vm.utf16(vm.aR(a, 3))
            let cs = Int(vm.aI(a, 4))
            let ce = vm.aR(a, 3) is VMString ? Int(vm.aI(a, 5)) : cs + Int(vm.aI(a, 5))
            let off = Int(vm.aI(a, 7)), opt = vm.aI(a, 8)
            // Java の側で範囲は確かめてあるが、外れていたら Swift が止まらないように IndexOutOfBounds を返す
            guard cs >= 0, cs <= ce, ce <= s.count, off >= cs, off <= ce else { throw try vm.makeThrow("Ljava/lang/IndexOutOfBoundsException;") }
            func bnd(_ i: Int) -> Bool { RealText.isGraphemeBoundary(s, i, cs, ce) }
            var r = off
            switch opt {
            case 0: r = off + 1; while r < ce && !bnd(r) { r += 1 }; if r > ce { r = -1 }       // AFTER
            case 1: while r < ce && !bnd(r) { r += 1 }                                          // AT_OR_AFTER
            case 2: r = off - 1; while r > cs && !bnd(r) { r -= 1 }; if r < cs { r = -1 }      // BEFORE
            case 3: while r > cs && !bnd(r) { r -= 1 }                                          // AT_OR_BEFORE
            default: r = bnd(off) ? off : -1                                                    // AT
            }
            vm.ret(Int32(r))
        }
        n("nGetTextRunCursor(J[CIIIII)I", cursor)
        n("nGetTextRunCursor(JLjava/lang/String;IIIII)I", cursor)
        n("nHasGlyph(JILjava/lang/String;)Z") { vm, a in
            let p = P(vm, a), s = try vm.utf16(vm.aR(a, 3))
            guard let tf = p.typeface() else { vm.ret(false); return }
            var i = 0, ok = !s.isEmpty
            while i < s.count {
                let (cp, n) = RealText.codePoint(s, i, s.count)
                if !RealText.isExtender(cp) && RealText.pick(tf, cp, lang: "", elegant: p.elegant) == nil { ok = false; break }
                i += n
            }
            vm.ret(ok)
        }
        // 文字の形を道にする・線の太さを道にする（Path ができてから）
        n("nGetTextPath(JI[CIIFFJ)V") { _, _ in }
        n("nGetTextPath(JILjava/lang/String;IIFFJ)V") { _, _ in }
        n("nGetFillPath(JJJ)Z") { vm, _ in vm.ret(true) }
    }
}

/// フォントの軸（wght など）の上書き
final class FontVarList { var list: [(UInt32, Float)] = [] }
