// ネイティブ部品が直接呼ぶシステムの呼び出し（svc）の残り
//
// NativeSyscalls.swift の rawSyscall が知らない番号はここへ来る。
// - 本当に動かせるものは動かす（timerfd・inotify・pselect6・preadv・splice・ソケット など）
// - iPad ではできない・Android のアプリにも許されないものは、本物の Android と同じ errno で断る（1 回だけログ）
// - 「動いたふり」はしない
//
// ソケットは Java の側（libcore.io.Linux の natives）を通す。
// そうすると、Java の通信と同じ道（iPad では DexVMNet: 私的な番地の遮断・TLS の照合など）をそのまま使える。

/// timerfd（期限が来ると読めるようになる fd）
final class NTimerFd {
    var clock: Int64 = 1
    var nonblock = false
    var next: Int64 = 0        // 次の期限（その時計の ns）。0 = 止まっている
    var interval: Int64 = 0
    var refs = 1
}

/// inotify（ファイルの変わりを知らせる fd）。DexVM のファイルの置き場を見比べて作る
final class NInotify {
    struct Snap: Equatable {
        var exists = false, isDir = false, mtime: Int64 = 0, size = 0
        var kids: [String: Int64] = [:]   // 中の名前 → 時刻
    }
    var nonblock = false
    var watches: [Int32: (path: String, mask: UInt32, snap: Snap)] = [:]
    var nextWd: Int32 = 1
    var queue: [UInt8] = []
    var refs = 1
}

/// signalfd: DexVM には合図を送ってくる相手がいないので、読めるようにはならない（本当にそうなので、ふりではない）
final class NSignalFd { var nonblock = false; var mask: UInt64 = 0; var refs = 1 }

/// pidfd: 自分のプロセスだけ。終わらないので読めるようにはならない
final class NPidFd { var refs = 1 }

extension NativeRuntime {
    // MARK: Java の側を呼ぶ道具（ソケット）
    static let jFD = "Ljava/io/FileDescriptor;"

    func jOs() throws -> VMObject {
        if let o = jOsCache { return o }
        let c = try vm.findClass("Llibcore/io/Libcore;"); try vm.ensureInit(c)
        for name in ["rawOs", "os"] {
            if let f = c.fields[name], let o = c.sr[f.slot] { jOsCache = o; return o }
        }
        throw VMFatal(description: "libcore.io.Libcore.rawOs がありません")
    }
    /// Java の Linux のメソッドを呼ぶ。errno の例外は -errno で返す（それ以外の例外は EIO）
    func jCall(_ key: String, _ args: [VM.Arg]) throws -> (Int64, VMObject?) {
        let os = try jOs()
        guard let m = os.cls.findMethod(key) else { throw VMFatal(description: "Linux の \(key) がありません") }
        do {
            let v = try vm.invoke(m, args: [.ref(os)] + args)
            if key.hasSuffix(")V") { return (0, nil) }                                         // 戻り値の無いメソッドは、うまくいけば 0
            if key.hasSuffix(";") { return (0, vm.retR) }                                      // 物を返すメソッド
            return (v, nil)
        } catch let t as JavaThrow {
            if let f = t.obj.cls.findField("errno") { return (-Int64(t.obj.fp[f.slot]), nil) }
            let name = t.obj.cls.name
            if name.contains("SocketTimeout") { return (-110, nil) }
            if name.contains("ConnectException") { return (-111, nil) }
            warnOnce("[sys] ネイティブ部品の通信で Java の例外 \(name) が出ました（EIO として返します）")
            return (-5, nil)
        }
    }
    func jFdObj(_ n: Int32) throws -> VMObject {
        let c = try vm.findClass(Self.jFD); try vm.ensureInit(c)
        let o = vm.newObject(c)
        _ = try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
        if let f = c.findField("descriptor") { o.fp[f.slot] = Int64(n) }
        return o
    }
    func jFdNum(_ o: VMObject?) -> Int32 {
        guard let o, let f = o.cls.findField("descriptor") else { return -1 }
        return Int32(truncatingIfNeeded: o.fp[f.slot])
    }
    /// Java の側が持っている fd か（iPad の外への通信・待ち受け・まだつながっていない AF_UNIX）
    func jIsJava(_ fd: Int32) -> Bool {
        RealNet.socks[fd] != nil || LocalIO.listens[fd] != nil || LocalIO.unbound[fd] != nil
    }
    func jBytes(_ b: [UInt8]) throws -> VMArray {
        let a = try vm.newArray("[B", b.count)
        for (i, x) in b.enumerated() { a.p[i] = Int64(Int8(bitPattern: x)) }
        return a
    }
    func jArr(_ o: VMObject?) -> [UInt8] {
        guard let a = o as? VMArray else { return [] }
        return (0..<a.count).map { UInt8(truncatingIfNeeded: a.p[$0]) }
    }
    func jMake(_ cls: String, _ sig: String, _ args: [VM.Arg]) throws -> VMObject {
        let c = try vm.findClass(cls); try vm.ensureInit(c)
        let o = vm.newObject(c)
        guard let m = c.findMethod("<init>\(sig)V") else { throw VMFatal(description: "\(cls) の <init>\(sig)V がありません") }
        _ = try vm.invoke(m, args: [.ref(o)] + args)
        return o
    }
    func jInet(_ b: [UInt8]) throws -> VMObject? {
        let c = try vm.findClass("Ljava/net/InetAddress;"); try vm.ensureInit(c)
        do {
            _ = try vm.invoke(c.findMethod("getByAddress(Ljava/lang/String;[B)Ljava/net/InetAddress;")!, args: [.ref(nil), .ref(try jBytes(b))])
        } catch is JavaThrow { return nil }
        return vm.retR
    }

    /// 番地（struct sockaddr）を読む
    enum NAddr { case inet([UInt8], Int32), unix([UInt8]), bad }
    func nReadAddr(_ p: UInt64, _ len: Int) throws -> NAddr {
        guard p != 0, len >= 2 else { return .bad }
        let fam = try mem.r16(p)
        let be16 = { (a: UInt64) throws -> Int32 in let b = try self.mem.read(a, 2); return Int32(b[0]) << 8 | Int32(b[1]) }
        switch fam {
        case 2: guard len >= 8 else { return .bad }; return .inet(try mem.read(p + 4, 4), try be16(p + 2))
        case 10: guard len >= 24 else { return .bad }; return .inet(try mem.read(p + 8, 16), try be16(p + 2))
        case 1:
            var b = try mem.read(p + 2, max(0, min(len - 2, 108)))
            if b.first != 0, let z = b.firstIndex(of: 0) { b = Array(b[..<z]) }   // ファイルの名前は NUL まで（抽象の名前は先頭が 0）
            return .unix(b)
        default: return .bad
        }
    }
    /// Java の SocketAddress を struct sockaddr にして書く（addrlen* も直す）
    func nWriteAddr(_ sa: VMObject?, _ p: UInt64, _ lenp: UInt64) throws {
        guard p != 0, lenp != 0, let sa else { return }
        let cap = Int(try mem.r32(lenp))
        var out: [UInt8]
        if sa.cls.name.contains("UnixSocketAddress") {
            let path = sa.cls.findField("sun_path").map { jArr(sa.fr[$0.slot]) } ?? []
            out = [1, 0] + path + (path.first == 0 ? [] : [0])
        } else {
            try vm.invokeVirtual(sa, "getAddress()Ljava/net/InetAddress;"); let ia = vm.retR
            try vm.invokeVirtual(sa, "getPort()I"); let port = Int(truncatingIfNeeded: vm.retP)
            var ip: [UInt8] = []
            if let ia { try vm.invokeVirtual(ia, "getAddress()[B"); ip = jArr(vm.retR) }
            let pb: [UInt8] = [UInt8(port >> 8 & 0xff), UInt8(port & 0xff)]
            if ip.count == 16 { out = [10, 0] + pb + [0, 0, 0, 0] + ip + [0, 0, 0, 0] }
            else { out = [2, 0] + pb + (ip.count == 4 ? ip : [0, 0, 0, 0]) + [UInt8](repeating: 0, count: 8) }
        }
        try mem.write(p, Array(out.prefix(cap)))
        try mem.w32(lenp, UInt32(out.count))
    }
    func jSockAddr(_ a: NAddr) throws -> VMObject? {
        switch a {
        case .inet(let ip, let port):
            return try jMake("Ljava/net/InetSocketAddress;", "(Ljava/net/InetAddress;I)", [.ref(try jInet(ip)), .int(Int64(port))])
        case .unix(let name):
            return try jMake("Landroid/system/UnixSocketAddress;", "([B)", [.ref(try jBytes(name))])
        case .bad: return nil
        }
    }

