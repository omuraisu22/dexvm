// LibcoreSupport.swift — 本物の Java ライブラリ（Android 17 の core-oj・core-libart）を動かすために、
// 自作の基本クラス（Object・String・Class・System など）に足したもの

extension VM {
    /// アプリのクラスを読む ClassLoader（1 つだけ）
    func appClassLoader() throws -> VMObject {
        if let l = classLoaderObj { return l }
        if VM.realFramework { return try bootClassLoader() }
        let l = newObject(try findClass("Ldexvm/AppClassLoader;")); classLoaderObj = l; return l
    }

    /// すでにあるクラスにネイティブのメソッドを足す
    public func addNative(_ cls: String, _ name: String, _ desc: String, isStatic: Bool = false, _ fn: @escaping NativeFn) {
        guard let c = classes[cls] else { return }
        let m = VMMethod(name: name, desc: desc, owner: c, access: isStatic ? 0x0109 : 0x0101, code: nil, native: fn, dex: nil)
        c.methods[name + desc] = m
        c.virtualCache.removeAll()
        buildVTable(c)
    }

    /// "java.util.List" → "Ljava/util/List;"
    func descriptor(fromJavaName n: String) -> String {
        if n.hasPrefix("[") { return n.map { $0 == "." ? "/" : $0 }.reduce("") { $0 + String($1) } }
        return "L" + n.map { $0 == "." ? "/" : $0 }.reduce("") { $0 + String($1) } + ";"
    }
}

