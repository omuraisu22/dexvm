// RealAssets.swift — 本物の framework.jar の AssetManager・ApkAssets・XmlBlock・StringBlock の native（本物では libandroid_runtime の android_content_AssetManager.cpp など）。
// 中身は AndroidFW.swift（libandroidfw にあたるもの）。番号（ポインタ）は FWNative の表で持つ。

enum FWNative {
    static var next: Int64 = 0x1000
    static func id() -> Int64 { next += 8; return next }
    static var apk: [Int64: FWApkAssets] = [:]
    static var am: [Int64: FWAssetManager] = [:]
    static var theme: [Int64: FWTheme] = [:]
    static var xml: [Int64: FWXmlTree] = [:]
    static var parser: [Int64: FWXmlParser] = [:]
    static var pool: [Int64: FWStringPool] = [:]
    static var asset: [Int64: (data: [UInt8], pos: Int)] = [:]
    static var apkPool: [ObjectIdentifier: Int64] = [:]
    static var xmlPool: [Int64: Int64] = [:]   // XmlBlock の番号 → 文字の表の番号
    /// VMRuntime.addressOf の番号 → 配列（TypedArray の mData・mIndices）
    static var arrays: [Int64: VMArray] = [:]
    static var arrayAddr: [ObjectIdentifier: Int64] = [:]
    static var nextAddr: Int64 = 0x7000_0000_0000
    static func addressOf(_ a: VMArray) -> Int64 {
        let k = ObjectIdentifier(a)
        if let v = arrayAddr[k] { return v }
        let v = NativeMem.addressOf(a)
        arrayAddr[k] = v; arrays[v] = a
        return v
    }
}

extension VM {
    /// 本物の端末のファイル（/system/framework/framework-res.apk など）を読む。dexrun・ページが差し替える
    /// 本物の Android 17 の framework.jar で動かす（VM を作る前に決める）
    nonisolated(unsafe) public static var realFramework = false
    nonisolated(unsafe) public static var systemFileLoader: ((String) -> [UInt8]?)? = nil
    /// 端末のファイルの一部（場所・長さ）を読む。使えない時（古いアプリ）は nil を返す
    nonisolated(unsafe) public static var systemFileRange: ((String, Int, Int) -> [UInt8]?)? = nil

    /// 端末のファイルの大きさ（フォルダの中身の一覧から）
    func systemFileSize(_ path: String) -> Int? {
        guard let slash = path.lastIndex(of: "/") else { return nil }
        let dir = String(path[..<slash]), name = String(path[path.index(after: slash)...])
        return VM.systemDirList?(dir).first(where: { $0.0 == name })?.1
    }

    nonisolated(unsafe) static var lazyApkLogged = false
    nonisolated(unsafe) static var rangedApkLogged = Set<String>()

    func readSystemFile(_ path: String) -> [UInt8]? {
        if let f = VM.systemFileLoader, let d = f(path) { return d }
        return vfs.files[path]
    }

    // フィールドの読み書き（名前で）
    func fldJ(_ o: VMObject, _ name: String) -> Int64 { o.cls.findField(name).map { o.fp[$0.slot] } ?? 0 }
    func fldR(_ o: VMObject, _ name: String) -> VMObject? { o.cls.findField(name).flatMap { o.fr[$0.slot] } }
    func setFld(_ o: VMObject, _ name: String, _ v: Int64) { if let f = o.cls.findField(name) { o.fp[f.slot] = v } }
    func setFldR(_ o: VMObject, _ name: String, _ v: VMObject?) { if let f = o.cls.findField(name) { o.fr[f.slot] = v } }

    func intArray(_ v: [Int32]) throws -> VMArray {
        let a = try newArray("[I", v.count)
        for i in 0..<v.count { a.p[i] = Int64(v[i]) }
        return a
    }
    func int32s(_ o: VMObject?) -> [Int32] { (o as? VMArray)?.p.map { Int32(truncatingIfNeeded: $0) } ?? [] }

    /// TypedValue に書く（CopyValue）
    func copyTypedValue(_ tv: VMObject, _ r: FWResolved) {
        setFld(tv, "type", Int64(r.value.type))
        setFld(tv, "data", Int64(Int32(bitPattern: r.value.data)))
        setFldR(tv, "string", nil)
        setFld(tv, "assetCookie", Int64(r.cookie >= 0 ? r.cookie + 1 : -1))
        setFld(tv, "resourceId", Int64(Int32(bitPattern: r.resid)))
        setFld(tv, "changingConfigurations", Int64(Int32(bitPattern: r.typeSpecFlags)))
        setFld(tv, "density", Int64(r.config.density))
    }

    /// 本物の端末のファイルで、Java から開くもの（ICU のデータ・フォントの設定）を VFS に置く
    static let mountedSystemFiles = ["/apex/com.android.i18n/etc/icu/icudt78l.dat", "/system/etc/fonts.xml", "/system/etc/font_fallback.xml"]
    /// 中のファイルを全部置くフォルダ（フォント）
    static let mountedSystemDirs = ["/system/fonts", "/system/etc/compatconfig",
                                    // 信頼する証明書（https の証明書を Java で確かめる時。中身は使う時に読む）
                                    "/system/etc/security/cacerts",
                                    // タイムゾーンの表（ICU の zoneinfo64.res など・libcore の tzdata）
                                    "/apex/com.android.tzdata/etc/tz", "/apex/com.android.tzdata/etc/tz/versioned/10",
                                    "/apex/com.android.tzdata/etc/tz/versioned/10/icu"]
    /// 中のファイル（security.properties など）を getResource で読む jar（本物は BOOTCLASSPATH 全部。大きい framework.jar は開き直さない）
    static let bootResourceJars = ["/apex/com.android.art/javalib/core-oj.jar", "/apex/com.android.art/javalib/core-libart.jar",
                                   "/apex/com.android.art/javalib/bouncycastle.jar", "/apex/com.android.art/javalib/apache-xml.jar"]
    /// 端末のフォルダの中身（名前と大きさ）。dexrun・ページが差し替える
    nonisolated(unsafe) public static var systemDirList: ((String) -> [(String, Int)])? = nil

