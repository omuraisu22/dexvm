import Foundation
import Network
import Darwin
import Security

// MARK: - DexVM のインターネット（step5）
//
// Android アプリ（Java）の通信は、ページから「dexvm://app/net/<頼み>?…」で届く（同期 XHR）。ここで本物の通信をする。
//   dns   … 名前を調べる。iPad のふつうの DNS は使わず、暗号化した DNS（DoH: 1.1.1.1・8.8.8.8・9.9.9.9）で聞く（VNet と同じ）
//   open  … つなぐ（返事は番号）。名前でなく IP でつなぐ。
//           暗号なし（http など）は BSD のソケット（iPad のプロキシを絶対に通らない）、
//           暗号あり（https）は Network.framework の TLS（証明書の確かめも iPad がする）
//   tls   … つないだあとで暗号ありに切り替える（SSLSocket 用。いったん閉じて、同じ相手に TLS でつなぎ直す）
//   write・read・avail・close
// 返事の番号: 200 = よい・204 = 相手が閉じた・400 = 頼みが正しくない・404 = 名前が無い・408 = 時間切れ・502 = つながらない・495 = 暗号の失敗・503 = つなぐ数が多すぎる
//
// 上限（step56）: 溜めすぎて iPad のメモリを食わないように
//   接続 1 本の受け取って読まれていない分は Conn.maxBuffer（4MB）まで、全部の接続の合計は Conn.maxTotal（16MB）まで。
//     超えたら受け取るのを止める（背圧: 相手は TCP の窓が閉じて送るのを待つ）。読まれて減ったら、また受け取る。捨てないので、データは欠けない。
//     合計で止めた接続も、Java がその接続を読みに来たら受け取りを始める（読みに来た人が永久に待たないように）
//   同時の接続は maxConns（64 本）まで。超えた open は 503 で断る（Java には IOException。待たせると、ページが止まったままになるので断る）
//   読む大きさ（read の max）は 1〜1MB。0 以下は 400 で断る（0 を「読めた 0 バイト」にすると、相手が閉じた（204）と区別しにくい）
//   10 分使われない接続は閉じる（Java が close を忘れた接続が残り続けないように。OkHttp などは 5 分で自分から閉じる）
//
// 実行をまたいで残さない（step57。監査 5）
//   アプリを動かし直す時・フォルダを選び直す時に reset(): 接続を全部閉じ、名前の控え（DNS のキャッシュ）を消し、世代（gen）を進める。
//   接続の番号は 1〜2^31-1 の乱数（連番だと、前のアプリの番号を次のアプリが当てて読めてしまう）。
//   前の世代で始まった「つなぐ」「名前を調べる」が後から終わっても、新しい世代には入れない（閉じて断る・控えに書かない）。
//   名前の控えは 256 件まで（超えたら古いものから捨てる）

final class DexVMNet: @unchecked Sendable {
    static let shared = DexVMNet()
    typealias Reply = @Sendable (Int, Data) -> Void

    private let lock = NSLock()
    private var conns: [Int: Conn] = [:]
    /// 世代（reset のたびに 1 進む。lock の中で触る）
    private var gen = 0
    static let maxDNSCache = 256
    let queue = DispatchQueue(label: "dexvm.net")

    static let maxConns = 64
    static let maxRead = 1 << 20
    static let idleClose: TimeInterval = 600
    private var refused = 0, idleClosed = 0
    private var sweeper: DispatchSourceTimer?

