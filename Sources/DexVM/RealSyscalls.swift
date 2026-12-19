// RealSyscalls.swift — libcore の Os（libcore.io.Linux の native）の、まだ無かった所
//
// 本物の Android では、これらは bionic を通って Linux のシステムコールになる。DexVM は iPad の上で 1 つのプロセスとして動くので:
//  - VM の中だけで済むもの（pipe・socketpair・127.0.0.1 と AF_UNIX の待ち受け・mmap・memfd）は、VM の中で本当に作る
//  - 自分のプロセスについての問い（uid・uname・rlimit・能力など）は、DexVM の決まり（uid 10100・pid 4242・カーネル 6.1）と同じ答え
//  - iPad ではできないもの（別のプロセスを動かす・ほかのプロセスへの合図・権限を上げる・ハードリンク／シンボリックリンク／FIFO）は、
//    「できた」ことにせず、本物の Android が断る時と同じ errno で失敗を返す（なぜ断ったかは 1 回だけログに出す）

/// VM の中だけでつながる通り道の、片方向の中身
final class LChan {
    var buf: [UInt8] = []
    var pos = 0
    /// 書く側（の端）がいくつ開いているか。0 になったら、読む側は残りを読んだ後に終わり（EOF）
    var writers = 0
    /// 読む側がいくつ開いているか。0 なら書くと EPIPE
    var readers = 0
    static let capacity = 1 << 20   // 溜めておける上限（越えたら書く側を待たせる。本物のパイプは 64KB）
    var count: Int { buf.count - pos }
    func take(_ n: Int) -> [UInt8] {
        let k = min(n, count)
        let out = Array(buf[pos..<pos + k])
        pos += k
        if pos >= buf.count { buf = []; pos = 0 } else if pos > 1 << 16 { buf.removeFirst(pos); pos = 0 }
        return out
    }
}

/// VM の中の通り道の端（pipe の片方、または VM の中のソケット）
final class LEnd {
    let rx: LChan?
    let tx: LChan?
    var nonblock = false
    /// この端を指す fd の数（dup で増える）
    var refs = 1
    let socket: Bool
    var family: Int32 = 1
    var localPort: Int32 = 0
    var peerPort: Int32 = 0
    var unixName: [UInt8]? = nil
    var peerUnixName: [UInt8]? = nil
    var shutRead = false
    var shutWrite = false
    init(rx: LChan?, tx: LChan?, socket: Bool) {
        self.rx = rx; self.tx = tx; self.socket = socket
        rx?.readers += 1; tx?.writers += 1
    }
    func closeLast() {
        rx?.readers -= 1
        if !shutWrite { tx?.writers -= 1 }
    }
}

/// 待ち受け（listen したソケット）。127.0.0.1 の番号、または AF_UNIX の名前で、VM の中からだけつながる
final class LListen {
    var family: Int32
    var port: Int32 = 0
    var unixName: [UInt8]? = nil
    var backlog = 50
    var queue: [LEnd] = []
    var nonblock = false
    var closed = false
    var refs = 1
    init(family: Int32) { self.family = family }
}

/// まだ listen も connect もしていない、VM の中のソケット（AF_UNIX）
final class LUnbound {
    var family: Int32
    var unixName: [UInt8]? = nil
    var nonblock = false
    init(family: Int32) { self.family = family }
}

/// mmap で作った範囲
struct LMap {
    var base: Int64; var size: Int
    var path: String?; var offset: Int
    var shared: Bool; var writable: Bool
}

enum LocalIO {
    nonisolated(unsafe) static var ends: [Int32: LEnd] = [:]
    nonisolated(unsafe) static var listens: [Int32: LListen] = [:]
    nonisolated(unsafe) static var unbound: [Int32: LUnbound] = [:]
    /// 127.0.0.1 の番号 → 待ち受け
    nonisolated(unsafe) static var byPort: [Int32: LListen] = [:]
    /// AF_UNIX の名前 → 待ち受け
    nonisolated(unsafe) static var byName: [[UInt8]: LListen] = [:]
    nonisolated(unsafe) static var nextPort: Int32 = 40000
    nonisolated(unsafe) static var maps: [Int64: LMap] = [:]
    nonisolated(unsafe) static var memfdNext = 1
    nonisolated(unsafe) static var sid: Int32 = 0
    nonisolated(unsafe) static var pgid: Int32 = 0
    nonisolated(unsafe) static var dumpable: Int64 = 1
    nonisolated(unsafe) static var noNewPrivs: Int64 = 0
    nonisolated(unsafe) static var sockOpts: [Int32: [Int64: Int64]] = [:]
    static func isLocal(_ n: Int32) -> Bool { ends[n] != nil || listens[n] != nil || unbound[n] != nil }
}

extension VM {
    func installRealSyscalls() {
        let L = "Llibcore/io/Linux;", FD = "Ljava/io/FileDescriptor;"
        let EPERM: Int32 = 1, ENOENT: Int32 = 2, ESRCH: Int32 = 3, EBADF: Int32 = 9, ECHILD: Int32 = 10, EAGAIN: Int32 = 11,
            EACCES: Int32 = 13, EFAULT: Int32 = 14, EEXIST: Int32 = 17, EINVAL: Int32 = 22, ENOTTY: Int32 = 25, ESPIPE: Int32 = 29,
            EPIPE: Int32 = 32, ENOSYS: Int32 = 38, ENOTSOCK: Int32 = 88, EOPNOTSUPP: Int32 = 95, EADDRINUSE: Int32 = 98,
            ENOTCONN: Int32 = 107, ECONNREFUSED: Int32 = 111, EISCONN: Int32 = 106, ENODEV: Int32 = 19
        let myPid: Int32 = VM.appPid, myUid: Int32 = VM.appUid
        let old = natives[L] ?? [:]
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[L, default: [:]][sig] = f }

