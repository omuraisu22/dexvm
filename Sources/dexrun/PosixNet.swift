// PosixNet.swift — dexrun（Linux で試す CLI）用のインターネット。暗号（https）は無し
import Glibc

nonisolated(unsafe) var sockets: [Int: Int32] = [:]
nonisolated(unsafe) var nextSock = 1

func queryParams(_ s: Substring) -> [String: String] {
    var d: [String: String] = [:]
    for kv in s.split(separator: "&") {
        let p = kv.split(separator: "=", maxSplits: 1)
        let k = String(p[0]), v = p.count > 1 ? String(p[1]) : ""
        d[k] = v.removingPercent
    }
    return d
}

extension String {
    var removingPercent: String {
        var out: [UInt8] = [], u = Array(utf8), i = 0
        while i < u.count {
            if u[i] == 0x25, i + 2 < u.count, let h = UInt8(String(decoding: u[(i + 1)...(i + 2)], as: UTF8.self), radix: 16) { out.append(h); i += 3 }
            else if u[i] == 0x2b { out.append(0x20); i += 1 } else { out.append(u[i]); i += 1 }
        }
        return String(decoding: out, as: UTF8.self)
    }
}

func posixNet(_ req: String, _ body: [UInt8]) -> (Int32, [UInt8]) {
    let parts = req.split(separator: "?", maxSplits: 1)
    let op = String(parts[0]), q = parts.count > 1 ? queryParams(parts[1]) : [:]
    func err(_ c: Int32, _ m: String) -> (Int32, [UInt8]) { (c, Array(m.utf8)) }
    switch op {
    case "export":
        // 試験用: EXPORTDIR があればそこへ書く（iPad ではアプリが選んだフォルダの「DexVM ダウンロード」へ書く）
        guard let d = getenv("EXPORTDIR") else { return err(501, "EXPORTDIR がありません") }
        let name = q["name"] ?? ""
        guard !name.isEmpty, !name.split(separator: "/").contains("..") else { return err(400, "名前がおかしい") }
        let path = String(cString: d) + "/" + name
        var dir = path; while let i = dir.lastIndex(of: "/") { dir = String(dir[..<i]); break }
        _ = dir.split(separator: "/").reduce("") { acc, part in let p = acc + "/" + part; mkdir(p, 0o755); return p }
        guard let f = fopen(path, "wb") else { return err(500, "書けません") }
        _ = body.withUnsafeBufferPointer { fwrite($0.baseAddress, 1, $0.count, f) }
        fclose(f)
        return (200, [])
    case "fs":
        return posixFS(q, body)
    case "dns":
        var hints = addrinfo(); hints.ai_family = AF_INET; hints.ai_socktype = Int32(SOCK_STREAM.rawValue)
        var res: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(q["host"] ?? "", nil, &hints, &res) == 0, let first = res else { return err(404, "見つかりません") }
        var out: [UInt8] = []
        var p: UnsafeMutablePointer<addrinfo>? = first
        while let a = p {
            a.pointee.ai_addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { sa in
                let v = sa.pointee.sin_addr.s_addr
                out += [4, UInt8(v & 255), UInt8(v >> 8 & 255), UInt8(v >> 16 & 255), UInt8(v >> 24)]
            }
            p = a.pointee.ai_next
        }
        freeaddrinfo(first)
        return (200, out)
    case "open":
        if q["tls"] == "1" { return err(501, "dexrun では https は使えません") }
        var ip: [UInt8] = []
        if let h = q["ip"] {
            var i = h.startIndex
            while i < h.endIndex { let j = h.index(i, offsetBy: 2); ip.append(UInt8(h[i..<j], radix: 16)!); i = j }
        } else {
            let (c, r) = posixNet("dns?host=" + (q["host"] ?? ""), [])
            guard c == 200, r.count >= 5 else { return err(404, "見つかりません") }
            ip = Array(r[1...4])
        }
        guard ip.count == 4 else { return err(502, "IPv6 は使えません") }
        let fd = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        var sa = sockaddr_in()
        sa.sin_family = sa_family_t(AF_INET)
        sa.sin_port = in_port_t(UInt16(q["port"] ?? "80")!).bigEndian
        sa.sin_addr.s_addr = UInt32(ip[0]) | UInt32(ip[1]) << 8 | UInt32(ip[2]) << 16 | UInt32(ip[3]) << 24
        let r = withUnsafePointer(to: &sa) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        if r != 0 { close(fd); return err(502, "つながりません") }
        let id = nextSock; nextSock += 1; sockets[id] = fd
        return (200, Array(String(id).utf8))
    case "write":
        guard let fd = sockets[Int(q["id"] ?? "") ?? -1] else { return err(400, "番号が違います") }
        var off = 0
        while off < body.count {
            let n = body[off...].withUnsafeBytes { send(fd, $0.baseAddress, $0.count, 0) }
            if n <= 0 { return err(500, "送れません") }
            off += n
        }
        return (200, [])
    case "read":
        guard let fd = sockets[Int(q["id"] ?? "") ?? -1] else { return err(400, "番号が違います") }
        let max = Int(q["max"] ?? "") ?? 65536, to = Int32(q["timeout"] ?? "0") ?? 0
        var pfd = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        if poll(&pfd, 1, to > 0 ? to : 60000) == 0 { return err(408, "Read timed out") }
        var buf = [UInt8](repeating: 0, count: max)
        let n = recv(fd, &buf, max, 0)
        if n <= 0 { return (204, []) }
        return (200, Array(buf[0..<n]))
    case "avail":
        guard let fd = sockets[Int(q["id"] ?? "") ?? -1] else { return (200, Array("0".utf8)) }
        var n: Int32 = 0
        _ = ioctl(fd, UInt(FIONREAD), &n)
        return (200, Array(String(n).utf8))
    case "close":
        if let id = Int(q["id"] ?? ""), let fd = sockets[id] { close(fd); sockets[id] = nil }
        return (200, [])
    default:
        return err(400, "知らない頼み: \(op)")
    }
}

