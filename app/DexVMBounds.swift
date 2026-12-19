import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

// MARK: - DexVM の「境界」の決まり（step57。監査の 3〜6）
//
// ここには Foundation だけで書ける決まりを集めた（iPad でも PC でも同じに動く。PC で試験できるように）。
//   DexVMHTTP   … アプリの中の Web サーバー（DexVMServer.swift）へ届いた頼みを、厳しく読む（監査 3）
//   DexVMLocal  … WebView の行き先が「家の中・iPad 自身」かを、URL の文字ではなく host で決める（監査 4）
//   DexVMIDs    … 推測しにくい番号（通信の接続の番号。監査 5）
//   DexVMPaths  … アプリのファイルの置き場所の外へ出ない・ルートを消さない・容量の上限（監査 6）

// MARK: 監査 3: HTTP の頼みを読む

enum DexVMHTTP {
    /// ヘッダー（最初の行から空行まで）の上限。ページの頼みは 1KB もない
    static let maxHeader = 16 << 10
    /// 本文の上限（場所ごと）。/net/fs の書き込みは 1 回 8MB まで（Files.swift の HostFS）、
    /// /net/export は書き出すファイルまるごと（1 ファイルの上限 DexVMPaths.maxFile と同じ）
    static let maxFsBody = 16 << 20
    static let maxNetBody = 16 << 20
    static let maxExportBody = DexVMPaths.maxFile

    struct Request: Sendable {
        let method: String
        let path: String          // 合言葉を外したもの（/index.html など）
        let query: [String: String]
        let body: Data
    }

    /// 読んだ結果
    enum Result: Sendable {
        case needMore                     // まだ足りない（待つ）
        case request(Request, Int)        // 1 つ読めた（使ったバイト数）
        case reject(Int, String)          // 断る（状態コード・ログ用の理由）。返事を送ったら接続を閉じる（続きの区切りが信じられないため）
    }

    /// 場所ごとの本文の上限
    static func bodyLimit(_ path: String) -> Int {
        if path == "/net/export" { return maxExportBody }
        if path == "/net/fs" { return maxFsBody }
        if path.hasPrefix("/net/") { return maxNetBody }
        return 0                       // ほかは本文を受けない（GET だけ）
    }

    /// 場所ごとに使ってよいメソッド。/net/ は全部 POST（ページは同期 XHR の POST で送る）、ほかは GET だけ。
    /// GET で fs の rm などの変える操作ができないように（ブラウザの先読み・画像の読み込みなどは GET なので）
    static func methodAllowed(_ method: String, _ path: String) -> Bool {
        path.hasPrefix("/net/") ? method == "POST" : method == "GET"
    }

