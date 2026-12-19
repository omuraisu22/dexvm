import UIKit
import WebKit

// MARK: - Android の WebView の中身（iPad の本物の WKWebView を、ページの上の WebView の場所に重ねる）
//
// Java（sysjar の dexvm/sys/webview）→ ページ（web/webview.js）→ ここ、と頼みが来る（{wv: {op, id, text, a, b, …}}）。
// ここからの知らせは、ページの window.dexWVEvent に渡す（ページが溜めて、Java が取りに来る）。
// 重ねた WKWebView はいつもページの一番上に出る（ダイアログが前に出た時は、Java が隠して写真を描く）。
// アプリの WebView はふつうのインターネットに出る。家の中の機器（127.0.0.1・192.168.… など）には出ない（下の決まり）。
// tel:・mailto: などでほかのアプリは開かない。Cookie などは動かしている間だけ持つ（アプリを動かし直すと消える）。
//
// step57（監査 4）家の中の機器へ出ない守りは「閉じる側に倒す」:
//  ・守りの決まり（WKContentRuleList）ができるまで WebView を作らない・読まない（頼みは溜めておき、できたら続ける）。
//    作れなかったら、溜めた WebView には「開けません」を返し、少し待って作り直す（決まりなしでは開かない）
//  ・アプリの読み込み・移動・新しい窓は、文字ではなく読み取った host で確かめる（DexVMLocal.blocked。
//    user@・localhost の別名・127.1 や 0x7f.1 のような数の書き方・100.64.0.0/10 も止める）
//  ・ただし止められるのは「文字と host で分かる LAN だけ」。公開の名前が DNS で家の中のアドレスを指す場合
//    （DNS rebinding など）は、WebKit が自分で名前を引くので、ここでは止められない
//  ・WebRTC・WebTransport・位置情報・カメラ/マイクは切る・断る（DexVMGuard.applyOverlay）

@MainActor
final class DexVMWebViews: NSObject {
    private weak var page: WKWebView?
    private var items: [Int: Item] = [:]
    /// JS や移動の問い合わせの答えを待っているもの（番号 → 続き）
    private var waiting: [Int64: CheckedContinuation<String, Never>] = [:]
    private var waitingView: [Int64: Int] = [:]
    private var nextToken: Int64 = 1
    private var outbox: [[String]] = []
    private var flushing = false
    private var store = WKWebsiteDataStore.nonPersistent()
    private var rules: WKContentRuleList?
    /// 決まりを作っている途中か（その間の頼みは held に溜める）
    private var compiling = false
    private var held: [[String: Any]] = []
    /// アプリのログへ（DexVMHost.addLog）
    var log: (@MainActor (String) -> Void)?

    final class Item {
        let id: Int
        let web: WKWebView
        let clip: UIView
        var objects: [String: [String]] = [:]
        var askNav = false
        var js = false
        var appLoad = false
        var observers: [NSKeyValueObservation] = []
        init(id: Int, web: WKWebView, clip: UIView) { self.id = id; self.web = web; self.clip = clip }
    }

    init(page: WKWebView) {
        self.page = page
        super.init()
        compileRules()
    }

    // 家の中の機器へ出ない決まり（名前で分かるものだけ。正規表現に「または」や {n} が無いので 1 つずつ）
    // base は step56 までの決まり（iPad で動いていたもの）。more は step57 で足したもの
    static let basePatterns = ["^[a-z]+://localhost[:/]", "^[a-z]+://127\\.", "^[a-z]+://10\\.", "^[a-z]+://192\\.168\\.",
                               "^[a-z]+://172\\.1[6-9]\\.", "^[a-z]+://172\\.2[0-9]\\.", "^[a-z]+://172\\.3[01]\\.",
                               "^[a-z]+://169\\.254\\.", "^[a-z]+://0\\.", "^[a-z]+://\\[", "^[a-z]+://[^/:]*\\.local[:/]"]
    static let morePatterns = [
        "^[a-z]+://[^/?#]*@",                                   // user@host（user@ の後ろが本当の行き先。ふつうのページでは使わない）
        "^[a-z]+://100\\.6[4-9]\\.", "^[a-z]+://100\\.[7-9][0-9]\\.", "^[a-z]+://100\\.1[01][0-9]\\.", "^[a-z]+://100\\.12[0-7]\\.",   // 100.64.0.0/10
        "^[a-z]+://localhost\\.[:/]", "^[a-z]+://[^/:?#]*\\.localhost\\.?[:/]",
        "^[a-z]+://[^/:?#]*\\.local\\.[:/]", "^[a-z]+://[^/:?#]*\\.home\\.arpa\\.?[:/]",
        "^[a-z]+://[^/:?#]*\\.internal\\.?[:/]", "^[a-z]+://[^/:?#]*\\.lan\\.?[:/]",
        "^[a-z]+://[^/:.?#]+[:/]",                              // 点の無い名前（router など）
        "^[a-z]+://[0-9]+[:/]", "^[a-z]+://0x", "^[a-z]+://0[0-9]",   // 2130706433・0x7f.1・0177.0.0.1 の書き方
    ]
    static func rulesJSON(_ pats: [String]) -> String {
        "[" + pats.map { "{\"trigger\":{\"url-filter\":\"\($0.replacingOccurrences(of: "\\", with: "\\\\"))\"},\"action\":{\"type\":\"block\"}}" }.joined(separator: ",") + "]"
    }

