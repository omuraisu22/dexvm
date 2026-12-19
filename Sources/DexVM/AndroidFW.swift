// AndroidFW.swift — 本物の Android の libandroidfw（AssetManager2・LoadedArsc・Theme・AttributeResolution・ResXMLParser）にあたるもの。
// 本物の framework.jar の AssetManager・ApkAssets・XmlBlock・StringBlock の native はこれを使う（RealAssets.swift）。
// 作りは AOSP の libandroidfw にそろえる（設定の選び方 ResTable_config::isBetterThan、スタイルの重ね方、属性の解決順）。

@inline(__always) func fwU8(_ d: [UInt8], _ o: Int) -> UInt32 { UInt32(d[o]) }
@inline(__always) func fwU16(_ d: [UInt8], _ o: Int) -> UInt32 { UInt32(d[o]) | UInt32(d[o + 1]) << 8 }
@inline(__always) func fwU32(_ d: [UInt8], _ o: Int) -> UInt32 {
    UInt32(d[o]) | UInt32(d[o + 1]) << 8 | UInt32(d[o + 2]) << 16 | UInt32(d[o + 3]) << 24
}

/// resources.arsc のバイト列。小さいものは配列のまま、大きいもの（framework-res.apk の 19 MB）は
/// APK から 64KB ずつ読んで、使った所だけ少し持つ（全部は持たない）
final class FWBytes {
    let arr: [UInt8]?
    let count: Int
    private let reader: ((Int, Int) -> [UInt8]?)?
    private var pages: [Int: [UInt8]] = [:]
    private var order: [Int] = []
    private var lastIdx = -1
    private var last: [UInt8] = []
    static let shift = 16, keep = 48
    nonisolated(unsafe) static var pagesRead = 0
    init(_ a: [UInt8]) { arr = a; count = a.count; reader = nil }
    init(size: Int, reader: @escaping (Int, Int) -> [UInt8]?) { arr = nil; count = size; self.reader = reader }
    @inline(__always) subscript(_ i: Int) -> UInt8 {
        if let a = arr { return a[i] }
        let k = i >> FWBytes.shift
        if k != lastIdx { load(k) }
        return last[i & ((1 << FWBytes.shift) - 1)]
    }
    private func load(_ k: Int) {
        if let p = pages[k] { last = p; lastIdx = k; return }
        let off = k << FWBytes.shift, n = min(1 << FWBytes.shift, count - off)
        var b = (n > 0 ? reader?(off, n) : nil) ?? []
        if b.count < n { b += [UInt8](repeating: 0, count: n - b.count) }
        FWBytes.pagesRead += 1
        pages[k] = b; order.append(k)
        if order.count > FWBytes.keep { pages[order.removeFirst()] = nil }
        last = b; lastIdx = k
    }
    func bytes(_ o: Int, _ n: Int) -> [UInt8] {
        if let a = arr { return Array(a[o..<(o + n)]) }
        var out = [UInt8](); out.reserveCapacity(n)
        for i in o..<(o + n) { out.append(self[i]) }
        return out
    }
}
@inline(__always) func fwU8(_ d: FWBytes, _ o: Int) -> UInt32 { UInt32(d[o]) }
@inline(__always) func fwU16(_ d: FWBytes, _ o: Int) -> UInt32 { UInt32(d[o]) | UInt32(d[o + 1]) << 8 }
@inline(__always) func fwU32(_ d: FWBytes, _ o: Int) -> UInt32 {
    UInt32(d[o]) | UInt32(d[o + 1]) << 8 | UInt32(d[o + 2]) << 16 | UInt32(d[o + 3]) << 24
}

/// Res_value の型
enum ResType {
    static let null: UInt8 = 0x00, reference: UInt8 = 0x01, attribute: UInt8 = 0x02, string: UInt8 = 0x03, float: UInt8 = 0x04
    static let dimension: UInt8 = 0x05, fraction: UInt8 = 0x06, dynamicReference: UInt8 = 0x07, dynamicAttribute: UInt8 = 0x08
    static let intDec: UInt8 = 0x10, intHex: UInt8 = 0x11, intBoolean: UInt8 = 0x12
    static let dataNullUndefined: UInt32 = 0, dataNullEmpty: UInt32 = 1
}

struct FWValue: Equatable {
    var type: UInt8 = ResType.null
    var data: UInt32 = 0
    static let undefined = FWValue()
}

// MARK: - 文字列の表（ResStringPool）

final class FWStringPool {
    let d: FWBytes
    let off: Int
    let count: Int
    let styleCount: Int
    let utf8: Bool
    let stringsStart: Int
    let stylesStart: Int
    private var cache: [Int: [UInt16]] = [:]

    convenience init(_ d: [UInt8], _ off: Int) { self.init(FWBytes(d), off) }
    init(_ d: FWBytes, _ off: Int) {
        self.d = d; self.off = off
        count = Int(fwU32(d, off + 8)); styleCount = Int(fwU32(d, off + 12))
        utf8 = fwU32(d, off + 16) & 0x100 != 0
        stringsStart = off + Int(fwU32(d, off + 20)); stylesStart = off + Int(fwU32(d, off + 24))
    }
    var headerSize: Int { Int(fwU16(d, off + 2)) }

    func string(_ i: Int) -> [UInt16]? {
        if i < 0 || i >= count { return nil }
        if let c = cache[i] { return c }
        var p = stringsStart + Int(fwU32(d, off + headerSize + i * 4))
        var out: [UInt16]
        if utf8 {
            if d[p] & 0x80 != 0 { p += 2 } else { p += 1 }
            var n = Int(d[p])
            if n & 0x80 != 0 { n = (n & 0x7f) << 8 | Int(d[p + 1]); p += 2 } else { p += 1 }
            out = Array(String(decoding: d.bytes(p, n), as: UTF8.self).utf16)
        } else {
            var n = Int(fwU16(d, p))
            if n & 0x8000 != 0 { n = (n & 0x7fff) << 16 | Int(fwU16(d, p + 2)); p += 4 } else { p += 2 }
            out = [UInt16](repeating: 0, count: n)
            for k in 0..<n { out[k] = UInt16(fwU16(d, p + 2 * k)) }
        }
        cache[i] = out
        return out
    }
    func str(_ i: Int) -> String? { string(i).map { String(decoding: $0, as: UTF16.self) } }

    /// 書式（太字などの範囲）: [名前の番号, 始め, 終わり] の並び
    func style(_ i: Int) -> [Int32]? {
        if i < 0 || i >= styleCount { return nil }
        var p = stylesStart + Int(fwU32(d, off + headerSize + count * 4 + i * 4))
        var out: [Int32] = []
        while fwU32(d, p) != 0xffffffff {
            out.append(Int32(bitPattern: fwU32(d, p))); out.append(Int32(bitPattern: fwU32(d, p + 4))); out.append(Int32(bitPattern: fwU32(d, p + 8)))
            p += 12
        }
        return out
    }

    /// 文字から番号を探す（XmlBlock の属性名さがしに使う）
    func index(of s: [UInt16]) -> Int? {
        for i in 0..<count where string(i) == s { return i }
        return nil
    }
}