    /// 使われない接続を閉じる見回り（30 秒ごと。最初の接続の時に始める）
    private func startSweeper() {
        lock.lock(); defer { lock.unlock() }
        if sweeper != nil { return }
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 30, repeating: 30)
        t.setEventHandler { [weak self] in self?.sweep() }
        t.resume()
        sweeper = t
    }
    private func sweep() {
        let now = Date()
        lock.lock()
        let old = conns.filter { ($0.value.idleSeconds(now: now) ?? 0) > DexVMNet.idleClose }
        for k in old.keys { conns.removeValue(forKey: k) }
        idleClosed += old.count
        lock.unlock()
        for c in old.values { c.close() }
    }

    /// ログ用: 接続の数と、受け取って読まれていない分
    func statsText() -> String {
        lock.lock()
        let all = Array(conns.values), r = refused, ic = idleClosed
        lock.unlock()
        // 接続の中身は queue の上でだけ触る
        let (total, most, paused) = queue.sync { () -> (Int, Int, Int) in
            var total = 0, most = 0, paused = 0
            for c in all { let (n, p) = c.bufferState; total += n; most = max(most, n); if p { paused += 1 } }
            return (total, most, paused)
        }
        return "通信: 接続 \(all.count) 本（上限 \(DexVMNet.maxConns)）・受け取って読まれていない分 \(total / 1024) KB（いちばん多い接続 \(most / 1024) KB・1 本の上限 \(Conn.maxBuffer >> 20) MB・合計の上限 \(Conn.maxTotal >> 20) MB）" +
            "・受け取りを止めている接続 \(paused)・数の上限で断った \(r)・使われずに閉じた \(ic)"
    }

    static func text(_ s: String) -> Data { Data(s.utf8) }

    /// 動かし直す・フォルダを選び直す時: 接続を全部閉じ、名前の控えを消し、世代を進める
    func reset() {
        lock.lock()
        let old = Array(conns.values)
        conns.removeAll()
        dnsCache.removeAll()
        gen += 1
        lock.unlock()
        for c in old { c.close() }
    }

    /// "DXC1" + (4 バイトの長さ + DER) の並びを読む
    static func readChain(_ b: Data) -> [Data] {
        let a = [UInt8](b)
        guard a.count >= 4, a[0] == 0x44, a[1] == 0x58, a[2] == 0x43, a[3] == 0x31 else { return [] }
        var i = 4, out: [Data] = []
        while i + 4 <= a.count, out.count < 16 {
            let n = Int(a[i]) << 24 | Int(a[i+1]) << 16 | Int(a[i+2]) << 8 | Int(a[i+3])
            i += 4
            guard n > 0, i + n <= a.count else { break }
            out.append(Data(a[i..<i+n])); i += n
        }
        return out
    }
    static func writeChain(_ certs: [Data]) -> Data {
        var out = Data("DXC1".utf8)
        for c in certs.prefix(16) {
            let n = UInt32(c.count)
            out.append(contentsOf: [UInt8(n >> 24), UInt8(n >> 16 & 0xff), UInt8(n >> 8 & 0xff), UInt8(n & 0xff)])
            out.append(c)
        }
        return out
    }
    /// 証明書の鎖を Apple の信頼の設定で確かめる（名前があれば名前も照合。取り消しの確かめで外へは行かない）
    static func verifyChain(_ body: Data, name: String) -> (Int, Data) {
        let ders = readChain(body)
        let certs = ders.compactMap { SecCertificateCreateWithData(nil, $0 as CFData) }
        guard !certs.isEmpty, certs.count == ders.count else { return (400, text("証明書が読めません")) }
        let policy = SecPolicyCreateSSL(true, name.isEmpty ? nil : name as CFString)
        var trust: SecTrust?
        guard SecTrustCreateWithCertificates(certs as CFArray, policy, &trust) == errSecSuccess, let trust else { return (495, text("証明書を確かめる準備ができません")) }
        SecTrustSetNetworkFetchAllowed(trust, false)
        var err: CFError?
        if !SecTrustEvaluateWithError(trust, &err) {
            let why = err.map { CFErrorCopyDescription($0) as String } ?? "?"
            return (495, text("証明書を信頼できません（\(name.isEmpty ? "名前なし" : name)）: \(why)"))
        }
        let full = (SecTrustCopyCertificateChain(trust) as? [SecCertificate]) ?? certs
        return (200, writeChain(full.map { SecCertificateCopyData($0) as Data }))
    }

    func handle(op: String, query q: [String: String], body: Data, reply: @escaping Reply) {
        switch op {
        case "dns":
            let host = q["host"] ?? ""
            resolve(host) { ips in
                guard let ips, !ips.isEmpty else { reply(404, DexVMNet.text("名前が見つかりません: \(host)")); return }
                var out = Data()
                for ip in ips { out.append(UInt8(ip.count)); out.append(contentsOf: ip) }
                reply(200, out)
            }
        case "stats":
            reply(200, DexVMNet.text(statsText()))
        case "open":
            lock.lock(); let full = conns.count >= DexVMNet.maxConns; if full { refused += 1 }; lock.unlock()
            if full { reply(503, DexVMNet.text("つなぐ数が多すぎます（同時に \(DexVMNet.maxConns) 本まで）")); return }
            startSweeper()
            let port = UInt16(q["port"] ?? "") ?? 80
            let tls = q["tls"] == "1"
            let ms = Double(q["timeout"] ?? "") ?? 0
            let timeout = ms > 0 ? max(1, min(ms / 1000, 60)) : 15
            let sni = q["sni"] ?? q["host"]
            let go: @Sendable ([[UInt8]]) -> Void = { [self] ips in
                connect(ips, 0, port: port, tls: tls, sni: sni, timeout: timeout, reply: reply)
            }
            if let h = q["ip"], let ip = DexVMNet.unhex(h) { go([ip]) }
            else if let h = q["host"], let ip = DexVMNet.numeric(h) { go([ip]) }
            else {
                let host = q["host"] ?? ""
                resolve(host) { ips in
                    guard let ips, !ips.isEmpty else { reply(404, DexVMNet.text("名前が見つかりません: \(host)")); return }
                    go(ips)
                }
            }
        case "tls":
            guard let c = conn(q["id"]) else { reply(400, DexVMNet.text("番号が違います")); return }
            c.upgrade(sni: q["sni"], reply: reply)
        case "verify":
            // SSLEngine（Java が自分で TLS をする）から: 相手の証明書の鎖を確かめる。つなぐ時の確かめ（openTLS）と同じ決まり
            let name = q["sni"] ?? ""
            DispatchQueue.global().async { let (code, out) = DexVMNet.verifyChain(body, name: name); reply(code, out) }
        case "write":
            guard let c = conn(q["id"]) else { reply(400, DexVMNet.text("番号が違います")); return }
            c.write(body, reply: reply)
        case "read":
            guard let c = conn(q["id"]) else { reply(400, DexVMNet.text("番号が違います")); return }
            // 読む大きさは 1 以上（無い時は 64KB）。0 以下・数でないものは断る（Data.prefix に負の数を渡すと止まる。0 は閉じた時の返事と紛らわしい）
            let want = q["max"].map { Int($0) } ?? 65536
            guard let want, want > 0 else { reply(400, DexVMNet.text("読む大きさ（max）が正しくありません。1 以上の数にしてください")); return }
            let ms = Double(q["timeout"] ?? "") ?? 0
            // 0 は「いつまでも」だが、ページが止まったままになるので 60 秒で区切る
            c.read(max: min(want, DexVMNet.maxRead), timeout: ms > 0 && ms.isFinite ? min(ms / 1000, 60) : 60, reply: reply)
        case "avail":
            reply(200, DexVMNet.text(String(conn(q["id"])?.available ?? 0)))
        case "close":
            if let id = Int(q["id"] ?? "") {
                lock.lock(); let c = conns.removeValue(forKey: id); lock.unlock()
                c?.close()
            }
            reply(200, Data())
        default:
            reply(400, DexVMNet.text("知らない頼み: \(op)"))
        }
    }

    private func conn(_ id: String?) -> Conn? {
        guard let id, let n = Int(id) else { return nil }
        lock.lock(); defer { lock.unlock() }
        return conns[n]
    }

    /// IP の候補を順に試す
    private func connect(_ all: [[UInt8]], _ i: Int, port: UInt16, tls: Bool, sni: String?, timeout: Double, reply: @escaping Reply) {
        // 公開のインターネットだけ（家の中の機器・iPad 自身・特別なアドレスにはつながない。DexVMGuard.swift の IPClass）
        let ips = all.filter { IPClass.classify($0).isPublicGlobal }
        guard i < ips.count else {
            let where_ = all.first.map { DexVMNet.ipString($0) } ?? "?"
            reply(502, DexVMNet.text("家の中・特別なアドレスにはつなぎません（\(where_)）"))
            return
        }
        let c = Conn(ip: ips[i], port: port, queue: queue)
        lock.lock(); let myGen = gen; lock.unlock()
        c.open(tls: tls, sni: sni, timeout: timeout) { [self] code, msg in
            if code == 200 {
                lock.lock()
                // つないでいる間に、動かし直した（前の実行の頼み）: 新しい世代には入れない
                if gen != myGen {
                    lock.unlock(); c.close()
                    reply(503, DexVMNet.text("動かし直したので、この接続は使いません"))
                    return
                }
                // つないでいる間に、ほかの接続で上限に届いたかもしれない
                if conns.count >= DexVMNet.maxConns {
                    refused += 1; lock.unlock(); c.close()
                    reply(503, DexVMNet.text("つなぐ数が多すぎます（同時に \(DexVMNet.maxConns) 本まで）"))
                    return
                }
                let id = DexVMIDs.random { conns[$0] != nil }
                conns[id] = c; lock.unlock()
                reply(200, DexVMNet.text(String(id)))
            } else if code == 502, i + 1 < ips.count {
                connect(all, i + 1, port: port, tls: tls, sni: sni, timeout: timeout, reply: reply)
            } else {
                reply(code, DexVMNet.text(msg))
            }
        }
    }

    // MARK: 名前を調べる（暗号化した DNS = DoH。iPad のふつうの DNS は使わない。VNet と同じ）

    static let dohServers = ["https://1.1.1.1/dns-query", "https://8.8.8.8/dns-query", "https://9.9.9.9/dns-query"]
    private var dnsCache: [String: (ips: [[UInt8]], until: Date)] = [:]
    private let doh: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.connectionProxyDictionary = [:]          // iPad のプロキシを通さない
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.timeoutIntervalForRequest = 8
        return URLSession(configuration: cfg)
    }()

    /// IPv4 を先に、そのあと IPv6。DoH に届かなくても、ふつうの DNS には戻らない（「見つかりません」になる）
    func resolve(_ host: String, done: @escaping @Sendable ([[UInt8]]?) -> Void) {
        if let ip = DexVMNet.numeric(host) { done([ip]); return }
        if host.lowercased() == "localhost" { done([[127, 0, 0, 1]]); return }
        let key = host.lowercased()
        lock.lock()
        if let c = dnsCache[key], c.until > Date() { lock.unlock(); done(c.ips); return }
        let myGen = gen
        lock.unlock()
        final class Box: @unchecked Sendable { var a: [DNSWire.Record]?; var aaaa: [DNSWire.Record]?; var left = 2 }
        let box = Box()
        let finish: @Sendable () -> Void = { [self] in
            let v4 = (box.a ?? []).filter { $0.type == 1 && $0.data.count == 4 }
            let v6 = (box.aaaa ?? []).filter { $0.type == 28 && $0.data.count == 16 }
            let all = v4 + v6
            if all.isEmpty { done(nil); return }
            // 控える時間: 答えの TTL（最短）を 30 秒〜1 時間に収める。30 秒より短い TTL でも 30 秒は控える
            // （画面が同じ名前を立て続けに聞くたびに DoH へ行かないため。動かし直すと reset() で全部捨てる）
            let ttl = Double(min(max(all.map(\.ttl).min() ?? 300, 30), 3600))
            let ips = all.map(\.data)
            lock.lock()
            if gen == myGen {
                // 控えは 256 件まで: 超えたら、切れたものを捨て、それでも多ければ期限の近いものから捨てる
                if dnsCache.count >= DexVMNet.maxDNSCache {
                    let now = Date()
                    dnsCache = dnsCache.filter { $0.value.until > now }
                    while dnsCache.count >= DexVMNet.maxDNSCache, let k = dnsCache.min(by: { $0.value.until < $1.value.until })?.key { dnsCache[k] = nil }
                }
                dnsCache[key] = (ips, Date().addingTimeInterval(ttl))
            }
            lock.unlock()
            done(ips)
        }
        for type: UInt16 in [1, 28] {
            ask(host, type: type, 0) { recs in
                self.queue.async {
                    if type == 1 { box.a = recs } else { box.aaaa = recs }
                    box.left -= 1
                    if box.left == 0 { finish() }
                }
            }
        }
    }

    /// 1 つの種類を聞く。だめなら次のサーバーへ
    private func ask(_ host: String, type: UInt16, _ i: Int, done: @escaping @Sendable ([DNSWire.Record]?) -> Void) {
        guard i < DexVMNet.dohServers.count, let url = URL(string: DexVMNet.dohServers[i]) else { done(nil); return }
        let q = DNSWire.query(host, type: type)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = Data(q)
        req.setValue("application/dns-message", forHTTPHeaderField: "Content-Type")
        req.setValue("application/dns-message", forHTTPHeaderField: "Accept")
        doh.dataTask(with: req) { data, resp, _ in
            guard let data, (resp as? HTTPURLResponse)?.statusCode == 200,
                  let p = DNSWire.parse([UInt8](data), query: q),
                  p.rcode == 0 || p.rcode == 3 else {
                // 読めない・サーバーの失敗（SERVFAIL や REFUSED）は次のサーバーへ。「無い」（NXDOMAIN=3）はそのまま「無い」
                self.ask(host, type: type, i + 1, done: done)
                return
            }
            done(p.rcode == 3 ? [] : p.answers)
        }.resume()
    }

    // MARK: 小物

    static func unhex(_ h: String) -> [UInt8]? {
        let u = Array(h.utf8)
        guard u.count % 2 == 0, u.count == 8 || u.count == 32 else { return nil }
        var out: [UInt8] = []
        var i = 0
        while i < u.count {
            guard let b = UInt8(String(decoding: u[i..<(i + 2)], as: UTF8.self), radix: 16) else { return nil }
            out.append(b); i += 2
        }
        return out
    }

    static func numeric(_ s: String) -> [UInt8]? {
        var t = s
        if t.hasPrefix("[") && t.hasSuffix("]") { t = String(t.dropFirst().dropLast()) }
        if let a = IPv4Address(t) { return [UInt8](a.rawValue) }
        if let a = IPv6Address(t) { return [UInt8](a.rawValue) }
        return nil
    }

    static func ipString(_ ip: [UInt8]) -> String {
        if ip.count == 4 { return ip.map(String.init).joined(separator: ".") }
        if let a = IPv6Address(Data(ip)) { return "\(a)" }
        return "0.0.0.0"
    }
}

