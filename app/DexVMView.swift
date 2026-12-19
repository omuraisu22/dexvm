import SwiftUI
import UIKit
import WebKit
import AVFoundation
import UniformTypeIdentifiers

// MARK: - DexVM（Android アプリを Android なしで動かす試み）
//
// Java（Dalvik）の命令を実行する VM は WKWebView の中の WebAssembly（dexvm.wasm）で動く。
// Swift の役目は、ページ（DexVMPage.swift）と、フォルダの中の dexvm.wasm・.dex を「dexvm://app/…」で渡すことだけ。

@MainActor
final class DexVMHost: NSObject, ObservableObject {
    let webView: WKWebView
    private var folder: URL?
    private var scoped = false
    /// ネットの返事を待っている頼み（ページが止めたら消す。消えたものには返事をしない）
    private var pending: [ObjectIdentifier: WKURLSchemeTask] = [:]
    /// 止める決まり（作り終わるまで run を待たせる。作れなければページを読まない。次の実行で作り直す）
    private var rules: Task<Bool, Never>
    /// 実行の世代（動かす・フォルダを選び直すたびに 1 増える。古い実行の遅れて来た知らせは、世代が違えば捨てる。step57 監査 5）
    private var gen = 0
    /// サーバーが準備中の間に来た「準備ができたら」の頼み（同じ実行でサーバーを 2 つ作らない）
    private var serverWaiters: [@MainActor @Sendable (UInt16?, String?) -> Void] = []
    private var navGuard: DexVMNavigationGuard?
    /// スレッドあり用の Web サーバー（DexVMServer.swift）と、そこから見るフォルダ
    private var server: DexVMServer?
    private var serverFolder: DexVMFolderBox?
    /// ページの中身を動かす係（iOS の別のプロセス）が止められた時の知らせ（メモリの使いすぎなど）
    @Published var crashNote = ""
    /// ページから届いたログの写し（ページが止められても残る。「ログをコピー」で使う）
    private var appLog = ""
    private var lastStatus = ""
    private var lastMemory = ""
    private var lastVMMemory = ""
    private var runStarted = Date()
    /// Android の WebView の中身（iPad の WKWebView を重ねる。DexVMWebViews.swift）
    private(set) var webViews: DexVMWebViews?