// MARK: - 設定（ResTable_config）

struct FWConfig {
    var mcc: UInt16 = 0, mnc: UInt16 = 0
    var language: (UInt8, UInt8) = (0, 0), country: (UInt8, UInt8) = (0, 0)
    var orientation: UInt8 = 0, touchscreen: UInt8 = 0
    var density: UInt16 = 0
    var keyboard: UInt8 = 0, navigation: UInt8 = 0, inputFlags: UInt8 = 0, grammaticalInflection: UInt8 = 0
    var screenWidth: UInt16 = 0, screenHeight: UInt16 = 0
    var sdkVersion: UInt16 = 0, minorVersion: UInt16 = 0
    var screenLayout: UInt8 = 0, uiMode: UInt8 = 0
    var smallestScreenWidthDp: UInt16 = 0, screenWidthDp: UInt16 = 0, screenHeightDp: UInt16 = 0
    var localeScript: [UInt8] = [0, 0, 0, 0], localeVariant: [UInt8] = [0, 0, 0, 0, 0, 0, 0, 0]
    var screenLayout2: UInt8 = 0, colorMode: UInt8 = 0
    var localeNumberingSystem: [UInt8] = [UInt8](repeating: 0, count: 8)

    init() {}
    init(_ d: FWBytes, _ o: Int) {
        if let a = d.arr { self.init(a, o); return }
        let n = Int(fwU32(d, o))
        self.init(d.bytes(o, max(4, min(n, d.count - o))), 0)
    }
    init(_ d: [UInt8], _ o: Int) {
        let size = Int(fwU32(d, o))
        func b(_ k: Int) -> UInt8 { k < size ? d[o + k] : 0 }
        func h(_ k: Int) -> UInt16 { k + 1 < size ? UInt16(fwU16(d, o + k)) : 0 }
        mcc = h(4); mnc = h(6)
        language = (b(8), b(9)); country = (b(10), b(11))
        orientation = b(12); touchscreen = b(13); density = h(14)
        keyboard = b(16); navigation = b(17); inputFlags = b(18); grammaticalInflection = b(19)
        screenWidth = h(20); screenHeight = h(22); sdkVersion = h(24); minorVersion = h(26)
        screenLayout = b(28); uiMode = b(29); smallestScreenWidthDp = h(30)
        screenWidthDp = h(32); screenHeightDp = h(34)
        localeScript = (36..<40).map { b($0) }; localeVariant = (40..<48).map { b($0) }
        screenLayout2 = b(48); colorMode = b(49)
        localeNumberingSystem = (53..<61).map { b($0) }
    }

    // 定数（ResourceTypes.h）
    static let MASK_KEYSHIDDEN: UInt8 = 0x03, MASK_NAVHIDDEN: UInt8 = 0x0c
    static let MASK_SCREENSIZE: UInt8 = 0x0f, MASK_SCREENLONG: UInt8 = 0x30, MASK_LAYOUTDIR: UInt8 = 0xc0
    static let MASK_UI_MODE_TYPE: UInt8 = 0x0f, MASK_UI_MODE_NIGHT: UInt8 = 0x30
    static let MASK_SCREENROUND: UInt8 = 0x03, MASK_WIDE_COLOR: UInt8 = 0x03, MASK_HDR: UInt8 = 0x0c
    static let DENSITY_ANY: UInt16 = 0xfffe, DENSITY_NONE: UInt16 = 0xffff
    static let KEYSHIDDEN_NO: UInt8 = 1, KEYSHIDDEN_YES: UInt8 = 2, KEYSHIDDEN_SOFT: UInt8 = 3

    var hasLanguage: Bool { language.0 != 0 }
    var hasCountry: Bool { country.0 != 0 }

    /// この資源の設定が、端末の設定 settings に合うか（ResTable_config::match）
    func match(_ s: FWConfig) -> Bool {
        if mcc != 0 && mcc != s.mcc { return false }
        if mnc != 0 && mnc != s.mnc { return false }
        if hasLanguage {
            if language != s.language { return false }
            // 国: 資源に国があるなら同じでなければならない
            if hasCountry && country != s.country { return false }
            if localeScript[0] != 0 && s.localeScript[0] != 0 && localeScript != s.localeScript { return false }
            if localeVariant[0] != 0 && localeVariant != s.localeVariant { return false }
        }
        let ld = screenLayout & FWConfig.MASK_LAYOUTDIR, sld = s.screenLayout & FWConfig.MASK_LAYOUTDIR
        if ld != 0 && ld != sld { return false }
        let sz = screenLayout & FWConfig.MASK_SCREENSIZE, ssz = s.screenLayout & FWConfig.MASK_SCREENSIZE
        if sz != 0 && sz > ssz { return false }   // 大きい画面向けは小さい画面に合わない
        let lg = screenLayout & FWConfig.MASK_SCREENLONG, slg = s.screenLayout & FWConfig.MASK_SCREENLONG
        if lg != 0 && lg != slg { return false }
        let rd = screenLayout2 & FWConfig.MASK_SCREENROUND, srd = s.screenLayout2 & FWConfig.MASK_SCREENROUND
        if rd != 0 && rd != srd { return false }
        let wc = colorMode & FWConfig.MASK_WIDE_COLOR, swc = s.colorMode & FWConfig.MASK_WIDE_COLOR
        if wc != 0 && wc != swc { return false }
        let hdr = colorMode & FWConfig.MASK_HDR, shdr = s.colorMode & FWConfig.MASK_HDR
        if hdr != 0 && hdr != shdr { return false }
        let ut = uiMode & FWConfig.MASK_UI_MODE_TYPE, sut = s.uiMode & FWConfig.MASK_UI_MODE_TYPE
        if ut != 0 && ut != sut { return false }
        let un = uiMode & FWConfig.MASK_UI_MODE_NIGHT, sun = s.uiMode & FWConfig.MASK_UI_MODE_NIGHT
        if un != 0 && un != sun { return false }
        if smallestScreenWidthDp != 0 && smallestScreenWidthDp > s.smallestScreenWidthDp { return false }
        if screenWidthDp != 0 && screenWidthDp > s.screenWidthDp { return false }
        if screenHeightDp != 0 && screenHeightDp > s.screenHeightDp { return false }
        if orientation != 0 && orientation != s.orientation { return false }
        // density はいつも合う（あとで一番近いものを選ぶ）
        if touchscreen != 0 && touchscreen != s.touchscreen { return false }
        let kh = inputFlags & FWConfig.MASK_KEYSHIDDEN, skh = s.inputFlags & FWConfig.MASK_KEYSHIDDEN
        if kh != 0 && kh != skh {
            // keysHidden=no は soft（ソフトキーボードあり）にも合う
            if !(kh == FWConfig.KEYSHIDDEN_NO && skh == FWConfig.KEYSHIDDEN_SOFT) { return false }
        }
        let nh = inputFlags & FWConfig.MASK_NAVHIDDEN, snh = s.inputFlags & FWConfig.MASK_NAVHIDDEN
        if nh != 0 && nh != snh { return false }
        if keyboard != 0 && keyboard != s.keyboard { return false }
        if navigation != 0 && navigation != s.navigation { return false }
        if screenWidth != 0 && screenWidth > s.screenWidth { return false }
        if screenHeight != 0 && screenHeight > s.screenHeight { return false }
        if sdkVersion != 0 && sdkVersion > s.sdkVersion { return false }
        if minorVersion != 0 && minorVersion != s.minorVersion { return false }
        if grammaticalInflection != 0 && grammaticalInflection != s.grammaticalInflection { return false }
        return true
    }