// MARK: - 1 本の接続

final class Conn: @unchecked Sendable {
    let ip: [UInt8]
    let port: UInt16
    let queue: DispatchQueue          // ここの中身は全部この queue の上で触る

    private var fd: Int32 = -1
    private var source: DispatchSourceRead?
    private var nw: NWConnection?
    /// 受け取って、まだ読まれていない分は buffer の head から後ろ
    private var buffer = Data()
    private var head = 0
    /// 1 本の接続で溜める上限。超えたら受け取るのを止める（相手は送るのを待つ）
    static let maxBuffer = 4 << 20
    /// 全部の接続の合計の上限と、今の合計（queue の上でだけ触る。接続は全部同じ queue を使う）
    static let maxTotal = 16 << 20
    nonisolated(unsafe) private static var total = 0
    private var recvPaused = false
    private var lastUse = Date()
    private var eof = false
    private var failure: String?
    private var waiter: (max: Int, reply: DexVMNet.Reply, timer: DispatchWorkItem)?
    private var closed = false
    /// 暗号なしの送り（BSD のソケット）を 1 本ずつ順に送る列（step57。監査 10）。
    /// 送る途中の fd を閉じないように、fd を閉じるのもこの列に並べる（閉じた番号を iPad が別の接続に使い回しても、古い送りが混ざらない）
    private let wq = DispatchQueue(label: "dexvm.net.write")
    /// 暗号ありへの切り替えは、まだ何も送っていない時に 1 回だけ
    private var upgraded = false
    /// 暗号なしで 1 度でも送ったか。送った後の切り替えはつなぎ直しになり、送った分が相手に届いた状態を作れないので断る
    private var wrotePlain = false
    /// iPad が確かめた相手の証明書（DER、葉から順に）。Java の SSLSession.getPeerCertificates が使う
    private let chainBox = ChainBox()
    final class ChainBox: @unchecked Sendable {
        private let lock = NSLock(); private var certs: [Data] = []
        func set(_ c: [Data]) { lock.lock(); certs = c; lock.unlock() }
        func get() -> [Data] { lock.lock(); defer { lock.unlock() }; return certs }
    }
    /// tls の返事: "DXC1" のあとに（4 バイトの長さ + DER）を並べる
    var chainReply: Data {
        var out = Data("DXC1".utf8)
        for c in chainBox.get().prefix(16) {
            let n = UInt32(c.count)
            out.append(contentsOf: [UInt8(n >> 24), UInt8(n >> 16 & 0xff), UInt8(n >> 8 & 0xff), UInt8(n & 0xff)])
            out.append(c)
        }
        return out
    }

