// RealFonts.swift — 本物の framework のフォントの native（本物では libminikin・libhwui の Font/FontFamily/Typeface）
// Font = フォントのファイル（の番地）＋太さ・斜体・軸、FontFamily = Font の組、Typeface = FontFamily の並び（足りない字は後ろへ）＋選ぶ太さ。
// 字の幅・高さは SFNT の表（head・hhea・OS/2・cmap・hmtx）を Swift で読む（FWSfnt）

final class FWFont {
    var addr: Int64          // フォントのファイルの中身の番地（NativeMem）
    var size: Int
    var path: String
    var locales: String
    var weight: Int
    var italic: Bool
    var index: Int
    var axes: [(UInt32, Float)]
    let sourceId: Int32
    lazy var sfnt: FWSfnt = FWSfnt(addr: addr, size: size, index: index)
    init(addr: Int64, size: Int, path: String, locales: String, weight: Int, italic: Bool, index: Int, axes: [(UInt32, Float)], sourceId: Int32) {
        self.addr = addr; self.size = size; self.path = path; self.locales = locales; self.weight = weight; self.italic = italic
        self.index = index; self.axes = axes; self.sourceId = sourceId
    }
}

final class FWFamily {
    var fonts: [FWFont]
    var langs: String
    var variant: Int32
    var customFallback: Bool
    var defaultFallback: Bool
    var varType: Int32
    init(fonts: [FWFont], langs: String, variant: Int32, customFallback: Bool, defaultFallback: Bool, varType: Int32) {
        self.fonts = fonts; self.langs = langs; self.variant = variant; self.customFallback = customFallback
        self.defaultFallback = defaultFallback; self.varType = varType
    }
    /// 頼まれた太さ・斜体にいちばん近い Font（minikin の FontStyle の近さ）
    func closest(weight: Int, italic: Bool) -> FWFont? {
        fonts.min(by: { a, b in
            func score(_ f: FWFont) -> Int { abs(f.weight - weight) / 100 + (f.italic == italic ? 0 : 2) }
            return score(a) < score(b)
        })
    }
}

final class FWTypeface {
    var families: [FWFamily]
    var weight: Int          // 字を選ぶ時の太さ（minikin の fStyle）
    var italic: Bool
    var baseWeight: Int
    var apiStyle: Int32      // Typeface.NORMAL/BOLD/ITALIC
    init(families: [FWFamily], weight: Int, italic: Bool, baseWeight: Int, apiStyle: Int32) {
        self.families = families; self.weight = weight; self.italic = italic; self.baseWeight = baseWeight; self.apiStyle = apiStyle
    }
    static func apiStyleOf(weight: Int, italic: Bool) -> Int32 { (weight >= 600 ? 1 : 0) | (italic ? 2 : 0) }
    func copy() -> FWTypeface { FWTypeface(families: families, weight: weight, italic: italic, baseWeight: baseWeight, apiStyle: apiStyle) }
}

/// SFNT（TrueType・OpenType・TTC）の表を読む。中身は番地から少しずつ読む
final class FWSfnt {
    let addr: Int64, size: Int
    var tables: [String: (Int, Int)] = [:]   // 名前 → (場所, 長さ)
    init(addr: Int64, size: Int, index: Int) {
        self.addr = addr; self.size = size
        var base = 0
        if tag(0) == "ttcf" { base = Int(u32(12 + 4 * index)) }
        let n = Int(u16(base + 4))
        for i in 0..<n {
            let r = base + 12 + 16 * i
            tables[tag(r)] = (Int(u32(r + 8)), Int(u32(r + 12)))
        }
    }
    func bytes(_ off: Int, _ n: Int) -> [UInt8] {
        guard off >= 0, n > 0, off + n <= size else { return [UInt8](repeating: 0, count: max(n, 0)) }
        return NativeMem.read(addr + Int64(off), n) ?? [UInt8](repeating: 0, count: n)
    }
    func u16(_ off: Int) -> UInt16 { let b = bytes(off, 2); return UInt16(b[0]) << 8 | UInt16(b[1]) }
    func s16(_ off: Int) -> Int { Int(Int16(bitPattern: u16(off))) }
    func u32(_ off: Int) -> UInt32 { let b = bytes(off, 4); return UInt32(b[0]) << 24 | UInt32(b[1]) << 16 | UInt32(b[2]) << 8 | UInt32(b[3]) }
    func tag(_ off: Int) -> String { String(decoding: bytes(off, 4), as: UTF8.self) }
    func table(_ t: String) -> Int? { tables[t]?.0 }