    /// o より、端末の設定 r に合っているか（ResTable_config::isBetterThan の順番）
    func isBetter(than o: FWConfig, for r: FWConfig) -> Bool {
        if mcc != o.mcc || mnc != o.mnc {
            if mcc != o.mcc && r.mcc != 0 { return mcc != 0 }
            if mnc != o.mnc && r.mnc != 0 { return mnc != 0 }
        }
        if isLocaleBetter(than: o, for: r) { return true }
        if o.isLocaleBetter(than: self, for: r) { return false }
        if grammaticalInflection != o.grammaticalInflection && r.grammaticalInflection != 0 { return grammaticalInflection != 0 }
        let ld = screenLayout & FWConfig.MASK_LAYOUTDIR, old = o.screenLayout & FWConfig.MASK_LAYOUTDIR
        if ld != old && (r.screenLayout & FWConfig.MASK_LAYOUTDIR) != 0 { return ld > old }
        if smallestScreenWidthDp != o.smallestScreenWidthDp { return smallestScreenWidthDp > o.smallestScreenWidthDp }
        if screenWidthDp != o.screenWidthDp || screenHeightDp != o.screenHeightDp {
            var myDelta = 0, otherDelta = 0
            if r.screenWidthDp != 0 { myDelta += Int(r.screenWidthDp) - Int(screenWidthDp); otherDelta += Int(r.screenWidthDp) - Int(o.screenWidthDp) }
            if r.screenHeightDp != 0 { myDelta += Int(r.screenHeightDp) - Int(screenHeightDp); otherDelta += Int(r.screenHeightDp) - Int(o.screenHeightDp) }
            if myDelta != otherDelta { return myDelta < otherDelta }
        }
        let sz = screenLayout & FWConfig.MASK_SCREENSIZE, osz = o.screenLayout & FWConfig.MASK_SCREENSIZE
        if sz != osz {
            let rsz = r.screenLayout & FWConfig.MASK_SCREENSIZE
            if rsz != 0 {
                if sz != 0 && osz != 0 { return sz > osz } // 大きい方（どちらも合っている）
                return sz != 0
            }
        }
        let lg = screenLayout & FWConfig.MASK_SCREENLONG, olg = o.screenLayout & FWConfig.MASK_SCREENLONG
        if lg != olg && (r.screenLayout & FWConfig.MASK_SCREENLONG) != 0 { return lg != 0 }
        let rd = screenLayout2 & FWConfig.MASK_SCREENROUND, ord = o.screenLayout2 & FWConfig.MASK_SCREENROUND
        if rd != ord && (r.screenLayout2 & FWConfig.MASK_SCREENROUND) != 0 { return rd != 0 }
        let hdr = colorMode & FWConfig.MASK_HDR, ohdr = o.colorMode & FWConfig.MASK_HDR
        if hdr != ohdr && (r.colorMode & FWConfig.MASK_HDR) != 0 { return hdr != 0 }
        let wc = colorMode & FWConfig.MASK_WIDE_COLOR, owc = o.colorMode & FWConfig.MASK_WIDE_COLOR
        if wc != owc && (r.colorMode & FWConfig.MASK_WIDE_COLOR) != 0 { return wc != 0 }
        if orientation != o.orientation && r.orientation != 0 { return orientation != 0 }
        let ut = uiMode & FWConfig.MASK_UI_MODE_TYPE, out_ = o.uiMode & FWConfig.MASK_UI_MODE_TYPE
        if ut != out_ && (r.uiMode & FWConfig.MASK_UI_MODE_TYPE) != 0 { return ut != 0 }
        let un = uiMode & FWConfig.MASK_UI_MODE_NIGHT, oun = o.uiMode & FWConfig.MASK_UI_MODE_NIGHT
        if un != oun && (r.uiMode & FWConfig.MASK_UI_MODE_NIGHT) != 0 { return un != 0 }
        if density != o.density {
            // 本物と同じ: 求める密度に近い方。同じ距離なら大きい方（縮める方がきれい）。ANY が一番
            var h = Int(density == 0 ? 160 : density), l = Int(o.density == 0 ? 160 : o.density)
            if density == FWConfig.DENSITY_ANY { return true }
            if o.density == FWConfig.DENSITY_ANY { return false }
            var reqValue = Int(r.density == 0 ? 160 : r.density)
            if reqValue == Int(FWConfig.DENSITY_ANY) { reqValue = 160 }
            var bImBigger = true
            if l > h { swap(&h, &l); bImBigger = false }
            if reqValue >= h { return bImBigger }
            if l >= reqValue { return !bImBigger }
            if (2 * l - reqValue) * h > reqValue * reqValue { return !bImBigger }
            return bImBigger
        }
        if touchscreen != o.touchscreen && r.touchscreen != 0 { return touchscreen != 0 }
        let kh = inputFlags & FWConfig.MASK_KEYSHIDDEN, okh = o.inputFlags & FWConfig.MASK_KEYSHIDDEN
        if kh != okh && (r.inputFlags & FWConfig.MASK_KEYSHIDDEN) != 0 {
            if kh == 0 { return false }
            if okh == 0 { return true }
            return (r.inputFlags & FWConfig.MASK_KEYSHIDDEN) == kh
        }
        let nh = inputFlags & FWConfig.MASK_NAVHIDDEN, onh = o.inputFlags & FWConfig.MASK_NAVHIDDEN
        if nh != onh && (r.inputFlags & FWConfig.MASK_NAVHIDDEN) != 0 { return nh != 0 }
        if keyboard != o.keyboard && r.keyboard != 0 { return keyboard != 0 }
        if navigation != o.navigation && r.navigation != 0 { return navigation != 0 }
        if screenWidth != o.screenWidth || screenHeight != o.screenHeight {
            var myDelta = 0, otherDelta = 0
            if r.screenWidth != 0 { myDelta += Int(r.screenWidth) - Int(screenWidth); otherDelta += Int(r.screenWidth) - Int(o.screenWidth) }
            if r.screenHeight != 0 { myDelta += Int(r.screenHeight) - Int(screenHeight); otherDelta += Int(r.screenHeight) - Int(o.screenHeight) }
            if myDelta != otherDelta { return myDelta < otherDelta }
        }
        if sdkVersion != o.sdkVersion && r.sdkVersion != 0 { return sdkVersion > o.sdkVersion }
        if minorVersion != o.minorVersion && r.minorVersion != 0 { return minorVersion != 0 }
        return false
    }

