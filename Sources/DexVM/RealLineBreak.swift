// RealLineBreak.swift — MeasuredText・LineBreaker・GraphemeBreak・AndroidCharacter の native（本物では minikin と ICU）
// 文字の幅は RealText（フォントの hmtx）で測る。行の分け方は「入るだけ詰める」（minikin の greedy）で、
// 分けてよい所は UAX #14 をやさしくしたもの（空白の後・漢字かなの間・ハイフンの後。行頭・行末の禁則は少し）。

final class SMeasuredBuilder {
    struct Run { var paint: SPaint?; var start: Int; var end: Int; var rtl: Bool; var width: Float }
    var runs: [Run] = []
}
final class SMeasured {
    var chars: [UInt16] = []
    var widths: [Float] = []
    var ascent: [Float] = []     // 1 文字ずつの上（負）
    var descent: [Float] = []    // 1 文字ずつの下
    var runs: [SMeasuredBuilder.Run] = []
}
final class SLineBreaker {
    var strategy: Int32 = 0, hyphenation: Int32 = 0, justified = false
    var indents: [Int32] = []
    var useBounds = false
}
final class SLineResult {
    var breaks: [Int32] = [], widths: [Float] = [], ascents: [Float] = [], descents: [Float] = [], flags: [Int32] = []
}

enum LineBreakRules {
    static func isCJK(_ c: UInt32) -> Bool {
        (0x2E80...0x9FFF).contains(c) || (0xAC00...0xD7AF).contains(c) || (0xF900...0xFAFF).contains(c) ||
        (0xFF00...0xFFEF).contains(c) || (0x20000...0x3FFFF).contains(c) || (0x3000...0x303F).contains(c)
    }
    /// 行の頭に来てはいけない（閉じ括弧・句読点・小さいかな・長音など）
    static let noStart: Set<UInt32> = Set(Array("、。，．・：；？！ー…‥」』）］｝〕〉》】〙〗〟’”ゝゞヽヾ々ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ)]},.:;!?%".unicodeScalars).map { $0.value })
    /// 行の終わりに来てはいけない（開き括弧）
    static let noEnd: Set<UInt32> = Set(Array("「『（［｛〔〈《【〘〖〝‘“([{".unicodeScalars).map { $0.value })
    static func isSpace(_ c: UInt16) -> Bool { c == 0x20 || c == 0x3000 || c == 0x09 || c == 0xA0 && false }

    /// i の前で分けてよいか（0 < i < count）
    static func canBreak(before i: Int, _ s: [UInt16]) -> Bool {
        let (prev, _) = cp(s, i - 1, back: true), (cur, _) = cp(s, i, back: false)
        if s[i - 1] >= 0xD800 && s[i - 1] < 0xDC00 { return false }      // サロゲートの間
        if s[i] >= 0xDC00 && s[i] < 0xE000 { return false }
        if RealText.isExtender(cur) || cur == 0x200D || prev == 0x200D { return false }
        if isSpace(s[i]) { return false }                                // 空白の前では分けない（空白は行末にぶら下げる）
        if isSpace(s[i - 1]) { return true }                             // 空白の後
        if noStart.contains(cur) || noEnd.contains(prev) { return false }
        if prev == 0x2D || prev == 0x2010 || prev == 0x2013 { return cur > 0x40 }   // ハイフンの後（文字が続く時）
        if prev == 0x200B { return true }
        if isCJK(prev) || isCJK(cur) { return true }
        return false
    }
    static func cp(_ s: [UInt16], _ i: Int, back: Bool) -> (UInt32, Int) {
        let c = s[i]
        if back, c >= 0xDC00, c < 0xE000, i > 0, s[i - 1] >= 0xD800, s[i - 1] < 0xDC00 {
            return ((UInt32(s[i - 1]) - 0xD800) << 10 + (UInt32(c) - 0xDC00) + 0x10000, 2)
        }
        return RealText.codePoint(s, i, s.count)
    }
}

