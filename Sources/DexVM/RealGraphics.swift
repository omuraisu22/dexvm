// RealGraphics.swift — 本物の framework.jar の android.graphics の native（本物では libhwui・Skia）。
// 描いたものはページの canvas に送る（これから作る）。今は起動に要るものから。

extension VM {
    func installRealGraphics() {
        func n(_ cls: String, _ sig: String, _ f: @escaping NativeFn) { natives["Landroid/graphics/\(cls);", default: [:]][sig] = f }
        // Canvas の互換の版（API 番号で描き方が少し変わる）。覚えておくだけ
        n("Canvas", "nSetCompatibilityVersion(I)V") { vm, a in RealGfx.compatVersion = vm.aI(a, 0) }
        // HardwareRenderer のプロセス全体の設定（DexVM は GPU の描画スレッドを使わず、ソフトウェアで描く。設定は覚えるだけ）
        let HR = "HardwareRenderer"
        for sig in ["nSetDebuggingEnabled(Z)V", "nSetIsolatedProcess(Z)V", "nSetContextPriority(I)V", "nSetDisplayDensityDpi(I)V",
                    "nSetHighContrastText(Z)V", "nSetIsHighEndGfx(Z)V", "nSetIsLowRam(Z)V", "nSetIsSystemOrPersistent(Z)V",
                    "nSetProcessStatsBuffer(I)V", "nSetRtAnimationsEnabled(Z)V", "nTrimCaches(I)V", "nTrimMemory(I)V",
                    "nRotateProcessStatsBuffer()V", "nOverrideProperty(Ljava/lang/String;Ljava/lang/String;)V", "disableVsync()V",
                    "preInitBufferAllocator()V", "nInitDisplayInfo(IIFIJJZZZ)V",
                    "setupPersistentGraphicsCache(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V",
                    "nDumpGlobalProfileInfo(Ljava/io/FileDescriptor;I)V"] {
            n(HR, sig) { _, _ in }
        }
        n(HR, "nSetDrawingEnabledForProcess(Z)V") { vm, a in RealGfx.drawingEnabled = vm.aI(a, 0) != 0 }
        n(HR, "nIsDrawingEnabledForProcess()Z") { vm, _ in vm.ret(RealGfx.drawingEnabled) }
        n(HR, "isWebViewOverlaysEnabled()Z") { vm, _ in vm.ret(false) }
        n(HR, "preload()I") { vm, _ in vm.ret(Int32(0)) }
        // ColorSpace.Rgb の native（本物は skcms の SkColorSpace）。値を覚えて番号を返す
        let CS = "ColorSpace$Rgb$Native"
        n(CS, "nativeGetNativeFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n(CS, "nativeCreate(FFFFFFF[F)J") { vm, a in
            var tf: [Float] = []
            for i in 0..<7 { tf.append(Float(bitPattern: UInt32(truncatingIfNeeded: vm.aI(a, i)))) }
            var xyz: [Float] = []
            if let m = vm.aR(a, 7) as? VMArray { for i in 0..<m.count { xyz.append(Float(bitPattern: UInt32(truncatingIfNeeded: m.p[i]))) } }
            vm.ret(RealGfx.newHandle(RealGfx.ColorSpaceInfo(transfer: tf, toXYZD50: xyz)))
        }
    }
}

enum RealGfx {
    nonisolated(unsafe) static var compatVersion: Int32 = 0
    nonisolated(unsafe) static var drawingEnabled = true
    /// native の「ポインタ」の代わりの番号 → Swift の物
    nonisolated(unsafe) static var handles: [Int64: Any] = [:]
    nonisolated(unsafe) static var nextHandle: Int64 = 0x7000_0000
    nonisolated(unsafe) static var freedHandles = 0
    static func newHandle(_ o: Any) -> Int64 { nextHandle += 16; handles[nextHandle] = o; return nextHandle }
    struct ColorSpaceInfo { var transfer: [Float]; var toXYZD50: [Float] }
}
