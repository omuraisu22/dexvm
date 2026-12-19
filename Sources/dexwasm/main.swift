// dexwasm — Web 版（WKWebView の中）で DexVM を動かすための入口
// JS からは dv_* の関数を呼ぶ。出力は Swift の中にためておき、JS が dv_out_ptr/len で読む
import DexVM
import WASILibc

nonisolated(unsafe) var vm: VM?
nonisolated(unsafe) var outBuf: [UInt8] = []
nonisolated(unsafe) var inBuf: [UInt8] = []

let startInstant = ContinuousClock.now
func now() -> Int64 {
    let d = startInstant.duration(to: .now).components
    return d.seconds * 1_000_000_000 + d.attoseconds / 1_000_000_000
}

/// JS が書き込む場所を用意する（n バイト）
@_expose(wasm, "dv_in")
@_cdecl("dv_in")
func dv_in(_ n: Int32) -> UnsafeMutableRawPointer {
    inBuf = [UInt8](repeating: 0, count: Int(n))
    return inBuf.withUnsafeMutableBytes { $0.baseAddress! }
}

func say(_ s: String) {
    #if DEXVM_THREADS
    // スレッドありの時は、ためずにすぐ Worker からページへ送る（dv_real_run は戻らないので）
    if VM.wasmThreads { let b = Array(s.utf8); b.withUnsafeBufferPointer { js_log($0.baseAddress!, Int32($0.count)) }; return }
    #endif
    outBuf += Array(s.utf8)
}

@_expose(wasm, "dv_create")
@_cdecl("dv_create")
func dv_create() {
    let v = VM()
    v.nanoTime = now
    v.wallMillis = { var tv = timeval(); gettimeofday(&tv, nil); return Int64(tv.tv_sec) * 1000 + Int64(tv.tv_usec) / 1000 }
    v.output = { say($0) }
    v.log = { say("[dexvm] " + $0 + "\n") }
    v.net = wasmNet
    v.hostCall = wasmNetHeld
    v.measureHook = wasmMeasure
    v.mediaHook = wasmMedia
    #if DEXVM_THREADS
    JIT.shared = true
    #endif
    JIT.hook = { js_jit($0, $1, $2, $3, $4, $5) }
    vm = v
}

// MARK: - 速くする（JIT.swift）: wasm に変えたメソッドをページで動かす

@_extern(wasm, module: "dexvm", name: "jit")
func js_jit(_ id: Int32, _ code: UnsafeRawPointer, _ len: Int32, _ fp: UnsafeMutablePointer<Int64>, _ scr: UnsafeMutableRawPointer, _ entry: Int32) -> Int32

/// 速くするのを使うか（ページの ?jit=0 で止める）
@_expose(wasm, "dv_jit")
@_cdecl("dv_jit")
func dv_jit(_ on: Int32) { JIT.on = on != 0; JIT.verbose = on == 2; JIT.log = { s in say("[dexvm] " + s + "\n") } }

/// ページが JIT の wasm に取り込み e.h（dv_arm_vec）を渡せる（step63）。dv_jit の前に呼ぶ
@_expose(wasm, "dv_jit_helper")
@_cdecl("dv_jit_helper")
func dv_jit_helper(_ on: Int32) { VM.armJitHelper(on != 0) }

/// JIT の wasm の中から: その cpu（scr）で 1 命令（ベクタ）を解釈する。0 = できた
@_expose(wasm, "dv_arm_vec")
@_cdecl("dv_arm_vec")
func dv_arm_vec(_ scr: Int32, _ insn: Int32) -> Int32 {
    guard let p = UnsafeMutableRawPointer(bitPattern: UInt(UInt32(bitPattern: scr))) else { return 1 }
    return VM.armJitVec(p, UInt32(bitPattern: insn))
}

/// dv_in に入れた classes.dex を読み込む。1 = 成功
@_expose(wasm, "dv_add_dex")
@_cdecl("dv_add_dex")
func dv_add_dex() -> Int32 {
    guard let v = vm else { return 0 }
    do {
        v.addDex(try DexFile(inBuf))
        return 1
    } catch {
        say("[dexvm] 読み込めません: \(error)\n")
        return 0
    }
}