    func isLocaleBetter(than o: FWConfig, for r: FWConfig) -> Bool {
        if !r.hasLanguage { return false }
        if !hasLanguage && !o.hasLanguage { return false }
        // 言語が合うものは、合わないもの（既定）より良い
        let mine = language == r.language, theirs = o.language == r.language
        if mine != theirs { return mine }
        if !mine { return false }
        if country != o.country {
            if r.hasCountry {
                if country == r.country { return true }
                if o.country == r.country { return false }
            }
            // 国の無い方が良い（en-rGB を求めて en-rUS と en があれば en）
            return !hasCountry
        }
        if localeVariant != o.localeVariant { return localeVariant == r.localeVariant }
        return false
    }

    /// 端末の設定の変わりやすさ（ActivityInfo.CONFIG_*）。changingConfigurations に使う
    var changingConfigs: UInt32 {
        var m: UInt32 = 0
        if mcc != 0 { m |= 0x0001 }
        if mnc != 0 { m |= 0x0002 }
        if hasLanguage { m |= 0x0004 }
        if touchscreen != 0 { m |= 0x0008 }
        if keyboard != 0 { m |= 0x0010 }
        if inputFlags & FWConfig.MASK_KEYSHIDDEN != 0 { m |= 0x0020 }
        if navigation != 0 || inputFlags & FWConfig.MASK_NAVHIDDEN != 0 { m |= 0x0040 }
        if orientation != 0 { m |= 0x0080 }
        if screenLayout & (FWConfig.MASK_SCREENSIZE | FWConfig.MASK_SCREENLONG) != 0 { m |= 0x0100 }
        if uiMode != 0 { m |= 0x0200 }
        if screenWidthDp != 0 || screenHeightDp != 0 || screenWidth != 0 || screenHeight != 0 { m |= 0x0400 }
        if smallestScreenWidthDp != 0 { m |= 0x0800 }
        if density != 0 { m |= 0x1000 }
        if screenLayout & FWConfig.MASK_LAYOUTDIR != 0 { m |= 0x2000 }
        return m
    }
}

// MARK: - resources.arsc（LoadedArsc / LoadedPackage）

final class FWType {
    let config: FWConfig
    let d: FWBytes
    let entriesStart: Int
    let offsetsAt: Int
    let entryCount: Int
    let sparse: Bool
    let offset16: Bool
    init(_ d: FWBytes, _ o: Int) {
        self.d = d
        let headerSize = Int(fwU16(d, o + 2))
        let flags = d[o + 9]
        entryCount = Int(fwU32(d, o + 12))
        entriesStart = o + Int(fwU32(d, o + 16))
        config = FWConfig(d, o + 20)
        offsetsAt = o + headerSize
        sparse = flags & 0x01 != 0
        offset16 = flags & 0x02 != 0
    }
    /// 項目の場所（無ければ nil）
    func entryOffset(_ idx: Int) -> Int? {
        if sparse {
            // (idx:16, offset/4:16) の並び。idx で二分探索
            var lo = 0, hi = entryCount - 1
            while lo <= hi {
                let mid = (lo + hi) / 2
                let p = offsetsAt + mid * 4
                let k = Int(fwU16(d, p))
                if k == idx { return entriesStart + Int(fwU16(d, p + 2)) * 4 }
                if k < idx { lo = mid + 1 } else { hi = mid - 1 }
            }
            return nil
        }
        if idx >= entryCount { return nil }
        if offset16 {
            let v = fwU16(d, offsetsAt + idx * 2)
            return v == 0xffff ? nil : entriesStart + Int(v) * 4
        }
        let v = fwU32(d, offsetsAt + idx * 4)
        return v == 0xffffffff ? nil : entriesStart + Int(v)
    }
}

/// 1 つの項目（値か、スタイルなどの bag）
struct FWEntry {
    var key: Int
    var value: FWValue?                 // 値のとき
    var bagParent: UInt32 = 0           // bag のとき
    var bag: [(UInt32, FWValue)]? = nil
    var isPublic = false
}

final class FWPackage {
    var id: UInt32 = 0
    var name = ""
    var typeStrings: FWStringPool!
    var keyStrings: FWStringPool!
    var types: [Int: [FWType]] = [:]        // 型番号（1 から）→ 設定ごと
    var typeSpecFlags: [Int: [UInt32]] = [:]
    var dynamicRefs: [UInt32: String] = [:] // 共有ライブラリ: 番号 → パッケージ名
    var aliases: [UInt32: UInt32] = [:]     // staged alias

    func readEntry(_ t: FWType, _ o: Int) -> FWEntry {
        let d = t.d
        let size = Int(fwU16(d, o)), flags = fwU16(d, o + 2)
        if flags & 0x0008 != 0 {
            // compact: key は size の所、値は (flags>>8 が型, data)
            let key = Int(fwU16(d, o))
            return FWEntry(key: key, value: FWValue(type: UInt8(flags >> 8), data: fwU32(d, o + 4)), isPublic: flags & 0x2 != 0)
        }
        let key = Int(fwU32(d, o + 4))
        if flags & 0x0001 != 0 {
            let parent = fwU32(d, o + 8)
            let count = Int(fwU32(d, o + 12))
            var bag: [(UInt32, FWValue)] = []
            var p = o + size
            for _ in 0..<count {
                let name = fwU32(d, p)
                bag.append((name, FWValue(type: d[p + 7], data: fwU32(d, p + 8))))
                p += 12
            }
            return FWEntry(key: key, value: nil, bagParent: parent, bag: bag, isPublic: flags & 0x2 != 0)
        }
        let vp = o + size
        return FWEntry(key: key, value: FWValue(type: d[vp + 3], data: fwU32(d, vp + 4)), isPublic: flags & 0x2 != 0)
    }
}

final class FWArsc {
    var globalStrings: FWStringPool!
    var packages: [FWPackage] = []

    /// d の base から size バイトが resources.arsc（APK の中に圧縮なしで入っている時は、写さずに APK のバイト列をそのまま使う）
    convenience init(_ a: [UInt8], base: Int = 0, size: Int? = nil) { self.init(FWBytes(a), base: base, size: size) }
    init(_ d: FWBytes, base: Int = 0, size: Int? = nil) {
        let end = base + (size ?? (d.count - base))
        guard end - base >= 12, end <= d.count else { return }
        let headerSize = Int(fwU16(d, base + 2))
        var o = base + headerSize
        while o + 8 <= end {
            let type = fwU16(d, o), size = Int(fwU32(d, o + 4))
            if size <= 0 { break }
            if type == 0x0001 { globalStrings = FWStringPool(d, o) }
            else if type == 0x0200 { packages.append(readPackage(d, o)) }
            o += size
        }
    }