    init(ip: [UInt8], port: UInt16, queue: DispatchQueue) { self.ip = ip; self.port = port; self.queue = queue }

    var available: Int { queue.sync { buffer.count - head } }
    /// ログ用: 読まれていない分・受け取りを止めているか（queue の上で呼ぶ）
    var bufferState: (Int, Bool) { (buffer.count - head, recvPaused) }
    /// 使われていない秒数（read を待っている時は nil。queue の上で呼ぶ）
    func idleSeconds(now: Date) -> Double? { waiter != nil ? nil : now.timeIntervalSince(lastUse) }

    /// 読む元（BSD のソケットの知らせ）を捨てる。止めたまま捨てると落ちるので、止めていたら先に動かす
    private func dropSource() {
        if let s = source { if recvPaused { s.resume() }; s.cancel() }
        source = nil
        recvPaused = false
    }
    private var have: Int { buffer.count - head }
    /// 受け取った分を足す
    private func addBuf(_ d: Data) { buffer.append(d); Conn.total += d.count }
    /// 溜めた分を全部捨てる（閉じた・つなぎ直した）
    private func clearBuf() { Conn.total -= have; buffer = Data(); head = 0 }
    /// もう受け取らない方がよいか（自分が 4MB・合計が 16MB。読みに来ている人がいれば合計では止めない）
    private var full: Bool { have >= Conn.maxBuffer || (waiter == nil && Conn.total >= Conn.maxTotal) }
    /// 溜めすぎたので受け取るのを止める
    private func pauseReceive() {
        guard !recvPaused else { return }
        recvPaused = true
        source?.suspend()   // TLS は次の receive を頼まないことで止める
    }
    /// 読まれて半分を切ったら、また受け取る
    private func resumeIfRoom() {
        guard recvPaused, !closed, have < Conn.maxBuffer / 2, waiter != nil || Conn.total < Conn.maxTotal * 3 / 4 else { return }
        recvPaused = false
        if let s = source { s.resume() } else if let c = nw, !eof { receiveLoop(c) }
    }

