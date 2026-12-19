// RealSurface.swift — SurfaceControl・Surface・BLASTBufferQueue・DisplayEventReceiver の native
// （本物では libgui と SurfaceFlinger。DexVM では窓は 1 つずつページの canvas。描き終わり＝ unlockCanvasAndPost でページに「P 窓」を送る）
// vsync（画面の更新の合図）は Looper の待ち（MessageQueue.nativePollOnce）で配る（本物も Looper の fd の知らせで受ける）。

/// 窓の層（本物の SurfaceControl）
final class SLayer {
    let name: String
    var w: Int32, h: Int32
    let layerId: Int32
    var win: SBitmap? = nil
    // SurfaceFlinger の合成の設定（Transaction で変わる）
    var x: Float = 0, y: Float = 0, z: Int32 = 0, alpha: Float = 1
    var shown = true
    var color: [Float]? = nil          // 色の層（setColorLayer）の色
    let isColor: Bool
    /// 親の層（本物の SurfaceFlinger の木。場所と重なりは親から見たもの。SurfaceView の層は窓の子で z が負＝窓の後ろ）
    var parent: SLayer? = nil { didSet { oldValue?.children.removeAll { $0 === self }; parent?.children.append(self) } }
    var children: [SLayer] = []
    /// setRelativeLayer の相手（その層の上・下に重ねる）
    var relativeTo: SLayer? = nil
    var scaleX: Float = 1, scaleY: Float = 1
    /// setDestinationFrame の大きさ（0 なら絵の大きさ × scale）
    var destW: Int32 = 0, destH: Int32 = 0
    /// 入力の範囲（本物の InputWindowHandle。InputDispatcher が使う）
    var inputToken: VMObject? = nil
    var inputFrame: (Int32, Int32, Int32, Int32) = (0, 0, 0, 0)
    var inputFlags: Int32 = 0
    nonisolated(unsafe) static var nextLayer: Int32 = 1
    /// この層を指す Java の SurfaceControl の数（作る・写す・Parcel から読むで増え、release で減る）。0 になったら層を消す
    var handles = 0
    var removed = false
    nonisolated(unsafe) static var removedCount = 0
    /// 本物の SurfaceFlinger と同じく、誰も持たなくなった層は画面から消す（ページの canvas も捨てる）。
    /// 子の層は残るが、親が消えたので見えなくなる
    func remove(_ vm: VM) {
        guard !removed else { return }
        removed = true; shown = false
        SLayer.removedCount += 1
        if let p = parent { p.children.removeAll { $0 === self } }
        SLayer.inputLayers.removeAll { $0 === self }
        for ch in children { ch.emitPlace() }
        win = nil
        GfxOut.emit(["WX", String(layerId)])
        if SLayer.removedCount <= 3 || SLayer.removedCount % 50 == 0 {
            vm.log("[sys] 使われなくなった層を消した: \(name)（\(layerId)、これまでに \(SLayer.removedCount) 個）")
        }
    }
    /// 入力の範囲を持つ層（触った所の窓を探す）
    nonisolated(unsafe) static var inputLayers: [SLayer] = []
    init(_ name: String, _ w: Int32, _ h: Int32, flags: Int32 = 0) {
        self.name = name; self.w = w; self.h = h
        isColor = flags & 0x20000 != 0          // FX_SURFACE_EFFECT
        layerId = SLayer.nextLayer; SLayer.nextLayer += 1
    }
    /// ページに層の場所・重なりを知らせる（W 窓 x y 重なり α 見える 色）
    func emitPlace() {
        if removed { return }   // 消した層はページに知らせない（もう canvas が無い）
        var c = ""
        if isColor, let k = color, k.count >= 3 {
            let b = { (v: Float) -> Int in max(0, min(255, Int((v * 255).rounded()))) }
            c = String((b(alpha) << 24) | (b(k[0]) << 16) | (b(k[1]) << 8) | b(k[2]), radix: 16)
        }
        // ページは平らな並びなので、木をたどって画面の上の場所・重なりの順番・見えるかを出す
        let (ax, ay) = absPos(), az = absZ(), vis = absShown()
        GfxOut.emit(["W", String(layerId), String(Int(ax)), String(Int(ay)), String(az), String(isColor ? 1 : alpha), vis ? "1" : "0", c,
                     String(w), String(h), String(destW > 0 ? Int(destW) : Int((Float(w) * scaleX).rounded())), String(destH > 0 ? Int(destH) : Int((Float(h) * scaleY).rounded()))])
        for ch in children { ch.emitPlace() }
    }
    func absPos() -> (Float, Float) {
        guard let p = parent else { return (x, y) }
        let (px, py) = p.absPos(); return (px + x, py + y)
    }
    /// 重なりの順番: いちばん上の層は z × 1000、子は親（か relativeTo）の値 + z
    func absZ(_ depth: Int = 0) -> Int32 {
        if depth > 16 { return z }
        if let r = relativeTo { return r.absZ(depth + 1) + z }
        guard let p = parent else { return z &* 1000 }
        return p.absZ(depth + 1) + z
    }
    func absShown() -> Bool { !removed && shown && (parent?.absShown() ?? true) }
    /// 描き先（窓の番号 = 層の番号）
    func target() -> SBitmap {
        if let b = win, b.width == w, b.height == h { return b }
        let b = SBitmap(window: Int64(layerId), width: w, height: h); win = b; return b
    }
}
/// 本物の Surface（描く口）
final class SSurface {
    var layer: SLayer?
    var frame: Int64 = 1
    init(_ l: SLayer?) { layer = l }
}
/// SurfaceControl.Transaction（中身の設定は覚えない。知らせの係だけ）
final class STransaction {
    var changes: [(SLayer, (SLayer) -> Void)] = []
    var committed: [VMObject] = []
    var completed: [VMObject] = []
    let id: Int64
    nonisolated(unsafe) static var nextId: Int64 = 1
    init() { id = STransaction.nextId; STransaction.nextId += 1 }
}
final class SBlast {
    var layer: SLayer?
    var surface: SSurface?
}
/// vsync を待っている受け手
final class SVsync {
    let receiver: VMObject      // WeakReference<DisplayEventReceiver>
    let data: VMObject?         // WeakReference<VsyncEventData>
    var queue: Int64 = 0        // 受け取る MessageQueue（mPtr）
    var pending = false
    var dueAt: Int64 = 0        // 次の合図の時刻（Java の時計。60Hz の区切り）
    init(_ r: VMObject, _ d: VMObject?) { receiver = r; data = d }
}

