// Jni.swift — JNI の橋渡し（JNIEnv・JavaVM の関数の表）
//
// 参照（jobject）は番号: (番号 << 2) | 種類（1 ローカル・2 グローバル・3 弱いグローバル）。0 は null。
// jmethodID・jfieldID は表の番号に印を付けたもの。
// 例外は「待っている例外」として覚え、ネイティブから Java に戻る時に投げる。

final class WeakRef { weak var o: VMObject?; init(_ o: VMObject?) { self.o = o } }

final class JniLocal {
    var locals: [VMObject?] = [nil]
    var frames: [Int] = []
    var pending: VMObject?
}

final class JniState {
    var env: UInt64 = 0          // JNIEnv*（中身は関数の表の番地）
    var javaVM: UInt64 = 0       // JavaVM*
    /// ローカル参照・待っている例外はスレッドごと（ネイティブのスレッド・Java のスレッドが交互に入っても混ざらないように）
    var perThread: [ObjectIdentifier: JniLocal] = [:]
    var globals: [VMObject?] = [nil]
    var globalFree: [Int] = []
    var weaks: [WeakRef] = [WeakRef(nil)]
    var methods: [VMMethod] = []
    var methodIdx: [ObjectIdentifier: Int] = [:]
    var fields: [VMField] = []
    var fieldIdx: [ObjectIdentifier: Int] = [:]
    /// Get<型>ArrayElements で貸した場所 → 配列
    var lent: [UInt64: VMArray] = [:]
    /// 文字列の中身を貸した場所
    var lentStrings = Set<UInt64>()
    /// RegisterNatives・Java_ の名前で結び付けた関数（クラス->名前+記述子 → 番地）
    var bound: [String: UInt64] = [:]
    var notFound = Set<String>()
    /// 直接のバッファ（番地 → 大きさ）
    var direct: [ObjectIdentifier: (UInt64, Int)] = [:]
    /// Java の直接のバッファの写し（Java 側の番地 → ゲストの番地・大きさ）。ネイティブに入る時・出る時に中身をそろえる
    var shadows: [Int64: (guest: UInt64, len: Int)] = [:]
    var shadowBytes = 0
}

private let methodIdBase: UInt64 = 0x6d00_0000_0000
private let fieldIdBase: UInt64 = 0x6600_0000_0000

extension NativeRuntime {
    /// 今のスレッドのローカル参照など
    var jl: JniLocal {
        let k = curKey
        if let l = jni.perThread[k] { return l }
        let l = JniLocal(); jni.perThread[k] = l; return l
    }
    // MARK: 参照
    func local(_ o: VMObject?) -> UInt64 {
        guard let o = o else { return 0 }
        jl.locals.append(o)
        return UInt64(jl.locals.count - 1) << 2 | 1
    }
    func global(_ o: VMObject?) -> UInt64 {
        guard let o = o else { return 0 }
        if let i = jni.globalFree.popLast() { jni.globals[i] = o; return UInt64(i) << 2 | 2 }
        jni.globals.append(o)
        return UInt64(jni.globals.count - 1) << 2 | 2
    }
    func deref(_ h: UInt64) -> VMObject? {
        if h == 0 { return nil }
        let i = Int(h >> 2)
        switch h & 3 {
        case 1: return i < jl.locals.count ? jl.locals[i] : nil
        case 2: return i < jni.globals.count ? jni.globals[i] : nil
        case 3: return i < jni.weaks.count ? jni.weaks[i].o : nil
        default: return nil
        }
    }
    func derefClass(_ h: UInt64) -> VMClass? { (deref(h) as? VMClassObject)?.of }
    func pushFrame() { jl.frames.append(jl.locals.count) }
    func popFrame() {
        if let n = jl.frames.popLast(), n <= jl.locals.count { jl.locals.removeSubrange(n...) }
    }

    func methodID(_ m: VMMethod) -> UInt64 {
        if let i = jni.methodIdx[ObjectIdentifier(m)] { return methodIdBase + UInt64(i) * 8 }
        jni.methods.append(m); jni.methodIdx[ObjectIdentifier(m)] = jni.methods.count - 1
        return methodIdBase + UInt64(jni.methods.count - 1) * 8
    }
    func method(_ id: UInt64) throws -> VMMethod {
        let i = Int((id &- methodIdBase) / 8)
        guard id >= methodIdBase, i < jni.methods.count else { throw NativeStop(description: "JNI: 正しくない jmethodID 0x\(String(id, radix: 16))") }
        return jni.methods[i]
    }
    func fieldID(_ f: VMField) -> UInt64 {
        if let i = jni.fieldIdx[ObjectIdentifier(f)] { return fieldIdBase + UInt64(i) * 8 }
        jni.fields.append(f); jni.fieldIdx[ObjectIdentifier(f)] = jni.fields.count - 1
        return fieldIdBase + UInt64(jni.fields.count - 1) * 8
    }
    func field(_ id: UInt64) throws -> VMField {
        let i = Int((id &- fieldIdBase) / 8)
        guard id >= fieldIdBase, i < jni.fields.count else { throw NativeStop(description: "JNI: 正しくない jfieldID 0x\(String(id, radix: 16))") }
        return jni.fields[i]
    }

    /// Java の例外を「待っている例外」にする（Swift の throw は止まる系だけ通す）
    func javaCall<T>(_ zero: T, _ f: () throws -> T) throws -> T {
        let sync = !jni.shadows.isEmpty && jni.shadowBytes <= (1 << 20)
        if sync { shadowsOut() }
        defer { if sync { shadowsIn() } }
        do { return try f() } catch let e as JavaThrow { jl.pending = e.obj; return zero }
    }
    /// Java → ゲスト
    func shadowsIn() {
        for (h, s) in jni.shadows { if let b = NativeMem.read(h, s.len) { try? mem.write(s.guest, b) } }
    }
    /// ゲスト → Java
    func shadowsOut() {
        for (h, s) in jni.shadows { if let b = try? mem.read(s.guest, s.len) { _ = NativeMem.write(h, b) } }
    }
    /// Java のバッファの中身をゲストのメモリに写して、その番地を返す（同じバッファならいつも同じ番地）
    func shadow(_ bb: VMObject) -> (UInt64, Int)? {
        guard let (h, cap) = try? vm.bufferAddress(bb), cap >= 0 else { return nil }
        if let s = jni.shadows[h], s.len == cap { return (s.guest, cap) }
        let g = heap.alloc(max(cap, 16))
        jni.shadows[h] = (g, cap); jni.shadowBytes += cap
        if let b = NativeMem.read(h, cap) { try? mem.write(g, b) }
        return (g, cap)
    }
    func throwNew(_ cls: String, _ msg: String?) throws {
        try javaCall(()) { throw try vm.makeThrow(cls, msg) }
    }

