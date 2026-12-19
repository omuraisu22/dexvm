// dexrun — Linux で DexVM を試す: dexrun classes.dex クラス名
import DexVM
#if canImport(Glibc)
import Glibc
#endif

let args = CommandLine.arguments
guard args.count >= 2 else {
    print("使い方: dexrun classes.dex Lpkg/Main;  /  dexrun app.apk [click=ID] [text=ID:文字] ...")
    exit(1)
}
func readFile(_ path: String) -> [UInt8] {
    guard let f = fopen(path, "rb") else { print("開けません: \(path)"); exit(1) }
    var bytes: [UInt8] = []
    var buf = [UInt8](repeating: 0, count: 65536)
    while true {
        let n = fread(&buf, 1, buf.count, f)
        if n <= 0 { break }
        bytes += buf[0..<n]
    }
    fclose(f)
    return bytes
}
if args[1] == "--armtest" {
    // dexrun --armtest lib.so 関数名 … ARM64 の .so を読み込んで関数を呼ぶ
    let vm = VM()

    print(vm.armTest(readFile(args[2]), name: String(args[2].split(separator: "/").last!), fn: args.count > 3 ? args[3] : "test_main"))
    exit(0)
}
if args[1] == "--armjitcover" {
    // dexrun --armjitcover 命令の表（1 行に「番号 16 進の命令」）… ネイティブの JIT が変えられない命令を出す
    var bad = 0, all = 0, kinds = [0, 0, 0, 0]
    let txt = String(decoding: readFile(args[2]), as: UTF8.self)
    for line in txt.split(separator: "\n") {
        let p = line.split(separator: " ")
        guard p.count >= 2, let v = UInt32(p[1], radix: 16) else { continue }
        all += 1
        let k = VM.armJitCover(v)
        kinds[k] += 1
        if k != 0 { bad += 1; print(["", "HELP", "NO", "UNDEF"][k] + " \(p[0]) " + String(v, radix: 16)) }
    }
    print("全部 \(all)・wasm に直す \(kinds[0])・領域の中で解釈に頼む \(kinds[1])・出て解釈する \(kinds[2])・命令ではない \(kinds[3])")
    exit(0)
}
if args[1] == "--armjitdump" {
    // dexrun --armjitdump lib.so 出す所 関数名の頭 … ネイティブの JIT が書く wasm を関数ごとに出す
    print(VM().armJitDump(readFile(args[2]), name: String(args[2].split(separator: "/").last!), dir: args[3], prefix: args[4]))
    exit(0)
}
if args[1] == "--refs" {
    // dexrun --refs x.dex クラス名の一部 … その dex が呼んでいるメソッド（よそのクラスのも）
    let d = try! DexFile(readFile(args[2]))
    for i in 0..<d.methods.count where d.methodClass(i).contains(args[3]) {
        print(d.methodClass(i) + "->" + d.methodName(i) + d.methodDesc(i))
    }
    for f in d.fields where d.types[Int(f.classIdx)].contains(args[3]) {
        print(d.types[Int(f.classIdx)] + "." + d.strings[Int(f.nameIdx)] + ":" + d.types[Int(f.typeIdx)])
    }
    exit(0)
}
if args[1] == "--uses" {
    // dexrun --uses x.dex 呼ぶ側のクラス名の一部 呼ばれる側の名前の一部 … どのメソッドが何を呼んでいるか
    let d = try! DexFile(readFile(args[2]))
    func width(_ op: UInt16, _ ins: [UInt16], _ pc: Int) -> Int {
        let o = Int(op & 0xff)
        if o == 0 {
            switch ins[pc] {
            case 0x0100: return 4 + Int(ins[pc + 1]) * 2
            case 0x0200: return 2 + Int(ins[pc + 1]) * 4
            case 0x0300: let w = Int(ins[pc + 1]); let n = Int(ins[pc + 2]) | Int(ins[pc + 3]) << 16; return 4 + (n * w + 1) / 2
            default: return 1
            }
        }
        switch o {
        case 0x01, 0x04, 0x07, 0x0a...0x12, 0x1d, 0x1e, 0x21, 0x27, 0x28, 0x7b...0x8f, 0xb0...0xcf: return 1
        case 0x03, 0x06, 0x09, 0x14, 0x17, 0x1b, 0x24, 0x25, 0x2a, 0x2b, 0x2c, 0x6e...0x72, 0x74...0x78, 0xfc, 0xfd: return 3
        case 0x18: return 5
        case 0xfa, 0xfb: return 4
        default: return 2
        }
    }
    for cd in d.classDefs where d.types[cd.classIdx].contains(args[3]) {
        for m in cd.directMethods + cd.virtualMethods {
            guard let c = m.code else { continue }
            var pc = 0
            var seen = Set<String>()
            while pc < c.insns.count {
                let op = c.insns[pc] & 0xff
                if (0x6e...0x72).contains(op) || (0x74...0x78).contains(op) || op == 0xfa || op == 0xfb {
                    let mi = Int(c.insns[pc + 1])
                    let t = d.methodClass(mi) + "->" + d.methodName(mi) + d.methodDesc(mi)
                    if t.contains(args[4]) && seen.insert(t).inserted {
                        print(d.types[cd.classIdx] + "->" + d.methodName(m.methodIdx) + "  →  " + t)
                    }
                }
                pc += width(c.insns[pc], c.insns, pc)
            }
        }
    }
    exit(0)
}
if args[1] == "--natives" {
    // dexrun --natives x.dex クラス名の一部 … native と書かれたメソッドの一覧
    let d = try! DexFile(readFile(args[2]))
    for cd in d.classDefs where args.count < 4 || d.types[cd.classIdx].contains(args[3]) {
        for m in cd.directMethods + cd.virtualMethods where m.access & 0x0100 != 0 || getenv("ALLM") != nil {
            print(d.types[cd.classIdx] + "->" + d.methodName(m.methodIdx) + d.methodDesc(m.methodIdx) + (m.access & 8 != 0 ? " static" : ""))
        }
    }
    exit(0)
}
let bytes = readFile(args[1])
/// 追加の dex（ライブラリ）: 環境変数 LIBDEX にコロン区切りで
let libDex = (getenv("LIBDEX").map { String(cString: $0) } ?? "").split(separator: ":").map(String.init)