    override init() {
        let config = WKWebViewConfiguration()
        let handler = DexVMSchemeForwarder()
        config.setURLSchemeHandler(handler, forURLScheme: "dexvm")
        // ページからの「保存して」を受け取る（SharedPreferences の中身をフォルダに書く）
        let messages = DexVMMessageForwarder()
        config.userContentController.add(messages, name: "dexvm")
        // アプリの外に出ない守り（DexVMGuard.swift）
        DexVMGuard.apply(config)
        // 動画: 画面の中で再生する（全画面に飛ばない）。アプリが自分で再生を始められるように（タップを待たない）
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // 音: 「再生」の種類にする（ふつうの「まわりの音」だと、消音のときなどページの Web Audio が鳴らない）
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        let ucc = config.userContentController
        // ページに「重ねる WebView を出せる」と知らせる（web/webview.js が見る）
        ucc.addUserScript(WKUserScript(source: "window.dexvmWebViewSupport=1;", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        rules = Task { @MainActor in await DexVMGuard.installRules(ucc) }
        webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        super.init()
        handler.target = self
        messages.target = self
        webViews = DexVMWebViews(page: webView)
        webViews?.log = { [weak self] s in self?.addLog(s) }
        let nav = DexVMNavigationGuard()
        navGuard = nav
        webView.navigationDelegate = nav
        nav.onTerminate = { [weak self] in
            guard let self else { return }
            let sec = Int(Date().timeIntervalSince(self.runStarted))
            self.webViews?.reset()
            self.appLog += "\n[dexvm] ここでページが iOS に止められました（動かし始めて \(sec) 秒。メモリ不足の可能性が高いです）\n"
            self.crashNote = "メモリ不足で止まりました（iOS がページを止めました）。右の「ログをコピー」で、止まる前までのログをコピーできます"
            // 白いままにしないで、止まったことを出す（about:blank なので外には出ない）
            self.webView.loadHTMLString("<html><body style='background:#000;color:#fff;font:16px -apple-system;padding:24px'>メモリ不足で止まりました。<br>上の「ログをコピー」でログをコピーできます。</body></html>", baseURL: nil)
        }
        if #available(iOS 16.4, *) { webView.isInspectable = DexVMGuard.inspectable }
    }

    /// 前の実行のものを全部捨てる（step57 監査 5）: 世代を進める・サーバーを止める（次は新しい番号と合言葉）・
    /// アプリの接続を全部閉じる・名前の控えを捨てる・重ねた WebView を消す・返事を待っている頼みを忘れる
    private func invalidate() {
        gen += 1
        server?.stop(); server = nil; serverFolder = nil
        serverWaiters.removeAll()
        navGuard?.allowedServer = nil
        DexVMNet.shared.reset()
        DexVMPaths.Usage.shared.forget()
        DexVMFiles.RangeFiles.shared.forget()   // 取っておいた部品のファイルを閉じる（フォルダが変わっているかもしれない）
        webViews?.reset()
        pending.removeAll()
    }

    /// フォルダを使えるようにして、中の .dex・.apk の一覧を返す
    func open(folder url: URL) -> [String] {
        // 前のフォルダで動いていた実行は止める（新しいフォルダに前の実行の接続・ファイルの頼みが混ざらないように）
        invalidate()
        webView.loadHTMLString("", baseURL: nil)
        if scoped, let old = folder { old.stopAccessingSecurityScopedResource() }
        scoped = url.startAccessingSecurityScopedResource()
        folder = url
        serverFolder?.folder = url
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return names.filter { $0.lowercased().hasSuffix(".dex") || $0.lowercased().hasSuffix(".apk") }.sorted()
    }

    /// ページから頼まれた文字を、フォルダの「名前.save.txt」に書く
    func save(name: String, text: String) {
        guard let f = folder, !name.contains("/"), !name.contains("\0"), name.hasSuffix(".save.txt"), text.utf8.count <= 64 << 20 else { return }
        let u = f.appendingPathComponent(name)
        guard !DexVMPaths.isLink(u) else { return }   // リンクはたどらない
        try? Data(text.utf8).write(to: u)
    }

    /// 本物の Android 17 の部品の置き場所（DexVMFiles.roots）
    func android17Roots() -> [URL] { folder.map { DexVMFiles.roots(in: $0) } ?? [] }

    /// 本物の Android 17 の部品があるか
    func hasAndroid17() -> Bool { !android17Roots().isEmpty }

    func hasWasm() -> Bool {
        guard let f = folder else { return false }
        return FileManager.default.fileExists(atPath: f.appendingPathComponent("dexvm.wasm").path)
    }

    /// ページから届いたログを足す（長くなりすぎたら古い方を捨てる）
    func addLog(_ s: String) {
        appLog += s
        if appLog.utf8.count > 1_200_000 { appLog = "…（前のログは省きました）\n" + String(appLog.suffix(300_000)) }
        // メモリの様子の行は、いちばん新しいものを覚えておく
        for line in s.split(separator: "\n") {
            if line.contains("[mem]") { lastVMMemory = String(line) }
            else if line.hasPrefix("[dexvm] メモリ ") { lastMemory = String(line) }
        }
    }

    func setStatus(_ s: String) { lastStatus = s }

    /// 「ログをコピー」の中身（アプリが持っている写し）
    func logForCopy() -> String {
        var t = (crashNote.isEmpty ? "" : crashNote + "\n") + "最後の状態: " + lastStatus + "\n"
        if !lastMemory.isEmpty { t += "最後のメモリの様子: " + lastMemory + "\n" }
        if !lastVMMemory.isEmpty { t += "最後の中身の様子: " + lastVMMemory + "\n" }
        return t + "\n" + appLog
    }

    func copyLog() { UIPasteboard.general.string = logForCopy() }

    func run(file: String, cls: String, real: Bool = false, jit: Bool = false, go: Bool = false) {
        invalidate()
        let myGen = gen
        crashNote = ""
        appLog = ""; lastStatus = ""; lastMemory = ""; lastVMMemory = ""; runStarted = Date()
        if !DexVMGuard.misses.isEmpty { appLog += "[dexvm] 使えなかった守りの設定: " + DexVMGuard.misses.joined(separator: "・") + "\n" }
        var c = URLComponents()
        c.scheme = "dexvm"; c.host = "app"; c.path = "/index.html"
        c.queryItems = [URLQueryItem(name: "file", value: file), URLQueryItem(name: "cls", value: cls)]
        if real { c.queryItems?.append(URLQueryItem(name: "real", value: "1")) }
        // 高速化（よく使う数と配列の計算を wasm に変える）を使う（?jit=1 と同じ）
        if jit { c.queryItems?.append(URLQueryItem(name: "jit", value: "1")) }
        // Go 版（メモリの少ない端末）としてアプリに見せる（?go=1 と同じ）
        if go { c.queryItems?.append(URLQueryItem(name: "go", value: "1")) }
        // 本物モードでフォルダに dexvm-mt.wasm があれば「スレッドあり」: アプリの中の Web サーバー（127.0.0.1）からページを出す
        if real, hasMTWasm() {
            c.queryItems?.append(URLQueryItem(name: "mt", value: "1"))
            let query = c.percentEncodedQuery ?? ""
            let fallback = c.url
            startServer { [weak self] port, token in
                guard let me = self, me.gen == myGen else { return }   // 古い実行のサーバーの知らせは使わない
                guard let port, let token else {
                    // サーバーが動かない時は、今までのページ（スレッドなし）で
                    if let u = fallback { me.loadPage(u, gen: myGen) }
                    return
                }
                guard let u = URL(string: "http://127.0.0.1:\(port)/\(token)/index.html?" + query) else { return }
                me.navGuard?.allowedServer = "http://127.0.0.1:\(port)/\(token)/"
                me.loadPage(u, gen: myGen)
            }
            return
        }
        guard let u = c.url else { return }
        loadPage(u, gen: myGen)
    }

    /// 決まりができてからページを読む。決まりが作れなければ読まない（守りなしでは動かさない）。次の実行のために作り直しておく
    private func loadPage(_ u: URL, gen myGen: Int) {
        let rules = self.rules
        Task { @MainActor [weak self] in
            let ok = await rules.value
            guard let me = self, me.gen == myGen else { return }
            if ok { me.webView.load(URLRequest(url: u)); return }
            let ucc = me.webView.configuration.userContentController
            me.rules = Task { @MainActor in await DexVMGuard.installRules(ucc) }
            me.appLog += "[dexvm] 外へ出ない決まり（WKContentRuleList）が作れなかったので、ページを読みませんでした: " + DexVMGuard.misses.joined(separator: "・") + "\n"
            me.crashNote = "守りの決まりが作れなかったので動かしませんでした。もう一度「実行」を押してください（作り直します）"
            me.webView.loadHTMLString("<html><body style='background:#000;color:#fff;font:16px -apple-system;padding:24px'>守りの決まりが作れなかったので動かしませんでした。<br>もう一度「実行」を押してください。</body></html>", baseURL: nil)
        }
    }

    func hasMTWasm() -> Bool {
        guard let f = folder else { return false }
        return FileManager.default.fileExists(atPath: f.appendingPathComponent("dexvm-mt.wasm").path)
    }

    /// Web サーバーを動かす（1 回だけ）。準備ができたら done(番号, 合言葉) を主スレッドで呼ぶ（動かなければ nil）
    func startServer(_ done: @escaping @MainActor @Sendable (UInt16?, String?) -> Void) {
        if let s = server, s.port != 0 { done(s.port, s.token); return }
        if server != nil { serverWaiters.append(done); return }   // 準備中: 2 つ目は作らない
        let myGen = gen
        let box = DexVMFolderBox()
        box.folder = folder
        serverFolder = box
        let s = DexVMServer { method, path, query, body, reply in
            if path == "/index.html" { reply(200, "text/html; charset=utf-8", [Data(DexVMPage.html.utf8)]); return }
            if path.hasPrefix("/net/"), path != "/net/export", path != "/net/fs" {
                DexVMNet.shared.handle(op: String(path.dropFirst(5)), query: query, body: body) { code, data in
                    reply(code, "text/plain; charset=x-user-defined", [data])
                }
                return
            }
            // ファイルの読み書きは、ファイルの係で（サーバーの係は止めない。通信の返事が、大きなファイルの読み込みを待たない）
            DexVMFiles.io.async {
                guard let f = box.folder else { reply(404, "text/plain", []); return }
                if path == "/net/export" {
                    let (code, msg) = DexVMFiles(folder: f).export(name: query["name"] ?? "", data: body)
                    reply(code, "text/plain; charset=utf-8", [Data(msg.utf8)])
                } else if path == "/net/fs" {
                    let (code, data) = DexVMFiles(folder: f).fs(query, body)
                    reply(code, "text/plain; charset=x-user-defined", [data])
                } else {
                    let (code, type, parts) = DexVMFiles(folder: f).serve(path)
                    reply(code, type, parts)
                }
            }
        }
        server = s
        serverWaiters = [done]
        let token = s.token
        s.start { [weak self] port, err in
            let me = self
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let me, me.gen == myGen else { s.stop(); return }   // 実行し直した後に準備ができた: 使わない
                    if let err { me.appLog += "[dexvm] Web サーバーが動きません: \(err)\n" }
                    let waiters = me.serverWaiters; me.serverWaiters.removeAll()
                    for w in waiters { w(port, port == nil ? nil : token) }
                }
            }
        }
    }

