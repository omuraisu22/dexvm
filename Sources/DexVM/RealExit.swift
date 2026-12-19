// アプリが自分を終わらせる（System.exit・Runtime.halt・Process.killProcess(myPid)）
//
// 本物の Android: プロセスがすぐ終わる（ほかのスレッドも、その場で止まる）。
// アプリが自分の Activity を開くよう頼んで、その画面がまだ前に出ていないうちに終わったら（ProcessPhoenix や NewPipe の「再起動」）、
// システムが新しいプロセスでその画面を開く。アプリが落ちて終わった時（KillApplicationHandler）は開き直さない。
//
// DexVM: 1 つのページが 1 つのプロセス。終わったら、
// - ログに分かる言葉と「終わり方」の行を出し、VM.exitCell を 1 にする（ページはこの数を見て、ログの行がにせものでないと分かる）
// - スレッドあり（ページ）: 鍵（GIL）を持ったまま待ち続ける。ほかの Java のスレッドも先へ進めない。ページが Worker を全部閉じる
// - スレッドなし（ページ）: ProcessExit を投げて戻る（dv_real_start・dv_real_loop が -3 を返す）
// - dexrun: VM.processExitHook（本当にプロセスを終わらせる）
// 開き直すかは VM が決めて「終わり方」の行に書く。開き直すのはページ（読み込み直して、頼まれた画面を開く）

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif

/// アプリが自分を終わらせた（スレッドなしのページで、ここまで戻るために投げる。Java の catch では受け止められない）
public struct ProcessExit: Error, CustomStringConvertible {
    public let code: Int32
    public var description: String { "アプリが自分を終わらせました（終わりの番号 \(code)）" }
}

extension VM {
    /// 0 = まだ動いている・1 = アプリが自分を終わらせた（ページが wasm のメモリで読む。dv_exit_cell）
    nonisolated(unsafe) public static let exitCell: UnsafeMutablePointer<Int32> = {
        let p = UnsafeMutablePointer<Int32>.allocate(capacity: 1); p.pointee = 0; return p
    }()
    /// 終わり方が決まった後に呼ぶ（dexrun: 本当にプロセスを終わらせる・スレッドありのページ: 待ち続ける）。無ければ ProcessExit を投げる
    nonisolated(unsafe) public static var processExitHook: ((Int32) -> Never)? = nil
    /// アプリが開くよう頼んで、まだ前に出ていない自分の Activity（パッケージ/クラス）
    nonisolated(unsafe) static var procStart: String? = nil
    /// アプリが落ちた（受け止められなかった例外 → handleApplicationCrash）
    nonisolated(unsafe) static var procCrashed = false
    /// 今ある「別のプロセス（android:process）に置かれた画面」のプロセスの名前。DexVM はプロセスが 1 つなので同じ中で動いている
    nonisolated(unsafe) static var otherProc: String? = nil
    /// 別のプロセスの画面がある間に、主のプロセスを終わらせるよう頼まれた（その画面が終わったら、まとめて終わらせる）
    nonisolated(unsafe) static var mainKillPending = false

    func installRealExit() {
        func n(_ c: String, _ key: String, _ f: @escaping NativeFn) { natives[c, default: [:]][key] = f }
        // System.exit → Runtime.exit（終わりの係のスレッドを動かしてから）→ nativeExit。Runtime.halt もここ
        n("Ljava/lang/Runtime;", "nativeExit(I)V") { vm, a in
            try vm.exitProcess(vm.aI(a, 0), how: "System.exit(\(vm.aI(a, 0)))")
        }
        // Process.killProcess(pid) → sendSignal(pid, 9)。自分あての 9（SIGKILL）だけがプロセスを終わらせる。
        // ほかの合図（3 = スタックを書き出す・10 = プロファイル）と、ほかのプロセスあては、本物でも何も返さないので、何もしない
        let PR = "Landroid/os/Process;"
        for k in ["sendSignal(II)V", "sendSignalQuiet(II)V"] {
            n(PR, k) { vm, a in
                guard vm.aI(a, 0) == VM.appPid && vm.aI(a, 1) == 9 else { return }
                // 別のプロセスの画面（ProcessPhoenix の PhoenixActivity など）がある間: 本物では、その画面のプロセスが主のプロセスを終わらせ、
                // 自分は動き続けて（次の画面を頼み、終わる）。DexVM は 2 つに分けられないので、その画面が終わるのを待ってから、まとめて終わらせる
                // アプリが落ちた後（KillApplicationHandler）は待たずに終わらせる（落ちたプロセスは本物でもすぐ終わる）
                if let other = VM.otherProc, !VM.procCrashed {
                    if !VM.mainKillPending { vm.log("別のプロセス（\(other)）の画面がある間に、主のプロセスを終わらせる頼み（killProcess）。DexVM はプロセスが 1 つなので、その画面が終わってからまとめて終わらせます") }
                    VM.mainKillPending = true
                    return
                }
                try vm.exitProcess(9, how: "Process.killProcess")
            }
        }
        // sysjar から: 1 = 自分の Activity を開くよう頼んだ・2 = アプリが落ちた・3 = 頼んだ画面がこのプロセスで前に出た・
        // 4 = 別のプロセス（android:process）に置かれた画面を開いた・5 = その画面が終わった
        n("Ldexvm/sys/Sys;", "procNote(ILjava/lang/String;)V") { vm, a in
            switch vm.aI(a, 0) {
            case 1:
                if let o = vm.aR(a, 1), let s = try? vm.toJavaString(o) { VM.procStart = s }
            case 2:
                VM.procCrashed = true
            case 3:
                VM.procStart = nil
            case 4:
                if let o = vm.aR(a, 1), let s = try? vm.toJavaString(o) { VM.otherProc = s }
            case 5:
                VM.otherProc = nil
                if VM.mainKillPending { try vm.exitProcess(9, how: "別のプロセスの画面から頼まれた Process.killProcess") }
            default: break
            }
        }
    }