/// ライブラリを読み込む（DEXPAGE=1 なら、大きな dex は使う所だけ読む形。DEXPAGECAP=MB で覚えておく上限）
if let c = getenv("DEXPAGECAP").flatMap({ Int(String(cString: $0)) }) { DexBytes.pageCap = c << 20 }
func loadLib(_ vm: VM, _ path: String) throws {
    guard getenv("DEXPAGE") != nil, let f = fopen(path, "rb") else { _ = try vm.addLibrary(readFile(path)); return }
    fseeko(f, 0, SEEK_END)
    let size = Int(ftello(f))
    _ = try vm.addLibraryRanged(size: size) { off, len in
        guard off >= 0, len >= 0, off + len <= size, fseeko(f, off_t(off), SEEK_SET) == 0 else { return nil }
        var b = [UInt8](repeating: 0, count: len)
        let n = b.withUnsafeMutableBufferPointer { fread($0.baseAddress, 1, len, f) }
        return n == len ? b : nil
    }
}

VM.realFramework = getenv("REALFW") != nil
if getenv("LOWRAM") != nil { VM.setLowRam(true) }   // Go 版（メモリの少ない端末）として見せる試験
VM.clinitLog = getenv("NOCLINITLOG") == nil
VM.disableOSThreads = getenv("NOTHR") != nil
GCReg.debug = getenv("GCDEBUG") != nil
VMProf.on = getenv("DEXPROF") != nil
VMString.trim = getenv("STRNOTRIM") == nil
if let k = getenv("KEEPALIVE"), let v = Double(String(cString: k)) { VM.keepAliveCapNs = Int64(v * 1e9) }
if let k = getenv("COREIDLE"), let v = Double(String(cString: k)) { VM.coreIdleNs = Int64(v * 1e9) }
if let g = getenv("GCAT").flatMap({ Int(String(cString: $0)) }) { GCReg.nextAt = g; GCReg.minAt = g; GCReg.testStep = g }   // 試験用: 片付けを早めに
// 本物モードで起動するアプリ: APP_PKG・APP_APK・APP_ACT
for (k, e) in [("package", "APP_PKG"), ("apk", "APP_APK"), ("activity", "APP_ACT"), ("screen", "APP_SCREEN"), ("start", "APP_START")] {
    if let v = getenv(e) { VM.appInfo[k] = String(cString: v) }
}
// アプリが自分を終わらせた（System.exit・killProcess）: dexrun のプロセスも本当に終わる（番号はアプリの番号）
VM.processExitHook = { code in
    print("[dexrun] アプリが自分を終わらせたので、dexrun も終わります（\(code)）")
    fflush(stdout)
    exit(code)
}
// 本物の端末のファイル: 端末の場所 → この機械の場所（SYSROOT の既定は /home/user/images）
let sysRoot = getenv("SYSROOT").map { String(cString: $0) } ?? "/home/user/images"
let sysMap: [(String, String)] = [("/system/framework/", sysRoot + "/fw/"), ("/apex/com.android.i18n/etc/icu/", sysRoot + "/i18n/"),
                                  ("/apex/com.android.i18n/javalib/", sysRoot + "/i18n/"), ("/apex/com.android.art/javalib/", sysRoot + "/art/"),
                                  ("/system/fonts/", sysRoot + "/fonts/"), ("/system/etc/", sysRoot + "/etc/"),
                                  ("/system/usr/", sysRoot + "/usr/"),
                                  // そのほかの /apex・/system は端末と同じ並びのフォルダ（SYSROOT/apex・SYSROOT/system）
                                  ("/apex/", sysRoot + "/apex/"), ("/system/", sysRoot + "/system/")]