    /// 決まりを作る。全部で作れなければ step56 までの決まりだけで作る。それも作れなければ WebView は開かない（2 秒後に作り直す）
    private func compileRules(full: Bool = true) {
        guard rules == nil else { return }
        compiling = true
        let pats = full ? DexVMWebViews.basePatterns + DexVMWebViews.morePatterns : DexVMWebViews.basePatterns
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: full ? "dexvm-webview-local2" : "dexvm-webview-local",
                                                                encodedContentRuleList: DexVMWebViews.rulesJSON(pats)) { [weak self] list, err in
            let me = self
            MainActor.assumeIsolated {
                guard let me else { return }
                if let list {
                    me.rules = list
                    me.compiling = false
                    if !full { me.log?("[webview] 足した守りの決まりが作れなかったので、前の決まり（step56 まで）だけで WebView を開きます\n") }
                    // 溜めていた頼みを順に続ける
                    let h = me.held; me.held.removeAll()
                    for m in h { me.handle(m) }
                    return
                }
                me.log?("[webview] 守りの決まりが作れませんでした（\(full ? "全部" : "前の決まり")）: \(err.map { "\($0)" } ?? "?")\n")
                if full { me.compileRules(full: false); return }
                // 決まりなしでは開かない: 溜めていた WebView には「開けません」を返す
                me.compiling = false
                let h = me.held; me.held.removeAll()
                for m in h where (m["op"] as? NSNumber)?.intValue == 101 {
                    let id = (m["id"] as? NSNumber)?.intValue ?? 0
                    me.send(["error", String(id), "", "-1", "WebView の守りの決まりが作れなかったので開きません", "1"])
                }
                Task { @MainActor [weak me] in
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    me?.compileRules()
                }
            }
        }
    }

    /// 動かし直す時・ページが止まった時: 全部消す
    func reset() {
        for (_, it) in items { drop(it) }
        items.removeAll()
        for (_, c) in waiting { c.resume(returning: "!err") }
        waiting.removeAll(); waitingView.removeAll()
        outbox.removeAll()
        held.removeAll()
        store = WKWebsiteDataStore.nonPersistent()
        if rules == nil && !compiling { compileRules() }   // 前に作れなかったら、動かし直しで作り直す
    }

    private func drop(_ it: Item) {
        it.observers.forEach { $0.invalidate() }
        it.observers.removeAll()
        it.web.stopLoading()
        it.web.navigationDelegate = nil
        it.web.uiDelegate = nil
        it.web.configuration.userContentController.removeAllScriptMessageHandlers()
        it.clip.removeFromSuperview()
    }

    // MARK: ページからの頼み

    func handle(_ m: [String: Any]) {
        let op = (m["op"] as? NSNumber)?.intValue ?? 0
        let id = (m["id"] as? NSNumber)?.intValue ?? 0
        let text = m["text"] as? String ?? ""
        let a = (m["a"] as? NSNumber)?.int64Value ?? 0
        let b = (m["b"] as? NSNumber)?.intValue ?? 0
        // 決まりができるまで、WebView を作る・読む頼みは溜めておく（答え・Cookie は溜めない）
        if rules == nil, op != 111, op != 112, op != 113 {
            if compiling { held.append(m); if held.count > 4096 { held.removeFirst() }; return }
            if op == 101 { send(["error", String(id), "", "-1", "WebView の守りの決まりが作れなかったので開きません", "1"]) }
            return
        }
        if op == 101 { create(id); return }
        if op == 111 { reply(a, text); return }
        if op == 112 { setCookie(text); return }
        if op == 113 { clearCookies(text); return }
        guard let it = items[id] else { return }
        let f = text.components(separatedBy: "\u{1f}")
        switch op {
        case 102: place(it, m)
        case 103: load(it, f)
        case 104: html(it, f)
        case 105: eval(it, text, a, b)
        case 106: nav(it, b, text)
        case 107: set(it, f)
        case 108: drop(it); items[id] = nil
            for (t, v) in waitingView where v == id { if let c = waiting.removeValue(forKey: t) { c.resume(returning: "!err") }; waitingView[t] = nil }
        case 109: jsi(it, f, add: b == 1)
        case 114: snap(it)
        default: break
        }
    }

    private func create(_ id: Int) {
        guard let page, items[id] == nil, let rules else { return }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = store
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        config.userContentController.add(rules)
        DexVMGuard.applyOverlay(config)
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: config)
        web.allowsLinkPreview = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.customUserAgent = DexVMWebViews.defaultUA
        if #available(iOS 16.4, *) { web.isInspectable = DexVMGuard.inspectable }
        let clip = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        clip.clipsToBounds = true
        // まだ場所が無い: ほぼ見えない（0 や isHidden にすると WebKit が「見えていない」とみなして JS・タイマー・読み込みを
        // 遅らせる。Android の WebView は画面の外でも JS が動くので、それに合わせて 0.02 のまま残す。step57 で確かめて残した）
        clip.alpha = 0.02
        clip.isUserInteractionEnabled = false
        clip.addSubview(web)
        page.addSubview(clip)
        let it = Item(id: id, web: web, clip: clip)
        items[id] = it
        web.navigationDelegate = self
        web.uiDelegate = self
        config.userContentController.add(DexVMWebLog(owner: self, id: id), name: "dexwvlog")
        installScripts(it)
        it.observers.append(web.observe(\.estimatedProgress, options: [.new]) { [weak self] w, _ in
            MainActor.assumeIsolated { self?.send(["progress", String(id), String(Int(w.estimatedProgress * 100))]) }
        })
        it.observers.append(web.observe(\.title, options: [.new]) { [weak self] w, _ in
            MainActor.assumeIsolated { if let t = w.title, !t.isEmpty { self?.send(["title", String(id), t]) } }
        })
        it.observers.append(web.observe(\.canGoBack, options: [.new]) { [weak self] w, _ in
            MainActor.assumeIsolated { self?.history(id, w, reload: false) }
        })
        it.observers.append(web.observe(\.canGoForward, options: [.new]) { [weak self] w, _ in
            MainActor.assumeIsolated { self?.history(id, w, reload: false) }
        })
    }

    /// Android の WebView に似せた UA（アプリが UA を決めていない時）
    static let defaultUA = "Mozilla/5.0 (Linux; Android 17; DexVM; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/131.0.0.0 Mobile Safari/537.36"

    private func place(_ it: Item, _ m: [String: Any]) {
        func n(_ k: String) -> CGFloat { CGFloat((m[k] as? NSNumber)?.doubleValue ?? 0) }
        if (m["show"] as? NSNumber)?.intValue != 1 {
            it.clip.alpha = 0.02
            it.clip.isUserInteractionEnabled = false
            it.clip.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
            return
        }
        it.clip.frame = CGRect(x: n("cx"), y: n("cy"), width: max(1, n("cw")), height: max(1, n("ch")))
        it.web.frame = CGRect(x: n("x") - n("cx"), y: n("y") - n("cy"), width: max(1, n("w")), height: max(1, n("h")))
        it.clip.alpha = 1
        it.clip.isUserInteractionEnabled = true
        page?.bringSubviewToFront(it.clip)
    }

    private static func allowedScheme(_ u: URL?) -> Bool {
        ["http", "https", "about", "data", "blob"].contains(u?.scheme?.lowercased() ?? "")
    }

    private func load(_ it: Item, _ f: [String]) {
        guard let u = URL(string: f.first ?? ""), DexVMWebViews.allowedScheme(u) else {
            send(["error", String(it.id), f.first ?? "", "-12", "このスキームは開けません", "1"]); return
        }
        if let why = DexVMLocal.blocked(u) { blockedLocal(it.id, u, why); return }
        var r = URLRequest(url: u)
        var i = 1
        while i + 1 < f.count {
            if f[i] == "\u{0}post" { r.httpMethod = "POST"; r.httpBody = Data(base64Encoded: f[i + 1]) }
            else { r.setValue(f[i + 1], forHTTPHeaderField: f[i]) }
            i += 2
        }
        it.appLoad = true
        it.web.load(r)
    }

    private func html(_ it: Item, _ f: [String]) {
        guard f.count >= 4 else { return }
        // 基準の場所が家の中なら使わない（中の相対の読み込みが家の中へ行かないように）
        let base = URL(string: f[0]).flatMap { $0.scheme == "about" || DexVMLocal.blocked($0) != nil ? nil : $0 }
        let data = f[3...].joined(separator: "\u{1f}")
        it.appLoad = true
        if f[1].lowercased().contains("html") || f[1].isEmpty {
            it.web.loadHTMLString(data, baseURL: base)
        } else {
            it.web.load(Data(data.utf8), mimeType: f[1], characterEncodingName: "UTF-8", baseURL: base ?? URL(string: "about:blank")!)
        }
    }

    private func eval(_ it: Item, _ js: String, _ token: Int64, _ want: Int) {
        let id = it.id
        it.web.evaluateJavaScript(js) { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard want == 1 else { return }
                self?.send(["eval", String(id), String(token), DexVMWebViews.json(result)])
            }
        }
    }

    /// Android の evaluateJavascript と同じく、答えを JSON の文字列にする（無い・変換できない時は "null"）
    static func json(_ v: Any?) -> String {
        guard let v, !(v is NSNull) else { return "null" }
        if let s = v as? String {
            if let d = try? JSONSerialization.data(withJSONObject: [s]), let t = String(data: d, encoding: .utf8) { return String(t.dropFirst().dropLast()) }
            return "null"
        }
        if let n = v as? NSNumber {
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue ? "true" : "false" }
            return n.stringValue
        }
        if JSONSerialization.isValidJSONObject(v), let d = try? JSONSerialization.data(withJSONObject: v), let t = String(data: d, encoding: .utf8) { return t }
        return "null"
    }

    private func nav(_ it: Item, _ kind: Int, _ text: String) {
        switch kind {
        case 1: it.web.goBack()
        case 2: it.web.goForward()
        case 3: it.web.reload()
        case 4: it.web.stopLoading()
        case 5:
            let types: Set<String> = [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache]
            store.removeData(ofTypes: types, modifiedSince: .distantPast) {}
        case 6:
            let steps = Int(text) ?? 0
            if let item = it.web.backForwardList.item(at: steps) { it.web.go(to: item) }
        default: break
        }
    }

    private func set(_ it: Item, _ f: [String]) {
        var i = 0
        while i + 1 < f.count {
            let k = f[i], v = f[i + 1]
            switch k {
            case "ua": it.web.customUserAgent = v.isEmpty ? DexVMWebViews.defaultUA : v
            case "js": it.js = v == "1"
            case "text": if let z = Double(v), z > 0 { it.web.pageZoom = CGFloat(z / 100) }
            case "jsopen": it.web.configuration.preferences.javaScriptCanOpenWindowsAutomatically = v == "1"
            case "nav": it.askNav = v == "1"
            case "bg":
                if let c = UInt32(v, radix: 16) {
                    let a = CGFloat((c >> 24) & 255) / 255
                    it.web.isOpaque = a >= 1
                    it.web.backgroundColor = UIColor(red: CGFloat((c >> 16) & 255) / 255, green: CGFloat((c >> 8) & 255) / 255, blue: CGFloat(c & 255) / 255, alpha: a)
                    it.web.scrollView.backgroundColor = it.web.backgroundColor
                }
            default: break
            }
            i += 2
        }
    }

    // MARK: JavaScript から呼べる Java の物（JS は prompt で答えを待つ。Swift は Java の答えが来るまで返事を遅らせる）

    private func jsi(_ it: Item, _ f: [String], add: Bool) {
        guard let name = f.first, !name.isEmpty else { return }
        if add { it.objects[name] = (f.count > 1 ? f[1] : "").split(separator: ",").map(String.init) }
        else { it.objects[name] = nil }
        installScripts(it)
        // 今のページにもすぐ入れる（Android もそう）
        it.web.evaluateJavaScript(add ? objectScript(name, it.objects[name] ?? []) : "try{delete window[\(DexVMWebViews.json(name))]}catch(e){}", completionHandler: nil)
    }

    private func objectScript(_ name: String, _ methods: [String]) -> String {
        let n = DexVMWebViews.json(name), ms = DexVMWebViews.json(methods)
        return """
        (function(){var n=\(n),ms=\(ms),o={};ms.forEach(function(m){o[m]=function(){var a=[];for(var i=0;i<arguments.length;i++){var x=arguments[i];a.push(typeof x==='function'||x===undefined?null:x);}var r=prompt('dexvm-jsi:'+JSON.stringify([n,m,a]));if(r==='undefined'||r===null)return undefined;if(r==='!err')throw new Error('Java exception was raised during method invocation');try{return JSON.parse(r);}catch(e){return null;}};});try{Object.defineProperty(window,n,{value:o,configurable:true,writable:true});}catch(e){window[n]=o;}})();
        """
    }

    private static let consoleScript = """
    (function(){var h=window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.dexwvlog;if(!h)return;
    var lv={log:'log',info:'log',warn:'warning',error:'error',debug:'debug'};
    Object.keys(lv).forEach(function(l){var o=console[l];console[l]=function(){try{h.postMessage([lv[l],Array.prototype.map.call(arguments,function(x){try{return typeof x==='string'?x:JSON.stringify(x);}catch(e){return String(x);}}).join(' '),0,location.href]);}catch(e){}return o.apply(console,arguments);};});
    window.addEventListener('error',function(e){try{h.postMessage(['error','Uncaught '+String(e.message),e.lineno||0,e.filename||location.href]);}catch(_){}});})();
    """

    private func installScripts(_ it: Item) {
        let ucc = it.web.configuration.userContentController
        ucc.removeAllUserScripts()
        ucc.addUserScript(WKUserScript(source: DexVMGuard.overlayScript, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        ucc.addUserScript(WKUserScript(source: DexVMWebViews.consoleScript, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        for (name, ms) in it.objects.sorted(by: { $0.key < $1.key }) {
            ucc.addUserScript(WKUserScript(source: objectScript(name, ms), injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
    }

    /// Java に聞いて、答え（文字列）を待つ。来なければ secs 秒で def
    private func ask(_ id: Int, _ ev: (Int64) -> [String], secs: Double, def: String) async -> String {
        let token = nextToken; nextToken += 1
        waitingView[token] = id
        send(ev(token))
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(secs * 1_000_000_000))
            guard let self, let c = self.waiting.removeValue(forKey: token) else { return }
            self.waitingView[token] = nil
            c.resume(returning: def)
        }
        return await withCheckedContinuation { c in MainActor.assumeIsolated { self.waiting[token] = c } }
    }

    private func reply(_ token: Int64, _ text: String) {
        waitingView[token] = nil
        waiting.removeValue(forKey: token)?.resume(returning: text)
    }

    // MARK: Cookie

    private func setCookie(_ text: String) {
        let f = text.components(separatedBy: "\u{1f}")
        guard f.count >= 2, let u = URL(string: f[0]) else { return }
        let cs = HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": f[1]], for: u)
        for c in cs { store.httpCookieStore.setCookie(c) }
    }

    private func clearCookies(_ kind: String) {
        let st = store.httpCookieStore
        st.getAllCookies { cs in
            MainActor.assumeIsolated {
                for c in cs where kind == "all" || c.isSessionOnly { st.delete(c) }
            }
        }
    }

    private func sendCookies() {
        store.httpCookieStore.getAllCookies { [weak self] cs in
            MainActor.assumeIsolated {
                var e = ["cookies"]
                for c in cs { e += [c.domain, c.path, c.name, c.value] }
                self?.send(e)
            }
        }
    }

    private func snap(_ it: Item) {
        let id = it.id
        guard it.web.bounds.width > 1, it.web.bounds.height > 1 else { return }
        it.web.takeSnapshot(with: nil) { [weak self] img, _ in
            MainActor.assumeIsolated {
                guard let img, let d = img.jpegData(compressionQuality: 0.6) else { return }
                self?.send(["snap", String(id), d.base64EncodedString()])
            }
        }
    }

    private func history(_ id: Int, _ w: WKWebView, reload: Bool) {
        send(["hist", String(id), w.canGoBack ? "1" : "0", w.canGoForward ? "1" : "0", w.url?.absoluteString ?? "", reload ? "1" : "0"])
    }

    // MARK: 知らせ（まとめてページへ）

    func send(_ e: [String]) {
        outbox.append(e)
        if flushing { return }
        flushing = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.flush() }
        }
    }

    private func flush() {
        flushing = false
        guard !outbox.isEmpty, let page else { outbox.removeAll(); return }
        let batch = outbox; outbox.removeAll()
        guard let d = try? JSONSerialization.data(withJSONObject: ["e": batch]), let s = String(data: d, encoding: .utf8) else { return }
        page.evaluateJavaScript("window.dexWVEvent&&window.dexWVEvent(" + s + ")", completionHandler: nil)
    }

    fileprivate func console(_ id: Int, _ body: Any) {
        guard let a = body as? [Any], a.count >= 2 else { return }
        let level = a[0] as? String ?? "log", msg = a[1] as? String ?? ""
        let line = (a.count > 2 ? (a[2] as? NSNumber)?.intValue : nil) ?? 0
        let src = a.count > 3 ? (a[3] as? String ?? "") : ""
        send(["console", String(id), level, msg, String(line), src])
    }

    /// 家の中の機器への読み込みを止めた（Android の「つながりません」で返す）
    fileprivate func blockedLocal(_ id: Int, _ u: URL?, _ why: String) {
        send(["error", String(id), u?.absoluteString ?? "", "-6", "家の中の機器・iPad 自身にはつなぎません（\(why)）", "1"])
    }

    fileprivate func itemID(_ w: WKWebView) -> Int? { items.first(where: { $0.value.web === w })?.key }

    /// Android の WebViewClient.ERROR_* に寄せる
    static func errorCode(_ e: Error) -> Int {
        let n = e as NSError
        guard n.domain == NSURLErrorDomain else { return -1 }
        switch n.code {
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed: return -2
        case NSURLErrorTimedOut: return -8
        case NSURLErrorCannotConnectToHost, NSURLErrorNetworkConnectionLost, NSURLErrorNotConnectedToInternet: return -6
        case NSURLErrorBadURL, NSURLErrorUnsupportedURL: return -12
        case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasBadDate,
             NSURLErrorServerCertificateNotYetValid, NSURLErrorServerCertificateHasUnknownRoot: return -11
        case NSURLErrorHTTPTooManyRedirects: return -9
        case NSURLErrorFileDoesNotExist: return -14
        default: return -1
        }
    }
}

// MARK: 読み込みの知らせ・移動の問い合わせ

extension DexVMWebViews: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        guard let id = itemID(webView), let it = items[id] else { return (.cancel, preferences) }
        preferences.allowsContentJavaScript = it.js
        let url = navigationAction.request.url
        let main = navigationAction.targetFrame?.isMainFrame ?? true
        // 家の中の機器へは、どの枠でも移動しない（host を読み取って確かめる）
        if let why = DexVMLocal.blocked(url) {
            if main { blockedLocal(id, url, why) }
            return (.cancel, preferences)
        }
        // target=_blank など: 同じ WebView で開く
        if navigationAction.targetFrame == nil {
            if DexVMWebViews.allowedScheme(url) { webView.load(navigationAction.request) }
            return (.cancel, preferences)
        }
        let fromApp = it.appLoad && main && navigationAction.navigationType == .other
        if fromApp { it.appLoad = false }
        let us = url?.absoluteString ?? ""
        let allowed = DexVMWebViews.allowedScheme(url)
        // アプリの WebViewClient が shouldOverrideUrlLoading を持っていれば聞く（アプリ自身の loadUrl の時は聞かない。Android と同じ）
        if it.askNav, main, !fromApp, !us.hasPrefix("about:"), !us.hasPrefix("data:"), !us.hasPrefix("blob:") {
            let gesture = navigationAction.navigationType == .linkActivated ? "1" : "0"
            let r = await ask(id, { t in ["nav", String(id), String(t), us, "1", gesture, "0"] }, secs: 3, def: "0")
            if r == "1" { return (.cancel, preferences) }
        }
        return (allowed ? .allow : .cancel, preferences)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        guard let id = itemID(webView) else { return }
        send(["start", String(id), webView.url?.absoluteString ?? ""])
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard let id = itemID(webView) else { return }
        send(["commit", String(id), webView.url?.absoluteString ?? ""])
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let id = itemID(webView) else { return }
        history(id, webView, reload: false)
        send(["finish", String(id), webView.url?.absoluteString ?? ""])
        sendCookies()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(webView, error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(webView, error) }

    private func failed(_ webView: WKWebView, _ error: Error) {
        guard let id = itemID(webView) else { return }
        let n = error as NSError
        if n.domain == NSURLErrorDomain && n.code == NSURLErrorCancelled { return }
        if n.domain == "WebKitErrorDomain" && n.code == 102 { return }   // 移動を止めた（決まりで）
        let url = (n.userInfo[NSURLErrorFailingURLErrorKey] as? URL)?.absoluteString ?? webView.url?.absoluteString ?? ""
        send(["error", String(id), url, String(DexVMWebViews.errorCode(error)), n.localizedDescription, "1"])
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let id = itemID(webView) else { return }
        send(["gone", String(id), "iPad が WebView の中身を止めました"])
    }
}

// MARK: JS の alert・confirm・prompt（prompt の「dexvm-jsi:」は Java の呼び出し）

extension DexVMWebViews: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let u = navigationAction.request.url
        if navigationAction.targetFrame == nil, DexVMWebViews.allowedScheme(u) {
            if let why = DexVMLocal.blocked(u) { if let id = itemID(webView) { blockedLocal(id, u, why) } }
            else { webView.load(navigationAction.request) }
        }
        return nil
    }

    /// カメラ・マイク（getUserMedia）は断る（Android の WebView も、アプリが許可を出さなければ使えない。DexVM はまだつなげない）
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision {
        .deny
    }

    /// 傾き・動きのセンサーも断る
    func webView(_ webView: WKWebView, requestDeviceOrientationAndMotionPermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo) async -> WKPermissionDecision {
        .deny
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo) async -> String? {
        guard let id = itemID(webView) else { return nil }
        if prompt.hasPrefix("dexvm-jsi:") {
            let body = String(prompt.dropFirst(10))
            guard let d = body.data(using: .utf8), let a = try? JSONSerialization.jsonObject(with: d) as? [Any], a.count >= 3,
                  let obj = a[0] as? String, let method = a[1] as? String else { return "!err" }
            let args = DexVMWebViews.json(a[2])
            return await ask(id, { t in ["jsi", String(id), String(t), obj, method, args] }, secs: 30, def: "!err")
        }
        return await panel(webView, prompt, field: defaultText ?? "", cancel: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async {
        _ = await panel(webView, message, field: nil, cancel: false)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await panel(webView, message, field: nil, cancel: true) != nil
    }

    /// iPad のふつうのダイアログ（OK で文字列、キャンセルで nil）
    private func panel(_ webView: WKWebView, _ message: String, field: String?, cancel: Bool) async -> String? {
        var top = webView.window?.rootViewController
        while let p = top?.presentedViewController { top = p }
        guard let top else { return cancel ? nil : "" }
        return await withCheckedContinuation { (c: CheckedContinuation<String?, Never>) in
            let ac = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            if let field { ac.addTextField { $0.text = field } }
            ac.addAction(UIAlertAction(title: "OK", style: .default) { _ in c.resume(returning: ac.textFields?.first?.text ?? "") })
            if cancel { ac.addAction(UIAlertAction(title: "キャンセル", style: .cancel) { _ in c.resume(returning: nil) }) }
            top.present(ac, animated: true)
        }
    }
}

/// WebView の中の console.log など（ページの JS から）
final class DexVMWebLog: NSObject, WKScriptMessageHandler {
    weak var owner: DexVMWebViews?
    let id: Int
    init(owner: DexVMWebViews, id: Int) { self.owner = owner; self.id = id }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated { owner?.console(id, message.body) }
    }
}
