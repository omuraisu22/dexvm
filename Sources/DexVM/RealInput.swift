// RealInput.swift — InputChannel・InputEventReceiver・InputEventSender・InputQueue の native（本物では libinput の InputTransport）
// DexVM では InputDispatcher は無く、ページのタッチ・キーを Swift が受けて、窓の受け手（WindowInputEventReceiver）に直接渡す。

final class SInputChannel {
    let name: String
    var peer: SInputChannel?
    /// 両端で同じ IBinder（本物の InputChannel の token。InputWindowHandle.token と同じ物）
    var token: VMObject?
    init(_ n: String) { name = n }
}
final class SInputReceiver {
    let receiver: VMObject     // WeakReference<InputEventReceiver>
    let channel: SInputChannel?
    var seq: Int32 = 0
    var disposed = false
    init(_ r: VMObject, _ c: SInputChannel?) { receiver = r; channel = c }
}

enum RealInput {
    nonisolated(unsafe) static var receivers: [SInputReceiver] = []
    /// 入力の的の窓（キーはここへ）
    nonisolated(unsafe) static var focused: SInputReceiver?
}

extension VM {
    /// 入力の出来事（MotionEvent・KeyEvent の Java の物）を一番新しい窓の受け手に渡す
    func deliverInputEvent(_ ev: VMObject) throws -> Bool {
        guard let r = RealInput.receivers.last(where: { !$0.disposed }) else { return false }
        return try deliverInputEvent(ev, to: r)
    }
    func deliverInputEvent(_ ev: VMObject, to r: SInputReceiver) throws -> Bool {
        guard let recv = fieldR(r.receiver, "referent") else { return false }
        r.seq &+= 1
        try invokeVirtual(recv, "dispatchInputEvent(ILandroid/view/InputEvent;)V", args: [.int(Int64(r.seq)), .ref(ev)])
        return true
    }

