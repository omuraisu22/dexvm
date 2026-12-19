// RealNet.swift — 本物モードのインターネット（libcore の Linux のソケットの native）
//
// 本物の Android: java.net.Socket → PlainSocketImpl → IoBridge → Libcore.os（Linux）の socket・connect・recvfrom・sendto・poll …（C の bionic）。
// DexVM: その一番下（Linux の native）だけを Swift で作り、中身は iPad のアプリの接続（vm.net の open・read・write・tls・close。Net.swift の頼み）を使う。
// ファイルの番号（FileDescriptor）はファイル（VFS）と同じ数の並びから取り、ソケットは RealNet.socks で覚える。
// https: 本物は Conscrypt（BoringSSL）がこの番号の上で暗号の話をする。DexVM は iPad が暗号をするので、
// sysjar の SSLSocket が Sys.tlsUpgrade（下）で「この番号の接続を暗号つきにして」と頼み、そのあとは同じ番号で暗号の外の中身を読み書きする。

final class SSock {
    var family: Int32
    var id: Int = -1          // iPad 側の接続の番号（つないでから）
    var nonblock = false
    var rx: [UInt8] = []      // 先に読んでおいた分（poll で待った時など）
    var rxPos = 0
    var eof = false
    var shutRead = false
    var tls = false
    var chain: [[UInt8]] = []  // 相手の証明書（DER、葉から順に）。iPad が確かめたもの。古い iPad のアプリでは空
    var peerIP: [UInt8] = []
    var peerPort: Int32 = 0
    var localPort: Int32 = 0
    init(family: Int32) { self.family = family }
    var buffered: Int { rx.count - rxPos }
}

enum RealNet {
    nonisolated(unsafe) static var socks: [Int32: SSock] = [:]
}

extension VM {
    func installRealNet() {
        let L = "Llibcore/io/Linux;", FD = "Ljava/io/FileDescriptor;"
        let EBADF: Int32 = 9, EAGAIN: Int32 = 11, EINVAL: Int32 = 22, ENOTCONN: Int32 = 107, ECONNREFUSED: Int32 = 111,
            ETIMEDOUT: Int32 = 110, EHOSTUNREACH: Int32 = 113, EAFNOSUPPORT: Int32 = 97, ECONNRESET: Int32 = 104, EIO: Int32 = 5
        let old = natives[L] ?? [:]
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[L, default: [:]][sig] = f }