    func open(tls: Bool, sni: String?, timeout: Double, done: @escaping @Sendable (Int, String) -> Void) {
        queue.async { [self] in
            if tls { openTLS(sni: sni, timeout: timeout, done: done) } else { openPlain(timeout: timeout, done: done) }
        }
    }

    // 暗号なし: BSD のソケット
    private func openPlain(timeout: Double, done: @escaping @Sendable (Int, String) -> Void) {
        let v6 = ip.count == 16
        let f = socket(v6 ? AF_INET6 : AF_INET, SOCK_STREAM, IPPROTO_TCP)
        guard f >= 0 else { done(502, "ソケットが作れません"); return }
        var one: Int32 = 1
        setsockopt(f, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
        _ = fcntl(f, F_SETFL, fcntl(f, F_GETFL, 0) | O_NONBLOCK)
        var r: Int32
        if v6 {
            var a = sockaddr_in6()
            a.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
            a.sin6_family = sa_family_t(AF_INET6)
            a.sin6_port = port.bigEndian
            withUnsafeMutableBytes(of: &a.sin6_addr) { $0.copyBytes(from: ip) }
            r = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(f, $0, socklen_t(MemoryLayout<sockaddr_in6>.size)) } }
        } else {
            var a = sockaddr_in()
            a.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            a.sin_family = sa_family_t(AF_INET)
            a.sin_port = port.bigEndian
            withUnsafeMutableBytes(of: &a.sin_addr) { $0.copyBytes(from: ip) }
            r = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(f, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        }
        if r != 0 && errno != EINPROGRESS { Darwin.close(f); done(502, "つながりません（\(DexVMNet.ipString(ip)):\(port)）"); return }
        fd = f
        // つながるのを待つ（この queue を止めないよう、別の場所で待つ）
        let ipText = DexVMNet.ipString(ip), port = self.port
        DispatchQueue.global().async { [self] in
            var p = pollfd(fd: f, events: Int16(POLLOUT), revents: 0)
            let n = poll(&p, 1, Int32(timeout * 1000))
            var err: Int32 = 0
            var len = socklen_t(MemoryLayout<Int32>.size)
            getsockopt(f, SOL_SOCKET, SO_ERROR, &err, &len)
            let failed = n <= 0 || err != 0
            queue.async { [self] in
                if failed {
                    fd = -1; Darwin.close(f)
                    done(n == 0 ? 408 : 502, n == 0 ? "つながるまで時間がかかりすぎました（\(ipText):\(port)）" : "つながりません（\(ipText):\(port)）")
                    return
                }
                let src = DispatchSource.makeReadSource(fileDescriptor: f, queue: queue)
                src.setEventHandler { [weak self] in self?.readable() }
                src.resume()
                source = src
                done(200, "")
            }
        }
    }

