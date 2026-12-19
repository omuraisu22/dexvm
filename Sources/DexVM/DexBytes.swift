// DexBytes.swift — dex の中身のバイト列（全部をメモリに持つ形と、使う所だけ読む形）
//
// 本物モードの大きな dex（framework.jar の classes*.dex など。合わせて 70MB ほど）を、全部ではなく
// 使う所（64KB ずつ）だけ iPad の側から読む。読んだ所は合計の上限（pageCap）まで覚えておき、
// 超えたら、しばらく使っていない所から捨てる（もう一度要れば読み直す）。
// dex の中身は書き換えないので、捨てても読み直せば同じ。
// 読めなかった時は、数回やり直す。それでも読めなければ、0 を返すなどごまかさずに止める（壊れた dex で動き続けない）。

public final class DexBytes {
    public let count: Int
    /// 全部を持つ形の中身（使う所だけ読む形では空）
    private let mem: [UInt8]
    /// 使う所だけ読む形の読み手（場所, 長さ）→ 中身
    private let fetch: ((Int, Int) -> [UInt8]?)?
    private var pages: [[UInt8]] = []
    private var used: [Bool] = []
    public var paged: Bool { fetch != nil }

    static let pageShift = 16
    static let pageSize = 1 << pageShift
    /// 使う所だけ読む形にする大きさ（これより小さい dex は全部持つ）
    public static let pagedMin = 1 << 20
    /// 読んだ所を覚えておく合計の上限（Go 版では少なめにする）
    nonisolated(unsafe) public static var pageCap = 24 << 20
    /// 数え: 今覚えている合計・読んだ回数・捨てた回数
    nonisolated(unsafe) public static var resident = 0
    nonisolated(unsafe) public static var reads = 0
    nonisolated(unsafe) public static var drops = 0
    nonisolated(unsafe) public static var readBytes = 0
    /// 覚えている所の輪（時計の針で、使った印の無いものから捨てる）
    private struct Slot { unowned let owner: DexBytes; let page: Int }
    nonisolated(unsafe) private static var ring: [Slot] = []
    nonisolated(unsafe) private static var hand = 0

    public init(_ bytes: [UInt8]) {
        mem = bytes; count = bytes.count; fetch = nil
    }

    public init(count: Int, fetch: @escaping (Int, Int) -> [UInt8]?) {
        mem = []; self.count = count; self.fetch = fetch
        let n = (count + DexBytes.pageSize - 1) >> DexBytes.pageShift
        pages = [[UInt8]](repeating: [], count: n)
        used = [Bool](repeating: false, count: n)
    }

    deinit {
        guard fetch != nil else { return }
        let me = ObjectIdentifier(self)
        var kept: [Slot] = []
        for s in DexBytes.ring {
            if ObjectIdentifier(s.owner) == me { DexBytes.resident -= pages[s.page].count } else { kept.append(s) }
        }
        DexBytes.ring = kept
        DexBytes.hand = 0
    }

    @inline(__always) public subscript(_ i: Int) -> UInt8 {
        if fetch == nil { return mem[i] }
        let p = i >> DexBytes.pageShift
        if pages[p].isEmpty { load(p) }
        used[p] = true
        return pages[p][i & (DexBytes.pageSize - 1)]
    }

    /// o から n バイトが ASCII だけなら、その文字列（そうでなければ nil）。コピーを作らずに一度で読む（クラスの名前を読む所が速くなる）
    public func asciiString(_ o: Int, _ n: Int) -> String? {
        @inline(__always) func make(_ b: UnsafeBufferPointer<UInt8>) -> String? {
            for x in b where x >= 0x80 { return nil }
            return String(decoding: b, as: UTF8.self)
        }
        if fetch == nil { return mem.withUnsafeBufferPointer { make(UnsafeBufferPointer(rebasing: $0[o..<(o + n)])) } }
        let p = o >> DexBytes.pageShift, k = o & (DexBytes.pageSize - 1)
        if k + n > DexBytes.pageSize { return self[o..<(o + n)].withUnsafeBufferPointer { make($0) } }
        if pages[p].isEmpty { load(p) }
        used[p] = true
        return pages[p].withUnsafeBufferPointer { make(UnsafeBufferPointer(rebasing: $0[k..<(k + n)])) }
    }

