// Resources.swift — Android の「バイナリ XML」（AndroidManifest.xml・レイアウト）と resources.arsc（文字・色・寸法の表）を読む

@inline(__always) private func rd2(_ d: [UInt8], _ o: Int) -> Int { Int(d[o]) | Int(d[o + 1]) << 8 }
@inline(__always) private func rd4(_ d: [UInt8], _ o: Int) -> Int {
    Int(d[o]) | Int(d[o + 1]) << 8 | Int(d[o + 2]) << 16 | Int(d[o + 3]) << 24
}
@inline(__always) private func rd4u(_ d: [UInt8], _ o: Int) -> UInt32 {
    UInt32(d[o]) | UInt32(d[o + 1]) << 8 | UInt32(d[o + 2]) << 16 | UInt32(d[o + 3]) << 24
}

/// 文字列の表（ResStringPool）
struct StringPool {
    var strings: [String] = []
    init() {}
    init(_ d: [UInt8], _ off: Int) {
        let count = rd4(d, off + 8)
        let flags = rd4(d, off + 16)
        let start = off + rd4(d, off + 20)
        let utf8 = flags & 0x100 != 0
        strings.reserveCapacity(count)
        for i in 0..<count {
            var p = start + rd4(d, off + 28 + i * 4)
            if utf8 {
                // UTF-16 での長さ（読み飛ばす）→ UTF-8 での長さ → 中身
                if d[p] & 0x80 != 0 { p += 2 } else { p += 1 }
                var n = Int(d[p])
                if n & 0x80 != 0 { n = (n & 0x7f) << 8 | Int(d[p + 1]); p += 2 } else { p += 1 }
                strings.append(String(decoding: d[p..<(p + n)], as: UTF8.self))
            } else {
                var n = rd2(d, p)
                if n & 0x8000 != 0 { n = (n & 0x7fff) << 16 | rd2(d, p + 2); p += 4 } else { p += 2 }
                var u: [UInt16] = []
                u.reserveCapacity(n)
                for k in 0..<n { u.append(UInt16(rd2(d, p + k * 2))) }
                strings.append(String(decoding: u, as: UTF16.self))
            }
        }
    }
    subscript(_ i: Int) -> String? { i >= 0 && i < strings.count ? strings[i] : nil }
}

/// 値（Res_value）
public enum ResValue: CustomStringConvertible {
    case null
    case ref(UInt32)          // @xxx
    case attr(UInt32)         // ?xxx
    case string(String)
    case float(Float)
    case dimen(Float, Int)    // 値と単位（0 px, 1 dp, 2 sp, 3 pt, 4 in, 5 mm）
    case fraction(Float)
    case int(Int32)
    case bool(Bool)
    case color(UInt32)

    static func make(type: UInt8, data: UInt32, str: (Int) -> String?) -> ResValue {
        switch type {
        case 0x00: return .null
        case 0x01: return .ref(data)
        case 0x02: return .attr(data)
        case 0x03: return .string(str(Int(data)) ?? "")
        case 0x04: return .float(Float(bitPattern: data))
        case 0x05: return .dimen(complexToFloat(data), Int(data & 0xf))
        case 0x06: return .fraction(complexToFloat(data))
        case 0x10, 0x11: return .int(Int32(bitPattern: data))
        case 0x12: return .bool(data != 0)
        case 0x1c...0x1f: return .color(data)
        default: return .int(Int32(bitPattern: data))
        }
    }

    static func complexToFloat(_ c: UInt32) -> Float {
        let mults: [Float] = [1.0 / 256, 1.0 / 32768, 1.0 / 8388608, 1.0 / 2147483648]
        let mant = Float(Int32(bitPattern: c & 0xffff_ff00))
        return mant * mults[Int((c >> 4) & 3)]
    }

    public var description: String {
        switch self {
        case .null: return "null"
        case .ref(let r): return "@0x" + String(r, radix: 16)
        case .attr(let r): return "?0x" + String(r, radix: 16)
        case .string(let s): return s
        case .float(let f): return "\(f)"
        case .dimen(let f, let u): return "\(f)" + ["px", "dp", "sp", "pt", "in", "mm"][min(u, 5)]
        case .fraction(let f): return "\(f)%"
        case .int(let i): return "\(i)"
        case .bool(let b): return b ? "true" : "false"
        case .color(let c): return "#" + String(c, radix: 16)
        }
    }
}

/// バイナリ XML の要素
public final class XmlElement {
    public let name: String
    public var attrs: [(ns: String, name: String, value: ResValue, id: UInt32)] = []
    public var children: [XmlElement] = []
    /// 中の文字（<item>文字</item> のようなもの）
    public var text: String? = nil
    init(name: String) { self.name = name }

    /// android:xxx の値
    public func attr(_ n: String) -> ResValue? {
        for a in attrs where a.name == n { return a.value }
        return nil
    }
}

