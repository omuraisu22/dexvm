import Foundation
import Network

// MARK: - アプリの中の小さな Web サーバー（127.0.0.1 だけで待つ）— スレッドあり（dexvm-mt.wasm）用
//
// Java のスレッドを本当に何本も動かすには、ページで「共有メモリ」（SharedArrayBuffer）が要る。
// これは「Cross-Origin-Opener-Policy / Cross-Origin-Embedder-Policy」の付いた http のページでしか許されず、
// dexvm:// では使えない（Android エミュレータのマルチコア版で確かめた）。そこで iPad の中だけでつながるサーバーからページを出す。
// ・iPad の外からはつながらない（loopback だけ）
// ・住所に毎回ちがう合言葉（/合言葉/index.html）を入れ、合言葉の無い頼みには答えない（ほかのアプリから使わせない）
//   合言葉は実行ごとに作り直す（DexVMHost が実行のたびに新しいサーバーを作る。前の実行のページは使えない）
// ・接続を使い回す（keep-alive）。返事はすべて裏のキューで作る（アプリの主スレッドは使わない）
//
// 入ってくる頼みの決まり（step57。監査 3。中身は DexVMBounds.swift の DexVMHTTP）
// ・最初の行が届いた時点で、合言葉とメソッドを確かめる（合言葉が違えば、本文を待たずに断って閉じる）
// ・ヘッダーは 16KB まで。本文は場所ごとの上限まで（/net/fs 16MB・/net/export 2GB・ほかの /net/ 16MB・それ以外は本文なし）
// ・Content-Length の負・数でない・2 つ・大きすぎ と、Transfer-Encoding（chunked）は断る
// ・/net/ は POST だけ、ほかは GET だけ（GET でファイルを消すなどができないように）
// ・同時の接続は 64 本まで（超えたら、すぐ閉じる）。届き始めた頼みが 15 秒進まなければ 408 で閉じる。使われない接続は 120 秒で閉じる
// 断った時は返事を送って接続を閉じる（区切りの分からないデータが残るので、続きを読まない）

final class DexVMServer: @unchecked Sendable {
    /// (メソッド, パス（合言葉を外したもの）, クエリ, 本文, 返事) 。返事は 1 回だけ、どのスレッドから呼んでもよい
    /// 返事の中身はいくつかに分かれていてよい（続けて送る。大きなファイルを 1 つにつなぎ直して写さない）
    typealias Handler = @Sendable (String, String, [String: String], Data, @escaping @Sendable (Int, String, [Data]) -> Void) -> Void

    let queue = DispatchQueue(label: "dexvm-http", qos: .userInitiated)
    let token = DexVMIDs.token()
    private var listener: NWListener?
    private(set) var port: UInt16 = 0
    private let handler: Handler
    private var stopped = false
    /// つながっている接続（queue の上でだけ触る）
    private var conns: [ObjectIdentifier: Client] = [:]
    private var sweeper: DispatchSourceTimer?
    /// ログ用: 断った数
    private(set) var rejected = 0, tooMany = 0, timedOut = 0

    static let maxConns = 64
    static let stallSeconds: TimeInterval = 15
    static let idleSeconds: TimeInterval = 120

    init(handler: @escaping Handler) {
        self.handler = handler
    }