extension Builtins {
    static func installLibcoreSupport(_ vm: VM) {
        let CLS = "Ljava/lang/Class;"
        func classOf(_ vm: VM, _ a: Int) -> VMClass { (vm.aR(a, 0) as! VMClassObject).of }

        // --- Class ---
        let forName: NativeFn = { vm, a in
            let n = try vm.nnS(vm.aR(a, 0)).string
            // java.nio.file（UnixNativeDispatcher）は動かないので「無い」と答える。
            // okio はこれを見て java.io.File の道（動く）を使う（Coil の画像の保存など）
            if n == "java.nio.file.Files" { throw try vm.makeThrow("Ljava/lang/ClassNotFoundException;", n) }
            do { vm.ret(try vm.classObject(vm.findClass(vm.descriptor(fromJavaName: n)))) }
            catch is JavaThrow { throw try vm.makeThrow("Ljava/lang/ClassNotFoundException;", n) }
        }
        vm.addNative(CLS, "forName", "(Ljava/lang/String;)\(CLS)", isStatic: true, forName)
        vm.addNative(CLS, "forName", "(Ljava/lang/String;ZLjava/lang/ClassLoader;)\(CLS)", isStatic: true, forName)
        vm.addNative(CLS, "isInterface", "()Z") { vm, a in vm.ret(classOf(vm, a).isInterface) }
        vm.addNative(CLS, "isArray", "()Z") { vm, a in vm.ret(classOf(vm, a).isArray) }
        vm.addNative(CLS, "isPrimitive", "()Z") { vm, a in vm.ret(classOf(vm, a).name.count == 1) }
        // 直列化: クラスに static の初期化（<clinit>）があるか（serialVersionUID の計算に入る。本物の ObjectStreamClass の native）
        vm.natives["Ljava/io/ObjectStreamClass;", default: [:]]["hasStaticInitializer(Ljava/lang/Class;Z)Z"] = { vm, a in
            let c = (try vm.nn(vm.aR(a, 0)) as! VMClassObject).of
            vm.ret(c.methods.values.contains { $0.name == "<clinit>" && $0.owner === c })
        }
        // 自分で書いた interface（配列は本物と同じく Cloneable と Serializable）
        vm.addNative(CLS, "getInterfaces", "()[\(CLS)") { vm, a in
            let c = classOf(vm, a)
            let ifs = c.isArray ? [try vm.findClass("Ljava/lang/Cloneable;"), try vm.findClass("Ljava/io/Serializable;")] : c.interfaces
            let arr = try vm.newArray("[\(CLS)", ifs.count)
            for (i, k) in ifs.enumerated() { arr.r[i] = try vm.classObject(k) }
            vm.ret(arr)
        }
        // 一番近いアプリのクラスローダー（ObjectInputStream がクラスを探すのに使う）
        vm.natives["Ldalvik/system/VMStack;", default: [:]]["getClosestUserClassLoader()Ljava/lang/ClassLoader;"] = { vm, _ in vm.ret(try vm.appClassLoader()) }
        // int.class など（Void.TYPE・Integer.TYPE を作るときに使う）
        vm.addNative(CLS, "getPrimitiveClass", "(Ljava/lang/String;)\(CLS)", isStatic: true) { vm, a in
            let m = ["int": "I", "long": "J", "boolean": "Z", "byte": "B", "char": "C", "short": "S", "float": "F", "double": "D", "void": "V"]
            guard let d = m[try vm.nnS(vm.aR(a, 0)).string] else { vm.ret(nil as VMObject?); return }
            vm.ret(try vm.classObject(vm.findClass(d)))
        }
        // Java 16 の record（親が java.lang.Record で final）。ObjectOutputStream が見る
        vm.addNative(CLS, "isRecord", "()Z") { vm, a in let c = classOf(vm, a); vm.ret(c.superClass?.name == "Ljava/lang/Record;" && c.access & 0x10 != 0) }
        vm.addNative(CLS, "isEnum", "()Z") { vm, a in vm.ret(classOf(vm, a).superClass?.name == "Ljava/lang/Enum;") }
        vm.addNative(CLS, "getComponentType", "()\(CLS)") { vm, a in vm.ret(try classOf(vm, a).componentType.map { try vm.classObject($0) }) }
        vm.addNative(CLS, "isAssignableFrom", "(\(CLS))Z") { vm, a in
            vm.ret((try vm.nn(vm.aR(a, 1)) as! VMClassObject).of.isSubclass(of: classOf(vm, a)))
        }
        vm.addNative(CLS, "asSubclass", "(\(CLS))\(CLS)") { vm, a in
            let me = classOf(vm, a), to = (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of
            guard me.isSubclass(of: to) else { throw try vm.makeThrow("Ljava/lang/ClassCastException;", me.javaName + " cannot be cast to " + to.javaName) }
            vm.ret(vm.aR(a, 0))
        }
        vm.addNative(CLS, "getModifiers", "()I") { vm, a in
            // 本物と同じ: 入れ子のクラスは InnerClass 注釈の accessFlags（static などはこちらにしか無い）
            let c = classOf(vm, a)
            if let ic = vm.innerClassInfo(c) { vm.ret(Int32(truncatingIfNeeded: ic.flags & 0xffff)); return }
            vm.ret(Int32(bitPattern: c.access & 0xffff))
        }
        vm.addNative(CLS, "getAccessFlags", "()I") { vm, a in vm.ret(Int32(bitPattern: classOf(vm, a).access)) }
        vm.addNative(CLS, "hashCode", "()I") { vm, a in vm.ret(vm.identityHash(vm.aR(a, 0)!)) }
        vm.addNative(CLS, "getClassLoader", "()Ljava/lang/ClassLoader;") { vm, a in
            if VM.realFramework {
                // 本物と同じ: プリミティブは null、アプリの dex のクラスはアプリの ClassLoader、ほかは BootClassLoader
                let c = classOf(vm, a)
                if c.name.count == 1 { vm.ret(nil as VMObject?); return }
                var e = c; while e.isArray, let ct = e.componentType { e = ct }
                if let d = e.dex, vm.appDexes.contains(ObjectIdentifier(d)), let l = vm.classLoaderObj { vm.ret(l); return }
                vm.ret(try vm.bootClassLoader()); return
            }
            vm.ret(try vm.appClassLoader())
        }
        // jar の中のファイルは無いことにする（本物モードは libcore の本物: BootClassLoader → VMClassLoader → jar を開く）
        if VM.realFramework {
            // 本物の Class.getResource(AsStream): 名前をパッケージの場所に直し（/ で始まれば頭の / を取る）、クラスの ClassLoader に聞く
            func resolve(_ vm: VM, _ a: Int) throws -> VMObject {
                var name = try vm.nnS(vm.aR(a, 1)).string
                if name.hasPrefix("/") { name.removeFirst() }
                else {
                    var c = classOf(vm, a); while c.isArray, let ct = c.componentType { c = ct }
                    let jn = c.javaName
                    if let dot = jn.lastIndex(of: ".") { name = String(jn[..<dot].map { $0 == "." ? "/" : $0 }) + "/" + name }
                }
                return vm.str(name)
            }
            func ask(_ vm: VM, _ a: Int, _ m: String, _ sys: String) throws {
                let name = try resolve(vm, a)
                try vm.invokeVirtual(vm.aR(a, 0)!, "getClassLoader()Ljava/lang/ClassLoader;")
                if let cl = vm.retR { try vm.invokeVirtual(cl, m, args: [.ref(name)]); return }
                let CL = try vm.findClass("Ljava/lang/ClassLoader;"); try vm.ensureInit(CL)
                _ = try vm.invoke(CL.findMethod(sys)!, args: [.ref(name)])
            }
            vm.addNative(CLS, "getResourceAsStream", "(Ljava/lang/String;)Ljava/io/InputStream;") { vm, a in
                try ask(vm, a, "getResourceAsStream(Ljava/lang/String;)Ljava/io/InputStream;", "getSystemResourceAsStream(Ljava/lang/String;)Ljava/io/InputStream;")
            }
            vm.addNative(CLS, "getResource", "(Ljava/lang/String;)Ljava/net/URL;") { vm, a in
                try ask(vm, a, "getResource(Ljava/lang/String;)Ljava/net/URL;", "getSystemResource(Ljava/lang/String;)Ljava/net/URL;")
            }
        }
        if !VM.realFramework {
            vm.addNative(CLS, "getResourceAsStream", "(Ljava/lang/String;)Ljava/io/InputStream;") { vm, _ in vm.ret(nil as VMObject?) }
            vm.addNative(CLS, "getResource", "(Ljava/lang/String;)Ljava/net/URL;") { vm, _ in vm.ret(nil as VMObject?) }
        }
        vm.addNative(CLS, "cast", "(Ljava/lang/Object;)Ljava/lang/Object;") { vm, a in
            let c = classOf(vm, a)
            if let o = vm.aR(a, 1), !o.cls.isSubclass(of: c) {
                throw try vm.makeThrow("Ljava/lang/ClassCastException;", "\(o.cls.javaName) cannot be cast to \(c.javaName)")
            }
            vm.ret(vm.aR(a, 1))
        }
        vm.addNative(CLS, "getEnumConstantsShared", "()[Ljava/lang/Object;") { vm, a in
            let c = classOf(vm, a)
            try vm.ensureInit(c)
            guard let m = c.methods["values()[" + c.name] else { vm.ret(nil as VMObject?); return }
            try vm.invoke(m, args: [])
        }
        vm.addNative(CLS, "getEnumConstants", "()[Ljava/lang/Object;") { vm, a in
            let c = classOf(vm, a)
            try vm.ensureInit(c)
            guard let m = c.methods["values()[" + c.name] else { vm.ret(nil as VMObject?); return }
            try vm.invoke(m, args: [])
        }
        vm.addNative(CLS, "newInstance", "()Ljava/lang/Object;") { vm, a in
            let c = classOf(vm, a)
            try vm.ensureInit(c)
            guard let ctor = c.methods["<init>()V"] else { throw try vm.makeThrow("Ljava/lang/InstantiationException;", c.javaName) }
            let o = vm.newObject(c)
            try vm.invoke(ctor, args: [.ref(o)])
            vm.ret(o)
        }
        vm.defineClass("Ljava/lang/InstantiationException;", super: "Ljava/lang/ReflectiveOperationException;")
        // 本物モードでは本物の java.lang.ClassLoader（core-oj）を使う（RealClassLoader.swift）
        if !VM.realFramework {
        vm.defineClass("Ljava/lang/ClassLoader;", access: 0x0401) { b in
            b.staticMethod("getSystemClassLoader", "()Ljava/lang/ClassLoader;") { vm, _ in vm.ret(try vm.appClassLoader()) }
            let load: NativeFn = { vm, a in
                let n = try vm.nnS(vm.aR(a, 1)).string
                do { vm.ret(try vm.classObject(vm.findClass(vm.descriptor(fromJavaName: n)))) }
                catch is JavaThrow { throw try vm.makeThrow("Ljava/lang/ClassNotFoundException;", n) }
            }
            b.method("loadClass", "(Ljava/lang/String;)Ljava/lang/Class;", load)
            b.method("loadClass", "(Ljava/lang/String;Z)Ljava/lang/Class;", load)
            b.method("getParent", "()Ljava/lang/ClassLoader;") { vm, _ in vm.ret(nil as VMObject?) }
            b.method("getResourceAsStream", "(Ljava/lang/String;)Ljava/io/InputStream;") { vm, _ in vm.ret(nil as VMObject?) }
            b.method("getResource", "(Ljava/lang/String;)Ljava/net/URL;") { vm, _ in vm.ret(nil as VMObject?) }
        }
        // ClassLoader は 1 つだけ（全部のクラスを VM が持っている）
        vm.defineClass("Ldexvm/AppClassLoader;", super: "Ljava/lang/ClassLoader;")
        } else {
            vm.installRealClassLoader()
        }

        installUnsafe(vm)
        installReflectField(vm)
        installReflectCtor(vm)
        installProxy(vm)
        installVarHandles(vm)
        installMemoryBulk(vm)
        installNativeMem(vm)
        vm.installRealParcel()
        vm.installRealOS()
        vm.installRealExit()
        vm.installRealAssets()
        vm.installRealGraphics()
        vm.installRealMatrix()
        vm.installRealRenderNode()
        vm.installRealPaint()
        vm.installRealPath()
        vm.installRealRegion()
        vm.installRealCanvas()
        vm.installRealVector()
        vm.installRealBitmap()
        vm.installRealSurface()
        vm.installRealInput()
        vm.installRealMotion()
        vm.installRealShader()
        vm.installRealInterpolator()
        vm.installRealZip()
        vm.installRealDeflater()
        vm.installNativeBN()
        if VM.realFramework { vm.installRealMedia(); vm.installAppCompat() }
        vm.installRealNioFs()
        vm.installRealAnimation()
        vm.installRealLineBreak()
        vm.installRealKeys()
        vm.installRealTracing()
        if VM.realFramework { vm.installAnnotations() }
        vm.installRealFonts()
        installFiles(vm)
        installThread(vm)
        installStringExtras(vm)
        installReplacements(vm)
        // 自作より libcore の方がそろっているもの
        vm.makeWeak("Ljava/util/Objects;")
        // WeakReference など: GC が無いので、ふつうの参照として持つ（referent のフィールド）
        func referent(_ vm: VM, _ o: VMObject) -> VMField? { o.cls.findField("referent") }
        vm.natives["Ljava/lang/ref/Reference;", default: [:]]["getReferent()Ljava/lang/Object;"] = { vm, a in
            let o = vm.aR(a, 0)!; vm.ret(referent(vm, o).map { o.fr[$0.slot] } ?? nil)
        }
        vm.natives["Ljava/lang/ref/Reference;", default: [:]]["clearReferent()V"] = { vm, a in
            let o = vm.aR(a, 0)!; if let f = referent(vm, o) { o.fr[f.slot] = nil }
        }
        vm.natives["Ljava/lang/ref/Reference;", default: [:]]["refersTo0(Ljava/lang/Object;)Z"] = { vm, a in
            let o = vm.aR(a, 0)!; vm.ret((referent(vm, o).map { o.fr[$0.slot] } ?? nil) === vm.aR(a, 1))
        }
        // 本物（ART）: getStackClass1 =「これを呼んだメソッド」を呼んだ所のクラス、getStackClass2 = そのもう 1 つ上。
        // native は frames に積まれないので、frames.last が「これを呼んだメソッド」（Reflection.getCallerClass など）。
        // 前の方式は 1 つずれた形で動いていたので、そのまま残す
        let up = VM.realFramework ? 1 : 0
        vm.natives["Ldalvik/system/VMStack;", default: [:]]["getStackClass2()Ljava/lang/Class;"] = { vm, _ in
            let f = vm.frames
            vm.ret(f.count >= 2 + up ? try vm.classObject(f[f.count - 2 - up].owner) : nil)
        }
        vm.natives["Ldalvik/system/VMStack;", default: [:]]["getStackClass1()Ljava/lang/Class;"] = { vm, _ in
            let f = vm.frames
            vm.ret(f.count >= 1 + up ? try vm.classObject(f[f.count - 1 - up].owner) : nil)
        }
        vm.natives["Ldalvik/system/VMStack;", default: [:]]["getCallingClassLoader()Ljava/lang/ClassLoader;"] = { vm, _ in vm.ret(nil as VMObject?) }
        // Thread.getStackTrace・Thread.getAllStackTraces が使う。今のスレッドなら動いているメソッドの並びから作る（行番号は無い）。
        // ほかのスレッドの並びは見られないので空にする
        vm.natives["Ldalvik/system/VMStack;", default: [:]]["getThreadStackTrace(Ljava/lang/Thread;)[Ljava/lang/StackTraceElement;"] = { vm, a in
            let t = vm.aR(a, 0)
            let mine = t == nil || vm.curThread?.obj == nil || vm.curThread?.obj === t
            guard mine, let c = try? vm.findClass("Ljava/lang/StackTraceElement;"),
                  let ctor = c.methods["<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;I)V"] else {
                vm.ret(try vm.newArray("[Ljava/lang/StackTraceElement;", 0)); return
            }
            try vm.ensureInit(c)
            let fs = Array(vm.frames.reversed().prefix(255))
            // ART と同じく、先頭はこの native（VMStack.getThreadStackTrace、行番号 -2 = Native Method）。
            // ログの道具には「[2] が呼んだ所」のように位置で数える物があるため
            let arr = try vm.newArray("[Ljava/lang/StackTraceElement;", fs.count + 1)
            let top = vm.newObject(c)
            try vm.invoke(ctor, args: [.ref(top), .ref(vm.str("dalvik.system.VMStack")), .ref(vm.str("getThreadStackTrace")), .ref(nil), .int(-2)])
            arr.r[0] = top
            for (j, m) in fs.enumerated() {
                let i = j + 1
                var cn = m.owner.name
                if cn.hasPrefix("L") && cn.hasSuffix(";") { cn = String(cn.dropFirst().dropLast()) }
                cn = String(cn.map { $0 == "/" ? "." : $0 })
                let e = vm.newObject(c)
                try vm.invoke(ctor, args: [.ref(e), .ref(vm.str(cn)), .ref(vm.str(m.name)), .ref(nil), .int(-1)])
                arr.r[i] = e
            }
            vm.ret(arr)
        }
        // java.lang.Runtime のメモリ（ART の値の決まり: maxMemory = 使ってよい上限、totalMemory = 今の Java の置き場、freeMemory = その空き）。
        // 上限は ActivityManager.getMemoryClass と同じ（256MB。Go 版は 128MB・largeHeap は 256MB。VM.javaHeapLimit）。今の量は Java の物と配列からの見積もり（malloc 全体ではない。
        // 全体には framework の dex なども入っていて、アプリが「Java のメモリがもう無い」と思ってしまうため）
        var maxHeap: Int64 { VM.javaHeapLimit }
        func heapUsed() -> Int64 { Int64(VMStats.arrayBytes) &+ Int64(VMStats.objects) &* 48 }
        func heapTotal() -> Int64 {
            let used = heapUsed()
            var t: Int64 = 32 << 20
            while t < used &+ (8 << 20) && t < maxHeap { t &*= 2 }
            return min(max(t, used), maxHeap)
        }
        vm.natives["Ljava/lang/Runtime;", default: [:]]["maxMemory()J"] = { vm, _ in vm.ret(maxHeap) }
        // largeHeap のアプリ: ActivityThread が呼ぶ（本物の VMRuntime の native）。上限を heapsize に上げる
        vm.natives["Ldalvik/system/VMRuntime;", default: [:]]["clearGrowthLimit()V"] = { _, _ in VM.growthLimitCleared = true }
        vm.natives["Ljava/lang/Runtime;", default: [:]]["totalMemory()J"] = { vm, _ in vm.ret(heapTotal()) }
        vm.natives["Ljava/lang/Runtime;", default: [:]]["freeMemory()J"] = { vm, _ in vm.ret(max(0, heapTotal() &- heapUsed())) }
        // System.gc・Runtime.gc: 使われなくなった物を片付ける（CycleGC.swift）
        vm.natives["Ljava/lang/Runtime;", default: [:]]["nativeGc()V"] = { vm, _ in
            if GCReg.enabled && !GCReg.running { _ = GCReg.collect(vm) }
        }
        vm.natives["Ljava/lang/Runtime;", default: [:]]["gc()V"] = { vm, _ in
            if GCReg.enabled && !GCReg.running { _ = GCReg.collect(vm) }
        }
        // 本物モード: OS のスレッドで本物の Thread を動かす（RealThreads.swift）
        if VM.realFramework { vm.installRealThreads() }
    }
}

// MARK: - Unsafe（フィールドの「場所」= 16 + 番号。配列は 16 + 添字。1 要素 = 1）

extension Builtins {
    static func installUnsafe(_ vm: VM) {
        for cls in ["Ljdk/internal/misc/Unsafe;", "Lsun/misc/Unsafe;"] {
            var t: [String: NativeFn] = [:]
            t["getArrayBaseOffsetForComponentType(Ljava/lang/Class;)I"] = { vm, _ in vm.ret(Int32(16)) }
            t["getArrayIndexScaleForComponentType(Ljava/lang/Class;)I"] = { vm, _ in vm.ret(Int32(1)) }
            t["addressSize()I"] = { vm, _ in vm.ret(Int32(4)) }
            t["pageSize()I"] = { vm, _ in vm.ret(Int32(4096)) }
            for f in ["fullFence()V", "loadFence()V", "storeFence()V"] { t[f] = { _, _ in } }
            t["objectFieldOffset(Ljava/lang/reflect/Field;)J"] = { vm, a in
                guard let f = (vm.aR(a, 1) as? VMFieldObject)?.field else { throw try vm.makeThrow("Ljava/lang/NullPointerException;") }
                vm.ret(Int64(16 + f.slot))
            }
            t["objectFieldOffset(Ljava/lang/Class;Ljava/lang/String;)J"] = { vm, a in
                let c = (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of
                let n = try vm.nnS(vm.aR(a, 2)).string
                guard let f = c.findField(n) else { throw try vm.makeThrow("Ljava/lang/InternalError;", n) }
                vm.ret(Int64(16 + f.slot))
            }
            t["allocateInstance(Ljava/lang/Class;)Ljava/lang/Object;"] = { vm, a in
                let c = (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of
                try vm.ensureInit(c)
                vm.ret(vm.newObject(c))
            }
            // 待つ: ほかの仕事を 1 つ進める。何も無くて、時間の決まりも無い待ちなら、永遠に来ないので例外にする
            t["park(ZJ)V"] = { vm, a in
                let absolute = vm.aI(a, 1) != 0, t = vm.aJ(a, 2)
                let wait: Int64? = absolute ? (t - vm.currentMillis()) * 1_000_000 : (t == 0 ? nil : t)
                if try vm.pumpOne(deadline: wait.map { vm.javaNanos() + $0 }) { vm.spinCount = 0; return }
                guard let w = wait else {
                    if VM.realFramework && !vm.threadStack.isEmpty { throw ThreadBlocked() }
                    throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "DexVM: deadlock (single thread, nothing to run)")
                }
                // 時間の決まった待ち: その間に動く仕事が無いので、待つ代わりに時計を進める（ほかに見る人はいない）
                vm.skipTime(nanos: w)
            }
            t["unpark(Ljava/lang/Object;)V"] = { _, _ in }

            // 読み書き: 数（I・J・Z・B・C・S・F・D は全部 Int64 のまま）と参照
            // 場所が範囲の外（HiddenApiBypass などが ART の並びを当てにして別のクラスの場所を使う）なら、
            // ART の様に「何かの数」を読む代わりに 0・null を返し、書き込みは捨てる（VM ごと止めない）
            func getP(_ vm: VM, _ a: Int) throws -> Int64 {
                let o = try vm.nn(vm.aR(a, 1)); let i = Int(vm.aJ(a, 2)) - 16
                if let arr = o as? VMArray { return arr.p.indices.contains(i) ? arr.p[i] : 0 }
                return o.fp.indices.contains(i) ? o.fp[i] : 0
            }
            func putP(_ vm: VM, _ a: Int, _ v: Int64) throws {
                let o = try vm.nn(vm.aR(a, 1)); let i = Int(vm.aJ(a, 2)) - 16
                if let arr = o as? VMArray { if arr.p.indices.contains(i) { arr.p[i] = v } }
                else if o.fp.indices.contains(i) { o.fp[i] = v }
            }
            func getR(_ vm: VM, _ a: Int) throws -> VMObject? {
                let o = try vm.nn(vm.aR(a, 1)); let i = Int(vm.aJ(a, 2)) - 16
                if let arr = o as? VMArray { return arr.r.indices.contains(i) ? arr.r[i] : nil }
                return o.fr.indices.contains(i) ? o.fr[i] : nil
            }
            func putR(_ vm: VM, _ a: Int, _ v: VMObject?) throws {
                let o = try vm.nn(vm.aR(a, 1)); let i = Int(vm.aJ(a, 2)) - 16
                if let arr = o as? VMArray { if arr.r.indices.contains(i) { arr.r[i] = v } }
                else if o.fr.indices.contains(i) { o.fr[i] = v }
            }
            for ty in ["Int": "I", "Long": "J", "Boolean": "Z", "Byte": "B", "Char": "C", "Short": "S", "Float": "F", "Double": "D"] {
                let (name, d) = ty
                for sfx in ["", "Volatile"] {
                    t["get\(name)\(sfx)(Ljava/lang/Object;J)\(d)"] = { vm, a in vm.retP = try getP(vm, a) }
                    t["put\(name)\(sfx)(Ljava/lang/Object;J\(d))V"] = { vm, a in try putP(vm, a, vm.aJ(a, 4)) }
                }
            }
            t["putOrderedInt(Ljava/lang/Object;JI)V"] = { vm, a in try putP(vm, a, vm.aJ(a, 4)) }
            t["putOrderedLong(Ljava/lang/Object;JJ)V"] = { vm, a in try putP(vm, a, vm.aJ(a, 4)) }
            for n in ["Object", "Reference"] {
                for sfx in ["", "Volatile"] {
                    t["get\(n)\(sfx)(Ljava/lang/Object;J)Ljava/lang/Object;"] = { vm, a in vm.ret(try getR(vm, a)) }
                    t["put\(n)\(sfx)(Ljava/lang/Object;JLjava/lang/Object;)V"] = { vm, a in try putR(vm, a, vm.aR(a, 4)) }
                }
            }
            t["putOrderedObject(Ljava/lang/Object;JLjava/lang/Object;)V"] = { vm, a in try putR(vm, a, vm.aR(a, 4)) }
            let casI: NativeFn = { vm, a in
                let cur = try getP(vm, a)
                if Int32(truncatingIfNeeded: cur) == vm.aI(a, 4) { try putP(vm, a, vm.aJ(a, 5)); vm.ret(true) } else { vm.ret(false) }
            }
            let casJ: NativeFn = { vm, a in
                if try getP(vm, a) == vm.aJ(a, 4) { try putP(vm, a, vm.aJ(a, 6)); vm.ret(true) } else { vm.ret(false) }
            }
            let casR: NativeFn = { vm, a in
                if try getR(vm, a) === vm.aR(a, 4) { try putR(vm, a, vm.aR(a, 5)); vm.ret(true) } else { vm.ret(false) }
            }
            t["compareAndSwapInt(Ljava/lang/Object;JII)Z"] = casI
            t["compareAndSetInt(Ljava/lang/Object;JII)Z"] = casI
            t["compareAndSwapLong(Ljava/lang/Object;JJJ)Z"] = casJ
            t["compareAndSetLong(Ljava/lang/Object;JJJ)Z"] = casJ
            t["compareAndSwapObject(Ljava/lang/Object;JLjava/lang/Object;Ljava/lang/Object;)Z"] = casR
            t["compareAndSetReference(Ljava/lang/Object;JLjava/lang/Object;Ljava/lang/Object;)Z"] = casR
            t["compareAndExchangeLong(Ljava/lang/Object;JJJ)J"] = { vm, a in
                let cur = try getP(vm, a)
                if cur == vm.aJ(a, 4) { try putP(vm, a, vm.aJ(a, 6)) }
                vm.ret(cur)
            }
            vm.natives[cls, default: [:]].merge(t) { $1 }
        }
    }

    // MARK: java.lang.reflect.Field（自作）

    static func installReflectField(_ vm: VM) {
        let F = "Ljava/lang/reflect/Field;"
        vm.defineClass("Ljava/lang/reflect/AccessibleObject;") { b in
            b.method("setAccessible", "(Z)V") { _, _ in }
            b.method("isAccessible", "()Z") { vm, _ in vm.ret(true) }
        }
        let fc = vm.defineClass(F, super: "Ljava/lang/reflect/AccessibleObject;") { b in
            func fo(_ vm: VM, _ a: Int) -> VMField { (vm.aR(a, 0) as! VMFieldObject).field }
            b.method("getName", "()Ljava/lang/String;") { vm, a in vm.ret(fo(vm, a).name) }
            b.method("getType", "()Ljava/lang/Class;") { vm, a in vm.ret(try vm.classObject(vm.findClass(fo(vm, a).type))) }
            b.method("getDeclaringClass", "()Ljava/lang/Class;") { vm, a in vm.ret(try vm.classObject(fo(vm, a).owner)) }
            b.method("getModifiers", "()I") { vm, a in vm.ret(Int32(bitPattern: fo(vm, a).access)) }
            b.method("getOffset", "()I") { vm, a in vm.ret(Int32(16 + fo(vm, a).slot)) }
            b.method("toString", "()Ljava/lang/String;") { vm, a in let f = fo(vm, a); vm.ret(f.owner.javaName + "." + f.name) }
            func target(_ vm: VM, _ f: VMField, _ o: VMObject?) throws -> VMObject? {
                // step56b: 止まった時の手がかり。まずフィールドだけ書き、次に相手のオブジェクトを書く（相手が壊れていて読んだ所で止まっても、どのフィールドかは残る）
                let tid = vm.curThread?.id ?? 0
                VM.crumb("Field \(f.owner.javaName).\(f.name)（型 \(f.type)・\(f.isStatic ? "static" : "slot \(f.slot)")）を読み書き・スレッド \(tid)・GC \(GCReg.runs) 回目のあと")
                if f.isStatic { try vm.ensureInit(f.owner); return nil }
                let x = try vm.nn(o)
                VM.crumb("Field \(f.owner.javaName).\(f.name)（型 \(f.type)・slot \(f.slot)）を \(x.cls.javaName) のオブジェクト（fr \(x.fr.count)・fp \(x.fp.count)）で読み書き・スレッド \(tid)・GC \(GCReg.runs) 回目のあと")
                // 本物の Java と同じく、フィールドを持たないクラスのオブジェクトなら IllegalArgumentException
                guard x.cls.isSubclass(of: f.owner) else {
                    throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Can not get/set \(f.owner.javaName).\(f.name) on \(x.cls.javaName)")
                }
                return x
            }
            b.method("get", "(Ljava/lang/Object;)Ljava/lang/Object;") { vm, a in
                let f = fo(vm, a); let o = try target(vm, f, vm.aR(a, 1))
                let isRef = f.type.hasPrefix("L") || f.type.hasPrefix("[")
                if isRef { vm.ret(o?.fr[f.slot] ?? f.owner.sr[f.slot]); return }
                let v = o?.fp[f.slot] ?? f.owner.sp[f.slot]
                let box: [String: String] = ["I": "Integer", "J": "Long", "Z": "Boolean", "B": "Byte", "C": "Character", "S": "Short", "F": "Float", "D": "Double"]
                let bc = try vm.findClass("Ljava/lang/\(box[f.type]!);")
                let b = vm.newObject(bc); b.fp[0] = v; vm.ret(b)
            }
            b.method("set", "(Ljava/lang/Object;Ljava/lang/Object;)V") { vm, a in
                let f = fo(vm, a); let o = try target(vm, f, vm.aR(a, 1))
                let isRef = f.type.hasPrefix("L") || f.type.hasPrefix("[")
                let v = vm.aR(a, 2)
                if isRef { if let o = o { o.fr[f.slot] = v } else { f.owner.sr[f.slot] = v }; return }
                let pv = try vm.nn(v).fp[0]
                if let o = o { o.fp[f.slot] = pv } else { f.owner.sp[f.slot] = pv }
            }
            for (n, d) in [("Int", "I"), ("Long", "J"), ("Boolean", "Z"), ("Float", "F"), ("Double", "D"), ("Byte", "B"), ("Char", "C"), ("Short", "S")] {
                b.method("get\(n)", "(Ljava/lang/Object;)\(d)") { vm, a in
                    let f = fo(vm, a); let o = try target(vm, f, vm.aR(a, 1))
                    vm.retP = o?.fp[f.slot] ?? f.owner.sp[f.slot]
                }
                b.method("set\(n)", "(Ljava/lang/Object;\(d))V") { vm, a in
                    let f = fo(vm, a); let o = try target(vm, f, vm.aR(a, 1))
                    if let o = o { o.fp[f.slot] = vm.aJ(a, 2) } else { f.owner.sp[f.slot] = vm.aJ(a, 2) }
                }
            }
        }
        _ = fc
        let CLS = "Ljava/lang/Class;"
        func classOf(_ vm: VM, _ a: Int) -> VMClass { (vm.aR(a, 0) as! VMClassObject).of }
        func fieldObj(_ vm: VM, _ f: VMField) throws -> VMFieldObject {
            VMFieldObject(cls: try vm.findClass(F), field: f)
        }
        vm.addNative(CLS, "getDeclaredField", "(Ljava/lang/String;)\(F)") { vm, a in
            let c = classOf(vm, a), n = try vm.nnS(vm.aR(a, 1)).string
            guard let f = c.fields[n] else { throw try vm.makeThrow("Ljava/lang/NoSuchFieldException;", n) }
            vm.ret(try fieldObj(vm, f))
        }
        vm.addNative(CLS, "getField", "(Ljava/lang/String;)\(F)") { vm, a in
            let c = classOf(vm, a), n = try vm.nnS(vm.aR(a, 1)).string
            guard let f = c.findField(n) else { throw try vm.makeThrow("Ljava/lang/NoSuchFieldException;", n) }
            vm.ret(try fieldObj(vm, f))
        }
        var packages: [String: VMObject] = [:]
        vm.addNative(CLS, "getPackage", "()Ljava/lang/Package;") { vm, a in
            let c = classOf(vm, a)
            guard c.name.hasPrefix("L"), let i = c.javaName.lastIndex(of: ".") else { vm.ret(nil as VMObject?); return }
            let pn = String(c.javaName[..<i])
            if let p = packages[pn] { vm.ret(p); return }
            let pc = try vm.findClass("Ljava/lang/Package;"); try vm.ensureInit(pc)
            let p = vm.newObject(pc)
            let S = "Ljava/lang/String;"
            _ = try vm.invoke(pc.findMethod("<init>(\(S)\(S)\(S)\(S)\(S)\(S)\(S)Ljava/net/URL;Ljava/lang/ClassLoader;)V")!,
                              args: [.ref(p), .ref(vm.str(pn))] + Array(repeating: VM.Arg.ref(nil), count: 8))
            packages[pn] = p
            vm.ret(p)
        }
        vm.addNative(CLS, "getPackageName", "()Ljava/lang/String;") { vm, a in
            let n = classOf(vm, a).javaName
            vm.ret(n.lastIndex(of: ".").map { String(n[..<$0]) } ?? "")
        }
        vm.addNative(CLS, "getFields", "()[\(F)") { vm, a in
            // public なフィールド（親クラスのも）
            var fs: [VMField] = []
            var k: VMClass? = classOf(vm, a)
            while let c = k {
                fs += c.fields.values.sorted { ($0.isStatic ? 1 : 0, $0.slot) < ($1.isStatic ? 1 : 0, $1.slot) }
                k = c.superClass
            }
            let arr = try vm.newArray("[" + F, fs.count)
            for (i, f) in fs.enumerated() { arr.r[i] = try fieldObj(vm, f) }
            vm.ret(arr)
        }
        vm.addNative(CLS, "getDeclaredFields", "()[\(F)") { vm, a in
            let c = classOf(vm, a)
            let fs = c.fields.values.sorted { ($0.isStatic ? 1 : 0, $0.slot) < ($1.isStatic ? 1 : 0, $1.slot) }
            let arr = try vm.newArray("[" + F, fs.count)
            for (i, f) in fs.enumerated() { arr.r[i] = try fieldObj(vm, f) }
            vm.ret(arr)
        }
        vm.defineClass("Ljava/lang/NoSuchFieldException;", super: "Ljava/lang/ReflectiveOperationException;")
        vm.defineClass("Ljava/lang/InternalError;", super: "Ljava/lang/VirtualMachineError;")
    }

    // MARK: Thread（自作。今は 1 本だけ。start() は後で順番に動かす）

    /// スレッドの組（作る時に渡された組。無ければ本物の libcore の主の組 ThreadGroup.mainThreadGroup）
    static func groupOf(_ vm: VM, _ o: VMObject) throws -> VMObject? {
        if let f = o.cls.findField("group"), let g = o.fr[f.slot] { return g }
        guard let c = try? vm.findClass("Ljava/lang/ThreadGroup;") else { return nil }
        try vm.ensureInit(c)
        if let f = c.findField("mainThreadGroup") ?? c.findField("systemThreadGroup") { return c.sr[f.slot] }
        return nil
    }

    static func installThread(_ vm: VM) {
        let T = "Ljava/lang/Thread;"
        vm.defineClass(T, interfaces: ["Ljava/lang/Runnable;"]) { b in
            b.field("target", "Ljava/lang/Runnable;")
            b.field("name", "Ljava/lang/String;")
            b.field("daemon", "Z")
            // ThreadLocal（libcore）が使う
            b.field("threadLocals", "Ljava/lang/ThreadLocal$ThreadLocalMap;")
            b.field("inheritableThreadLocals", "Ljava/lang/ThreadLocal$ThreadLocalMap;")
            // LockSupport・ThreadLocalRandom が Unsafe で触る
            b.field("parkBlocker", "Ljava/lang/Object;")
            b.field("threadLocalRandomSeed", "J")
            b.field("threadLocalRandomProbe", "I")
            b.field("threadLocalRandomSecondarySeed", "I")
            b.method("<init>", "()V") { _, _ in }
            // nio の割り込みの仕組み（スレッド 1 本なので覚えなくてよい）
            b.staticMethod("blockedOn", "(Lsun/nio/ch/Interruptible;)V") { _, _ in }
            b.method("<init>", "(Ljava/lang/Runnable;)V") { vm, a in vm.aR(a, 0)!.fr[0] = vm.aR(a, 1) }
            b.method("<init>", "(Ljava/lang/Runnable;Ljava/lang/String;)V") { vm, a in
                let o = vm.aR(a, 0)!; o.fr[0] = vm.aR(a, 1); o.fr[1] = vm.aR(a, 2)
            }
            b.method("<init>", "(Ljava/lang/String;)V") { vm, a in vm.aR(a, 0)!.fr[1] = vm.aR(a, 1) }
            b.method("run", "()V") { vm, a in
                if let r = vm.aR(a, 0)!.fr[0] { try vm.invokeVirtual(r, "run()V") }
            }
            b.method("isVirtual", "()Z") { vm, _ in vm.ret(false) }
            // ThreadPoolExecutor は start(ThreadContainer) で始める（入れ物は見ない）
            b.method("start", "(Ljdk/internal/vm/ThreadContainer;)V") { vm, a in try vm.invokeVirtual(vm.aR(a, 0)!, "start()V") }
            // getState: start 前は NEW、動かし終わったら TERMINATED、それ以外は RUNNABLE（ThreadPoolExecutor が見る）
            b.method("getState", "()Ljava/lang/Thread$State;") { vm, a in
                let o = vm.aR(a, 0)!
                let started = o.cls.findField("started").map { o.fp[$0.slot] } ?? 0
                let name = o === vm.mainThread ? "RUNNABLE" : (started == 0 ? "NEW" : (started == 2 ? "TERMINATED" : "RUNNABLE"))
                vm.ret(try vm.staticR("Ljava/lang/Thread$State;", name))
            }
            b.method("start", "()V") { vm, a in
                // 別のスレッドは無いので、今の仕事が終わってから順番に動かす
                if vm.androidEnv != nil {
                    let c = try vm.findClass("Ldexvm/ThreadStart;"); try vm.ensureInit(c)
                    let o = vm.newObject(c)
                    try vm.invoke(c.findMethod("<init>(Ljava/lang/Thread;)V")!, args: [.ref(o), .ref(vm.aR(a, 0)!)])
                    vm.post(o, delay: 0)
                }
                else if VM.realFramework {
                    let th = vm.aR(a, 0)!
                    if let f = th.cls.findField("started") { th.fp[f.slot] = 1 }
                    vm.realThreads.append(th)
                }
                else { try vm.invokeVirtual(vm.aR(a, 0)!, "run()V") }
            }
            b.method("getName", "()Ljava/lang/String;") { vm, a in vm.ret(vm.aR(a, 0)!.fr[1] ?? vm.str("main")) }
            b.method("setName", "(Ljava/lang/String;)V") { vm, a in vm.aR(a, 0)!.fr[1] = vm.aR(a, 1) }
            b.method("setDaemon", "(Z)V") { vm, a in vm.aR(a, 0)!.fp[2] = vm.aJ(a, 1) }
            b.method("isDaemon", "()Z") { vm, a in vm.retP = vm.aR(a, 0)!.fp[2] }
            b.method("setPriority", "(I)V") { _, _ in }
            let tid: NativeFn = { vm, a in
                let o = vm.aR(a, 0)!
                vm.ret(o === vm.mainThread || vm.mainThread == nil ? Int64(1) : Int64(2 + (ObjectIdentifier(o).hashValue & 0xffffff)))
            }
            b.method("getId", "()J", tid)
            b.method("threadId", "()J", tid)
            b.method("interrupt", "()V") { _, _ in }
            b.method("isInterrupted", "()Z") { vm, _ in vm.ret(false) }
            // main は生きている（ExoPlayer は Looper のスレッドが生きているかを見る）。ほかは start で順番に動かして終わっている扱い
            b.method("isAlive", "()Z") { vm, a in
                let o = vm.aR(a, 0)!
                vm.ret(o === vm.mainThread || (VM.realFramework && o.cls.findField("started").map { o.fp[$0.slot] } == 1))
            }
            b.method("join", "()V") { _, _ in }
            b.method("getContextClassLoader", "()Ljava/lang/ClassLoader;") { vm, _ in vm.ret(try vm.appClassLoader()) }
            b.field("handler", "Ljava/lang/Thread$UncaughtExceptionHandler;")
            b.field("started", "Z")
            b.field("group", "Ljava/lang/ThreadGroup;")
            // ThreadGroup のついた作り方（Executors.defaultThreadFactory など）。本物モードの libcore が使う
            let TG = "Ljava/lang/ThreadGroup;"
            func setG(_ vm: VM, _ o: VMObject, _ g: VMObject?, _ r: VMObject?, _ n: VMObject?) {
                if let f = o.cls.findField("group") { o.fr[f.slot] = g }
                o.fr[0] = r
                if let n = n { o.fr[1] = n }
            }
            b.method("<init>", "(\(TG)Ljava/lang/Runnable;)V") { vm, a in setG(vm, vm.aR(a, 0)!, vm.aR(a, 1), vm.aR(a, 2), nil) }
            b.method("<init>", "(\(TG)Ljava/lang/String;)V") { vm, a in setG(vm, vm.aR(a, 0)!, vm.aR(a, 1), nil, vm.aR(a, 2)) }
            b.method("<init>", "(\(TG)Ljava/lang/Runnable;Ljava/lang/String;)V") { vm, a in setG(vm, vm.aR(a, 0)!, vm.aR(a, 1), vm.aR(a, 2), vm.aR(a, 3)) }
            b.method("<init>", "(\(TG)Ljava/lang/Runnable;Ljava/lang/String;J)V") { vm, a in setG(vm, vm.aR(a, 0)!, vm.aR(a, 1), vm.aR(a, 2), vm.aR(a, 3)) }
            b.method("getThreadGroup", "()\(TG)") { vm, a in
                let o = vm.aR(a, 0)!
                if let f = o.cls.findField("group"), let g = o.fr[f.slot] { vm.ret(g); return }
                // 本物の libcore: 主のスレッドの組（ThreadGroup.mainThreadGroup）
                if VM.realFramework, let c = try? vm.findClass(TG) {
                    try vm.ensureInit(c)
                    if let f = c.findField("mainThreadGroup") ?? c.findField("systemThreadGroup") { vm.ret(c.sr[f.slot]); return }
                }
                vm.ret(nil as VMObject?)
            }
            b.staticField("defaultHandler", "Ljava/lang/Thread$UncaughtExceptionHandler;")
            let UH = "Ljava/lang/Thread$UncaughtExceptionHandler;"
            b.method("setUncaughtExceptionHandler", "(\(UH))V") { vm, a in
                let o = vm.aR(a, 0)!; if let f = o.cls.findField("handler") { o.fr[f.slot] = vm.aR(a, 1) }
            }
            b.method("getUncaughtExceptionHandler", "()\(UH)") { vm, a in
                let o = vm.aR(a, 0)!
                if let h = o.cls.findField("handler").flatMap({ o.fr[$0.slot] }) { vm.ret(h); return }
                // 本物は係が無ければ ThreadGroup（null にはならない）。本物モード（libcore の ThreadGroup がある）ではその組を返す:
                // ThreadGroup.uncaughtException が Thread.getDefaultUncaughtExceptionHandler（KillApplicationHandler）に回す
                if VM.realFramework, let g = try Builtins.groupOf(vm, o) { vm.ret(g); return }
                if let c = try? vm.findClass("Ldexvm/GroupHandler;") {
                    try vm.ensureInit(c); vm.ret(c.findField("INSTANCE").map { c.sr[$0.slot] } ?? nil)
                } else { vm.ret(nil as VMObject?) }
            }
            // 本物の libcore と同じ: 先に呼ぶ係（RuntimeInit の LoggingHandler が入る）と、受け止められなかった例外を係に渡す入口。
            // スレッドなしの版はこの自作の Thread を使うので、これが無いと例外の係を入れられず、落ちるはずのアプリが落ちない（step65）
            b.staticField("preHandler", UH)
            b.staticMethod("setUncaughtExceptionPreHandler", "(\(UH))V") { vm, a in
                let c = try vm.findClass(T); c.sr[c.fields["preHandler"]!.slot] = vm.aR(a, 0)
            }
            b.staticMethod("getUncaughtExceptionPreHandler", "()\(UH)") { vm, _ in
                let c = try vm.findClass(T); vm.ret(c.sr[c.fields["preHandler"]!.slot])
            }
            b.method("dispatchUncaughtException", "(Ljava/lang/Throwable;)V") { vm, a in
                let o = vm.aR(a, 0)!, e = vm.aR(a, 1)
                let c = try vm.findClass(T)
                let ue = "uncaughtException(Ljava/lang/Thread;Ljava/lang/Throwable;)V"
                if let pre = c.sr[c.fields["preHandler"]!.slot] {
                    // 本物も先の係の RuntimeException・Error は捨てる
                    do { try vm.invokeVirtual(pre, ue, args: [.ref(o), .ref(e)]) } catch is JavaThrow {}
                }
                try vm.invokeVirtual(o, "getUncaughtExceptionHandler()\(UH)")
                if let h = vm.retR { try vm.invokeVirtual(h, ue, args: [.ref(o), .ref(e)]) }
            }
            b.staticMethod("setDefaultUncaughtExceptionHandler", "(\(UH))V") { vm, a in
                let c = try vm.findClass(T); c.sr[c.fields["defaultHandler"]!.slot] = vm.aR(a, 0)
            }
            b.staticMethod("getDefaultUncaughtExceptionHandler", "()\(UH)") { vm, _ in
                let c = try vm.findClass(T); vm.ret(c.sr[c.fields["defaultHandler"]!.slot])
            }
            b.method("setContextClassLoader", "(Ljava/lang/ClassLoader;)V") { _, _ in }
            b.method("getPriority", "()I") { vm, _ in vm.ret(Int32(5)) }
            b.method("getStackTrace", "()[Ljava/lang/StackTraceElement;") { vm, _ in vm.ret(try vm.newArray("[Ljava/lang/StackTraceElement;", 0)) }
            b.method("join", "(J)V") { _, _ in }
            b.method("checkAccess", "()V") { _, _ in }
            b.method("toString", "()Ljava/lang/String;") { vm, a in vm.ret("Thread[" + (try vm.toJavaString(vm.aR(a, 0)!.fr[1] ?? vm.str("main"))) + ",5,main]") }
            b.staticMethod("currentThread", "()\(T)") { vm, _ in
                if vm.mainThread == nil {
                    let t = VMObject(cls: try vm.findClass(T)); t.fr[1] = vm.str("main"); vm.mainThread = t
                }
                vm.ret(vm.threadStack.last ?? vm.mainThread)
            }
            // 本物の libcore（ThreadLocalRandom など）は JavaLangAccess.currentCarrierThread を使う。仮想スレッドは無いので currentThread と同じ
            b.staticMethod("currentCarrierThread", "()\(T)") { vm, _ in
                if vm.mainThread == nil {
                    let t = VMObject(cls: try vm.findClass(T)); t.fr[1] = vm.str("main"); vm.mainThread = t
                }
                vm.ret(vm.threadStack.last ?? vm.mainThread)
            }
            // sleep: その間に来る仕事を動かし、残りは時計を進める
            func sleepNs(_ vm: VM, _ ns: Int64) throws {
                let end = vm.javaNanos() + max(0, ns)
                while vm.javaNanos() < end, try vm.pumpOne(deadline: end) {}
                vm.skipTime(nanos: end - vm.javaNanos())
            }
            b.staticMethod("sleep", "(J)V") { vm, a in try sleepNs(vm, vm.aJ(a, 0) * 1_000_000) }
            b.staticMethod("sleep", "(JI)V") { vm, a in try sleepNs(vm, vm.aJ(a, 0) * 1_000_000 + Int64(vm.aI(a, 2))) }
            b.staticMethod("yield", "()V") { _, _ in }
            // スレッドが 1 本なので、ほかのスレッドを待って回り続けるのは止める
            b.staticMethod("onSpinWait", "()V") { vm, _ in
                if try vm.pumpOne() { vm.spinCount = 0; return }
                vm.spinCount += 1
                if vm.spinCount % 100_000 == 0 { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "DexVM: spin wait (single thread)") }
            }
            b.staticMethod("interrupted", "()Z") { vm, _ in vm.ret(false) }
            b.staticMethod("holdsLock", "(Ljava/lang/Object;)Z") { vm, _ in vm.ret(true) }
        }
    }
}

/// java.lang.reflect.Constructor のオブジェクト
public final class VMCtorObject: VMObject {
    public let method: VMMethod
    /// 直列化用の写し（Constructor.serializationCopy）: 作るのはこのクラス、呼ぶのは method（親の引数なしコンストラクタ）
    public var instanceClass: VMClass?
    init(cls: VMClass, method: VMMethod) { self.method = method; super.init(cls: cls) }
}

/// "(ILjava/lang/String;[I)V" → ["I", "Ljava/lang/String;", "[I"]
func descParams(_ d: String) -> [String] {
    var out: [String] = []
    let c = Array(d.dropFirst().prefix { $0 != ")" })
    var i = 0
    while i < c.count {
        var j = i
        while c[j] == "[" { j += 1 }
        if c[j] == "L" { while c[j] != ";" { j += 1 } }
        out.append(String(c[i...j])); i = j + 1
    }
    return out
}

extension Builtins {
    /// java.lang.reflect.Proxy: インターフェースの全部のメソッドを InvocationHandler.invoke に回すクラスをその場で作る
    static func installProxy(_ vm: VM) {
        let P = "Ljava/lang/reflect/Proxy;"
        let box: [String: String] = ["I": "Integer", "J": "Long", "Z": "Boolean", "B": "Byte", "C": "Character", "S": "Short", "F": "Float", "D": "Double"]
        var made: [String: VMClass] = [:]
        func proxyClass(_ vm: VM, _ ifs: [VMClass]) throws -> VMClass {
            let key = ifs.map { $0.name }.joined(separator: ",")
            if let c = made[key] { return c }
            let pc = try vm.findClass(P); try vm.ensureInit(pc)
            let mc = try vm.findClass("Ljava/lang/reflect/Method;")
            let oc = try vm.findClass("Ljava/lang/Object;")
            // 回すメソッド: インターフェース（親のインターフェースも）の static でないもの + equals・hashCode・toString
            var ms: [String: VMMethod] = [:]
            var seen = Set<String>()
            func walk(_ c: VMClass) {
                if !seen.insert(c.name).inserted { return }
                for m in c.methods.values where !m.isStatic && m.name != "<init>" && m.name != "<clinit>" && ms[m.key] == nil { ms[m.key] = m }
                for i in c.interfaces { walk(i) }
            }
            for i in ifs { walk(i) }
            for k in ["equals(Ljava/lang/Object;)Z", "hashCode()I", "toString()Ljava/lang/String;"] { if let m = oc.methods[k] { ms[k] = m } }
            let name = "L$Proxy\(made.count);"
            let c = vm.defineClass(name, super: P, interfaces: ifs.map { $0.name }, access: 0x0011) { b in
                for (_, m) in ms {
                    let target = m
                    let ps = descParams(m.desc)
                    let rt = String(m.desc[m.desc.index(after: m.desc.firstIndex(of: ")")!)...])
                    b.method(m.name, m.desc) { vm, a in
                        let me = vm.aR(a, 0)!
                        guard let hf = me.cls.findField("h"), let h = me.fr[hf.slot] else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", nil) }
                        let arr: VMObject?
                        if ps.isEmpty { arr = nil } else {
                            let ar = try vm.newArray("[Ljava/lang/Object;", ps.count)
                            var k = 1
                            for (i, t) in ps.enumerated() {
                                if let bn = box[t] {
                                    let bo = vm.newObject(try vm.findClass("Ljava/lang/\(bn);")); bo.fp[0] = vm.aJ(a, k); ar.r[i] = bo
                                    k += (t == "J" || t == "D") ? 2 : 1
                                } else { ar.r[i] = vm.aR(a, k); k += 1 }
                            }
                            arr = ar
                        }
                        try vm.invokeVirtual(h, "invoke(Ljava/lang/Object;Ljava/lang/reflect/Method;[Ljava/lang/Object;)Ljava/lang/Object;",
                                             args: [.ref(me), .ref(VMCtorObject(cls: mc, method: target)), .ref(arr)])
                        let r = vm.retR
                        if rt == "V" { return }
                        if box[rt] != nil { vm.retP = r?.fp.first ?? 0 } else { vm.ret(r) }
                    }
                }
            }
            made[key] = c
            return c
        }
        vm.natives[P, default: [:]]["newProxyInstance(Ljava/lang/ClassLoader;[Ljava/lang/Class;Ljava/lang/reflect/InvocationHandler;)Ljava/lang/Object;"] = { vm, a in
            let ifs = ((vm.aR(a, 1) as? VMArray)?.r ?? []).map { ($0 as! VMClassObject).of }
            let c = try proxyClass(vm, ifs)
            let o = vm.newObject(c)
            guard let ctor = c.superClass?.findMethod("<init>(Ljava/lang/reflect/InvocationHandler;)V") else { throw VMFatal(description: "Proxy の <init> がありません") }
            _ = try vm.invoke(ctor, args: [.ref(o), .ref(vm.aR(a, 2))])
            vm.ret(o)
        }
        vm.natives[P, default: [:]]["getProxyClass(Ljava/lang/ClassLoader;[Ljava/lang/Class;)Ljava/lang/Class;"] = { vm, a in
            let ifs = ((vm.aR(a, 1) as? VMArray)?.r ?? []).map { ($0 as! VMClassObject).of }
            vm.ret(try vm.classObject(proxyClass(vm, ifs)))
        }
        vm.natives[P, default: [:]]["isProxyClass(Ljava/lang/Class;)Z"] = { vm, a in
            vm.ret((vm.aR(a, 0) as? VMClassObject)?.of.name.hasPrefix("L$Proxy") ?? false)
        }
    }

