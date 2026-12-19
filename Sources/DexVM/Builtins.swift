// Builtins.swift — Java の基本のクラスを Swift で作ったもの（Wine の「自前の DLL」にあたる）
//
// ステップ 1 では java.lang のよく使うものだけ。あとで Android の libcore（本物の Java のライブラリ）を
// 読み込むようにして、ここは「ネイティブ部分」だけにしていく予定。

#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

/// StringBuilder・StringBuffer の中身
public final class VMStringBuilder: VMObject {
    public var buf: [UInt16] = []
}

// MARK: - ネイティブの関数の中で使う道具

extension VM {
    @inline(__always) public func aI(_ b: Int, _ i: Int) -> Int32 { Int32(truncatingIfNeeded: p[b + i]) }
    @inline(__always) public func aJ(_ b: Int, _ i: Int) -> Int64 { p[b + i] }
    @inline(__always) public func aF(_ b: Int, _ i: Int) -> Float { Float(bitPattern: UInt32(truncatingIfNeeded: p[b + i])) }
    @inline(__always) public func aD(_ b: Int, _ i: Int) -> Double { Double(bitPattern: UInt64(bitPattern: p[b + i])) }
    @inline(__always) public func aR(_ b: Int, _ i: Int) -> VMObject? { r[b + i] }
    @inline(__always) public func aS(_ b: Int, _ i: Int) -> VMString? { r[b + i] as? VMString }

    @inline(__always) public func ret(_ v: Int32) { retP = Int64(v) }
    @inline(__always) public func ret(_ v: Int64) { retP = v }
    @inline(__always) public func ret(_ v: Bool) { retP = v ? 1 : 0 }
    @inline(__always) public func ret(_ v: Float) { retP = Int64(v.bitPattern) }
    @inline(__always) public func ret(_ v: Double) { retP = Int64(bitPattern: v.bitPattern) }
    @inline(__always) public func ret(_ o: VMObject?) { retR = o }
    @inline(__always) public func ret(_ s: String) { retR = str(s) }

    /// null なら NullPointerException
    public func nn(_ o: VMObject?) throws -> VMObject {
        guard let o = o else { throw try makeThrow("Ljava/lang/NullPointerException;", nil) }
        return o
    }
    public func nnS(_ o: VMObject?) throws -> VMString {
        guard let s = o as? VMString else { throw try makeThrow("Ljava/lang/NullPointerException;", nil) }
        return s
    }
}

/// Swift でクラスを組み立てる道具
public final class ClassBuilder {
    let vm: VM
    public let c: VMClass
    var instanceFields: [(String, String)] = []
    var staticFields: [(String, String)] = []

    init(vm: VM, c: VMClass) { self.vm = vm; self.c = c }

    public func field(_ name: String, _ type: String) { instanceFields.append((name, type)) }
    public func staticField(_ name: String, _ type: String) { staticFields.append((name, type)) }

    public func method(_ name: String, _ desc: String, _ fn: @escaping NativeFn) {
        c.methods[name + desc] = VMMethod(name: name, desc: desc, owner: c, access: 0x0101, code: nil, native: fn, dex: nil)
    }
    public func staticMethod(_ name: String, _ desc: String, _ fn: @escaping NativeFn) {
        c.methods[name + desc] = VMMethod(name: name, desc: desc, owner: c, access: 0x0109, code: nil, native: fn, dex: nil)
    }
    public func abstractMethod(_ name: String, _ desc: String) {
        c.methods[name + desc] = VMMethod(name: name, desc: desc, owner: c, access: 0x0401, code: nil, native: nil, dex: nil)
    }
}

extension VM {
    /// Swift でクラスを作る
    @discardableResult
    public func defineClass(_ name: String, super sup: String? = "Ljava/lang/Object;", interfaces: [String] = [],
                            access: UInt32 = 0x0001, _ body: (ClassBuilder) -> Void = { _ in }) -> VMClass {
        let c = VMClass(name: name, dex: nil, def: nil)
        c.access = access
        if let s = sup { c.superClass = classes[s] }
        c.interfaces = interfaces.compactMap { classes[$0] }
        let b = ClassBuilder(vm: self, c: c)
        body(b)
        var slot = c.superClass?.instanceFieldCount ?? 0
        for (n, t) in b.instanceFields {
            c.fields[n] = VMField(name: n, type: t, owner: c, isStatic: false, slot: slot); slot += 1
        }
        c.instanceFieldCount = slot
        for (i, (n, t)) in b.staticFields.enumerated() {
            c.fields[n] = VMField(name: n, type: t, owner: c, isStatic: true, slot: i)
        }
        c.sp = [Int64](repeating: 0, count: b.staticFields.count)
        c.sr = [VMObject?](repeating: nil, count: b.staticFields.count)
        c.initState = .done
        classes[name] = c
        buildVTable(c)
        return c
    }

    func defineInterface(_ name: String, extends: [String] = [], _ body: (ClassBuilder) -> Void = { _ in }) {
        defineClass(name, super: "Ljava/lang/Object;", interfaces: extends, access: 0x0601, body)
    }
}

// MARK: - 数を Java と同じ形の文字列にする

func javaDoubleString(_ d: Double) -> String {
    if d.isNaN { return "NaN" }
    if d.isInfinite { return d < 0 ? "-Infinity" : "Infinity" }
    if d == 0 { return d.sign == .minus ? "-0.0" : "0.0" }
    return javaFormat(neg: d < 0, swift: "\(abs(d))")
}

func javaFloatString(_ f: Float) -> String {
    if f.isNaN { return "NaN" }
    if f.isInfinite { return f < 0 ? "-Infinity" : "Infinity" }
    if f == 0 { return f.sign == .minus ? "-0.0" : "0.0" }
    return javaFormat(neg: f < 0, swift: "\(abs(f))")
}

/// Swift の最短の表し方（"1234.5"・"1.5e-05"・"1e+16"）から、数字の並びと 10 の何乗かを取り出して Java の形にする
private func javaFormat(neg: Bool, swift s: String) -> String {
    var mant = s, exp = 0
    if let e = s.firstIndex(where: { $0 == "e" || $0 == "E" }) {
        mant = String(s[..<e])
        exp = Int(s[s.index(after: e)...].replacingPlus()) ?? 0
    }
    var intPart = mant, frac = ""
    if let dot = mant.firstIndex(of: ".") {
        intPart = String(mant[..<dot]); frac = String(mant[mant.index(after: dot)...])
    }
    // 数字の並び（先頭の 0 を除く）と、小数点の位置
    var digits = Array(intPart + frac)
    var point = intPart.count + exp
    while digits.count > 1 && digits.first == "0" { digits.removeFirst(); point -= 1 }
    while digits.count > 1 && digits.last == "0" { digits.removeLast() }
    let value10 = point - 1   // 科学表記のときの指数
    var out = neg ? "-" : ""
    if value10 >= -3 && value10 < 7 {
        if point <= 0 {
            out += "0." + String(repeating: "0", count: -point) + String(digits)
        } else if point >= digits.count {
            out += String(digits) + String(repeating: "0", count: point - digits.count) + ".0"
        } else {
            out += String(digits[..<point]) + "." + String(digits[point...])
        }
    } else {
        out += String(digits[0]) + "." + (digits.count > 1 ? String(digits[1...]) : "0") + "E" + String(value10)
    }
    return out
}

private extension Substring {
    func replacingPlus() -> String { String(self.filter { $0 != "+" }) }
}

// MARK: - 組み込みのクラス

