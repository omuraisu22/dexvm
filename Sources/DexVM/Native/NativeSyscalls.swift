// NativeSyscalls.swift — ネイティブ部品（.so）が svc 命令で直接呼ぶシステムの呼び出しと、libc の syscall()
//
// bionic の関数は Swift で用意している（Bionic.swift）ので、多くは同じ中身を使い、答えだけカーネルの形（失敗は -errno）にする。
// パイプ・eventfd・epoll・AF_UNIX の socketpair は、Java の側と同じ VM の中の通り道（RealSyscalls.swift の LocalIO）を使う。
// iPad ではできないもの（プロセスを増やす・ほかのプログラムを動かす・外への通信をネイティブから直接）は、
// 「できた」ことにせず、本物の Android でも返りうる errno で失敗を返し、1 回だけログに出す。

/// eventfd の中身（8 バイトの数）
final class NEventFd {
    var count: UInt64 = 0
    var semaphore = false
    var nonblock = false
    var refs = 1
}
/// epoll の見張りの一覧（fd → (見たい事, 印)）
final class NEpoll {
    var watch: [Int32: (UInt32, UInt64)] = [:]
}

extension NativeRuntime {
    /// Java の Os.gettid と同じ番号（主スレッドは pid と同じ 4242）
    func javaTid() -> UInt64 {
        let id = vm.curThread?.id ?? 1
        return UInt64(id <= 1 ? 4242 : 4242 + Int(id))
    }

    func errnoNow() -> Int32 { Int32(bitPattern: (try? mem.r32(errnoAddr)) ?? 0) }

    /// 今動いているかどうか。arm64 の番号 → 名前（数えるため・ログのため）
    static let syscallNames: [UInt64: String] = [
        17: "getcwd", 19: "eventfd2", 20: "epoll_create1", 21: "epoll_ctl", 22: "epoll_pwait", 23: "dup", 24: "dup3", 25: "fcntl",
        29: "ioctl", 34: "mkdirat", 35: "unlinkat", 38: "renameat", 43: "statfs", 44: "fstatfs", 46: "ftruncate", 48: "faccessat",
        49: "chdir", 50: "fchdir", 52: "fchmod", 53: "fchmodat", 54: "fchownat", 55: "fchown", 56: "openat", 57: "close", 59: "pipe2",
        61: "getdents64", 62: "lseek", 63: "read", 64: "write", 65: "readv", 66: "writev", 67: "pread64", 68: "pwrite64",
        71: "sendfile", 73: "ppoll", 78: "readlinkat", 79: "newfstatat", 80: "fstat", 81: "sync", 82: "fsync", 83: "fdatasync",
        88: "utimensat", 93: "exit", 94: "exit_group", 95: "waitid", 96: "set_tid_address", 98: "futex", 99: "set_robust_list",
        101: "nanosleep", 113: "clock_gettime", 114: "clock_getres", 115: "clock_nanosleep", 122: "sched_setaffinity",
        123: "sched_getaffinity", 124: "sched_yield", 129: "kill", 130: "tkill", 131: "tgkill", 132: "sigaltstack",
        134: "rt_sigaction", 135: "rt_sigprocmask", 136: "rt_sigpending", 160: "uname", 163: "getrlimit", 165: "getrusage",
        166: "umask", 167: "prctl", 168: "getcpu", 169: "gettimeofday", 172: "getpid", 173: "getppid", 174: "getuid",
        175: "geteuid", 176: "getgid", 177: "getegid", 178: "gettid", 179: "sysinfo", 198: "socket", 199: "socketpair",
        214: "brk", 215: "munmap", 216: "mremap", 220: "clone", 221: "execve", 222: "mmap", 226: "mprotect", 227: "msync",
        228: "mlock", 229: "munlock", 230: "mlockall", 231: "munlockall", 232: "mincore", 233: "madvise", 260: "wait4",
        261: "prlimit64", 276: "renameat2", 278: "getrandom", 279: "memfd_create", 281: "execveat", 283: "membarrier",
        291: "statx", 435: "clone3", 439: "faccessat2",
    ]

    // MARK: VM の中の通り道（ネイティブの側）
    /// 読める・書けるか（poll の revents の形）。知らない fd は POLLNVAL
    func nReady(_ fd: Int32, _ ev: UInt32) -> UInt32 {
        var r: UInt32 = 0
        if let e = LocalIO.ends[fd] {
            if let ch = e.rx, ch.count > 0 || ch.writers == 0 || e.shutRead { r |= 1 }
            if let ch = e.rx, ch.writers == 0 { r |= 0x10 }
            if let ch = e.tx, ch.count < LChan.capacity, ch.readers > 0 { r |= 4 }
            if let ch = e.tx, ch.readers == 0 { r |= 8 }
            return r & (ev | 0x18)
        }
        if let l = LocalIO.listens[fd] { return l.queue.isEmpty ? 0 : 1 & ev }
        if let f = efds[fd] { return ((f.count > 0 ? 1 : 0) | (f.count < UInt64.max - 1 ? 4 : 0)) & ev }
        if fd == 0 { return 0 }
        if fd == 1 || fd == 2 { return 4 & ev }
        if vm.vfs.fds[fd] != nil { return 5 & ev }   // 普通のファイルは、いつでも読める・書ける
        if let v = nExtraReady(fd, ev) { return v }
        return 0x20                                  // POLLNVAL
    }
    /// 待つ（スレッドがある時だけ）。deadline は Java の時計の ns
    func nWait(deadline: Int64?, _ cond: @escaping () -> Bool) throws -> Bool {
        try waitFor(deadline: deadline, cond)
    }
    func nNewFd() -> Int32 { let k = vm.vfs.nextFd; vm.vfs.nextFd += 1; return k }

