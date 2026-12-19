// Annotations.swift — 注釈（annotation）のオブジェクトを作る（本物では ART の annotation_utils と libcore.reflect.AnnotationFactory）
// 本物と同じく、注釈のオブジェクトは libcore の AnnotationFactory（Proxy）で作り、値は AnnotationMember で渡す。

extension VM {
    // MARK: どこの注釈か
    func annDir(_ c: VMClass) -> (DexFile, DexAnnotationsDir)? {
        guard let d = c.dex, let cd = c.def, let dir = d.annotations(cd) else { return nil }
        return (d, dir)
    }
    func classAnnotations(_ c: VMClass) -> (DexFile, [DexAnnotation])? {
        guard let (d, dir) = annDir(c) else { return nil }
        return (d, dir.classSet)
    }
    /// dalvik.annotation.InnerClass の (名前, accessFlags)。名前が nil なら名前の無いクラス
    func innerClassInfo(_ c: VMClass) -> (name: String?, flags: Int)? {
        guard let (d, set) = classAnnotations(c) else { return nil }
        for an in set where d.types[an.typeIdx] == "Ldalvik/annotation/InnerClass;" {
            var name: String? = nil, flags = 0
            for e in an.elements {
                switch (d.strings[e.name], e.value) {
                case ("name", .string(let i)): name = d.strings[i]
                case ("accessFlags", .int(let x)): flags = Int(x)
                default: break
                }
            }
            return (name, flags)
        }
        return nil
    }
    func hasEnclosingClassAnnotation(_ c: VMClass) -> Bool? {
        guard let (d, set) = classAnnotations(c) else { return c.dex == nil ? nil : false }
        return set.contains { d.types[$0.typeIdx] == "Ldalvik/annotation/EnclosingClass;" }
    }
    func fieldAnnotations(_ f: VMField) -> (DexFile, [DexAnnotation])? {
        guard let (d, dir) = annDir(f.owner) else { return nil }
        for (i, set) in dir.fields {
            let r = d.fields[i]
            if d.strings[r.nameIdx] == f.name && d.types[r.typeIdx] == f.type { return (d, set) }
        }
        return nil
    }
    func methodAnnotations(_ m: VMMethod) -> (DexFile, [DexAnnotation])? {
        guard let (d, dir) = annDir(m.owner) else { return nil }
        for (i, set) in dir.methods where d.methodName(i) == m.name && d.methodDesc(i) == m.desc { return (d, set) }
        return nil
    }
    func paramAnnotations(_ m: VMMethod) -> (DexFile, [[DexAnnotation]])? {
        guard let (d, dir) = annDir(m.owner) else { return nil }
        for (i, list) in dir.params where d.methodName(i) == m.name && d.methodDesc(i) == m.desc { return (d, list) }
        return nil
    }

    // MARK: 値 → Java の物
    func boxed(_ cls: String, _ v: Int64) throws -> VMObject {
        let o = newObject(try findClass("Ljava/lang/\(cls);")); o.fp[0] = v; return o
    }
    /// 注釈の値を Java の物にする。type は注釈のメソッドの戻り値の型（配列の要素の型を決めるのに使う）
    func annObject(_ d: DexFile, _ v: DexAnnValue, type: String) throws -> VMObject? {
        switch v {
        case .byte(let x): return try boxed("Byte", x)
        case .short(let x): return try boxed("Short", x)
        case .char(let x): return try boxed("Character", x)
        case .int(let x): return try boxed("Integer", x)
        case .long(let x): return try boxed("Long", x)
        case .boolean(let b): return try boxed("Boolean", b ? 1 : 0)
        case .float(let x): return try boxed("Float", Int64(x))
        case .double(let x): return try boxed("Double", Int64(bitPattern: x))
        case .string(let i): return str(d.strings[i])
        case .type(let i): return try classObject(findClass(d.types[i]))
        case .enumField(let i):
            let r = d.fields[i]
            let c = try findClass(d.types[r.classIdx]); try ensureInit(c)
            guard let f = c.fields[d.strings[r.nameIdx]] else { return nil }
            return c.sr[f.slot]
        case .array(let items):
            let et = type.hasPrefix("[") ? String(type.dropFirst()) : "Ljava/lang/Object;"
            let arr = try newArray(type.hasPrefix("[") ? type : "[Ljava/lang/Object;", items.count)
            for (i, it) in items.enumerated() {
                if arr.elem == UInt8(ascii: "L") { arr.r[i] = try annObject(d, it, type: et); continue }
                switch it {
                case .byte(let x), .short(let x), .char(let x), .int(let x), .long(let x): arr.p[i] = x
                case .boolean(let b): arr.p[i] = b ? 1 : 0
                case .float(let x): arr.p[i] = Int64(x)
                case .double(let x): arr.p[i] = Int64(bitPattern: x)
                default: break
                }
            }
            return arr
        case .annotation(let a): return try annotationObject(d, a)
        case .field, .method, .methodType, .methodHandle, .null: return nil
        }
    }

