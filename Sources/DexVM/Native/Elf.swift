// Elf.swift — ARM64 の .so を読み込む（自前のリンカー）

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif

final class ElfImage {
    let name: String
    var base: UInt64 = 0
    var size: UInt64 = 0
    var exports: [String: UInt64] = [:]
    var needed: [String] = []
    var initArray: [UInt64] = []
    var finiArray: [UInt64] = []
    var phdr: UInt64 = 0
    var phnum = 0
    var nameAddr: UInt64 = 0
    var ehFrameHdr: UInt64 = 0
    init(name: String) { self.name = name }
}

struct ElfError: Error, CustomStringConvertible { let description: String }

extension NativeRuntime {
    /// 名前（libfoo.so）でライブラリの中身を探す: APK の lib/arm64-v8a → 無ければ nil
    func findLibraryBytes(_ name: String) -> [UInt8]? {
        if let b = libraryProvider?(name) { return b }
        return nil
    }

    /// .so を読み込む（もう読んでいれば同じもの）。NEEDED も順に読む
    @discardableResult
    func loadLibrary(_ name: String, bytes given: [UInt8]? = nil) throws -> ElfImage? {
        let base = name.split(separator: "/").last.map(String.init) ?? name
        if let im = byName[base] { return im }
        if NativeRuntime.systemLibs.contains(base) { return nil }   // libc など: Swift で用意してある
        guard let bytes = given ?? findLibraryBytes(base) else {
            throw ElfError(description: "ライブラリが見つかりません: \(base)")
        }
        let im = try mapElf(base, bytes)
        byName[base] = im
        for n in im.needed { _ = try loadLibrary(n) }
        try relocate(im, bytes)
        images.append(im)
        log("読み込みました: \(base)（\(bytes.count / 1024)KB・関数 \(im.exports.count)）")
        for f in im.initArray where f != 0 && f != ~0 { try call(f) }
        return im
    }

    static let systemLibs: Set<String> = ["libc.so", "libm.so", "libdl.so", "liblog.so", "libandroid.so", "libz.so",
        "libGLESv1_CM.so", "libGLESv2.so", "libGLESv3.so", "libEGL.so", "libjnigraphics.so", "libOpenSLES.so", "libaaudio.so",
        "libmediandk.so", "libvulkan.so", "libstdc++.so", "libnativewindow.so", "libcamera2ndk.so", "libsync.so", "libbinder_ndk.so"]

    func mapElf(_ name: String, _ b: [UInt8]) throws -> ElfImage {
        func u16(_ o: Int) -> Int { Int(b[o]) | Int(b[o + 1]) << 8 }
        func u32(_ o: Int) -> UInt32 { UInt32(b[o]) | UInt32(b[o + 1]) << 8 | UInt32(b[o + 2]) << 16 | UInt32(b[o + 3]) << 24 }
        func u64(_ o: Int) -> UInt64 { UInt64(u32(o)) | UInt64(u32(o + 4)) << 32 }
        guard b.count > 64, b[0] == 0x7f, b[1] == 0x45, b[2] == 0x4c, b[3] == 0x46 else { throw ElfError(description: "\(name) は ELF ではありません") }
        guard b[4] == 2 else { throw ElfError(description: "\(name) は 32 ビット（arm32）です。今は 64 ビット（arm64）だけ動きます") }
        guard u16(18) == 183 else { throw ElfError(description: "\(name) は ARM64 用ではありません（種類 \(u16(18))）") }
        let phoff = Int(u64(32)), phentsize = u16(54), phnum = u16(56)
        var lo = UInt64.max, hi: UInt64 = 0
        for i in 0..<phnum {
            let p = phoff + i * phentsize
            if u32(p) == 1 { // PT_LOAD
                let va = u64(p + 16), memsz = u64(p + 40)
                lo = min(lo, va & ~0xfff); hi = max(hi, va + memsz)
            }
        }
        guard lo < hi else { throw ElfError(description: "\(name) に読み込む部分がありません") }
        let im = ElfImage(name: name)
        im.size = hi - lo
        let start = mem.reserve(im.size, align: 0x10000)
        im.base = start &- lo
        for i in 0..<phnum {
            let p = phoff + i * phentsize
            let type = u32(p)
            if type == 1 {
                let off = Int(u64(p + 8)), va = u64(p + 16), filesz = Int(u64(p + 32))
                if filesz > 0 { try b.withUnsafeBytes { try mem.copyIn(im.base + va, $0.baseAddress! + off, filesz) } }
            } else if type == 6 { im.phdr = im.base + u64(p + 16) }
            else if type == 0x6474e550 { im.ehFrameHdr = im.base + u64(p + 16) }
            else if type == 7 { warnOnce("\(name) は ELF の TLS を使います（まだ一部だけ）") }
        }
        if im.phdr == 0 {
            // PT_PHDR が無い: 先頭の LOAD に入っていればそこ
            im.phdr = im.base + UInt64(phoff)
        }
        im.phnum = phnum
        im.nameAddr = newCString(name)
        return im
    }