    /// Java の poll で、Java の側の fd が読める・書けるかを見る（ms ミリ秒まで待つ）
    func jPoll(_ list: [(Int32, UInt32)], ms: Int32) throws -> [Int32: UInt32] {
        if list.isEmpty { return [:] }
        let arr = try vm.newArray("[Landroid/system/StructPollfd;", list.count)
        var objs: [VMObject] = []
        for (i, (fd, ev)) in list.enumerated() {
            let o = try jMake("Landroid/system/StructPollfd;", "()", [])
            if let f = o.cls.findField("fd") { o.fr[f.slot] = try jFdObj(fd) }
            if let f = o.cls.findField("events") { o.fp[f.slot] = Int64(Int16(truncatingIfNeeded: ev)) }
            arr.r[i] = o; objs.append(o)
        }
        let (n, _) = try jCall("poll([Landroid/system/StructPollfd;I)I", [.ref(arr), .int(Int64(ms))])
        var out: [Int32: UInt32] = [:]
        if n < 0 { return out }
        for (i, o) in objs.enumerated() {
            if let f = o.cls.findField("revents") { out[list[i].0] = UInt32(UInt16(truncatingIfNeeded: o.fp[f.slot])) }
        }
        return out
    }

    // MARK: 新しい種類の fd の様子
    func nExtraReady(_ fd: Int32, _ ev: UInt32) -> UInt32? {
        if let t = timerfds[fd] { return (t.next != 0 && nClock(t.clock) >= t.next ? 1 : 0) & ev }
        if let n = inotifies[fd] { nInotifyScan(n); return (n.queue.isEmpty ? 0 : 1) & ev }
        if signalfds[fd] != nil || pidfds[fd] != nil { return 0 }
        return nil
    }
    /// 時計（timerfd の）。0 = REALTIME、ほかは MONOTONIC と同じ
    func nClock(_ id: Int64) -> Int64 {
        if id == 0 || id == 8 { let t = NativeClock.ts(realtime: true); return t.0 * 1_000_000_000 + t.1 }
        return vm.javaNanos()
    }
    /// 待つ間に起きないといけない一番近い時刻（Java の時計で）
    func nTimerDeadline(_ fds: [Int32]) -> Int64? {
        var best: Int64? = nil
        for fd in fds {
            guard let t = timerfds[fd], t.next != 0 else { continue }
            let d = vm.javaNanos() + max(0, t.next - nClock(t.clock))
            best = best.map { min($0, d) } ?? d
        }
        if fds.contains(where: { inotifies[$0] != nil }) {   // ファイルの変わりは見比べるしかないので 200 ms ごと
            let d = vm.javaNanos() + 200_000_000
            best = best.map { min($0, d) } ?? d
        }
        return best
    }

    func nSnap(_ path: String) -> NInotify.Snap {
        var s = NInotify.Snap()
        let fs = vm.vfs
        if fs.dirs.contains(path) || path == "/" {
            s.exists = true; s.isDir = true
            for k in fs.list(path) ?? [] {
                let full = path == "/" ? "/" + k : path + "/" + k
                s.kids[k] = (fs.mtime[full] ?? 0) &* 31 &+ Int64(fs.files.size(full) ?? -1)
            }
        } else if let sz = fs.files.size(path) {
            s.exists = true; s.size = sz; s.mtime = fs.mtime[path] ?? 0
        }
        return s
    }
    func nInotifyScan(_ n: NInotify) {
        func push(_ wd: Int32, _ mask: UInt32, _ name: String?) {
            var nm: [UInt8] = name.map { Array($0.utf8) + [UInt8(0)] } ?? []
            while nm.count % 4 != 0 { nm.append(0) }
            var e: [UInt8] = []
            for v in [UInt32(bitPattern: wd), mask, 0, UInt32(nm.count)] { for k in 0..<4 { e.append(UInt8(truncatingIfNeeded: v >> (8 * UInt32(k)))) } }
            n.queue += e + nm
        }
        for wd in n.watches.keys.sorted() {
            guard let w = n.watches[wd] else { continue }
            let now = nSnap(w.path)
            if now == w.snap { continue }
            let m = w.mask
            if !now.exists {
                if m & 0x400 != 0 { push(wd, 0x400, nil) }
                push(wd, 0x8000, nil)                                                 // IN_IGNORED
                n.watches[wd] = nil; continue
            }
            if now.isDir {
                for (k, v) in now.kids.sorted(by: { $0.key < $1.key }) {
                    let dirBit: UInt32 = vm.vfs.dirs.contains(w.path == "/" ? "/" + k : w.path + "/" + k) ? 0x4000_0000 : 0
                    if let old = w.snap.kids[k] {
                        if old != v, m & 0x2 != 0 { push(wd, 0x2 | dirBit, k) }       // IN_MODIFY
                    } else if m & 0x100 != 0 { push(wd, 0x100 | dirBit, k) }          // IN_CREATE
                }
                for k in w.snap.kids.keys.sorted() where now.kids[k] == nil && m & 0x200 != 0 { push(wd, 0x200, k) }   // IN_DELETE
            } else if m & 0x2 != 0 { push(wd, 0x2, nil) }
            n.watches[wd]?.snap = now
        }
    }

    /// 閉じる（新しい種類の物なら true）
    func nExtraClose(_ fd: Int32) -> Bool {
        if timerfds.removeValue(forKey: fd) != nil { return true }
        if inotifies.removeValue(forKey: fd) != nil { return true }
        if signalfds.removeValue(forKey: fd) != nil { return true }
        if pidfds.removeValue(forKey: fd) != nil { return true }
        return false
    }
    func nExtraValid(_ fd: Int32) -> Bool {
        timerfds[fd] != nil || inotifies[fd] != nil || signalfds[fd] != nil || pidfds[fd] != nil || jIsJava(fd)
    }