    /// 2 バイト・4 バイト（小さい方が先）。同じ所の中なら 1 回で引く
    @inline(__always) public func u2(_ o: Int) -> Int {
        if fetch == nil { return Int(mem[o]) | Int(mem[o + 1]) << 8 }
        let p = o >> DexBytes.pageShift, k = o & (DexBytes.pageSize - 1)
        if k + 2 > DexBytes.pageSize { return Int(self[o]) | Int(self[o + 1]) << 8 }
        if pages[p].isEmpty { load(p) }
        used[p] = true
        return pages[p].withUnsafeBufferPointer { Int($0[k]) | Int($0[k + 1]) << 8 }
    }
    @inline(__always) public func u4(_ o: Int) -> Int {
        if fetch == nil { return Int(mem[o]) | Int(mem[o + 1]) << 8 | Int(mem[o + 2]) << 16 | Int(mem[o + 3]) << 24 }
        let p = o >> DexBytes.pageShift, k = o & (DexBytes.pageSize - 1)
        if k + 4 > DexBytes.pageSize { return Int(self[o]) | Int(self[o + 1]) << 8 | Int(self[o + 2]) << 16 | Int(self[o + 3]) << 24 }
        if pages[p].isEmpty { load(p) }
        used[p] = true
        return pages[p].withUnsafeBufferPointer { Int($0[k]) | Int($0[k + 1]) << 8 | Int($0[k + 2]) << 16 | Int($0[k + 3]) << 24 }
    }

    /// 一部を写す
    public subscript(_ r: Range<Int>) -> [UInt8] {
        if fetch == nil { return Array(mem[r]) }
        var out: [UInt8] = []
        out.reserveCapacity(r.count)
        var i = r.lowerBound
        while i < r.upperBound {
            let p = i >> DexBytes.pageShift, k = i & (DexBytes.pageSize - 1)
            if pages[p].isEmpty { load(p) }
            used[p] = true
            let n = min(DexBytes.pageSize - k, r.upperBound - i)
            out.append(contentsOf: pages[p][k..<(k + n)])
            i += n
        }
        return out
    }

    /// 1 つの所を読む（読めなければ 3 回まで読み直し、それでもだめなら止める）
    private func load(_ p: Int) {
        let off = p << DexBytes.pageShift
        let len = min(DexBytes.pageSize, count - off)
        var got: [UInt8]? = nil
        for _ in 0..<3 {
            if let b = fetch!(off, len), b.count == len { got = b; break }
        }
        guard let b = got else {
            fatalError("[dexvm] dex の一部（\(off) から \(len) バイト）を iPad の側から読めませんでした。続けると壊れた中身で動くので止めます")
        }
        DexBytes.makeRoom(len)
        pages[p] = b
        DexBytes.resident += len
        DexBytes.reads += 1
        DexBytes.readBytes += len
        DexBytes.ring.append(Slot(owner: self, page: p))
    }

    private func drop(_ p: Int) {
        DexBytes.resident -= pages[p].count
        pages[p] = []
        used[p] = false
        DexBytes.drops += 1
    }

    /// 上限を超えるなら、使った印の無いものから捨てる（印があれば消して次へ。時計の針のやり方）
    private static func makeRoom(_ need: Int) {
        var spins = 0
        while resident + need > pageCap, !ring.isEmpty, spins < ring.count * 2 + 2 {
            if hand >= ring.count { hand = 0 }
            let s = ring[hand]
            if s.owner.used[s.page] {
                s.owner.used[s.page] = false
                hand += 1
                spins += 1
            } else {
                s.owner.drop(s.page)
                ring.remove(at: hand)
            }
        }
    }

    /// ログ用
    public static func statsLine() -> String {
        "[mem] dex の使う所だけ読む分: 今 \(resident >> 20) MB（上限 \(pageCap >> 20) MB）・読んだ \(reads) 回 \(readBytes >> 20) MB・捨てた \(drops) 回"
    }
}