    /// 読む（VM の中の物なら）。nil = VM の中の物ではない。値は正なら読んだ数、負なら -errno
    func nLocalRead(_ fd: Int32, _ n: Int) throws -> (Int, [UInt8])? {
        if let f = efds[fd] {
            if n < 8 { return (-22, []) }
            if f.count == 0 {
                if f.nonblock { return (-11, []) }
                if !(try nWait(deadline: nil) { f.count > 0 }) { return (-11, []) }
            }
            let v: UInt64 = f.semaphore ? 1 : f.count
            f.count -= v
            return (8, (0..<8).map { UInt8(truncatingIfNeeded: v >> (8 * UInt64($0))) })
        }
        guard let e = LocalIO.ends[fd] else { return nil }
        guard let ch = e.rx else { return (-9, []) }
        if n == 0 || e.shutRead { return (0, []) }
        if ch.count == 0 {
            if ch.writers == 0 { return (0, []) }
            if e.nonblock { return (-11, []) }
            if !(try nWait(deadline: nil) { ch.count > 0 || ch.writers == 0 || e.shutRead }) { return (-11, []) }
        }
        let d = ch.take(n)
        return (d.count, d)
    }
    func nLocalWrite(_ fd: Int32, _ b: [UInt8]) throws -> Int? {
        if let f = efds[fd] {
            if b.count < 8 { return -22 }
            var v: UInt64 = 0
            for i in 0..<8 { v |= UInt64(b[i]) << (8 * UInt64(i)) }
            if v == UInt64.max { return -22 }
            if f.count > UInt64.max - 1 - v {
                if f.nonblock { return -11 }
                if !(try nWait(deadline: nil) { f.count <= UInt64.max - 1 - v }) { return -11 }
            }
            f.count += v
            return 8
        }
        guard let e = LocalIO.ends[fd] else { return nil }
        guard let ch = e.tx else { return -9 }
        if e.shutWrite || ch.readers == 0 { return -32 }
        if b.isEmpty { return 0 }
        if ch.count >= LChan.capacity {
            if e.nonblock { return -11 }
            if !(try nWait(deadline: nil) { ch.count < LChan.capacity || ch.readers == 0 }) { return -11 }
            if ch.readers == 0 { return -32 }
        }
        let k = min(b.count, LChan.capacity - ch.count)
        ch.buf.append(contentsOf: b[0..<k])
        return k
    }
    /// 閉じる（VM の中の物なら true）
    func nLocalClose(_ fd: Int32) -> Bool {
        if let f = efds.removeValue(forKey: fd) { f.refs -= 1; return true }
        if epolls.removeValue(forKey: fd) != nil { return true }
        if let e = LocalIO.ends.removeValue(forKey: fd) {
            e.refs -= 1
            if e.refs == 0 { e.closeLast() }
            return true
        }
        return false
    }