    /// 読む（新しい種類の物・Java の側の物）。nil = ここでは扱わない
    func nExtraRead(_ fd: Int32, _ cnt: Int) throws -> (Int, [UInt8])? {
        if let t = timerfds[fd] {
            if cnt < 8 { return (-22, []) }
            if t.next == 0 || nClock(t.clock) < t.next {
                if t.nonblock || t.next == 0 && t.nonblock { return (-11, []) }
                if t.next == 0 { if !(try nWait(deadline: nil) { t.next != 0 && self.nClock(t.clock) >= t.next }) { return (-11, []) } }
                while t.next != 0 && nClock(t.clock) < t.next {
                    let dl = vm.javaNanos() + max(0, t.next - nClock(t.clock))
                    if !(try nWait(deadline: dl) { t.next == 0 || self.nClock(t.clock) >= t.next }) && !threadsAvailable { break }
                }
                if t.next == 0 || nClock(t.clock) < t.next { return (-11, []) }
            }
            let now = nClock(t.clock)
            var n: UInt64 = 1
            if t.interval > 0 { let extra = (now - t.next) / t.interval; n += UInt64(extra); t.next += (Int64(extra) + 1) * t.interval } else { t.next = 0 }
            return (8, (0..<8).map { UInt8(truncatingIfNeeded: n >> (8 * UInt64($0))) })
        }
        if let n = inotifies[fd] {
            nInotifyScan(n)
            if n.queue.isEmpty {
                if n.nonblock { return (-11, []) }
                while n.queue.isEmpty {
                    let ok = try nWait(deadline: vm.javaNanos() + 200_000_000) { self.nInotifyScan(n); return !n.queue.isEmpty }
                    if !ok && !threadsAvailable { return (-11, []) }
                }
            }
            // 1 つの知らせを途中で切らない
            var take = 0
            while take < n.queue.count {
                let len = Int(UInt32(n.queue[take + 12]) | UInt32(n.queue[take + 13]) << 8 | UInt32(n.queue[take + 14]) << 16 | UInt32(n.queue[take + 15]) << 24)
                if take + 16 + len > cnt { break }
                take += 16 + len
            }
            if take == 0 { return (-22, []) }
            let d = Array(n.queue[0..<take]); n.queue.removeFirst(take)
            return (take, d)
        }
        if let s = signalfds[fd] {
            if cnt < 128 { return (-22, []) }
            if s.nonblock { return (-11, []) }
            warnOnce("[sys] signalfd を待ちました: DexVM には合図を送る相手がいないので、ずっと待ちます")
            _ = try nWait(deadline: nil) { false }
            return (-4, [])                                                       // EINTR（スレッドなしの版）
        }
        if pidfds[fd] != nil { return (-22, []) }
        if jIsJava(fd) {
            let arr = try vm.newArray("[B", cnt)
            let (k, _) = try jCall("readBytes(\(Self.jFD)Ljava/lang/Object;II)I", [.ref(try jFdObj(fd)), .ref(arr), .int(0), .int(Int64(cnt))])
            if k <= 0 { return (Int(k), []) }
            return (Int(k), Array(jArr(arr).prefix(Int(k))))
        }
        return nil
    }
    func nExtraWrite(_ fd: Int32, _ b: [UInt8]) throws -> Int? {
        if timerfds[fd] != nil || inotifies[fd] != nil || signalfds[fd] != nil || pidfds[fd] != nil { return -22 }
        if jIsJava(fd) {
            let (k, _) = try jCall("writeBytes(\(Self.jFD)Ljava/lang/Object;II)I", [.ref(try jFdObj(fd)), .ref(try jBytes(b)), .int(0), .int(Int64(b.count))])
            return Int(k)
        }
        return nil
    }