public enum BinaryXml {
    public static func parse(_ d: [UInt8]) throws -> XmlElement {
        guard d.count >= 8, rd2(d, 0) == 0x0003 else { throw ApkError("バイナリ XML ではありません") }
        var pool = StringPool()
        var o = rd2(d, 2)
        var stack: [XmlElement] = []
        var root: XmlElement?
        var resMap: [UInt32] = []
        while o + 8 <= d.count {
            let type = rd2(d, o), hsize = rd2(d, o + 2), size = rd4(d, o + 4)
            if size <= 0 { break }
            switch type {
            case 0x0001: pool = StringPool(d, o)
            case 0x0180:
                // 属性の名前（文字の番号）→ android:xxx などの番号
                resMap = (0..<(size - hsize) / 4).map { rd4u(d, o + hsize + $0 * 4) }
            case 0x0104:
                if let el = stack.last, let t = pool[rd4(d, o + hsize)] { el.text = (el.text ?? "") + t }
            case 0x0102:
                let x = o + hsize
                let name = pool[rd4(d, x + 4)] ?? "?"
                let attrStart = rd2(d, x + 8), attrSize = rd2(d, x + 10), count = rd2(d, x + 12)
                let el = XmlElement(name: name)
                for i in 0..<count {
                    let a = x + attrStart + i * attrSize
                    let nsIdx = rd4(d, a), nameIdx = rd4(d, a + 4), rawIdx = rd4(d, a + 8)
                    let dtype = d[a + 15]
                    let data = rd4u(d, a + 16)
                    var v = ResValue.make(type: dtype, data: data) { pool[$0] }
                    if dtype == 0x03, let raw = pool[rawIdx] { v = .string(raw) }
                    el.attrs.append((ns: UInt32(truncatingIfNeeded: nsIdx) == 0xffff_ffff ? "" : (pool[nsIdx] ?? ""),
                                     name: pool[nameIdx] ?? "", value: v, id: nameIdx >= 0 && nameIdx < resMap.count ? resMap[nameIdx] : 0))
                }
                if let p = stack.last { p.children.append(el) } else { root = el }
                stack.append(el)
            case 0x0103:
                _ = stack.popLast()
            default: break
            }
            o += size
        }
        guard let r = root else { throw ApkError("XML が空です") }
        return r
    }
}

/// resources.arsc
public final class ResourceTable {
    public var packageId = 0x7f
    public var packageName = ""
    /// 番号 → 値（いちばん普通の設定のもの）
    public var values: [UInt32: ResValue] = [:]
    /// 番号 → 名前（"string/app_name" など）
    public var names: [UInt32: String] = [:]
    /// style などの「中身が表になっているもの」: 番号 → (名前の番号 → 値)
    public var bags: [UInt32: [(UInt32, ResValue)]] = [:]
    /// style の親（parent）
    public var parents: [UInt32: UInt32] = [:]
    /// 番号 → 選んだ設定の画面の細かさ（dpi。0 = 指定なし）。画像の大きさを dp にするのに使う
    public var densities: [UInt32: Int] = [:]

    public init(_ d: [UInt8]) throws {
        guard d.count >= 12, rd2(d, 0) == 0x0002 else { throw ApkError("resources.arsc ではありません") }
        var global = StringPool()
        var o = rd2(d, 2)
        while o + 8 <= d.count {
            let type = rd2(d, o), size = rd4(d, o + 4)
            if size <= 0 { break }
            if type == 0x0001 { global = StringPool(d, o) }
            else if type == 0x0200 { readPackage(d, o, global) }
            o += size
        }
    }

    private func readPackage(_ d: [UInt8], _ off: Int, _ global: StringPool) {
        let hsize = rd2(d, off + 2), size = rd4(d, off + 4)
        packageId = rd4(d, off + 8)
        var nameU: [UInt16] = []
        for i in 0..<128 { let c = rd2(d, off + 12 + i * 2); if c == 0 { break }; nameU.append(UInt16(c)) }
        packageName = String(decoding: nameU, as: UTF16.self)
        let typeStrings = StringPool(d, off + rd4(d, off + 268))
        let keyStrings = StringPool(d, off + rd4(d, off + 276))
        var o = off + hsize
        // 設定（言語・画面の細かさ・夜モードなど）ごとに点数をつけて、いちばん合うものを使う
        var best: [UInt32: Int] = [:]
        while o + 8 < off + size {
            let type = rd2(d, o), h = rd2(d, o + 2), sz = rd4(d, o + 4)
            if sz <= 0 { break }
            if type == 0x0201 {
                let typeId = Int(d[o + 8])
                let flags = d[o + 9]
                let entryCount = rd4(d, o + 12), entriesStart = rd4(d, o + 16)
                let score = ResourceTable.score(d, o + 20, o + h)
                let typeName = typeStrings[typeId - 1] ?? "?"
                var list: [(Int, Int)] = []
                if flags & 0x01 != 0 {   // まばらな表
                    for i in 0..<entryCount {
                        let p = o + h + i * 4
                        list.append((rd2(d, p), rd2(d, p + 2) * 4))
                    }
                } else {
                    for i in 0..<entryCount {
                        let v = rd4u(d, o + h + i * 4)
                        if v != 0xffff_ffff { list.append((i, Int(v))) }
                    }
                }
                for (idx, eoff) in list {
                    let e = o + entriesStart + eoff
                    let eflags = rd2(d, e + 2)
                    let key = keyStrings[rd4(d, e + 4)] ?? "?"
                    let id = UInt32(packageId) << 24 | UInt32(typeId) << 16 | UInt32(idx)
                    if score < -100_000 { continue }
                    if let old = best[id], old >= score { continue }
                    best[id] = score
                    densities[id] = rd2(d, o + 20 + 14)
                    names[id] = typeName + "/" + key
                    if eflags & 0x0001 != 0 {
                        let count = rd4(d, e + 12)
                        var bag: [(UInt32, ResValue)] = []
                        for k in 0..<count {
                            let m = e + 16 + k * 12
                            bag.append((rd4u(d, m), ResValue.make(type: d[m + 7], data: rd4u(d, m + 8)) { global[$0] }))
                        }
                        bags[id] = bag
                        let par = rd4u(d, e + 8)
                        if par != 0 { parents[id] = par }
                        values[id] = .null
                    } else {
                        values[id] = ResValue.make(type: d[e + 8 + 3], data: rd4u(d, e + 8 + 4)) { global[$0] }
                    }
                }
            }
            o += sz
        }
    }