        func errno(_ vm: VM, _ fn: String, _ e: Int32) throws -> Error {
            let c = try vm.findClass("Landroid/system/ErrnoException;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(Ljava/lang/String;I)V")!, args: [.ref(o), .ref(vm.str(fn)), .int(Int64(e))])
            return JavaThrow(obj: o)
        }
        func fdNum(_ o: VMObject?) -> Int32 {
            guard let o = o, let f = o.cls.findField("descriptor") else { return -1 }
            return Int32(truncatingIfNeeded: o.fp[f.slot])
        }
        func sock(_ o: VMObject?) -> SSock? { RealNet.socks[fdNum(o)] }
        func newFd(_ vm: VM, _ num: Int32) throws -> VMObject {
            let c = try vm.findClass(FD); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
            if let f = c.findField("descriptor") { o.fp[f.slot] = Int64(num) }
            return o
        }
        /// iPad に頼む。返事の番号を errno に（つなぐ・読む時の失敗）
        func ask(_ vm: VM, _ fn: String, _ req: String, _ body: [UInt8] = []) throws -> (Int32, [UInt8]) {
            guard let net = vm.net else { throw try errno(vm, fn, 101) }   // ENETUNREACH
            return net(req, body)
        }
        func fail(_ vm: VM, _ fn: String, _ code: Int32) throws -> Error {
            switch code {
            case 408: return try errno(vm, fn, ETIMEDOUT)
            case 502: return try errno(vm, fn, ECONNREFUSED)
            case 404: return try errno(vm, fn, EHOSTUNREACH)
            case 495: return try errno(vm, fn, ECONNRESET)
            default: return try errno(vm, fn, EIO)
            }
        }
        func hex(_ b: [UInt8]) -> String {
            let d = Array("0123456789abcdef")
            var s = ""; for x in b { s.append(d[Int(x >> 4)]); s.append(d[Int(x & 15)]) }
            return s
        }
        func enc(_ s: String) -> String {
            var o = ""
            for b in s.utf8 {
                if (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5a) || (b >= 0x61 && b <= 0x7a) || b == 0x2d || b == 0x2e || b == 0x5f {
                    o.append(Character(Unicode.Scalar(b)))
                } else { o += "%" + hex([b]).uppercased() }
            }
            return o
        }
        func addrBytes(_ vm: VM, _ a: VMObject?) throws -> [UInt8] {
            guard let a = a else { return [] }
            try vm.invokeVirtual(a, "getAddress()[B")
            return ((vm.retR as? VMArray)?.p ?? []).map { UInt8(truncatingIfNeeded: $0) }
        }
        func inetAddr(_ vm: VM, _ host: String?, _ b: [UInt8]) throws -> VMObject? {
            let c = try vm.findClass("Ljava/net/InetAddress;"); try vm.ensureInit(c)
            let arr = try vm.newArray("[B", b.count)
            for (i, x) in b.enumerated() { arr.p[i] = Int64(Int8(bitPattern: x)) }
            _ = try vm.invoke(c.findMethod("getByAddress(Ljava/lang/String;[B)Ljava/net/InetAddress;")!, args: [.ref(host.map { vm.str($0) }), .ref(arr)])
            return vm.retR
        }
        func sockAddr(_ vm: VM, _ ip: [UInt8], _ port: Int32) throws -> VMObject {
            let a = try inetAddr(vm, nil, ip.isEmpty ? [0, 0, 0, 0] : ip)
            let c = try vm.findClass("Ljava/net/InetSocketAddress;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(Ljava/net/InetAddress;I)V")!, args: [.ref(o), .ref(a), .int(Int64(port))])
            return o
        }
        /// 先読みの分を buf に入れる
        func take(_ s: SSock, _ arr: VMArray, _ off: Int, _ cnt: Int) -> Int {
            let k = min(cnt, s.buffered)
            for i in 0..<k { arr.p[off + i] = Int64(Int8(bitPattern: s.rx[s.rxPos + i])) }
            s.rxPos += k
            if s.rxPos >= s.rx.count { s.rx = []; s.rxPos = 0 }
            return k
        }
        /// iPad から読んで先読みに足す。true = 何か届いた（か相手が閉じた）、false = 時間切れ
        func fill(_ vm: VM, _ s: SSock, _ fn: String, timeoutMs: Int) throws -> Bool {
            if s.buffered > 0 || s.eof { return true }
            let (code, out) = try ask(vm, fn, "read?id=\(s.id)&max=65536&timeout=\(timeoutMs)")
            switch code {
            case 200: s.rx = out; s.rxPos = 0; if out.isEmpty { return false }; return true
            case 204: s.eof = true; return true
            case 408: return false
            default: throw try fail(vm, fn, code)
            }
        }
        func avail(_ vm: VM, _ s: SSock) -> Int {
            if s.buffered > 0 { return s.buffered }
            guard s.id >= 0, let (code, out) = try? ask(vm, "ioctl", "avail?id=\(s.id)"), code == 200 else { return 0 }
            return Int(String(decoding: out, as: UTF8.self).trimmingSpaces) ?? 0
        }

        // socket(domain, type, protocol)
        n("socket(III)\(FD)") { vm, a in
            let dom = vm.aI(a, 1), type = vm.aI(a, 2) & 0xf
            guard dom == 2 || dom == 10 else { throw try errno(vm, "socket", EAFNOSUPPORT) }
            guard type == 1 else { throw try errno(vm, "socket", 93) }   // UDP などはまだ（EPROTONOSUPPORT）
            let num = vm.vfs.nextFd; vm.vfs.nextFd += 1
            let s = SSock(family: dom)
            s.nonblock = vm.aI(a, 2) & 0x800 != 0
            RealNet.socks[num] = s
            vm.ret(try newFd(vm, num))
        }
        let connect: (VM, SSock, [UInt8], Int32) throws -> Void = { vm, s, ip, port in
            if s.id >= 0 { throw try errno(vm, "connect", 106) }   // EISCONN
            var b = ip
            // ::ffff:a.b.c.d は IPv4 で
            if b.count == 16 && b[0..<10].allSatisfy({ $0 == 0 }) && b[10] == 255 && b[11] == 255 { b = Array(b[12...]) }
            let (code, out) = try ask(vm, "connect", "open?port=\(port)&tls=0&timeout=15000&ip=\(hex(b))")
            guard code == 200, let id = Int(String(decoding: out, as: UTF8.self).trimmingSpaces) else { throw try fail(vm, "connect", code) }
            s.id = id; s.peerIP = ip; s.peerPort = port
            s.localPort = 49152 + Int32(id & 0x3fff)
        }
        n("connect(\(FD)Ljava/net/InetAddress;I)V") { vm, a in
            guard let s = sock(vm.aR(a, 1)) else { throw try errno(vm, "connect", 88) }   // ENOTSOCK
            try connect(vm, s, try addrBytes(vm, vm.aR(a, 2)), vm.aI(a, 3))
        }
        n("connect(\(FD)Ljava/net/SocketAddress;)V") { vm, a in
            guard let s = sock(vm.aR(a, 1)) else { throw try errno(vm, "connect", 88) }
            guard let sa = vm.aR(a, 2) else { throw try errno(vm, "connect", EINVAL) }
            try vm.invokeVirtual(sa, "getAddress()Ljava/net/InetAddress;"); let ia = vm.retR
            try vm.invokeVirtual(sa, "getPort()I"); let port = Int32(truncatingIfNeeded: vm.retP)
            try connect(vm, s, try addrBytes(vm, ia), port)
        }
        n("bind(\(FD)Ljava/net/InetAddress;I)V") { vm, a in
            if let s = sock(vm.aR(a, 1)) { s.localPort = vm.aI(a, 3) }
        }
        n("bind(\(FD)Ljava/net/SocketAddress;)V") { _, _ in }
        n("getsockname(\(FD))Ljava/net/SocketAddress;") { vm, a in
            guard let s = sock(vm.aR(a, 1)) else { throw try errno(vm, "getsockname", 88) }
            vm.ret(try sockAddr(vm, s.family == 10 ? [UInt8](repeating: 0, count: 16) : [0, 0, 0, 0], s.localPort))
        }
        n("getpeername(\(FD))Ljava/net/SocketAddress;") { vm, a in
            guard let s = sock(vm.aR(a, 1)), s.id >= 0 else { throw try errno(vm, "getpeername", ENOTCONN) }
            vm.ret(try sockAddr(vm, s.peerIP, s.peerPort))
        }
        // 受け取る（byte[] だけ。直接の ByteBuffer はまだ）
        n("recvfromBytes(\(FD)Ljava/lang/Object;IIILjava/net/InetSocketAddress;)I") { vm, a in
            guard let s = sock(vm.aR(a, 1)) else { throw try errno(vm, "recvfrom", EBADF) }
            guard let arr = vm.aR(a, 2) as? VMArray else { throw try errno(vm, "recvfrom", EINVAL) }
            let off = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4)), flags = vm.aI(a, 5)
            if s.id < 0 { throw try errno(vm, "recvfrom", ENOTCONN) }
            if cnt == 0 { vm.ret(Int32(0)); return }
            if s.shutRead { vm.ret(Int32(0)); return }
            if s.buffered == 0 && !s.eof {
                if s.nonblock || flags & 0x40 != 0 {
                    if avail(vm, s) == 0 { throw try errno(vm, "recvfrom", EAGAIN) }
                    _ = try fill(vm, s, "recvfrom", timeoutMs: 1)
                    if s.buffered == 0 && !s.eof { throw try errno(vm, "recvfrom", EAGAIN) }
                } else {
                    // 届くまで待つ（iPad 側は 1 回 60 秒まで。時間切れならもう一度）
                    while try !fill(vm, s, "recvfrom", timeoutMs: 0) {}
                }
            }
            if s.buffered == 0 { vm.ret(Int32(0)); return }   // 相手が閉じた
            if flags & 0x2 != 0 {   // MSG_PEEK
                let k = min(cnt, s.buffered)
                for i in 0..<k { arr.p[off + i] = Int64(Int8(bitPattern: s.rx[s.rxPos + i])) }
                vm.ret(Int32(k)); return
            }
            vm.ret(Int32(take(s, arr, off, cnt)))
        }
        let send: (VM, VMObject?, VMObject?, Int, Int) throws -> Int32 = { vm, fd, buf, off, cnt in
            guard let s = sock(fd) else { throw try errno(vm, "sendto", EBADF) }
            guard let arr = buf as? VMArray else { throw try errno(vm, "sendto", EINVAL) }
            if s.id < 0 { throw try errno(vm, "sendto", ENOTCONN) }
            if cnt == 0 { return 0 }
            let bytes = (off..<off + cnt).map { UInt8(truncatingIfNeeded: arr.p[$0]) }
            let (code, _) = try ask(vm, "sendto", "write?id=\(s.id)", bytes)
            if code != 200 { throw try errno(vm, "sendto", code == 408 ? ETIMEDOUT : 32) }   // EPIPE
            return Int32(cnt)
        }
        n("sendtoBytes(\(FD)Ljava/lang/Object;IIILjava/net/InetAddress;I)I") { vm, a in
            vm.ret(try send(vm, vm.aR(a, 1), vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))))
        }
        n("sendtoBytes(\(FD)Ljava/lang/Object;IIILjava/net/SocketAddress;)I") { vm, a in
            vm.ret(try send(vm, vm.aR(a, 1), vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))))
        }
        // read/write/close などはファイルと同じ名前なので、ソケットならこちら、違えば前のもの（ファイル）
        func wrap(_ sig: String, _ f: @escaping (VM, Int, SSock) throws -> Void) {
            let prev = old[sig]
            n(sig) { vm, a in
                let num = fdNum(vm.aR(a, 1))
                if let s = RealNet.socks[num] { try f(vm, a, s) }
                else if let p = prev { try p(vm, a) }
                else { throw try errno(vm, "fd", EBADF) }
            }
        }
        wrap("readBytes(\(FD)Ljava/lang/Object;II)I") { vm, a, s in
            // read(fd, buf, off, n) は recvfrom(fd, buf, off, n, 0, null) と同じ。ただし終わりは 0 ではなく -1 に（libcore の Linux.read の決まり）
            guard let arr = vm.aR(a, 2) as? VMArray else { throw try errno(vm, "read", EINVAL) }
            let off = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4))
            if cnt == 0 { vm.ret(Int32(0)); return }
            if s.buffered == 0 && !s.eof {
                if s.nonblock {
                    if avail(vm, s) == 0 { throw try errno(vm, "read", EAGAIN) }
                    _ = try fill(vm, s, "read", timeoutMs: 1)
                } else { while try !fill(vm, s, "read", timeoutMs: 0) {} }
            }
            vm.ret(Int32(s.buffered == 0 ? 0 : take(s, arr, off, cnt)))
        }
        wrap("writeBytes(\(FD)Ljava/lang/Object;II)I") { vm, a, _ in
            vm.ret(try send(vm, vm.aR(a, 1), vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))))
        }
        wrap("close(\(FD))V") { vm, a, s in
            let num = fdNum(vm.aR(a, 1))
            RealNet.socks[num] = nil
            if s.id >= 0 { _ = try? ask(vm, "close", "close?id=\(s.id)") }
        }
        wrap("shutdown(\(FD)I)V") { _, a, s in
            _ = a
            s.shutRead = true   // 読む方を止める（書く方は iPad 側に伝える手段が無いので何もしない）
        }
        wrap("fcntlInt(\(FD)II)I") { vm, a, s in
            let cmd = vm.aI(a, 2), arg = vm.aI(a, 3)
            if cmd == 4 { s.nonblock = arg & 0x800 != 0; vm.ret(Int32(0)) }        // F_SETFL
            else if cmd == 3 { vm.ret(Int32(2 | (s.nonblock ? 0x800 : 0))) }       // F_GETFL（O_RDWR）
            else { vm.ret(Int32(0)) }
        }
        wrap("fcntlVoid(\(FD)I)I") { vm, a, s in
            vm.ret(Int32(vm.aI(a, 2) == 3 ? 2 | (s.nonblock ? 0x800 : 0) : 0))
        }
        wrap("ioctlInt(\(FD)I)I") { vm, a, s in
            vm.ret(Int32(vm.aI(a, 2) == 0x541b ? avail(vm, s) : 0))   // FIONREAD
        }
        // 設定（ほとんど覚えるだけ）
        n("getsockoptInt(\(FD)II)I") { vm, a in
            let opt = vm.aI(a, 3)
            switch opt {
            case 4: vm.ret(Int32(0))                    // SO_ERROR
            case 3: vm.ret(Int32(1))                    // SO_TYPE = SOCK_STREAM
            case 7, 8: vm.ret(Int32(65536))             // SO_SNDBUF・SO_RCVBUF
            case 1 where vm.aI(a, 2) == 6: vm.ret(Int32(1))   // TCP_NODELAY
            default: vm.ret(Int32(0))
            }
        }
        for sig in ["setsockoptInt(\(FD)III)V", "setsockoptByte(\(FD)III)V", "setsockoptIfreq(\(FD)IILjava/lang/String;)V",
                    "setsockoptIpMreqn(\(FD)III)V", "setsockoptLinger(\(FD)IILandroid/system/StructLinger;)V",
                    "setsockoptTimeval(\(FD)IILandroid/system/StructTimeval;)V", "setsockoptGroupReq(\(FD)IILandroid/system/StructGroupReq;)V"] {
            n(sig) { _, _ in }
        }
        n("getsockoptLinger(\(FD)II)Landroid/system/StructLinger;") { vm, _ in
            let c = try vm.findClass("Landroid/system/StructLinger;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(II)V")!, args: [.ref(o), .int(0), .int(0)])
            vm.ret(o)
        }
        n("getsockoptTimeval(\(FD)II)Landroid/system/StructTimeval;") { vm, _ in
            let c = try vm.findClass("Landroid/system/StructTimeval;"); try vm.ensureInit(c)
            _ = try vm.invoke(c.findMethod("fromMillis(J)Landroid/system/StructTimeval;")!, args: [.int(0), .int(0)])
            vm.ret(vm.retR)
        }
        vm_signalBlocked()
        // poll: 読めるか（POLLIN）は iPad から読んでみて決める。書けるか（POLLOUT）はいつも書ける
        n("poll([Landroid/system/StructPollfd;I)I") { vm, a in
            guard let arr = vm.aR(a, 1) as? VMArray else { vm.ret(Int32(0)); return }
            let timeout = Int(vm.aI(a, 2))
            func fld(_ o: VMObject, _ name: String) -> VMField? { o.cls.findField(name) }
            var ready = 0
            var waitFor: [(VMObject, SSock)] = []
            for case let pfd? in arr.r {
                guard let ff = fld(pfd, "fd"), let ev = fld(pfd, "events"), let rev = fld(pfd, "revents") else { continue }
                let num = fdNum(pfd.fr[ff.slot])
                let events = Int32(truncatingIfNeeded: pfd.fp[ev.slot])
                var r: Int32 = 0
                if let s = RealNet.socks[num] {
                    if events & 4 != 0 && s.id >= 0 { r |= 4 }                                   // POLLOUT
                    if events & 1 != 0 {
                        if s.buffered > 0 || s.eof || s.shutRead { r |= 1 }
                        else if s.id >= 0 && avail(vm, s) > 0 { r |= 1 }
                        else if s.id >= 0 { waitFor.append((pfd, s)) }
                    }
                } else if vm.vfs.fds[num] != nil {
                    r = events & 5                                                               // ファイルはいつも読める・書ける
                } else { r = 32 }                                                                // POLLNVAL
                pfd.fp[rev.slot] = Int64(Int16(truncatingIfNeeded: r))
                if r != 0 { ready += 1 }
            }
            // 何も用意ができていなくて、待つ時間があれば、読む方を 1 つ待つ（スレッド 1 本なので 1 つだけ）
            if ready == 0 && timeout != 0, let (pfd, s) = waitFor.first, let rev = fld(pfd, "revents") {
                if try fill(vm, s, "poll", timeoutMs: timeout < 0 ? 0 : timeout) {
                    pfd.fp[rev.slot] = 1; ready = 1
                }
            }
            vm.ret(Int32(ready))
        }

        // socketpair: 本物の Socket.close は「目印のソケット」（読むとすぐ終わり）を dup2 で上に重ねて、読んで待っているスレッドを起こす
        n("socketpair(III\(FD)\(FD))V") { vm, a in
            for k in [4, 5] {
                guard let fd = vm.aR(a, k), let f = fd.cls.findField("descriptor") else { continue }
                let num = vm.vfs.nextFd; vm.vfs.nextFd += 1
                let s = SSock(family: 1); s.eof = true
                RealNet.socks[num] = s
                fd.fp[f.slot] = Int64(num)
            }
        }
        let prevDup2 = old["dup2(\(FD)I)\(FD)"]
        n("dup2(\(FD)I)\(FD)") { vm, a in
            let from = fdNum(vm.aR(a, 1)), to = vm.aI(a, 2)
            if let s = RealNet.socks[from] {
                if let o = RealNet.socks[to], o.id >= 0, o !== s { _ = try? ask(vm, "close", "close?id=\(o.id)") }
                let c = SSock(family: s.family)
                c.id = s.id; c.eof = s.eof; c.shutRead = s.shutRead; c.tls = s.tls
                c.peerIP = s.peerIP; c.peerPort = s.peerPort; c.localPort = s.localPort
                if s.id >= 0 { c.id = -1; c.eof = true }   // 同じ接続を 2 つで持たない（目印のときだけ使う）
                RealNet.socks[to] = c
                vm.vfs.fds[to] = nil
                vm.ret(try newFd(vm, to))
            } else if let p = prevDup2 { try p(vm, a) }
            else if let o = vm.vfs.fds[from] {
                if let old = RealNet.socks[to] { if old.id >= 0 { _ = try? ask(vm, "close", "close?id=\(old.id)") }; RealNet.socks[to] = nil }
                vm.vfs.fds[to] = o
                vm.ret(try newFd(vm, to))
            } else { throw try errno(vm, "dup2", EBADF) }
        }
        // java.net.Socket の読み書き（本物は libopenjdk の SocketInputStream.c / SocketOutputStream.c → recv/send。timeout は poll）
        natives["Ljava/net/SocketInputStream;", default: [:]]["socketRead0(\(FD)[BIII)I"] = { vm, a in
            guard let s = sock(vm.aR(a, 1)) else { throw try vm.makeThrow("Ljava/net/SocketException;", "Socket closed") }
            guard let arr = vm.aR(a, 2) as? VMArray else { throw try vm.makeThrow("Ljava/lang/NullPointerException;") }
            let off = Int(vm.aI(a, 3)), cnt = Int(vm.aI(a, 4)), timeout = Int(vm.aI(a, 5))
            if cnt == 0 { vm.ret(Int32(0)); return }
            if s.shutRead { vm.ret(Int32(-1)); return }
            if s.buffered == 0 && !s.eof {
                do {
                    if timeout > 0 {
                        if try !fill(vm, s, "recv", timeoutMs: timeout) {
                            throw try vm.makeThrow("Ljava/net/SocketTimeoutException;", "Read timed out")
                        }
                    } else { while try !fill(vm, s, "recv", timeoutMs: 0) {} }
                } catch let e as JavaThrow {
                    if e.obj.cls.name == "Landroid/system/ErrnoException;" { throw try vm.makeThrow("Ljava/net/SocketException;", "Connection reset") }
                    throw e
                }
            }
            vm.ret(Int32(s.buffered == 0 ? -1 : take(s, arr, off, cnt)))
        }
        natives["Ljava/net/SocketOutputStream;", default: [:]]["socketWrite0(\(FD)[BII)V"] = { vm, a in
            do { _ = try send(vm, vm.aR(a, 1), vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))) }
            catch let e as JavaThrow where e.obj.cls.name == "Landroid/system/ErrnoException;" {
                throw try vm.makeThrow("Ljava/net/SocketException;", "Broken pipe")
            }
        }
        // 名前を調べる（本物は bionic の getaddrinfo → DNS。DexVM は iPad（DoH））
        n("android_getaddrinfo(Ljava/lang/String;Landroid/system/StructAddrinfo;I)[Ljava/net/InetAddress;") { vm, a in
            let node = (vm.aR(a, 1) as? VMString)?.string ?? ""
            var flags: Int32 = 0
            if let h = vm.aR(a, 2), let f = h.cls.findField("ai_flags") { flags = Int32(truncatingIfNeeded: h.fp[f.slot]) }
            func gai(_ e: Int32) throws -> Error {
                let c = try vm.findClass("Landroid/system/GaiException;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                _ = try vm.invoke(c.findMethod("<init>(Ljava/lang/String;I)V")!, args: [.ref(o), .ref(vm.str("android_getaddrinfo")), .int(Int64(e))])
                return JavaThrow(obj: o)
            }
            var list: [[UInt8]] = []
            if let n4 = RealNet.parseV4(node) { list = [n4] }
            else if let n6 = RealNet.parseV6(node) { list = [n6] }
            else if flags & 4 != 0 { throw try gai(-2) }          // AI_NUMERICHOST で数字でない → EAI_NONAME
            else if node.isEmpty || node == "localhost" || node == "ip6-localhost" { list = [[127, 0, 0, 1]] }
            else {
                let (code, out) = try ask(vm, "getaddrinfo", "dns?host=\(enc(node))")
                if code == 200 {
                    var i = 0
                    while i < out.count {
                        let k = Int(out[i])
                        guard k == 4 || k == 16, i + 1 + k <= out.count else { break }
                        list.append(Array(out[i + 1..<i + 1 + k])); i += 1 + k
                    }
                }
                if list.isEmpty { throw try gai(code == 408 ? -3 : -2) }   // EAI_AGAIN / EAI_NONAME
                // IPv4 を先に（iPad の Wi-Fi の多くは IPv4 だけ）
                list = list.filter { $0.count == 4 } + list.filter { $0.count == 16 }
            }
            let out = try vm.newArray("[Ljava/net/InetAddress;", list.count)
            for (i, b) in list.enumerated() { out.r[i] = try inetAddr(vm, node.isEmpty ? nil : node, b) }
            vm.ret(out)
        }
        // GaiException の文（本物は bionic の gai_strerror。番号は DexVM の OsConstants と同じ glibc の並び）
        n("gai_strerror(I)Ljava/lang/String;") { vm, a in
            let m: [Int32: String] = [-1: "Bad value for ai_flags", -2: "No address associated with hostname", -3: "Temporary failure in name resolution",
                                      -4: "Non-recoverable failure in name resolution", -5: "No address associated with hostname",
                                      -6: "ai_family not supported", -7: "ai_socktype not supported", -8: "Service not supported for ai_socktype",
                                      -10: "Memory allocation failure", -11: "System error"]
            vm.ret(vm.str(m[vm.aI(a, 1)] ?? "Unknown error"))
        }
        // 数字の文字にする（本物は getnameinfo。NI_NUMERICHOST だけ）
        n("getnameinfo(Ljava/net/InetAddress;I)Ljava/lang/String;") { vm, a in
            let b = try addrBytes(vm, vm.aR(a, 1))
            vm.ret(RealNet.text(b))
        }
    }

    private func vm_signalBlocked() {
        natives["Llibcore/io/AsynchronousCloseMonitor;", default: [:]]["signalBlockedThreads(Ljava/io/FileDescriptor;)V"] = { _, _ in }
    }

    /// sysjar の SSLSocket から: この FileDescriptor の接続を https の暗号つきにする（iPad が暗号をする）
    func installRealTls() {
        natives["Ldexvm/sys/Sys;", default: [:]]["tlsUpgrade(Ljava/io/FileDescriptor;Ljava/lang/String;)V"] = { vm, a in
            guard let fd = vm.aR(a, 0), let f = fd.cls.findField("descriptor"),
                  let s = RealNet.socks[Int32(truncatingIfNeeded: fd.fp[f.slot])], s.id >= 0 else {
                throw try vm.makeThrow("Ljavax/net/ssl/SSLException;", "この接続は暗号にできません（つながっていない）")
            }
            if s.tls { return }
            let host = (vm.aR(a, 1) as? VMString)?.string ?? ""
            var sni = ""
            for b in host.utf8 {
                if (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5a) || (b >= 0x61 && b <= 0x7a) || b == 0x2d || b == 0x2e { sni.append(Character(Unicode.Scalar(b))) }
            }
            guard let net = vm.net else { throw try vm.makeThrow("Ljavax/net/ssl/SSLException;", "インターネットが使えません") }
            let (code, out) = net("tls?id=\(s.id)&sni=\(sni)", [])
            if code != 200 {
                let msg = String(decoding: out, as: UTF8.self)
                throw try vm.makeThrow("Ljavax/net/ssl/SSLHandshakeException;", msg.isEmpty ? "暗号の始めに失敗しました（\(code)）" : msg)
            }
            s.tls = true
            s.rx = []; s.rxPos = 0; s.eof = false
            s.chain = RealNet.parseChain(out)
        }
        // SSLEngine（Java の TLS）から: 相手が送った鎖（DER）を iPad に確かめてもらう。返事は確かめた鎖
        natives["Ldexvm/sys/Sys;", default: [:]]["tlsVerify(Ljava/lang/String;[[B)[[B"] = { vm, a in
            let host = (vm.aR(a, 0) as? VMString)?.string ?? ""
            var name = ""
            for b in host.utf8 {
                if (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5a) || (b >= 0x61 && b <= 0x7a) || b == 0x2d || b == 0x2e { name.append(Character(Unicode.Scalar(b))) }
            }
            guard let arr = vm.aR(a, 1) as? VMArray, arr.count > 0, arr.count <= 16 else {
                throw try vm.makeThrow("Ljava/io/IOException;", "証明書の鎖がありません")
            }
            var body: [UInt8] = Array("DXC1".utf8)
            for i in 0..<arr.count {
                guard let ca = arr.r[i] as? VMArray, ca.count > 0 else { continue }
                let n = ca.count
                body += [UInt8(n >> 24 & 0xff), UInt8(n >> 16 & 0xff), UInt8(n >> 8 & 0xff), UInt8(n & 0xff)]
                body += ca.p.bytes()
            }
            guard let net = vm.net else { throw try vm.makeThrow("Ljava/io/IOException;", "インターネットが使えません") }
            let (code, out) = net("verify?sni=\(name)", body)
            if code != 200 {
                let msg = String(decoding: out, as: UTF8.self)
                throw try vm.makeThrow("Ljava/io/IOException;", msg.isEmpty ? "証明書を確かめられません（\(code)）" : msg)
            }
            let chain = RealNet.parseChain(out)
            let res = try vm.newArray("[[B", chain.count)
            for (i, c) in chain.enumerated() {
                let b = try vm.newArray("[B", c.count)
                for (j, x) in c.enumerated() { b.p[j] = Int64(Int8(bitPattern: x)) }
                res.r[i] = b
            }
            vm.ret(res)
        }
        // 確かめ済みの相手の証明書（DER の配列）。無ければ長さ 0
        natives["Ldexvm/sys/Sys;", default: [:]]["tlsPeerChain(Ljava/io/FileDescriptor;)[[B"] = { vm, a in
            var chain: [[UInt8]] = []
            if let fd = vm.aR(a, 0), let f = fd.cls.findField("descriptor"),
               let s = RealNet.socks[Int32(truncatingIfNeeded: fd.fp[f.slot])] { chain = s.chain }
            let out = try vm.newArray("[[B", chain.count)
            for (i, c) in chain.enumerated() {
                let arr = try vm.newArray("[B", c.count)
                for (j, x) in c.enumerated() { arr.p[j] = Int64(Int8(bitPattern: x)) }
                out.r[i] = arr
            }
            vm.ret(out)
        }
    }
}

