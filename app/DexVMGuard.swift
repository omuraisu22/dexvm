import Foundation
import WebKit

// MARK: - DexVM の「アプリの外に出ない」守り（step5b。VNetBrowser の NetGuard・LocalNetworkPolicy から使えるものを持ってきた）
//
// DexVM のページ（WKWebView）は dexvm://app/… しか読まない。Android アプリの通信は全部 DexVMNet.swift を通る。
// ここでは、WebKit や iPad が「自分で勝手に外へつなぐ」道をふさぐ。
//  ① WebKit が外へ直接つないでよい名前を 127.0.0.1（アプリの中の Web サーバー）だけにする（先回りのつなぎ・http/https の読み込みを止める。隠れた設定）
//  ② http・https・ws・wss の読み込みを止める決まり（WKContentRuleList。dexvm:// は関係ない）
//  ③ ページの移動は dexvm:// だけ（tel:・mailto: などでほかのアプリが開かない）
//  ④ WebKit 自身の通話（WebRTC）・WebTransport・音声認識・画像の「調べる」などを切る（あれば。隠れた設定）
//  ⑤ AirPlay・文字のリンク化・リンクの先読みを使わない
//  ⑥ ページの JavaScript から WebSocket・通話・位置情報などを消す
//  ⑦ アプリの通信は公開のインターネットだけ（家の中の機器・iPad 自身などにはつながない。IPClass）

enum DexVMGuard {
    /// 止める決まり（ページから外への読み込み・WebSocket を全部）
    /// （決まりの正規表現には「または」が無いので 2 つに分ける）
    /// ただし iPad の中だけの「アプリの中の Web サーバー」（http://127.0.0.1:8150〜8170、スレッドあり用）は通す
    static let rules = #"[{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}},{"trigger":{"url-filter":"^wss?://"},"action":{"type":"block"}},{"trigger":{"url-filter":"^http://127\\.0\\.0\\.1:81[5-7][0-9]/"},"action":{"type":"ignore-previous-rules"}}]"#

    /// ⑥ ページの世界から外へつながる部品を消す（DexVM のページは使わない）
    static let pageScript = """
    (function () {
      for (const n of ['WebSocket', 'RTCPeerConnection', 'webkitRTCPeerConnection', 'WebTransport', 'EventSource', 'webkitSpeechRecognition', 'SpeechRecognition']) {
        try { delete window[n]; window[n] = undefined; } catch (e) {}
      }
      try { if (navigator.geolocation) { navigator.geolocation.getCurrentPosition = function (a, b) { if (b) b({ code: 1, message: 'denied' }); }; navigator.geolocation.watchPosition = function (a, b) { if (b) b({ code: 1, message: 'denied' }); return 0; }; } } catch (e) {}
      try { navigator.sendBeacon = function () { return false; }; } catch (e) {}
    })();
    """

    /// Safari の「Web インスペクタ」でページを見られるようにするか（作る人が確かめる時だけ使う。配布する版では false にする）
    static let inspectable = true

    /// 隠れた設定（_ で始まる）を使えなかった時の記録（どれが効いていないかをログに出す。step57）
    @MainActor static var misses: [String] = []

    /// 重ねる WebView（アプリの WebView）の中のページから、外へ「勝手に」つながる部品を消す・断る
    /// （WebSocket・EventSource はふつうのページが使うので残す。行き先は決まりと DNS で守る）
    static let overlayScript = """
    (function () {
      for (const n of ['RTCPeerConnection', 'webkitRTCPeerConnection', 'RTCDataChannel', 'WebTransport']) {
        try { delete window[n]; window[n] = undefined; } catch (e) {}
      }
      try { if (navigator.geolocation) { const no = function (a, b) { if (b) setTimeout(function () { b({ code: 1, message: 'User denied Geolocation', PERMISSION_DENIED: 1 }); }, 0); return 0; }; navigator.geolocation.getCurrentPosition = no; navigator.geolocation.watchPosition = no; } } catch (e) {}
      try { if (navigator.mediaDevices) { const no = function () { return Promise.reject(new DOMException('Permission denied', 'NotAllowedError')); }; navigator.mediaDevices.getUserMedia = no; navigator.mediaDevices.getDisplayMedia = no; } } catch (e) {}
    })();
    """