    private func readPackage(_ d: FWBytes, _ off: Int) -> FWPackage {
        let p = FWPackage()
        p.id = fwU32(d, off + 8)
        var nm: [UInt16] = []
        for i in 0..<128 { let c = UInt16(fwU16(d, off + 12 + i * 2)); if c == 0 { break }; nm.append(c) }
        p.name = String(decoding: nm, as: UTF16.self)
        let typeStr = Int(fwU32(d, off + 268)), keyStr = Int(fwU32(d, off + 276))
        p.typeStrings = FWStringPool(d, off + typeStr)
        p.keyStrings = FWStringPool(d, off + keyStr)
        let end = off + Int(fwU32(d, off + 4))
        var o = off + Int(fwU16(d, off + 2))
        while o + 8 <= end {
            let type = fwU16(d, o), size = Int(fwU32(d, o + 4))
            if size <= 0 { break }
            switch type {
            case 0x0201: // type
                let id = Int(d[o + 8])
                p.types[id, default: []].append(FWType(d, o))
            case 0x0202: // type spec
                let id = Int(d[o + 8]); let n = Int(fwU32(d, o + 12))
                let hs = Int(fwU16(d, o + 2))
                p.typeSpecFlags[id] = (0..<n).map { fwU32(d, o + hs + $0 * 4) }
            case 0x0203: // library
                let n = Int(fwU32(d, o + 8)); var q = o + Int(fwU16(d, o + 2))
                for _ in 0..<n {
                    let pid = fwU32(d, q); var s: [UInt16] = []
                    for i in 0..<128 { let c = UInt16(fwU16(d, q + 4 + i * 2)); if c == 0 { break }; s.append(c) }
                    p.dynamicRefs[pid] = String(decoding: s, as: UTF16.self); q += 260
                }
            case 0x0206: // staged alias
                let n = Int(fwU32(d, o + 8)); var q = o + Int(fwU16(d, o + 2))
                for _ in 0..<n { p.aliases[fwU32(d, q)] = fwU32(d, q + 4); q += 8 }
            default: break
            }
            o += size
        }
        return p
    }
}

// MARK: - APK の資源（ApkAssets）

final class FWApkAssets {
    let path: String
    let zip: ApkFile?
    let arsc: FWArsc?
    let isSystem: Bool
    init(path: String, bytes: [UInt8], isSystem: Bool) throws {
        self.path = path; self.isSystem = isSystem
        let z = try ApkFile(bytes)
        zip = z
        if let r = z.storedRange("resources.arsc") { arsc = FWArsc(z.data, base: r.lowerBound, size: r.count) }
        else if let a = try z.read("resources.arsc") { arsc = FWArsc(a) } else { arsc = nil }
    }
    /// 中身を全部は持たない形（framework-res.apk は 37MB あり、そのうち resources.arsc 以外は開いた時だけ読む）
    init(path: String, size: Int, reader: @escaping (Int, Int) -> [UInt8]?, isSystem: Bool) throws {
        self.path = path; self.isSystem = isSystem
        let z = try ApkFile(size: size, reader: reader)
        zip = z
        // 圧縮なしで入っている resources.arsc（framework-res.apk は 19 MB）は、まるごと読まずに使う所だけ読む
        if let r = z.storedRangeLazy("resources.arsc"), r.count >= 1 << 20 {
            let st = r.lowerBound
            arsc = FWArsc(FWBytes(size: r.count, reader: { reader(st + $0, $1) }))
        } else if let a = try z.read("resources.arsc") { arsc = FWArsc(a) } else { arsc = nil }
    }
    init(emptyPath: String) { path = emptyPath; zip = nil; arsc = nil; isSystem = false }
    func open(_ name: String) throws -> [UInt8]? { try zip?.read(name) }
}

// MARK: - AssetManager2

struct FWResolved {
    var value: FWValue
    var cookie: Int            // ApkAssets の番号（-1 = なし）
    var typeSpecFlags: UInt32
    var config: FWConfig
    var resid: UInt32
}

struct FWBagEntry {
    var key: UInt32
    var value: FWValue
    var cookie: Int
    var style: UInt32          // どのスタイルから来たか（sourceResourceId）
}

struct FWBag {
    var entries: [FWBagEntry]  // key の順
    var typeSpecFlags: UInt32
    func find(_ key: UInt32) -> FWBagEntry? {
        var lo = 0, hi = entries.count - 1
        while lo <= hi {
            let m = (lo + hi) / 2
            if entries[m].key == key { return entries[m] }
            if entries[m].key < key { lo = m + 1 } else { hi = m - 1 }
        }
        return nil
    }
}

final class FWAssetManager {
    var apkAssets: [FWApkAssets] = []
    var config = FWConfig()
    var locales: [String] = []
    /// パッケージ番号 → (ApkAssets の番号, パッケージ)
    var packageMap: [UInt32: [(Int, FWPackage)]] = [:]
    private var bagCache: [UInt32: FWBag] = [:]
    var lastResolution = ""

    func setApkAssets(_ list: [FWApkAssets]) {
        apkAssets = list
        packageMap = [:]
        for (i, a) in list.enumerated() {
            for p in a.arsc?.packages ?? [] {
                // 共有ライブラリ（番号 0）はこの順番で 0x02.. に割り当てられるが、今は 0x7f と同じに扱う
                let pid = p.id == 0 ? 0x7f : p.id
                packageMap[pid, default: []].append((i, p))
            }
        }
        bagCache = [:]
    }
    func setConfig(_ c: FWConfig) { config = c; bagCache = [:] }

    /// 番号の資源で、今の設定に一番合う項目
    func findEntry(_ resid: UInt32, densityOverride: UInt16 = 0) -> (cookie: Int, pkg: FWPackage, type: FWType, entry: FWEntry, flags: UInt32)? {
        let pid = resid >> 24, tid = Int((resid >> 16) & 0xff), eid = Int(resid & 0xffff)
        guard tid > 0, let pkgs = packageMap[pid] else { return nil }
        var req = config
        if densityOverride != 0 { req.density = densityOverride }
        var best: (Int, FWPackage, FWType, Int)?
        var flags: UInt32 = 0
        for (cookie, pkg) in pkgs {
            if let spec = pkg.typeSpecFlags[tid], eid < spec.count { flags |= spec[eid] }
            for t in pkg.types[tid] ?? [] {
                guard t.config.match(req), let off = t.entryOffset(eid) else { continue }
                if let b = best {
                    // 後から読み込んだもの（重ね書き）が同じ設定なら勝つ
                    if t.config.isBetter(than: b.2.config, for: req) || (!b.2.config.isBetter(than: t.config, for: req) && cookie > b.0) {
                        best = (cookie, pkg, t, off)
                    }
                } else {
                    best = (cookie, pkg, t, off)
                }
            }
        }
        guard let b = best else { return nil }
        return (b.0, b.1, b.2, b.1.readEntry(b.2, b.3), flags)
    }

    /// 値を 1 つ取る（bag なら nil）
    func getResource(_ resid: UInt32, mayBeBag: Bool = false, densityOverride: UInt16 = 0) -> FWResolved? {
        guard let e = findEntry(resid, densityOverride: densityOverride) else { return nil }
        if let v = e.entry.value {
            return FWResolved(value: fixDynamic(v, e.pkg), cookie: e.cookie, typeSpecFlags: e.flags, config: e.type.config, resid: resid)
        }
        if mayBeBag {
            // 本物（AssetManager2::GetResource）: bag は Res_value で表せないので、自分への参照にする
            return FWResolved(value: FWValue(type: ResType.reference, data: resid), cookie: e.cookie, typeSpecFlags: e.flags, config: e.type.config, resid: resid)
        }
        return nil
    }