extension RealNet {
    /// iPad の tls の返事: "DXC1" のあとに（4 バイトの長さ + DER）が並ぶ。古いアプリの返事（文字）は空にする
    static func parseChain(_ b: [UInt8]) -> [[UInt8]] {
        guard b.count >= 4, b[0] == 0x44, b[1] == 0x58, b[2] == 0x43, b[3] == 0x31 else { return [] }
        var i = 4, out: [[UInt8]] = []
        while i + 4 <= b.count {
            let n = Int(b[i]) << 24 | Int(b[i+1]) << 16 | Int(b[i+2]) << 8 | Int(b[i+3])
            i += 4
            guard n > 0, i + n <= b.count, out.count < 16 else { break }
            out.append(Array(b[i..<i+n])); i += n
        }
        return out
    }
    static func parseV4(_ s: String) -> [UInt8]? {
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var out: [UInt8] = []
        for p in parts { guard !p.isEmpty, p.count <= 3, let v = Int(p), v <= 255 else { return nil }; out.append(UInt8(v)) }
        return out
    }
    static func parseV6(_ s0: String) -> [UInt8]? {
        var s = Substring(s0)
        if s.hasPrefix("[") && s.hasSuffix("]") { s = s.dropFirst().dropLast() }
        if let pct = s.firstIndex(of: "%") { s = s[..<pct] }
        guard s.contains(":") else { return nil }
        var head: [UInt16] = [], tail: [UInt16] = [], seenGap = false
        let halves = s.components(separatedBy2: "::")
        if halves.count > 2 { return nil }
        func parse(_ t: Substring, _ out: inout [UInt16], allowV4: Bool) -> Bool {
            if t.isEmpty { return true }
            let groups = t.split(separator: ":", omittingEmptySubsequences: false)
            for (i, g) in groups.enumerated() {
                if allowV4 && i == groups.count - 1 && g.contains(".") {
                    guard let v4 = parseV4(String(g)) else { return false }
                    out.append(UInt16(v4[0]) << 8 | UInt16(v4[1])); out.append(UInt16(v4[2]) << 8 | UInt16(v4[3]))
                    continue
                }
                guard !g.isEmpty, g.count <= 4, let v = UInt16(g, radix: 16) else { return false }
                out.append(v)
            }
            return true
        }
        if halves.count == 2 {
            seenGap = true
            guard parse(halves[0], &head, allowV4: false), parse(halves[1], &tail, allowV4: true) else { return nil }
        } else {
            guard parse(halves[0], &head, allowV4: true) else { return nil }
        }
        let total = head.count + tail.count
        if seenGap ? total > 7 : total != 8 { return nil }
        let words = head + [UInt16](repeating: 0, count: 8 - total) + tail
        return words.flatMap { [UInt8($0 >> 8), UInt8($0 & 0xff)] }
    }
    /// IP アドレスを文字に（IPv6 は 0 の続く所を :: に縮める。Android の inet_ntop と同じ形）
    static func text(_ b: [UInt8]) -> String {
        if b.count == 4 { return b.map { String($0) }.joined(separator: ".") }
        guard b.count == 16 else { return "" }
        let w = (0..<8).map { UInt16(b[$0 * 2]) << 8 | UInt16(b[$0 * 2 + 1]) }
        // ::ffff:a.b.c.d
        if w[0..<5].allSatisfy({ $0 == 0 }) && w[5] == 0xffff {
            return "::ffff:" + b[12...].map { String($0) }.joined(separator: ".")
        }
        var bestS = -1, bestL = 0, i = 0
        while i < 8 {
            if w[i] == 0 {
                var j = i; while j < 8 && w[j] == 0 { j += 1 }
                if j - i > bestL && j - i >= 2 { bestS = i; bestL = j - i }
                i = j
            } else { i += 1 }
        }
        var out = ""
        var k = 0
        while k < 8 {
            if k == bestS { out += "::"; k += bestL; continue }
            if !out.isEmpty && !out.hasSuffix(":") { out += ":" }
            out += String(w[k], radix: 16)
            k += 1
        }
        return out
    }
}