extension VM {
    func installRealLineBreak() {
        let G = "Landroid/graphics/text/"
        func n(_ cls: String, _ sig: String, _ f: @escaping NativeFn) { natives[G + cls + ";", default: [:]][sig] = f }
        func mt(_ vm: VM, _ a: Int, _ i: Int = 0) -> SMeasured? { RealGfx.handles[vm.aJ(a, i)] as? SMeasured }

        // MARK: MeasuredText.Builder
        n("MeasuredText$Builder", "nInitBuilder()J") { vm, _ in vm.ret(RealGfx.newHandle(SMeasuredBuilder())) }
        n("MeasuredText$Builder", "nFreeBuilder(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        // nAddStyleRun(builder, paint, lineBreakStyle, lineBreakWordStyle, hyphenation, start, end, isRtl)
        n("MeasuredText$Builder", "nAddStyleRun(JJIIZIIZ)V") { vm, a in
            guard let b = RealGfx.handles[vm.aJ(a, 0)] as? SMeasuredBuilder else { return }
            b.runs.append(.init(paint: RealGfx.paint(vm.aJ(a, 2)).copy(), start: Int(vm.aI(a, 7)), end: Int(vm.aI(a, 8)), rtl: vm.aI(a, 9) != 0, width: 0))
        }
        // nAddReplacementRun(builder, paint, start, end, width): 置き換え（ReplacementSpan）は幅だけ
        n("MeasuredText$Builder", "nAddReplacementRun(JJIIF)V") { vm, a in
            guard let b = RealGfx.handles[vm.aJ(a, 0)] as? SMeasuredBuilder else { return }
            b.runs.append(.init(paint: RealGfx.paint(vm.aJ(a, 2)).copy(), start: Int(vm.aI(a, 4)), end: Int(vm.aI(a, 5)), rtl: false, width: vm.aF(a, 6)))
        }
        // nBuildMeasuredText(builder, hint, text, computeHyphenation, computeLayout, computeBounds, fastHyphenation)
        n("MeasuredText$Builder", "nBuildMeasuredText(JJ[CZZZZ)J") { vm, a in
            guard let b = RealGfx.handles[vm.aJ(a, 0)] as? SMeasuredBuilder else { vm.ret(Int64(0)); return }
            let s = try vm.utf16(vm.aR(a, 4))
            let m = SMeasured()
            m.chars = s; m.runs = b.runs
            m.widths = [Float](repeating: 0, count: s.count)
            m.ascent = [Float](repeating: 0, count: s.count); m.descent = [Float](repeating: 0, count: s.count)
            for r in b.runs {
                guard r.start < r.end, r.end <= s.count, let p = r.paint else { continue }
                let base = p.typeface().flatMap { RealText.baseFont($0, elegant: p.elegant) }.map { RealText.metrics($0, size: p.textSize) }
                if r.width > 0 || (r.paint != nil && b.runs.contains { $0.start == r.start && $0.width > 0 } && r.width > 0) {
                    m.widths[r.start] = r.width
                    for i in r.start..<r.end { m.ascent[i] = base?.ascent ?? 0; m.descent[i] = base?.descent ?? 0 }
                    continue
                }
                for g in RealText.layout(p, s, r.start, r.end) {
                    m.widths[g.start] = g.advance
                    let x = RealText.metrics(g.font, size: p.textSize)
                    for i in g.start..<min(r.end, g.start + g.count) {
                        m.ascent[i] = min(x.ascent, base?.ascent ?? x.ascent); m.descent[i] = max(x.descent, base?.descent ?? x.descent)
                    }
                }
            }
            vm.ret(RealGfx.newHandle(m))
        }

        // MARK: MeasuredText
        n("MeasuredText", "nGetReleaseFunc()J") { vm, _ in vm.ret(Int64(0)) }
        n("MeasuredText", "nGetMemoryUsage(J)I") { vm, a in vm.ret(Int32((mt(vm, a)?.chars.count ?? 0) * 12)) }
        n("MeasuredText", "nGetWidth(JII)F") { vm, a in
            guard let m = mt(vm, a) else { vm.ret(Float(0)); return }
            let s = max(0, Int(vm.aI(a, 2))), e = min(m.widths.count, Int(vm.aI(a, 3)))
            vm.ret(s < e ? m.widths[s..<e].reduce(0, +) : Float(0))
        }
        n("MeasuredText", "nGetCharWidthAt(JI)F") { vm, a in
            guard let m = mt(vm, a) else { vm.ret(Float(0)); return }
            let i = Int(vm.aI(a, 2)); vm.ret(i >= 0 && i < m.widths.count ? m.widths[i] : Float(0))
        }
        n("MeasuredText", "nGetExtent(J[CII)J") { vm, a in
            guard let m = mt(vm, a) else { vm.ret(Int64(0)); return }
            let s = max(0, Int(vm.aI(a, 3))), e = min(m.chars.count, Int(vm.aI(a, 4)))
            var asc: Float = 0, desc: Float = 0
            for i in s..<max(s, e) { asc = min(asc, m.ascent[i]); desc = max(desc, m.descent[i]) }
            vm.ret(Int64(Int32(asc.rounded())) << 32 | Int64(UInt32(bitPattern: Int32(desc.rounded()))))
        }
        n("MeasuredText", "nGetBounds(J[CIILandroid/graphics/Rect;)V") { vm, a in
            guard let m = mt(vm, a), let r = vm.aR(a, 5) else { return }
            let s = Int(vm.aI(a, 3)), e = Int(vm.aI(a, 4))
            var x: Float = 0
            var box: (Float, Float, Float, Float)? = nil
            for run in m.runs where run.start < e && run.end > s {
                guard let p = run.paint else { continue }
                let rs = max(s, run.start), re = min(e, run.end)
                let b = RealText.bounds(p, m.chars, rs, re)
                let bb = (x + b.0, b.1, x + b.2, b.3)
                box = box.map { (min($0.0, bb.0), min($0.1, bb.1), max($0.2, bb.2), max($0.3, bb.3)) } ?? bb
                x += m.widths[rs..<re].reduce(0, +)
            }
            let f = box ?? (0, 0, 0, 0)
            vm.setFieldI(r, "left", Int32(f.0.rounded(.down))); vm.setFieldI(r, "top", Int32(f.1.rounded(.down)))
            vm.setFieldI(r, "right", Int32(f.2.rounded(.up))); vm.setFieldI(r, "bottom", Int32(f.3.rounded(.up)))
        }

        // MARK: LineBreaker
        n("LineBreaker", "nGetReleaseFunc()J") { vm, _ in vm.ret(Int64(0)) }
        n("LineBreaker", "nGetReleaseResultFunc()J") { vm, _ in vm.ret(Int64(0)) }
        n("LineBreaker", "nInit(IIZ[IZ)J") { vm, a in
            let lb = SLineBreaker()
            lb.strategy = vm.aI(a, 0); lb.hyphenation = vm.aI(a, 1); lb.justified = vm.aI(a, 2) != 0
            if let arr = vm.aR(a, 3) as? VMArray { lb.indents = (0..<arr.count).map { Int32(truncatingIfNeeded: arr.p[$0]) } }
            lb.useBounds = vm.aI(a, 4) != 0
            vm.ret(RealGfx.newHandle(lb))
        }
        // nComputeLineBreaks(ptr, text, measured, length, firstWidth, firstWidthLineCount, restWidth, tabStops, defaultTabStop, indentsOffset)
        n("LineBreaker", "nComputeLineBreaks(J[CJIFIF[FFI)J") { vm, a in
            let lb = RealGfx.handles[vm.aJ(a, 0)] as? SLineBreaker ?? SLineBreaker()
            guard let m = mt(vm, a, 3) else { vm.ret(RealGfx.newHandle(SLineResult())); return }
            let len = min(Int(vm.aI(a, 5)), m.chars.count)
            let firstW = vm.aF(a, 6), firstN = Int(vm.aI(a, 7)), restW = vm.aF(a, 8)
            let tabs = (vm.aR(a, 9) as? VMArray).map { arr in (0..<arr.count).map { Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[$0])) } } ?? []
            let defTab = vm.aF(a, 10), indOff = Int(vm.aI(a, 11))
            let s = m.chars
            let res = SLineResult()
            func lineWidth(_ line: Int) -> Float {
                var w = line < firstN ? firstW : restW
                let k = line + indOff
                if !lb.indents.isEmpty { w -= Float(lb.indents[min(k, lb.indents.count - 1)]) }
                return w
            }
            func nextTab(_ x: Float) -> Float {
                for t in tabs where t > x { return t }
                let d = defTab > 0 ? defTab : 20
                return (Float(Int(x / d)) + 1) * d
            }
            var start = 0
            while start < len {
                let maxW = lineWidth(res.breaks.count)
                var x: Float = 0
                var lastBreak = -1          // ここで分けてよい（その前まで）
                var lastBreakW: Float = 0   // そこまでの幅（行末の空白は数えない）
                var i = start
                var end = len
                var hasTab = false
                var wTrim: Float = 0        // 行末の空白を除いた幅
                while i < len {
                    if s[i] == 0x0A { end = i + 1; break }
                    if i > start && LineBreakRules.canBreak(before: i, s) { lastBreak = i; lastBreakW = wTrim }
                    var w = m.widths[i]
                    if s[i] == 0x09 { hasTab = true; w = nextTab(x) - x }
                    let isSp = LineBreakRules.isSpace(s[i])
                    if !isSp && x + w > maxW && i > start {
                        // はみ出した: 最後に分けてよかった所で、無ければ文字の切れ目で
                        if lastBreak > start { end = lastBreak; wTrim = lastBreakW }
                        else {
                            var j = i
                            while j > start + 1 && !RealText.isGraphemeBoundary(s, j, start, len) { j -= 1 }
                            end = j; wTrim = m.widths[start..<j].reduce(0, +)
                        }
                        break
                    }
                    x += w
                    if !isSp { wTrim = x }
                    i += 1
                }
                if i >= len && end == len { end = len }
                var asc: Float = 0, desc: Float = 0
                for k in start..<end { asc = min(asc, m.ascent[k]); desc = max(desc, m.descent[k]) }
                if start == end { end = start + 1 }
                res.breaks.append(Int32(end)); res.widths.append(wTrim); res.ascents.append(asc); res.descents.append(desc)
                res.flags.append(hasTab ? 0x2000_0000 : 0)
                start = end
            }
            vm.ret(RealGfx.newHandle(res))
        }
        func R(_ vm: VM, _ a: Int) -> SLineResult { RealGfx.handles[vm.aJ(a, 0)] as? SLineResult ?? SLineResult() }
        n("LineBreaker", "nGetLineCount(J)I") { vm, a in vm.ret(Int32(R(vm, a).breaks.count)) }
        n("LineBreaker", "nGetLineBreakOffset(JI)I") { vm, a in vm.ret(R(vm, a).breaks[Int(vm.aI(a, 2))]) }
        n("LineBreaker", "nGetLineWidth(JI)F") { vm, a in vm.ret(R(vm, a).widths[Int(vm.aI(a, 2))]) }
        n("LineBreaker", "nGetLineAscent(JI)F") { vm, a in vm.ret(R(vm, a).ascents[Int(vm.aI(a, 2))]) }
        n("LineBreaker", "nGetLineDescent(JI)F") { vm, a in vm.ret(R(vm, a).descents[Int(vm.aI(a, 2))]) }
        n("LineBreaker", "nGetLineFlag(JI)I") { vm, a in vm.ret(R(vm, a).flags[Int(vm.aI(a, 2))]) }