    static func installReflectCtor(_ vm: VM) {
        let CLS = "Ljava/lang/Class;", K = "Ljava/lang/reflect/Constructor;"
        let kc = vm.defineClass(K, super: "Ljava/lang/reflect/AccessibleObject;") { b in
            func co(_ vm: VM, _ a: Int) -> VMMethod { (vm.aR(a, 0) as! VMCtorObject).method }
            b.method("getDeclaringClass", "()\(CLS)") { vm, a in vm.ret(try vm.classObject(co(vm, a).owner)) }
            b.method("getModifiers", "()I") { vm, a in vm.ret(Int32(bitPattern: co(vm, a).access & 0xffff)) }
            b.method("getParameterCount", "()I") { vm, a in vm.ret(Int32(descParams(co(vm, a).desc).count)) }
            b.method("getParameterTypes", "()[\(CLS)") { vm, a in
                let ps = descParams(co(vm, a).desc)
                let arr = try vm.newArray("[\(CLS)", ps.count)
                for (i, p) in ps.enumerated() { arr.r[i] = try vm.classObject(vm.findClass(p)) }
                vm.ret(arr)
            }
            b.method("newInstance", "([Ljava/lang/Object;)Ljava/lang/Object;") { vm, a in
                let m = co(vm, a)
                let ic = (vm.aR(a, 0) as! VMCtorObject).instanceClass ?? m.owner
                try vm.ensureInit(ic)
                let o = vm.newObject(ic)
                var args: [VM.Arg] = [.ref(o)]
                let given = (vm.aR(a, 1) as? VMArray)?.r ?? []
                for (i, p) in descParams(m.desc).enumerated() {
                    let v = i < given.count ? given[i] : nil
                    if p.hasPrefix("L") || p.hasPrefix("[") { args.append(.ref(v)) }
                    else { args.append(.int(v?.fp[0] ?? 0)); if p == "J" || p == "D" { args.append(.int(0)) } }
                }
                do { _ = try vm.invoke(m, args: args) } catch let t as JavaThrow { throw try reflectWrap(vm, t) }
                vm.ret(o)
            }
            b.method("toString", "()Ljava/lang/String;") { vm, a in vm.ret(co(vm, a).owner.javaName + ".<init>") }
            b.method("getName", "()Ljava/lang/String;") { vm, a in vm.ret(vm.str(co(vm, a).owner.javaName)) }
            b.method("isSynthetic", "()Z") { vm, a in vm.ret(co(vm, a).access & 0x1000 != 0) }
            b.method("isVarArgs", "()Z") { vm, a in vm.ret(co(vm, a).access & 0x80 != 0) }
            b.method("getExceptionTypes", "()[\(CLS)") { vm, _ in vm.ret(try vm.newArray("[\(CLS)", 0)) }
            b.method("getAnnotation", "(\(CLS))Ljava/lang/annotation/Annotation;") { vm, _ in vm.ret(nil as VMObject?) }
            b.method("isAnnotationPresent", "(\(CLS))Z") { vm, _ in vm.ret(false) }
            // 本物（ART）と同じ: 親の引数なしコンストラクタを呼んで、子のクラスの物を作る写し（ObjectInputStream が使う）
            b.method("serializationCopy", "(\(CLS)\(CLS))\(K)") { vm, a in
                let k = VMCtorObject(cls: vm.aR(a, 0)!.cls, method: co(vm, a))
                k.instanceClass = (vm.aR(a, 2) as? VMClassObject)?.of
                vm.ret(k)
            }
        }
        func ctors(_ c: VMClass) -> [VMMethod] { c.methods.values.filter { $0.name == "<init>" }.sorted { $0.desc < $1.desc } }
        let get: NativeFn = { vm, a in
            let c = (vm.aR(a, 0) as! VMClassObject).of
            let want = ((vm.aR(a, 1) as? VMArray)?.r ?? []).map { ($0 as! VMClassObject).of.name }
            guard let m = ctors(c).first(where: { descParams($0.desc) == want }) else {
                throw try vm.makeThrow("Ljava/lang/NoSuchMethodException;", c.javaName + ".<init>(" + want.joined(separator: ",") + ")")
            }
            vm.ret(VMCtorObject(cls: kc, method: m))
        }
        vm.addNative(CLS, "getDeclaredConstructor", "([\(CLS))\(K)", get)
        vm.addNative(CLS, "getConstructor", "([\(CLS))\(K)", get)
        let all: NativeFn = { vm, a in
            let c = (vm.aR(a, 0) as! VMClassObject).of
            let ms = ctors(c)
            let arr = try vm.newArray("[\(K)", ms.count)
            for (i, m) in ms.enumerated() { arr.r[i] = VMCtorObject(cls: kc, method: m) }
            vm.ret(arr)
        }
        vm.addNative(CLS, "getDeclaredConstructors", "()[\(K)", all)
        vm.addNative(CLS, "getConstructors", "()[\(K)", all)

        // Method
        let M = "Ljava/lang/reflect/Method;"
        let box: [String: String] = ["I": "Integer", "J": "Long", "Z": "Boolean", "B": "Byte", "C": "Character", "S": "Short", "F": "Float", "D": "Double"]
        let mc = vm.defineClass(M, super: "Ljava/lang/reflect/AccessibleObject;") { b in
            func mo(_ vm: VM, _ a: Int) -> VMMethod { (vm.aR(a, 0) as! VMCtorObject).method }
            b.method("getName", "()Ljava/lang/String;") { vm, a in vm.ret(mo(vm, a).name) }
            b.method("getDeclaringClass", "()\(CLS)") { vm, a in vm.ret(try vm.classObject(mo(vm, a).owner)) }
            b.method("getModifiers", "()I") { vm, a in vm.ret(Int32(bitPattern: mo(vm, a).access & 0xffff)) }
            b.method("getParameterCount", "()I") { vm, a in vm.ret(Int32(descParams(mo(vm, a).desc).count)) }
            b.method("getParameterTypes", "()[\(CLS)") { vm, a in
                let ps = descParams(mo(vm, a).desc)
                let arr = try vm.newArray("[\(CLS)", ps.count)
                for (i, p) in ps.enumerated() { arr.r[i] = try vm.classObject(vm.findClass(p)) }
                vm.ret(arr)
            }
            b.method("getReturnType", "()\(CLS)") { vm, a in
                let d = mo(vm, a).desc; vm.ret(try vm.classObject(vm.findClass(String(d[d.index(after: d.firstIndex(of: ")")!)...]))))
            }
            b.method("getAnnotation", "(\(CLS))Ljava/lang/annotation/Annotation;") { vm, _ in vm.ret(nil as VMObject?) }
            b.method("isAnnotationPresent", "(\(CLS))Z") { vm, _ in vm.ret(false) }
            b.method("isBridge", "()Z") { vm, a in vm.ret(mo(vm, a).access & 0x40 != 0) }
            b.method("isSynthetic", "()Z") { vm, a in vm.ret(mo(vm, a).access & 0x1000 != 0) }
            b.method("invoke", "(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;") { vm, a in
                var m = mo(vm, a)
                let isStatic = m.access & 0x8 != 0
                var args: [VM.Arg] = []
                if isStatic { try vm.ensureInit(m.owner) } else {
                    let o = try vm.nn(vm.aR(a, 1)); args.append(.ref(o))
                    if let v = o.cls.findVirtual(m.name + m.desc) { m = v }
                }
                let given = (vm.aR(a, 2) as? VMArray)?.r ?? []
                for (i, p) in descParams(m.desc).enumerated() {
                    let v = i < given.count ? given[i] : nil
                    if p.hasPrefix("L") || p.hasPrefix("[") { args.append(.ref(v)) }
                    else { args.append(.int(v?.fp[0] ?? 0)); if p == "J" || p == "D" { args.append(.int(0)) } }
                }
                // ART と同じく、呼ばれた側から見た呼び出し元を java.lang.reflect.Method にする
                // （Unsafe.getUnsafe などは「呼び出し元が framework のクラスか」を見る。HiddenApiBypass はこれを使う）
                let pushed = vm.depth < 2590 ? (try? vm.findClass("Ljava/lang/reflect/Method;"))?.methods["invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;"] : nil
                if let pm = pushed { vm.frameBuf[vm.depth] = Unmanaged.passUnretained(pm); vm.depth += 1 }
                defer { if pushed != nil { vm.depth -= 1 } }
                let r: Int64
                do { r = try vm.invoke(m, args: args) } catch let t as JavaThrow { throw try reflectWrap(vm, t) }
                let rt = String(m.desc[m.desc.index(after: m.desc.firstIndex(of: ")")!)...])
                if rt == "V" { vm.ret(nil as VMObject?) }
                else if let bn = box[rt] { let bo = vm.newObject(try vm.findClass("Ljava/lang/\(bn);")); bo.fp[0] = r; vm.ret(bo) }
                else { vm.ret(vm.retR) }
            }
            b.method("toString", "()Ljava/lang/String;") { vm, a in let m = mo(vm, a); vm.ret(m.owner.javaName + "." + m.name) }
        }
        func methods(_ c: VMClass) -> [VMMethod] {
            c.methods.values.filter { $0.name != "<init>" && $0.name != "<clinit>" }.sorted { ($0.name, $0.desc) < ($1.name, $1.desc) }
        }
        let getM: (Bool) -> NativeFn = { pub in { vm, a in
            let c = (vm.aR(a, 0) as! VMClassObject).of
            let n = try vm.nnS(vm.aR(a, 1)).string
            let want = ((vm.aR(a, 2) as? VMArray)?.r ?? []).map { ($0 as! VMClassObject).of.name }
            var k: VMClass? = c
            while let cc = k {
                if let m = methods(cc).first(where: { $0.name == n && descParams($0.desc) == want }) {
                    vm.ret(VMCtorObject(cls: mc, method: m)); return
                }
                k = pub ? cc.superClass : nil
            }
            throw try vm.makeThrow("Ljava/lang/NoSuchMethodException;", c.javaName + "." + n)
        } }
        vm.addNative(CLS, "getDeclaredMethod", "(Ljava/lang/String;[\(CLS))\(M)", getM(false))
        vm.addNative(CLS, "getMethod", "(Ljava/lang/String;[\(CLS))\(M)", getM(true))
        vm.addNative(CLS, "getDeclaredMethods", "()[\(M)") { vm, a in
            let ms = methods((vm.aR(a, 0) as! VMClassObject).of)
            let arr = try vm.newArray("[\(M)", ms.count)
            for (i, m) in ms.enumerated() { arr.r[i] = VMCtorObject(cls: mc, method: m) }
            vm.ret(arr)
        }
        // 本物の Class.getDeclaredMethodsUnchecked(publicOnly)（Class.getMethods などの中から呼ばれる）
        vm.addNative(CLS, "getDeclaredMethodsUnchecked", "(Z)[\(M)") { vm, a in
            let pub = vm.aI(a, 1) != 0
            let ms = methods((vm.aR(a, 0) as! VMClassObject).of).filter { !pub || $0.access & 0x1 != 0 }
            let arr = try vm.newArray("[\(M)", ms.count)
            for (i, m) in ms.enumerated() { arr.r[i] = VMCtorObject(cls: mc, method: m) }
            vm.ret(arr)
        }
        // getMethods: 自分・親・インターフェースの public なメソッド（同じ名前と型は子のものを先に）
        vm.addNative(CLS, "getMethods", "()[\(M)") { vm, a in
            let c = (vm.aR(a, 0) as! VMClassObject).of
            var seenKeys = Set<String>(), seenCls = Set<String>(), out: [VMMethod] = []
            func walk(_ k: VMClass) {
                if !seenCls.insert(k.name).inserted { return }
                for m in methods(k) where m.access & 0x1 != 0 && !(k.isInterface && m.isStatic && k !== c) {
                    if seenKeys.insert(m.name + m.desc).inserted { out.append(m) }
                }
                if let s = k.superClass { walk(s) }
                for i in k.interfaces { walk(i) }
            }
            walk(c)
            let arr = try vm.newArray("[\(M)", out.count)
            for (i, m) in out.enumerated() { arr.r[i] = VMCtorObject(cls: mc, method: m) }
            vm.ret(arr)
        }
    }
}

/// java.lang.reflect.Field のオブジェクト
public final class VMFieldObject: VMObject {
    public let field: VMField
    init(cls: VMClass, field: VMField) { self.field = field; super.init(cls: cls) }
}

// MARK: - ART の深い仕組み（VarHandle など）を使うクラスを、自作で置き換える

extension Builtins {
    static func installReplacements(_ vm: VM) {
        // 言語と国の 2 文字の一覧（Locale.getISOLanguages・getISOCountries）
        let isoLangs = "aa ab ae af ak am an ar as av ay az ba be bg bh bi bm bn bo br bs ca ce ch co cr cs cu cv cy da de dv dz ee el en eo es et eu fa ff fi fj fo fr fy ga gd gl gn gu gv ha he hi ho hr ht hu hy hz ia id ie ig ii ik io is it iu ja jv ka kg ki kj kk kl km kn ko kr ks ku kv kw ky la lb lg li ln lo lt lu lv mg mh mi mk ml mn mr ms mt my na nb nd ne ng nl nn no nr nv ny oc oj om or os pa pi pl ps pt qu rm rn ro ru rw sa sc sd se sg si sk sl sm sn so sq sr ss st su sv sw ta te tg th ti tk tl tn to tr ts tt tw ty ug uk ur uz ve vi vo wa wo xh yi yo za zh zu".split(separator: " ").map(String.init)
        let isoCountries = "AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM US UY UZ VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW".split(separator: " ").map(String.init)
        func strArray(_ vm: VM, _ l: [String]) throws -> VMObject {
            let arr = try vm.newArray("[Ljava/lang/String;", l.count) as! VMArray
            for (i, x) in l.enumerated() { arr.r[i] = vm.str(x) }
            return arr
        }
        // 2 文字 → 3 文字（ISO 639-2/T・3166-1 alpha-3）
        func pairs(_ t: String) -> [String: String] {
            var d: [String: String] = [:]
            for x in t.split(separator: " ") { let kv = x.split(separator: ":"); d[String(kv[0])] = String(kv[1]) }
            return d
        }
        let iso3L = pairs("aa:aar ab:abk ae:ave af:afr ak:aka am:amh an:arg ar:ara as:asm av:ava ay:aym az:aze ba:bak be:bel bg:bul bh:bih bi:bis bm:bam bn:ben bo:bod br:bre bs:bos ca:cat ce:che ch:cha co:cos cr:cre cs:ces cu:chu cv:chv cy:cym da:dan de:deu dv:div dz:dzo ee:ewe el:ell en:eng eo:epo es:spa et:est eu:eus fa:fas ff:ful fi:fin fj:fij fo:fao fr:fra fy:fry ga:gle gd:gla gl:glg gn:grn gu:guj gv:glv ha:hau he:heb hi:hin ho:hmo hr:hrv ht:hat hu:hun hy:hye hz:her ia:ina id:ind ie:ile ig:ibo ii:iii ik:ipk io:ido is:isl it:ita iu:iku ja:jpn jv:jav ka:kat kg:kon ki:kik kj:kua kk:kaz kl:kal km:khm kn:kan ko:kor kr:kau ks:kas ku:kur kv:kom kw:cor ky:kir la:lat lb:ltz lg:lug li:lim ln:lin lo:lao lt:lit lu:lub lv:lav mg:mlg mh:mah mi:mri mk:mkd ml:mal mn:mon mr:mar ms:msa mt:mlt my:mya na:nau nb:nob nd:nde ne:nep ng:ndo nl:nld nn:nno no:nor nr:nbl nv:nav ny:nya oc:oci oj:oji om:orm or:ori os:oss pa:pan pi:pli pl:pol ps:pus pt:por qu:que rm:roh rn:run ro:ron ru:rus rw:kin sa:san sc:srd sd:snd se:sme sg:sag si:sin sk:slk sl:slv sm:smo sn:sna so:som sq:sqi sr:srp ss:ssw st:sot su:sun sv:swe sw:swa ta:tam te:tel tg:tgk th:tha ti:tir tk:tuk tl:tgl tn:tsn to:ton tr:tur ts:tso tt:tat tw:twi ty:tah ug:uig uk:ukr ur:urd uz:uzb ve:ven vi:vie vo:vol wa:wln wo:wol xh:xho yi:yid yo:yor za:zha zh:zho zu:zul")
        let iso3C = pairs("AD:AND AE:ARE AF:AFG AG:ATG AI:AIA AL:ALB AM:ARM AO:AGO AQ:ATA AR:ARG AS:ASM AT:AUT AU:AUS AW:ABW AX:ALA AZ:AZE BA:BIH BB:BRB BD:BGD BE:BEL BF:BFA BG:BGR BH:BHR BI:BDI BJ:BEN BL:BLM BM:BMU BN:BRN BO:BOL BQ:BES BR:BRA BS:BHS BT:BTN BV:BVT BW:BWA BY:BLR BZ:BLZ CA:CAN CC:CCK CD:COD CF:CAF CG:COG CH:CHE CI:CIV CK:COK CL:CHL CM:CMR CN:CHN CO:COL CR:CRI CU:CUB CV:CPV CW:CUW CX:CXR CY:CYP CZ:CZE DE:DEU DJ:DJI DK:DNK DM:DMA DO:DOM DZ:DZA EC:ECU EE:EST EG:EGY EH:ESH ER:ERI ES:ESP ET:ETH FI:FIN FJ:FJI FK:FLK FM:FSM FO:FRO FR:FRA GA:GAB GB:GBR GD:GRD GE:GEO GF:GUF GG:GGY GH:GHA GI:GIB GL:GRL GM:GMB GN:GIN GP:GLP GQ:GNQ GR:GRC GS:SGS GT:GTM GU:GUM GW:GNB GY:GUY HK:HKG HM:HMD HN:HND HR:HRV HT:HTI HU:HUN ID:IDN IE:IRL IL:ISR IM:IMN IN:IND IO:IOT IQ:IRQ IR:IRN IS:ISL IT:ITA JE:JEY JM:JAM JO:JOR JP:JPN KE:KEN KG:KGZ KH:KHM KI:KIR KM:COM KN:KNA KP:PRK KR:KOR KW:KWT KY:CYM KZ:KAZ LA:LAO LB:LBN LC:LCA LI:LIE LK:LKA LR:LBR LS:LSO LT:LTU LU:LUX LV:LVA LY:LBY MA:MAR MC:MCO MD:MDA ME:MNE MF:MAF MG:MDG MH:MHL MK:MKD ML:MLI MM:MMR MN:MNG MO:MAC MP:MNP MQ:MTQ MR:MRT MS:MSR MT:MLT MU:MUS MV:MDV MW:MWI MX:MEX MY:MYS MZ:MOZ NA:NAM NC:NCL NE:NER NF:NFK NG:NGA NI:NIC NL:NLD NO:NOR NP:NPL NR:NRU NU:NIU NZ:NZL OM:OMN PA:PAN PE:PER PF:PYF PG:PNG PH:PHL PK:PAK PL:POL PM:SPM PN:PCN PR:PRI PS:PSE PT:PRT PW:PLW PY:PRY QA:QAT RE:REU RO:ROU RS:SRB RU:RUS RW:RWA SA:SAU SB:SLB SC:SYC SD:SDN SE:SWE SG:SGP SH:SHN SI:SVN SJ:SJM SK:SVK SL:SLE SM:SMR SN:SEN SO:SOM SR:SUR SS:SSD ST:STP SV:SLV SX:SXM SY:SYR SZ:SWZ TC:TCA TD:TCD TF:ATF TG:TGO TH:THA TJ:TJK TK:TKL TL:TLS TM:TKM TN:TUN TO:TON TR:TUR TT:TTO TV:TUV TW:TWN TZ:TZA UA:UKR UG:UGA UM:UMI US:USA UY:URY UZ:UZB VA:VAT VC:VCT VE:VEN VG:VGB VI:VIR VN:VNM VU:VUT WF:WLF WS:WSM YE:YEM YT:MYT ZA:ZAF ZM:ZMB ZW:ZWE")
        vm.natives["Llibcore/icu/ICU;", default: [:]]["getISO3Language(Ljava/lang/String;)Ljava/lang/String;"] = { vm, a in
            let t = try vm.toJavaString(vm.aR(a, 0)).lowercased()
            let lang = String(t.split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? "")
            vm.ret(vm.str(lang.count == 3 ? lang : (iso3L[lang] ?? "")))
        }
        vm.natives["Llibcore/icu/ICU;", default: [:]]["getISO3Country(Ljava/lang/String;)Ljava/lang/String;"] = { vm, a in
            let t = try vm.toJavaString(vm.aR(a, 0))
            let parts = t.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
            let cc = parts.count > 1 ? parts[parts.count - 1].uppercased() : ""
            vm.ret(vm.str(cc.count == 3 ? cc : (iso3C[cc] ?? "")))
        }
        vm.natives["Llibcore/icu/ICU;", default: [:]]["getISOLanguagesNative()[Ljava/lang/String;"] = { vm, _ in vm.ret(try strArray(vm, isoLangs)) }
        vm.natives["Llibcore/icu/ICU;", default: [:]]["getISOCountriesNative()[Ljava/lang/String;"] = { vm, _ in vm.ret(try strArray(vm, isoCountries)) }
        // ByteBuffer.allocateDirect: 今までのモードでは、ふつうの（配列の）ByteBuffer を返す
        // （本物モードは本物の DirectByteBuffer。中身は NativeMem の「C のメモリ」のまね = 配列）
        if !VM.realFramework { vm.natives["Ljava/nio/ByteBuffer;", default: [:]]["allocateDirect(I)Ljava/nio/ByteBuffer;"] = { vm, a in
            let c = try vm.findClass("Ljava/nio/ByteBuffer;"); try vm.ensureInit(c)
            try vm.invoke(c.findMethod("allocate(I)Ljava/nio/ByteBuffer;")!, args: [.int(Int64(vm.aI(a, 0)))])
        } }
        vm.defineClass("Ldalvik/system/VMRuntime;") { b in
            b.staticMethod("getRuntime", "()Ldalvik/system/VMRuntime;") { vm, _ in
                vm.ret(VMObject(cls: try vm.findClass("Ldalvik/system/VMRuntime;")))
            }
            b.method("getTargetSdkVersion", "()I") { vm, _ in vm.ret(Int32(37)) }
            b.staticMethod("getSdkVersion", "()I") { vm, _ in vm.ret(Int32(37)) }
            // arm64-v8a の機械のふり（Build.SUPPORTED_ABIS は 64 ビットの一覧から選ばれる）
            b.method("is64Bit", "()Z") { vm, _ in vm.ret(true) }
            b.method("vmInstructionSet", "()Ljava/lang/String;") { vm, _ in vm.ret("arm64") }
            b.staticMethod("getCurrentInstructionSet", "()Ljava/lang/String;") { vm, _ in vm.ret("arm64") }
            b.method("isJavaDebuggable", "()Z") { vm, _ in vm.ret(false) }
            b.method("isNativeDebuggable", "()Z") { vm, _ in vm.ret(false) }
            b.method("vmLibrary", "()Ljava/lang/String;") { vm, _ in vm.ret("libart.so") }
            b.method("vmVersion", "()Ljava/lang/String;") { vm, _ in vm.ret("2.1.0") }
            b.method("properties", "()[Ljava/lang/String;") { vm, _ in vm.ret(try vm.newArray("[Ljava/lang/String;", 0)) }
            b.method("getTargetHeapUtilization", "()F") { vm, _ in vm.ret(Float(0.75)) }
            b.method("setTargetHeapUtilization", "(F)F") { vm, _ in vm.ret(Float(0.75)) }
            b.method("setTargetSdkVersion", "(I)V") { _, _ in }
            b.method("clearGrowthLimit", "()V") { _, _ in VM.growthLimitCleared = true }
            b.method("clampGrowthLimit", "()V") { _, _ in }
            b.method("registerSensitiveThread", "()V") { _, _ in }
            b.method("setHiddenApiExemptions", "([Ljava/lang/String;)V") { _, _ in }
            b.method("setDisabledCompatChanges", "([J)V") { _, _ in }
            b.method("updateProcessState", "(I)V") { _, _ in }
            b.staticMethod("registerAppInfo", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;IZ)V") { _, _ in }
            b.staticMethod("setProcessPackageName", "(Ljava/lang/String;)V") { _, _ in }
            b.staticMethod("setProcessDataDirectory", "(Ljava/lang/String;)V") { _, _ in }
            b.staticMethod("getInstructionSet", "(Ljava/lang/String;)Ljava/lang/String;") { vm, _ in vm.ret("arm64") }
            b.method("newNonMovableArray", "(Ljava/lang/Class;I)Ljava/lang/Object;") { vm, a in
                let c = (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of
                vm.ret(try vm.newArray("[" + c.name, Int(vm.aI(a, 2))))
            }
            b.method("newUnpaddedArray", "(Ljava/lang/Class;I)Ljava/lang/Object;") { vm, a in
                let c = (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of
                vm.ret(try vm.newArray("[" + c.name, Int(vm.aI(a, 2))))
            }
            b.method("addressOf", "(Ljava/lang/Object;)J") { vm, a in
                guard let arr = vm.aR(a, 1) as? VMArray else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "not an array") }
                vm.ret(FWNative.addressOf(arr))
            }
            b.method("registerNativeAllocation", "(I)V") { _, _ in }
            b.method("registerNativeAllocation", "(J)V") { _, _ in }
            b.method("registerNativeFree", "(J)V") { _, _ in }
            b.method("notifyNativeAllocation", "()V") { _, _ in }
            b.staticMethod("getNotifyNativeInterval", "()I") { vm, _ in vm.ret(Int32(384)) }
            b.method("registerNativeFree", "(I)V") { _, _ in }
            b.staticMethod("isBootClassPathOnDisk", "(Ljava/lang/String;)Z") { vm, _ in vm.ret(false) }
            // Android 17 の VMRuntime の残り（ART の中の決まりごと。スレッド 1 本・GC なしなので何もしないか既定の値）
            for (name, desc, isStatic) in [
                ("setNonSdkApiUsageConsumer", "(Ljava/util/function/Consumer;)V", true), ("setDedupeHiddenApiWarnings", "(Z)V", true),
                ("setHiddenApiUsageLogger", "(Ldalvik/system/VMRuntime$HiddenApiUsageLogger;)V", true),
                ("setHiddenApiAccessLogSamplingRate", "(I)V", false), ("registerAppInfo", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;I)V", true),
                ("addPostCleanupCallback", "(Ljava/lang/Runnable;)V", false), ("removePostCleanupCallback", "(Ljava/lang/Runnable;)V", false),
                ("bootCompleted", "()V", true), ("resetJitCounters", "()V", true), ("onPostCleanup", "()V", true), ("runFinalization", "(J)V", true),
                ("notifyStartupCompleted", "()V", false), ("preloadDexCaches", "()V", false), ("requestConcurrentGC", "()V", false),
                ("requestHeapTrim", "()V", false), ("runFinalizationSync", "()V", false), ("runHeapTasks", "()V", false),
                ("startHeapTaskProcessor", "()V", false), ("stopHeapTaskProcessor", "()V", false), ("trimHeap", "()V", false),
                ("gcSoftReferences", "()V", false), ("trackExternalFree", "(J)V", false), ("notifyNativeAllocationsInternal", "()V", false),
                ("setDisabledCompatChangesNative", "([J)V", false), ("setTargetSdkVersionNative", "(I)V", false),
                ("nativeSetTargetHeapUtilization", "(F)V", false),
            ] as [(String, String, Bool)] {
                if isStatic { b.staticMethod(name, desc) { _, _ in } } else { b.method(name, desc) { _, _ in } }
            }
            b.method("trackExternalAllocation", "(J)Z") { vm, _ in vm.ret(true) }
            b.method("getExternalBytesAllocated", "()J") { vm, _ in vm.ret(Int64(0)) }
            b.method("getMinimumHeapSize", "()J") { vm, _ in vm.ret(Int64(0)) }
            b.method("setMinimumHeapSize", "(J)J") { vm, _ in vm.ret(Int64(0)) }
            b.method("getFinalizerTimeoutMs", "()J") { vm, _ in vm.ret(Int64(10000)) }
            b.method("isCheckJniEnabled", "()Z") { vm, _ in vm.ret(false) }
            b.method("bootClassPath", "()Ljava/lang/String;") { vm, _ in vm.ret("") }
            b.method("classPath", "()Ljava/lang/String;") { vm, _ in vm.ret("") }
            b.method("getThreadNiceness", "(Ljava/lang/Thread;)I") { vm, _ in vm.ret(Int32(0)) }
            b.method("setThreadNiceness", "(Ljava/lang/Thread;I)Z") { vm, _ in vm.ret(true) }
            b.staticMethod("getFullGcCount", "()J") { vm, _ in vm.ret(Int64(0)) }
            b.staticMethod("getSdkExtensionSLevel", "()I") { vm, _ in vm.ret(Int32(0)) }
            b.staticMethod("getSystemDaemonNiceness", "()I") { vm, _ in vm.ret(Int32(0)) }
            b.staticMethod("getIntSystemProperty", "(Ljava/lang/String;I)I") { vm, a in vm.ret(vm.aI(a, 1)) }
            b.staticMethod("is64BitAbi", "(Ljava/lang/String;)Z") { vm, a in vm.ret((vm.aR(a, 0) as? VMString)?.string.contains("64") ?? false) }
            b.staticMethod("is64BitInstructionSet", "(Ljava/lang/String;)Z") { vm, a in vm.ret((vm.aR(a, 0) as? VMString)?.string.contains("64") ?? false) }
            b.staticMethod("isValidClassLoaderContext", "(Ljava/lang/String;)Z") { vm, _ in vm.ret(true) }
            for f in ["isArtTestFlagEnabled", "isArtTestRwFlagEnabled", "isReadOnlyDynamicCodeLoadThrowExceptionEnabled",
                      "isReadOnlyDynamicCodeLoadWwLogEnabled", "isThrowErrorForWritableDclEnabled", "isVTrunkStableFlagEnabled"] {
                b.staticMethod(f, "()Z") { vm, _ in vm.ret(false) }
            }
            // アプリは APK の dex をそのまま動かす（AOT なし）
            b.staticMethod("getBaseApkOptimizationInfo", "()Ldalvik/system/DexFile$OptimizationInfo;") { vm, _ in
                let c = try vm.findClass("Ldalvik/system/DexFile$OptimizationInfo;"); try vm.ensureInit(c)
                let o = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>(Ljava/lang/String;Ljava/lang/String;)V")!, args: [.ref(o), .ref(vm.str("run-from-apk")), .ref(vm.str("unknown"))])
                vm.ret(o)
            }
        }

        // java.util.concurrent.atomic（1 スレッドなので、ただの入れ物）
        func atomic(_ name: String, _ prim: String?) {
            let desc = "Ljava/util/concurrent/atomic/\(name);"
            vm.defineClass(desc, super: prim == nil || prim == "Z" ? "Ljava/lang/Object;" : "Ljava/lang/Number;",
                           interfaces: ["Ljava/io/Serializable;"]) { b in
                if let p = prim {
                    b.field("value", p)
                    b.method("<init>", "()V") { _, _ in }
                    b.method("<init>", "(\(p))V") { vm, a in vm.aR(a, 0)!.fp[0] = vm.aJ(a, 1) }
                    b.method("get", "()\(p)") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
                    b.method("getPlain", "()\(p)") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
                    b.method("getAcquire", "()\(p)") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
                    for m in ["set", "lazySet", "setPlain", "setRelease"] {
                        b.method(m, "(\(p))V") { vm, a in vm.aR(a, 0)!.fp[0] = vm.aJ(a, 1) }
                    }
                    b.method("getAndSet", "(\(p))\(p)") { vm, a in let o = vm.aR(a, 0)!; vm.retP = o.fp[0]; o.fp[0] = vm.aJ(a, 1) }
                    let w = p == "J" ? 2 : 1
                    let cas: NativeFn = { vm, a in
                        let o = vm.aR(a, 0)!
                        if o.fp[0] == vm.aJ(a, 1) { o.fp[0] = vm.aJ(a, 1 + w); vm.ret(true) } else { vm.ret(false) }
                    }
                    b.method("compareAndSet", "(\(p)\(p))Z", cas)
                    b.method("weakCompareAndSet", "(\(p)\(p))Z", cas)
                    b.method("toString", "()Ljava/lang/String;") { vm, a in
                        let v = vm.aR(a, 0)!.fp[0]
                        vm.ret(p == "Z" ? (v != 0 ? "true" : "false") : String(v))
                    }
                    if p != "Z" {
                        func add(_ x: Int64, _ y: Int64) -> Int64 {
                            p == "I" ? Int64(Int32(truncatingIfNeeded: x) &+ Int32(truncatingIfNeeded: y)) : x &+ y
                        }
                        b.method("incrementAndGet", "()\(p)") { vm, a in let o = vm.aR(a, 0)!; o.fp[0] = add(o.fp[0], 1); vm.retP = o.fp[0] }
                        b.method("decrementAndGet", "()\(p)") { vm, a in let o = vm.aR(a, 0)!; o.fp[0] = add(o.fp[0], -1); vm.retP = o.fp[0] }
                        b.method("getAndIncrement", "()\(p)") { vm, a in let o = vm.aR(a, 0)!; vm.retP = o.fp[0]; o.fp[0] = add(o.fp[0], 1) }
                        b.method("getAndDecrement", "()\(p)") { vm, a in let o = vm.aR(a, 0)!; vm.retP = o.fp[0]; o.fp[0] = add(o.fp[0], -1) }
                        b.method("addAndGet", "(\(p))\(p)") { vm, a in let o = vm.aR(a, 0)!; o.fp[0] = add(o.fp[0], vm.aJ(a, 1)); vm.retP = o.fp[0] }
                        b.method("getAndAdd", "(\(p))\(p)") { vm, a in let o = vm.aR(a, 0)!; vm.retP = o.fp[0]; o.fp[0] = add(o.fp[0], vm.aJ(a, 1)) }
                        b.method("intValue", "()I") { vm, a in vm.ret(Int32(truncatingIfNeeded: vm.aR(a, 0)!.fp[0])) }
                        b.method("longValue", "()J") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
                        b.method("doubleValue", "()D") { vm, a in vm.ret(Double(vm.aR(a, 0)!.fp[0])) }
                        // 関数で更新（IntUnaryOperator など）
                        let T = p == "I" ? "Int" : "Long", ap = p == "I" ? "applyAsInt" : "applyAsLong"
                        func norm(_ v: Int64) -> Int64 { p == "I" ? Int64(Int32(truncatingIfNeeded: v)) : v }
                        let un: (Bool) -> NativeFn = { after in { vm, a in
                            let o = vm.aR(a, 0)!, old = o.fp[0]
                            try vm.invokeVirtual(try vm.nn(vm.aR(a, 1)), "\(ap)(\(p))\(p)", args: [.int(old)])
                            o.fp[0] = norm(vm.retP); vm.retP = after ? o.fp[0] : old
                        } }
                        b.method("updateAndGet", "(Ljava/util/function/\(T)UnaryOperator;)\(p)", un(true))
                        b.method("getAndUpdate", "(Ljava/util/function/\(T)UnaryOperator;)\(p)", un(false))
                        let bin: (Bool) -> NativeFn = { after in { vm, a in
                            let o = vm.aR(a, 0)!, old = o.fp[0], x = vm.aJ(a, 1)
                            try vm.invokeVirtual(try vm.nn(vm.aR(a, 1 + w)), "\(ap)(\(p)\(p))\(p)", args: [.int(old), .int(x)])
                            o.fp[0] = norm(vm.retP); vm.retP = after ? o.fp[0] : old
                        } }
                        b.method("accumulateAndGet", "(\(p)Ljava/util/function/\(T)BinaryOperator;)\(p)", bin(true))
                        b.method("getAndAccumulate", "(\(p)Ljava/util/function/\(T)BinaryOperator;)\(p)", bin(false))
                    }
                } else {
                    b.field("value", "Ljava/lang/Object;")
                    b.method("<init>", "()V") { _, _ in }
                    b.method("<init>", "(Ljava/lang/Object;)V") { vm, a in vm.aR(a, 0)!.fr[0] = vm.aR(a, 1) }
                    for m in ["get", "getPlain", "getAcquire"] {
                        b.method(m, "()Ljava/lang/Object;") { vm, a in vm.ret(vm.aR(a, 0)!.fr[0]) }
                    }
                    for m in ["set", "lazySet", "setPlain", "setRelease"] {
                        b.method(m, "(Ljava/lang/Object;)V") { vm, a in vm.aR(a, 0)!.fr[0] = vm.aR(a, 1) }
                    }
                    b.method("getAndSet", "(Ljava/lang/Object;)Ljava/lang/Object;") { vm, a in
                        let o = vm.aR(a, 0)!; vm.ret(o.fr[0]); o.fr[0] = vm.aR(a, 1)
                    }
                    let cas: NativeFn = { vm, a in
                        let o = vm.aR(a, 0)!
                        if o.fr[0] === vm.aR(a, 1) { o.fr[0] = vm.aR(a, 2); vm.ret(true) } else { vm.ret(false) }
                    }
                    b.method("compareAndSet", "(Ljava/lang/Object;Ljava/lang/Object;)Z", cas)
                    b.method("weakCompareAndSet", "(Ljava/lang/Object;Ljava/lang/Object;)Z", cas)
                    b.method("toString", "()Ljava/lang/String;") { vm, a in vm.ret(try vm.toJavaString(vm.aR(a, 0)!.fr[0])) }
                    // 関数で更新（UnaryOperator・BinaryOperator）
                    let un: (Bool) -> NativeFn = { after in { vm, a in
                        let o = vm.aR(a, 0)!, old = o.fr[0]
                        try vm.invokeVirtual(try vm.nn(vm.aR(a, 1)), "apply(Ljava/lang/Object;)Ljava/lang/Object;", args: [.ref(old)])
                        o.fr[0] = vm.retR; vm.ret(after ? o.fr[0] : old)
                    } }
                    b.method("updateAndGet", "(Ljava/util/function/UnaryOperator;)Ljava/lang/Object;", un(true))
                    b.method("getAndUpdate", "(Ljava/util/function/UnaryOperator;)Ljava/lang/Object;", un(false))
                    let bin: (Bool) -> NativeFn = { after in { vm, a in
                        let o = vm.aR(a, 0)!, old = o.fr[0]
                        try vm.invokeVirtual(try vm.nn(vm.aR(a, 2)), "apply(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;", args: [.ref(old), .ref(vm.aR(a, 1))])
                        o.fr[0] = vm.retR; vm.ret(after ? o.fr[0] : old)
                    } }
                    b.method("accumulateAndGet", "(Ljava/lang/Object;Ljava/util/function/BinaryOperator;)Ljava/lang/Object;", bin(true))
                    b.method("getAndAccumulate", "(Ljava/lang/Object;Ljava/util/function/BinaryOperator;)Ljava/lang/Object;", bin(false))
                }
            }
        }
        atomic("AtomicInteger", "I")
        atomic("AtomicLong", "J")
        atomic("AtomicBoolean", "Z")
        atomic("AtomicReference", nil)
    }
}

extension Builtins {
    /// libcore.io.Memory.unsafeBulkGet/Put: byte[] と、ほかの数の配列（int[] など）の間でバイトを写す（ByteBuffer.asIntBuffer などが使う）。
    /// 位置と長さはバイトで数える。DexVM の配列は 1 要素 = Int64 1 つ（4 バイトまでは符号付きで、char だけ符号なし）
    static func installMemoryBulk(_ vm: VM) {
        let M = "Llibcore/io/Memory;"
        func elemGet(_ a: VMArray, _ i: Int, _ size: Int) -> UInt64 {
            let v = a.p[i]
            switch size { case 1: return UInt64(UInt8(truncatingIfNeeded: v)); case 2: return UInt64(UInt16(truncatingIfNeeded: v))
            case 4: return UInt64(UInt32(truncatingIfNeeded: v)); default: return UInt64(bitPattern: v) }
        }
        func elemSet(_ a: VMArray, _ i: Int, _ size: Int, _ u: UInt64) {
            let isChar = a.elem == UInt8(ascii: "C")
            switch size {
            case 1: a.p[i] = Int64(Int8(truncatingIfNeeded: u))
            case 2: a.p[i] = isChar ? Int64(UInt16(truncatingIfNeeded: u)) : Int64(Int16(truncatingIfNeeded: u))
            case 4: a.p[i] = Int64(Int32(truncatingIfNeeded: u))
            default: a.p[i] = Int64(bitPattern: u)
            }
        }
        // unsafeBulkGet(Object dst, int dstOffset, int byteCount, byte[] src, int srcOffset, int sizeofElements, boolean swap)
        vm.natives[M, default: [:]]["unsafeBulkGet(Ljava/lang/Object;II[BIIZ)V"] = { vm, a in
            guard let dst = vm.aR(a, 0) as? VMArray, let src = vm.aR(a, 3) as? VMArray else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", nil) }
            let dOff = Int(vm.aI(a, 1)), n = Int(vm.aI(a, 2)), sOff = Int(vm.aI(a, 4)), size = Int(vm.aI(a, 5)), swap = vm.aI(a, 6) != 0
            var k = 0
            while k + size <= n {
                var u: UInt64 = 0
                for j in 0..<size {
                    let b = UInt64(UInt8(truncatingIfNeeded: src.p[sOff + k + j]))
                    u |= b << (8 * UInt64(swap ? size - 1 - j : j))
                }
                elemSet(dst, (dOff + k) / size, size, u)
                k += size
            }
        }
        // unsafeBulkPut(byte[] dst, int dstOffset, int byteCount, Object src, int srcOffset, int sizeofElements, boolean swap)
        vm.natives[M, default: [:]]["unsafeBulkPut([BIILjava/lang/Object;IIZ)V"] = { vm, a in
            guard let dst = vm.aR(a, 0) as? VMArray, let src = vm.aR(a, 3) as? VMArray else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", nil) }
            let dOff = Int(vm.aI(a, 1)), n = Int(vm.aI(a, 2)), sOff = Int(vm.aI(a, 4)), size = Int(vm.aI(a, 5)), swap = vm.aI(a, 6) != 0
            var k = 0
            while k + size <= n {
                let u = elemGet(src, (sOff + k) / size, size)
                for j in 0..<size {
                    let b = (u >> (8 * UInt64(swap ? size - 1 - j : j))) & 0xff
                    dst.p[dOff + k + j] = Int64(Int8(truncatingIfNeeded: b))
                }
                k += size
            }
        }
    }
}


/// 反射（Method.invoke・Constructor.newInstance）で呼んだ先が投げた例外は、本物と同じく
/// InvocationTargetException に包む（呼ぶ前の引数の間違いなどは包まない）
func reflectWrap(_ vm: VM, _ t: JavaThrow) throws -> JavaThrow {
    let c = try vm.findClass("Ljava/lang/reflect/InvocationTargetException;")
    try vm.ensureInit(c)
    let o = vm.newObject(c)
    if let ctor = c.findMethod("<init>(Ljava/lang/Throwable;)V") {
        _ = try vm.invoke(ctor, args: [.ref(o), .ref(t.obj)])
        return JavaThrow(obj: o)
    }
    return t
}