/// dv_in に入れたクラス名（Lpkg/Main;）の main を動かす
@_expose(wasm, "dv_run_main")
@_cdecl("dv_run_main")
func dv_run_main() -> Int32 {
    guard let v = vm else { return 0 }
    let name = String(decoding: inBuf, as: UTF8.self)
    let t0 = now()
    do {
        try v.runMain(name)
    } catch let t as JavaThrow {
        say("\n[dexvm] 受け止められなかった例外: " + v.throwableText(t.obj) + "\n")
    } catch {
        say("\n[dexvm] エラー: \(error)\n")
    }
    let ms = Double(now() - t0) / 1e6
    say("[dexvm] \(v.executed) 命令, \(Int(ms)) ms, \(Int(Double(v.executed) / max(ms, 0.001) / 1000)) M命令/秒\n")
    return 1
}

@_expose(wasm, "dv_out_ptr")
@_cdecl("dv_out_ptr")
func dv_out_ptr() -> UnsafeRawPointer? { outBuf.withUnsafeBytes { $0.baseAddress } }
@_expose(wasm, "dv_out_len")
@_cdecl("dv_out_len")
func dv_out_len() -> Int32 { Int32(outBuf.count) }
@_expose(wasm, "dv_out_clear")
@_cdecl("dv_out_clear")
func dv_out_clear() { outBuf.removeAll(keepingCapacity: true) }

// MARK: - Android アプリ（APK）

nonisolated(unsafe) var uiBuf: [UInt8] = []

func guarded(_ what: String, _ f: () throws -> Void) {
    guard let v = vm else { return }
    v.watchReset()
    do { try f() } catch let t as JavaThrow {
        say("[dexvm] \(what) で受け止められなかった例外: " + v.throwableText(t.obj) + "\n")
    } catch {
        say("[dexvm] \(what) でエラー: \(error)\n")
    }
    if let env = v.androidEnv, !env.ui.isEmpty {
        uiBuf += Array((env.ui.joined(separator: "\n") + "\n").utf8)
        env.ui.removeAll()
    }
}

/// dv_in に入れた APK を読み込む。1 = 成功
@_expose(wasm, "dv_load_apk")
@_cdecl("dv_load_apk")
func dv_load_apk() -> Int32 {
    var ok: Int32 = 0
    guarded("APK の読み込み") { try vm!.loadApk(inBuf); ok = 1 }
    return ok
}

@_expose(wasm, "dv_start")
@_cdecl("dv_start")
func dv_start() {
    let t0 = now()
    guarded("起動") { try vm!.startActivity() }
    if let v = vm { say("[dexvm] 起動 \(Int(Double(now() - t0) / 1e6)) ms（\(v.executed) 命令）\n") }
}

@_expose(wasm, "dv_click")
@_cdecl("dv_click")
func dv_click(_ id: Int32) { guarded("クリック") { try vm!.click(Int(id)) } }

/// dv_in に入れた文字を、入力欄 id の中身にする
@_expose(wasm, "dv_set_text")
@_cdecl("dv_set_text")
func dv_set_text(_ id: Int32) { vm?.setTextFromUser(Int(id), String(decoding: inBuf, as: UTF8.self)) }

/// 入力欄で Enter を押した
@_expose(wasm, "dv_editor_action")
@_cdecl("dv_editor_action")
func dv_editor_action(_ id: Int32) { guarded("Enter") { vm!.editorAction(Int(id)) } }

/// タイマーを進める。次までのミリ秒（無ければ -1）
@_expose(wasm, "dv_tick")
@_cdecl("dv_tick")
func dv_tick() -> Int32 {
    var next = -1
    guarded("タイマー") { next = try vm!.tick() }
    return Int32(next)
}

@_expose(wasm, "dv_ui_ptr")
@_cdecl("dv_ui_ptr")
func dv_ui_ptr() -> UnsafeRawPointer? { uiBuf.withUnsafeBytes { $0.baseAddress } }
@_expose(wasm, "dv_ui_len")
@_cdecl("dv_ui_len")
func dv_ui_len() -> Int32 { Int32(uiBuf.count) }
@_expose(wasm, "dv_ui_clear")
@_cdecl("dv_ui_clear")
func dv_ui_clear() { uiBuf.removeAll(keepingCapacity: true) }

// MARK: - step3: ライブラリ・戻る・長押し・保存

/// dv_in に入れたライブラリ（classes.dex か、dex の入った .jar）を読み込む。読み込んだ dex の数（失敗は 0）
@_expose(wasm, "dv_add_lib")
@_cdecl("dv_add_lib")
func dv_add_lib() -> Int32 {
    guard let v = vm else { return 0 }
    // 読み終えたら .jar の中身（zip）は手放す（dex は取り出して持っている）
    defer { inBuf = [] }
    do { return Int32(try v.addLibrary(inBuf)) } catch {
        say("[dexvm] ライブラリを読み込めません: \(error)\n")
        return 0
    }
}