    // MARK: 本体
    /// rawSyscall が知らない番号。扱ったら true
    func rawSyscall2(_ c: Arm64, nr: UInt64) throws -> Bool {
        func r(_ v: Int64) { c.setX(0, UInt64(bitPattern: v)) }
        func i32(_ i: Int) -> Int32 { Int32(truncatingIfNeeded: c.X(i)) }
        func i64(_ i: Int) -> Int64 { Int64(bitPattern: c.X(i)) }
        let name = Self.syscallNames2[nr] ?? Self.syscallNames[nr] ?? "\(nr)"
        func refuse(_ e: Int64, _ why: String) { warnOnce("[sys] \(name) は断りました: \(why)"); r(-e) }
        func anyFd(_ fd: Int32) -> Bool {
            fd >= 0 && (fd <= 2 || vm.vfs.fds[fd] != nil || LocalIO.isLocal(fd) || efds[fd] != nil || epolls[fd] != nil || nExtraValid(fd))
        }
        func path(_ i: Int, dirfd: Int?) throws -> String {
            let p = try cstr(c.X(i))
            if p.hasPrefix("/") { return VFS.norm(p) }
            if let dirfd, i32(dirfd) != -100, let o = vm.vfs.fds[i32(dirfd)] { return VFS.norm(o.path + "/" + p) }
            return VFS.norm("/" + p)
        }
        func ts(_ a: UInt64) throws -> Int64 { Int64(bitPattern: try mem.r64(a)) * 1_000_000_000 + Int64(bitPattern: try mem.r64(a + 8)) }
        func wts(_ a: UInt64, _ ns: Int64) throws { try mem.w64(a, UInt64(bitPattern: ns / 1_000_000_000)); try mem.w64(a + 8, UInt64(bitPattern: ns % 1_000_000_000)) }
        func iovs(_ p: UInt64, _ n: Int) throws -> [(UInt64, Int)] {
            guard n >= 0, n <= 1024 else { return [] }
            return try (0..<n).map { (try mem.r64(p + UInt64(16 * $0)), Int(try mem.r64(p + UInt64(16 * $0 + 8)))) }
        }
        /// 1 つの fd へ書く・から読む（ほかの番号の中身を使う）
        func sysRW(_ write: Bool, _ fd: Int32, _ buf: UInt64, _ n: Int) throws -> Int64 {
            c.setX(0, UInt64(bitPattern: Int64(fd))); c.setX(1, buf); c.setX(2, UInt64(n))
            try rawSyscall(c, nr: write ? 64 : 63)
            return Int64(bitPattern: c.X(0))
        }
        let pid = Int64(VM.appPid), uid = Int64(VM.appUid)

        switch nr {
        // --- ファイルの付け足しの名札（xattr）: DexVM のファイルには無い ---
        case 8, 9, 10: r(-61)                                                                 // getxattr など: ENODATA（その名札は無い）
        case 11, 12, 13: r(0)                                                                 // listxattr: 名札は 0 個
        case 14, 15, 16: r(-61)                                                               // removexattr: ENODATA
        // --- ファイル ---
        case 32: guard anyFd(i32(0)) else { r(-9); break }; r(0)                              // flock: プロセスは 1 つなので、いつも取れる
        case 33:                                                                              // mknodat
            let mode = c.X(2) & 0o170000
            if mode == 0o100000 || mode == 0 {                                                // 普通のファイルなら作れる
                let p = try path(1, dirfd: 0)
                if vm.vfs.exists(p) { r(-17); break }
                vm.vfs.files[p] = []; vm.vfs.mtime[p] = vm.currentMillis(); vm.vfs.dirty = true; r(0)
            } else { refuse(1, "DexVM のファイルの置き場には、名前付きパイプ・装置のファイルを作れません") }
        case 45:                                                                              // truncate
            let p = try path(0, dirfd: nil)
            guard vm.vfs.files.has(p) else { r(vm.vfs.dirs.contains(p) ? -21 : -2); break }
            vm.vfs.files.setSize(p, Int(c.X(1))); vm.vfs.mtime[p] = vm.currentMillis(); vm.vfs.dirty = true; r(0)
        case 47:                                                                              // fallocate(fd, mode, off, len)
            guard let o = vm.vfs.fds[i32(0)] else { r(LocalIO.isLocal(i32(0)) ? -29 : -9); break }
            guard o.write else { r(-9); break }
            let mode = c.X(1), end = Int(c.X(2) + c.X(3))
            if mode & ~UInt64(1) != 0 { r(-95); break }                                        // 穴を開ける等はできない（EOPNOTSUPP）
            if mode & 1 == 0, (vm.vfs.files.size(o.path) ?? 0) < end { vm.vfs.files.setSize(o.path, end); vm.vfs.dirty = true }
            r(0)
        case 69, 70, 286, 287:                                                                // preadv・pwritev（2）
            let fd = i32(0), off = i64(3)
            let list = try iovs(c.X(1), Int(c.X(2)))
            if (nr == 286 || nr == 287) && off == -1 {                                         // 今の場所を使う = readv・writev
                c.setX(0, UInt64(bitPattern: Int64(fd))); try rawSyscall(c, nr: nr == 286 ? 65 : 66); break
            }
            guard let o = vm.vfs.fds[fd] else { r(LocalIO.isLocal(fd) ? -29 : -9); break }
            var pos = Int(off), total = 0
            for (base, len) in list where len > 0 {
                if nr == 69 || nr == 286 {
                    let d = vm.vfs.files.pread(o.path, pos, len) ?? []
                    try mem.write(base, d); total += d.count; pos += d.count
                    if d.count < len { break }
                } else {
                    guard o.write else { r(-9); return true }
                    vm.vfs.files.pwrite(o.path, pos, try mem.read(base, len)); total += len; pos += len
                }
            }
            if nr == 70 || nr == 287 { vm.vfs.mtime[o.path] = vm.currentMillis(); vm.vfs.dirty = true }
            r(Int64(total))
        case 75:                                                                              // vmsplice: 管へ書く（readv・writev と同じ）
            guard LocalIO.ends[i32(0)] != nil else { r(-9); break }
            let e = LocalIO.ends[i32(0)]!
            c.setX(2, c.X(2)); try rawSyscall(c, nr: e.tx != nil ? 66 : 65)
        case 76, 77:                                                                          // splice・tee
            let fin = i32(0), fout = i32(nr == 76 ? 2 : 1)
            let len = Int(c.X(nr == 76 ? 4 : 2))
            let inPipe = LocalIO.ends[fin].map { !$0.socket } ?? false, outPipe = LocalIO.ends[fout].map { !$0.socket } ?? false
            if nr == 77 {
                // tee: 管から管へ、読み出さずに写す
                guard inPipe, outPipe, let src = LocalIO.ends[fin]?.rx, let dst = LocalIO.ends[fout]?.tx else { r(-22); break }
                let avail = src.buf.count - src.pos
                if avail == 0 { r(src.writers == 0 ? 0 : -11); break }
                let k = min(len, avail, LChan.capacity - dst.count)
                if k <= 0 { r(-11); break }
                dst.buf.append(contentsOf: src.buf[src.pos..<src.pos + k]); r(Int64(k)); break
            }
            guard inPipe || outPipe else { r(-22); break }                                    // どちらかが管でないといけない
            let offIn = c.X(1), offOut = c.X(3)
            if (offIn != 0 && inPipe) || (offOut != 0 && outPipe) { r(-29); break }          // 管に場所は無い（ESPIPE）
            let tmp = heap.alloc(max(len, 1)); defer { heap.free(tmp) }
            var got: Int64
            if offIn != 0, let o = vm.vfs.fds[fin] {
                let d = vm.vfs.files.pread(o.path, Int(try mem.r64(offIn)), len) ?? []
                try mem.write(tmp, d); got = Int64(d.count)
                try mem.w64(offIn, try mem.r64(offIn) + UInt64(d.count))
            } else { got = try sysRW(false, fin, tmp, len) }
            if got <= 0 { r(got); break }
            if offOut != 0, let o = vm.vfs.fds[fout] {
                vm.vfs.files.pwrite(o.path, Int(try mem.r64(offOut)), try mem.read(tmp, Int(got)))
                try mem.w64(offOut, try mem.r64(offOut) + UInt64(got)); vm.vfs.dirty = true; r(got)
            } else { r(try sysRW(true, fout, tmp, Int(got))) }
        case 84, 213, 223: r(0)                                                               // sync_file_range・readahead・fadvise64（ヒントだけ）
        case 267: r(0)                                                                        // syncfs
        case 285:                                                                             // copy_file_range(fin, offin*, fout, offout*, len, flags)
            guard let a = vm.vfs.fds[i32(0)], let b = vm.vfs.fds[i32(2)] else { r(-9); break }
            guard b.write else { r(-9); break }
            let pin = c.X(1), pout = c.X(3), len = Int(c.X(4))
            let si = pin != 0 ? Int(try mem.r64(pin)) : a.pos, so = pout != 0 ? Int(try mem.r64(pout)) : b.pos
            let d = vm.vfs.files.pread(a.path, si, len) ?? []
            vm.vfs.files.pwrite(b.path, so, d); vm.vfs.dirty = true
            if pin != 0 { try mem.w64(pin, UInt64(si + d.count)) } else { var x = a; x.pos += d.count; vm.vfs.fds[i32(0)] = x }
            if pout != 0 { try mem.w64(pout, UInt64(so + d.count)) } else if var y = vm.vfs.fds[i32(2)] { y.pos += d.count; vm.vfs.fds[i32(2)] = y }
            r(Int64(d.count))
        case 436:                                                                             // close_range(first, last, flags)
            let first = i32(0), last = Int64(c.X(1) & 0xffff_ffff) > Int64(Int32.max) ? Int32.max : i32(1)
            if c.X(2) & 4 != 0 { r(0); break }                                                // CLOSE_RANGE_CLOEXEC: exec が無いので関係なし
            guard first >= 0, first <= last else { r(-22); break }
            var all = Set(vm.vfs.fds.keys).union(LocalIO.ends.keys).union(LocalIO.listens.keys).union(LocalIO.unbound.keys)
            all.formUnion(efds.keys); all.formUnion(epolls.keys); all.formUnion(timerfds.keys); all.formUnion(inotifies.keys)
            all.formUnion(signalfds.keys); all.formUnion(pidfds.keys); all.formUnion(RealNet.socks.keys)
            for fd in all.sorted() where fd >= first && fd <= last && fd > 2 {
                c.setX(0, UInt64(fd)); try rawSyscall(c, nr: 57)
            }
            r(0)
        case 437:                                                                             // openat2(dirfd, path, how*, size)
            guard c.X(3) >= 24 else { r(-22); break }
            let how = c.X(2), flags = try mem.r64(how), mode = try mem.r64(how + 8)
            c.setX(2, flags); c.setX(3, mode); try rawSyscall(c, nr: 56)
        case 452: c.setX(3, 0); try rawSyscall(c, nr: 53)                                     // fchmodat2 → fchmodat
        case 451: refuse(38, "この情報（ページの貯え）は DexVM にはありません")                  // cachestat

        // --- 知らせの fd ---
        case 26:                                                                              // inotify_init1
            let n = NInotify(); n.nonblock = c.X(0) & 0x800 != 0
            let fd = nNewFd(); inotifies[fd] = n; r(Int64(fd))
        case 27:                                                                              // inotify_add_watch(fd, path, mask)
            guard let n = inotifies[i32(0)] else { r(-9); break }
            let p = try path(1, dirfd: nil)
            let s = nSnap(p)
            guard s.exists else { r(-2); break }
            let mask = UInt32(truncatingIfNeeded: c.X(2))
            if mask & 0x0100_0000 != 0 && !s.isDir { r(-20); break }                          // IN_ONLYDIR
            if let (wd, _) = n.watches.first(where: { $0.value.path == p }) {
                let m = mask & 0x2000_0000 != 0 ? (n.watches[wd]!.mask | mask) : mask        // IN_MASK_ADD
                n.watches[wd]!.mask = m; r(Int64(wd)); break
            }
            let wd = n.nextWd; n.nextWd += 1
            n.watches[wd] = (p, mask, s)
            warnOnce("[sys] inotify: ファイルの変わりは、DexVM の置き場を 0.2 秒ごとに見比べて知らせます")
            r(Int64(wd))
        case 28:                                                                              // inotify_rm_watch
            guard let n = inotifies[i32(0)] else { r(-9); break }
            if n.watches.removeValue(forKey: i32(1)) == nil { r(-22); break }
            var e: [UInt8] = []
            for v in [UInt32(bitPattern: i32(1)), 0x8000, 0, 0] { for k in 0..<4 { e.append(UInt8(truncatingIfNeeded: v >> (8 * UInt32(k)))) } }
            n.queue += e; r(0)
        case 85:                                                                              // timerfd_create(clock, flags)
            let ck = i64(0)
            guard [0, 1, 7, 8, 9].contains(ck) else { r(-22); break }
            if ck == 8 || ck == 9 { refuse(1, "目覚まし時計（*_ALARM）は使えません"); break }
            let t = NTimerFd(); t.clock = ck; t.nonblock = c.X(1) & 0x800 != 0
            let fd = nNewFd(); timerfds[fd] = t; r(Int64(fd))
        case 86, 87:                                                                          // timerfd_settime(fd, flags, new*, old*)・gettime(fd, cur*)
            guard let t = timerfds[i32(0)] else { r(anyFd(i32(0)) ? -22 : -9); break }
            let now = nClock(t.clock)
            let outp = nr == 86 ? c.X(3) : c.X(1)
            if outp != 0 {
                try wts(outp, t.interval); try wts(outp + 16, t.next == 0 ? 0 : max(1, t.next - now))
            }
            if nr == 87 { r(0); break }
            let nv = c.X(2)
            guard nv != 0 else { r(-14); break }
            let iv = try ts(nv), val = try ts(nv + 16)
            t.interval = iv
            if val == 0 { t.next = 0 } else { t.next = c.X(1) & 1 != 0 ? val : now + val }   // TFD_TIMER_ABSTIME
            r(0)
        case 74:                                                                              // signalfd4(fd, mask*, size, flags)
            let mask = c.X(1) != 0 ? try mem.r64(c.X(1)) : 0
            if i32(0) != -1 {
                guard let s = signalfds[i32(0)] else { r(-22); break }
                s.mask = mask; r(Int64(i32(0))); break
            }
            let s = NSignalFd(); s.mask = mask; s.nonblock = c.X(3) & 0x800 != 0
            let fd = nNewFd(); signalfds[fd] = s; r(Int64(fd))
        case 434:                                                                             // pidfd_open(pid, flags)
            if i64(0) != pid { r(-3); break }                                                 // ほかのプロセスは無い（ESRCH）
            let fd = nNewFd(); pidfds[fd] = NPidFd(); r(Int64(fd))
        case 424:                                                                             // pidfd_send_signal(pidfd, sig, info, flags)
            guard pidfds[i32(0)] != nil else { r(-9); break }
            c.setX(0, UInt64(pid)); c.setX(1, c.X(1)); try rawSyscall(c, nr: 129)             // 自分への kill と同じ
        case 438: r(-1)                                                                       // pidfd_getfd: ほかのプロセスの fd は取れない（EPERM）

        // --- 待つ ---
        case 72:                                                                              // pselect6(n, r*, w*, e*, ts*, sig*)
            let nfds = Int(i32(0)), sets = [c.X(1), c.X(2), c.X(3)]
            guard nfds >= 0, nfds <= 1024 else { r(-22); break }
            var list: [(Int32, UInt32)] = []
            func bit(_ s: UInt64, _ fd: Int) throws -> Bool { if s == 0 { return false }; let b = try mem.r8(s + UInt64(fd / 8)); return (b >> UInt8(fd % 8)) & 1 != 0 }
            for fd in 0..<nfds {
                var ev: UInt32 = 0
                if try bit(sets[0], fd) { ev |= 1 }
                if try bit(sets[1], fd) { ev |= 4 }
                if try bit(sets[2], fd) { ev |= 2 }
                if ev != 0 { list.append((Int32(fd), ev)) }
            }
            for fd in list where !anyFd(fd.0) { _ = fd; r(-9); return true }
            var ms: Int64 = -1
            if c.X(4) != 0 { ms = try ts(c.X(4)) / 1_000_000 }
            let tmp = heap.alloc(max(8 * list.count, 8)); defer { heap.free(tmp) }
            for (k, (fd, ev)) in list.enumerated() {
                try mem.w32(tmp + UInt64(8 * k), UInt32(bitPattern: fd)); try mem.w16(tmp + UInt64(8 * k + 4), UInt16(ev)); try mem.w16(tmp + UInt64(8 * k + 6), 0)
            }
            let n = try nPoll(tmp, list.count, ms)
            if n < 0 { r(n); break }
            for s in sets where s != 0 { try mem.fill(s, 0, (nfds + 7) / 8) }
            var count: Int64 = 0
            for (k, (fd, _)) in list.enumerated() {
                let rv = UInt32(try mem.r16(tmp + UInt64(8 * k + 6)))
                func set(_ s: UInt64) throws { let a = s + UInt64(fd / 8); try mem.w8(a, try mem.r8(a) | UInt8(1 << (fd % 8))); count += 1 }
                if sets[0] != 0, rv & 0x19 != 0 { try set(sets[0]) }
                if sets[1] != 0, rv & 0xc != 0 { try set(sets[1]) }
                if sets[2] != 0, rv & 0x2 != 0 { try set(sets[2]) }
            }
            r(count)
        case 441:                                                                             // epoll_pwait2（時間が timespec）
            var ms: Int64 = -1
            if c.X(3) != 0 { ms = (try ts(c.X(3)) + 999_999) / 1_000_000 }
            c.setX(3, UInt64(bitPattern: ms)); try rawSyscall(c, nr: 22)
        case 133:                                                                             // rt_sigsuspend: 合図が来るまで待つ
            warnOnce("[sys] rt_sigsuspend: DexVM には合図を送る相手がいないので、ずっと待ちます")
            _ = try nWait(deadline: nil) { false }
            r(-4)                                                                             // EINTR（スレッドなしの版はすぐ戻る）
        case 137:                                                                             // rt_sigtimedwait(set*, info*, ts*)
            var dl: Int64? = nil
            if c.X(2) != 0 { dl = vm.javaNanos() + (try ts(c.X(2))) }
            if dl == nil { warnOnce("[sys] rt_sigtimedwait: DexVM には合図を送る相手がいないので、ずっと待ちます") }
            _ = try nWait(deadline: dl) { false }
            r(dl == nil ? -4 : -11)                                                           // 時間切れは EAGAIN
        case 128: r(-4)                                                                       // restart_syscall
        case 139: refuse(38, "DexVM は合図の受け手を呼ばないので、ここへは来ないはずです")         // rt_sigreturn
        case 138, 240:                                                                        // rt_sigqueueinfo・rt_tgsigqueueinfo
            if i64(0) != pid { r(-3); break }
            c.setX(0, UInt64(pid)); c.setX(1, c.X(nr == 138 ? 1 : 2)); try rawSyscall(c, nr: 129)

        // --- 時計・時間で知らせる物 ---
        case 102: try mem.fill(c.X(1), 0, 32); r(0)                                          // getitimer: 何も仕掛けていない
        case 103:                                                                             // setitimer(which, new*, old*)
            if c.X(2) != 0 { try mem.fill(c.X(2), 0, 32) }
            let nv = c.X(1)
            let v1 = nv == 0 ? 0 : try mem.r64(nv + 16), v2 = nv == 0 ? 0 : try mem.r64(nv + 24)
            if v1 == 0 && v2 == 0 { r(0); break }   // 止める = もともと止まっている
            refuse(22, "時間が来たら合図（SIGALRM など）を送る仕組みは、DexVM では合図を届けられないので使えません")
        case 107:                                                                             // timer_create(clock, sigevent*, id*)
            refuse(22, "時間が来たら合図・スレッドを起こす POSIX タイマーは、DexVM では合図を届けられないので使えません（timerfd は使えます）")
        case 108, 109, 110, 111: r(-22)                                                       // そのタイマーは無い
        case 112, 170, 171, 266: refuse(1, "時計を合わせるのは、アプリには許されていません")    // clock_settime・settimeofday・adjtimex
        case 153:                                                                             // times
            if c.X(0) != 0 { try mem.fill(c.X(0), 0, 32) }
            r(vm.javaNanos() / 10_000_000)                                                    // 100 Hz の刻み

        // --- 順番の決まり（スケジューラー） ---
        case 118, 119:                                                                        // sched_setparam・sched_setscheduler
            let tgt = i64(0)
            if tgt != 0 && tgt != pid && !threadTids().contains(UInt64(tgt)) && UInt64(tgt) != javaTid() { r(-3); break }
            let pol = nr == 119 ? i64(1) & 0xff : 0
            let prio = c.X(nr == 119 ? 2 : 1) != 0 ? Int64(try mem.r32(c.X(nr == 119 ? 2 : 1))) : 0
            if (pol == 0 || pol == 3 || pol == 5) && prio == 0 { r(0) } else { r(-1) }       // 実時間（FIFO・RR）はアプリには許されない
        case 120: r(0)                                                                        // sched_getscheduler: SCHED_OTHER
        case 121: try mem.w32(c.X(1), 0); r(0)                                               // sched_getparam
        case 125: r([1, 2].contains(i64(0)) ? 99 : 0)                                         // priority_max
        case 126: r([1, 2].contains(i64(0)) ? 1 : 0)                                          // priority_min
        case 127: try wts(c.X(1), 100_000_000); r(0)                                          // sched_rr_get_interval
        case 274: r(-1)                                                                       // sched_setattr: 実時間などは許されない（EPERM）
        case 275:                                                                             // sched_getattr(tid, attr*, size, flags)
            let a = c.X(1), sz = Int(c.X(2))
            guard sz >= 48 else { r(-22); break }
            try mem.fill(a, 0, 48); try mem.w32(a, 48)
            try mem.w32(a + 12, UInt32(bitPattern: Int32(niceOf(javaTid()))))
            r(0)
        case 140:                                                                             // setpriority(which, who, prio)
            guard i64(0) == 0 else { r(i64(1) == 0 || i64(1) == uid ? 0 : -3); break }        // 組・人ごとは 1 人なので受ける
            let who = i64(1) == 0 ? javaTid() : UInt64(i64(1))
            let p = max(-20, min(19, i64(2)))
            if p < niceOf(who) && p < 0 { r(-13); break }                                     // 上げるのは許されない（EACCES）
            nices[who] = p; r(0)
        case 141:                                                                             // getpriority（20 - nice）
            let who = i64(0) == 0 && i64(1) != 0 ? UInt64(i64(1)) : javaTid()
            r(20 - niceOf(who))
        case 30: r(0)                                                                         // ioprio_set: 自分のなら受ける（ヒントだけ）
        case 31: r(4 << 13)                                                                   // ioprio_get: IOPRIO_CLASS_NONE…既定の値（BE の 4）

        // --- 人・組の番号 ---
        case 143, 145, 147, 149:                                                              // setregid・setreuid・setresuid・setresgid
            let n = nr == 147 || nr == 149 ? 3 : 2
            let ok = (0..<n).allSatisfy { let v = i64($0) & 0xffff_ffff; return v == 0xffff_ffff || v == uid }
            r(ok ? 0 : -1)
        case 144, 146: r(i64(0) & 0xffff_ffff == uid ? 0 : -1)                                // setgid・setuid
        case 148, 150:                                                                        // getresuid・getresgid
            for k in 0..<3 { try mem.w32(c.X(k), UInt32(uid)) }; r(0)
        case 151, 152: r(uid)                                                                 // setfsuid・setfsgid: 前の値を返す
        case 158:                                                                             // getgroups(size, list*)
            let groups: [UInt32] = [3003, 9997, 20100, 50100]                                // inet・everybody・cache・all（Android のアプリと同じ形）
            if c.X(0) == 0 { r(Int64(groups.count)); break }
            guard Int(c.X(0)) >= groups.count else { r(-22); break }
            for (k, g) in groups.enumerated() { try mem.w32(c.X(1) + UInt64(4 * k), g) }
            r(Int64(groups.count))
        case 159: r(-1)                                                                       // setgroups: EPERM
        case 154:                                                                             // setpgid
            let p = i64(0), g = i64(1)
            if (p == 0 || p == pid) && (g == 0 || g == pid) { r(0) } else { r(p == 0 || p == pid ? -1 : -3) }
        case 155, 156: r(i64(0) == 0 || i64(0) == pid ? pid : -3)                             // getpgid・getsid
        case 157: r(-1)                                                                       // setsid: もう組の頭なので EPERM（Linux と同じ）
        case 164:                                                                             // setrlimit
            guard let (_, hard) = Self.rlimit(Int(c.X(0))) else { r(-22); break }
            let nh = try mem.r64(c.X(1) + 8), ns = try mem.r64(c.X(1))
            if ns > nh { r(-22) } else if nh > hard { r(-1) } else { r(0) }
        case 90:                                                                              // capget(hdr*, data*)
            if c.X(1) != 0 { try mem.fill(c.X(1), 0, 24) }
            r(0)
        case 91:                                                                              // capset: 何も持たないままにするのだけ受ける
            if c.X(1) == 0 { r(0); break }
            let d = try mem.read(c.X(1), 24)
            r(d.allSatisfy { $0 == 0 } ? 0 : -1)
        case 92: r(i64(0) == 0xffff_ffff || i64(0) == 0 ? 0 : -22)                           // personality: PER_LINUX のまま

        // --- アプリには許されない・iPad ではできない（本物の Android と同じ errno） ---
        case 40, 41, 51, 39, 428, 429, 430, 431, 432, 433, 442:                               // mount・pivot_root・chroot・umount2・新しい mount の仲間
            refuse(1, "置き場を付け替えるのは、アプリには許されていません")
        case 58, 89, 104, 105, 106, 142, 161, 162, 224, 225, 273, 294, 60, 443:
            refuse(1, "OS の管理の操作は、アプリには許されていません")
        case 116: refuse(1, "OS の記録（dmesg）は、アプリには読めません")
        case 117: refuse(1, "ほかのプログラムを調べる（ptrace）は、iPad の上ではできません")
        case 97, 268: refuse(1, "名前空間（コンテナ）を作るのは、iPad の上ではできません")
        case 270, 271:                                                                        // process_vm_readv・writev
            if i64(0) != pid { r(-3); break }
            let local = try iovs(c.X(1), Int(c.X(2))), remote = try iovs(c.X(3), Int(c.X(4)))
            var buf: [UInt8] = []
            for (b, l) in (nr == 270 ? remote : local) { buf += try mem.read(b, l) }
            var off = 0
            for (b, l) in (nr == 270 ? local : remote) where off < buf.count {
                let k = min(l, buf.count - off); try mem.write(b, Array(buf[off..<off + k])); off += k
            }
            r(Int64(off))
        case 272: r(i64(0) == pid && i64(1) == pid ? 0 : -3)                                  // kcmp
        case 277:                                                                             // seccomp
            if c.X(0) == 2 { r(0); break }                                                    // GET_ACTION_AVAIL
            refuse(22, "システムの呼び出しの見張り（seccomp）は、DexVM では掛けられません")
        case 280: refuse(1, "bpf は、アプリには許されていません")
        case 241: refuse(13, "性能の計測（perf_event_open）は、アプリには許されていません")
        case 282: refuse(1, "userfaultfd は、アプリには許されていません")
        case 425, 426, 427: refuse(1, "io_uring は、Android のアプリには許されていません")
        case 262, 263: refuse(1, "fanotify は、アプリには許されていません")
        case 217, 218, 219: refuse(38, "鍵の置き場（keyctl）は DexVM にはありません")
        case 180, 181, 182, 183, 184, 185: refuse(38, "POSIX のメッセージの列は、Android でも使えません")
        case 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197:
            refuse(38, "System V のプロセス間通信は、Android のアプリには許されていません")
        case 235, 236, 237, 238, 239, 450: r(i64(0) == 0 || nr == 236 ? 0 : -1)             // NUMA: 1 つしかないので受ける
        case 234: r(-22)                                                                      // remap_file_pages（廃止）
        case 284: r(0)                                                                        // mlock2（mlock と同じ: 外へ出すことは無い）
        case 288: c.setX(3, 0); try rawSyscall(c, nr: 226)                                    // pkey_mprotect → mprotect
        case 289: refuse(28, "メモリの鍵（pkey）はありません")                                // ENOSPC
        case 290: r(-22)
        case 447: refuse(38, "memfd_secret はありません")
        case 440, 448: r(i64(0) != pid ? -3 : 0)                                              // process_madvise・process_mrelease
        case 444, 445, 446: refuse(38, "Landlock はありません")
        case 293: r(-38)                                                                      // rseq: Bionic は無くても動く
        case 100:                                                                             // get_robust_list
            if c.X(1) != 0 { try mem.w64(c.X(1), 0) }; if c.X(2) != 0 { try mem.w64(c.X(2), 24) }; r(0)
        case 449, 454, 455, 456: r(-38)                                                       // futex の新しい形（Bionic は使わない）
        case 18, 42, 244: r(-38)
        case 292: refuse(38, "古い非同期の入出力（io_*）はありません")
        case 0, 1, 2, 3, 4: refuse(38, "古い非同期の入出力（io_*）はありません")

        // --- ソケット（Java の側を通す） ---
        case 198:                                                                             // socket(domain, type, proto)
            let dom = i64(0)
            guard dom == 1 || dom == 2 || dom == 10 else { r(-97); break }                    // EAFNOSUPPORT
            let (v, o) = try jCall("socket(III)\(Self.jFD)", [.int(dom), .int(i64(1)), .int(i64(2))])
            if v < 0 { r(v); break }
            let fd = jFdNum(o)
            if c.X(1) & 0x800 != 0 { RealNet.socks[fd]?.nonblock = true }
            r(Int64(fd))
        case 200, 203:                                                                        // bind・connect
            let fd = i32(0)
            let a = try nReadAddr(c.X(1), Int(c.X(2)))
            guard anyFd(fd) else { r(-9); break }
            if LocalIO.ends[fd] != nil { r(nr == 203 ? -106 : -22); break }                    // つながっている
            let fo = try jFdObj(fd), key = nr == 200 ? "bind" : "connect"
            switch a {
            case .bad: r(-22)
            case .inet(let ip, let port):
                guard let ia = try jInet(ip) else { r(-22); break }
                r(try jCall("\(key)(\(Self.jFD)Ljava/net/InetAddress;I)V", [.ref(fo), .ref(ia), .int(Int64(port))]).0)
            case .unix:
                r(try jCall("\(key)(\(Self.jFD)Ljava/net/SocketAddress;)V", [.ref(fo), .ref(try jSockAddr(a))]).0)
            }
        case 201: r(try jCall("listen(\(Self.jFD)I)V", [.ref(try jFdObj(i32(0))), .int(i64(1))]).0)   // listen
        case 202, 242:                                                                        // accept・accept4
            let fd = i32(0)
            guard LocalIO.listens[fd] != nil || RealNet.socks[fd] != nil else { r(anyFd(fd) ? -22 : -9); break }
            let holder = c.X(1) != 0 ? try jMake("Ljava/net/InetSocketAddress;", "()", []) : nil
            let (v, o) = try jCall("accept(\(Self.jFD)Ljava/net/SocketAddress;)\(Self.jFD)", [.ref(try jFdObj(fd)), .ref(holder)])
            if v < 0 { r(v); break }
            let nfd = jFdNum(o)
            if nr == 242, c.X(3) & 0x800 != 0 { LocalIO.ends[nfd]?.nonblock = true }
            if let holder { try nWriteAddr(holder, c.X(1), c.X(2)) }
            r(Int64(nfd))
        case 204, 205:                                                                        // getsockname・getpeername
            let (v, o) = try jCall("\(nr == 204 ? "getsockname" : "getpeername")(\(Self.jFD))Ljava/net/SocketAddress;", [.ref(try jFdObj(i32(0)))])
            if v < 0 { r(v); break }
            try nWriteAddr(o, c.X(1), c.X(2)); r(0)
        case 210:                                                                             // shutdown
            r(try jCall("shutdown(\(Self.jFD)I)V", [.ref(try jFdObj(i32(0))), .int(i64(1))]).0)
        case 206, 207, 211, 212, 243, 269:                                                    // sendto・recvfrom・sendmsg・recvmsg・recvmmsg・sendmmsg
            r(try nSockIO(c, nr: nr))
        case 208:                                                                             // setsockopt(fd, level, name, val*, len)
            let fd = i32(0), lv = i64(1), nm = i64(2)
            guard anyFd(fd) else { r(-9); break }
            guard LocalIO.ends[fd] != nil || jIsJava(fd) else { r(-88); break }               // ENOTSOCK
            if lv == 1 && (nm == 20 || nm == 21) && c.X(4) >= 16 {                            // SO_RCVTIMEO・SO_SNDTIMEO: 待つ時間の上限
                let tv = try jMake("Landroid/system/StructTimeval;", "(JJ)", [.int(Int64(bitPattern: try mem.r64(c.X(3)))), .int(0), .int(Int64(bitPattern: try mem.r64(c.X(3) + 8))), .int(0)])
                r(try jCall("setsockoptTimeval(\(Self.jFD)IILandroid/system/StructTimeval;)V", [.ref(try jFdObj(fd)), .int(lv), .int(nm), .ref(tv)]).0); break
            }
            let v = c.X(4) >= 4 ? Int64(Int32(bitPattern: try mem.r32(c.X(3)))) : 0
            LocalIO.sockOpts[fd, default: [:]][lv << 32 | nm] = v; r(0)
        case 209:                                                                             // getsockopt(fd, level, name, val*, len*)
            let fd = i32(0), lv = i64(1), nm = i64(2)
            guard anyFd(fd) else { r(-9); break }
            let isSock = LocalIO.ends[fd].map { $0.socket } ?? jIsJava(fd)
            guard isSock else { r(-88); break }
            var v: Int64
            switch (lv, nm) {
            case (1, 4): v = 0                                                                // SO_ERROR
            case (1, 3): v = 1                                                                // SO_TYPE: SOCK_STREAM
            case (1, 39): v = LocalIO.ends[fd].map { Int64($0.family) } ?? Int64(RealNet.socks[fd]?.family ?? 1)   // SO_DOMAIN
            case (1, 7), (1, 8): v = 212_992                                                  // SO_SNDBUF・SO_RCVBUF
            case (1, 30): v = 0                                                               // SO_ACCEPTCONN
            default:
                guard let s = LocalIO.sockOpts[fd]?[lv << 32 | nm] else {
                    if lv == 1 || lv == 6 { v = 0 } else { r(-92); return true }              // ENOPROTOOPT
                    break
                }
                v = s
            }
            if c.X(4) != 0, try mem.r32(c.X(4)) >= 4 { try mem.w32(c.X(3), UInt32(truncatingIfNeeded: v)); try mem.w32(c.X(4), 4) }
            r(0)
        default:
            return false
        }
        return true
    }