    /// 共有ライブラリの番号（0x00）や dynamic reference を、今の番号に直す
    func fixDynamic(_ v: FWValue, _ pkg: FWPackage) -> FWValue {
        var v = v
        if v.type == ResType.dynamicReference { v.type = ResType.reference }
        if v.type == ResType.dynamicAttribute { v.type = ResType.attribute }
        if (v.type == ResType.reference || v.type == ResType.attribute) && v.data != 0 && v.data >> 24 == 0 {
            v.data = (pkg.id == 0 ? 0x7f : pkg.id) << 24 | (v.data & 0xffffff)
        }
        return v
    }

    /// 参照（@xxx）をたどる。最後にたどった番号も返す
    func resolveReference(_ r: inout FWResolved) {
        var n = 0
        while r.value.type == ResType.reference && r.value.data != 0 && n < 20 {
            n += 1
            let id = r.value.data
            guard let next = getResource(id, mayBeBag: true) else { r.resid = id; return }
            r = FWResolved(value: next.value, cookie: next.cookie, typeSpecFlags: r.typeSpecFlags | next.typeSpecFlags, config: next.config, resid: id)
            if next.value.type == ResType.reference && next.value.data == id { return }   // bag で止まる
        }
    }

    /// スタイルなどの bag（親をたどって合わせたもの）
    func getBag(_ resid: UInt32, _ depth: Int = 0) -> FWBag? {
        if let b = bagCache[resid] { return b }
        guard depth < 32, let e = findEntry(resid), let raw = e.entry.bag else { return nil }
        var entries: [FWBagEntry] = raw.map { FWBagEntry(key: fixKey($0.0, e.pkg), value: fixDynamic($0.1, e.pkg), cookie: e.cookie, style: resid) }
        entries.sort { $0.key < $1.key }
        var flags = e.flags
        let parent = e.entry.bagParent == 0 ? 0 : (e.entry.bagParent >> 24 == 0 ? ((e.pkg.id == 0 ? 0x7f : e.pkg.id) << 24 | (e.entry.bagParent & 0xffffff)) : e.entry.bagParent)
        if parent != 0, let pb = getBag(parent, depth + 1) {
            // 親の項目に子の項目を重ねる
            var merged: [FWBagEntry] = []
            var i = 0, j = 0
            while i < pb.entries.count || j < entries.count {
                if j >= entries.count || (i < pb.entries.count && pb.entries[i].key < entries[j].key) { merged.append(pb.entries[i]); i += 1 }
                else if i >= pb.entries.count || entries[j].key < pb.entries[i].key { merged.append(entries[j]); j += 1 }
                else { merged.append(entries[j]); i += 1; j += 1 }
            }
            entries = merged
            flags |= pb.typeSpecFlags
        }
        let b = FWBag(entries: entries, typeSpecFlags: flags)
        bagCache[resid] = b
        return b
    }
    private func fixKey(_ k: UInt32, _ pkg: FWPackage) -> UInt32 {
        k >> 24 == 0 ? ((pkg.id == 0 ? 0x7f : pkg.id) << 24 | (k & 0xffffff)) : k
    }

    func packageFor(_ resid: UInt32) -> FWPackage? { packageMap[resid >> 24]?.first?.1 }

    /// 名前（"package:type/entry"）
    func resourceName(_ resid: UInt32) -> (pkg: String, type: String, entry: String)? {
        guard let e = findEntry(resid) else {
            // 設定に合わなくても名前はある
            guard let pkgs = packageMap[resid >> 24] else { return nil }
            let tid = Int((resid >> 16) & 0xff), eid = Int(resid & 0xffff)
            for (_, p) in pkgs {
                for t in p.types[tid] ?? [] {
                    if let off = t.entryOffset(eid) {
                        let en = p.readEntry(t, off)
                        return (p.name, p.typeStrings.str(tid - 1) ?? "", p.keyStrings.str(en.key) ?? "")
                    }
                }
            }
            return nil
        }
        let tid = Int((resid >> 16) & 0xff)
        return (e.pkg.name, e.pkg.typeStrings.str(tid - 1) ?? "", e.pkg.keyStrings.str(e.entry.key) ?? "")
    }

    /// 名前から番号（getIdentifier）
    func identifier(_ name: String, defType: String?, defPackage: String?) -> UInt32 {
        var pkgName = defPackage, type = defType, entry = name
        var s = Substring(name)
        if s.hasPrefix("@") { s = s.dropFirst() }
        if let c = s.firstIndex(of: ":") { pkgName = String(s[..<c]); s = s[s.index(after: c)...] }
        if let sl = s.firstIndex(of: "/") { type = String(s[..<sl]); s = s[s.index(after: sl)...] }
        entry = String(s)
        guard let type = type else { return 0 }
        for (pid, list) in packageMap {
            for (_, p) in list where pkgName == nil || p.name == pkgName {
                guard let ti = (0..<p.typeStrings.count).first(where: { p.typeStrings.str($0) == type }) else { continue }
                let tid = ti + 1
                for t in p.types[tid] ?? [] {
                    let n = t.sparse ? 0xffff : t.entryCount
                    for eid in 0..<min(n, 0xffff) {
                        guard let off = t.entryOffset(eid) else { if t.sparse { continue } else { continue } }
                        let en = p.readEntry(t, off)
                        if p.keyStrings.str(en.key) == entry { return pid << 24 | UInt32(tid) << 16 | UInt32(eid) }
                    }
                }
            }
        }
        return 0
    }
}

// MARK: - テーマ

final class FWTheme {
    let am: FWAssetManager
    struct Item { var value: FWValue; var cookie: Int; var typeSpecFlags: UInt32 }
    var entries: [UInt32: Item] = [:]
    var typeSpecFlags: UInt32 = 0
    init(_ am: FWAssetManager) { self.am = am }

    func applyStyle(_ style: UInt32, force: Bool) -> Bool {
        guard let bag = am.getBag(style) else { return false }
        typeSpecFlags |= bag.typeSpecFlags
        for e in bag.entries {
            if !force, let old = entries[e.key], old.value.type != ResType.null || old.value.data == ResType.dataNullEmpty { continue }
            entries[e.key] = Item(value: e.value, cookie: e.cookie, typeSpecFlags: bag.typeSpecFlags)
        }
        return true
    }
    func copy(from o: FWTheme) { entries = o.entries; typeSpecFlags = o.typeSpecFlags }
    func clear() { entries = [:]; typeSpecFlags = 0 }