    func start(_ task: WKURLSchemeTask) {
        let url = task.request.url
        let path = url?.path ?? ""
        func respond(_ data: Data, _ type: String, _ code: Int = 200) {
            let resp = HTTPURLResponse(url: url ?? URL(string: "dexvm://app/")!, statusCode: code, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": type, "Content-Length": "\(data.count)",
                                                      "Access-Control-Allow-Origin": "*"])!
            task.didReceive(resp)
            if !data.isEmpty { task.didReceive(data) }
            task.didFinish()
        }
        if path == "/index.html" {
            respond(Data(DexVMPage.html.utf8), "text/html; charset=utf-8")
            return
        }
        // 中身を変える頼み（/net/…）は POST だけ（GET で消したり送ったりできないように。step57 監査 3）
        if path.hasPrefix("/net/"), (task.request.httpMethod ?? "GET").uppercased() != "POST" {
            respond(Data("POST だけ受けます".utf8), "text/plain; charset=utf-8", 405)
            return
        }
        if path.hasPrefix("/net/"), path != "/net/export", path != "/net/fs" {
            startNet(task, op: String(path.dropFirst(5)))
            return
        }
        if !path.hasPrefix("/net/") { guard (task.request.httpMethod ?? "GET").uppercased() == "GET" else { respond(Data(), "text/plain", 405); return } }
        guard let folder else { respond(Data(), "text/plain", 404); return }
        // ファイルの読み書きは、ファイルの係で（step59 監査 11: 前はアプリの主スレッドで読んでいたので、大きな部品を読む間は画面が止まっていた）。
        // 返事は主スレッドで返す。その前にページが頼みをやめていたら（stopTask）、何も返さない（やめた頼みに返すとアプリが落ちる）
        let id = ObjectIdentifier(task)
        pending[id] = task
        var query: [String: String] = [:]
        if let u = url, let c = URLComponents(url: u, resolvingAgainstBaseURL: false) { for item in c.queryItems ?? [] { query[item.name] = item.value ?? "" } }
        let q = query
        let body = path.hasPrefix("/net/") ? Self.body(of: task) : Data()
        let host = self
        DexVMFiles.io.async {
            let files = DexVMFiles(folder: folder)
            let out: (Int, String, [Data])
            if path == "/net/export" {
                let (code, msg) = files.export(name: q["name"] ?? "", data: body)
                out = (code, "text/plain; charset=utf-8", [Data(msg.utf8)])
            } else if path == "/net/fs" {
                let (code, data) = files.fs(q, body)
                out = (code, "text/plain; charset=x-user-defined", [data])
            } else {
                out = files.serve(path)
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { host.finishFile(id, out.0, out.1, out.2) }
            }
        }
    }
}