    /// 待ち受けを始める（8150〜8170 の空いている番号で）。ready(番号, 失敗の文) はちょうど 1 回呼ばれる
    func start(ready: @escaping @Sendable (UInt16?, String?) -> Void) {
        let once = Once(ready)
        queue.async { [self] in
            tryStart(port: 8150, ready: once)
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now() + 5, repeating: 5)
            t.setEventHandler { [weak self] in self?.sweep() }
            t.resume()
            sweeper = t
        }
    }

    /// ready を 1 回だけ呼ぶための箱
    private final class Once: @unchecked Sendable {
        private var f: (@Sendable (UInt16?, String?) -> Void)?
        init(_ f: @escaping @Sendable (UInt16?, String?) -> Void) { self.f = f }
        func call(_ p: UInt16?, _ e: String?) { let g = f; f = nil; g?(p, e) }   // queue の上でだけ呼ぶ
    }

    private func tryStart(port p: UInt16, ready: Once) {
        if stopped { ready.call(nil, "止めました"); return }
        do {
            let params = NWParameters.tcp
            params.requiredInterfaceType = .loopback
            params.allowLocalEndpointReuse = true
            guard let np = NWEndpoint.Port(rawValue: p) else { retry(after: p, "番号が作れません", ready); return }
            let l = try NWListener(using: params, on: np)
            l.newConnectionHandler = { [weak self] c in self?.accept(c) }
            l.stateUpdateHandler = { [weak self] st in
                guard let me = self else { return }
                switch st {
                case .ready:
                    me.port = l.port?.rawValue ?? p
                    ready.call(me.port, nil)
                case .failed(let e):
                    l.cancel()
                    if me.listener === l { me.listener = nil }
                    if me.port == 0 { me.retry(after: p, "\(e)", ready) }
                case .waiting(let e):
                    // .waiting のまま黙って止まらないように: 待たずに次の番号を試す（loopback で待つ理由は「番号が使われている」くらい）
                    l.cancel()
                    if me.listener === l { me.listener = nil }
                    if me.port == 0 { me.retry(after: p, "\(e)", ready) }
                case .cancelled:
                    if me.stopped && me.port == 0 { ready.call(nil, "止めました") }
                default: break
                }
            }
            listener = l
            l.start(queue: queue)
        } catch {
            retry(after: p, "\(error)", ready)
        }
    }

    /// 次の番号を試す（8170 まで）。どれもだめなら失敗を知らせる
    private func retry(after p: UInt16, _ why: String, _ ready: Once) {
        if p < 8170 { tryStart(port: p + 1, ready: ready) } else { ready.call(nil, why) }
    }

    /// 止める（待ち受けと、全部の接続を閉じる）。止めたサーバーは使い直さない（次の実行は新しいサーバー・新しい合言葉）
    func stop() {
        queue.async { [self] in
            stopped = true
            listener?.cancel(); listener = nil
            sweeper?.cancel(); sweeper = nil
            for (_, c) in conns { c.conn.cancel() }
            conns.removeAll()
        }
    }

    /// 1 本の接続（queue の上でだけ触る）
    private final class Client: @unchecked Sendable {
        let conn: NWConnection
        var buf = Data()
        var last = Date()            // 最後に何か届いた・返した時
        var busy = 0                 // 返事を待っている頼みの数
        // 返事は頼みの来た順に、1 つずつ送り切る（1MB ずつ送るので、2 つの返事が混ざらないように）
        var nextSeq = 0, sendSeq = 0
        var ready: [Int: [Data]] = [:]
        var sending = false
        init(_ c: NWConnection) { conn = c }
    }

    private func accept(_ c: NWConnection) {
        if stopped || conns.count >= DexVMServer.maxConns {
            tooMany += stopped ? 0 : 1
            c.cancel()
            return
        }
        let cl = Client(c)
        conns[ObjectIdentifier(c)] = cl
        c.start(queue: queue)
        receive(cl)
    }

    private func drop(_ cl: Client) {
        conns[ObjectIdentifier(cl.conn)] = nil
        cl.conn.cancel()
    }

    /// 進まない頼み・使われない接続を閉じる（5 秒ごと）
    private func sweep() {
        let now = Date()
        for (_, cl) in conns where cl.busy == 0 {
            let quiet = now.timeIntervalSince(cl.last)
            if !cl.buf.isEmpty && quiet > DexVMServer.stallSeconds {
                timedOut += 1
                reject(cl, 408, "頼みが途中で止まりました")
            } else if cl.buf.isEmpty && quiet > DexVMServer.idleSeconds {
                drop(cl)
            }
        }
    }

    private func receive(_ cl: Client) {
        cl.conn.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, done, err in
            guard let me = self else { return }
            guard me.conns[ObjectIdentifier(cl.conn)] != nil else { return }
            if let d = data, !d.isEmpty { cl.buf.append(d); cl.last = Date() }
            // 届いた分の中に、完全な頼みがあれば順に処理する（keep-alive で続けて来る）
            while !cl.buf.isEmpty {
                switch DexVMHTTP.parse(cl.buf, token: me.token) {
                case .needMore:
                    if done || err != nil { me.drop(cl) } else { me.receive(cl) }
                    return
                case .reject(let code, _):
                    me.rejected += 1
                    me.reject(cl, code, nil)
                    return
                case .request(let req, let used):
                    cl.buf = used < cl.buf.count ? Data(cl.buf[cl.buf.startIndex.advanced(by: used)...]) : Data()
                    me.respond(cl, req)
                }
            }
            if done || err != nil { if cl.busy == 0 { me.drop(cl) }; return }
            me.receive(cl)
        }
    }

    /// 断る: 返事を送って閉じる
    private func reject(_ cl: Client, _ code: Int, _ msg: String?) {
        conns[ObjectIdentifier(cl.conn)] = nil
        let c = cl.conn
        c.send(content: DexVMServer.response(code, "text/plain", Data((msg ?? "").utf8), close: true), completion: .contentProcessed { _ in c.cancel() })
    }

    private func respond(_ cl: Client, _ req: DexVMHTTP.Request) {
        cl.busy += 1
        let seq = cl.nextSeq; cl.nextSeq += 1
        let q = queue
        handler(req.method, req.path, req.query, req.body) { [weak self] code, type, parts in
            let me = self
            q.async {
                guard let me else { return }
                cl.last = Date()
                // 見出しの後に中身を 1MB ずつ、前のが送れてから次を送る（step59 監査 11。37MB の部品でも、アプリが一度に持つのは 1MB ほど）
                let total = parts.reduce(0) { $0 + $1.count }
                cl.ready[seq] = [DexVMServer.head(code, type, total, close: false)] + DexVMFiles.slices(parts)
                me.pump(cl)
            }
        }
    }

    /// 次の順番の返事ができていれば送り始める（queue の上で呼ぶ）
    private func pump(_ cl: Client) {
        guard conns[ObjectIdentifier(cl.conn)] != nil else {   // もう閉じた・止めた: 送らずに数だけ戻す
            cl.busy -= cl.ready.count; cl.ready.removeAll(); return
        }
        guard !cl.sending, let pieces = cl.ready.removeValue(forKey: cl.sendSeq) else { return }
        cl.sending = true
        sendPieces(cl, pieces, 0)
    }

    /// pieces[i] から順に送る（queue の上で呼ぶ）。全部送れたら、その頼みは済み（busy を減らして次の返事へ）
    private func sendPieces(_ cl: Client, _ pieces: [Data], _ i: Int) {
        guard conns[ObjectIdentifier(cl.conn)] != nil else { cl.sending = false; cl.busy -= 1; pump(cl); return }
        guard i < pieces.count else {
            cl.sending = false; cl.busy -= 1; cl.sendSeq += 1; cl.last = Date()
            pump(cl)
            return
        }
        cl.conn.send(content: pieces[i], completion: .contentProcessed { [weak self] err in
            guard let me = self else { return }
            me.queue.async {
                if err != nil { cl.sending = false; cl.busy -= 1; me.drop(cl); me.pump(cl); return }
                cl.last = Date()
                me.sendPieces(cl, pieces, i + 1)
            }
        })
    }

    private static func head(_ code: Int, _ type: String, _ length: Int, close: Bool) -> Data {
        let reasons = [200: "OK", 400: "Bad Request", 404: "Not Found", 405: "Method Not Allowed", 408: "Request Timeout",
                       413: "Payload Too Large", 416: "Range Not Satisfiable", 431: "Request Header Fields Too Large", 501: "Not Implemented"]
        var h = "HTTP/1.1 \(code) \(reasons[code] ?? "Error")\r\nContent-Type: \(type)\r\nContent-Length: \(length)\r\nCache-Control: no-store\r\n"
        h += "Cross-Origin-Opener-Policy: same-origin\r\nCross-Origin-Embedder-Policy: require-corp\r\nCross-Origin-Resource-Policy: same-origin\r\n"
        h += close ? "Connection: close\r\n\r\n" : "Connection: keep-alive\r\n\r\n"
        return Data(h.utf8)
    }

    private static func response(_ code: Int, _ type: String, _ body: Data, close: Bool) -> Data {
        let reasons = [200: "OK", 400: "Bad Request", 404: "Not Found", 405: "Method Not Allowed", 408: "Request Timeout",
                       413: "Payload Too Large", 431: "Request Header Fields Too Large", 501: "Not Implemented"]
        var h = "HTTP/1.1 \(code) \(reasons[code] ?? "Error")\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\n"
        h += "Cross-Origin-Opener-Policy: same-origin\r\nCross-Origin-Embedder-Policy: require-corp\r\nCross-Origin-Resource-Policy: same-origin\r\n"
        h += close ? "Connection: close\r\n\r\n" : "Connection: keep-alive\r\n\r\n"
        var out = Data(h.utf8)
        out.append(body)
        return out
    }

    /// ログ用
    func statsText() -> String {
        queue.sync { "Web サーバー: 接続 \(conns.count) 本（上限 \(DexVMServer.maxConns)）・形が違うなどで断った \(rejected)・数の上限で断った \(tooMany)・止まった頼み \(timedOut)" }
    }
}