    private func readable() {
        guard fd >= 0 else { return }
        let room = Conn.maxBuffer - have
        if room <= 0 || full { pauseReceive(); serveWaiter(); return }
        var buf = [UInt8](repeating: 0, count: min(65536, room))
        let n = recv(fd, &buf, buf.count, 0)
        if n > 0 { addBuf(Data(buf[0..<n])) }
        else if n == 0 || (errno != EAGAIN && errno != EWOULDBLOCK) { eof = true; dropSource() }
        if full { pauseReceive() }
        serveWaiter()
    }

    // 暗号あり: Network.framework の TLS（証明書の確かめは iPad）
    private func openTLS(sni: String?, timeout: Double, done: @escaping @Sendable (Int, String) -> Void) {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = Int(timeout.rounded(.up))
        let t = NWProtocolTLS.Options()
        if let sni, !sni.isEmpty, DexVMNet.numeric(sni) == nil {
            sec_protocol_options_set_tls_server_name(t.securityProtocolOptions, sni)
        }
        sec_protocol_options_add_tls_application_protocol(t.securityProtocolOptions, "http/1.1")
        // 証明書の確かめは自分で。iPad（trustd）に、取り消しの確かめ・足りない証明書を外へ取りに行かせない（VNetBrowser の TLSClient と同じ）
        let checkName = (sni?.isEmpty == false && DexVMNet.numeric(sni!) == nil) ? sni! : DexVMNet.ipString(ip)
        let box = chainBox
        box.set([])
        sec_protocol_options_set_verify_block(t.securityProtocolOptions, { _, secTrust, complete in
            let trust = sec_trust_copy_ref(secTrust).takeRetainedValue()
            SecTrustSetPolicies(trust, SecPolicyCreateSSL(true, checkName as CFString))
            SecTrustSetNetworkFetchAllowed(trust, false)
            let ok = SecTrustEvaluateWithError(trust, nil)
            // 確かめられた鎖（相手が送った物に、iPad が知っているルートを足した物）を Java に渡す
            if ok, let certs = SecTrustCopyCertificateChain(trust) as? [SecCertificate] {
                box.set(certs.map { SecCertificateCopyData($0) as Data })
            }
            complete(ok)
        }, DispatchQueue.global())
        let params = NWParameters(tls: t, tcp: tcp)
        params.preferNoProxies = true
        let host = NWEndpoint.Host(DexVMNet.ipString(ip))
        let c = NWConnection(host: host, port: NWEndpoint.Port(rawValue: port) ?? 443, using: params)
        nw = c
        final class Once: @unchecked Sendable { var fired = false }
        let once = Once()
        let name = "\(sni ?? DexVMNet.ipString(ip)):\(port)"
        c.stateUpdateHandler = { [weak self, weak c] st in
            guard let self, let c else { return }
            switch st {
            case .ready:
                if !once.fired { once.fired = true; done(200, ""); self.receiveLoop(c) }
            case .failed(let e):
                if !once.fired {
                    once.fired = true
                    if case .tls(_) = e { done(495, "暗号の確認に失敗しました（\(name)）: \(e)") }
                    else { done(502, "つながりません（\(name)）: \(e)") }
                } else { self.failure = "\(e)"; self.eof = true; self.serveWaiter() }
            case .waiting(let e):
                // TLS の失敗は waiting で来ることもある
                if case .tls(_) = e, !once.fired { once.fired = true; c.cancel(); done(495, "暗号の確認に失敗しました（\(name)）: \(e)") }
            case .cancelled:
                self.eof = true; self.serveWaiter()
            default: break
            }
        }
        c.start(queue: queue)
        queue.asyncAfter(deadline: .now() + timeout + 1) { [weak c] in
            if !once.fired { once.fired = true; c?.cancel(); done(408, "つながるまで時間がかかりすぎました（\(name)）") }
        }
    }

    private func receiveLoop(_ c: NWConnection) {
        let room = max(1, Conn.maxBuffer - have)
        c.receive(minimumIncompleteLength: 1, maximumLength: min(65536, room)) { [weak self] data, _, complete, error in
            guard let self, self.nw === c else { return }
            if let data, !data.isEmpty { self.addBuf(data) }
            if complete || error != nil { self.eof = true; if let error { self.failure = "\(error)" } }
            // 溜めすぎた: 次の receive を頼まない（読まれて減ったら resumeIfRoom が頼み直す）
            if !self.eof && self.full { self.recvPaused = true }
            self.serveWaiter()
            if !self.eof && !self.recvPaused { self.receiveLoop(c) }
        }
    }

