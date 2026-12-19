// 本物の framework.jar を動かすための土台: android.os の native（Binder・SystemProperties・Trace・Log・SystemClock・Process など）
//
// プロセスは 1 つ・スレッドも 1 本なので:
// - Binder: 呼んだ人はいつも自分（uid・pid は自分）。本物の Binder.transact はそのまま Java の onTransact を呼ぶ
// - ServiceManager: BinderInternal.getContextObject が返すのは、Java で書いた「にせのシステム」（dexvm.sys.ServiceManager）

extension VM {
    /// このアプリの uid・pid（本物の最初のアプリと同じ 10000 番台）
    static let appUid: Int32 = 10100   // Process.myUid（Os.getuid）・Binder.getCallingUid・ApplicationInfo.uid はみな同じ値（step56j でそろえた）
    static let appPid: Int32 = 4242

    /// システムの設定値（本物の build.prop などにあたる）
    /// 本物の Android のプロセスの環境変数（init.environ.rc と同じもの）
    nonisolated(unsafe) static var androidEnv: [String: String] = [
        "ANDROID_ROOT": "/system", "ANDROID_DATA": "/data", "ANDROID_STORAGE": "/storage",
        "ANDROID_ART_ROOT": "/apex/com.android.art", "ANDROID_I18N_ROOT": "/apex/com.android.i18n",
        "ANDROID_TZDATA_ROOT": "/apex/com.android.tzdata", "EXTERNAL_STORAGE": "/sdcard",
        "ASEC_MOUNTPOINT": "/mnt/asec", "ANDROID_ASSETS": "/system/app", "PATH": "/product/bin:/apex/com.android.runtime/bin:/apex/com.android.art/bin:/system_ext/bin:/system/bin:/system/xbin:/odm/bin:/vendor/bin:/vendor/xbin",
    ]
    /// Go 版（メモリの少ない端末）としてアプリに見せるか（step56b。ページの「Go 版」のスイッチ → dv_lowram。VM を作る前に決める）
    nonisolated(unsafe) public static var lowRam = false
    /// アプリが largeHeap を頼んだ（ActivityThread が VMRuntime.clearGrowthLimit を呼んだ）
    nonisolated(unsafe) public static var growthLimitCleared = false
    /// Go 版にする: 本物の Android Go の端末と同じく ro.config.low_ram = true、Java の上限は 1 アプリ 128MB（largeHeap は 256MB）。
    /// アプリは ActivityManager.isLowRamDevice・getMemoryClass・Runtime.maxMemory を見て、自分から控えめに使う
    public static func setLowRam(_ on: Bool) {
        lowRam = on
        systemProperties["ro.config.low_ram"] = on ? "true" : "false"
        systemProperties["dalvik.vm.heapgrowthlimit"] = on ? "128m" : "256m"
        systemProperties["dalvik.vm.heapsize"] = on ? "256m" : "512m"
    }
    /// Runtime.maxMemory の答え（ふつうは前と同じ 256MB。Go 版は 128MB、largeHeap のアプリは 256MB）
    static var javaHeapLimit: Int64 { lowRam ? (growthLimitCleared ? 256 << 20 : 128 << 20) : 256 << 20 }
    /// 起動するアプリ（package・apk・activity）。ページや dexrun が入れる
    nonisolated(unsafe) public static var appInfo: [String: String] = [:]
    static var systemProperties: [String: String] = [
        "ro.build.version.sdk": "37",
        "ro.build.version.sdk_full": "37.0",
        "ro.build.version.preview_sdk": "0",
        "ro.build.version.base_os": "",
        "ro.build.date.utc": "1791000000",
        "ro.product.first_api_level": "37",
        "ro.build.version.release": "17",
        "ro.build.version.release_or_codename": "17",
        "ro.build.version.codename": "REL",
        "ro.build.version.all_codenames": "REL",
        "ro.build.version.incremental": "dexvm",
        "ro.build.version.security_patch": "2026-10-05",
        "ro.build.version.min_supported_target_sdk": "24",
        "ro.build.id": "DEXVM.17",
        "ro.build.display.id": "DexVM 17",
        "ro.build.type": "user",
        "ro.build.tags": "release-keys",
        "ro.build.user": "dexvm",
        "ro.build.host": "dexvm",
        "ro.build.fingerprint": "dexvm/dexvm/dexvm:17/DEXVM.17/dexvm:user/release-keys",
        "ro.product.brand": "DexVM",
        "ro.product.manufacturer": "DexVM",
        "ro.product.model": "DexVM",
        "ro.product.name": "dexvm",
        "ro.product.device": "dexvm",
        "ro.product.board": "dexvm",
        "ro.product.cpu.abilist": "arm64-v8a",
        "ro.product.cpu.abilist64": "arm64-v8a",
        "ro.product.cpu.abilist32": "",
        "ro.hardware": "dexvm",
        "ro.debuggable": "0",
        "ro.secure": "1",
        "ro.sf.lcd_density": "320",
        "ro.config.low_ram": "false",
        "persist.sys.locale": "ja-JP",
        "ro.product.locale": "ja-JP",
        "ro.boot.hardware": "dexvm",
        "dalvik.vm.heapsize": "512m",
        "dalvik.vm.heapgrowthlimit": "256m",
        "ro.zygote": "zygote64",
    ]