public enum RealSurface {
    nonisolated(unsafe) static var vsyncs: [SVsync] = []
    nonisolated(unsafe) static var frame: Int32 = 0
    nonisolated(unsafe) static var vsyncId: Int64 = 1
    /// 窓に出した回数（試験用）
    nonisolated(unsafe) static var posted = 0
    nonisolated(unsafe) static var drewRemoved = false
    static let frameNanos: Int64 = 16_666_667
    /// この MessageQueue に来る次の画面の合図の時刻
    static func nextVsync(queue: Int64) -> Int64? {
        vsyncs.filter { $0.pending && $0.queue == queue }.map { $0.dueAt }.min()
    }
    /// 窓に出したたびに呼ぶ（dexrun の試験用。投げると止まる）
    nonisolated(unsafe) public static var onPresent: ((Int) throws -> Void)? = nil
}

extension VM {
    func setFieldJ(_ o: VMObject, _ name: String, _ v: Int64) { if let f = o.cls.findField(name) { o.fp[f.slot] = v } }

    /// 待っている vsync を配る（あれば true）。本物の DisplayEventDispatcher::handleEvent → dispatchVsync
    func dispatchPendingVsync(queue: Int64? = nil) throws -> Bool {
        let now = javaNanos()
        // OS のスレッドがある時は、時刻（60Hz の区切り）が来たものだけ、その MessageQueue のスレッドで配る
        let list = RealSurface.vsyncs.filter { $0.pending && (queue == nil || ($0.queue == queue && $0.dueAt <= now)) }
        guard !list.isEmpty else { return false }
        RealSurface.frame &+= 1
        for v in list {
            v.pending = false
            guard let recv = fieldR(v.receiver, "referent") else { continue }
            if let dw = v.data, let d = fieldR(dw, "referent") {
                // VsyncEventData を埋める（frameTimelines は 1 つ目だけ使う）
                setFieldJ(d, "frameInterval", RealSurface.frameNanos)
                setFieldI(d, "preferredFrameTimelineIndex", 0)
                setFieldI(d, "frameTimelinesLength", 1)
                setFieldI(d, "numberQueuedBuffers", 0)
                if let tl = fieldR(d, "frameTimelines") as? VMArray {
                    for i in 0..<tl.count {
                        guard let t = tl.r[i] else { continue }
                        RealSurface.vsyncId += 1
                        setFieldJ(t, "vsyncId", RealSurface.vsyncId)
                        setFieldJ(t, "expectedPresentationTime", now + RealSurface.frameNanos * Int64(i + 1))
                        setFieldJ(t, "deadline", now + RealSurface.frameNanos * Int64(i) + RealSurface.frameNanos / 2)
                    }
                }
            }
            try invokeVirtual(recv, "dispatchVsync(JJI)V", args: [.int(now), .int(0), .int(0), .int(0), .int(Int64(RealSurface.frame))])
        }
        return true
    }