    /// b の先頭から 1 つの頼みを読む。token は合言葉（住所の最初の段）
    /// ・最初の行（GET /合言葉/… HTTP/1.1）が届いた時点で、合言葉とメソッドを確かめる（本文を待たずに断る）
    /// ・Content-Length は 0 以上の数字 1 つだけ。負・数字でない・2 つ以上・上限より大きい → 断る
    /// ・Transfer-Encoding（chunked など）は受けない → 断る（本文の区切りがずれないように）
    static func parse(_ b: Data, token: String) -> Result {
        let crlf = Data("\r\n".utf8)
        // 最初の行
        guard let lineEnd = b.range(of: crlf) else {
            return b.count > maxHeader ? .reject(431, "最初の行が長すぎます") : .needMore
        }
        let first = String(decoding: b[b.startIndex..<lineEnd.lowerBound], as: UTF8.self)
        let parts = first.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[2] == "HTTP/1.1" || parts[2] == "HTTP/1.0" else { return .reject(400, "最初の行の形が違います") }
        let method = String(parts[0]), target = String(parts[1])
        guard ["GET", "POST", "HEAD", "PUT", "DELETE", "OPTIONS", "PATCH"].contains(method) else { return .reject(501, "知らないメソッド") }
        let prefix = "/" + token + "/"
        guard !token.isEmpty, target.hasPrefix(prefix) else { return .reject(404, "合言葉が違います") }
        guard let comps = URLComponents(string: "http://x" + target) else { return .reject(400, "住所の形が違います") }
        let full = comps.path
        guard full.hasPrefix(prefix) else { return .reject(404, "合言葉が違います") }
        let path = "/" + full.dropFirst(prefix.count)
        guard methodAllowed(method, path) else { return .reject(405, "この場所では \(method) を使えません") }
        // ヘッダーの終わり
        guard let r = b.range(of: Data("\r\n\r\n".utf8)) else {
            return b.count > maxHeader ? .reject(431, "ヘッダーが長すぎます") : .needMore
        }
        let headEnd = b.distance(from: b.startIndex, to: r.lowerBound)
        guard headEnd <= maxHeader else { return .reject(431, "ヘッダーが長すぎます") }
        let bodyStart = b.distance(from: b.startIndex, to: r.upperBound)
        let head = String(decoding: b.prefix(headEnd), as: UTF8.self)
        var length: Int? = nil
        for l in head.components(separatedBy: "\r\n").dropFirst() {
            guard let colon = l.firstIndex(of: ":") else { return .reject(400, "ヘッダーの形が違います") }
            let name = l[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = l[l.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if name == "transfer-encoding" { return .reject(501, "Transfer-Encoding（chunked など）は受けません") }
            if name == "content-length" {
                guard length == nil else { return .reject(400, "Content-Length が 2 つあります") }
                guard !value.isEmpty, value.count <= 12, value.utf8.allSatisfy({ $0 >= 0x30 && $0 <= 0x39 }), let n = Int(value) else {
                    return .reject(400, "Content-Length が 0 以上の数ではありません")
                }
                length = n
            }
        }
        let n = length ?? 0
        guard n <= bodyLimit(path) else { return .reject(413, "本文が大きすぎます（\(n) バイト。この場所の上限は \(bodyLimit(path)) バイト）") }
        guard b.count >= bodyStart + n else { return .needMore }
        let start = b.startIndex.advanced(by: bodyStart)
        let body = n > 0 ? Data(b[start..<start.advanced(by: n)]) : Data()
        var query: [String: String] = [:]
        for item in comps.queryItems ?? [] { query[item.name] = (item.value ?? "").replacingOccurrences(of: "+", with: " ") }
        return .request(Request(method: method, path: path, query: query, body: body), bodyStart + n)
    }
}

// MARK: 監査 4: WebView の行き先が家の中・iPad 自身か（host で決める）
//
// 正直な限り: ここで分かるのは「URL の文字と host」で分かる家の中だけ。
// 公開の名前（例: something.example.com）が DNS で私的なアドレス（192.168.x.x など）に解決される形は、
// WKWebView が自分で名前を調べてつなぐので、アプリからは止められない（防げたふりはしない）。

enum DexVMLocal {
    /// 家の中・iPad 自身を指す名前（IP の数字でないもの）
    static func isLocalName(_ h: String) -> Bool {
        if h == "localhost" || h.hasSuffix(".localhost") { return true }
        if h == "ip6-localhost" || h == "ip6-loopback" || h == "localhost.localdomain" { return true }
        for s in [".local", ".home.arpa", ".internal", ".lan", ".intranet", ".corp", ".home", ".localdomain"] where h.hasSuffix(s) { return true }
        if !h.contains(".") && !h.isEmpty { return true }   // 点の無い名前（家の中の機器の名前。公開の名前には必ず点がある）
        return false
    }

    /// IPv4 の数字（URL の書き方: 10 進・0 で始まる 8 進・0x の 16 進、1〜4 つに分けた形）を 4 バイトにする。数字でなければ nil
    /// （例: 127.1 → 127.0.0.1、0x7f.1 → 127.0.0.1、2130706433 → 127.0.0.1、0177.0.0.1 → 127.0.0.1）
    static func parseIPv4(_ h: String) -> [UInt8]? {
        var parts = h.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        if parts.last == "" && parts.count > 1 { parts.removeLast() }       // 最後の点は無視（127.0.0.1.）
        guard (1...4).contains(parts.count) else { return nil }
        var nums: [UInt64] = []
        for p in parts {
            guard !p.isEmpty else { return nil }
            var s = Substring(p), radix = 10
            if s.hasPrefix("0x") || s.hasPrefix("0X") { s = s.dropFirst(2); radix = 16 }
            else if s.count > 1 && s.hasPrefix("0") { s = s.dropFirst(1); radix = 8 }
            if s.isEmpty { nums.append(0); continue }                        // "0x" だけは 0
            guard s.count <= 20, let v = UInt64(s, radix: radix) else { return nil }
            nums.append(v)
        }
        for v in nums.dropLast() where v > 255 { return nil }
        let rest = 4 - (nums.count - 1)
        guard let last = nums.last, last < (UInt64(1) << (8 * UInt64(rest))) else { return nil }
        var out = nums.dropLast().map { UInt8($0) }
        for i in stride(from: rest - 1, through: 0, by: -1) { out.append(UInt8((last >> (8 * UInt64(i))) & 0xff)) }
        return out
    }

    static func parseIPv6(_ h: String) -> [UInt8]? {
        var s = h
        if let pct = s.firstIndex(of: "%") { s = String(s[..<pct]) }          // fe80::1%en0 の % から後ろ（どの口か）は外す
        var a = in6_addr()
        guard inet_pton(AF_INET6, s, &a) == 1 else { return nil }
        return withUnsafeBytes(of: &a) { Array($0) }
    }

    /// host を比べやすい形にする（小文字・%xx をほどく・最後の点を外す・[ ] を外す）
    static func normalize(_ host: String) -> String {
        var h = (host.removingPercentEncoding ?? host).lowercased()
        if h.hasPrefix("[") && h.hasSuffix("]") { h = String(h.dropFirst().dropLast()) }
        while h.hasSuffix(".") && h.count > 1 { h.removeLast() }
        return h
    }

    /// 家の中・iPad 自身・特別なアドレスなら、その理由。公開のインターネットに見えるなら nil
    static func blockedHost(_ raw: String) -> String? {
        let h = normalize(raw)
        if h.isEmpty { return "行き先の名前がありません" }
        if h.contains(":"), let ip = parseIPv6(h) {
            let c = IPClass.classify(ip)
            return c.isPublicGlobal ? nil : "家の中・特別なアドレスです（\(c.rawValue)）"
        }
        if let ip = parseIPv4(h) {
            let c = IPClass.classify(ip)
            return c.isPublicGlobal ? nil : "家の中・特別なアドレスです（\(c.rawValue)）"
        }
        // 数字と点だけなのに IPv4 として読めない形（256.1 など）は、ブラウザによって読み方が違うので止める
        if h.utf8.allSatisfy({ ($0 >= 0x30 && $0 <= 0x39) || $0 == 0x2e || $0 == 0x78 || ($0 >= 0x61 && $0 <= 0x66) }) && h.first.map({ $0.isNumber }) == true {
            return "数字の形がおかしいアドレスです"
        }
        if isLocalName(h) { return "家の中の名前です" }
        return nil
    }

    /// URL を見て、止めるなら理由（http・https・ws・wss だけを見る。about・data・blob は行き先が無いので nil）
    /// URL の文字ではなく、読み解いた host で決める（http://user@127.0.0.1/ のような「@ の前」は host ではない）
    static func blocked(_ u: URL?) -> String? {
        guard let u, let scheme = u.scheme?.lowercased() else { return "住所が読めません" }
        guard ["http", "https", "ws", "wss"].contains(scheme) else { return nil }
        guard let c = URLComponents(url: u, resolvingAgainstBaseURL: false), let host = c.percentEncodedHost ?? c.host else {
            return "行き先の名前がありません"
        }
        return blockedHost(host)
    }
}

// MARK: 監査 5: 推測しにくい番号

enum DexVMIDs {
    /// 1〜2^31-1 の乱数（Java の int・wasm の Int に入る大きさ）。前の実行のアプリが番号を当てて、次のアプリの接続を使えないように
    static func random(avoiding used: (Int) -> Bool) -> Int {
        var g = SystemRandomNumberGenerator()
        while true {
            let n = Int.random(in: 1...0x7fff_ffff, using: &g)
            if !used(n) { return n }
        }
    }
    /// 合言葉（16 バイトの乱数を 16 進で）
    static func token() -> String {
        var g = SystemRandomNumberGenerator()
        return (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255, using: &g)) }.joined()
    }
}