    /// ?attr の値（?attr の先がまた ?attr ならたどる）
    func getAttribute(_ attr: UInt32) -> FWResolved? {
        var id = attr
        var flags: UInt32 = 0
        for _ in 0..<20 {
            guard let it = entries[id] else { return nil }
            flags |= it.typeSpecFlags
            if it.value.type == ResType.attribute { id = it.value.data; continue }
            if it.value.type == ResType.null && it.value.data != ResType.dataNullEmpty { return nil }
            return FWResolved(value: it.value, cookie: it.cookie, typeSpecFlags: flags, config: FWConfig(), resid: 0)
        }
        return nil
    }
    /// 値が ?attr ならテーマで引き、@ref ならたどる
    func resolveAttributeReference(_ r: inout FWResolved) -> Bool {
        if r.value.type == ResType.attribute {
            guard let t = getAttribute(r.value.data) else { return false }
            r = FWResolved(value: t.value, cookie: t.cookie, typeSpecFlags: r.typeSpecFlags | t.typeSpecFlags, config: t.config, resid: r.resid)
        }
        am.resolveReference(&r)
        return true
    }
}

// MARK: - バイナリ XML（ResXMLTree / ResXMLParser）

final class FWXmlTree {
    let d: [UInt8]
    var strings: FWStringPool!
    var resIds: [UInt32] = []
    var firstNode = 0
    var end = 0
    init?(_ d: [UInt8]) {
        self.d = d
        guard d.count >= 8, fwU16(d, 0) == 0x0003 else { return nil }
        end = min(d.count, Int(fwU32(d, 4)))
        var o = Int(fwU16(d, 2))
        while o + 8 <= end {
            let t = fwU16(d, o), size = Int(fwU32(d, o + 4))
            if size <= 0 { break }
            if t == 0x0001 { strings = FWStringPool(d, o) }
            else if t == 0x0180 { let n = (size - 8) / 4; resIds = (0..<n).map { fwU32(d, o + 8 + $0 * 4) } }
            else if t >= 0x0100 && t <= 0x017f { firstNode = o; break }
            o += size
        }
        if strings == nil { strings = FWStringPool([0, 0, 28, 0, 28, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 0) }
    }
}

final class FWXmlParser {
    let tree: FWXmlTree
    let sourceResId: UInt32
    var cur = -1                 // 今の chunk（-1 = 始め、-2 = 終わり）
    var event: Int32 = 0         // START_DOCUMENT
    init(_ tree: FWXmlTree, sourceResId: UInt32) { self.tree = tree; self.sourceResId = sourceResId }

    static let START_DOCUMENT: Int32 = 0, END_DOCUMENT: Int32 = 1, START_TAG: Int32 = 2, END_TAG: Int32 = 3, TEXT: Int32 = 4, BAD: Int32 = -1

    /// 次の出来事（名前空間の始め・終わりは飛ばす）
    func next() -> Int32 {
        let d = tree.d
        while true {
            var o: Int
            if cur == -2 { return FWXmlParser.END_DOCUMENT }
            if cur == -1 { o = tree.firstNode } else { o = cur + Int(fwU32(d, cur + 4)) }
            if o == 0 || o + 8 > tree.end { cur = -2; event = FWXmlParser.END_DOCUMENT; return event }
            cur = o
            switch fwU16(d, o) {
            case 0x0102: event = FWXmlParser.START_TAG; return event
            case 0x0103: event = FWXmlParser.END_TAG; return event
            case 0x0104: event = FWXmlParser.TEXT; return event
            case 0x0100, 0x0101: continue
            default: continue
            }
        }
    }
    private var ext: Int { cur + Int(fwU16(tree.d, cur + 2)) }
    var lineNumber: Int32 { cur >= 0 ? Int32(bitPattern: fwU32(tree.d, cur + 8)) : -1 }
    var name: Int32 {
        guard cur >= 0, event == FWXmlParser.START_TAG || event == FWXmlParser.END_TAG else { return -1 }
        return Int32(bitPattern: fwU32(tree.d, ext + 4))
    }
    var namespace: Int32 {
        guard cur >= 0, event == FWXmlParser.START_TAG || event == FWXmlParser.END_TAG else { return -1 }
        return Int32(bitPattern: fwU32(tree.d, ext))
    }
    var text: Int32 {
        guard cur >= 0, event == FWXmlParser.TEXT else { return -1 }
        return Int32(bitPattern: fwU32(tree.d, ext))
    }
    var attributeCount: Int {
        guard cur >= 0, event == FWXmlParser.START_TAG else { return 0 }
        return Int(fwU16(tree.d, ext + 12))
    }
    private func attrAt(_ i: Int) -> Int? {
        guard i >= 0, i < attributeCount else { return nil }
        let e = ext
        return e + Int(fwU16(tree.d, e + 8)) + i * Int(fwU16(tree.d, e + 10))
    }
    func attrNamespace(_ i: Int) -> Int32 { attrAt(i).map { Int32(bitPattern: fwU32(tree.d, $0)) } ?? -1 }
    func attrName(_ i: Int) -> Int32 { attrAt(i).map { Int32(bitPattern: fwU32(tree.d, $0 + 4)) } ?? -1 }
    func attrRawValue(_ i: Int) -> Int32 { attrAt(i).map { Int32(bitPattern: fwU32(tree.d, $0 + 8)) } ?? -1 }
    func attrValue(_ i: Int) -> FWValue {
        guard let a = attrAt(i) else { return FWValue() }
        var v = FWValue(type: tree.d[a + 15], data: fwU32(tree.d, a + 16))
        if v.type == ResType.dynamicReference { v.type = ResType.reference }
        if v.type == ResType.dynamicAttribute { v.type = ResType.attribute }
        if (v.type == ResType.reference || v.type == ResType.attribute) && v.data != 0 && v.data >> 24 == 0 { v.data |= 0x7f000000 }
        return v
    }
    func attrResId(_ i: Int) -> UInt32 {
        let n = attrName(i)
        guard n >= 0, Int(n) < tree.resIds.count else { return 0 }
        var r = tree.resIds[Int(n)]
        if r != 0 && r >> 24 == 0 { r |= 0x7f000000 }
        return r
    }
    /// id・class・style の属性の番号（無ければ -1）
    private func special(_ k: Int) -> Int {
        guard cur >= 0, event == FWXmlParser.START_TAG else { return -1 }
        let v = Int(fwU16(tree.d, ext + 14 + 2 * k))
        return v == 0 ? -1 : v - 1
    }
    var idIndex: Int { special(0) }
    var classIndex: Int { special(1) }
    var styleIndex: Int { special(2) }

    func indexOfAttribute(ns: [UInt16]?, name: [UInt16]) -> Int {
        for i in 0..<attributeCount {
            guard tree.strings.string(Int(attrName(i))) == name else { continue }
            let n = attrNamespace(i)
            if ns == nil ? n < 0 : (n >= 0 && tree.strings.string(Int(n)) == ns) { return i }
        }
        return -1
    }
}

// MARK: - 属性の解決（AttributeResolution.cpp）

enum FWAttrRes {
    /// TypedArray の 1 項目の大きさ（STYLE_TYPE..STYLE_SOURCE_RESOURCE_ID）
    static let entries = 7