    func installRealAssets() {
        // 中身は使う時に読む（大きさだけ先に）
        for p in VM.realFramework ? VM.mountedSystemFiles : [] {
            // 大きさだけ見て中身は捨てる（ICU の表は 30MB あり、ここで持つと map した分と 2 つになる）
            // 大きさはフォルダの一覧から（無ければ読んで数える。ICU の表は 30MB あるので、なるべく読まない）
            if let n = systemFileSize(p) ?? VM.systemFileLoader?(p)?.count { vfs.mountLazy(p, size: n) { VM.systemFileLoader?(p) } }
        }
        for dir in VM.realFramework ? VM.mountedSystemDirs : [] {
            for (name, size) in VM.systemDirList?(dir) ?? [] {
                let p = dir + "/" + name
                vfs.mountLazy(p, size: size) { VM.systemFileLoader?(p) }
            }
        }
        if VM.realFramework {
            let dir = "/apex/com.android.art/javalib"
            for (name, size) in VM.systemDirList?(dir) ?? [] where VM.bootResourceJars.contains(dir + "/" + name) {
                let p = dir + "/" + name
                vfs.mountLazy(p, size: size) { VM.systemFileLoader?(p) }
            }
        }
        func n(_ cls: String, _ sig: String, _ f: @escaping NativeFn) { natives["Landroid/content/res/\(cls);", default: [:]][sig] = f }
        let jc: (Int) -> Int32 = { $0 >= 0 ? Int32($0 + 1) : -1 }

        func amOf(_ vm: VM, _ a: Int, _ i: Int) throws -> FWAssetManager {
            guard let m = FWNative.am[vm.aJ(a, i)] else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "AssetManager がありません") }
            return m
        }
        func themeOf(_ vm: VM, _ a: Int, _ i: Int) throws -> FWTheme {
            guard let t = FWNative.theme[vm.aJ(a, i)] else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "Theme がありません") }
            return t
        }
        func parserOf(_ vm: VM, _ a: Int, _ i: Int) -> FWXmlParser? { FWNative.parser[vm.aJ(a, i)] }
        func jstr(_ vm: VM, _ a: Int, _ i: Int) throws -> String? { try vm.aR(a, i).map { try vm.toJavaString($0) } }

        // MARK: ApkAssets
        func loadApk(_ vm: VM, _ path: String, _ flags: Int32) throws -> Int64 {
            // 大きな端末の APK（framework-res.apk）は、目次と resources.arsc だけ読み、ほかは開いた時に読む
            if let rd = VM.systemFileRange, path.hasPrefix("/system/") || path.hasPrefix("/apex/"),
               let size = vm.systemFileSize(path), size >= 4 << 20, let probe = rd(path, size - 22, 22), probe.count == 22,
               let a = try? FWApkAssets(path: path, size: size, reader: { rd(path, $0, $1) }, isSystem: flags & 1 != 0) {
                if !VM.lazyApkLogged { VM.lazyApkLogged = true; vm.log("[mem] \(path.split(separator: "/").last ?? "") は使う所だけ読みます（全部で \(size >> 20) MB）") }
                let id = FWNative.id(); FWNative.apk[id] = a
                return id
            }
            // アプリの APK が iPad の側にある時も、目次と resources.arsc だけ読む
            if let (size, rd) = vm.vfs.files.ranged(VFS.norm(path)),
               let a = try? FWApkAssets(path: path, size: size, reader: rd, isSystem: flags & 1 != 0) {
                if VM.rangedApkLogged.insert(path).inserted { vm.log("[mem] \(path.split(separator: "/").last ?? "") は iPad の側に置き、使う所だけ読みます（全部で \(size >> 20) MB）") }
                let id = FWNative.id(); FWNative.apk[id] = a
                return id
            }
            guard let bytes = vm.readSystemFile(path) else { throw try vm.makeThrow("Ljava/io/IOException;", "Failed to load asset path \(path)") }
            let a = try FWApkAssets(path: path, bytes: bytes, isSystem: flags & 1 != 0)
            let id = FWNative.id(); FWNative.apk[id] = a
            return id
        }
        n("ApkAssets", "nativeLoad(ILjava/lang/String;ILandroid/content/res/loader/AssetsProvider;)J") { vm, a in
            vm.ret(try loadApk(vm, try jstr(vm, a, 1) ?? "", vm.aI(a, 2)))
        }
        n("ApkAssets", "nativeLoadEmpty(ILandroid/content/res/loader/AssetsProvider;)J") { vm, _ in
            let id = FWNative.id(); FWNative.apk[id] = FWApkAssets(emptyPath: "empty"); vm.ret(id)
        }
        n("ApkAssets", "nativeLoadFd(ILjava/io/FileDescriptor;Ljava/lang/String;ILandroid/content/res/loader/AssetsProvider;)J") { vm, a in
            vm.ret(try loadApk(vm, try jstr(vm, a, 2) ?? "", vm.aI(a, 3)))
        }
        n("ApkAssets", "nativeLoadFdOffsets(ILjava/io/FileDescriptor;Ljava/lang/String;JJILandroid/content/res/loader/AssetsProvider;)J") { vm, a in
            vm.ret(try loadApk(vm, try jstr(vm, a, 2) ?? "", vm.aI(a, 7)))
        }
        n("ApkAssets", "nativeDestroy(J)V") { vm, a in FWNative.apk[vm.aJ(a, 0)] = nil }
        n("ApkAssets", "nativeGetAssetPath(J)Ljava/lang/String;") { vm, a in vm.ret(FWNative.apk[vm.aJ(a, 0)]?.path ?? "") }
        n("ApkAssets", "nativeGetDebugName(J)Ljava/lang/String;") { vm, a in vm.ret(FWNative.apk[vm.aJ(a, 0)]?.path ?? "") }
        n("ApkAssets", "nativeGetStringBlock(J)J") { vm, a in
            guard let ap = FWNative.apk[vm.aJ(a, 0)], let gs = ap.arsc?.globalStrings else { vm.ret(Int64(0)); return }
            let k = ObjectIdentifier(ap)
            if let id = FWNative.apkPool[k] { vm.ret(id); return }
            let id = FWNative.id(); FWNative.pool[id] = gs; FWNative.apkPool[k] = id; vm.ret(id)
        }
        n("ApkAssets", "nativeIsUpToDate(J)I") { vm, _ in vm.ret(Int32(1)) }
        n("ApkAssets", "nativeDefinesOverlayable(J)Z") { vm, _ in vm.ret(false) }
        n("ApkAssets", "nativeGetOverlayableInfo(JLjava/lang/String;)Landroid/content/om/OverlayableInfo;") { vm, _ in vm.ret(nil as VMObject?) }
        n("ApkAssets", "nativeOpenXml(JLjava/lang/String;)J") { vm, a in
            guard let ap = FWNative.apk[vm.aJ(a, 0)], let name = try jstr(vm, a, 2),
                  let d = try ap.open(name), let t = FWXmlTree(d) else {
                throw try vm.makeThrow("Ljava/io/FileNotFoundException;", "Failed to open XML")
            }
            let id = FWNative.id(); FWNative.xml[id] = t; vm.ret(id)
        }

        // MARK: AssetManager
        n("AssetManager", "nativeCreate()J") { vm, _ in let id = FWNative.id(); FWNative.am[id] = FWAssetManager(); vm.ret(id) }
        n("AssetManager", "nativeDestroy(J)V") { vm, a in FWNative.am[vm.aJ(a, 0)] = nil }
        n("AssetManager", "getGlobalAssetCount()I") { vm, _ in vm.ret(Int32(FWNative.asset.count)) }
        n("AssetManager", "getGlobalAssetManagerCount()I") { vm, _ in vm.ret(Int32(FWNative.am.count)) }
        n("AssetManager", "getAssetAllocations()Ljava/lang/String;") { vm, _ in vm.ret(nil as VMObject?) }
        n("AssetManager", "nativeContainsAllocatedTable(J)Z") { vm, _ in vm.ret(false) }
        n("AssetManager", "nativeSetApkAssets(J[Landroid/content/res/ApkAssets;ZZ)V") { vm, a in
            let m = try amOf(vm, a, 0)
            var list: [FWApkAssets] = []
            for o in (vm.aR(a, 2) as? VMArray)?.r ?? [] {
                guard let o = o, let ap = FWNative.apk[vm.fldJ(o, "mNativePtr")] else { continue }
                list.append(ap)
            }
            m.setApkAssets(list)
        }
        n("AssetManager", "nativeSetConfiguration(JIILjava/lang/String;[Ljava/lang/String;IIIIIIIIIIIIIIIIIZ)V") { vm, a in
            let m = try amOf(vm, a, 0)
            var c = FWConfig()
            c.mcc = UInt16(truncatingIfNeeded: vm.aI(a, 2)); c.mnc = UInt16(truncatingIfNeeded: vm.aI(a, 3))
            if let loc = try jstr(vm, a, 4), !loc.isEmpty { FWLocale.apply(loc, &c) }
            // 5 = locales[]
            var i = 6
            func next() -> Int32 { let v = vm.aI(a, i); i += 1; return v }
            c.orientation = UInt8(truncatingIfNeeded: next()); c.touchscreen = UInt8(truncatingIfNeeded: next())
            c.density = UInt16(truncatingIfNeeded: next()); c.keyboard = UInt8(truncatingIfNeeded: next())
            let kh = next(); c.navigation = UInt8(truncatingIfNeeded: next())
            c.inputFlags = UInt8(truncatingIfNeeded: kh) & 0x03
            c.screenWidth = UInt16(truncatingIfNeeded: next()); c.screenHeight = UInt16(truncatingIfNeeded: next())
            c.smallestScreenWidthDp = UInt16(truncatingIfNeeded: next())
            c.screenWidthDp = UInt16(truncatingIfNeeded: next()); c.screenHeightDp = UInt16(truncatingIfNeeded: next())
            let sl = next(); c.screenLayout = UInt8(truncatingIfNeeded: sl); c.screenLayout2 = UInt8(truncatingIfNeeded: sl >> 8) & 0x03
            c.uiMode = UInt8(truncatingIfNeeded: next()); c.colorMode = UInt8(truncatingIfNeeded: next())
            c.grammaticalInflection = UInt8(truncatingIfNeeded: next())
            c.sdkVersion = UInt16(truncatingIfNeeded: next()); c.minorVersion = 0; _ = next()
            m.setConfig(c)
        }
        n("AssetManager", "nativeSetOverlayConstraints(JII)V") { _, _ in }
        n("AssetManager", "nativeSetResourceResolutionLoggingEnabled(JZ)V") { _, _ in }
        n("AssetManager", "nativeGetLastResourceResolution(J)Ljava/lang/String;") { vm, _ in vm.ret(nil as VMObject?) }
        n("AssetManager", "nativeGetAssignedPackageIdentifiers(JZZ)Landroid/util/SparseArray;") { vm, a in
            let m = try amOf(vm, a, 0)
            let c = try vm.findClass("Landroid/util/SparseArray;")
            let sa = vm.newObject(c)
            try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(sa)])
            for (pid, list) in m.packageMap.sorted(by: { $0.key < $1.key }) {
                guard let p = list.first?.1 else { continue }
                try vm.invokeVirtual(sa, "put(ILjava/lang/Object;)V", args: [.int(Int64(pid)), .ref(vm.str(p.name))])
            }
            vm.ret(sa)
        }
        n("AssetManager", "nativeGetLocales(JZ)[Ljava/lang/String;") { vm, a in
            let m = try amOf(vm, a, 0)
            let excludeSystem = vm.aI(a, 2) != 0
            var set: [String] = []
            for ap in m.apkAssets where !(excludeSystem && ap.isSystem) {
                for p in ap.arsc?.packages ?? [] {
                    for (_, ts) in p.types { for t in ts { let s = FWLocale.tag(t.config); if !set.contains(s) { set.append(s) } } }
                }
            }
            let arr = try vm.newArray("[Ljava/lang/String;", set.count)
            for (i, s) in set.enumerated() { arr.r[i] = vm.str(s) }
            vm.ret(arr)
        }
        n("AssetManager", "nativeGetResourceConfigurations(J)[Landroid/content/res/Configuration;") { vm, _ in
            vm.ret(try vm.newArray("[Landroid/content/res/Configuration;", 0))
        }
        n("AssetManager", "nativeGetOverlayableMap(JLjava/lang/String;)Ljava/util/Map;") { vm, _ in vm.ret(nil as VMObject?) }
        n("AssetManager", "nativeGetOverlayablesToString(JLjava/lang/String;)Ljava/lang/String;") { vm, _ in vm.ret("") }

        // 資源の値
        n("AssetManager", "nativeGetResourceValue(JISLandroid/util/TypedValue;Z)I") { vm, a in
            let m = try amOf(vm, a, 0)
            let resid = UInt32(bitPattern: vm.aI(a, 2)), density = UInt16(truncatingIfNeeded: vm.aI(a, 3))
            guard var r = m.getResource(resid, densityOverride: density) else { vm.ret(Int32(-1)); return }
            if vm.aI(a, 5) != 0 { m.resolveReference(&r) }
            vm.copyTypedValue(try vm.nn(vm.aR(a, 4)), r)
            vm.ret(jc(r.cookie))
        }
        n("AssetManager", "nativeGetResourceBagValue(JIILandroid/util/TypedValue;)I") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let bag = m.getBag(UInt32(bitPattern: vm.aI(a, 2))), let e = bag.find(UInt32(bitPattern: vm.aI(a, 3))) else { vm.ret(Int32(-1)); return }
            var r = FWResolved(value: e.value, cookie: e.cookie, typeSpecFlags: bag.typeSpecFlags, config: FWConfig(), resid: 0)
            m.resolveReference(&r)
            vm.copyTypedValue(try vm.nn(vm.aR(a, 4)), r)
            vm.ret(jc(r.cookie))
        }
        n("AssetManager", "nativeGetStyleAttributes(JI)[I") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let bag = m.getBag(UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            vm.ret(try vm.intArray(bag.entries.map { Int32(bitPattern: $0.key) }))
        }
        n("AssetManager", "nativeGetParentThemeIdentifier(JI)I") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let e = m.findEntry(UInt32(bitPattern: vm.aI(a, 2))), e.entry.bag != nil else { vm.ret(Int32(0)); return }
            vm.ret(Int32(bitPattern: e.entry.bagParent))
        }
        func bagItems(_ m: FWAssetManager, _ resid: UInt32) -> [FWResolved]? {
            guard let bag = m.getBag(resid) else { return nil }
            return bag.entries.map {
                var r = FWResolved(value: $0.value, cookie: $0.cookie, typeSpecFlags: bag.typeSpecFlags, config: FWConfig(), resid: 0)
                m.resolveReference(&r); return r
            }
        }
        n("AssetManager", "nativeGetResourceStringArray(JI)[Ljava/lang/String;") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let items = bagItems(m, UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            let arr = try vm.newArray("[Ljava/lang/String;", items.count)
            for (i, r) in items.enumerated() where r.value.type == ResType.string && r.cookie >= 0 {
                if let s = m.apkAssets[r.cookie].arsc?.globalStrings?.string(Int(r.value.data)) { arr.r[i] = vm.str(s) }
            }
            vm.ret(arr)
        }
        n("AssetManager", "nativeGetResourceStringArrayInfo(JI)[I") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let items = bagItems(m, UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            var out: [Int32] = []
            for r in items {
                let s = r.value.type == ResType.string
                out.append(s ? jc(r.cookie) : -1); out.append(s ? Int32(bitPattern: r.value.data) : -1)
            }
            vm.ret(try vm.intArray(out))
        }
        n("AssetManager", "nativeGetResourceIntArray(JI)[I") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let items = bagItems(m, UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            vm.ret(try vm.intArray(items.map { r in
                r.value.type >= ResType.intDec && r.value.type <= 0x1f ? Int32(bitPattern: r.value.data) : 0
            }))
        }
        n("AssetManager", "nativeGetResourceArraySize(JI)I") { vm, a in
            let m = try amOf(vm, a, 0)
            vm.ret(Int32(m.getBag(UInt32(bitPattern: vm.aI(a, 2)))?.entries.count ?? -1))
        }
        n("AssetManager", "nativeGetResourceArray(JI[I)I") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let items = bagItems(m, UInt32(bitPattern: vm.aI(a, 2))), let out = vm.aR(a, 3) as? VMArray else { vm.ret(Int32(-1)); return }
            var buf = [Int32](repeating: 0, count: out.count)
            for (i, r) in items.enumerated() where (i + 1) * FWAttrRes.entries <= buf.count {
                var r = r
                if r.value.type == ResType.reference && r.value.data == 0 { r.value = FWValue(); r.cookie = -1 }
                FWAttrRes.put(&buf, i, r, sourceResId: 0)
            }
            for i in 0..<buf.count { out.p[i] = Int64(buf[i]) }
            vm.ret(Int32(items.count))
        }
        // 名前
        n("AssetManager", "nativeGetResourceIdentifier(JLjava/lang/String;Ljava/lang/String;Ljava/lang/String;)I") { vm, a in
            let m = try amOf(vm, a, 0)
            vm.ret(Int32(bitPattern: m.identifier(try jstr(vm, a, 2) ?? "", defType: try jstr(vm, a, 3), defPackage: try jstr(vm, a, 4))))
        }
        n("AssetManager", "nativeGetResourceName(JI)Ljava/lang/String;") { vm, a in
            guard let nm = try amOf(vm, a, 0).resourceName(UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            vm.ret("\(nm.pkg):\(nm.type)/\(nm.entry)")
        }
        n("AssetManager", "nativeGetResourcePackageName(JI)Ljava/lang/String;") { vm, a in
            guard let nm = try amOf(vm, a, 0).resourceName(UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            vm.ret(nm.pkg)
        }
        n("AssetManager", "nativeGetResourceTypeName(JI)Ljava/lang/String;") { vm, a in
            guard let nm = try amOf(vm, a, 0).resourceName(UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            vm.ret(nm.type)
        }
        n("AssetManager", "nativeGetResourceEntryName(JI)Ljava/lang/String;") { vm, a in
            guard let nm = try amOf(vm, a, 0).resourceName(UInt32(bitPattern: vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            vm.ret(nm.entry)
        }

        // ファイル（assets/ と、それ以外の APK の中身）
        func openAsset(_ vm: VM, _ m: FWAssetManager, _ cookie: Int32, _ name: String) throws -> [UInt8]? {
            if cookie > 0 {
                let i = Int(cookie) - 1
                return i < m.apkAssets.count ? try m.apkAssets[i].open(name) : nil
            }
            for ap in m.apkAssets.reversed() { if let d = try ap.open(name) { return d } }
            return nil
        }
        func newAsset(_ d: [UInt8]) -> Int64 { let id = FWNative.id(); FWNative.asset[id] = (d, 0); return id }
        n("AssetManager", "nativeOpenAsset(JLjava/lang/String;I)J") { vm, a in
            let name = try jstr(vm, a, 2) ?? ""
            guard let d = try openAsset(vm, try amOf(vm, a, 0), 0, "assets/" + name) else { throw try vm.makeThrow("Ljava/io/FileNotFoundException;", name) }
            vm.ret(newAsset(d))
        }
        n("AssetManager", "nativeOpenNonAsset(JILjava/lang/String;I)J") { vm, a in
            let name = try jstr(vm, a, 3) ?? ""
            guard let d = try openAsset(vm, try amOf(vm, a, 0), vm.aI(a, 2), name) else { throw try vm.makeThrow("Ljava/io/FileNotFoundException;", name) }
            vm.ret(newAsset(d))
        }
        n("AssetManager", "nativeOpenXmlAsset(JILjava/lang/String;)J") { vm, a in
            let name = try jstr(vm, a, 3) ?? ""
            guard let d = try openAsset(vm, try amOf(vm, a, 0), vm.aI(a, 2), name), let t = FWXmlTree(d) else {
                throw try vm.makeThrow("Ljava/io/FileNotFoundException;", name)
            }
            let id = FWNative.id(); FWNative.xml[id] = t; vm.ret(id)
        }
        n("AssetManager", "nativeList(JLjava/lang/String;)[Ljava/lang/String;") { vm, a in
            let m = try amOf(vm, a, 0)
            var dir = "assets/" + (try jstr(vm, a, 2) ?? "")
            if !dir.hasSuffix("/") { dir += "/" }
            var names: [String] = []
            for ap in m.apkAssets {
                for name in ap.zip?.names ?? [] where name.hasPrefix(dir) {
                    let rest = name.dropFirst(dir.count)
                    let first = String(rest.split(separator: "/", maxSplits: 1).first ?? "")
                    if !first.isEmpty && !names.contains(first) { names.append(first) }
                }
            }
            let arr = try vm.newArray("[Ljava/lang/String;", names.count)
            for (i, s) in names.enumerated() { arr.r[i] = vm.str(s) }
            vm.ret(arr)
        }
        n("AssetManager", "nativeAssetDestroy(J)V") { vm, a in FWNative.asset[vm.aJ(a, 0)] = nil }
        n("AssetManager", "nativeAssetGetLength(J)J") { vm, a in vm.ret(Int64(FWNative.asset[vm.aJ(a, 0)]?.data.count ?? 0)) }
        n("AssetManager", "nativeAssetGetRemainingLength(J)J") { vm, a in
            let s = FWNative.asset[vm.aJ(a, 0)]; vm.ret(Int64((s?.data.count ?? 0) - (s?.pos ?? 0)))
        }
        n("AssetManager", "nativeAssetReadChar(J)I") { vm, a in
            let id = vm.aJ(a, 0)
            guard var s = FWNative.asset[id], s.pos < s.data.count else { vm.ret(Int32(-1)); return }
            let b = s.data[s.pos]; s.pos += 1; FWNative.asset[id] = s; vm.ret(Int32(b))
        }
        n("AssetManager", "nativeAssetRead(J[BII)I") { vm, a in
            let id = vm.aJ(a, 0)
            guard var s = FWNative.asset[id], let out = vm.aR(a, 2) as? VMArray else { vm.ret(Int32(-1)); return }
            let off = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            if len == 0 { vm.ret(Int32(0)); return }
            let k = min(len, s.data.count - s.pos)
            if k <= 0 { vm.ret(Int32(-1)); return }
            for i in 0..<k { out.p[off + i] = Int64(Int8(bitPattern: s.data[s.pos + i])) }
            s.pos += k; FWNative.asset[id] = s; vm.ret(Int32(k))
        }
        n("AssetManager", "nativeAssetSeek(JJI)J") { vm, a in
            let id = vm.aJ(a, 0)
            guard var s = FWNative.asset[id] else { vm.ret(Int64(-1)); return }
            let off = Int(vm.aJ(a, 2)), whence = vm.aI(a, 4)
            var np = whence == 0 ? off : whence == 1 ? s.pos + off : s.data.count + off
            np = max(0, min(np, s.data.count))
            s.pos = np; FWNative.asset[id] = s; vm.ret(Int64(np))
        }
        // ファイル記述子で開く（MediaPlayer・SoundPool の res/raw など）。
        // 本物は APK の中の圧縮していない場所を指すが、ここでは中身を仮のファイルに置いて、その記述子を渡す。
        func assetFd(_ vm: VM, _ name: String, _ d: [UInt8], _ out: VMObject?) throws {
            let dir = "/dev/dexvm-assetfd"
            vm.vfs.mkdirs(dir)
            let fdNo = vm.vfs.nextFd; vm.vfs.nextFd += 1
            let path = dir + "/\(fdNo)-" + (name.split(separator: "/").last.map(String.init) ?? "asset")
            vm.vfs.files[path] = d
            vm.vfs.fds[fdNo] = VFS.Open(path: path, pos: 0, write: false, append: false)
            let fc = try vm.findClass("Ljava/io/FileDescriptor;"); try vm.ensureInit(fc)
            let fdo = vm.newObject(fc)
            _ = try vm.invoke(fc.findMethod("<init>()V")!, args: [.ref(fdo)])
            if let f = fc.findField("descriptor") { fdo.fp[f.slot] = Int64(fdNo) }
            let pc = try vm.findClass("Landroid/os/ParcelFileDescriptor;"); try vm.ensureInit(pc)
            let po = vm.newObject(pc)
            _ = try vm.invoke(pc.findMethod("<init>(Ljava/io/FileDescriptor;)V")!, args: [.ref(po), .ref(fdo)])
            if let arr = out as? VMArray, arr.count >= 2 { arr.p[0] = 0; arr.p[1] = Int64(d.count) }
            vm.ret(po)
        }
        n("AssetManager", "nativeOpenAssetFd(JLjava/lang/String;[J)Landroid/os/ParcelFileDescriptor;") { vm, a in
            let name = try jstr(vm, a, 2) ?? ""
            guard let d = try openAsset(vm, try amOf(vm, a, 0), 0, "assets/" + name) else { throw try vm.makeThrow("Ljava/io/FileNotFoundException;", name) }
            try assetFd(vm, name, d, vm.aR(a, 3))
        }
        n("AssetManager", "nativeOpenNonAssetFd(JILjava/lang/String;[J)Landroid/os/ParcelFileDescriptor;") { vm, a in
            let name = try jstr(vm, a, 3) ?? ""
            guard let d = try openAsset(vm, try amOf(vm, a, 0), vm.aI(a, 2), name) else { throw try vm.makeThrow("Ljava/io/FileNotFoundException;", name) }
            try assetFd(vm, name, d, vm.aR(a, 4))
        }

        // テーマ
        n("AssetManager", "nativeThemeCreate(J)J") { vm, a in
            let id = FWNative.id(); FWNative.theme[id] = FWTheme(try amOf(vm, a, 0)); vm.ret(id)
        }
        n("AssetManager", "nativeGetThemeFreeFunction()J") { vm, _ in vm.ret(Int64(0x7e)) }
        n("AssetManager", "nativeThemeApplyStyle(JJIZ)V") { vm, a in
            _ = try themeOf(vm, a, 2).applyStyle(UInt32(bitPattern: vm.aI(a, 4)), force: vm.aI(a, 5) != 0)
        }
        n("AssetManager", "nativeThemeRebase(JJ[I[ZI)V") { vm, a in
            let t = try themeOf(vm, a, 2)
            let styles = vm.int32s(vm.aR(a, 4)), force = vm.int32s(vm.aR(a, 5)), cnt = Int(vm.aI(a, 6))
            t.clear()
            for i in 0..<min(cnt, styles.count) { _ = t.applyStyle(UInt32(bitPattern: styles[i]), force: i < force.count && force[i] != 0) }
        }
        n("AssetManager", "nativeThemeCopy(JJJJ)V") { vm, a in
            let dst = try themeOf(vm, a, 2), src = try themeOf(vm, a, 6)
            dst.copy(from: src)
        }
        n("AssetManager", "nativeThemeGetAttributeValue(JJILandroid/util/TypedValue;Z)I") { vm, a in
            let m = try amOf(vm, a, 0), t = try themeOf(vm, a, 2)
            guard var r = t.getAttribute(UInt32(bitPattern: vm.aI(a, 4))) else { vm.ret(Int32(-1)); return }
            if vm.aI(a, 6) != 0 { m.resolveReference(&r) }
            vm.copyTypedValue(try vm.nn(vm.aR(a, 5)), r)
            vm.ret(jc(r.cookie))
        }
        n("AssetManager", "nativeThemeGetChangingConfigurations(J)I") { vm, a in
            vm.ret(Int32(bitPattern: FWNative.theme[vm.aJ(a, 0)]?.typeSpecFlags ?? 0))
        }
        n("AssetManager", "nativeThemeDump(JJILjava/lang/String;Ljava/lang/String;)V") { _, _ in }

        // 属性の解決
        func arrOut(_ vm: VM, _ addr: Int64) -> VMArray? { FWNative.arrays[addr] }
        func store(_ dst: VMArray?, _ v: [Int32]) { guard let d = dst else { return }; for i in 0..<min(d.count, v.count) { d.p[i] = Int64(v[i]) } }
        n("AssetManager", "nativeApplyStyle(JJIIJ[IJJ)V") { vm, a in
            let t = try themeOf(vm, a, 2)
            let attrs = vm.int32s(vm.aR(a, 8)).map { UInt32(bitPattern: $0) }
            let outA = arrOut(vm, vm.aJ(a, 9)), indA = arrOut(vm, vm.aJ(a, 11))
            var out = [Int32](repeating: 0, count: attrs.count * FWAttrRes.entries)
            var ind = [Int32](repeating: 0, count: indA?.count ?? attrs.count + 1)
            FWAttrRes.applyStyle(theme: t, parser: parserOf(vm, a, 6), defStyleAttr: UInt32(bitPattern: vm.aI(a, 4)),
                                 defStyleRes: UInt32(bitPattern: vm.aI(a, 5)), attrs: attrs, out: &out, indices: &ind)
            store(outA, out); store(indA, ind)
        }
        n("AssetManager", "nativeApplyStyleWithArray(JJIIJ[I[I[I)V") { vm, a in
            let t = try themeOf(vm, a, 2)
            let attrs = vm.int32s(vm.aR(a, 8)).map { UInt32(bitPattern: $0) }
            let outA = vm.aR(a, 9) as? VMArray, indA = vm.aR(a, 10) as? VMArray
            var out = [Int32](repeating: 0, count: attrs.count * FWAttrRes.entries)
            var ind = [Int32](repeating: 0, count: indA?.count ?? attrs.count + 1)
            FWAttrRes.applyStyle(theme: t, parser: parserOf(vm, a, 6), defStyleAttr: UInt32(bitPattern: vm.aI(a, 4)),
                                 defStyleRes: UInt32(bitPattern: vm.aI(a, 5)), attrs: attrs, out: &out, indices: &ind)
            store(outA, out); store(indA, ind)
        }
        n("AssetManager", "nativeResolveAttrs(JJII[I[I[I[I)Z") { vm, a in
            let t = try themeOf(vm, a, 2)
            let src: [Int32]? = vm.aR(a, 6) == nil ? nil : vm.int32s(vm.aR(a, 6))
            let attrs = vm.int32s(vm.aR(a, 7)).map { UInt32(bitPattern: $0) }
            let outA = vm.aR(a, 8) as? VMArray, indA = vm.aR(a, 9) as? VMArray
            var out = [Int32](repeating: 0, count: attrs.count * FWAttrRes.entries)
            var ind = [Int32](repeating: 0, count: indA?.count ?? 0)
            let ok = FWAttrRes.resolveAttrs(theme: t, defStyleAttr: UInt32(bitPattern: vm.aI(a, 4)), defStyleRes: UInt32(bitPattern: vm.aI(a, 5)),
                                            srcValues: src, attrs: attrs, out: &out, indices: &ind)
            store(outA, out); store(indA, ind); vm.ret(ok)
        }
        n("AssetManager", "nativeRetrieveAttributes(JJ[I[I[I)Z") { vm, a in
            let m = try amOf(vm, a, 0)
            guard let p = parserOf(vm, a, 2) else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "xml_parser") }
            let attrs = vm.int32s(vm.aR(a, 4)).map { UInt32(bitPattern: $0) }
            let outA = vm.aR(a, 5) as? VMArray, indA = vm.aR(a, 6) as? VMArray
            var out = [Int32](repeating: 0, count: attrs.count * FWAttrRes.entries)
            var ind = [Int32](repeating: 0, count: indA?.count ?? 0)
            let ok = FWAttrRes.retrieveAttributes(am: m, parser: p, attrs: attrs, out: &out, indices: &ind)
            store(outA, out); store(indA, ind); vm.ret(ok)
        }
        n("AssetManager", "nativeAttributeResolutionStack(JJIII)[I") { vm, _ in vm.ret(try vm.intArray([])) }

        // MARK: StringBlock
        n("StringBlock", "nativeCreate([BII)J") { vm, a in
            guard let arr = vm.aR(a, 0) as? VMArray else { vm.ret(Int64(0)); return }
            let off = Int(vm.aI(a, 1)), len = Int(vm.aI(a, 2))
            let d = (0..<len).map { UInt8(truncatingIfNeeded: arr.p[off + $0]) }
            let id = FWNative.id(); FWNative.pool[id] = FWStringPool(d, 0); vm.ret(id)
        }
        n("StringBlock", "nativeDestroy(J)V") { _, _ in }
        n("StringBlock", "nativeGetSize(J)I") { vm, a in vm.ret(Int32(FWNative.pool[vm.aJ(a, 0)]?.count ?? 0)) }
        n("StringBlock", "nativeGetString(JI)Ljava/lang/String;") { vm, a in
            guard let s = FWNative.pool[vm.aJ(a, 0)]?.string(Int(vm.aI(a, 2))) else { vm.ret(nil as VMObject?); return }
            vm.ret(vm.str(s) as VMObject)
        }
        n("StringBlock", "nativeGetStyle(JI)[I") { vm, a in
            guard let st = FWNative.pool[vm.aJ(a, 0)]?.style(Int(vm.aI(a, 2))), !st.isEmpty else { vm.ret(nil as VMObject?); return }
            vm.ret(try vm.intArray(st))
        }

        // MARK: XmlBlock
        n("XmlBlock", "nativeCreate([BII)J") { vm, a in
            guard let arr = vm.aR(a, 0) as? VMArray else { vm.ret(Int64(0)); return }
            let off = Int(vm.aI(a, 1)), len = Int(vm.aI(a, 2))
            let d = (0..<len).map { UInt8(truncatingIfNeeded: arr.p[off + $0]) }
            guard let t = FWXmlTree(d) else { throw try vm.makeThrow("Landroid/content/res/Resources$NotFoundException;", "Bad XML block") }
            let id = FWNative.id(); FWNative.xml[id] = t; vm.ret(id)
        }
        n("XmlBlock", "nativeDestroy(J)V") { vm, a in FWNative.xml[vm.aJ(a, 0)] = nil; FWNative.xmlPool[vm.aJ(a, 0)] = nil }
        n("XmlBlock", "nativeGetStringBlock(J)J") { vm, a in
            guard let t = FWNative.xml[vm.aJ(a, 0)] else { vm.ret(Int64(0)); return }
            let k = vm.aJ(a, 0)
            if let id = FWNative.xmlPool[k] { vm.ret(id); return }
            let id = FWNative.id(); FWNative.pool[id] = t.strings; FWNative.xmlPool[k] = id; vm.ret(id)
        }
        n("XmlBlock", "nativeCreateParseState(JI)J") { vm, a in
            guard let t = FWNative.xml[vm.aJ(a, 0)] else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "XmlBlock") }
            let id = FWNative.id(); FWNative.parser[id] = FWXmlParser(t, sourceResId: UInt32(bitPattern: vm.aI(a, 2))); vm.ret(id)
        }
        n("XmlBlock", "nativeDestroyParseState(J)V") { vm, a in FWNative.parser[vm.aJ(a, 0)] = nil }
        func P(_ vm: VM, _ a: Int) throws -> FWXmlParser {
            guard let p = FWNative.parser[vm.aJ(a, 0)] else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "parser") }
            return p
        }
        n("XmlBlock", "nativeNext(J)I") { vm, a in vm.ret(try P(vm, a).next()) }
        n("XmlBlock", "nativeGetNamespace(J)I") { vm, a in vm.ret(try P(vm, a).namespace) }
        n("XmlBlock", "nativeGetName(J)I") { vm, a in vm.ret(try P(vm, a).name) }
        n("XmlBlock", "nativeGetText(J)I") { vm, a in vm.ret(try P(vm, a).text) }
        n("XmlBlock", "nativeGetLineNumber(J)I") { vm, a in vm.ret(try P(vm, a).lineNumber) }
        n("XmlBlock", "nativeGetAttributeCount(J)I") { vm, a in vm.ret(Int32(try P(vm, a).attributeCount)) }
        n("XmlBlock", "nativeGetAttributeNamespace(JI)I") { vm, a in vm.ret(try P(vm, a).attrNamespace(Int(vm.aI(a, 2)))) }
        n("XmlBlock", "nativeGetAttributeName(JI)I") { vm, a in vm.ret(try P(vm, a).attrName(Int(vm.aI(a, 2)))) }
        n("XmlBlock", "nativeGetAttributeResource(JI)I") { vm, a in vm.ret(Int32(bitPattern: try P(vm, a).attrResId(Int(vm.aI(a, 2))))) }
        n("XmlBlock", "nativeGetAttributeDataType(JI)I") { vm, a in vm.ret(Int32(try P(vm, a).attrValue(Int(vm.aI(a, 2))).type)) }
        n("XmlBlock", "nativeGetAttributeData(JI)I") { vm, a in vm.ret(Int32(bitPattern: try P(vm, a).attrValue(Int(vm.aI(a, 2))).data)) }
        n("XmlBlock", "nativeGetAttributeStringValue(JI)I") { vm, a in vm.ret(try P(vm, a).attrRawValue(Int(vm.aI(a, 2)))) }
        n("XmlBlock", "nativeGetAttributeIndex(JLjava/lang/String;Ljava/lang/String;)I") { vm, a in
            let p = try P(vm, a)
            let ns = (vm.aR(a, 2) as? VMString)?.chars
            let name = (vm.aR(a, 3) as? VMString)?.chars ?? []
            vm.ret(Int32(p.indexOfAttribute(ns: ns, name: name)))
        }
        n("XmlBlock", "nativeGetIdAttribute(J)I") { vm, a in let p = try P(vm, a); vm.ret(p.idIndex >= 0 ? p.attrRawValue(p.idIndex) : -1) }
        n("XmlBlock", "nativeGetClassAttribute(J)I") { vm, a in let p = try P(vm, a); vm.ret(p.classIndex >= 0 ? p.attrRawValue(p.classIndex) : -1) }
        n("XmlBlock", "nativeGetStyleAttribute(J)I") { vm, a in
            let p = try P(vm, a)
            guard p.styleIndex >= 0 else { vm.ret(Int32(0)); return }
            let v = p.attrValue(p.styleIndex)
            vm.ret(v.type == ResType.reference || v.type == ResType.attribute ? Int32(bitPattern: v.data) : 0)
        }
        n("XmlBlock", "nativeGetSourceResId(J)I") { vm, a in vm.ret(Int32(bitPattern: try P(vm, a).sourceResId)) }
        n("XmlBlock", "nativeGetFlagInfo(J)Landroid/content/res/XmlBlock$FlagInfo;") { vm, _ in vm.ret(nil as VMObject?) }
    }
}

/// 言語の文字（"ja-JP"・"en-US"）と設定の間の変換
enum FWLocale {
    static func apply(_ tag: String, _ c: inout FWConfig) {
        let parts = tag.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
        guard let lang = parts.first, lang.count == 2 else { return }
        let l = Array(lang.lowercased().utf8); c.language = (l[0], l[1])
        for p in parts.dropFirst() {
            if p.count == 2 { let u = Array(p.uppercased().utf8); c.country = (u[0], u[1]) }
            else if p.count == 4 { let u = Array(p.utf8); c.localeScript = [u[0], u[1], u[2], u[3]] }
        }
    }
    static func tag(_ c: FWConfig) -> String {
        guard c.language.0 != 0 else { return "" }
        var s = String(decoding: [c.language.0, c.language.1], as: UTF8.self)
        if c.localeScript[0] != 0 { s += "-" + String(decoding: c.localeScript, as: UTF8.self) }
        if c.country.0 != 0 { s += "-" + String(decoding: [c.country.0, c.country.1], as: UTF8.self) }
        return s
    }
}