    /// 重ねる WebView の設定（WebRTC・WebTransport・音声認識・先回りの名前引きを切る）
    @MainActor
    static func applyOverlay(_ config: WKWebViewConfiguration) {
        for k in ["PeerConnectionEnabled", "WebTransportEnabled", "SpeechRecognitionEnabled", "DNSPrefetchingEnabled"] {
            if !setFeature(config.preferences, k, false), !misses.contains("重ねる WebView: " + k) { misses.append("重ねる WebView: " + k) }
        }
        config.allowsAirPlayForMediaPlayback = false
        config.dataDetectorTypes = []
    }

    /// WKWebView を作る前に設定へ入れる
    @MainActor
    static func apply(_ config: WKWebViewConfiguration) {
        // ①
        let setHosts = NSSelectorFromString("_setAllowedNetworkHosts:")
        // （iPad の中だけの Web サーバー 127.0.0.1 は使う: スレッドあり）
        if config.responds(to: setHosts) { _ = config.perform(setHosts, with: NSSet(array: ["127.0.0.1"])) } else { misses.append("_setAllowedNetworkHosts") }
        // ④
        let prefs = config.preferences
        for k in ["PeerConnectionEnabled", "WebTransportEnabled", "DNSPrefetchingEnabled", "SpeechRecognitionEnabled",
                  "VisualTranslationEnabled", "ImageAnalysisDuringFindInPageEnabled", "TextRecognitionInVideosEnabled",
                  "RemoveBackgroundEnabled", "MediaSessionCoordinatorEnabled"] {
            if !setFeature(prefs, k, false) { misses.append(k) }
        }
        let setPCM = NSSelectorFromString("_setPrivateClickMeasurementEnabled:")
        if prefs.responds(to: setPCM), let imp = prefs.method(for: setPCM) {
            typealias SetBool = @convention(c) (AnyObject, Selector, Bool) -> Void
            unsafeBitCast(imp, to: SetBool.self)(prefs, setPCM, false)
        } else { misses.append("_setPrivateClickMeasurementEnabled") }
        // ⑤
        config.allowsAirPlayForMediaPlayback = false
        config.dataDetectorTypes = []
        // ⑥
        config.userContentController.addUserScript(WKUserScript(source: pageScript, injectionTime: .atDocumentStart, forMainFrameOnly: false))
    }

    /// ② 決まりを作って入れる（作るのに少し時間がかかる。終わるまで run を待たせる）
    @MainActor
    static func installRules(_ ucc: WKUserContentController) async -> Bool {
        guard let store = WKContentRuleListStore.default() else { return false }
        do {
            let list = try await store.compileContentRuleList(forIdentifier: "dexvm.guard", encodedContentRuleList: rules)
            if let list { ucc.add(list); return true }
        } catch {
            misses.append("決まり（dexvm.guard）: \((error as NSError).domain) \((error as NSError).code)")
        }
        return false
    }

    /// WebKit の機能の一覧（_WKFeature）から、名前で探して入・切する。無ければ false（VNetBrowser の NetGuard から）
    @MainActor
    static func setFeature(_ prefs: WKPreferences, _ key: String, _ enabled: Bool) -> Bool {
        let cls: AnyObject = WKPreferences.self
        let listSel = NSSelectorFromString("_features")
        let setSel = NSSelectorFromString("_setEnabled:forFeature:")
        guard cls.responds(to: listSel), prefs.responds(to: setSel), let imp = prefs.method(for: setSel),
              let list = cls.perform(listSel)?.takeUnretainedValue() as? [NSObject] else { return false }
        let keySel = NSSelectorFromString("key")
        for f in list where f.responds(to: keySel) {
            guard let k = f.perform(keySel)?.takeUnretainedValue() as? String, k == key else { continue }
            typealias SetFeature = @convention(c) (AnyObject, Selector, Bool, AnyObject) -> Void
            unsafeBitCast(imp, to: SetFeature.self)(prefs, setSel, enabled, f)
            return true
        }
        return false
    }
}