    func installRealInput() {
        let IC = "Landroid/view/InputChannel;", IR = "Landroid/view/InputEventReceiver;", IS = "Landroid/view/InputEventSender;", IQ = "Landroid/view/InputQueue;"
        func n(_ c: String, _ sig: String, _ f: @escaping NativeFn) { natives[c, default: [:]][sig] = f }
        // キーボード（dexvm.sys.Ime）: ページに「出す・しまう」を知らせる（K 出す 入力の種類 imeOptions）
        n("Ldexvm/sys/Ime;", "nativeShow(ZII)V") { vm, a in
            GfxOut.emit(["K", vm.aI(a, 0) != 0 ? "1" : "0", String(vm.aI(a, 1)), String(vm.aI(a, 2))])
        }
        func ch(_ vm: VM, _ a: Int, _ i: Int = 0) -> SInputChannel? { RealGfx.handles[vm.aJ(a, i)] as? SInputChannel }

        // InputChannel（nativeOpenInputChannelPair・nativeGetFinalizer の他は、インスタンスのメソッド: 引数は 1 つずれる）
        n(IC, "nativeOpenInputChannelPair(Ljava/lang/String;)[J") { vm, a in
            let name = (vm.aR(a, 0) as? VMString)?.string ?? ""
            let s = SInputChannel(name + " (server)"), c = SInputChannel(name + " (client)")
            s.peer = c; c.peer = s
            let arr = try vm.newArray("[J", 2)
            arr.p[0] = RealGfx.newHandle(s); arr.p[1] = RealGfx.newHandle(c)
            vm.ret(arr)
        }
        n(IC, "nativeGetFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n(IC, "nativeDispose(J)V") { _, _ in }
        n(IC, "nativeDup(J)J") { vm, a in vm.ret(ch(vm, a, 1).map { RealGfx.newHandle($0) } ?? 0) }
        n(IC, "nativeGetName(J)Ljava/lang/String;") { vm, a in vm.ret(ch(vm, a, 1)?.name ?? "uninitialized") }
        n(IC, "nativeGetToken(J)Landroid/os/IBinder;") { vm, a in
            guard let c = ch(vm, a, 1) else { vm.ret(nil as VMObject?); return }
            if c.token == nil {
                let b = try vm.findClass("Landroid/os/Binder;"); try vm.ensureInit(b)
                let o = vm.newObject(b)
                _ = try vm.invoke(b.findMethod("<init>()V")!, args: [.ref(o)])
                c.token = o; c.peer?.token = o
            }
            vm.ret(c.token)
        }
        n(IC, "nativeIsValid(J)Z") { vm, a in vm.ret(ch(vm, a, 1) != nil) }
        n(IC, "nativeWriteToParcel(Landroid/os/Parcel;J)V") { vm, a in
            guard let p = vm.aR(a, 1) else { return }
            try vm.invokeVirtual(p, "writeLong(J)V", args: [.int(vm.aJ(a, 2)), .int(0)])
        }
        n(IC, "nativeReadFromParcel(Landroid/os/Parcel;)J") { vm, a in
            guard let p = vm.aR(a, 1) else { vm.ret(Int64(0)); return }
            try vm.invokeVirtual(p, "readLong()J")
            vm.ret(vm.retP)
        }

        // InputEventReceiver
        n(IR, "nativeInit(Ljava/lang/ref/WeakReference;Landroid/view/InputChannel;Landroid/os/MessageQueue;)J") { vm, a in
            var c: SInputChannel? = nil
            if let co = vm.aR(a, 1), let f = co.cls.findField("mPtr") { c = RealGfx.handles[co.fp[f.slot]] as? SInputChannel }
            let r = SInputReceiver(try vm.nn(vm.aR(a, 0)), c)
            RealInput.receivers.append(r)
            vm.ret(RealGfx.newHandle(r))
        }
        n(IR, "nativeDispose(J)V") { vm, a in
            if let r = RealGfx.handles[vm.aJ(a, 0)] as? SInputReceiver { r.disposed = true; RealInput.receivers.removeAll { $0 === r } }
        }
        n(IR, "nativeFinishInputEvent(JIZ)V") { _, _ in }
        n(IR, "nativeConsumeBatchedInputEvents(JJ)Z") { vm, _ in vm.ret(false) }
        n(IR, "nativeProbablyHasInput(J)Z") { vm, _ in vm.ret(false) }
        n(IR, "nativeGetToken(J)Landroid/os/IBinder;") { vm, _ in vm.ret(nil as VMObject?) }
        n(IR, "nativeGetFrameMetricsObserver(J)J") { vm, _ in vm.ret(Int64(0)) }
        n(IR, "nativeDump(JLjava/lang/String;)Ljava/lang/String;") { vm, _ in vm.ret("") }

        // InputEventSender（ほかのプロセスへ送る係。窓は 1 つのプロセスなので、受け手に直接）
        n(IS, "nativeInit(Ljava/lang/ref/WeakReference;Landroid/view/InputChannel;Landroid/os/MessageQueue;)J") { vm, _ in vm.ret(RealGfx.newHandle(0)) }
        n(IS, "nativeDispose(J)V") { _, _ in }
        n(IS, "nativeGetToken(J)Landroid/os/IBinder;") { vm, _ in vm.ret(nil as VMObject?) }
        n(IS, "nativeSendKeyEvent(JILandroid/view/KeyEvent;)Z") { vm, a in vm.ret(try vm.deliverInputEvent(try vm.nn(vm.aR(a, 3)))) }
        n(IS, "nativeSendMotionEvent(JILandroid/view/MotionEvent;)Z") { vm, a in vm.ret(try vm.deliverInputEvent(try vm.nn(vm.aR(a, 3)))) }
        // InputQueue（NativeActivity 用。使わない）
        n(IQ, "nativeInit(Ljava/lang/ref/WeakReference;Landroid/os/MessageQueue;)J") { vm, _ in vm.ret(RealGfx.newHandle(0)) }
        n(IQ, "nativeDispose(J)V") { _, _ in }
        n(IQ, "nativeSendKeyEvent(JLandroid/view/KeyEvent;Z)J") { vm, _ in vm.ret(Int64(0)) }
        n(IQ, "nativeSendMotionEvent(JLandroid/view/MotionEvent;)J") { vm, _ in vm.ret(Int64(0)) }
    }
}

// MARK: - ページのタッチ → 本物の MotionEvent（本物の InputDispatcher が窓に送るのと同じ形: タッチ画面・指）

extension RealInput {
    /// いま触っている指（番号 → 窓の中の px）。並びは触った順
    nonisolated(unsafe) static var fingers: [(id: Int32, x: Float, y: Float)] = []
    nonisolated(unsafe) static var downTime: Int64 = 0
    /// 押してから離すまで送る窓（層と受け手）
    nonisolated(unsafe) static var touchTarget: (SLayer, SInputReceiver)? = nil
}

extension VM {
    /// (x, y) を受ける窓（本物の InputDispatcher の findTouchedWindowAt）
    func touchedWindow(_ x: Float, _ y: Float) -> (SLayer, SInputReceiver)? {
        let ls = SLayer.inputLayers.filter { $0.shown && $0.inputToken != nil }.sorted { $0.z > $1.z }
        for l in ls {
            let f = l.inputFrame, flags = l.inputFlags
            if flags & 0x10 != 0 { continue }                 // FLAG_NOT_TOUCHABLE
            let inside = x >= Float(f.0) && x < Float(f.2) && y >= Float(f.1) && y < Float(f.3)
            let modal = flags & 0x20 == 0                      // FLAG_NOT_TOUCH_MODAL が無い
            if !inside && !modal { continue }
            guard let r = RealInput.receivers.last(where: { !$0.disposed && $0.channel?.token === l.inputToken }) else { continue }
            return (l, r)
        }
        return nil
    }
}

extension VM {
    /// 指 1 本の動き（0 押した・1 離した・2 動いた・3 取り消し）。座標は窓の px。窓の受け手がいれば true
    public func injectTouch(_ kind: Int32, id: Int32, x: Float, y: Float) throws -> Bool {
        let now = javaNanos() / 1_000_000
        var action: Int32
        switch kind {
        case 0:
            RealInput.fingers.removeAll { $0.id == id }
            RealInput.fingers.append((id, x, y))
            if RealInput.fingers.count == 1 { RealInput.downTime = now; action = 0 }
            else { action = 5 | Int32((RealInput.fingers.count - 1) << 8) }
        case 1:
            guard let i = RealInput.fingers.firstIndex(where: { $0.id == id }) else { return false }
            RealInput.fingers[i].x = x; RealInput.fingers[i].y = y
            action = RealInput.fingers.count == 1 ? 1 : 6 | Int32(i << 8)
        case 2:
            guard let i = RealInput.fingers.firstIndex(where: { $0.id == id }) else { return false }
            RealInput.fingers[i].x = x; RealInput.fingers[i].y = y
            action = 2
        default:
            guard !RealInput.fingers.isEmpty else { return false }
            action = 3
        }
        let list = RealInput.fingers
        let PP = try findClass("Landroid/view/MotionEvent$PointerProperties;"), PC = try findClass("Landroid/view/MotionEvent$PointerCoords;")
        let props = try newArray("[Landroid/view/MotionEvent$PointerProperties;", list.count)
        let coords = try newArray("[Landroid/view/MotionEvent$PointerCoords;", list.count)
        for (i, f) in list.enumerated() {
            let p = newObject(PP); try invoke(PP.findMethod("<init>()V")!, args: [.ref(p)])
            setFieldI(p, "id", f.id); setFieldI(p, "toolType", 1)   // TOOL_TYPE_FINGER
            let c = newObject(PC); try invoke(PC.findMethod("<init>()V")!, args: [.ref(c)])
            setFieldF(c, "x", f.x); setFieldF(c, "y", f.y); setFieldF(c, "pressure", 1); setFieldF(c, "size", 0.1)
            setFieldF(c, "touchMajor", 40); setFieldF(c, "touchMinor", 40)
            props.r[i] = p; coords.r[i] = c
        }
        // obtain(downTime, eventTime, action, pointerCount, props, coords, metaState, buttonState, xPrecision, yPrecision, deviceId, edgeFlags, source, flags)
        let ME = try findClass("Landroid/view/MotionEvent;")
        try ensureInit(ME)
        guard let ob = ME.findMethod("obtain(JJII[Landroid/view/MotionEvent$PointerProperties;[Landroid/view/MotionEvent$PointerCoords;IIFFIIII)Landroid/view/MotionEvent;") else { return false }
        try invoke(ob, args: [.int(RealInput.downTime), .int(0), .int(now), .int(0), .int(Int64(action)), .int(Int64(list.count)), .ref(props), .ref(coords),
                              .int(0), .int(0), .int(Int64(Float(1).bitPattern)), .int(Int64(Float(1).bitPattern)), .int(1), .int(0), .int(0x1002), .int(0)])
        guard let ev = retR else { return false }
        if kind == 1 { RealInput.fingers.removeAll { $0.id == id } }
        if kind == 3 { RealInput.fingers.removeAll() }
        // 本物の InputDispatcher: 押した時に、その所の一番上の窓を選ぶ（窓の外でもモーダルの窓なら受ける）。座標は窓の中に直す
        if action == 0 { RealInput.touchTarget = touchedWindow(x, y) }
        defer { if RealInput.fingers.isEmpty { RealInput.touchTarget = nil } }
        if let (l, r) = RealInput.touchTarget {
            if l.inputFrame.0 != 0 || l.inputFrame.1 != 0 {
                try invokeVirtual(ev, "offsetLocation(FF)V", args: [.int(Int64(Float(-l.inputFrame.0).bitPattern)), .int(Int64(Float(-l.inputFrame.1).bitPattern))])
            }
            return try deliverInputEvent(ev, to: r)
        }
        return try deliverInputEvent(ev)
    }
}

extension VM {
    /// キー（0 押した・1 離した）。本物のナビゲーションバーの「戻る」と同じ形（仮想キーボード・システムから）
    public func injectKey(_ action: Int32, code: Int32, meta: Int32 = 0) throws -> Bool {
        let now = javaNanos() / 1_000_000
        if action == 0 { RealInput.keyDown = now }
        let KE = try findClass("Landroid/view/KeyEvent;")
        try ensureInit(KE)
        let ev = newObject(KE)
        guard let ctor = KE.findMethod("<init>(JJIIIIIIII)V") else { return false }
        // (downTime, eventTime, action, code, repeat, metaState, deviceId, scancode, flags, source)
        try invoke(ctor, args: [.ref(ev), .int(RealInput.keyDown), .int(0), .int(now), .int(0), .int(Int64(action)), .int(Int64(code)), .int(0), .int(Int64(meta)),
                                .int(-1), .int(0), .int(Int64(0x48)), .int(0x101)])
        if let f = RealInput.focused, !f.disposed { return try deliverInputEvent(ev, to: f) }
        return try deliverInputEvent(ev)
    }
}
extension RealInput {
    nonisolated(unsafe) static var keyDown: Int64 = 0
    nonisolated(unsafe) static var toldNoKey = false
}

extension VM {
    /// ページのキーボードから（dexvm.sys.Ime.op: 0 確定・1 変換中・2 変換を終える・3 消す・4 決定・5 キー）
    public func imeOp(_ op: Int32, text: String, a: Int32, b: Int32) throws {
        let c = try findClass("Ldexvm/sys/Ime;"); try ensureInit(c)
        guard let m = c.findMethod("op(ILjava/lang/String;II)V") else { return }
        // 文字の欄が無い時（アプリがキーボードを頼んでいない時に ⌨ で出した時など）は、打った字をキーとして窓に送る
        if op != 6, let h = c.findMethod("hasConnection()Z"), try invoke(h, args: []) == 0 {
            try imeAsKeys(op, text: text, a: a, b: b)
            return
        }
        _ = try invoke(m, args: [.int(Int64(op)), .ref(str(text)), .int(Int64(a)), .int(Int64(b))])
    }