        // GraphemeBreak.nIsGraphemeBreak(advances, text, start, count, isBreak)
        n("GraphemeBreak", "nIsGraphemeBreak([F[CII[Z)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 1))
            guard let out = vm.aR(a, 4) as? VMArray else { return }
            let st = Int(vm.aI(a, 2)), cnt = Int(vm.aI(a, 3))
            for i in 0..<cnt { out.p[i] = RealText.isGraphemeBoundary(s, st + i, st, st + cnt) ? 1 : 0 }
        }
        natives["Landroid/text/Hyphenator;", default: [:]]["nInit()V"] = { _, _ in }

        // AndroidCharacter
        let AC = "Landroid/text/AndroidCharacter;"
        func ac(_ sig: String, _ f: @escaping NativeFn) { natives[AC, default: [:]][sig] = f }
        func dir(_ vm: VM, _ c: Int32) throws -> Int64 {
            _ = try vm.invoke(try vm.findClass("Ljava/lang/Character;").findMethod("getDirectionality(I)B")!, args: [.int(Int64(c))])
            return vm.retP
        }
        ac("getDirectionalities([C[BI)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 0)); guard let out = vm.aR(a, 1) as? VMArray else { return }
            var i = 0
            let n = Int(vm.aI(a, 2))
            while i < n {
                let (cp, k) = RealText.codePoint(s, i, n)
                let d = try dir(vm, Int32(cp))
                for j in 0..<k where i + j < out.count { out.p[i + j] = d }
                i += k
            }
        }
        // 東アジアの幅: 0 中立・1 A（曖昧）・2 H（半角）・3 F（全角）・4 Na（狭い）・5 W（広い）
        func eaw(_ c: UInt32) -> Int32 {
            if (0xFF61...0xFFDC).contains(c) || (0xFFE8...0xFFEE).contains(c) { return 2 }
            if (0xFF01...0xFF60).contains(c) || (0xFFE0...0xFFE6).contains(c) || c == 0x3000 { return 3 }
            if (0x20...0x7E).contains(c) || (0xA2...0xA3).contains(c) || c == 0xA5 || c == 0xA6 || c == 0xAC || c == 0xAF { return 4 }
            if (0x1100...0x115F).contains(c) || (0x2E80...0x303E).contains(c) || (0x3041...0x33FF).contains(c) || (0x3400...0x4DBF).contains(c) ||
               (0x4E00...0x9FFF).contains(c) || (0xA000...0xA4CF).contains(c) || (0xAC00...0xD7A3).contains(c) || (0xF900...0xFAFF).contains(c) ||
               (0xFE30...0xFE4F).contains(c) || (0x1F300...0x1F64F).contains(c) || (0x20000...0x3FFFD).contains(c) { return 5 }
            if (0xA1...0xFF).contains(c) || (0x2010...0x266F).contains(c) || (0x391...0x451).contains(c) { return 1 }
            return 0
        }
        ac("getEastAsianWidth(C)I") { vm, a in vm.ret(eaw(UInt32(vm.aI(a, 0) & 0xffff))) }
        ac("getEastAsianWidths([CII[B)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 0)); guard let out = vm.aR(a, 3) as? VMArray else { return }
            let st = Int(vm.aI(a, 1)), cnt = Int(vm.aI(a, 2))
            for i in 0..<cnt { out.p[i] = Int64(eaw(UInt32(s[st + i]))) }
        }
        let pairs: [UInt16: UInt16] = { var d: [UInt16: UInt16] = [:]; for (x, y) in [("(", ")"), ("[", "]"), ("{", "}"), ("<", ">"), ("«", "»"), ("‹", "›"), ("「", "」"), ("『", "』"), ("（", "）"), ("［", "］"), ("｛", "｝"), ("〈", "〉"), ("《", "》"), ("【", "】"), ("〔", "〕")] { let a = x.utf16.first!, b = y.utf16.first!; d[a] = b; d[b] = a }; return d }()
        ac("getMirror(C)C") { vm, a in let c = UInt16(vm.aI(a, 0) & 0xffff); vm.ret(Int32(pairs[c] ?? c)) }
        ac("mirror([CII)Z") { vm, a in
            guard let arr = vm.aR(a, 0) as? VMArray else { vm.ret(false); return }
            let st = Int(vm.aI(a, 1)), cnt = Int(vm.aI(a, 2))
            var changed = false
            for i in st..<(st + cnt) { if let m = pairs[UInt16(truncatingIfNeeded: arr.p[i])] { arr.p[i] = Int64(m); changed = true } }
            vm.ret(changed)
        }
    }
}
