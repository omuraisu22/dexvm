// Net.swift — インターネット（java.net.Socket・HttpURLConnection・名前を調べる）
//
// Java 側（framework の dexvm.net.*）が dexvm.Host.net("open?…", 中身) を呼ぶ → vm.net（Web 版ではページ → iPad のアプリ）。
// 頼みの種類（返事の番号: 200 = できた、204 = 終わり（読むものがもう無い）、404 = 名前が無い、408 = 時間切れ、502 = つながらない）:
//   dns?host=名前                         → [長さ 4|16][アドレス] の並び
//   open?host=名前|ip=16進&port=&tls=0|1&sni=名前&timeout=ms   → 番号（文字）
//   tls?id=&sni=                          → いまの接続を https の暗号つきにする（まだ何も送っていないとき）
//   write?id=  （中身 = 送るバイト）
//   read?id=&max=&timeout=ms              → 届いたバイト（204 = 相手が閉じた）
//   avail?id=                             → すぐ読めるバイト数（文字）
//   close?id=

extension Builtins {
    static func installNet(_ vm: VM) {
        let H = "Ldexvm/Host;"
        vm.natives[H, default: [:]]["net(Ljava/lang/String;[B)[B"] = { vm, a in
            let req = try vm.nnS(vm.aR(a, 0)).string
            let body = (vm.aR(a, 1) as? VMArray).map { $0.p.map { UInt8(truncatingIfNeeded: $0) } } ?? []
            guard let net = vm.net else {
                throw try vm.makeThrow("Ljava/net/SocketException;", "インターネットが使えません（DexVM のアプリが新しくないかも）")
            }
            let (code, out) = net(req, body)
            switch code {
            case 200:
                let arr = try vm.newArray("[B", out.count)
                for (i, b) in out.enumerated() { arr.p[i] = Int64(Int8(bitPattern: b)) }
                vm.ret(arr)
            case 204: vm.ret(nil as VMObject?)
            default:
                let msg = String(decoding: out, as: UTF8.self)
                let cls: String
                switch code {
                case 404: cls = "Ljava/net/UnknownHostException;"
                case 408: cls = "Ljava/net/SocketTimeoutException;"
                case 502: cls = "Ljava/net/ConnectException;"
                case 495: cls = "Ljavax/net/ssl/SSLHandshakeException;"
                default: cls = "Ljava/io/IOException;"
                }
                throw try vm.makeThrow(cls, msg.isEmpty ? "通信のエラー（\(code)）" : msg)
            }
        }
        if VM.realFramework {
            // 本物モード: Socket・名前・https は libcore の本物の道を通し、一番下（Linux の native）を RealNet.swift で
            vm.installRealNet()
            vm.installRealTls()
            vm.installNetworkUtils()
            vm.installRealSyscalls()
        }
        // Socket の中身（SocketImpl）を自前のもの（dexvm.net.DexSocketImpl）にする
        // 見えないフィールドの確かめ（AtomicReferenceFieldUpdater など）は省く
        vm.natives["Lsun/reflect/misc/ReflectUtil;", default: [:]]["ensureMemberAccess(Ljava/lang/Class;Ljava/lang/Class;Ljava/lang/Object;I)V"] = { _, _ in }
        if !VM.realFramework {
        vm.natives["Ljava/net/Socket;", default: [:]]["setImpl()V"] = { vm, a in
            let s = try vm.nn(vm.aR(a, 0))
            let c = try vm.findClass("Ldexvm/net/DexSocketImpl;"); try vm.ensureInit(c)
            let impl = vm.newObject(c)
            try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(impl)])
            if let f = s.cls.findField("impl") { s.fr[f.slot] = impl }
            if let f = impl.cls.findField("socket") { impl.fr[f.slot] = s }
        }
        vm.natives[H, default: [:]]["socketImpl(Ljava/net/Socket;)Ljava/lang/Object;"] = { vm, a in
            let s = try vm.nn(vm.aR(a, 0))
            vm.ret(s.cls.findField("impl").flatMap { s.fr[$0.slot] })
        }
        // 名前を調べる（InetAddress.getAllByName など）→ dexvm.net.Net.lookup
        vm.natives["Ljava/net/Inet6AddressImpl;", default: [:]]["lookupAllHostAddr(Ljava/lang/String;I)[Ljava/net/InetAddress;"] = { vm, a in
            let c = try vm.findClass("Ldexvm/net/Net;"); try vm.ensureInit(c)
            try vm.invoke(c.findMethod("lookup(Ljava/lang/String;)[Ljava/net/InetAddress;")!, args: [.ref(vm.aR(a, 1))])
        }
        // 数字の IP アドレス（"1.2.3.4"・"::1"）を読む（本物は C の getaddrinfo）→ dexvm.net.Net.parseNumeric
        vm.natives["Llibcore/net/InetAddressUtils;", default: [:]]["parseNumericAddressNoThrow(Ljava/lang/String;)Ljava/net/InetAddress;"] = { vm, a in
            let c = try vm.findClass("Ldexvm/net/Net;"); try vm.ensureInit(c)
            try vm.invoke(c.findMethod("parseNumeric(Ljava/lang/String;)Ljava/net/InetAddress;")!, args: [.ref(vm.aR(a, 0))])
        }
        }
        // sysconf（CPU の数・ページの大きさなど）。DexVM はスレッド 1 本なので CPU は 1 つ
        vm.natives["Llibcore/io/Linux;", default: [:]]["sysconf(I)J"] = { vm, a in
            let name = vm.aI(a, 1)
            vm.ret(Int64(name == 30 || name == 39 ? 4096 : 1))   // _SC_PAGESIZE（30・39）以外は 1
        }
        // IP アドレスを文字にする（Inet6Address.getHostAddress など。本物は C の getnameinfo）→ dexvm.net.Net.nameInfo
        if !VM.realFramework { vm.natives["Llibcore/io/Linux;", default: [:]]["getnameinfo(Ljava/net/InetAddress;I)Ljava/lang/String;"] = { vm, a in
            let c = try vm.findClass("Ldexvm/net/Net;"); try vm.ensureInit(c)
            try vm.invoke(c.findMethod("nameInfo(Ljava/net/InetAddress;I)Ljava/lang/String;")!, args: [.ref(vm.aR(a, 1)), .int(Int64(vm.aI(a, 2)))])
        } }
        // Android の定数（AF_INET など）。本物は C で入れる。Linux（arm64）の値
        vm.natives["Landroid/system/OsConstantsHolder;", default: [:]]["initConstants()V"] = { vm, a in
            let c = try vm.findClass("Landroid/system/OsConstantsHolder;")
            for (name, f) in c.fields where f.isStatic && f.type == "I" {
                if let v = linuxConstants[name] { c.sp[f.slot] = Int64(v) }
            }
        }
        // 名前（ホスト名）と証明書の照らし合わせは、iPad がつなぐときに済ませている（中身の証明書はこちらに来ない）
        vm.natives["Lokhttp3/internal/tls/OkHostnameVerifier;", default: [:]]["verify(Ljava/lang/String;Ljavax/net/ssl/SSLSession;)Z"] = { vm, _ in vm.ret(true) }
        // Android の中の okhttp（HttpsURLConnection が使う）も同じ
        vm.natives["Lcom/android/okhttp/internal/tls/OkHostnameVerifier;", default: [:]]["verify(Ljava/lang/String;Ljavax/net/ssl/SSLSession;)Z"] = { vm, _ in vm.ret(true) }
        // https の暗号（SSLSocketFactory.getDefault）→ dexvm.net.TlsFactory（本物モードは本物の SSLContext.getDefault の道）
        if !VM.realFramework { vm.natives["Ljavax/net/ssl/SSLSocketFactory;", default: [:]]["getDefault()Ljavax/net/SocketFactory;"] = { vm, _ in
            let c = try vm.findClass("Ldexvm/net/TlsFactory;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
            vm.ret(o)
        } }
    }
}