extension DexVMHost {
    /// インターネットの頼み（DexVMNet.swift）。返事はあとで来るので、それまで task を覚えておく
    func startNet(_ task: WKURLSchemeTask, op: String) {
        let id = ObjectIdentifier(task)
        pending[id] = task
        var q: [String: String] = [:]
        if let u = task.request.url, let c = URLComponents(url: u, resolvingAgainstBaseURL: false) {
            for item in c.queryItems ?? [] { q[item.name] = (item.value ?? "").replacingOccurrences(of: "+", with: " ") }
        }
        let body = Self.body(of: task)
        let host = self
        DexVMNet.shared.handle(op: op, query: q, body: body) { code, data in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { host.finishNet(id, code, data) }
            }
        }
    }

    func stopTask(_ task: WKURLSchemeTask) { pending[ObjectIdentifier(task)] = nil }

    /// ファイルの返事（分かれた中身を 1MB ずつ渡す。Content-Length は合計）
    fileprivate func finishFile(_ id: ObjectIdentifier, _ code: Int, _ type: String, _ parts: [Data]) {
        guard let task = pending.removeValue(forKey: id) else { return }
        let total = parts.reduce(0) { $0 + $1.count }
        let resp = HTTPURLResponse(url: task.request.url ?? URL(string: "dexvm://app/")!, statusCode: code, httpVersion: "HTTP/1.1",
                                   headerFields: ["Content-Type": type, "Content-Length": "\(total)", "Access-Control-Allow-Origin": "*"])!
        task.didReceive(resp)
        for d in DexVMFiles.slices(parts) { task.didReceive(d) }
        task.didFinish()
    }

    private func finishNet(_ id: ObjectIdentifier, _ code: Int, _ data: Data) {
        guard let task = pending.removeValue(forKey: id), let url = task.request.url else { return }
        let resp = HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1",
                                   headerFields: ["Content-Type": "text/plain; charset=x-user-defined",
                                                  "Content-Length": "\(data.count)", "Cache-Control": "no-store"])!
        task.didReceive(resp)
        if !data.isEmpty { task.didReceive(data) }
        task.didFinish()
    }

    static func body(of task: WKURLSchemeTask) -> Data {
        if let b = task.request.httpBody { return b }
        guard let stream = task.request.httpBodyStream else { return Data() }
        var d = Data()
        stream.open()
        var buf = [UInt8](repeating: 0, count: 65536)
        while true {
            let n = stream.read(&buf, maxLength: buf.count)
            if n <= 0 { break }
            d.append(buf, count: n)
        }
        stream.close()
        return d
    }
}

/// サーバーの裏のキューから見るフォルダ（フォルダを選び直したら変わる）
final class DexVMFolderBox: @unchecked Sendable {
    private let lock = NSLock()
    private var f: URL?
    var folder: URL? {
        get { lock.lock(); defer { lock.unlock() }; return f }
        set { lock.lock(); f = newValue; lock.unlock() }
    }
}

/// フォルダの中のファイルを返す（dexvm:// と Web サーバーの両方で使う。どのスレッドからでもよい）
struct DexVMFiles: Sendable {
    let folder: URL

    /// 本物の Android 17 の部品の置き場所: フォルダの中の「android17」で始まる名前のフォルダ全部
    /// （zip を 4 つ開くと「android17」「android17 2」… のように分かれるので、まとめなくても全部の中を探す）
    static func roots(in f: URL) -> [URL] {
        let fm = FileManager.default
        let names = ((try? fm.contentsOfDirectory(atPath: f.path)) ?? []).filter { $0.lowercased().hasPrefix("android17") }.sorted()
        return names.compactMap { n -> URL? in
            let u = f.appendingPathComponent(n)
            var dir: ObjCBool = false
            guard fm.fileExists(atPath: u.path, isDirectory: &dir), dir.boolValue else { return nil }
            // 開いた時に「android17 2/android17/…」と 1 段深くなった場合も使う
            let inner = u.appendingPathComponent("android17")
            var d2: ObjCBool = false
            if fm.fileExists(atPath: inner.path, isDirectory: &d2), d2.boolValue { return inner }
            return u
        }
    }

    /// 失敗の状態コード（Java の側は 200 かどうかだけ見る。ログに出る文には実際の場所を入れない）
    static func code(_ e: Error) -> Int {
        switch e as? DexVMPaths.Failure {
        case .badPath?: return 400
        case .outside?, .link?, .root?: return 403
        case .tooBig?: return 413
        case .full?: return 507
        case nil: return 500
        }
    }
    static func fail(_ e: Error) -> (Int, Data) { (code(e), Data(DexVMPaths.message(e).utf8)) }

