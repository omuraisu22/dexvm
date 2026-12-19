// RealText.swift — 文字の並べ方（本物では minikin + HarfBuzz）。
// 1 文字ごとに、Typeface の家族（フォールバックの並び）から字を持つフォントを選び、hmtx の幅で並べる。
// 字の組み合わせ（合字・カーニング）はまだしない。結合文字・異体字セレクタ・ZWJ は前の字の仲間にする。

/// 並べた字 1 つ（クラスタ）
struct TGlyph {
    var start: Int      // 文字列の中の位置（UTF-16）
    var count: Int      // UTF-16 の数
    var font: FWFont
    var glyph: Int
    var advance: Float
}

enum RealText {
    nonisolated(unsafe) static var advCache: [ObjectIdentifier: [Int: Int]] = [:]
    nonisolated(unsafe) static var locales: [Int32: String] = [0: "ja-JP"]
    nonisolated(unsafe) static var localeIds: [String: Int32] = ["ja-JP": 0]

    static func advanceUnits(_ f: FWFont, _ g: Int) -> Int {
        let k = ObjectIdentifier(f)
        if let v = advCache[k]?[g] { return v }
        let v = f.sfnt.advance(glyph: g)
        advCache[k, default: [:]][g] = v
        return v
    }
    static func isExtender(_ cp: UInt32) -> Bool {
        switch cp {
        case 0x0300...0x036F, 0x0483...0x0489, 0x0591...0x05BD, 0x0610...0x061A, 0x064B...0x065F, 0x0E31, 0x0E34...0x0E3A, 0x0E47...0x0E4E,
             0x1AB0...0x1AFF, 0x1DC0...0x1DFF, 0x200C, 0x200D, 0x20D0...0x20FF, 0x302A...0x302F, 0x3099, 0x309A,
             0xFE00...0xFE0F, 0xFE20...0xFE2F, 0x1F3FB...0x1F3FF, 0xE0020...0xE007F, 0xE0100...0xE01EF:
            return true
        default: return false
        }
    }
    static func codePoint(_ s: [UInt16], _ i: Int, _ end: Int) -> (UInt32, Int) {
        let c = s[i]
        if c >= 0xD800 && c < 0xDC00 && i + 1 < end {
            let d = s[i + 1]
            if d >= 0xDC00 && d < 0xE000 { return (0x10000 + ((UInt32(c) - 0xD800) << 10) + (UInt32(d) - 0xDC00), 2) }
        }
        return (UInt32(c), 1)
    }

    /// その文字を持つフォント（言葉の合うものを優先）
    static func pick(_ tf: FWTypeface, _ cp: UInt32, lang: String, elegant: Bool) -> (FWFont, Int)? {
        var first: (FWFont, Int)? = nil
        let wantVariant: Int32 = elegant ? 2 : 1
        for fam in tf.families {
            if fam.variant != 0 && fam.variant != wantVariant { continue }
            guard let f = fam.closest(weight: tf.weight, italic: tf.italic) else { continue }
            let g = f.sfnt.glyph(cp)
            if g == 0 { continue }
            if fam.langs.isEmpty || lang.isEmpty { return (f, g) }
            if fam.langs.split(separator: ",").contains(where: { langMatch(String($0), lang) }) { return (f, g) }
            if first == nil { first = (f, g) }
        }
        return first
    }
    /// "ja-Jpan" と "ja-JP" のような言葉の比べ方（言葉の部分が同じなら合う）
    static func langMatch(_ a: String, _ b: String) -> Bool {
        let la = a.split(separator: "-").first.map(String.init) ?? a, lb = b.split(separator: "-").first.map(String.init) ?? b
        if la == lb { return true }
        // 漢字の家族は書き方（Jpan・Hans・Hant・Kore）で
        let scripts = ["ja": "Jpan", "zh": "Hans", "ko": "Kore"]
        if let s = scripts[lb], a.contains(s) { return true }
        return false
    }