/// Linux の定数（よく使うもの）
let linuxConstants: [String: Int32] = [
    "AF_UNSPEC": 0, "AF_UNIX": 1, "AF_INET": 2, "AF_INET6": 10, "AF_NETLINK": 16, "AF_PACKET": 17,
    "SOCK_STREAM": 1, "SOCK_DGRAM": 2, "SOCK_RAW": 3, "SOCK_SEQPACKET": 5, "SOCK_CLOEXEC": 0x80000, "SOCK_NONBLOCK": 0x800,
    "IPPROTO_IP": 0, "IPPROTO_ICMP": 1, "IPPROTO_TCP": 6, "IPPROTO_UDP": 17, "IPPROTO_IPV6": 41, "IPPROTO_ICMPV6": 58, "IPPROTO_RAW": 255,
    "SOL_SOCKET": 1, "SO_REUSEADDR": 2, "SO_TYPE": 3, "SO_ERROR": 4, "SO_DONTROUTE": 5, "SO_BROADCAST": 6, "SO_SNDBUF": 7, "SO_RCVBUF": 8,
    "SO_KEEPALIVE": 9, "SO_OOBINLINE": 10, "SO_LINGER": 13, "SO_RCVLOWAT": 18, "SO_SNDLOWAT": 19, "SO_RCVTIMEO": 20, "SO_SNDTIMEO": 21,
    "TCP_NODELAY": 1, "IP_TOS": 1, "IP_TTL": 2, "IP_MULTICAST_IF": 32, "IP_MULTICAST_TTL": 33, "IP_MULTICAST_LOOP": 34,
    "IPV6_UNICAST_HOPS": 16, "IPV6_MULTICAST_IF": 17, "IPV6_MULTICAST_HOPS": 18, "IPV6_MULTICAST_LOOP": 19, "IPV6_V6ONLY": 26, "IPV6_TCLASS": 67,
    "MSG_OOB": 1, "MSG_PEEK": 2, "MSG_DONTROUTE": 4, "MSG_DONTWAIT": 0x40, "MSG_WAITALL": 0x100, "MSG_NOSIGNAL": 0x4000,
    "SHUT_RD": 0, "SHUT_WR": 1, "SHUT_RDWR": 2,
    "AI_PASSIVE": 1, "AI_CANONNAME": 2, "AI_NUMERICHOST": 4, "AI_NUMERICSERV": 0x400, "AI_V4MAPPED": 8, "AI_ALL": 0x10, "AI_ADDRCONFIG": 0x20,
    "NI_NUMERICHOST": 1, "NI_NUMERICSERV": 2, "NI_NOFQDN": 4, "NI_NAMEREQD": 8, "NI_DGRAM": 16,
    "EAI_AGAIN": -3, "EAI_BADFLAGS": -1, "EAI_FAIL": -4, "EAI_FAMILY": -6, "EAI_MEMORY": -10, "EAI_NODATA": -5, "EAI_NONAME": -2,
    "EAI_SERVICE": -8, "EAI_SOCKTYPE": -7, "EAI_SYSTEM": -11,
    "EPERM": 1, "ENOENT": 2, "EINTR": 4, "EIO": 5, "EBADF": 9, "EAGAIN": 11, "EWOULDBLOCK": 11, "ENOMEM": 12, "EACCES": 13, "EEXIST": 17,
    "ENOTDIR": 20, "EISDIR": 21, "EINVAL": 22, "EMFILE": 24, "ENOSPC": 28, "ESPIPE": 29, "EROFS": 30, "EPIPE": 32, "ERANGE": 34,
    "ENOSYS": 38, "ENOTEMPTY": 39, "ENOTSOCK": 88, "EMSGSIZE": 90, "EPROTONOSUPPORT": 93, "EOPNOTSUPP": 95, "EAFNOSUPPORT": 97,
    "EADDRINUSE": 98, "EADDRNOTAVAIL": 99, "ENETDOWN": 100, "ENETUNREACH": 101, "ECONNABORTED": 103, "ECONNRESET": 104, "ENOBUFS": 105,
    "EISCONN": 106, "ENOTCONN": 107, "ETIMEDOUT": 110, "ECONNREFUSED": 111, "EHOSTUNREACH": 113, "EALREADY": 114, "EINPROGRESS": 115,
    "POLLIN": 1, "POLLPRI": 2, "POLLOUT": 4, "POLLERR": 8, "POLLHUP": 16, "POLLNVAL": 32, "POLLRDNORM": 0x40, "POLLWRNORM": 0x100,
    "O_RDONLY": 0, "O_WRONLY": 1, "O_RDWR": 2, "O_ACCMODE": 3, "O_CREAT": 0x40, "O_EXCL": 0x80, "O_NOCTTY": 0x100, "O_TRUNC": 0x200,
    "O_APPEND": 0x400, "O_NONBLOCK": 0x800, "O_SYNC": 0x101000, "O_CLOEXEC": 0x80000, "O_DIRECTORY": 0x4000, "O_NOFOLLOW": 0x8000,
    "F_OK": 0, "X_OK": 1, "W_OK": 2, "R_OK": 4, "SEEK_SET": 0, "SEEK_CUR": 1, "SEEK_END": 2,
    "F_GETFD": 1, "F_SETFD": 2, "F_GETFL": 3, "F_SETFL": 4, "FD_CLOEXEC": 1, "FIONREAD": 0x541b,
    "S_IFMT": 0o170000, "S_IFREG": 0o100000, "S_IFDIR": 0o40000, "S_IFLNK": 0o120000, "S_IFCHR": 0o20000, "S_IFBLK": 0o60000,
    "S_IFIFO": 0o10000, "S_IFSOCK": 0o140000, "S_IRWXU": 0o700, "S_IRUSR": 0o400, "S_IWUSR": 0o200, "S_IXUSR": 0o100,
    "S_IRWXG": 0o70, "S_IRGRP": 0o40, "S_IWGRP": 0o20, "S_IXGRP": 0o10, "S_IRWXO": 0o7, "S_IROTH": 0o4, "S_IWOTH": 0o2, "S_IXOTH": 0o1,
    "STDIN_FILENO": 0, "STDOUT_FILENO": 1, "STDERR_FILENO": 2,
    "SIGINT": 2, "SIGKILL": 9, "SIGPIPE": 13, "SIGTERM": 15, "SIGQUIT": 3, "SIGUSR1": 10, "SIGUSR2": 12,
    "_SC_PAGESIZE": 39, "_SC_PAGE_SIZE": 39, "_SC_NPROCESSORS_CONF": 83, "_SC_NPROCESSORS_ONLN": 84, "_SC_CLK_TCK": 2, "_SC_OPEN_MAX": 4,
    "ICMP_ECHO": 8, "ICMP_ECHOREPLY": 0, "ICMP6_ECHO_REQUEST": 128, "ICMP6_ECHO_REPLY": 129,
    "INADDR_ANY": 0, "IFF_UP": 1, "IFF_LOOPBACK": 8, "RT_SCOPE_UNIVERSE": 0,
    "PROT_NONE": 0, "PROT_READ": 1, "PROT_WRITE": 2, "PROT_EXEC": 4, "MAP_SHARED": 1, "MAP_PRIVATE": 2, "MAP_FIXED": 0x10, "MAP_ANONYMOUS": 0x20,
]