    // MARK: 本体
    /// svc の時: x8 = 番号、x0〜x5 = 引数。答えは x0（失敗は -errno）
    func rawSyscall(_ c: Arm64, nr: UInt64) throws {
        func r(_ v: Int64) { c.setX(0, UInt64(bitPattern: v)) }
        func i32(_ i: Int) -> Int32 { Int32(truncatingIfNeeded: c.X(i)) }
        /// Bionic の関数を使う（-1 と errno を -errno にする）
        func shim(_ name: String) throws {
            guard let f = shims[name] else { r(-38); return }
            setErrno(0)
            try f(self, c)
            if Int64(bitPattern: c.X(0)) == -1 { let e = errnoNow(); if e != 0 { r(-Int64(e)) } }
        }
        /// x[from...] を x[0...] に寄せる（dirfd などを抜く）
        func shift(_ from: Int, _ n: Int) { for k in 0..<n { c.setX(k, c.X(from + k)) } }
        func path(_ i: Int, dirfd: Int) throws -> String {
            let p = try cstr(c.X(i))
            if p.hasPrefix("/") { return VFS.norm(p) }
            let d = i32(dirfd)
            if d != -100, let o = vm.vfs.fds[d] { return VFS.norm(o.path + "/" + p) }   // AT_FDCWD は -100
            return VFS.norm("/" + p)
        }
        func refuse(_ e: Int64, _ why: String) { warnOnce("[sys] \(Self.syscallNames[nr] ?? "\(nr)") は断りました: \(why)"); r(-e) }
        func validFd(_ fd: Int32) -> Bool {
            fd >= 0 && (fd <= 2 || vm.vfs.fds[fd] != nil || LocalIO.isLocal(fd) || efds[fd] != nil || epolls[fd] != nil || nExtraValid(fd))
        }
        let pid = Int64(VM.appPid), uid = Int64(VM.appUid)

        switch nr {
        // --- ファイル ---
        case 17: try mem.write(c.X(0), Array("/".utf8) + [0]); r(2)                       // getcwd（長さは NUL 込み）
        case 23:                                                                              // dup
            let fd = i32(0)
            if let e = LocalIO.ends[fd] { e.refs += 1; let k = nNewFd(); LocalIO.ends[k] = e; r(Int64(k)) }
            else if let f = efds[fd] { f.refs += 1; let k = nNewFd(); efds[k] = f; r(Int64(k)) }
            else { try shim("dup") }
        case 24:                                                                              // dup3
            if c.X(0) == c.X(1) { r(-22); break }
            let a = i32(0), b = i32(1)
            guard validFd(a) else { r(-9); break }
            _ = nLocalClose(b)
            if let e = LocalIO.ends[a] { e.refs += 1; LocalIO.ends[b] = e; vm.vfs.fds[b] = nil }
            else if let f = efds[a] { f.refs += 1; efds[b] = f; vm.vfs.fds[b] = nil }
            else { try shim("dup2") }
            r(Int64(b))
        case 25:                                                                              // fcntl
            let fd = i32(0)
            guard validFd(fd) else { r(-9); break }
            switch i32(1) {
            case 0, 1030: c.setX(0, c.X(0)); try rawSyscall(c, nr: 23)                         // F_DUPFD・F_DUPFD_CLOEXEC
            case 1, 2: r(0)                                                                   // F_GETFD・F_SETFD（exec が無いので関係なし）
            case 3:                                                                           // F_GETFL
                var fl: Int64 = 2
                if let e = LocalIO.ends[fd] { fl = (e.socket ? 2 : (e.tx != nil ? 1 : 0)) | (e.nonblock ? 0x800 : 0) }
                else if let f = efds[fd] { fl = 2 | (f.nonblock ? 0x800 : 0) }
                else if let k = RealNet.socks[fd] { fl = 2 | (k.nonblock ? 0x800 : 0) }
                else if let t = timerfds[fd] { fl = (t.nonblock ? 0x800 : 0) }
                else if let o = vm.vfs.fds[fd] { fl = (o.write ? 2 : 0) | (o.append ? 0x400 : 0) }
                r(fl)
            case 4:                                                                           // F_SETFL
                let nb = c.X(2) & 0x800 != 0
                LocalIO.ends[fd]?.nonblock = nb; efds[fd]?.nonblock = nb
                RealNet.socks[fd]?.nonblock = nb; timerfds[fd]?.nonblock = nb; inotifies[fd]?.nonblock = nb; signalfds[fd]?.nonblock = nb
                r(0)
            case 5, 6, 7, 36, 37, 38: r(0)                                                    // 鍵（1 つのプロセスなので、いつも取れる）
            default: r(-22)
            }
        case 29:                                                                              // ioctl
            let fd = i32(0)
            guard validFd(fd) else { r(-9); break }
            if c.X(1) == 0x541b {                                                             // FIONREAD
                let n = LocalIO.ends[fd]?.rx?.count ?? (vm.vfs.fds[fd].map { max(0, (vm.vfs.files.size($0.path) ?? 0) - $0.pos) } ?? 0)
                try mem.w32(c.X(2), UInt32(n)); r(0)
            } else if c.X(1) == 0x5421 {                                                      // FIONBIO
                let nb = try mem.r32(c.X(2)) != 0
                LocalIO.ends[fd]?.nonblock = nb; efds[fd]?.nonblock = nb; r(0)
            } else { r(-25) }                                                                 // ENOTTY（端末ではない）
        case 34: c.setX(0, c.X(1)); c.setX(1, c.X(2)); try shim("mkdir")                     // mkdirat
        case 35:                                                                              // unlinkat
            let p = try path(1, dirfd: 0)
            if c.X(2) & 0x200 != 0 {
                guard vm.vfs.dirs.contains(p) else { r(vm.vfs.files.has(p) ? -20 : -2); break }
                if !(vm.vfs.list(p) ?? []).isEmpty { r(-39); break }                         // ENOTEMPTY
                _ = vm.vfs.remove(p); vm.vfs.dirty = true; r(0)
            } else {
                if vm.vfs.dirs.contains(p) { r(-21); break }                                 // EISDIR
                if vm.vfs.files.removeValue(forKey: p) != nil { vm.vfs.dirty = true; r(0) } else { r(-2) }
            }
        case 38, 276:                                                                         // renameat・renameat2
            let a = try path(1, dirfd: 0), b = try path(3, dirfd: 2)
            if nr == 276 && c.X(4) & 1 != 0 && vm.vfs.exists(b) { r(-17); break }           // RENAME_NOREPLACE
            if vm.vfs.files.has(a) { vm.vfs.files.move(a, b) } else if vm.vfs.dirs.contains(a) { vm.vfs.moveDir(a, b) } else { r(-2); break }
            vm.vfs.dirty = true; r(0)
        case 43, 44:                                                                          // statfs・fstatfs（Java の StatFs と同じ数）
            if nr == 43 { guard vm.vfs.exists(try path(0, dirfd: -1)) else { r(-2); break } } else { guard validFd(i32(0)) else { r(-9); break } }
            let a = c.X(1); try mem.fill(a, 0, 120)
            let blocks: UInt64 = (64 << 30) / 4096, free: UInt64 = (32 << 30) / 4096
            for (o, v) in [(0, UInt64(0xEF53)), (8, 4096), (16, blocks), (24, free), (32, free), (40, 1 << 20), (48, 1 << 19), (64, 255), (72, 4096)] as [(UInt64, UInt64)] {
                try mem.w64(a + o, v)
            }
            r(0)
        case 46: try shim("ftruncate")
        case 48, 439: shift(1, 2); try shim("access")                                        // faccessat・faccessat2
        case 49, 50, 52, 53, 54, 55, 88, 81: r(0)                                            // chdir・fchmod など（持ち主は 1 人）・utimensat・sync
        case 56:                                                                              // openat
            let p = try path(1, dirfd: 0)
            let fd = openPath(p, i32(2)); r(fd < 0 ? Int64(fd) : Int64(fd))
        case 57:                                                                              // close
            let fd = i32(0)
            if nLocalClose(fd) || nExtraClose(fd) { r(0) }
            else if jIsJava(fd) { r(try jCall("close(\(Self.jFD))V", [.ref(try jFdObj(fd))]).0) }
            else if fd > 2, vm.vfs.fds[fd] == nil { r(-9) } else { try shim("close") }
        case 59: try nPipe(c, flags: c.X(1)); r(Int64(bitPattern: c.X(0)))                   // pipe2
        case 61:                                                                              // getdents64
            let fd = i32(0), buf = c.X(1), cap = Int(c.X(2))
            guard var o = vm.vfs.fds[fd] else { r(-9); break }
            guard let l = vm.vfs.list(o.path) else { r(-20); break }                         // ENOTDIR
            let all = [".", ".."] + l
            var used = 0
            while o.pos < all.count {
                let name = Array(all[o.pos].utf8)
                let rec = (19 + name.count + 1 + 7) & ~7
                if used + rec > cap { if used == 0 { r(-22); return }; break }
                let e = buf + UInt64(used)
                try mem.fill(e, 0, rec)
                try mem.w64(e, UInt64(o.pos + 1)); try mem.w64(e + 8, UInt64(o.pos + 1)); try mem.w16(e + 16, UInt16(rec))
                let full = o.path == "/" ? "/" + all[o.pos] : o.path + "/" + all[o.pos]
                try mem.w8(e + 18, (o.pos < 2 || vm.vfs.dirs.contains(full)) ? 4 : 8)
                try mem.write(e + 19, name)
                used += rec; o.pos += 1
            }
            vm.vfs.fds[fd] = o; r(Int64(used))
        case 62: if LocalIO.isLocal(i32(0)) || efds[i32(0)] != nil { r(-29) } else { try shim("lseek") }   // ESPIPE
        case 63:                                                                              // read
            let fd = i32(0)
            if let (k, d) = try nLocalRead(fd, Int(c.X(2))) ?? nExtraRead(fd, Int(c.X(2))) { if k > 0 { try mem.write(c.X(1), d) }; r(Int64(k)) }
            else if fd > 2 && vm.vfs.fds[fd] == nil { r(-9) }
            else { try shim("read") }
        case 64:                                                                              // write
            let fd = i32(0), b = try mem.read(c.X(1), Int(c.X(2)))
            if let k = try nLocalWrite(fd, b) ?? nExtraWrite(fd, b) { r(Int64(k)) } else { try shim("write") }
        case 65, 66:                                                                          // readv・writev
            let iov = c.X(1), cnt = Int(c.X(2)), fd = c.X(0)
            var total: Int64 = 0
            for k in 0..<cnt {
                let base = try mem.r64(iov + UInt64(16 * k)), len = try mem.r64(iov + UInt64(16 * k + 8))
                if len == 0 { continue }
                c.setX(0, fd); c.setX(1, base); c.setX(2, len)
                try rawSyscall(c, nr: nr == 65 ? 63 : 64)
                let got = Int64(bitPattern: c.X(0))
                if got < 0 { if total == 0 { total = got }; break }
                total += got
                if UInt64(got) < len { break }
            }
            r(total)
        case 67: try shim("pread64")
        case 68:                                                                              // pwrite64
            guard let o = vm.vfs.fds[i32(0)] else { r(LocalIO.isLocal(i32(0)) ? -29 : -9); break }
            guard o.write else { r(-9); break }
            vm.vfs.files.pwrite(o.path, Int(c.X(3)), try mem.read(c.X(1), Int(c.X(2))))
            vm.vfs.mtime[o.path] = vm.currentMillis(); vm.vfs.dirty = true
            r(Int64(c.X(2)))
        case 71:                                                                              // sendfile(out, in, off*, count)
            let out = c.X(0), inn = i32(1), offp = c.X(2), count = Int(c.X(3))
            guard let o = vm.vfs.fds[inn] else { r(-9); break }
            var pos = offp != 0 ? Int(try mem.r64(offp)) : o.pos
            let d = vm.vfs.files.pread(o.path, pos, count) ?? []
            let tmp = heap.alloc(max(d.count, 1)); defer { heap.free(tmp) }
            try mem.write(tmp, d)
            c.setX(0, out); c.setX(1, tmp); c.setX(2, UInt64(d.count))
            try rawSyscall(c, nr: 64)
            let w = Int64(bitPattern: c.X(0))
            if w > 0 {
                pos += Int(w)
                if offp != 0 { try mem.w64(offp, UInt64(pos)) } else if var o2 = vm.vfs.fds[inn] { o2.pos = pos; vm.vfs.fds[inn] = o2 }
            }
            r(w)
        case 73:                                                                              // ppoll(fds, n, ts*, sigmask)
            var ms: Int64 = -1
            if c.X(2) != 0 { ms = Int64(bitPattern: try mem.r64(c.X(2))) * 1000 + Int64(bitPattern: try mem.r64(c.X(2) + 8)) / 1_000_000 }
            r(try nPoll(c.X(0), Int(c.X(1)), ms))
        case 78:                                                                              // readlinkat
            let p = try path(1, dirfd: 0)
            var target: String? = nil
            if p == "/proc/self/exe" { target = "/system/bin/app_process64" }
            else if p.hasPrefix("/proc/self/fd/"), let n = Int32(p.dropFirst(14)) {
                if let o = vm.vfs.fds[n] { target = o.path }
                else if let e = LocalIO.ends[n] { target = e.socket ? "socket:[\(n)]" : "pipe:[\(n)]" }
                else if efds[n] != nil { target = "anon_inode:[eventfd]" }
                else { r(-2); break }
            }
            guard let t = target else { r(vm.vfs.exists(p) ? -22 : -2); break }
            let b = Array(t.utf8.prefix(Int(c.X(3))))
            try mem.write(c.X(2), b); r(Int64(b.count))
        case 79:                                                                              // newfstatat
            if c.X(3) & 0x1000 != 0, (try cstr(c.X(1))).isEmpty { c.setX(0, c.X(0)); c.setX(1, c.X(2)); try rawSyscall(c, nr: 80); break }
            if try writeStat(try path(1, dirfd: 0), c.X(2)) { r(0) } else { r(-2) }
        case 80:                                                                              // fstat
            let fd = i32(0)
            if LocalIO.ends[fd] != nil || efds[fd] != nil || LocalIO.listens[fd] != nil {
                let a = c.X(1); try mem.fill(a, 0, 128)
                let sock = LocalIO.ends[fd]?.socket ?? true
                try mem.w64(a + 8, UInt64(fd)); try mem.w32(a + 16, efds[fd] != nil ? 0o600 : (sock ? 0o140777 : 0o10600))
                try mem.w32(a + 20, 1); try mem.w32(a + 24, UInt32(uid)); try mem.w32(a + 28, UInt32(uid)); try mem.w32(a + 56, 4096)
                r(0)
            } else if fd > 2 && vm.vfs.fds[fd] == nil { r(-9) } else { try shim("fstat") }
        case 82, 83: try shim("fsync")
        case 93, 94: throw NativeStop(description: "ネイティブ部品が exit しました（\(Int64(bitPattern: c.X(0)))）")
        case 95, 260: r(-10)                                                                  // waitid・wait4: 子のプロセスは作れないので、いつも居ない（ECHILD）
        case 96: r(Int64(javaTid()))                                                          // set_tid_address
        case 99: r(0)                                                                         // set_robust_list
        case 98: r(try nFutex(c))
        case 101: try shim("nanosleep")
        case 113:                                                                             // clock_gettime
            let ts = NativeClock.ts(realtime: [0, 5, 8, 11].contains(i32(0)))                 // REALTIME・_COARSE・_ALARM・TAI は壁の時計
            try mem.w64(c.X(1), UInt64(ts.0)); try mem.w64(c.X(1) + 8, UInt64(ts.1)); r(0)
        case 114: if c.X(1) != 0 { try mem.w64(c.X(1), 0); try mem.w64(c.X(1) + 8, 1) }; r(0)  // clock_getres: 1 ns
        case 115: try shim("clock_nanosleep"); if c.X(0) != 0 { r(-Int64(c.X(0))) }          // clock_nanosleep は errno を返す形
        case 122: r(0)                                                                        // sched_setaffinity
        case 123:                                                                             // sched_getaffinity: CPU 4 個（sysconf と同じ）
            let n = min(Int(c.X(1)), 8)
            guard n > 0 else { r(-22); break }
            try mem.fill(c.X(2), 0, n); try mem.w8(c.X(2), 0x0f); r(Int64(n))
        case 124: try shim("sched_yield")
        case 129, 130, 131:                                                                   // kill・tkill・tgkill
            let target = Int64(Int32(truncatingIfNeeded: c.X(nr == 131 ? 1 : 0))), sig = Int64(c.X(nr == 131 ? 2 : 1))
            let mine = nr == 129 ? (target == pid || target == 0) : (target == pid || target == Int64(javaTid()) || threadTids().contains(UInt64(target)))
            if !mine { r(nr == 129 && target == -1 ? -1 : -3); break }                        // ほかのプロセス・スレッドは居ない
            if sig == 0 { r(0); break }
            if sig == 6 { throw NativeStop(description: "ネイティブ部品が自分に SIGABRT を送りました（\(where_(c.X(30)))）") }
            if sigHandlers[sig] == nil && [17, 18, 23, 28].contains(sig) { r(0); break }      // 何もしないのが決まりの合図（受け手を置いていない）
            refuse(1, "合図 \(sig) を届ける仕組みがありません（受け手は動きません）")
        case 132:                                                                             // sigaltstack
            if c.X(1) != 0 { try mem.fill(c.X(1), 0, 24); try mem.w32(c.X(1) + 8, 2) }        // SS_DISABLE
            r(0)
        case 134:                                                                             // rt_sigaction
            let sig = Int64(c.X(0))
            guard sig >= 1 && sig <= 64 else { r(-22); break }
            if c.X(2) != 0 {
                try mem.fill(c.X(2), 0, 32)
                if let h = sigHandlers[sig] { try mem.w64(c.X(2), h.0); try mem.w64(c.X(2) + 8, h.1) }
            }
            if c.X(1) != 0 {
                if sig == 9 || sig == 19 { r(-22); break }
                let h = try mem.r64(c.X(1)), fl = try mem.r64(c.X(1) + 8)
                sigHandlers[sig] = h == 0 ? nil : (h, fl)
                if h > 1 { warnOnce("[sys] 合図の受け手（rt_sigaction \(sig)）は覚えましたが、DexVM は合図を届けないので呼ばれません") }
            }
            r(0)
        case 135:                                                                             // rt_sigprocmask
            if c.X(2) != 0 { try mem.w64(c.X(2), sigMask) }
            if c.X(1) != 0 {
                let set = try mem.r64(c.X(1))
                switch c.X(0) { case 0: sigMask |= set; case 1: sigMask &= ~set; case 2: sigMask = set; default: r(-22); return }
            }
            r(0)
        case 136: try mem.w64(c.X(0), 0); r(0)                                                // rt_sigpending: 届いていない
        case 160: try shim("uname"); r(0)
        case 163, 261:                                                                        // getrlimit・prlimit64
            let res: UInt64, newp: UInt64, oldp: UInt64
            if nr == 163 { res = c.X(0); newp = 0; oldp = c.X(1) }
            else {
                let p = Int64(Int32(truncatingIfNeeded: c.X(0)))
                if p != 0 && p != pid { r(-3); break }
                res = c.X(1); newp = c.X(2); oldp = c.X(3)
            }
            guard let lim = Self.rlimit(Int(res)) else { r(-22); break }
            if newp != 0 {
                let cur = try mem.r64(newp), mx = try mem.r64(newp + 8)
                if cur > mx || (mx > lim.1 && lim.1 != UInt64.max) { r(cur > mx ? -22 : -1); break }   // 上限を上げるのは EPERM
            }
            if oldp != 0 { try mem.w64(oldp, lim.0); try mem.w64(oldp + 8, lim.1) }
            r(0)
        case 165:                                                                             // getrusage: 使った時間は分からないので 0
            try mem.fill(c.X(1), 0, 144); r(0)
        case 166: let old = umaskV; umaskV = c.X(0) & 0o777; r(Int64(old))                  // umask
        case 167:                                                                             // prctl
            switch c.X(0) {
            case 15: r(0)                                                                     // PR_SET_NAME
            case 16: try mem.write(c.X(1), Array("dexvm".utf8) + [0]); r(0)                   // PR_GET_NAME
            case 3: r(dumpable)
            case 4: guard c.X(1) <= 1 else { r(-22); break }; dumpable = Int64(c.X(1)); r(0)
            case 1, 36, 0x53564d41: r(0)                                                      // PDEATHSIG・CHILD_SUBREAPER・SET_VMA
            case 38: guard c.X(1) == 1 else { r(-22); break }; r(0)                           // NO_NEW_PRIVS
            case 39: r(1)
            case 21, 22: r(2)                                                                 // GET_SECCOMP: アプリは seccomp の中
            case 23: r(0)                                                                     // CAPBSET_READ: 持たない
            default: r(-22)
            }
        case 168: if c.X(0) != 0 { try mem.w32(c.X(0), 0) }; if c.X(1) != 0 { try mem.w32(c.X(1), 0) }; r(0)   // getcpu
        case 169: try shim("gettimeofday"); r(0)
        case 172: r(pid)
        case 173: r(1)
        case 174, 175, 176, 177: r(uid)
        case 178: r(Int64(javaTid()))
        case 179:                                                                             // sysinfo
            let a = c.X(0); try mem.fill(a, 0, 112)
            let up = UInt64(vm.javaNanos() / 1_000_000_000)
            let total: UInt64 = 1 << 30
            try mem.w64(a, up)
            try mem.w64(a + 32, total); try mem.w64(a + 40, total / 2)
            try mem.w16(a + 80, 1); try mem.w32(a + 104, 1)
            r(0)
        case 199:                                                                             // socketpair
            guard c.X(0) == 1 else { r(-97); break }
            let (x, y) = LocalIO.pairEnds()
            let nb = c.X(1) & 0x800 != 0
            x.nonblock = nb; y.nonblock = nb
            let a = nNewFd(), b = nNewFd()
            LocalIO.ends[a] = x; LocalIO.ends[b] = y
            try mem.w32(c.X(3), UInt32(a)); try mem.w32(c.X(3) + 4, UInt32(b)); r(0)
        case 214: r(Int64(dataAddr("__dexvm_brk", size: 16)))                                // brk: 伸ばせない（malloc は mmap を使う）
        case 215: try shim("munmap"); r(0)
        case 216:                                                                             // mremap
            let old = c.X(0), olds = c.X(1), news = c.X(2)
            if news <= olds { r(Int64(old)); break }
            guard c.X(3) & 1 != 0 else { r(-12); break }                                     // MAYMOVE が無いと伸ばせない（ENOMEM）
            let p = mem.reserve(news)
            try mem.move(p, old, Int(olds))
            mem.release(old, olds); r(Int64(p))
        case 220:                                                                             // clone
            if c.X(0) & 0x10000 != 0 { refuse(11, "直接のスレッド作り（clone）はできません。pthread_create は使えます") }
            else { refuse(11, "iPad の上ではプロセスを増やせません（fork）") }
        case 221, 281: refuse(13, "iPad の上では、ほかのプログラムを動かせません")             // execve・execveat
        case 222: try shim("mmap")
        case 226, 227, 228, 229, 230, 231, 233: r(0)                                          // mprotect（メモリはいつも読み書きできる）・msync・mlock・madvise
        case 232:                                                                             // mincore
            let pages = (Int(c.X(1)) + 4095) / 4096
            try mem.fill(c.X(2), 1, pages); r(0)
        case 278:                                                                             // getrandom
            let a = c.X(0), n = Int(c.X(1))
            try mem.write(a, (0..<n).map { _ in UInt8.random(in: 0...255) }); r(Int64(n))
        case 279:                                                                             // memfd_create
            let name = String((try cstr(c.X(0))).map { $0 == "/" ? "_" : $0 })
            let p = "/memfd/\(LocalIO.memfdNext):\(name)"; LocalIO.memfdNext += 1
            vm.vfs.mkdirs("/memfd"); vm.vfs.files[p] = []
            let fd = nNewFd(); vm.vfs.fds[fd] = VFS.Open(path: p, pos: 0, write: true, append: false)
            r(Int64(fd))
        case 283: r(c.X(0) == 0 ? 0 : -22)                                                    // membarrier: QUERY = 何も使えない
        case 291:                                                                             // statx
            let p: String
            if c.X(2) & 0x1000 != 0, (try cstr(c.X(1))).isEmpty {
                guard let o = vm.vfs.fds[i32(0)] else { r(-9); break }
                p = o.path
            } else { p = try path(1, dirfd: 0) }
            let isDir = vm.vfs.dirs.contains(p)
            guard isDir || vm.vfs.files.has(p) else { r(-2); break }
            let a = c.X(4); try mem.fill(a, 0, 256)
            let size = UInt64(vm.vfs.files.size(p) ?? 4096), t = UInt64((vm.vfs.mtime[p] ?? 0) / 1000)
            try mem.w32(a, 0x7ff); try mem.w32(a + 4, 4096); try mem.w32(a + 16, 1)
            try mem.w32(a + 20, UInt32(uid)); try mem.w32(a + 24, UInt32(uid))
            try mem.w16(a + 28, isDir ? 0o40771 : 0o100660)
            try mem.w64(a + 32, UInt64(truncatingIfNeeded: p.hashValue) & 0xffff_ffff)
            try mem.w64(a + 40, size); try mem.w64(a + 48, (size + 511) / 512)
            for o: UInt64 in [64, 80, 96, 112] { try mem.w64(a + o, t) }
            r(0)
        case 435: r(-38)                                                                      // clone3: Android の seccomp も ENOSYS（clone に戻る）
        case 19:                                                                              // eventfd2
            let f = NEventFd(); f.count = UInt64(c.X(0) & 0xffff_ffff)
            f.semaphore = c.X(1) & 1 != 0; f.nonblock = c.X(1) & 0x800 != 0
            let fd = nNewFd(); efds[fd] = f; r(Int64(fd))
        case 20: let fd = nNewFd(); epolls[fd] = NEpoll(); r(Int64(fd))                      // epoll_create1
        case 21:                                                                              // epoll_ctl(ep, op, fd, event*)
            guard let ep = epolls[i32(0)] else { r(-9); break }
            let fd = i32(2)
            guard validFd(fd), fd != i32(0) else { r(fd == i32(0) ? -22 : -9); break }
            switch c.X(1) {
            case 1: if ep.watch[fd] != nil { r(-17); break }; ep.watch[fd] = (try mem.r32(c.X(3)), try mem.r64(c.X(3) + 8)); r(0)
            case 3: if ep.watch[fd] == nil { r(-2); break }; ep.watch[fd] = (try mem.r32(c.X(3)), try mem.r64(c.X(3) + 8)); r(0)
            case 2: if ep.watch.removeValue(forKey: fd) == nil { r(-2) } else { r(0) }
            default: r(-22)
            }
        case 22:                                                                              // epoll_pwait(ep, events*, max, timeout, sigmask)
            guard let ep = epolls[i32(0)] else { r(-9); break }
            let out = c.X(1), mx = Int(i32(2)), ms = Int64(i32(3))
            guard mx > 0 else { r(-22); break }
            let watched = ep.watch.sorted(by: { $0.key < $1.key }).filter { jIsJava($0.key) || nReady($0.key, 0) & 0x20 == 0 }
            let rv = try nReadyWait(watched.map { ($0.key, $0.value.0 & 0xffff) }, ms)
            var got: [(UInt32, UInt64)] = []
            for (k, w) in watched.enumerated() {
                if rv[k] & 0x20 != 0 || rv[k] == 0 { continue }
                got.append((rv[k], w.value.1))
                if got.count >= mx { break }
            }
            for (k, e) in got.enumerated() {
                // ARM64 の epoll_event は 16 バイト（events 4・隙間 4・data 8）
                try mem.w32(out + UInt64(16 * k), e.0); try mem.w64(out + UInt64(16 * k + 8), e.1)
            }
            // EPOLLONESHOT（1<<30）は一度出したら止める
            for (fd, (ev, data)) in ep.watch where ev & (1 << 30) != 0 && got.contains(where: { $0.1 == data }) { ep.watch[fd] = (0, data) }
            r(Int64(got.count))
        default:
            if try rawSyscall2(c, nr: nr) { return }
            warnOnce("未実装のシステムの呼び出し: \(nr)（\(where_(c.pc))）")
            r(-38)  // ENOSYS
        }
    }

