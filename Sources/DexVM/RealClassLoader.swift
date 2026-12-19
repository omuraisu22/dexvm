// RealClassLoader.swift — 本物モードのクラスの読み込み（本物では ART の class_linker・dalvik_system_DexFile.cc）
// java.lang.ClassLoader・BootClassLoader・PathClassLoader・DexPathList は本物の Java がそのまま動く。
// DexVM のクラスの表は 1 つだけなので、ここでは「どの dex がアプリのものか」を覚えて、読み込み役ごとの見え方を本物に合わせる:
//  - BootClassLoader からは、アプリの dex のクラスは見えない
//  - アプリの ClassLoader（openDexFileNative を呼んだもの）からは、その dex のクラスが見える

enum RealDex {
    nonisolated(unsafe) static var cookies: [Int64: [DexFile]] = [:]
    nonisolated(unsafe) static var next: Int64 = 0x100
}

extension VM {
    func bootClassLoader() throws -> VMObject {
        if let l = bootLoaderObj { return l }
        let c = try findClass("Ljava/lang/BootClassLoader;"); try ensureInit(c)
        try invoke(c.findMethod("getInstance()Ljava/lang/BootClassLoader;")!, args: [])
        guard let l = retR else { throw try makeThrow("Ljava/lang/IllegalStateException;", "BootClassLoader がありません") }
        bootLoaderObj = l
        return l
    }
    /// このクラスはアプリの dex のものか
    func isAppClass(_ name: String) -> Bool {
        guard let (d, _) = dexClassIndex[name] else {
            if let c = classes[name], let d = c.dex { return appDexes.contains(ObjectIdentifier(d)) }
            return false
        }
        return appDexes.contains(ObjectIdentifier(d))
    }
    /// 読み込み役 loader から見えるクラス（無ければ nil）
    func classVisible(_ desc: String, loader: VMObject?) -> VMClass? {
        let isBoot = loader == nil || loader === bootLoaderObj || loader?.cls.name == "Ljava/lang/BootClassLoader;"
        if isBoot && isAppClass(desc) { return nil }
        return try? findClass(desc)
    }

    /// 自作（Swift）のクラスをやめて本物（libcore）のクラスを使う。Swift で書いたメソッドは natives の表に移す（速さのため）
    func adoptReal(_ name: String) {
        guard let c = classes.removeValue(forKey: name) else { return }
        for (k, m) in c.methods { if let f = m.native { natives[name, default: [:]][k] = f } }
        // 自作のクラスが「この interface を持つ」と覚えている所を本物に付け替える（String の CharSequence など）
        // （本物のクラスはまだ読めないことがあるので、読んだ時に付け替える: VM.findClass）
        adoptedOld[name] = c
    }

