// GuestMem.swift — ARM64 のネイティブ部品（.so）が見るメモリ
// 1MB ずつの塊を、使う時に作る（場所が動かないので、塊の中を指すポインタはずっと使える）。
// 番地 0〜0x10000 は使わない（null を読んだら分かるように）。

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif

struct GuestFault: Error, CustomStringConvertible {
    let addr: UInt64
    let what: String
    var description: String { "メモリの外を触った: 0x" + String(addr, radix: 16) + "（" + what + "）" }
}

final class GuestMem {
    static let chunkBits: UInt64 = 20
    static let chunkSize = 1 << 20
    static let chunkCount = 8192          // 8GB 分の番地
    let chunks: UnsafeMutablePointer<UnsafeMutableRawPointer?>

    /// 次に場所を取る所（ライブラリ・mmap・スタック）
    var mapTop: UInt64 = 0x0100_0000
    /// 取った場所（始め → 長さ）。munmap で使う
    var regions: [UInt64: UInt64] = [:]

    init() {
        chunks = .allocate(capacity: GuestMem.chunkCount)
        chunks.initialize(repeating: nil, count: GuestMem.chunkCount)
    }

    /// [start, start+len) を使えるようにする（中身は 0）
    func map(_ start: UInt64, _ len: UInt64) {
        if len == 0 { return }
        let a = Int(start >> GuestMem.chunkBits), b = Int((start + len - 1) >> GuestMem.chunkBits)
        precondition(b < GuestMem.chunkCount, "guest memory exhausted")
        for i in a...b where chunks[i] == nil {
            chunks[i] = calloc(GuestMem.chunkSize, 1)
        }
    }

    /// 空いている所を取る（ページ 4KB 合わせ）
    func reserve(_ len: UInt64, align: UInt64 = 0x1000) -> UInt64 {
        var s = (mapTop + align - 1) & ~(align - 1)
        if s < 0x0100_0000 { s = 0x0100_0000 }
        let l = (len + 0xfff) & ~0xfff
        mapTop = s + l + 0x1000   // 次との間に 1 ページ空ける
        map(s, l)
        regions[s] = l
        return s
    }

    func release(_ start: UInt64, _ len: UInt64) {
        // 塊は返さない（ほかの物と同じ塊にあるかもしれない）。中身だけ 0 にする
        regions[start] = nil
        _ = len
    }

    @inline(__always) func ptr(_ a: UInt64, _ n: Int) throws -> UnsafeMutableRawPointer {
        let ci = Int(truncatingIfNeeded: a >> GuestMem.chunkBits)
        let off = Int(truncatingIfNeeded: a & UInt64(GuestMem.chunkSize - 1))
        if ci < GuestMem.chunkCount, off + n <= GuestMem.chunkSize, let c = chunks[ci] { return c + off }
        throw GuestFault(addr: a, what: "\(n) バイト")
    }
    @inline(__always) func has(_ a: UInt64) -> Bool {
        let ci = Int(truncatingIfNeeded: a >> GuestMem.chunkBits)
        return ci < GuestMem.chunkCount && chunks[ci] != nil
    }
    /// 塊の境目をまたぐかもしれない読み書き（1 バイトずつ）
    func crosses(_ a: UInt64, _ n: Int) -> Bool {
        Int(truncatingIfNeeded: a & UInt64(GuestMem.chunkSize - 1)) + n > GuestMem.chunkSize
    }