    /// "java/lang/String" または "[I" → VM のクラス
    func classByJniName(_ n: String) throws -> VMClass {
        let slash = String(n.map { $0 == "." ? "/" : $0 })
        let d = n.hasPrefix("[") ? slash : "L" + slash + ";"
        let c = try vm.findClass(d)
        return c
    }

    // MARK: 引数を Java の形にする
    enum ArgSrc { case regs(RegArgs), va(VaList), arr(UInt64) }

    /// 記述子の引数の型（1 文字ずつ。配列・オブジェクトは L）
    static func paramKinds(_ desc: String) -> [UInt8] {
        var out: [UInt8] = []
        let u = Array(desc.utf8); var i = 1
        while i < u.count, u[i] != UInt8(ascii: ")") {
            var c = u[i]
            if c == UInt8(ascii: "[") { while u[i] == UInt8(ascii: "[") { i += 1 }; c = UInt8(ascii: "L") ; if u[i] == UInt8(ascii: "L") { while u[i] != UInt8(ascii: ";") { i += 1 } } }
            else if c == UInt8(ascii: "L") { while u[i] != UInt8(ascii: ";") { i += 1 } }
            out.append(c); i += 1
        }
        return out
    }

    func javaArgs(_ m: VMMethod, _ src: ArgSrc) throws -> [VM.Arg] {
        var out: [VM.Arg] = []
        var src = src, k = 0
        for t in NativeRuntime.paramKinds(m.desc) {
            var g: UInt64 = 0, fbits: UInt64 = 0
            let isF = t == UInt8(ascii: "F") || t == UInt8(ascii: "D")
            switch src {
            case .regs(var r): if isF { fbits = (try r.fp()).bitPattern } else { g = try r.gp() }; src = .regs(r)
            case .va(var v): if isF { fbits = (try v.fp()).bitPattern } else { g = try v.gp() }; src = .va(v)
            case .arr(let a):
                let at = a + UInt64(k) * 8
                if t == UInt8(ascii: "F") { fbits = Double(Float(bitPattern: try mem.r32(at))).bitPattern }
                else if t == UInt8(ascii: "D") { fbits = try mem.r64(at) }
                else { g = try mem.r64(at) }
            }
            k += 1
            switch t {
            case UInt8(ascii: "Z"): out.append(.int(Int64(g & 0xff != 0 ? 1 : 0)))
            case UInt8(ascii: "B"): out.append(.int(Int64(Int8(truncatingIfNeeded: g))))
            case UInt8(ascii: "C"): out.append(.int(Int64(UInt16(truncatingIfNeeded: g))))
            case UInt8(ascii: "S"): out.append(.int(Int64(Int16(truncatingIfNeeded: g))))
            case UInt8(ascii: "I"): out.append(.int(Int64(Int32(truncatingIfNeeded: g))))
            case UInt8(ascii: "J"): out.append(.int(Int64(bitPattern: g))); out.append(.int(0))
            case UInt8(ascii: "F"): out.append(.int(Int64(Int32(bitPattern: Float(Double(bitPattern: fbits)).bitPattern))))
            case UInt8(ascii: "D"): out.append(.int(Int64(bitPattern: fbits))); out.append(.int(0))
            default: out.append(.ref(deref(g)))
            }
        }
        return out
    }

    /// Java の戻り値を x0 / v0 に入れる
    func setReturn(_ c: Arm64, _ kind: UInt8) {
        let p = vm.retP
        switch kind {
        case UInt8(ascii: "V"): c.setX(0, 0)
        case UInt8(ascii: "Z"): c.setX(0, p & 1 != 0 ? 1 : 0)
        case UInt8(ascii: "B"): c.setX(0, UInt64(bitPattern: Int64(Int8(truncatingIfNeeded: p))))
        case UInt8(ascii: "C"): c.setX(0, UInt64(UInt16(truncatingIfNeeded: p)))
        case UInt8(ascii: "S"): c.setX(0, UInt64(bitPattern: Int64(Int16(truncatingIfNeeded: p))))
        case UInt8(ascii: "I"): c.setX(0, UInt64(bitPattern: Int64(Int32(truncatingIfNeeded: p))))
        case UInt8(ascii: "J"): c.setX(0, UInt64(bitPattern: p))
        case UInt8(ascii: "F"): c.setS(0, Float(bitPattern: UInt32(truncatingIfNeeded: p)))
        case UInt8(ascii: "D"): c.setD(0, Double(bitPattern: UInt64(bitPattern: p)))
        default: c.setX(0, local(vm.retR))
        }
    }