// MARK: 監査 6: ファイルの境界

enum DexVMPaths {
    /// 1 ファイルの上限（動画を保存するアプリもあるので大きめ）と、置き場所 1 つの合計の上限
    /// （合計は Android の側の StorageManager が「確保できる」と答える 8GB に合わせた）
    static let maxFile = 2 << 30
    static let maxTotal = 8 << 30
    /// iPad の空きを、これより減らす書き込みは断る（iPad 自体が困らないように）
    static let keepFree: Int64 = 1 << 30

    enum Failure: Error, Equatable {
        case badPath          // 形が違う・.. など
        case outside          // 置き場所の外（リンクをたどると外など）
        case link             // 途中にシンボリックリンクがある（たどらない）
        case root             // 置き場所そのものは消す・動かす・置き換えることができない
        case tooBig           // 1 ファイルの上限
        case full             // 合計の上限・iPad の空き
    }

    /// 置き場所 root の中の、相対の場所 rel（"a/b/c"。空は root 自身）を、リンクをたどらずに確かめて URL にする
    /// ・. や .. や空の段は受けない
    /// ・root 自身と、途中の段（あれば）がシンボリックリンクなら断る（リンクの先が外かもしれないので、たどらない）
    /// ・最後の段がリンクでも断る（消す・書く・読むのどれでも、リンクの先を触らないように）
    static func resolve(root: URL, rel: String) throws -> URL {
        if isLink(root) { throw Failure.link }
        if rel.isEmpty { return root }
        let parts = rel.split(separator: "/", omittingEmptySubsequences: false)
        guard !parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." || $0.contains("\0") }) else { throw Failure.badPath }
        var u = root
        for p in parts {
            u.appendPathComponent(String(p))
            if isLink(u) { throw Failure.link }
        }
        // 念のため: 文字の上でも root の下か（appendPathComponent が別の形にしていないか）
        let rp = root.standardizedFileURL.path, up = u.standardizedFileURL.path
        guard up.hasPrefix(rp.hasSuffix("/") ? rp : rp + "/") else { throw Failure.outside }
        return u
    }

