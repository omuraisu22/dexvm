#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif
import CThreads

// NativeMem.swift — 「C のメモリ」のまね（番地 → バイト）
// 本物の Android では DirectByteBuffer・FileChannel.map・VMRuntime.addressOf などが C のメモリの番地を使う。
// DexVM には本当の番地が無いので、番地の範囲ごとに「中身の置き場」を覚える:
//  - バイトの列（map したファイル。読むのは初めて触った時）
//  - Java の配列（VMRuntime.addressOf。中身はその配列そのもの。書けば配列が変わる）

final class NMRegion {
    let base: Int64
    let size: Int
    /// 配列のとき: その配列と 1 要素のバイト数
    let arr: VMArray?
    let esz: Int
    /// バイトの列のとき（load があれば初めて触った時に読む）
    var bytes: [UInt8]?
    var load: (() -> [UInt8])?
    /// 端末の大きなファイル（ICU の表 29MB・日本語フォント 31MB など）のとき: 使う所だけ 64KB ずつ読む（off, len → バイト）
    var pager: ((Int, Int) -> [UInt8]?)?
    var pages: [Int: [UInt8]] = [:]
    var pageOrder: [Int] = []
    static let pageShift = 16, pageSize = 1 << 16
    /// 1 つのファイルで持っておくページの上限（越えたら古い物から捨て、また要る時に読み直す）
    static let pageKeep = 160
    init(base: Int64, size: Int, arr: VMArray? = nil, esz: Int = 1, bytes: [UInt8]? = nil, load: (() -> [UInt8])? = nil) {
        self.base = base; self.size = size; self.arr = arr; self.esz = esz; self.bytes = bytes; self.load = load
    }
    @inline(__always) func ensure() {
        if bytes == nil, arr == nil {
            if pager != nil { NativeMem.plock(); defer { NativeMem.punlock() }; if bytes == nil { full() }; return }
            var b = load?() ?? []
            if b.count < size { b += [UInt8](repeating: 0, count: size - b.count) }
            bytes = b; load = nil
        }
    }
    /// 書く時など: ページ読みをやめて、まるごと持つ
    private func full() {
        var b = pager?(0, size) ?? load?() ?? []
        if b.count < size { b += [UInt8](repeating: 0, count: size - b.count) }
        bytes = b; load = nil; pager = nil; pages = [:]; pageOrder = []
    }
    /// ページ読みの物か（bytes を使わずに読む）
    @inline(__always) var paged: Bool { pager != nil && bytes == nil && arr == nil }
    /// i 番目のページ（鍵の中で呼ぶ）
    private func page(_ i: Int) -> [UInt8] {
        if let p = pages[i] { return p }
        let start = i << NMRegion.pageShift, n = Swift.min(NMRegion.pageSize, size - start)
        var b = pager?(start, n) ?? []
        if b.count < n { b += [UInt8](repeating: 0, count: n - b.count) } else if b.count > n { b = Array(b[0..<n]) }
        pages[i] = b; pageOrder.append(i)
        if pageOrder.count > NMRegion.pageKeep { pages[pageOrder.removeFirst()] = nil }
        NativeMem.pagesRead += 1
        return b
    }
    /// off から n バイト（ページ読み）
    func pread(_ off: Int, _ n: Int) -> [UInt8] {
        NativeMem.plock(); defer { NativeMem.punlock() }
        if !paged { return Array(bytes![off..<off + n]) }
        var out = [UInt8](); out.reserveCapacity(n)
        var o = off, left = n
        while left > 0 {
            let pg = page(o >> NMRegion.pageShift), po = o & (NMRegion.pageSize - 1), k = Swift.min(left, pg.count - po)
            out.append(contentsOf: pg[po..<po + k]); o += k; left -= k
        }
        return out
    }
    func get(_ off: Int) -> UInt8 {
        if let a = arr {
            let v = UInt64(bitPattern: a.p[off / esz])
            return UInt8(truncatingIfNeeded: v >> (8 * UInt64(off % esz)))
        }
        if paged {
            NativeMem.plock(); defer { NativeMem.punlock() }
            if paged { return page(off >> NMRegion.pageShift)[off & (NMRegion.pageSize - 1)] }
        }
        ensure()
        return bytes![off]
    }
    func set(_ off: Int, _ b: UInt8) {
        if let a = arr {
            let i = off / esz, sh = 8 * UInt64(off % esz)
            var u = UInt64(bitPattern: a.p[i])
            u = (u & ~(0xff << sh)) | (UInt64(b) << sh)
            switch esz {   // 配列の決まりどおりの形に戻す（4 バイトまでは符号付き、char は符号なし）
            case 1: a.p[i] = a.elem == UInt8(ascii: "Z") ? Int64(u & 1) : Int64(Int8(truncatingIfNeeded: u))
            case 2: a.p[i] = a.elem == UInt8(ascii: "C") ? Int64(UInt16(truncatingIfNeeded: u)) : Int64(Int16(truncatingIfNeeded: u))
            case 4: a.p[i] = Int64(Int32(truncatingIfNeeded: u))
            default: a.p[i] = Int64(bitPattern: u)
            }
            return
        }
        ensure()
        bytes![off] = b
    }
}

