// NativeRuntime.swift — ネイティブ部品（.so）を動かす係の中心
// ARM64 のまね（Arm64）・メモリ（GuestMem）・Swift で書いた libc（Bionic.swift）・JNI（Jni.swift）・ELF の読み込み（Elf.swift）をつなぐ。

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif

typealias HostFn = (NativeRuntime, Arm64) throws -> Void

/// abort・exit・解けない命令など。Java には Error として渡す
struct NativeStop: Error, CustomStringConvertible { let description: String }

/// 可変長の引数を順に読む（レジスタ・スタックで渡されたもの／va_list）
protocol GuestArgs { mutating func gp() throws -> UInt64; mutating func fp() throws -> Double }

/// 関数の「...」部分（AAPCS64: 残りの x レジスタ → v レジスタ → スタック 8 バイトずつ）
struct RegArgs: GuestArgs {
    let cpu: Arm64
    var ngr: Int, nvr: Int
    var stack: UInt64
    init(_ cpu: Arm64, gr: Int, vr: Int = 0) { self.cpu = cpu; ngr = gr; nvr = vr; stack = cpu.sp }
    mutating func gp() throws -> UInt64 {
        if ngr < 8 { ngr += 1; return cpu.X(ngr - 1) }
        let v = try cpu.mem.r64(stack); stack += 8; return v
    }
    mutating func fp() throws -> Double {
        if nvr < 8 { nvr += 1; return cpu.D(nvr - 1) }
        let v = try cpu.mem.r64(stack); stack += 8; return Double(bitPattern: v)
    }
}
/// va_list（struct { __stack, __gr_top, __vr_top, __gr_offs, __vr_offs }）
struct VaList: GuestArgs {
    let mem: GuestMem, at: UInt64
    mutating func gp() throws -> UInt64 {
        let offs = Int32(bitPattern: try mem.r32(at + 24))
        if offs < 0 {
            try mem.w32(at + 24, UInt32(bitPattern: offs + 8))
            if offs + 8 <= 0 { return try mem.r64(try mem.r64(at + 8) &+ UInt64(bitPattern: Int64(offs))) }
        }
        let st = try mem.r64(at)
        try mem.w64(at, st + 8)
        return try mem.r64(st)
    }
    mutating func fp() throws -> Double {
        let offs = Int32(bitPattern: try mem.r32(at + 28))
        if offs < 0 {
            try mem.w32(at + 28, UInt32(bitPattern: offs + 16))
            if offs + 16 <= 0 { return Double(bitPattern: try mem.r64(try mem.r64(at + 16) &+ UInt64(bitPattern: Int64(offs)))) }
        }
        let st = try mem.r64(at)
        try mem.w64(at, st + 8)
        return Double(bitPattern: try mem.r64(st))
    }
}

/// ゲストの malloc（大きさは外の表で覚える。中に頭を書かないので、壊されても係は困らない）
final class GuestHeap {
    let mem: GuestMem
    var arena: UInt64 = 0, arenaEnd: UInt64 = 0
    var sizes: [UInt64: Int] = [:]
    var freeLists: [Int: [UInt64]] = [:]
    var big: [UInt64: UInt64] = [:]
    var inUse = 0
    init(mem: GuestMem) { self.mem = mem }