    /// シンボリックリンクか（たどらずに見る）
    static func isLink(_ u: URL) -> Bool {
        var st = stat()
        return lstat(u.path, &st) == 0 && (st.st_mode & S_IFMT) == S_IFLNK
    }

    /// ふつうのファイルの大きさ（無ければ nil。フォルダなら -1）
    static func size(_ u: URL) -> Int? {
        var st = stat()
        guard lstat(u.path, &st) == 0 else { return nil }
        if (st.st_mode & S_IFMT) == S_IFDIR { return -1 }
        return Int(st.st_size)
    }

    /// 置き場所ごとの使っている量（はじめて使う時に数えて、あとは書くたびに増減を足す）
    final class Usage: @unchecked Sendable {
        static let shared = Usage()
        private let lock = NSLock()
        private var used: [String: Int] = [:]

        /// root の中の合計（数えていなければ数える）
        /// 数えるのは鍵の外で（step59 監査 7: フォルダが大きいと数えるのに時間がかかり、その間ほかの書き込みが全部待たされていた）。
        /// 数えている間に別の所が先に数え終えていたら、そちらを使う（後から足された分を落とさないため）
        func total(_ root: URL) -> Int {
            lock.lock()
            if let n = used[root.path] { lock.unlock(); return n }
            lock.unlock()
            var n = 0
            if let en = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) {
                for case let f as URL in en {
                    if let v = try? f.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]), v.isRegularFile == true { n += v.fileSize ?? 0 }
                }
            }
            lock.lock(); defer { lock.unlock() }
            if let m = used[root.path] { return m }
            used[root.path] = n
            return n
        }
        func add(_ root: URL, _ delta: Int) {
            lock.lock(); defer { lock.unlock() }
            if let n = used[root.path] { used[root.path] = max(0, n + delta) }
        }
        /// 数え直す（フォルダを選び直した時・実行し直した時）
        func forget() { lock.lock(); used.removeAll(); lock.unlock() }
    }

    /// 1 つのファイルを oldSize から newSize にしてよいか（上限・合計・iPad の空き）
    static func checkGrow(root: URL, oldSize: Int, newSize: Int, freeSpace: Int64?) throws {
        if newSize > maxFile { throw Failure.tooBig }
        let grow = newSize - max(0, oldSize)
        guard grow > 0 else { return }
        if Usage.shared.total(root) + grow > maxTotal { throw Failure.full }
        if let free = freeSpace, free - Int64(grow) < keepFree { throw Failure.full }
    }

    /// iPad の空き（分からなければ nil）
    static func freeSpace(_ u: URL) -> Int64? {
        #if canImport(Darwin)
        if let v = try? u.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]), let n = v.volumeAvailableCapacityForImportantUsage { return n }
        #endif
        if let a = try? FileManager.default.attributesOfFileSystem(forPath: u.path), let n = a[.systemFreeSize] as? NSNumber { return n.int64Value }
        return nil
    }

    /// Java に返す失敗の文（実際の場所は入れない）
    static func message(_ f: Failure) -> String {
        switch f {
        case .badPath: return "場所の形が正しくありません"
        case .outside: return "アプリの置き場所の外です"
        case .link: return "シンボリックリンクはたどりません"
        case .root: return "置き場所そのものは消せません・動かせません"
        case .tooBig: return "1 つのファイルの上限（\(maxFile >> 30) GB）を超えます"
        case .full: return "容量の上限（合計 \(maxTotal >> 30) GB・iPad の空き \(keepFree >> 30) GB を残す）に届きました"
        }
    }

    /// iPad の失敗を、場所を入れない文にする（エラーの文には実際の場所が入るので、そのまま返さない）
    static func message(_ e: Error) -> String {
        if let f = e as? Failure { return message(f) }
        let n = e as NSError
        return "ファイルの操作に失敗しました（\(n.domain) \(n.code)）"
    }
}