    func niceOf(_ tid: UInt64) -> Int64 { nices[tid] ?? 0 }

    /// 送る・受け取る（VM の中の socketpair も、Java の側のソケットも）
    func nSockIO(_ c: Arm64, nr: UInt64) throws -> Int64 {
        let fd = Int32(truncatingIfNeeded: c.X(0))
        func iovs(_ p: UInt64, _ n: Int) throws -> [(UInt64, Int)] {
            guard n >= 0, n <= 1024 else { return [] }
            return try (0..<n).map { (try mem.r64(p + UInt64(16 * $0)), Int(try mem.r64(p + UInt64(16 * $0 + 8)))) }
        }
        let isLocal = LocalIO.ends[fd] != nil, isJ = jIsJava(fd)
        guard isLocal || isJ else { return vm.vfs.fds[fd] != nil || efds[fd] != nil ? -88 : -9 }
        func send(_ b: [UInt8], _ flags: Int64) throws -> Int64 {
            if isLocal {
                let save = LocalIO.ends[fd]!.nonblock
                if flags & 0x40 != 0 { LocalIO.ends[fd]!.nonblock = true }                    // MSG_DONTWAIT
                defer { LocalIO.ends[fd]?.nonblock = save }
                return Int64(try nLocalWrite(fd, b) ?? -9)
            }
            return try jCall("sendtoBytes(\(Self.jFD)Ljava/lang/Object;IIILjava/net/InetAddress;I)I", [.ref(try jFdObj(fd)), .ref(try jBytes(b)), .int(0), .int(Int64(b.count)), .int(flags & ~0x4000), .ref(nil), .int(0)]).0
        }
        func recv(_ n: Int, _ flags: Int64) throws -> (Int64, [UInt8]) {
            if isLocal {
                let e = LocalIO.ends[fd]!
                if flags & 2 != 0, let ch = e.rx {                                            // MSG_PEEK
                    let k = min(n, ch.buf.count - ch.pos)
                    if k == 0 && ch.writers > 0 && (e.nonblock || flags & 0x40 != 0) { return (-11, []) }
                    if k == 0 && ch.writers > 0 { _ = try nWait(deadline: nil) { ch.buf.count - ch.pos > 0 || ch.writers == 0 } }
                    let k2 = min(n, ch.buf.count - ch.pos)
                    return (Int64(k2), Array(ch.buf[ch.pos..<ch.pos + k2]))
                }
                let save = e.nonblock
                if flags & 0x40 != 0 { e.nonblock = true }
                defer { e.nonblock = save }
                var out: [UInt8] = []
                let (k, d) = try nLocalRead(fd, n) ?? (-9, [])
                if k <= 0 { return (Int64(k), []) }
                out = d
                if flags & 0x100 != 0 {                                                        // MSG_WAITALL
                    while out.count < n {
                        guard let (k2, d2) = try nLocalRead(fd, n - out.count), k2 > 0 else { break }
                        out += d2
                    }
                }
                return (Int64(out.count), out)
            }
            let arr = try vm.newArray("[B", n)
            let (k, _) = try jCall("recvfromBytes(\(Self.jFD)Ljava/lang/Object;IIILjava/net/InetSocketAddress;)I", [.ref(try jFdObj(fd)), .ref(arr), .int(0), .int(Int64(n)), .int(flags), .ref(nil)])
            if k <= 0 { return (k, []) }
            return (k, Array(jArr(arr).prefix(Int(k))))
        }
        switch nr {
        case 206:                                                                             // sendto(fd, buf, len, flags, addr, alen)
            if c.X(4) != 0 && isLocal { return -106 }                                         // EISCONN
            return try send(try mem.read(c.X(1), Int(c.X(2))), Int64(c.X(3)))
        case 207:                                                                             // recvfrom(fd, buf, len, flags, addr*, alen*)
            let (k, d) = try recv(Int(c.X(2)), Int64(c.X(3)))
            if k > 0 { try mem.write(c.X(1), d) }
            if c.X(5) != 0, k >= 0 { try mem.w32(c.X(5), 0) }                                  // つながった相手なので番地は返さない
            return k
        case 211, 212:                                                                        // sendmsg・recvmsg(fd, msghdr*, flags)
            return try msg(c.X(1), Int64(c.X(2)), send: nr == 211)
        case 269, 243:                                                                        // sendmmsg・recvmmsg(fd, mmsghdr*, n, flags, ts*)
            var done: Int64 = 0
            for k in 0..<Int(c.X(2)) {
                let h = c.X(1) + UInt64(64 * k)
                let v = try msg(h, Int64(c.X(3)) | (k > 0 && nr == 243 ? 0x40 : 0), send: nr == 269)
                if v < 0 { return done > 0 ? done : v }
                try mem.w32(h + 56, UInt32(truncatingIfNeeded: v)); done += 1
            }
            return done
        default: return -38
        }
        // msghdr: name 0・namelen 8・iov 16・iovlen 24・control 32・controllen 40・flags 48
        func msg(_ h: UInt64, _ flags: Int64, send isSend: Bool) throws -> Int64 {
            let list = try iovs(try mem.r64(h + 16), Int(try mem.r64(h + 24)))
            let clen = try mem.r64(h + 40)
            if isSend {
                if clen > 0 { warnOnce("[sys] sendmsg の付け物（fd の受け渡しなど）は送れません"); return -95 }
                var b: [UInt8] = []
                for (p, l) in list { b += try mem.read(p, l) }
                return try send(b, flags)
            }
            let want = list.reduce(0) { $0 + $1.1 }
            let (k, d) = try recv(want, flags)
            if k < 0 { return k }
            var off = 0
            for (p, l) in list where off < d.count { let n = min(l, d.count - off); try mem.write(p, Array(d[off..<off + n])); off += n }
            try mem.w64(h + 40, 0); try mem.w32(h + 48, 0)
            if try mem.r64(h) != 0 { try mem.w32(h + 8, 0) }
            return k
        }
    }