    /// 注釈 1 つ → java.lang.annotation.Annotation の物（AnnotationFactory.createAnnotation）
    func annotationObject(_ d: DexFile, _ a: DexAnnotation) throws -> VMObject? {
        guard let ac = try? findClass(d.types[a.typeIdx]) else { return nil }
        let mcls = try findClass("Ljava/lang/reflect/Method;")
        let amc = try findClass("Llibcore/reflect/AnnotationMember;"); try ensureInit(amc)
        let members = try newArray("[Llibcore/reflect/AnnotationMember;", a.elements.count)
        let ctor = amc.methods["<init>(Ljava/lang/String;Ljava/lang/Object;Ljava/lang/Class;Ljava/lang/reflect/Method;)V"]!
        for (i, e) in a.elements.enumerated() {
            let name = d.strings[e.name]
            guard let m = ac.methods.values.first(where: { $0.name == name && $0.desc.hasPrefix("()") }) else { continue }
            let rt = String(m.desc.dropFirst(2))
            let o = newObject(amc)
            try invoke(ctor, args: [.ref(o), .ref(str(name)), .ref(try annObject(d, e.value, type: rt)),
                                     .ref(try classObject(findClass(rt))), .ref(VMCtorObject(cls: mcls, method: m))])
            members.r[i] = o
        }
        let fc = try findClass("Llibcore/reflect/AnnotationFactory;"); try ensureInit(fc)
        try invoke(fc.methods["createAnnotation(Ljava/lang/Class;[Llibcore/reflect/AnnotationMember;)Ljava/lang/annotation/Annotation;"]!,
                   args: [.ref(try classObject(ac)), .ref(members)])
        return retR
    }

    /// 実行時に見える注釈の一覧（RUNTIME のものだけ）
    func runtimeAnnotations(_ src: (DexFile, [DexAnnotation])?) throws -> [(VMClass, VMObject)] {
        guard let (d, set) = src else { return [] }
        var out: [(VMClass, VMObject)] = []
        for a in set where a.visibility == DexAnnotation.runtime {
            guard let c = try? findClass(d.types[a.typeIdx]), let o = try annotationObject(d, a) else { continue }
            out.append((c, o))
        }
        return out
    }

    /// 注釈のメソッドの既定値（注釈クラスの dalvik.annotation.AnnotationDefault）
    func annotationDefault(_ m: VMMethod) throws -> VMObject? {
        guard let (d, set) = classAnnotations(m.owner) else { return nil }
        for a in set where d.types[a.typeIdx] == "Ldalvik/annotation/AnnotationDefault;" {
            for e in a.elements where d.strings[e.name] == "value" {
                guard case .annotation(let inner) = e.value else { continue }
                for ie in inner.elements where d.strings[ie.name] == m.name {
                    return try annObject(d, ie.value, type: String(m.desc.dropFirst(2)))
                }
            }
        }
        return nil
    }