// MARK: - ⑦ アドレスの種類（VNetBrowser の LocalNetworkPolicy.swift の IPClass から）

enum IPClass: String, Sendable {
    case publicGlobal        // 公開のインターネット（これだけが公開）
    case privateIPv4         // 10/8・172.16/12・192.168/16
    case privateIPv6         // fc00::/7（ULA）・fec0::/10
    case loopback            // 127/8・::1
    case linkLocal           // 169.254/16・fe80::/10
    case carrierGradeNAT     // 100.64/10
    case multicast           // 224/4・ff00::/8
    case unspecified         // 0/8・::
    case reserved            // 予約・未割り当て・廃止・変換用など（公開と言えないもの）
    case documentation       // 説明用（192.0.2/24・198.51.100/24・203.0.113/24・2001:db8::/32・3fff::/20）
    case benchmarking        // 試験用（2001:2::/48）
    case vnetInternal        // 試験用（198.18.0.0/15）
    case unknown             // 分類できない（長さがおかしいなど）

    /// 公開のインターネットのアドレスと言い切れるか（これ以外は、家の中・特別・不明として扱う）
    var isPublicGlobal: Bool { self == .publicGlobal }

    /// 家の中（LAN）として、許可があれば つないでよい種類（それ以外の特別なものは、許可があってもつながない）
    var isLANLike: Bool {
        switch self {
        case .privateIPv4, .privateIPv6, .linkLocal, .carrierGradeNAT: return true
        default: return false
        }
    }
}

extension IPClass {
    /// どちらの長さでも使える（4 バイト = IPv4・16 バイト = IPv6）
    static func classify(_ ip: [UInt8]) -> IPClass {
        if ip.count == 4 { return classify(v4: ip) }
        if ip.count == 16 { return classify(v6: ip) }
        return .unknown
    }

    /// IPv4（IANA IPv4 Special-Purpose Address Registry）
    static func classify(v4 ip: [UInt8]) -> IPClass {
        guard ip.count == 4 else { return .unknown }
        let a = ip[0], b = ip[1], c = ip[2]
        switch a {
        case 0: return .unspecified                                             // 0.0.0.0/8
        case 10: return .privateIPv4                                            // 10.0.0.0/8
        case 127: return .loopback                                              // 127.0.0.0/8
        case 100:
            if b >= 64 && b <= 127 { return .carrierGradeNAT }                  // 100.64.0.0/10
        case 169:
            if b == 254 { return .linkLocal }                                   // 169.254.0.0/16
        case 172:
            if b >= 16 && b <= 31 { return .privateIPv4 }                       // 172.16.0.0/12
        case 192:
            if b == 168 { return .privateIPv4 }                                 // 192.168.0.0/16
            // 192.0.0.0/24（IETF）。192.0.0.9・192.0.0.10 は「グローバルに届く」と登録されているが、
            // 家の中の PCP・TURN の呼び名（anycast）なので、同じく守る
            if b == 0 && c == 0 { return .reserved }
            if b == 0 && c == 2 { return .documentation }                       // 192.0.2.0/24
            if b == 88 && c == 99 { return .reserved }                          // 192.88.99.0/24（6to4 リレー。廃止）
        case 198:
            if b == 18 || b == 19 { return .vnetInternal }                      // 198.18.0.0/15（試験用。このアプリは仮のアドレスに使う）
            if b == 51 && c == 100 { return .documentation }                    // 198.51.100.0/24
        case 203:
            if b == 0 && c == 113 { return .documentation }                     // 203.0.113.0/24
        case 224...239: return .multicast                                       // 224.0.0.0/4
        case 240...255: return .reserved                                        // 240.0.0.0/4・255.255.255.255
        default: break
        }
        // 上のどれでもない。登録の中で「グローバルに届く」特別な範囲（192.31.196.0/24・192.52.193.0/24・192.175.48.0/24 など）は、
        // 上に書いていないのでここへ来て、公開として扱われる（範囲をまるごと拒否して間違えないように）
        return .publicGlobal
    }