    lazy var unitsPerEm: Int = { table("head").map { Int(u16($0 + 18)) } ?? 1000 }()
    lazy var revision: UInt32 = { table("head").map { u32($0 + 4) } ?? 0 }()
    /// 上・下・行間（フォントの単位。下は正の数）
    lazy var vmetrics: (ascent: Int, descent: Int, gap: Int) = {
        guard let h = table("hhea") else { return (unitsPerEm * 8 / 10, unitsPerEm * 2 / 10, 0) }
        return (s16(h + 4), -s16(h + 6), s16(h + 8))
    }()
    lazy var bbox: (xMin: Int, yMin: Int, xMax: Int, yMax: Int) = {
        guard let h = table("head") else { return (0, 0, 0, 0) }
        return (s16(h + 36), s16(h + 38), s16(h + 40), s16(h + 42))
    }()
    lazy var numHMetrics: Int = { table("hhea").map { Int(u16($0 + 34)) } ?? 0 }()
    func advance(glyph: Int) -> Int {
        guard let h = table("hmtx"), numHMetrics > 0 else { return unitsPerEm / 2 }
        return Int(u16(h + 4 * min(glyph, numHMetrics - 1)))
    }
    /// cmap（文字 → 字の番号）。format 4 と 12
    lazy var cmapSub: (Int, UInt16)? = {
        guard let c = table("cmap") else { return nil }
        let n = Int(u16(c + 2))
        var best: (Int, UInt16, Int)? = nil
        for i in 0..<n {
            let pid = u16(c + 4 + 8 * i), eid = u16(c + 6 + 8 * i), off = c + Int(u32(c + 8 + 8 * i))
            let fmt = u16(off)
            let rank = (pid == 3 && eid == 10 && fmt == 12) ? 3 : (pid == 0 && fmt == 12) ? 3 : (pid == 3 && eid == 1 && fmt == 4) ? 2 : (pid == 0 && fmt == 4) ? 1 : 0
            if rank > 0, rank > (best?.2 ?? 0) { best = (off, fmt, rank) }
        }
        return best.map { ($0.0, $0.1) }
    }()
    var glyphCache: [UInt32: Int] = [:]
    func glyph(_ cp: UInt32) -> Int {
        if let g = glyphCache[cp] { return g }
        var g = 0
        if let (off, fmt) = cmapSub {
            if fmt == 12 {
                let n = Int(u32(off + 12))
                var lo = 0, hi = n - 1
                while lo <= hi {
                    let m = (lo + hi) / 2, r = off + 16 + 12 * m
                    let s = u32(r), e = u32(r + 4)
                    if cp < s { hi = m - 1 } else if cp > e { lo = m + 1 } else { g = Int(u32(r + 8) + (cp - s)); break }
                }
            } else if cp <= 0xffff {
                let segX2 = Int(u16(off + 6)), ends = off + 14, starts = ends + segX2 + 2, deltas = starts + segX2, ranges = deltas + segX2
                for i in stride(from: 0, to: segX2, by: 2) where UInt32(u16(ends + i)) >= cp {
                    let s = UInt32(u16(starts + i))
                    if cp < s { break }
                    let ro = Int(u16(ranges + i)), d = u16(deltas + i)
                    if ro == 0 { g = Int(UInt16(truncatingIfNeeded: cp) &+ d) } else {
                        let gi = u16(ranges + i + ro + 2 * Int(cp - s))
                        g = gi == 0 ? 0 : Int(gi &+ d)
                    }
                    break
                }
            }
        }
        glyphCache[cp] = g
        return g
    }
    /// name 表の PostScript の名前（nameID 6）
    var postScriptName: String? {
        guard let n = table("name") else { return nil }
        let count = Int(u16(n + 2)), strOff = n + Int(u16(n + 4))
        for i in 0..<count {
            let r = n + 6 + 12 * i
            guard u16(r + 6) == 6 else { continue }
            let pid = u16(r), len = Int(u16(r + 8)), off = strOff + Int(u16(r + 10))
            let b = bytes(off, len)
            if pid == 3 || pid == 0 {
                var u: [UInt16] = []
                for j in stride(from: 0, to: len - 1, by: 2) { u.append(UInt16(b[j]) << 8 | UInt16(b[j + 1])) }
                return String(decoding: u, as: UTF16.self)
            }
            return String(decoding: b, as: UTF8.self)
        }
        return nil
    }
}