    /// リンクをたどらずに開く（確かめた後で途中がリンクに変えられても、最後の段のリンクは開かない）
    static func openNoFollow(_ u: URL, write: Bool) throws -> FileHandle {
        let flags = write ? (O_WRONLY | O_CREAT | O_NOFOLLOW) : (O_RDONLY | O_NOFOLLOW)
        let fd = u.withUnsafeFileSystemRepresentation { p in p.map { open($0, flags, 0o644) } ?? -1 }
        guard fd >= 0 else {
            if errno == ELOOP { throw DexVMPaths.Failure.link }
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }

    /// Android の共有ストレージ（Download など）に保存されたファイルを、選んだフォルダの「DexVM ダウンロード」に書く（「ファイル」アプリで見える）。
    /// name は共有ストレージの中の場所（例: Download/動画.mp4）。同じ名前は上書きする
    /// step57: 場所はリンクをたどらずに確かめる・1 ファイルと合計の上限・iPad の空きを守る・失敗の文に実際の場所を入れない
    func export(name: String, data: Data) -> (Int, String) {
        let root = folder.appendingPathComponent("DexVM ダウンロード", isDirectory: true)
        do {
            let dest = try DexVMPaths.resolve(root: root, rel: name)
            guard dest != root, !name.isEmpty else { throw DexVMPaths.Failure.root }
            let old = DexVMPaths.size(dest)
            if old == -1 { return (409, "同じ名前のフォルダがあります") }
            try DexVMPaths.checkGrow(root: root, oldSize: old ?? 0, newSize: data.count, freeSpace: DexVMPaths.freeSpace(folder))
            try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
            _ = try DexVMPaths.resolve(root: root, rel: name)   // 作ったフォルダの途中にリンクが無いか、もう一度
            try data.write(to: dest, options: .atomic)
            DexVMPaths.Usage.shared.add(root, data.count - (old ?? 0))
            return (200, "")
        } catch {
            return (DexVMFiles.code(error), DexVMPaths.message(error))
        }
    }

    /// アプリのファイル（DexVM の FileTable・HostFS）: 選んだフォルダの「DexVM アプリのデータ」（root=app）と
    /// 「DexVM ダウンロード」（root=shared）の中を読み書きする。p・p2 は場所を UTF-8 の 16 進にしたもの
    /// op: ls（下の段も全部。"d\t場所" か "f\t場所\t大きさ\t変えた時刻ms"）・read（off・len）・write（off に書き、size があればその大きさに）・
    ///     put（まるごと置き換え）・rm・mkdir・mv（root2・p2 へ。同じ名前のファイルはファイルでだけ置き換え）
    /// step57（監査 6）: 毎回、場所をリンクをたどらずに確かめる（DexVMPaths.resolve）。置き場所そのものは消す・置き換える・動かすができない。
    /// 1 ファイル 2GB・置き場所の合計 8GB・iPad の空き 1GB を残す。失敗の文に実際の場所を入れない
    func fs(_ q: [String: String], _ body: Data) -> (Int, Data) {
        let fm = FileManager.default
        func base(_ r: String?) -> URL? {
            switch r { case "app": return folder.appendingPathComponent("DexVM アプリのデータ", isDirectory: true)
                       case "shared": return folder.appendingPathComponent("DexVM ダウンロード", isDirectory: true)
                       default: return nil }
        }
        func unhex(_ s: String?) -> String? {
            guard let s, s.count % 2 == 0 else { return nil }
            var b = [UInt8](); b.reserveCapacity(s.count / 2)
            var i = s.startIndex
            while i < s.endIndex { let j = s.index(i, offsetBy: 2); guard let v = UInt8(s[i..<j], radix: 16) else { return nil }; b.append(v); i = j }
            return String(decoding: b, as: UTF8.self)
        }
        guard let root = base(q["root"]), let rel = unhex(q["p"]) else { return DexVMFiles.fail(DexVMPaths.Failure.badPath) }
        do {
            let u = try DexVMPaths.resolve(root: root, rel: rel)
            let isRoot = rel.isEmpty
            switch q["op"] ?? "" {
            case "ls":
                var lines: [String] = []
                // iPad では列挙の場所に /private が付くことがあるので、付けない形にそろえて比べる
                func plain(_ u: URL) -> String { let p = u.standardizedFileURL.path; return p.hasPrefix("/private/var/") ? String(p.dropFirst(8)) : p }
                let rootPath = plain(root)
                let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
                if DexVMPaths.size(u) == -1, let en = fm.enumerator(at: u, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) {
                    for case let f as URL in en {
                        let v = try? f.resourceValues(forKeys: Set(keys))
                        if v?.isSymbolicLink == true { en.skipDescendants(); continue }   // リンクは見せない（たどらない）
                        let full = plain(f)
                        guard full.hasPrefix(rootPath + "/") else { continue }
                        let rel = String(full.dropFirst(rootPath.count + 1))
                        if v?.isDirectory == true { lines.append("d\t" + rel) }
                        else {
                            let ms = Int64((v?.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1000)
                            lines.append("f\t\(rel)\t\(v?.fileSize ?? 0)\t\(ms)")
                        }
                    }
                }
                return (200, Data(lines.joined(separator: "\n").utf8))
            case "read":
                guard let off = UInt64(q["off"] ?? "0"), let len = Int(q["len"] ?? "0"), len >= 0, len <= 64 << 20 else { throw DexVMPaths.Failure.badPath }
                guard let sz = DexVMPaths.size(u) else { return (404, Data()) }
                guard sz >= 0 else { return (409, Data("フォルダは読めません".utf8)) }
                let h = try DexVMFiles.openNoFollow(u, write: false)
                defer { try? h.close() }
                try h.seek(toOffset: off)
                return (200, try h.read(upToCount: len) ?? Data())
            case "write":
                guard !isRoot else { throw DexVMPaths.Failure.root }
                guard let off = Int(q["off"] ?? "0"), off >= 0, off <= DexVMPaths.maxFile else { throw DexVMPaths.Failure.badPath }
                var size: Int?
                if let s = q["size"] { guard let n = Int(s), n >= 0 else { throw DexVMPaths.Failure.badPath }; size = n }
                let old = DexVMPaths.size(u)
                if old == -1 { return (409, Data("同じ名前のフォルダがあります".utf8)) }
                let oldN = old ?? 0
                let newN = size ?? max(oldN, body.isEmpty ? oldN : off + body.count)
                try DexVMPaths.checkGrow(root: root, oldSize: oldN, newSize: max(newN, body.isEmpty ? 0 : off + body.count), freeSpace: DexVMPaths.freeSpace(folder))
                try fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
                _ = try DexVMPaths.resolve(root: root, rel: rel)
                let h = try DexVMFiles.openNoFollow(u, write: true)
                defer { try? h.close() }
                if !body.isEmpty { try h.seek(toOffset: UInt64(off)); try h.write(contentsOf: body) }
                if let n = size { try h.truncate(atOffset: UInt64(n)) }
                DexVMPaths.Usage.shared.add(root, (DexVMPaths.size(u) ?? oldN) - oldN)
                return (200, Data())
            case "put":
                guard !isRoot else { throw DexVMPaths.Failure.root }
                let old = DexVMPaths.size(u)
                if old == -1 { return (409, Data("同じ名前のフォルダがあります".utf8)) }
                try DexVMPaths.checkGrow(root: root, oldSize: old ?? 0, newSize: body.count, freeSpace: DexVMPaths.freeSpace(folder))
                try fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
                _ = try DexVMPaths.resolve(root: root, rel: rel)
                try body.write(to: u, options: .atomic)
                DexVMPaths.Usage.shared.add(root, body.count - (old ?? 0))
                return (200, Data())
            case "rm":
                guard !isRoot else { throw DexVMPaths.Failure.root }
                guard let sz = DexVMPaths.size(u) else { return (404, Data()) }
                if sz == -1, !((try? fm.contentsOfDirectory(atPath: u.path)) ?? []).filter({ !$0.hasPrefix(".") }).isEmpty { return (409, Data()) }
                try fm.removeItem(at: u)
                if sz > 0 { DexVMPaths.Usage.shared.add(root, -sz) }
                return (200, Data())
            case "mkdir":
                if DexVMPaths.size(u).map({ $0 >= 0 }) == true { return (409, Data("同じ名前のファイルがあります".utf8)) }
                try fm.createDirectory(at: u, withIntermediateDirectories: true)
                _ = try DexVMPaths.resolve(root: root, rel: rel)
                return (200, Data())
            case "mv":
                guard !isRoot else { throw DexVMPaths.Failure.root }
                guard let root2 = base(q["root2"]), let rel2 = unhex(q["p2"]) else { throw DexVMPaths.Failure.badPath }
                guard !rel2.isEmpty else { throw DexVMPaths.Failure.root }
                let t = try DexVMPaths.resolve(root: root2, rel: rel2)
                guard let src = DexVMPaths.size(u) else { return (404, Data()) }
                if t == u { return (200, Data()) }
                // フォルダを自分の中へは動かせない
                if src == -1, t.standardizedFileURL.path.hasPrefix(u.standardizedFileURL.path + "/") { throw DexVMPaths.Failure.badPath }
                let dst = DexVMPaths.size(t)
                // 置き換えは「ファイルをファイルで」だけ（フォルダを消して置き換えることはしない）
                if let d = dst, d == -1 || src == -1 { return (409, Data("同じ名前のものがあり、置き換えられません".utf8)) }
                let crossing = root2.standardizedFileURL.path != root.standardizedFileURL.path
                if crossing, src >= 0 { try DexVMPaths.checkGrow(root: root2, oldSize: dst ?? 0, newSize: src, freeSpace: nil) }
                try fm.createDirectory(at: t.deletingLastPathComponent(), withIntermediateDirectories: true)
                _ = try DexVMPaths.resolve(root: root2, rel: rel2)
                if let d = dst {
                    try fm.removeItem(at: t)
                    DexVMPaths.Usage.shared.add(root2, -d)
                }
                try fm.moveItem(at: u, to: t)
                if crossing {
                    if src >= 0 { DexVMPaths.Usage.shared.add(root, -src); DexVMPaths.Usage.shared.add(root2, src) }
                    else { DexVMPaths.Usage.shared.forget() }   // フォルダごと: 次に使う時に数え直す
                }
                return (200, Data())
            default:
                throw DexVMPaths.Failure.badPath
            }
        } catch {
            return DexVMFiles.fail(error)
        }
    }

    /// ファイルを読む・書く係（step59 監査 11）。アプリの主スレッド（画面）と Web サーバーの通信の係を、ファイルの読み書きで止めない。
    /// 1 本だけで順番に動く（同じファイルへの書き込みが入れ違わない）
    static let io = DispatchQueue(label: "dexvm-files", qos: .userInitiated)

    /// /sysr/（端末の部品の一部を読む）で開いたファイルを少しだけ取っておく（step59 監査 7）。
    /// 前は 64KB を読むたびにフォルダを探して開き直していた（大きな dex を使う所だけ読むので、何百回も来る）。
    /// ・4 個まで。古いものから閉じる
    /// ・使う前に、その場所のファイルが開いた時と同じもの（inode・大きさ）か確かめる。置き換えられていたら開き直す（古い中身を返さない）
    /// ・中身は取っておかない（同じ所を何度も読むのはページの側が覚えている。アプリの側でも持つとメモリを二重に使う）
    final class RangeFiles: @unchecked Sendable {
        static let shared = RangeFiles()
        private let lock = NSLock()
        private struct Entry { let path: String; let h: FileHandle; let dev: UInt64; let ino: UInt64; let size: Int64; var used: UInt64 }
        private var list: [Entry] = []
        private var tick: UInt64 = 0
        private(set) var opened = 0, reused = 0
        static let keep = 4

        private static func ident(_ st: stat) -> (UInt64, UInt64, Int64) { (UInt64(st.st_dev), UInt64(st.st_ino), Int64(st.st_size)) }

        /// path のファイルの off から len バイト（足りなければ nil）
        func read(_ path: String, _ off: Int, _ len: Int) -> Data? {
            var now = stat()
            guard stat(path, &now) == 0, (now.st_mode & S_IFMT) == S_IFREG else { return nil }
            let (dev, ino, size) = RangeFiles.ident(now)
            lock.lock()
            tick += 1
            var h: FileHandle?
            if let i = list.firstIndex(where: { $0.path == path }) {
                if list[i].dev == dev && list[i].ino == ino && list[i].size == size { list[i].used = tick; h = list[i].h; reused += 1 }
                else { try? list[i].h.close(); list.remove(at: i) }
            }
            lock.unlock()
            if h == nil {
                guard let nh = FileHandle(forReadingAtPath: path) else { return nil }
                var st2 = stat()
                guard fstat(nh.fileDescriptor, &st2) == 0, RangeFiles.ident(st2) == (dev, ino, size) else { try? nh.close(); return nil }
                lock.lock()
                opened += 1
                list.append(Entry(path: path, h: nh, dev: dev, ino: ino, size: size, used: tick))
                if list.count > RangeFiles.keep, let i = list.indices.min(by: { list[$0].used < list[$1].used }) {
                    let old = list.remove(at: i)
                    if old.h !== nh { try? old.h.close() }
                }
                lock.unlock()
                h = nh
            }
            // 場所を指定して読む（pread）。同じ FileHandle を別の所から同時に使っても場所がずれない
            guard let fh = h, off >= 0, len >= 0, Int64(off) + Int64(len) <= size else { return nil }
            var d = Data(count: len)
            let got = d.withUnsafeMutableBytes { b -> Int in
                guard let base = b.baseAddress else { return 0 }
                var done = 0
                while done < len {
                    let r = pread(fh.fileDescriptor, base + done, len - done, off_t(off + done))
                    if r <= 0 { break }
                    done += r
                }
                return done
            }
            return got == len ? d : nil
        }
        /// 閉じる（実行し直した時・フォルダを選び直した時）
        func forget() {
            lock.lock(); let l = list; list.removeAll(); lock.unlock()
            for e in l { try? e.h.close() }
        }
    }

    /// (状態コード, 種類, 中身)。中身はいくつかに分かれていてよい（続けて送る。大きなファイルを 1 つにつなぎ直して写さないため）
    func serve(_ path: String) -> (Int, String, [Data]) {
        // 端末のファイルの一部: /sysr/<場所>/<長さ>/<端末の場所>（先頭に 0x01。大きな framework-res.apk を使う所だけ読む）
        if path.hasPrefix("/sysr/") {
            let rest = path.dropFirst(6).split(separator: "/", maxSplits: 2, omittingEmptySubsequences: false)
            guard rest.count == 3, let off = Int(rest[0]), let len = Int(rest[1]), off >= 0, len >= 0, len <= 64 << 20 else { return (400, "text/plain", []) }
            let parts = rest[2].split(separator: "/")
            guard !parts.contains(where: { $0 == ".." || $0 == "." }) else { return (404, "text/plain", []) }
            let fm = FileManager.default
            let cands = DexVMFiles.roots(in: folder).map { root in parts.reduce(root) { $0.appendingPathComponent(String($1)) } }
            guard let f = cands.first(where: { fm.fileExists(atPath: $0.path) }) else { return (404, "text/plain", []) }
            guard let d = RangeFiles.shared.read(f.path, off, len) else { return (416, "text/plain", []) }
            return (200, "application/octet-stream", [Data([1]), d])
        }
        // 本物の Android 17 の部品: /sys/<端末の場所>（そのまま）・/sysx/…（先頭に 0x01。同期 XHR 用）・/sysls/…（フォルダの中身）
        for kind in ["/sysls/", "/sysx/", "/sys/"] where path.hasPrefix(kind) {
            let dev = String(path.dropFirst(kind.count))
            let parts = dev.split(separator: "/")
            guard !parts.contains(where: { $0 == ".." || $0 == "." }) else { return (404, "text/plain", []) }
            let fm = FileManager.default
            let cands = DexVMFiles.roots(in: folder).map { root in parts.reduce(root) { $0.appendingPathComponent(String($1)) } }
            if kind == "/sysls/" {
                var seen = Set<String>(), lines: [String] = []
                for f in cands {
                    for n in ((try? fm.contentsOfDirectory(atPath: f.path)) ?? []).sorted() where !seen.contains(n) {
                        let a = try? fm.attributesOfItem(atPath: f.appendingPathComponent(n).path)
                        if (a?[.type] as? FileAttributeType) == .typeRegular, let size = a?[.size] as? NSNumber {
                            seen.insert(n); lines.append("\(n)\t\(size.intValue)")
                        }
                    }
                }
                return (200, "text/plain; charset=utf-8", [Data(lines.joined(separator: "\n").utf8)])
            }
            // ファイルの中身は写さずに「対応付け」（mappedIfSafe）で持つ。送る時に少しずつ読まれる
            guard let f = cands.first(where: { fm.fileExists(atPath: $0.path) }),
                  let data = try? Data(contentsOf: f, options: .mappedIfSafe) else { return (404, "text/plain", []) }
            if kind == "/sysx/" { return (200, "application/octet-stream", [Data([1]), data]) }
            return (200, f.pathExtension == "ttf" || f.pathExtension == "otf" ? "font/ttf" : "application/octet-stream", [data])
        }
        var file: URL?
        if path == "/dexvm.wasm" || path == "/dexvm-mt.wasm" {
            file = folder.appendingPathComponent(String(path.dropFirst()))
        } else if path.hasPrefix("/file/") {
            let name = String(path.dropFirst(6)).removingPercentEncoding ?? ""
            if !name.isEmpty, !name.contains("/"), name != ".", name != "..", !name.contains("\0") {
                let u = folder.appendingPathComponent(name)
                if !DexVMPaths.isLink(u) { file = u }   // リンクはたどらない
            }
        }
        guard let f = file, let data = try? Data(contentsOf: f, options: .mappedIfSafe) else { return (404, "text/plain", []) }
        return (200, path.hasSuffix(".wasm") ? "application/wasm" : "application/octet-stream", [data])
    }

    /// 送る時の 1 回分（1MB）に分ける（対応付けたファイルは、分けた分だけがメモリに読まれる）
    static func slices(_ parts: [Data], size: Int = 1 << 20) -> [Data] {
        var out: [Data] = []
        for p in parts where !p.isEmpty {
            var i = p.startIndex
            while i < p.endIndex {
                let j = min(p.endIndex, i + size)
                out.append(p.subdata(in: i..<j))
                i = j
            }
        }
        return out
    }
}

final class DexVMSchemeForwarder: NSObject, WKURLSchemeHandler {
    weak var target: DexVMHost?
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        MainActor.assumeIsolated { target?.start(task) }
    }
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        MainActor.assumeIsolated { target?.stopTask(task) }
    }
}