        // MARK: 道具
        func errno(_ vm: VM, _ fn: String, _ e: Int32) throws -> Error {
            let c = try vm.findClass("Landroid/system/ErrnoException;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(Ljava/lang/String;I)V")!, args: [.ref(o), .ref(vm.str(fn)), .int(Int64(e))])
            return JavaThrow(obj: o)
        }
        /// iPad ではできないので断った: なぜかを 1 回だけログに出して errno を投げる
        func refuse(_ vm: VM, _ fn: String, _ e: Int32, _ why: String) throws -> Error {
            vm.warnOnce("[sys] \(fn) は断りました: \(why)")
            return try errno(vm, fn, e)
        }
        func fdNum(_ o: VMObject?) -> Int32 {
            guard let o = o, let f = o.cls.findField("descriptor") else { return -1 }
            return Int32(truncatingIfNeeded: o.fp[f.slot])
        }
        func newFd(_ vm: VM, _ num: Int32) throws -> VMObject {
            let c = try vm.findClass(FD); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
            if let f = c.findField("descriptor") { o.fp[f.slot] = Int64(num) }
            return o
        }
        func allocFd(_ vm: VM) -> Int32 { let k = vm.vfs.nextFd; vm.vfs.nextFd += 1; return k }
        func make(_ vm: VM, _ cls: String, _ sig: String, _ args: [VM.Arg]) throws -> VMObject {
            let c = try vm.findClass(cls); try vm.ensureInit(c)
            let o = vm.newObject(c)
            guard let m = c.findMethod("<init>\(sig)V") else { throw VMFatal(description: "\(cls) の <init>\(sig)V がありません") }
            _ = try vm.invoke(m, args: [.ref(o)] + args)
            return o
        }
        func J(_ v: Int64) -> [VM.Arg] { [.int(v), .int(0)] }
        func S(_ vm: VM, _ s: String?) -> VM.Arg { .ref(s.map { vm.str($0) }) }
        func getI(_ o: VMObject, _ name: String) -> Int64 { o.cls.findField(name).map { o.fp[$0.slot] } ?? 0 }
        func setI(_ o: VMObject, _ name: String, _ v: Int64) { if let f = o.cls.findField(name) { o.fp[f.slot] = v } }
        func getR(_ o: VMObject, _ name: String) -> VMObject? { o.cls.findField(name).flatMap { o.fr[$0.slot] } }
        func bytes(_ vm: VM, _ b: [UInt8]) throws -> VMArray {
            let arr = try vm.newArray("[B", b.count)
            for (i, x) in b.enumerated() { arr.p[i] = Int64(Int8(bitPattern: x)) }
            return arr
        }
        func arrBytes(_ o: VMObject?) -> [UInt8] {
            guard let a = o as? VMArray else { return [] }
            return (0..<a.count).map { UInt8(truncatingIfNeeded: a.p[$0]) }
        }
        /// byte[]、または直接の ByteBuffer（番地）から n バイト
        func bufRead(_ o: VMObject?, _ off: Int, _ cnt: Int) -> [UInt8]? {
            if let a = o as? VMArray {
                guard off >= 0, cnt >= 0, off + cnt <= a.count else { return nil }
                return (off..<off + cnt).map { UInt8(truncatingIfNeeded: a.p[$0]) }
            }
            guard let o = o else { return nil }
            if let hb = getR(o, "hb") as? VMArray { return bufRead(hb, Int(getI(o, "offset")) + off, cnt) }   // 中身が配列の ByteBuffer
            guard let f = o.cls.findField("address") else { return nil }
            return NativeMem.read(o.fp[f.slot] + Int64(off), cnt)
        }
        func bufWrite(_ o: VMObject?, _ off: Int, _ b: [UInt8]) -> Bool {
            if let a = o as? VMArray {
                guard off >= 0, off + b.count <= a.count else { return false }
                for (i, x) in b.enumerated() { a.p[off + i] = Int64(Int8(bitPattern: x)) }
                return true
            }
            guard let o = o else { return false }
            if let hb = getR(o, "hb") as? VMArray { return bufWrite(hb, Int(getI(o, "offset")) + off, b) }
            guard let f = o.cls.findField("address") else { return false }
            return NativeMem.write(o.fp[f.slot] + Int64(off), b)
        }
        func inetAddr(_ vm: VM, _ b: [UInt8], _ host: String? = nil) throws -> VMObject? {
            let c = try vm.findClass("Ljava/net/InetAddress;"); try vm.ensureInit(c)
            _ = try vm.invoke(c.findMethod("getByAddress(Ljava/lang/String;[B)Ljava/net/InetAddress;")!, args: [S(vm, host), .ref(try bytes(vm, b))])
            return vm.retR
        }
        func addrBytes(_ vm: VM, _ a: VMObject?) throws -> [UInt8] {
            guard let a = a else { return [] }
            try vm.invokeVirtual(a, "getAddress()[B")
            return arrBytes(vm.retR)
        }
        func isLoopback(_ b: [UInt8]) -> Bool {
            if b.count == 4 { return b[0] == 127 || b == [0, 0, 0, 0] }
            if b.count == 16 {
                if b[0..<15].allSatisfy({ $0 == 0 }) && (b[15] == 1 || b[15] == 0) { return true }
                if b[0..<10].allSatisfy({ $0 == 0 }) && b[10] == 255 && b[11] == 255 { return b[12] == 127 }
            }
            return false
        }
        func sockAddr(_ vm: VM, _ family: Int32, _ port: Int32) throws -> VMObject {
            let ip: [UInt8] = family == 10 ? [UInt8](repeating: 0, count: 15) + [1] : [127, 0, 0, 1]
            return try make(vm, "Ljava/net/InetSocketAddress;", "(Ljava/net/InetAddress;I)", [.ref(try inetAddr(vm, ip)), .int(Int64(port))])
        }
        func unixAddr(_ vm: VM, _ name: [UInt8]?) throws -> VMObject {
            let c = try vm.findClass("Landroid/system/UnixSocketAddress;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            if let m = c.findMethod("<init>([B)V") { _ = try vm.invoke(m, args: [.ref(o), .ref(try bytes(vm, name ?? []))]) }
            return o
        }
        /// 待つ（スレッドありの時だけ。スレッドなしでは待つ相手が動けないので、すぐ返る）。ms が nil なら決まり無し
        func waitUntil(_ vm: VM, ms: Int?, _ cond: @escaping () -> Bool) throws -> Bool {
            if cond() { return true }
            guard vm.sched != nil else {
                vm.warnOnce("[sys] スレッドなしの版では、パイプ・VM の中のソケットで相手を待てません（すぐ戻ります）")
                return false
            }
            if let ms, ms <= 0 { return false }
            let dl = ms.map { vm.javaNanos() + Int64($0) * 1_000_000 }
            _ = try vm.blockCurrent(deadline: dl, cond)
            return cond()
        }
        /// 決まりの時間（SO_RCVTIMEO・SO_SNDTIMEO）。0 なら決まり無し
        func sockTimeout(_ num: Int32, _ opt: Int64) -> Int? {
            let v = LocalIO.sockOpts[num]?[opt] ?? 0
            return v > 0 ? Int(v) : nil
        }

        func freePort() -> Int32 {
            var p: Int32 = 0
            repeat { p = LocalIO.nextPort; LocalIO.nextPort = LocalIO.nextPort >= 60999 ? 40000 : LocalIO.nextPort + 1 } while LocalIO.byPort[p] != nil
            return p
        }

        // MARK: VM の中の通り道: 読む・書く
        func lread(_ vm: VM, _ num: Int32, _ e: LEnd, _ fn: String, _ cnt: Int, peek: Bool = false, dontWait: Bool = false) throws -> [UInt8]? {
            guard let ch = e.rx else { throw try errno(vm, fn, EBADF) }
            if cnt == 0 { return [] }
            if e.shutRead { return nil }
            if ch.count == 0 {
                if ch.writers == 0 { return nil }                           // 相手がもう居ない: 終わり
                if e.nonblock || dontWait { throw try errno(vm, fn, EAGAIN) }
                let ok = try waitUntil(vm, ms: sockTimeout(num, 20)) { ch.count > 0 || ch.writers == 0 || e.shutRead }
                if !ok { throw try errno(vm, fn, EAGAIN) }
                if ch.count == 0 { return nil }
            }
            if peek { return Array(ch.buf[ch.pos..<ch.pos + min(cnt, ch.count)]) }
            return ch.take(cnt)
        }
        func lwrite(_ vm: VM, _ num: Int32, _ e: LEnd, _ fn: String, _ data: [UInt8], dontWait: Bool = false) throws -> Int {
            guard let ch = e.tx else { throw try errno(vm, fn, EBADF) }
            if e.shutWrite { throw try errno(vm, fn, EPIPE) }
            if ch.readers == 0 { throw try errno(vm, fn, EPIPE) }
            if data.isEmpty { return 0 }
            if ch.count >= LChan.capacity {
                if e.nonblock || dontWait { throw try errno(vm, fn, EAGAIN) }
                let ok = try waitUntil(vm, ms: sockTimeout(num, 21)) { ch.count < LChan.capacity || ch.readers == 0 }
                if !ok { throw try errno(vm, fn, EAGAIN) }
                if ch.readers == 0 { throw try errno(vm, fn, EPIPE) }
            }
            let k = min(data.count, LChan.capacity - ch.count)
            ch.buf.append(contentsOf: data[0..<k])
            return k
        }
        func closeLocal(_ num: Int32) -> Bool {
            if let e = LocalIO.ends.removeValue(forKey: num) {
                e.refs -= 1
                if e.refs == 0 { e.closeLast() }
                return true
            }
            if let l = LocalIO.listens.removeValue(forKey: num) {
                l.refs -= 1
                if l.refs == 0 {
                    l.closed = true
                    if l.port != 0, LocalIO.byPort[l.port] === l { LocalIO.byPort[l.port] = nil }
                    if let nm = l.unixName, LocalIO.byName[nm] === l { LocalIO.byName[nm] = nil }
                    for e in l.queue { e.closeLast() }   // まだ受けていない接続は切る
                    l.queue = []
                }
                return true
            }
            return LocalIO.unbound.removeValue(forKey: num) != nil
        }
        /// 2 つの端（どちらもソケット）を作る
        func pair(family: Int32) -> (LEnd, LEnd) {
            let a2b = LChan(), b2a = LChan()
            let a = LEnd(rx: b2a, tx: a2b, socket: true), b = LEnd(rx: a2b, tx: b2a, socket: true)
            a.family = family; b.family = family
            return (a, b)
        }

        // MARK: 前からある物を、VM の中の通り道でも動くように包む
        func wrap(_ sig: String, _ f: @escaping (VM, Int, Int32) throws -> Bool) {
            let prev = natives[L]?[sig]
            n(sig) { vm, a in
                let num = fdNum(vm.aR(a, 1))
                if LocalIO.isLocal(num), try f(vm, a, num) { return }
                if let p = prev { try p(vm, a) } else { throw try errno(vm, "fd", EBADF) }
            }
        }
        wrap("readBytes(\(FD)Ljava/lang/Object;II)I") { vm, a, num in
            guard let e = LocalIO.ends[num] else { throw try errno(vm, "read", LocalIO.listens[num] != nil ? EINVAL : ENOTCONN) }
            let off = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4))
            guard let d = try lread(vm, num, e, "read", cnt) else { vm.ret(Int32(0)); return true }   // 終わり（Java の側で -1 にする）
            if !bufWrite(vm.aR(a, 2), off, d) { throw try errno(vm, "read", EFAULT) }
            vm.ret(Int32(d.count)); return true
        }
        wrap("writeBytes(\(FD)Ljava/lang/Object;II)I") { vm, a, num in
            guard let e = LocalIO.ends[num] else { throw try errno(vm, "write", ENOTCONN) }
            guard let d = bufRead(vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))) else { throw try errno(vm, "write", EFAULT) }
            vm.ret(Int32(try lwrite(vm, num, e, "write", d))); return true
        }
        wrap("recvfromBytes(\(FD)Ljava/lang/Object;IIILjava/net/InetSocketAddress;)I") { vm, a, num in
            guard let e = LocalIO.ends[num] else { throw try errno(vm, "recvfrom", ENOTCONN) }
            let off = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4)), flags = vm.aI(a, 5)
            guard let d = try lread(vm, num, e, "recvfrom", cnt, peek: flags & 2 != 0, dontWait: flags & 0x40 != 0) else { vm.ret(Int32(0)); return true }
            if !bufWrite(vm.aR(a, 2), off, d) { throw try errno(vm, "recvfrom", EFAULT) }
            vm.ret(Int32(d.count)); return true
        }
        for sig in ["sendtoBytes(\(FD)Ljava/lang/Object;IIILjava/net/InetAddress;I)I", "sendtoBytes(\(FD)Ljava/lang/Object;IIILjava/net/SocketAddress;)I"] {
            wrap(sig) { vm, a, num in
                guard let e = LocalIO.ends[num] else { throw try errno(vm, "sendto", ENOTCONN) }
                guard let d = bufRead(vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))) else { throw try errno(vm, "sendto", EFAULT) }
                vm.ret(Int32(try lwrite(vm, num, e, "sendto", d, dontWait: vm.aI(a, 5) & 0x40 != 0))); return true
            }
        }
        wrap("close(\(FD))V") { _, a, num in _ = a; return closeLocal(num) }
        wrap("shutdown(\(FD)I)V") { vm, a, num in
            guard let e = LocalIO.ends[num] else { throw try errno(vm, "shutdown", ENOTCONN) }
            let how = vm.aI(a, 2)
            if how == 0 || how == 2 { e.shutRead = true }
            if (how == 1 || how == 2) && !e.shutWrite { e.shutWrite = true; e.tx?.writers -= 1 }
            return true
        }
        func setNonblock(_ num: Int32, _ on: Bool) {
            LocalIO.ends[num]?.nonblock = on; LocalIO.listens[num]?.nonblock = on; LocalIO.unbound[num]?.nonblock = on
        }
        func isNonblock(_ num: Int32) -> Bool {
            LocalIO.ends[num]?.nonblock ?? LocalIO.listens[num]?.nonblock ?? LocalIO.unbound[num]?.nonblock ?? false
        }
        func accMode(_ num: Int32) -> Int32 {
            guard let e = LocalIO.ends[num] else { return 2 }
            return e.socket ? 2 : (e.tx != nil ? 1 : 0)
        }
        wrap("fcntlInt(\(FD)II)I") { vm, a, num in
            let cmd = vm.aI(a, 2), arg = vm.aI(a, 3)
            switch cmd {
            case 4: setNonblock(num, arg & 0x800 != 0); vm.ret(Int32(0))                    // F_SETFL
            case 3: vm.ret(accMode(num) | (isNonblock(num) ? 0x800 : 0))                      // F_GETFL
            case 0, 1030: vm.ret(try newDup(vm, num))                                          // F_DUPFD・F_DUPFD_CLOEXEC
            default: vm.ret(Int32(0))
            }
            return true
        }
        wrap("fcntlVoid(\(FD)I)I") { vm, a, num in
            vm.ret(vm.aI(a, 2) == 3 ? accMode(num) | (isNonblock(num) ? 0x800 : 0) : Int32(0)); return true
        }
        wrap("ioctlInt(\(FD)I)I") { vm, a, num in
            let cmd = vm.aI(a, 2)
            if cmd == 0x541b { vm.ret(Int32(LocalIO.ends[num]?.rx?.count ?? 0)); return true }   // FIONREAD
            if cmd == 0x5421 { return true }                                                   // FIONBIO（値は Java 側の Int32Ref）
            throw try errno(vm, "ioctl", ENOTTY)
        }
        wrap("isatty(\(FD))Z") { vm, _, _ in vm.ret(false); return true }
        wrap("fstat(\(FD))Landroid/system/StructStat;") { vm, a, num in
            let sockLike = LocalIO.ends[num]?.socket ?? true
            let mode: Int64 = sockLike ? 0o140777 : 0o10600
            var args: [VM.Arg] = []
            args += J(0); args += J(Int64(num)); args.append(.int(mode)); args += J(1)
            args.append(.int(Int64(myUid))); args.append(.int(Int64(myUid)))
            for v: Int64 in [0, 0, 0, 0, 0, 4096, 0] { args += J(v) }
            vm.ret(try make(vm, "Landroid/system/StructStat;", "(JJIJIIJJJJJJJ)", args)); return true
        }
        func newDup(_ vm: VM, _ num: Int32) throws -> Int32 {
            let k = allocFd(vm)
            if let e = LocalIO.ends[num] { e.refs += 1; LocalIO.ends[k] = e }
            else if let l = LocalIO.listens[num] { l.refs += 1; LocalIO.listens[k] = l }
            else if let u = LocalIO.unbound[num] { LocalIO.unbound[k] = u }
            else { throw try errno(vm, "dup", EBADF) }
            return k
        }
        wrap("dup(\(FD))\(FD)") { vm, a, num in vm.ret(try newFd(vm, try newDup(vm, num))); _ = a; return true }
        // dup2: 本物の Socket.close は「目印」を dup2 で上に重ねる。どちらが VM の中の物でも
        let prevDup2 = natives[L]?["dup2(\(FD)I)\(FD)"]
        n("dup2(\(FD)I)\(FD)") { vm, a in
            let from = fdNum(vm.aR(a, 1)), to = vm.aI(a, 2)
            if from == to { vm.ret(vm.aR(a, 1)); return }
            if LocalIO.isLocal(to) { _ = closeLocal(to) }
            if LocalIO.isLocal(from) {
                if let o = RealNet.socks.removeValue(forKey: to), o.id >= 0, let net = vm.net { _ = net("close?id=\(o.id)", []) }
                vm.vfs.fds[to] = nil
                if let e = LocalIO.ends[from] { e.refs += 1; LocalIO.ends[to] = e }
                else if let l = LocalIO.listens[from] { l.refs += 1; LocalIO.listens[to] = l }
                else if let u = LocalIO.unbound[from] { LocalIO.unbound[to] = u }
                vm.ret(try newFd(vm, to))
            } else if let p = prevDup2 { try p(vm, a) } else { throw try errno(vm, "dup2", EBADF) }
        }

        // FileInputStream.available: パイプ・VM の中のソケットは、溜まっている数
        let FIS = "Ljava/io/FileInputStream;"
        if let prevAvail = natives[FIS]?["available0()I"] {
            natives[FIS, default: [:]]["available0()I"] = { vm, a in
                if let me = vm.aR(a, 0), let e = LocalIO.ends[fdNum(getR(me, "fd"))] { vm.ret(Int32(e.rx?.count ?? 0)); return }
                try prevAvail(vm, a)
            }
        }

        // java.net.Socket の読み書き（127.0.0.1 で VM の中につながった物）
        let SIS = "Ljava/net/SocketInputStream;", SOS = "Ljava/net/SocketOutputStream;"
        let prevSR = natives[SIS]?["socketRead0(\(FD)[BIII)I"], prevSW = natives[SOS]?["socketWrite0(\(FD)[BII)V"]
        natives[SIS, default: [:]]["socketRead0(\(FD)[BIII)I"] = { vm, a in
            let num = fdNum(vm.aR(a, 1))
            guard let e = LocalIO.ends[num] else {
                if let p = prevSR { try p(vm, a); return }
                throw try vm.makeThrow("Ljava/net/SocketException;", "Socket closed")
            }
            let off = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4)), tmo = Int(vm.aI(a, 5))
            if let ch = e.rx, ch.count == 0, ch.writers > 0, !e.shutRead {
                let ok = try waitUntil(vm, ms: tmo > 0 ? tmo : nil) { ch.count > 0 || ch.writers == 0 || e.shutRead || LocalIO.ends[num] !== e }
                if LocalIO.ends[num] !== e { throw try vm.makeThrow("Ljava/net/SocketException;", "Socket closed") }
                if !ok { throw try vm.makeThrow(tmo > 0 ? "Ljava/net/SocketTimeoutException;" : "Ljava/net/SocketException;", tmo > 0 ? "Read timed out" : "Try again") }
            }
            guard let d = try lread(vm, num, e, "recv", cnt) else { vm.ret(Int32(-1)); return }
            if !bufWrite(vm.aR(a, 2), off, d) { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;") }
            vm.ret(Int32(d.count))
        }
        natives[SOS, default: [:]]["socketWrite0(\(FD)[BII)V"] = { vm, a in
            let num = fdNum(vm.aR(a, 1))
            guard let e = LocalIO.ends[num] else {
                if let p = prevSW { try p(vm, a); return }
                throw try vm.makeThrow("Ljava/net/SocketException;", "Socket closed")
            }
            guard var d = bufRead(vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))) else { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;") }
            do {
                while !d.isEmpty { let k = try lwrite(vm, num, e, "send", d); d.removeFirst(k) }
            } catch is JavaThrow { throw try vm.makeThrow("Ljava/net/SocketException;", "Broken pipe") }
        }

        // MARK: pipe・socketpair・AF_UNIX
        n("pipe2(I)[\(FD)") { vm, a in
            let ch = LChan()
            let r = LEnd(rx: ch, tx: nil, socket: false), w = LEnd(rx: nil, tx: ch, socket: false)
            let nb = vm.aI(a, 1) & 0x800 != 0
            r.nonblock = nb; w.nonblock = nb
            let rn = allocFd(vm), wn = allocFd(vm)
            LocalIO.ends[rn] = r; LocalIO.ends[wn] = w
            let arr = try vm.newArray("[\(FD)", 2)
            arr.r[0] = try newFd(vm, rn); arr.r[1] = try newFd(vm, wn)
            vm.ret(arr)
        }
        let prevPair = natives[L]?["socketpair(III\(FD)\(FD))V"]
        n("socketpair(III\(FD)\(FD))V") { vm, a in
            let dom = vm.aI(a, 1), type = vm.aI(a, 2) & 0xf
            guard dom == 1 else { if let p = prevPair { try p(vm, a); return }; throw try errno(vm, "socketpair", EOPNOTSUPP) }
            guard type == 1 || type == 5 || type == 2 else { throw try errno(vm, "socketpair", EINVAL) }   // STREAM・SEQPACKET・DGRAM（境目は保たない）
            let (x, y) = pair(family: 1)
            let nb = vm.aI(a, 2) & 0x800 != 0
            x.nonblock = nb; y.nonblock = nb
            for (k, e) in [(4, x), (5, y)] {
                guard let fd = vm.aR(a, k), let f = fd.cls.findField("descriptor") else { continue }
                let num = allocFd(vm)
                LocalIO.ends[num] = e
                fd.fp[f.slot] = Int64(num)
            }
        }
        let prevSocket = natives[L]?["socket(III)\(FD)"]
        n("socket(III)\(FD)") { vm, a in
            if vm.aI(a, 1) == 1 {   // AF_UNIX: VM の中だけ
                let type = vm.aI(a, 2) & 0xf
                guard type == 1 || type == 5 else { throw try errno(vm, "socket", 93) }
                let u = LUnbound(family: 1); u.nonblock = vm.aI(a, 2) & 0x800 != 0
                let num = allocFd(vm); LocalIO.unbound[num] = u
                vm.ret(try newFd(vm, num)); return
            }
            guard let p = prevSocket else { throw try errno(vm, "socket", 97) }
            try p(vm, a)
        }
        func unixName(_ vm: VM, _ sa: VMObject?) -> [UInt8]? {
            guard let sa, sa.cls.name == "Landroid/system/UnixSocketAddress;" else { return nil }
            return arrBytes(getR(sa, "sun_path"))
        }
        // bind: AF_UNIX は名前を覚える。127.0.0.1 の TCP は番号を覚える（listen した時に待ち受けにする）
        let prevBindSA = natives[L]?["bind(\(FD)Ljava/net/SocketAddress;)V"]
        n("bind(\(FD)Ljava/net/SocketAddress;)V") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            if let u = LocalIO.unbound[num] {
                guard let nm = unixName(vm, vm.aR(a, 2)) else { throw try errno(vm, "bind", EINVAL) }
                if LocalIO.byName[nm] != nil { throw try errno(vm, "bind", EADDRINUSE) }
                u.unixName = nm; return
            }
            if let s = RealNet.socks[num], let sa = vm.aR(a, 2), sa.cls.name != "Landroid/system/UnixSocketAddress;" {
                try vm.invokeVirtual(sa, "getPort()I")
                let port = Int32(truncatingIfNeeded: vm.retP)
                if port != 0 && LocalIO.byPort[port] != nil { throw try errno(vm, "bind", EADDRINUSE) }
                s.localPort = port != 0 ? port : freePort(); return
            }
            if let p = prevBindSA { try p(vm, a) }
        }
        let prevBindIA = natives[L]?["bind(\(FD)Ljava/net/InetAddress;I)V"]
        n("bind(\(FD)Ljava/net/InetAddress;I)V") { vm, a in
            let port = vm.aI(a, 3)
            if port != 0 && LocalIO.byPort[port] != nil { throw try errno(vm, "bind", EADDRINUSE) }
            if let p = prevBindIA { try p(vm, a) }
            // 0 番（どれでも）なら、ここで番号を決める（ServerSocket は bind の直後に番号を聞く）
            if let s = RealNet.socks[fdNum(vm.aR(a, 1))] { s.localPort = port != 0 ? port : freePort() }
        }
        // listen: VM の中からだけつながる待ち受けにする（iPad の外からは来ない）
        n("listen(\(FD)I)V") { vm, a in
            let num = fdNum(vm.aR(a, 1)), backlog = max(1, Int(vm.aI(a, 2)))
            if let l = LocalIO.listens[num] { l.backlog = backlog; return }
            if let u = LocalIO.unbound.removeValue(forKey: num) {
                guard let nm = u.unixName else { throw try errno(vm, "listen", EINVAL) }
                let l = LListen(family: 1); l.unixName = nm; l.backlog = backlog; l.nonblock = u.nonblock
                LocalIO.byName[nm] = l; LocalIO.listens[num] = l
                return
            }
            guard let s = RealNet.socks[num] else { throw try errno(vm, "listen", ENOTSOCK) }
            if s.id >= 0 { throw try errno(vm, "listen", EINVAL) }
            let port = s.localPort != 0 ? s.localPort : freePort()
            if LocalIO.byPort[port] != nil { throw try errno(vm, "listen", EADDRINUSE) }
            let l = LListen(family: s.family); l.port = port; l.backlog = backlog; l.nonblock = s.nonblock
            RealNet.socks[num] = nil
            LocalIO.byPort[port] = l; LocalIO.listens[num] = l
            vm.warnOnce("[sys] 待ち受け（listen）は VM の中からだけつながります（iPad のほかのアプリや外からは来ません）")
        }
        n("accept(\(FD)Ljava/net/SocketAddress;)\(FD)") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            guard let l = LocalIO.listens[num] else { throw try errno(vm, "accept", EINVAL) }
            if l.queue.isEmpty {
                if l.nonblock { throw try errno(vm, "accept", EAGAIN) }
                let ok = try waitUntil(vm, ms: sockTimeout(num, 20)) { !l.queue.isEmpty || l.closed }
                if !ok || l.queue.isEmpty { throw try errno(vm, "accept", l.closed ? EBADF : EAGAIN) }
            }
            let e = l.queue.removeFirst()
            let k = allocFd(vm); LocalIO.ends[k] = e
            // 相手の場所を、渡された SocketAddress に書く（本物の PlainSocketImpl は InetSocketAddress を渡す）
            if let sa = vm.aR(a, 2), l.family != 1, let ia = try inetAddr(vm, l.family == 10 ? [UInt8](repeating: 0, count: 15) + [1] : [127, 0, 0, 1]) {
                if let h = getR(sa, "holder") {
                    if let f = h.cls.findField("addr") { h.fr[f.slot] = ia }
                    setI(h, "port", Int64(e.peerPort))
                }
            }
            vm.ret(try newFd(vm, k))
        }
        // connect: 127.0.0.1 で VM の中に待ち受けがあれば、そこへつなぐ。AF_UNIX は名前で
        func connectLocal(_ vm: VM, _ num: Int32, _ l: LListen, family: Int32) throws {
            if l.queue.count >= l.backlog + 1 { throw try errno(vm, "connect", EAGAIN) }
            let (c, s) = pair(family: family)
            if family != 1 {
                let p = freePort()
                c.localPort = p; c.peerPort = l.port; s.localPort = l.port; s.peerPort = p
            } else { c.peerUnixName = l.unixName; s.unixName = l.unixName }
            if let old = RealNet.socks.removeValue(forKey: num) { c.nonblock = old.nonblock }
            if let u = LocalIO.unbound.removeValue(forKey: num) { c.nonblock = u.nonblock }
            LocalIO.ends[num] = c
            l.queue.append(s)
        }
        for sig in ["connect(\(FD)Ljava/net/InetAddress;I)V", "connect(\(FD)Ljava/net/SocketAddress;)V"] {
            let prev = natives[L]?[sig]
            let withSA = sig.contains("SocketAddress;)")
            n(sig) { vm, a in
                let num = fdNum(vm.aR(a, 1))
                if LocalIO.ends[num] != nil { throw try errno(vm, "connect", EISCONN) }
                if LocalIO.unbound[num] != nil {
                    guard withSA, let nm = unixName(vm, vm.aR(a, 2)) else { throw try errno(vm, "connect", EINVAL) }
                    guard let l = LocalIO.byName[nm] else {
                        // 本物の端末の仕組みのソケット（/dev/socket/… など）は DexVM にはない
                        throw try errno(vm, "connect", nm.first == 0 ? ECONNREFUSED : ENOENT)
                    }
                    try connectLocal(vm, num, l, family: 1); return
                }
                if RealNet.socks[num] != nil {
                    var ip: [UInt8] = [], port: Int32 = 0
                    if withSA {
                        if let sa = vm.aR(a, 2), sa.cls.name != "Landroid/system/UnixSocketAddress;" {
                            try vm.invokeVirtual(sa, "getAddress()Ljava/net/InetAddress;"); let ia = vm.retR
                            try vm.invokeVirtual(sa, "getPort()I"); port = Int32(truncatingIfNeeded: vm.retP)
                            ip = try addrBytes(vm, ia)
                        }
                    } else { ip = try addrBytes(vm, vm.aR(a, 2)); port = vm.aI(a, 3) }
                    if isLoopback(ip), let l = LocalIO.byPort[port], !l.closed {
                        try connectLocal(vm, num, l, family: RealNet.socks[num]?.family ?? 2); return
                    }
                    if isLoopback(ip) && LocalIO.byPort[port] == nil {
                        // 127.0.0.1 で VM の中に待ち受けが無い: iPad の側にも行かない（DexVMNet は私的な場所を通さない）
                        throw try errno(vm, "connect", ECONNREFUSED)
                    }
                }
                guard let p = prev else { throw try errno(vm, "connect", EBADF) }
                try p(vm, a)
            }
        }
        wrap("getsockname(\(FD))Ljava/net/SocketAddress;") { vm, a, num in
            _ = a
            if let e = LocalIO.ends[num] { vm.ret(e.family == 1 ? try unixAddr(vm, e.unixName) : try sockAddr(vm, e.family, e.localPort)); return true }
            if let l = LocalIO.listens[num] { vm.ret(l.family == 1 ? try unixAddr(vm, l.unixName) : try sockAddr(vm, l.family, l.port)); return true }
            if let u = LocalIO.unbound[num] { vm.ret(try unixAddr(vm, u.unixName)); return true }
            return false
        }
        wrap("getpeername(\(FD))Ljava/net/SocketAddress;") { vm, a, num in
            _ = a
            guard let e = LocalIO.ends[num], e.socket else { throw try errno(vm, "getpeername", ENOTCONN) }
            vm.ret(e.family == 1 ? try unixAddr(vm, e.peerUnixName) : try sockAddr(vm, e.family, e.peerPort)); return true
        }
        // 設定: VM の中のソケットの分は覚えるだけ（SO_RCVTIMEO・SO_SNDTIMEO は読む・書くで待つ長さに使う）
        let prevSetInt = natives[L]?["setsockoptInt(\(FD)III)V"]
        n("setsockoptInt(\(FD)III)V") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            LocalIO.sockOpts[num, default: [:]][Int64(vm.aI(a, 2)) << 16 | Int64(vm.aI(a, 3))] = Int64(vm.aI(a, 4))
            if LocalIO.isLocal(num) { return }
            if let p = prevSetInt { try p(vm, a) }
        }
        let prevSetTv = natives[L]?["setsockoptTimeval(\(FD)IILandroid/system/StructTimeval;)V"]
        n("setsockoptTimeval(\(FD)IILandroid/system/StructTimeval;)V") { vm, a in
            let num = fdNum(vm.aR(a, 1)), opt = Int64(vm.aI(a, 3))
            if let tv = vm.aR(a, 4), opt == 20 || opt == 21 {
                LocalIO.sockOpts[num, default: [:]][opt] = getI(tv, "tv_sec") * 1000 + getI(tv, "tv_usec") / 1000
            }
            if LocalIO.isLocal(num) { return }
            if let p = prevSetTv { try p(vm, a) }
        }
        wrap("getsockoptInt(\(FD)II)I") { vm, a, num in
            let lv = Int64(vm.aI(a, 2)), opt = Int64(vm.aI(a, 3))
            if lv == 1 && opt == 4 { vm.ret(Int32(0)); return true }                     // SO_ERROR
            if lv == 1 && opt == 3 { vm.ret(Int32(1)); return true }                     // SO_TYPE: STREAM
            if lv == 1 && opt == 30 { vm.ret(LocalIO.listens[num] != nil); return true } // SO_ACCEPTCONN
            vm.ret(Int32(truncatingIfNeeded: LocalIO.sockOpts[num]?[lv << 16 | opt] ?? 0)); return true
        }
        n("getsockoptByte(\(FD)II)I") { vm, a in
            let num = fdNum(vm.aR(a, 1)), lv = Int64(vm.aI(a, 2)), opt = Int64(vm.aI(a, 3))
            if !LocalIO.isLocal(num) && RealNet.socks[num] == nil { throw try errno(vm, "getsockopt", EBADF) }
            // IP_MULTICAST_TTL(33)=1・IP_MULTICAST_LOOP(34)=1 が Linux の初めの値
            vm.ret(Int32(truncatingIfNeeded: LocalIO.sockOpts[num]?[lv << 16 | opt] ?? ((opt == 33 || opt == 34) ? 1 : 0)))
        }
        n("getsockoptInAddr(\(FD)II)Ljava/net/InetAddress;") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            if !LocalIO.isLocal(num) && RealNet.socks[num] == nil { throw try errno(vm, "getsockopt", EBADF) }
            vm.ret(try inetAddr(vm, [0, 0, 0, 0]))   // IP_MULTICAST_IF: 決めていない（0.0.0.0）
        }
        n("getsockoptUcred(\(FD)II)Landroid/system/StructUcred;") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            guard let e = LocalIO.ends[num], e.socket, e.family == 1 else { throw try errno(vm, "getsockopt", ENOTCONN) }
            // SO_PEERCRED: 相手も同じ VM（同じプロセス）
            vm.ret(try make(vm, "Landroid/system/StructUcred;", "(III)", [.int(Int64(myPid)), .int(Int64(myUid)), .int(Int64(myUid))]))
        }

        // poll: VM の中の物が混じっていたら、前の poll（iPad のソケット・ファイル）と合わせて、どれかが用意できるまで待つ
        let prevPoll = natives[L]?["poll([Landroid/system/StructPollfd;I)I"]
        n("poll([Landroid/system/StructPollfd;I)I") { vm, a in
            guard let arr = vm.aR(a, 1) as? VMArray else { vm.ret(Int32(0)); return }
            let timeout = Int(vm.aI(a, 2))
            let pfds = arr.r.compactMap { $0 }
            let locals = pfds.filter { LocalIO.isLocal(fdNum(getR($0, "fd"))) }
            guard !locals.isEmpty, let prevPoll else {
                if let prevPoll { try prevPoll(vm, a) } else { vm.ret(Int32(0)) }
                return
            }
            func localRevents(_ p: VMObject) -> Int32 {
                let num = fdNum(getR(p, "fd")), ev = Int32(truncatingIfNeeded: getI(p, "events"))
                var r: Int32 = 0
                if let e = LocalIO.ends[num] {
                    if let ch = e.rx, ev & 1 != 0, ch.count > 0 || ch.writers == 0 || e.shutRead { r |= 1 }
                    if let ch = e.rx, ch.writers == 0 { r |= 16 }                                       // POLLHUP
                    if let ch = e.tx, ev & 4 != 0, ch.count < LChan.capacity, ch.readers > 0 { r |= 4 }
                    if let ch = e.tx, ch.readers == 0 { r |= 8 }                                        // POLLERR
                } else if let l = LocalIO.listens[num] {
                    if ev & 1 != 0, !l.queue.isEmpty { r |= 1 }
                } else if LocalIO.unbound[num] != nil {
                    r |= 16
                }
                return r
            }
            let hasRemote = locals.count < pfds.count
            let start = vm.javaNanos()
            while true {
                // 前の poll は、VM の中の物を POLLNVAL にするので、後で上書きする
                var ready = 0
                if hasRemote {
                    // VM の中の物を抜いた配列で、前の poll を待たずに呼ぶ
                    let others = pfds.filter { !LocalIO.isLocal(fdNum(getR($0, "fd"))) }
                    let sub = try vm.newArray("[Landroid/system/StructPollfd;", others.count)
                    for (i, o) in others.enumerated() { sub.r[i] = o }
                    let m = vm.aR(a, 0)!.cls.findMethod("poll([Landroid/system/StructPollfd;I)I")!
                    ready += Int(try vm.invoke(m, args: [.ref(vm.aR(a, 0)), .ref(sub), .int(0)]))
                }
                for p in locals {
                    let r = localRevents(p)
                    setI(p, "revents", Int64(Int16(truncatingIfNeeded: r)))
                    if r != 0 { ready += 1 }
                }
                if ready > 0 || timeout == 0 { vm.ret(Int32(ready)); return }
                let left: Int? = timeout < 0 ? nil : timeout - Int((vm.javaNanos() - start) / 1_000_000)
                if let left, left <= 0 { vm.ret(Int32(0)); return }
                // iPad のソケットも見ているなら 20ms ずつ。VM の中だけなら、用意ができるまで
                let slice = hasRemote ? min(left ?? 20, 20) : left
                let ok = try waitUntil(vm, ms: slice) { locals.contains { localRevents($0) != 0 } }
                if !ok && vm.sched == nil { vm.ret(Int32(0)); return }
            }
        }

        // MARK: 読む・書くの仲間
        func call(_ vm: VM, _ me: VMObject?, _ key: String, _ args: [VM.Arg]) throws -> Int64 {
            guard let me, let m = me.cls.findMethod(key) else { throw VMFatal(description: "Linux の \(key) がありません") }
            return try vm.invoke(m, args: [.ref(me)] + args)
        }
        n("readNoThrow(\(FD)[BII)I") { vm, a in
            do { vm.ret(Int32(truncatingIfNeeded: try call(vm, vm.aR(a, 0), "readBytes(\(FD)Ljava/lang/Object;II)I", [.ref(vm.aR(a, 1)), .ref(vm.aR(a, 2)), .int(Int64(vm.aI(a, 3))), .int(Int64(vm.aI(a, 4)))]))) }
            catch is JavaThrow { vm.ret(Int32(-1)) }
        }
        n("recvfromNoThrow(\(FD)[BIIILjava/net/InetSocketAddress;)I") { vm, a in
            do { vm.ret(Int32(truncatingIfNeeded: try call(vm, vm.aR(a, 0), "recvfromBytes(\(FD)Ljava/lang/Object;IIILjava/net/InetSocketAddress;)I", [.ref(vm.aR(a, 1)), .ref(vm.aR(a, 2)), .int(Int64(vm.aI(a, 3))), .int(Int64(vm.aI(a, 4))), .int(Int64(vm.aI(a, 5))), .ref(vm.aR(a, 6))]))) }
            catch is JavaThrow { vm.ret(Int32(-1)) }
        }
        // readv・writev: 1 つずつ読む・書く。足りなかったらそこで止める（本物と同じく、途中までの数を返す）
        for (name, inner) in [("readv", "readBytes"), ("writev", "writeBytes")] {
            n("\(name)(\(FD)[Ljava/lang/Object;[I[I)I") { vm, a in
                guard let bufs = vm.aR(a, 2) as? VMArray, let offs = vm.aR(a, 3) as? VMArray, let cnts = vm.aR(a, 4) as? VMArray else { throw try errno(vm, name, EINVAL) }
                var total = 0
                for i in 0..<bufs.count {
                    let c = Int(cnts.p[i]); if c == 0 { continue }
                    let k: Int64
                    do { k = try call(vm, vm.aR(a, 0), "\(inner)(\(FD)Ljava/lang/Object;II)I", [.ref(vm.aR(a, 1)), .ref(bufs.r[i]), .int(offs.p[i]), .int(Int64(c))]) }
                    catch let e as JavaThrow { if total > 0 { break }; throw e }
                    if k <= 0 { if total == 0 && k < 0 && name == "readv" { vm.ret(Int32(0)); return }; break }
                    total += Int(k)
                    if Int(k) < c { break }
                }
                vm.ret(Int32(total))
            }
        }
        // sendfile・splice: 読んで書く（iPad に本物の 0 写しは無い）
        func copyFds(_ vm: VM, _ me: VMObject?, _ out: VMObject?, _ inn: VMObject?, _ off: VMObject?, _ count: Int64, _ fn: String) throws -> Int64 {
            let chunk = 65536
            var done: Int64 = 0
            let buf = try vm.newArray("[B", chunk)
            var pos = off.map { getI($0, "value") }
            while done < count {
                let want = Int64(min(Int64(chunk), count - done))
                let k: Int64
                if let p = pos { k = try call(vm, me, "preadBytes(\(FD)Ljava/lang/Object;IIJ)I", [.ref(inn), .ref(buf), .int(0), .int(want)] + J(p)) }
                else { k = try call(vm, me, "readBytes(\(FD)Ljava/lang/Object;II)I", [.ref(inn), .ref(buf), .int(0), .int(want)]) }
                if k <= 0 { break }
                var w: Int64 = 0
                while w < k { w += try call(vm, me, "writeBytes(\(FD)Ljava/lang/Object;II)I", [.ref(out), .ref(buf), .int(w), .int(k - w)]) }
                done += k
                if pos != nil { pos! += k }
                if k < want { break }
            }
            if let off, let pos { setI(off, "value", pos) }
            _ = fn
            return done
        }
        n("sendfile(\(FD)\(FD)Landroid/system/Int64Ref;J)J") { vm, a in
            vm.ret(try copyFds(vm, vm.aR(a, 0), vm.aR(a, 1), vm.aR(a, 2), vm.aR(a, 3), vm.aJ(a, 4), "sendfile"))
        }
        n("splice(\(FD)Landroid/system/Int64Ref;\(FD)Landroid/system/Int64Ref;JI)J") { vm, a in
            // 本物は片方がパイプでないと EINVAL
            let i = fdNum(vm.aR(a, 1)), o = fdNum(vm.aR(a, 3))
            let isPipe: (Int32) -> Bool = { LocalIO.ends[$0].map { !$0.socket } ?? false }
            guard isPipe(i) || isPipe(o) else { throw try errno(vm, "splice", EINVAL) }
            if vm.aR(a, 4) != nil { throw try errno(vm, "splice", ESPIPE) }   // 書く側の位置は決められない（DexVM の都合）
            vm.ret(try copyFds(vm, vm.aR(a, 0), vm.aR(a, 3), vm.aR(a, 1), vm.aR(a, 2), vm.aJ(a, 5), "splice"))
        }
        // sendmsg・recvmsg: 中身（iov）だけ。付いてくる物（fd を渡す SCM_RIGHTS など）は渡さない
        func iovBufs(_ msg: VMObject) -> [VMObject] { (getR(msg, "msg_iov") as? VMArray)?.r.compactMap { $0 } ?? [] }
        func bbInfo(_ b: VMObject) -> (VMObject?, Int, Int) {
            let pos = Int(getI(b, "position")), lim = Int(getI(b, "limit"))
            if let hb = getR(b, "hb") { return (hb, Int(getI(b, "offset")) + pos, lim - pos) }
            return (b, pos, lim - pos)
        }
        n("sendmsg(\(FD)Landroid/system/StructMsghdr;I)I") { vm, a in
            guard let msg = vm.aR(a, 2) else { throw try errno(vm, "sendmsg", EFAULT) }
            if let ctl = getR(msg, "msg_control") as? VMArray, ctl.r.contains(where: { $0 != nil }) {
                throw try refuse(vm, "sendmsg", EOPNOTSUPP, "付いてくる物（fd を渡すなど）は DexVM では送れません")
            }
            var total: Int64 = 0
            for b in iovBufs(msg) {
                let (obj, off, cnt) = bbInfo(b)
                if cnt <= 0 { continue }
                let k = try call(vm, vm.aR(a, 0), "writeBytes(\(FD)Ljava/lang/Object;II)I", [.ref(vm.aR(a, 1)), .ref(obj), .int(Int64(off)), .int(Int64(cnt))])
                setI(b, "position", getI(b, "position") + k)
                total += k
                if Int(k) < cnt { break }
            }
            vm.ret(Int32(truncatingIfNeeded: total))
        }
        let recvmsg: NativeFn = { vm, a in
            guard let msg = vm.aR(a, 2) else { throw try errno(vm, "recvmsg", EFAULT) }
            var total: Int64 = 0
            for b in iovBufs(msg) {
                let (obj, off, cnt) = bbInfo(b)
                if cnt <= 0 { continue }
                let k: Int64
                do { k = try call(vm, vm.aR(a, 0), "recvfromBytes(\(FD)Ljava/lang/Object;IIILjava/net/InetSocketAddress;)I", [.ref(vm.aR(a, 1)), .ref(obj), .int(Int64(off)), .int(Int64(cnt)), .int(Int64(vm.aI(a, 3)) | (total > 0 ? 0x40 : 0)), .ref(nil)]) }
                catch let e as JavaThrow { if total > 0 { break }; throw e }
                if k <= 0 { break }
                setI(b, "position", getI(b, "position") + k)
                total += k
                if Int(k) < cnt { break }
            }
            if let f = msg.cls.findField("msg_control") { msg.fr[f.slot] = nil }
            setI(msg, "msg_flags", 0)
            vm.ret(Int32(truncatingIfNeeded: total))
        }
        n("recvmsg(\(FD)Landroid/system/StructMsghdr;I)I", recvmsg)
        n("recvmsgNoThrow(\(FD)Landroid/system/StructMsghdr;I)I") { vm, a in
            do { try recvmsg(vm, a) } catch is JavaThrow { vm.ret(Int32(-1)) }
        }
        n("ioctlRet(\(FD)I)I") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            if !LocalIO.isLocal(num) && RealNet.socks[num] == nil && vm.vfs.fds[num] == nil { throw try errno(vm, "ioctl", EBADF) }
            throw try errno(vm, "ioctl", ENOTTY)
        }
        n("tcdrain(\(FD))V") { vm, _ in throw try errno(vm, "tcdrain", ENOTTY) }        // 端末（tty）ではない
        n("tcsendbreak(\(FD)I)V") { vm, _ in throw try errno(vm, "tcsendbreak", ENOTTY) }

        // MARK: ファイルの仲間
        n("fchmod(\(FD)I)V") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            if vm.vfs.fds[num] == nil && !LocalIO.isLocal(num) && RealNet.socks[num] == nil { throw try errno(vm, "fchmod", EBADF) }
            // chmod と同じく、持ち主は 1 人だけなので覚えない
        }
        n("link(Ljava/lang/String;Ljava/lang/String;)V") { vm, _ in
            throw try refuse(vm, "link", EPERM, "DexVM のファイルの置き場にはハードリンクがありません")
        }
        n("symlink(Ljava/lang/String;Ljava/lang/String;)V") { vm, _ in
            throw try refuse(vm, "symlink", EPERM, "DexVM のファイルの置き場にはシンボリックリンクがありません")
        }
        n("mkfifo(Ljava/lang/String;I)V") { vm, a in
            let p = VFS.norm(try vm.nnS(vm.aR(a, 1)).string)
            if vm.vfs.exists(p) { throw try errno(vm, "mkfifo", EEXIST) }
            throw try refuse(vm, "mkfifo", EPERM, "名前の付いたパイプ（FIFO）は作れません。名前の無いパイプ（Os.pipe2）は使えます")
        }
        // memfd: 名前の無いファイル（閉じたら消える）
        n("memfd_create(Ljava/lang/String;I)\(FD)") { vm, a in
            let name = (vm.aR(a, 1) as? VMString)?.string ?? ""
            let p = "/memfd/\(LocalIO.memfdNext):\(String(name.map { $0 == "/" ? "_" : $0 }))"
            LocalIO.memfdNext += 1
            vm.vfs.mkdirs("/memfd"); vm.vfs.files[p] = []
            let num = allocFd(vm)
            vm.vfs.fds[num] = VFS.Open(path: p, pos: 0, write: true, append: false)
            vm.ret(try newFd(vm, num))
        }
        let prevClose = natives[L]?["close(\(FD))V"]
        n("close(\(FD))V") { vm, a in
            let num = fdNum(vm.aR(a, 1))
            let path = vm.vfs.fds[num]?.path
            if let p = prevClose { try p(vm, a) }
            if let path, path.hasPrefix("/memfd/"), !vm.vfs.fds.values.contains(where: { $0.path == path }),
               !LocalIO.maps.values.contains(where: { $0.path == path }) {
                _ = vm.vfs.remove(path)
            }
        }

        // MARK: mmap
        n("mmap(JJII\(FD)J)J") { vm, a in
            let addr = vm.aJ(a, 1), len = Int(vm.aJ(a, 3)), prot = vm.aI(a, 5), flags = vm.aI(a, 6)
            let fdo = vm.aR(a, 7), off = Int(vm.aJ(a, 8))
            guard len > 0, off >= 0, off % 4096 == 0 else { throw try errno(vm, "mmap", EINVAL) }
            if flags & 0x10 != 0 && addr != 0 { throw try refuse(vm, "mmap", EINVAL, "決まった番地に置く（MAP_FIXED）はできません") }
            let shared = flags & 1 != 0, anon = flags & 0x20 != 0
            var path: String? = nil
            if !anon {
                guard let o = vm.vfs.fds[fdNum(fdo)] else { throw try errno(vm, "mmap", LocalIO.isLocal(fdNum(fdo)) ? ENODEV : EBADF) }
                if shared && prot & 2 != 0 && !o.write { throw try errno(vm, "mmap", EACCES) }
                path = o.path
            }
            let p = path
            let base = NativeMem.mapBytes(size: len) {
                guard let p else { return [UInt8](repeating: 0, count: len) }
                return vm.vfs.files.pread(p, off, len) ?? []
            }
            LocalIO.maps[base] = LMap(base: base, size: len, path: path, offset: off, shared: shared, writable: prot & 2 != 0)
            vm.ret(base)
        }
        func flushMap(_ vm: VM, _ m: LMap, from: Int64, len: Int) {
            guard m.shared, m.writable, let p = m.path else { return }
            let s = max(m.base, from), e = min(m.base + Int64(m.size), from + Int64(len))
            guard e > s, var b = NativeMem.read(s, Int(e - s)) else { return }
            let pos = m.offset + Int(s - m.base)
            // ファイルの終わりを越えた所は書かない（本物も、ファイルを大きくはしない）
            let size = vm.vfs.files.size(p) ?? 0
            if pos >= size { return }
            if pos + b.count > size { b = Array(b[0..<(size - pos)]) }
            vm.vfs.files.pwrite(p, pos, b)
            vm.vfs.mtime[p] = vm.currentMillis(); vm.vfs.dirty = true
        }
        func mapAt(_ addr: Int64) -> LMap? {
            LocalIO.maps.values.first { addr >= $0.base && addr < $0.base + Int64($0.size) }
        }
        n("munmap(JJ)V") { vm, a in
            let addr = vm.aJ(a, 1)
            guard let m = LocalIO.maps[addr] else {
                if mapAt(addr) != nil { throw try refuse(vm, "munmap", EINVAL, "範囲の途中だけを外すことはできません") }
                throw try errno(vm, "munmap", EINVAL)
            }
            flushMap(vm, m, from: m.base, len: m.size)
            LocalIO.maps[addr] = nil
            NativeMem.remove(addr)
            if let p = m.path, p.hasPrefix("/memfd/"), !vm.vfs.fds.values.contains(where: { $0.path == p }),
               !LocalIO.maps.values.contains(where: { $0.path == p }) { _ = vm.vfs.remove(p) }
        }
        n("msync(JJI)V") { vm, a in
            let addr = vm.aJ(a, 1), len = Int(vm.aJ(a, 3))
            guard let m = mapAt(addr) else { throw try errno(vm, "msync", 12) }   // ENOMEM: 範囲が無い
            flushMap(vm, m, from: addr, len: len)
        }
        for sig in ["madvise(JJI)V", "mlock(JJ)V", "munlock(JJ)V"] {
            let fn = String(sig.prefix(while: { $0 != "(" }))
            n(sig) { vm, a in
                if NativeMem.find(vm.aJ(a, 1)) == nil { throw try errno(vm, fn, 12) }
                // 助言・固定は、DexVM のメモリでは意味が無い（いつもメモリの上にある）
            }
        }
        n("mincore(JJ[B)V") { vm, a in
            guard NativeMem.find(vm.aJ(a, 1)) != nil, let v = vm.aR(a, 5) as? VMArray else { throw try errno(vm, "mincore", 12) }
            for i in 0..<v.count { v.p[i] = 1 }   // 全部メモリの上にある
        }

        // MARK: プロセス・権限
        for (sig, v) in [("nativeGetppid()I", Int32(1)), ("nativeGeteuid()I", myUid), ("nativeGetgid()I", myUid), ("nativeGetegid()I", myUid)] {
            n(sig) { vm, _ in vm.ret(v) }
        }
        // 自分と同じ id にするのは本物でも通る。ほかの id は、アプリの権限では EPERM
        for (sig, fn) in [("setuid(I)V", "setuid"), ("setgid(I)V", "setgid"), ("seteuid(I)V", "seteuid"), ("setegid(I)V", "setegid")] {
            n(sig) { vm, a in if vm.aI(a, 1) != myUid { throw try errno(vm, fn, EPERM) } }
        }
        for (sig, fn) in [("setreuid(II)V", "setreuid"), ("setregid(II)V", "setregid")] {
            n(sig) { vm, a in
                for k in [1, 2] { let v = vm.aI(a, k); if v != -1 && v != myUid { throw try errno(vm, fn, EPERM) } }
            }
        }
        n("getpgid(I)I") { vm, a in
            let p = vm.aI(a, 1)
            guard p == 0 || p == myPid else { throw try errno(vm, "getpgid", ESRCH) }
            vm.ret(LocalIO.pgid != 0 ? LocalIO.pgid : myPid)
        }
        n("setpgid(II)V") { vm, a in
            let p = vm.aI(a, 1), g = vm.aI(a, 2)
            guard p == 0 || p == myPid else { throw try errno(vm, "setpgid", ESRCH) }
            guard g == 0 || g == myPid else { throw try errno(vm, "setpgid", EPERM) }
            LocalIO.pgid = myPid
        }
        n("setsid()I") { vm, _ in
            if LocalIO.sid == myPid { throw try errno(vm, "setsid", EPERM) }   // もう長（リーダー）
            LocalIO.sid = myPid; LocalIO.pgid = myPid
            vm.ret(myPid)
        }
        n("kill(II)V") { vm, a in
            let p = vm.aI(a, 1), sig = vm.aI(a, 2)
            guard sig >= 0 && sig <= 64 else { throw try errno(vm, "kill", EINVAL) }
            if p == myPid || p == 0 {
                if sig == 0 { return }   // 生きているかの問い
                throw try refuse(vm, "kill", EPERM, "自分への合図 \(sig) はまだ受けていません（アプリの再起動の作業で扱います）")
            }
            if p == -1 { throw try errno(vm, "kill", EPERM) }
            throw try errno(vm, "kill", ESRCH)   // ほかのプロセスは、この VM には居ない
        }
        n("waitpid(ILandroid/system/Int32Ref;I)I") { vm, _ in
            throw try errno(vm, "waitpid", ECHILD)   // 子のプロセスは作れないので、いつも居ない
        }
        for sig in ["execv(Ljava/lang/String;[Ljava/lang/String;)V", "execve(Ljava/lang/String;[Ljava/lang/String;[Ljava/lang/String;)V"] {
            n(sig) { vm, a in
                let p = (vm.aR(a, 1) as? VMString)?.string ?? ""
                if !p.isEmpty && !vm.vfs.exists(VFS.norm(p)) { throw try errno(vm, "execve", ENOENT) }
                throw try refuse(vm, "execve", EACCES, "iPad の上では、ほかのプログラムを動かせません（\(p.split(separator: "/").last ?? "")）")
            }
        }
        n("prctl(IJJJJ)I") { vm, a in
            let opt = vm.aI(a, 1), a2 = vm.aJ(a, 2)
            switch opt {
            case 3: vm.ret(Int32(LocalIO.dumpable))                                     // PR_GET_DUMPABLE
            case 4: guard a2 == 0 || a2 == 1 else { throw try errno(vm, "prctl", EINVAL) }; LocalIO.dumpable = a2; vm.ret(Int32(0))
            case 15: vm.ret(Int32(0))                                                   // PR_SET_NAME（名前は Java の Thread の方）
            case 1, 36, 0x53564d41: vm.ret(Int32(0))                                    // PR_SET_PDEATHSIG・PR_SET_CHILD_SUBREAPER・PR_SET_VMA
            case 38: guard a2 == 1 else { throw try errno(vm, "prctl", EINVAL) }; LocalIO.noNewPrivs = 1; vm.ret(Int32(0))
            case 39: vm.ret(Int32(LocalIO.noNewPrivs))
            case 23: vm.ret(Int32(0))                                                   // PR_CAPBSET_READ: 何も持たない
            case 22, 21: vm.ret(Int32(2))                                               // PR_GET_SECCOMP: 2（アプリは seccomp の中）
            default: throw try errno(vm, "prctl", EINVAL)
            }
        }
        n("capget(Landroid/system/StructCapUserHeader;)[Landroid/system/StructCapUserData;") { vm, a in
            guard let h = vm.aR(a, 1) else { throw try errno(vm, "capget", EFAULT) }
            let pid = getI(h, "pid")
            guard pid == 0 || pid == Int64(myPid) else { throw try errno(vm, "capget", ESRCH) }
            // アプリは能力（capability）を何も持たない
            let arr = try vm.newArray("[Landroid/system/StructCapUserData;", 2)
            for i in 0..<2 { arr.r[i] = try make(vm, "Landroid/system/StructCapUserData;", "(III)", [.int(0), .int(0), .int(0)]) }
            vm.ret(arr)
        }
        n("capset(Landroid/system/StructCapUserHeader;[Landroid/system/StructCapUserData;)V") { vm, a in
            for case let d? in (vm.aR(a, 2) as? VMArray)?.r ?? [] {
                if getI(d, "effective") != 0 || getI(d, "permitted") != 0 || getI(d, "inheritable") != 0 { throw try errno(vm, "capset", EPERM) }
            }
        }
        n("getrlimit(I)Landroid/system/StructRlimit;") { vm, a in
            let inf: Int64 = -1   // RLIM_INFINITY
            let v: (Int64, Int64)
            switch vm.aI(a, 1) {
            case 7: v = (1024, 32768)                 // RLIMIT_NOFILE（IOUtil.fdLimit と同じ 1024）
            case 3: v = (8 << 20, inf)                // RLIMIT_STACK
            case 4: v = (0, inf)                      // RLIMIT_CORE
            case 6: v = (inf, inf)                    // RLIMIT_NPROC
            case 8: v = (64 << 10, 64 << 10)          // RLIMIT_MEMLOCK
            case 13, 14: v = (0, 0)                   // RLIMIT_NICE・RLIMIT_RTPRIO
            case 0...15: v = (inf, inf)
            default: throw try errno(vm, "getrlimit", EINVAL)
            }
            vm.ret(try make(vm, "Landroid/system/StructRlimit;", "(JJ)", J(v.0) + J(v.1)))
        }
        // ユーザーの名前（bionic と同じ形: uid 10100 → u0_a100）
        func pw(_ vm: VM, _ uid: Int32) throws -> VMObject? {
            let named: [Int32: String] = [0: "root", 1000: "system", 2000: "shell", 9999: "nobody"]
            var name: String
            if let s = named[uid] { name = s }
            else if uid >= 10000 && uid < 20000 { name = "u0_a\(uid - 10000)" }
            else { return nil }
            let dir = uid == 0 ? "/" : uid >= 10000 ? "/data" : "/"
            name = name.isEmpty ? "?" : name
            return try make(vm, "Landroid/system/StructPasswd;", "(Ljava/lang/String;IILjava/lang/String;Ljava/lang/String;)",
                            [S(vm, name), .int(Int64(uid)), .int(Int64(uid)), S(vm, dir), S(vm, "/system/bin/sh")])
        }
        n("getpwuid(I)Landroid/system/StructPasswd;") { vm, a in vm.ret(try pw(vm, vm.aI(a, 1))) }
        n("getpwnam(Ljava/lang/String;)Landroid/system/StructPasswd;") { vm, a in
            let s = try vm.nnS(vm.aR(a, 1)).string
            let named: [String: Int32] = ["root": 0, "system": 1000, "shell": 2000, "nobody": 9999]
            if let u = named[s] { vm.ret(try pw(vm, u)); return }
            if s.hasPrefix("u0_a"), let k = Int32(s.dropFirst(4)), k >= 0, k < 10000 { vm.ret(try pw(vm, 10000 + k)); return }
            vm.ret(nil as VMObject?)
        }
        n("uname()Landroid/system/StructUtsname;") { vm, _ in
            // System.getProperty("os.version") の 6.1 と合わせる
            vm.ret(try make(vm, "Landroid/system/StructUtsname;", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)",
                            [S(vm, "Linux"), S(vm, "localhost"), S(vm, "6.1.0-dexvm"), S(vm, "#1 SMP PREEMPT DexVM"), S(vm, "aarch64")]))
        }
        n("environ()[Ljava/lang/String;") { vm, _ in
            let kv = VM.androidEnv.sorted { $0.key < $1.key }
            let arr = try vm.newArray("[Ljava/lang/String;", kv.count)
            for (i, e) in kv.enumerated() { arr.r[i] = vm.str("\(e.key)=\(e.value)") }
            vm.ret(arr)
        }
        n("strsignal(I)Ljava/lang/String;") { vm, a in
            let names = ["Unknown signal 0", "Hangup", "Interrupt", "Quit", "Illegal instruction", "Trace/breakpoint trap", "Aborted", "Bus error",
                         "Floating point exception", "Killed", "User signal 1", "Segmentation fault", "User signal 2", "Broken pipe", "Alarm clock",
                         "Terminated", "Stack fault", "Child exited", "Continue", "Stopped (signal)", "Stopped", "Stopped (tty input)",
                         "Stopped (tty output)", "Urgent I/O condition", "CPU time limit exceeded", "File size limit exceeded",
                         "Virtual timer expired", "Profiling timer expired", "Window size changed", "I/O possible", "Power failure", "Bad system call"]
            let s = vm.aI(a, 1)
            if s >= 0 && Int(s) < names.count { vm.ret(names[Int(s)]) }
            else if s >= 32 && s <= 64 { vm.ret("Real-time signal \(s - 32)") }
            else { vm.ret("Unknown signal \(s)") }
        }
        n("dladdr(J)Landroid/system/StructDlInfo;") { vm, _ in
            vm.ret(nil as VMObject?)   // Java から見える共有ライブラリの番地は無い（ネイティブ部品は別の番地の空間）
        }

        // MARK: 名前・番地
        n("inet_pton(ILjava/lang/String;)Ljava/net/InetAddress;") { vm, a in
            let fam = vm.aI(a, 1), s = try vm.nnS(vm.aR(a, 2)).string
            func v4(_ s: Substring) -> [UInt8]? {
                let parts = s.split(separator: ".", omittingEmptySubsequences: false)
                guard parts.count == 4 else { return nil }
                var out: [UInt8] = []
                for p in parts {
                    guard !p.isEmpty, p.count <= 3, p.allSatisfy({ $0.isASCII && $0.isNumber }), let v = Int(p), v <= 255 else { return nil }
                    if p.count > 1 && p.first == "0" { return nil }
                    out.append(UInt8(v))
                }
                return out
            }
            func v6(_ s: String) -> [UInt8]? {
                var str = Substring(s)
                var tail4: [UInt8] = []
                if let lastColon = str.lastIndex(of: ":"), str[str.index(after: lastColon)...].contains(".") {
                    guard let b = v4(str[str.index(after: lastColon)...]) else { return nil }
                    tail4 = b; str = str[...lastColon]
                    if str.hasSuffix(":") && !str.hasSuffix("::") { str = str.dropLast() }
                }
                var halves: [String] = []
                do {
                    var cur = "", prev: Character? = nil, i = str.startIndex
                    while i < str.endIndex {
                        let c = str[i]
                        if c == ":" && prev == ":" { cur.removeLast(); halves.append(cur); cur = ""; prev = nil; i = str.index(after: i); continue }
                        cur.append(c); prev = c; i = str.index(after: i)
                    }
                    halves.append(cur)
                }
                guard halves.count <= 2 else { return nil }
                func groups(_ h: String) -> [UInt16]? {
                    if h.isEmpty { return [] }
                    var g: [UInt16] = []
                    for x in h.split(separator: ":", omittingEmptySubsequences: false) {
                        guard !x.isEmpty, x.count <= 4, let v = UInt16(x, radix: 16) else { return nil }
                        g.append(v)
                    }
                    return g
                }
                guard let a = groups(halves[0]), let b = halves.count == 2 ? groups(halves[1]) : [] else { return nil }
                let need = 8 - tail4.count / 2
                var all: [UInt16]
                if halves.count == 2 { guard a.count + b.count < need else { return nil }; all = a + [UInt16](repeating: 0, count: need - a.count - b.count) + b }
                else { guard a.count == need else { return nil }; all = a }
                var out: [UInt8] = []
                for g in all { out.append(UInt8(g >> 8)); out.append(UInt8(g & 0xff)) }
                return out + tail4
            }
            let b: [UInt8]?
            switch fam {
            case 2: b = v4(Substring(s))
            case 10: b = v6(s)
            default: throw try errno(vm, "inet_pton", 97)   // EAFNOSUPPORT
            }
            guard let b else { vm.ret(nil as VMObject?); return }
            vm.ret(try inetAddr(vm, b, s))
        }
        // 網の口（インターフェース）: DexVM の中から見えるのは lo だけ（外への通信は iPad に頼むので、VM には自分の外向きの番地が無い）
        n("getifaddrs()[Landroid/system/StructIfaddrs;") { vm, _ in
            vm.warnOnce("[sys] 網の口（getifaddrs）は lo（127.0.0.1・::1）だけを見せます。iPad の外向きの番地は VM に渡していません")
            let arr = try vm.newArray("[Landroid/system/StructIfaddrs;", 2)
            let flags: Int64 = 0x1 | 0x8 | 0x40 | 0x10000   // IFF_UP・IFF_LOOPBACK・IFF_RUNNING・IFF_LOWER_UP
            arr.r[0] = try make(vm, "Landroid/system/StructIfaddrs;", "(Ljava/lang/String;ILjava/net/InetAddress;Ljava/net/InetAddress;Ljava/net/InetAddress;[B)",
                                [S(vm, "lo"), .int(flags), .ref(try inetAddr(vm, [127, 0, 0, 1])), .ref(try inetAddr(vm, [255, 0, 0, 0])), .ref(nil), .ref(nil)])
            arr.r[1] = try make(vm, "Landroid/system/StructIfaddrs;", "(Ljava/lang/String;ILjava/net/InetAddress;Ljava/net/InetAddress;Ljava/net/InetAddress;[B)",
                                [S(vm, "lo"), .int(flags), .ref(try inetAddr(vm, [UInt8](repeating: 0, count: 15) + [1])),
                                 .ref(try inetAddr(vm, [UInt8](repeating: 255, count: 16))), .ref(nil), .ref(nil)])
            vm.ret(arr)
        }
        n("if_nametoindex(Ljava/lang/String;)I") { vm, a in vm.ret(Int32((vm.aR(a, 1) as? VMString)?.string == "lo" ? 1 : 0)) }
        n("if_indextoname(I)Ljava/lang/String;") { vm, a in vm.ret(vm.aI(a, 1) == 1 ? vm.str("lo") as VMObject : nil) }
        func ifName(_ vm: VM, _ a: Int, _ k: Int, _ fn: String) throws {
            let nm = (vm.aR(a, k) as? VMString)?.string ?? ""
            if nm != "lo" { throw try errno(vm, fn, ENODEV) }
        }
        n("ioctlFlags(\(FD)Ljava/lang/String;)I") { vm, a in try ifName(vm, a, 2, "ioctl"); vm.ret(Int32(0x1 | 0x8 | 0x40)) }
        n("ioctlMTU(\(FD)Ljava/lang/String;)I") { vm, a in try ifName(vm, a, 2, "ioctl"); vm.ret(Int32(65536)) }
        n("ioctlInetAddress(\(FD)ILjava/lang/String;)Ljava/net/InetAddress;") { vm, a in
            try ifName(vm, a, 3, "ioctl")
            switch vm.aI(a, 2) {
            case 0x8915: vm.ret(try inetAddr(vm, [127, 0, 0, 1]))        // SIOCGIFADDR
            case 0x891b: vm.ret(try inetAddr(vm, [255, 0, 0, 0]))        // SIOCGIFNETMASK
            case 0x8919: throw try errno(vm, "ioctl", EINVAL)            // SIOCGIFBRDADDR: lo には無い
            default: throw try errno(vm, "ioctl", EINVAL)
            }
        }
        // MARK: android.net.LocalSocket（本物は libandroid_runtime の JNI）。VM の中の AF_UNIX につなぐ
        let LSI = "Landroid/net/LocalSocketImpl;"
        func ioex(_ vm: VM, _ msg: String) throws -> Error { try vm.makeThrow("Ljava/io/IOException;", msg) }
        func localName(_ vm: VM, _ a: Int) throws -> [UInt8] {
            let nm = Array(try vm.nnS(vm.aR(a, 2)).string.utf8)
            switch vm.aI(a, 3) {
            case 0: return [0] + nm                                   // ABSTRACT
            case 1: return Array("/dev/socket/".utf8) + nm            // RESERVED
            default: return nm                                         // FILESYSTEM
            }
        }
        natives[LSI, default: [:]]["bindLocal(\(FD)Ljava/lang/String;I)V"] = { vm, a in
            let num = fdNum(vm.aR(a, 1)), nm = try localName(vm, a)
            guard let u = LocalIO.unbound[num] else { throw try ioex(vm, "Invalid argument") }
            if LocalIO.byName[nm] != nil { throw try ioex(vm, "Address already in use") }
            u.unixName = nm
        }
        natives[LSI, default: [:]]["connectLocal(\(FD)Ljava/lang/String;I)V"] = { vm, a in
            let num = fdNum(vm.aR(a, 1)), nm = try localName(vm, a)
            guard LocalIO.unbound[num] != nil else { throw try ioex(vm, "Transport endpoint is already connected") }
            guard let l = LocalIO.byName[nm], !l.closed else {
                if vm.aI(a, 3) == 1 { vm.warnOnce("[sys] 端末の仕組みのソケット /dev/socket/\((try? vm.nnS(vm.aR(a, 2)).string) ?? "") は DexVM にはありません") }
                throw try ioex(vm, vm.aI(a, 3) == 0 ? "Connection refused" : "No such file or directory")
            }
            do { try connectLocal(vm, num, l, family: 1) } catch is JavaThrow { throw try ioex(vm, "Try again") }
        }
        natives[LSI, default: [:]]["getPeerCredentials_native(\(FD))Landroid/net/Credentials;"] = { vm, a in
            guard let e = LocalIO.ends[fdNum(vm.aR(a, 1))], e.socket else { throw try ioex(vm, "Transport endpoint is not connected") }
            vm.ret(try make(vm, "Landroid/net/Credentials;", "(III)", [.int(Int64(myPid)), .int(Int64(myUid)), .int(Int64(myUid))]))
        }
        func lsEnd(_ vm: VM, _ fdo: VMObject?) throws -> (Int32, LEnd) {
            let num = fdNum(fdo)
            guard let e = LocalIO.ends[num] else { throw try ioex(vm, "socket not created") }
            return (num, e)
        }
        func lsRead(_ vm: VM, _ num: Int32, _ e: LEnd, _ n: Int) throws -> [UInt8]? {
            do { return try lread(vm, num, e, "read", n) } catch is JavaThrow { throw try ioex(vm, "Try again") }
        }
        func lsWrite(_ vm: VM, _ num: Int32, _ e: LEnd, _ b: [UInt8]) throws {
            var d = b
            do { while !d.isEmpty { let k = try lwrite(vm, num, e, "write", d); d.removeFirst(k) } }
            catch is JavaThrow { throw try ioex(vm, "Broken pipe") }
        }
        natives[LSI, default: [:]]["read_native(\(FD))I"] = { vm, a in
            let (num, e) = try lsEnd(vm, vm.aR(a, 1))
            guard let d = try lsRead(vm, num, e, 1), let x = d.first else { vm.ret(Int32(-1)); return }
            vm.ret(Int32(x))
        }
        natives[LSI, default: [:]]["readba_native([BII\(FD))I"] = { vm, a in
            let (num, e) = try lsEnd(vm, vm.aR(a, 4))
            let off = Int(vm.aI(a, 2)), cnt = Int(vm.aI(a, 3))
            if cnt == 0 { vm.ret(Int32(0)); return }
            guard let d = try lsRead(vm, num, e, cnt), !d.isEmpty else { vm.ret(Int32(-1)); return }
            if !bufWrite(vm.aR(a, 1), off, d) { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;") }
            vm.ret(Int32(d.count))
        }
        natives[LSI, default: [:]]["write_native(I\(FD))V"] = { vm, a in
            let (num, e) = try lsEnd(vm, vm.aR(a, 2))
            try lsWrite(vm, num, e, [UInt8(truncatingIfNeeded: vm.aI(a, 1))])
        }
        natives[LSI, default: [:]]["writeba_native([BII\(FD))V"] = { vm, a in
            let (num, e) = try lsEnd(vm, vm.aR(a, 4))
            guard let d = bufRead(vm.aR(a, 1), Int(vm.aI(a, 2)), Int(vm.aI(a, 3))) else { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;") }
            try lsWrite(vm, num, e, d)
        }

        // MARK: Runtime.exec・ProcessBuilder（java.lang.UNIXProcess）: iPad ではほかのプログラムを動かせないので、本物と同じ形の IOException
        let UP = "Ljava/lang/UNIXProcess;"
        natives[UP, default: [:]]["initIDs()V"] = { _, _ in }
        natives[UP, default: [:]]["forkAndExec([B[BI[BI[B[IZ)I"] = { vm, a in
            let prog = String(decoding: arrBytes(vm.aR(a, 1)).prefix { $0 != 0 }, as: UTF8.self)
            vm.warnOnce("[sys] ほかのプログラムを動かす（Runtime.exec・ProcessBuilder）は断りました: iPad の上ではできません（\(prog.split(separator: "/").last ?? "")）")
            throw try ioex(vm, "error=13, Permission denied")
        }
        natives[UP, default: [:]]["waitForProcessExit(I)I"] = { vm, _ in vm.ret(Int32(-1)) }
        natives[UP, default: [:]]["destroyProcess(I)V"] = { _, _ in }
        natives["Ljava/lang/ProcessEnvironment;", default: [:]]["environ()[[B"] = { vm, _ in
            let kv = VM.androidEnv.sorted { $0.key < $1.key }
            let arr = try vm.newArray("[[B", kv.count * 2)
            for (i, e) in kv.enumerated() { arr.r[2 * i] = try bytes(vm, Array(e.key.utf8)); arr.r[2 * i + 1] = try bytes(vm, Array(e.value.utf8)) }
            vm.ret(arr)
        }

        _ = (ENOENT, ECHILD, ENOSYS, ECONNREFUSED, old)
    }
}