    static func cls(_ n: Int) -> Int {
        if n <= 16 { return 16 }
        if n <= 512 { return (n + 15) & ~15 }
        var c = 1024
        while c < n { c <<= 1 }
        return c
    }
    func alloc(_ n0: Int, align: Int = 16) -> UInt64 {
        let n = max(n0, 1)
        if align > 16 {
            let a = alloc(n + align)
            let r = (a + UInt64(align - 1)) & ~UInt64(align - 1)
            if r != a { sizes[r] = n; sizes[a] = nil; big[r] = a } // 揃えたもの（返しても使い回さない）
            return r
        }
        let c = GuestHeap.cls(n)
        if c > (1 << 20) {
            let a = mem.reserve(UInt64(c))
            sizes[a] = c; inUse += c
            return a
        }
        if var l = freeLists[c], let a = l.popLast() {
            freeLists[c] = l
            sizes[a] = c; inUse += c
            return a
        }
        if arena + UInt64(c) > arenaEnd {
            let sz: UInt64 = 16 << 20
            arena = mem.reserve(sz); arenaEnd = arena + sz
        }
        let a = arena
        arena += UInt64(c)
        sizes[a] = c; inUse += c
        return a
    }
    func free(_ a: UInt64) {
        guard a != 0, let c = sizes.removeValue(forKey: a) else { return }
        inUse -= c
        if big[a] != nil { big[a] = nil; return }
        if c > (1 << 20) { mem.release(a, UInt64(c)); return }
        freeLists[c, default: []].append(a)
    }
    func size(_ a: UInt64) -> Int { sizes[a] ?? 0 }
}

final class NativeRuntime {
    unowned let vm: VM
    let mem = GuestMem()
    lazy var heap = GuestHeap(mem: mem)

    // Swift の関数（番号 → 関数・名前）
    var hostFns: [HostFn] = [{ _, _ in }]
    var hostNames: [String] = ["<戻る>"]
    var hostByName: [String: UInt64] = [:]
    /// 名前 → 関数（libc・liblog などの「本物の代わり」）
    var shims: [String: HostFn] = [:]
    /// 名前 → データの場所（__sF・__stack_chk_guard など）
    var dataSyms: [String: UInt64] = [:]
    var shimData: [String: Int] = [:]

    var images: [ElfImage] = []
    var byName: [String: ElfImage] = [:]
    var missingLogged = Set<String>()

    var cpus: [ObjectIdentifier: Arm64] = [:]
    var armJit: ArmJit?
    /// 終わったスレッドのスタック（使い回す）
    var freeStacks: [UInt64] = []
    /// ネイティブのスレッド（pthread_t → 中身）・スレッド → 自分の pthread_t
    var nthreads: [UInt64: NThread] = [:]
    var selfHandle: [ObjectIdentifier: UInt64] = [:]
    var mutexes: [UInt64: NMutex] = [:]
    var conds: [UInt64: NCond] = [:]
    var rwlocks: [UInt64: NRwLock] = [:]
    var tlsValues: [ObjectIdentifier: [UInt32: UInt64]] = [:]
    var keyDtors: [UInt32: UInt64] = [:]
    var nextKey: UInt32 = 1
    var nextTid: UInt64 = 2000
    /// NativeSyscalls.swift: eventfd・epoll・合図の受け手・futex
    var efds: [Int32: NEventFd] = [:]
    var epolls: [Int32: NEpoll] = [:]
    var sigHandlers: [Int64: (UInt64, UInt64)] = [:]
    var sigMask: UInt64 = 0
    var umaskV: UInt64 = 0o077
    var dumpable: Int64 = 1
    var futexGen: [UInt64: UInt64] = [:]
    var futexWaiters: [UInt64: Int] = [:]
    var timerfds: [Int32: NTimerFd] = [:]
    var inotifies: [Int32: NInotify] = [:]
    var signalfds: [Int32: NSignalFd] = [:]
    var pidfds: [Int32: NPidFd] = [:]
    var nices: [UInt64: Int64] = [:]
    var jOsCache: VMObject? = nil
    var mainCpu: Arm64?
    var depth: [ObjectIdentifier: Int] = [:]
    var stopped = false
    /// ライブラリの中身を探す係（APK の lib/arm64-v8a など）
    var libraryProvider: ((String) -> [UInt8]?)?
    var openFiles: [UInt64: GuestFile] = [:]
    var dlHandles: [UInt64: ElfImage] = [:]
    var dlErr: String?
    var constStrings: [String: UInt64] = [:]
    /// JNI の参照・ID・待っている例外（Jni.swift）
    let jni = JniState()