    static func baseFont(_ tf: FWTypeface, elegant: Bool) -> FWFont? {
        let want: Int32 = elegant ? 2 : 1
        for fam in tf.families where fam.variant == 0 || fam.variant == want {
            if let f = fam.closest(weight: tf.weight, italic: tf.italic) { return f }
        }
        return tf.families.first?.closest(weight: tf.weight, italic: tf.italic)
    }

    /// 文字を並べる（start..<end。文脈の範囲は今は使わない）
    static func layout(_ p: SPaint, _ s: [UInt16], _ start: Int, _ end: Int) -> [TGlyph] {
        guard let tf = p.typeface() else { return [] }
        let lang = locales[p.localeId] ?? "ja-JP"
        let scale = p.textSize * p.textScaleX
        let letter = p.letterSpacing * p.textSize * p.textScaleX
        var out: [TGlyph] = []
        var i = start
        while i < end {
            let (cp, n) = codePoint(s, i, end)
            if isExtender(cp), var last = out.last {
                // 前の字の仲間（幅は 0 か、同じフォントの幅）
                let g = last.font.sfnt.glyph(cp)
                if g != 0 { last.advance += Float(advanceUnits(last.font, g)) * scale / Float(last.font.sfnt.unitsPerEm) }
                last.count += n
                out[out.count - 1] = last
                i += n; continue
            }
            var fg = pick(tf, cp, lang: lang, elegant: p.elegant)
            if fg == nil, let f = baseFont(tf, elegant: p.elegant) { fg = (f, 0) }
            guard let (f, g) = fg else { i += n; continue }
            var adv: Float
            if cp == 0x0A || cp == 0x0D { adv = 0 } else {
                adv = Float(advanceUnits(f, g)) * scale / Float(f.sfnt.unitsPerEm) + letter
                if cp == 0x20 { adv += p.wordSpacing }
            }
            out.append(TGlyph(start: i, count: n, font: f, glyph: g, advance: adv))
            i += n
        }
        return out
    }

    /// 1 文字ずつの幅（クラスタの幅は最初の文字に、残りは 0）
    static func advances(_ p: SPaint, _ s: [UInt16], _ start: Int, _ end: Int) -> [Float] {
        var a = [Float](repeating: 0, count: max(0, end - start))
        for g in layout(p, s, start, end) { a[g.start - start] = g.advance }
        return a
    }

    /// フォントの上下（Skia の SkFontMetrics と同じ考え。上は負の数）
    static func metrics(_ f: FWFont, size: Float) -> (top: Float, ascent: Float, descent: Float, bottom: Float, leading: Float) {
        let s = f.sfnt, k = size / Float(s.unitsPerEm)
        let v = s.vmetrics, b = s.bbox
        return (-Float(b.yMax) * k, -Float(v.ascent) * k, Float(v.descent) * k, -Float(b.yMin) * k, Float(v.gap) * k)
    }

    /// 字の形の囲み（glyf があればそれ。無ければ幅と上下）。単位は px、y は下が正
    static func glyphBounds(_ f: FWFont, _ g: Int, size: Float) -> (Float, Float, Float, Float)? {
        let s = f.sfnt, k = size / Float(s.unitsPerEm)
        guard let loca = s.table("loca"), let glyf = s.table("glyf"), let head = s.table("head") else {
            let m = metrics(f, size: size)
            return (0, m.ascent, Float(advanceUnits(f, g)) * k, m.descent)
        }
        let long = s.s16(head + 50) != 0
        let o0 = long ? Int(s.u32(loca + g * 4)) : Int(s.u16(loca + g * 2)) * 2
        let o1 = long ? Int(s.u32(loca + g * 4 + 4)) : Int(s.u16(loca + g * 2 + 2)) * 2
        if o1 <= o0 { return nil }   // 空の字（空白など）
        let p = glyf + o0
        return (Float(s.s16(p + 2)) * k, -Float(s.s16(p + 8)) * k, Float(s.s16(p + 6)) * k, -Float(s.s16(p + 4)) * k)
    }

