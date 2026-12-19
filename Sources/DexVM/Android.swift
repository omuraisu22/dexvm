// Android.swift — Android の部品（android.*）を自前で作ったもの。Wine でいう「自前の Windows の DLL」
//
// 画面の作り方: View 1 つ = ページの HTML の部品 1 つ（div・button・input）。
// レイアウト（並べ方）はブラウザに任せる（LinearLayout → flex など）。
// Swift → ページへは「画面の命令」（1 行ずつ、タブ区切り）を送る:
//   c id 種類            部品を作る
//   a 親 子 位置          子を入れる（位置 -1 = 最後）
//   r 親 子              子を外す
//   p id 名前 値          性質を変える（text・textSize・textColor・bg・orient・gravity・lp・pad・vis・hint・enabled・input・bold・caps）
//   R id                 画面の一番上の部品
//   T 文字               タイトル
//   t 文字 長さ          Toast
//   F                    最後の Activity が閉じた（アプリ終了）
//   S 名前 中身          保存したい文字（SharedPreferences）。ページがアプリのフォルダに書く
// ページ → Swift へは dv_click(id)・dv_long_click(id)・dv_set_text(id)（入力欄の文字）・dv_tick()（タイマー）・dv_back()（戻る）

public final class VMView: VMObject {
    public let domId: Int
    public let kind: String
    public var androidId: Int32 = -1
    public var children: [VMView] = []
    public weak var parent: VMView?
    public var context: VMObject?
    public var onClick: VMObject?
    public var onLongClick: VMObject?
    public var xmlOnClick: String?
    public var text: [UInt16] = []
    /// ImageView の絵（色の塗りかえで送り直すため）と塗る色
    var srcSpec: DrawableSpec?
    var tint: Int32?
    /// TextView の覚えておくもの（filters・transformation・keyListener など）と数（inputType・textSize など）
    var tvRefs: [String: VMObject] = [:]
    var tvInts: [String: Int32] = [:]
    /// 背景のもと（XML・style の android:background）。getBackground で初めて Drawable を作る（作ったものは tvRefs["#bg"]）
    var bgSrc: ResValue?
    var watchers: [VMObject] = []
    var layoutListeners: [VMObject] = []
    public var hint: [UInt16] = []
    public var tag: VMObject?
    public var layoutParams: VMObject?
    public var visibility: Int32 = 0
    public var enabled = true
    public var orientation: Int32 = 0
    public var textColor: Int32 = Int32(bitPattern: 0xde00_0000)
    /// 大きさ（Android の px）。ページが測って dv_size で知らせる
    public var width: Int32 = 0, height: Int32 = 0
    /// onDraw を自分で書いている（ページでは <canvas> になる）
    public var drawsSelf = false
    public var onTouch: VMObject?
    var downTime: Int64 = 0
    /// チェックボックスなど（CompoundButton）の印と、変わったときに呼ぶもの
    public var checked = false
    /// setTag(int, Object) の印
    public var tags: [Int32: VMObject] = [:]
    /// XML か setLayoutParams で大きさ・余白が決まっている（addView で上書きしない）
    public var hasLp = false
    /// XML の大きさ・余白（dp。w, h, weight, 余白 4 つ, gravity）。getLayoutParams で使う
    public var xmlLp: [Float]? = nil
    public var onChecked: VMObject?
    // MARK: 本物の measure・layout（Layout.swift）
    /// onLayout をアプリが書いている（子の場所は Java が決める。ページでは子を absolute で置く）
    public var jl = false
    /// onMeasure をアプリが書いている
    public var jm = false
    /// 測った大きさ（MEASURED_STATE の印つき）
    public var mw: Int32 = 0, mh: Int32 = 0
    /// layout(l, t, r, b) で決まった場所（親の中、px）
    public var left: Int32 = 0, top: Int32 = 0, right: Int32 = 0, bottom: Int32 = 0
    public var laidOut = false
    public var layoutReq = true
    var lastWS: Int64 = -1, lastHS: Int64 = -1
    /// 余白（px。左 上 右 下）
    public var pad: [Int32] = [0, 0, 0, 0]
    public var minW: Int32 = 0, minH: Int32 = 0
    public var tx: Float = 0, ty: Float = 0
    /// scrollTo の量（Android の px）。Java が並べる部品（ViewPager など）の子をずらす
    public var sx: Int32 = 0, sy: Int32 = 0
    var posSent = ""

    init(cls: VMClass, domId: Int, kind: String) {
        self.domId = domId
        self.kind = kind
        super.init(cls: cls)
    }
}

/// 開いている Activity 1 つぶんの記録（Android の「タスクの積み重ね」の 1 段）
public final class ActivityRecord {
    public let obj: VMObject
    public let className: String
    public var root: VMView?
    public var title: String
    public var intent: VMObject?
    public var requestCode: Int32 = -1
    public weak var caller: ActivityRecord?
    public var resultCode: Int32 = 0
    public var resultData: VMObject?
    public var finishing = false
    var menu: VMObject?
    var menuText = ""
    /// onCreate〜onResume が済んだか（それまでは invalidateOptionsMenu でメニューを作らない。最後にまとめて作る）
    var created = false
    var homeUp = false, barShown = true
    var subtitle = ""
    var actionBar: VMObject?
    var window: VMObject?
    var primary: Int32?, accent: Int32?
    /// テーマ（style の番号）
    var theme: UInt32 = 0
    /// registerActivityLifecycleCallbacks で渡されたもの（androidx の lifecycle が使う）
    var callbacks: [VMObject] = []
    init(obj: VMObject, className: String, title: String) { self.obj = obj; self.className = className; self.title = title }
}

enum PendingOp {
    case start(String, VMObject?, Int32, ActivityRecord?)
    case finish(ActivityRecord)
    case recreate(ActivityRecord)
}

public final class AndroidEnv {
    public let apk: ApkFile
    public let res: ResourceTable?
    public let manifest: XmlElement
    public var packageName = ""
    public var launcher = ""          // Lcom/example/MainActivity;
    public var label = ""
    public var ui: [String] = []
    public var views: [Int: VMView] = [:]
    /// requestLayout された View（Layout.swift）
    var layoutDirty = Set<Int>()
    var inLayout = false
    /// generateLayoutParams(AttributeSet) の途中の XML の大きさ・余白（dp）
    var curLp: [Float]? = nil
    var inInclude = false
    var includeEl: XmlElement? = nil
    var nextDomId = 1
    /// 開いている Activity（最後が画面に出ているもの）
    public var stack: [ActivityRecord] = []
    var pending: [PendingOp] = []
    public var activity: VMObject? { stack.last?.obj }
    public var root: VMView? { stack.last?.root }
    /// Activity ごとの題名（マニフェストの label）
    public var labels: [String: String] = [:]
    /// Activity ごとのテーマ（無ければ application のテーマ）
    public var themes: [String: UInt32] = [:]
    public var appTheme: UInt32 = 0
    /// マニフェストの <application android:name>（アプリ自身の Application の子クラス）
    public var appClass: String? = nil
    /// Application.registerActivityLifecycleCallbacks（全部の Activity）
    var appCallbacks: [VMObject] = []
    /// getSystemService で作ったもの
    var services: [String: VMObject] = [:]
    var contentResolver: VMObject?
    /// AttributeSet 用に覚えた XML の要素（番号 = 位置）
    var xmlElems: [XmlElement] = []
    /// 読んだ XML ファイル（リソース番号 → 中身）
    var xmlCache: [UInt32: XmlElement] = [:]

    /// いまのテーマ（いちばん上の Activity の、なければアプリの）
    var currentTheme: UInt32 { stack.last?.theme ?? appTheme }

    /// 値を Java に渡す形: (型, 中身, 文字, リソース番号, 寸法の単位)。型は Res_value と同じ（1 参照・3 文字・4 float・5 寸法・0x10 数・0x12 真偽・0x1c 色）
    func encode(_ v: ResValue, depth: Int = 0) -> (Int32, Int32, String?, Int32, Int32)? {
        guard depth < 10 else { return nil }
        switch v {
        case .null: return nil
        case .ref(let id):
            if id == 0 { return nil }
            if let r = res, let nv = r.values[id] {
                if case .ref = nv {} else if case .attr = nv {} else if var e = encode(nv, depth: depth + 1) { e.3 = Int32(bitPattern: id); return e }
                if case .ref(let id2) = nv, var e = encode(.ref(id2), depth: depth + 1) { e.3 = Int32(bitPattern: id); return e }
            }
            return (1, Int32(bitPattern: id), nil, Int32(bitPattern: id), 0)
        case .attr(let a):
            // obtainStyledAttributes の最中は、そのテーマ（ツールバーの ThemeOverlay など）を先に見る
            if resolveTheme != 0, resolveTheme != currentTheme, let r = res, let tv = r.themeValue(resolveTheme, [a], defaults: false) {
                return encode(tv, depth: depth + 1)
            }
            guard let r = res, let tv = r.themeValue(currentTheme, [a]) else { return nil }
            return encode(tv, depth: depth + 1)
        case .string(let t): return (3, 0, t, 0, 0)
        case .float(let f): return (4, Int32(bitPattern: f.bitPattern), nil, 0, 0)
        case .dimen(let f, let u): return (5, Int32(bitPattern: f.bitPattern), nil, 0, Int32(u))
        case .fraction(let f): return (6, Int32(bitPattern: f.bitPattern), nil, 0, 0)
        case .int(let i): return (0x10, i, nil, 0, 0)
        case .bool(let b): return (0x12, b ? -1 : 0, nil, 0, 0)
        case .color(let c): return (0x1c, Int32(bitPattern: c), nil, 0, 0)
        }
    }

    /// style（と親）の中の attr の値
    func bagValue(_ style: UInt32, _ attr: UInt32) -> ResValue? {
        guard let r = res, style != 0 else { return nil }
        return r.themeValue(style, [attr])
    }
    /// 保存した文字（名前 → 中身）。ページが dv_set_saved で最初に渡し、変わると S 命令で知らせる
    public var saved: [String: String] = [:]
    var resourcesObj: VMObject?
    var inflaterObj: VMObject?
    var appObj: VMObject?
    var looperObj: VMObject?
    /// タイマー: (時刻 ms, 順番, Runnable)
    var timers: [(at: Int64, seq: Int, r: VMObject)] = []
    var timerSeq = 0
    /// 描き直しの要る View（部品の番号）
    public var dirty: Set<Int> = []
    public var scrolling: Set<Int> = []
    /// obtainStyledAttributes で使っているテーマ（0 = いまのテーマ）
    public var resolveTheme: UInt32 = 0
    /// ContextThemeWrapper ごとのテーマ（レイアウトの android:theme など。土台は Activity のテーマ）
    var ctxThemes: [ObjectIdentifier: (obj: VMObject, theme: UInt32)] = [:]
    var overlayThemes: Set<UInt32> = []
    var bitmapSeq = 0
    /// 画像のファイルの中身（BitmapFactory・ImageDecoder で読んだもの）。ページは f:#m/番号.拡張子 で読む
    public var memImages: [Int: [UInt8]] = [:]
    var dialogs: [DialogRecord] = []
    /// 画面の大きさ（px）。ページが dv_screen で知らせる
    public var screenW = 1080, screenH = 1920

    init(apk: ApkFile) throws {
        self.apk = apk
        guard let m = try apk.read("AndroidManifest.xml") else { throw ApkError("AndroidManifest.xml がありません") }
        manifest = try BinaryXml.parse(m)
        res = try apk.read("resources.arsc").map { try ResourceTable($0) }
        // Android にもとからある文字・色（android.R.string.ok など）
        if let r = res {
            let strs: [UInt32: String] = [0x0104000a: "OK", 0x01040000: "キャンセル", 0x01040013: "はい", 0x01040009: "いいえ",
                                          0x01040001: "コピー", 0x0104000b: "貼り付け", 0x01040003: "切り取り", 0x0104000d: "すべて選択",
                                          0x01040014: "(無題)", 0x01040010: "検索"]
            for (k, v) in strs where r.values[k] == nil { r.values[k] = .string(v) }
            let cols: [UInt32: UInt32] = [0x01060000: 0x0000_0000, 0x0106000b: 0xffff_ffff, 0x0106000c: 0xff00_0000,
                                          0x01060012: 0xff33_b5e5, 0x01060014: 0xff99_cc00, 0x01060016: 0xffff_4444, 0x01060018: 0xffff_bb33]
            for (k, v) in cols where r.values[k] == nil { r.values[k] = .color(v) }
            // config_shortAnimTime・mediumAnimTime・longAnimTime
            let ints: [UInt32: Int32] = [0x010e0000: 200, 0x010e0001: 400, 0x010e0002: 500]
            for (k, v) in ints where r.values[k] == nil { r.values[k] = .int(v) }
        }
        if case .string(let p)? = manifest.attr("package") { packageName = p }
        for app in manifest.children where app.name == "application" {
            if let l = app.attr("label") { label = resString(l) }
            if case .ref(let t)? = app.attr("theme") { appTheme = t }
            if case .string(var n)? = app.attr("name") {
                if n.hasPrefix(".") { n = packageName + n } else if !n.contains(".") { n = packageName + "." + n }
                appClass = "L" + n.map { $0 == "." ? "/" : $0 } + ";"
            }
            var foundLauncher = false
            for act in app.children where act.name == "activity" || act.name == "activity-alias" {
                var isLauncher = false
                for f in act.children where f.name == "intent-filter" {
                    let acts = f.children.filter { $0.name == "action" }.compactMap { $0.attr("name")?.description }
                    if acts.contains("android.intent.action.MAIN") { isLauncher = true }
                }
                if act.name == "activity-alias" { continue }
                guard case .string(var n)? = act.attr("name") else { continue }
                if n.hasPrefix(".") { n = packageName + n } else if !n.contains(".") { n = packageName + "." + n }
                let desc = "L" + n.map { $0 == "." ? "/" : $0 } + ";"
                if let l = act.attr("label") { labels[desc] = resString(l) }
                if case .ref(let t)? = act.attr("theme") { themes[desc] = t }
                if (isLauncher && !foundLauncher) || launcher.isEmpty {
                    launcher = desc
                    foundLauncher = isLauncher
                }
            }
            if let l = labels[launcher] { label = l }
        }
    }

    /// テーマの色（帯の色 colorPrimary・目立つ色 colorAccent/colorSecondary）と、帯を出すかどうか
    func themeInfo(_ theme: UInt32) -> (primary: Int32?, accent: Int32?, bar: Bool) {
        guard let r = res, theme != 0 else { return (nil, nil, true) }
        func attrs(_ names: [String], _ android: [UInt32]) -> [UInt32] { names.compactMap { r.id(named: "attr/" + $0) } + android }
        func col(_ v: ResValue?) -> Int32? {
            guard var v = v else { return nil }
            if case .attr(let a) = v, let x = r.themeValue(theme, [a]) { v = x }
            return color(v)
        }
        let p = col(r.themeValue(theme, attrs(["colorPrimary"], [0x01010433])))
        let a = col(r.themeValue(theme, attrs(["colorSecondary", "colorAccent"], [0x01010435])))
        var bar = true
        // AppCompat のテーマは android:windowNoTitle を必ず true にする（自分で帯を描くため）ので、windowActionBar（アプリ側）を先に見る
        if case .bool(let b)? = r.themeValue(theme, attrs(["windowActionBar"], [])) { bar = b }
        else if case .bool(true)? = r.themeValue(theme, [0x01010056]) { bar = false }
        else if case .bool(false)? = r.themeValue(theme, [0x010102cd]) { bar = false }
        if let nm = r.names[theme], nm.contains("NoActionBar") { bar = false }
        return (p, a, bar)
    }

    func emit(_ parts: String...) {
        ui.append(parts.map { s in
            var o = ""
            for ch in s {
                switch ch {
                case "\\": o += "\\\\"
                case "\n": o += "\\n"
                case "\t": o += "\\t"
                default: o.append(ch)
                }
            }
            return o
        }.joined(separator: "\t"))
    }

    /// 値を文字にする（@string/xxx をたどる）
    public func resString(_ v: ResValue) -> String {
        let r = res?.resolve(v) ?? v
        if case .string(let s) = r { return s }
        if case .ref(let id) = r { return "@0x" + String(id, radix: 16) }
        return r.description
    }

    /// 寸法を「ページの px」に（1dp = 1px として、px は半分に）
    /// ?attr を今のテーマで引く
    func deAttr(_ v: ResValue) -> ResValue {
        var v = v, n = 0
        while case .attr(let a) = v, n < 8, let r = res,
              let t = (resolveTheme != 0 && resolveTheme != currentTheme ? r.themeValue(resolveTheme, [a], defaults: false) : nil) ?? r.themeValue(currentTheme, [a]) {
            v = r.resolve(t); n += 1
        }
        return v
    }

    func dimen(_ v: ResValue) -> Float? {
        switch deAttr(res?.resolve(v) ?? v) {
        case .dimen(let f, let unit):
            switch unit {
            case 0: return f / 2       // px
            case 3: return f * 160 / 72  // pt
            case 4: return f * 160       // in
            case 5: return f * 160 / 25.4
            default: return f
            }
        case .int(let i): return Float(i)
        case .float(let f): return f
        default: return nil
        }
    }

    func color(_ v: ResValue) -> Int32? {
        switch deAttr(res?.resolve(v) ?? v) {
        case .color(let c): return Int32(bitPattern: c)
        case .int(let i): return i
        case .ref(let id):
            // android の色（@android:color/xxx）の一部
            let known: [UInt32: UInt32] = [0x0106000b: 0xffff_ffff, 0x0106000c: 0xff00_0000, 0x0106000d: 0x0000_0000,
                                            0x01060000: 0xffc0_c0c0, 0x01060001: 0xff80_8080]
            return known[id].map { Int32(bitPattern: $0) }
        default: return nil
        }
    }
}

extension VM {
    public var android: AndroidEnv { androidEnv! }

    /// getSystemService の名前 → クラス（framework の Java。<init>() で作る。1 つずつ覚える）
    static let serviceClasses: [String: String] = [
        "layout_inflater": "Landroid/view/LayoutInflater;", "activity": "Landroid/app/ActivityManager;",
        "connectivity": "Landroid/net/ConnectivityManager;", "notification": "Landroid/app/NotificationManager;",
        "power": "Landroid/os/PowerManager;", "audio": "Landroid/media/AudioManager;", "window": "Ldexvm/WindowManagerImpl;",
        "clipboard": "Landroid/content/ClipboardManager;", "input_method": "Landroid/view/inputmethod/InputMethodManager;",
        "batterymanager": "Landroid/os/BatteryManager;", "uimode": "Landroid/app/UiModeManager;", "display": "Landroid/hardware/display/DisplayManager;",
        "storage": "Landroid/os/storage/StorageManager;", "wifi": "Landroid/net/wifi/WifiManager;",
        "vibrator": "Landroid/os/Vibrator;", "accessibility": "Landroid/view/accessibility/AccessibilityManager;",
        "download": "Landroid/app/DownloadManager;", "jobscheduler": "Landroid/app/job/JobScheduler$Impl;",
        "captioning": "Landroid/view/accessibility/CaptioningManager;", "media_session": "Landroid/media/session/MediaSessionManager;", "input": "Landroid/hardware/input/InputManager;",
        "phone": "Landroid/telephony/TelephonyManager;", "user": "Landroid/os/UserManager;", "alarm": "Landroid/app/AlarmManager;",
    ]

    /// getSystemService(Class) で、表のクラスと違う名前（中身は別のクラス）のもの
    static let serviceAlias: [String: String] = ["Landroid/app/job/JobScheduler;": "jobscheduler", "Landroid/view/WindowManager;": "window"]

    func systemService(_ name: String, ctx: VMObject?) throws -> VMObject? {
        let env = android
        if name == "layout_inflater" {
            try invoke(try findClass("Landroid/view/LayoutInflater;").methods["from(Landroid/content/Context;)Landroid/view/LayoutInflater;"]!, args: [.ref(ctx)])
            return retR
        }
        if let o = env.services[name] { return o }
        guard let cn = VM.serviceClasses[name], let c = try? findClass(cn), c.dex != nil, let ctor = c.findMethod("<init>()V") else {
            log("無いシステムの機能: \(name)"); return nil
        }
        try ensureInit(c)
        let o = newObject(c)
        _ = try invoke(ctor, args: [.ref(o)])
        env.services[name] = o
        return o
    }

    /// Resources.Theme（Java）を作る。id = 0 ならいまのテーマ
    func newTheme(res: VMObject?, id: Int32) throws -> VMObject {
        let c = try findClass("Landroid/content/res/Resources$Theme;"); try ensureInit(c)
        let o = newObject(c)
        _ = try invoke(c.findMethod("<init>(Landroid/content/res/Resources;I)V")!, args: [.ref(o), .ref(res), .int(Int64(id))])
        return o
    }

    /// obtainStyledAttributes（dexvm.Styles.obtain に回す）。結果は retR
    func obtainStyled(res: VMObject?, theme: Int32, set: VMObject?, attrs: VMObject?, defAttr: Int32, defRes: Int32) throws {
        let c = try findClass("Ldexvm/Styles;"); try ensureInit(c)
        let th = theme != 0 ? theme : Int32(bitPattern: android.currentTheme)
        _ = try invoke(c.findMethod("obtain(Landroid/content/res/Resources;ILandroid/util/AttributeSet;[III)Landroid/content/res/TypedArray;")!,
                       args: [.ref(res), .int(Int64(th)), .ref(set), .ref(attrs), .int(Int64(defAttr)), .int(Int64(defRes))])
    }

    /// アプリ全体の Application（1 つだけ）
    func application() throws -> VMObject {
        let env = android
        if let a = env.appObj { return a }
        var c = try findClass("Landroid/app/Application;")
        if let n = env.appClass, let ac = try? findClass(n) { c = ac }
        try ensureInit(c)
        let o = newObject(c); env.appObj = o
        try invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
        return o
    }


    // MARK: APK を読み込む

    /// APK を開いて、dex を読み込む。起動する Activity の名前を返す
    @discardableResult
    public func loadApk(_ bytes: [UInt8]) throws -> String {
        let apk = try ApkFile(bytes)
        let env = try AndroidEnv(apk: apk)
        androidEnv = env
        vfs.mkdirs("/proc/self"); vfs.mkdirs("/data/user/0/" + env.packageName); vfs.mkdirs("/tmp")
        vfs.files["/proc/self/cmdline"] = Array(env.packageName.utf8) + [0]
        // 時間帯: タイムゾーンのデータベースは無いので「GMT+09:00」の形で（データが要らない）
        vfs.mkdirs("/etc"); vfs.files["/etc/timezone"] = Array("GMT+09:00".utf8)
        var n = 1
        while let d = try apk.read(n == 1 ? "classes.dex" : "classes\(n).dex") {
            if n == 1 && VM.hasR8Marker(d) {
                // R8 で小さくされたアプリ: ライブラリのクラスが名前を変えられたり混ぜられたりしているので、差し替えない（アプリの部品を動かす）
                minifiedApp = true
                log("R8 で小さくされたアプリです（androidx などはアプリ自身のものを使います）")
            }
            addDex(try DexFile(d))
            n += 1
        }
        if n == 1 { throw ApkError("classes.dex がありません") }
        log("APK: \(env.packageName)（\(env.label)）dex \(n - 1) 個、起動: \(env.launcher)")
        return env.launcher
    }

    /// 最初の Activity（ランチャー）を開く
    public func startActivity() throws {
        let env = android
        var intent: VMObject? = nil
        if let ic = try? findClass("Landroid/content/Intent;"), ic.dex != nil,
           let ctor = ic.findMethod("<init>(Ljava/lang/String;)V") {
            try ensureInit(ic)
            let it = newObject(ic)
            try invoke(ctor, args: [.ref(it), .ref(str("android.intent.action.MAIN"))])
            intent = it
        }
        // アプリ自身の Application を作って onCreate を呼ぶ（本物と同じく Activity より先）
        let app = try application()
        try invokeVirtual(app, "attachBaseContext(Landroid/content/Context;)V", args: [.ref(app)])
        // マニフェストの ContentProvider を作る（本物と同じく Application.onCreate の前。androidx.startup などが使う）
        if let pc = try? findClass("Ldexvm/Providers;") {
            try ensureInit(pc)
            try invoke(pc.findMethod("installAll(Landroid/content/Context;)V")!, args: [.ref(app)])
        }
        try invokeVirtual(app, "onCreate()V")
        env.pending.append(.start(env.launcher, intent, -1, nil))
        try settle()
    }

    /// Context のテーマ（重ねたテーマ → Activity のテーマ → いまのテーマ）
    func themeOf(_ ctx: VMObject?) -> UInt32 {
        if let c = ctx, let t = android.ctxThemes[ObjectIdentifier(c)] { return t.theme }
        return record(for: ctx)?.theme ?? android.currentTheme
    }

    func setCtxTheme(_ o: VMObject, _ theme: UInt32, base: VMObject?) {
        guard theme != 0 else { return }
        android.ctxThemes[ObjectIdentifier(o)] = (o, theme)
        android.overlayThemes.insert(theme)
    }

    func record(for obj: VMObject?) -> ActivityRecord? {
        guard let o = obj else { return nil }
        return android.stack.last { $0.obj === o }
    }

    /// 画面に一番上の Activity を出す
    func showTop() {
        let env = android
        guard let top = env.stack.last else { return }
        env.emit("T", top.title)
        env.emit("R", String(top.root?.domId ?? 0))
        emitBar(top)
    }

    /// startActivity・finish は、いまの出来事（クリックなど）が終わってから行う（本物の Android と同じ順番）
    func settle() throws {
        let env = android
        var n = 0
        while !env.pending.isEmpty && n < 64 {
            n += 1
            switch env.pending.removeFirst() {
            case .start(let name, let intent, let req, let caller): try launch(name, intent: intent, requestCode: req, caller: caller)
            case .finish(let rec): try destroy(rec)
            case .recreate(let rec): try recreate(rec)
            }
        }
        try performLayouts()
    }