    init(vm: VM) {
        self.vm = vm
        NativeClock.mono = { [unowned vm] in vm.javaNanos() }
        NativeClock.wallMs = { [unowned vm] in vm.currentMillis() }
        installBionic()
        installThreads()
        installNativeSyscalls()
        installJNI()
    }

    func log(_ s: String) { vm.log("[so] " + s) }
    func warnOnce(_ s: String) { if missingLogged.insert(s).inserted { log(s) } }

    // MARK: Swift の関数を番地にする
    func hostAddr(_ name: String, _ fn: @escaping HostFn) -> UInt64 {
        if let a = hostByName[name] { return a }
        let a = Arm64.hostBase + UInt64(hostFns.count) * 4
        hostFns.append(fn); hostNames.append(name)
        hostByName[name] = a
        return a
    }
    /// 名前のない Swift の関数（JNI の表など。同じ名前で何度も作らない時に使う）
    func anonHost(_ name: String, _ fn: @escaping HostFn) -> UInt64 {
        let a = Arm64.hostBase + UInt64(hostFns.count) * 4
        hostFns.append(fn); hostNames.append(name)
        return a
    }
    /// 無い関数: 1 回だけ書いて 0 を返す
    func missingFn(_ name: String) -> UInt64 {
        hostAddr(name) { rt, cpu in rt.warnOnce("未実装の関数: \(name)（0 を返す）"); cpu.setX(0, 0) }
    }
    func dataAddr(_ name: String, size: Int) -> UInt64 {
        if let a = dataSyms[name] { return a }
        let a = heap.alloc(max(size, 8))
        try? mem.fill(a, 0, max(size, 8))
        dataSyms[name] = a
        return a
    }

    // MARK: スレッドごとの CPU
    var curKey: ObjectIdentifier { vm.curThread.map { ObjectIdentifier($0) } ?? ObjectIdentifier(self) }
    func cpu() -> Arm64 {
        let key = curKey
        if let c = cpus[key] { return c }
        let c = Arm64(mem: mem)
        let stackSize: UInt64 = 1 << 20
        let st = freeStacks.popLast() ?? mem.reserve(stackSize + 0x1000)
        c.stackBase = st
        c.sp = st + stackSize
        // TLS（bionic の場所: 5 番 = スタックの見張りの数）
        let tls = heap.alloc(0x200)
        try? mem.fill(tls, 0, 0x200)
        c.tpidr = tls + 0x80
        try? mem.w64(c.tpidr + 40, (try? mem.r64(dataAddr("__stack_chk_guard", size: 8))) ?? 0)
        try? mem.w64(c.tpidr + 8, UInt64(cpus.count + 1000))
        c.host = { [unowned self] cpu, idx in
            guard idx < self.hostFns.count else { throw NativeStop(description: "知らない番地へ飛んだ: \(idx)") }
            try self.hostFns[idx](self, cpu)
        }
        c.svc = { [unowned self] cpu in try self.syscall(cpu) }
        // ほかのスレッドが鍵を待っていれば、ときどき順番をゆずる（ネイティブのループで止まらないように）
        c.tick = { [unowned self] in self.vm.gilYield() }
        c.tls = tls
        if ArmJit.usable {
            if armJit == nil { armJit = ArmJit(mem: mem) }
            c.jit = armJit
        }
        cpus[key] = c
        return c
    }

    struct Saved { var x: [UInt64]; var v: [UInt64]; var pc: UInt64; var f: UInt64 }
    func save(_ c: Arm64) -> Saved {
        Saved(x: Array(UnsafeBufferPointer(start: c.x, count: 32)), v: Array(UnsafeBufferPointer(start: c.vr, count: 64)), pc: c.pc, f: c.nzcv)
    }
    func restore(_ c: Arm64, _ s: Saved) {
        for i in 0..<32 { c.x[i] = s.x[i] }
        for i in 0..<64 { c.vr[i] = s.v[i] }
        c.pc = s.pc; c.nzcv = s.f
    }