/// dv_in に入れた端末の場所（/system/framework/framework.jar など）のライブラリを、全部は運ばずに読み込む。
/// 大きな dex は使う所だけ iPad の側から読む（DexBytes.swift）。読み込んだ dex の数。
/// 一部だけ読む仕組みが無い（古いアプリ）・大きさが分からない時は -1（ページは前と同じく全部を運んで dv_add_lib を呼ぶ）。
/// 読み込みに失敗したら 0（全部を運ぶやり方に戻しても同じく失敗するので、やり直さない）
@_expose(wasm, "dv_add_lib_path")
@_cdecl("dv_add_lib_path")
func dv_add_lib_path() -> Int32 {
    guard let v = vm else { return 0 }
    let path = String(decoding: inBuf, as: UTF8.self)
    inBuf = []
    guard VM.systemFileRange != nil, let slash = path.lastIndex(of: "/") else { return -1 }
    let dir = String(path[..<slash]), name = String(path[path.index(after: slash)...])
    guard let size = VM.systemDirList?(dir).first(where: { $0.0 == name })?.1, size > 0 else { return -1 }
    // 一部だけ読めるか先に確かめる（読めなければ前のやり方へ）
    guard let h = sysRange(path, 0, min(4, size)), h.count == min(4, size) else { return -1 }
    do {
        return Int32(try v.addLibraryRanged(size: size) { sysRange(path, $0, $1) })
    } catch {
        say("[dexvm] ライブラリを読み込めません（\(path)）: \(error)\n")
        return 0
    }
}

/// 戻るボタン
@_expose(wasm, "dv_back")
@_cdecl("dv_back")
func dv_back() { guarded("戻る") { try vm!.back() } }

/// 長押し。受け止めたら 1
@_expose(wasm, "dv_long_click")
@_cdecl("dv_long_click")
func dv_long_click(_ id: Int32) -> Int32 {
    var r: Int32 = 0
    guarded("長押し") { r = try vm!.longClick(Int(id)) ? 1 : 0 }
    return r
}

/// dv_in に入れた「保存した文字」（名前 TAB 中身 の行）を渡す。dv_start の前に呼ぶ
@_expose(wasm, "dv_set_saved")
@_cdecl("dv_set_saved")
func dv_set_saved() { vm?.setSaved(String(decoding: inBuf, as: UTF8.self)) }

// MARK: - step4: 絵・画像・タッチ

/// 描き直しの要る View の onDraw を呼ぶ。まだ描き直しの要る数を返す
@_expose(wasm, "dv_frame")
@_cdecl("dv_frame")
func dv_frame() -> Int32 {
    var n = 0
    guarded("描画") { n = try vm!.frame() }
    return Int32(n)
}

/// 描き直しの要る View の数
@_expose(wasm, "dv_dirty")
@_cdecl("dv_dirty")
func dv_dirty() -> Int32 { Int32((vm?.androidEnv?.dirty.count ?? 0) + (vm?.androidEnv?.scrolling.count ?? 0)) }

/// 部品の大きさ（Android の px）が決まった
@_expose(wasm, "dv_size")
@_cdecl("dv_size")
func dv_size(_ id: Int32, _ w: Int32, _ h: Int32) { guarded("大きさ") { try vm!.viewSized(Int(id), w, h) } }

/// タッチ（0 押した 1 離した 2 動かした 3 取り消し。座標は Android の px）。受け止めたら 1
@_expose(wasm, "dv_touch")
@_cdecl("dv_touch")
func dv_touch(_ id: Int32, _ action: Int32, _ x: Float, _ y: Float) -> Int32 {
    var r: Int32 = 0
    guarded("タッチ") { r = try vm!.touch(Int(id), action, x, y) ? 1 : 0 }
    return r
}

/// 画面の大きさ（Android の px）
@_expose(wasm, "dv_screen")
@_cdecl("dv_screen")
func dv_screen(_ w: Int32, _ h: Int32) { vm?.androidEnv?.screenW = Int(w); vm?.androidEnv?.screenH = Int(h) }

nonisolated(unsafe) var assetBuf: [UInt8] = []