/// ページの移動は dexvm:// だけ（tel:・mailto:・http などで、ほかのアプリやふつうのネットへ出ない）
@MainActor
final class DexVMNavigationGuard: NSObject, WKNavigationDelegate {
    /// 今の実行のサーバーの場所（"http://127.0.0.1:番号/合言葉/"）。これ以外の http には移動しない（step57）
    var allowedServer: String?
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        let url = navigationAction.request.url
        let scheme = url?.scheme?.lowercased() ?? ""
        if scheme == "http" {   // アプリの中の Web サーバー（スレッドあり）: 今の実行の番号と合言葉の下だけ
            guard let a = allowedServer, let s = url?.absoluteString, s.hasPrefix(a) else { return .cancel }
            return .allow
        }
        return ["dexvm", "about", "blob", "data"].contains(scheme) ? .allow : .cancel
    }
    var onTerminate: (@MainActor () -> Void)?
    /// ページのプロセスが止まった（クラッシュ・メモリ不足で iOS に止められた）
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        onTerminate?()
    }
}

final class DexVMMessageForwarder: NSObject, WKScriptMessageHandler {
    weak var target: DexVMHost?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            guard let body = message.body as? [String: Any] else { return }
            if let s = body["log"] as? String { target?.addLog(s); return }
            if let s = body["status"] as? String { target?.setStatus(s); return }
            if let w = body["wv"] as? [String: Any] { target?.webViews?.handle(w); return }
            guard let name = body["save"] as? String, let text = body["data"] as? String else { return }
            target?.save(name: name, text: text)
        }
    }
}