    func relocate(_ im: ElfImage, _ b: [UInt8]) throws {
        func r64(_ a: UInt64) throws -> UInt64 { try mem.r64(im.base + a) }
        func r32(_ a: UInt64) throws -> UInt32 { try mem.r32(im.base + a) }
        // PT_DYNAMIC を探す
        func u16(_ o: Int) -> Int { Int(b[o]) | Int(b[o + 1]) << 8 }
        func u32(_ o: Int) -> UInt32 { UInt32(b[o]) | UInt32(b[o + 1]) << 8 | UInt32(b[o + 2]) << 16 | UInt32(b[o + 3]) << 24 }
        func u64(_ o: Int) -> UInt64 { UInt64(u32(o)) | UInt64(u32(o + 4)) << 32 }
        let phoff = Int(u64(32)), phentsize = u16(54), phnum = u16(56)
        var dyn: UInt64 = 0
        for i in 0..<phnum where u32(phoff + i * phentsize) == 2 { dyn = u64(phoff + i * phentsize + 16) }
        guard dyn != 0 else { return }
        var d: [Int64: [UInt64]] = [:]
        var a = dyn
        while true {
            let tag = Int64(bitPattern: try r64(a)), val = try r64(a + 8)
            if tag == 0 { break }
            d[tag, default: []].append(val)
            a += 16
        }
        let strtab = d[5]?.first ?? 0, symtab = d[6]?.first ?? 0
        func str(_ off: UInt64) throws -> String { try mem.cstr(im.base + strtab + off) }
        im.needed = try (d[1] ?? []).map { try str($0) }
        // 記号の数: セクションの表の .dynsym → GNU_HASH → HASH の順
        var nsyms = 0
        let shoff = Int(u64(40)), shentsize = u16(58), shnum = u16(60)
        if shoff > 0 && shoff + shnum * shentsize <= b.count {
            for i in 0..<shnum where u32(shoff + i * shentsize + 4) == 11 {
                nsyms = Int(u64(shoff + i * shentsize + 32) / 24)
            }
        }
        if nsyms == 0, let h = d[4]?.first { nsyms = Int(try r32(h + 4)) }
        if nsyms == 0, let g = d[0x6ffffef5]?.first {
            let nb = UInt64(try r32(g)), symoff = UInt64(try r32(g + 4)), bloom = UInt64(try r32(g + 8))
            let buckets = g + 16 + bloom * 8, chains = buckets + nb * 4
            var mx: UInt64 = 0
            for i in 0..<nb { mx = max(mx, UInt64(try r32(buckets + i * 4))) }
            if mx >= symoff {
                while try r32(chains + (mx - symoff) * 4) & 1 == 0 { mx += 1 }
                nsyms = Int(mx + 1)
            } else { nsyms = Int(symoff) }
        }
        struct Sym { var name: String; var value: UInt64; var size: UInt64; var shndx: Int; var info: UInt8 }
        var syms: [Sym] = []
        syms.reserveCapacity(nsyms)
        for i in 0..<nsyms {
            let s = im.base + symtab + UInt64(i * 24)
            let nm = try mem.r32(s), info = try mem.r8(s + 4), shndx = Int(try mem.r16(s + 6))
            let val = try mem.r64(s + 8), sz = try mem.r64(s + 16)
            syms.append(Sym(name: nm == 0 ? "" : try str(UInt64(nm)), value: val, size: sz, shndx: shndx, info: info))
        }
        for s in syms where s.shndx != 0 && !s.name.isEmpty && (s.info >> 4) != 0 {
            let t = s.info & 0xf
            if t == 6 { continue } // TLS
            im.exports[s.name] = (t == 10) ? im.base + s.value : im.base + s.value  // IFUNC はそのまま（あとで呼ぶ）
        }
        func resolve(_ idx: Int) throws -> UInt64 {
            if idx == 0 { return 0 }
            let s = syms[idx]
            if s.shndx != 0 { return im.base + s.value }
            if let v = lookup(s.name) { return v }
            if s.info >> 4 == 2 { return 0 } // 弱い記号: 0
            if s.info & 0xf == 1 { warnOnce("無いデータ: \(s.name)（\(im.name)）。0 の場所を用意"); return dataAddr(s.name, size: Int(max(s.size, 64))) }
            return missingFn(s.name)
        }
        func apply(_ off: UInt64, _ info: UInt64, _ addend: Int64) throws {
            let type = UInt32(truncatingIfNeeded: info), idx = Int(info >> 32)
            let p = im.base + off
            switch type {
            case 0: break
            case 1027: try mem.w64(p, im.base &+ UInt64(bitPattern: addend))                     // RELATIVE
            case 1025, 1026, 257: try mem.w64(p, try resolve(idx) &+ UInt64(bitPattern: addend)) // GLOB_DAT・JUMP_SLOT・ABS64
            case 1032: // IRELATIVE
                let r = try call(im.base &+ UInt64(bitPattern: addend), [0])
                try mem.w64(p, r.x0)
            case 1024: // COPY
                let s = syms[idx]
                if let src = lookup(s.name) { try mem.move(p, src, Int(s.size)) }
            case 1030: try mem.w64(p, UInt64(bitPattern: addend) &+ (idx == 0 ? 0 : syms[idx].value) &+ 16) // TLS_TPREL64（大ざっぱ）
            case 1031: // TLSDESC: 自前の解決関数（いつも同じ答え）
                let v = UInt64(bitPattern: addend) &+ (idx == 0 ? 0 : syms[idx].value)
                try mem.w64(p, hostAddr("__tlsdesc_static") { _, cpu in cpu.setX(0, try cpu.mem.r64(cpu.X(0) + 8)) })
                try mem.w64(p + 8, v &+ 16)
            default: warnOnce("知らない再配置 \(type)（\(im.name)）")
            }
        }
        func rela(_ at: UInt64?, _ sz: UInt64?) throws {
            guard let at = at, let sz = sz else { return }
            var o: UInt64 = 0
            while o < sz {
                let e = im.base + at + o
                try apply(try mem.r64(e), try mem.r64(e + 8), Int64(bitPattern: try mem.r64(e + 16)))
                o += 24
            }
        }
        try rela(d[7]?.first, d[8]?.first)
        if (d[20]?.first ?? 7) == 7 { try rela(d[23]?.first, d[2]?.first) }
        // RELR（詰めた RELATIVE）
        if let at = d[36]?.first, let sz = d[35]?.first {
            var o: UInt64 = 0, where_: UInt64 = 0
            while o < sz {
                let e = try mem.r64(im.base + at + o)
                if e & 1 == 0 {
                    where_ = im.base + e
                    try mem.w64(where_, try mem.r64(where_) &+ im.base); where_ += 8
                } else {
                    var bits = e >> 1, k: UInt64 = 0
                    while bits != 0 {
                        if bits & 1 == 1 { let q = where_ + k * 8; try mem.w64(q, try mem.r64(q) &+ im.base) }
                        bits >>= 1; k += 1
                    }
                    where_ += 63 * 8
                }
                o += 8
            }
        }
        // Android の詰めた再配置（APS2）
        if let at = d[0x6000000f]?.first ?? d[0x60000011]?.first, let sz = d[0x60000010]?.first ?? d[0x60000012]?.first {
            try applyAPS2(im.base + at, Int(sz), apply)
        }
        // IFUNC の記号は呼んで本当の番地にする
        for s in syms where s.shndx != 0 && s.info & 0xf == 10 && !s.name.isEmpty {
            im.exports[s.name] = try call(im.base + s.value, [0]).x0
        }
        if let ia = d[25]?.first, let n = d[27]?.first {
            for k in 0..<Int(n / 8) { im.initArray.append(try mem.r64(im.base + ia + UInt64(k * 8))) }
        }
        if let i = d[12]?.first { im.initArray.insert(im.base + i, at: 0) }
        if let fa = d[26]?.first, let n = d[28]?.first {
            for k in 0..<Int(n / 8) { im.finiArray.append(try mem.r64(im.base + fa + UInt64(k * 8))) }
        }
    }