/// dv_in に入れた場所の APK の中のファイルを読む。長さを返す（無ければ -1）。中身は dv_asset_ptr
@_expose(wasm, "dv_asset")
@_cdecl("dv_asset")
func dv_asset() -> Int32 {
    guard let env = vm?.androidEnv else { return -1 }
    let path = String(decoding: inBuf, as: UTF8.self)
    // #m/番号.拡張子 = BitmapFactory などで読んだ画像（ネットの画像）
    if path.hasPrefix("#m/") {
        let n = path.dropFirst(3).prefix { $0.isNumber }
        guard let id = Int(n), let b = env.memImages[id] else { return -1 }
        assetBuf = b
        return Int32(b.count)
    }
    guard let b = try? env.apk.read(path) else { return -1 }
    assetBuf = b
    return Int32(b.count)
}
@_expose(wasm, "dv_asset_ptr")
@_cdecl("dv_asset_ptr")
func dv_asset_ptr() -> UnsafeRawPointer? { assetBuf.withUnsafeBytes { $0.baseAddress } }

// MARK: - step4: ダイアログ・メニュー

/// メニューの i 番目を押した（-1 = ⋮ を開く、-2 = 戻る矢印）
@_expose(wasm, "dv_menu")
@_cdecl("dv_menu")
func dv_menu(_ i: Int32) { guarded("メニュー") { try vm!.menu(Int(i)) } }

/// ダイアログの外を押した
@_expose(wasm, "dv_dialog_out")
@_cdecl("dv_dialog_out")
func dv_dialog_out() { guarded("ダイアログ") { try vm!.dialogOutside() } }

// MARK: - step5: インターネット
// Java の dexvm.Host.net → vm.net → JS の dexvm.net（同期 XHR で アプリの dexvm://app/net/… へ）

@_extern(wasm, module: "dexvm", name: "net")
func js_net(_ req: UnsafePointer<UInt8>, _ reqLen: Int32, _ body: UnsafePointer<UInt8>?, _ bodyLen: Int32) -> Int32

nonisolated(unsafe) var netBuf: [UInt8] = []

/// JS が返事を書き込む場所（n バイト）
@_expose(wasm, "dv_net_buf")
@_cdecl("dv_net_buf")
func dv_net_buf(_ n: Int32) -> UnsafeMutableRawPointer? {
    netBuf = [UInt8](repeating: 0, count: Int(n))
    return netBuf.withUnsafeMutableBytes { $0.baseAddress }
}

func wasmNet(_ req: String, _ body: [UInt8]) -> (Int32, [UInt8]) {
    #if DEXVM_THREADS
    if VM.wasmThreads {
        // スレッドあり: 返事を待つ間は鍵（GIL）を手放す（ほかのスレッドと画面が動き続ける）。
        // 返事は呼んだ Worker（= このスレッド）の JS が持っていて、あとで写してもらう
        let r = Array(req.utf8)
        let code: Int32 = vm.map { v in v.withoutGIL {
            r.withUnsafeBufferPointer { rp in
                body.withUnsafeBufferPointer { bp in js_net(rp.baseAddress!, Int32(rp.count), bp.baseAddress, Int32(bp.count)) }
            }
        } } ?? 503
        let n = Int(js_net_len())
        var out = [UInt8](repeating: 0, count: n)
        if n > 0 { out.withUnsafeMutableBufferPointer { js_net_take($0.baseAddress!) } }
        return (code, out)
    }
    #endif
    netBuf = []
    let r = Array(req.utf8)
    let code = r.withUnsafeBufferPointer { rp in
        body.withUnsafeBufferPointer { bp in js_net(rp.baseAddress!, Int32(rp.count), bp.baseAddress, Int32(bp.count)) }
    }
    let out = netBuf
    netBuf = []
    return (code, out)
}

/// iPad の側のファイル（fs?op=…）: net と同じ道だが、鍵（GIL）を持ったまま待つ（ファイルの表をほかのスレッドが触らないように。1 回は数 ms）
func wasmNetHeld(_ req: String, _ body: [UInt8]) -> (Int32, [UInt8]) {
    #if DEXVM_THREADS
    if VM.wasmThreads {
        let r = Array(req.utf8)
        let code: Int32 = r.withUnsafeBufferPointer { rp in
            body.withUnsafeBufferPointer { bp in js_net(rp.baseAddress!, Int32(rp.count), bp.baseAddress, Int32(bp.count)) }
        }
        let n = Int(js_net_len())
        var out = [UInt8](repeating: 0, count: n)
        if n > 0 { out.withUnsafeMutableBufferPointer { js_net_take($0.baseAddress!) } }
        return (code, out)
    }
    #endif
    return wasmNet(req, body)
}

// MARK: - 本物の layout: 部品の大きさをページで測る（Layout.swift）

@_extern(wasm, module: "dexvm", name: "measure")
func js_measure(_ id: Int32, _ ws: Int32, _ hs: Int32) -> Int32

