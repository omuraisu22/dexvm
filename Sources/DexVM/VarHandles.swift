/// java.lang.invoke.VarHandle の中身（DexVM 版）。
/// 本物の ART は VarHandle を「invoke-polymorphic」という特別な呼び出しで使う。
/// スレッドは 1 本なので、compareAndSet なども、ただ読んで書くだけでよい
public final class VMVarHandle: VMObject {
    enum Kind { case field(VMField), staticField(VMField), array }
    let kind: Kind
    /// 値の型の 1 文字（I・J・L など）
    let vt: UInt8
    init(cls: VMClass, kind: Kind, vt: UInt8) { self.kind = kind; self.vt = vt; super.init(cls: cls) }
}

extension VM {
    /// "(Ljava/lang/Object;IJ)Z" → (["Ljava/lang/Object;", "I", "J"], "Z")
    static func splitProto(_ d: String) -> ([String], String) {
        var ps: [String] = []
        let u = Array(d.utf8)
        var i = 1
        while i < u.count && u[i] != UInt8(ascii: ")") {
            let s = i
            while u[i] == UInt8(ascii: "[") { i += 1 }
            if u[i] == UInt8(ascii: "L") { while u[i] != UInt8(ascii: ";") { i += 1 } }
            i += 1
            ps.append(String(decoding: u[s..<i], as: UTF8.self))
        }
        return (ps, String(decoding: u[(i + 1)...], as: UTF8.self))
    }

    /// invoke-polymorphic（命令 0xfa・0xfb）。regs は受け手を含む全部のレジスタの中身
    func invokePolymorphic(cls: String, name: String, proto: String, regs: [(Int64, VMObject?)]) throws {
        let (ps, rt) = VM.splitProto(proto)
        var args: [(Int64, VMObject?)] = []
        var k = 1
        for t in ps { args.append(k < regs.count ? regs[k] : (0, nil)); k += (t == "J" || t == "D") ? 2 : 1 }
        guard let recv = regs.first?.1 else { throw try makeThrow("Ljava/lang/NullPointerException;") }
        guard cls == "Ljava/lang/invoke/VarHandle;", let vh = recv as? VMVarHandle else {
            throw try makeThrow("Ljava/lang/UnsupportedOperationException;", "DexVM: MethodHandle.\(name) はまだ使えない")
        }
        let isRef = vh.vt == UInt8(ascii: "L") || vh.vt == UInt8(ascii: "[")
        // 場所（フィールドか配列の 1 マス）を決める
        var coords = 0
        var obj: VMObject? = nil
        var idx = 0
        switch vh.kind {
        case .field:
            coords = 1
            guard let o = args.first?.1 else { throw try makeThrow("Ljava/lang/NullPointerException;") }
            obj = o
        case .staticField(let f):
            try ensureInit(f.owner)
        case .array:
            coords = 2
            guard let o = args.first?.1 as? VMArray else { throw try makeThrow("Ljava/lang/NullPointerException;") }
            obj = o
            idx = Int(Int32(truncatingIfNeeded: args[1].0))
            if idx < 0 || idx >= o.count {
                throw try makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(o.count); index=\(idx)")
            }
        }
        func read() -> (Int64, VMObject?) {
            switch vh.kind {
            case .field(let f): return isRef ? (0, obj!.fr[f.slot]) : (obj!.fp[f.slot], nil)
            case .staticField(let f): return isRef ? (0, f.owner.sr[f.slot]) : (f.owner.sp[f.slot], nil)
            case .array: let a = obj as! VMArray; return isRef ? (0, a.r[idx]) : (a.p[idx], nil)
            }
        }
        func write(_ v: (Int64, VMObject?)) {
            switch vh.kind {
            case .field(let f): if isRef { obj!.fr[f.slot] = v.1 } else { obj!.fp[f.slot] = v.0 }
            case .staticField(let f): if isRef { f.owner.sr[f.slot] = v.1 } else { f.owner.sp[f.slot] = v.0 }
            case .array: let a = obj as! VMArray; if isRef { a.r[idx] = v.1 } else { a.p[idx] = v.0 }
            }
        }
        func same(_ x: (Int64, VMObject?), _ y: (Int64, VMObject?)) -> Bool { isRef ? x.1 === y.1 : x.0 == y.0 }
        let vals = Array(args.dropFirst(coords))
        func val(_ i: Int) -> (Int64, VMObject?) { i < vals.count ? vals[i] : (0, nil) }
        // 最後の Acquire・Release・Plain・Opaque・Volatile は 1 スレッドでは同じ
        var op = name
        for s in ["Acquire", "Release", "Plain", "Opaque", "Volatile"] where op.hasSuffix(s) && op != s { op.removeLast(s.count) }
        func arith(_ x: Int64, _ y: Int64, _ f: (Int64, Int64) -> Int64) -> Int64 {
            switch vh.vt {
            case UInt8(ascii: "I"): return Int64(Int32(truncatingIfNeeded: f(x, y)))
            case UInt8(ascii: "S"): return Int64(Int16(truncatingIfNeeded: f(x, y)))
            case UInt8(ascii: "B"): return Int64(Int8(truncatingIfNeeded: f(x, y)))
            case UInt8(ascii: "C"): return Int64(UInt16(truncatingIfNeeded: f(x, y)))
            case UInt8(ascii: "Z"): return f(x, y) & 1
            case UInt8(ascii: "F"):
                let r = Float(bitPattern: UInt32(truncatingIfNeeded: x)) + Float(bitPattern: UInt32(truncatingIfNeeded: y))
                return Int64(r.bitPattern)
            case UInt8(ascii: "D"): return Int64(bitPattern: (Double(bitPattern: UInt64(bitPattern: x)) + Double(bitPattern: UInt64(bitPattern: y))).bitPattern)
            default: return f(x, y)
            }
        }
        var result: (Int64, VMObject?) = (0, nil)
        switch op {
        case "get": result = read()
        case "set": write(val(0))
        case "compareAndSet", "weakCompareAndSet":
            let ok = same(read(), val(0)); if ok { write(val(1)) }; result = (ok ? 1 : 0, nil)
        case "compareAndExchange":
            result = read(); if same(result, val(0)) { write(val(1)) }
        case "getAndSet": result = read(); write(val(0))
        case "getAndAdd": result = read(); write((arith(result.0, val(0).0, &+), nil))
        case "getAndBitwiseOr": result = read(); write((arith(result.0, val(0).0, |), nil))
        case "getAndBitwiseAnd": result = read(); write((arith(result.0, val(0).0, &), nil))
        case "getAndBitwiseXor": result = read(); write((arith(result.0, val(0).0, ^), nil))
        default:
            throw try makeThrow("Ljava/lang/UnsupportedOperationException;", "DexVM: VarHandle.\(name)")
        }
        if rt.hasPrefix("L") || rt.hasPrefix("[") { retR = result.1 } else if rt != "V" { retP = result.0 }
    }
}