    /// Activity の一生の知らせ（ActivityLifecycleCallbacks）を配る
    func lifecycle(_ r: ActivityRecord, _ m: String, bundle: Bool = false, state: VMObject? = nil) throws {
        for c in r.callbacks + android.appCallbacks {
            if bundle { try invokeVirtual(c, m + "(Landroid/app/Activity;Landroid/os/Bundle;)V", args: [.ref(r.obj), .ref(state)]) }
            else { try invokeVirtual(c, m + "(Landroid/app/Activity;)V", args: [.ref(r.obj)]) }
        }
    }
    func pause(_ r: ActivityRecord) throws {
        try lifecycle(r, "onActivityPrePaused"); try invokeVirtual(r.obj, "onPause()V"); try lifecycle(r, "onActivityPaused")
    }
    func stop(_ r: ActivityRecord) throws {
        try lifecycle(r, "onActivityPreStopped"); try invokeVirtual(r.obj, "onStop()V"); try lifecycle(r, "onActivityStopped")
    }
    func startResume(_ r: ActivityRecord, restart: Bool) throws {
        if restart { try invokeVirtual(r.obj, "onRestart()V") }
        try invokeVirtual(r.obj, "onStart()V"); try lifecycle(r, "onActivityStarted"); try lifecycle(r, "onActivityPostStarted")
        if !restart { try invokeVirtual(r.obj, "onPostCreate(Landroid/os/Bundle;)V", args: [.ref(nil)]) }
        try invokeVirtual(r.obj, "onResume()V"); try lifecycle(r, "onActivityResumed")
        try invokeVirtual(r.obj, "onPostResume()V"); try lifecycle(r, "onActivityPostResumed")
    }

    func launch(_ name: String, intent: VMObject?, requestCode: Int32, caller: ActivityRecord?) throws {
        let env = android
        let c = try findClass(name)
        try ensureInit(c)
        let prev = env.stack.last
        if let p = prev { try pause(p) }
        let act = newObject(c)
        let rec = ActivityRecord(obj: act, className: name, title: env.labels[name] ?? env.label)
        let ti = env.themeInfo(env.themes[name] ?? env.appTheme)
        rec.primary = ti.primary; rec.accent = ti.accent; rec.barShown = ti.bar
        rec.theme = env.themes[name] ?? env.appTheme
        rec.intent = intent; rec.requestCode = requestCode; rec.caller = caller
        env.stack.append(rec)
        log("Activity を開きます: \(name)（\(env.stack.count) 段目）")
        showTop()
        guard let ctor = c.findMethod("<init>()V") else { throw VMFatal(description: "\(c.name) に <init>() がありません") }
        try invoke(ctor, args: [.ref(act)])
        try invokeVirtual(act, "onCreate(Landroid/os/Bundle;)V", args: [.ref(nil)])
        try lifecycle(rec, "onActivityCreated", bundle: true); try lifecycle(rec, "onActivityPostCreated", bundle: true)
        try startResume(rec, restart: false)
        rec.created = true
        if !rec.finishing { try buildMenu(rec) }
        if let p = prev { try stop(p) }
    }

    func destroy(_ rec: ActivityRecord) throws {
        let env = android
        guard let i = env.stack.firstIndex(where: { $0 === rec }) else { return }
        let wasTop = i == env.stack.count - 1
        if wasTop { try pause(rec) }
        env.stack.remove(at: i)
        for d in env.dialogs where d.owner === rec { env.emit("w", String(d.view.domId)) }
        env.dialogs.removeAll { $0.owner === rec || $0.owner == nil }
        if wasTop, let top = env.stack.last {
            if rec.requestCode >= 0, rec.caller === top {
                try invokeVirtual(top.obj, "onActivityResult(IILandroid/content/Intent;)V",
                                  args: [.int(Int64(rec.requestCode)), .int(Int64(rec.resultCode)), .ref(rec.resultData)])
            }
            try startResume(top, restart: true)
            showTop()
        }
        if wasTop { try stop(rec) }
        try lifecycle(rec, "onActivityPreDestroyed"); try invokeVirtual(rec.obj, "onDestroy()V"); try lifecycle(rec, "onActivityDestroyed")
        if env.stack.isEmpty { env.emit("F") }
    }

    /// Activity.recreate: 本物と同じく、状態を Bundle に保存 → 今のものを終わらせる → 同じクラスを新しく作り、保存した状態で onCreate する
    func recreate(_ rec: ActivityRecord) throws {
        let env = android
        guard let i = env.stack.firstIndex(where: { $0 === rec }), !rec.finishing else { return }
        let wasTop = i == env.stack.count - 1
        let bc = try findClass("Landroid/os/Bundle;"); try ensureInit(bc)
        let state = newObject(bc); try invoke(bc.findMethod("<init>()V")!, args: [.ref(state)])
        if wasTop { try pause(rec) }
        try invokeVirtual(rec.obj, "onSaveInstanceState(Landroid/os/Bundle;)V", args: [.ref(state)])
        try lifecycle(rec, "onActivitySaveInstanceState", bundle: true, state: state)
        if wasTop { try stop(rec) }
        for d in env.dialogs where d.owner === rec { env.emit("w", String(d.view.domId)) }
        env.dialogs.removeAll { $0.owner === rec }
        rec.finishing = true
        try lifecycle(rec, "onActivityPreDestroyed"); try invokeVirtual(rec.obj, "onDestroy()V"); try lifecycle(rec, "onActivityDestroyed")
        // 新しく作る
        let c = rec.obj.cls
        let act = newObject(c)
        let nr = ActivityRecord(obj: act, className: rec.className, title: env.labels[rec.className] ?? env.label)
        nr.primary = rec.primary; nr.accent = rec.accent; nr.barShown = rec.barShown; nr.theme = rec.theme
        nr.intent = rec.intent; nr.requestCode = rec.requestCode; nr.caller = rec.caller
        for r in env.stack where r.caller === rec { r.caller = nr }
        env.stack[i] = nr
        log("Activity を作り直します: \(rec.className)")
        if wasTop { showTop() }
        guard let ctor = c.findMethod("<init>()V") else { throw VMFatal(description: "\(c.name) に <init>() がありません") }
        try invoke(ctor, args: [.ref(act)])
        try invokeVirtual(act, "onCreate(Landroid/os/Bundle;)V", args: [.ref(state)])
        try lifecycle(nr, "onActivityCreated", bundle: true, state: state); try lifecycle(nr, "onActivityPostCreated", bundle: true, state: state)
        try invokeVirtual(act, "onStart()V"); try lifecycle(nr, "onActivityStarted"); try lifecycle(nr, "onActivityPostStarted")
        try invokeVirtual(act, "onRestoreInstanceState(Landroid/os/Bundle;)V", args: [.ref(state)])
        try invokeVirtual(act, "onPostCreate(Landroid/os/Bundle;)V", args: [.ref(state)])
        if wasTop {
            try invokeVirtual(act, "onResume()V"); try lifecycle(nr, "onActivityResumed")
            try invokeVirtual(act, "onPostResume()V"); try lifecycle(nr, "onActivityPostResumed")
        } else {
            try stop(nr)
        }
        nr.created = true
        if !nr.finishing { try buildMenu(nr) }
    }

    /// Intent の行き先の Activity を、いまの出来事のあとで開く
    func requestStart(_ intent: VMObject?, requestCode: Int32, from: VMObject?) throws {
        let it = try nn(intent)
        try invokeVirtual(it, "dexvmTarget()Ljava/lang/String;")
        guard let target = (retR as? VMString)?.string else {
            warnOnce("行き先の無い Intent（\(try toJavaString(it))）はまだ開けません")
            throw try makeThrow("Landroid/content/ActivityNotFoundException;", "No Activity found to handle " + (try toJavaString(it)))
        }
        let desc = "L" + target.map { $0 == "." ? "/" : $0 } + ";"
        guard (try? findClass(desc)) != nil else {
            throw try makeThrow("Landroid/content/ActivityNotFoundException;", "Unable to find explicit activity class {\(target)}")
        }
        android.pending.append(.start(desc, it, requestCode, record(for: from) ?? android.stack.last))
    }

    func requestFinish(_ act: VMObject?) {
        guard let r = record(for: act), !r.finishing else { return }
        r.finishing = true
        android.pending.append(.finish(r))
    }

    /// 戻るボタン
    public func back() throws {
        if let d = android.dialogs.last {
            try invokeVirtual(d.obj, "dexvmBack()V")
            try settle()
            return
        }
        guard let top = android.stack.last else { return }
        try invokeVirtual(top.obj, "onBackPressed()V")
        try settle()
    }

    /// 保存した文字を、ページから受け取る（「名前 TAB 中身」の行。\ \n \t は書き換え済み）
    public func setSaved(_ text: String) {
        let env = android
        for line in text.split(separator: "\n") {
            let f = line.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
            guard f.count == 2 else { continue }
            func unesc(_ s: Substring) -> String {
                var o = "", esc = false
                for ch in s {
                    if esc { o.append(ch == "n" ? "\n" : ch == "t" ? "\t" : ch); esc = false }
                    else if ch == "\\" { esc = true } else { o.append(ch) }
                }
                return o
            }
            env.saved[unesc(f[0])] = unesc(f[1])
        }
    }

    // MARK: ページからの出来事

    public func click(_ domId: Int) throws {
        guard let v = android.views[domId], v.enabled else { return }
        try performClick(v)
        try settle()
    }

    /// 長押し。受け止めたら true
    public func longClick(_ domId: Int) throws -> Bool {
        guard let v = android.views[domId], v.enabled, let l = v.onLongClick else { return false }
        try invokeVirtual(l, "onLongClick(Landroid/view/View;)Z", args: [.ref(v)])
        let r = retP != 0
        try settle()
        return r
    }

    static let compoundKinds: Set<String> = ["CheckBox", "RadioButton", "Switch"]

    /// チェックボックスの印を変える。RadioGroup の中のラジオボタンなら、ほかを外す
    func setChecked(_ v: VMView, _ on: Bool) throws {
        if v.checked == on { return }
        v.checked = on
        android.emit("p", String(v.domId), "checked", on ? "1" : "0")
        if let l = v.onChecked {
            try invokeVirtual(l, "onCheckedChanged(Landroid/widget/CompoundButton;Z)V", args: [.ref(v), .int(on ? 1 : 0)])
        }
        if on, v.kind == "RadioButton", let g = v.parent, let rg = try? findClass("Landroid/widget/RadioGroup;"), g.cls.isSubclass(of: rg) {
            for c in g.children where c !== v && c.kind == "RadioButton" && c.checked { try setChecked(c, false) }
            if let l = g.onChecked {
                try invokeVirtual(l, "onCheckedChanged(Landroid/widget/RadioGroup;I)V", args: [.ref(g), .int(Int64(v.androidId))])
            }
        }
    }

    func performClick(_ v: VMView) throws {
        if VM.compoundKinds.contains(v.kind) {
            try setChecked(v, v.kind == "RadioButton" ? true : !v.checked)
        }
        if let l = v.onClick {
            try invokeVirtual(l, "onClick(Landroid/view/View;)V", args: [.ref(v)])
        } else if let name = v.xmlOnClick, let act = record(for: v.context)?.obj ?? android.activity {
            guard let m = act.cls.findVirtual(name + "(Landroid/view/View;)V") else {
                throw try makeThrow("Ljava/lang/IllegalStateException;", "onClick のメソッド \(name)(View) がありません")
            }
            try invoke(m, args: [.ref(act), .ref(v)])
        }
    }

    public func setTextFromUser(_ domId: Int, _ s: String) {
        guard let v = android.views[domId] else { return }
        let old = v.text
        v.text = Array(s.utf16)
        if !v.watchers.isEmpty {
            do { try notifyTextChanged(v, old); try settle() } catch { warnOnce("TextWatcher で例外: \(error)") }
        }
    }

    /// 入力欄で Enter を押した。本物の TextView と同じく、まずキーの Enter（IME_NULL と KeyEvent）を知らせ、
    /// 受け取られなければ、ソフトキーボードの決定（imeOptions の動作。無ければ完了 = 6）を知らせる
    public func editorAction(_ domId: Int) {
        guard let v = android.views[domId], let l = v.tvRefs["#edAct"] else { return }
        do {
            let kc = try findClass("Landroid/view/KeyEvent;"); try ensureInit(kc)
            let ke = newObject(kc)
            try invoke(kc.findMethod("<init>(II)V")!, args: [.ref(ke), .int(0), .int(66)])
            let m = "onEditorAction(Landroid/widget/TextView;ILandroid/view/KeyEvent;)Z"
            try invokeVirtual(l, m, args: [.ref(v), .int(0), .ref(ke)])
            if retP == 0 {
                var act = Int64((v.tvInts["#ime"] ?? 0) & 0xff)
                if act == 0 { act = 6 }
                try invokeVirtual(l, m, args: [.ref(v), .int(act), .ref(nil)])
            }
            try settle()
        } catch { warnOnce("Enter の知らせで例外: \(error)") }
    }

    /// 文字が変わったことを TextWatcher に知らせる（本物と同じ before → on → after の順）
    func notifyTextChanged(_ v: VMView, _ old: [UInt16]) throws {
        let CS = "Ljava/lang/CharSequence;"
        for w in v.watchers {
            try invokeVirtual(w, "beforeTextChanged(\(CS)III)V", args: [.ref(str(old)), .int(0), .int(Int64(old.count)), .int(Int64(v.text.count))])
        }
        for w in v.watchers {
            try invokeVirtual(w, "onTextChanged(\(CS)III)V", args: [.ref(str(v.text)), .int(0), .int(Int64(old.count)), .int(Int64(v.text.count))])
        }
        let e = try editable(v)
        for w in v.watchers { try invokeVirtual(w, "afterTextChanged(Landroid/text/Editable;)V", args: [.ref(e)]) }
    }

    /// TextView の文字を Editable（SpannableStringBuilder）にする
    func editable(_ v: VMView) throws -> VMObject {
        let c = try findClass("Landroid/text/SpannableStringBuilder;"); try ensureInit(c)
        let o = newObject(c)
        try invoke(c.findMethod("<init>(Ljava/lang/CharSequence;)V")!, args: [.ref(o), .ref(str(v.text))])
        return o
    }

    /// 時間が来たタイマーを動かす。次のタイマーまでのミリ秒（無ければ -1）を返す
    public func tick() throws -> Int {
        let env = android
        let now = javaNanos() / 1_000_000
        // この回に動かすのは、始めた時にあった仕事だけ（自分をすぐまた入れる仕事で止まらないように）
        let lastSeq = env.timerSeq
        while let i = env.timers.indices.filter({ env.timers[$0].seq <= lastSeq })
                .min(by: { (env.timers[$0].at, env.timers[$0].seq) < (env.timers[$1].at, env.timers[$1].seq) }),
              env.timers[i].at <= now {
            let t = env.timers.remove(at: i)
            try invokeVirtual(t.r, "run()V")
            try settle()
        }
        guard let next = env.timers.map({ $0.at }).min() else { return -1 }
        return Int(max(0, next - now))
    }

    /// 待っている間（park・wait・sleep・onSpinWait）に、ほかの仕事を 1 つ動かす（スレッドが 1 本なので、待つ相手の仕事をここで進める）。
    /// deadline（Java の時計の ns）までに動く仕事だけ。先の時刻の仕事なら、時計をその時刻まで進めてから動かす。nil なら期限なし。動かしたら true
    func pumpOne(deadline: Int64? = nil) throws -> Bool {
        guard let env = androidEnv else { return try runOneRealThread() }   // 本物モード: start() されたスレッドを 1 つ
        guard pumpDepth < 24, let i = env.timers.indices.min(by: { (env.timers[$0].at, env.timers[$0].seq) < (env.timers[$1].at, env.timers[$1].seq) })
        else { return false }
        let atNs = env.timers[i].at * 1_000_000
        if let d = deadline, atNs > d { return false }
        skipTime(nanos: atNs - javaNanos())
        let t = env.timers.remove(at: i)
        // 仕事は主スレッドから始まる（裏の仕事は自分で Host.runAs する）
        let saved = threadStack; threadStack = []
        pumpDepth += 1; defer { pumpDepth -= 1; threadStack = saved }
        // 前倒しで動かした仕事の例外は、その仕事のもの（本物では別のスレッドか、あとの順番で起きる）。待っている側には渡さない
        do { try invokeVirtual(t.r, "run()V") } catch let e as JavaThrow {
            log("待っている間に動かした仕事で受け止められなかった例外: " + throwableText(e.obj))
        }
        return true
    }

    func post(_ r: VMObject, delay: Int64) {
        let env = android
        env.timerSeq += 1
        env.timers.append((at: javaNanos() / 1_000_000 + max(0, delay), seq: env.timerSeq, r: r))
    }

    // MARK: 部品を作る・XML から組み立てる

    func registerView(_ v: VMView) {
        android.views[v.domId] = v
        android.emit("c", String(v.domId), v.kind)
        // ImageButton（ツールバーの ≡ など）は、ふつう背景が透明（押したときの波だけ）
        var c: VMClass? = v.cls
        while let k = c { if k.name == "Landroid/widget/ImageButton;" { android.emit("p", String(v.domId), "bg", "0"); break }; c = k.superClass }
    }

    /// レイアウト（res/layout/xxx.xml）を組み立てる
    public func inflate(_ layoutId: Int32, ctx: VMObject?, parent: VMView?, attach: Bool) throws -> VMView {
        let env = android
        guard let res = env.res, case .string(let path)? = res.values[UInt32(bitPattern: layoutId)] else {
            throw try makeThrow("Landroid/content/res/Resources$NotFoundException;", "layout 0x" + String(UInt32(bitPattern: layoutId), radix: 16))
        }
        guard let bytes = try env.apk.read(path) else {
            throw try makeThrow("Landroid/content/res/Resources$NotFoundException;", path)
        }
        let xml = try BinaryXml.parse(bytes)
        if env.inInclude {
            // <include>: 中の部品をそのまま親に足し、include の id・大きさ・visibility で上書きする（本物と同じ）
            env.inInclude = false
            guard let p = parent, let inc = env.includeEl else { return try buildView(xml, ctx: ctx, parent: parent) }
            if xml.name == "merge" { for c in xml.children { try buildView(c, ctx: ctx, parent: p) }; return p }
            let v = try buildView(xml, ctx: ctx, parent: p)
            let ia = inc.attrs.filter { $0.name != "layout" }
            if ia.contains(where: { $0.name == "layout_width" }) && ia.contains(where: { $0.name == "layout_height" }) {
                applyAttrs(v, inc)
                try xmlLp(for: v, in: p) { try attributeSet(inc) }
                if realLayout { requestLayout(v) }
            } else {
                for a in ia {
                    if a.name == "id", case .ref(let id) = a.value { v.androidId = Int32(bitPattern: id); env.emit("p", String(v.domId), "aid", String(v.androidId)) }
                    if a.name == "visibility", case .int(let i) = a.value { setVisibility(v, VM.xmlVisibility(i)) }
                }
            }
            return v
        }
        if xml.name == "merge", let p = parent {
            for c in xml.children { try buildView(c, ctx: ctx, parent: p) }
            return p
        }
        let v = try buildView(xml, ctx: ctx, parent: attach ? parent : nil)
        // 親を渡して付けないとき、本物は親の generateLayoutParams(attrs) で LayoutParams だけ付ける
        if !attach, let p = parent { try xmlLp(for: v, in: p) { try attributeSet(xml) } }
        return (attach && parent != nil) ? parent! : v
    }

    @discardableResult
    func buildView(_ el: XmlElement, ctx: VMObject?, parent: VMView?) throws -> VMView {
        if el.name == "include", case .ref(let lid)? = el.attr("layout") {
            android.inInclude = true; android.includeEl = el
            defer { android.inInclude = false; android.includeEl = nil }
            return try inflate(Int32(bitPattern: lid), ctx: ctx, parent: parent, attach: false)
        }
        // android:theme のある部品は、そのテーマを重ねた Context で作る（中の部品も同じ）
        var ctx = ctx
        if let r = android.res, case .ref(let t)? = el.attrs.first(where: { $0.id == 0x01010000 })?.value, t != 0, r.values[t] != nil || r.names[t] != nil {
            let w = try findClass("Landroid/view/ContextThemeWrapper;"); try ensureInit(w)
            let o = newObject(w)
            try invoke(w.findMethod("<init>(Landroid/content/Context;I)V")!, args: [.ref(o), .ref(ctx), .int(Int64(Int32(bitPattern: t)))])
            ctx = o
        }
        let cname: String
        // <view class="クラス名"> は、class に書いた部品を作る（本物の LayoutInflater と同じ）
        var tag = el.name
        if tag == "view", case .string(let c)? = el.attr("class"), !c.isEmpty { tag = c }
        if tag.contains(".") {
            cname = "L" + tag.map { $0 == "." ? "/" : $0 } + ";"
        } else if ["View", "ViewGroup", "ViewStub", "SurfaceView", "TextureView"].contains(tag) {
            cname = "Landroid/view/\(tag);"
        } else {
            cname = "Landroid/widget/\(tag);"
        }
        var cls: VMClass
        do { cls = try findClass(cname) } catch {
            warnOnce("未実装の部品: \(el.name)（ふつうの View で代わりに出します）")
            cls = try findClass("Landroid/view/View;")
        }
        try ensureInit(cls)
        let obj = newObject(cls)
        guard let v = obj as? VMView else { throw VMFatal(description: "\(el.name) は View ではありません") }
        // 本物の View は、コンストラクタの中で XML と style="…" の背景をもう持っている（アプリが getBackground を見ることがある）
        if let bg = el.attrs.first(where: { $0.id == 0x010100d4 })?.value { v.bgSrc = bg }
        if case .ref(let sid)? = el.attr("style"), sid != 0 {
            if v.bgSrc == nil, let x = android.res?.themeValue(sid, [0x010100d4]) { v.bgSrc = x }
            applyStyle(v, defStyleAttr: 0, defStyleRes: sid)
        }
        if cls.dex != nil {
            // アプリが作った部品: コンストラクタ (Context, AttributeSet) か (Context) を呼ぶ
            if let c = cls.findMethod("<init>(Landroid/content/Context;Landroid/util/AttributeSet;)V") {
                try invoke(c, args: [.ref(v), .ref(ctx), .ref(try attributeSet(el))])
            } else if let c = cls.findMethod("<init>(Landroid/content/Context;)V") {
                try invoke(c, args: [.ref(v), .ref(ctx)])
            }
        }
        v.context = ctx
        let prevTheme = android.resolveTheme; android.resolveTheme = themeOf(ctx)
        applyAttrs(v, el)
        android.resolveTheme = prevTheme
        if let p = parent { try xmlLp(for: v, in: p) { try attributeSet(el) } }
        if let p = parent { addChild(p, v, -1) }
        for c in el.children { try buildView(c, ctx: ctx, parent: v) }
        if cls.dex != nil { try invokeVirtual(v, "onFinishInflate()V") }
        return v
    }

    /// View の 3・4 引数のコンストラクタ: 決まった style（defStyleAttr・defStyleRes）の View の値（最小の大きさ・余白・背景）を使う
    func applyStyle(_ v: VMView, defStyleAttr: UInt32, defStyleRes: UInt32) {
        let env = android
        guard let r = env.res else { return }
        let theme = env.currentTheme
        var style: UInt32 = 0
        if defStyleAttr != 0, case .ref(let id)? = r.themeValue(theme, [defStyleAttr]) { style = id }
        if style == 0 { style = defStyleRes }
        guard style != 0 else { return }
        func val(_ attr: UInt32) -> ResValue? {
            guard var x = r.themeValue(style, [attr]) else { return nil }
            if case .attr(let a) = x { guard let y = r.themeValue(theme, [a]) else { return nil }; x = y }
            return x
        }
        if let x = val(0x01010140), let d = env.dimen(x) { v.minH = Int32((d * 2).rounded()) }
        if let x = val(0x0101013f), let d = env.dimen(x) { v.minW = Int32((d * 2).rounded()) }
        var pads: [Float]? = nil
        if let x = val(0x010100d5), let d = env.dimen(x) { pads = [d, d, d, d] }
        for (i, at) in [(0, UInt32(0x010100d6)), (1, 0x010100d7), (2, 0x010100d8), (3, 0x010100d9), (0, 0x010103b3), (2, 0x010103b4)] {
            if let x = val(at), let d = env.dimen(x) { pads = pads ?? [0, 0, 0, 0]; pads![i] = d }
        }
        if let p = pads {
            env.emit("p", String(v.domId), "pad", p.map { String($0) }.joined(separator: ","))
            v.pad = p.map { Int32(($0 * 2).rounded()) }
        }
        if let x = val(0x010100d4) {
            if v.bgSrc == nil && v.tvRefs["#bg"] == nil { v.bgSrc = x }
            if let c = env.color(x) { env.emit("p", String(v.domId), "bg", String(c)) }
            else if let d = env.drawable(x) { env.emit("p", String(v.domId), "bgd", d.code) }
        }
    }

    /// XML の要素 1 つを AttributeSet（dexvm.ResXml）にする
    func attributeSet(_ el: XmlElement) throws -> VMObject {
        let env = android
        let idx = env.xmlElems.firstIndex { $0 === el } ?? { env.xmlElems.append(el); return env.xmlElems.count - 1 }()
        let c = try findClass("Ldexvm/ResXml;"); try ensureInit(c)
        _ = try invoke(c.findMethod("forElement(I)Ldexvm/ResXml;")!, args: [.int(Int64(idx))])
        return retR!
    }