enum FWFonts {
    nonisolated(unsafe) static var fonts: [Int64: FWFont] = [:]
    nonisolated(unsafe) static var families: [Int64: FWFamily] = [:]
    nonisolated(unsafe) static var typefaces: [Int64: FWTypeface] = [:]
    nonisolated(unsafe) static var builders: [Int64: [(UInt32, Float)]] = [:]
    nonisolated(unsafe) static var familyBuilders: [Int64: [FWFont]] = [:]
    nonisolated(unsafe) static var defaultTypeface: Int64 = 0
    nonisolated(unsafe) static var generic: [String: Int64] = [:]
    nonisolated(unsafe) static var nextSource: Int32 = 1
    static func add(_ f: FWFont) -> Int64 { let id = FWNative.id(); fonts[id] = f; return id }
    static func add(_ f: FWFamily) -> Int64 { let id = FWNative.id(); families[id] = f; return id }
    static func add(_ t: FWTypeface) -> Int64 { let id = FWNative.id(); typefaces[id] = t; return id }
}

extension VM {
    /// ByteBuffer の中身を読む手だて（direct なら番地、ふつうなら byte[]）
    func bufferAddress(_ bb: VMObject) throws -> (Int64, Int) {
        let cap = Int(fldJ(bb, "capacity") & 0xffff_ffff)
        let addr = fldJ(bb, "address")
        if addr != 0 { return (addr, cap) }
        guard let hb = fldR(bb, "hb") as? VMArray else { throw try makeThrow("Ljava/lang/IllegalArgumentException;", "ByteBuffer に中身がありません") }
        let off = Int(fldJ(bb, "offset") & 0xffff_ffff)
        return (FWNative.addressOf(hb) + Int64(off), cap)
    }