    // MARK: 配列の要素の大きさ
    static func elemSize(_ e: UInt8) -> Int {
        switch e {
        case UInt8(ascii: "Z"), UInt8(ascii: "B"): return 1
        case UInt8(ascii: "C"), UInt8(ascii: "S"): return 2
        case UInt8(ascii: "I"), UInt8(ascii: "F"): return 4
        default: return 8
        }
    }
    /// 配列の要素 → ゲストのメモリ
    func copyOut(_ a: VMArray, _ start: Int, _ n: Int, to: UInt64) throws {
        let sz = NativeRuntime.elemSize(a.elem)
        var buf = [UInt8](repeating: 0, count: n * sz)
        buf.withUnsafeMutableBytes { b in
            for i in 0..<n {
                let v = a.p[start + i]
                switch sz {
                case 1: b.storeBytes(of: UInt8(truncatingIfNeeded: v), toByteOffset: i, as: UInt8.self)
                case 2: b.storeBytes(of: UInt16(truncatingIfNeeded: v), toByteOffset: i * 2, as: UInt16.self)
                case 4: b.storeBytes(of: UInt32(truncatingIfNeeded: v), toByteOffset: i * 4, as: UInt32.self)
                default: b.storeBytes(of: UInt64(bitPattern: v), toByteOffset: i * 8, as: UInt64.self)
                }
            }
        }
        try mem.write(to, buf)
    }
    /// ゲストのメモリ → 配列の要素（型に合わせて符号を付ける）
    func copyIn(_ a: VMArray, _ start: Int, _ n: Int, from: UInt64) throws {
        let sz = NativeRuntime.elemSize(a.elem)
        let buf = try mem.read(from, n * sz)
        buf.withUnsafeBytes { b in
            for i in 0..<n {
                let v: Int64
                switch a.elem {
                case UInt8(ascii: "Z"): v = b.load(fromByteOffset: i, as: UInt8.self) != 0 ? 1 : 0
                case UInt8(ascii: "B"): v = Int64(b.load(fromByteOffset: i, as: Int8.self))
                case UInt8(ascii: "C"): v = Int64(b.loadUnaligned(fromByteOffset: i * 2, as: UInt16.self))
                case UInt8(ascii: "S"): v = Int64(b.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))
                case UInt8(ascii: "I"), UInt8(ascii: "F"): v = Int64(b.loadUnaligned(fromByteOffset: i * 4, as: Int32.self))
                default: v = Int64(bitPattern: b.loadUnaligned(fromByteOffset: i * 8, as: UInt64.self))
                }
                a.p[start + i] = v
            }
        }
    }

    // MARK: 修正 UTF-8（Java の形: U+0000 は C0 80、BMP の外は代理の 2 文字をそれぞれ 3 バイト）
    static func modifiedUTF8(_ u: [UInt16]) -> [UInt8] {
        var o: [UInt8] = []; o.reserveCapacity(u.count)
        for c in u {
            if c != 0 && c < 0x80 { o.append(UInt8(c)) }
            else if c < 0x800 { o.append(UInt8(0xc0 | (c >> 6))); o.append(UInt8(0x80 | (c & 0x3f))) }
            else { o.append(UInt8(0xe0 | (c >> 12))); o.append(UInt8(0x80 | ((c >> 6) & 0x3f))); o.append(UInt8(0x80 | (c & 0x3f))) }
        }
        return o
    }
    static func fromModifiedUTF8(_ b: [UInt8]) -> [UInt16] {
        var o: [UInt16] = []; var i = 0
        while i < b.count {
            let c = b[i]
            if c < 0x80 { o.append(UInt16(c)); i += 1 }
            else if c & 0xe0 == 0xc0, i + 1 < b.count { o.append(UInt16(c & 0x1f) << 6 | UInt16(b[i + 1] & 0x3f)); i += 2 }
            else if c & 0xf0 == 0xe0, i + 2 < b.count { o.append(UInt16(c & 0x0f) << 12 | UInt16(b[i + 1] & 0x3f) << 6 | UInt16(b[i + 2] & 0x3f)); i += 3 }
            else if c & 0xf8 == 0xf0, i + 3 < b.count {   // ふつうの UTF-8 の 4 バイト（本物の ART も受け付ける）
                let cp = UInt32(c & 0x07) << 18 | UInt32(b[i + 1] & 0x3f) << 12 | UInt32(b[i + 2] & 0x3f) << 6 | UInt32(b[i + 3] & 0x3f)
                let v = cp &- 0x10000
                o.append(UInt16(0xd800 | (v >> 10))); o.append(UInt16(0xdc00 | (v & 0x3ff))); i += 4
            } else { o.append(0xfffd); i += 1 }
        }
        return o
    }

    // MARK: 表を作る
    func installJNI() {
        let n = 240
        let table = heap.alloc(n * 8)
        let missing: (Int) -> UInt64 = { [unowned self] i in
            self.anonHost("JNI#\(i)") { rt, c in rt.warnOnce("未実装の JNI の関数: \(i) 番"); c.setX(0, 0) }
        }
        var fns = [UInt64](repeating: 0, count: n)
        for i in 0..<n { fns[i] = 0 }
        func def(_ i: Int, _ name: String, _ f: @escaping HostFn) { fns[i] = anonHost("JNIEnv." + name, f) }

        def(4, "GetVersion") { _, c in c.setX(0, 0x0001_0006) }
        def(5, "DefineClass") { rt, c in rt.warnOnce("JNI DefineClass は使えません"); c.setX(0, 0) }
        def(6, "FindClass") { rt, c in
            let n = try rt.cstr(c.X(1))
            let r: UInt64 = try rt.javaCall(0) {
                do { return rt.local(try rt.vm.classObject(rt.classByJniName(n))) }
                catch is JavaThrow { throw try rt.vm.makeThrow("Ljava/lang/NoClassDefFoundError;", n) }
                catch let e as VMFatal { _ = e; throw try rt.vm.makeThrow("Ljava/lang/NoClassDefFoundError;", n) }
            }
            c.setX(0, r)
        }
        def(7, "FromReflectedMethod") { rt, c in
            guard let o = rt.deref(c.X(1)) else { c.setX(0, 0); return }
            c.setX(0, rt.reflectedMethod(o).map { rt.methodID($0) } ?? 0)
        }
        def(8, "FromReflectedField") { rt, c in
            guard let o = rt.deref(c.X(1)) else { c.setX(0, 0); return }
            c.setX(0, rt.reflectedField(o).map { rt.fieldID($0) } ?? 0)
        }
        def(10, "GetSuperclass") { rt, c in
            guard let k = rt.derefClass(c.X(1)), !k.isInterface, let s = k.superClass else { c.setX(0, 0); return }
            c.setX(0, rt.local(try rt.vm.classObject(s)))
        }
        def(11, "IsAssignableFrom") { rt, c in
            guard let a = rt.derefClass(c.X(1)), let b = rt.derefClass(c.X(2)) else { c.setX(0, 0); return }
            c.setX(0, a.isSubclass(of: b) ? 1 : 0)
        }
        def(13, "Throw") { rt, c in rt.jl.pending = rt.deref(c.X(1)); c.setX(0, 0) }
        def(14, "ThrowNew") { rt, c in
            guard let k = rt.derefClass(c.X(1)) else { c.setX(0, ~0); return }
            let msg = c.X(2) == 0 ? nil : try rt.cstr(c.X(2))
            try rt.throwNew(k.name, msg); c.setX(0, 0)
        }
        def(15, "ExceptionOccurred") { rt, c in c.setX(0, rt.local(rt.jl.pending)) }
        def(16, "ExceptionDescribe") { rt, c in
            if let e = rt.jl.pending { rt.log("JNI の例外: " + rt.vm.throwableText(e)) }
            c.setX(0, 0)
        }
        def(17, "ExceptionClear") { rt, c in rt.jl.pending = nil; c.setX(0, 0) }
        def(18, "FatalError") { rt, c in throw NativeStop(description: "JNI FatalError: " + ((try? rt.cstr(c.X(1))) ?? "")) }
        def(19, "PushLocalFrame") { rt, c in rt.pushFrame(); c.setX(0, 0) }
        def(20, "PopLocalFrame") { rt, c in
            let keep = rt.deref(c.X(1)); rt.popFrame(); c.setX(0, rt.local(keep))
        }
        def(21, "NewGlobalRef") { rt, c in c.setX(0, rt.global(rt.deref(c.X(1)))) }
        def(22, "DeleteGlobalRef") { rt, c in
            let h = c.X(1)
            if h & 3 == 2 { let i = Int(h >> 2); if i > 0 && i < rt.jni.globals.count && rt.jni.globals[i] != nil { rt.jni.globals[i] = nil; rt.jni.globalFree.append(i) } }
            c.setX(0, 0)
        }
        def(23, "DeleteLocalRef") { rt, c in
            let h = c.X(1)
            if h & 3 == 1 { let i = Int(h >> 2); if i > 0 && i < rt.jl.locals.count { rt.jl.locals[i] = nil } }
            c.setX(0, 0)
        }
        def(24, "IsSameObject") { rt, c in c.setX(0, rt.deref(c.X(1)) === rt.deref(c.X(2)) ? 1 : 0) }
        def(25, "NewLocalRef") { rt, c in c.setX(0, rt.local(rt.deref(c.X(1)))) }
        def(26, "EnsureLocalCapacity") { _, c in c.setX(0, 0) }
        def(27, "AllocObject") { rt, c in
            guard let k = rt.derefClass(c.X(1)) else { c.setX(0, 0); return }
            let r: UInt64 = try rt.javaCall(0) { try rt.vm.ensureInit(k); return rt.local(rt.vm.newObject(k)) }
            c.setX(0, r)
        }
        // NewObject・V・A
        for (i, form) in [(28, 0), (29, 1), (30, 2)] {
            def(i, "NewObject") { rt, c in
                guard let k = rt.derefClass(c.X(1)) else { c.setX(0, 0); return }
                let m = try rt.method(c.X(2))
                let src: ArgSrc = form == 0 ? .regs(RegArgs(c, gr: 3)) : form == 1 ? .va(VaList(mem: rt.mem, at: c.X(3))) : .arr(c.X(3))
                let args = try rt.javaArgs(m, src)
                let r: UInt64 = try rt.javaCall(0) {
                    try rt.vm.ensureInit(k)
                    let o = rt.vm.newObject(k)
                    try rt.vm.invoke(m, args: [.ref(o)] + args)
                    return rt.local(o)
                }
                c.setX(0, r)
            }
        }
        def(31, "GetObjectClass") { rt, c in
            guard let o = rt.deref(c.X(1)) else { c.setX(0, 0); return }
            c.setX(0, rt.local(try rt.vm.classObject(o.cls)))
        }
        def(32, "IsInstanceOf") { rt, c in
            guard let k = rt.derefClass(c.X(2)) else { c.setX(0, 0); return }
            guard let o = rt.deref(c.X(1)) else { c.setX(0, 1); return }
            c.setX(0, o.cls.isSubclass(of: k) ? 1 : 0)
        }
        for (i, st) in [(33, false), (113, true)] {
            def(i, st ? "GetStaticMethodID" : "GetMethodID") { rt, c in
                guard let k = rt.derefClass(c.X(1)) else { c.setX(0, 0); return }
                let name = try rt.cstr(c.X(2)), sig = try rt.cstr(c.X(3))
                let r: UInt64 = try rt.javaCall(0) {
                    try rt.vm.ensureInit(k)
                    if let m = k.findMethod(name + sig), m.isStatic == st { return rt.methodID(m) }
                    throw try rt.vm.makeThrow("Ljava/lang/NoSuchMethodError;", "\(k.javaName).\(name)\(sig)")
                }
                c.setX(0, r)
            }
        }
        // Call<型>Method（34〜63）・CallNonvirtual（64〜93）・CallStatic（114〜143）
        let kinds: [UInt8] = Array("LZBCSIJFDV".utf8)
        for (ki, kind) in kinds.enumerated() {
            for form in 0..<3 {
                def(34 + ki * 3 + form, "Call\(Character(UnicodeScalar(kind)))Method") { rt, c in
                    let obj = rt.deref(c.X(1)), m = try rt.method(c.X(2))
                    let src: ArgSrc = form == 0 ? .regs(RegArgs(c, gr: 3)) : form == 1 ? .va(VaList(mem: rt.mem, at: c.X(3))) : .arr(c.X(3))
                    let args = try rt.javaArgs(m, src)
                    let ok: Bool = try rt.javaCall(false) {
                        guard let o = obj else { throw try rt.vm.makeThrow("Ljava/lang/NullPointerException;", "JNI: null に \(m.name) を呼んだ") }
                        let t = o.cls.findVirtual(m.key) ?? m
                        try rt.vm.invoke(t, args: [.ref(o)] + args); return true
                    }
                    if ok { rt.setReturn(c, kind) } else { c.setX(0, 0); c.setD(0, 0) }
                }
                def(64 + ki * 3 + form, "CallNonvirtual\(Character(UnicodeScalar(kind)))Method") { rt, c in
                    let obj = rt.deref(c.X(1)), m = try rt.method(c.X(3))
                    let src: ArgSrc = form == 0 ? .regs(RegArgs(c, gr: 4)) : form == 1 ? .va(VaList(mem: rt.mem, at: c.X(4))) : .arr(c.X(4))
                    let args = try rt.javaArgs(m, src)
                    let ok: Bool = try rt.javaCall(false) { try rt.vm.invoke(m, args: [.ref(obj)] + args); return true }
                    if ok { rt.setReturn(c, kind) } else { c.setX(0, 0); c.setD(0, 0) }
                }
                def(114 + ki * 3 + form, "CallStatic\(Character(UnicodeScalar(kind)))Method") { rt, c in
                    let m = try rt.method(c.X(2))
                    let src: ArgSrc = form == 0 ? .regs(RegArgs(c, gr: 3)) : form == 1 ? .va(VaList(mem: rt.mem, at: c.X(3))) : .arr(c.X(3))
                    let args = try rt.javaArgs(m, src)
                    let ok: Bool = try rt.javaCall(false) { try rt.vm.ensureInit(m.owner); try rt.vm.invoke(m, args: args); return true }
                    if ok { rt.setReturn(c, kind) } else { c.setX(0, 0); c.setD(0, 0) }
                }
            }
        }
        // フィールド
        for (i, st) in [(94, false), (144, true)] {
            def(i, st ? "GetStaticFieldID" : "GetFieldID") { rt, c in
                guard let k = rt.derefClass(c.X(1)) else { c.setX(0, 0); return }
                let name = try rt.cstr(c.X(2)), sig = try rt.cstr(c.X(3))
                let r: UInt64 = try rt.javaCall(0) {
                    try rt.vm.ensureInit(k)
                    if let f = k.findField(name), f.isStatic == st, f.type == sig { return rt.fieldID(f) }
                    if let f = k.findField(name), f.isStatic == st { rt.warnOnce("JNI: フィールドの型が違います \(k.javaName).\(name) \(f.type) / \(sig)"); return rt.fieldID(f) }
                    throw try rt.vm.makeThrow("Ljava/lang/NoSuchFieldError;", "\(k.javaName).\(name) \(sig)")
                }
                c.setX(0, r)
            }
        }
        let fkinds: [UInt8] = Array("LZBCSIJFD".utf8)
        for (ki, kind) in fkinds.enumerated() {
            def(95 + ki, "Get\(Character(UnicodeScalar(kind)))Field") { rt, c in
                guard let o = rt.deref(c.X(1)) else { try rt.throwNew("Ljava/lang/NullPointerException;", "JNI GetField"); c.setX(0, 0); return }
                let f = try rt.field(c.X(2))
                if kind == UInt8(ascii: "L") { c.setX(0, rt.local(o.fr[f.slot])) } else { rt.vm.retP = o.fp[f.slot]; rt.setReturn(c, kind) }
            }
            def(104 + ki, "Set\(Character(UnicodeScalar(kind)))Field") { rt, c in
                guard let o = rt.deref(c.X(1)) else { try rt.throwNew("Ljava/lang/NullPointerException;", "JNI SetField"); return }
                let f = try rt.field(c.X(2))
                if kind == UInt8(ascii: "L") { o.fr[f.slot] = rt.deref(c.X(3)) } else { o.fp[f.slot] = rt.fieldValue(c, kind, gp: 3) }
            }
            def(145 + ki, "GetStatic\(Character(UnicodeScalar(kind)))Field") { rt, c in
                let f = try rt.field(c.X(2))
                try rt.javaCall(()) { try rt.vm.ensureInit(f.owner) }
                if kind == UInt8(ascii: "L") { c.setX(0, rt.local(f.owner.sr[f.slot])) } else { rt.vm.retP = f.owner.sp[f.slot]; rt.setReturn(c, kind) }
            }
            def(154 + ki, "SetStatic\(Character(UnicodeScalar(kind)))Field") { rt, c in
                let f = try rt.field(c.X(2))
                try rt.javaCall(()) { try rt.vm.ensureInit(f.owner) }
                if kind == UInt8(ascii: "L") { f.owner.sr[f.slot] = rt.deref(c.X(3)) } else { f.owner.sp[f.slot] = rt.fieldValue(c, kind, gp: 3) }
            }
        }
        // 文字列
        def(163, "NewString") { rt, c in
            let n = Int(c.X(2)); let b = try rt.mem.read(c.X(1), n * 2)
            var u = [UInt16](repeating: 0, count: n)
            for i in 0..<n { u[i] = UInt16(b[i * 2]) | UInt16(b[i * 2 + 1]) << 8 }
            c.setX(0, rt.local(rt.vm.str(u)))
        }
        def(164, "GetStringLength") { rt, c in c.setX(0, UInt64((rt.deref(c.X(1)) as? VMString)?.chars.count ?? 0)) }
        for (i, crit) in [(165, false), (224, true)] {
            def(i, crit ? "GetStringCritical" : "GetStringChars") { rt, c in
                guard let s = rt.deref(c.X(1)) as? VMString else { c.setX(0, 0); return }
                let a = rt.heap.alloc(s.chars.count * 2 + 2)
                var b = [UInt8](); b.reserveCapacity(s.chars.count * 2 + 2)
                for u in s.chars { b.append(UInt8(u & 0xff)); b.append(UInt8(u >> 8)) }
                try rt.mem.write(a, b + [0, 0])
                if c.X(2) != 0 { try rt.mem.w8(c.X(2), 1) }
                rt.jni.lentStrings.insert(a)
                c.setX(0, a)
            }
        }
        for i in [166, 170, 225] {
            def(i, "ReleaseString") { rt, c in
                let a = c.X(2)
                if rt.jni.lentStrings.remove(a) != nil { rt.heap.free(a) }
                c.setX(0, 0)
            }
        }
        def(167, "NewStringUTF") { rt, c in
            guard c.X(1) != 0 else { c.setX(0, 0); return }
            let b = try rt.mem.cbytes(c.X(1))
            c.setX(0, rt.local(rt.vm.str(NativeRuntime.fromModifiedUTF8(b))))
        }
        def(168, "GetStringUTFLength") { rt, c in
            c.setX(0, UInt64(NativeRuntime.modifiedUTF8((rt.deref(c.X(1)) as? VMString)?.chars ?? []).count))
        }
        def(169, "GetStringUTFChars") { rt, c in
            guard let s = rt.deref(c.X(1)) as? VMString else { c.setX(0, 0); return }
            let b = NativeRuntime.modifiedUTF8(s.chars)
            let a = rt.heap.alloc(b.count + 1)
            try rt.mem.write(a, b + [0])
            if c.X(2) != 0 { try rt.mem.w8(c.X(2), 1) }
            rt.jni.lentStrings.insert(a)
            c.setX(0, a)
        }
        def(220, "GetStringRegion") { rt, c in
            guard let s = rt.deref(c.X(1)) as? VMString else { return }
            let st = Int(Int32(truncatingIfNeeded: c.X(2))), n = Int(Int32(truncatingIfNeeded: c.X(3)))
            guard st >= 0, n >= 0, st + n <= s.chars.count else { try rt.throwNew("Ljava/lang/StringIndexOutOfBoundsException;", nil); return }
            var b = [UInt8](); for u in s.chars[st..<st + n] { b.append(UInt8(u & 0xff)); b.append(UInt8(u >> 8)) }
            try rt.mem.write(c.X(4), b)
        }
        def(221, "GetStringUTFRegion") { rt, c in
            guard let s = rt.deref(c.X(1)) as? VMString else { return }
            let st = Int(Int32(truncatingIfNeeded: c.X(2))), n = Int(Int32(truncatingIfNeeded: c.X(3)))
            guard st >= 0, n >= 0, st + n <= s.chars.count else { try rt.throwNew("Ljava/lang/StringIndexOutOfBoundsException;", nil); return }
            try rt.mem.write(c.X(4), NativeRuntime.modifiedUTF8(Array(s.chars[st..<st + n])) + [0])
        }
        // 配列
        def(171, "GetArrayLength") { rt, c in c.setX(0, UInt64((rt.deref(c.X(1)) as? VMArray)?.count ?? 0)) }
        def(172, "NewObjectArray") { rt, c in
            let n = Int(Int32(truncatingIfNeeded: c.X(1)))
            guard let k = rt.derefClass(c.X(2)) else { c.setX(0, 0); return }
            let r: UInt64 = try rt.javaCall(0) {
                if n < 0 { throw try rt.vm.makeThrow("Ljava/lang/NegativeArraySizeException;", "\(n)") }
                let a = try rt.vm.newArray("[" + k.name, n)
                let ini = rt.deref(c.X(3))
                if ini != nil { for i in 0..<n { a.r[i] = ini } }
                return rt.local(a)
            }
            c.setX(0, r)
        }
        def(173, "GetObjectArrayElement") { rt, c in
            guard let a = rt.deref(c.X(1)) as? VMArray else { c.setX(0, 0); return }
            let i = Int(Int32(truncatingIfNeeded: c.X(2)))
            guard i >= 0, i < a.count else { try rt.throwNew("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(a.count); index=\(i)"); c.setX(0, 0); return }
            c.setX(0, rt.local(a.r[i]))
        }
        def(174, "SetObjectArrayElement") { rt, c in
            guard let a = rt.deref(c.X(1)) as? VMArray else { return }
            let i = Int(Int32(truncatingIfNeeded: c.X(2)))
            guard i >= 0, i < a.count else { try rt.throwNew("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(a.count); index=\(i)"); return }
            a.r[i] = rt.deref(c.X(3))
        }
        let pkinds = Array("ZBCSIJFD".utf8)
        for (ki, kind) in pkinds.enumerated() {
            let ch = String(UnicodeScalar(kind))
            def(175 + ki, "New\(ch)Array") { rt, c in
                let n = Int(Int32(truncatingIfNeeded: c.X(1)))
                let r: UInt64 = try rt.javaCall(0) {
                    if n < 0 { throw try rt.vm.makeThrow("Ljava/lang/NegativeArraySizeException;", "\(n)") }
                    return rt.local(try rt.vm.newArray("[" + ch, n))
                }
                c.setX(0, r)
            }
            def(183 + ki, "Get\(ch)ArrayElements") { rt, c in c.setX(0, try rt.lend(c.X(1), isCopy: c.X(2))) }
            def(191 + ki, "Release\(ch)ArrayElements") { rt, c in try rt.giveBack(c.X(2), mode: Int32(truncatingIfNeeded: c.X(3))) }
            def(199 + ki, "Get\(ch)ArrayRegion") { rt, c in
                guard let a = rt.deref(c.X(1)) as? VMArray else { return }
                let st = Int(Int32(truncatingIfNeeded: c.X(2))), n = Int(Int32(truncatingIfNeeded: c.X(3)))
                guard st >= 0, n >= 0, st + n <= a.count else { try rt.throwNew("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(a.count); region \(st)+\(n)"); return }
                if n > 0 { try rt.copyOut(a, st, n, to: c.X(4)) }
            }
            def(207 + ki, "Set\(ch)ArrayRegion") { rt, c in
                guard let a = rt.deref(c.X(1)) as? VMArray else { return }
                let st = Int(Int32(truncatingIfNeeded: c.X(2))), n = Int(Int32(truncatingIfNeeded: c.X(3)))
                guard st >= 0, n >= 0, st + n <= a.count else { try rt.throwNew("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(a.count); region \(st)+\(n)"); return }
                if n > 0 { try rt.copyIn(a, st, n, from: c.X(4)) }
            }
        }
        def(222, "GetPrimitiveArrayCritical") { rt, c in c.setX(0, try rt.lend(c.X(1), isCopy: c.X(2))) }
        def(223, "ReleasePrimitiveArrayCritical") { rt, c in try rt.giveBack(c.X(2), mode: Int32(truncatingIfNeeded: c.X(3))) }
        def(215, "RegisterNatives") { rt, c in
            guard let k = rt.derefClass(c.X(1)) else { c.setX(0, ~0); return }
            let tab = c.X(2), n = Int(Int32(truncatingIfNeeded: c.X(3)))
            for i in 0..<max(0, n) {
                let e = tab + UInt64(i) * 24
                let name = try rt.cstr(try rt.mem.r64(e)), sig = try rt.cstr(try rt.mem.r64(e + 8)), fn = try rt.mem.r64(e + 16)
                guard let m = k.methods[name + sig] else {
                    try rt.throwNew("Ljava/lang/NoSuchMethodError;", "RegisterNatives: \(k.javaName).\(name)\(sig)")
                    c.setX(0, ~0); return
                }
                rt.bind(m, fn)
            }
            c.setX(0, 0)
        }
        def(216, "UnregisterNatives") { _, c in c.setX(0, 0) }
        def(217, "MonitorEnter") { rt, c in
            guard let o = rt.deref(c.X(1)) else { c.setX(0, ~0); return }
            try rt.vm.monitorEnter(o); c.setX(0, 0)
        }
        def(218, "MonitorExit") { rt, c in
            guard let o = rt.deref(c.X(1)) else { c.setX(0, ~0); return }
            try rt.vm.monitorExit(o); c.setX(0, 0)
        }
        def(219, "GetJavaVM") { rt, c in try rt.mem.w64(c.X(1), rt.jni.javaVM); c.setX(0, 0) }
        def(226, "NewWeakGlobalRef") { rt, c in
            guard let o = rt.deref(c.X(1)) else { c.setX(0, 0); return }
            rt.jni.weaks.append(WeakRef(o)); c.setX(0, UInt64(rt.jni.weaks.count - 1) << 2 | 3)
        }
        def(227, "DeleteWeakGlobalRef") { rt, c in
            let h = c.X(1); let i = Int(h >> 2)
            if h & 3 == 3, i > 0, i < rt.jni.weaks.count { rt.jni.weaks[i].o = nil }
            c.setX(0, 0)
        }
        def(228, "ExceptionCheck") { rt, c in c.setX(0, rt.jl.pending != nil ? 1 : 0) }
        def(229, "NewDirectByteBuffer") { rt, c in
            let addr = c.X(1), n = Int(c.X(2))
            let r: UInt64 = try rt.javaCall(0) {
                let bb = try rt.vm.findClass("Ljava/nio/ByteBuffer;"); try rt.vm.ensureInit(bb)
                guard let w = bb.methods["wrap([B)Ljava/nio/ByteBuffer;"] else { return 0 }
                let a = try rt.vm.newArray("[B", n)
                let bytes = try rt.mem.read(addr, n)
                for i in 0..<n { a.p[i] = Int64(Int8(bitPattern: bytes[i])) }
                try rt.vm.invoke(w, args: [.ref(a)])
                if let o = rt.vm.retR {
                    rt.jni.direct[ObjectIdentifier(o)] = (addr, n)
                    if let (h, _) = try? rt.vm.bufferAddress(o) { rt.jni.shadows[h] = (addr, n); rt.jni.shadowBytes += n }
                }
                return rt.local(rt.vm.retR)
            }
            c.setX(0, r)
        }
        def(230, "GetDirectBufferAddress") { rt, c in
            if let o = rt.deref(c.X(1)), let d = rt.jni.direct[ObjectIdentifier(o)] { c.setX(0, d.0) }
            else if let o = rt.deref(c.X(1)), rt.vm.fldJ(o, "address") != 0, let d = rt.shadow(o) { c.setX(0, d.0) }
            else { c.setX(0, 0) }
        }
        def(231, "GetDirectBufferCapacity") { rt, c in
            if let o = rt.deref(c.X(1)), let d = rt.jni.direct[ObjectIdentifier(o)] { c.setX(0, UInt64(d.1)) }
            else if let o = rt.deref(c.X(1)), rt.vm.fldJ(o, "address") != 0, let d = rt.shadow(o) { c.setX(0, UInt64(d.1)) }
            else { c.setX(0, ~0) }
        }
        def(232, "GetObjectRefType") { _, c in
            let h = c.X(1); c.setX(0, h == 0 ? 0 : h & 3)
        }
        for i in 4..<n where fns[i] == 0 { fns[i] = missing(i) }
        for i in 0..<n { try? mem.w64(table + UInt64(i) * 8, fns[i]) }
        let env = heap.alloc(16)
        try? mem.w64(env, table)
        jni.env = env

        // JavaVM
        let vmt = heap.alloc(8 * 8)
        var vf = [UInt64](repeating: 0, count: 8)
        vf[3] = anonHost("JavaVM.DestroyJavaVM") { _, c in c.setX(0, ~0) }
        vf[4] = anonHost("JavaVM.AttachCurrentThread") { rt, c in try rt.mem.w64(c.X(1), rt.jni.env); c.setX(0, 0) }
        vf[5] = anonHost("JavaVM.DetachCurrentThread") { _, c in c.setX(0, 0) }
        vf[6] = anonHost("JavaVM.GetEnv") { rt, c in try rt.mem.w64(c.X(1), rt.jni.env); c.setX(0, 0) }
        vf[7] = vf[4]
        for i in 0..<8 { try? mem.w64(vmt + UInt64(i) * 8, vf[i]) }
        let jvm = heap.alloc(16)
        try? mem.w64(jvm, vmt)
        jni.javaVM = jvm
    }

    /// Set<型>Field の値（x の 3 番目から。float・double は v0）
    func fieldValue(_ c: Arm64, _ kind: UInt8, gp: Int) -> Int64 {
        let g = c.X(gp)
        switch kind {
        case UInt8(ascii: "Z"): return g & 0xff != 0 ? 1 : 0
        case UInt8(ascii: "B"): return Int64(Int8(truncatingIfNeeded: g))
        case UInt8(ascii: "C"): return Int64(UInt16(truncatingIfNeeded: g))
        case UInt8(ascii: "S"): return Int64(Int16(truncatingIfNeeded: g))
        case UInt8(ascii: "I"): return Int64(Int32(truncatingIfNeeded: g))
        case UInt8(ascii: "F"): return Int64(Int32(bitPattern: c.S(0).bitPattern))
        case UInt8(ascii: "D"): return Int64(bitPattern: c.D(0).bitPattern)
        default: return Int64(bitPattern: g)
        }
    }

    /// 配列の中身を写して貸す
    func lend(_ h: UInt64, isCopy: UInt64) throws -> UInt64 {
        guard let a = deref(h) as? VMArray, !a.isRef else { return 0 }
        let sz = NativeRuntime.elemSize(a.elem)
        let p = heap.alloc(max(a.count * sz, 1))
        if a.count > 0 { try copyOut(a, 0, a.count, to: p) }
        if isCopy != 0 { try mem.w8(isCopy, 1) }
        jni.lent[p] = a
        return p
    }
    /// 貸した中身を戻す（mode 0: 戻して捨てる・1 JNI_COMMIT: 戻すだけ・2 JNI_ABORT: 捨てるだけ）
    func giveBack(_ p: UInt64, mode: Int32) throws {
        guard let a = jni.lent[p] else { return }
        if mode != 2, a.count > 0 { try copyIn(a, 0, a.count, from: p) }
        if mode != 1 { jni.lent[p] = nil; heap.free(p) }
    }

    /// java.lang.reflect.Method・Constructor（どちらも VMCtorObject）
    func reflectedMethod(_ o: VMObject) -> VMMethod? { (o as? VMCtorObject)?.method }
    func reflectedField(_ o: VMObject) -> VMField? { (o as? VMFieldObject)?.field }

    // MARK: Java → ネイティブ

    /// JNI の名前の書き換え（_ → _1、; → _2、[ → _3、/ → _、ASCII 以外は _0xxxx）
    static func mangle(_ s: String) -> String {
        var o = ""
        for u in s.utf16 {
            switch u {
            case 0x2f: o += "_"      // /
            case 0x5f: o += "_1"     // _
            case 0x3b: o += "_2"     // ;
            case 0x5b: o += "_3"     // [
            case 0x30...0x39, 0x41...0x5a, 0x61...0x7a: o.append(Character(UnicodeScalar(UInt8(u))))
            default: o += "_0" + hex4(u)
            }
        }
        return o
    }

    /// クラスの native メソッドに当たる関数を探す（RegisterNatives で結んだもの → Java_ の名前）
    func nativeFor(_ owner: String, _ name: String, _ desc: String) -> UInt64? {
        let key = owner + "->" + name + desc
        if let f = jni.bound[key] { return f }
        if jni.notFound.contains(key) { return nil }
        let cls = String(owner.dropFirst().dropLast())
        let short = "Java_" + NativeRuntime.mangle(cls) + "_" + NativeRuntime.mangle(name)
        let args = String(desc.dropFirst().prefix { $0 != ")" })
        if let f = lookupExport(short) ?? lookupExport(short + "__" + NativeRuntime.mangle(args)) {
            jni.bound[key] = f
            return f
        }
        jni.notFound.insert(key)
        return nil
    }
    func lookupExport(_ n: String) -> UInt64? {
        for im in images { if let v = im.exports[n] { return v } }
        return nil
    }

    func bind(_ m: VMMethod, _ fn: UInt64) {
        jni.bound[m.owner.name + "->" + m.key] = fn
        jni.notFound.remove(m.owner.name + "->" + m.key)
        m.native = bridge(m, fn)
    }

    /// Java から呼ばれた時に、ゲストの関数を JNI の形で呼ぶ係
    func bridge(_ m: VMMethod, _ fn: UInt64) -> NativeFn {
        let kinds = NativeRuntime.paramKinds(m.desc)
        let isStatic = m.isStatic, ret = m.returnKind
        return { [unowned self] vm, a in
            self.pushFrame()
            defer { self.popFrame() }
            var gp: [UInt64] = [self.jni.env], fp: [UInt64] = [], stack: [UInt64] = []
            var i = a
            if isStatic { gp.append(self.local(try vm.classObject(m.owner))) } else { gp.append(self.local(vm.r[i])); i += 1 }
            for k in kinds {
                var g: UInt64? = nil, f: UInt64? = nil
                switch k {
                case UInt8(ascii: "J"): g = UInt64(bitPattern: vm.p[i]); i += 2
                case UInt8(ascii: "D"): f = UInt64(bitPattern: vm.p[i]); i += 2
                case UInt8(ascii: "F"): f = UInt64(UInt32(truncatingIfNeeded: vm.p[i])); i += 1
                case UInt8(ascii: "L"): g = self.local(vm.r[i]); i += 1
                case UInt8(ascii: "Z"): g = UInt64(vm.p[i] & 1); i += 1
                case UInt8(ascii: "C"): g = UInt64(UInt16(truncatingIfNeeded: vm.p[i])); i += 1
                default: g = UInt64(bitPattern: Int64(Int32(truncatingIfNeeded: vm.p[i]))); i += 1
                }
                if let g = g { if gp.count < 8 { gp.append(g) } else { stack.append(g) } }
                if let f = f { if fp.count < 8 { fp.append(f) } else { stack.append(f) } }
            }
            let saved = self.jl.pending
            self.jl.pending = nil
            let sync = !self.jni.shadows.isEmpty
            if sync { self.shadowsIn() }
            defer { if sync || !self.jni.shadows.isEmpty { self.shadowsOut() } }
            let r = try self.call(fn, gp, fp: fp, stackArgs: stack)
            if let e = self.jl.pending { self.jl.pending = saved; throw JavaThrow(obj: e) }
            self.jl.pending = saved
            vm.retR = nil
            switch ret {
            case UInt8(ascii: "V"): vm.retP = 0
            case UInt8(ascii: "Z"): vm.retP = r.x0 & 0xff != 0 ? 1 : 0
            case UInt8(ascii: "B"): vm.retP = Int64(Int8(truncatingIfNeeded: r.x0))
            case UInt8(ascii: "C"): vm.retP = Int64(UInt16(truncatingIfNeeded: r.x0))
            case UInt8(ascii: "S"): vm.retP = Int64(Int16(truncatingIfNeeded: r.x0))
            case UInt8(ascii: "I"): vm.retP = Int64(Int32(truncatingIfNeeded: r.x0))
            case UInt8(ascii: "J"): vm.retP = Int64(bitPattern: r.x0)
            case UInt8(ascii: "F"): vm.retP = Int64(UInt32(truncatingIfNeeded: r.v0))
            case UInt8(ascii: "D"): vm.retP = Int64(bitPattern: r.v0)
            default: vm.retR = self.deref(r.x0); vm.retP = vm.retR == nil ? 0 : 1
            }
        }
    }

    /// ライブラリを読んで JNI_OnLoad を呼ぶ
    func loadJNILibrary(_ name: String, bytes: [UInt8]? = nil) throws {
        let before = Set(images.map { ObjectIdentifier($0) })
        guard let im = try loadLibrary(name, bytes: bytes) else { return }
        guard !before.contains(ObjectIdentifier(im)) else { return }
        jni.notFound.removeAll()
        if let f = im.exports["JNI_OnLoad"] {
            pushFrame(); defer { popFrame() }
            let r = try call(f, [jni.javaVM, 0])
            if let e = jl.pending { jl.pending = nil; throw JavaThrow(obj: e) }
            log("\(im.name) の JNI_OnLoad: 版 0x\(String(UInt32(truncatingIfNeeded: r.x0), radix: 16))")
        }
    }
}

func hex4(_ u: UInt16) -> String {
    let h = String(u, radix: 16)
    return String(repeating: "0", count: max(0, 4 - h.count)) + h
}