    @inline(__always) func r8(_ a: UInt64) throws -> UInt8 { try ptr(a, 1).load(as: UInt8.self) }
    @inline(__always) func r16(_ a: UInt64) throws -> UInt16 {
        if crosses(a, 2) { return UInt16(try r8(a)) | UInt16(try r8(a + 1)) << 8 }
        return try ptr(a, 2).loadUnaligned(as: UInt16.self)
    }
    @inline(__always) func r32(_ a: UInt64) throws -> UInt32 {
        if crosses(a, 4) { return UInt32(try r16(a)) | UInt32(try r16(a + 2)) << 16 }
        return try ptr(a, 4).loadUnaligned(as: UInt32.self)
    }
    @inline(__always) func r64(_ a: UInt64) throws -> UInt64 {
        if crosses(a, 8) { return UInt64(try r32(a)) | UInt64(try r32(a + 4)) << 32 }
        return try ptr(a, 8).loadUnaligned(as: UInt64.self)
    }
    @inline(__always) func w8(_ a: UInt64, _ v: UInt8) throws { try ptr(a, 1).storeBytes(of: v, as: UInt8.self) }
    @inline(__always) func w16(_ a: UInt64, _ v: UInt16) throws {
        if crosses(a, 2) { try w8(a, UInt8(truncatingIfNeeded: v)); try w8(a + 1, UInt8(truncatingIfNeeded: v >> 8)); return }
        try ptr(a, 2).storeBytes(of: v, toByteOffset: 0, as: UInt16.self)
    }
    @inline(__always) func w32(_ a: UInt64, _ v: UInt32) throws {
        if crosses(a, 4) { try w16(a, UInt16(truncatingIfNeeded: v)); try w16(a + 2, UInt16(truncatingIfNeeded: v >> 16)); return }
        try ptr(a, 4).storeBytes(of: v, toByteOffset: 0, as: UInt32.self)
    }
    @inline(__always) func w64(_ a: UInt64, _ v: UInt64) throws {
        if crosses(a, 8) { try w32(a, UInt32(truncatingIfNeeded: v)); try w32(a + 4, UInt32(truncatingIfNeeded: v >> 32)); return }
        try ptr(a, 8).storeBytes(of: v, toByteOffset: 0, as: UInt64.self)
    }
    /// n バイト（1・2・4・8）を読む（0 で広げる）
    @inline(__always) func rN(_ a: UInt64, _ n: Int) throws -> UInt64 {
        switch n {
        case 1: return UInt64(try r8(a))
        case 2: return UInt64(try r16(a))
        case 4: return UInt64(try r32(a))
        default: return try r64(a)
        }
    }
    @inline(__always) func wN(_ a: UInt64, _ n: Int, _ v: UInt64) throws {
        switch n {
        case 1: try w8(a, UInt8(truncatingIfNeeded: v))
        case 2: try w16(a, UInt16(truncatingIfNeeded: v))
        case 4: try w32(a, UInt32(truncatingIfNeeded: v))
        default: try w64(a, v)
        }
    }

    // まとめて
    func read(_ a: UInt64, _ n: Int) throws -> [UInt8] {
        var out = [UInt8](repeating: 0, count: n)
        try out.withUnsafeMutableBytes { try copyOut(a, $0.baseAddress!, n) }
        return out
    }
    func copyOut(_ a: UInt64, _ dst: UnsafeMutableRawPointer, _ n: Int) throws {
        var done = 0
        while done < n {
            let cur = a + UInt64(done)
            let off = Int(cur & UInt64(GuestMem.chunkSize - 1))
            let k = min(n - done, GuestMem.chunkSize - off)
            let p = try ptr(cur, k)
            (dst + done).copyMemory(from: p, byteCount: k)
            done += k
        }
    }
    func write(_ a: UInt64, _ bytes: [UInt8]) throws {
        try bytes.withUnsafeBytes { if let b = $0.baseAddress { try copyIn(a, b, bytes.count) } }
    }
    func copyIn(_ a: UInt64, _ src: UnsafeRawPointer, _ n: Int) throws {
        var done = 0
        while done < n {
            let cur = a + UInt64(done)
            let off = Int(cur & UInt64(GuestMem.chunkSize - 1))
            let k = min(n - done, GuestMem.chunkSize - off)
            let p = try ptr(cur, k)
            p.copyMemory(from: src + done, byteCount: k)
            done += k
        }
    }
    func fill(_ a: UInt64, _ v: UInt8, _ n: Int) throws {
        var done = 0
        while done < n {
            let cur = a + UInt64(done)
            let off = Int(cur & UInt64(GuestMem.chunkSize - 1))
            let k = min(n - done, GuestMem.chunkSize - off)
            memset(try ptr(cur, k), Int32(v), k)
            done += k
        }
    }
    func move(_ dst: UInt64, _ src: UInt64, _ n: Int) throws {
        if n <= 0 { return }
        if !crosses(dst, n) && !crosses(src, n) {
            memmove(try ptr(dst, n), try ptr(src, n), n); return
        }
        let tmp = try read(src, n); try write(dst, tmp)
    }
    /// 0 で終わる文字列（バイトのまま）
    func cbytes(_ a: UInt64, max: Int = 1 << 24) throws -> [UInt8] {
        var out: [UInt8] = []
        var p = a
        while out.count < max {
            let b = try r8(p)
            if b == 0 { break }
            out.append(b); p += 1
        }
        return out
    }
    func cstr(_ a: UInt64) throws -> String { String(decoding: try cbytes(a), as: UTF8.self) }
    func strlen(_ a: UInt64) throws -> Int {
        var n = 0
        while try r8(a + UInt64(n)) != 0 { n += 1 }
        return n
    }
}