func wasmMeasure(_ id: Int, _ ws: Int32, _ hs: Int32) -> (Int32, Int32)? {
    // まだ送っていない画面の命令を先に渡す（JS は測る前にそれを当てはめる）
    if let env = vm?.androidEnv, !env.ui.isEmpty {
        uiBuf += Array((env.ui.joined(separator: "\n") + "\n").utf8)
        env.ui.removeAll()
    }
    let r = UInt32(bitPattern: js_measure(Int32(id), ws, hs))
    if r == 0xffff_ffff { return nil }
    return (Int32(r >> 16), Int32(r & 0xffff))
}

// MARK: - 動画・音（MediaCodec・AudioTrack → ページの WebCodecs・Web Audio）

@_extern(wasm, module: "dexvm", name: "media")
func js_media(_ op: Int32, _ id: Int32, _ ptr: UnsafeMutablePointer<UInt8>?, _ len: Int32, _ a: Double, _ b: Int32) -> Int32

func wasmMedia(_ op: Int32, _ id: Int32, _ buf: inout [UInt8], _ a: Double, _ b: Int32) -> Int32 {
    // 絵を出す先の部品がページにできているように、まだ送っていない画面の命令を先に渡す
    if let env = vm?.androidEnv, !env.ui.isEmpty {
        uiBuf += Array((env.ui.joined(separator: "\n") + "\n").utf8)
        env.ui.removeAll()
    }
    let n = Int32(buf.count)
    return buf.withUnsafeMutableBufferPointer { js_media(op, id, $0.baseAddress, n, a, b) }
}

/// 試験用: 例外・未実装の場所を出す（ページの ?trace=1）
@_expose(wasm, "dv_trace")
@_cdecl("dv_trace")
func dv_trace(_ on: Int32) { vm?.traceWarn = on != 0 }

// MARK: - 本物モード（Android 17 の framework.jar をそのまま動かす）
// 端末のファイル（/system/… /apex/…）は JS の dexvm.sysfile（同期 XHR でアプリの dexvm://app/sys/…）で読む。
// 窓を描き終えるたびに dexvm.present を呼ぶ（JS は dv_gfx_* で命令と画像を受け取り、gfx.js で描く）

@_extern(wasm, module: "dexvm", name: "sysfile")
func js_sysfile(_ path: UnsafePointer<UInt8>, _ len: Int32, _ list: Int32) -> Int32
@_extern(wasm, module: "dexvm", name: "present")
func js_present(_ window: Int32)

func sysCall(_ path: String, list: Bool) -> [UInt8]? {
    // 端末のファイルは /system/ と /apex/ の下だけ（ほかはアプリの中の VFS）
    guard path.hasPrefix("/system/") || path.hasPrefix("/apex/") else { return nil }
    netBuf = []
    let p = Array(path.utf8)
    let n = p.withUnsafeBufferPointer { js_sysfile($0.baseAddress!, Int32($0.count), list ? 1 : 0) }
    if n < 0 { netBuf = []; return nil }
    let out = netBuf
    netBuf = []
    return out
}

/// 端末のファイルの一部（list = 2・名前は「場所:長さ:端末の場所」）。古いアプリ（/sysr/ が無い）では nil
func sysRange(_ path: String, _ off: Int, _ len: Int) -> [UInt8]? {
    guard path.hasPrefix("/system/") || path.hasPrefix("/apex/") else { return nil }
    if len == 0 { return [] }
    netBuf = []
    let p = Array("\(off):\(len):\(path)".utf8)
    let n = p.withUnsafeBufferPointer { js_sysfile($0.baseAddress!, Int32($0.count), 2) }
    if n < 0 { netBuf = []; return nil }
    let out = netBuf
    netBuf = []
    return out.count == len ? out : nil
}

/// Go 版（メモリの少ない端末）としてアプリに見せる（dv_create の前に呼ぶ。ページの「Go 版」のスイッチ）
@_expose(wasm, "dv_lowram")
@_cdecl("dv_lowram")
func dv_lowram(_ on: Int32) { VM.setLowRam(on != 0) }

/// 本物モードにする（dv_create の前に呼ぶ）
@_expose(wasm, "dv_real")
@_cdecl("dv_real")
func dv_real() {
    VM.realFramework = true
    VM.systemFileLoader = { sysCall($0, list: false) }
    VM.systemFileRange = { sysRange($0, $1, $2) }
    VM.systemDirList = { dir in
        guard let b = sysCall(dir, list: true) else { return [] }
        // 1 行に「名前 TAB 大きさ」
        return String(decoding: b, as: UTF8.self).split(separator: "\n").compactMap { l in
            let f = l.split(separator: "\t")
            guard f.count == 2, let n = Int(f[1]) else { return nil }
            return (String(f[0]), n)
        }
    }
    RealSurface.onPresent = { n in
        #if DEXVM_THREADS
        // スレッドあり: ページが前の絵を描き終えるのを待つ間は鍵（GIL）を放す（動画・音のスレッドが止まらないように）
        if VM.wasmThreads, let v = vm { v.withoutGIL { js_present(-1) } }
        #endif
        js_present(Int32(n))
    }
}