enum NativeMem {
    nonisolated(unsafe) static var regions: [NMRegion] = []      // base の順
    nonisolated(unsafe) static var next: Int64 = 0x7000_0000_0000
    nonisolated(unsafe) static var last: NMRegion?
    nonisolated(unsafe) static var arrayRegion: [ObjectIdentifier: NMRegion] = [:]
    /// ページ読みで読んだページの数（[mem] の行に出す）
    nonisolated(unsafe) static var pagesRead = 0
    nonisolated(unsafe) static var pagedLogged: Set<String> = []
    #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
    nonisolated(unsafe) static var pmutex: pthread_mutex_t = {
        var m = pthread_mutex_t(); var a = pthread_mutexattr_t()
        pthread_mutexattr_init(&a); pthread_mutexattr_settype(&a, Int32(PTHREAD_MUTEX_RECURSIVE))
        pthread_mutex_init(&m, &a); return m
    }()
    @inline(__always) static func plock() { pthread_mutex_lock(&pmutex) }
    @inline(__always) static func punlock() { pthread_mutex_unlock(&pmutex) }
    #else
    @inline(__always) static func plock() {}
    @inline(__always) static func punlock() {}
    #endif
    /// 端末のファイルを、使う所だけ読む範囲にする
    static func mapPaged(size: Int, _ rd: @escaping (Int, Int) -> [UInt8]?) -> Int64 {
        let b = reserve(size); let r = NMRegion(base: b, size: size); r.pager = rd; add(r); return b
    }

    /// 新しい範囲の番地（64KB に揃え、間を空ける）
    static func reserve(_ size: Int) -> Int64 {
        let base = next
        next += (Int64(max(size, 1)) + 0x1_FFFF) & ~0xFFFF
        return base
    }
    static func add(_ r: NMRegion) { regions.append(r) }   // reserve は増える一方なので、足すだけで順番どおり