    // MARK: 中身の手伝い
    static func rlimit(_ res: Int) -> (UInt64, UInt64)? {
        let inf = UInt64.max
        switch res {
        case 7: return (1024, 32768)        // NOFILE（Java の Os.getrlimit と同じ）
        case 3: return (8 << 20, inf)       // STACK
        case 4: return (0, inf)             // CORE
        case 8: return (64 << 10, 64 << 10) // MEMLOCK
        case 13, 14: return (0, 0)          // NICE・RTPRIO
        case 0...15: return (inf, inf)
        default: return nil
        }
    }
    func threadTids() -> [UInt64] { nthreads.values.map { $0.tid } }

    func nPipe(_ c: Arm64, flags: UInt64) throws {
        let ch = LChan()
        let rd = LEnd(rx: ch, tx: nil, socket: false), wr = LEnd(rx: nil, tx: ch, socket: false)
        let nb = flags & 0x800 != 0
        rd.nonblock = nb; wr.nonblock = nb
        let a = nNewFd(), b = nNewFd()
        LocalIO.ends[a] = rd; LocalIO.ends[b] = wr
        try mem.w32(c.X(0), UInt32(a)); try mem.w32(c.X(0) + 4, UInt32(b))
        c.setX(0, 0)
    }

    /// poll の中身（struct pollfd: fd 4・events 2・revents 2）。ms < 0 は決まり無し
    func nPoll(_ fds: UInt64, _ n: Int, _ ms: Int64) throws -> Int64 {
        var list: [(Int32, UInt32)] = []
        for k in 0..<n {
            let a = fds + UInt64(8 * k)
            list.append((Int32(bitPattern: try mem.r32(a)), UInt32(try mem.r16(a + 4))))
        }
        let rv = try nReadyWait(list, ms)
        for k in 0..<n { try mem.w16(fds + UInt64(8 * k + 6), UInt16(truncatingIfNeeded: rv[k])) }
        return Int64(rv.filter { $0 != 0 }.count)
    }
    /// 並べた fd のどれかが読める・書けるまで待つ（ms < 0 は決まり無し）。Java の側の fd は Java の poll で 20 ms ずつ見る
    func nReadyWait(_ list: [(Int32, UInt32)], _ ms: Int64) throws -> [UInt32] {
        let jlist = list.filter { $0.0 >= 0 && jIsJava($0.0) && LocalIO.listens[$0.0] == nil }
        let fdsOnly = list.map { $0.0 }
        func scan(_ j: [Int32: UInt32]) -> [UInt32] {
            list.map { (fd, ev) in fd < 0 ? 0 : (j[fd].map { $0 & (ev | 0x38) } ?? nReady(fd, ev | 0x18)) }
        }
        let end: Int64? = ms < 0 ? nil : vm.javaNanos() + ms * 1_000_000
        var rv = scan(try jPoll(jlist, ms: 0))
        while !rv.contains(where: { $0 != 0 }) && ms != 0 {
            let now = vm.javaNanos()
            if let end, now >= end { break }
            var dl = end
            if let t = nTimerDeadline(fdsOnly) { dl = dl.map { min($0, t) } ?? t }
            if jlist.isEmpty {
                let ok = try nWait(deadline: dl) { scan([:]).contains { $0 != 0 } }
                rv = scan([:])
                if !ok && !threadsAvailable && nTimerDeadline(fdsOnly) == nil { break }   // 1 本で動く版: ほかに待てる相手がいない
            } else {
                let left = dl.map { max(0, ($0 - now) / 1_000_000) } ?? 20
                let local = list.contains { $0.0 >= 0 && !jIsJava($0.0) } || list.contains { LocalIO.listens[$0.0] != nil }
                let j: [Int32: UInt32]
                if local {
                    _ = try nWait(deadline: now + min(left, 20) * 1_000_000) { scan([:]).contains { $0 != 0 } }
                    j = try jPoll(jlist, ms: 0)
                } else {
                    j = try jPoll(jlist, ms: Int32(min(left, 1000)))
                }
                rv = scan(j)
            }
        }
        return rv
    }