/// dv_in に入れた「名前 TAB 値」（package・apk・activity）
@_expose(wasm, "dv_app_info")
@_cdecl("dv_app_info")
func dv_app_info() {
    let f = String(decoding: inBuf, as: UTF8.self).split(separator: "\t", maxSplits: 1)
    if f.count == 2 { VM.appInfo[String(f[0])] = String(f[1]) }
}

nonisolated(unsafe) var mountPath = ""
/// 端末の場所を決める（次の dv_mount で使う）
@_expose(wasm, "dv_mount_path")
@_cdecl("dv_mount_path")
func dv_mount_path() { mountPath = String(decoding: inBuf, as: UTF8.self) }
/// dv_in に入れた中身を、dv_mount_path の場所に置く（アプリの APK など）
@_expose(wasm, "dv_mount")
@_cdecl("dv_mount")
func dv_mount() { vm?.vfs.mount(mountPath, inBuf) }

/// Looper が待ちに入ったら戻る。戻り値: 次に回すまでの ms（-1 = 知らせが来るまで、-2 = 終わった・止まった）
func realRun(_ what: String, _ f: () throws -> Void) -> Int32 {
    guard let v = vm else { return -2 }
    v.looperStopOnWait = true
    v.watchReset()
    // アプリが自分を終わらせた（System.exit・killProcess）: -3（ページは「終わり方」の行を見て、終わる・開き直す）
    if VM.exitCell.pointee != 0 { return -3 }
    do {
        try f()
        return VM.exitCell.pointee != 0 ? -3 : -2
    } catch let w as LooperIdle {
        if VM.exitCell.pointee != 0 { return -3 }
        return w.timeoutMillis < 0 ? -1 : w.timeoutMillis
    } catch is ProcessExit {
        return -3
    } catch let t as JavaThrow {
        if VM.exitCell.pointee != 0 { return -3 }
        // スレッドが 1 本しか無いための DexVM の限り（アプリのせいではない）: アプリが落ちた扱いにはせず、止まったと知らせる
        let text = v.throwableText(t.obj)
        if text.contains("(single thread") {
            say("[dexvm] \(what) はスレッドなしの版では続けられません（スレッドありの版なら動く見込みです）: " + text + "\n")
            return -2
        }
        // 主のスレッドで受け止められなかった例外: 本物と同じく係へ（ふつうはここでアプリが終わる）
        do { try v.dispatchUncaughtOnCurrent(t.obj) } catch is ProcessExit { return -3 } catch {}
        if VM.exitCell.pointee != 0 { return -3 }
        say("[dexvm] \(what) で受け止められなかった例外: " + v.throwableText(t.obj) + "\n")
    } catch {
        if VM.exitCell.pointee != 0 { return -3 }
        say("[dexvm] \(what) でエラー: \(error)\n")
    }
    return VM.exitCell.pointee != 0 ? -3 : -2
}

/// アプリが自分を終わらせたかの数の場所（wasm のメモリの中の 4 バイト。0 = 動いている・1 = 終わった）。
/// ページはログの「終わり方」の行を、この数が 1 の時だけ信じる（アプリが同じ字をログに書いても、だまされない）
@_expose(wasm, "dv_exit_cell")
@_cdecl("dv_exit_cell")
func dv_exit_cell() -> Int32 { Int32(Int(bitPattern: VM.exitCell)) }

/// ActivityThread.main（本物の起動の流れ）。初めの Looper の待ちまで動かす
@_expose(wasm, "dv_real_start")
@_cdecl("dv_real_start")
func dv_real_start() -> Int32 {
    let t0 = now()
    vm?.enableNative()   // ネイティブ部品（.so）を読む（APK の lib/arm64-v8a）
    let r = realRun("起動") { try vm!.runMain("Landroid/app/ActivityThread;") }
    if let v = vm { say("[dexvm] 起動 \(Int(Double(now() - t0) / 1e6)) ms（\(v.executed) 命令）\n") }
    return r
}

/// 主の Looper をもう一度回す（時間が来た・画面の合図・タッチのあと）
@_expose(wasm, "dv_real_loop")
@_cdecl("dv_real_loop")
func dv_real_loop() -> Int32 {
    realRun("Looper") { try vm!.runMainLooperAgain() }
}