extension Substring {
    /// "a::b" → ["a", "b"]（Foundation の components を使わない）
    func components(separatedBy2 sep: String) -> [Substring] {
        var out: [Substring] = []
        var start = startIndex, i = startIndex
        let sc = Array(sep)
        while i < endIndex {
            var j = i, k = 0
            while k < sc.count && j < endIndex && self[j] == sc[k] { j = index(after: j); k += 1 }
            if k == sc.count { out.append(self[start..<i]); start = j; i = j } else { i = index(after: i) }
        }
        out.append(self[start..<endIndex])
        return out
    }
}

extension String {
    var trimmingSpaces: String {
        var s = Substring(self)
        while let c = s.first, c == " " || c == "\n" || c == "\r" || c == "\t" { s = s.dropFirst() }
        while let c = s.last, c == " " || c == "\n" || c == "\r" || c == "\t" { s = s.dropLast() }
        return String(s)
    }
}

extension VM {
    /// android.net.NetworkUtils の native（本物は framework-connectivity-jni・netd）。
    /// ネットワークは 1 つ（iPad のもの）だけなので、「どれに結びつけるか」は覚えておくだけ。
    func installNetworkUtils() {
        let C = "Landroid/net/NetworkUtils;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[C, default: [:]][sig] = f }
        n("getBoundNetworkHandleForProcess()J") { vm, _ in vm.ret(RealNet.boundHandle) }
        n("bindProcessToNetworkHandle(J)Z") { vm, a in RealNet.boundHandle = vm.aJ(a, 0); vm.ret(true) }
        n("bindProcessToNetworkForHostResolution(I)Z") { vm, _ in vm.ret(true) }
        n("bindSocketToNetworkHandle(Ljava/io/FileDescriptor;J)I") { vm, _ in vm.ret(Int32(0)) }
        n("getDnsNetwork()Landroid/net/Network;") { vm, _ in vm.ret(nil as VMObject?) }
        n("getSocketCookie(Ljava/io/FileDescriptor;)J") { vm, a in
            let fd = vm.aR(a, 0)
            let num = fd.flatMap { o in o.cls.findField("descriptor").map { o.fp[$0.slot] } } ?? 0
            vm.ret(Int64(num) + 0x1000)
        }
        n("isKernel64Bit()Z") { vm, _ in vm.ret(true) }
        n("isKernelX86()Z") { vm, _ in vm.ret(false) }
        n("attachDropAllBPFFilter(Ljava/io/FileDescriptor;)V") { _, _ in }
        n("detachBPFFilter(Ljava/io/FileDescriptor;)V") { _, _ in }
        n("setsockoptBytes(Ljava/io/FileDescriptor;II[B)V") { _, _ in }
    }
}

extension RealNet {
    /// bindProcessToNetwork で結びつけたネットワーク（0 = 決めていない）
    nonisolated(unsafe) static var boundHandle: Int64 = 0
}