enum Builtins {
    static func install(_ vm: VM) {
        let O = "Ljava/lang/Object;", S = "Ljava/lang/String;"

        // --- java.lang.Object ---
        vm.defineClass(O, super: nil) { b in
            b.method("<init>", "()V") { _, _ in }
            b.method("hashCode", "()I") { vm, a in vm.ret(vm.identityHash(vm.aR(a, 0)!)) }
            b.method("equals", "(Ljava/lang/Object;)Z") { vm, a in vm.ret(vm.aR(a, 0) === vm.aR(a, 1)) }
            b.method("toString", "()Ljava/lang/String;") { vm, a in
                let o = vm.aR(a, 0)!
                try vm.invokeVirtual(o, "hashCode()I")
                let h = UInt32(truncatingIfNeeded: vm.retP)
                vm.ret(o.cls.javaName + "@" + String(h, radix: 16))
            }
            b.method("getClass", "()Ljava/lang/Class;") { vm, a in vm.ret(try vm.classObject(vm.aR(a, 0)!.cls)) }
            b.method("clone", "()Ljava/lang/Object;") { vm, a in
                let o = vm.aR(a, 0)!
                if let arr = o as? VMArray {
                    let n = VMArray(cls: arr.cls, count: arr.count)
                    if arr.isRef { n.r = arr.r.map { $0 } } else { n.p = arr.p.copy() }
                    vm.ret(n)
                    return
                }
                guard o.cls.isSubclass(of: try vm.findClass("Ljava/lang/Cloneable;")) else {
                    throw try vm.makeThrow("Ljava/lang/CloneNotSupportedException;", o.cls.javaName)
                }
                let n = vm.newObject(o.cls)
                n.fp = o.fp; n.fr = o.fr.map { $0 }
                vm.ret(n)
            }
            b.method("notify", "()V") { _, _ in }
            b.method("notifyAll", "()V") { _, _ in }
            // 待つ: スレッドが 1 本なので、ほかの仕事を 1 つ進めて戻る（本物でも理由なく起きることはある）。
            // 何も無くて長い待ちなら、永遠に止まらないように InterruptedException
            func waitFor(_ vm: VM, _ ms: Int64) throws {
                if try vm.pumpOne(deadline: ms == 0 ? nil : vm.javaNanos() + ms * 1_000_000) { return }
                if ms == 0 { throw try vm.makeThrow("Ljava/lang/InterruptedException;", "DexVM: nothing to wait for (single thread)") }
                vm.skipTime(nanos: ms * 1_000_000)   // 待つ代わりに時計を進める
            }
            b.method("wait", "()V") { vm, _ in try waitFor(vm, 0) }
            b.method("wait", "(J)V") { vm, a in try waitFor(vm, vm.aJ(a, 1)) }
            b.method("wait", "(JI)V") { vm, a in try waitFor(vm, max(1, vm.aJ(a, 1))) }
            b.method("finalize", "()V") { _, _ in }
        }
        vm.defineInterface("Ljava/lang/Cloneable;")
        vm.defineInterface("Ljava/io/Serializable;")
        vm.defineInterface("Ljava/lang/Runnable;") { b in b.abstractMethod("run", "()V") }
        vm.defineInterface("Ljava/lang/Comparable;") { b in b.abstractMethod("compareTo", "(Ljava/lang/Object;)I") }
        vm.defineInterface("Ljava/lang/Appendable;") { b in
            b.abstractMethod("append", "(Ljava/lang/CharSequence;)Ljava/lang/Appendable;")
            b.abstractMethod("append", "(Ljava/lang/CharSequence;II)Ljava/lang/Appendable;")
            b.abstractMethod("append", "(C)Ljava/lang/Appendable;")
        }
        vm.defineInterface("Ljava/lang/CharSequence;") { b in
            b.abstractMethod("length", "()I")
            b.abstractMethod("charAt", "(I)C")
            b.abstractMethod("toString", "()Ljava/lang/String;")
        }
        vm.defineInterface("Ljava/lang/AutoCloseable;") { b in b.abstractMethod("close", "()V") }
        vm.defineInterface("Ljava/lang/reflect/Type;")

        // --- java.lang.Class ---
        vm.defineClass("Ljava/lang/Class;", interfaces: ["Ljava/lang/reflect/Type;"]) { b in
            // 注釈（annotation）はまだ読まない: いつも「無い」
            b.method("getAnnotation", "(Ljava/lang/Class;)Ljava/lang/annotation/Annotation;") { vm, _ in vm.ret(nil as VMObject?) }
            b.method("getDeclaredAnnotation", "(Ljava/lang/Class;)Ljava/lang/annotation/Annotation;") { vm, _ in vm.ret(nil as VMObject?) }
            b.method("isAnnotationPresent", "(Ljava/lang/Class;)Z") { vm, _ in vm.ret(false) }
            b.method("getAnnotations", "()[Ljava/lang/annotation/Annotation;") { vm, _ in vm.ret(try vm.newArray("[Ljava/lang/annotation/Annotation;", 0)) }
            b.method("getDeclaredAnnotations", "()[Ljava/lang/annotation/Annotation;") { vm, _ in vm.ret(try vm.newArray("[Ljava/lang/annotation/Annotation;", 0)) }
            b.method("getAnnotationsByType", "(Ljava/lang/Class;)[Ljava/lang/annotation/Annotation;") { vm, _ in vm.ret(try vm.newArray("[Ljava/lang/annotation/Annotation;", 0)) }
            b.method("getName", "()Ljava/lang/String;") { vm, a in
                vm.ret((vm.aR(a, 0) as! VMClassObject).of.javaName)
            }
            b.method("getCanonicalName", "()Ljava/lang/String;") { vm, a in
                let n = (vm.aR(a, 0) as! VMClassObject).of.javaName
                // 名前の無いクラス（$1 など）は null
                if n.split(separator: "$").dropFirst().contains(where: { $0.first?.isNumber == true }) { vm.ret(nil as VMObject?); return }
                vm.ret(String(n.map { $0 == "$" ? "." : $0 }))
            }
            // 名前の $ で見分ける（本物は dex の注釈 InnerClass・EnclosingClass を見る）
            b.method("isMemberClass", "()Z") { vm, a in
                let c = (vm.aR(a, 0) as! VMClassObject).of
                if c.dex != nil, let ic = vm.innerClassInfo(c) {
                    vm.ret(ic.name != nil && vm.hasEnclosingClassAnnotation(c) == true); return
                }
                let n = c.javaName
                guard let last = n.split(separator: "$").dropFirst().last else { vm.ret(false); return }
                vm.ret(last.first?.isNumber == false)
            }
            b.method("isLocalClass", "()Z") { vm, a in
                let n = (vm.aR(a, 0) as! VMClassObject).of.javaName
                guard let last = n.split(separator: "$").dropFirst().last else { vm.ret(false); return }
                vm.ret(last.first?.isNumber == true && !last.allSatisfy(\.isNumber))
            }
            for m in ["getEnclosingClass", "getDeclaringClass"] {
                b.method(m, "()Ljava/lang/Class;") { vm, a in
                    let c = (vm.aR(a, 0) as! VMClassObject).of
                    guard c.name.hasPrefix("L"), let i = c.name.lastIndex(of: "$") else { vm.ret(nil as VMObject?); return }
                    vm.ret(try? vm.classObject(vm.findClass(String(c.name[..<i]) + ";")))
                }
            }
            b.method("getDeclaredClasses", "()[Ljava/lang/Class;") { vm, a in
                // 名前が「自分$名前」（数字でない・さらに $ が無い）のクラスを dex から集める
                let c = (vm.aR(a, 0) as! VMClassObject).of
                let pre = String(c.name.dropLast()) + "$"
                var out: [VMObject] = []
                var seen = Set<String>()
                for d in vm.dexFiles {
                    for cd in d.classDefs {
                        let n = d.types[cd.classIdx]
                        guard n.hasPrefix(pre), !seen.contains(n) else { continue }
                        let rest = n.dropFirst(pre.count).dropLast()
                        if rest.isEmpty || rest.contains("$") || rest.first!.isNumber { continue }
                        seen.insert(n)
                        if let k = try? vm.findClass(n), let o = try? vm.classObject(k) { out.append(o) }
                    }
                }
                let arr = try vm.newArray("[Ljava/lang/Class;", out.count)
                for (i, o) in out.enumerated() { arr.r[i] = o }
                vm.ret(arr)
            }
            b.method("isAnonymousClass", "()Z") { vm, a in
                let c = (vm.aR(a, 0) as! VMClassObject).of
                if c.dex != nil, let ic = vm.innerClassInfo(c) { vm.ret(ic.name == nil); return }
                let n = c.javaName
                vm.ret(n.split(separator: "$").last.map { $0.allSatisfy(\.isNumber) } == true && n.contains("$"))
            }
            b.method("getSimpleName", "()Ljava/lang/String;") { vm, a in
                // 配列は「要素の名前 + []」（int[]・String[][]）
                var c = (vm.aR(a, 0) as! VMClassObject).of, dims = ""
                while c.isArray, let ct = c.componentType { c = ct; dims += "[]" }
                let n = c.javaName
                let last = n.split(separator: ".").last.map(String.init) ?? n
                vm.ret(String(last.split(separator: "$").last ?? Substring(last)) + dims)
            }
            b.method("toString", "()Ljava/lang/String;") { vm, a in
                let c = (vm.aR(a, 0) as! VMClassObject).of
                vm.ret(c.name.utf8.count == 1 ? c.javaName : (c.isInterface ? "interface " : "class ") + c.javaName)
            }
            b.method("isInstance", "(Ljava/lang/Object;)Z") { vm, a in
                let c = (vm.aR(a, 0) as! VMClassObject).of
                vm.ret(vm.aR(a, 1).map { $0.cls.isSubclass(of: c) } ?? false)
            }
            b.method("desiredAssertionStatus", "()Z") { vm, _ in vm.ret(false) }
            b.method("getSuperclass", "()Ljava/lang/Class;") { vm, a in
                let c = (vm.aR(a, 0) as! VMClassObject).of
                vm.ret(try c.superClass.map { try vm.classObject($0) })
            }
        }

        // --- java.lang.String ---
        let stringClass = vm.defineClass(S, interfaces: ["Ljava/io/Serializable;", "Ljava/lang/Comparable;", "Ljava/lang/CharSequence;"]) { b in
            b.staticField("CASE_INSENSITIVE_ORDER", "Ljava/util/Comparator;")   // 中身は初めて使う時に（Interpreter.resolveField）
            b.method("<init>", "()V") { _, _ in }
            b.method("<init>", "(Ljava/lang/String;)V") { vm, a in
                (vm.aR(a, 0) as! VMString).chars = try vm.nnS(vm.aR(a, 1)).chars
            }
            b.method("<init>", "([C)V") { vm, a in
                let arr = try vm.nn(vm.aR(a, 1)) as! VMArray
                (vm.aR(a, 0) as! VMString).chars = arr.p.map { UInt16(truncatingIfNeeded: $0) }
            }
            b.method("<init>", "([CII)V") { vm, a in
                let arr = try vm.nn(vm.aR(a, 1)) as! VMArray
                let off = Int(vm.aI(a, 2)), n = Int(vm.aI(a, 3))
                guard off >= 0, n >= 0, off + n <= arr.count else {
                    throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil)
                }
                (vm.aR(a, 0) as! VMString).chars = arr.p[off..<(off + n)].map { UInt16(truncatingIfNeeded: $0) }
            }
            b.method("length", "()I") { vm, a in vm.ret(Int32((vm.aR(a, 0) as! VMString).chars.count)) }
            b.method("isEmpty", "()Z") { vm, a in vm.ret((vm.aR(a, 0) as! VMString).chars.isEmpty) }
            b.method("charAt", "(I)C") { vm, a in
                let s = vm.aR(a, 0) as! VMString, i = Int(vm.aI(a, 1))
                guard i >= 0 && i < s.chars.count else {
                    throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", "index=\(i) length=\(s.chars.count)")
                }
                vm.ret(Int32(s.chars[i]))
            }
            b.method("hashCode", "()I") { vm, a in vm.ret((vm.aR(a, 0) as! VMString).javaHash) }
            b.method("equals", "(Ljava/lang/Object;)Z") { vm, a in
                let s = vm.aR(a, 0) as! VMString
                vm.ret((vm.aR(a, 1) as? VMString)?.chars == s.chars)
            }
            b.method("equalsIgnoreCase", "(Ljava/lang/String;)Z") { vm, a in
                let s = vm.aR(a, 0) as! VMString
                guard let t = vm.aR(a, 1) as? VMString else { vm.ret(false); return }
                vm.ret(s.string.lowercased() == t.string.lowercased())
            }
            b.method("toString", "()Ljava/lang/String;") { vm, a in vm.ret(vm.aR(a, 0)) }
            b.method("intern", "()Ljava/lang/String;") { vm, a in vm.ret(vm.intern((vm.aR(a, 0) as! VMString).chars)) }
            b.method("concat", "(Ljava/lang/String;)Ljava/lang/String;") { vm, a in
                vm.ret(vm.str((vm.aR(a, 0) as! VMString).chars + (try vm.nnS(vm.aR(a, 1))).chars))
            }
            func sub(_ vm: VM, _ s: VMString, _ from: Int, _ to: Int) throws -> VMString {
                guard from >= 0, to <= s.chars.count, from <= to else {
                    throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", "begin \(from), end \(to), length \(s.chars.count)")
                }
                return vm.str(Array(s.chars[from..<to]))
            }
            b.method("substring", "(I)Ljava/lang/String;") { vm, a in
                let s = vm.aR(a, 0) as! VMString
                vm.ret(try sub(vm, s, Int(vm.aI(a, 1)), s.chars.count))
            }
            b.method("substring", "(II)Ljava/lang/String;") { vm, a in
                vm.ret(try sub(vm, vm.aR(a, 0) as! VMString, Int(vm.aI(a, 1)), Int(vm.aI(a, 2))))
            }
            b.method("subSequence", "(II)Ljava/lang/CharSequence;") { vm, a in
                vm.ret(try sub(vm, vm.aR(a, 0) as! VMString, Int(vm.aI(a, 1)), Int(vm.aI(a, 2))))
            }
            func indexOf(_ h: [UInt16], _ n: [UInt16], from: Int) -> Int {
                if n.isEmpty { return min(max(from, 0), h.count) }
                var i = max(from, 0)
                while i + n.count <= h.count {
                    if h[i] == n[0] && Array(h[i..<(i + n.count)]) == n { return i }
                    i += 1
                }
                return -1
            }
            b.method("indexOf", "(I)I") { vm, a in
                let s = vm.aR(a, 0) as! VMString, c = UInt16(truncatingIfNeeded: vm.aI(a, 1))
                vm.ret(Int32(s.chars.firstIndex(of: c) ?? -1))
            }
            b.method("indexOf", "(II)I") { vm, a in
                let s = vm.aR(a, 0) as! VMString, c = UInt16(truncatingIfNeeded: vm.aI(a, 1))
                vm.ret(Int32(indexOf(s.chars, [c], from: Int(vm.aI(a, 2)))))
            }
            b.method("lastIndexOf", "(I)I") { vm, a in
                let s = vm.aR(a, 0) as! VMString, c = UInt16(truncatingIfNeeded: vm.aI(a, 1))
                vm.ret(Int32(s.chars.lastIndex(of: c) ?? -1))
            }
            b.method("indexOf", "(Ljava/lang/String;)I") { vm, a in
                vm.ret(Int32(indexOf((vm.aR(a, 0) as! VMString).chars, try vm.nnS(vm.aR(a, 1)).chars, from: 0)))
            }
            b.method("indexOf", "(Ljava/lang/String;I)I") { vm, a in
                vm.ret(Int32(indexOf((vm.aR(a, 0) as! VMString).chars, try vm.nnS(vm.aR(a, 1)).chars, from: Int(vm.aI(a, 2)))))
            }
            b.method("contains", "(Ljava/lang/CharSequence;)Z") { vm, a in
                let t = try vm.toJavaString(vm.nn(vm.aR(a, 1)))
                vm.ret(indexOf((vm.aR(a, 0) as! VMString).chars, Array(t.utf16), from: 0) >= 0)
            }
            b.method("startsWith", "(Ljava/lang/String;)Z") { vm, a in
                let s = (vm.aR(a, 0) as! VMString).chars, t = try vm.nnS(vm.aR(a, 1)).chars
                vm.ret(s.count >= t.count && Array(s[0..<t.count]) == t)
            }
            b.method("endsWith", "(Ljava/lang/String;)Z") { vm, a in
                let s = (vm.aR(a, 0) as! VMString).chars, t = try vm.nnS(vm.aR(a, 1)).chars
                vm.ret(s.count >= t.count && Array(s[(s.count - t.count)...]) == t)
            }
            func compare(_ x: [UInt16], _ y: [UInt16]) -> Int32 {
                for i in 0..<min(x.count, y.count) where x[i] != y[i] { return Int32(x[i]) - Int32(y[i]) }
                return Int32(x.count - y.count)
            }
            b.method("compareTo", "(Ljava/lang/String;)I") { vm, a in
                vm.ret(compare((vm.aR(a, 0) as! VMString).chars, try vm.nnS(vm.aR(a, 1)).chars))
            }
            b.method("compareTo", "(Ljava/lang/Object;)I") { vm, a in
                vm.ret(compare((vm.aR(a, 0) as! VMString).chars, try vm.nnS(vm.aR(a, 1)).chars))
            }
            b.method("toCharArray", "()[C") { vm, a in
                let s = vm.aR(a, 0) as! VMString
                let arr = try vm.newArray("[C", s.chars.count)
                arr.p.setAll(s.chars.map { Int64($0) })
                vm.ret(arr)
            }
            b.method("toUpperCase", "()Ljava/lang/String;") { vm, a in vm.ret((vm.aR(a, 0) as! VMString).string.uppercased()) }
            b.method("toLowerCase", "()Ljava/lang/String;") { vm, a in vm.ret((vm.aR(a, 0) as! VMString).string.lowercased()) }
            b.method("trim", "()Ljava/lang/String;") { vm, a in
                var c = (vm.aR(a, 0) as! VMString).chars[...]
                while let f = c.first, f <= 32 { c = c.dropFirst() }
                while let l = c.last, l <= 32 { c = c.dropLast() }
                vm.ret(vm.str(Array(c)))
            }
            b.method("replace", "(CC)Ljava/lang/String;") { vm, a in
                let x = UInt16(truncatingIfNeeded: vm.aI(a, 1)), y = UInt16(truncatingIfNeeded: vm.aI(a, 2))
                vm.ret(vm.str((vm.aR(a, 0) as! VMString).chars.map { $0 == x ? y : $0 }))
            }
            b.staticMethod("valueOf", "(I)Ljava/lang/String;") { vm, a in vm.ret(String(vm.aI(a, 0))) }
            b.staticMethod("join", "(Ljava/lang/CharSequence;Ljava/lang/Iterable;)Ljava/lang/String;") { vm, a in
                let sep = try vm.toJavaString(try vm.nn(vm.aR(a, 0)))
                let it = try vm.nn(vm.aR(a, 1))
                try vm.invokeVirtual(it, "iterator()Ljava/util/Iterator;")
                guard let iter = vm.retR else { vm.ret(""); return }
                var parts: [String] = []
                while true {
                    try vm.invokeVirtual(iter, "hasNext()Z")
                    if vm.retP == 0 { break }
                    try vm.invokeVirtual(iter, "next()Ljava/lang/Object;")
                    parts.append(try vm.toJavaString(vm.retR))
                }
                vm.ret(parts.joined(separator: sep))
            }
            b.staticMethod("join", "(Ljava/lang/CharSequence;[Ljava/lang/CharSequence;)Ljava/lang/String;") { vm, a in
                let sep = try vm.toJavaString(try vm.nn(vm.aR(a, 0)))
                let arr = try vm.nn(vm.aR(a, 1)) as! VMArray
                var parts: [String] = []
                for i in 0..<arr.count { parts.append(try vm.toJavaString(arr.r[i])) }
                vm.ret(parts.joined(separator: sep))
            }
            b.staticMethod("valueOf", "(J)Ljava/lang/String;") { vm, a in vm.ret(String(vm.aJ(a, 0))) }
            b.staticMethod("valueOf", "(C)Ljava/lang/String;") { vm, a in vm.ret(vm.str([UInt16(truncatingIfNeeded: vm.aI(a, 0))])) }
            b.staticMethod("valueOf", "(Z)Ljava/lang/String;") { vm, a in vm.ret(vm.aI(a, 0) != 0 ? "true" : "false") }
            b.staticMethod("valueOf", "(D)Ljava/lang/String;") { vm, a in vm.ret(javaDoubleString(vm.aD(a, 0))) }
            b.staticMethod("valueOf", "(F)Ljava/lang/String;") { vm, a in vm.ret(javaFloatString(vm.aF(a, 0))) }
            b.staticMethod("valueOf", "(Ljava/lang/Object;)Ljava/lang/String;") { vm, a in vm.ret(try vm.toJavaString(vm.aR(a, 0))) }
            b.staticMethod("valueOf", "([C)Ljava/lang/String;") { vm, a in
                vm.ret(vm.str((try vm.nn(vm.aR(a, 0)) as! VMArray).p.map { UInt16(truncatingIfNeeded: $0) }))
            }
        }
        stringClass.factory = { VMString(cls: $0, chars: []) }