    /// APS2 形式（sleb128 で詰めた RELA）
    func applyAPS2(_ at: UInt64, _ size: Int, _ apply: (UInt64, UInt64, Int64) throws -> Void) throws {
        let b = try mem.read(at, size)
        guard b.count >= 4, b[0] == 0x41, b[1] == 0x50, b[2] == 0x53, b[3] == 0x32 else { warnOnce("知らない詰めた再配置"); return }
        var i = 4
        func sleb() -> Int64 {
            var r: Int64 = 0, s: Int64 = 0, x: UInt8 = 0
            repeat { x = b[i]; i += 1; r |= Int64(x & 0x7f) << s; s += 7 } while x & 0x80 != 0
            if s < 64 && x & 0x40 != 0 { r |= -1 << s }
            return r
        }
        var count = sleb()
        var off = UInt64(bitPattern: sleb()), info: UInt64 = 0, addend: Int64 = 0
        while count > 0 {
            let groupSize = sleb(), flags = sleb()
            let byOff = flags & 1 != 0, byInfo = flags & 2 != 0, byAdd = flags & 4 != 0, hasAdd = flags & 8 != 0
            let goff = byOff ? sleb() : 0
            if byInfo { info = UInt64(bitPattern: sleb()) }
            if hasAdd && byAdd { addend &+= sleb() }
            if !hasAdd { addend = 0 }
            for _ in 0..<groupSize {
                off &+= byOff ? UInt64(bitPattern: goff) : UInt64(bitPattern: sleb())
                if !byInfo { info = UInt64(bitPattern: sleb()) }
                if hasAdd && !byAdd { addend &+= sleb() }
                try apply(off, info, addend)
            }
            count -= groupSize
        }
    }
}