    func applyAttrs(_ v: VMView, _ el: XmlElement) {
        let env = android
        var lpW: Float = -2, lpH: Float = -2, weight: Float = 0
        var margins: [Float] = [0, 0, 0, 0]
        var pads: [Float]? = nil
        var lgrav: Int32 = -1
        var cons: [String] = []
        for a in el.attrs {
            let val = a.value
            switch a.name {
            case "id":
                if case .ref(let id) = val { v.androidId = Int32(bitPattern: id) }
            case "layout_width": lpW = layoutSize(val)
            case "layout_height": lpH = layoutSize(val)
                if case .attr(let a) = val, dbgAttr { print("DBGA attr \(a) theme=\(env.currentTheme) tv=\(String(describing: env.res?.themeValue(env.currentTheme, [a]))) -> \(lpH)") }
            case "layout_weight": if case .float(let f) = val { weight = f }
            case "layout_gravity": if case .int(let g) = val { lgrav = g }
            case "layout_margin": if let d = env.dimen(val) { margins = [d, d, d, d] }
            case "layout_marginLeft", "layout_marginStart": if let d = env.dimen(val) { margins[0] = d }
            case "layout_marginTop": if let d = env.dimen(val) { margins[1] = d }
            case "layout_marginRight", "layout_marginEnd": if let d = env.dimen(val) { margins[2] = d }
            case "layout_marginBottom": if let d = env.dimen(val) { margins[3] = d }
            case "layout_marginHorizontal": if let d = env.dimen(val) { margins[0] = d; margins[2] = d }
            case "layout_marginVertical": if let d = env.dimen(val) { margins[1] = d; margins[3] = d }
            case "padding": if let d = env.dimen(val) { pads = [d, d, d, d] }
            case "paddingLeft", "paddingStart": if let d = env.dimen(val) { pads = pads ?? [0, 0, 0, 0]; pads![0] = d }
            case "paddingTop": if let d = env.dimen(val) { pads = pads ?? [0, 0, 0, 0]; pads![1] = d }
            case "paddingRight", "paddingEnd": if let d = env.dimen(val) { pads = pads ?? [0, 0, 0, 0]; pads![2] = d }
            case "paddingBottom": if let d = env.dimen(val) { pads = pads ?? [0, 0, 0, 0]; pads![3] = d }
            case "paddingHorizontal": if let d = env.dimen(val) { pads = pads ?? [0, 0, 0, 0]; pads![0] = d; pads![2] = d }
            case "paddingVertical": if let d = env.dimen(val) { pads = pads ?? [0, 0, 0, 0]; pads![1] = d; pads![3] = d }
            case "orientation": if case .int(let o) = val { v.orientation = o; env.emit("p", String(v.domId), "orient", String(o)) }
            case "gravity": if case .int(let g) = val { env.emit("p", String(v.domId), "gravity", String(g)) }
            case "text":
                v.text = Array(env.resString(val).utf16)
                env.emit("p", String(v.domId), "text", env.resString(val))
            case "hint":
                v.hint = Array(env.resString(val).utf16)
                env.emit("p", String(v.domId), "hint", env.resString(val))
            case "textSize": if let d = env.dimen(val) { env.emit("p", String(v.domId), "textSize", String(d)) }
            case "textColor":
                if let c = env.color(val) { v.textColor = c; env.emit("p", String(v.domId), "textColor", String(c)) }
            case "background":
                if v.tvRefs["#bg"] == nil { v.bgSrc = val }
                if let c = env.color(val) { env.emit("p", String(v.domId), "bg", String(c)) }
                else if let d = env.drawable(val) { env.emit("p", String(v.domId), "bgd", d.code) }
                else { env.emit("p", String(v.domId), "bg", "0") }   // 描けない背景（中身の無い ripple など）は透明
            case "drawableLeft", "drawableStart", "drawableTop", "drawableRight", "drawableEnd", "drawableBottom",
                 "drawableLeftCompat", "drawableStartCompat", "drawableTopCompat", "drawableRightCompat", "drawableEndCompat", "drawableBottomCompat":
                if let d = env.drawable(val) {
                    let i = a.name.contains("Top") ? 1 : a.name.contains("Right") || a.name.contains("End") ? 2 : a.name.contains("Bottom") ? 3 : 0
                    if d.code.hasPrefix("f:") { env.emit("i", d.code) }
                    env.emit("p", String(v.domId), "cd\(i)", "\(d.width),\(d.height);\(d.code)")
                }
            case "drawablePadding": if let d = env.dimen(val) { env.emit("p", String(v.domId), "cdp", String(d)) }
            case "src", "srcCompat":
                if let d = env.drawable(val) { env.showImage(v, d) }
            case "scaleType": if case .int(let s) = val { env.emit("p", String(v.domId), "scale", String(s)) }
            case "textStyle": if case .int(let s) = val { env.emit("p", String(v.domId), "bold", String(s & 1)) }
            case "textAllCaps": if case .bool(let b) = val { env.emit("p", String(v.domId), "caps", b ? "1" : "0") }
            case "onClick": if case .string(let s) = val { v.xmlOnClick = s; env.emit("p", String(v.domId), "clickable", "1") }
            case "visibility": if case .int(let i) = val { setVisibility(v, VM.xmlVisibility(i)) }
            case "enabled": if case .bool(let b) = val { v.enabled = b; env.emit("p", String(v.domId), "enabled", b ? "1" : "0") }
            case "inputType": if case .int(let i) = val { env.emit("p", String(v.domId), "input", String(i)) }
            case "singleLine": if case .bool(true) = val { v.tvInts["MaxLines"] = 1; env.emit("p", String(v.domId), "maxl", "1") }
            case "imeOptions": if case .int(let i) = val { v.tvInts["#ime"] = Int32(truncatingIfNeeded: i) }
            case "maxLines", "lines": if case .int(let n) = val { v.tvInts["MaxLines"] = n; env.emit("p", String(v.domId), "maxl", String(n)) }
            case "style":
                // 見た目の種類（OutlinedButton など）はページの CSS のクラスで
                if case .ref(let sid) = val, let nm = env.res?.names[sid] { env.emit("p", String(v.domId), "sty", nm) }
            case "checked": if case .bool(let b) = val { v.checked = b; env.emit("p", String(v.domId), "checked", b ? "1" : "0") }
            default:
                // ConstraintLayout の決まり（layout_constraintXxx_toYyyOf など）は、まとめてページへ
                if a.name.hasPrefix("layout_constraint") || a.name.hasPrefix("layout_goneMargin") {
                    switch val {
                    case .ref(let id): cons.append("\(a.name)=\(Int32(bitPattern: id))")
                    case .int(let i): cons.append("\(a.name)=\(i == 0 ? "P" : String(i))")
                    case .float(let f): cons.append("\(a.name)=\(f)")
                    case .string(let t): cons.append("\(a.name)=\(t)")
                    default: if let d = env.dimen(val) { cons.append("\(a.name)=\(d)") }
                    }
                }
            }
        }
        if v.androidId != -1 { env.emit("p", String(v.domId), "aid", String(v.androidId)) }
        if !cons.isEmpty { env.emit("p", String(v.domId), "cl", cons.joined(separator: ";")) }
        env.emit("p", String(v.domId), "lp", lpString(lpW, lpH, weight, margins, lgrav))
        v.hasLp = true
        v.xmlLp = [lpW, lpH, weight] + margins + [Float(lgrav)]
        if let p = pads {
            env.emit("p", String(v.domId), "pad", p.map { String($0) }.joined(separator: ","))
            v.pad = p.map { Int32(($0 * 2).rounded()) }
        }
    }

    func layoutSize(_ v: ResValue) -> Float {
        switch v {
        case .int(let i): return Float(i)   // -1 match_parent, -2 wrap_content
        default: return android.dimen(v) ?? -2
        }
    }

    func lpString(_ w: Float, _ h: Float, _ weight: Float, _ m: [Float], _ g: Int32) -> String {
        "\(w),\(h),\(weight),\(m[0]),\(m[1]),\(m[2]),\(m[3]),\(g)"
    }

    func addChild(_ p: VMView, _ c: VMView, _ index: Int) {
        if let old = c.parent { removeChild(old, c) }
        if index < 0 || index >= p.children.count { p.children.append(c) } else { p.children.insert(c, at: index) }
        c.parent = p
        c.posSent = ""; c.laidOut = false
        android.emit("a", String(p.domId), String(c.domId), String(index))
        requestLayout(c)
    }

    func removeChild(_ p: VMView, _ c: VMView) {
        p.children.removeAll { $0 === c }
        c.parent = nil
        android.emit("r", String(p.domId), String(c.domId))
        requestLayout(p)
    }

    /// XML の android:visibility は visible=0 / invisible=1 / gone=2。View の値（0 / 4 / 8）にする（本物の VISIBILITY_FLAGS）
    static func xmlVisibility(_ i: Int32) -> Int32 { i == 1 ? 4 : i == 2 ? 8 : i }

    func setVisibility(_ v: VMView, _ i: Int32) {
        let was = v.visibility
        v.visibility = i
        android.emit("p", String(v.domId), "vis", String(i))
        if (was == 8) != (i == 8) { requestLayout(v) }
    }

    func findView(_ root: VMView?, _ id: Int32) -> VMView? {
        guard let r = root else { return nil }
        if r.androidId == id { return r }
        for c in r.children { if let f = findView(c, id) { return f } }
        return nil
    }

    func setContent(_ v: VMView, for act: VMObject?) {
        guard let rec = record(for: act) ?? android.stack.last else { return }
        rec.root = v
        if rec === android.stack.last { android.emit("R", String(v.domId)) }
        requestLayout(v)
    }
}

// MARK: - クラスたち

extension Builtins {
    static let viewParentMethods: [(String, String)] = {
        let V = "Landroid/view/View;"
        return [("getParent", "()Landroid/view/ViewParent;"), ("isLayoutRequested", "()Z"), ("requestLayout", "()V"),
                ("requestDisallowInterceptTouchEvent", "(Z)V"),
                ("notifySubtreeAccessibilityStateChanged", "(\(V)\(V)I)V"), ("onDescendantInvalidated", "(\(V)\(V))V"),
                ("onNestedFling", "(\(V)FFZ)Z"), ("onNestedPreFling", "(\(V)FF)Z"), ("onNestedPreScroll", "(\(V)II[I)V"),
                ("onNestedScroll", "(\(V)IIII)V"), ("onNestedScrollAccepted", "(\(V)\(V)I)V"), ("onStartNestedScroll", "(\(V)\(V)I)Z"),
                ("onStopNestedScroll", "(\(V))V"), ("getNestedScrollAxes", "()I"),
                ("requestSendAccessibilityEvent", "(\(V)Landroid/view/accessibility/AccessibilityEvent;)Z"),
                ("childDrawableStateChanged", "(\(V))V"), ("focusableViewAvailable", "(\(V))V"),
                ("requestTransparentRegion", "(\(V))V"), ("recomputeViewAttributes", "(\(V))V"),
                ("childHasTransientStateChanged", "(\(V)Z)V"), ("onNestedPrePerformAccessibilityAction", "(\(V)ILandroid/os/Bundle;)Z")]
    }()
}