nonisolated(unsafe) var gfxBuf: [UInt8] = []
/// 溜まった描画の命令を取り出す（長さ。中身は dv_gfx_ptr）
@_expose(wasm, "dv_gfx_take")
@_cdecl("dv_gfx_take")
func dv_gfx_take() -> Int32 { gfxBuf = Array(GfxOut.take().utf8); return Int32(gfxBuf.count) }
@_expose(wasm, "dv_gfx_ptr")
@_cdecl("dv_gfx_ptr")
func dv_gfx_ptr() -> UnsafeRawPointer? { gfxBuf.withUnsafeBytes { $0.baseAddress } }
/// dv_in に入れた鍵の画像の中身（長さ、無ければ -1。中身は dv_asset_ptr）。渡したものは Swift から消す
@_expose(wasm, "dv_gfx_blob")
@_cdecl("dv_gfx_blob")
func dv_gfx_blob() -> Int32 {
    let k = String(decoding: inBuf, as: UTF8.self)
    guard let b = GfxOut.blob(k) else { return -1 }
    GfxOut.dropBlob(k)
    assetBuf = b
    return Int32(b.count)
}

/// dv_in に入れた APK を、本物と同じ場所（/data/app/パッケージ/base.apk）に置く。パッケージ名の長さを返し、名前は dv_out に出す（失敗は 0）
@_expose(wasm, "dv_real_apk")
@_cdecl("dv_real_apk")
func dv_real_apk() -> Int32 {
    guard let v = vm, let pkg = VM.manifestPackage(inBuf) else { say("[dexvm] APK の AndroidManifest.xml が読めません\n"); return 0 }
    let path = "/data/app/\(pkg)/base.apk"
    VM.appInfo["package"] = pkg
    VM.appInfo["apk"] = path
    v.vfs.mount(path, inBuf)
    v.makeAppDirs(pkg)
    inBuf = []
    say("[dexvm] アプリ: \(pkg)\n")
    return Int32(pkg.utf8.count)
}

/// タッチ（0 押した・1 離した・2 動いた・3 取り消し、指の番号、窓の px）。そのあと Looper を回す（戻り値は dv_real_loop と同じ）
@_expose(wasm, "dv_real_touch")
@_cdecl("dv_real_touch")
func dv_real_touch(_ kind: Int32, _ id: Int32, _ x: Float, _ y: Float) -> Int32 {
    realRun("タッチ") {
        _ = try vm!.injectTouch(kind, id: id, x: x, y: y)
        try vm!.runMainLooperAgain()
    }
}

/// キー（0 押した・1 離した、Android のキー番号。戻る = 4）。そのあと Looper を回す
@_expose(wasm, "dv_real_key")
@_cdecl("dv_real_key")
func dv_real_key(_ action: Int32, _ code: Int32) -> Int32 {
    realRun("キー") {
        _ = try vm!.injectKey(action, code: code)
        try vm!.runMainLooperAgain()
    }
}

/// キーボード（op: 0 確定・1 変換中・2 変換を終える・3 消す・4 決定・5 キー。文字は inBuf）。そのあと Looper を回す
@_expose(wasm, "dv_real_ime")
@_cdecl("dv_real_ime")
func dv_real_ime(_ op: Int32, _ a: Int32, _ b: Int32) -> Int32 {
    let text = String(decoding: inBuf, as: UTF8.self)
    return realRun("キーボード") {
        try vm!.imeOp(op, text: text, a: a, b: b)
        try vm!.runMainLooperAgain()
    }
}

// MARK: - スレッドあり（dexvm-mt.wasm）: ページが VM を Worker に入れ、Java のスレッド 1 本ごとに Worker を 1 つ使う

#if DEXVM_THREADS
@_extern(wasm, module: "dexvm", name: "log")
func js_log(_ p: UnsafePointer<UInt8>, _ n: Int32)
@_extern(wasm, module: "dexvm", name: "net_len")
func js_net_len() -> Int32
@_extern(wasm, module: "dexvm", name: "net_take")
func js_net_take(_ p: UnsafeMutablePointer<UInt8>)
/// ページからの入力（16 バイトずつ: 種類・番号・x・y。種類 0〜3 はタッチ、100 + 押した/離した はキーで番号がキーの番号）。数を返す
@_extern(wasm, module: "dexvm", name: "input")
func js_input(_ p: UnsafeMutablePointer<Int32>, _ max: Int32) -> Int32