    /// futex: WAIT は値が同じ間だけ待つ。WAKE で起こす（起きた後に値を見直すのは呼んだ側の決まり）
    func nFutex(_ c: Arm64) throws -> Int64 {
        let addr = c.X(0), op = Int(c.X(1) & 0x7f), val = UInt32(truncatingIfNeeded: c.X(2))
        switch op {
        case 0, 9:                                                                            // WAIT・WAIT_BITSET
            if try mem.r32(addr) != val { return -11 }                                       // EAGAIN
            var deadline: Int64? = nil
            if c.X(3) != 0 {
                let ns = Int64(bitPattern: try mem.r64(c.X(3))) * 1_000_000_000 + Int64(bitPattern: try mem.r64(c.X(3) + 8))
                if op == 0 { deadline = vm.javaNanos() + ns }
                else { deadline = c.X(1) & 256 != 0 ? vm.javaNanos() + (ns - { let t = NativeClock.ts(realtime: true); return t.0 * 1_000_000_000 + t.1 }()) : ns }
            }
            guard threadsAvailable else {
                // 1 本で動く版: ほかに動けるスレッドを動かしてみて、戻る（起こされたのと同じ扱い。呼んだ側が値を見直す）
                _ = try vm.runOneRealThread()
                return 0
            }
            let gen = futexGen[addr, default: 0]
            futexWaiters[addr, default: 0] += 1
            defer { futexWaiters[addr, default: 1] -= 1; if futexWaiters[addr] == 0 { futexWaiters[addr] = nil } }
            let ok = try nWait(deadline: deadline) { [unowned self] in self.futexGen[addr, default: 0] != gen }
            return ok ? 0 : -110                                                              // ETIMEDOUT
        case 1, 10:                                                                           // WAKE・WAKE_BITSET
            let n = Int(c.X(2) & 0x7fff_ffff)
            let w = futexWaiters[addr] ?? 0
            if w > 0 { futexGen[addr, default: 0] &+= 1 }
            return Int64(min(n, w))
        default:
            warnOnce("[sys] futex の \(op) 番はまだありません")
            return -38
        }
    }