    static func mapBytes(size: Int, _ load: @escaping () -> [UInt8]) -> Int64 {
        let b = reserve(size); add(NMRegion(base: b, size: size, load: load)); return b
    }
    static func esize(_ a: VMArray) -> Int {
        switch a.elem {
        case UInt8(ascii: "B"), UInt8(ascii: "Z"): return 1
        case UInt8(ascii: "C"), UInt8(ascii: "S"): return 2
        case UInt8(ascii: "J"), UInt8(ascii: "D"): return 8
        default: return 4
        }
    }
    static func addressOf(_ a: VMArray) -> Int64 {
        if let r = arrayRegion[ObjectIdentifier(a)] { return r.base }
        let es = esize(a), sz = a.count * es
        let r = NMRegion(base: reserve(sz), size: sz, arr: a, esz: es)
        add(r); arrayRegion[ObjectIdentifier(a)] = r
        return r.base
    }
    static func remove(_ base: Int64) {
        if let i = regions.firstIndex(where: { $0.base == base }) {
            let r = regions.remove(at: i)
            if let a = r.arr { arrayRegion[ObjectIdentifier(a)] = nil }
            if last === r { last = nil }
        }
    }
    static func find(_ addr: Int64) -> (NMRegion, Int)? {
        if let r = last, addr >= r.base, addr < r.base + Int64(r.size) { return (r, Int(addr - r.base)) }
        var lo = 0, hi = regions.count - 1
        while lo <= hi {
            let m = (lo + hi) / 2, r = regions[m]
            if addr < r.base { hi = m - 1 } else if addr >= r.base + Int64(r.size) { lo = m + 1 } else { last = r; return (r, Int(addr - r.base)) }
        }
        return nil
    }
    static func read(_ addr: Int64, _ n: Int) -> [UInt8]? {
        guard n > 0 else { return [] }
        guard let (r, off) = find(addr), off + n <= r.size else { return nil }
        if r.paged { return r.pread(off, n) }
        if r.arr == nil { r.ensure(); return Array(r.bytes![off..<off + n]) }
        return (0..<n).map { r.get(off + $0) }
    }
    static func write(_ addr: Int64, _ b: [UInt8]) -> Bool {
        guard !b.isEmpty else { return true }
        guard let (r, off) = find(addr), off + b.count <= r.size else { return false }
        if r.arr == nil { r.ensure(); r.bytes!.replaceSubrange(off..<off + b.count, with: b); return true }
        for (i, x) in b.enumerated() { r.set(off + i, x) }
        return true
    }
    /// 小さい数を読む（リトルエンディアン）
    static func readLE(_ addr: Int64, _ n: Int) -> UInt64? {
        guard let (r, off) = find(addr), off + n <= r.size else { return nil }
        var u: UInt64 = 0
        if r.paged {
            let b = r.pread(off, n)
            for j in 0..<n { u |= UInt64(b[j]) << (8 * UInt64(j)) }
        } else if r.arr == nil {
            r.ensure()
            r.bytes!.withUnsafeBufferPointer { p in for j in 0..<n { u |= UInt64(p[off + j]) << (8 * UInt64(j)) } }
        } else {
            for j in 0..<n { u |= UInt64(r.get(off + j)) << (8 * UInt64(j)) }
        }
        return u
    }
    static func writeLE(_ addr: Int64, _ n: Int, _ v: UInt64) -> Bool {
        write(addr, (0..<n).map { UInt8(truncatingIfNeeded: v >> (8 * UInt64($0))) })
    }
}