extension Builtins {
    static func installVarHandles(_ vm: VM) {
        let MH = "Ljava/lang/invoke/MethodHandles;"
        let LK = "Ljava/lang/invoke/MethodHandles$Lookup;"
        let VH = "Ljava/lang/invoke/VarHandle;"
        let C = "Ljava/lang/Class;"
        /// Lookup を作る。lookupClass は呼んだメソッドのクラス
        func lookup(_ vm: VM, _ cls: VMClass? = nil) throws -> VMObject {
            let lc = try vm.findClass(LK)
            let o = VMObject(cls: lc)
            if let c = cls ?? vm.frames.last?.owner, let f = lc.findField("lookupClass"), !f.isStatic {
                o.fr[f.slot] = try vm.classObject(c)
            }
            if let f = lc.findField("allowedModes"), !f.isStatic { o.fp[f.slot] = -1 }
            return o
        }
        func handle(_ vm: VM, _ cls: VMClass, _ name: String, _ isStatic: Bool) throws -> VMObject {
            guard let f = cls.findField(name), f.isStatic == isStatic else {
                throw try vm.makeThrow("Ljava/lang/NoSuchFieldException;", "\(cls.name).\(name)")
            }
            let vt = f.type.utf8.first!
            return VMVarHandle(cls: try vm.findClass(VH), kind: isStatic ? .staticField(f) : .field(f), vt: vt)
        }
        vm.natives[MH, default: [:]]["lookup()\(LK)"] = { vm, _ in vm.ret(try lookup(vm)) }
        vm.natives[MH, default: [:]]["privateLookupIn(\(C)\(LK))\(LK)"] = { vm, a in
            vm.ret(try lookup(vm, (vm.aR(a, 0) as? VMClassObject)?.of))
        }
        vm.natives[MH, default: [:]]["arrayElementVarHandle(\(C))\(VH)"] = { vm, a in
            let ac = (try vm.nn(vm.aR(a, 0)) as! VMClassObject).of
            let e = ac.name.utf8.dropFirst().first ?? UInt8(ascii: "L")
            vm.ret(VMVarHandle(cls: try vm.findClass(VH), kind: .array, vt: e))
        }
        vm.natives[LK, default: [:]]["findVarHandle(\(C)Ljava/lang/String;\(C))\(VH)"] = { vm, a in
            let c = (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of
            vm.ret(try handle(vm, c, try vm.toJavaString(vm.aR(a, 2)), false))
        }
        vm.natives[LK, default: [:]]["findStaticVarHandle(\(C)Ljava/lang/String;\(C))\(VH)"] = { vm, a in
            let c = (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of
            vm.ret(try handle(vm, c, try vm.toJavaString(vm.aR(a, 2)), true))
        }
        vm.natives[LK, default: [:]]["unreflectVarHandle(Ljava/lang/reflect/Field;)\(VH)"] = { vm, a in
            guard let fo = vm.aR(a, 1) as? VMFieldObject else { throw try vm.makeThrow("Ljava/lang/NullPointerException;") }
            let f = fo.field
            vm.ret(VMVarHandle(cls: try vm.findClass(VH), kind: f.isStatic ? .staticField(f) : .field(f), vt: f.type.utf8.first!))
        }
        vm.natives[LK, default: [:]]["in(\(C))\(LK)"] = { vm, a in vm.ret(try lookup(vm, (vm.aR(a, 1) as? VMClassObject)?.of)) }
        for f in ["fullFence", "acquireFence", "releaseFence", "loadLoadFence", "storeStoreFence"] {
            vm.natives[VH, default: [:]]["\(f)()V"] = { _, _ in }
        }
    }
}