    func installRealOS() {
        func n(_ c: String, _ key: String, _ f: @escaping NativeFn) { natives[c, default: [:]][key] = f }
        // 環境変数（libcore の Os.setenv など。System.getenv と同じ表）
        let LX = "Llibcore/io/Linux;"
        n(LX, "getenv(Ljava/lang/String;)Ljava/lang/String;") { vm, a in
            vm.ret(VM.androidEnv[try vm.nnS(vm.aR(a, 1)).string].map { vm.str($0) })
        }
        n(LX, "setenv(Ljava/lang/String;Ljava/lang/String;Z)V") { vm, a in
            let k = try vm.nnS(vm.aR(a, 1)).string, v = try vm.nnS(vm.aR(a, 2)).string
            if vm.aI(a, 3) != 0 || VM.androidEnv[k] == nil { VM.androidEnv[k] = v }
        }
        // 持ち主（ユーザーは 1 人だけなので何もしない。ファイルが無ければ ENOENT にはしない＝本物でも作った直後に呼ぶ）
        for sig in ["chown(Ljava/lang/String;II)V", "lchown(Ljava/lang/String;II)V", "fchown(Ljava/io/FileDescriptor;II)V"] {
            if natives[LX]?[sig] == nil { n(LX, sig) { _, _ in } }
        }
        // ファイルの拡張属性（キャッシュのフォルダの印など）。場所と名前ごとに覚える
        func errnoEx(_ vm: VM, _ fn: String, _ e: Int32) throws -> Error {
            let c = try vm.findClass("Landroid/system/ErrnoException;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(Ljava/lang/String;I)V")!, args: [.ref(o), .ref(vm.str(fn)), .int(Int64(e))])
            return JavaThrow(obj: o)
        }
        n(LX, "setxattr(Ljava/lang/String;Ljava/lang/String;[BI)V") { vm, a in
            let p = VFS.norm(try vm.nnS(vm.aR(a, 1)).string), k = try vm.nnS(vm.aR(a, 2)).string
            guard vm.vfs.exists(p) else { throw try errnoEx(vm, "setxattr", 2) }
            let v = (vm.aR(a, 3) as? VMArray).map { arr in (0..<arr.count).map { UInt8(truncatingIfNeeded: arr.p[$0]) } } ?? []
            RealOSState.xattrs[p, default: [:]][k] = v
        }
        n(LX, "getxattr(Ljava/lang/String;Ljava/lang/String;)[B") { vm, a in
            let p = VFS.norm(try vm.nnS(vm.aR(a, 1)).string), k = try vm.nnS(vm.aR(a, 2)).string
            guard vm.vfs.exists(p) else { throw try errnoEx(vm, "getxattr", 2) }
            guard let v = RealOSState.xattrs[p]?[k] else { throw try errnoEx(vm, "getxattr", 61) }   // ENODATA
            let arr = try vm.newArray("[B", v.count)
            for (i, b) in v.enumerated() { arr.p[i] = Int64(Int8(bitPattern: b)) }
            vm.ret(arr)
        }
        n(LX, "removexattr(Ljava/lang/String;Ljava/lang/String;)V") { vm, a in
            let p = VFS.norm(try vm.nnS(vm.aR(a, 1)).string), k = try vm.nnS(vm.aR(a, 2)).string
            guard RealOSState.xattrs[p]?.removeValue(forKey: k) != nil else { throw try errnoEx(vm, "removexattr", 61) }
        }
        n(LX, "listxattr(Ljava/lang/String;)[Ljava/lang/String;") { vm, a in
            let p = VFS.norm(try vm.nnS(vm.aR(a, 1)).string)
            let ks = Array(RealOSState.xattrs[p]?.keys ?? [:].keys).sorted()
            let arr = try vm.newArray("[Ljava/lang/String;", ks.count)
            for (i, k) in ks.enumerated() { arr.r[i] = vm.str(k) }
            vm.ret(arr)
        }
        n(LX, "unsetenv(Ljava/lang/String;)V") { vm, a in VM.androidEnv[try vm.nnS(vm.aR(a, 1)).string] = nil }
        // アプリのデータの置き場（本物ではインストールの時に作られる）
        if VM.realFramework, let pkg = VM.appInfo["package"] { makeAppDirs(pkg) }
        let B = "Landroid/os/Binder;"
        var strictPolicy: Int32 = 0
        var workSource: Int32 = -1
        n(B, "getCallingPid()I") { vm, _ in vm.ret(VM.appPid) }
        n(B, "getCallingUid()I") { vm, _ in vm.ret(VM.appUid) }
        n(B, "isDirectlyHandlingTransactionNative()Z") { vm, _ in vm.ret(false) }
        n(B, "hasExplicitIdentity()Z") { vm, _ in vm.ret(false) }
        n(B, "clearCallingIdentity()J") { vm, _ in vm.ret(Int64(VM.appUid) << 32 | Int64(VM.appPid)) }
        n(B, "restoreCallingIdentity(J)V") { _, _ in }
        n(B, "setThreadStrictModePolicy(I)V") { vm, a in strictPolicy = vm.aI(a, 0) }
        n(B, "getThreadStrictModePolicy()I") { vm, _ in vm.ret(strictPolicy) }
        n(B, "setCallingWorkSourceUid(I)J") { vm, a in let old = workSource; workSource = vm.aI(a, 0); vm.ret(Int64(old)) }
        n(B, "getCallingWorkSourceUid()I") { vm, _ in vm.ret(workSource) }
        n(B, "clearCallingWorkSource()J") { vm, _ in let old = workSource; workSource = -1; vm.ret(Int64(old)) }
        n(B, "restoreCallingWorkSource(J)V") { vm, a in workSource = Int32(truncatingIfNeeded: vm.aJ(a, 0)) }
        n(B, "flushPendingCommands()V") { _, _ in }
        n(B, "blockUntilThreadAvailable()V") { _, _ in }
        n(B, "getNativeBBinderHolder()J") { vm, _ in vm.ret(Int64(1)) }
        n(B, "getNativeFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n(B, "setExtensionNative(Landroid/os/IBinder;)V") { _, _ in }
        n(B, "setGlobalInheritRt(Z)V") { _, _ in }
        n(B, "setInheritRt(Z)V") { _, _ in }
        n(B, "markVintfStability()V") { _, _ in }
        n(B, "forceDowngradeToSystemStability()V") { _, _ in }

        let BI = "Lcom/android/internal/os/BinderInternal;"
        n(BI, "getContextObject()Landroid/os/IBinder;") { vm, _ in
            let c = try vm.findClass("Ldexvm/sys/ServiceManager;"); try vm.ensureInit(c)
            guard let f = c.findField("INSTANCE") else { vm.ret(nil as VMObject?); return }
            vm.ret(f.owner.sr[f.slot])
        }
        // Android 17 は ServiceManagerProxy の中で、もう一度 native から ServiceManager を取る
        n("Landroid/os/ServiceManagerProxy;", "getNativeServiceManager()Landroid/os/IBinder;") { vm, _ in
            let c = try vm.findClass("Ldexvm/sys/ServiceManager;"); try vm.ensureInit(c)
            guard let f = c.findField("INSTANCE") else { vm.ret(nil as VMObject?); return }
            vm.ret(f.owner.sr[f.slot])
        }
        n("Landroid/os/ServiceManager;", "waitForServiceNative(Ljava/lang/String;)Landroid/os/IBinder;") { vm, a in
            let c = try vm.findClass("Ldexvm/sys/ServiceManager;"); try vm.ensureInit(c)
            guard let f = c.findField("INSTANCE"), let sm = f.owner.sr[f.slot] else { vm.ret(nil as VMObject?); return }
            try vm.invokeVirtual(sm, "getService(Ljava/lang/String;)Landroid/os/IBinder;", args: [.ref(vm.aR(a, 0))])
            vm.ret(vm.retR)
        }

        // 何もしなくてよい native（デバッグ・計測など）: 戻り値は 0・false・null、配列は空
        func quiet(_ cls: String, _ sigs: [String]) {
            for sig in sigs {
                let ret = sig[sig.index(after: sig.lastIndex(of: ")")!)...]
                if ret.hasPrefix("[") {
                    let t = String(ret)
                    n(cls, sig) { vm, _ in vm.ret(try vm.newArray(t, 0)) }
                } else if ret.hasPrefix("L") {
                    n(cls, sig) { vm, _ in vm.ret(nil as VMObject?) }
                } else {
                    n(cls, sig) { vm, _ in vm.retP = 0 }
                }
            }
        }
        quiet("Ldalvik/system/VMDebug;", [
            "addApplication(Ljava/lang/String;)V", "allowHiddenApiReflectionFrom(Ljava/lang/Class;)V", "countInstancesOfClass(Ljava/lang/Class;Z)J",
            "dumpReferenceTables()V", "getAllocCount(I)I", "getLoadedClassCount()I", "getMethodTracingMode()I",
            "getRuntimeStatInternal(I)Ljava/lang/String;", "getRuntimeStatsInternal()[Ljava/lang/String;", "getVmFeatureList()[Ljava/lang/String;",
            "isDebuggerConnected()Z", "isDebuggingEnabled()Z", "lastDebuggerActivity()J", "printLoadedClasses(I)V",
            "removeApplication(Ljava/lang/String;)V", "resetAllocCount(I)V", "setAllocTrackerStackDepth(I)V", "setCurrentProcessName(Ljava/lang/String;)V",
            "setUserId(I)V", "setWaitingForDebugger(Z)V", "startAllocCounting()V", "stopAllocCounting()V", "stopMethodTracing()V",
            "suspendAllAndSendVmStart()V", "threadCpuTimeNanos()J"])

        // デバッガー（DDMS）への知らせ: つながっていないので捨てる
        quiet("Lorg/apache/harmony/dalvik/ddmc/DdmServer;", ["nativeSendChunk(I[BII)V"])
        // GPU のドライバの設定（DexVM は GPU のドライバを読まない）。isDebuggable は false
        quiet("Landroid/os/GraphicsEnvironment;", ["hintActivityLaunch()V", "isDebuggable()Z", "nativeGetPersistGraphicsEgl()Ljava/lang/String;",
            "nativeSetAngleInfo(Ljava/lang/String;ZLjava/lang/String;[Ljava/lang/String;)V", "nativeToggleAngleAsSystemDriver(Z)V",
            "setDebugLayers(Ljava/lang/String;)V", "setDebugLayersGLES(Ljava/lang/String;)V",
            "setDriverPathAndSphalLibraries(Ljava/lang/String;Ljava/lang/String;)V", "setGpuStats(Ljava/lang/String;Ljava/lang/String;JJLjava/lang/String;I)V",
            "setInjectLayersPrSetDumpable()Z", "setLayerPaths(Ljava/lang/ClassLoader;Ljava/lang/String;)V"])
        quiet("Lorg/apache/harmony/dalvik/ddmc/DdmVmInternal;", ["setRecentAllocationsTrackingEnabled(Z)V", "setThreadNotifyEnabled(Z)V",
            "getRecentAllocationStatus()Z", "getRecentAllocations()[B", "getStackTraceById(I)[Ljava/lang/StackTraceElement;", "getThreadStats()[B",
            "heapInfoNotify(I)Z", "heapSegmentNotify(IIZ)Z"])

        // EventLog（システムの記録）: 書いたことにする。読むと何も無い
        quiet("Landroid/util/EventLog;", ["readEvents([ILjava/util/Collection;)V", "readEventsOnWrapping([IJLjava/util/Collection;)V",
            "writeEvent(IF)I", "writeEvent(II)I", "writeEvent(IJ)I", "writeEvent(ILjava/lang/String;)I", "writeEvent(I[Ljava/lang/Object;)I"])

        // DebugStore（クラッシュ時の調べ用の記録）: 捨てる
        quiet("Lcom/android/internal/os/DebugStore;", ["beginEventNative(Ljava/lang/String;Ljava/util/List;)J", "endEventNative(JLjava/util/List;)V", "recordEventNative(Ljava/lang/String;Ljava/util/List;)V"])

        // ApplicationSharedMemory（system_server とアプリが共有する小さなメモリ）と、その中の PropertyInvalidatedCache の番号（nonce）の表。
        // プロセスは 1 つなので、メモリの中の表 1 つ（SharedBlock）を番号 0x5000（全体）・0x5100（nonce の表）で指す
        let ASM = "Lcom/android/internal/os/ApplicationSharedMemory;"
        n(ASM, "nativeCreate()I") { vm, _ in vm.ret(Int32(SharedBlock.fd)) }
        n(ASM, "nativeDupAsReadOnly(I)I") { vm, _ in vm.ret(Int32(SharedBlock.fd)) }
        n(ASM, "nativeMap(IZ)J") { vm, _ in vm.ret(SharedBlock.ptr) }
        n(ASM, "nativeUnmap(J)V") { _, _ in }
        n(ASM, "nativeInit(J)V") { _, _ in }
        n(ASM, "nativeGetSystemNonceBlock(J)J") { vm, _ in vm.ret(SharedBlock.noncePtr) }
        n(ASM, "nativeGetCurrentAnimatorScale(J)F") { vm, _ in vm.ret(SharedBlock.animatorScale) }
        n(ASM, "nativeSetCurrentAnimatorScale(JF)V") { vm, a in SharedBlock.animatorScale = Float(bitPattern: UInt32(truncatingIfNeeded: vm.p[a + 2])) }
        n(ASM, "nativeGetIsDeviceUpgrading(J)I") { vm, _ in vm.ret(Int32(SharedBlock.upgrading)) }
        n(ASM, "nativeSetIsDeviceUpgrading(JZ)V") { vm, a in SharedBlock.upgrading = vm.aI(a, 2) != 0 ? 1 : 0 }
        n(ASM, "nativeGetLatestNetworkTimeUnixEpochMillisAtZeroElapsedRealtimeMillis(J)J") { vm, _ in vm.ret(SharedBlock.netTime) }
        n(ASM, "nativeSetLatestNetworkTimeUnixEpochMillisAtZeroElapsedRealtimeMillis(JJ)V") { vm, a in SharedBlock.netTime = vm.aJ(a, 2) }
        n(ASM, "nativeReadSystemFeaturesCache(J)[I") { vm, _ in vm.ret(try vm.intArray(SharedBlock.features)) }
        n(ASM, "nativeWriteSystemFeaturesCache(J[I)V") { vm, a in SharedBlock.features = vm.int32s(vm.aR(a, 2)) }
        let PIC = "Landroid/app/PropertyInvalidatedCache;"
        n(PIC, "nativeGetMaxNonce(J)I") { vm, _ in vm.ret(Int32(SharedBlock.nonces.count)) }
        n(PIC, "nativeGetNonce(JI)J") { vm, a in
            let i = Int(vm.aI(a, 2)); vm.ret(i >= 0 && i < SharedBlock.nonces.count ? SharedBlock.nonces[i] : 0)
        }
        n(PIC, "nativeSetNonce(JIJ)Z") { vm, a in
            let i = Int(vm.aI(a, 2)); guard i >= 0 && i < SharedBlock.nonces.count else { vm.ret(false); return }
            SharedBlock.nonces[i] = vm.aJ(a, 3); vm.ret(true)
        }
        n(PIC, "nativeGetMaxByte(J)I") { vm, _ in vm.ret(Int32(SharedBlock.byteBlockMax)) }
        n(PIC, "nativeGetByteBlockHash(J)I") { vm, _ in vm.ret(SharedBlock.byteHash) }
        n(PIC, "nativeGetByteBlock(JI[B)I") { vm, a in
            // 頼まれた hash と同じなら中身を写して長さを返す（違えば -1）
            guard vm.aI(a, 2) == SharedBlock.byteHash, let out = vm.aR(a, 3) as? VMArray else { vm.ret(Int32(-1)); return }
            let k = min(out.count, SharedBlock.bytes.count)
            for i in 0..<k { out.p[i] = Int64(Int8(bitPattern: SharedBlock.bytes[i])) }
            vm.ret(Int32(SharedBlock.bytes.count))
        }
        n(PIC, "nativeSetByteBlock(JI[B)V") { vm, a in
            SharedBlock.byteHash = vm.aI(a, 2)
            SharedBlock.bytes = ((vm.aR(a, 3) as? VMArray)?.p ?? []).prefix(SharedBlock.byteBlockMax).map { UInt8(truncatingIfNeeded: $0) }
        }

        // ICU の C++ 側（ICU4C）の native。表示名は同じデータを使う本物の ICU4J（Java）で求める
        let LN = "Lcom/android/icu/util/LocaleNative;"
        n(LN, "setDefaultNative(Ljava/lang/String;)V") { _, _ in }
        for (m, j) in [("getDisplayCountryNative", "getDisplayCountry"), ("getDisplayLanguageNative", "getDisplayLanguage"),
                       ("getDisplayScriptNative", "getDisplayScript"), ("getDisplayVariantNative", "getDisplayVariant")] {
            n(LN, "\(m)(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, a in
                let U = try vm.findClass("Landroid/icu/util/ULocale;"); try vm.ensureInit(U)
                let f = U.findMethod("forLanguageTag(Ljava/lang/String;)Landroid/icu/util/ULocale;")!
                _ = try vm.invoke(f, args: [.ref(vm.aR(a, 0))]); let target = vm.retR
                _ = try vm.invoke(f, args: [.ref(vm.aR(a, 1))]); let disp = vm.retR
                guard let t = target else { vm.ret(""); return }
                try vm.invokeVirtual(t, "\(j)(Landroid/icu/util/ULocale;)Ljava/lang/String;", args: [.ref(disp)])
            }
        }
        let CM = "Lcom/android/icu/util/CaseMapperNative;"
        n(CM, "toLowerCase(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, a in vm.ret((try vm.toJavaString(vm.aR(a, 0))).lowercased()) }
        n(CM, "toUpperCase(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, a in vm.ret((try vm.toJavaString(vm.aR(a, 0))).uppercased()) }
        let IM = "Lcom/android/icu/util/Icu4cMetadata;"
        n(IM, "getIcuVersion()Ljava/lang/String;") { vm, _ in vm.ret("78.1") }
        n(IM, "getCldrVersion()Ljava/lang/String;") { vm, _ in vm.ret("48") }
        n(IM, "getUnicodeVersion()Ljava/lang/String;") { vm, _ in vm.ret("17.0") }
        n(IM, "getTzdbVersion()Ljava/lang/String;") { vm, _ in vm.ret("2025b") }
        quiet("Lcom/android/icu/util/UResourceBundleNative;", ["cacheTimeZoneBundles()V"])
        quiet("Lcom/android/i18n/util/ATrace;", ["nativeTraceBegin(Ljava/lang/String;)V", "nativeTraceEnd()V"])
        // ActivityThread: 使い終わった GPU・字の資源を捨てる（本物は hwui の掃除。GPU は無いので何もしない）
        quiet("Landroid/app/ActivityThread;", ["nPurgePendingResources()V", "nInitZygoteChildHeapProfiling()V"])
        // デバッグ版のアプリだけが聞く（本物は古いネイティブのライブラリの警告。DexVM は .so を読まないので無し）
        quiet("Landroid/app/Activity;", ["getDlWarning()Ljava/lang/String;"])

        // dexvm.sys.Sys（にせのシステムの Java とのつなぎ）
        let SYS = "Ldexvm/sys/Sys;"
        // 動画・音: sysjar の android.media.DexvmMedia → ページの media.js（前のモードの Host.media と同じ番号）
        n(SYS, "media(II[BIIJI)I") { vm, a in
            let op = vm.aI(a, 0), id = vm.aI(a, 1)
            let arr = vm.aR(a, 2) as? VMArray
            let off = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            let x = vm.aJ(a, 5), b = vm.aI(a, 7)
            guard let hook = vm.mediaHook else { vm.ret(Int32(-1)); return }
            var buf = [UInt8](repeating: 0, count: max(0, len))
            let ok = arr != nil && len > 0 && off >= 0 && off + len <= arr!.p.count
            if ok, let arr { for i in 0..<len { buf[i] = UInt8(truncatingIfNeeded: arr.p[off + i]) } }
            // ページの返事を待つ間は鍵を放す（ほかの Java のスレッドは動ける）
            let r = vm.withoutGIL { hook(op, id, &buf, Double(x), b) }
            if ok, let arr { for i in 0..<len { arr.p[off + i] = Int64(Int8(bitPattern: buf[i])) } }
            vm.ret(r)
        }
        // Surface → 層の番号（動画を描く先）。無ければ 0
        n(SYS, "surfaceLayer(Landroid/view/Surface;)I") { vm, a in
            guard let s = vm.aR(a, 0), let f = s.cls.findField("mNativeObject"), let ss = RealGfx.handles[s.fp[f.slot]] as? SSurface, let l = ss.layer else { vm.ret(Int32(0)); return }
            vm.ret(l.layerId)
        }
        n(SYS, "make(Ljava/lang/String;)Ljava/lang/Object;") { vm, a in
            let name = try vm.toJavaString(vm.aR(a, 0))
            let c = try vm.findClass("L" + String(name.map { $0 == "." ? "/" : $0 }) + ";")
            try vm.ensureInit(c)
            let o = vm.newObject(c)
            guard let ctor = c.findMethod("<init>()V") else { throw try vm.makeThrow("Ljava/lang/InstantiationException;", name) }
            try vm.invoke(ctor, args: [.ref(o)])
            vm.ret(o)
        }
        // 暗号の乱数（SystemRandomNumberGenerator = 端末の乱数。Linux は getrandom、WASI は random_get、iPad は arc4random）
        n(SYS, "randomBytes([B)V") { vm, a in
            guard let arr = vm.aR(a, 0) as? VMArray else { return }
            var g = SystemRandomNumberGenerator()
            for i in 0..<arr.count { arr.p[i] = Int64(Int8(truncatingIfNeeded: g.next() as UInt8)) }
        }
        n(SYS, "log(Ljava/lang/String;)V") { vm, a in vm.log("[sys] " + (try vm.toJavaString(vm.aR(a, 0)))) }
        n(SYS, "app(Ljava/lang/String;)Ljava/lang/String;") { vm, a in
            let key = try vm.toJavaString(vm.aR(a, 0))
            // "threads": OS のスレッドがあるか（WebView の JS→Java 呼び出しを本物と同じく別スレッドで受けるかどうか）
            if key == "threads" { vm.ret(vm.sched != nil ? vm.str("1") : nil); return }
            vm.ret(VM.appInfo[key].map { vm.str($0) })
        }

        // MessageQueue: スレッドは 1 本。待つ時間があれば時計を進める。いつまでも待つ（-1）なら LooperIdle で Looper.loop を抜ける
        let MQ = "Landroid/os/MessageQueue;"
        // 本物の android_os_MessageQueue.cpp（NativeMessageQueue + Looper の epoll）の代わり: 起こす印と、待っているかの印
        n(MQ, "nativeInit()J") { vm, _ in vm.ret(RealGfx.newHandle(SLooper(vm.curThread))) }
        n(MQ, "nativeDestroy(J)V") { _, _ in }
        n(MQ, "nativeWake(J)V") { vm, a in (RealGfx.handles[vm.aJ(a, 0)] as? SLooper)?.wake = true }
        n(MQ, "nativeIsPolling(J)Z") { vm, a in vm.ret((RealGfx.handles[vm.aJ(a, 0)] as? SLooper)?.polling ?? false) }
        n(MQ, "nativeSetFileDescriptorEvents(JII)V") { _, _ in }
        n(MQ, "nativeSetSkipEpollWaitForZeroTimeout(J)V") { _, _ in }
        n(MQ, "nativePollOnce(JI)V") { vm, a in
            var t = vm.aI(a, 3)
            if vm.sched != nil, let l = RealGfx.handles[vm.aJ(a, 1)] as? SLooper {
                // OS のスレッドがある時: 本当に待つ（ほかのスレッドが nativeWake するか、時間が来るか、画面の合図が来るまで）
                let q = vm.aJ(a, 1)
                if l.wake { l.wake = false; return }
                if try vm.dispatchPendingVsync(queue: q) { return }
                // 入力（本物も Looper の待ちの中で、入力の fd の知らせとして受ける）
                var inputDue: Int64? = nil
                if l.thread === vm.sched?.all.first, let h = vm.inputPollHook {
                    let before = vm.executed
                    inputDue = try h()
                    if vm.executed != before { return }
                }
                if t == 0 { return }
                if let c = vm.classes[MQ], let f = c.fields["INDEFINITE_TIMEOUT_MS"], f.isStatic, t >= Int32(truncatingIfNeeded: c.sp[f.slot]) { t = -1 }
                let now = vm.javaNanos()
                var deadline: Int64? = t < 0 ? nil : now + Int64(t) * 1_000_000
                if let v = RealSurface.nextVsync(queue: q) { deadline = min(deadline ?? v, v) }
                if let d = inputDue { deadline = min(deadline ?? d, d) }
                l.polling = true
                let reason = try vm.blockCurrent(deadline: deadline, idleWakes: l.thread === vm.sched?.all.first) { l.wake }
                l.polling = false
                l.wake = false
                if try vm.dispatchPendingVsync(queue: q) { return }
                if reason == .idle && vm.virtualTime { throw LooperIdle(timeoutMillis: t) }
                return
            }
            // 裏のスレッドの Looper（HandlerThread など）: 主の仕事（vsync・ほかのスレッド）はここでは動かさない。
            // 待つことになったら、スレッド 1 本では待てないので、そのスレッドはここで終わり（仮のやり方）
            if !vm.threadStack.isEmpty {
                if t == 0 { return }
                throw ThreadBlocked()
            }
            // 画面の更新の合図（vsync）を待っている受け手がいれば、ここで配る（本物も Looper の待ちの中で fd の知らせとして受ける）
            // 合図は 60Hz の区切り（dueAt）が来たものだけ配る。まだなら、その時刻まで待つ
            let q = vm.aJ(a, 1)
            if t != 0, try vm.dispatchPendingVsync(queue: q) { return }
            if t == 0 { return }
            // 暇なので、start() されたスレッドを動かす
            if try vm.runOneRealThread() { return }
            // 新しい MessageQueue（DeliQueue）は「ずっと待つ」を -1 でなく INDEFINITE_TIMEOUT_MS（約 1 週間）で言う
            if let c = vm.classes[MQ], let f = c.fields["INDEFINITE_TIMEOUT_MS"], f.isStatic, t >= Int32(truncatingIfNeeded: c.sp[f.slot]) { t = -1 }
            if let v = RealSurface.nextVsync(queue: q) {
                let ms = Int32(clamping: max(0, (v - vm.javaNanos() + 999_999) / 1_000_000))
                t = t < 0 ? ms : min(t, ms)
            }
            if t < 0 || vm.looperStopOnWait { throw LooperIdle(timeoutMillis: t) }
            vm.skipTime(nanos: Int64(t) * 1_000_000)
        }

        n(BI, "disableBackgroundScheduling(Z)V") { _, _ in }
        n(BI, "setMaxThreads(I)V") { _, _ in }
        n(BI, "handleGc()V") { _, _ in }
        // statsd（端末の統計の係）は無いので、送る記録は捨てる（本物も statsd が無ければ書けずに捨てる）
        n("Landroid/util/StatsLog;", "writeImpl([BII)V") { _, _ in }
        n(BI, "joinThreadPool()V") { _, _ in }
        n(BI, "nGetBinderProxyCount(I)I") { vm, _ in vm.ret(Int32(0)) }
        n(BI, "nSetBinderProxyCountEnabled(Z)V") { _, _ in }
        n(BI, "nSetBinderProxyCountWatermarks(III)V") { _, _ in }

        // SystemProperties
        let SP = "Landroid/os/SystemProperties;"
        var propHandles: [String] = []
        func prop(_ vm: VM, _ o: VMObject?) throws -> String? {
            guard let o = o else { return nil }
            return VM.systemProperties[try vm.toJavaString(o)]
        }
        n(SP, "native_get(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, a in
            if let v = try prop(vm, vm.aR(a, 0)) { vm.ret(v) } else { vm.ret(vm.aR(a, 1)) }
        }
        n(SP, "native_get_int(Ljava/lang/String;I)I") { vm, a in vm.ret(try prop(vm, vm.aR(a, 0)).flatMap { Int32($0) } ?? vm.aI(a, 1)) }
        n(SP, "native_get_long(Ljava/lang/String;J)J") { vm, a in vm.ret(try prop(vm, vm.aR(a, 0)).flatMap { Int64($0) } ?? vm.aJ(a, 1)) }
        func parseBool(_ s: String?, _ def: Bool) -> Bool {
            switch s { case "1", "y", "yes", "on", "true": return true; case "0", "n", "no", "off", "false": return false; default: return def }
        }
        n(SP, "native_get_boolean(Ljava/lang/String;Z)Z") { vm, a in vm.ret(parseBool(try prop(vm, vm.aR(a, 0)), vm.aI(a, 1) != 0)) }
        n(SP, "native_find(Ljava/lang/String;)J") { vm, a in
            let k = try vm.toJavaString(vm.aR(a, 0))
            if VM.systemProperties[k] == nil { vm.ret(Int64(0)); return }
            if let i = propHandles.firstIndex(of: k) { vm.ret(Int64(i + 1)) } else { propHandles.append(k); vm.ret(Int64(propHandles.count)) }
        }
        func byHandle(_ h: Int64) -> String? { h > 0 && Int(h) <= propHandles.count ? VM.systemProperties[propHandles[Int(h) - 1]] : nil }
        n(SP, "native_get(J)Ljava/lang/String;") { vm, a in vm.ret(byHandle(vm.aJ(a, 0)) ?? "") }
        n(SP, "native_get_int(JI)I") { vm, a in vm.ret(byHandle(vm.aJ(a, 0)).flatMap { Int32($0) } ?? vm.aI(a, 2)) }
        n(SP, "native_get_long(JJ)J") { vm, a in vm.ret(byHandle(vm.aJ(a, 0)).flatMap { Int64($0) } ?? vm.aJ(a, 2)) }
        n(SP, "native_get_boolean(JZ)Z") { vm, a in vm.ret(parseBool(byHandle(vm.aJ(a, 0)), vm.aI(a, 2) != 0)) }
        n(SP, "native_set(Ljava/lang/String;Ljava/lang/String;)V") { vm, a in
            let k = try vm.toJavaString(vm.aR(a, 0))
            VM.systemProperties[k] = vm.aR(a, 1) == nil ? "" : try vm.toJavaString(vm.aR(a, 1))
        }
        n(SP, "native_add_change_callback()V") { _, _ in }
        n(SP, "native_report_sysprop_change()V") { _, _ in }

        // Trace: 記録しない
        let T = "Landroid/os/Trace;"
        n(T, "nativeIsTagEnabled(J)Z") { vm, _ in vm.ret(false) }
        for k in ["nativeAsyncTraceBegin(JLjava/lang/String;I)V", "nativeAsyncTraceEnd(JLjava/lang/String;I)V",
                  "nativeAsyncTraceForTrackBegin(JLjava/lang/String;Ljava/lang/String;I)V", "nativeAsyncTraceForTrackEnd(JLjava/lang/String;I)V",
                  "nativeInstant(JLjava/lang/String;)V", "nativeInstantForTrack(JLjava/lang/String;Ljava/lang/String;)V",
                  "nativeSetAppTracingAllowed(Z)V", "nativeSetTracingEnabled(Z)V", "nativeTraceBegin(JLjava/lang/String;)V",
                  "nativeTraceCounter(JLjava/lang/String;J)V", "nativeTraceEnd(J)V"] {
            n(T, k) { _, _ in }
        }

        // Log: 本物の logcat の代わりにページのログへ
        let L = "Landroid/util/Log;"
        n(L, "println_native(IILjava/lang/String;Ljava/lang/String;)I") { vm, a in
            let lv = ["V", "V", "V", "D", "I", "W", "E", "A"][min(7, max(0, Int(vm.aI(a, 1))))]
            let tag = vm.aR(a, 2) == nil ? "" : try vm.toJavaString(vm.aR(a, 2))
            let msg = try vm.toJavaString(vm.aR(a, 3))
            vm.output("[Log.\(lv)] \(tag): \(msg)\n")
            vm.ret(Int32(msg.utf8.count))
        }
        n(L, "isLoggable(Ljava/lang/String;I)Z") { vm, a in vm.ret(vm.aI(a, 1) >= 4) }   // INFO 以上
        n(L, "logger_entry_max_payload_native()I") { vm, _ in vm.ret(Int32(4068)) }

        // SystemClock: Java の時計（clockSkew 込み）
        let SC = "Landroid/os/SystemClock;"
        n(SC, "uptimeMillis()J") { vm, _ in vm.ret(vm.javaNanos() / 1_000_000) }
        n(SC, "uptimeNanos()J") { vm, _ in vm.ret(vm.javaNanos()) }
        n(SC, "elapsedRealtime()J") { vm, _ in vm.ret(vm.javaNanos() / 1_000_000) }
        n(SC, "elapsedRealtimeNanos()J") { vm, _ in vm.ret(vm.javaNanos()) }
        n(SC, "currentThreadTimeMillis()J") { vm, _ in vm.ret(vm.nanoTime() / 1_000_000) }
        n(SC, "currentThreadTimeMicro()J") { vm, _ in vm.ret(vm.nanoTime() / 1_000) }
        n(SC, "currentTimeMicro()J") { vm, _ in vm.ret((vm.wallMillis?() ?? vm.javaNanos() / 1_000_000) * 1000) }

        // Process: 自分だけ
        let PR = "Landroid/os/Process;"
        n(PR, "getUidForName(Ljava/lang/String;)I") { vm, _ in vm.ret(Int32(-1)) }
        n(PR, "getGidForName(Ljava/lang/String;)I") { vm, _ in vm.ret(Int32(-1)) }
        // nice を覚える（-4 の画面・-16 の音などは、DexVM の鍵を先に取る）
        n(PR, "setThreadPriorityNative(II)V") { vm, a in
            let tid = vm.aI(a, 0), nice = max(-20, min(19, vm.aI(a, 1)))
            if let t = vm.threadByTid(tid) ?? (tid == 0 ? vm.curThread : nil) {
                if t.nice != nice && nice <= -4 && t.id != 1 { vm.log("[sys] スレッド \(t.name) を優先（nice \(nice)）") }
                t.nice = nice
            }
        }
        n(PR, "getThreadPriority(I)I") { vm, a in vm.ret(vm.threadByTid(vm.aI(a, 0))?.nice ?? 0) }
        n(PR, "getThreadScheduler(I)I") { vm, _ in vm.ret(Int32(0)) }
        n(PR, "setThreadScheduler(III)V") { _, _ in }
        n(PR, "setThreadGroup(II)V") { _, _ in }
        n(PR, "setThreadGroupAndCpuset(II)V") { _, _ in }
        n(PR, "setProcessGroup(II)V") { _, _ in }
        n(PR, "getProcessGroup(I)I") { vm, _ in vm.ret(Int32(0)) }
        n(PR, "setArgV0Native(Ljava/lang/String;)V") { _, _ in }
        n(PR, "getElapsedCpuTime()J") { vm, _ in vm.ret(vm.nanoTime() / 1_000_000) }
        n(PR, "getTotalMemory()J") { vm, _ in vm.ret(Int64(4) << 30) }
        n(PR, "getFreeMemory()J") { vm, _ in vm.ret(Int64(2) << 30) }
        n(PR, "getMemAvailable()J") { vm, _ in vm.ret(Int64(2) << 30) }
        n(PR, "getMemFree()J") { vm, _ in vm.ret(Int64(1) << 30) }
        n(PR, "getExclusiveCores()[I") { vm, _ in vm.ret(try vm.newArray("[I", 0)) }

        // Debug: メモリの数は分からないので 0
        let D = "Landroid/os/Debug;"
        for k in ["getNativeHeapSize()J", "getNativeHeapAllocatedSize()J", "getNativeHeapFreeSize()J", "getPss()J", "getRss()J"] {
            n(D, k) { vm, _ in vm.ret(Int64(0)) }
        }
        for k in ["getBinderSentTransactions()I", "getBinderReceivedTransactions()I", "getBinderLocalObjectCount()I",
                  "getBinderProxyObjectCount()I", "getBinderDeathObjectCount()I"] {
            n(D, k) { vm, _ in vm.ret(Int32(0)) }
        }
        n(D, "isVmapStack()Z") { vm, _ in vm.ret(false) }
        n(D, "getMemoryInfo(Landroid/os/Debug$MemoryInfo;)V") { _, _ in }
    }
}

/// system_server とアプリが共有するメモリ（ApplicationSharedMemory）の代わり。プロセスが 1 つなので、ただの入れ物
enum SharedBlock {
    static let fd = 77
    static let ptr: Int64 = 0x5000
    static let noncePtr: Int64 = 0x5100
    nonisolated(unsafe) static var animatorScale: Float = 1
    nonisolated(unsafe) static var upgrading = 0
    nonisolated(unsafe) static var netTime: Int64 = 0
    nonisolated(unsafe) static var features: [Int32] = []
    // 本物の nonce の表は 512 個（ApplicationSharedMemory の SystemPropertyNonce の大きさ）
    nonisolated(unsafe) static var nonces = [Int64](repeating: 0, count: 512)
    static let byteBlockMax = 8192
    nonisolated(unsafe) static var bytes: [UInt8] = []
    nonisolated(unsafe) static var byteHash: Int32 = 0
}

enum RealOSState {
    nonisolated(unsafe) static var xattrs: [String: [String: [UInt8]]] = [:]
}

/// MessageQueue の native の側（本物の NativeMessageQueue）
final class SLooper {
    let thread: JThread?
    var wake = false
    var polling = false
    init(_ t: JThread?) { thread = t }
}

extension VM {
    /// 主の Looper をもう一度回す（ページ: LooperIdle で一度抜けたあと、時間が来た時や画面の合図・タッチのあと）
    public func runMainLooperAgain() throws {
        let c = try findClass("Landroid/os/Looper;")
        try ensureInit(c)
        guard let gm = c.findMethod("getMainLooper()Landroid/os/Looper;"), let loop = c.findMethod("loop()V") else { return }
        try invoke(gm, args: [])
        // 抜けた時の印（mInLoop）を戻す。残っていると「Loop again …」の警告が出る
        if let l = retR { setFld(l, "mInLoop", 0) }
        try invoke(loop, args: [])
    }
}

extension VM {
    /// APK の AndroidManifest.xml の package（本物モードでページが動かすアプリを決める）
    public static func manifestPackage(_ apk: [UInt8]) -> String? {
        guard let z = try? ApkFile(apk), let m = try? z.read("AndroidManifest.xml"), let x = try? BinaryXml.parse(m) else { return nil }
        if case .string(let p)? = x.attr("package") { return p }
        return nil
    }
}

extension VM {
    /// アプリのデータの置き場を作る（本物ではインストールの時に作られる）。パッケージ名が後から分かる時（iPad）にも呼ぶ
    public func makeAppDirs(_ pkg: String) {
        for d in ["/data/user/0/" + pkg, "/data/user_de/0/" + pkg, "/data/misc/profiles/cur/0/" + pkg] { vfs.mkdirs(d) }
        if vfs.hostPkg == nil, let hc = hostCall {
            let h = HostFS(hc)
            if vfs.attachHost(h, pkg: pkg) {
                let n = vfs.files.onHost.count
                log("[file] アプリのデータは iPad の「DexVM アプリのデータ/\(pkg)」、共有ストレージは「DexVM ダウンロード」に置きます（前からあったファイル \(n) 個）")
                SQLiteHost.install(self)
            } else {
                log("[file] iPad の側にファイルを置けないので、アプリのデータはメモリだけに置きます（閉じると消えます）")
            }
        }
    }
}