        // --- StringBuilder / StringBuffer ---
        for name in ["Ljava/lang/StringBuilder;", "Ljava/lang/StringBuffer;"] {
            let me = name
            let c = vm.defineClass(name, interfaces: ["Ljava/lang/CharSequence;", "Ljava/lang/Appendable;", "Ljava/lang/Comparable;"]) { b in
                func sb(_ vm: VM, _ a: Int) -> VMStringBuilder { vm.aR(a, 0) as! VMStringBuilder }
                let SELF = "L\(me.dropFirst())", S = "Ljava/lang/String;"
                func oob(_ vm: VM) throws -> Error { try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
                // Appendable のつなぎ（同じ中身）
                for (d, f) in [("Ljava/lang/CharSequence;", { (vm: VM, a: Int) throws -> [UInt16] in Array(try vm.toJavaString(vm.aR(a, 1)).utf16) }),
                               ("C", { (vm: VM, a: Int) throws -> [UInt16] in [UInt16(truncatingIfNeeded: vm.aI(a, 1))] })] {
                    b.method("append", "(\(d))Ljava/lang/Appendable;") { vm, a in sb(vm, a).buf += try f(vm, a); vm.ret(vm.aR(a, 0)) }
                }
                b.method("append", "(Ljava/lang/CharSequence;II)Ljava/lang/Appendable;") { vm, a in
                    let t = Array(try vm.toJavaString(vm.aR(a, 1)).utf16), st = Int(vm.aI(a, 2)), en = Int(vm.aI(a, 3))
                    guard st >= 0, st <= en, en <= t.count else { throw try oob(vm) }
                    sb(vm, a).buf += t[st..<en]; vm.ret(vm.aR(a, 0))
                }
                b.method("appendCodePoint", "(I)\(SELF)") { vm, a in
                    sb(vm, a).buf += Array(String(Unicode.Scalar(UInt32(vm.aI(a, 1))).map(Character.init) ?? "?").utf16); vm.ret(vm.aR(a, 0))
                }
                b.method("isEmpty", "()Z") { vm, a in vm.ret(sb(vm, a).buf.isEmpty) }
                b.method("capacity", "()I") { vm, a in vm.ret(Int32(sb(vm, a).buf.count + 16)) }
                b.method("ensureCapacity", "(I)V") { _, _ in }
                b.method("trimToSize", "()V") { _, _ in }
                b.method("setCharAt", "(IC)V") { vm, a in
                    let o = sb(vm, a), i = Int(vm.aI(a, 1)); guard i >= 0, i < o.buf.count else { throw try oob(vm) }
                    o.buf[i] = UInt16(truncatingIfNeeded: vm.aI(a, 2))
                }
                b.method("substring", "(I)\(S)") { vm, a in
                    let o = sb(vm, a), i = Int(vm.aI(a, 1)); guard i >= 0, i <= o.buf.count else { throw try oob(vm) }
                    vm.ret(vm.str(Array(o.buf[i...])))
                }
                let sub: NativeFn = { vm, a in
                    let o = sb(vm, a), i = Int(vm.aI(a, 1)), e = Int(vm.aI(a, 2)); guard i >= 0, i <= e, e <= o.buf.count else { throw try oob(vm) }
                    vm.ret(vm.str(Array(o.buf[i..<e])))
                }
                b.method("substring", "(II)\(S)", sub)
                b.method("subSequence", "(II)Ljava/lang/CharSequence;", sub)
                b.method("delete", "(II)\(SELF)") { vm, a in
                    let o = sb(vm, a), i = Int(vm.aI(a, 1)); var e = Int(vm.aI(a, 2))
                    if e > o.buf.count { e = o.buf.count }
                    guard i >= 0, i <= e else { throw try oob(vm) }
                    o.buf.removeSubrange(i..<e); vm.ret(vm.aR(a, 0))
                }
                b.method("replace", "(II\(S))\(SELF)") { vm, a in
                    let o = sb(vm, a), i = Int(vm.aI(a, 1)); var e = Int(vm.aI(a, 2))
                    if e > o.buf.count { e = o.buf.count }
                    guard i >= 0, i <= e else { throw try oob(vm) }
                    o.buf.replaceSubrange(i..<e, with: try vm.nnS(vm.aR(a, 3)).chars); vm.ret(vm.aR(a, 0))
                }
                func ins(_ d: String, _ f: @escaping (VM, Int) throws -> [UInt16]) {
                    b.method("insert", "(I\(d))\(SELF)") { vm, a in
                        let o = sb(vm, a), i = Int(vm.aI(a, 1)); guard i >= 0, i <= o.buf.count else { throw try oob(vm) }
                        o.buf.insert(contentsOf: try f(vm, a), at: i); vm.ret(vm.aR(a, 0))
                    }
                }
                ins("C") { vm, a in [UInt16(truncatingIfNeeded: vm.aI(a, 2))] }
                ins("I") { vm, a in Array(String(vm.aI(a, 2)).utf16) }
                ins("J") { vm, a in Array(String(vm.aJ(a, 2)).utf16) }
                ins("Z") { vm, a in Array((vm.aI(a, 2) != 0 ? "true" : "false").utf16) }
                ins("Ljava/lang/Object;") { vm, a in Array(try vm.toJavaString(vm.aR(a, 2)).utf16) }
                ins("Ljava/lang/CharSequence;") { vm, a in Array(try vm.toJavaString(vm.aR(a, 2)).utf16) }
                ins("[C") { vm, a in ((try vm.nn(vm.aR(a, 2)) as! VMArray).p).map { UInt16(truncatingIfNeeded: $0) } }
                func find(_ hay: [UInt16], _ n: [UInt16], from: Int, last: Bool) -> Int {
                    if n.count > hay.count { return -1 }
                    let maxStart = hay.count - n.count
                    if last {
                        var i = min(from, maxStart)
                        while i >= 0 { if Array(hay[i..<i + n.count]) == n { return i }; i -= 1 }
                    } else {
                        var i = max(0, from)
                        while i <= maxStart { if Array(hay[i..<i + n.count]) == n { return i }; i += 1 }
                    }
                    return -1
                }
                b.method("indexOf", "(\(S))I") { vm, a in vm.ret(Int32(find(sb(vm, a).buf, try vm.nnS(vm.aR(a, 1)).chars, from: 0, last: false))) }
                b.method("indexOf", "(\(S)I)I") { vm, a in vm.ret(Int32(find(sb(vm, a).buf, try vm.nnS(vm.aR(a, 1)).chars, from: Int(vm.aI(a, 2)), last: false))) }
                b.method("lastIndexOf", "(\(S))I") { vm, a in vm.ret(Int32(find(sb(vm, a).buf, try vm.nnS(vm.aR(a, 1)).chars, from: Int.max, last: true))) }
                b.method("lastIndexOf", "(\(S)I)I") { vm, a in vm.ret(Int32(find(sb(vm, a).buf, try vm.nnS(vm.aR(a, 1)).chars, from: Int(vm.aI(a, 2)), last: true))) }
                b.method("codePointAt", "(I)I") { vm, a in
                    let o = sb(vm, a), i = Int(vm.aI(a, 1)); guard i >= 0, i < o.buf.count else { throw try oob(vm) }
                    let c = o.buf[i]
                    if c >= 0xd800 && c < 0xdc00 && i + 1 < o.buf.count { let d = o.buf[i + 1]; vm.ret(Int32((Int(c) - 0xd800) << 10 + (Int(d) - 0xdc00) + 0x10000)) }
                    else { vm.ret(Int32(c)) }
                }
                b.method("compareTo", "(Ljava/lang/Object;)I") { vm, a in
                    let x = sb(vm, a).buf, y = (try vm.nn(vm.aR(a, 1)) as! VMStringBuilder).buf
                    for (p, q) in zip(x, y) where p != q { vm.ret(Int32(p) - Int32(q)); return }
                    vm.ret(Int32(x.count - y.count))
                }
                b.method("<init>", "()V") { _, _ in }
                b.method("<init>", "(I)V") { _, _ in }
                b.method("<init>", "(Ljava/lang/String;)V") { vm, a in sb(vm, a).buf = try vm.nnS(vm.aR(a, 1)).chars }
                b.method("getChars", "(II[CI)V") { vm, a in
                    let s = sb(vm, a).buf, bg = Int(vm.aI(a, 1)), e = Int(vm.aI(a, 2)), arr = try vm.nn(vm.aR(a, 3)) as! VMArray, d = Int(vm.aI(a, 4))
                    guard bg >= 0, e <= s.count, bg <= e, d >= 0, d + e - bg <= arr.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
                    for k in bg..<e { arr.p[d + k - bg] = Int64(s[k]) }
                }
                b.method("<init>", "(Ljava/lang/CharSequence;)V") { vm, a in
                    sb(vm, a).buf = Array(try vm.toJavaString(vm.nn(vm.aR(a, 1))).utf16)
                }
                func app(_ desc: String, _ f: @escaping (VM, Int) throws -> [UInt16]) {
                    b.method("append", "(\(desc))L\(me.dropFirst())") { vm, a in
                        sb(vm, a).buf += try f(vm, a)
                        vm.ret(vm.aR(a, 0))
                    }
                }
                app("Ljava/lang/String;") { vm, a in (vm.aR(a, 1) as? VMString)?.chars ?? Array("null".utf16) }
                app("Ljava/lang/CharSequence;") { vm, a in Array(try vm.toJavaString(vm.aR(a, 1)).utf16) }
                app("Ljava/lang/Object;") { vm, a in Array(try vm.toJavaString(vm.aR(a, 1)).utf16) }
                app("Ljava/lang/StringBuffer;") { vm, a in (vm.aR(a, 1) as? VMStringBuilder)?.buf ?? Array("null".utf16) }
                app("I") { vm, a in Array(String(vm.aI(a, 1)).utf16) }
                app("J") { vm, a in Array(String(vm.aJ(a, 1)).utf16) }
                app("C") { vm, a in [UInt16(truncatingIfNeeded: vm.aI(a, 1))] }
                app("Z") { vm, a in Array((vm.aI(a, 1) != 0 ? "true" : "false").utf16) }
                app("D") { vm, a in Array(javaDoubleString(vm.aD(a, 1)).utf16) }
                app("F") { vm, a in Array(javaFloatString(vm.aF(a, 1)).utf16) }
                app("[C") { vm, a in (try vm.nn(vm.aR(a, 1)) as! VMArray).p.map { UInt16(truncatingIfNeeded: $0) } }
                app("[CII") { vm, a in
                    let arr = try vm.nn(vm.aR(a, 1)) as! VMArray, o = Int(vm.aI(a, 2)), n = Int(vm.aI(a, 3))
                    guard o >= 0, n >= 0, o + n <= arr.count else { throw try vm.makeThrow("Ljava/lang/IndexOutOfBoundsException;", "\(o),\(n)") }
                    return arr.p[o..<(o + n)].map { UInt16(truncatingIfNeeded: $0) }
                }
                app("Ljava/lang/CharSequence;II") { vm, a in
                    let c = Array(try vm.toJavaString(vm.aR(a, 1)).utf16), st = Int(vm.aI(a, 2)), en = Int(vm.aI(a, 3))
                    guard st >= 0, st <= en, en <= c.count else { throw try vm.makeThrow("Ljava/lang/IndexOutOfBoundsException;", "\(st),\(en)") }
                    return Array(c[st..<en])
                }
                b.method("toString", "()Ljava/lang/String;") { vm, a in vm.ret(vm.str(sb(vm, a).buf)) }
                b.method("length", "()I") { vm, a in vm.ret(Int32(sb(vm, a).buf.count)) }
                b.method("charAt", "(I)C") { vm, a in
                    let s = sb(vm, a), i = Int(vm.aI(a, 1))
                    guard i >= 0 && i < s.buf.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", "\(i)") }
                    vm.ret(Int32(s.buf[i]))
                }
                b.method("setLength", "(I)V") { vm, a in
                    let s = sb(vm, a), n = Int(vm.aI(a, 1))
                    if n < s.buf.count { s.buf.removeLast(s.buf.count - n) } else { s.buf += [UInt16](repeating: 0, count: n - s.buf.count) }
                }
                b.method("reverse", "()L\(me.dropFirst())") { vm, a in sb(vm, a).buf.reverse(); vm.ret(vm.aR(a, 0)) }
                b.method("deleteCharAt", "(I)L\(me.dropFirst())") { vm, a in
                    let s = sb(vm, a), i = Int(vm.aI(a, 1))
                    guard i >= 0 && i < s.buf.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", "\(i)") }
                    s.buf.remove(at: i); vm.ret(vm.aR(a, 0))
                }
                b.method("insert", "(ILjava/lang/String;)L\(me.dropFirst())") { vm, a in
                    let s = sb(vm, a), i = Int(vm.aI(a, 1))
                    s.buf.insert(contentsOf: (vm.aR(a, 2) as? VMString)?.chars ?? Array("null".utf16), at: i)
                    vm.ret(vm.aR(a, 0))
                }
            }
            c.factory = { VMStringBuilder(cls: $0) }
        }

        // --- 例外 ---
        vm.defineClass("Ljava/lang/Throwable;", interfaces: ["Ljava/io/Serializable;"]) { b in
            b.field("detailMessage", S)
            b.field("cause", "Ljava/lang/Throwable;")
            b.field("dexvmTrace", S)   // 作られたときに動いていたメソッド（上から 14 個）
            // 例外を作った場所を覚える（Throwable 自身と、例外クラスの <init> は飛ばす）
            func mark(_ vm: VM, _ o: VMObject) {
                var lines: [String] = []
                for m in vm.frames.reversed() {
                    // 例外クラス自身の <init> だけ飛ばす（アプリのコンストラクタの中で起きた例外は残す）
                    if m.name == "<init>" && lines.isEmpty && o.cls.isSubclass(of: m.owner) { continue }
                    if m.name == "fillInStackTrace" { continue }
                    lines.append("\tat " + m.owner.javaName + "." + m.name)
                    if lines.count >= 14 { break }
                }
                o.fr[2] = vm.str(lines.joined(separator: "\n"))
            }
            b.method("<init>", "()V") { vm, a in mark(vm, vm.aR(a, 0)!) }
            b.method("<init>", "(Ljava/lang/String;)V") { vm, a in vm.aR(a, 0)!.fr[0] = vm.aR(a, 1); mark(vm, vm.aR(a, 0)!) }
            b.method("<init>", "(Ljava/lang/String;Ljava/lang/Throwable;)V") { vm, a in
                let o = vm.aR(a, 0)!; o.fr[0] = vm.aR(a, 1); o.fr[1] = vm.aR(a, 2); mark(vm, o)
            }
            b.method("<init>", "(Ljava/lang/Throwable;)V") { vm, a in
                let o = vm.aR(a, 0)!; o.fr[1] = vm.aR(a, 1)
                if let c = vm.aR(a, 1) { o.fr[0] = vm.str(try vm.toJavaString(c)) }
                mark(vm, o)
            }
            b.method("getMessage", "()Ljava/lang/String;") { vm, a in vm.ret(vm.aR(a, 0)!.fr[0]) }
            b.method("getLocalizedMessage", "()Ljava/lang/String;") { vm, a in vm.ret(vm.aR(a, 0)!.fr[0]) }
            b.method("getCause", "()Ljava/lang/Throwable;") { vm, a in vm.ret(vm.aR(a, 0)!.fr[1]) }
            b.method("initCause", "(Ljava/lang/Throwable;)Ljava/lang/Throwable;") { vm, a in
                vm.aR(a, 0)!.fr[1] = vm.aR(a, 1); vm.ret(vm.aR(a, 0))
            }
            b.method("toString", "()Ljava/lang/String;") { vm, a in
                let o = vm.aR(a, 0)!
                try vm.invokeVirtual(o, "getLocalizedMessage()Ljava/lang/String;")
                let n = o.cls.javaName
                if let m = vm.retR as? VMString { vm.ret(n + ": " + m.string) } else { vm.ret(n) }
            }
            // 本物と同じ形: 1 行目 toString、at …、Caused by: …（原因の分もくり返す）
            func fullText(_ vm: VM, _ o: VMObject) throws -> String {
                var out: [String] = [], t: VMObject? = o, n = 0
                while let e = t, n < 8 {
                    out.append((n > 0 ? "Caused by: " : "") + (try vm.toJavaString(e)))
                    if let tr = e.fr[2] as? VMString, !tr.string.isEmpty { out.append(tr.string) }
                    let c = e.fr[1]; t = c === e ? nil : c; n += 1
                }
                return out.joined(separator: "\n")
            }
            b.method("printStackTrace", "()V") { vm, a in
                vm.output(try fullText(vm, vm.aR(a, 0)!) + "\n")
            }
            b.method("addSuppressed", "(Ljava/lang/Throwable;)V") { _, _ in }
            b.method("getSuppressed", "()[Ljava/lang/Throwable;") { vm, _ in vm.ret(try vm.newArray("[Ljava/lang/Throwable;", 0)) }
            b.method("getStackTrace", "()[Ljava/lang/StackTraceElement;") { vm, a in
                // 覚えた「at 所有者.名前」から StackTraceElement を作る（ファイル名・行番号は無い）
                let lines = ((vm.aR(a, 0)!.fr[2] as? VMString)?.string ?? "").split(separator: "\n").map { String($0.dropFirst(4)) }.filter { !$0.isEmpty }
                guard VM.realFramework, let c = try? vm.findClass("Ljava/lang/StackTraceElement;") else {
                    vm.ret(try vm.newArray("[Ljava/lang/StackTraceElement;", 0)); return
                }
                try vm.ensureInit(c)
                let arr = try vm.newArray("[Ljava/lang/StackTraceElement;", lines.count)
                for (i, l) in lines.enumerated() {
                    let dot = l.lastIndex(of: ".") ?? l.startIndex
                    let cn = String(l[..<dot]), mn = dot < l.endIndex ? String(l[l.index(after: dot)...]) : ""
                    let e = vm.newObject(c)
                    guard let ctor = c.methods["<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;I)V"] else { break }
                    try vm.invoke(ctor, args: [.ref(e), .ref(vm.str(cn)), .ref(vm.str(mn)), .ref(nil), .int(-1)])
                    arr.r[i] = e
                }
                vm.ret(arr)
            }
            b.method("setStackTrace", "([Ljava/lang/StackTraceElement;)V") { _, _ in }
            b.method("printStackTrace", "(Ljava/io/PrintStream;)V") { vm, a in
                if let ps = vm.aR(a, 1) { try vm.invokeVirtual(ps, "println(Ljava/lang/String;)V", args: [.ref(vm.str(try fullText(vm, vm.aR(a, 0)!)))]) }
            }
            b.method("printStackTrace", "(Ljava/io/PrintWriter;)V") { vm, a in
                if let pw = vm.aR(a, 1) { try vm.invokeVirtual(pw, "println(Ljava/lang/String;)V", args: [.ref(vm.str(try fullText(vm, vm.aR(a, 0)!)))]) }
            }
            b.method("fillInStackTrace", "()Ljava/lang/Throwable;") { vm, a in vm.ret(vm.aR(a, 0)) }
        }
        let tree: [(String, String)] = [
            ("Exception", "Throwable"), ("Error", "Throwable"),
            ("RuntimeException", "Exception"), ("InterruptedException", "Exception"),
            ("CloneNotSupportedException", "Exception"), ("ReflectiveOperationException", "Exception"),
            ("ClassNotFoundException", "ReflectiveOperationException"),
            ("ArithmeticException", "RuntimeException"), ("NullPointerException", "RuntimeException"),
            ("IndexOutOfBoundsException", "RuntimeException"),
            ("ArrayIndexOutOfBoundsException", "IndexOutOfBoundsException"),
            ("StringIndexOutOfBoundsException", "IndexOutOfBoundsException"),
            ("ClassCastException", "RuntimeException"), ("IllegalArgumentException", "RuntimeException"),
            ("NumberFormatException", "IllegalArgumentException"), ("IllegalStateException", "RuntimeException"),
            ("UnsupportedOperationException", "RuntimeException"), ("NegativeArraySizeException", "RuntimeException"),
            ("ArrayStoreException", "RuntimeException"), ("SecurityException", "RuntimeException"),
            ("LinkageError", "Error"), ("NoClassDefFoundError", "LinkageError"),
            ("ExceptionInInitializerError", "LinkageError"), ("UnsatisfiedLinkError", "LinkageError"),
            ("IncompatibleClassChangeError", "LinkageError"), ("NoSuchMethodError", "IncompatibleClassChangeError"),
            ("NoSuchFieldError", "IncompatibleClassChangeError"), ("AbstractMethodError", "IncompatibleClassChangeError"),
            ("VirtualMachineError", "Error"), ("StackOverflowError", "VirtualMachineError"),
            ("OutOfMemoryError", "VirtualMachineError"), ("AssertionError", "Error"),
        ]
        for (n, s) in tree { vm.defineClass("Ljava/lang/\(n);", super: "Ljava/lang/\(s);") }
        vm.classes["Ljava/lang/AssertionError;"]!.methods["<init>(Ljava/lang/Object;)V"] =
            VMMethod(name: "<init>", desc: "(Ljava/lang/Object;)V", owner: vm.classes["Ljava/lang/AssertionError;"]!,
                     access: 0x0101, code: nil, native: { vm, a in
                        vm.aR(a, 0)!.fr[0] = vm.str(try vm.toJavaString(vm.aR(a, 1)))
                     }, dex: nil)
        vm.defineClass("Ljava/util/NoSuchElementException;", super: "Ljava/lang/RuntimeException;")
        vm.defineClass("Ljava/util/ConcurrentModificationException;", super: "Ljava/lang/RuntimeException;")
        vm.defineClass("Ljava/io/IOException;", super: "Ljava/lang/Exception;")

        // --- 出力 ---
        vm.defineClass("Ljava/io/PrintStream;") { b in
            b.field("isErr", "Z")
            func out(_ vm: VM, _ s: String) { vm.output(s) }
            func both(_ desc: String, _ f: @escaping (VM, Int) throws -> String) {
                b.method("print", "(\(desc))V") { vm, a in out(vm, try f(vm, a)) }
                b.method("println", "(\(desc))V") { vm, a in out(vm, try f(vm, a) + "\n") }
            }
            b.method("println", "()V") { vm, _ in out(vm, "\n") }
            both("Ljava/lang/String;") { vm, a in (vm.aR(a, 1) as? VMString)?.string ?? "null" }
            both("Ljava/lang/Object;") { vm, a in try vm.toJavaString(vm.aR(a, 1)) }
            both("I") { vm, a in String(vm.aI(a, 1)) }
            both("J") { vm, a in String(vm.aJ(a, 1)) }
            both("C") { vm, a in String(decoding: [UInt16(truncatingIfNeeded: vm.aI(a, 1))], as: UTF16.self) }
            both("Z") { vm, a in vm.aI(a, 1) != 0 ? "true" : "false" }
            both("D") { vm, a in javaDoubleString(vm.aD(a, 1)) }
            both("F") { vm, a in javaFloatString(vm.aF(a, 1)) }
            both("[C") { vm, a in
                String(decoding: (try vm.nn(vm.aR(a, 1)) as! VMArray).p.map { UInt16(truncatingIfNeeded: $0) }, as: UTF16.self)
            }
            b.method("flush", "()V") { _, _ in }
        }

        // --- System ---
        let sys = vm.defineClass("Ljava/lang/System;") { b in
            b.staticField("out", "Ljava/io/PrintStream;")
            b.staticField("err", "Ljava/io/PrintStream;")
            b.staticMethod("currentTimeMillis", "()J") { vm, _ in vm.ret(vm.currentMillis()) }
            // ネイティブのライブラリ（.so）は読めない。中身の native メソッドは Swift で用意する（SQLite など）
            b.staticMethod("loadLibrary", "(Ljava/lang/String;)V") { vm, a in
                let n = (vm.aR(a, 0) as? VMString)?.string ?? ""
                if let l = vm.libraryLoader, !VM.swiftLibs.contains(n) { try l(n, false) } else { vm.warnOnce("ネイティブのライブラリは読みません: " + n) }
            }
            b.staticMethod("load", "(Ljava/lang/String;)V") { vm, a in
                let n = (vm.aR(a, 0) as? VMString)?.string ?? ""
                if let l = vm.libraryLoader { try l(n, true) } else { vm.warnOnce("ネイティブのライブラリは読みません: " + n) }
            }
            b.staticMethod("nanoTime", "()J") { vm, _ in vm.ret(vm.javaNanos()) }
            b.staticMethod("identityHashCode", "(Ljava/lang/Object;)I") { vm, a in
                vm.ret(vm.aR(a, 0).map { vm.identityHash($0) } ?? 0)
            }
            b.staticMethod("lineSeparator", "()Ljava/lang/String;") { vm, _ in vm.ret("\n") }
            for l in ["logE", "logI", "logW"] {
                b.staticMethod(l, "(Ljava/lang/String;)V") { vm, a in vm.log("[System.\(l)] " + ((try? vm.toJavaString(vm.aR(a, 0))) ?? "")) }
                b.staticMethod(l, "(Ljava/lang/String;Ljava/lang/Throwable;)V") { vm, a in vm.log("[System.\(l)] " + ((try? vm.toJavaString(vm.aR(a, 0))) ?? "")) }
            }
            // よく聞かれる設定。無いものは null（2 つ目の引数があればそれ）
            let defaults: [String: String] = [
                "line.separator": "\n", "file.separator": "/", "path.separator": ":", "file.encoding": "UTF-8",
                "java.vm.name": "Dalvik", "java.vm.version": "2.1.0", "java.version": "0", "java.vendor": "The Android Project",
                "os.name": "Linux", "os.arch": "aarch64", "os.version": "6.1", "user.language": "ja", "user.region": "JP",
                "http.agent": "Dalvik/2.1.0 (Linux; U; Android 17; DexVM)", "java.io.tmpdir": "/tmp", "user.home": "", "user.dir": "/", "java.home": "/system", "user.name": "app",
                "java.specification.version": "0.9", "java.class.path": ".", "android.icu.library.version": "78",
                // 本物は libcore が ANDROID_TZDATA_ROOT・ANDROID_I18N_ROOT から作る（タイムゾーンの表は tzdata の apex の方）
                "android.icu.impl.ICUBinary.dataPath": "/apex/com.android.tzdata/etc/tz/versioned/10/icu:/apex/com.android.i18n/etc/icu",
                "java.library.path": "/system/lib64:/system_ext/lib64", "java.boot.class.path": "", "java.vm.vendor": "The Android Project",
                "java.vm.specification.version": "0.9", "java.runtime.name": "Android Runtime", "java.runtime.version": "0.9",
                // スレッド 1 本ごとに Worker が要るので、暇なスレッドは早く終わらせる（本物はどれも 60 秒）
                "rx3.io-keep-alive-time": "2", "rx2.io-keep-alive-time": "2",
                "kotlinx.coroutines.scheduler.keep.alive.sec": "2",
            ]
            Builtins.systemDefaults = defaults
            func prop(_ vm: VM, _ k: VMObject?) -> String? {
                guard let k = (k as? VMString)?.string else { return nil }
                return vm.props[k] ?? defaults[k]
            }
            b.staticMethod("getProperties", "()Ljava/util/Properties;") { vm, _ in
                let pc = try vm.findClass("Ljava/util/Properties;"); try vm.ensureInit(pc)
                let o = vm.newObject(pc)
                _ = try vm.invoke(pc.findMethod("<init>()V")!, args: [.ref(o)])
                for (k, v) in defaults.merging(vm.props, uniquingKeysWith: { $1 }) {
                    try vm.invokeVirtual(o, "setProperty(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/Object;", args: [.ref(vm.str(k)), .ref(vm.str(v))])
                }
                vm.ret(o)
            }
            b.staticMethod("getenv", "(Ljava/lang/String;)Ljava/lang/String;") { vm, a in
                let k = try vm.toJavaString(vm.aR(a, 0))
                vm.ret(VM.androidEnv[k].map { vm.str($0) })
            }
            b.staticMethod("getenv", "()Ljava/util/Map;") { vm, a in
                let c = try vm.findClass("Ljava/util/HashMap;")
                let m = vm.newObject(c)
                try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(m)])
                for (k, v) in VM.androidEnv { try vm.invokeVirtual(m, "put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;", args: [.ref(vm.str(k)), .ref(vm.str(v))]) }
                vm.ret(m)
            }
            b.staticMethod("getProperty", "(Ljava/lang/String;)Ljava/lang/String;") { vm, a in vm.ret(prop(vm, vm.aR(a, 0)).map { vm.str($0) }) }
            b.staticMethod("getProperty", "(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, a in
                if let v = prop(vm, vm.aR(a, 0)) { vm.ret(v) } else { vm.ret(vm.aR(a, 1)) }
            }
            b.staticMethod("setProperty", "(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, a in
                let k = try vm.nnS(vm.aR(a, 0)).string, old = prop(vm, vm.aR(a, 0))
                vm.props[k] = (vm.aR(a, 1) as? VMString)?.string
                vm.ret(old.map { vm.str($0) })
            }
            b.staticMethod("clearProperty", "(Ljava/lang/String;)Ljava/lang/String;") { vm, a in
                let k = try vm.nnS(vm.aR(a, 0)).string, old = prop(vm, vm.aR(a, 0))
                vm.props[k] = nil
                vm.ret(old.map { vm.str($0) })
            }
            b.staticMethod("gc", "()V") { _, _ in }
            b.staticMethod("getSecurityManager", "()Ljava/lang/SecurityManager;") { vm, _ in vm.ret(nil as VMObject?) }
            b.staticMethod("exit", "(I)V") { vm, a in
                let code = vm.aI(a, 0)
                // 本物モード: 本物の System.exit と同じく Runtime.exit（終わりの係のスレッドを動かしてから nativeExit → RealExit.swift）
                if VM.realFramework {
                    let rt = try vm.findClass("Ljava/lang/Runtime;")
                    if let g = rt.findMethod("getRuntime()Ljava/lang/Runtime;") {
                        _ = try vm.invoke(g, args: [])
                        if let r = vm.retR { try vm.invokeVirtual(r, "exit(I)V", args: [.int(Int64(code))]) }
                    }
                    try vm.exitProcess(code, how: "System.exit(\(code))")
                }
                throw VMFatal(description: "System.exit(\(code))")
            }
            b.staticMethod("arraycopy", "(Ljava/lang/Object;ILjava/lang/Object;II)V") { vm, a in
                let src = try vm.nn(vm.aR(a, 0)) as! VMArray, dst = try vm.nn(vm.aR(a, 2)) as! VMArray
                let sp = Int(vm.aI(a, 1)), dp = Int(vm.aI(a, 3)), n = Int(vm.aI(a, 4))
                guard n >= 0, sp >= 0, dp >= 0, sp + n <= src.count, dp + n <= dst.count else {
                    throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", "src.length=\(src.count) srcPos=\(sp) dst.length=\(dst.count) dstPos=\(dp) length=\(n)")
                }
                if n == 0 { return }
                if src.isRef { dst.r.replaceSubrange(dp..<(dp + n), with: Array(src.r[sp..<(sp + n)])) }
                else { dst.p.copyRange(from: src.p, sp, dp, n) }
            }
        }
        let ps = vm.classes["Ljava/io/PrintStream;"]!
        sys.sr[0] = VMObject(cls: ps)
        let err = VMObject(cls: ps); err.fp[0] = 1
        sys.sr[1] = err

        // --- Math ---
        vm.defineClass("Ljava/lang/Math;") { b in
            b.staticMethod("abs", "(I)I") { vm, a in let x = vm.aI(a, 0); vm.ret(x < 0 ? 0 &- x : x) }
            b.staticMethod("abs", "(J)J") { vm, a in let x = vm.aJ(a, 0); vm.ret(x < 0 ? 0 &- x : x) }
            b.staticMethod("abs", "(F)F") { vm, a in vm.ret(abs(vm.aF(a, 0))) }
            b.staticMethod("abs", "(D)D") { vm, a in vm.ret(abs(vm.aD(a, 0))) }
            b.staticMethod("max", "(II)I") { vm, a in vm.ret(max(vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("min", "(II)I") { vm, a in vm.ret(min(vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("max", "(JJ)J") { vm, a in vm.ret(max(vm.aJ(a, 0), vm.aJ(a, 2))) }
            b.staticMethod("min", "(JJ)J") { vm, a in vm.ret(min(vm.aJ(a, 0), vm.aJ(a, 2))) }
            b.staticMethod("max", "(DD)D") { vm, a in vm.ret(Double.maximum(vm.aD(a, 0), vm.aD(a, 2))) }
            b.staticMethod("min", "(DD)D") { vm, a in vm.ret(Double.minimum(vm.aD(a, 0), vm.aD(a, 2))) }
            b.staticMethod("max", "(FF)F") { vm, a in vm.ret(Float.maximum(vm.aF(a, 0), vm.aF(a, 1))) }
            b.staticMethod("min", "(FF)F") { vm, a in vm.ret(Float.minimum(vm.aF(a, 0), vm.aF(a, 1))) }
            b.staticMethod("sqrt", "(D)D") { vm, a in vm.ret(vm.aD(a, 0).squareRoot()) }
            b.staticMethod("pow", "(DD)D") { vm, a in vm.ret(pow(vm.aD(a, 0), vm.aD(a, 2))) }
            b.staticMethod("sin", "(D)D") { vm, a in vm.ret(sin(vm.aD(a, 0))) }
            b.staticMethod("cos", "(D)D") { vm, a in vm.ret(cos(vm.aD(a, 0))) }
            b.staticMethod("tan", "(D)D") { vm, a in vm.ret(tan(vm.aD(a, 0))) }
            b.staticMethod("atan2", "(DD)D") { vm, a in vm.ret(atan2(vm.aD(a, 0), vm.aD(a, 2))) }
            b.staticMethod("exp", "(D)D") { vm, a in vm.ret(exp(vm.aD(a, 0))) }
            b.staticMethod("log", "(D)D") { vm, a in vm.ret(log(vm.aD(a, 0))) }
            b.staticMethod("floor", "(D)D") { vm, a in vm.ret(vm.aD(a, 0).rounded(.down)) }
            b.staticMethod("ceil", "(D)D") { vm, a in vm.ret(vm.aD(a, 0).rounded(.up)) }
            b.staticMethod("round", "(D)J") { vm, a in vm.ret(f2l((vm.aD(a, 0) + 0.5).rounded(.down))) }
            b.staticMethod("round", "(F)I") { vm, a in vm.ret(f2i((Double(vm.aF(a, 0)) + 0.5).rounded(.down))) }
            b.staticMethod("random", "()D") { vm, _ in vm.ret(Double.random(in: 0..<1)) }
            // 足りなかった分（ネットの部品などが使う）
            func ovf(_ vm: VM, _ t: String) throws -> JavaThrow { try vm.makeThrow("Ljava/lang/ArithmeticException;", t + " overflow") }
            func dz(_ vm: VM) throws -> JavaThrow { try vm.makeThrow("Ljava/lang/ArithmeticException;", "/ by zero") }
            func fdiv<T: FixedWidthInteger>(_ x: T, _ y: T) -> T { let q = x / y; return (x % y != 0 && ((x < 0) != (y < 0))) ? q - 1 : q }
            func fmod<T: FixedWidthInteger>(_ x: T, _ y: T) -> T { let m = x % y; return (m != 0 && ((m < 0) != (y < 0))) ? m + y : m }
            b.staticMethod("floorDiv", "(II)I") { vm, a in let y = vm.aI(a, 1); if y == 0 { throw try dz(vm) }; let x = vm.aI(a, 0); vm.ret(x == .min && y == -1 ? x : fdiv(x, y)) }
            b.staticMethod("floorMod", "(II)I") { vm, a in let y = vm.aI(a, 1); if y == 0 { throw try dz(vm) }; let x = vm.aI(a, 0); vm.ret(y == -1 ? 0 : fmod(x, y)) }
            b.staticMethod("floorDiv", "(JJ)J") { vm, a in let y = vm.aJ(a, 2); if y == 0 { throw try dz(vm) }; let x = vm.aJ(a, 0); vm.ret(x == .min && y == -1 ? x : fdiv(x, y)) }
            b.staticMethod("floorMod", "(JJ)J") { vm, a in let y = vm.aJ(a, 2); if y == 0 { throw try dz(vm) }; let x = vm.aJ(a, 0); vm.ret(y == -1 ? 0 : fmod(x, y)) }
            b.staticMethod("floorDiv", "(JI)J") { vm, a in let y = Int64(vm.aI(a, 2)); if y == 0 { throw try dz(vm) }; let x = vm.aJ(a, 0); vm.ret(x == .min && y == -1 ? x : fdiv(x, y)) }
            b.staticMethod("floorMod", "(JI)I") { vm, a in let y = Int64(vm.aI(a, 2)); if y == 0 { throw try dz(vm) }; vm.ret(Int32(y == -1 ? 0 : fmod(vm.aJ(a, 0), y))) }
            b.staticMethod("addExact", "(II)I") { vm, a in let (r, o) = vm.aI(a, 0).addingReportingOverflow(vm.aI(a, 1)); if o { throw try ovf(vm, "integer") }; vm.ret(r) }
            b.staticMethod("subtractExact", "(II)I") { vm, a in let (r, o) = vm.aI(a, 0).subtractingReportingOverflow(vm.aI(a, 1)); if o { throw try ovf(vm, "integer") }; vm.ret(r) }
            b.staticMethod("multiplyExact", "(II)I") { vm, a in let (r, o) = vm.aI(a, 0).multipliedReportingOverflow(by: vm.aI(a, 1)); if o { throw try ovf(vm, "integer") }; vm.ret(r) }
            b.staticMethod("addExact", "(JJ)J") { vm, a in let (r, o) = vm.aJ(a, 0).addingReportingOverflow(vm.aJ(a, 2)); if o { throw try ovf(vm, "long") }; vm.ret(r) }
            b.staticMethod("subtractExact", "(JJ)J") { vm, a in let (r, o) = vm.aJ(a, 0).subtractingReportingOverflow(vm.aJ(a, 2)); if o { throw try ovf(vm, "long") }; vm.ret(r) }
            b.staticMethod("multiplyExact", "(JJ)J") { vm, a in let (r, o) = vm.aJ(a, 0).multipliedReportingOverflow(by: vm.aJ(a, 2)); if o { throw try ovf(vm, "long") }; vm.ret(r) }
            b.staticMethod("multiplyExact", "(JI)J") { vm, a in let (r, o) = vm.aJ(a, 0).multipliedReportingOverflow(by: Int64(vm.aI(a, 2))); if o { throw try ovf(vm, "long") }; vm.ret(r) }
            b.staticMethod("negateExact", "(I)I") { vm, a in let x = vm.aI(a, 0); if x == .min { throw try ovf(vm, "integer") }; vm.ret(-x) }
            b.staticMethod("negateExact", "(J)J") { vm, a in let x = vm.aJ(a, 0); if x == .min { throw try ovf(vm, "long") }; vm.ret(-x) }
            b.staticMethod("toIntExact", "(J)I") { vm, a in let x = vm.aJ(a, 0); guard let r = Int32(exactly: x) else { throw try ovf(vm, "integer") }; vm.ret(r) }
            b.staticMethod("signum", "(D)D") { vm, a in let x = vm.aD(a, 0); vm.ret(x > 0 ? 1.0 : x < 0 ? -1.0 : x) }
            b.staticMethod("signum", "(F)F") { vm, a in let x = vm.aF(a, 0); vm.ret(x > 0 ? Float(1) : x < 0 ? Float(-1) : x) }
            b.staticMethod("rint", "(D)D") { vm, a in vm.ret(vm.aD(a, 0).rounded(.toNearestOrEven)) }
            b.staticMethod("toRadians", "(D)D") { vm, a in vm.ret(vm.aD(a, 0) / 180.0 * Double.pi) }
            b.staticMethod("toDegrees", "(D)D") { vm, a in vm.ret(vm.aD(a, 0) * 180.0 / Double.pi) }
            b.staticMethod("copySign", "(DD)D") { vm, a in vm.ret(Double(signOf: vm.aD(a, 2), magnitudeOf: vm.aD(a, 0))) }
            b.staticMethod("hypot", "(DD)D") { vm, a in vm.ret(hypot(vm.aD(a, 0), vm.aD(a, 2))) }
            for (n, f) in [("asin", asin), ("acos", acos), ("atan", atan), ("sinh", sinh), ("cosh", cosh), ("tanh", tanh),
                           ("log10", log10), ("log1p", log1p), ("expm1", expm1), ("cbrt", cbrt)] as [(String, (Double) -> Double)] {
                b.staticMethod(n, "(D)D") { vm, a in vm.ret(f(vm.aD(a, 0))) }
            }
        }

        // --- 箱（Integer など）---
        vm.defineClass("Ljava/lang/Number;", interfaces: ["Ljava/io/Serializable;"], access: 0x0401) { b in
            b.method("<init>", "()V") { _, _ in }
            b.abstractMethod("intValue", "()I")
            b.abstractMethod("longValue", "()J")
            b.abstractMethod("doubleValue", "()D")
        }
        func box(_ name: String, _ prim: String, super sup: String, toStr: @escaping (Int64) -> String,
                 hash: @escaping (Int64) -> Int32, extra: (ClassBuilder) -> Void = { _ in }) {
            let desc = "Ljava/lang/\(name);"
            let c = vm.defineClass(desc, super: sup, interfaces: ["Ljava/lang/Comparable;", "Ljava/io/Serializable;"]) { b in
                b.field("value", prim)
                b.staticField("TYPE", "Ljava/lang/Class;")
                b.method("<init>", "(\(prim))V") { vm, a in vm.aR(a, 0)!.fp[0] = vm.aJ(a, 1) }
                b.staticMethod("valueOf", "(\(prim))\(desc)") { vm, a in
                    let o = vm.newObject(try vm.findClass(desc)); o.fp[0] = vm.aJ(a, 0); vm.ret(o)
                }
                b.method("toString", "()Ljava/lang/String;") { vm, a in vm.ret(toStr(vm.aR(a, 0)!.fp[0])) }
                b.staticMethod("toString", "(\(prim))Ljava/lang/String;") { vm, a in vm.ret(toStr(vm.aJ(a, 0))) }
                b.method("hashCode", "()I") { vm, a in vm.ret(hash(vm.aR(a, 0)!.fp[0])) }
                b.staticMethod("hashCode", "(\(prim))I") { vm, a in vm.ret(hash(vm.aJ(a, 0))) }
                b.method("equals", "(Ljava/lang/Object;)Z") { vm, a in
                    let me = vm.aR(a, 0)!
                    guard let o = vm.aR(a, 1), o.cls === me.cls else { vm.ret(false); return }
                    vm.ret(o.fp[0] == me.fp[0])
                }
                extra(b)
            }
            c.sr[0] = try? vm.classObject(vm.findClass(prim))
        }
        func asD(_ v: Int64) -> Double { Double(bitPattern: UInt64(bitPattern: v)) }
        func asF(_ v: Int64) -> Float { Float(bitPattern: UInt32(truncatingIfNeeded: v)) }
        func cmpBoth(_ b: ClassBuilder, _ f: @escaping (Int64, Int64) -> Int32) {
            b.method("compareTo", "(Ljava/lang/Object;)I") { vm, a in vm.ret(f(vm.aR(a, 0)!.fp[0], try vm.nn(vm.aR(a, 1)).fp[0])) }
        }
        box("Integer", "I", super: "Ljava/lang/Number;", toStr: { String(Int32(truncatingIfNeeded: $0)) },
            hash: { Int32(truncatingIfNeeded: $0) }) { b in
            b.method("intValue", "()I") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
            b.method("longValue", "()J") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
            b.method("doubleValue", "()D") { vm, a in vm.ret(Double(vm.aR(a, 0)!.fp[0])) }
            // システムの設定（System.getProperty と同じ表）を数として読む。無いか数でなければ既定の値
            func box(_ vm: VM, _ v: Int64) throws -> VMObject { let o = vm.newObject(try vm.findClass("Ljava/lang/Integer;")); o.fp[0] = v; return o }
            b.staticMethod("getInteger", "(Ljava/lang/String;I)Ljava/lang/Integer;") { vm, a in
                vm.ret(try box(vm, vm.sysPropInt(vm.aR(a, 0)).map { Int64(Int32(truncatingIfNeeded: $0)) } ?? Int64(vm.aI(a, 1))))
            }
            b.staticMethod("getInteger", "(Ljava/lang/String;Ljava/lang/Integer;)Ljava/lang/Integer;") { vm, a in
                if let v = vm.sysPropInt(vm.aR(a, 0)) { vm.ret(try box(vm, Int64(Int32(truncatingIfNeeded: v)))) } else { vm.ret(vm.aR(a, 1)) }
            }
            b.staticMethod("getInteger", "(Ljava/lang/String;)Ljava/lang/Integer;") { vm, a in
                if let v = vm.sysPropInt(vm.aR(a, 0)) { vm.ret(try box(vm, Int64(Int32(truncatingIfNeeded: v)))) } else { vm.ret(nil as VMObject?) }
            }
            b.staticMethod("parseInt", "(Ljava/lang/String;)I") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Int32(s) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(v)
            }
            b.staticMethod("parseInt", "(Ljava/lang/String;I)I") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Int32(s, radix: Int(vm.aI(a, 1))) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(v)
            }
            b.staticMethod("valueOf", "(Ljava/lang/String;)Ljava/lang/Integer;") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Int32(s) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                let o = vm.newObject(try vm.findClass("Ljava/lang/Integer;")); o.fp[0] = Int64(v); vm.ret(o)
            }
            b.staticMethod("toHexString", "(I)Ljava/lang/String;") { vm, a in vm.ret(String(UInt32(bitPattern: vm.aI(a, 0)), radix: 16)) }
            b.staticMethod("toBinaryString", "(I)Ljava/lang/String;") { vm, a in vm.ret(String(UInt32(bitPattern: vm.aI(a, 0)), radix: 2)) }
            b.staticMethod("compare", "(II)I") { vm, a in let x = vm.aI(a, 0), y = vm.aI(a, 1); vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            b.staticMethod("bitCount", "(I)I") { vm, a in vm.ret(Int32(UInt32(bitPattern: vm.aI(a, 0)).nonzeroBitCount)) }
            b.staticMethod("numberOfLeadingZeros", "(I)I") { vm, a in vm.ret(Int32(UInt32(bitPattern: vm.aI(a, 0)).leadingZeroBitCount)) }
            b.staticMethod("numberOfTrailingZeros", "(I)I") { vm, a in vm.ret(Int32(UInt32(bitPattern: vm.aI(a, 0)).trailingZeroBitCount)) }
            b.staticMethod("highestOneBit", "(I)I") { vm, a in let v = UInt32(bitPattern: vm.aI(a, 0)); vm.ret(Int32(bitPattern: v == 0 ? 0 : 1 << (31 - UInt32(v.leadingZeroBitCount)))) }
            b.staticMethod("lowestOneBit", "(I)I") { vm, a in let v = vm.aI(a, 0); vm.ret(v & (0 &- v)) }
            b.staticMethod("rotateLeft", "(II)I") { vm, a in let v = UInt32(bitPattern: vm.aI(a, 0)), n = UInt32(bitPattern: vm.aI(a, 1)) & 31; vm.ret(Int32(bitPattern: (v << n) | (v >> ((32 - n) & 31)))) }
            b.staticMethod("rotateRight", "(II)I") { vm, a in let v = UInt32(bitPattern: vm.aI(a, 0)), n = UInt32(bitPattern: vm.aI(a, 1)) & 31; vm.ret(Int32(bitPattern: (v >> n) | (v << ((32 - n) & 31)))) }
            b.staticMethod("reverse", "(I)I") { vm, a in var v = UInt32(bitPattern: vm.aI(a, 0)), r: UInt32 = 0; for _ in 0..<32 { r = (r << 1) | (v & 1); v >>= 1 }; vm.ret(Int32(bitPattern: r)) }
            b.staticMethod("reverseBytes", "(I)I") { vm, a in vm.ret(vm.aI(a, 0).byteSwapped) }
            b.staticMethod("signum", "(I)I") { vm, a in let v = vm.aI(a, 0); vm.ret(Int32(v > 0 ? 1 : (v < 0 ? -1 : 0))) }
            b.staticMethod("hashCode", "(I)I") { vm, a in vm.ret(vm.aI(a, 0)) }
            b.staticMethod("sum", "(II)I") { vm, a in vm.ret(vm.aI(a, 0) &+ vm.aI(a, 1)) }
            b.staticMethod("max", "(II)I") { vm, a in vm.ret(max(vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("min", "(II)I") { vm, a in vm.ret(min(vm.aI(a, 0), vm.aI(a, 1))) }
            b.staticMethod("toUnsignedLong", "(I)J") { vm, a in vm.ret(Int64(UInt32(bitPattern: vm.aI(a, 0)))) }
            b.staticMethod("compareUnsigned", "(II)I") { vm, a in let x = UInt32(bitPattern: vm.aI(a, 0)), y = UInt32(bitPattern: vm.aI(a, 1)); vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            b.staticMethod("divideUnsigned", "(II)I") { vm, a in let y = UInt32(bitPattern: vm.aI(a, 1)); if y == 0 { throw try vm.makeThrow("Ljava/lang/ArithmeticException;", "/ by zero") }; vm.ret(Int32(bitPattern: UInt32(bitPattern: vm.aI(a, 0)) / y)) }
            b.staticMethod("remainderUnsigned", "(II)I") { vm, a in let y = UInt32(bitPattern: vm.aI(a, 1)); if y == 0 { throw try vm.makeThrow("Ljava/lang/ArithmeticException;", "/ by zero") }; vm.ret(Int32(bitPattern: UInt32(bitPattern: vm.aI(a, 0)) % y)) }
            b.staticMethod("toOctalString", "(I)Ljava/lang/String;") { vm, a in vm.ret(String(UInt32(bitPattern: vm.aI(a, 0)), radix: 8)) }
            b.staticMethod("toString", "(II)Ljava/lang/String;") { vm, a in let r = Int(vm.aI(a, 1)); vm.ret(String(vm.aI(a, 0), radix: (2...36).contains(r) ? r : 10)) }
            b.staticMethod("toUnsignedString", "(I)Ljava/lang/String;") { vm, a in vm.ret(String(UInt32(bitPattern: vm.aI(a, 0)))) }
            b.staticMethod("toUnsignedString", "(II)Ljava/lang/String;") { vm, a in let r = Int(vm.aI(a, 1)); vm.ret(String(UInt32(bitPattern: vm.aI(a, 0)), radix: (2...36).contains(r) ? r : 10)) }
            b.staticMethod("toUnsignedLong", "(I)J") { vm, a in vm.ret(Int64(UInt32(bitPattern: vm.aI(a, 0)))) }
            b.staticMethod("parseUnsignedInt", "(Ljava/lang/String;)I") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = UInt32(s.hasPrefix("+") ? String(s.dropFirst()) : s) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(Int32(bitPattern: v))
            }
            b.staticMethod("valueOf", "(Ljava/lang/String;I)Ljava/lang/Integer;") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Int32(s, radix: Int(vm.aI(a, 1))) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                let o = vm.newObject(try vm.findClass("Ljava/lang/Integer;")); o.fp[0] = Int64(v); vm.ret(o)
            }
            b.method("floatValue", "()F") { vm, a in vm.ret(Float(vm.aR(a, 0)!.fp[0])) }
            b.method("shortValue", "()S") { vm, a in vm.ret(Int32(Int16(truncatingIfNeeded: vm.aR(a, 0)!.fp[0]))) }
            b.method("byteValue", "()B") { vm, a in vm.ret(Int32(Int8(truncatingIfNeeded: vm.aR(a, 0)!.fp[0]))) }
            b.method("compareTo", "(Ljava/lang/Integer;)I") { vm, a in let x = vm.aR(a, 0)!.fp[0], y = try vm.nn(vm.aR(a, 1)).fp[0]; vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            cmpBoth(b) { x, y in x < y ? -1 : (x == y ? 0 : 1) }
        }
        box("Long", "J", super: "Ljava/lang/Number;", toStr: { String($0) },
            hash: { Int32(truncatingIfNeeded: $0 ^ ($0 >> 32)) }) { b in
            b.method("intValue", "()I") { vm, a in vm.ret(Int32(truncatingIfNeeded: vm.aR(a, 0)!.fp[0])) }
            b.method("longValue", "()J") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
            b.method("doubleValue", "()D") { vm, a in vm.ret(Double(vm.aR(a, 0)!.fp[0])) }
            b.staticMethod("parseLong", "(Ljava/lang/String;)J") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Int64(s) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(v)
            }
            b.staticMethod("compare", "(JJ)I") { vm, a in let x = vm.aJ(a, 0), y = vm.aJ(a, 2); vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            b.staticMethod("numberOfLeadingZeros", "(J)I") { vm, a in vm.ret(Int32(UInt64(bitPattern: vm.aJ(a, 0)).leadingZeroBitCount)) }
            b.staticMethod("numberOfTrailingZeros", "(J)I") { vm, a in vm.ret(Int32(UInt64(bitPattern: vm.aJ(a, 0)).trailingZeroBitCount)) }
            b.staticMethod("bitCount", "(J)I") { vm, a in vm.ret(Int32(UInt64(bitPattern: vm.aJ(a, 0)).nonzeroBitCount)) }
            b.staticMethod("highestOneBit", "(J)J") { vm, a in let v = UInt64(bitPattern: vm.aJ(a, 0)); vm.ret(Int64(bitPattern: v == 0 ? 0 : 1 << (63 - UInt64(v.leadingZeroBitCount)))) }
            b.staticMethod("lowestOneBit", "(J)J") { vm, a in let v = vm.aJ(a, 0); vm.ret(v & (0 &- v)) }
            b.staticMethod("rotateLeft", "(JI)J") { vm, a in let v = UInt64(bitPattern: vm.aJ(a, 0)), n = UInt64(UInt32(bitPattern: vm.aI(a, 2)) & 63); vm.ret(Int64(bitPattern: (v << n) | (v >> ((64 - n) & 63)))) }
            b.staticMethod("rotateRight", "(JI)J") { vm, a in let v = UInt64(bitPattern: vm.aJ(a, 0)), n = UInt64(UInt32(bitPattern: vm.aI(a, 2)) & 63); vm.ret(Int64(bitPattern: (v >> n) | (v << ((64 - n) & 63)))) }
            b.staticMethod("reverseBytes", "(J)J") { vm, a in vm.ret(vm.aJ(a, 0).byteSwapped) }
            b.staticMethod("signum", "(J)I") { vm, a in let v = vm.aJ(a, 0); vm.ret(Int32(v > 0 ? 1 : (v < 0 ? -1 : 0))) }
            b.staticMethod("hashCode", "(J)I") { vm, a in let v = vm.aJ(a, 0); vm.ret(Int32(truncatingIfNeeded: v ^ (v >> 32))) }
            b.staticMethod("sum", "(JJ)J") { vm, a in vm.ret(vm.aJ(a, 0) &+ vm.aJ(a, 2)) }
            b.staticMethod("max", "(JJ)J") { vm, a in vm.ret(max(vm.aJ(a, 0), vm.aJ(a, 2))) }
            b.staticMethod("min", "(JJ)J") { vm, a in vm.ret(min(vm.aJ(a, 0), vm.aJ(a, 2))) }
            b.staticMethod("compareUnsigned", "(JJ)I") { vm, a in let x = UInt64(bitPattern: vm.aJ(a, 0)), y = UInt64(bitPattern: vm.aJ(a, 2)); vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            b.staticMethod("toHexString", "(J)Ljava/lang/String;") { vm, a in vm.ret(String(UInt64(bitPattern: vm.aJ(a, 0)), radix: 16)) }
            b.staticMethod("toBinaryString", "(J)Ljava/lang/String;") { vm, a in vm.ret(String(UInt64(bitPattern: vm.aJ(a, 0)), radix: 2)) }
            // 進数つき（本物: 2〜36 以外は 10 進。負の数は - を付ける）と、符号なし
            b.staticMethod("toString", "(JI)Ljava/lang/String;") { vm, a in let r = Int(vm.aI(a, 2)); vm.ret(String(vm.aJ(a, 0), radix: (2...36).contains(r) ? r : 10)) }
            b.staticMethod("toOctalString", "(J)Ljava/lang/String;") { vm, a in vm.ret(String(UInt64(bitPattern: vm.aJ(a, 0)), radix: 8)) }
            b.staticMethod("toUnsignedString", "(J)Ljava/lang/String;") { vm, a in vm.ret(String(UInt64(bitPattern: vm.aJ(a, 0)))) }
            b.staticMethod("toUnsignedString", "(JI)Ljava/lang/String;") { vm, a in let r = Int(vm.aI(a, 2)); vm.ret(String(UInt64(bitPattern: vm.aJ(a, 0)), radix: (2...36).contains(r) ? r : 10)) }
            b.staticMethod("divideUnsigned", "(JJ)J") { vm, a in let y = UInt64(bitPattern: vm.aJ(a, 2)); if y == 0 { throw try vm.makeThrow("Ljava/lang/ArithmeticException;", "/ by zero") }; vm.ret(Int64(bitPattern: UInt64(bitPattern: vm.aJ(a, 0)) / y)) }
            b.staticMethod("remainderUnsigned", "(JJ)J") { vm, a in let y = UInt64(bitPattern: vm.aJ(a, 2)); if y == 0 { throw try vm.makeThrow("Ljava/lang/ArithmeticException;", "/ by zero") }; vm.ret(Int64(bitPattern: UInt64(bitPattern: vm.aJ(a, 0)) % y)) }
            b.staticMethod("parseUnsignedLong", "(Ljava/lang/String;)J") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = UInt64(s.hasPrefix("+") ? String(s.dropFirst()) : s) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(Int64(bitPattern: v))
            }
            b.staticMethod("parseUnsignedLong", "(Ljava/lang/String;I)J") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = UInt64(s.hasPrefix("+") ? String(s.dropFirst()) : s, radix: Int(vm.aI(a, 1))) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(Int64(bitPattern: v))
            }
            b.staticMethod("parseLong", "(Ljava/lang/String;I)J") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Int64(s, radix: Int(vm.aI(a, 1))) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(v)
            }
            b.staticMethod("valueOf", "(Ljava/lang/String;)Ljava/lang/Long;") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Int64(s) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                let o = vm.newObject(try vm.findClass("Ljava/lang/Long;")); o.fp[0] = v; vm.ret(o)
            }
            // システムの設定（System.getProperty と同じ表）を数として読む。無いか数でなければ既定の値
            // （RxJava の rx3.io-keep-alive-time などはここで読む）
            func boxL(_ vm: VM, _ v: Int64) throws -> VMObject { let o = vm.newObject(try vm.findClass("Ljava/lang/Long;")); o.fp[0] = v; return o }
            b.staticMethod("getLong", "(Ljava/lang/String;J)Ljava/lang/Long;") { vm, a in
                vm.ret(try boxL(vm, vm.sysPropInt(vm.aR(a, 0)) ?? vm.aJ(a, 1)))
            }
            b.staticMethod("getLong", "(Ljava/lang/String;Ljava/lang/Long;)Ljava/lang/Long;") { vm, a in
                if let v = vm.sysPropInt(vm.aR(a, 0)) { vm.retR = try boxL(vm, v) } else { vm.retR = vm.aR(a, 1) }
            }
            b.staticMethod("getLong", "(Ljava/lang/String;)Ljava/lang/Long;") { vm, a in
                if let v = vm.sysPropInt(vm.aR(a, 0)) { vm.retR = try boxL(vm, v) } else { vm.retR = nil }
            }
            b.method("floatValue", "()F") { vm, a in vm.ret(Float(vm.aR(a, 0)!.fp[0])) }
            b.method("compareTo", "(Ljava/lang/Long;)I") { vm, a in let x = vm.aR(a, 0)!.fp[0], y = try vm.nn(vm.aR(a, 1)).fp[0]; vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            cmpBoth(b) { x, y in x < y ? -1 : (x == y ? 0 : 1) }
        }
        box("Double", "D", super: "Ljava/lang/Number;", toStr: { javaDoubleString(asD($0)) },
            hash: { let v = $0; return Int32(truncatingIfNeeded: v ^ (v >> 32)) }) { b in
            b.method("intValue", "()I") { vm, a in vm.ret(f2i(asD(vm.aR(a, 0)!.fp[0]))) }
            b.method("longValue", "()J") { vm, a in vm.ret(f2l(asD(vm.aR(a, 0)!.fp[0]))) }
            b.method("doubleValue", "()D") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
            b.staticMethod("parseDouble", "(Ljava/lang/String;)D") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Double(javaNumberText(s)) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(v)
            }
            b.staticMethod("isNaN", "(D)Z") { vm, a in vm.ret(vm.aD(a, 0).isNaN) }
            b.staticMethod("isInfinite", "(D)Z") { vm, a in vm.ret(vm.aD(a, 0).isInfinite) }
            b.staticMethod("isFinite", "(D)Z") { vm, a in vm.ret(vm.aD(a, 0).isFinite) }
            b.method("isNaN", "()Z") { vm, a in vm.ret(asD(vm.aR(a, 0)!.fp[0]).isNaN) }
            b.method("isInfinite", "()Z") { vm, a in vm.ret(asD(vm.aR(a, 0)!.fp[0]).isInfinite) }
            b.staticMethod("doubleToLongBits", "(D)J") { vm, a in vm.ret(vm.aJ(a, 0)) }
            b.staticMethod("doubleToRawLongBits", "(D)J") { vm, a in vm.ret(vm.aJ(a, 0)) }
            b.staticMethod("longBitsToDouble", "(J)D") { vm, a in vm.ret(vm.aJ(a, 0)) }
            b.staticMethod("compare", "(DD)I") { vm, a in let x = vm.aD(a, 0), y = vm.aD(a, 2); vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            cmpBoth(b) { x, y in let p = asD(x), q = asD(y); return p < q ? -1 : (p == q ? 0 : 1) }
            b.method("compareTo", "(Ljava/lang/Double;)I") { vm, a in
                let p = asD(vm.aR(a, 0)!.fp[0]), q = asD(try vm.nn(vm.aR(a, 1)).fp[0]); vm.ret(Int32(p < q ? -1 : (p == q ? 0 : 1)))
            }
        }
        box("Float", "F", super: "Ljava/lang/Number;", toStr: { javaFloatString(asF($0)) },
            hash: { Int32(truncatingIfNeeded: $0) }) { b in
            b.method("intValue", "()I") { vm, a in vm.ret(f2i(Double(asF(vm.aR(a, 0)!.fp[0])))) }
            b.method("floatValue", "()F") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
            b.method("doubleValue", "()D") { vm, a in vm.ret(Double(asF(vm.aR(a, 0)!.fp[0]))) }
            b.staticMethod("parseFloat", "(Ljava/lang/String;)F") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Float(javaNumberText(s)) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                vm.ret(v)
            }
            b.staticMethod("valueOf", "(Ljava/lang/String;)Ljava/lang/Float;") { vm, a in
                let s = try vm.nnS(vm.aR(a, 0)).string
                guard let v = Float(javaNumberText(s)) else { throw try vm.makeThrow("Ljava/lang/NumberFormatException;", "For input string: \"\(s)\"") }
                let c = try vm.findClass("Ljava/lang/Float;"); let o = vm.newObject(c); o.fp[0] = Int64(v.bitPattern); vm.ret(o)
            }
            b.staticMethod("floatToIntBits", "(F)I") { vm, a in vm.ret(vm.aI(a, 0)) }
            b.staticMethod("floatToRawIntBits", "(F)I") { vm, a in vm.ret(vm.aI(a, 0)) }
            b.staticMethod("intBitsToFloat", "(I)F") { vm, a in vm.retP = Int64(UInt32(bitPattern: vm.aI(a, 0))) }
            b.staticMethod("isNaN", "(F)Z") { vm, a in vm.ret(vm.aF(a, 0).isNaN) }
            b.staticMethod("isInfinite", "(F)Z") { vm, a in vm.ret(vm.aF(a, 0).isInfinite) }
            b.staticMethod("isFinite", "(F)Z") { vm, a in vm.ret(vm.aF(a, 0).isFinite) }
            b.method("isNaN", "()Z") { vm, a in vm.ret(asF(vm.aR(a, 0)!.fp[0]).isNaN) }
            b.method("isInfinite", "()Z") { vm, a in vm.ret(asF(vm.aR(a, 0)!.fp[0]).isInfinite) }
            b.staticMethod("compare", "(FF)I") { vm, a in let x = vm.aF(a, 0), y = vm.aF(a, 1); vm.ret(Int32(x < y ? -1 : (x == y ? 0 : 1))) }
            b.method("compareTo", "(Ljava/lang/Float;)I") { vm, a in
                let p = asF(vm.aR(a, 0)!.fp[0]), q = asF(try vm.nn(vm.aR(a, 1)).fp[0]); vm.ret(Int32(p < q ? -1 : (p == q ? 0 : 1)))
            }
            cmpBoth(b) { x, y in let p = asF(x), q = asF(y); return p < q ? -1 : (p == q ? 0 : 1) }
        }
        box("Boolean", "Z", super: O, toStr: { $0 != 0 ? "true" : "false" }, hash: { $0 != 0 ? 1231 : 1237 }) { b in
            b.staticField("TRUE", "Ljava/lang/Boolean;"); b.staticField("FALSE", "Ljava/lang/Boolean;")
            b.staticMethod("getBoolean", "(Ljava/lang/String;)Z") { vm, a in
                vm.ret((vm.sysProp(vm.aR(a, 0))?.lowercased() ?? "") == "true")
            }
            b.method("booleanValue", "()Z") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
            b.method("compareTo", "(Ljava/lang/Boolean;)I") { vm, a in vm.ret(Int32(vm.aR(a, 0)!.fp[0]) - Int32(try vm.nn(vm.aR(a, 1)).fp[0])) }
            cmpBoth(b) { x, y in Int32(x) - Int32(y) }
            b.staticMethod("compare", "(ZZ)I") { vm, a in vm.ret(vm.aI(a, 0) - vm.aI(a, 1)) }
            b.staticMethod("logicalAnd", "(ZZ)Z") { vm, a in vm.ret(vm.aI(a, 0) != 0 && vm.aI(a, 1) != 0) }
            b.staticMethod("logicalOr", "(ZZ)Z") { vm, a in vm.ret(vm.aI(a, 0) != 0 || vm.aI(a, 1) != 0) }
            b.staticMethod("logicalXor", "(ZZ)Z") { vm, a in vm.ret((vm.aI(a, 0) != 0) != (vm.aI(a, 1) != 0)) }
            b.staticMethod("parseBoolean", "(Ljava/lang/String;)Z") { vm, a in
                vm.ret((vm.aR(a, 0) as? VMString)?.string.lowercased() == "true")
            }
        }
        if let bc = vm.classes["Ljava/lang/Boolean;"] {
            // Boolean.TRUE・FALSE と、valueOf はその 2 つを返す（== で比べるアプリがある）
            let t = vm.newObject(bc), f = vm.newObject(bc); t.fp[0] = 1
            bc.sr[bc.fields["TRUE"]!.slot] = t; bc.sr[bc.fields["FALSE"]!.slot] = f
            bc.methods["valueOf(Z)Ljava/lang/Boolean;"] = VMMethod(name: "valueOf", desc: "(Z)Ljava/lang/Boolean;", owner: bc, access: 0x0109, code: nil,
                                                                 native: { vm, a in vm.ret(vm.aJ(a, 0) != 0 ? t : f) }, dex: nil)
            bc.methods["valueOf(Ljava/lang/String;)Ljava/lang/Boolean;"] = VMMethod(name: "valueOf", desc: "(Ljava/lang/String;)Ljava/lang/Boolean;", owner: bc, access: 0x0109, code: nil,
                                                                 native: { vm, a in vm.ret((vm.aR(a, 0) as? VMString)?.string.lowercased() == "true" ? t : f) }, dex: nil)
            bc.methods["getBoolean(Ljava/lang/String;)Z"] = VMMethod(name: "getBoolean", desc: "(Ljava/lang/String;)Z", owner: bc, access: 0x0109, code: nil,
                                                                 native: { vm, _ in vm.ret(false) }, dex: nil)
        }
        box("Character", "C", super: O, toStr: { String(decoding: [UInt16(truncatingIfNeeded: $0)], as: UTF16.self) },
            hash: { Int32(truncatingIfNeeded: $0) }) { b in
            b.method("charValue", "()C") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
            // (C) と (I)（コードポイント）の両方を作る
            func both(_ name: String, _ ret: String, _ f: @escaping (UInt32) -> Int64) {
                b.staticMethod(name, "(C)\(ret)") { vm, a in vm.retP = f(UInt32(UInt16(truncatingIfNeeded: vm.aI(a, 0)))) }
                b.staticMethod(name, "(I)\(ret)") { vm, a in vm.retP = f(UInt32(bitPattern: vm.aI(a, 0))) }
            }
            func prop(_ c: UInt32) -> Unicode.Scalar.Properties? { Unicode.Scalar(c)?.properties }
            func isDigitCP(_ c: UInt32) -> Bool { prop(c)?.generalCategory == .decimalNumber }
            func isLetterCP(_ c: UInt32) -> Bool {
                switch prop(c)?.generalCategory {
                case .uppercaseLetter?, .lowercaseLetter?, .titlecaseLetter?, .modifierLetter?, .otherLetter?: return true
                default: return false
                }
            }
            func b2i(_ x: Bool) -> Int64 { x ? 1 : 0 }
            both("isDigit", "Z") { b2i(isDigitCP($0)) }
            both("isLetter", "Z") { b2i(isLetterCP($0)) }
            both("isLetterOrDigit", "Z") { b2i(isLetterCP($0) || isDigitCP($0)) }
            both("isAlphabetic", "Z") { b2i(prop($0)?.isAlphabetic ?? false) }
            // Java の名前に使える文字（Character.isJavaIdentifierStart/Part と同じ決まり）
            func ignorable(_ c: UInt32) -> Bool {
                c <= 8 || (c >= 0xe && c <= 0x1b) || (c >= 0x7f && c <= 0x9f) || prop(c)?.generalCategory == .format
            }
            func idStart(_ c: UInt32) -> Bool {
                if isLetterCP(c) { return true }
                switch prop(c)?.generalCategory {
                case .letterNumber?, .currencySymbol?, .connectorPunctuation?: return true
                default: return false
                }
            }
            func idPart(_ c: UInt32) -> Bool {
                if idStart(c) || isDigitCP(c) || ignorable(c) { return true }
                switch prop(c)?.generalCategory {
                case .spacingMark?, .nonspacingMark?: return true
                default: return false
                }
            }
            both("isJavaIdentifierStart", "Z") { b2i(idStart($0)) }
            both("isJavaIdentifierPart", "Z") { b2i(idPart($0)) }
            both("isIdentifierIgnorable", "Z") { b2i(ignorable($0)) }
            both("isUnicodeIdentifierStart", "Z") { c in b2i(isLetterCP(c) || prop(c)?.generalCategory == .letterNumber) }
            both("isUnicodeIdentifierPart", "Z") { c in
                if isLetterCP(c) || isDigitCP(c) || ignorable(c) { return 1 }
                switch prop(c)?.generalCategory {
                case .letterNumber?, .connectorPunctuation?, .spacingMark?, .nonspacingMark?: return 1
                default: return 0
                }
            }
            // Java の空白: 区切りの空白（ただし改行しない空白は除く）と、\t \n など
            both("isWhitespace", "Z") { c in
                if (c >= 9 && c <= 13) || (c >= 0x1c && c <= 0x1f) { return 1 }
                if c == 0xa0 || c == 0x2007 || c == 0x202f { return 0 }
                switch prop(c)?.generalCategory {
                case .spaceSeparator?, .lineSeparator?, .paragraphSeparator?: return 1
                default: return 0
                }
            }
            both("isSpaceChar", "Z") { c in
                switch prop(c)?.generalCategory {
                case .spaceSeparator?, .lineSeparator?, .paragraphSeparator?: return 1
                default: return 0
                }
            }
            both("isUpperCase", "Z") { b2i(prop($0)?.isUppercase ?? false) }
            both("isLowerCase", "Z") { b2i(prop($0)?.isLowercase ?? false) }
            both("isISOControl", "Z") { c in b2i(c <= 0x1f || (c >= 0x7f && c <= 0x9f)) }
            both("isDefined", "Z") { c in b2i(prop(c).map { $0.generalCategory != .unassigned } ?? false) }
            func mapCase(_ c: UInt32, upper: Bool) -> Int64 {
                guard let u = Unicode.Scalar(c) else { return Int64(c) }
                let m = upper ? u.properties.uppercaseMapping : u.properties.lowercaseMapping
                let sc = m.unicodeScalars
                return sc.count == 1 ? Int64(sc.first!.value) : Int64(c)
            }
            b.staticMethod("toUpperCase", "(C)C") { vm, a in vm.retP = mapCase(UInt32(UInt16(truncatingIfNeeded: vm.aI(a, 0))), upper: true) & 0xffff }
            b.staticMethod("toLowerCase", "(C)C") { vm, a in vm.retP = mapCase(UInt32(UInt16(truncatingIfNeeded: vm.aI(a, 0))), upper: false) & 0xffff }
            b.staticMethod("toUpperCase", "(I)I") { vm, a in vm.retP = mapCase(UInt32(bitPattern: vm.aI(a, 0)), upper: true) }
            b.staticMethod("toLowerCase", "(I)I") { vm, a in vm.retP = mapCase(UInt32(bitPattern: vm.aI(a, 0)), upper: false) }
            b.staticMethod("toTitleCase", "(C)C") { vm, a in vm.retP = mapCase(UInt32(UInt16(truncatingIfNeeded: vm.aI(a, 0))), upper: true) & 0xffff }
            func digitOf(_ c: UInt32, _ radix: Int32) -> Int64 {
                guard radix >= 2 && radix <= 36 else { return -1 }
                var v: Int64 = -1
                if let n = prop(c)?.numericValue, prop(c)?.generalCategory == .decimalNumber { v = Int64(n) }
                else if c >= 65 && c <= 90 { v = Int64(c - 55) } else if c >= 97 && c <= 122 { v = Int64(c - 87) }
                else if c >= 0xff21 && c <= 0xff3a { v = Int64(c - 0xff21 + 10) } else if c >= 0xff41 && c <= 0xff5a { v = Int64(c - 0xff41 + 10) }
                return v < Int64(radix) ? v : -1
            }
            b.staticMethod("digit", "(CI)I") { vm, a in vm.retP = digitOf(UInt32(UInt16(truncatingIfNeeded: vm.aI(a, 0))), vm.aI(a, 1)) }
            b.staticMethod("digit", "(II)I") { vm, a in vm.retP = digitOf(UInt32(bitPattern: vm.aI(a, 0)), vm.aI(a, 1)) }
            both("getNumericValue", "I") { c in
                let d = digitOf(c, 36)
                if d >= 0 { return d }
                if let n = prop(c)?.numericValue, n >= 0, n == n.rounded() { return Int64(n) }
                return -1
            }
            b.staticMethod("forDigit", "(II)C") { vm, a in
                let d = vm.aI(a, 0), r = vm.aI(a, 1)
                guard r >= 2 && r <= 36 && d >= 0 && d < r else { vm.ret(Int32(0)); return }
                vm.ret(d < 10 ? 48 + d : 87 + d)
            }
            b.staticMethod("isSurrogate", "(C)Z") { vm, a in let c = vm.aI(a, 0) & 0xffff; vm.ret(c >= 0xd800 && c < 0xe000) }
            b.staticMethod("isHighSurrogate", "(C)Z") { vm, a in let c = vm.aI(a, 0) & 0xffff; vm.ret(c >= 0xd800 && c < 0xdc00) }
            b.staticMethod("isLowSurrogate", "(C)Z") { vm, a in let c = vm.aI(a, 0) & 0xffff; vm.ret(c >= 0xdc00 && c < 0xe000) }
            b.staticMethod("isSupplementaryCodePoint", "(I)Z") { vm, a in vm.ret(vm.aI(a, 0) >= 0x10000 && vm.aI(a, 0) <= 0x10ffff) }
            b.staticMethod("isValidCodePoint", "(I)Z") { vm, a in vm.ret(vm.aI(a, 0) >= 0 && vm.aI(a, 0) <= 0x10ffff) }
            b.staticMethod("isBmpCodePoint", "(I)Z") { vm, a in vm.ret(vm.aI(a, 0) >= 0 && vm.aI(a, 0) < 0x10000) }
            b.staticMethod("charCount", "(I)I") { vm, a in vm.ret(Int32(vm.aI(a, 0) >= 0x10000 ? 2 : 1)) }
            b.staticMethod("toCodePoint", "(CC)I") { vm, a in vm.ret(((vm.aI(a, 0) & 0xffff) - 0xd800) << 10 + ((vm.aI(a, 1) & 0xffff) - 0xdc00) + 0x10000) }
            b.staticMethod("highSurrogate", "(I)C") { vm, a in vm.ret(Int32(0xd800 + ((vm.aI(a, 0) - 0x10000) >> 10))) }
            b.staticMethod("lowSurrogate", "(I)C") { vm, a in vm.ret(Int32(0xdc00 + ((vm.aI(a, 0) - 0x10000) & 0x3ff))) }
            b.staticMethod("toChars", "(I)[C") { vm, a in
                let cp = vm.aI(a, 0)
                let u: [UInt16] = cp >= 0x10000 ? [UInt16(0xd800 + ((cp - 0x10000) >> 10)), UInt16(0xdc00 + ((cp - 0x10000) & 0x3ff))] : [UInt16(truncatingIfNeeded: cp)]
                let arr = try vm.newArray("[C", u.count)
                for (i, x) in u.enumerated() { arr.p[i] = Int64(x) }
                vm.ret(arr)
            }
            b.staticMethod("toChars", "(I[CI)I") { vm, a in
                let cp = vm.aI(a, 0)
                guard cp >= 0 && cp <= 0x10ffff else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Not a valid Unicode code point: \(cp)") }
                let arr = try vm.nn(vm.aR(a, 1)) as! VMArray, i = Int(vm.aI(a, 2))
                let u: [UInt16] = cp >= 0x10000 ? [UInt16(0xd800 + ((cp - 0x10000) >> 10)), UInt16(0xdc00 + ((cp - 0x10000) & 0x3ff))] : [UInt16(truncatingIfNeeded: cp)]
                guard i >= 0 && i + u.count <= arr.count else { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", "\(i)") }
                for (k, x) in u.enumerated() { arr.p[i + k] = Int64(x) }
                vm.ret(Int32(u.count))
            }
            b.staticMethod("toString", "(I)Ljava/lang/String;") { vm, a in
                vm.ret(Unicode.Scalar(UInt32(bitPattern: vm.aI(a, 0))).map { String($0) } ?? "\u{fffd}")
            }
            b.staticMethod("compare", "(CC)I") { vm, a in vm.ret((vm.aI(a, 0) & 0xffff) - (vm.aI(a, 1) & 0xffff)) }
            b.staticMethod("hashCode", "(C)I") { vm, a in vm.ret(vm.aI(a, 0) & 0xffff) }
            b.method("compareTo", "(Ljava/lang/Character;)I") { vm, a in vm.ret(Int32(vm.aR(a, 0)!.fp[0]) - Int32(try vm.nn(vm.aR(a, 1)).fp[0])) }
            cmpBoth(b) { x, y in Int32(x) - Int32(y) }
            b.staticMethod("reverseBytes", "(C)C") { vm, a in vm.ret(Int32(UInt16(truncatingIfNeeded: vm.aI(a, 0)).byteSwapped)) }
        }
        for (n, prim) in [("Byte", "B"), ("Short", "S")] {
            box(n, prim, super: "Ljava/lang/Number;", toStr: { String($0) }, hash: { Int32(truncatingIfNeeded: $0) }) { b in
                b.method("intValue", "()I") { vm, a in vm.retP = vm.aR(a, 0)!.fp[0] }
                if prim == "S" {
                    b.staticMethod("reverseBytes", "(S)S") { vm, a in vm.ret(Int32(Int16(truncatingIfNeeded: vm.aI(a, 0)).byteSwapped)) }
                }
            }
        }
        // 箱の定数（本物の Java と同じ値。javac は多くを埋め込むが、埋め込まない dex もある）
        func dbits(_ d: Double) -> Int64 { Int64(bitPattern: d.bitPattern) }
        func fbits(_ f: Float) -> Int64 { Int64(f.bitPattern) }
        let consts: [(String, [(String, String, Int64)])] = [
            ("Float", [("NaN", "F", fbits(.nan)), ("POSITIVE_INFINITY", "F", fbits(.infinity)), ("NEGATIVE_INFINITY", "F", fbits(-.infinity)),
                       ("MAX_VALUE", "F", fbits(.greatestFiniteMagnitude)), ("MIN_VALUE", "F", fbits(.leastNonzeroMagnitude)),
                       ("MIN_NORMAL", "F", fbits(.leastNormalMagnitude)), ("MAX_EXPONENT", "I", 127), ("MIN_EXPONENT", "I", -126),
                       ("SIZE", "I", 32), ("BYTES", "I", 4)]),
            ("Double", [("NaN", "D", dbits(.nan)), ("POSITIVE_INFINITY", "D", dbits(.infinity)), ("NEGATIVE_INFINITY", "D", dbits(-.infinity)),
                        ("MAX_VALUE", "D", dbits(.greatestFiniteMagnitude)), ("MIN_VALUE", "D", dbits(.leastNonzeroMagnitude)),
                        ("MIN_NORMAL", "D", dbits(.leastNormalMagnitude)), ("MAX_EXPONENT", "I", 1023), ("MIN_EXPONENT", "I", -1022),
                        ("SIZE", "I", 64), ("BYTES", "I", 8)]),
            ("Integer", [("MAX_VALUE", "I", Int64(Int32.max)), ("MIN_VALUE", "I", Int64(Int32.min)), ("SIZE", "I", 32), ("BYTES", "I", 4)]),
            ("Long", [("MAX_VALUE", "J", Int64.max), ("MIN_VALUE", "J", Int64.min), ("SIZE", "I", 64), ("BYTES", "I", 8)]),
            ("Short", [("MAX_VALUE", "S", 32767), ("MIN_VALUE", "S", -32768), ("SIZE", "I", 16), ("BYTES", "I", 2)]),
            ("Byte", [("MAX_VALUE", "B", 127), ("MIN_VALUE", "B", -128), ("SIZE", "I", 8), ("BYTES", "I", 1)]),
            ("Character", [("MAX_VALUE", "C", 0xffff), ("MIN_VALUE", "C", 0), ("SIZE", "I", 16), ("BYTES", "I", 2),
                           ("MIN_RADIX", "I", 2), ("MAX_RADIX", "I", 36), ("MIN_HIGH_SURROGATE", "C", 0xD800), ("MAX_HIGH_SURROGATE", "C", 0xDBFF),
                           ("MIN_LOW_SURROGATE", "C", 0xDC00), ("MAX_LOW_SURROGATE", "C", 0xDFFF), ("MIN_SURROGATE", "C", 0xD800),
                           ("MAX_SURROGATE", "C", 0xDFFF), ("MIN_SUPPLEMENTARY_CODE_POINT", "I", 0x10000), ("MIN_CODE_POINT", "I", 0),
                           ("MAX_CODE_POINT", "I", 0x10FFFF)]),
        ]
        for (cn, list) in consts {
            guard let c = vm.classes["Ljava/lang/\(cn);"] else { continue }
            for (n, t, v) in list where c.fields[n] == nil {
                c.fields[n] = VMField(name: n, type: t, owner: c, isStatic: true, slot: c.sp.count)
                c.sp.append(v); c.sr.append(nil)
            }
        }

        // --- java.lang.Enum ---
        vm.defineClass("Ljava/lang/Enum;", interfaces: ["Ljava/lang/Comparable;", "Ljava/io/Serializable;"], access: 0x0401) { b in
            b.field("name", S)
            b.field("ordinal", "I")
            b.method("<init>", "(Ljava/lang/String;I)V") { vm, a in
                let o = vm.aR(a, 0)!; o.fr[0] = vm.aR(a, 1); o.fp[1] = vm.aJ(a, 2)
            }
            b.method("name", "()Ljava/lang/String;") { vm, a in vm.ret(vm.aR(a, 0)!.fr[0]) }
            b.method("toString", "()Ljava/lang/String;") { vm, a in vm.ret(vm.aR(a, 0)!.fr[0]) }
            b.method("ordinal", "()I") { vm, a in vm.retP = vm.aR(a, 0)!.fp[1] }
            b.method("hashCode", "()I") { vm, a in vm.ret(vm.identityHash(vm.aR(a, 0)!)) }
            b.method("equals", "(Ljava/lang/Object;)Z") { vm, a in vm.ret(vm.aR(a, 0) === vm.aR(a, 1)) }
            for d in ["(Ljava/lang/Object;)I", "(Ljava/lang/Enum;)I"] {
                b.method("compareTo", d) { vm, a in
                    vm.ret(Int32(truncatingIfNeeded: vm.aR(a, 0)!.fp[1] - (try vm.nn(vm.aR(a, 1))).fp[1]))
                }
            }
            b.method("getDeclaringClass", "()Ljava/lang/Class;") { vm, a in
                var c = vm.aR(a, 0)!.cls
                if c.superClass?.name != "Ljava/lang/Enum;", let s = c.superClass { c = s }
                vm.ret(try vm.classObject(c))
            }
            b.staticMethod("valueOf", "(Ljava/lang/Class;Ljava/lang/String;)Ljava/lang/Enum;") { vm, a in
                let c = (try vm.nn(vm.aR(a, 0)) as! VMClassObject).of
                let want = try vm.nnS(vm.aR(a, 1)).chars
                try vm.ensureInit(c)
                guard let values = c.methods["values()[L\(c.name.dropFirst())"] else {
                    throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "\(c.javaName) is not an enum")
                }
                try vm.invoke(values, args: [])
                for case let e? in (vm.retR as! VMArray).r where (e.fr[0] as? VMString)?.chars == want {
                    vm.ret(e); return
                }
                throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "No enum constant \(c.javaName).\(String(decoding: want, as: UTF16.self))")
            }
        }

        // --- java.lang.reflect.Array（多次元の配列を作るのに d8 が使う）---
        vm.defineClass("Ljava/lang/reflect/Array;") { b in
            func arrayName(_ c: VMClass) -> String { c.name.count == 1 || c.isArray ? "[" + c.name : "[" + c.name }
            b.staticMethod("newInstance", "(Ljava/lang/Class;I)Ljava/lang/Object;") { vm, a in
                let c = (try vm.nn(vm.aR(a, 0)) as! VMClassObject).of
                let n = vm.aI(a, 1)
                if n < 0 { throw try vm.makeThrow("Ljava/lang/NegativeArraySizeException;", "\(n)") }
                vm.ret(try vm.newArray(arrayName(c), Int(n)))
            }
            b.staticMethod("newInstance", "(Ljava/lang/Class;[I)Ljava/lang/Object;") { vm, a in
                let c = (try vm.nn(vm.aR(a, 0)) as! VMClassObject).of
                let dims = (try vm.nn(vm.aR(a, 1)) as! VMArray).p.map { Int($0) }
                if dims.contains(where: { $0 < 0 }) { throw try vm.makeThrow("Ljava/lang/NegativeArraySizeException;", nil) }
                func make(_ level: Int) throws -> VMArray {
                    let name = String(repeating: "[", count: dims.count - level) + c.name
                    let arr = try vm.newArray(name, dims[level])
                    if level + 1 < dims.count {
                        for i in 0..<dims[level] { arr.r[i] = try make(level + 1) }
                    }
                    return arr
                }
                vm.ret(try make(0))
            }
            b.staticMethod("getLength", "(Ljava/lang/Object;)I") { vm, a in
                guard let arr = vm.aR(a, 0) as? VMArray else { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "not an array") }
                vm.ret(Int32(arr.count))
            }
        }

        // --- java.util.Objects（d8 がよく使う）---
        vm.defineClass("Ljava/util/Objects;") { b in
            b.staticMethod("requireNonNull", "(Ljava/lang/Object;)Ljava/lang/Object;") { vm, a in vm.ret(try vm.nn(vm.aR(a, 0))) }
            b.staticMethod("requireNonNull", "(Ljava/lang/Object;Ljava/lang/String;)Ljava/lang/Object;") { vm, a in
                guard let o = vm.aR(a, 0) else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", (vm.aR(a, 1) as? VMString)?.string) }
                vm.ret(o)
            }
            b.staticMethod("equals", "(Ljava/lang/Object;Ljava/lang/Object;)Z") { vm, a in
                guard let x = vm.aR(a, 0) else { vm.ret(vm.aR(a, 1) == nil); return }
                try vm.invokeVirtual(x, "equals(Ljava/lang/Object;)Z", args: [.ref(vm.aR(a, 1))])
            }
            b.staticMethod("hashCode", "(Ljava/lang/Object;)I") { vm, a in
                guard let x = vm.aR(a, 0) else { vm.ret(Int32(0)); return }
                try vm.invokeVirtual(x, "hashCode()I")
            }
            b.staticMethod("toString", "(Ljava/lang/Object;)Ljava/lang/String;") { vm, a in vm.ret(try vm.toJavaString(vm.aR(a, 0))) }
        }
        installLibcoreSupport(vm)
        if VM.realFramework {
            // 本物の framework.jar を使う: 自作の android.* は入れない（native だけ Swift で）
            installNet(vm)
            // データベース: 本物の android.database.sqlite の native と、アプリに入れた SQLite（androidx）を本物の SQLite に
            installSQLite(vm)
            vm.installRealSQLite()
            return
        }
        installAndroid(vm)
        installGraphics(vm)
        installDialogs(vm)
        installNet(vm)
        installPatches(vm)
        installSQLite(vm)
    }
}