    func installRealSurface() {
        for (c, sigs) in VM.quietSurfaceNatives { for s in sigs { natives[c, default: [:]][s] = VM.quietNative(s) } }
        let SC = "Landroid/view/SurfaceControl;", SF = "Landroid/view/Surface;", BB = "Landroid/graphics/BLASTBufferQueue;", DE = "Landroid/view/DisplayEventReceiver;"
        func n(_ c: String, _ sig: String, _ f: @escaping NativeFn) { natives[c, default: [:]][sig] = f }
        func layer(_ vm: VM, _ a: Int, _ i: Int = 0) -> SLayer? { RealGfx.handles[vm.aJ(a, i)] as? SLayer }
        func surf(_ vm: VM, _ a: Int, _ i: Int = 0) -> SSurface? { RealGfx.handles[vm.aJ(a, i)] as? SSurface }

        // MARK: SurfaceControl
        // nativeCreate(session, name, w, h, format, flags, parent, metadata)
        n(SC, "nativeCreate(Landroid/view/SurfaceSession;Ljava/lang/String;IIIIJLandroid/os/Parcel;)J") { vm, a in
            let name = (vm.aR(a, 1) as? VMString)?.string ?? ""
            let l = SLayer(name, vm.aI(a, 2), vm.aI(a, 3), flags: vm.aI(a, 5))
            if vm.aI(a, 5) & 0x4 != 0 { l.shown = false }      // HIDDEN
            l.parent = RealGfx.handles[vm.aJ(a, 6)] as? SLayer
            l.handles += 1
            vm.ret(RealGfx.newHandle(l))
        }
        n(SC, "nativeCopyFromSurfaceControl(J)J") { vm, a in
            guard let l = layer(vm, a) else { vm.ret(Int64(0)); return }
            l.handles += 1
            vm.ret(RealGfx.newHandle(l))
        }
        n(SC, "nativeRelease(J)V") { vm, a in
            let h = vm.aJ(a, 0)
            if let l = RealGfx.handles[h] as? SLayer {
                l.handles -= 1
                if l.handles <= 0 { l.remove(vm) }
            }
            RealGfx.handles[h] = nil
        }
        n(SC, "nativeDisconnect(J)V") { _, _ in }
        n(SC, "nativeGetHandle(J)J") { vm, a in vm.ret(Int64(layer(vm, a)?.layerId ?? 0)) }
        n(SC, "nativeGetLayerId(J)I") { vm, a in vm.ret(layer(vm, a)?.layerId ?? 0) }
        n(SC, "nativeGetName(J)Ljava/lang/String;") { vm, a in vm.ret(layer(vm, a)?.name ?? "") }
        n(SC, "nativeGetTransformHint(J)I") { vm, _ in vm.ret(Int32(0)) }
        // Parcel: プロセスは 1 つなので、層をそのまま番号で
        n(SC, "nativeWriteToParcel(JLandroid/os/Parcel;)V") { vm, a in
            guard let p = vm.aR(a, 2) else { return }
            try vm.invokeVirtual(p, "writeLong(J)V", args: [.int(vm.aJ(a, 0)), .int(0)])
        }
        n(SC, "nativeReadFromParcel(Landroid/os/Parcel;)J") { vm, a in
            guard let p = vm.aR(a, 0) else { vm.ret(Int64(0)); return }
            try vm.invokeVirtual(p, "readLong()J")
            guard let l = RealGfx.handles[vm.retP] as? SLayer else { vm.ret(Int64(0)); return }
            l.handles += 1
            vm.ret(RealGfx.newHandle(l))
        }
        n(SC, "nativeCreateTransaction()J") { vm, _ in vm.ret(RealGfx.newHandle(STransaction())) }
        n(SC, "nativeGetTransactionId(J)J") { vm, a in vm.ret((RealGfx.handles[vm.aJ(a, 0)] as? STransaction)?.id ?? 0) }
        n(SC, "nativeAddTransactionCommittedListener(JLandroid/view/SurfaceControl$TransactionCommittedListener;)V") { vm, a in
            if let t = RealGfx.handles[vm.aJ(a, 0)] as? STransaction, let l = vm.aR(a, 2) { t.committed.append(l) }
        }
        n(SC, "nativeAddTransactionCompletedListener(JLjava/util/function/Consumer;)V") { vm, a in
            if let t = RealGfx.handles[vm.aJ(a, 0)] as? STransaction, let l = vm.aR(a, 2) { t.completed.append(l) }
        }
        n(SC, "nativeMergeTransaction(JJ)V") { vm, a in
            guard let t = RealGfx.handles[vm.aJ(a, 0)] as? STransaction, let o = RealGfx.handles[vm.aJ(a, 2)] as? STransaction else { return }
            t.committed += o.committed; t.completed += o.completed; t.changes += o.changes; o.committed = []; o.completed = []; o.changes = []
        }
        n(SC, "nativeClearTransaction(J)V") { vm, a in
            if let t = RealGfx.handles[vm.aJ(a, 0)] as? STransaction { t.committed = []; t.completed = []; t.changes = [] }
        }
        // 層の設定（本物の SurfaceComposerClient::Transaction）。apply で層に入れて、ページに知らせる
        func change(_ vm: VM, _ a: Int, _ f: @escaping (SLayer) -> Void) {
            guard let t = RealGfx.handles[vm.aJ(a, 0)] as? STransaction, let l = layer(vm, a, 2) else { return }
            t.changes.append((l, f))
        }
        n(SC, "nativeSetPosition(JJFF)V") { vm, a in let x = vm.aF(a, 4), y = vm.aF(a, 5); change(vm, a) { $0.x = x; $0.y = y } }
        n(SC, "nativeSetLayer(JJI)V") { vm, a in let z = vm.aI(a, 4); change(vm, a) { $0.z = z; $0.relativeTo = nil } }
        n(SC, "nativeSetRelativeLayer(JJJI)V") { vm, a in
            let r = layer(vm, a, 4), z = vm.aI(a, 6); change(vm, a) { $0.relativeTo = r; $0.z = z }
        }
        n(SC, "nativeReparent(JJJ)V") { vm, a in
            let p = layer(vm, a, 4); change(vm, a) { $0.parent = p }
        }
        n(SC, "nativeSetDestinationFrame(JJIIII)V") { vm, a in
            let l = vm.aI(a, 4), t = vm.aI(a, 5), r = vm.aI(a, 6), b = vm.aI(a, 7)
            change(vm, a) { $0.destW = max(0, r - l); $0.destH = max(0, b - t) }
        }
        // setMatrix(dsdx, dtdx, dtdy, dsdy): 回転は無いものとして拡大だけ
        n(SC, "nativeSetMatrix(JJFFFF)V") { vm, a in
            let sx = vm.aF(a, 4), sy = vm.aF(a, 7); change(vm, a) { $0.scaleX = sx; $0.scaleY = sy }
        }
        n(SC, "nativeSetAlpha(JJF)V") { vm, a in let v = vm.aF(a, 4); change(vm, a) { $0.alpha = v } }
        n(SC, "nativeSetColor(JJ[F)V") { vm, a in
            guard let arr = vm.aR(a, 4) as? VMArray else { return }
            let c = (0..<min(3, arr.count)).map { Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[$0])) }
            change(vm, a) { $0.color = c }
        }
        // setFlags(flags, mask): 1 = 隠す
        n(SC, "nativeSetFlags(JJII)V") { vm, a in
            let f = vm.aI(a, 4), m = vm.aI(a, 5)
            if m & 1 != 0 { change(vm, a) { $0.shown = f & 1 == 0 } }
        }
        n(SC, "nativeSetInputWindowInfo(JJLandroid/view/InputWindowHandle;)V") { vm, a in
            guard let h = vm.aR(a, 4) else { return }
            let tok = vm.fieldR(h, "token"), fl = vm.fieldI(h, "layoutParamsFlags")
            var fr: (Int32, Int32, Int32, Int32) = (0, 0, 0, 0)
            if let r = vm.fieldR(h, "frame") { fr = (vm.fieldI(r, "left"), vm.fieldI(r, "top"), vm.fieldI(r, "right"), vm.fieldI(r, "bottom")) }
            change(vm, a) { l in
                l.inputToken = tok; l.inputFrame = fr; l.inputFlags = fl
                if !SLayer.inputLayers.contains(where: { $0 === l }) { SLayer.inputLayers.append(l) }
            }
        }
        // 入力の的（本物の InputDispatcher の setFocusedWindow）: 前の窓に「的でない」、新しい窓に「的になった」を、その窓の Looper で知らせる
        n(SC, "nativeSetFocusedWindow(JLandroid/os/IBinder;Ljava/lang/String;I)V") { vm, a in
            let tok = vm.aR(a, 2)
            let r = tok == nil ? nil : RealInput.receivers.last(where: { !$0.disposed && $0.channel?.token === tok })
            if r === RealInput.focused { return }
            let c = try vm.findClass("Ldexvm/sys/Focus;"); try vm.ensureInit(c)
            guard let post = c.findMethod("post(Ljava/lang/Object;Z)V") else { return }
            if let old = RealInput.focused, !old.disposed, let o = vm.fieldR(old.receiver, "referent") { _ = try vm.invoke(post, args: [.ref(o), .int(0)]) }
            RealInput.focused = r
            if let r, let o = vm.fieldR(r.receiver, "referent") { _ = try vm.invoke(post, args: [.ref(o), .int(1)]) }
        }
        n(SC, "nativeRemoveCurrentInputFocus(JI)V") { vm, a in
            guard let old = RealInput.focused else { return }
            RealInput.focused = nil
            let c = try vm.findClass("Ldexvm/sys/Focus;"); try vm.ensureInit(c)
            if !old.disposed, let o = vm.fieldR(old.receiver, "referent"), let post = c.findMethod("post(Ljava/lang/Object;Z)V") { _ = try vm.invoke(post, args: [.ref(o), .int(0)]) }
        }
        // apply: すぐ層に入れて「済んだ」と知らせる
        n(SC, "nativeApplyTransaction(JZZ)V") { vm, a in
            guard let t = RealGfx.handles[vm.aJ(a, 0)] as? STransaction else { return }
            var touched: [SLayer] = []
            for (l, f) in t.changes { f(l); if !touched.contains(where: { $0 === l }) { touched.append(l) } }
            t.changes = []
            for l in touched { l.emitPlace() }
            let cs = t.committed; t.committed = []; t.completed = []
            for l in cs { try vm.invokeVirtual(l, "onTransactionCommitted()V") }
        }
        var applyToken: VMObject? = nil
        n(SC, "nativeGetDefaultApplyToken()Landroid/os/IBinder;") { vm, _ in
            if applyToken == nil {
                let c = try vm.findClass("Landroid/os/Binder;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                _ = try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
                applyToken = o
            }
            vm.ret(applyToken)
        }
        n(SC, "nativeSetDefaultApplyToken(Landroid/os/IBinder;)V") { vm, a in applyToken = vm.aR(a, 0) }

        // MARK: Surface
        n(SF, "nativeCreateFromSurfaceControl(J)J") { vm, a in vm.ret(RealGfx.newHandle(SSurface(layer(vm, a)))) }
        n(SF, "nativeGetFromSurfaceControl(JJ)J") { vm, a in
            let l = layer(vm, a, 2)
            if let s = surf(vm, a), s.layer === l { vm.ret(vm.aJ(a, 0)); return }
            vm.ret(RealGfx.newHandle(SSurface(l)))
        }
        n(SF, "nativeGetFromBlastBufferQueue(JJ)J") { vm, a in
            guard let b = RealGfx.handles[vm.aJ(a, 2)] as? SBlast else { vm.ret(Int64(0)); return }
            if let s = surf(vm, a), s === b.surface { vm.ret(vm.aJ(a, 0)); return }
            let s = b.surface ?? SSurface(b.layer); b.surface = s
            vm.ret(RealGfx.newHandle(s))
        }
        n(SF, "nativeIsValid(J)Z") { vm, a in vm.ret(surf(vm, a)?.layer != nil) }
        n(SF, "nativeGetWidth(J)I") { vm, a in vm.ret(surf(vm, a)?.layer?.w ?? 0) }
        n(SF, "nativeGetHeight(J)I") { vm, a in vm.ret(surf(vm, a)?.layer?.h ?? 0) }
        n(SF, "nativeRelease(J)V") { _, _ in }
        n(SF, "nativeDestroy(J)V") { _, _ in }
        n(SF, "nativeGetNextFrameNumber(J)J") { vm, a in vm.ret(surf(vm, a)?.frame ?? 1) }
        n(SF, "nativeWriteToParcel(JLandroid/os/Parcel;)V") { vm, a in
            guard let p = vm.aR(a, 2) else { return }
            try vm.invokeVirtual(p, "writeLong(J)V", args: [.int(vm.aJ(a, 0)), .int(0)])
        }
        n(SF, "nativeReadFromParcel(JLandroid/os/Parcel;)J") { vm, a in
            guard let p = vm.aR(a, 2) else { vm.ret(Int64(0)); return }
            try vm.invokeVirtual(p, "readLong()J")
            vm.ret(vm.retP)
        }
        // lockCanvas: Canvas を窓に向ける（本物の SkiaCanvas::setBitmap → 状態は最初から）。いつも窓全体を描き直す
        n(SF, "nativeLockCanvas(JLandroid/graphics/Canvas;Landroid/graphics/Rect;)J") { vm, a in
            guard let s = surf(vm, a), let l = s.layer else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Surface is not valid") }
            let co = try vm.nn(vm.aR(a, 2))
            guard let f = co.cls.findField("mNativeCanvasWrapper"), let c = RealGfx.handles[co.fp[f.slot]] as? SCanvas else {
                throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "Canvas がありません")
            }
            c.reset(l.target())
            GfxOut.target = -1     // T を送り直す
            if let r = vm.aR(a, 3) {
                vm.setFieldI(r, "left", 0); vm.setFieldI(r, "top", 0); vm.setFieldI(r, "right", l.w); vm.setFieldI(r, "bottom", l.h)
            }
            c.begin()
            vm.ret(vm.aJ(a, 0))
        }
        n(SF, "nativeUnlockCanvasAndPost(JLandroid/graphics/Canvas;)V") { vm, a in
            guard let s = surf(vm, a), let l = s.layer else { return }
            if let co = vm.aR(a, 2), let f = co.cls.findField("mNativeCanvasWrapper"), let c = RealGfx.handles[co.fp[f.slot]] as? SCanvas {
                while c.restore() {}
                c.reset(nil)
            }
            if l.removed && !RealSurface.drewRemoved {
                RealSurface.drewRemoved = true
                vm.log("[sys] 消した層 \(l.layerId)（\(l.name)）にまだ描いている（ページには出しません）")
            }
            GfxOut.emit(["P", String(l.layerId), String(l.w), String(l.h)])
            let opCount = GfxOut.ops.count     // onPresent がページへ渡すと 0 になるので、先に数える
            GfxOut.target = -1
            s.frame += 1
            RealSurface.posted += 1
            try RealSurface.onPresent?(RealSurface.posted)
            if RealSurface.posted <= 3 || RealSurface.posted % 60 == 0 {
                vm.log("[gfx] 窓 \(l.layerId)（\(l.w)×\(l.h)）を描いた: \(RealSurface.posted) 回目、命令 \(opCount) 個")
            }
        }

        // MARK: BLASTBufferQueue
        n(BB, "nativeCreate(Ljava/lang/String;Z)J") { vm, _ in vm.ret(RealGfx.newHandle(SBlast())) }
        n(BB, "nativeDestroy(J)V") { _, _ in }
        // nativeUpdate(ptr, surfaceControl, width, height, format)
        n(BB, "nativeUpdate(JJJJI)V") { vm, a in
            guard let b = RealGfx.handles[vm.aJ(a, 0)] as? SBlast else { return }
            let l = RealGfx.handles[vm.aJ(a, 2)] as? SLayer
            if let l = l { l.w = Int32(truncatingIfNeeded: vm.aJ(a, 4)); l.h = Int32(truncatingIfNeeded: vm.aJ(a, 6)) }
            b.layer = l
            b.surface?.layer = l
        }
        n(BB, "nativeGetSurface(JZ)Landroid/view/Surface;") { vm, a in
            guard let b = RealGfx.handles[vm.aJ(a, 0)] as? SBlast else { vm.ret(nil as VMObject?); return }
            let s = b.surface ?? SSurface(b.layer); b.surface = s
            let c = try vm.findClass(SF); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(J)V")!, args: [.ref(o), .int(RealGfx.newHandle(s)), .int(0)])
            vm.ret(o)
        }
        n(BB, "nativeIsSameSurfaceControl(JJ)Z") { vm, a in
            vm.ret((RealGfx.handles[vm.aJ(a, 0)] as? SBlast)?.layer === (RealGfx.handles[vm.aJ(a, 2)] as? SLayer))
        }
        n(BB, "nativeSyncNextTransaction(JLjava/util/function/Consumer;Z)Z") { vm, _ in vm.ret(true) }

        // MARK: DisplayEventReceiver（vsync）
        n(DE, "nativeInit(Ljava/lang/ref/WeakReference;Ljava/lang/ref/WeakReference;Landroid/os/MessageQueue;IJ)J") { vm, a in
            let v = SVsync(try vm.nn(vm.aR(a, 0)), vm.aR(a, 1))
            if let mq = vm.aR(a, 2), let f = mq.cls.findField("mPtr") { v.queue = mq.fp[f.slot] }
            RealSurface.vsyncs.append(v)
            vm.ret(RealGfx.newHandle(v))
        }
        n(DE, "nativeGetDisplayEventReceiverFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n(DE, "nativeScheduleVsync(J)V") { vm, a in
            guard let v = RealGfx.handles[vm.aJ(a, 0)] as? SVsync, !v.pending else { return }
            v.pending = true
            // 次の 60Hz の区切り（本物は画面の合図）
            let f = RealSurface.frameNanos, now = vm.javaNanos()
            v.dueAt = (now / f + 1) * f
        }
        n(DE, "nativeGetLatestVsyncEventData(J)Landroid/view/DisplayEventReceiver$VsyncEventData;") { vm, _ in
            let c = try vm.findClass("Landroid/view/DisplayEventReceiver$VsyncEventData;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
            vm.setFieldJ(o, "frameInterval", RealSurface.frameNanos)
            vm.setFieldI(o, "frameTimelinesLength", 1)
            if let tl = vm.fieldR(o, "frameTimelines") as? VMArray, let t = tl.r[0] {
                let now = vm.javaNanos()
                vm.setFieldJ(t, "vsyncId", RealSurface.vsyncId)
                vm.setFieldJ(t, "expectedPresentationTime", now + RealSurface.frameNanos)
                vm.setFieldJ(t, "deadline", now + RealSurface.frameNanos / 2)
            }
            vm.ret(o)
        }
    }
}