    /// クラスの注釈（親から @Inherited のものも）
    func inheritedAnnotations(_ c: VMClass) throws -> [(VMClass, VMObject)] {
        var out = try runtimeAnnotations(classAnnotations(c))
        var k = c.superClass
        while let s = k {
            for (ac, o) in try runtimeAnnotations(classAnnotations(s)) where !out.contains(where: { $0.0 === ac }) {
                if isInheritedAnnotation(ac) { out.append((ac, o)) }
            }
            k = s.superClass
        }
        return out
    }
    func isInheritedAnnotation(_ ac: VMClass) -> Bool {
        guard let (d, set) = classAnnotations(ac) else { return false }
        return set.contains { d.types[$0.typeIdx] == "Ljava/lang/annotation/Inherited;" }
    }

    // MARK: Class・Field・Method・Constructor のメソッド
    func installAnnotations() {
        let CLS = "Ljava/lang/Class;", ANN = "Ljava/lang/annotation/Annotation;"
        typealias Src = (VM, Int) throws -> [(VMClass, VMObject)]
        func arr(_ vm: VM, _ list: [VMObject]) throws -> VMArray {
            let a = try vm.newArray("[\(ANN)", list.count)
            for (i, o) in list.enumerated() { a.r[i] = o }
            return a
        }
        func want(_ vm: VM, _ a: Int) throws -> VMClass { (try vm.nn(vm.aR(a, 1)) as! VMClassObject).of }
        /// getAnnotationsByType: 直接のもの。無ければ @Repeatable の入れ物（value()）の中から
        func byType(_ vm: VM, _ list: [(VMClass, VMObject)], _ w: VMClass) throws -> VMArray {
            var found = list.filter { $0.0 === w }.map { $0.1 }
            if found.isEmpty {
                for (c, o) in list {
                    guard c.methods["value()[\(w.name)"] != nil, let m = o.cls.findVirtual("value()[\(w.name)") else { continue }
                    try vm.invoke(m, args: [.ref(o)])
                    if let inner = vm.retR as? VMArray { found += inner.r.compactMap { $0 } }
                }
            }
            let a = try vm.newArray("[\(w.name)", found.count)
            for (i, o) in found.enumerated() { a.r[i] = o }
            return a
        }
        func add(_ cls: String, all: @escaping Src, declared: @escaping Src) {
            addNative(cls, "getAnnotation", "(\(CLS))\(ANN)") { vm, a in
                let w = try want(vm, a); vm.ret(try all(vm, a).first { $0.0 === w }?.1)
            }
            addNative(cls, "getDeclaredAnnotation", "(\(CLS))\(ANN)") { vm, a in
                let w = try want(vm, a); vm.ret(try declared(vm, a).first { $0.0 === w }?.1)
            }
            addNative(cls, "isAnnotationPresent", "(\(CLS))Z") { vm, a in
                let w = try want(vm, a); vm.ret(try all(vm, a).contains { $0.0 === w })
            }
            addNative(cls, "getAnnotations", "()[\(ANN)") { vm, a in vm.ret(try arr(vm, all(vm, a).map { $0.1 })) }
            addNative(cls, "getDeclaredAnnotations", "()[\(ANN)") { vm, a in vm.ret(try arr(vm, declared(vm, a).map { $0.1 })) }
            addNative(cls, "getAnnotationsByType", "(\(CLS))[\(ANN)") { vm, a in vm.ret(try byType(vm, all(vm, a), want(vm, a))) }
            addNative(cls, "getDeclaredAnnotationsByType", "(\(CLS))[\(ANN)") { vm, a in vm.ret(try byType(vm, declared(vm, a), want(vm, a))) }
        }
        add(CLS, all: { vm, a in try vm.inheritedAnnotations((vm.aR(a, 0) as! VMClassObject).of) },
            declared: { vm, a in try vm.runtimeAnnotations(vm.classAnnotations((vm.aR(a, 0) as! VMClassObject).of)) })
        let fieldSrc: Src = { vm, a in try vm.runtimeAnnotations(vm.fieldAnnotations((vm.aR(a, 0) as! VMFieldObject).field)) }
        add("Ljava/lang/reflect/Field;", all: fieldSrc, declared: fieldSrc)
        let methodSrc: Src = { vm, a in try vm.runtimeAnnotations(vm.methodAnnotations((vm.aR(a, 0) as! VMCtorObject).method)) }
        for k in ["Ljava/lang/reflect/Method;", "Ljava/lang/reflect/Constructor;"] {
            add(k, all: methodSrc, declared: methodSrc)
            addNative(k, "getParameterAnnotations", "()[[\(ANN)") { vm, a in
                let m = (vm.aR(a, 0) as! VMCtorObject).method
                let n = descParams(m.desc).count
                let lists = vm.paramAnnotations(m)
                let out = try vm.newArray("[[\(ANN)", n)
                for i in 0..<n {
                    var objs: [VMObject] = []
                    if let (d, ls) = lists, i < ls.count {
                        objs = try vm.runtimeAnnotations((d, ls[i])).map { $0.1 }
                    }
                    out.r[i] = try arr(vm, objs)
                }
                vm.ret(out)
            }
        }
        addNative("Ljava/lang/reflect/Method;", "getDefaultValue", "()Ljava/lang/Object;") { vm, a in
            vm.ret(try vm.annotationDefault((vm.aR(a, 0) as! VMCtorObject).method))
        }
        // Method・Constructor の equals・hashCode・toString（本物の Java と同じ形）
        func typeName(_ d: String) -> String {
            var dims = 0, t = Substring(d)
            while t.hasPrefix("[") { dims += 1; t = t.dropFirst() }
            let prim: [Character: String] = ["I": "int", "J": "long", "Z": "boolean", "B": "byte", "C": "char", "S": "short", "F": "float", "D": "double", "V": "void"]
            var base = t.count == 1 ? (prim[t.first!] ?? String(t)) : String(t.dropFirst().dropLast().map { $0 == "/" ? "." : $0 })
            for _ in 0..<dims { base += "[]" }
            return base
        }
        func mods(_ a: UInt32) -> String {
            let names: [(UInt32, String)] = [(0x1, "public"), (0x4, "protected"), (0x2, "private"), (0x400, "abstract"), (0x8, "static"),
                                             (0x10, "final"), (0x20, "synchronized"), (0x100, "native"), (0x800, "strictfp")]
            return names.filter { a & $0.0 != 0 }.map { $0.1 }.joined(separator: " ")
        }
        for k in ["Ljava/lang/reflect/Method;", "Ljava/lang/reflect/Constructor;"] {
            let isM = k.contains("Method")
            addNative(k, "equals", "(Ljava/lang/Object;)Z") { vm, a in
                guard let x = vm.aR(a, 0) as? VMCtorObject, let y = vm.aR(a, 1) as? VMCtorObject, x.cls === y.cls else { vm.ret(false); return }
                vm.ret(x.method === y.method || (x.method.owner === y.method.owner && x.method.name == y.method.name && x.method.desc == y.method.desc))
            }
            addNative(k, "hashCode", "()I") { vm, a in
                let m = (vm.aR(a, 0) as! VMCtorObject).method
                func h(_ s: String) -> Int32 { var r: Int32 = 0; for u in s.utf16 { r = r &* 31 &+ Int32(u) }; return r }
                vm.ret(isM ? h(m.owner.javaName) ^ h(m.name) : h(m.owner.javaName))
            }
            addNative(k, "toString", "()Ljava/lang/String;") { vm, a in
                let m = (vm.aR(a, 0) as! VMCtorObject).method
                var s = mods(m.access & (isM ? 0xD3F : 0x7))
                if !s.isEmpty { s += " " }
                let ret = String(m.desc[m.desc.index(after: m.desc.firstIndex(of: ")")!)...])
                if isM { s += typeName(ret) + " " + m.owner.javaName + "." + m.name } else { s += m.owner.javaName }
                s += "(" + descParams(m.desc).map(typeName).joined(separator: ",") + ")"
                vm.ret(s)
            }
        }
        addNative(CLS, "isAnnotation", "()Z") { vm, a in vm.ret((vm.aR(a, 0) as! VMClassObject).of.access & 0x2000 != 0) }
    }
}