// GFXDUMP=ファイル GFXFRAMES=n: 窓に n 回出したら、それまでの描画の命令をファイルに書いて止める
struct FramesDone: Error, CustomStringConvertible { var description: String { "決めた回数を描いたので止めました" } }
if let gp = getenv("GFXDUMP").map({ String(cString: $0) }) {
    let nf = getenv("GFXFRAMES").flatMap { Int(String(cString: $0)) } ?? 1
    RealSurface.onPresent = { n in
        guard n >= nf else { return }
        if let f = fopen(gp, "wb") { fputs(GfxOut.take(), f); fclose(f) }
        // 画像の中身: ファイル名.blob.<鍵の # と / を _ に>
        for k in GfxOut.blobKeys {
            let name = gp + ".blob." + String(k.map { $0 == "/" || $0 == "#" ? "_" : $0 })
            if let f = fopen(name, "wb"), let b = GfxOut.blob(k) { _ = b.withUnsafeBufferPointer { fwrite($0.baseAddress, 1, b.count, f) }; fclose(f) }
        }
        throw FramesDone()
    }
}
VM.systemFileLoader = { path in
    guard let m = sysMap.first(where: { path.hasPrefix($0.0) }) else { return nil }
    let host = m.1 + path.dropFirst(m.0.count)
    guard let f = fopen(host, "rb") else { return nil }
    fclose(f)
    return readFile(host)
}
// 一部だけ読む（NORANGE=1 で使わない＝古いアプリと同じ、全部読む）
if getenv("NOPRIO") != nil { VM.priorityTurns = false }
if getenv("NORANGE") == nil {
    VM.systemFileRange = { path, off, len in
        guard let m = sysMap.first(where: { path.hasPrefix($0.0) }) else { return nil }
        let host = m.1 + path.dropFirst(m.0.count)
        guard off >= 0, len >= 0, let f = fopen(host, "rb") else { return nil }
        defer { fclose(f) }
        guard fseeko(f, off_t(off), SEEK_SET) == 0 else { return nil }
        var b = [UInt8](repeating: 0, count: len)
        let n = b.withUnsafeMutableBufferPointer { fread($0.baseAddress, 1, len, f) }
        return n == len ? b : nil
    }
}
VM.systemDirList = { dir in
    guard let m = sysMap.first(where: { (dir + "/").hasPrefix($0.0) }) else { return [] }
    let host = m.1 + (dir + "/").dropFirst(m.0.count)
    guard let d = opendir(host) else { return [] }
    defer { closedir(d) }
    var out: [(String, Int)] = []
    while let e = readdir(d) {
        let name = withUnsafeBytes(of: e.pointee.d_name) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
        if name.hasPrefix(".") { continue }
        var st = stat()
        if stat(host + name, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG { out.append((name, Int(st.st_size))) }
    }
    return out
}
let vm = VM()
vm.virtualTime = true   // 全部のスレッドが待っている時は時計を進める（本物モード）
// 本物モード: 動かすアプリの APK（この機械のファイル APP_FILE）を、端末の場所 APP_APK に置く
if let f = getenv("APP_FILE"), let at = VM.appInfo["apk"] { vm.vfs.mount(at, readFile(String(cString: f))) }
vm.dbgAttr = getenv("DBGA") != nil
// ネイティブ部品（.so）を読む（NATIVE=0 で読まない）
if VM.realFramework && String(cString: getenv("NATIVE") ?? strdup("1")) != "0" { vm.enableNative() }
// 試験用: kill -USR1 で、今動いているメソッドの並びを出す（止まった所を調べる）
signal(SIGUSR1) { _ in
    let f = vm.frames.suffix(40).reversed().map { "  at " + $0.fullName }.joined(separator: "\n")
    fputs("[dexrun] いまの場所:\n" + f + "\n", stderr)
}
if let ns = getenv("NETSRV") { vm.net = netServer(String(cString: ns)) } else { vm.net = posixNet }
// FSDIR: 試験用の「iPad の側」のフォルダ（app/・shared/ を作る）。NOFS=1 なら使わない（メモリだけ）
if getenv("FSDIR") != nil && getenv("NOFS") == nil {
    vm.hostCall = posixNet
    if VM.realFramework, let pkg = VM.appInfo["package"] { vm.makeAppDirs(pkg) }
}
// FAKEMEDIA=1: 試験用のにせの media.js（変換はせず、入れた分だけ「出来た」と返す。音は書いた分が すぐ鳴り終わる）
if getenv("FAKEMEDIA") != nil {
    final class FakeMedia: @unchecked Sendable {
        var next: Int32 = 1
        var outs: [Int32: [(Int32, Double)]] = [:]     // 種類・時刻
        var fmt: Set<Int32> = []
        var pos: [Int32: Int32] = [:]
        var chs: [Int32: Int32] = [:]
    }
    let fm = FakeMedia()
    vm.mediaHook = { op, id, buf, a, b in
        switch op {
        case 11: return 1
        case 1, 20: let n = fm.next; fm.next += 1; fm.outs[n] = []; if op == 20 { fm.chs[n] = b }; return n
        case 2: return 0
        case 3:
            if !fm.fmt.contains(id) { fm.fmt.insert(id); fm.outs[id, default: []].append((1, 0)) }
            if buf.count > 0 { fm.outs[id, default: []].append((0, a)) }
            if b & 4 != 0 { fm.outs[id, default: []].append((2, 0)) }
            return 0
        case 12, 13: return -1   // スレッドありの版だけの「知らせを待つ・起こす」
        case 4:
            let pend = Int32(fm.outs[id]?.count ?? 0)
            if buf.count >= 24 { withUnsafeBytes(of: pend.littleEndian) { for i in 0..<4 { buf[20 + i] = $0[i] } } }
            guard let o = fm.outs[id]?.first else { return -1 }
            let text = Array("width=320\nheight=240\nsample-rate=44100\nchannel-count=2\n".utf8)
            let size: Int32 = o.0 == 1 ? Int32(text.count) : o.0 == 0 ? 64 : 0
            withUnsafeBytes(of: o.0.littleEndian) { for i in 0..<4 { buf[i] = $0[i] } }
            withUnsafeBytes(of: size.littleEndian) { for i in 0..<4 { buf[4 + i] = $0[i] } }
            withUnsafeBytes(of: o.1.bitPattern.littleEndian) { for i in 0..<8 { buf[8 + i] = $0[i] } }
            return 0
        case 5:
            guard let o = fm.outs[id]?.first else { return -1 }
            fm.outs[id]!.removeFirst()
            if o.0 == 1 { let t = Array("width=320\nheight=240\nsample-rate=44100\nchannel-count=2\n".utf8); for i in 0..<min(t.count, buf.count) { buf[i] = t[i] }; return Int32(t.count) }
            return o.0 == 0 ? 64 : 0
        case 14:   // 4 と 5 を 1 回で
            let pend = Int32(fm.outs[id]?.count ?? 0)
            if buf.count >= 24 { withUnsafeBytes(of: pend.littleEndian) { for i in 0..<4 { buf[20 + i] = $0[i] } } }
            guard buf.count >= 24, let o = fm.outs[id]?.first else { return -1 }
            let text = Array("width=320\nheight=240\nsample-rate=44100\nchannel-count=2\n".utf8)
            let size: Int32 = o.0 == 1 ? Int32(text.count) : o.0 == 0 ? 64 : 0
            withUnsafeBytes(of: o.0.littleEndian) { for i in 0..<4 { buf[i] = $0[i] } }
            withUnsafeBytes(of: size.littleEndian) { for i in 0..<4 { buf[4 + i] = $0[i] } }
            withUnsafeBytes(of: o.1.bitPattern.littleEndian) { for i in 0..<8 { buf[8 + i] = $0[i] } }
            if 24 + Int(size) > buf.count { return 0 }
            fm.outs[id]!.removeFirst()
            if o.0 == 1 { for i in 0..<text.count { buf[24 + i] = text[i] } } else { for i in 0..<Int(size) { buf[24 + i] = 0 } }
            let p2 = Int32(fm.outs[id]?.count ?? 0)
            withUnsafeBytes(of: p2.littleEndian) { for i in 0..<4 { buf[20 + i] = $0[i] } }
            return 1
        case 9: return Int32(fm.outs[id]?.count ?? 0)
        case 21: fm.pos[id, default: 0] += Int32(buf.count) / (2 * max(1, fm.chs[id] ?? 2)); return Int32(buf.count)
        case 26: return fm.pos[id] ?? 0
        case 7: fm.outs[id] = []; fm.fmt.remove(id); return 0
        default: return 0
        }
    }
}
vm.traceWarn = getenv("TRACE") != nil
if let d = getenv("TRACED") { vm.traceDepth = Int(atoi(d)) }
if let t = getenv("TRACEM") { vm.traceCalls = String(cString: t).split(separator: ",").map(String.init) }
vm.wallMillis = { var tv = timeval(); gettimeofday(&tv, nil); return Int64(tv.tv_sec) * 1000 + Int64(tv.tv_usec) / 1000 }
vm.nanoTime = {
    var ts = timespec()
    clock_gettime(CLOCK_MONOTONIC, &ts)
    return Int64(ts.tv_sec) * 1_000_000_000 + Int64(ts.tv_nsec)
}
// 試験用: CHECKNAT=natives.txt（「クラス 名前(記述子)」の行）のうち、まだ中身の無い native を出して終わる
if let nf = getenv("CHECKNAT").map({ String(cString: $0) }) {
    let pre = getenv("CHECKPRE").map { String(cString: $0) } ?? "Landroid/graphics/"
    for line in String(decoding: readFile(nf), as: UTF8.self).split(separator: "\n") {
        let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2, parts[0].hasPrefix(pre) else { continue }
        if vm.natives[parts[0]]?[parts[1]] == nil { print(parts[0], parts[1]) }
    }
    exit(0)
}
if args.count >= 3 && args[2] == "--missing" {
    // dexrun x.apk --missing [クラス名の始まり…] … アプリが呼んでいるのに DexVM に無いメソッド（APK とライブラリを読み込んでから調べる）
    let prefixes = args.count > 3 ? Array(args[3...]) : ["Landroid/"]
    do {
        _ = try vm.loadApk(bytes)
        for l in libDex { try loadLib(vm, l) }
        var out = Set<String>()
        let apkDex = vm.dexFiles.filter { $0 !== vm.frameworkDex }
        for d in apkDex {
            for i in 0..<d.methods.count {
                let cn = d.methodClass(i)
                guard prefixes.contains(where: { cn.hasPrefix($0) }) else { continue }
                let key = d.methodName(i) + d.methodDesc(i)
                guard let c = try? vm.findClass(cn) else { out.insert("クラス無し " + cn); continue }
                if c.findMethod(key) == nil && c.findVirtual(key) == nil { out.insert(cn + "->" + key) }
            }
        }
        for l in out.sorted() { print(l) }
    } catch { print("エラー: \(error)") }
    exit(0)
}
if args[1].hasSuffix(".apk") {
    func flushUI() {
        if let env = vm.androidEnv { for l in env.ui { print("UI| " + l) }; env.ui.removeAll() }
    }
    func guarded(_ f: () throws -> Void) {
        do { try f() } catch let t as JavaThrow {
            print("[dexrun] 例外: " + ((try? vm.toJavaString(t.obj)) ?? "?"))
        } catch { print("[dexrun] エラー: \(error)") }
        flushUI()
    }
    // 保存した文字は「APK の名前.save.txt」に置く（ページと同じ書き方）
    let savePath = args[1] + ".save.txt"
    guarded {
        try vm.loadApk(bytes)
        for l in libDex { try loadLib(vm, l) }
        if let f = fopen(savePath, "rb") { fclose(f); vm.setSaved(String(decoding: readFile(savePath), as: UTF8.self)) }
        try vm.startActivity()
    }
    func writeSave() {
        guard let env = vm.androidEnv, !env.saved.isEmpty else { return }
        func esc(_ s: String) -> String {
            var o = ""
            for ch in s { switch ch { case "\\": o += "\\\\"; case "\n": o += "\\n"; case "\t": o += "\\t"; default: o.append(ch) } }
            return o
        }
        let text = env.saved.keys.sorted().map { esc($0) + "\t" + esc(env.saved[$0]!) }.joined(separator: "\n") + "\n"
        if let f = fopen(savePath, "wb") { _ = text.utf8CString.withUnsafeBufferPointer { fwrite($0.baseAddress, 1, $0.count - 1, f) }; fclose(f) }
    }
    for ev in args.dropFirst(2) {
        print("--- \(ev)")
        if ev == "back" { guarded { try vm.back() } }
        else if ev.hasPrefix("long=") { guarded { print("long:", try vm.longClick(Int(ev.dropFirst(5))!)) } }
        else if ev == "tick" { guarded { _ = try vm.tick() } }
        else if ev.hasPrefix("menu=") { guarded { try vm.menu(Int(ev.dropFirst(5))!) } }
        else if ev == "out" { guarded { try vm.dialogOutside() } }
        else if ev == "frame" { guarded { print("frame:", try vm.frame()) } }
        else if ev.hasPrefix("size=") {
            let f = ev.dropFirst(5).split(separator: ",").map { Int($0)! }
            guarded { try vm.viewSized(f[0], Int32(f[1]), Int32(f[2])) }
        }
        else if ev.hasPrefix("touch=") {
            let f = ev.dropFirst(6).split(separator: ",").map { Float($0)! }
            guarded { print("touch:", try vm.touch(Int(f[0]), Int32(f[1]), f[2], f[3])) }
        }
        else if ev.hasPrefix("inflate=") {
            // inflate=レイアウト番号(16進),幅px[,ID:文字…] … 部品だけ作って測り、木を出す（行の大きさを調べる用）
            let f = ev.dropFirst(8).split(separator: ",")
            guarded {
                guard let act = vm.android.activity else { print("Activity がありません"); return }
                let li = try vm.findClass("Landroid/view/LayoutInflater;"); try vm.ensureInit(li)
                try vm.invoke(li.findMethod("from(Landroid/content/Context;)Landroid/view/LayoutInflater;")!, args: [.ref(act)])
                guard let inf = vm.retR else { return }
                try vm.invokeVirtual(inf, "inflate(ILandroid/view/ViewGroup;Z)Landroid/view/View;", args: [.int(Int64(UInt32(f[0].dropFirst(2), radix: 16)!)), .ref(nil), .int(0)])
                guard let root = vm.retR as? VMView else { print("inflate 失敗"); return }
                for t in f.dropFirst(2) {
                    let kv = t.split(separator: ":", maxSplits: 1)
                    try vm.invokeVirtual(root, "findViewById(I)Landroid/view/View;", args: [.int(Int64(UInt32(kv[0].dropFirst(2), radix: 16)!))])
                    if let tv = vm.retR { try vm.invokeVirtual(tv, "setText(Ljava/lang/CharSequence;)V", args: [.ref(vm.str(String(kv[1])))]) }
                }
                let w = Int64(f[1])!
                try vm.invokeVirtual(root, "measure(II)V", args: [.int(0x40000000 | w), .int(0)])
                try vm.invokeVirtual(root, "layout(IIII)V", args: [.int(0), .int(0), .int(Int64(root.mw & 0xffffff)), .int(Int64(root.mh & 0xffffff))])
                func dump(_ v: VMView, _ d: Int) {
                    print(String(repeating: "  ", count: d) + "\(v.cls.name) id=\(String(UInt32(bitPattern: v.androidId), radix: 16)) m=\(v.mw & 0xffffff)x\(v.mh & 0xffffff) f=\(v.left),\(v.top),\(v.right),\(v.bottom) text=\(String(decoding: v.text.prefix(12), as: UTF16.self)) vis=\(v.visibility)")
                    for c in v.children { dump(c, d + 1) }
                }
                dump(root, 0)
            }
        }
        else if ev.hasPrefix("click=") { guarded { try vm.click(Int(ev.dropFirst(6))!) } }
        else if ev.hasPrefix("text=") {
            let body = ev.dropFirst(5); let parts = body.split(separator: ":", maxSplits: 1)
            vm.setTextFromUser(Int(parts[0])!, String(parts[1]))
        }
    }
    writeSave()
    if getenv("DUMPV") != nil, let env = vm.androidEnv {
        for k in env.views.keys.sorted() { let v = env.views[k]!
            print("V#\(k) \(v.cls.name) p=\(v.parent?.domId ?? -1) m=\(v.mw & 0xffffff)x\(v.mh & 0xffffff) f=\(v.left),\(v.top),\(v.right),\(v.bottom) min=\(v.minW),\(v.minH) jl=\(v.jl) jm=\(v.jm) lp=\(v.xmlLp ?? [])") }
    }
    print("[dexrun] \(vm.executed) 命令")
    exit(0)
}
do {
    let dex = try DexFile(bytes)
    vm.addDex(dex)
    for l in libDex { try loadLib(vm, l) }
    // 試験用: NATCENSUS=1 … 読み込んだ dex の native メソッドを「swift / fwd / zero / none」に分けて出して終わる
    if getenv("NATCENSUS") != nil {
        var seen = Set<String>()
        for d in vm.dexFiles {
            for cd in d.classDefs {
                let cn = d.types[cd.classIdx]
                if cn.hasPrefix("Ldexvm/") { continue }
                for m in cd.directMethods + cd.virtualMethods where m.access & 0x0100 != 0 {
                    let key = d.methodName(m.methodIdx) + d.methodDesc(m.methodIdx)
                    guard seen.insert(cn + key).inserted else { continue }
                    var kind = "none"
                    if vm.natives[cn]?[key] != nil { kind = "swift" }
                    else {
                        let isStatic = m.access & 8 != 0, desc = d.methodDesc(m.methodIdx), name = d.methodName(m.methodIdx)
                        let inner = cn.dropFirst().dropLast().map { $0 == "/" || $0 == "$" ? "_" : $0 }
                        let fname = "Ldexvm/sys/jni/" + String(inner) + ";"
                        if let fc = try? vm.findClass(fname) {
                            kind = "zero"
                            let fdesc = isStatic ? desc : "(" + cn + desc.dropFirst()
                            let odesc = isStatic ? desc : "(Ljava/lang/Object;" + desc.dropFirst()
                            if let mm = fc.methods[name + fdesc] ?? fc.methods[name + odesc], mm.isStatic { kind = "fwd" }
                        }
                    }
                    print(kind, cn, key)
                }
            }
        }
        exit(0)
    }
    let t0 = vm.nanoTime()
    // 本物モード: RTOUCH="x,y;x,y" … 起動して 2 秒から、窓の px の所を順に押して離す（0.3 秒ずつ）。終わったら GFXLAST に絵の命令を書いて止める
    struct TouchesDone: Error, CustomStringConvertible { var description: String { "タッチを全部送りました" } }
    // RTOUCH が無くても GFXLAST があれば、初めて描いてから RWAIT 秒（既定 1）たったら絵を書いて止める
    if let rt = getenv("RTOUCH").map({ String(cString: $0) }) ?? (getenv("GFXLAST") != nil ? "" : nil) {
        var evs: [(Int32, Float, Float)] = []
        var imeTexts: [Int: (Int32, String)] = [:]
        for t in rt.split(separator: ";") {
            // キーボード: 「t:文字」確定・「c:文字」変換中・「f」変換を終える・「d」1 字消す・「e」決定
            // 「k:高さ」キーボードが画面の下をふさぐ高さ（px）
            if t.hasPrefix("t:") || t.hasPrefix("c:") || t.hasPrefix("k:") || t == "f" || t == "d" || t == "e" {
                let op: Int32 = t.hasPrefix("t:") ? 0 : t.hasPrefix("c:") ? 1 : t.hasPrefix("k:") ? 6 : t == "f" ? 2 : t == "d" ? 3 : 4
                imeTexts[evs.count] = (op, t.count > 2 ? String(t.dropFirst(2)) : "")
                evs += [(-2, 0, 0)]; continue
            }
            let f = t.split(separator: ",").compactMap { Float(String($0)) }
            if f.count == 2 { evs += [(0, f[0], f[1]), (1, f[0], f[1])] }
            else if t == "-" { evs += [(-1, 0, 0)] }      // 「-」は 0.3 秒待つ
        }
        // 初めて窓を描いてから 1 秒後に始める
        nonisolated(unsafe) var presented = false
        if RealSurface.onPresent == nil { RealSurface.onPresent = { _ in presented = true } }
        var start: Int64 = 0
        var i = 0
        vm.inputPollHook = {
            if !presented { return nil }
            if start == 0 { start = vm.javaNanos() + Int64((Double(getenv("RWAIT").map { String(cString: $0) } ?? "1") ?? 1) * 1e9) }
            // 最後のタッチの後は RTAIL 秒（既定 1.5）待ってから絵を書く
            let tail = Int64((Double(getenv("RTAIL").map { String(cString: $0) } ?? "1.5") ?? 1.5) * 1e9)
            let due = start + Int64(i) * 300_000_000 + (i > evs.count && !evs.isEmpty ? tail : 0)
            if i > evs.count && vm.javaNanos() >= due { 
                if let gp = getenv("GFXLAST").map({ String(cString: $0) }) {
                    if let f = fopen(gp, "wb") { fputs(GfxOut.take(), f); fclose(f) }
                    for k in GfxOut.blobKeys {
                        let name = gp + ".blob." + String(k.map { $0 == "/" || $0 == "#" ? "_" : $0 })
                        if let f = fopen(name, "wb"), let b = GfxOut.blob(k) { _ = b.withUnsafeBufferPointer { fwrite($0.baseAddress, 1, b.count, f) }; fclose(f) }
                    }
                }
                throw TouchesDone()
            }
            if vm.javaNanos() < due { return due }
            if i < evs.count {
                let e = evs[i]
                if e.0 == 0 { print("[dexrun] タッチ \(e.1),\(e.2)") }
                if e.0 >= 0 { _ = try vm.injectTouch(e.0, id: 0, x: e.1, y: e.2) }
                if e.0 == -2, let (op, tx) = imeTexts[i] {
                    print("[dexrun] キーボード \(op) \(tx)")
                    try vm.imeOp(op, text: op == 6 ? "" : tx, a: op == 3 ? 1 : op == 6 ? (Int32(tx) ?? 0) : 0, b: 0)
                }
            }
            i += 1
            return start + Int64(i) * 300_000_000
        }
    }
    try vm.runMain(args.count > 2 ? args[2] : "")
    let ms = Double(vm.nanoTime() - t0) / 1e6
    let mips = Double(vm.executed) / ms / 1000
    print("\n[dexrun] \(vm.executed) 命令, \(Int(ms)) ms, \(Int(mips)) M命令/秒")
} catch let t as JavaThrow {
    print("\n[dexrun] 受け止められなかった例外: " + vm.throwableText(t.obj))
} catch {
    print("\n[dexrun] エラー: \(error)")
}
if VMProf.on { for l in VMProf.report(60) { print(l) } }