    /// この端末（日本語・xhdpi＝2 倍・縦・昼・Android 17・幅 400dp くらい）にどれくらい合うか。合わないものはとても小さい数
    static func score(_ d: [UInt8], _ c: Int, _ end: Int) -> Int {
        let size = rd4(d, c)
        func u8(_ k: Int) -> Int { k < size && c + k < end ? Int(d[c + k]) : 0 }
        func u16(_ k: Int) -> Int { u8(k) | u8(k + 1) << 8 }
        let ng = -1_000_000
        var s = 0
        if u16(4) != 0 || u16(6) != 0 { return ng }                       // mcc・mnc（携帯会社）
        let l0 = u8(8), l1 = u8(9)
        if l0 != 0 {
            if l0 == 0x6a && l1 == 0x61 { s += 10_000 } else { return ng }   // "ja" だけ使う
            if u16(10) != 0 { s -= 10 }                                      // 国まで指定（ja-JP など）は少しだけ下げる
        }
        let orient = u8(12)
        if orient == 2 { return ng }                                        // 横向き
        if orient == 1 { s += 5 }
        let density = u16(14)
        switch density {
        case 0: s += 0
        case 0xfffe: s += 300                                               // anydpi（ベクター）
        case 0xffff: s -= 500                                               // nodpi は使えるが最後に
        default: s += density >= 320 ? 200 - (density - 320) / 4 : 200 - (320 - density)   // 2 倍にいちばん近いもの（大きい方を少し優先）
        }
        let sdk = u16(24)
        if sdk > 37 { return ng }
        s += sdk / 4
        let uiMode = u8(29)
        if uiMode & 0x30 == 0x20 { return ng }                              // 夜モード
        if uiMode & 0x0f > 1 { return ng }                                  // テレビ・車など
        let sw = u16(30), w = u16(32), hgt = u16(34)
        if sw > 400 || w > 400 || hgt > 800 { return ng }
        s += (sw + w) / 50
        if u8(28) & 0x0f > 2 { return ng }                                  // 大きな画面向け
        return s
    }

    /// 参照（@xxx）をたどって最後の値にする
    public func resolve(_ v: ResValue) -> ResValue {
        var v = v
        var n = 0
        while case .ref(let id) = v, n < 8, let next = values[id] { v = next; n += 1 }
        return v
    }

    /// テーマ（style）の中の値を、親をたどって探す。attrs は探す attr の番号（先に見つかったもの）
    public func themeValue(_ theme: UInt32, _ attrs: [UInt32], defaults: Bool = true) -> ResValue? {
        var t: UInt32? = theme
        var n = 0
        while let cur = t, n < 32 {
            if let bag = bags[cur] {
                for a in attrs { if let hit = bag.first(where: { $0.0 == a }) { return hit.1 } }
            }
            t = parents[cur]; n += 1
            // 親を書かないときは名前の「.」の前が親（Theme.Mat.Dark → Theme.Mat）
            if t == nil, let nm = names[cur], let dot = nm.lastIndex(of: "."), nm.hasPrefix("style/") { t = id(named: String(nm[..<dot])) }
        }
        // Android 本体のテーマ（APK に入っていない）の値の一部
        if defaults { for a in attrs { if let d = ResourceTable.frameworkThemeDefaults[a] { return d } } }
        return nil
    }

    static let frameworkThemeDefaults: [UInt32: ResValue] = [
        0x010102eb: .dimen(56, 1),          // actionBarSize
        0x0101004d: .dimen(64, 1),          // listPreferredItemHeight
        0x01010386: .dimen(48, 1),          // listPreferredItemHeightSmall
        0x01010387: .dimen(72, 1),          // listPreferredItemHeightLarge
        0x010103b6: .dimen(16, 1),          // listPreferredItemPaddingLeft
        0x010103b7: .dimen(16, 1),          // listPreferredItemPaddingRight
    ]

    public func id(named: String) -> UInt32? {
        names.first(where: { $0.value == named })?.key
    }
}