    func installRealClassLoader() {
        // 本物の java.lang.Math（ulp・nextUp など全部ある）。Swift の速い版は natives として残る
        adoptReal("Ljava/lang/Math;")
        // 本物の CharSequence（subSequence・isEmpty・chars などの default を持つ）
        adoptReal("Ljava/lang/CharSequence;")
        func n(_ cls: String, _ sig: String, _ f: @escaping NativeFn) { natives[cls, default: [:]][sig] = f }
        func desc(_ dotted: String) -> String {
            dotted.hasPrefix("[") ? String(dotted.map { $0 == "." ? "/" : $0 }) : "L" + String(dotted.map { $0 == "." ? "/" : $0 }) + ";"
        }
        // VMClassLoader
        n("Ljava/lang/VMClassLoader;", "findLoadedClass(Ljava/lang/ClassLoader;Ljava/lang/String;)Ljava/lang/Class;") { vm, a in
            let name = try vm.nnS(vm.aR(a, 1)).string
            let loader = vm.aR(a, 0)
            // アプリの ClassLoader には、その dex のクラスだけを「読んである」とする（親に先に聞かせるため）
            let d = desc(name)
            if let l = loader, l !== vm.bootLoaderObj, l.cls.name != "Ljava/lang/BootClassLoader;" {
                guard vm.isAppClass(d), let c = try? vm.findClass(d) else { vm.ret(nil as VMObject?); return }
                vm.ret(try vm.classObject(c)); return
            }
            guard let c = vm.classVisible(d, loader: nil) else { vm.ret(nil as VMObject?); return }
            vm.ret(try vm.classObject(c))
        }
        // 中のファイル（getResource）を探す jar（本物は BOOTCLASSPATH 全部。DexVM は中にファイルを持つ ART の jar だけ: 大きい framework.jar を開き直さない）
        n("Ljava/lang/VMClassLoader;", "getBootClassPathEntries()[Ljava/lang/String;") { vm, _ in
            let list = VM.realFramework ? VM.bootResourceJars.filter { vm.vfs.exists($0) } : []
            let arr = try vm.newArray("[Ljava/lang/String;", list.count)
            for (i, s) in list.enumerated() { arr.r[i] = vm.str(s) }
            vm.ret(arr)
        }
        // Class.classForName(name, initialize, loader)（BootClassLoader.findClass などが使う）
        addNative("Ljava/lang/Class;", "classForName", "(Ljava/lang/String;ZLjava/lang/ClassLoader;)Ljava/lang/Class;", isStatic: true) { vm, a in
            let name = try vm.nnS(vm.aR(a, 0)).string
            guard let c = vm.classVisible(desc(name), loader: vm.aR(a, 2)) else {
                throw try vm.makeThrow("Ljava/lang/ClassNotFoundException;", name)
            }
            if vm.aI(a, 1) != 0 { try vm.ensureInit(c) }
            vm.ret(try vm.classObject(c))
        }
        // .so の名前空間（native のライブラリは使わないので、いつも成功＝null）
        n("Lcom/android/internal/os/ClassLoaderFactory;", "createClassloaderNamespace(Ljava/lang/ClassLoader;ILjava/lang/String;Ljava/lang/String;ZLjava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, _ in
            vm.ret(nil as VMObject?)
        }
        n("Ldalvik/system/BaseDexClassLoader;", "computeClassLoaderContextsNative()[Ljava/lang/String;") { vm, _ in
            vm.ret(try vm.newArray("[Ljava/lang/String;", 0))
        }

        // DexFile
        let DF = "Ldalvik/system/DexFile;"
        func cookieArray(_ vm: VM, _ dexes: [DexFile]) throws -> VMArray {
            RealDex.next += 1
            RealDex.cookies[RealDex.next] = dexes
            let arr = try vm.newArray("[J", 1)
            arr.p[0] = RealDex.next
            return arr
        }
        func dexesOf(_ o: VMObject?) -> [DexFile] {
            guard let a = o as? VMArray, a.count > 0 else { return [] }
            return RealDex.cookies[a.p[0]] ?? []
        }
        // openDexFileNative(sourceName, outputName, flags, loader, elements): APK（zip）なら classes*.dex を全部
        n(DF, "openDexFileNative(Ljava/lang/String;Ljava/lang/String;ILjava/lang/ClassLoader;[Ldalvik/system/DexPathList$Element;)Ljava/lang/Object;") { vm, a in
            let path = VFS.norm(try vm.nnS(vm.aR(a, 0)).string)
            var dexes: [DexFile] = []
            if let (size, rd) = vm.vfs.files.ranged(path) {
                // iPad の側にある APK: dex だけ取り出す（APK をまるごと読まない）
                let apk = try ApkFile(size: size, reader: rd)
                var i = 1
                while let d = try apk.read(i == 1 ? "classes.dex" : "classes\(i).dex") { dexes.append(try DexFile(d)); i += 1 }
                if dexes.isEmpty { throw try vm.makeThrow("Ljava/io/IOException;", "No classes.dex in " + path) }
                for d in dexes { vm.appDexes.insert(ObjectIdentifier(d)); vm.addDex(d) }
                if vm.classLoaderObj == nil, let l = vm.aR(a, 3) { vm.classLoaderObj = l }
                vm.log("[dexvm] アプリの dex を読んだ: \(path)（\(dexes.count) 個）")
                vm.ret(try cookieArray(vm, dexes))
                return
            }
            guard let bytes = vm.readSystemFile(path) else { throw try vm.makeThrow("Ljava/io/IOException;", "No original dex files found for dex location " + path) }
            if bytes.count > 4, bytes[0] == 0x50, bytes[1] == 0x4b {
                let apk = try ApkFile(bytes)
                var i = 1
                while let d = try apk.read(i == 1 ? "classes.dex" : "classes\(i).dex") { dexes.append(try DexFile(d)); i += 1 }
                if dexes.isEmpty { throw try vm.makeThrow("Ljava/io/IOException;", "No classes.dex in " + path) }
            } else {
                dexes.append(try DexFile(bytes))
            }
            for d in dexes { vm.appDexes.insert(ObjectIdentifier(d)); vm.addDex(d) }
            if vm.classLoaderObj == nil, let l = vm.aR(a, 3) { vm.classLoaderObj = l }
            vm.log("[dexvm] アプリの dex を読んだ: \(path)（\(dexes.count) 個）")
            vm.ret(try cookieArray(vm, dexes))
        }
        n(DF, "openInMemoryDexFilesNative([Ljava/nio/ByteBuffer;[[B[I[ILjava/lang/ClassLoader;[Ldalvik/system/DexPathList$Element;)Ljava/lang/Object;") { vm, a in
            guard let arrs = vm.aR(a, 1) as? VMArray, let starts = vm.aR(a, 2) as? VMArray, let ends = vm.aR(a, 3) as? VMArray else {
                throw try vm.makeThrow("Ljava/io/IOException;", "dex がありません")
            }
            var dexes: [DexFile] = []
            for i in 0..<arrs.count {
                let s = Int(starts.p[i]), e = Int(ends.p[i])
                var b: [UInt8]
                if let ba = arrs.r[i] as? VMArray { b = (s..<e).map { UInt8(truncatingIfNeeded: ba.p[$0]) } }
                else if let bbs = vm.aR(a, 0) as? VMArray, let bb = bbs.r[i] {
                    let (addr, _) = try vm.bufferAddress(bb)
                    b = NativeMem.read(addr + Int64(s), e - s) ?? []
                } else { continue }
                dexes.append(try DexFile(b))
            }
            for d in dexes { vm.appDexes.insert(ObjectIdentifier(d)); vm.addDex(d) }
            if vm.classLoaderObj == nil, let l = vm.aR(a, 4) { vm.classLoaderObj = l }
            vm.ret(try cookieArray(vm, dexes))
        }
        // defineClassNative(name, loader, cookie, dexFile): この dex にあれば Class
        n(DF, "defineClassNative(Ljava/lang/String;Ljava/lang/ClassLoader;Ljava/lang/Object;Ldalvik/system/DexFile;)Ljava/lang/Class;") { vm, a in
            let d = desc(try vm.nnS(vm.aR(a, 0)).string)
            let dexes = dexesOf(vm.aR(a, 2))
            guard let (dx, _) = vm.dexClassIndex[d], dexes.contains(where: { $0 === dx }) else {
                if let c = vm.classes[d], let cd = c.dex, dexes.contains(where: { $0 === cd }) { vm.ret(try vm.classObject(c)); return }
                vm.ret(nil as VMObject?); return
            }
            vm.ret(try vm.classObject(try vm.findClass(d)))
        }
        n(DF, "getClassNameList(Ljava/lang/Object;)[Ljava/lang/String;") { vm, a in
            var names: [String] = []
            for d in dexesOf(vm.aR(a, 0)) {
                for cd in d.classDefs {
                    let t = d.types[cd.classIdx]
                    names.append(String(t.dropFirst().dropLast().map { $0 == "/" ? "." : $0 }))
                }
            }
            let arr = try vm.newArray("[Ljava/lang/String;", names.count)
            for (i, s) in names.enumerated() { arr.r[i] = vm.str(s) }
            vm.ret(arr)
        }
        n(DF, "closeDexFile(Ljava/lang/Object;)Z") { vm, _ in vm.ret(true) }
        n(DF, "setTrusted(Ljava/lang/Object;)V") { _, _ in }
        n(DF, "verifyInBackgroundNative(Ljava/lang/Object;Ljava/lang/ClassLoader;)V") { _, _ in }
        n(DF, "isBackedByOatFile(Ljava/lang/Object;)Z") { vm, _ in vm.ret(false) }
        n(DF, "getStaticSizeOfDexFile(Ljava/lang/Object;)J") { vm, a in
            vm.ret(Int64(dexesOf(vm.aR(a, 0)).reduce(0) { $0 + $1.data.count }))
        }
        n(DF, "isDexOptNeeded(Ljava/lang/String;)Z") { vm, _ in vm.ret(false) }
        n(DF, "getDexOptNeeded(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;ZZ)I") { vm, _ in vm.ret(Int32(0)) }
        n(DF, "isReadOnlyJavaDclEnforced()Z") { vm, _ in vm.ret(false) }
        for f in ["isValidCompilerFilter", "isProfileGuidedCompilerFilter", "isVerifiedCompilerFilter", "isOptimizedCompilerFilter"] {
            n(DF, "\(f)(Ljava/lang/String;)Z") { vm, _ in vm.ret(true) }
        }
        for f in ["getNonProfileGuidedCompilerFilter", "getSafeModeCompilerFilter"] {
            n(DF, "\(f)(Ljava/lang/String;)Ljava/lang/String;") { vm, a in vm.ret(vm.aR(a, 0)) }
        }
        n(DF, "getDexFileOutputPaths(Ljava/lang/String;Ljava/lang/String;)[Ljava/lang/String;") { vm, _ in vm.ret(nil as VMObject?) }
        n(DF, "getDexFileOptimizationStatus(Ljava/lang/String;Ljava/lang/String;)[Ljava/lang/String;") { vm, _ in
            let arr = try vm.newArray("[Ljava/lang/String;", 2)
            arr.r[0] = vm.str("run-from-apk"); arr.r[1] = vm.str("unknown")
            vm.ret(arr)
        }
    }
}