    /// 最後に係へ渡した例外（同じ例外を 2 回渡さない）
    nonisolated(unsafe) static weak var lastUncaught: VMObject? = nil

    /// 本物の RuntimeInit.commonInit と同じく、例外の係を入れる:
    /// 先にログを書く LoggingHandler（「FATAL EXCEPTION: スレッド名」）と、アプリを終わらせる KillApplicationHandler
    /// （handleApplicationCrash → Process.killProcess(自分) → System.exit(10)）。
    /// アプリが自分の係を入れた時は、本物と同じくそちらが先に呼ばれ、ふつうはこの係に回してくる
    func installCrashHandlers() {
        do {
            let lc = try findClass("Lcom/android/internal/os/RuntimeInit$LoggingHandler;")
            let kc = try findClass("Lcom/android/internal/os/RuntimeInit$KillApplicationHandler;")
            let tc = try findClass("Ljava/lang/Thread;")
            try ensureInit(lc); try ensureInit(kc); try ensureInit(tc)
            guard let li = lc.findMethod("<init>()V"),
                  let ki = kc.findMethod("<init>(Lcom/android/internal/os/RuntimeInit$LoggingHandler;)V"),
                  let sp = tc.findMethod("setUncaughtExceptionPreHandler(Ljava/lang/Thread$UncaughtExceptionHandler;)V"),
                  let sd = tc.findMethod("setDefaultUncaughtExceptionHandler(Ljava/lang/Thread$UncaughtExceptionHandler;)V") else {
                log("例外の係を入れられませんでした（作り方が見つかりません）。受け止められなかった例外は、そのスレッドだけが終わります")
                return
            }
            let lh = newObject(lc); try invoke(li, args: [.ref(lh)])
            let kh = newObject(kc); try invoke(ki, args: [.ref(kh), .ref(lh)])
            try invoke(sp, args: [.ref(lh)])
            try invoke(sd, args: [.ref(kh)])
            log("例外の係を入れました（本物と同じく、どのスレッドでも受け止められなかった例外でアプリが終わります）")
        } catch {
            log("例外の係を入れられませんでした: \(error)。受け止められなかった例外は、そのスレッドだけが終わります")
        }
    }

    /// 今のスレッドで受け止められなかった例外を、本物と同じく Thread.dispatchUncaughtException に渡す
    /// （係が KillApplicationHandler ならアプリが終わる = 戻らないか ProcessExit）。アプリの係が飲み込んで戻ってきたら、そのまま戻る
    public func dispatchUncaughtOnCurrent(_ e: VMObject) throws {
        if let last = VM.lastUncaught, last === e { return }
        VM.lastUncaught = e
        let tc = try findClass("Ljava/lang/Thread;")
        guard let ct = tc.findMethod("currentThread()Ljava/lang/Thread;") else { return }
        try invoke(ct, args: [])
        guard let t = retR else { return }
        do {
            try invokeVirtual(t, "dispatchUncaughtException(Ljava/lang/Throwable;)V", args: [.ref(e)])
        } catch let x as JavaThrow {
            log("例外の係そのものが例外を出しました: " + throwableText(x.obj))
        }
    }

    /// アプリのプロセスを終わらせる（戻らない）
    func exitProcess(_ code: Int32, how: String) throws -> Never {
        if VM.exitCell.pointee != 0 {
            // 2 回目（終わりの途中でほかのスレッドがまた呼んだ）: 何もせず同じように止まる
            if let h = VM.processExitHook { h(code) }
            throw ProcessExit(code: code)
        }
        var restart: String? = nil
        let kind: String
        if VM.procCrashed {
            kind = "crash"
        } else if let s = VM.procStart {
            kind = "restart"; restart = s
        } else {
            kind = "exit"
        }
        switch kind {
        case "crash":
            log("アプリが落ちたので、アプリが自分を終わらせました（\(how)）。本物の Android と同じく、ここで止まります")
        case "restart":
            log("アプリが自分を終わらせました（\(how)）。開くよう頼んだ \(restart!) がまだ出ていなかったので、本物と同じく新しく起動し直して、その画面を開きます")
        default:
            log("アプリが自分を終わらせました（\(how)）")
        }
        VM.exitCell.pointee = 1
        // ページが読む行（exitCell が 1 の時だけ信じる）。形: code=番号 kind=exit|restart|crash restart=パッケージ/クラス か -
        log("終わり方: code=\(code) kind=\(kind) restart=\(restart ?? "-")")
        if let h = VM.processExitHook { h(code) }
        throw ProcessExit(code: code)
    }
}