extension Builtins {
    /// libcore.io.Memory の peek/poke・Unsafe の番地の読み書き・FileChannel.map0
    static func installNativeMem(_ vm: VM) {
        let M = "Llibcore/io/Memory;"
        func bad(_ vm: VM, _ addr: Int64) throws -> Error {
            try vm.makeThrow("Ljava/lang/IllegalStateException;", "番地 0x" + String(UInt64(bitPattern: addr), radix: 16) + " にメモリがありません")
        }
        func peek(_ vm: VM, _ addr: Int64, _ n: Int) throws -> UInt64 {
            guard let u = NativeMem.readLE(addr, n) else { throw try bad(vm, addr) }
            return u
        }
        func poke(_ vm: VM, _ addr: Int64, _ n: Int, _ v: UInt64) throws {
            guard NativeMem.writeLE(addr, n, v) else { throw try bad(vm, addr) }
        }
        vm.natives[M, default: [:]]["peekByte(J)B"] = { vm, a in vm.ret(Int32(Int8(truncatingIfNeeded: try peek(vm, vm.aJ(a, 0), 1)))) }
        vm.natives[M, default: [:]]["peekShortNative(J)S"] = { vm, a in vm.ret(Int32(Int16(truncatingIfNeeded: try peek(vm, vm.aJ(a, 0), 2)))) }
        vm.natives[M, default: [:]]["peekIntNative(J)I"] = { vm, a in vm.ret(Int32(truncatingIfNeeded: try peek(vm, vm.aJ(a, 0), 4))) }
        vm.natives[M, default: [:]]["peekLongNative(J)J"] = { vm, a in vm.ret(Int64(bitPattern: try peek(vm, vm.aJ(a, 0), 8))) }
        vm.natives[M, default: [:]]["pokeByte(JB)V"] = { vm, a in try poke(vm, vm.aJ(a, 0), 1, UInt64(UInt32(bitPattern: vm.aI(a, 2)))) }
        vm.natives[M, default: [:]]["pokeShortNative(JS)V"] = { vm, a in try poke(vm, vm.aJ(a, 0), 2, UInt64(UInt32(bitPattern: vm.aI(a, 2)))) }
        vm.natives[M, default: [:]]["pokeIntNative(JI)V"] = { vm, a in try poke(vm, vm.aJ(a, 0), 4, UInt64(UInt32(bitPattern: vm.aI(a, 2)))) }
        vm.natives[M, default: [:]]["pokeLongNative(JJ)V"] = { vm, a in try poke(vm, vm.aJ(a, 0), 8, UInt64(bitPattern: vm.aJ(a, 2))) }
        // 配列ごと: peekXxxArray(long address, xxx[] dst, int dstOffset, int count, boolean swap)（位置・数は要素で）
        for (t, size) in [("B", 1), ("C", 2), ("S", 2), ("I", 4), ("F", 4), ("J", 8), ("D", 8)] {
            let name = ["B": "Byte", "C": "Char", "S": "Short", "I": "Int", "F": "Float", "J": "Long", "D": "Double"][t]!
            let tail = t == "B" ? "II)V" : "IIZ)V"
            vm.natives[M, default: [:]]["peek\(name)Array(J[\(t)\(tail)"] = { vm, a in
                guard let arr = vm.aR(a, 2) as? VMArray else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", nil) }
                let addr = vm.aJ(a, 0), off = Int(vm.aI(a, 3)), n = Int(vm.aI(a, 4)), swap = t != "B" && vm.aI(a, 5) != 0
                guard let bytes = NativeMem.read(addr, n * size) else { throw try bad(vm, addr) }
                let r = NMRegion(base: 0, size: arr.count * size, arr: arr, esz: size)
                for i in 0..<n {
                    for j in 0..<size { r.set((off + i) * size + j, bytes[i * size + (swap ? size - 1 - j : j)]) }
                }
            }
            vm.natives[M, default: [:]]["poke\(name)Array(J[\(t)\(tail)"] = { vm, a in
                guard let arr = vm.aR(a, 2) as? VMArray else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", nil) }
                let addr = vm.aJ(a, 0), off = Int(vm.aI(a, 3)), n = Int(vm.aI(a, 4)), swap = t != "B" && vm.aI(a, 5) != 0
                let r = NMRegion(base: 0, size: arr.count * size, arr: arr, esz: size)
                var out = [UInt8](repeating: 0, count: n * size)
                for i in 0..<n {
                    for j in 0..<size { out[i * size + (swap ? size - 1 - j : j)] = r.get((off + i) * size + j) }
                }
                guard NativeMem.write(addr, out) else { throw try bad(vm, addr) }
            }
        }
        // memmove(Object dst, int dstOffset, Object src, int srcOffset, long byteCount): 配列どうし（位置はバイトで）
        vm.natives[M, default: [:]]["memmove(Ljava/lang/Object;ILjava/lang/Object;IJ)V"] = { vm, a in
            // 本物（libcore の Memory.cpp の ScopedBytesRW）と同じく、配列か direct な ByteBuffer（GetDirectBufferAddress）
            func region(_ o: VMObject?, _ off: Int) throws -> (NMRegion, Int) {
                if let arr = o as? VMArray {
                    return (NMRegion(base: 0, size: arr.count * NativeMem.esize(arr), arr: arr, esz: NativeMem.esize(arr)), off)
                }
                if let o = o, let f = o.cls.findField("address"), let (r, i) = NativeMem.find(o.fp[f.slot]) {
                    return (r, i + off)
                }
                throw try vm.makeThrow("Ljava/lang/NullPointerException;", nil)
            }
            let n = Int(vm.aJ(a, 4))
            let (dr, doff) = try region(vm.aR(a, 0), Int(vm.aI(a, 1)))
            let (sr, soff) = try region(vm.aR(a, 2), Int(vm.aI(a, 3)))
            let tmp = (0..<n).map { sr.get(soff + $0) }
            for i in 0..<n { dr.set(doff + i, tmp[i]) }
        }
        // Unsafe の番地だけの読み書き
        for U in ["Lsun/misc/Unsafe;", "Ljdk/internal/misc/Unsafe;"] {
            for (t, size, name) in [("B", 1, "Byte"), ("C", 2, "Char"), ("S", 2, "Short"), ("I", 4, "Int"), ("F", 4, "Float"), ("J", 8, "Long"), ("D", 8, "Double")] {
                let wide = size == 8
                vm.natives[U, default: [:]]["get\(name)(J)\(t)"] = { vm, a in
                    let u = try peek(vm, vm.aJ(a, 1), size)
                    if wide { vm.ret(Int64(bitPattern: u)); return }
                    switch t {
                    case "B": vm.ret(Int32(Int8(truncatingIfNeeded: u)))
                    case "S": vm.ret(Int32(Int16(truncatingIfNeeded: u)))
                    case "C": vm.ret(Int32(UInt16(truncatingIfNeeded: u)))
                    default: vm.ret(Int32(truncatingIfNeeded: u))
                    }
                }
                vm.natives[U, default: [:]]["put\(name)(J\(t))V"] = { vm, a in
                    let v: UInt64 = wide ? UInt64(bitPattern: vm.aJ(a, 3)) : UInt64(UInt32(bitPattern: vm.aI(a, 3)))
                    try poke(vm, vm.aJ(a, 1), size, v)
                }
            }
        }
        // Unsafe.allocateMemory など（C の malloc の代わり: 0 で埋めたバイトの範囲）
        for U in ["Lsun/misc/Unsafe;", "Ljdk/internal/misc/Unsafe;"] {
            vm.natives[U, default: [:]]["allocateMemory(J)J"] = { vm, a in
                let n = Int(vm.aJ(a, 1))
                guard n >= 0 else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", nil) }
                vm.ret(NativeMem.mapBytes(size: max(n, 1)) { [UInt8](repeating: 0, count: max(n, 1)) })
            }
            vm.natives[U, default: [:]]["freeMemory(J)V"] = { vm, a in NativeMem.remove(vm.aJ(a, 1)) }
            vm.natives[U, default: [:]]["setMemory(JJB)V"] = { vm, a in
                let addr = vm.aJ(a, 1), n = Int(vm.aJ(a, 3)), v = UInt8(truncatingIfNeeded: vm.aI(a, 5))
                if n > 0 { _ = NativeMem.write(addr, [UInt8](repeating: v, count: n)) }
            }
            vm.natives[U, default: [:]]["copyMemory(JJJ)V"] = { vm, a in
                let n = Int(vm.aJ(a, 5))
                if n > 0, let b = NativeMem.read(vm.aJ(a, 1), n) { _ = NativeMem.write(vm.aJ(a, 3), b) }
            }
        }
        // FileChannel.map: 番地の範囲を作り、ファイルの中身は初めて触った時に読む
        let FC = "Lsun/nio/ch/FileChannelImpl;"
        vm.natives[FC, default: [:]]["map0(IJJ)J"] = { vm, a in
            let ch = try vm.nn(vm.aR(a, 0))
            guard let pf = ch.cls.findField("path"), let ps = ch.fr[pf.slot] as? VMString,
                  let load = vm.vfs.files.loader(VFS.norm(ps.string)) else {
                throw try vm.makeThrow("Ljava/io/IOException;", "map: ファイルがありません")
            }
            let pos = Int(vm.aJ(a, 2)), len = Int(vm.aJ(a, 4))
            // 端末の大きなファイル（読むだけ）は、使う所だけ 64KB ずつ読む。まるごと読むと ICU の表 29MB・日本語フォント 31MB がそのまま乗る
            let path = VFS.norm(ps.string)
            if len >= 1 << 20, let rd = VM.systemFileRange, path.hasPrefix("/system/") || path.hasPrefix("/apex/"),
               let size = vm.systemFileSize(path), pos < size, rd(path, pos, 16)?.count == 16 {
                let n = min(len, size - pos)
                if !NativeMem.pagedLogged.contains(path) {
                    NativeMem.pagedLogged.insert(path)
                    vm.log("[mem] \(path.split(separator: "/").last ?? "") は使う所だけ読みます（全部で \(n >> 20) MB）")
                }
                vm.ret(NativeMem.mapPaged(size: len) { o, k in
                    guard o < n else { return [] }
                    return rd(path, pos + o, Swift.min(k, n - o))
                })
                return
            }
            vm.ret(NativeMem.mapBytes(size: len) {
                let d = load()
                guard pos < d.count else { return [] }
                if pos == 0 && len >= d.count { return d }   // 全部なら写さない（ICU の表は 30MB あり、写すと一時 2 倍になる）
                return Array(d[pos..<min(d.count, pos + len)])
            })
        }
        vm.natives[FC, default: [:]]["unmap0(JJ)I"] = { vm, a in NativeMem.remove(vm.aJ(a, 1)); vm.ret(Int32(0)) }
        vm.natives["Ljava/nio/MappedByteBuffer;", default: [:]]["isLoaded0(JJJ)Z"] = { vm, _ in vm.ret(true) }
        vm.natives["Ljava/nio/MappedByteBuffer;", default: [:]]["load0(JJ)V"] = { _, _ in }
        vm.natives["Ljava/nio/MappedByteBuffer;", default: [:]]["force0(Ljava/io/FileDescriptor;JJ)V"] = { _, _ in }
    }
}