    func installRealFonts() {
        func n(_ cls: String, _ sig: String, _ f: @escaping NativeFn) { natives["Landroid/graphics/\(cls);", default: [:]][sig] = f }
        func font(_ vm: VM, _ id: Int64) throws -> FWFont {
            guard let f = FWFonts.fonts[id] else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "Font がありません") }
            return f
        }
        func family(_ vm: VM, _ id: Int64) throws -> FWFamily {
            guard let f = FWFonts.families[id] else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "FontFamily がありません") }
            return f
        }
        func tf(_ vm: VM, _ id: Int64) throws -> FWTypeface {
            if let t = FWFonts.typefaces[id] { return t }
            if let t = FWFonts.typefaces[FWFonts.defaultTypeface] { return t }
            throw try vm.makeThrow("Ljava/lang/NullPointerException;", "Typeface がありません")
        }
        let release: NativeFn = { vm, _ in vm.ret(Int64(1)) }

        // Font.Builder
        n("fonts/Font$Builder", "nInitBuilder()J") { vm, _ in let id = FWNative.id(); FWFonts.builders[id] = []; vm.ret(id) }
        n("fonts/Font$Builder", "nAddAxis(JIF)V") { vm, a in
            FWFonts.builders[vm.aJ(a, 0), default: []].append((UInt32(bitPattern: vm.aI(a, 2)), vm.aF(a, 3)))
        }
        // nBuild(builder, ByteBuffer, path, localeList, weight, italic, ttcIndex)
        n("fonts/Font$Builder", "nBuild(JLjava/nio/ByteBuffer;Ljava/lang/String;Ljava/lang/String;IZI)J") { vm, a in
            let axes = FWFonts.builders.removeValue(forKey: vm.aJ(a, 0)) ?? []
            let (addr, cap) = try vm.bufferAddress(try vm.nn(vm.aR(a, 2)))
            let path = (vm.aR(a, 3) as? VMString)?.string ?? ""
            let loc = (vm.aR(a, 4) as? VMString)?.string ?? ""
            let f = FWFont(addr: addr, size: cap, path: path, locales: loc, weight: Int(vm.aI(a, 5)), italic: vm.aI(a, 6) != 0,
                           index: Int(vm.aI(a, 7)), axes: axes, sourceId: FWFonts.nextSource)
            FWFonts.nextSource += 1
            vm.ret(FWFonts.add(f))
        }
        // nClone(font, builder, weight, italic, ttcIndex)
        n("fonts/Font$Builder", "nClone(JJIZI)J") { vm, a in
            let src = try font(vm, vm.aJ(a, 0))
            let axes = FWFonts.builders.removeValue(forKey: vm.aJ(a, 2)) ?? []
            let f = FWFont(addr: src.addr, size: src.size, path: src.path, locales: src.locales, weight: Int(vm.aI(a, 4)), italic: vm.aI(a, 5) != 0,
                           index: Int(vm.aI(a, 6)), axes: axes, sourceId: src.sourceId)
            vm.ret(FWFonts.add(f))
        }
        n("fonts/Font$Builder", "nGetReleaseNativeFont()J", release)

        // Font
        n("fonts/Font", "nGetReleaseNativeFont()J", release)
        n("fonts/Font", "nCloneFont(J)J") { vm, a in
            let s = try font(vm, vm.aJ(a, 0))
            vm.ret(FWFonts.add(FWFont(addr: s.addr, size: s.size, path: s.path, locales: s.locales, weight: s.weight, italic: s.italic,
                                      index: s.index, axes: s.axes, sourceId: s.sourceId)))
        }
        n("fonts/Font", "nGetAvailableFontSet()[J") { vm, _ in
            var seen = Set<Int64>(), ids: [Int64] = []
            for (_, fam) in FWFonts.families { for f in fam.fonts { if let id = FWFonts.fonts.first(where: { $0.value === f })?.key, seen.insert(id).inserted { ids.append(id) } } }
            let arr = try vm.newArray("[J", ids.count)
            for (i, v) in ids.enumerated() { arr.p[i] = v }
            vm.ret(arr)
        }
        n("fonts/Font", "nGetAxisCount(J)I") { vm, a in vm.ret(Int32(try font(vm, vm.aJ(a, 0)).axes.count)) }
        n("fonts/Font", "nGetAxisInfo(JI)J") { vm, a in
            let ax = try font(vm, vm.aJ(a, 0)).axes[Int(vm.aI(a, 2))]
            vm.ret(Int64(ax.0) << 32 | Int64(ax.1.bitPattern))
        }
        n("fonts/Font", "nGetBufferAddress(J)J") { vm, a in vm.ret(try font(vm, vm.aJ(a, 0)).addr) }
        n("fonts/Font", "nGetFontPath(J)Ljava/lang/String;") { vm, a in let p = try font(vm, vm.aJ(a, 0)).path; vm.ret(p.isEmpty ? nil : vm.str(p)) }
        n("fonts/Font", "nGetIndex(J)I") { vm, a in vm.ret(Int32(try font(vm, vm.aJ(a, 0)).index)) }
        n("fonts/Font", "nGetLocaleList(J)Ljava/lang/String;") { vm, a in vm.ret(vm.str(try font(vm, vm.aJ(a, 0)).locales)) }
        n("fonts/Font", "nGetMinikinFontPtr(J)J") { vm, a in vm.ret(vm.aJ(a, 0)) }
        n("fonts/Font", "nGetPackedStyle(J)I") { vm, a in let f = try font(vm, vm.aJ(a, 0)); vm.ret(Int32(f.weight) | (f.italic ? 0x10000 : 0)) }
        n("fonts/Font", "nGetSourceId(J)I") { vm, a in vm.ret(try font(vm, vm.aJ(a, 0)).sourceId) }
        n("fonts/Font", "nNewByteBuffer(J)Ljava/nio/ByteBuffer;") { vm, a in
            let f = try font(vm, vm.aJ(a, 0))
            let c = try vm.findClass("Ljava/nio/DirectByteBuffer;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            try vm.invoke(c.findMethod("<init>(JI)V")!, args: [.ref(o), .int(f.addr), .int(0), .int(Int64(f.size))])
            vm.ret(o)
        }

        // FontFamily.Builder・FontFamily
        n("fonts/FontFamily$Builder", "nInitBuilder()J") { vm, _ in let id = FWNative.id(); FWFonts.familyBuilders[id] = []; vm.ret(id) }
        n("fonts/FontFamily$Builder", "nAddFont(JJ)V") { vm, a in
            FWFonts.familyBuilders[vm.aJ(a, 0), default: []].append(try font(vm, vm.aJ(a, 2)))
        }
        // nBuild(builder, langTags, variant, isCustomFallback, isDefaultFallback, variableFamilyType)
        n("fonts/FontFamily$Builder", "nBuild(JLjava/lang/String;IZZI)J") { vm, a in
            let fonts = FWFonts.familyBuilders.removeValue(forKey: vm.aJ(a, 0)) ?? []
            let fam = FWFamily(fonts: fonts, langs: (vm.aR(a, 2) as? VMString)?.string ?? "", variant: vm.aI(a, 3),
                               customFallback: vm.aI(a, 4) != 0, defaultFallback: vm.aI(a, 5) != 0, varType: vm.aI(a, 6))
            vm.ret(FWFonts.add(fam))
        }
        n("fonts/FontFamily$Builder", "nGetReleaseNativeFamily()J", release)
        n("fonts/FontFamily", "nGetFont(JI)J") { vm, a in
            let f = try family(vm, vm.aJ(a, 0)).fonts[Int(vm.aI(a, 2))]
            vm.ret(FWFonts.add(f))
        }
        n("fonts/FontFamily", "nGetFontSize(J)I") { vm, a in vm.ret(Int32(try family(vm, vm.aJ(a, 0)).fonts.count)) }
        n("fonts/FontFamily", "nGetLangTags(J)Ljava/lang/String;") { vm, a in vm.ret(vm.str(try family(vm, vm.aJ(a, 0)).langs)) }
        n("fonts/FontFamily", "nGetVariant(J)I") { vm, a in vm.ret(try family(vm, vm.aJ(a, 0)).variant) }

        // FontFileUtil（ByteBuffer, index）
        func sfntOf(_ vm: VM, _ a: Int) throws -> FWSfnt {
            let (addr, cap) = try vm.bufferAddress(try vm.nn(vm.aR(a, 0)))
            return FWSfnt(addr: addr, size: cap, index: Int(vm.aI(a, 1)))
        }
        n("fonts/FontFileUtil", "nGetFontPostScriptName(Ljava/nio/ByteBuffer;I)Ljava/lang/String;") { vm, a in
            vm.ret(try sfntOf(vm, a).postScriptName.map { vm.str($0) })
        }
        n("fonts/FontFileUtil", "nGetFontRevision(Ljava/nio/ByteBuffer;I)J") { vm, a in vm.ret(Int64(try sfntOf(vm, a).revision)) }
        n("fonts/FontFileUtil", "nIsPostScriptType1Font(Ljava/nio/ByteBuffer;I)I") { vm, a in
            let s = try sfntOf(vm, a)
            vm.ret(Int32(s.tables["CFF "] != nil || s.tables["CFF2"] != nil ? 1 : 0))
        }

        // Typeface
        let T = "Typeface"
        n(T, "nativeGetReleaseFunc()J", release)
        // nativeCreateFromArray(families[], fallbackTypeface, weight, italic)（-1 はフォントの表で決める）
        n(T, "nativeCreateFromArray([JJII)J") { vm, a in
            let arr = vm.aR(a, 0) as? VMArray
            var fams: [FWFamily] = []
            for i in 0..<(arr?.count ?? 0) { fams.append(try family(vm, arr!.p[i])) }
            let fb = vm.aJ(a, 1)
            if fb != 0, let t = FWFonts.typefaces[fb] { fams += t.families }
            var w = Int(vm.aI(a, 3)), it = Int(vm.aI(a, 4))
            if w == -1 || it == -1 {
                let f = fams.first?.closest(weight: 400, italic: false)
                if w == -1 { w = f?.weight ?? 400 }
                if it == -1 { it = (f?.italic ?? false) ? 1 : 0 }
            }
            vm.ret(FWFonts.add(FWTypeface(families: fams, weight: w, italic: it != 0, baseWeight: w,
                                           apiStyle: FWTypeface.apiStyleOf(weight: w, italic: it != 0))))
        }
        // createRelative: 元の基本の太さに BOLD なら +300
        n(T, "nativeCreateFromTypeface(JI)J") { vm, a in
            let s = try tf(vm, vm.aJ(a, 0)), st = vm.aI(a, 2)
            let w = min(1000, s.baseWeight + (st & 1 != 0 ? 300 : 0))
            vm.ret(FWFonts.add(FWTypeface(families: s.families, weight: w, italic: st & 2 != 0, baseWeight: s.baseWeight, apiStyle: st & 3)))
        }
        n(T, "nativeCreateFromTypefaceWithExactStyle(JIZ)J") { vm, a in
            let s = try tf(vm, vm.aJ(a, 0)), w = Int(vm.aI(a, 2)), it = vm.aI(a, 3) != 0
            vm.ret(FWFonts.add(FWTypeface(families: s.families, weight: w, italic: it, baseWeight: s.baseWeight,
                                           apiStyle: FWTypeface.apiStyleOf(weight: w, italic: it))))
        }
        n(T, "nativeCreateFromTypefaceWithVariation(JLjava/util/List;)J") { vm, a in vm.ret(FWFonts.add(try tf(vm, vm.aJ(a, 0)).copy())) }
        n(T, "nativeCreateWeightAlias(JI)J") { vm, a in
            let s = try tf(vm, vm.aJ(a, 0)), w = Int(vm.aI(a, 2))
            vm.ret(FWFonts.add(FWTypeface(families: s.families, weight: w, italic: s.italic, baseWeight: w, apiStyle: s.apiStyle)))
        }
        n(T, "nativeGetStyle(J)I") { vm, a in vm.ret(try tf(vm, vm.aJ(a, 0)).apiStyle) }
        n(T, "nativeGetWeight(J)I") { vm, a in vm.ret(Int32(try tf(vm, vm.aJ(a, 0)).weight)) }
        n(T, "nativeGetSupportedAxes(J)[I") { vm, _ in vm.ret(nil as VMObject?) }
        n(T, "nativeSetDefault(J)V") { vm, a in FWFonts.defaultTypeface = vm.aJ(a, 0) }
        n(T, "nativeRegisterGenericFamily(Ljava/lang/String;J)V") { vm, a in
            if let s = vm.aR(a, 0) as? VMString { FWFonts.generic[s.string] = vm.aJ(a, 1) }
        }
        n(T, "nativeRegisterLocaleList(Ljava/lang/String;)V") { _, _ in }
        n(T, "nativeSetFontRenderingBackend(I)Z") { vm, _ in vm.ret(true) }
        n(T, "nativeWarmUpCache(Ljava/lang/String;)V") { _, _ in }
        n(T, "nativeAddFontCollections(J)V") { _, _ in }
        // Typeface の static final を書きかえる（DEFAULT・SANS_SERIF など）
        n(T, "nativeForceSetStaticFinalField(Ljava/lang/String;Landroid/graphics/Typeface;)V") { vm, a in
            let name = try vm.nnS(vm.aR(a, 0)).string
            let c = try vm.findClass("Landroid/graphics/Typeface;")
            if let f = c.fields[name], f.isStatic { c.sr[f.slot] = vm.aR(a, 1) }
        }
        // 書き出し・読み込み（同じプロセスの中だけなので、番号をそのまま並べる）
        n(T, "nativeWriteTypefaces(Ljava/nio/ByteBuffer;I[J)I") { vm, a in
            let ids = vm.aR(a, 2) as? VMArray
            let count = ids?.count ?? 0
            let need = 4 + 8 * count
            if let bb = vm.aR(a, 0) {
                let (addr, _) = try vm.bufferAddress(bb)
                let base = addr + Int64(vm.aI(a, 1))
                _ = NativeMem.writeLE(base, 4, UInt64(count))
                for i in 0..<count { _ = NativeMem.writeLE(base + 4 + Int64(8 * i), 8, UInt64(bitPattern: ids!.p[i])) }
            }
            vm.ret(Int32(need))
        }
        n(T, "nativeReadTypefaces(Ljava/nio/ByteBuffer;I)[J") { vm, a in
            let (addr, _) = try vm.bufferAddress(try vm.nn(vm.aR(a, 0)))
            let base = addr + Int64(vm.aI(a, 1))
            let count = Int(NativeMem.readLE(base, 4) ?? 0)
            let arr = try vm.newArray("[J", count)
            for i in 0..<count { arr.p[i] = Int64(bitPattern: NativeMem.readLE(base + 4 + Int64(8 * i), 8) ?? 0) }
            vm.ret(arr)
        }
    }
}