extension Builtins {
    static func installAndroid(_ vm: VM) {
        let CTX = "Landroid/content/Context;", CS = "Ljava/lang/CharSequence;", V = "Landroid/view/View;"

        // 小さなものたち
        vm.defineInterface("Landroid/util/AttributeSet;") { b in
            b.abstractMethod("getAttributeCount", "()I")
            b.abstractMethod("getAttributeName", "(I)Ljava/lang/String;")
            b.abstractMethod("getAttributeNamespace", "(I)Ljava/lang/String;")
            b.abstractMethod("getAttributeValue", "(I)Ljava/lang/String;")
            b.abstractMethod("getAttributeValue", "(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;")
            b.abstractMethod("getPositionDescription", "()Ljava/lang/String;")
            b.abstractMethod("getAttributeNameResource", "(I)I")
            b.abstractMethod("getAttributeListValue", "(Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;I)I")
            b.abstractMethod("getAttributeBooleanValue", "(Ljava/lang/String;Ljava/lang/String;Z)Z")
            b.abstractMethod("getAttributeResourceValue", "(Ljava/lang/String;Ljava/lang/String;I)I")
            b.abstractMethod("getAttributeIntValue", "(Ljava/lang/String;Ljava/lang/String;I)I")
            b.abstractMethod("getAttributeUnsignedIntValue", "(Ljava/lang/String;Ljava/lang/String;I)I")
            b.abstractMethod("getAttributeFloatValue", "(Ljava/lang/String;Ljava/lang/String;F)F")
            b.abstractMethod("getAttributeListValue", "(I[Ljava/lang/String;I)I")
            b.abstractMethod("getAttributeBooleanValue", "(IZ)Z")
            b.abstractMethod("getAttributeResourceValue", "(II)I")
            b.abstractMethod("getAttributeIntValue", "(II)I")
            b.abstractMethod("getAttributeUnsignedIntValue", "(II)I")
            b.abstractMethod("getAttributeFloatValue", "(IF)F")
            b.abstractMethod("getIdAttribute", "()Ljava/lang/String;")
            b.abstractMethod("getClassAttribute", "()Ljava/lang/String;")
            b.abstractMethod("getIdAttributeResourceValue", "(I)I")
            b.abstractMethod("getStyleAttribute", "()I")
        }
        vm.defineInterface("Landroid/view/ViewParent;") { b in
            for (n, d) in Builtins.viewParentMethods { b.abstractMethod(n, d) }
        }
        vm.defineInterface("Landroid/view/ViewManager;")
        vm.defineInterface("Landroid/view/View$OnClickListener;") { b in b.abstractMethod("onClick", "(\(V))V") }
        vm.defineInterface("Landroid/view/View$OnLongClickListener;") { b in b.abstractMethod("onLongClick", "(\(V))Z") }
        vm.defineInterface("Landroid/view/View$OnTouchListener;")
        vm.defineInterface("Landroid/view/View$OnAttachStateChangeListener;")
        vm.defineInterface("Landroid/widget/Checkable;")
        vm.defineInterface("Landroid/content/ComponentCallbacks;")
        vm.defineInterface("Landroid/content/ComponentCallbacks2;", extends: ["Landroid/content/ComponentCallbacks;"])
        vm.defineInterface("Landroid/view/View$OnCreateContextMenuListener;")
        vm.defineInterface("Landroid/view/View$OnFocusChangeListener;")
        vm.defineInterface("Landroid/view/View$OnKeyListener;")
        vm.defineInterface("Landroid/view/View$OnApplyWindowInsetsListener;")
        vm.defineInterface("Landroid/widget/TextView$OnEditorActionListener;") { b in
            b.abstractMethod("onEditorAction", "(Landroid/widget/TextView;ILandroid/view/KeyEvent;)Z")
        }
        vm.defineClass("Landroid/view/View$AccessibilityDelegate;") { b in b.method("<init>", "()V") { _, _ in } }
        // よく使われる、ほかの「知らせを受ける係」（中身はアプリが書く）
        for (n, ms) in [("Landroid/view/ViewGroup$OnHierarchyChangeListener;", [("onChildViewAdded", "(\(V)\(V))V"), ("onChildViewRemoved", "(\(V)\(V))V")]),
                        ("Landroid/view/View$OnLayoutChangeListener;", [("onLayoutChange", "(\(V)IIIIIIII)V")]),
                        ("Landroid/view/View$OnScrollChangeListener;", [("onScrollChange", "(\(V)IIII)V")]),
                        ("Landroid/view/View$OnGenericMotionListener;", [("onGenericMotion", "(\(V)Landroid/view/MotionEvent;)Z")]),
                        ("Landroid/view/View$OnDragListener;", [("onDrag", "(\(V)Landroid/view/DragEvent;)Z")]),
                        ("Landroid/view/View$OnContextClickListener;", [("onContextClick", "(\(V))Z")]),
                        ("Landroid/view/View$OnHoverListener;", [("onHover", "(\(V)Landroid/view/MotionEvent;)Z")]),
                        ("Landroid/view/View$OnSystemUiVisibilityChangeListener;", [("onSystemUiVisibilityChange", "(I)V")]),
                        ("Landroid/view/View$OnUnhandledKeyEventListener;", [("onUnhandledKeyEvent", "(\(V)Landroid/view/KeyEvent;)Z")])] where vm.classes[n] == nil {
            vm.defineInterface(n) { b in for (m, d) in ms { b.abstractMethod(m, d) } }
        }
        vm.defineClass("Landroid/content/res/Resources$NotFoundException;", super: "Ljava/lang/RuntimeException;")
        vm.defineClass("Landroid/content/ActivityNotFoundException;", super: "Ljava/lang/RuntimeException;")

        // 保存（Java の dexvm.Host の native を、ここで作る）
        vm.natives["Ldexvm/Host;", default: [:]]["hint(Landroid/view/View;)Ljava/lang/String;"] = { vm, a in
            let v = try vm.nn(vm.aR(a, 0)) as! VMView; vm.ret(v.hint.isEmpty ? nil : vm.str(v.hint))
        }
        vm.natives["Ldexvm/Host;", default: [:]]["cls(Landroid/view/View;Ljava/lang/String;)V"] = { vm, a in
            let v = try vm.nn(vm.aR(a, 0)) as! VMView
            vm.android.emit("p", String(v.domId), "cls", try vm.toJavaString(vm.aR(a, 1)))
        }
        // XML（AttributeSet・XmlResourceParser 用）: kind 0 = リソースの XML ファイル、1 = 覚えた要素 1 つ
        vm.natives["Ldexvm/Host;", default: [:]]["xmlData(II)[Ljava/lang/Object;"] = { vm, a in
            let env = vm.android
            let kind = vm.aI(a, 0), id = vm.aI(a, 1)
            var root: XmlElement? = nil
            var single = false
            if kind == 1 { if id >= 0 && Int(id) < env.xmlElems.count { root = env.xmlElems[Int(id)]; single = true } }
            else {
                let rid = UInt32(bitPattern: id)
                if let c = env.xmlCache[rid] { root = c }
                else if let r = env.res, case .string(let path)? = r.values[rid].map({ r.resolve($0) }), let d = try env.apk.read(path) {
                    root = try BinaryXml.parse(d); env.xmlCache[rid] = root
                }
            }
            guard let top = root else { throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "xml 0x" + String(UInt32(bitPattern: id), radix: 16)) }
            // 出来事の並び: 2 = 始まり、3 = 終わり、4 = 文字
            var ev: [Int64] = [], names: [VMObject?] = [], aStart: [Int64] = [], aCount: [Int64] = []
            var an: [VMObject?] = [], ans: [VMObject?] = [], astr: [VMObject?] = [], aid: [Int64] = [], at: [Int64] = [], ad: [Int64] = [], ares: [Int64] = [], aunit: [Int64] = []
            func walk(_ el: XmlElement) {
                ev.append(2); names.append(vm.str(el.name)); aStart.append(Int64(an.count)); aCount.append(Int64(el.attrs.count))
                for x in el.attrs {
                    an.append(vm.str(x.name)); ans.append(vm.str(x.ns)); aid.append(Int64(x.id))
                    // 文字にした値（getAttributeValue 用）
                    var raw: String
                    switch x.value {
                    case .ref(let r): raw = "@" + String(r)
                    case .attr(let r): raw = "?" + String(r)
                    case .string(let t): raw = t
                    case .bool(let b): raw = b ? "true" : "false"
                    case .color(let c): raw = "#" + String(c, radix: 16)
                    default: raw = x.value.description
                    }
                    astr.append(vm.str(raw))
                    switch x.value {
                    case .ref(let r): at.append(1); ad.append(Int64(Int32(bitPattern: r))); ares.append(Int64(Int32(bitPattern: r))); aunit.append(0)
                    case .attr(let r): at.append(2); ad.append(Int64(Int32(bitPattern: r))); ares.append(0); aunit.append(0)
                    default:
                        let e = env.encode(x.value) ?? (0, 0, nil, 0, 0)
                        at.append(Int64(e.0)); ad.append(Int64(e.1)); ares.append(Int64(e.3)); aunit.append(Int64(e.4))
                    }
                }
                if let t = el.text { ev.append(4); names.append(vm.str(t)); aStart.append(0); aCount.append(0) }
                if !single { for c in el.children { walk(c) } }
                ev.append(3); names.append(vm.str(el.name)); aStart.append(0); aCount.append(0)
            }
            walk(top)
            func ia(_ v: [Int64]) throws -> VMArray { let x = try vm.newArray("[I", v.count); x.p.setAll(v); return x }
            func sa(_ v: [VMObject?]) throws -> VMArray { let x = try vm.newArray("[Ljava/lang/String;", v.count); x.r = v; return x }
            let out = try vm.newArray("[Ljava/lang/Object;", 12)
            out.r = [try ia(ev), try sa(names), try ia(aStart), try ia(aCount), try sa(an), try sa(ans), try sa(astr), try ia(aid), try ia(at), try ia(ad), try ia(ares), try ia(aunit)]
            vm.ret(out)
        }
        // style の中（style = 0 ならいまのテーマ）の attr の値。out = [型, 中身, リソース番号, 単位, 見つかった]
        vm.natives["Ldexvm/Host;", default: [:]]["resolveAttr(II[I)Ljava/lang/String;"] = { vm, a in
            let env = vm.android
            let style = UInt32(bitPattern: vm.aI(a, 0)), attr = UInt32(bitPattern: vm.aI(a, 1))
            let out = try vm.nn(vm.aR(a, 2)) as! VMArray
            var v: ResValue?
            if style == 0 { v = env.res.flatMap { $0.themeValue(env.currentTheme, [attr]) } }
            else if (style == env.resolveTheme || env.overlayThemes.contains(style)) && style != env.currentTheme {
                // 重ねるテーマ（ThemeOverlay）に無い attr は、土台のテーマ（Activity のテーマ）から
                v = env.res?.themeValue(style, [attr], defaults: false) ?? env.res?.themeValue(env.currentTheme, [attr])
            } else { v = env.bagValue(style, attr) }
            guard let vv = v, let e = env.encode(vv) else { out.p[4] = 0; vm.ret(nil as VMObject?); return }
            out.p[0] = Int64(e.0); out.p[1] = Int64(e.1); out.p[2] = Int64(e.3); out.p[3] = Int64(e.4); out.p[4] = 1
            vm.ret(e.2.map { vm.str($0) })
        }
        // 動画・音: Java の MediaCodec・AudioTrack → ページの WebCodecs・Web Audio（vm.mediaHook）
        vm.natives["Ldexvm/Host;", default: [:]]["media(II[BIIJI)I"] = { vm, a in
            let op = vm.aI(a, 0), id = vm.aI(a, 1)
            let arr = vm.aR(a, 2) as? VMArray
            let off = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            let x = vm.aJ(a, 5), b = vm.aI(a, 7)
            guard let hook = vm.mediaHook else { vm.ret(Int32(-1)); return }
            var buf = [UInt8](repeating: 0, count: max(0, len))
            if let arr, len > 0, off >= 0, off + len <= arr.p.count {
                for i in 0..<len { buf[i] = UInt8(truncatingIfNeeded: arr.p[off + i]) }
            }
            let r = hook(op, id, &buf, Double(x), b)
            if let arr, len > 0, off >= 0, off + len <= arr.p.count {
                for i in 0..<len { arr.p[off + i] = Int64(Int8(bitPattern: buf[i])) }
            }
            vm.ret(r)
        }
        vm.natives["Ldexvm/Host;", default: [:]]["viewId(Landroid/view/View;)I"] = { vm, a in
            let v = vm.aR(a, 0) as? VMView; vm.ret(Int32(v?.domId ?? 0))
        }
        vm.natives["Ldexvm/Host;", default: [:]]["setResolveTheme(I)I"] = { vm, a in
            let old = vm.android.resolveTheme; vm.android.resolveTheme = UInt32(bitPattern: vm.aI(a, 0)); vm.ret(Int32(bitPattern: old))
        }
        // リソース番号 → 値（resolveAttr と同じ形）
        vm.natives["Ldexvm/Host;", default: [:]]["resValue(I[I)Ljava/lang/String;"] = { vm, a in
            let out = try vm.nn(vm.aR(a, 1)) as! VMArray
            guard let e = vm.android.encode(.ref(UInt32(bitPattern: vm.aI(a, 0)))) else { out.p[4] = 0; vm.ret(nil as VMObject?); return }
            out.p[0] = Int64(e.0); out.p[1] = Int64(e.1); out.p[2] = Int64(e.3); out.p[3] = Int64(e.4); out.p[4] = 1
            vm.ret(e.2.map { vm.str($0) })
        }
        vm.natives["Ldexvm/Styles;", default: [:]]["resources()Landroid/content/res/Resources;"] = { vm, _ in
            let env = vm.android
            if env.resourcesObj == nil { env.resourcesObj = VMObject(cls: try vm.findClass("Landroid/content/res/Resources;")) }
            vm.ret(env.resourcesObj)
        }
        vm.natives["Ldexvm/Host;", default: [:]]["displayMetrics()Landroid/util/DisplayMetrics;"] = { vm, _ in vm.ret(try vm.displayMetrics()) }
        vm.natives["Ldexvm/Host;", default: [:]]["setRoot(Ljava/lang/Object;Landroid/view/View;)V"] = { vm, a in
            if let v = vm.aR(a, 1) as? VMView { vm.setContent(v, for: vm.aR(a, 0)) }
        }
        vm.natives["Ldexvm/Host;", default: [:]]["themeId()I"] = { vm, _ in vm.ret(Int32(bitPattern: vm.android.currentTheme)) }
        vm.natives["Ldexvm/Host;", default: [:]]["resName(I)Ljava/lang/String;"] = { vm, a in
            vm.ret(vm.android.res?.names[UInt32(bitPattern: vm.aI(a, 0))].map { vm.str($0) })
        }
        vm.natives["Ldexvm/Host;", default: [:]]["resId(Ljava/lang/String;)I"] = { vm, a in
            vm.ret(Int32(bitPattern: vm.android.res?.id(named: try vm.nnS(vm.aR(a, 0)).string) ?? 0))
        }
        vm.natives["Ldexvm/Host;", default: [:]]["packageName()Ljava/lang/String;"] = { vm, _ in vm.ret(vm.android.packageName) }
        // マニフェストの値: tag（manifest・application・activity・service・provider・receiver）、name（クラス名。null なら最初のもの）、attr
        vm.natives["Ldexvm/Host;", default: [:]]["manifestAttr(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;"] = { vm, a in
            let env = vm.android
            let tag = try vm.toJavaString(vm.aR(a, 0))
            let want = (vm.aR(a, 1) as? VMString)?.string
            let attr = try vm.toJavaString(vm.aR(a, 2))
            func full(_ n: String) -> String { n.hasPrefix(".") ? env.packageName + n : (n.contains(".") ? n : env.packageName + "." + n) }
            var found: XmlElement? = nil
            func walk(_ e: XmlElement) {
                if found != nil { return }
                if e.name == tag {
                    if want == nil { found = e; return }
                    if case .string(let n)? = e.attr("name"), full(n) == want { found = e; return }
                }
                for c in e.children { walk(c) }
            }
            walk(env.manifest)
            guard let e = found, let v = e.attr(attr) else { vm.ret(nil as VMObject?); return }
            vm.ret(env.resString(v))
        }
        // マニフェストの tag の要素の名前（クラス名）を全部
        vm.natives["Ldexvm/Host;", default: [:]]["manifestNames(Ljava/lang/String;)[Ljava/lang/String;"] = { vm, a in
            let env = vm.android
            let tag = try vm.toJavaString(vm.aR(a, 0))
            var out: [String] = []
            func walk(_ e: XmlElement) {
                if e.name == tag, case .string(let n)? = e.attr("name") { out.append(n.hasPrefix(".") ? env.packageName + n : (n.contains(".") ? n : env.packageName + "." + n)) }
                for c in e.children { walk(c) }
            }
            walk(env.manifest)
            vm.ret(try vm.stringArray(out.map { Array($0.utf16) }))
        }
        // マニフェストの要素の meta-data: [名前, 値, 名前, 値, …]（値の先頭 1 文字が種類: i 数・b 真偽・s 文字）
        vm.natives["Ldexvm/Host;", default: [:]]["tintSpec(Ljava/lang/String;I)Ljava/lang/String;"] = { vm, a in
            vm.ret(vm.android.tintSpec(try vm.nnS(vm.aR(a, 0)).string, vm.aI(a, 1)))
        }
        vm.natives["Ldexvm/Host;", default: [:]]["runAs(Ljava/lang/Thread;Ljava/lang/Runnable;)V"] = { vm, a in
            var t = vm.aR(a, 0)
            if t == nil {
                if vm.workerThread == nil {
                    let w = VMObject(cls: try vm.findClass("Ljava/lang/Thread;")); w.fr[1] = vm.str("pool-1-thread-1"); vm.workerThread = w
                }
                t = vm.workerThread
            }
            vm.threadStack.append(t!)
            defer { vm.threadStack.removeLast() }
            if let r = vm.aR(a, 1) { try vm.invokeVirtual(r, "run()V") }
        }
        vm.natives["Ldexvm/Host;", default: [:]]["manifestMeta(Ljava/lang/String;Ljava/lang/String;)[Ljava/lang/String;"] = { vm, a in
            let env = vm.android
            let tag = try vm.toJavaString(vm.aR(a, 0))
            let want = (vm.aR(a, 1) as? VMString)?.string
            func full(_ n: String) -> String { n.hasPrefix(".") ? env.packageName + n : (n.contains(".") ? n : env.packageName + "." + n) }
            var found: XmlElement? = nil
            func walk(_ e: XmlElement) {
                if found != nil { return }
                if e.name == tag {
                    if want == nil { found = e; return }
                    if case .string(let n)? = e.attr("name"), full(n) == want { found = e; return }
                }
                for c in e.children { walk(c) }
            }
            walk(env.manifest)
            var items: [String] = []
            for m in found?.children ?? [] where m.name == "meta-data" {
                guard case .string(let k)? = m.attr("name") else { continue }
                var v = "s"
                if let r = m.attr("resource"), case .ref(let id) = r { v = "i\(Int32(bitPattern: id))" }
                else if let x = m.attr("value") {
                    switch x {
                    case .int(let i): v = "i\(i)"
                    case .bool(let b): v = "b\(b)"
                    case .ref(let id): v = "i\(Int32(bitPattern: id))"
                    default: v = "s" + env.resString(x)
                    }
                }
                items.append(k); items.append(v)
            }
            vm.ret(try vm.stringArray(items.map { Array($0.utf16) }))
        }
        vm.natives["Landroid/app/Application;", default: [:]]["registerActivityLifecycleCallbacks(Landroid/app/Application$ActivityLifecycleCallbacks;)V"] = { vm, a in
            if let c = vm.aR(a, 1) { vm.android.appCallbacks.append(c) }
        }
        vm.natives["Landroid/app/Application;", default: [:]]["unregisterActivityLifecycleCallbacks(Landroid/app/Application$ActivityLifecycleCallbacks;)V"] = { vm, a in
            let c = vm.aR(a, 1); vm.android.appCallbacks.removeAll { $0 === c }
        }
        vm.natives["Ldexvm/Host;", default: [:]]["apkFile(Ljava/lang/String;)[B"] = { vm, a in
            // APK の中のファイル（META-INF/services など）
            guard let d = try vm.android.apk.read(try vm.nnS(vm.aR(a, 0)).string) else { vm.ret(nil as VMObject?); return }
            let arr = try vm.newArray("[B", d.count)
            for (i, x) in d.enumerated() { arr.p[i] = Int64(Int8(bitPattern: x)) }
            vm.ret(arr)
        }
        vm.natives["Ldexvm/Host;", default: [:]]["apkList(Ljava/lang/String;)[Ljava/lang/String;"] = { vm, a in
            let dir = try vm.nnS(vm.aR(a, 0)).string
            var seen = Set<String>()
            for n in vm.android.apk.names where n.hasPrefix(dir) && n.count > dir.count {
                let rest = n.dropFirst(dir.count)
                seen.insert(String(rest.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)[0]))
            }
            vm.ret(try vm.stringArray(seen.sorted().map { Array($0.utf16) }))
        }
        vm.natives["Ldexvm/Host;", default: [:]]["randomBytes([B)V"] = { vm, a in
            let arr = try vm.nn(vm.aR(a, 0)) as! VMArray
            for i in 0..<arr.p.count { arr.p[i] = Int64(Int8(bitPattern: UInt8.random(in: 0...255))) }
        }
        vm.natives["Ldexvm/Host;", default: [:]]["scrollTo(Landroid/view/View;)V"] = { vm, a in
            let v = try vm.nn(vm.aR(a, 0)) as! VMView
            vm.android.emit("p", String(v.domId), "show", "1")
        }
        vm.natives["Ldexvm/Host;", default: [:]]["themeColor(Ljava/lang/Object;I)I"] = { vm, a in
            let r = vm.record(for: vm.aR(a, 0)) ?? vm.android.stack.last
            vm.ret((vm.aI(a, 1) == 0 ? r?.primary : r?.accent) ?? 0)
        }
        vm.natives["Ldexvm/Host;", default: [:]]["load(Ljava/lang/String;)Ljava/lang/String;"] = { vm, a in
            let k = try vm.nnS(vm.aR(a, 0)).string
            vm.ret(vm.android.saved[k].map { vm.str($0) })
        }
        vm.natives["Ldexvm/Host;", default: [:]]["save(Ljava/lang/String;Ljava/lang/String;)V"] = { vm, a in
            let k = try vm.nnS(vm.aR(a, 0)).string, v = try vm.nnS(vm.aR(a, 1)).string
            vm.android.saved[k] = v
            vm.android.emit("S", k, v)
        }

        vm.defineClass("Landroid/util/Log;") { b in
            for (n, lv) in [("v", "V"), ("d", "D"), ("i", "I"), ("w", "W"), ("e", "E")] {
                b.staticMethod(n, "(Ljava/lang/String;Ljava/lang/String;)I") { vm, a in
                    vm.output("[Log.\(lv)] \(try vm.toJavaString(vm.aR(a, 0))): \(try vm.toJavaString(vm.aR(a, 1)))\n")
                    vm.ret(Int32(0))
                }
                b.staticMethod(n, "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I") { vm, a in
                    // 本物の logcat と同じく、例外は場所（at …）と原因（Caused by）も出す
                    try vm.invoke(try vm.findClass("Landroid/util/Log;").findMethod("getStackTraceString(Ljava/lang/Throwable;)Ljava/lang/String;")!, args: [.ref(vm.aR(a, 2))])
                    let st = try vm.toJavaString(vm.retR)
                    vm.output("[Log.\(lv)] \(try vm.toJavaString(vm.aR(a, 0))): \(try vm.toJavaString(vm.aR(a, 1)))\n\(st)\n")
                    vm.ret(Int32(0))
                }
            }
            b.staticMethod("w", "(Ljava/lang/String;Ljava/lang/Throwable;)I") { vm, a in
                vm.output("[Log.W] \(try vm.toJavaString(vm.aR(a, 0))): \(try vm.toJavaString(vm.aR(a, 1)))\n"); vm.ret(Int32(0))
            }
            b.staticMethod("wtf", "(Ljava/lang/String;Ljava/lang/String;)I") { vm, a in
                vm.output("[Log.WTF] \(try vm.toJavaString(vm.aR(a, 0))): \(try vm.toJavaString(vm.aR(a, 1)))\n"); vm.ret(Int32(0))
            }
            b.staticMethod("println", "(ILjava/lang/String;Ljava/lang/String;)I") { vm, a in
                vm.output("[Log] \(try vm.toJavaString(vm.aR(a, 1))): \(try vm.toJavaString(vm.aR(a, 2)))\n"); vm.ret(Int32(0))
            }
            b.staticMethod("isLoggable", "(Ljava/lang/String;I)Z") { vm, _ in vm.ret(false) }
            b.staticMethod("getStackTraceString", "(Ljava/lang/Throwable;)Ljava/lang/String;") { vm, a in
                // 例外・作られた場所・原因（Caused by）を順に
                var out: [String] = [], t = vm.aR(a, 0), n = 0
                while let e = t, n < 8 {
                    out.append((n == 0 ? "" : "Caused by: ") + (try vm.toJavaString(e)))
                    if let f = e.cls.findField("dexvmTrace"), let tr = e.fr[f.slot] as? VMString, !tr.string.isEmpty { out.append(tr.string) }
                    try vm.invokeVirtual(e, "getCause()Ljava/lang/Throwable;")
                    let c = vm.retR; t = c === e ? nil : c; n += 1
                }
                vm.ret(vm.str(out.joined(separator: "\n")))
            }
        }

        vm.defineClass("Landroid/graphics/Color;") { b in
            b.staticMethod("rgb", "(III)I") { vm, a in
                vm.ret(Int32(bitPattern: 0xff00_0000) | (vm.aI(a, 0) & 255) << 16 | (vm.aI(a, 1) & 255) << 8 | (vm.aI(a, 2) & 255))
            }
            b.staticMethod("argb", "(IIII)I") { vm, a in
                vm.ret((vm.aI(a, 0) & 255) << 24 | (vm.aI(a, 1) & 255) << 16 | (vm.aI(a, 2) & 255) << 8 | (vm.aI(a, 3) & 255))
            }
            b.staticMethod("red", "(I)I") { vm, a in vm.ret((vm.aI(a, 0) >> 16) & 255) }
            b.staticMethod("green", "(I)I") { vm, a in vm.ret((vm.aI(a, 0) >> 8) & 255) }
            b.staticMethod("blue", "(I)I") { vm, a in vm.ret(vm.aI(a, 0) & 255) }
            b.staticMethod("alpha", "(I)I") { vm, a in vm.ret((vm.aI(a, 0) >> 24) & 255) }
            b.staticMethod("parseColor", "(Ljava/lang/String;)I") { vm, a in
                var s = try vm.nnS(vm.aR(a, 0)).string.lowercased()
                let names: [String: UInt32] = ["black": 0xff000000, "white": 0xffffffff, "red": 0xffff0000, "green": 0xff00ff00,
                                               "blue": 0xff0000ff, "yellow": 0xffffff00, "gray": 0xff888888, "grey": 0xff888888,
                                               "cyan": 0xff00ffff, "magenta": 0xffff00ff, "transparent": 0]
                if let n = names[s] { vm.ret(Int32(bitPattern: n)); return }
                guard s.hasPrefix("#"), var v = UInt32(s.dropFirst(), radix: 16) else {
                    throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Unknown color")
                }
                s = String(s.dropFirst())
                if s.count == 6 { v |= 0xff00_0000 } else if s.count != 8 {
                    throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Unknown color")
                }
                vm.ret(Int32(bitPattern: v))
            }
        }

        // Looper・Handler（タイマー）。Looper は 1 つだけ（同じかどうかを == で比べるアプリがある）
        func mainLooper(_ vm: VM) throws -> VMObject {
            if let l = vm.android.looperObj { return l }
            let l = VMObject(cls: try vm.findClass("Landroid/os/Looper;")); vm.android.looperObj = l; return l
        }
        vm.defineClass("Landroid/os/Looper;") { b in
            b.staticMethod("getMainLooper", "()Landroid/os/Looper;") { vm, _ in vm.ret(try mainLooper(vm)) }
            // 裏の仕事（Host.runAs の中）は Looper を持たない（本物と同じ。Coil などは「主スレッドか」をこれで見る）
            b.staticMethod("myLooper", "()Landroid/os/Looper;") { vm, _ in vm.ret(vm.threadStack.isEmpty ? try mainLooper(vm) : nil) }
            // 主スレッド（Host.runAs で裏の仕事をしている間は、今のスレッドとは別に見える）
            b.method("getThread", "()Ljava/lang/Thread;") { vm, _ in
                if vm.mainThread == nil {
                    let t = VMObject(cls: try vm.findClass("Ljava/lang/Thread;")); t.fr[1] = vm.str("main"); vm.mainThread = t
                }
                vm.ret(vm.mainThread)
            }
            b.method("isCurrentThread", "()Z") { vm, _ in vm.ret(vm.threadStack.isEmpty) }
            b.method("getQueue", "()Landroid/os/MessageQueue;") { vm, _ in vm.ret(nil as VMObject?) }
            b.staticMethod("prepare", "()V") { _, _ in }
            b.staticMethod("loop", "()V") { _, _ in }
        }
        // Handler は framework の Java（android/os/Handler.java）。土台の Host.post・cancel だけここに
        vm.natives["Ldexvm/Host;", default: [:]]["post(Ljava/lang/Runnable;J)V"] = { vm, a in vm.post(try vm.nn(vm.aR(a, 0)), delay: vm.aJ(a, 1)) }
        vm.natives["Ldexvm/Host;", default: [:]]["cancel(Ljava/lang/Runnable;)V"] = { vm, a in
            let r = vm.aR(a, 0); vm.android.timers.removeAll { $0.r === r }
        }

        // Resources
        vm.defineClass("Landroid/content/res/Resources;") { b in
            // システムの Resources（DexVM ではアプリのものと同じ。言語・画面の設定を読むのに使われる）
            b.staticMethod("getSystem", "()Landroid/content/res/Resources;") { vm, _ in
                let env = vm.android
                if env.resourcesObj == nil { env.resourcesObj = VMObject(cls: try vm.findClass("Landroid/content/res/Resources;")) }
                vm.ret(env.resourcesObj)
            }
            func val(_ vm: VM, _ id: Int32) throws -> ResValue {
                guard let r = vm.android.res, let v = r.values[UInt32(bitPattern: id)] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "0x" + String(UInt32(bitPattern: id), radix: 16))
                }
                return r.resolve(v)
            }
            b.method("getString", "(I)Ljava/lang/String;") { vm, a in vm.ret(vm.android.resString(try val(vm, vm.aI(a, 1)))) }
            b.method("getText", "(I)\(CS)") { vm, a in vm.ret(vm.android.resString(try val(vm, vm.aI(a, 1)))) }
            b.method("getColor", "(I)I") { vm, a in vm.ret(vm.android.color(try val(vm, vm.aI(a, 1))) ?? 0) }
            b.method("getColor", "(ILandroid/content/res/Resources$Theme;)I") { vm, a in vm.ret(vm.android.color(try val(vm, vm.aI(a, 1))) ?? 0) }
            // 寸法は px（1dp = 2px）で返す
            b.method("getDimension", "(I)F") { vm, a in vm.ret((vm.android.dimen(try val(vm, vm.aI(a, 1))) ?? 0) * 2) }
            b.method("getDimensionPixelSize", "(I)I") { vm, a in vm.ret(Int32(((vm.android.dimen(try val(vm, vm.aI(a, 1))) ?? 0) * 2).rounded())) }
            b.method("getDimensionPixelOffset", "(I)I") { vm, a in vm.ret(Int32((vm.android.dimen(try val(vm, vm.aI(a, 1))) ?? 0) * 2)) }
            b.method("getFloat", "(I)F") { vm, a in
                switch try val(vm, vm.aI(a, 1)) { case .float(let f): vm.ret(f); case .int(let i): vm.ret(Float(i)); default: vm.ret(Float(0)) }
            }
            b.method("getFraction", "(III)F") { vm, a in
                if case .fraction(let f) = try val(vm, vm.aI(a, 1)) { vm.ret(f * Float(vm.aI(a, 2))) } else { vm.ret(Float(0)) }
            }
            b.method("getColorStateList", "(I)Landroid/content/res/ColorStateList;") { vm, a in
                let c = try vm.findClass("Landroid/content/res/ColorStateList;"); try vm.ensureInit(c)
                try vm.invoke(c.findMethod("valueOf(I)Landroid/content/res/ColorStateList;")!, args: [.int(Int64(vm.android.color(try val(vm, vm.aI(a, 1))) ?? 0))])
            }
            b.method("getColorStateList", "(ILandroid/content/res/Resources$Theme;)Landroid/content/res/ColorStateList;") { vm, a in
                let c = try vm.findClass("Landroid/content/res/ColorStateList;"); try vm.ensureInit(c)
                try vm.invoke(c.findMethod("valueOf(I)Landroid/content/res/ColorStateList;")!, args: [.int(Int64(vm.android.color(try val(vm, vm.aI(a, 1))) ?? 0))])
            }
            // XML（XmlResourceParser）
            let xmlOpen: NativeFn = { vm, a in
                let c = try vm.findClass("Ldexvm/ResXml;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                _ = try vm.invoke(c.findMethod("<init>(II)V")!, args: [.ref(o), .int(0), .int(Int64(vm.aI(a, 1)))])
                vm.ret(o)
            }
            b.method("getXml", "(I)Landroid/content/res/XmlResourceParser;", xmlOpen)
            b.method("getLayout", "(I)Landroid/content/res/XmlResourceParser;", xmlOpen)
            b.method("getAnimation", "(I)Landroid/content/res/XmlResourceParser;", xmlOpen)
            b.method("newTheme", "()Landroid/content/res/Resources$Theme;") { vm, a in
                vm.ret(try vm.newTheme(res: vm.aR(a, 0), id: 0))
            }
            b.method("obtainAttributes", "(Landroid/util/AttributeSet;[I)Landroid/content/res/TypedArray;") { vm, a in
                try vm.obtainStyled(res: vm.aR(a, 0), theme: 0, set: vm.aR(a, 1), attrs: vm.aR(a, 2), defAttr: 0, defRes: 0)
            }
            b.method("obtainTypedArray", "(I)Landroid/content/res/TypedArray;") { vm, a in
                // 配列のリソース（<array>）を TypedArray に
                guard let r = vm.android.res, let bag = r.bags[UInt32(bitPattern: vm.aI(a, 1))] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "array")
                }
                let c = try vm.findClass("Landroid/content/res/TypedArray;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                _ = try vm.invoke(c.findMethod("<init>(Landroid/content/res/Resources;I)V")!, args: [.ref(o), .ref(vm.aR(a, 0)), .int(Int64(bag.count))])
                func arr(_ n: String) -> VMArray { o.fr[o.cls.findField(n)!.slot] as! VMArray }
                let ty = arr("type"), da = arr("data"), ri = arr("resId"), un = arr("unit"), st = arr("str")
                for (i, item) in bag.enumerated() {
                    guard let e = vm.android.encode(item.1) else { continue }
                    ty.p[i] = Int64(e.0); da.p[i] = Int64(e.1); ri.p[i] = Int64(e.3); un.p[i] = Int64(e.4); st.r[i] = e.2.map { vm.str($0) }
                }
                vm.ret(o)
            }
            b.method("getIntArray", "(I)[I") { vm, a in
                guard let r = vm.android.res, let bag = r.bags[UInt32(bitPattern: vm.aI(a, 1))] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "array")
                }
                let arr = try vm.newArray("[I", bag.count)
                for (i, item) in bag.enumerated() { if case .int(let x) = r.resolve(item.1) { arr.p[i] = Int64(x) } }
                vm.ret(arr)
            }
            b.method("getIdentifier", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)I") { vm, a in
                var n = try vm.nnS(vm.aR(a, 1)).string
                if let c = n.firstIndex(of: ":") { n = String(n[n.index(after: c)...]) }
                if !n.contains("/"), let t = (vm.aR(a, 2) as? VMString)?.string { n = t + "/" + n }
                vm.ret(Int32(bitPattern: vm.android.res?.id(named: n) ?? 0))
            }
            func resName(_ vm: VM, _ a: Int) throws -> String {
                guard let n = vm.android.res?.names[UInt32(bitPattern: vm.aI(a, 1))] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "0x" + String(UInt32(bitPattern: vm.aI(a, 1)), radix: 16))
                }
                return n
            }
            b.method("getResourceName", "(I)Ljava/lang/String;") { vm, a in vm.ret(vm.android.packageName + ":" + (try resName(vm, a))) }
            b.method("getResourceEntryName", "(I)Ljava/lang/String;") { vm, a in vm.ret(String((try resName(vm, a)).split(separator: "/").last ?? "")) }
            b.method("getResourceTypeName", "(I)Ljava/lang/String;") { vm, a in vm.ret(String((try resName(vm, a)).split(separator: "/").first ?? "")) }
            b.method("getResourcePackageName", "(I)Ljava/lang/String;") { vm, a in _ = try resName(vm, a); vm.ret(vm.android.packageName) }
            b.method("getValue", "(ILandroid/util/TypedValue;Z)V") { vm, a in
                guard let e = vm.android.encode(.ref(UInt32(bitPattern: vm.aI(a, 1)))) else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "0x" + String(UInt32(bitPattern: vm.aI(a, 1)), radix: 16))
                }
                let tv = try vm.nn(vm.aR(a, 2))
                vm.setFieldI(tv, "type", e.0); vm.setFieldI(tv, "data", e.0 == 5 ? Int32(bitPattern: (Float(bitPattern: UInt32(bitPattern: e.1)) * (e.4 == 0 ? 1 : 2)).bitPattern) : e.1)
                vm.setFieldI(tv, "resourceId", e.3)
                if let st = e.2, let f = tv.cls.findField("string") { tv.fr[f.slot] = vm.str(st) }
            }
            // 数で変わる文字（plurals）: 日本語は other だけ、英語は 1 なら one
            func plural(_ vm: VM, _ id: Int32, _ n: Int32) throws -> String {
                guard let r = vm.android.res, let bag = r.bags[UInt32(bitPattern: id)] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "plurals 0x" + String(UInt32(bitPattern: id), radix: 16))
                }
                let pick = bag.first { $0.0 == (n == 1 ? 0x0100_0006 : n == 0 ? 0x0100_0005 : 0x0100_0004) } ?? bag.first { $0.0 == 0x0100_0004 } ?? bag.first
                return pick.map { vm.android.resString(r.resolve($0.1)) } ?? ""
            }
            b.method("getQuantityString", "(II)Ljava/lang/String;") { vm, a in vm.ret(try plural(vm, vm.aI(a, 1), vm.aI(a, 2))) }
            b.method("getQuantityText", "(II)Ljava/lang/CharSequence;") { vm, a in vm.ret(try plural(vm, vm.aI(a, 1), vm.aI(a, 2))) }
            b.method("getQuantityString", "(II[Ljava/lang/Object;)Ljava/lang/String;") { vm, a in
                let f = try plural(vm, vm.aI(a, 1), vm.aI(a, 2))
                try vm.invoke(try vm.findClass("Ljava/lang/String;").findMethod("format(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/String;")!, args: [.ref(vm.str(f)), .ref(vm.aR(a, 3))])
            }
            b.method("getString", "(I[Ljava/lang/Object;)Ljava/lang/String;") { vm, a in
                let f = vm.android.resString(try val(vm, vm.aI(a, 1)))
                try vm.invoke(try vm.findClass("Ljava/lang/String;").findMethod("format(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/String;")!, args: [.ref(vm.str(f)), .ref(vm.aR(a, 2))])
            }
            b.method("getInteger", "(I)I") { vm, a in
                if case .int(let i) = try val(vm, vm.aI(a, 1)) { vm.ret(i) } else { vm.ret(Int32(0)) }
            }
            func array(_ vm: VM, _ id: Int32) throws -> [String] {
                guard let r = vm.android.res, let bag = r.bags[UInt32(bitPattern: id)] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "array 0x" + String(UInt32(bitPattern: id), radix: 16))
                }
                return bag.map { vm.android.resString(r.resolve($0.1)) }
            }
            b.method("getStringArray", "(I)[Ljava/lang/String;") { vm, a in
                let items = try array(vm, vm.aI(a, 1))
                let arr = try vm.newArray("[Ljava/lang/String;", items.count) as! VMArray
                for (i, s) in items.enumerated() { arr.r[i] = vm.str(s) }
                vm.ret(arr)
            }
            b.method("getTextArray", "(I)[\(CS)") { vm, a in
                let items = try array(vm, vm.aI(a, 1))
                let arr = try vm.newArray("[\(CS)", items.count) as! VMArray
                for (i, s) in items.enumerated() { arr.r[i] = vm.str(s) }
                vm.ret(arr)
            }
            b.method("getDrawable", "(I)Landroid/graphics/drawable/Drawable;") { vm, a in vm.ret(try vm.drawableObj(vm.aI(a, 1))) }
            b.method("getDrawable", "(ILandroid/content/res/Resources$Theme;)Landroid/graphics/drawable/Drawable;") { vm, a in
                vm.ret(try vm.drawableObj(vm.aI(a, 1)))
            }
            b.method("getDisplayMetrics", "()Landroid/util/DisplayMetrics;") { vm, _ in vm.ret(try vm.displayMetrics()) }
            b.method("getConfiguration", "()Landroid/content/res/Configuration;") { vm, _ in
                let c = try vm.findClass("Landroid/content/res/Configuration;"); try vm.ensureInit(c)
                let o = vm.newObject(c); try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
                let env = vm.android
                vm.setFieldI(o, "screenWidthDp", Int32(env.screenW / 2)); vm.setFieldI(o, "screenHeightDp", Int32(env.screenH / 2))
                vm.setFieldI(o, "orientation", env.screenW > env.screenH ? 2 : 1)
                vm.ret(o)
            }
            b.method("getBoolean", "(I)Z") { vm, a in
                if case .bool(let x) = try val(vm, vm.aI(a, 1)) { vm.ret(x) } else { vm.ret(false) }
            }
        }

        // Context（Activity の親）。よく使うものはここに置く
        vm.defineClass(CTX, access: 0x0401) { b in
            b.method("<init>", "()V") { _, _ in }
            b.method("getResources", "()Landroid/content/res/Resources;") { vm, _ in
                let env = vm.android
                if env.resourcesObj == nil { env.resourcesObj = VMObject(cls: try vm.findClass("Landroid/content/res/Resources;")) }
                vm.ret(env.resourcesObj)
            }
            b.method("getString", "(I)Ljava/lang/String;") { vm, a in
                guard let r = vm.android.res, let v = r.values[UInt32(bitPattern: vm.aI(a, 1))] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", nil)
                }
                vm.ret(vm.android.resString(v))
            }
            b.method("getText", "(I)\(CS)") { vm, a in
                guard let r = vm.android.res, let v = r.values[UInt32(bitPattern: vm.aI(a, 1))] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", nil)
                }
                vm.ret(vm.android.resString(v))
            }
            b.method("getColor", "(I)I") { vm, a in
                vm.ret(vm.android.res.flatMap { $0.values[UInt32(bitPattern: vm.aI(a, 1))] }.flatMap { vm.android.color($0) } ?? 0)
            }
            b.method("getPackageName", "()Ljava/lang/String;") { vm, _ in vm.ret(vm.android.packageName) }
            b.method("getDrawable", "(I)Landroid/graphics/drawable/Drawable;") { vm, a in vm.ret(try vm.drawableObj(vm.aI(a, 1))) }
            b.method("getSharedPreferences", "(Ljava/lang/String;I)Landroid/content/SharedPreferences;") { vm, a in
                let m = try vm.findClass("Ldexvm/Prefs;").findMethod("get(Ljava/lang/String;)Landroid/content/SharedPreferences;")!
                try vm.invoke(m, args: [.ref(vm.aR(a, 1) ?? vm.str("null"))])
            }
            b.method("startActivity", "(Landroid/content/Intent;)V") { vm, a in try vm.requestStart(vm.aR(a, 1), requestCode: -1, from: vm.aR(a, 0)) }
            b.method("startActivity", "(Landroid/content/Intent;Landroid/os/Bundle;)V") { vm, a in try vm.requestStart(vm.aR(a, 1), requestCode: -1, from: vm.aR(a, 0)) }
            b.method("getApplicationContext", "()\(CTX)") { vm, _ in vm.ret(try vm.application()) }
            // テーマ・属性
            func ctxTheme(_ vm: VM, _ ctx: VMObject?) -> Int32 {
                if let c = ctx, let t = vm.android.ctxThemes[ObjectIdentifier(c)] { return Int32(bitPattern: t.theme) }
                return Int32(bitPattern: vm.record(for: ctx)?.theme ?? vm.android.currentTheme)
            }
            func ctxRes(_ vm: VM, _ ctx: VMObject) throws -> VMObject? {
                try vm.invokeVirtual(ctx, "getResources()Landroid/content/res/Resources;"); return vm.retR
            }
            b.method("getTheme", "()Landroid/content/res/Resources$Theme;") { vm, a in
                let me = vm.aR(a, 0)!
                vm.ret(try vm.newTheme(res: ctxRes(vm, me), id: ctxTheme(vm, me)))
            }
            b.method("obtainStyledAttributes", "([I)Landroid/content/res/TypedArray;") { vm, a in
                let me = vm.aR(a, 0)!
                try vm.obtainStyled(res: ctxRes(vm, me), theme: ctxTheme(vm, me), set: nil, attrs: vm.aR(a, 1), defAttr: 0, defRes: 0)
            }
            b.method("obtainStyledAttributes", "(I[I)Landroid/content/res/TypedArray;") { vm, a in
                let me = vm.aR(a, 0)!
                try vm.obtainStyled(res: ctxRes(vm, me), theme: ctxTheme(vm, me), set: nil, attrs: vm.aR(a, 2), defAttr: 0, defRes: vm.aI(a, 1))
            }
            b.method("obtainStyledAttributes", "(Landroid/util/AttributeSet;[I)Landroid/content/res/TypedArray;") { vm, a in
                let me = vm.aR(a, 0)!
                try vm.obtainStyled(res: ctxRes(vm, me), theme: ctxTheme(vm, me), set: vm.aR(a, 1), attrs: vm.aR(a, 2), defAttr: 0, defRes: 0)
            }
            b.method("obtainStyledAttributes", "(Landroid/util/AttributeSet;[III)Landroid/content/res/TypedArray;") { vm, a in
                let me = vm.aR(a, 0)!
                try vm.obtainStyled(res: ctxRes(vm, me), theme: ctxTheme(vm, me), set: vm.aR(a, 1), attrs: vm.aR(a, 2), defAttr: vm.aI(a, 3), defRes: vm.aI(a, 4))
            }
            b.method("getMainLooper", "()Landroid/os/Looper;") { vm, _ in
                try vm.invoke(try vm.findClass("Landroid/os/Looper;").findMethod("getMainLooper()Landroid/os/Looper;")!, args: [])
            }
            b.method("getPackageManager", "()Landroid/content/pm/PackageManager;") { vm, _ in
                if let r = vm.android.services["#pm"] { vm.ret(r); return }
                let c = try vm.findClass("Landroid/content/pm/PackageManager;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
                vm.android.services["#pm"] = o
                vm.ret(o)
            }
            b.method("getApplicationInfo", "()Landroid/content/pm/ApplicationInfo;") { vm, a in
                try vm.invokeVirtual(try vm.nn(vm.aR(a, 0)), "getPackageManager()Landroid/content/pm/PackageManager;")
                let pm = try vm.nn(vm.retR)
                try vm.invokeVirtual(pm, "getApplicationInfo(Ljava/lang/String;I)Landroid/content/pm/ApplicationInfo;", args: [.ref(vm.str(vm.android.packageName)), .int(0)])
            }
            b.method("getContentResolver", "()Landroid/content/ContentResolver;") { vm, a in
                if let r = vm.android.contentResolver { vm.ret(r); return }
                let c = try vm.findClass("Landroid/content/ContentResolver;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>(Landroid/content/Context;)V")!, args: [.ref(o), .ref(vm.aR(a, 0))])
                vm.android.contentResolver = o
                vm.ret(o)
            }
            // ファイルの置き場所（中身は VFS）
            func fileObj(_ vm: VM, _ p: String) throws -> VMObject {
                vm.vfs.mkdirs(p)
                let fc = try vm.findClass("Ljava/io/File;"); try vm.ensureInit(fc)
                let f = vm.newObject(fc)
                _ = try vm.invoke(fc.findMethod("<init>(Ljava/lang/String;)V")!, args: [.ref(f), .ref(vm.str(p))])
                return f
            }
            func base(_ vm: VM) -> String { "/data/user/0/" + vm.android.packageName }
            b.method("getAssets", "()Landroid/content/res/AssetManager;") { vm, _ in
                let c = try vm.findClass("Landroid/content/res/AssetManager;"); try vm.ensureInit(c)
                try vm.invoke(c.findMethod("get()Landroid/content/res/AssetManager;")!, args: []); vm.ret(vm.retR)
            }
            // openFileInput / openFileOutput は files/ の中のファイル
            b.method("openFileInput", "(Ljava/lang/String;)Ljava/io/FileInputStream;") { vm, a in
                let c = try vm.findClass("Ldexvm/Files;"); try vm.ensureInit(c)
                try vm.invoke(c.findMethod("openIn(Ljava/lang/String;)Ljava/io/FileInputStream;")!,
                              args: [.ref(try vm.str(base(vm) + "/files/" + (try vm.nnS(vm.aR(a, 1)).string)))]); vm.ret(vm.retR)
            }
            b.method("openFileOutput", "(Ljava/lang/String;I)Ljava/io/FileOutputStream;") { vm, a in
                let c = try vm.findClass("Ldexvm/Files;"); try vm.ensureInit(c)
                try vm.invoke(c.findMethod("openOut(Ljava/lang/String;Z)Ljava/io/FileOutputStream;")!,
                              args: [.ref(try vm.str(base(vm) + "/files/" + (try vm.nnS(vm.aR(a, 1)).string))), .int(vm.aI(a, 2) & 0x8000 != 0 ? 1 : 0)]); vm.ret(vm.retR)
            }

            for (n, sub) in [("getFilesDir", "/files"), ("getCacheDir", "/cache"), ("getDataDir", ""), ("getNoBackupFilesDir", "/no_backup"),
                             ("getCodeCacheDir", "/code_cache"), ("getExternalCacheDir", "/ext/cache")] {
                b.method(n, "()Ljava/io/File;") { vm, _ in vm.ret(try fileObj(vm, base(vm) + sub)) }
            }
            b.method("getExternalFilesDir", "(Ljava/lang/String;)Ljava/io/File;") { vm, a in
                let t = (vm.aR(a, 1) as? VMString)?.string
                vm.ret(try fileObj(vm, base(vm) + "/ext/files" + (t.map { "/" + $0 } ?? "")))
            }
            b.method("getExternalFilesDirs", "(Ljava/lang/String;)[Ljava/io/File;") { vm, a in
                let t = (vm.aR(a, 1) as? VMString)?.string
                let arr = try vm.newArray("[Ljava/io/File;", 1)
                arr.r[0] = try fileObj(vm, base(vm) + "/ext/files" + (t.map { "/" + $0 } ?? ""))
                vm.ret(arr)
            }
            b.method("getExternalCacheDirs", "()[Ljava/io/File;") { vm, _ in
                let arr = try vm.newArray("[Ljava/io/File;", 1); arr.r[0] = try fileObj(vm, base(vm) + "/ext/cache"); vm.ret(arr)
            }
            b.method("getDir", "(Ljava/lang/String;I)Ljava/io/File;") { vm, a in
                vm.ret(try fileObj(vm, base(vm) + "/app_" + (try vm.nnS(vm.aR(a, 1)).string)))
            }
            b.method("getDatabasePath", "(Ljava/lang/String;)Ljava/io/File;") { vm, a in
                let n = try vm.nnS(vm.aR(a, 1)).string
                vm.vfs.mkdirs(base(vm) + "/databases")
                let fc = try vm.findClass("Ljava/io/File;"); try vm.ensureInit(fc)
                let f = vm.newObject(fc)
                _ = try vm.invoke(fc.findMethod("<init>(Ljava/lang/String;)V")!, args: [.ref(f), .ref(vm.str(n.hasPrefix("/") ? n : base(vm) + "/databases/" + n))])
                vm.ret(f)
            }
            b.method("setTheme", "(I)V") { vm, a in
                // Activity ならテーマの色と帯を取り直す。ほかの Context はその Context だけのテーマ
                guard let r = vm.record(for: vm.aR(a, 0)) else { vm.setCtxTheme(vm.aR(a, 0)!, UInt32(bitPattern: vm.aI(a, 1)), base: nil); return }
                let ti = vm.android.themeInfo(UInt32(bitPattern: vm.aI(a, 1)))
                r.theme = UInt32(bitPattern: vm.aI(a, 1))
                r.primary = ti.primary; r.accent = ti.accent; r.barShown = ti.bar
                if r === vm.android.stack.last { vm.emitBar(r) }
            }
            b.method("getClassLoader", "()Ljava/lang/ClassLoader;") { vm, _ in vm.ret(try vm.appClassLoader()) }
            b.method("getSystemService", "(Ljava/lang/String;)Ljava/lang/Object;") { vm, a in
                vm.ret(try vm.systemService((vm.aR(a, 1) as? VMString)?.string ?? "", ctx: vm.aR(a, 0)))
            }
            b.method("getSystemService", "(Ljava/lang/Class;)Ljava/lang/Object;") { vm, a in
                let cn = (vm.aR(a, 1) as? VMClassObject)?.of.name ?? ""
                vm.ret(try vm.systemService(VM.serviceAlias[cn] ?? VM.serviceClasses.first { $0.value == cn }?.key ?? "", ctx: vm.aR(a, 0)))
            }
            // 放送（BroadcastReceiver）は framework の dexvm.Receivers で
            let RC = "Landroid/content/BroadcastReceiver;", IF = "Landroid/content/IntentFilter;", IN = "Landroid/content/Intent;"
            func recv(_ vm: VM, _ key: String, _ args: [VM.Arg]) throws {
                let c = try vm.findClass("Ldexvm/Receivers;"); try vm.ensureInit(c)
                _ = try vm.invoke(c.findMethod(key)!, args: args)
            }
            for d in ["(\(RC)\(IF))\(IN)", "(\(RC)\(IF)I)\(IN)", "(\(RC)\(IF)Ljava/lang/String;Landroid/os/Handler;)\(IN)",
                      "(\(RC)\(IF)Ljava/lang/String;Landroid/os/Handler;I)\(IN)"] {
                b.method("registerReceiver", d) { vm, a in try recv(vm, "register(Ljava/lang/Object;\(RC)\(IF))\(IN)", [.ref(vm.aR(a, 0)), .ref(vm.aR(a, 1)), .ref(vm.aR(a, 2))]) }
            }
            let SC = "Landroid/content/ServiceConnection;"
            func svc(_ vm: VM, _ key: String, _ args: [VM.Arg]) throws {
                let c = try vm.findClass("Ldexvm/Services;"); try vm.ensureInit(c)
                _ = try vm.invoke(c.findMethod(key)!, args: args)
            }
            for n in ["startService", "startForegroundService"] {
                b.method(n, "(\(IN))Landroid/content/ComponentName;") { vm, a in try svc(vm, "start(\(CTX)\(IN))Landroid/content/ComponentName;", [.ref(vm.aR(a, 0)), .ref(vm.aR(a, 1))]) }
            }
            b.method("stopService", "(\(IN))Z") { vm, a in try svc(vm, "stop(\(CTX)\(IN))Z", [.ref(vm.aR(a, 0)), .ref(vm.aR(a, 1))]) }
            b.method("bindService", "(\(IN)\(SC)I)Z") { vm, a in
                try svc(vm, "bind(\(CTX)\(IN)\(SC)I)Z", [.ref(vm.aR(a, 0)), .ref(vm.aR(a, 1)), .ref(vm.aR(a, 2)), .int(Int64(vm.aI(a, 3)))])
            }
            b.method("bindService", "(\(IN)ILjava/util/concurrent/Executor;\(SC))Z") { vm, a in
                try svc(vm, "bind(\(CTX)\(IN)\(SC)I)Z", [.ref(vm.aR(a, 0)), .ref(vm.aR(a, 1)), .ref(vm.aR(a, 4)), .int(Int64(vm.aI(a, 2)))])
            }
            b.method("unbindService", "(\(SC))V") { vm, a in try svc(vm, "unbind(\(SC))V", [.ref(vm.aR(a, 1))]) }
            b.method("unregisterReceiver", "(\(RC))V") { vm, a in try recv(vm, "unregister(\(RC))V", [.ref(vm.aR(a, 1))]) }
            for d in ["(\(IN))V", "(\(IN)Ljava/lang/String;)V"] {
                b.method("sendBroadcast", d) { vm, a in try recv(vm, "send(Ljava/lang/Object;\(IN))V", [.ref(vm.aR(a, 0)), .ref(vm.aR(a, 1))]) }
            }
            b.method("getSystemServiceName", "(Ljava/lang/Class;)Ljava/lang/String;") { vm, a in
                let cn = (vm.aR(a, 1) as? VMClassObject)?.of.name ?? ""
                vm.ret(VM.serviceClasses.first { $0.value == cn }.map { vm.str($0.key) })
            }
        }
        vm.defineClass("Landroid/content/ContextWrapper;", super: CTX) { b in
            b.method("<init>", "(\(CTX))V") { _, _ in }
            // Context の中身は全部共通なので、元の Context は Application ということにする
            b.method("getBaseContext", "()\(CTX)") { vm, a in
                let app = try vm.application(); vm.ret(vm.aR(a, 0) === app ? nil : app)
            }
            b.method("attachBaseContext", "(\(CTX))V") { _, _ in }
        }
        vm.defineClass("Landroid/view/ContextThemeWrapper;", super: "Landroid/content/ContextWrapper;") { b in
            // テーマ: 番号を渡されたら、その Context だけのテーマ（重ねるテーマ。無い attr は Activity のテーマから）
            b.method("<init>", "()V") { _, _ in }
            b.method("<init>", "(\(CTX)I)V") { vm, a in vm.setCtxTheme(vm.aR(a, 0)!, UInt32(bitPattern: vm.aI(a, 2)), base: vm.aR(a, 1)) }
            b.method("<init>", "(\(CTX)Landroid/content/res/Resources$Theme;)V") { vm, a in
                if let t = vm.aR(a, 2), let f = t.cls.findField("id") ?? t.cls.findField("themeId"), !f.isStatic {
                    vm.setCtxTheme(vm.aR(a, 0)!, UInt32(truncatingIfNeeded: t.fp[f.slot]), base: vm.aR(a, 1))
                }
            }
            b.method("getThemeResId", "()I") { vm, a in vm.ret(Int32(bitPattern: vm.android.ctxThemes[ObjectIdentifier(vm.aR(a, 0)!)]?.theme ?? vm.android.currentTheme)) }
            b.method("applyOverrideConfiguration", "(Landroid/content/res/Configuration;)V") { _, _ in }
            b.method("onApplyThemeResource", "(Landroid/content/res/Resources$Theme;IZ)V") { _, _ in }
        }

        // Activity
        vm.defineClass("Landroid/app/Activity;", super: "Landroid/view/ContextThemeWrapper;") { b in
            b.method("getComponentName", "()Landroid/content/ComponentName;") { vm, a in
                let c = try vm.findClass("Landroid/content/ComponentName;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>(Ljava/lang/String;Ljava/lang/String;)V")!, args: [.ref(o), .ref(vm.str(vm.android.packageName)), .ref(vm.str(vm.aR(a, 0)!.cls.javaName))])
                vm.ret(o)
            }
            for m in ["onStart", "onResume", "onPause", "onStop", "onDestroy", "onRestart"] {
                b.method(m, "()V") { _, _ in }
            }
            b.method("onCreate", "(Landroid/os/Bundle;)V") { _, _ in }
            b.method("onPostResume", "()V") { _, _ in }
            for (n, d) in [("getLastNonConfigurationInstance", "()Ljava/lang/Object;"), ("onRetainNonConfigurationInstance", "()Ljava/lang/Object;"),
                           ("getCallingActivity", "()Landroid/content/ComponentName;"), ("getCurrentFocus", "()\(V)"),
                           ("onCreateView", "(Ljava/lang/String;\(CTX)Landroid/util/AttributeSet;)\(V)"),
                           ("onCreateView", "(\(V)Ljava/lang/String;\(CTX)Landroid/util/AttributeSet;)\(V)")] {
                b.method(n, d) { vm, _ in vm.ret(nil as VMObject?) }
            }
            for (n, d) in [("onConfigurationChanged", "(Landroid/content/res/Configuration;)V"), ("onNewIntent", "(Landroid/content/Intent;)V"),
                           ("onWindowFocusChanged", "(Z)V"), ("onTrimMemory", "(I)V"), ("onLowMemory", "()V"), ("onContentChanged", "()V"),
                           ("onAttachedToWindow", "()V"), ("onDetachedFromWindow", "()V"), ("onUserInteraction", "()V"), ("onUserLeaveHint", "()V"),
                           ("onMultiWindowModeChanged", "(Z)V"), ("onMultiWindowModeChanged", "(ZLandroid/content/res/Configuration;)V"),
                           ("onPictureInPictureModeChanged", "(Z)V"), ("onPictureInPictureModeChanged", "(ZLandroid/content/res/Configuration;)V"),
                           ("onRequestPermissionsResult", "(I[Ljava/lang/String;[I)V"), ("requestPermissions", "([Ljava/lang/String;I)V"),
                           ("onTitleChanged", "(\(CS)I)V"), ("onPanelClosed", "(ILandroid/view/Menu;)V"), ("onOptionsMenuClosed", "(Landroid/view/Menu;)V"),
                           ("onSaveInstanceState", "(Landroid/os/Bundle;Landroid/os/PersistableBundle;)V"),
                           ("onRestoreInstanceState", "(Landroid/os/Bundle;)V"), ("onPostCreate", "(Landroid/os/Bundle;Landroid/os/PersistableBundle;)V"),
                           ("reportFullyDrawn", "()V"), ("overridePendingTransition", "(II)V"), ("setRequestedOrientation", "(I)V")] {
                b.method(n, d) { _, _ in }
            }
            for (n, d) in [("isInMultiWindowMode", "()Z"), ("isInPictureInPictureMode", "()Z"), ("shouldShowRequestPermissionRationale", "(Ljava/lang/String;)Z"),
                           ("onKeyDown", "(ILandroid/view/KeyEvent;)Z"), ("onKeyUp", "(ILandroid/view/KeyEvent;)Z"), ("onSearchRequested", "()Z"),
                           ("isTaskRoot", "()Z")] {
                b.method(n, d) { vm, _ in vm.ret(n == "isTaskRoot") }
            }
            for (n, d) in [("onCreatePanelMenu", "(ILandroid/view/Menu;)Z"), ("onPreparePanel", "(I\(V)Landroid/view/Menu;)Z"), ("onMenuOpened", "(ILandroid/view/Menu;)Z")] {
                b.method(n, d) { vm, _ in vm.ret(true) }
            }
            b.method("onMenuItemSelected", "(ILandroid/view/MenuItem;)Z") { vm, a in
                try vm.invokeVirtual(vm.aR(a, 0)!, "onOptionsItemSelected(Landroid/view/MenuItem;)Z", args: [.ref(vm.aR(a, 2))])
            }
            b.method("getApplication", "()Landroid/app/Application;") { vm, _ in vm.ret(try vm.application()) }
            b.method("registerActivityLifecycleCallbacks", "(Landroid/app/Application$ActivityLifecycleCallbacks;)V") { vm, a in
                if let r = vm.record(for: vm.aR(a, 0)), let c = vm.aR(a, 1) { r.callbacks.append(c) }
            }
            b.method("unregisterActivityLifecycleCallbacks", "(Landroid/app/Application$ActivityLifecycleCallbacks;)V") { vm, a in
                let c = vm.aR(a, 1); vm.record(for: vm.aR(a, 0))?.callbacks.removeAll { $0 === c }
            }
            b.method("getFragmentManager", "()Landroid/app/FragmentManager;") { vm, a in
                let c = try vm.findClass("Landroid/app/FragmentManager;"); try vm.ensureInit(c)
                let o = vm.newObject(c); try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)]); vm.ret(o)
            }
            b.method("isChangingConfigurations", "()Z") { vm, _ in vm.ret(false) }
            b.method("isDestroyed", "()Z") { vm, a in vm.ret(vm.record(for: vm.aR(a, 0)) == nil) }
            b.method("onBackPressed", "()V") { vm, a in vm.requestFinish(vm.aR(a, 0)) }
            b.method("onActivityResult", "(IILandroid/content/Intent;)V") { _, _ in }
            b.method("startActivityForResult", "(Landroid/content/Intent;I)V") { vm, a in try vm.requestStart(vm.aR(a, 1), requestCode: vm.aI(a, 2), from: vm.aR(a, 0)) }
            b.method("startActivityForResult", "(Landroid/content/Intent;ILandroid/os/Bundle;)V") { vm, a in try vm.requestStart(vm.aR(a, 1), requestCode: vm.aI(a, 2), from: vm.aR(a, 0)) }
            b.method("setResult", "(I)V") { vm, a in
                if let r = vm.record(for: vm.aR(a, 0)) { r.resultCode = vm.aI(a, 1); r.resultData = nil }
            }
            b.method("setResult", "(ILandroid/content/Intent;)V") { vm, a in
                if let r = vm.record(for: vm.aR(a, 0)) { r.resultCode = vm.aI(a, 1); r.resultData = vm.aR(a, 2) }
            }
            b.method("isFinishing", "()Z") { vm, a in vm.ret(vm.record(for: vm.aR(a, 0))?.finishing ?? true) }
            b.method("setIntent", "(Landroid/content/Intent;)V") { vm, a in vm.record(for: vm.aR(a, 0))?.intent = vm.aR(a, 1) }
            b.method("getPreferences", "(I)Landroid/content/SharedPreferences;") { vm, a in
                let n = vm.aR(a, 0)!.cls.name.dropFirst().dropLast().split(separator: "/").last.map(String.init) ?? "main"
                let m = try vm.findClass("Ldexvm/Prefs;").findMethod("get(Ljava/lang/String;)Landroid/content/SharedPreferences;")!
                try vm.invoke(m, args: [.ref(vm.str(n))])
            }
            b.method("getLocalClassName", "()Ljava/lang/String;") { vm, a in
                let n = vm.aR(a, 0)!.cls.name.dropFirst().dropLast().map { $0 == "/" ? "." : $0 }
                let pk = vm.android.packageName + "."
                let s = String(n)
                vm.ret(s.hasPrefix(pk) ? String(s.dropFirst(pk.count)) : s)
            }
            b.method("onPostCreate", "(Landroid/os/Bundle;)V") { _, _ in }
            b.method("onSaveInstanceState", "(Landroid/os/Bundle;)V") { _, _ in }
            b.method("setContentView", "(I)V") { vm, a in
                let v = try vm.inflate(vm.aI(a, 1), ctx: vm.aR(a, 0), parent: nil, attach: false)
                vm.setContent(v, for: vm.aR(a, 0))
            }
            b.method("setContentView", "(\(V))V") { vm, a in vm.setContent(try vm.nn(vm.aR(a, 1)) as! VMView, for: vm.aR(a, 0)) }
            b.method("setContentView", "(\(V)Landroid/view/ViewGroup$LayoutParams;)V") { vm, a in
                vm.setContent(try vm.nn(vm.aR(a, 1)) as! VMView, for: vm.aR(a, 0))
            }
            b.method("findViewById", "(I)\(V)") { vm, a in vm.ret(vm.findView(vm.record(for: vm.aR(a, 0))?.root, vm.aI(a, 1))) }
            func setTitle(_ vm: VM, _ act: VMObject?, _ t: String) {
                guard let r = vm.record(for: act) else { return }
                r.title = t
                if r === vm.android.stack.last { vm.android.emit("T", t) }
            }
            b.method("setTitle", "(\(CS))V") { vm, a in setTitle(vm, vm.aR(a, 0), try vm.toJavaString(vm.aR(a, 1))) }
            b.method("setTitle", "(I)V") { vm, a in
                if let v = vm.android.res?.values[UInt32(bitPattern: vm.aI(a, 1))] { setTitle(vm, vm.aR(a, 0), vm.android.resString(v)) }
            }
            b.method("getTitle", "()\(CS)") { vm, a in vm.ret(vm.record(for: vm.aR(a, 0))?.title ?? "") }
            b.method("getLayoutInflater", "()Landroid/view/LayoutInflater;") { vm, a in
                try vm.invoke(try vm.findClass("Landroid/view/LayoutInflater;").methods["from(\(CTX))Landroid/view/LayoutInflater;"]!, args: [.ref(vm.aR(a, 0))])
            }
            // 裏の仕事の中から呼ばれたら、主スレッドに戻って動かす（スレッドは 1 本なので、その場で）
            b.method("runOnUiThread", "(Ljava/lang/Runnable;)V") { vm, a in
                let r = try vm.nn(vm.aR(a, 1))
                let saved = vm.threadStack; vm.threadStack = []
                defer { vm.threadStack = saved }
                try vm.invokeVirtual(r, "run()V")
            }
            b.method("finish", "()V") { vm, a in vm.requestFinish(vm.aR(a, 0)) }
            b.method("recreate", "()V") { vm, a in
                if let r = vm.record(for: vm.aR(a, 0)), !r.finishing { vm.android.pending.append(.recreate(r)) }
            }
            b.method("getIntent", "()Landroid/content/Intent;") { vm, a in vm.ret(vm.record(for: vm.aR(a, 0))?.intent) }
            b.method("requestWindowFeature", "(I)Z") { vm, _ in vm.ret(true) }
            // メニュー・題名の帯
            b.method("onCreateOptionsMenu", "(Landroid/view/Menu;)Z") { vm, _ in vm.ret(false) }
            b.method("onPrepareOptionsMenu", "(Landroid/view/Menu;)Z") { vm, _ in vm.ret(true) }
            b.method("onOptionsItemSelected", "(Landroid/view/MenuItem;)Z") { vm, _ in vm.ret(false) }
            b.method("onNavigateUp", "()Z") { vm, a in vm.requestFinish(vm.aR(a, 0)); vm.ret(true) }
            b.method("getMenuInflater", "()Landroid/view/MenuInflater;") { vm, a in
                let c = try vm.findClass("Landroid/view/MenuInflater;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>(\(CTX))V")!, args: [.ref(o), .ref(vm.aR(a, 0))])
                vm.ret(o)
            }
            b.method("invalidateOptionsMenu", "()V") { vm, a in if let r = vm.record(for: vm.aR(a, 0)), r.created { try vm.buildMenu(r) } }
            b.method("openOptionsMenu", "()V") { vm, a in if vm.record(for: vm.aR(a, 0)) === vm.android.stack.last { vm.android.emit("m") } }
            b.method("closeOptionsMenu", "()V") { _, _ in }
            b.method("getActionBar", "()Landroid/app/ActionBar;") { vm, a in
                guard let r = vm.record(for: vm.aR(a, 0)) else { vm.ret(nil as VMObject?); return }
                if r.actionBar == nil {
                    let c = try vm.findClass("Landroid/app/ActionBar;"); try vm.ensureInit(c)
                    let o = vm.newObject(c)
                    try vm.invoke(c.findMethod("<init>(Ljava/lang/Object;)V")!, args: [.ref(o), .ref(r.obj)])
                    r.actionBar = o
                }
                vm.ret(r.actionBar)
            }
            b.method("getWindowManager", "()Landroid/view/WindowManager;") { vm, a in
                vm.ret(try vm.systemService("window", ctx: vm.aR(a, 0)))
            }
            b.method("getWindow", "()Landroid/view/Window;") { vm, a in
                let r = vm.record(for: vm.aR(a, 0))
                if let w = r?.window { vm.ret(w); return }
                let c = try vm.findClass("Landroid/view/Window;"); try vm.ensureInit(c)
                let o = vm.newObject(c); try vm.invoke(c.findMethod("<init>(Landroid/content/Context;)V")!, args: [.ref(o), .ref(vm.aR(a, 0))])
                r?.window = o
                vm.ret(o)
            }
        }

        // LayoutInflater
        vm.defineInterface("Landroid/view/LayoutInflater$Factory;") { b in
            b.abstractMethod("onCreateView", "(Ljava/lang/String;\(CTX)Landroid/util/AttributeSet;)\(V)")
        }
        vm.defineInterface("Landroid/view/LayoutInflater$Factory2;", extends: ["Landroid/view/LayoutInflater$Factory;"]) { b in
            b.abstractMethod("onCreateView", "(\(V)Ljava/lang/String;\(CTX)Landroid/util/AttributeSet;)\(V)")
        }
        vm.defineClass("Landroid/view/LayoutInflater;") { b in
            for d in ["Factory", "Factory2"] {
                b.method("set" + d, "(Landroid/view/LayoutInflater$\(d);)V") { _, _ in }
                b.method("get" + d, "()Landroid/view/LayoutInflater$\(d);") { vm, _ in vm.ret(nil as VMObject?) }
            }
            b.method("getContext", "()\(CTX)") { vm, a in vm.ret(vm.aR(a, 0)!.fr[0]) }
            b.method("cloneInContext", "(\(CTX))Landroid/view/LayoutInflater;") { vm, a in
                let o = VMObject(cls: try vm.findClass("Landroid/view/LayoutInflater;")); o.fr[0] = vm.aR(a, 1); vm.ret(o)
            }
            b.field("context", CTX)
            b.staticMethod("from", "(\(CTX))Landroid/view/LayoutInflater;") { vm, a in
                let env = vm.android
                if env.inflaterObj == nil {
                    let o = VMObject(cls: try vm.findClass("Landroid/view/LayoutInflater;"))
                    o.fr[0] = vm.aR(a, 0)
                    env.inflaterObj = o
                }
                vm.ret(env.inflaterObj)
            }
            b.method("inflate", "(ILandroid/view/ViewGroup;)\(V)") { vm, a in
                let p = vm.aR(a, 2) as? VMView
                vm.ret(try vm.inflate(vm.aI(a, 1), ctx: vm.aR(a, 0)!.fr[0], parent: p, attach: p != nil))
            }
            b.method("inflate", "(ILandroid/view/ViewGroup;Z)\(V)") { vm, a in
                vm.ret(try vm.inflate(vm.aI(a, 1), ctx: vm.aR(a, 0)!.fr[0], parent: vm.aR(a, 2) as? VMView, attach: vm.aI(a, 3) != 0))
            }
        }

        // LayoutParams
        vm.defineClass("Landroid/view/ViewGroup$LayoutParams;") { b in
            b.field("width", "I"); b.field("height", "I")
            b.method("<init>", "(II)V") { vm, a in let o = vm.aR(a, 0)!; o.fp[0] = vm.aJ(a, 1); o.fp[1] = vm.aJ(a, 2) }
        }
        vm.defineClass("Landroid/view/ViewGroup$MarginLayoutParams;", super: "Landroid/view/ViewGroup$LayoutParams;") { b in
            b.field("leftMargin", "I"); b.field("topMargin", "I"); b.field("rightMargin", "I"); b.field("bottomMargin", "I")
            b.method("setMargins", "(IIII)V") { vm, a in
                let o = vm.aR(a, 0)!
                for k in 0..<4 { o.fp[2 + k] = vm.aJ(a, 1 + k) }
            }
        }
        for (n, extra) in [("Landroid/widget/LinearLayout$LayoutParams;", true), ("Landroid/widget/FrameLayout$LayoutParams;", false)] {
            vm.defineClass(n, super: "Landroid/view/ViewGroup$MarginLayoutParams;") { b in
                b.field("weight", "F"); b.field("gravity", "I")
                b.method("<init>", "(II)V") { vm, a in let o = vm.aR(a, 0)!; o.fp[0] = vm.aJ(a, 1); o.fp[1] = vm.aJ(a, 2); o.fp[7] = -1 }
                if extra {
                    b.method("<init>", "(IIF)V") { vm, a in
                        let o = vm.aR(a, 0)!; o.fp[0] = vm.aJ(a, 1); o.fp[1] = vm.aJ(a, 2); o.fp[6] = vm.aJ(a, 3); o.fp[7] = -1
                    }
                } else {
                    b.method("<init>", "(III)V") { vm, a in
                        let o = vm.aR(a, 0)!; o.fp[0] = vm.aJ(a, 1); o.fp[1] = vm.aJ(a, 2); o.fp[7] = vm.aJ(a, 3)
                    }
                }
            }
        }

        // View とその仲間
        func lpOf(_ vm: VM, _ v: VMView, _ lp: VMObject) {
            v.layoutParams = lp
            let n = lp.fp.count
            func f(_ i: Int) -> Float { i < n ? Float(Int32(truncatingIfNeeded: lp.fp[i])) : 0 }
            let bl = vm.isBuiltinLp(lp), ml = vm.isMarginLp(lp)
            let w = n > 6 && bl ? Float(bitPattern: UInt32(truncatingIfNeeded: lp.fp[6])) : 0
            let g = n > 7 && bl ? Int32(truncatingIfNeeded: lp.fp[7]) : -1
            vm.requestLayout(v)
            // コードで渡された寸法は px。ページでは半分にする（1dp = 2px として）
            func px(_ x: Float) -> Float { x < 0 ? x : x / 2 }
            vm.android.emit("p", String(v.domId), "lp", vm.lpString(px(f(0)), px(f(1)), w, [px(f(2)), px(f(3)), px(f(4)), px(f(5))], g))
        }
        func view(_ vm: VM, _ a: Int) -> VMView { vm.aR(a, 0) as! VMView }
        func viewClass(_ name: String, super sup: String, kind: String, _ body: (ClassBuilder) -> Void = { _ in }) {
            let c = vm.defineClass(name, super: sup, interfaces: name == V ? [] : [], body)
            c.factory = { [unowned vm] cls in
                let env = vm.android
                let v = VMView(cls: cls, domId: env.nextDomId, kind: kind)
                env.nextDomId += 1
                vm.registerView(v)
                // アプリが onDraw・onTouchEvent を自分で書いた部品は、ページで <canvas> にする
                if let m = cls.findVirtual("onDraw(Landroid/graphics/Canvas;)V"), m.owner.dex != nil, m.owner.name.hasPrefix("Ldexvm/") == false {
                    v.drawsSelf = true
                    env.emit("p", String(v.domId), "canvas", "1")
                    env.dirty.insert(v.domId)
                }
                if let m = cls.findVirtual("onTouchEvent(Landroid/view/MotionEvent;)Z"), m.owner.dex != nil {
                    env.emit("p", String(v.domId), "touch", "1")
                }
                if vm.realLayout {
                    v.jl = vm.isAppCode(cls.findVirtual("onLayout(ZIIII)V"))
                    v.jm = vm.isAppCode(cls.findVirtual("onMeasure(II)V"))
                    if v.jl { env.emit("p", String(v.domId), "jl", "1") }
                }
                return v
            }
        }
        let ctorBody: NativeFn = { vm, a in (vm.aR(a, 0) as! VMView).context = vm.aR(a, 1) }

        // View の状態の組（EMPTY_STATE_SET など）。値は下で入れる
        let stateSets: [(String, [UInt32])] = [
            ("EMPTY_STATE_SET", []), ("ENABLED_STATE_SET", [0x0101009e]), ("FOCUSED_STATE_SET", [0x0101009c]),
            ("SELECTED_STATE_SET", [0x010100a1]), ("PRESSED_STATE_SET", [0x010100a7]), ("WINDOW_FOCUSED_STATE_SET", [0x0101009d]),
            ("ENABLED_FOCUSED_STATE_SET", [0x0101009e, 0x0101009c]), ("ENABLED_SELECTED_STATE_SET", [0x0101009e, 0x010100a1]),
            ("ENABLED_WINDOW_FOCUSED_STATE_SET", [0x0101009e, 0x0101009d]), ("PRESSED_ENABLED_STATE_SET", [0x010100a7, 0x0101009e]),
            ("FOCUSED_SELECTED_STATE_SET", [0x0101009c, 0x010100a1]), ("PRESSED_SELECTED_STATE_SET", [0x010100a7, 0x010100a1]),
            ("ENABLED_FOCUSED_WINDOW_FOCUSED_STATE_SET", [0x0101009e, 0x0101009c, 0x0101009d]),
        ]
        viewClass(V, super: "Ljava/lang/Object;", kind: "View") { b in
            for (n, _) in stateSets { b.staticField(n, "[I") }
            b.method("<init>", "(\(CTX))V", ctorBody)
            b.method("<init>", "(\(CTX)Landroid/util/AttributeSet;)V", ctorBody)
            b.method("<init>", "(\(CTX)Landroid/util/AttributeSet;I)V") { vm, a in
                try ctorBody(vm, a); vm.applyStyle(view(vm, a), defStyleAttr: UInt32(bitPattern: vm.aI(a, 3)), defStyleRes: 0)
            }
            b.method("<init>", "(\(CTX)Landroid/util/AttributeSet;II)V") { vm, a in
                try ctorBody(vm, a); vm.applyStyle(view(vm, a), defStyleAttr: UInt32(bitPattern: vm.aI(a, 3)), defStyleRes: UInt32(bitPattern: vm.aI(a, 4)))
            }
            b.method("getContext", "()\(CTX)") { vm, a in vm.ret(view(vm, a).context) }
            b.method("getResources", "()Landroid/content/res/Resources;") { vm, a in
                try vm.invokeVirtual(try vm.nn(view(vm, a).context), "getResources()Landroid/content/res/Resources;")
            }
            b.method("setOnClickListener", "(Landroid/view/View$OnClickListener;)V") { vm, a in
                let v = view(vm, a); v.onClick = vm.aR(a, 1)
                vm.android.emit("p", String(v.domId), "clickable", "1")
            }
            b.method("setOnLongClickListener", "(Landroid/view/View$OnLongClickListener;)V") { vm, a in
                let v = view(vm, a); v.onLongClick = vm.aR(a, 1)
                vm.android.emit("p", String(v.domId), "longclk", v.onLongClick == nil ? "0" : "1")
            }
            b.method("performLongClick", "()Z") { vm, a in
                let v = view(vm, a)
                guard let l = v.onLongClick else { vm.ret(false); return }
                try vm.invokeVirtual(l, "onLongClick(Landroid/view/View;)Z", args: [.ref(v)])
            }
            b.method("setOnTouchListener", "(Landroid/view/View$OnTouchListener;)V") { vm, a in
                let v = view(vm, a); v.onTouch = vm.aR(a, 1)
                if v.onTouch != nil { vm.android.emit("p", String(v.domId), "touch", "1") }
            }
            b.method("onDraw", "(Landroid/graphics/Canvas;)V") { _, _ in }
            b.method("draw", "(Landroid/graphics/Canvas;)V") { vm, a in
                try vm.invokeVirtual(view(vm, a), "onDraw(Landroid/graphics/Canvas;)V", args: [.ref(vm.aR(a, 1))])
            }
            b.method("onTouchEvent", "(Landroid/view/MotionEvent;)Z") { vm, _ in vm.ret(false) }
            b.method("onSizeChanged", "(IIII)V") { _, _ in }
            b.method("onAttachedToWindow", "()V") { _, _ in }
            b.method("onDetachedFromWindow", "()V") { _, _ in }
            b.method("onMeasure", "(II)V") { _, _ in }
            b.method("onLayout", "(ZIIII)V") { _, _ in }
            b.method("setMeasuredDimension", "(II)V") { _, _ in }
            for m in ["invalidate", "postInvalidate"] { b.method(m, "()V") { vm, a in vm.invalidate(view(vm, a)) } }
            b.method("invalidate", "(IIII)V") { vm, a in vm.invalidate(view(vm, a)) }
            b.method("postInvalidateDelayed", "(J)V") { vm, a in vm.invalidate(view(vm, a)) }
            b.method("postInvalidateOnAnimation", "()V") { vm, a in vm.invalidate(view(vm, a)) }
            // まだ動かせるか（RecyclerView などの computeXxxScroll を使う。SwipeRefreshLayout が「上に戻せるか」を聞く）
            for (axis, n) in [("Vertical", "canScrollVertically"), ("Horizontal", "canScrollHorizontally")] {
                b.method(n, "(I)Z") { vm, a in
                    let v = view(vm, a)
                    func get(_ m: String) throws -> Int32? {
                        guard let mm = v.cls.findVirtual("compute\(axis)Scroll\(m)()I"), mm.code != nil else { return nil }
                        try vm.invokeVirtual(v, "compute\(axis)Scroll\(m)()I"); return Int32(truncatingIfNeeded: vm.retP)
                    }
                    guard let off = try get("Offset"), let range = try get("Range"), let ext = try get("Extent") else { vm.ret(false); return }
                    let d = range - ext
                    if d <= 0 { vm.ret(false); return }
                    vm.ret(vm.aI(a, 1) < 0 ? off > 0 : off < d - 1)
                }
            }
            b.method("setWillNotDraw", "(Z)V") { _, _ in }
            b.method("setLayerType", "(ILandroid/graphics/Paint;)V") { _, _ in }
            b.method("setBackground", "(Landroid/graphics/drawable/Drawable;)V") { vm, a in try vm.setBackgroundObj(view(vm, a), vm.aR(a, 1)) }
            b.method("setBackgroundDrawable", "(Landroid/graphics/drawable/Drawable;)V") { vm, a in try vm.setBackgroundObj(view(vm, a), vm.aR(a, 1)) }
            b.method("getBackground", "()Landroid/graphics/drawable/Drawable;") { vm, a in vm.ret(try vm.backgroundObj(view(vm, a))) }
            b.method("performClick", "()Z") { vm, a in try vm.performClick(view(vm, a)); vm.ret(true) }
            b.method("getId", "()I") { vm, a in vm.ret(view(vm, a).androidId) }
            b.method("setId", "(I)V") { vm, a in
                let v = view(vm, a); v.androidId = vm.aI(a, 1)
                vm.android.emit("p", String(v.domId), "aid", String(v.androidId))
            }
            b.method("findViewById", "(I)\(V)") { vm, a in vm.ret(vm.findView(view(vm, a), vm.aI(a, 1))) }
            b.method("setVisibility", "(I)V") { vm, a in vm.setVisibility(view(vm, a), vm.aI(a, 1)) }
            b.method("getVisibility", "()I") { vm, a in vm.ret(view(vm, a).visibility) }
            b.method("setEnabled", "(Z)V") { vm, a in
                let v = view(vm, a); v.enabled = vm.aI(a, 1) != 0
                vm.android.emit("p", String(v.domId), "enabled", v.enabled ? "1" : "0")
            }
            b.method("isEnabled", "()Z") { vm, a in vm.ret(view(vm, a).enabled) }
            b.method("setBackgroundColor", "(I)V") { vm, a in
                let v = view(vm, a); v.bgSrc = .color(UInt32(bitPattern: vm.aI(a, 1))); v.tvRefs["#bg"] = nil
                vm.android.emit("p", String(v.domId), "bg", String(vm.aI(a, 1)))
            }
            b.method("setBackgroundResource", "(I)V") { vm, a in
                let env = vm.android
                let bv = view(vm, a); bv.tvRefs["#bg"] = nil; bv.bgSrc = vm.aI(a, 1) == 0 ? nil : .ref(UInt32(bitPattern: vm.aI(a, 1)))
                if let v = env.res?.values[UInt32(bitPattern: vm.aI(a, 1))] {
                    if let c = env.color(v) { env.emit("p", String(view(vm, a).domId), "bg", String(c)) }
                    else if let d = env.drawable(v) { env.emit("p", String(view(vm, a).domId), "bgd", d.code) }
                } else if vm.aI(a, 1) == 0 { env.emit("p", String(view(vm, a).domId), "bg", "0") }
            }
            b.method("setPadding", "(IIII)V") { vm, a in
                let v = view(vm, a); v.pad = (1...4).map { vm.aI(a, $0) }; vm.requestLayout(v)
                vm.android.emit("p", String(view(vm, a).domId), "pad", (1...4).map { String(Float(vm.aI(a, $0)) / 2) }.joined(separator: ","))
            }
            b.method("setLayoutParams", "(Landroid/view/ViewGroup$LayoutParams;)V") { vm, a in lpOf(vm, view(vm, a), try vm.nn(vm.aR(a, 1))) }
            b.method("getLayoutParams", "()Landroid/view/ViewGroup$LayoutParams;") { vm, a in
                let v = view(vm, a)
                if v.layoutParams == nil, let p = v.parent, let o = try vm.appLp(for: v, in: p) { v.layoutParams = o }
                if v.layoutParams == nil, let x = v.xmlLp {
                    // XML で決まった値から作る（寸法は px = dp × 2）
                    let pk = v.parent?.kind ?? ""
                    func px(_ f: Float) -> Int64 { f < 0 ? Int64(f) : Int64(f * 2) }
                    var isRel = false
                    var k: VMClass? = v.parent?.cls
                    while let c = k { if c.name == "Landroid/widget/RelativeLayout;" { isRel = true; break }; k = c.superClass }
                    if isRel {
                        // RelativeLayout: 本物と同じ形の LayoutParams（rules は空から）
                        let rc = try vm.findClass("Landroid/widget/RelativeLayout$LayoutParams;"); try vm.ensureInit(rc)
                        let o = vm.newObject(rc)
                        try vm.invoke(rc.findMethod("<init>(II)V")!, args: [.ref(o), .int(px(x[0])), .int(px(x[1]))])
                        for (i, n) in ["leftMargin", "topMargin", "rightMargin", "bottomMargin"].enumerated() { vm.setFieldI(o, n, Int32(px(x[3 + i]))) }
                        v.layoutParams = o
                        vm.ret(o); return
                    }
                    let cn = pk == "FrameLayout" || pk == "ScrollView" ? "Landroid/widget/FrameLayout$LayoutParams;" : "Landroid/widget/LinearLayout$LayoutParams;"
                    let o = vm.newObject(try vm.findClass(cn))
                    if o.fp.count < 8 { o.fp += Array(repeating: 0, count: 8 - o.fp.count) }
                    o.fp[0] = px(x[0]); o.fp[1] = px(x[1])
                    o.fp[2] = px(x[3]); o.fp[3] = px(x[4]); o.fp[4] = px(x[5]); o.fp[5] = px(x[6])
                    o.fp[6] = Int64(Float(x[2]).bitPattern); o.fp[7] = Int64(Int32(x[7]))
                    v.layoutParams = o
                }
                vm.ret(v.layoutParams)
            }
            b.method("setTag", "(Ljava/lang/Object;)V") { vm, a in view(vm, a).tag = vm.aR(a, 1) }
            b.method("getTag", "()Ljava/lang/Object;") { vm, a in vm.ret(view(vm, a).tag) }
            b.method("setTag", "(ILjava/lang/Object;)V") { vm, a in view(vm, a).tags[vm.aI(a, 1)] = vm.aR(a, 2) }
            b.method("getTag", "(I)Ljava/lang/Object;") { vm, a in vm.ret(view(vm, a).tags[vm.aI(a, 1)]) }
            b.method("getViewTreeObserver", "()Landroid/view/ViewTreeObserver;") { vm, _ in
                let c = try vm.findClass("Landroid/view/ViewTreeObserver;"); try vm.ensureInit(c)
                let o = vm.newObject(c); try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)]); vm.ret(o)
            }
            b.method("getRootView", "()\(V)") { vm, a in
                var v = view(vm, a); while let p = v.parent { v = p }; vm.ret(v)
            }
            b.method("isAttachedToWindow", "()Z") { vm, a in vm.ret(true) }
            b.method("isLaidOut", "()Z") { vm, a in vm.ret(true) }
            b.method("removeCallbacks", "(Ljava/lang/Runnable;)Z") { vm, a in
                let r = vm.aR(a, 1); vm.android.timers.removeAll { $0.r === r }; vm.ret(true)
            }
            b.method("addOnAttachStateChangeListener", "(Landroid/view/View$OnAttachStateChangeListener;)V") { _, _ in }
            b.method("removeOnAttachStateChangeListener", "(Landroid/view/View$OnAttachStateChangeListener;)V") { _, _ in }
            b.method("setContentDescription", "(\(CS))V") { _, _ in }
            b.method("setElevation", "(F)V") { _, _ in }
            b.method("setImportantForAccessibility", "(I)V") { _, _ in }
            b.method("setAccessibilityDelegate", "(Landroid/view/View$AccessibilityDelegate;)V") { _, _ in }
            b.method("setOnApplyWindowInsetsListener", "(Landroid/view/View$OnApplyWindowInsetsListener;)V") { _, _ in }
            b.method("requestApplyInsets", "()V") { _, _ in }
            b.method("setSaveFromParentEnabled", "(Z)V") { _, _ in }
            b.method("onFinishInflate", "()V") { _, _ in }
            b.method("saveAttributeDataForStyleable", "(Landroid/content/Context;[ILandroid/util/AttributeSet;Landroid/content/res/TypedArray;II)V") { _, _ in }
            // 古い形の動き: 次の出来事で終わりまで進める（始まり・終わりを知らせる）
            // view.animate()（部品ごとに 1 つ。framework の ViewPropertyAnimator）
            b.method("animate", "()Landroid/view/ViewPropertyAnimator;") { vm, a in
                let v = vm.aR(a, 0) as! VMView
                if let o = v.tvRefs["#anim"] { vm.ret(o); return }
                let c = try vm.findClass("Landroid/view/ViewPropertyAnimator;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>(Landroid/view/View;)V")!, args: [.ref(o), .ref(v)])
                v.tvRefs["#anim"] = o
                vm.ret(o)
            }
            b.method("startAnimation", "(Landroid/view/animation/Animation;)V") { vm, a in
                if let an = vm.aR(a, 1) { try vm.invokeVirtual(an, "dexvmRun()V") }
            }
            // 窓の印（ViewPager などは、これが null だと「まだ画面についていない」と思って中身を作らない）
            let token: NativeFn = { vm, _ in
                if vm.windowToken == nil {
                    let c = try vm.findClass("Landroid/os/Binder;"); try vm.ensureInit(c)
                    let o = vm.newObject(c); try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)]); vm.windowToken = o
                }
                vm.ret(vm.windowToken)
            }
            b.method("getWindowToken", "()Landroid/os/IBinder;", token)
            // 回転・拡大は使わないので、いつも「何もしない」行列（CoordinatorLayout が場所の計算に使う）
            b.method("getMatrix", "()Landroid/graphics/Matrix;") { vm, _ in
                let c = try vm.findClass("Landroid/graphics/Matrix;"); try vm.ensureInit(c)
                let o = vm.newObject(c); try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)]); vm.ret(o)
            }
            b.method("getApplicationWindowToken", "()Landroid/os/IBinder;", token)
            for (n, d) in [("findFocus", "()\(V)"),
                           ("getAnimation", "()Landroid/view/animation/Animation;"), ("getTouchDelegate", "()Landroid/view/TouchDelegate;"),
                           ("getContentDescription", "()\(CS)"), ("getForeground", "()Landroid/graphics/drawable/Drawable;"),
                           ("getOutlineProvider", "()Landroid/view/ViewOutlineProvider;"), ("getDisplay", "()Landroid/view/Display;"),
                           ("onSaveInstanceState", "()Landroid/os/Parcelable;"), ("getWindowId", "()Landroid/view/WindowId;")] {
                b.method(n, d) { vm, _ in vm.ret(nil as VMObject?) }
            }
            for (n, d) in [("getLocationOnScreen", "([I)V"), ("getLocationInWindow", "([I)V"), ("saveHierarchyState", "(Landroid/util/SparseArray;)V"),
                           ("restoreHierarchyState", "(Landroid/util/SparseArray;)V"), ("onRestoreInstanceState", "(Landroid/os/Parcelable;)V"),
                           ("setAnimation", "(Landroid/view/animation/Animation;)V"),
                           ("setTouchDelegate", "(Landroid/view/TouchDelegate;)V"), ("setOutlineProvider", "(Landroid/view/ViewOutlineProvider;)V"),
                           ("setBackgroundTintList", "(Landroid/content/res/ColorStateList;)V"), ("setForegroundGravity", "(I)V"),
                           ("announceForAccessibility", "(\(CS))V"), ("sendAccessibilityEvent", "(I)V"), ("setStateListAnimator", "(Landroid/animation/StateListAnimator;)V"),
                           ("setTransitionName", "(Ljava/lang/String;)V"), ("setLayoutTransition", "(Landroid/animation/LayoutTransition;)V"),
                           ("setOnScrollChangeListener", "(Landroid/view/View$OnScrollChangeListener;)V"), ("scrollTo", "(II)V"), ("scrollBy", "(II)V"),
                           ("offsetTopAndBottom", "(I)V"), ("offsetLeftAndRight", "(I)V"), ("setLeft", "(I)V"), ("setTop", "(I)V"), ("setRight", "(I)V"), ("setBottom", "(I)V"),
                           ("layout", "(IIII)V"), ("measure", "(II)V"), ("setLayoutDirection", "(I)V"), ("setOnGenericMotionListener", "(Landroid/view/View$OnGenericMotionListener;)V"),
                           ("dispatchWindowFocusChanged", "(Z)V"), ("setOnDragListener", "(Landroid/view/View$OnDragListener;)V"),
                           ("setOnContextClickListener", "(Landroid/view/View$OnContextClickListener;)V"), ("setOnCreateContextMenuListener", "(Landroid/view/View$OnCreateContextMenuListener;)V"),
                           ("setDrawingCacheEnabled", "(Z)V"), ("setAccessibilityHeading", "(Z)V"), ("setScreenReaderFocusable", "(Z)V"), ("setStateDescription", "(\(CS))V")] {
                b.method(n, d) { _, _ in }
            }
            for (n, d) in [("getGlobalVisibleRect", "(Landroid/graphics/Rect;)Z"), ("getLocalVisibleRect", "(Landroid/graphics/Rect;)Z"), ("hasWindowFocus", "()Z"),
                           ("isAttachedToWindow", "()Z"), ("dispatchKeyEvent", "(Landroid/view/KeyEvent;)Z"), ("isFocusableInTouchMode", "()Z"), ("isOpaque", "()Z"),
                           ("isScrollContainer", "()Z"), ("isNestedScrollingEnabled", "()Z"), ("isImportantForAccessibility", "()Z"), ("isTemporarilyDetached", "()Z")] {
                b.method(n, d) { vm, _ in vm.ret(n == "isAttachedToWindow" || n == "hasWindowFocus") }
            }
            for m in ["getWindowVisibility", "getPaddingStart", "getPaddingEnd", "getBaseline", "getWindowSystemUiVisibility", "getVerticalScrollbarWidth",
                      "getScrollBarStyle", "getTextDirection", "getTextAlignment", "getAccessibilityLiveRegion", "getLabelFor", "getNextFocusDownId"] {
                b.method(m, "()I") { vm, _ in vm.ret(Int32(m == "getBaseline" ? -1 : 0)) }
            }
            b.method("getHitRect", "(Landroid/graphics/Rect;)V") { _, _ in }
            b.method("getDrawingRect", "(Landroid/graphics/Rect;)V") { _, _ in }
            b.method("dispatchApplyWindowInsets", "(Landroid/view/WindowInsets;)Landroid/view/WindowInsets;") { vm, a in vm.ret(vm.aR(a, 1)) }
            b.method("onApplyWindowInsets", "(Landroid/view/WindowInsets;)Landroid/view/WindowInsets;") { vm, a in vm.ret(vm.aR(a, 1)) }
            b.method("getDrawableState", "()[I") { vm, _ in vm.ret(try vm.newArray("[I", 0)) }
            // DexVM 用: XML の hint を読む・ページの部品に CSS のクラスを付ける
            b.method("dexvmHint", "()Ljava/lang/String;") { vm, a in let v = view(vm, a); vm.ret(v.hint.isEmpty ? nil : vm.str(v.hint)) }
            b.method("dexvmClass", "(Ljava/lang/String;)V") { vm, a in
                vm.android.emit("p", String(view(vm, a).domId), "cls", try vm.toJavaString(vm.aR(a, 1)))
            }
            for m in ["cancelPendingInputEvents", "cancelLongPress", "jumpDrawablesToCurrentState", "refreshDrawableState", "forceLayout",
                      "drawableStateChanged", "clearAnimation"] { b.method(m, "()V") { _, _ in } }
            for m in ["setHapticFeedbackEnabled", "setSoundEffectsEnabled", "setFitsSystemWindows", "setNestedScrollingEnabled", "setKeepScreenOn",
                      "setScrollContainer", "setVerticalScrollBarEnabled", "setHorizontalScrollBarEnabled", "setPressed", "setActivated",
                      "setSaveEnabled", "setDuplicateParentStateEnabled", "setClipToOutline", "setHovered"] { b.method(m, "(Z)V") { _, _ in } }
            for m in ["setTranslationX", "setTranslationY", "setTranslationZ", "setScaleX", "setScaleY", "setRotation", "setRotationX", "setRotationY",
                      "setPivotX", "setPivotY", "setZ"] { b.method(m, "(F)V") { _, _ in } }
            for m in ["getTranslationX", "getTranslationY", "getTranslationZ", "getRotation", "getElevation", "getZ"] { b.method(m, "()F") { vm, _ in vm.ret(Float(0)) } }
            for m in ["getScaleX", "getScaleY"] { b.method(m, "()F") { vm, _ in vm.ret(Float(1)) } }
            // 透明さ（本物と同じく覚えておく。NewPipe などは getAlpha を見てアニメーションを決める）
            b.method("getAlpha", "()F") { vm, a in vm.ret(view(vm, a).tvInts["#alpha"].map { Float(bitPattern: UInt32(bitPattern: $0)) } ?? 1) }
            for m in ["setLayoutDirection", "setTextDirection", "setTextAlignment", "setOverScrollMode", "setScrollBarStyle", "setDrawingCacheEnabledInt",
                      "setSystemUiVisibility", "setAutofillHints", "setImportantForAutofill", "setNextFocusDownId", "setNextFocusUpId",
                      "setNextFocusLeftId", "setNextFocusRightId", "setNextFocusForwardId", "setLabelFor", "setAccessibilityLiveRegion",
                      "setScrollX", "setScrollY", "setMinHeight", "setMinWidth"] { b.method(m, "(I)V") { _, _ in } }
            for m in ["getLayoutDirection", "getSystemUiVisibility", "getOverScrollMode", "getImportantForAccessibility", "getMinimumWidth", "getMinimumHeight"] {
                b.method(m, "()I") { vm, _ in vm.ret(Int32(0)) }
            }
            for m in ["hasFocus", "isFocused", "isPressed", "isActivated", "isHovered", "isInEditMode", "isInLayout", "isLayoutRequested",
                      "hasOnClickListeners", "isSelected", "isHapticFeedbackEnabled", "hasTransientState"] { b.method(m, "()Z") { vm, a in
                vm.ret(m == "hasOnClickListeners" ? view(vm, a).onClick != nil : false)
            } }
            for m in ["isClickable", "isFocusable", "isLongClickable", "isSaveEnabled", "isHardwareAccelerated", "getFitsSystemWindows"] { b.method(m, "()Z") { vm, _ in vm.ret(true) } }
            b.method("performHapticFeedback", "(I)Z") { vm, _ in vm.ret(false) }
            b.method("requestFocus", "(I)Z") { vm, _ in vm.ret(true) }
            b.method("setOnFocusChangeListener", "(Landroid/view/View$OnFocusChangeListener;)V") { _, _ in }
            b.method("setOnKeyListener", "(Landroid/view/View$OnKeyListener;)V") { _, _ in }
            b.method("setTooltipText", "(\(CS))V") { _, _ in }
            b.method("setForeground", "(Landroid/graphics/drawable/Drawable;)V") { _, _ in }
            b.method("getRootWindowInsets", "()Landroid/view/WindowInsets;") { vm, _ in vm.ret(nil as VMObject?) }
            b.method("getHandler", "()Landroid/os/Handler;") { vm, _ in
                let c = try vm.findClass("Landroid/os/Handler;"); try vm.ensureInit(c)
                let o = vm.newObject(c); try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)]); vm.ret(o)
            }
            b.method("getParent", "()Landroid/view/ViewParent;") { vm, a in vm.ret(view(vm, a).parent) }
            b.method("setAlpha", "(F)V") { vm, a in
                let v = view(vm, a), f = vm.aF(a, 1)
                v.tvInts["#alpha"] = Int32(bitPattern: f.bitPattern)
                vm.android.emit("p", String(v.domId), "alpha", String(f))
            }
            b.method("post", "(Ljava/lang/Runnable;)Z") { vm, a in vm.post(try vm.nn(vm.aR(a, 1)), delay: 0); vm.ret(true) }
            b.method("postDelayed", "(Ljava/lang/Runnable;J)Z") { vm, a in vm.post(try vm.nn(vm.aR(a, 1)), delay: vm.aJ(a, 2)); vm.ret(true) }
            b.method("postOnAnimation", "(Ljava/lang/Runnable;)V") { vm, a in vm.post(try vm.nn(vm.aR(a, 1)), delay: 16) }
            b.method("postOnAnimationDelayed", "(Ljava/lang/Runnable;J)V") { vm, a in vm.post(try vm.nn(vm.aR(a, 1)), delay: 16 + vm.aJ(a, 2)) }
            b.method("postInvalidateOnAnimation", "()V") { vm, a in try vm.invokeVirtual(view(vm, a), "invalidate()V") }
            b.method("addOnLayoutChangeListener", "(Landroid/view/View$OnLayoutChangeListener;)V") { vm, a in
                if let l = vm.aR(a, 1) { view(vm, a).layoutListeners.append(l) }
            }
            b.method("removeOnLayoutChangeListener", "(Landroid/view/View$OnLayoutChangeListener;)V") { vm, a in
                let l = vm.aR(a, 1); view(vm, a).layoutListeners.removeAll { $0 === l }
            }
            for m in ["requestLayout", "requestFocus", "clearFocus", "bringToFront"] {
                b.method(m, "()V") { _, _ in }
            }
            for m in ["setClickable", "setFocusable", "setSelected", "setFocusableInTouchMode", "setLongClickable"] {
                b.method(m, "(Z)V") { _, _ in }
            }
            for m in ["setMinimumHeight", "setMinimumWidth"] { b.method(m, "(I)V") { _, _ in } }
            for m in ["getWidth", "getMeasuredWidth"] { b.method(m, "()I") { vm, a in vm.ret(view(vm, a).width) } }
            for m in ["getHeight", "getMeasuredHeight"] { b.method(m, "()I") { vm, a in vm.ret(view(vm, a).height) } }
            for m in ["getLeft", "getTop", "getPaddingLeft", "getPaddingTop", "getPaddingRight", "getPaddingBottom", "getScrollX", "getScrollY"] {
                b.method(m, "()I") { vm, _ in vm.ret(Int32(0)) }
            }
            b.method("getRight", "()I") { vm, a in vm.ret(view(vm, a).width) }
            b.method("getBottom", "()I") { vm, a in vm.ret(view(vm, a).height) }
            b.method("isShown", "()Z") { vm, a in vm.ret(view(vm, a).visibility == 0) }
            b.method("getX", "()F") { vm, _ in vm.ret(Float(0)) }
            b.method("getY", "()F") { vm, _ in vm.ret(Float(0)) }
            if vm.realLayout { layoutViewMethods(b) }
        }
        // View は Object の子だが、ViewGroup は ViewParent でもある
        viewClass("Landroid/view/ViewGroup;", super: V, kind: "ViewGroup") { b in
            func add(_ vm: VM, _ a: Int, _ child: Int, _ index: Int, lp: VMObject?) throws {
                let c = try vm.nn(vm.aR(a, child)) as! VMView
                let pv = view(vm, a)
                var lp = lp
                if vm.realLayout {
                    if lp == nil, c.layoutParams == nil, let o = try vm.appLp(for: c, in: pv) { lp = o }
                    if let l = lp ?? c.layoutParams { let f = try vm.fixLp(pv, l); if f !== l || lp != nil { lp = f } }
                }
                if let l = lp { lpOf(vm, c, l) }
                else if c.layoutParams == nil && !c.hasLp {
                    // 指定がなければ親の決まりで（縦並びの LinearLayout なら横幅いっぱい）
                    let p = view(vm, a)
                    let full = p.kind != "LinearLayout" || p.orientation == 1
                    vm.android.emit("p", String(c.domId), "lp", vm.lpString(full ? -1 : -2, -2, 0, [0, 0, 0, 0], -1))
                }
                vm.addChild(view(vm, a), c, index)
            }
            b.method("addView", "(\(V))V") { vm, a in try add(vm, a, 1, -1, lp: nil) }
            b.method("addView", "(\(V)I)V") { vm, a in try add(vm, a, 1, Int(vm.aI(a, 2)), lp: nil) }
            b.method("addView", "(\(V)Landroid/view/ViewGroup$LayoutParams;)V") { vm, a in try add(vm, a, 1, -1, lp: vm.aR(a, 2)) }
            b.method("addView", "(\(V)ILandroid/view/ViewGroup$LayoutParams;)V") { vm, a in
                try add(vm, a, 1, Int(vm.aI(a, 2)), lp: vm.aR(a, 3))
            }
            b.method("removeView", "(\(V))V") { vm, a in
                if let c = vm.aR(a, 1) as? VMView { vm.removeChild(view(vm, a), c) }
            }
            b.method("removeViewAt", "(I)V") { vm, a in
                let v = view(vm, a), i = Int(vm.aI(a, 1))
                if i >= 0 && i < v.children.count { vm.removeChild(v, v.children[i]) }
            }
            b.method("removeAllViews", "()V") { vm, a in
                let v = view(vm, a)
                for c in v.children { vm.removeChild(v, c) }
            }
            b.method("getChildCount", "()I") { vm, a in vm.ret(Int32(view(vm, a).children.count)) }
            b.method("indexOfChild", "(\(V))I") { vm, a in
                let c = vm.aR(a, 1); vm.ret(Int32(view(vm, a).children.firstIndex { $0 === c } ?? -1))
            }
            b.method("removeViews", "(II)V") { vm, a in
                let v = view(vm, a), s = Int(vm.aI(a, 1)), n = Int(vm.aI(a, 2))
                for c in Array(v.children.dropFirst(s).prefix(n)) { vm.removeChild(v, c) }
            }
            b.method("removeAllViewsInLayout", "()V") { vm, a in let v = view(vm, a); for c in v.children { vm.removeChild(v, c) } }
            b.method("removeViewInLayout", "(\(V))V") { vm, a in if let c = vm.aR(a, 1) as? VMView { vm.removeChild(view(vm, a), c) } }
            // RecyclerView などが使う「いったん外して、また付ける」
            b.method("addViewInLayout", "(\(V)ILandroid/view/ViewGroup$LayoutParams;)Z") { vm, a in
                try add(vm, a, 1, Int(vm.aI(a, 2)), lp: vm.aR(a, 3)); vm.ret(true)
            }
            b.method("addViewInLayout", "(\(V)ILandroid/view/ViewGroup$LayoutParams;Z)Z") { vm, a in
                try add(vm, a, 1, Int(vm.aI(a, 2)), lp: vm.aR(a, 3)); vm.ret(true)
            }
            b.method("detachViewFromParent", "(I)V") { vm, a in
                let v = view(vm, a), i = Int(vm.aI(a, 1))
                if i >= 0 && i < v.children.count { vm.removeChild(v, v.children[i]) }
            }
            b.method("detachViewFromParent", "(\(V))V") { vm, a in if let c = vm.aR(a, 1) as? VMView { vm.removeChild(view(vm, a), c) } }
            b.method("detachViewsFromParent", "(II)V") { vm, a in
                let v = view(vm, a), s = Int(vm.aI(a, 1)), n = Int(vm.aI(a, 2))
                for c in Array(v.children.dropFirst(s).prefix(n)) { vm.removeChild(v, c) }
            }
            b.method("detachAllViewsFromParent", "()V") { vm, a in let v = view(vm, a); for c in v.children { vm.removeChild(v, c) } }
            b.method("attachViewToParent", "(\(V)ILandroid/view/ViewGroup$LayoutParams;)V") { vm, a in
                try add(vm, a, 1, Int(vm.aI(a, 2)), lp: vm.aR(a, 3))
            }
            b.method("removeDetachedView", "(\(V)Z)V") { vm, a in
                if let c = vm.aR(a, 1) as? VMView, let p = c.parent, p === view(vm, a) { vm.removeChild(p, c) }
            }
            for (n, d) in [("getLayoutTransition", "()Landroid/animation/LayoutTransition;"), ("getFocusedChild", "()\(V)")] {
                b.method(n, d) { vm, _ in vm.ret(nil as VMObject?) }
            }
            for (n, d) in [("setClipChildren", "(Z)V"), ("setClipToPadding", "(Z)V"), ("setDescendantFocusability", "(I)V"), ("setMotionEventSplittingEnabled", "(Z)V"),
                           ("setAddStatesFromChildren", "(Z)V"), ("startViewTransition", "(\(V))V"), ("endViewTransition", "(\(V))V"),
                           ("requestDisallowInterceptTouchEvent", "(Z)V"), ("setTransitionGroup", "(Z)V"), ("bringChildToFront", "(\(V))V"),
                           ("setOnHierarchyChangeListener", "(Landroid/view/ViewGroup$OnHierarchyChangeListener;)V"), ("requestChildFocus", "(\(V)\(V))V"),
                           ("setLayoutTransition", "(Landroid/animation/LayoutTransition;)V"), ("setLayoutAnimation", "(Landroid/view/animation/LayoutAnimationController;)V"),
                           ("setPersistentDrawingCache", "(I)V"), ("setAlwaysDrawnWithCacheEnabled", "(Z)V"), ("setChildrenDrawingOrderEnabled", "(Z)V")] {
                b.method(n, d) { _, _ in }
            }
            for (n, d) in [("onInterceptTouchEvent", "(Landroid/view/MotionEvent;)Z"), ("isTransitionGroup", "()Z"), ("getClipChildren", "()Z"), ("getClipToPadding", "()Z"),
                           ("shouldDelayChildPressedState", "()Z")] {
                b.method(n, d) { vm, _ in vm.ret(n == "getClipChildren" || n == "getClipToPadding") }
            }
            b.method("getDescendantFocusability", "()I") { vm, _ in vm.ret(Int32(0x40000)) }
            // ViewParent の残り（入れ子のスクロール・アクセシビリティ）。本物の ViewGroup と同じく「受けない」
            for (n, d) in Builtins.viewParentMethods where !["getParent", "isLayoutRequested", "requestDisallowInterceptTouchEvent", "requestLayout"].contains(n) {
                if d.hasSuffix(")Z") { b.method(n, d) { vm, _ in vm.ret(false) } }
                else if d.hasSuffix(")I") { b.method(n, d) { vm, _ in vm.ret(Int32(0)) } }
                else { b.method(n, d) { _, _ in } }
            }
            b.method("getChildAt", "(I)\(V)") { vm, a in
                let v = view(vm, a), i = Int(vm.aI(a, 1))
                vm.ret(i >= 0 && i < v.children.count ? v.children[i] : nil)
            }
            if vm.realLayout { layoutGroupMethods(b) }
        }
        layoutParamsCtors(vm)
        installMeasureSpec(vm)
        if let vc = vm.classes[V] {
            for (n, ids) in stateSets {
                guard let f = vc.findField(n), f.isStatic, let arr = try? vm.newArray("[I", ids.count) else { continue }
                for (k, id) in ids.enumerated() { arr.p[k] = Int64(Int32(bitPattern: id)) }
                vc.sr[f.slot] = arr
            }
        }
        vm.classes["Landroid/view/ViewGroup;"]!.interfaces = [vm.classes["Landroid/view/ViewParent;"]!, vm.classes["Landroid/view/ViewManager;"]!]

        viewClass("Landroid/widget/LinearLayout;", super: "Landroid/view/ViewGroup;", kind: "LinearLayout") { b in
            b.method("setOrientation", "(I)V") { vm, a in
                let v = view(vm, a); v.orientation = vm.aI(a, 1)
                vm.android.emit("p", String(v.domId), "orient", String(v.orientation))
            }
            b.method("getOrientation", "()I") { vm, a in vm.ret(view(vm, a).orientation) }
            b.method("setGravity", "(I)V") { vm, a in vm.android.emit("p", String(view(vm, a).domId), "gravity", String(vm.aI(a, 1))) }
            b.method("setWeightSum", "(F)V") { _, _ in }
        }
        // 一覧（ListView など）の土台。中身の作り方は Java（framework の AdapterView）にある
        viewClass("Ldexvm/ListBase;", super: "Landroid/view/ViewGroup;", kind: "ListView") { b in
            b.method("<init>", "(\(CTX))V", ctorBody)
            b.method("<init>", "(\(CTX)Landroid/util/AttributeSet;)V", ctorBody)
        }
        viewClass("Landroid/widget/FrameLayout;", super: "Landroid/view/ViewGroup;", kind: "FrameLayout")
        // RelativeLayout は framework の Java（本物と同じ measure・layout）
        viewClass("Landroid/widget/ScrollView;", super: "Landroid/widget/FrameLayout;", kind: "ScrollView")
        viewClass("Landroid/widget/HorizontalScrollView;", super: "Landroid/widget/FrameLayout;", kind: "ScrollView")

        viewClass("Landroid/widget/TextView;", super: V, kind: "TextView") { b in
            func setText(_ vm: VM, _ v: VMView, _ s: [UInt16]) throws {
                let old = v.text
                v.text = s
                vm.android.emit("p", String(v.domId), "text", String(decoding: s, as: UTF16.self))
                if old != s { vm.requestLayout(v) }
                if !v.watchers.isEmpty && old != s { try vm.notifyTextChanged(v, old) }
            }
            // 覚えるだけのもの（取り出せるように）
            func keep(_ name: String, _ type: String, def: ((VM, VMView) throws -> VMObject?)? = nil) {
                b.method("set" + name, "(\(type))V") { vm, a in let v = view(vm, a); v.tvRefs[name] = vm.aR(a, 1) }
                b.method("get" + name, "()\(type)") { vm, a in
                    let v = view(vm, a)
                    if let o = v.tvRefs[name] { vm.ret(o); return }
                    vm.ret(try def?(vm, v) ?? nil)
                }
            }
            keep("Filters", "[Landroid/text/InputFilter;") { vm, _ in try vm.newArray("[Landroid/text/InputFilter;", 0) }
            keep("TransformationMethod", "Landroid/text/method/TransformationMethod;")
            keep("KeyListener", "Landroid/text/method/KeyListener;")
            keep("MovementMethod", "Landroid/text/method/MovementMethod;")
            keep("Ellipsize", "Landroid/text/TextUtils$TruncateAt;")
            keep("Typeface", "Landroid/graphics/Typeface;")
            keep("CustomSelectionActionModeCallback", "Landroid/view/ActionMode$Callback;")
            keep("CustomInsertionActionModeCallback", "Landroid/view/ActionMode$Callback;")
            keep("Error", "Ljava/lang/CharSequence;")
            func keepI(_ name: String, _ def: Int32) {
                b.method("set" + name, "(I)V") { vm, a in view(vm, a).tvInts[name] = vm.aI(a, 1) }
                b.method("get" + name, "()I") { vm, a in vm.ret(view(vm, a).tvInts[name] ?? def) }
            }
            keepI("ImeOptions", 0); keepI("MaxLines", Int32.max); keepI("MinLines", 0); keepI("MaxEms", -1); keepI("MinEms", -1)
            keepI("MaxWidth", Int32.max); keepI("MinWidth", 0); keepI("MaxHeight", Int32.max); keepI("MinHeight", 0)
            keepI("HighlightColor", 0x6633b5e5); keepI("Gravity", 0x800033); keepI("PaintFlags", 0x501); keepI("AutoLinkMask", 0)
            keepI("BreakStrategy", 1); keepI("HyphenationFrequency", 0); keepI("JustificationMode", 0)
            b.method("setCompoundDrawablePadding", "(I)V") { vm, a in let v = view(vm, a); v.tvInts["CompoundDrawablePadding"] = vm.aI(a, 1); vm.android.emit("p", String(v.domId), "cdp", String(Float(vm.aI(a, 1)) / 2)) }
            b.method("getCompoundDrawablePadding", "()I") { vm, a in vm.ret(view(vm, a).tvInts["CompoundDrawablePadding"] ?? 0) }
            b.method("addTextChangedListener", "(Landroid/text/TextWatcher;)V") { vm, a in
                if let w = vm.aR(a, 1) { view(vm, a).watchers.append(w) }
            }
            b.method("removeTextChangedListener", "(Landroid/text/TextWatcher;)V") { vm, a in
                let w = vm.aR(a, 1); view(vm, a).watchers.removeAll { $0 === w }
            }
            b.method("getEditableText", "()Landroid/text/Editable;") { vm, a in vm.ret(try vm.editable(view(vm, a))) }
            b.method("getInputType", "()I") { vm, a in vm.ret(view(vm, a).tvInts["InputType"] ?? (view(vm, a).kind == "EditText" ? 1 : 0)) }
            b.method("getTextSize", "()F") { vm, a in vm.ret(Float(view(vm, a).tvInts["TextSize"] ?? 28)) }
            b.method("getLineHeight", "()I") { vm, a in vm.ret(Int32(Float(view(vm, a).tvInts["TextSize"] ?? 28) * 1.17)) }
            b.method("getLineCount", "()I") { vm, a in vm.ret(Int32(1 + view(vm, a).text.filter { $0 == 10 }.count)) }
            b.method("getAutoSizeTextType", "()I") { vm, _ in vm.ret(Int32(0)) }
            b.method("getAutoSizeStepGranularity", "()I") { vm, _ in vm.ret(Int32(-1)) }
            b.method("getAutoSizeMinTextSize", "()I") { vm, _ in vm.ret(Int32(-1)) }
            b.method("getAutoSizeMaxTextSize", "()I") { vm, _ in vm.ret(Int32(-1)) }
            b.method("getAutoSizeTextAvailableSizes", "()[I") { vm, _ in vm.ret(try vm.newArray("[I", 0)) }
            for n in ["getCompoundDrawables", "getCompoundDrawablesRelative"] {
                b.method(n, "()[Landroid/graphics/drawable/Drawable;") { vm, a in
                    if let o = view(vm, a).tvRefs["#cd"] { vm.ret(o); return }
                    vm.ret(try vm.newArray("[Landroid/graphics/drawable/Drawable;", 4))
                }
            }
            let D = "Landroid/graphics/drawable/Drawable;"
            for n in ["setCompoundDrawables", "setCompoundDrawablesRelative", "setCompoundDrawablesWithIntrinsicBounds", "setCompoundDrawablesRelativeWithIntrinsicBounds"] {
                b.method(n, "(\(D)\(D)\(D)\(D))V") { vm, a in
                    let arr = try vm.newArray("[\(D)", 4)
                    for i in 0..<4 { arr.r[i] = vm.aR(a, 1 + i) }
                    let v = view(vm, a); v.tvRefs["#cd"] = arr
                    for i in 0..<4 {
                        guard let d = vm.aR(a, 1 + i) else { vm.android.emit("p", String(v.domId), "cd\(i)", ""); continue }
                        if n.hasSuffix("IntrinsicBounds") {
                            try vm.invokeVirtual(d, "getIntrinsicWidth()I"); let w = Int32(truncatingIfNeeded: vm.retP)
                            try vm.invokeVirtual(d, "getIntrinsicHeight()I"); let h = Int32(truncatingIfNeeded: vm.retP)
                            try vm.invokeVirtual(d, "setBounds(IIII)V", args: [.int(0), .int(0), .int(Int64(max(w, 0))), .int(Int64(max(h, 0)))])
                        }
                        var sp = try vm.specOf(d)
                        try vm.invokeVirtual(d, "getBounds()Landroid/graphics/Rect;")
                        if let r = vm.retR as? VMObject {
                            let bw = vm.fieldI(r, "right") - vm.fieldI(r, "left"), bh = vm.fieldI(r, "bottom") - vm.fieldI(r, "top")
                            if bw > 0 && bh > 0 { sp.width = Float(bw) / 2; sp.height = Float(bh) / 2 }
                        }
                        if sp.code.hasPrefix("f:") { vm.android.emit("i", sp.code) }
                        vm.android.emit("p", String(v.domId), "cd\(i)", "\(sp.width),\(sp.height);\(sp.code)")
                    }
                }
            }
            b.method("getTextColors", "()Landroid/content/res/ColorStateList;") { vm, a in
                let c = try vm.findClass("Landroid/content/res/ColorStateList;"); try vm.ensureInit(c)
                try vm.invoke(c.findMethod("valueOf(I)Landroid/content/res/ColorStateList;")!, args: [.int(Int64(view(vm, a).textColor))])
            }
            b.method("getHintTextColors", "()Landroid/content/res/ColorStateList;") { vm, _ in
                let c = try vm.findClass("Landroid/content/res/ColorStateList;"); try vm.ensureInit(c)
                try vm.invoke(c.findMethod("valueOf(I)Landroid/content/res/ColorStateList;")!, args: [.int(Int64(Int32(bitPattern: 0x99000000)))])
            }
            b.method("setTextColor", "(Landroid/content/res/ColorStateList;)V") { vm, a in
                guard let csl = vm.aR(a, 1) else { return }
                try vm.invokeVirtual(csl, "getDefaultColor()I")
                let v = view(vm, a); v.textColor = Int32(truncatingIfNeeded: vm.retP)
                vm.android.emit("p", String(v.domId), "textColor", String(v.textColor))
            }
            b.method("getHint", "()\(CS)") { vm, a in vm.ret(view(vm, a).hint.isEmpty ? nil : vm.str(view(vm, a).hint)) }
            b.method("getPaint", "()Landroid/text/TextPaint;") { vm, a in
                let v = view(vm, a)
                if let p = v.tvRefs["#paint"] { vm.ret(p); return }
                let c = try vm.findClass("Landroid/text/TextPaint;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
                try vm.invokeVirtual(o, "setTextSize(F)V", args: [.int(Int64(Float(v.tvInts["TextSize"] ?? 28).bitPattern))])
                v.tvRefs["#paint"] = o
                vm.ret(o)
            }
            b.method("getLayout", "()Landroid/text/Layout;") { vm, _ in vm.ret(nil as VMObject?) }
            // 文字の見た目（style の textSize・textColor・textStyle・textAllCaps）
            func appearance(_ vm: VM, _ v: VMView, _ style: Int32) {
                let env = vm.android
                guard let res = env.res else { return }
                let prevTheme = env.resolveTheme; env.resolveTheme = vm.themeOf(v.context)
                defer { env.resolveTheme = prevTheme }
                let st = UInt32(bitPattern: style)
                if let x = res.themeValue(st, [0x01010095]), let d = env.dimen(x) {
                    v.tvInts["TextSize"] = Int32(d * 2); env.emit("p", String(v.domId), "textSize", String(d))
                }
                if let x = res.themeValue(st, [0x01010098]), let c = env.color(x) {
                    v.textColor = c; env.emit("p", String(v.domId), "textColor", String(c))
                }
                if let x = res.themeValue(st, [0x01010097]), case .int(let i) = x { env.emit("p", String(v.domId), "bold", String(i & 1)) }
                if let x = res.themeValue(st, [0x0101038c]), case .bool(let b) = x { env.emit("p", String(v.domId), "caps", b ? "1" : "0") }
            }
            b.method("setTextAppearance", "(I)V") { vm, a in appearance(vm, view(vm, a), vm.aI(a, 1)); vm.requestLayout(view(vm, a)) }
            b.method("setTextAppearance", "(\(CTX)I)V") { vm, a in appearance(vm, view(vm, a), vm.aI(a, 2)); vm.requestLayout(view(vm, a)) }
            b.method("setTypeface", "(Landroid/graphics/Typeface;I)V") { vm, a in
                let v = view(vm, a); v.tvRefs["Typeface"] = vm.aR(a, 1)
                vm.android.emit("p", String(v.domId), "bold", String(vm.aI(a, 2) & 1))
            }
            b.method("setEditableFactory", "(Landroid/text/Editable$Factory;)V") { _, _ in }
            b.method("setSpannableFactory", "(Landroid/text/Spannable$Factory;)V") { _, _ in }
            b.method("getSelectionStart", "()I") { vm, a in vm.ret(Int32(view(vm, a).text.count)) }
            b.method("getSelectionEnd", "()I") { vm, a in vm.ret(Int32(view(vm, a).text.count)) }
            b.method("hasSelection", "()Z") { vm, _ in vm.ret(false) }
            b.method("setText", "(\(CS))V") { vm, a in
                try setText(vm, view(vm, a), vm.aR(a, 1) == nil ? [] : Array(try vm.toJavaString(vm.aR(a, 1)).utf16))
            }
            b.method("setText", "(I)V") { vm, a in
                guard let v = vm.android.res?.values[UInt32(bitPattern: vm.aI(a, 1))] else {
                    throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", nil)
                }
                try setText(vm, view(vm, a), Array(vm.android.resString(v).utf16))
            }
            b.method("append", "(\(CS))V") { vm, a in
                let v = view(vm, a)
                try setText(vm, v, v.text + Array(try vm.toJavaString(vm.aR(a, 1)).utf16))
            }
            b.method("getText", "()\(CS)") { vm, a in vm.ret(vm.str(view(vm, a).text)) }
            b.method("length", "()I") { vm, a in vm.ret(Int32(view(vm, a).text.count)) }
            // Enter（入力の決定）の知らせ。ページの Enter → VM.editorAction
            b.method("setOnEditorActionListener", "(Landroid/widget/TextView$OnEditorActionListener;)V") { vm, a in
                let v = view(vm, a); v.tvRefs["#edAct"] = vm.aR(a, 1)
                vm.android.emit("p", String(v.domId), "enter", vm.aR(a, 1) == nil ? "0" : "1")
            }
            b.method("setImeOptions", "(I)V") { vm, a in view(vm, a).tvInts["#ime"] = vm.aI(a, 1) }
            b.method("getImeOptions", "()I") { vm, a in vm.ret(view(vm, a).tvInts["#ime"] ?? 0) }
            b.method("onEditorAction", "(I)V") { vm, a in
                let v = view(vm, a)
                if let l = v.tvRefs["#edAct"] {
                    try vm.invokeVirtual(l, "onEditorAction(Landroid/widget/TextView;ILandroid/view/KeyEvent;)Z", args: [.ref(v), .int(Int64(vm.aI(a, 1))), .ref(nil)])
                }
            }
            b.method("setHint", "(\(CS))V") { vm, a in
                vm.android.emit("p", String(view(vm, a).domId), "hint", try vm.toJavaString(vm.aR(a, 1)))
            }
            b.method("setTextSize", "(F)V") { vm, a in
                view(vm, a).tvInts["TextSize"] = Int32(vm.aF(a, 1) * 2); vm.requestLayout(view(vm, a))
                vm.android.emit("p", String(view(vm, a).domId), "textSize", String(vm.aF(a, 1)))
            }
            b.method("setTextSize", "(IF)V") { vm, a in
                let unit = vm.aI(a, 1), s = vm.aF(a, 2)
                view(vm, a).tvInts["TextSize"] = Int32(unit == 0 ? s : s * 2); vm.requestLayout(view(vm, a))
                vm.android.emit("p", String(view(vm, a).domId), "textSize", String(unit == 0 ? s / 2 : s))
            }
            b.method("setTextColor", "(I)V") { vm, a in
                let v = view(vm, a); v.textColor = vm.aI(a, 1)
                vm.android.emit("p", String(v.domId), "textColor", String(v.textColor))
            }
            b.method("getCurrentTextColor", "()I") { vm, a in vm.ret(view(vm, a).textColor) }
            b.method("setGravity", "(I)V") { vm, a in vm.android.emit("p", String(view(vm, a).domId), "gravity", String(vm.aI(a, 1))) }
            b.method("setAllCaps", "(Z)V") { vm, a in vm.android.emit("p", String(view(vm, a).domId), "caps", String(vm.aI(a, 1))) }
            // 行の数（1 なら折り返さずに「…」、2 以上はその行まで）
            func maxl(_ vm: VM, _ v: VMView, _ n: Int32) {
                v.tvInts["MaxLines"] = n
                vm.android.emit("p", String(v.domId), "maxl", String(n)); vm.requestLayout(v)
            }
            b.method("setSingleLine", "()V") { vm, a in maxl(vm, view(vm, a), 1) }
            b.method("setSingleLine", "(Z)V") { vm, a in maxl(vm, view(vm, a), vm.aI(a, 1) != 0 ? 1 : Int32.max) }
            b.method("setLines", "(I)V") { vm, a in maxl(vm, view(vm, a), vm.aI(a, 1)) }
            b.method("setMaxLines", "(I)V") { vm, a in maxl(vm, view(vm, a), vm.aI(a, 1)) }
            b.method("setInputType", "(I)V") { vm, a in
                view(vm, a).tvInts["InputType"] = vm.aI(a, 1)
                vm.android.emit("p", String(view(vm, a).domId), "input", String(vm.aI(a, 1)))
            }
            b.method("setRawInputType", "(I)V") { vm, a in view(vm, a).tvInts["InputType"] = vm.aI(a, 1) }
        }
        viewClass("Landroid/widget/Button;", super: "Landroid/widget/TextView;", kind: "Button")
        viewClass("Landroid/widget/EditText;", super: "Landroid/widget/TextView;", kind: "EditText") { b in
            b.method("getText", "()Landroid/text/Editable;") { vm, a in vm.ret(try vm.editable(view(vm, a))) }
            b.method("setSelection", "(I)V") { _, _ in }
        }
        viewClass("Landroid/widget/ImageView;", super: V, kind: "ImageView") { b in
            b.method("setImageResource", "(I)V") { vm, a in
                let env = vm.android, v = view(vm, a)
                v.tvRefs["#img"] = nil; v.tvInts["#imgRes"] = vm.aI(a, 1); vm.requestLayout(v)
                if let d = env.drawable(.ref(UInt32(bitPattern: vm.aI(a, 1)))) { env.showImage(v, d) } else { env.emit("p", String(v.domId), "src", "") }
            }
            b.method("getDrawable", "()Landroid/graphics/drawable/Drawable;") { vm, a in
                let v = view(vm, a)
                if let d = v.tvRefs["#img"] { vm.ret(d); return }
                if let id = v.tvInts["#imgRes"], let d = try vm.drawableObj(id) { v.tvRefs["#img"] = d; vm.ret(d); return }
                vm.ret(nil as VMObject?)
            }
            b.method("setImageDrawable", "(Landroid/graphics/drawable/Drawable;)V") { vm, a in
                let v = view(vm, a)
                v.tvRefs["#img"] = vm.aR(a, 1); v.tvInts["#imgRes"] = nil; vm.requestLayout(v)
                guard let d = vm.aR(a, 1) else { vm.android.emit("p", String(v.domId), "src", ""); return }
                vm.android.showImage(v, try vm.specOf(d))
            }
            b.method("setImageBitmap", "(Landroid/graphics/Bitmap;)V") { vm, a in
                let v = view(vm, a)
                guard let bm = vm.aR(a, 1) as? VMBitmap else { vm.android.emit("p", String(v.domId), "src", ""); return }
                vm.android.showImage(v, DrawableSpec(code: bm.spec, width: Float(bm.w) / 2, height: Float(bm.h) / 2))
            }
            b.method("setScaleType", "(Landroid/widget/ImageView$ScaleType;)V") { vm, a in
                let v = view(vm, a); v.tvRefs["#scale"] = vm.aR(a, 1)
                vm.android.emit("p", String(v.domId), "scale", String(try vm.enumOrdinal(vm.aR(a, 1))))
            }
            b.method("getScaleType", "()Landroid/widget/ImageView$ScaleType;") { vm, a in
                if let s = view(vm, a).tvRefs["#scale"] { vm.ret(s); return }
                let c = try vm.findClass("Landroid/widget/ImageView$ScaleType;"); try vm.ensureInit(c)
                guard let f = c.findField("FIT_CENTER") else { vm.ret(nil as VMObject?); return }
                vm.ret(f.owner.sr[f.slot])
            }
            // 色の塗りかえ（SVG の絵だけ効く）
            func setTint(_ vm: VM, _ v: VMView, _ c: Int32?) {
                v.tint = c
                if let s = v.srcSpec { vm.android.showImage(v, s) }
            }
            b.method("setColorFilter", "(I)V") { vm, a in setTint(vm, view(vm, a), vm.aI(a, 1)) }
            b.method("setColorFilter", "(ILandroid/graphics/PorterDuff$Mode;)V") { vm, a in setTint(vm, view(vm, a), vm.aI(a, 1)) }
            b.method("setColorFilter", "(Landroid/graphics/ColorFilter;)V") { vm, a in
                guard let f = vm.aR(a, 1), let m = f.cls.findVirtual("getColor()I") else { setTint(vm, view(vm, a), nil); return }
                try vm.invoke(m, args: [.ref(f)]); setTint(vm, view(vm, a), Int32(truncatingIfNeeded: vm.retP))
            }
            b.method("clearColorFilter", "()V") { vm, a in setTint(vm, view(vm, a), nil) }
            b.method("setImageTintList", "(Landroid/content/res/ColorStateList;)V") { vm, a in
                guard let l = vm.aR(a, 1) else { setTint(vm, view(vm, a), nil); return }
                try vm.invokeVirtual(l, "getDefaultColor()I"); setTint(vm, view(vm, a), Int32(truncatingIfNeeded: vm.retP))
            }
            b.method("setImageTintMode", "(Landroid/graphics/PorterDuff$Mode;)V") { _, _ in }
            b.method("setAdjustViewBounds", "(Z)V") { _, _ in }
            // 最大の幅・高さ（px）。測るときに、決まった大きさ（EXACTLY）でなければこれより大きくしない（本物の resolveAdjustedSize）
            b.method("setMaxWidth", "(I)V") { vm, a in let v = view(vm, a); v.tvInts["#maxW"] = vm.aI(a, 1); vm.requestLayout(v) }
            b.method("setMaxHeight", "(I)V") { vm, a in let v = view(vm, a); v.tvInts["#maxH"] = vm.aI(a, 1); vm.requestLayout(v) }
            b.method("getMaxWidth", "()I") { vm, a in vm.ret(view(vm, a).tvInts["#maxW"] ?? Int32.max) }
            b.method("getMaxHeight", "()I") { vm, a in vm.ret(view(vm, a).tvInts["#maxH"] ?? Int32.max) }
            b.method("setImageAlpha", "(I)V") { vm, a in vm.android.emit("p", String(view(vm, a).domId), "alpha", String(Float(vm.aI(a, 1)) / 255)) }
        }
        viewClass("Landroid/widget/ImageButton;", super: "Landroid/widget/ImageView;", kind: "Button")
        viewClass("Landroid/widget/Space;", super: V, kind: "View")

        // チェックボックス・ラジオボタン・スイッチ
        vm.defineInterface("Landroid/widget/CompoundButton$OnCheckedChangeListener;") { b in
            b.abstractMethod("onCheckedChanged", "(Landroid/widget/CompoundButton;Z)V")
        }
        vm.defineInterface("Landroid/widget/RadioGroup$OnCheckedChangeListener;") { b in
            b.abstractMethod("onCheckedChanged", "(Landroid/widget/RadioGroup;I)V")
        }
        viewClass("Landroid/widget/CompoundButton;", super: "Landroid/widget/Button;", kind: "CheckBox") { b in
            b.method("setChecked", "(Z)V") { vm, a in try vm.setChecked(view(vm, a), vm.aI(a, 1) != 0) }
            b.method("isChecked", "()Z") { vm, a in vm.ret(view(vm, a).checked) }
            b.method("toggle", "()V") { vm, a in let v = view(vm, a); try vm.setChecked(v, !v.checked) }
            b.method("setOnCheckedChangeListener", "(Landroid/widget/CompoundButton$OnCheckedChangeListener;)V") { vm, a in
                view(vm, a).onChecked = vm.aR(a, 1)
            }
        }
        vm.classes["Landroid/widget/CompoundButton;"]!.interfaces = [vm.classes["Landroid/widget/Checkable;"]!]
        viewClass("Landroid/widget/CheckBox;", super: "Landroid/widget/CompoundButton;", kind: "CheckBox")
        viewClass("Landroid/widget/RadioButton;", super: "Landroid/widget/CompoundButton;", kind: "RadioButton") { b in
            b.method("toggle", "()V") { vm, a in try vm.setChecked(view(vm, a), true) }
        }
        viewClass("Landroid/widget/Switch;", super: "Landroid/widget/CompoundButton;", kind: "Switch") { b in
            b.method("setTextOn", "(\(CS))V") { _, _ in }
            b.method("setTextOff", "(\(CS))V") { _, _ in }
        }
        viewClass("Landroid/widget/ToggleButton;", super: "Landroid/widget/CompoundButton;", kind: "Switch")
        viewClass("Landroid/widget/RadioGroup;", super: "Landroid/widget/LinearLayout;", kind: "LinearLayout") { b in
            b.method("check", "(I)V") { vm, a in
                let g = view(vm, a), id = vm.aI(a, 1)
                if id == -1 { for c in g.children where c.checked { try vm.setChecked(c, false) } }
                else if let c = vm.findView(g, id) { try vm.setChecked(c, true) }
            }
            b.method("clearCheck", "()V") { vm, a in for c in view(vm, a).children where c.checked { try vm.setChecked(c, false) } }
            b.method("getCheckedRadioButtonId", "()I") { vm, a in
                vm.ret(view(vm, a).children.first { $0.kind == "RadioButton" && $0.checked }?.androidId ?? -1)
            }
            b.method("setOnCheckedChangeListener", "(Landroid/widget/RadioGroup$OnCheckedChangeListener;)V") { vm, a in
                view(vm, a).onChecked = vm.aR(a, 1)
            }
        }

        // ConstraintLayout: 並べ方はページ（android.js）が決める
        viewClass("Landroidx/constraintlayout/widget/ConstraintLayout;", super: "Landroid/view/ViewGroup;", kind: "ConstraintLayout") { b in
            b.method("<init>", "(\(CTX))V", ctorBody)
            b.method("<init>", "(\(CTX)Landroid/util/AttributeSet;)V", ctorBody)
        }
        viewClass("Landroidx/constraintlayout/widget/Guideline;", super: V, kind: "Guideline")
        viewClass("Landroidx/constraintlayout/widget/Barrier;", super: V, kind: "View")
        viewClass("Landroidx/constraintlayout/widget/Group;", super: V, kind: "View")

        // Toast
        vm.defineClass("Landroid/widget/Toast;") { b in
            b.field("text", "Ljava/lang/String;"); b.field("duration", "I")
            b.staticMethod("makeText", "(\(CTX)\(CS)I)Landroid/widget/Toast;") { vm, a in
                let o = VMObject(cls: try vm.findClass("Landroid/widget/Toast;"))
                o.fr[0] = vm.str(try vm.toJavaString(vm.aR(a, 1))); o.fp[1] = vm.aJ(a, 2)
                vm.ret(o)
            }
            b.staticMethod("makeText", "(\(CTX)II)Landroid/widget/Toast;") { vm, a in
                let o = VMObject(cls: try vm.findClass("Landroid/widget/Toast;"))
                if let v = vm.android.res?.values[UInt32(bitPattern: vm.aI(a, 1))] { o.fr[0] = vm.str(vm.android.resString(v)) }
                o.fp[1] = vm.aJ(a, 2)
                vm.ret(o)
            }
            b.method("setDuration", "(I)V") { vm, a in vm.aR(a, 0)!.fp[1] = vm.aJ(a, 1) }
            b.method("show", "()V") { vm, a in
                let o = vm.aR(a, 0)!
                vm.android.emit("t", (o.fr[0] as? VMString)?.string ?? "", String(o.fp[1]))
            }
        }
    }
}