    static func put(_ out: inout [Int32], _ i: Int, _ r: FWResolved?, sourceResId: UInt32) {
        let b = i * entries
        guard let r = r else {
            for k in 0..<entries { out[b + k] = 0 }
            return
        }
        out[b] = Int32(r.value.type)
        out[b + 1] = Int32(bitPattern: r.value.data)
        out[b + 2] = r.cookie >= 0 ? Int32(r.cookie + 1) : -1
        out[b + 3] = Int32(bitPattern: r.resid)
        out[b + 4] = Int32(bitPattern: r.typeSpecFlags)
        out[b + 5] = Int32(r.config.density)
        out[b + 6] = Int32(bitPattern: sourceResId)
    }

    /// obtainStyledAttributes の中身: XML → style="" → defStyle → テーマ の順
    static func applyStyle(theme: FWTheme, parser: FWXmlParser?, defStyleAttr: UInt32, defStyleRes: UInt32,
                           attrs: [UInt32], out: inout [Int32], indices: inout [Int32]) {
        let am = theme.am
        var defStyle = defStyleRes
        var defFlags: UInt32 = 0
        if defStyleAttr != 0, let v = theme.getAttribute(defStyleAttr), v.value.type == ResType.reference {
            defStyle = v.value.data; defFlags = v.typeSpecFlags
        }
        var styleRes: UInt32 = 0
        var styleFlags: UInt32 = 0
        if let p = parser, p.styleIndex >= 0 {
            var r = FWResolved(value: p.attrValue(p.styleIndex), cookie: -1, typeSpecFlags: 0, config: FWConfig(), resid: 0)
            if r.value.type == ResType.attribute, let t = theme.getAttribute(r.value.data) { r.value = t.value; styleFlags = t.typeSpecFlags }
            if r.value.type == ResType.reference { styleRes = r.value.data }
        }
        let defBag = defStyle != 0 ? am.getBag(defStyle) : nil
        let xmlBag = styleRes != 0 ? am.getBag(styleRes) : nil
        // XML の属性: 属性の番号 → 何番目
        var xmlIndex: [UInt32: Int] = [:]
        if let p = parser { for i in 0..<p.attributeCount { let r = p.attrResId(i); if r != 0 { xmlIndex[r] = i } } }
        var n = 0
        for (ii, attr) in attrs.enumerated() {
            var r = FWResolved(value: FWValue(), cookie: -1, typeSpecFlags: 0, config: FWConfig(), resid: 0)
            var source: UInt32 = 0
            if let p = parser, let xi = xmlIndex[attr] {
                r.value = p.attrValue(xi); source = p.sourceResId
            }
            if r.value.type == ResType.null && r.value.data != ResType.dataNullEmpty {
                if let e = xmlBag?.find(attr) {
                    r.value = e.value; r.cookie = e.cookie; r.typeSpecFlags = styleFlags | (xmlBag?.typeSpecFlags ?? 0); source = e.style
                } else if let e = defBag?.find(attr) {
                    r.value = e.value; r.cookie = e.cookie; r.typeSpecFlags = defFlags | (defBag?.typeSpecFlags ?? 0); source = e.style
                }
            }
            if r.value.type != ResType.null {
                _ = theme.resolveAttributeReference(&r)
            } else if r.value.data != ResType.dataNullEmpty, var t = theme.getAttribute(attr) {
                am.resolveReference(&t)
                r = t
            }
            if r.value.type == ResType.reference && r.value.data == 0 {
                r.value = FWValue(); r.cookie = -1
            }
            put(&out, ii, r, sourceResId: source)
            if r.value.type != ResType.null || r.value.data == ResType.dataNullEmpty {
                n += 1
                if n < indices.count { indices[n] = Int32(ii) }
            }
        }
        if !indices.isEmpty { indices[0] = Int32(n) }
    }

    /// Theme.resolveAttributes（値を与えて ?attr を解く）
    static func resolveAttrs(theme: FWTheme, defStyleAttr: UInt32, defStyleRes: UInt32, srcValues: [Int32]?,
                             attrs: [UInt32], out: inout [Int32], indices: inout [Int32]) -> Bool {
        let am = theme.am
        var defStyle = defStyleRes
        var defFlags: UInt32 = 0
        if defStyleAttr != 0, let v = theme.getAttribute(defStyleAttr), v.value.type == ResType.reference {
            defStyle = v.value.data; defFlags = v.typeSpecFlags
        }
        let defBag = defStyle != 0 ? am.getBag(defStyle) : nil
        var n = 0
        for (ii, attr) in attrs.enumerated() {
            var r = FWResolved(value: FWValue(), cookie: -1, typeSpecFlags: 0, config: FWConfig(), resid: 0)
            var source: UInt32 = 0
            if let sv = srcValues, ii < sv.count, sv[ii] != 0 {
                r.value = FWValue(type: ResType.attribute, data: UInt32(bitPattern: sv[ii]))
            }
            if r.value.type == ResType.null && r.value.data != ResType.dataNullEmpty, let e = defBag?.find(attr) {
                r.value = e.value; r.cookie = e.cookie; r.typeSpecFlags = defFlags | (defBag?.typeSpecFlags ?? 0); source = e.style
            }
            if r.value.type != ResType.null {
                _ = theme.resolveAttributeReference(&r)
            } else if r.value.data != ResType.dataNullEmpty, var t = theme.getAttribute(attr) {
                am.resolveReference(&t); r = t
            }
            if r.value.type == ResType.reference && r.value.data == 0 { r.value = FWValue(); r.cookie = -1 }
            put(&out, ii, r, sourceResId: source)
            if r.value.type != ResType.null || r.value.data == ResType.dataNullEmpty {
                n += 1
                if n < indices.count { indices[n] = Int32(ii) }
            }
        }
        if !indices.isEmpty { indices[0] = Int32(n) }
        return true
    }

    /// Resources.obtainAttributes（テーマなし。XML の値だけ、参照はたどる）
    static func retrieveAttributes(am: FWAssetManager, parser: FWXmlParser, attrs: [UInt32], out: inout [Int32], indices: inout [Int32]) -> Bool {
        var xmlIndex: [UInt32: Int] = [:]
        for i in 0..<parser.attributeCount { let r = parser.attrResId(i); if r != 0 { xmlIndex[r] = i } }
        var n = 0
        for (ii, attr) in attrs.enumerated() {
            var r = FWResolved(value: FWValue(), cookie: -1, typeSpecFlags: 0, config: FWConfig(), resid: 0)
            if let xi = xmlIndex[attr] { r.value = parser.attrValue(xi) }
            if r.value.type != ResType.null { am.resolveReference(&r) }
            if r.value.type == ResType.reference && r.value.data == 0 { r.value = FWValue(); r.cookie = -1 }
            put(&out, ii, r, sourceResId: parser.sourceResId)
            if r.value.type != ResType.null || r.value.data == ResType.dataNullEmpty {
                n += 1
                if n < indices.count { indices[n] = Int32(ii) }
            }
        }
        if !indices.isEmpty { indices[0] = Int32(n) }
        return true
    }
}