    /// 文字の囲み（Paint.getTextBounds）
    static func bounds(_ p: SPaint, _ s: [UInt16], _ start: Int, _ end: Int) -> (Float, Float, Float, Float) {
        var x: Float = 0
        var r: (Float, Float, Float, Float)? = nil
        for g in layout(p, s, start, end) {
            if let b = glyphBounds(g.font, g.glyph, size: p.textSize) {
                let gb = (x + b.0 * p.textScaleX, b.1, x + b.2 * p.textScaleX, b.3)
                r = r.map { (min($0.0, gb.0), min($0.1, gb.1), max($0.2, gb.2), max($0.3, gb.3)) } ?? gb
            }
            x += g.advance
        }
        return r ?? (0, 0, 0, 0)
    }

    /// 書記素（目で見る 1 文字）の切れ目か
    static func isGraphemeBoundary(_ s: [UInt16], _ i: Int, _ start: Int, _ end: Int) -> Bool {
        if i <= start || i >= end { return true }
        let c = s[i]
        if c >= 0xDC00 && c < 0xE000, s[i - 1] >= 0xD800, s[i - 1] < 0xDC00 { return false }
        let (cp, _) = codePoint(s, i, end)
        if isExtender(cp) { return false }
        if s[i - 1] == 0x200D { return false }   // ZWJ の次
        if s[i - 1] == 0x0D && c == 0x0A { return false }
        return true
    }
}

/// hwui の Paint（SkPaint + SkFont + minikin の設定）
final class SPaint {
    var color: Int32 = Int32(bitPattern: 0xff000000)
    var colorLong: Int64 = Int64(bitPattern: 0xff00000000000000)
    var flags: Int32 = 0
    var style: Int32 = 0           // FILL・STROKE・FILL_AND_STROKE
    var strokeWidth: Float = 0, strokeMiter: Float = 4
    var cap: Int32 = 0, join: Int32 = 0
    var textSize: Float = 12, textScaleX: Float = 1, textSkewX: Float = 0
    var align: Int32 = 0
    var typefaceId: Int64 = 0
    var letterSpacing: Float = 0, wordSpacing: Float = 0
    var fontFeatures: String = ""
    var shader: Int64 = 0, colorFilter: Int64 = 0, maskFilter: Int64 = 0, pathEffect: Int64 = 0
    var xfermode: Int32 = 3        // SRC_OVER
    var shadow: (radius: Float, dx: Float, dy: Float, color: Int32)? = nil
    var hinting: Int32 = 0
    var startHyphen: Int32 = 0, endHyphen: Int32 = 0
    var elegant = false
    var localeId: Int32 = 0
    var variation: [(UInt32, Float)] = []
    init() {}
    func copy() -> SPaint {
        let p = SPaint()
        p.color = color; p.colorLong = colorLong; p.flags = flags; p.style = style; p.strokeWidth = strokeWidth; p.strokeMiter = strokeMiter
        p.cap = cap; p.join = join; p.textSize = textSize; p.textScaleX = textScaleX; p.textSkewX = textSkewX; p.align = align
        p.typefaceId = typefaceId; p.letterSpacing = letterSpacing; p.wordSpacing = wordSpacing; p.fontFeatures = fontFeatures
        p.shader = shader; p.colorFilter = colorFilter; p.maskFilter = maskFilter; p.pathEffect = pathEffect; p.xfermode = xfermode
        p.shadow = shadow; p.hinting = hinting; p.startHyphen = startHyphen; p.endHyphen = endHyphen; p.elegant = elegant
        p.localeId = localeId; p.variation = variation
        return p
    }
    func typeface() -> FWTypeface? { FWFonts.typefaces[typefaceId] ?? FWFonts.typefaces[FWFonts.defaultTypeface] }
    var antiAlias: Bool { flags & 1 != 0 }
}