    /// libc の syscall(nr, ...) : x0 = 番号、x1〜x6 = 引数。失敗は -1 と errno
    func libcSyscall(_ c: Arm64) throws {
        let nr = c.X(0)
        for k in 0..<6 { c.setX(k, c.X(k + 1)) }
        c.setX(8, nr)
        try rawSyscall(c, nr: nr)
        let v = Int64(bitPattern: c.X(0))
        if v < 0 && v > -4096 { setErrno(Int32(-v)); c.setX(0, UInt64(bitPattern: -1)) }
    }

    /// Bionic の関数（read・write・close・pipe・poll・eventfd など）も VM の中の通り道を知るようにする
    func installNativeSyscalls() {
        var s = shims
        defer { shims = s }
        let oldRead = s["read"], oldWrite = s["write"], oldClose = s["close"], oldDup = s["dup"], oldDup2 = s["dup2"]
        func fd0(_ c: Arm64) -> Int32 { Int32(truncatingIfNeeded: c.X(0)) }
        func back(_ rt: NativeRuntime, _ c: Arm64, _ v: Int64) {
            if v < 0 { rt.fail(c, Int32(-v)) } else { c.setX(0, UInt64(v)) }
        }
        s["syscall"] = { rt, c in try rt.libcSyscall(c) }
        // errno の置き場（bionic は *__errno()）。これまで無かったので、errno を読むネイティブ部品は名前が見つからなかった
        if s["__errno"] == nil { s["__errno"] = { rt, c in c.setX(0, rt.errnoAddr) } }
        s["read"] = { rt, c in
            if let (k, d) = try rt.nLocalRead(fd0(c), Int(c.X(2))) { if k > 0 { try rt.mem.write(c.X(1), d) }; back(rt, c, Int64(k)); return }
            try oldRead?(rt, c)
        }
        s["__read_chk"] = s["read"]
        s["write"] = { rt, c in
            if let k = try rt.nLocalWrite(fd0(c), try rt.mem.read(c.X(1), Int(c.X(2)))) { back(rt, c, Int64(k)); return }
            try oldWrite?(rt, c)
        }
        s["__write_chk"] = s["write"]
        s["close"] = { rt, c in if rt.nLocalClose(fd0(c)) { c.setX(0, 0); return }; try oldClose?(rt, c) }
        s["dup"] = { rt, c in
            if LocalIO.ends[fd0(c)] != nil || rt.efds[fd0(c)] != nil { try rt.rawSyscall(c, nr: 23); back(rt, c, Int64(bitPattern: c.X(0))); return }
            try oldDup?(rt, c)
        }
        s["dup2"] = { rt, c in
            if LocalIO.ends[fd0(c)] != nil || rt.efds[fd0(c)] != nil {
                if c.X(0) == c.X(1) { return }
                c.setX(2, 0); try rt.rawSyscall(c, nr: 24); back(rt, c, Int64(bitPattern: c.X(0))); return
            }
            try oldDup2?(rt, c)
        }
        s["pipe"] = { rt, c in try rt.nPipe(c, flags: 0) }
        s["pipe2"] = { rt, c in try rt.nPipe(c, flags: c.X(1)) }
        s["eventfd"] = { rt, c in try rt.rawSyscall(c, nr: 19); back(rt, c, Int64(bitPattern: c.X(0))) }
        s["poll"] = { rt, c in back(rt, c, try rt.nPoll(c.X(0), Int(c.X(1)), Int64(Int32(truncatingIfNeeded: c.X(2))))) }
        for (name, nr) in [("readv", 65), ("writev", 66), ("pwrite", 68), ("pwrite64", 68), ("socketpair", 199), ("epoll_create1", 20),
                           ("epoll_ctl", 21), ("getdents64", 61), ("sendfile", 71), ("memfd_create", 279), ("prlimit", 261),
                           ("getrlimit", 163), ("sigaltstack", 132), ("sched_getaffinity", 123), ("sysinfo", 179), ("statx", 291),
                           ("readlinkat", 78), ("unlinkat", 35), ("renameat", 38), ("fstatfs", 44), ("statfs", 43), ("getcpu", 168),
                           ("ppoll", 73), ("waitpid", 260), ("wait4", 260), ("fork", 220), ("vfork", 220), ("execve", 221),
                           ("execv", 221), ("execvp", 221), ("kill", 129), ("tgkill", 131), ("mremap", 216), ("mincore", 232),
                           ("getrusage", 165), ("umask", 166)] as [(String, UInt64)] {
            s[name] = { rt, c in
                if name == "fork" || name == "vfork" { c.setX(0, 0) }                        // clone の印 0 = プロセスを増やす
                try rt.rawSyscall(c, nr: nr)
                back(rt, c, Int64(bitPattern: c.X(0)))
            }
        }
        s["epoll_create"] = { rt, c in c.setX(0, 0); try rt.rawSyscall(c, nr: 20); back(rt, c, Int64(bitPattern: c.X(0))) }
        s["epoll_wait"] = { rt, c in c.setX(4, 0); try rt.rawSyscall(c, nr: 22); back(rt, c, Int64(bitPattern: c.X(0))) }
        s["epoll_pwait"] = s["epoll_wait"]
        s["getpgid"] = { rt, c in let p = Int64(Int32(truncatingIfNeeded: c.X(0))); if p == 0 || p == 4242 { c.setX(0, 4242) } else { rt.fail(c, 3) } }
        s["getpgrp"] = { _, c in c.setX(0, 4242) }
        s["getsid"] = s["getpgid"]
        s["setsid"] = { _, c in c.setX(0, 4242) }
        s["setpgid"] = { _, c in c.setX(0, 0) }
        for n in ["setuid", "setgid", "seteuid", "setegid"] {
            s[n] = { rt, c in if c.X(0) & 0xffff_ffff == 10100 { c.setX(0, 0) } else { rt.fail(c, 1) } }
        }
        s["sigaction"] = { rt, c in c.setX(8, 134); try rt.rawSyscall(c, nr: 134); back(rt, c, Int64(bitPattern: c.X(0))) }
        s["signal"] = { rt, c in
            let sig = Int64(c.X(0)), h = c.X(1)
            let old = rt.sigHandlers[sig]?.0 ?? 0
            if sig < 1 || sig > 64 || sig == 9 || sig == 19 { rt.fail(c, 22); c.setX(0, UInt64(bitPattern: -1)); return }
            rt.sigHandlers[sig] = h == 0 ? nil : (h, 0)
            c.setX(0, old)
        }
        s["raise"] = { rt, c in
            let sig = Int64(c.X(0))
            if sig == 6 { throw NativeStop(description: "ネイティブ部品が自分に SIGABRT を送りました（\(rt.where_(c.X(30))))") }
            if rt.sigHandlers[sig] == nil && [17, 18, 23, 28].contains(sig) { c.setX(0, 0); return }
            rt.warnOnce("[sys] raise(\(sig)) は断りました: 合図を届ける仕組みがありません")
            rt.fail(c, 1)
        }
    }
}

extension LocalIO {
    /// AF_UNIX のつながった 2 つの端
    static func pairEnds() -> (LEnd, LEnd) {
        let a2b = LChan(), b2a = LChan()
        let a = LEnd(rx: b2a, tx: a2b, socket: true), b = LEnd(rx: a2b, tx: b2a, socket: true)
        a.family = 1; b.family = 1
        return (a, b)
    }
}