/// NETSRV=http://127.0.0.1:ポート のとき: ページと同じく、頼み（net/…）を netserver.py に HTTP で送る（https も試せる）
func netServer(_ base: String) -> (String, [UInt8]) -> (Int32, [UInt8]) {
    var hostPort = Substring(base)
    if hostPort.hasPrefix("http://") { hostPort = hostPort.dropFirst(7) }
    if hostPort.hasSuffix("/") { hostPort = hostPort.dropLast() }
    let hp = hostPort.split(separator: ":")
    let host = String(hp[0]), port = UInt16(hp.count > 1 ? String(hp[1]) : "80") ?? 80
    return { req, body in
        let fd = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        defer { close(fd) }
        var sa = sockaddr_in()
        sa.sin_family = sa_family_t(AF_INET)
        sa.sin_port = in_port_t(port).bigEndian
        inet_pton(AF_INET, host == "localhost" ? "127.0.0.1" : host, &sa.sin_addr)
        let r = withUnsafePointer(to: &sa) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        if r != 0 { return (502, Array("netserver につながりません".utf8)) }
        var out = Array("POST /net/\(req) HTTP/1.0\r\nHost: \(host)\r\nContent-Length: \(body.count)\r\n\r\n".utf8) + body
        var off = 0
        while off < out.count {
            let n = out[off...].withUnsafeBufferPointer { send(fd, $0.baseAddress, $0.count, 0) }
            if n <= 0 { return (502, []) }
            off += n
        }
        out = []
        var buf = [UInt8](repeating: 0, count: 65536)
        while true {
            let n = recv(fd, &buf, buf.count, 0)
            if n <= 0 { break }
            out += buf[0..<n]
        }
        // "HTTP/1.0 200 OK\r\n...\r\n\r\n" + 中身
        var i = 0
        while i + 3 < out.count && !(out[i] == 13 && out[i + 1] == 10 && out[i + 2] == 13 && out[i + 3] == 10) { i += 1 }
        let head = String(decoding: out[0..<min(i, out.count)], as: UTF8.self)
        let first = head.split(separator: "\r\n").first ?? ""
        let w = first.split(separator: " ")
        let code = w.count > 1 ? Int32(w[1]) ?? 502 : 502
        return (code, i + 4 <= out.count ? Array(out[(i + 4)...]) : [])
    }
}