    /// IPv6（IANA IPv6 Special-Purpose Address Registry）。2000::/3 の中の、公開と言えるものだけを publicGlobal にする
    static func classify(v6 ip: [UInt8]) -> IPClass {
        guard ip.count == 16 else { return .unknown }
        // ::/96（:: は何も無い・::1 は自分・それ以外の ::a.b.c.d は IPv4 互換で廃止）
        if ip[0..<12].allSatisfy({ $0 == 0 }) {
            let tail = Array(ip[12..<16])
            if tail == [0, 0, 0, 0] { return .unspecified }
            if tail == [0, 0, 0, 1] { return .loopback }
            return .reserved
        }
        // ::ffff:a.b.c.d（IPv4-mapped）: 中の IPv4 を見る
        if ip[0..<10].allSatisfy({ $0 == 0 }) && ip[10] == 0xFF && ip[11] == 0xFF {
            return classify(v4: Array(ip[12..<16]))
        }
        // 64:ff9b::/96（NAT64）: 実際の変換先の IPv4 を見る。64:ff9b:1::/48（ローカル用の変換）は守る
        if ip[0] == 0x00 && ip[1] == 0x64 && ip[2] == 0xFF && ip[3] == 0x9B {
            if ip[4..<12].allSatisfy({ $0 == 0 }) { return classify(v4: Array(ip[12..<16])) }
            if ip[4] == 0x00 && ip[5] == 0x01 { return .reserved }
        }
        if ip[0] == 0x01 && ip[1] == 0x00 && ip[2..<8].allSatisfy({ $0 == 0 }) { return .reserved }   // 100::/64（捨てる用）
        if ip[0] == 0x5F && ip[1] == 0x00 { return .reserved }                                          // 5f00::/16（SRv6）
        if ip[0] & 0xFE == 0xFC { return .privateIPv6 }                                                 // fc00::/7（ULA）
        if ip[0] == 0xFE {
            if ip[1] & 0xC0 == 0x80 { return .linkLocal }                                               // fe80::/10
            if ip[1] & 0xC0 == 0xC0 { return .privateIPv6 }                                             // fec0::/10（廃止の site-local）
            return .reserved
        }
        if ip[0] == 0xFF { return .multicast }                                                          // ff00::/8
        // ここから先は、2000::/3（今 割り当てられている公開のアドレスの範囲）だけが公開のもと。それ以外は未割り当てなので守る
        guard ip[0] & 0xE0 == 0x20 else { return .reserved }
        if ip[0] == 0x20 && ip[1] == 0x01 {
            if ip[2] == 0x0D && ip[3] == 0xB8 { return .documentation }                                 // 2001:db8::/32
            if ip[2] == 0x00 && ip[3] == 0x00 { return .reserved }                                      // 2001::/32（Teredo。IPv4 を埋め込む）
            if ip[2] == 0x00 && ip[3] == 0x02 && ip[4] == 0x00 && ip[5] == 0x00 { return .benchmarking } // 2001:2::/48
            if ip[2] == 0x00 && ip[3] == 0x03 { return .publicGlobal }                                  // 2001:3::/32（AMT。グローバル）
            if ip[2] == 0x00 && ip[3] == 0x04 && ip[4] == 0x01 && ip[5] == 0x12 { return .publicGlobal } // 2001:4:112::/48（AS112。グローバル）
            if ip[2] & 0xFE == 0x00 { return .reserved }                                                // 2001::/23 のそのほか（ORCHID・PCP/TURN の anycast など）
        }
        if ip[0] == 0x20 && ip[1] == 0x02 {                                                             // 2002::/16（6to4）: 埋め込まれた IPv4 を見る
            let inner = classify(v4: Array(ip[2..<6]))
            return inner == .publicGlobal ? .reserved : inner                                           // 6to4 は廃止。公開の IPv4 でも公開扱いにはしない
        }
        if ip[0] == 0x3F && ip[1] == 0xFF && ip[2] & 0xF0 == 0x00 { return .documentation }             // 3fff::/20（説明用）
        return .publicGlobal
    }

}