    /// 暗号ありに切り替える（まだ何も送っていない前提。同じ相手に TLS でつなぎ直す）
    ///
    /// 決まり（step59 監査 10 の説明）:
    /// ・「切り替え」は、今の TCP の上で TLS を始める（STARTTLS のような）ものではない。暗号なしの接続を閉じ、
    ///   同じ相手（同じ IP・番号）へ TLS で新しくつなぐ。だから暗号なしで 1 バイトでも送った後（wrotePlain）は断る
    ///   （送った分は相手に届いていて、つなぎ直すと話が食い違うため）。受け取っただけの分は捨てる（clearBuf）。
    /// ・1 本につき 1 回だけ。閉じた接続・もう切り替えた接続は 400 で断る（生き返らせない）。
    /// ・行き先の確かめ（私的 IP を断る IPClass）は、最初につないだ時の IP のままで、ここで名前を引き直さない
    ///   （名前を引き直すと、別の IP へ行くすきができるため）。sni は証明書の名前の照合と SNI にだけ使う。
    /// ・ALPN（どの話し方を使うかの取り決め）は「http/1.1」だけを出す。HTTP/2（h2）は出さない。
    ///   アプリが h2 を求めても決まらないので、Java の側は「決まらなかった（null）」と見て HTTP/1.1 で話す（OkHttp などはそうする）。
    ///   h2 を出さない理由: TLS の中の話し方を Java の側（TlsSocket）が HTTP/1.1 の前提で扱っているため。
    func upgrade(sni: String?, reply: @escaping DexVMNet.Reply) {
        queue.async { [self] in
            // 閉じた接続を生き返らせない。切り替えは暗号なしの接続で 1 回だけ
            guard !closed, !upgraded, !wrotePlain, nw == nil else { reply(400, DexVMNet.text("この接続は暗号ありに切り替えられません")); return }
            upgraded = true
            dropSource()
            if fd >= 0 { let f = fd; fd = -1; wq.async { Darwin.close(f) } }
            clearBuf(); eof = false; failure = nil
            openTLS(sni: sni, timeout: 15) { [self] code, msg in reply(code, code == 200 ? chainReply : DexVMNet.text(msg)) }
        }
    }

    func write(_ data: Data, reply: @escaping DexVMNet.Reply) {
        queue.async { [self] in
            lastUse = Date()
            guard !closed else { reply(500, DexVMNet.text("閉じています")); return }
            if let c = nw {
                c.send(content: data, completion: .contentProcessed { e in
                    if let e { reply(500, DexVMNet.text("送れません: \(e)")) } else { reply(200, Data()) }
                })
                return
            }
            guard fd >= 0 else { reply(500, DexVMNet.text("閉じています")); return }
            let f = fd
            wrotePlain = true
            // 送り切るまで（相手が受け取るのを待つことがあるので、別の場所で）。接続ごとの列で順に送る（2 つの write が混ざらない）
            wq.async {
                let bytes = [UInt8](data)
                var off = 0
                while off < bytes.count {
                    let n = bytes[off...].withUnsafeBytes { send(f, $0.baseAddress, $0.count, 0) }
                    if n > 0 { off += n; continue }
                    if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) {
                        var p = pollfd(fd: f, events: Int16(POLLOUT), revents: 0)
                        if poll(&p, 1, 30000) > 0 { continue }
                    }
                    reply(500, DexVMNet.text("送れません")); return
                }
                reply(200, Data())
            }
        }
    }

    func read(max: Int, timeout: Double, reply: @escaping DexVMNet.Reply) {
        queue.async { [self] in
            lastUse = Date()
            if let w = waiter { w.timer.cancel(); waiter = nil; w.reply(408, DexVMNet.text("Read timed out")) }
            let timer = DispatchWorkItem { [weak self] in
                guard let self, let w = self.waiter else { return }
                self.waiter = nil
                w.reply(408, DexVMNet.text("Read timed out"))
            }
            waiter = (max, reply, timer)
            serveWaiter()
            resumeIfRoom()   // 合計の上限で止めていた接続も、読みに来たら受け取る
            if waiter != nil { queue.asyncAfter(deadline: .now() + timeout, execute: timer) }
        }
    }

    /// 待っている read に、届いた分を渡す
    private func serveWaiter() {
        guard let w = waiter else { return }
        if have > 0 {
            let n = min(max(1, w.max), have)
            let start = buffer.startIndex + head
            let part = buffer.subdata(in: start..<(start + n))
            head += n; Conn.total -= n
            // 読み終えた分を詰める（全部読んだら空に。前に 1MB 以上溜まったら写し直す。毎回写すと 4MB を何度も写すことになる）
            if head == buffer.count { buffer = Data(); head = 0 }
            else if head >= 1 << 20 { buffer = buffer.subdata(in: (buffer.startIndex + head)..<buffer.endIndex); head = 0 }
            waiter = nil; w.timer.cancel()
            lastUse = Date()
            w.reply(200, part)
            resumeIfRoom()
        } else if eof || closed {
            waiter = nil; w.timer.cancel()
            w.reply(204, Data())
        }
    }

    func close() {
        queue.async { [self] in
            closed = true
            dropSource()
            clearBuf()   // 閉じたら読まれていない分は要らない
            if fd >= 0 { let f = fd; fd = -1; wq.async { Darwin.close(f) } }   // 送っている途中なら、送り終えてから閉じる
            if let c = nw { nw = nil; c.cancel() }
            serveWaiter()
        }
    }
}