    /// 字 → Android のキーの番号（と Shift）。キーの無い字は nil
    static func keyFor(_ ch: Unicode.Scalar) -> (Int32, Bool)? {
        let v = ch.value
        switch v {
        case 0x61...0x7a: return (Int32(v - 0x61 + 29), false)          // a〜z
        case 0x41...0x5a: return (Int32(v - 0x41 + 29), true)           // A〜Z
        case 0x30...0x39: return (Int32(v - 0x30 + 7), false)           // 0〜9
        default: break
        }
        let t: [Character: (Int32, Bool)] = [
            " ": (62, false), "\n": (66, false), "\t": (61, false), ".": (56, false), ",": (55, false), "-": (69, false), "=": (70, false),
            "[": (71, false), "]": (72, false), "\\": (73, false), ";": (74, false), "'": (75, false), "/": (76, false), "@": (77, false),
            "`": (68, false), "+": (81, false), "*": (17, false), "#": (18, false),
            "!": (8, true), "$": (11, true), "%": (12, true), "^": (13, true), "&": (14, true), "(": (16, true), ")": (7, true),
            "_": (69, true), "{": (71, true), "}": (72, true), "|": (73, true), ":": (74, true), "\"": (75, true), "?": (76, true),
            "<": (55, true), ">": (56, true), "~": (68, true)]
        return t[Character(ch)]
    }

    func imeAsKeys(_ op: Int32, text: String, a: Int32, b: Int32) throws {
        func press(_ code: Int32, _ shift: Bool = false) throws {
            let meta: Int32 = shift ? 0x41 : 0
            _ = try injectKey(0, code: code, meta: meta)
            _ = try injectKey(1, code: code, meta: meta)
        }
        switch op {
        case 0:
            for ch in text.unicodeScalars {
                if let (k, sh) = VM.keyFor(ch) { try press(k, sh) }
                else if !RealInput.toldNoKey { RealInput.toldNoKey = true; log("文字の欄が無いので「\(ch)」はキーにできず送れませんでした（英数字と記号だけキーとして送ります）") }
            }
        case 3:
            for _ in 0..<max(0, Int(a)) { try press(67) }      // DEL
            for _ in 0..<max(0, Int(b)) { try press(112) }     // FORWARD_DEL
        case 4: try press(66)                                   // ENTER
        case 5: try press(a)
        default: break                                          // 変換中の字は欄が無いと送れない
        }
    }
}