    static let syscallNames2: [UInt64: String] = [
        8: "getxattr", 9: "lgetxattr", 10: "fgetxattr", 11: "listxattr", 12: "llistxattr", 13: "flistxattr",
        14: "removexattr", 15: "lremovexattr", 16: "fremovexattr", 26: "inotify_init1", 27: "inotify_add_watch",
        28: "inotify_rm_watch", 30: "ioprio_set", 31: "ioprio_get", 32: "flock", 33: "mknodat", 39: "umount2", 40: "mount",
        41: "pivot_root", 45: "truncate", 47: "fallocate", 51: "chroot", 58: "vhangup", 60: "quotactl", 69: "preadv",
        70: "pwritev", 72: "pselect6", 74: "signalfd4", 75: "vmsplice", 76: "splice", 77: "tee", 84: "sync_file_range",
        85: "timerfd_create", 86: "timerfd_settime", 87: "timerfd_gettime", 89: "acct", 90: "capget", 91: "capset",
        92: "personality", 97: "unshare", 100: "get_robust_list", 102: "getitimer", 103: "setitimer", 104: "kexec_load",
        105: "init_module", 106: "delete_module", 107: "timer_create", 108: "timer_gettime", 109: "timer_getoverrun",
        110: "timer_settime", 111: "timer_delete", 112: "clock_settime", 116: "syslog", 117: "ptrace",
        118: "sched_setparam", 119: "sched_setscheduler", 120: "sched_getscheduler", 121: "sched_getparam",
        125: "sched_get_priority_max", 126: "sched_get_priority_min", 127: "sched_rr_get_interval", 128: "restart_syscall",
        133: "rt_sigsuspend", 137: "rt_sigtimedwait", 138: "rt_sigqueueinfo", 139: "rt_sigreturn", 140: "setpriority",
        141: "getpriority", 142: "reboot", 143: "setregid", 144: "setgid", 145: "setreuid", 146: "setuid",
        147: "setresuid", 148: "getresuid", 149: "setresgid", 150: "getresgid", 151: "setfsuid", 152: "setfsgid",
        153: "times", 154: "setpgid", 155: "getpgid", 156: "getsid", 157: "setsid", 158: "getgroups", 159: "setgroups",
        161: "sethostname", 162: "setdomainname", 164: "setrlimit", 170: "settimeofday", 171: "adjtimex",
        200: "bind", 201: "listen", 202: "accept", 203: "connect", 204: "getsockname", 205: "getpeername", 206: "sendto",
        207: "recvfrom", 208: "setsockopt", 209: "getsockopt", 210: "shutdown", 211: "sendmsg", 212: "recvmsg",
        213: "readahead", 217: "add_key", 218: "request_key", 219: "keyctl", 223: "fadvise64", 224: "swapon",
        225: "swapoff", 234: "remap_file_pages", 240: "rt_tgsigqueueinfo", 241: "perf_event_open", 242: "accept4",
        243: "recvmmsg", 262: "fanotify_init", 263: "fanotify_mark", 266: "clock_adjtime", 267: "syncfs", 268: "setns",
        269: "sendmmsg", 270: "process_vm_readv", 271: "process_vm_writev", 272: "kcmp", 273: "finit_module",
        274: "sched_setattr", 275: "sched_getattr", 277: "seccomp", 280: "bpf", 282: "userfaultfd", 284: "mlock2",
        285: "copy_file_range", 286: "preadv2", 287: "pwritev2", 288: "pkey_mprotect", 289: "pkey_alloc", 290: "pkey_free",
        293: "rseq", 294: "kexec_file_load", 424: "pidfd_send_signal", 425: "io_uring_setup", 426: "io_uring_enter",
        427: "io_uring_register", 434: "pidfd_open", 436: "close_range", 437: "openat2", 438: "pidfd_getfd",
        441: "epoll_pwait2", 447: "memfd_secret", 451: "cachestat", 452: "fchmodat2",
    ]
}