// MARK: - DNS の問い合わせ・返事（VNetBrowser の SecureDNS.swift から）

enum DNSWire {
    struct Record: Sendable {
        let type: UInt16
        let ttl: UInt32
        let data: [UInt8]
        /// この答えが誰についてのものか（小文字・最後の点なし。step57）
        var owner: String = ""
        /// CNAME の行き先（type 5 の時だけ）
        var target: String = ""
    }

    /// 問い合わせを作る（RD=1・番号 0・EDNS の詰め物で 128 バイトの倍数に）
    static func query(_ name: String, type: UInt16) -> [UInt8] {
        var q: [UInt8] = [0, 0, 0x01, 0x00, 0, 1, 0, 0, 0, 0, 0, 1]
        for label in name.split(separator: ".") {
            let b = Array(label.utf8.prefix(63))
            q += [UInt8(b.count)] + b
        }
        q += [0, UInt8(type >> 8), UInt8(type & 0xFF), 0, 1]
        let base = q.count + 11 + 4
        let pad = (128 - base % 128) % 128
        q += [0, 0, 41, 0x10, 0x00, 0, 0, 0, 0]
        let rdlen = 4 + pad
        q += [UInt8(rdlen >> 8), UInt8(rdlen & 0xFF), 0, 12, UInt8(pad >> 8), UInt8(pad & 0xFF)]
        q += [UInt8](repeating: 0, count: pad)
        return q
    }

    /// 返事を読む。問い合わせと同じ質問への返事でなければ nil
    static func parse(_ r: [UInt8], query q: [UInt8]) -> (rcode: Int, answers: [Record])? {
        guard r.count >= 12, q.count >= 12, r[2] & 0x80 != 0 else { return nil }
        let rcode = Int(r[3] & 0x0F)
        let qd = Int(r[4]) << 8 | Int(r[5]), an = min(Int(r[6]) << 8 | Int(r[7]), 256)
        guard qd == 1 else { return nil }
        guard let qEnd = skipName(r, 12), qEnd + 4 <= r.count, let sentEnd = skipName(q, 12), sentEnd + 4 <= q.count,
              qEnd == sentEnd else { return nil }
        for k in 0..<(qEnd + 4 - 12) where lower(r[12 + k]) != lower(q[12 + k]) { return nil }
        var i = qEnd + 4
        var out: [Record] = []
        for _ in 0..<an {
            guard let e = skipName(r, i), e + 10 <= r.count else { return nil }
            let type = UInt16(r[e]) << 8 | UInt16(r[e + 1])
            let ttl = UInt32(r[e + 4]) << 24 | UInt32(r[e + 5]) << 16 | UInt32(r[e + 6]) << 8 | UInt32(r[e + 7])
            let len = Int(r[e + 8]) << 8 | Int(r[e + 9])
            guard e + 10 + len <= r.count else { return nil }
            var rec = Record(type: type, ttl: ttl, data: Array(r[(e + 10)..<(e + 10 + len)]))
            rec.owner = readName(r, i) ?? ""
            if type == 5 { rec.target = readName(r, e + 10) ?? "" }
            out.append(rec)
            i = e + 10 + len
        }
        // 聞いた名前から CNAME をたどって届く名前の答えだけを残す（関係ない名前の答えを混ぜられない。step57。監査 10）
        guard let qname = readName(q, 12) else { return nil }
        var names: Set<String> = [qname]
        var grew = true, rounds = 0
        while grew && rounds < 16 {
            grew = false; rounds += 1
            for c in out where c.type == 5 && names.contains(c.owner) && !c.target.isEmpty && !names.contains(c.target) {
                names.insert(c.target); grew = true
            }
        }
        return (rcode, out.filter { names.contains($0.owner) })
    }

    /// 名前を読む（縮めた形もたどる。たどるのは 64 回まで）。小文字・点区切り・最後の点なし
    static func readName(_ b: [UInt8], _ start: Int) -> String? {
        var i = start, jumps = 0, labels: [String] = [], total = 0
        while i < b.count {
            let l = Int(b[i])
            if l == 0 { return labels.joined(separator: ".") }
            if l & 0xC0 == 0xC0 {
                guard i + 1 < b.count, jumps < 64 else { return nil }
                i = (l & 0x3F) << 8 | Int(b[i + 1]); jumps += 1
                continue
            }
            if l & 0xC0 != 0 { return nil }
            guard i + 1 + l <= b.count else { return nil }
            total += l + 1
            guard total <= 255 else { return nil }
            labels.append(String(decoding: b[(i + 1)..<(i + 1 + l)].map(lower), as: UTF8.self))
            i += 1 + l
        }
        return nil
    }

    static func lower(_ c: UInt8) -> UInt8 { c >= 0x41 && c <= 0x5A ? c + 32 : c }

    static func skipName(_ b: [UInt8], _ start: Int) -> Int? {
        var i = start, steps = 0
        while i < b.count && steps < 128 {
            steps += 1
            let l = Int(b[i])
            if l == 0 { return i + 1 }
            if l & 0xC0 == 0xC0 { return i + 2 <= b.count ? i + 2 : nil }
            if l & 0xC0 != 0 { return nil }
            i += 1 + l
        }
        return nil
    }
}