/// 今 pthread_create で頼んだスレッドの Worker の番号（この Worker が出したもの）
@_extern(wasm, module: "dexvm", name: "spawned_tid")
func js_spawned_tid() -> Int32
/// 動けなくなったスレッドの Worker の番号を 1 つ取る（無ければ 0）
@_extern(wasm, module: "dexvm", name: "dead_tid")
func js_dead_tid() -> Int32

/// スレッドありにする（dv_real の後、dv_create の前に呼ぶ）
@_expose(wasm, "dv_real_mt")
@_cdecl("dv_real_mt")
func dv_real_mt() {
    VM.wasmThreads = true
    VM.spawnedTidHook = { js_spawned_tid() }
    VM.deadTidHook = { js_dead_tid() }
    // アプリが自分を終わらせた: 鍵（GIL）を持ったまま、このスレッドは待ち続ける（ほかの Java のスレッドも先へ進めない。本物の exit_group と同じく、その場で止まる）。
    // ページが「終わり方」の行を見て Worker を全部閉じる
    VM.processExitHook = { _ in VM.waitForever() }
}

/// ページが「動けなくなったスレッドがある」時に足す数の場所（wasm のメモリの中）
@_expose(wasm, "dv_crumb")
@_cdecl("dv_crumb")
func dv_crumb() -> Int32 { Int32(Int(bitPattern: VM.crumbBuf)) }

@_expose(wasm, "dv_dead_cell")
@_cdecl("dv_dead_cell")
func dv_dead_cell() -> Int32 { Int32(Int(bitPattern: VM.deadCell)) }

/// ActivityThread.main を最後まで動かす（戻らない）。主の Looper は本当に待ち、入力は待ちの中で 10ms ごとに見る
@_expose(wasm, "dv_real_run")
@_cdecl("dv_real_run")
func dv_real_run() -> Int32 {
    guard let v = vm else { return -2 }
    v.looperStopOnWait = false
    v.watchStart = 0
    var buf = [Int32](repeating: 0, count: 4 * 64)
    var imeText: [UInt16] = []
    var lastInput: Int64 = 0
    v.inputPollHook = { [unowned v] in
        let n = Int(buf.withUnsafeMutableBufferPointer { js_input($0.baseAddress!, 64) })
        let now = v.javaNanos()
        if n > 0 { lastInput = now }
        for i in 0..<n {
            let k = buf[i * 4], id = buf[i * 4 + 1]
            let x = Float(bitPattern: UInt32(bitPattern: buf[i * 4 + 2])), y = Float(bitPattern: UInt32(bitPattern: buf[i * 4 + 3]))
            if k == 210 { imeText.append(UInt16(truncatingIfNeeded: id)) }
            else if k >= 200 && k < 210 {
                // キーボード: 210 で 1 字ずつためた文字と、200+番号（id = a、x の欄 = b）
                let t = String(decoding: imeText, as: UTF16.self); imeText = []
                try v.imeOp(k - 200, text: t, a: id, b: Int32(x))
            }
            else if k >= 100 { _ = try v.injectKey(k - 100, code: id) } else { _ = try v.injectTouch(k, id: id, x: x, y: y) }
        }
        // 触っている間と、触り終えて 10 秒までは 10ms ごとに見る。そのあとは 16ms ごと（画面 1 枚の間隔。最初のタッチの遅れはそれまで）
        // （step39o の 30ms は最初のタッチが重く感じるので戻した）
        return now + (now - lastInput < 10_000_000_000 ? 10_000_000 : 16_000_000)
    }
    let t0 = now()
    v.enableNative()   // ネイティブ部品（.so）を読む（APK の lib/arm64-v8a）
    say("[dexvm] スレッドありで起動します\n")
    do {
        try v.runMain("Landroid/app/ActivityThread;")
    } catch is ProcessExit {
        return -3
    } catch let t as JavaThrow {
        say("[dexvm] 主のスレッドで受け止められなかった例外: " + v.throwableText(t.obj) + "\n")
    } catch {
        say("[dexvm] 主のスレッドが止まりました: \(error)\n")
    }
    say("[dexvm] 終わり（\(Int(Double(now() - t0) / 1e6)) ms、\(v.executed) 命令）\n")
    return -2
}
#endif

/// 今ある画像の鍵（改行区切り。中身は dv_asset_ptr）
@_expose(wasm, "dv_gfx_blob_keys")
@_cdecl("dv_gfx_blob_keys")
func dv_gfx_blob_keys() -> Int32 {
    assetBuf = Array(GfxOut.blobKeys.joined(separator: "\n").utf8)
    return Int32(assetBuf.count)
}