struct DexVMWebBox: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct DexVMView: View {
    @StateObject private var host = DexVMHost()
    @State private var showPicker = false
    @State private var folderName = "未選択"
    @State private var dexFiles: [String] = []
    @State private var selected = ""
    @State private var className = ""
    @State private var message = "dexvm.wasm・ライブラリ（.jar 3 つ）と .dex・.apk の入ったフォルダを選んでください"
    @State private var real = false
    @State private var hasReal = false
    @State private var copied = false
    /// Go 版（メモリの少ない端末）としてアプリに見せるか。次に開いた時も覚えておく
    @AppStorage("dexvm.goEdition") private var goEdition = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("フォルダを選ぶ") { showPicker = true }
                    .fileImporter(isPresented: $showPicker, allowedContentTypes: [.folder]) { result in
                        if case .success(let url) = result {
                            folderName = url.lastPathComponent
                            dexFiles = host.open(folder: url)
                            selected = dexFiles.first ?? ""
                            message = host.hasWasm() ? "\(dexFiles.count) 個の .dex・.apk があります"
                                                     : "このフォルダに dexvm.wasm がありません"
                            hasReal = host.hasAndroid17()
                            real = hasReal
                        }
                    }
                Text(folderName).font(.caption).lineLimit(1)
                Spacer()
            }
            HStack {
                Picker("ファイル", selection: $selected) {
                    ForEach(dexFiles, id: \.self) { Text($0).tag($0) }
                }
                .disabled(dexFiles.isEmpty)
                TextField("クラス名（.dex のとき。空なら main を探す）", text: $className)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if hasReal {
                    VStack(alignment: .trailing, spacing: 4) {
                        Toggle("本物の Android 17", isOn: $real)
                            .fixedSize()
                        Toggle("Go 版（メモリ少なめ）", isOn: $goEdition)
                            .fixedSize()
                    }
                }
                VStack(spacing: 4) {
                    Button("JIT で実行") { host.run(file: selected, cls: className, real: real && selected.lowercased().hasSuffix(".apk"), jit: true, go: goEdition) }
                        .buttonStyle(.bordered)
                        .disabled(selected.isEmpty || !host.hasWasm())
                    Button("実行") { host.run(file: selected, cls: className, real: real && selected.lowercased().hasSuffix(".apk"), go: goEdition) }
                        .buttonStyle(.borderedProminent)
                        .disabled(selected.isEmpty || !host.hasWasm())
                }
                .fixedSize()
            }
            Text(message).font(.caption2).foregroundStyle(.secondary)
            if !host.crashNote.isEmpty {
                HStack {
                    Text(host.crashNote).font(.caption).foregroundStyle(.red)
                    Spacer()
                    Button(copied ? "コピーしました" : "ログをコピー") {
                        host.copyLog(); copied = true
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 1_500_000_000)
                            copied = false
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
            DexVMWebBox(webView: host.webView)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding()
    }
}