extension VM {
    /// 何もしない native の一覧（上で、意味のあるものを上書きする）
    static let quietSurfaceNatives: [(String, [String])] = [
        ("Landroid/graphics/BLASTBufferQueue;", ["nativeApplyPendingTransactions(JJ)V", "nativeClearSyncTransaction(J)V", "nativeCreate(Ljava/lang/String;Z)J", "nativeDestroy(J)V", "nativeGatherPendingTransactions(JJ)Landroid/view/SurfaceControl$Transaction;", "nativeGetLastAcquiredFrameNum(J)J", "nativeGetSurface(JZ)Landroid/view/Surface;", "nativeIsSameSurfaceControl(JJ)Z", "nativeMergeWithNextTransaction(JJJ)V", "nativeSetApplyToken(JLandroid/os/IBinder;)V", "nativeSetCornerRadiiCallback(JLandroid/graphics/BLASTBufferQueue$CornerRadiiCallback;)V", "nativeSetTransactionHangCallback(JLandroid/graphics/BLASTBufferQueue$TransactionHangCallback;)V", "nativeSetWaitForBufferReleaseCallback(JLandroid/graphics/BLASTBufferQueue$WaitForBufferReleaseCallback;)V", "nativeStopContinuousSyncTransaction(J)V", "nativeSyncNextTransaction(JLjava/util/function/Consumer;Z)Z", "nativeUpdate(JJJJI)V"]),
        ("Landroid/view/Surface;", ["nativeAllocateBuffers(J)V", "nativeAttachAndQueueBufferWithColorSpace(JLandroid/hardware/HardwareBuffer;I)I", "nativeCreateFromSurfaceControl(J)J", "nativeCreateFromSurfaceTexture(Landroid/graphics/SurfaceTexture;)J", "nativeDestroy(J)V", "nativeForceScopedDisconnect(J)I", "nativeGetFromBlastBufferQueue(JJ)J", "nativeGetFromSurfaceControl(JJ)J", "nativeGetHeight(J)I", "nativeGetNextFrameNumber(J)J", "nativeGetWidth(J)I", "nativeIsConsumerRunningBehind(J)Z", "nativeIsProducerThrottlingEnabled(J)I", "nativeIsValid(J)Z", "nativeLockCanvas(JLandroid/graphics/Canvas;Landroid/graphics/Rect;)J", "nativeReadFromParcel(JLandroid/os/Parcel;)J", "nativeRelease(J)V", "nativeSetAutoRefreshEnabled(JZ)I", "nativeSetFrameRate(JFII)I", "nativeSetProducerThrottlingEnabled(JZ)I", "nativeSetScalingMode(JI)I", "nativeSetSharedBufferModeEnabled(JZ)I", "nativeUnlockCanvasAndPost(JLandroid/graphics/Canvas;)V", "nativeWriteToParcel(JLandroid/os/Parcel;)V"]),
        ("Landroid/view/SurfaceControl;", ["getNativeTrustedPresentationCallbackFinalizer()J", "nativeAddJankDataListener(J)V", "nativeAddTransactionBarrier(JLandroid/os/Parcel;)V", "nativeAddTransactionCommittedListener(JLandroid/view/SurfaceControl$TransactionCommittedListener;)V", "nativeAddTransactionCompletedListener(JLjava/util/function/Consumer;)V", "nativeAddWindowInfosReportedListener(JLjava/lang/Runnable;)V", "nativeApplyTransaction(JZZ)V", "nativeBootFinished()Z", "nativeClearAnimationFrameStats()Z", "nativeClearBootDisplayMode(Landroid/os/IBinder;)V", "nativeClearContentFrameStats(J)Z", "nativeClearTransaction(J)V", "nativeClearTrustedPresentationCallback(JJ)V", "nativeCopyFromSurfaceControl(J)J", "nativeCreate(Landroid/view/SurfaceSession;Ljava/lang/String;IIIIJLandroid/os/Parcel;)J", "nativeCreateJankDataListenerWrapper(JLandroid/view/SurfaceControl$OnJankDataListener;)J", "nativeCreateTpc(Landroid/view/SurfaceControl$TrustedPresentationCallback;)J", "nativeCreateTransaction()J", "nativeDisconnect(J)V", "nativeEnableDebugLogCallPoints(J)V", "nativeFlushJankData(J)V", "nativeGetAnimationFrameStats(Landroid/view/WindowAnimationFrameStats;)Z", "nativeGetBootDisplayModeSupport()Z", "nativeGetCompositionDataspaces()[I", "nativeGetContentFrameStats(JLandroid/view/WindowContentFrameStats;)Z", "nativeGetDefaultApplyToken()Landroid/os/IBinder;", "nativeGetDesiredDisplayModeSpecs(Landroid/os/IBinder;)Landroid/view/SurfaceControl$DesiredDisplayModeSpecs;", "nativeGetDisplayBrightnessSupport(Landroid/os/IBinder;)Z", "nativeGetDisplayDecorationSupport(Landroid/os/IBinder;)Landroid/hardware/graphics/common/DisplayDecorationSupport;", "nativeGetDisplayNativePrimaries(Landroid/os/IBinder;)Landroid/view/SurfaceControl$DisplayPrimaries;", "nativeGetDisplayedContentSample(Landroid/os/IBinder;JJ)Landroid/hardware/display/DisplayedContentSample;", "nativeGetDisplayedContentSamplingAttributes(Landroid/os/IBinder;)Landroid/hardware/display/DisplayedContentSamplingAttributes;", "nativeGetDynamicDisplayInfo(J)Landroid/view/SurfaceControl$DynamicDisplayInfo;", "nativeGetGPUContextPriority()I", "nativeGetHandle(J)J", "nativeGetJankDataListenerWrapperFinalizer()J", "nativeGetLayerId(J)I", "nativeGetMaxPictureProfiles()I", "nativeGetName(J)Ljava/lang/String;", "nativeGetNativeSurfaceControlFinalizer()J", "nativeGetNativeTransactionFinalizer()J", "nativeGetOverlaySupport()Landroid/hardware/OverlayProperties;", "nativeGetProtectedContentSupport()Z", "nativeGetStalledTransactionInfo(I)Landroid/gui/StalledTransactionInfo;", "nativeGetStaticDisplayInfo(J)Landroid/view/SurfaceControl$StaticDisplayInfo;", "nativeGetTransactionId(J)J", "nativeGetTransformHint(J)I", "nativeMergeTransaction(JJ)V", "nativeMirrorSurface(JJ)J", "nativeMirrorSurfaceWithCrop(JJJ)J", "nativeNotifyShutdown()V", "nativeReadFromParcel(Landroid/os/Parcel;)J", "nativeReadTransactionFromParcel(Landroid/os/Parcel;)J", "nativeRegisterShader(Ljava/lang/String;Ljava/lang/String;)Landroid/os/IBinder;", "nativeRemoveCurrentInputFocus(JI)V", "nativeRemoveJankDataListener(JJ)V", "nativeReparent(JJJ)V", "nativeSanitize(JII)V", "nativeSetActiveColorMode(Landroid/os/IBinder;I)Z", "nativeSetAlpha(JJF)V", "nativeSetAnimationTransaction(J)V", "nativeSetAutoLowLatencyMode(Landroid/os/IBinder;Z)V", "nativeSetBackgroundBlurRadius(JJI)V", "nativeSetBackgroundBlurScale(JJF)V", "nativeSetBlurRegions(JJ[[FI)V", "nativeSetBootDisplayMode(Landroid/os/IBinder;I)V", "nativeSetBorderSettings(JJLandroid/os/Parcel;)V", "nativeSetBoxShadowSettings(JJLandroid/os/Parcel;)V", "nativeSetBuffer(JJLandroid/hardware/HardwareBuffer;JLjava/util/function/Consumer;)V", "nativeSetBufferTransform(JJI)V", "nativeSetCachingHint(JJI)V", "nativeSetCanOccludePresentation(JJZ)V", "nativeSetClientDrawnCornerRadius(JJFFFFFFFF)V", "nativeSetColor(JJ[F)V", "nativeSetColorSpaceAgnostic(JJZ)V", "nativeSetColorTransform(JJ[F[F)V", "nativeSetCompositionFilterFlag(JJI)V", "nativeSetContentPriority(JJI)V", "nativeSetCornerRadius(JJF)V", "nativeSetCornerRadius(JJFFFF)V", "nativeSetCrop(JJFFFF)V", "nativeSetDamageRegion(JJLandroid/graphics/Region;)V", "nativeSetDataSpace(JJI)V", "nativeSetDefaultApplyToken(Landroid/os/IBinder;)V", "nativeSetDefaultFrameRateCompatibility(JJI)V", "nativeSetDesiredDisplayModeSpecs(Landroid/os/IBinder;[Landroid/view/SurfaceControl$DesiredDisplayModeSpecs;)Z", "nativeSetDesiredHdrHeadroom(JJF)V", "nativeSetDesiredMaxHdrHeadroom(JJF)V", "nativeSetDesiredPresentTimeNanos(JJ)V", "nativeSetDestinationFrame(JJIIII)V", "nativeSetDimmingEnabled(JJZ)V", "nativeSetDisplayBrightness(Landroid/os/IBinder;FFFF)Z", "nativeSetDisplayFlags(JLandroid/os/IBinder;I)V", "nativeSetDisplayLayerStack(JLandroid/os/IBinder;I)V", "nativeSetDisplayPowerMode(Landroid/os/IBinder;I)V", "nativeSetDisplayProjection(JLandroid/os/IBinder;IIIIIIIII)V", "nativeSetDisplaySize(JLandroid/os/IBinder;II)V", "nativeSetDisplaySurface(JLandroid/os/IBinder;J)V", "nativeSetDisplayedContentSamplingEnabled(Landroid/os/IBinder;ZII)Z", "nativeSetDropInputMode(JJI)V", "nativeSetEarlyWakeupEnd(JLandroid/os/Parcel;)V", "nativeSetEarlyWakeupStart(JLandroid/os/Parcel;)V", "nativeSetEdgeExtensionEffect(JJZZZZ)V", "nativeSetExtendedRangeBrightness(JJFF)V", "nativeSetFixedTransformHint(JJI)V", "nativeSetFlags(JJII)V", "nativeSetFocusedWindow(JLandroid/os/IBinder;Ljava/lang/String;I)V", "nativeSetFrameRate(JJFII)V", "nativeSetFrameRateCategory(JJIZ)V", "nativeSetFrameRateSelectionPriority(JJI)V", "nativeSetFrameRateSelectionStrategy(JJI)V", "nativeSetFrameTimelineVsync(JJ)V", "nativeSetGameContentType(Landroid/os/IBinder;Z)V", "nativeSetGeometry(JJLandroid/graphics/Rect;Landroid/graphics/Rect;J)V", "nativeSetGlobalShadowSettings([F[FFFF)V", "nativeSetInputWindowInfo(JJLandroid/view/InputWindowHandle;)V", "nativeSetLayer(JJI)V", "nativeSetLayerStack(JJI)V", "nativeSetLuts(JJ[F[I[I[I[I)V", "nativeSetMatrix(JJFFFF)V", "nativeSetMetadata(JJILandroid/os/Parcel;)V", "nativeSetPictureProfileId(JJJ)V", "nativeSetPosition(JJFF)V", "nativeSetPostProcess(JJLandroid/os/IBinder;[BI)V", "nativeSetRelativeLayer(JJJI)V", "nativeSetScale(JJFF)V", "nativeSetShadowRadius(JJF)V", "nativeSetStretchEffect(JJFFFFFFFFFF)V", "nativeSetSystemContentPriority(JJI)V", "nativeSetTransformHint(JI)V", "nativeSetTransparentRegionHint(JJLandroid/graphics/Region;)V", "nativeSetTrustedOverlay(JJI)V", "nativeSetTrustedPresentationCallback(JJJLandroid/view/SurfaceControl$TrustedPresentationThresholds;)V", "nativeSetWindowCrop(JJIIII)V", "nativeSurfaceFlushJankData(J)V", "nativeToggleRoundedCornerOpt(JJZ)V", "nativeUnregisterShader(Landroid/os/IBinder;)V", "nativeUnsetBuffer(JJ)V", "nativeUpdateDefaultBufferSize(JII)V", "nativeWriteToParcel(JLandroid/os/Parcel;)V", "nativeWriteTransactionToParcel(JLandroid/os/Parcel;)V"]),
        ("Landroid/view/SurfaceSession;", ["nativeCreate()J", "nativeDestroy(J)V"]),
    ]
}