/// Java の数の文字（前後の空白・終わりの f/F/d/D を許す）を Swift が読める形に
func javaNumberText(_ s: String) -> String {
    var t = Substring(s)
    while let c = t.first, c == " " || c == "\t" || c == "\n" || c == "\r" { t = t.dropFirst() }
    while let c = t.last, c == " " || c == "\t" || c == "\n" || c == "\r" { t = t.dropLast() }
    if let c = t.last, "fFdD".contains(c), t.count > 1, !t.lowercased().hasSuffix("infinity") { t = t.dropLast() }
    return String(t)
}


extension Builtins {
    /// System.getProperty の既定の表（System を作る時に入る）
    static var systemDefaults: [String: String] = [:]
}

extension VM {
    /// System.getProperty と同じ答え（アプリが setProperty した物が先）
    func sysProp(_ k: VMObject?) -> String? {
        guard let k = (k as? VMString)?.string else { return nil }
        return props[k] ?? Builtins.systemDefaults[k]
    }
    /// Long.decode と同じ読み方（10 進・0x・# ・先頭 0 は 8 進）。読めなければ nil
    func sysPropInt(_ k: VMObject?) -> Int64? {
        guard let raw = sysProp(k) else { return nil }
        var t = Substring(raw)
        while t.first == " " { t.removeFirst() }
        while t.last == " " { t.removeLast() }
        guard !t.isEmpty else { return nil }
        var neg = false
        if t.hasPrefix("-") { neg = true; t.removeFirst() } else if t.hasPrefix("+") { t.removeFirst() }
        var radix = 10
        if t.hasPrefix("0x") || t.hasPrefix("0X") { radix = 16; t.removeFirst(2) }
        else if t.hasPrefix("#") { radix = 16; t.removeFirst() }
        else if t.hasPrefix("0") && t.count > 1 { radix = 8; t.removeFirst() }
        guard let v = Int64(String(t), radix: radix) else { return nil }
        return neg ? -v : v
    }
}