/// 試験用の「iPad の側のファイル」（DexVMView.swift の fs と同じ決まり）。FSDIR/app・FSDIR/shared に置く
func posixFS(_ q: [String: String], _ body: [UInt8]) -> (Int32, [UInt8]) {
    guard let d = getenv("FSDIR") else { return (501, []) }
    func full(_ root: String?, _ p: String?) -> String? {
        guard let root, root == "app" || root == "shared" else { return nil }
        let parts = (p ?? "").split(separator: "/", omittingEmptySubsequences: false)
        if parts.contains(where: { $0 == ".." || $0 == "." }) { return nil }
        if (p ?? "").isEmpty { return String(cString: d) + "/" + root }
        if parts.contains(where: { $0.isEmpty }) { return nil }
        return String(cString: d) + "/" + root + "/" + (p ?? "")
    }
    func mkdirs(_ path: String) { _ = path.split(separator: "/").reduce("") { acc, part in let p = acc + "/" + part; mkdir(p, 0o755); return p } }
    func parent(_ p: String) -> String { String(p[..<(p.lastIndex(of: "/") ?? p.startIndex)]) }
    func unhex(_ s: String?) -> String? {
        guard let s else { return nil }
        var b: [UInt8] = []; var i = s.startIndex
        while i < s.endIndex { let j = s.index(i, offsetBy: 2, limitedBy: s.endIndex) ?? s.endIndex; guard let v = UInt8(s[i..<j], radix: 16) else { return nil }; b.append(v); i = j }
        return String(decoding: b, as: UTF8.self)
    }
    guard let path = full(q["root"], unhex(q["p"])) else { return (400, []) }
    let rootDir = String(cString: d) + "/" + q["root"]!
    var st = stat()
    switch q["op"] ?? "" {
    case "ls":
        var lines: [String] = []
        func walk(_ dir: String) {
            guard let dp = opendir(dir) else { return }
            var names: [String] = []
            while let e = readdir(dp) {
                let n = withUnsafePointer(to: e.pointee.d_name) { String(cString: UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self)) }
                if n != "." && n != ".." && !n.hasPrefix(".") { names.append(n) }
            }
            closedir(dp)
            for n in names.sorted() {
                let f = dir + "/" + n
                guard stat(f, &st) == 0 else { continue }
                let rel = String(f.dropFirst(rootDir.count + 1))
                if st.st_mode & S_IFMT == S_IFDIR { lines.append("d\t" + rel); walk(f) }
                else { lines.append("f\t\(rel)\t\(st.st_size)\t\(Int64(st.st_mtim.tv_sec) * 1000)") }
            }
        }
        walk(path)
        return (200, Array(lines.joined(separator: "\n").utf8))
    case "read":
        guard let f = fopen(path, "rb") else { return (404, []) }
        defer { fclose(f) }
        let off = Int(q["off"] ?? "0") ?? 0, len = Int(q["len"] ?? "0") ?? 0
        fseeko(f, off_t(off), SEEK_SET)
        var b = [UInt8](repeating: 0, count: len)
        let n = b.withUnsafeMutableBufferPointer { fread($0.baseAddress, 1, len, f) }
        return (200, Array(b[0..<n]))
    case "write", "put":
        mkdirs(parent(path))
        if q["op"] == "put" {
            let tmp = path + ".dexvm-tmp"
            guard let f = fopen(tmp, "wb") else { return (500, []) }
            _ = body.withUnsafeBufferPointer { fwrite($0.baseAddress, 1, $0.count, f) }
            fclose(f)
            return rename(tmp, path) == 0 ? (200, []) : (500, [])
        }
        let fd = open(path, O_RDWR | O_CREAT, 0o644)
        guard fd >= 0 else { return (500, []) }
        defer { close(fd) }
        let off = Int(q["off"] ?? "0") ?? 0
        if !body.isEmpty { _ = body.withUnsafeBufferPointer { pwrite(fd, $0.baseAddress, $0.count, off_t(off)) } }
        if let s = q["size"], let n = Int(s) { _ = ftruncate(fd, off_t(n)) }
        return (200, [])
    case "rm":
        if stat(path, &st) != 0 { return (404, []) }
        if st.st_mode & S_IFMT == S_IFDIR { return rmdir(path) == 0 ? (200, []) : (409, []) }
        return unlink(path) == 0 ? (200, []) : (500, [])
    case "mkdir":
        mkdirs(path); return (200, [])
    case "mv":
        guard let to = full(q["root2"], unhex(q["p2"])) else { return (400, []) }
        mkdirs(parent(to))
        return rename(path, to) == 0 ? (200, []) : (500, [])
    default:
        return (400, [])
    }
}