    /// ゲストの関数を呼ぶ。gp は x0〜（8 を超えたらスタック）、fp は v0〜（double のビット。float は下 32 ビット）
    /// 戻ったあと、x0 と v0 を返す
    @discardableResult
    func call(_ fn: UInt64, _ gp: [UInt64] = [], fp: [UInt64] = [], stackArgs: [UInt64] = []) throws -> (x0: UInt64, v0: UInt64) {
        let c = cpu()
        let saved = save(c)
        defer { restore(c, saved) }
        var extra = stackArgs
        for (i, v) in gp.enumerated() { if i < 8 { c.x[i] = v } else { extra.append(v) } }
        for (i, v) in fp.enumerated() where i < 8 { c.setV(i, v, 0) }
        var sp = (c.sp - UInt64(extra.count * 8)) & ~15
        if extra.isEmpty { sp = c.sp & ~15 }
        for (i, v) in extra.enumerated() { try mem.w64(sp + UInt64(i * 8), v) }
        c.sp = sp
        c.x[30] = Arm64.returnToHost
        c.pc = fn
        do { try c.run(until: Arm64.returnToHost) }
        catch let e as GuestFault { throw NativeStop(description: "ネイティブ部品がメモリの外を触りました: \(e)（\(where_(c.pc))）") }
        catch let e as ArmUndefined { throw NativeStop(description: "解けない ARM64 の命令: \(e)（\(where_(c.pc))）") }
        return (c.x[0], c.vr[0])
    }

    /// 番地 → 「ライブラリ名+ずれ（近い関数）」
    func where_(_ pc: UInt64) -> String {
        if pc >= Arm64.hostBase { let i = Int((pc - Arm64.hostBase) >> 2); return i < hostNames.count ? hostNames[i] : "?" }
        for im in images where pc >= im.base && pc < im.base + im.size {
            var best = "", bv: UInt64 = 0
            for (n, v) in im.exports where v <= pc && v > bv { best = n; bv = v }
            return "\(im.name)+0x\(String(pc - im.base, radix: 16))" + (best.isEmpty ? "" : "（\(best)+0x\(String(pc - bv, radix: 16))）")
        }
        return "0x" + String(pc, radix: 16)
    }

    // MARK: 文字列
    func cstr(_ a: UInt64) throws -> String { a == 0 ? "" : try mem.cstr(a) }
    func newCString(_ s: String) -> UInt64 {
        let b = Array(s.utf8)
        let a = heap.alloc(b.count + 1)
        try? mem.write(a, b + [0])
        return a
    }

    // MARK: 名前を探す
    func lookup(_ name: String) -> UInt64? {
        for im in images { if let v = im.exports[name] { return v } }
        if let a = dataSyms[name] { return a }
        if let a = hostByName[name] { return a }
        if let f = shims[name] { return hostAddr(name, f) }
        if let n = shimData[name] { return dataAddr(name, size: n) }
        return nil
    }

    /// システムの呼び出し（svc 命令）。中身は NativeSyscalls.swift
    func syscall(_ c: Arm64) throws {
        try rawSyscall(c, nr: c.X(8))
    }
}

/// 時計（WASI には CLOCK_MONOTONIC が無いので、VM の時計を使う）
enum NativeClock {
    nonisolated(unsafe) static var mono: () -> Int64 = { 0 }
    nonisolated(unsafe) static var wallMs: () -> Int64 = { 0 }
    /// (秒, ナノ秒)
    static func ts(realtime: Bool) -> (Int64, Int64) {
        if realtime {
            let ms = wallMs(), sub = mono() % 1_000_000
            return (ms / 1000, (ms % 1000) * 1_000_000 + sub)
        }
        let n = mono(); return (n / 1_000_000_000, n % 1_000_000_000)
    }
}
