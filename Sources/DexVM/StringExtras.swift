// StringExtras.swift — String の残りのメソッド（split・replaceAll・format など）と java.util.regex

final class VMPattern: VMObject {
    var regex: Regex!
    var source: [UInt16] = []
    var flags: Int32 = 0
}

final class VMMatcher: VMObject {
    var pattern: VMPattern!
    var input: [UInt16] = []
    var caps: [Int]? = nil
    var from = 0          // 次の find の始まり
    var appendPos = 0     // appendReplacement 用
    var full: [UInt16]? = nil   // region の時の元の文字（input は終わりで切ったもの）
    var regionStart = 0
    var hit = false       // hitEnd: 文字の終わりまで見に行ったか
}

extension VM {
    func chars(_ o: VMObject?) throws -> [UInt16] {
        let x = try nn(o)
        if let s = x as? VMString { return s.chars }
        return Array(try toJavaString(x).utf16)
    }

    func compile(_ pat: [UInt16], _ flags: Int32 = 0) throws -> Regex {
        do { return try Regex(pat, flags: flags) } catch let e as Regex.BadPattern {
            throw try makeThrow("Ljava/util/regex/PatternSyntaxException;", e.message + " " + String(decoding: pat, as: UTF16.self))
        }
    }

    func stringArray(_ items: [[UInt16]]) throws -> VMArray {
        let arr = try newArray("[Ljava/lang/String;", items.count)
        for (i, s) in items.enumerated() { arr.r[i] = str(s) }
        return arr
    }

    /// Java の String.format（よく使う書き方だけ: %d %s %f %x %c %b %e %n %% と 幅・精度・- 0 + , と 1$）
    func javaFormat(_ fmt: String, _ args: [VMObject?]) throws -> String {
        var out = ""
        var it = Array(fmt)
        var i = 0, next = 0
        func num(_ o: VMObject?) -> (Int64?, Double?) {
            guard let o = o else { return (nil, nil) }
            switch o.cls.name {
            case "Ljava/lang/Integer;", "Ljava/lang/Short;", "Ljava/lang/Byte;", "Ljava/lang/Long;": return (o.fp[0], nil)
            case "Ljava/lang/Double;": return (nil, Double(bitPattern: UInt64(bitPattern: o.fp[0])))
            case "Ljava/lang/Float;": return (nil, Double(Float(bitPattern: UInt32(truncatingIfNeeded: o.fp[0]))))
            default: return (nil, nil)
            }
        }
        while i < it.count {
            let c = it[i]
            guard c == "%" else { out.append(c); i += 1; continue }
            i += 1
            // 引数の番号（1$）
            var argIndex: Int? = nil
            var j = i, n = 0
            while j < it.count, let d = it[j].wholeNumberValue { n = n * 10 + d; j += 1 }
            if j < it.count, it[j] == "$", j > i { argIndex = n - 1; i = j + 1 }
            var flags = Set<Character>()
            while i < it.count, "-#+ 0,(".contains(it[i]) { flags.insert(it[i]); i += 1 }
            var width = -1
            if i < it.count, it[i].isNumber { width = 0; while i < it.count, let d = it[i].wholeNumberValue { width = width * 10 + d; i += 1 } }
            var prec = -1
            if i < it.count, it[i] == "." { i += 1; prec = 0; while i < it.count, let d = it[i].wholeNumberValue { prec = prec * 10 + d; i += 1 } }
            guard i < it.count else { throw try makeThrow("Ljava/util/UnknownFormatConversionException;", "%") }
            let conv = it[i]; i += 1
            if conv == "n" { out += "\n"; continue }
            if conv == "%" { out += pad("%", width, flags); continue }
            let idx = argIndex ?? next
            if argIndex == nil { next += 1 }
            guard idx < args.count else { throw try makeThrow("Ljava/util/MissingFormatArgumentException;", "Format specifier '%\(conv)'") }
            let arg = args[idx]
            var body: String
            switch conv {
            case "d":
                guard let v = num(arg).0 else {
                    if arg == nil { body = "null"; break }
                    if arg!.cls.name == "Ljava/math/BigInteger;" { body = try toJavaString(arg); break }
                    throw try makeThrow("Ljava/util/IllegalFormatConversionException;", "d != " + arg!.cls.name)
                }
                var digits = String(v.magnitude)
                if flags.contains(",") { digits = group(digits) }
                let sign = v < 0 ? (flags.contains("(") ? "(" : "-") : (flags.contains("+") ? "+" : (flags.contains(" ") ? " " : ""))
                if flags.contains("0") && width > 0 {
                    while sign.count + digits.count < width { digits = "0" + digits }
                }
                body = sign + digits + (v < 0 && flags.contains("(") ? ")" : "")
            case "x", "X", "o":
                guard let v = num(arg).0 else { body = "null"; break }
                // 本物と同じく、負の数は型の幅で 2 の補数にする（byte の -86 は aa、short の -2 は fffe）
                let u: UInt64
                switch arg?.cls.name {
                case "Ljava/lang/Long;": u = UInt64(bitPattern: v)
                case "Ljava/lang/Byte;": u = UInt64(UInt8(truncatingIfNeeded: v))
                case "Ljava/lang/Short;": u = UInt64(UInt16(truncatingIfNeeded: v))
                default: u = UInt64(UInt32(truncatingIfNeeded: v))
                }
                body = String(u, radix: conv == "o" ? 8 : 16, uppercase: conv == "X")
                if flags.contains("#") { body = (conv == "o" ? "0" : "0x") + body }
                if flags.contains("0") && width > 0 { while body.count < width { body = "0" + body } }
            case "f", "e", "E", "g":
                guard arg != nil else { body = "null"; break }
                let (iv, dv) = num(arg)
                guard let v = dv ?? iv.map({ Double($0) }), dv != nil else {
                    throw try makeThrow("Ljava/util/IllegalFormatConversionException;", "\(conv) != " + arg!.cls.name)
                }
                if v.isNaN || v.isInfinite { body = javaDoubleString(v); break }
                if conv == "f" {
                    var s = fixed(v, prec < 0 ? 6 : prec)
                    let neg = s.hasPrefix("-")
                    if neg { s.removeFirst() }
                    if flags.contains(",") {
                        let parts = s.split(separator: ".", maxSplits: 1)
                        s = group(String(parts[0])) + (parts.count > 1 ? "." + parts[1] : "")
                    }
                    let sign = neg ? "-" : (flags.contains("+") ? "+" : (flags.contains(" ") ? " " : ""))
                    if flags.contains("0") && width > 0 { while sign.count + s.count < width { s = "0" + s } }
                    body = sign + s
                } else {
                    // e 形式: 1.234560e+01
                    let p = prec < 0 ? 6 : prec
                    var e = 0, m = abs(v)
                    if m != 0 { while m >= 10 { m /= 10; e += 1 }; while m < 1 { m *= 10; e -= 1 } }
                    var ms = fixed(m, p)
                    if ms.hasPrefix("10") { ms = fixed(m / 10, p); e += 1 }
                    body = (v < 0 ? "-" : "") + ms + (conv == "E" ? "E" : "e") + (e < 0 ? "-" : "+") + (abs(e) < 10 ? "0" : "") + String(abs(e))
                }
            case "c", "C":
                if let o = arg, o.cls.name == "Ljava/lang/Character;" || o.cls.name == "Ljava/lang/Integer;" {
                    body = String(decoding: [UInt16(truncatingIfNeeded: o.fp[0])], as: UTF16.self)
                } else { body = arg == nil ? "null" : try toJavaString(arg) }
                if conv == "C" { body = body.uppercased() }
            case "b", "B":
                if let o = arg { body = o.cls.name == "Ljava/lang/Boolean;" ? (o.fp[0] != 0 ? "true" : "false") : "true" } else { body = "false" }
                if conv == "B" { body = body.uppercased() }
            case "h", "H":
                if let o = arg { try invokeVirtual(o, "hashCode()I"); body = String(UInt32(truncatingIfNeeded: retP), radix: 16, uppercase: conv == "H") } else { body = "null" }
            case "s", "S":
                body = try toJavaString(arg)
                if prec >= 0 && body.count > prec { body = String(body.prefix(prec)) }
                if conv == "S" { body = body.uppercased() }
            default:
                throw try makeThrow("Ljava/util/UnknownFormatConversionException;", "Conversion = '\(conv)'")
            }
            out += pad(body, width, flags)
        }
        it.removeAll()
        return out
    }

    private func pad(_ s: String, _ width: Int, _ flags: Set<Character>) -> String {
        guard width > s.count else { return s }
        let sp = String(repeating: " ", count: width - s.count)
        return flags.contains("-") ? s + sp : sp + s
    }
    private func group(_ digits: String) -> String {
        var o = ""
        for (k, ch) in digits.reversed().enumerated() { if k > 0 && k % 3 == 0 { o.append(",") }; o.append(ch) }
        return String(o.reversed())
    }

    /// 小数点以下 p 桁（四捨五入。Java と同じく、いちばん短い 10 進の形から丸める）
    func fixed(_ v: Double, _ p: Int) -> String {
        let neg = v < 0 || (v == 0 && v.sign == .minus)
        // 例: 1234.5 → digits "12345"、point 4
        var s = javaDoubleString(abs(v))
        var exp = 0
        if let e = s.firstIndex(of: "E") { exp = Int(s[s.index(after: e)...]) ?? 0; s = String(s[..<e]) }
        let parts = s.split(separator: ".", maxSplits: 1)
        var digits = Array(parts[0] + (parts.count > 1 ? parts[1] : ""))
        var point = parts[0].count + exp
        // 頭の 0 をとる
        while digits.count > 1 && digits[0] == "0" && point > 1 { digits.removeFirst(); point -= 1 }
        if point < 0 { digits = Array(repeating: "0", count: -point) + digits; point = 0 }
        let keep = point + p
        if digits.count > keep {
            let roundUp = keep >= 0 && keep < digits.count && digits[keep] >= "5"
            digits = keep >= 0 ? Array(digits[0..<keep]) : []
            if roundUp {
                var k = digits.count - 1
                while k >= 0 {
                    if digits[k] == "9" { digits[k] = "0"; k -= 1 } else { digits[k] = Character(String(digits[k].wholeNumberValue! + 1)); break }
                }
                if k < 0 { digits.insert("1", at: 0); point += 1 }
            }
        }
        while digits.count < point + p { digits.append("0") }
        var intPart = String(digits[0..<max(point, 0)])
        if intPart.isEmpty { intPart = "0" }
        let frac = String(digits[max(point, 0)..<(max(point, 0) + p)])
        let r = intPart + (p > 0 ? "." + frac : "")
        return (neg ? "-" : "") + r
    }
}

extension Builtins {
    static func installStringExtras(_ vm: VM) {
        let S = "Ljava/lang/String;", CS = "Ljava/lang/CharSequence;"
        func me(_ vm: VM, _ a: Int) -> [UInt16] { (vm.aR(a, 0) as! VMString).chars }
        func n(_ name: String, _ desc: String, _ f: @escaping NativeFn) { vm.addNative(S, name, desc, f) }
        func sn(_ name: String, _ desc: String, _ f: @escaping NativeFn) { vm.addNative(S, name, desc, isStatic: true, f) }

        n("split", "(\(S))[\(S)") { vm, a in vm.ret(try vm.stringArray(try vm.compile(try vm.chars(vm.aR(a, 1))).split(me(vm, a), limit: 0))) }
        n("split", "(\(S)I)[\(S)") { vm, a in vm.ret(try vm.stringArray(try vm.compile(try vm.chars(vm.aR(a, 1))).split(me(vm, a), limit: Int(vm.aI(a, 2))))) }
        n("matches", "(\(S))Z") { vm, a in vm.ret(try vm.compile(try vm.chars(vm.aR(a, 1))).matchAt(me(vm, a), 0, full: true) != nil) }
        n("replaceAll", "(\(S)\(S))\(S)") { vm, a in
            vm.ret(vm.str(try vm.compile(try vm.chars(vm.aR(a, 1))).replace(me(vm, a), try vm.chars(vm.aR(a, 2)), all: true)))
        }
        n("replaceFirst", "(\(S)\(S))\(S)") { vm, a in
            vm.ret(vm.str(try vm.compile(try vm.chars(vm.aR(a, 1))).replace(me(vm, a), try vm.chars(vm.aR(a, 2)), all: false)))
        }
        n("replace", "(\(CS)\(CS))\(S)") { vm, a in
            let s = me(vm, a), t = try vm.chars(vm.aR(a, 1)), r = try vm.chars(vm.aR(a, 2))
            var o: [UInt16] = []
            if t.isEmpty {
                for c in s { o += r; o.append(c) }
                o += r
            } else {
                var i = 0
                while i < s.count {
                    if i + t.count <= s.count && s[i] == t[0] && Array(s[i..<(i + t.count)]) == t { o += r; i += t.count } else { o.append(s[i]); i += 1 }
                }
            }
            vm.ret(vm.str(o))
        }
        func lastIndex(_ h: [UInt16], _ nd: [UInt16], _ from: Int) -> Int {
            var i = min(from, h.count - nd.count)
            while i >= 0 {
                if Array(h[i..<(i + nd.count)]) == nd { return i }
                i -= 1
            }
            return -1
        }
        n("lastIndexOf", "(II)I") { vm, a in
            let s = me(vm, a), c = UInt16(truncatingIfNeeded: vm.aI(a, 1))
            var i = min(Int(vm.aI(a, 2)), s.count - 1)
            while i >= 0 && s[i] != c { i -= 1 }
            vm.ret(Int32(i))
        }
        n("lastIndexOf", "(\(S))I") { vm, a in let s = me(vm, a); vm.ret(Int32(lastIndex(s, try vm.chars(vm.aR(a, 1)), s.count))) }
        n("lastIndexOf", "(\(S)I)I") { vm, a in vm.ret(Int32(lastIndex(me(vm, a), try vm.chars(vm.aR(a, 1)), Int(vm.aI(a, 2))))) }
        n("startsWith", "(\(S)I)Z") { vm, a in
            let s = me(vm, a), p = try vm.chars(vm.aR(a, 1)), off = Int(vm.aI(a, 2))
            vm.ret(off >= 0 && off + p.count <= s.count && Array(s[off..<(off + p.count)]) == p)
        }
        n("contentEquals", "(\(CS))Z") { vm, a in vm.ret(me(vm, a) == (try vm.chars(vm.aR(a, 1)))) }
        n("compareToIgnoreCase", "(\(S))I") { vm, a in
            let x = me(vm, a).map { lower($0)! }, y = try vm.chars(vm.aR(a, 1)).map { lower($0)! }
            for k in 0..<min(x.count, y.count) where x[k] != y[k] { vm.ret(Int32(x[k]) - Int32(y[k])); return }
            vm.ret(Int32(x.count - y.count))
        }
        func isSpace(_ c: UInt16) -> Bool { c == 32 || (c >= 9 && c <= 13) || c == 0x3000 || c == 0x00a0 || (c >= 0x2000 && c <= 0x200a) }
        n("isBlank", "()Z") { vm, a in vm.ret(me(vm, a).allSatisfy(isSpace)) }
        n("strip", "()\(S)") { vm, a in
            let s = me(vm, a)
            guard let f = s.firstIndex(where: { !isSpace($0) }), let l = s.lastIndex(where: { !isSpace($0) }) else { vm.ret(""); return }
            vm.ret(vm.str(Array(s[f...l])))
        }
        n("stripLeading", "()\(S)") { vm, a in let s = me(vm, a); vm.ret(vm.str(Array(s.drop(while: isSpace)))) }
        n("stripTrailing", "()\(S)") { vm, a in
            var s = me(vm, a); while let l = s.last, isSpace(l) { s.removeLast() }; vm.ret(vm.str(s))
        }
        n("repeat", "(I)\(S)") { vm, a in
            let c = Int(vm.aI(a, 1))
            if c < 0 { throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "count is negative: \(c)") }
            vm.ret(vm.str(Array([[UInt16]](repeating: me(vm, a), count: c).joined())))
        }
        n("codePointAt", "(I)I") { vm, a in
            let s = me(vm, a), i = Int(vm.aI(a, 1))
            guard i >= 0 && i < s.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
            let h = s[i]
            if h >= 0xd800 && h < 0xdc00 && i + 1 < s.count, s[i + 1] >= 0xdc00 && s[i + 1] < 0xe000 {
                vm.ret(Int32((Int(h) - 0xd800) << 10 + (Int(s[i + 1]) - 0xdc00) + 0x10000))
            } else { vm.ret(Int32(h)) }
        }
        n("regionMatches", "(I\(S)II)Z") { vm, a in
            let s = me(vm, a), o = try vm.chars(vm.aR(a, 2)), t = Int(vm.aI(a, 1)), oo = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            guard t >= 0, oo >= 0, t + len <= s.count, oo + len <= o.count else { vm.ret(false); return }
            vm.ret(len <= 0 || Array(s[t..<(t + len)]) == Array(o[oo..<(oo + len)]))
        }
        n("regionMatches", "(ZI\(S)II)Z") { vm, a in
            let ic = vm.aI(a, 1) != 0
            let s = me(vm, a), o = try vm.chars(vm.aR(a, 3)), t = Int(vm.aI(a, 2)), oo = Int(vm.aI(a, 4)), len = Int(vm.aI(a, 5))
            guard t >= 0, oo >= 0, t + len <= s.count, oo + len <= o.count else { vm.ret(false); return }
            for k in 0..<max(len, 0) {
                let x = s[t + k], y = o[oo + k]
                if x != y && !(ic && lower(x) == lower(y)) { vm.ret(false); return }
            }
            vm.ret(true)
        }
        n("getChars", "(II[CI)V") { vm, a in
            let s = me(vm, a), b = Int(vm.aI(a, 1)), e = Int(vm.aI(a, 2)), arr = try vm.nn(vm.aR(a, 3)) as! VMArray, d = Int(vm.aI(a, 4))
            guard b >= 0, e <= s.count, b <= e, d >= 0, d + e - b <= arr.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
            for k in b..<e { arr.p[d + k - b] = Int64(s[k]) }
        }
        n("toLowerCase", "(Ljava/util/Locale;)\(S)") { vm, a in vm.ret(String(decoding: me(vm, a), as: UTF16.self).lowercased()) }
        n("toUpperCase", "(Ljava/util/Locale;)\(S)") { vm, a in vm.ret(String(decoding: me(vm, a), as: UTF16.self).uppercased()) }
        n("lines", "()Ljava/util/stream/Stream;") { vm, _ in throw try vm.makeThrow("Ljava/lang/UnsupportedOperationException;", "String.lines") }

        // バイト列との行き来（UTF-8。ISO-8859-1・US-ASCII だけ別扱い）
        func charsetName(_ vm: VM, _ o: VMObject?) throws -> String {
            guard let o = o else { return "UTF-8" }
            if let s = o as? VMString { return s.string.uppercased() }
            try vm.invokeVirtual(o, "name()Ljava/lang/String;")
            return ((vm.retR as? VMString)?.string ?? "UTF-8").uppercased()
        }
        func encode(_ vm: VM, _ s: [UInt16], _ cs: String) throws -> VMArray {
            var bytes: [UInt8]
            if cs == "ISO-8859-1" || cs == "US-ASCII" || cs == "ASCII" {
                bytes = s.map { $0 < (cs == "ISO-8859-1" ? 256 : 128) ? UInt8($0) : 63 }
            } else if cs == "UTF-16BE" || cs == "UTF-16" {
                bytes = (cs == "UTF-16" ? [0xfe, 0xff] : []) + s.flatMap { [UInt8($0 >> 8), UInt8($0 & 255)] }
            } else if cs == "UTF-16LE" {
                bytes = s.flatMap { [UInt8($0 & 255), UInt8($0 >> 8)] }
            } else {
                bytes = Array(String(decoding: s, as: UTF16.self).utf8)
            }
            let arr = try vm.newArray("[B", bytes.count)
            for (i, b) in bytes.enumerated() { arr.p[i] = Int64(Int8(bitPattern: b)) }
            return arr
        }
        func decode(_ vm: VM, _ arr: VMArray, _ off: Int, _ len: Int, _ cs: String) throws -> [UInt16] {
            guard off >= 0, len >= 0, off + len <= arr.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
            let bytes = arr.p[off..<(off + len)].map { UInt8(truncatingIfNeeded: $0) }
            if cs == "ISO-8859-1" || cs == "US-ASCII" || cs == "ASCII" { return bytes.map { UInt16($0) } }
            if cs.hasPrefix("UTF-16") {
                var o: [UInt16] = [], k = 0, le = cs == "UTF-16LE"
                if cs == "UTF-16", bytes.count >= 2 { if bytes[0] == 0xff && bytes[1] == 0xfe { le = true; k = 2 } else if bytes[0] == 0xfe && bytes[1] == 0xff { k = 2 } }
                while k + 1 < bytes.count { o.append(le ? UInt16(bytes[k]) | UInt16(bytes[k + 1]) << 8 : UInt16(bytes[k]) << 8 | UInt16(bytes[k + 1])); k += 2 }
                return o
            }
            return Array(String(decoding: bytes, as: UTF8.self).utf16)
        }
        n("getBytes", "()[B") { vm, a in vm.ret(try encode(vm, me(vm, a), "UTF-8")) }
        n("getBytes", "(\(S))[B") { vm, a in vm.ret(try encode(vm, me(vm, a), try charsetName(vm, vm.aR(a, 1)))) }
        n("getBytes", "(Ljava/nio/charset/Charset;)[B") { vm, a in vm.ret(try encode(vm, me(vm, a), try charsetName(vm, vm.aR(a, 1)))) }
        func setChars(_ vm: VM, _ a: Int, _ c: [UInt16]) { (vm.aR(a, 0) as! VMString).chars = VMString.exact(c) }
        n("<init>", "([B)V") { vm, a in let b = try vm.nn(vm.aR(a, 1)) as! VMArray; setChars(vm, a, try decode(vm, b, 0, b.count, "UTF-8")) }
        n("<init>", "([BII)V") { vm, a in
            let b = try vm.nn(vm.aR(a, 1)) as! VMArray; setChars(vm, a, try decode(vm, b, Int(vm.aI(a, 2)), Int(vm.aI(a, 3)), "UTF-8"))
        }
        n("<init>", "([B\(S))V") { vm, a in
            let b = try vm.nn(vm.aR(a, 1)) as! VMArray; setChars(vm, a, try decode(vm, b, 0, b.count, try charsetName(vm, vm.aR(a, 2))))
        }
        n("<init>", "([BII\(S))V") { vm, a in
            let b = try vm.nn(vm.aR(a, 1)) as! VMArray
            setChars(vm, a, try decode(vm, b, Int(vm.aI(a, 2)), Int(vm.aI(a, 3)), try charsetName(vm, vm.aR(a, 4))))
        }
        n("<init>", "([BLjava/nio/charset/Charset;)V") { vm, a in
            let b = try vm.nn(vm.aR(a, 1)) as! VMArray; setChars(vm, a, try decode(vm, b, 0, b.count, try charsetName(vm, vm.aR(a, 2))))
        }
        n("<init>", "([BIILjava/nio/charset/Charset;)V") { vm, a in
            let b = try vm.nn(vm.aR(a, 1)) as! VMArray
            setChars(vm, a, try decode(vm, b, Int(vm.aI(a, 2)), Int(vm.aI(a, 3)), try charsetName(vm, vm.aR(a, 4))))
        }
        n("<init>", "(Ljava/lang/StringBuilder;)V") { vm, a in setChars(vm, a, try vm.chars(vm.aR(a, 1))) }
        n("<init>", "(Ljava/lang/StringBuffer;)V") { vm, a in setChars(vm, a, try vm.chars(vm.aR(a, 1))) }
        n("<init>", "([III)V") { vm, a in
            let arr = try vm.nn(vm.aR(a, 1)) as! VMArray, off = Int(vm.aI(a, 2)), cnt = Int(vm.aI(a, 3))
            var s = ""
            for k in off..<(off + cnt) { if let u = UnicodeScalar(UInt32(truncatingIfNeeded: arr.p[k])) { s.unicodeScalars.append(u) } }
            setChars(vm, a, Array(s.utf16))
        }
        sn("valueOf", "([CII)\(S)") { vm, a in
            let arr = try vm.nn(vm.aR(a, 0)) as! VMArray, off = Int(vm.aI(a, 1)), cnt = Int(vm.aI(a, 2))
            guard off >= 0, cnt >= 0, off + cnt <= arr.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
            vm.ret(vm.str(arr.p[off..<(off + cnt)].map { UInt16(truncatingIfNeeded: $0) }))
        }
        sn("copyValueOf", "([C)\(S)") { vm, a in vm.ret(vm.str((try vm.nn(vm.aR(a, 0)) as! VMArray).p.map { UInt16(truncatingIfNeeded: $0) })) }
        sn("valueOf", "(\(CS))\(S)") { vm, a in vm.ret(try vm.toJavaString(vm.aR(a, 0))) }
        func fmtArgs(_ vm: VM, _ o: VMObject?) -> [VMObject?] { (o as? VMArray)?.r ?? [] }
        sn("format", "(\(S)[Ljava/lang/Object;)\(S)") { vm, a in vm.ret(try vm.javaFormat(try vm.nnS(vm.aR(a, 0)).string, fmtArgs(vm, vm.aR(a, 1)))) }
        sn("format", "(Ljava/util/Locale;\(S)[Ljava/lang/Object;)\(S)") { vm, a in vm.ret(try vm.javaFormat(try vm.nnS(vm.aR(a, 1)).string, fmtArgs(vm, vm.aR(a, 2)))) }
        n("formatted", "([Ljava/lang/Object;)\(S)") { vm, a in vm.ret(try vm.javaFormat((vm.aR(a, 0) as! VMString).string, fmtArgs(vm, vm.aR(a, 1)))) }

        // Character のコードポイント（文字列から読む）
        func cpAt(_ s: [UInt16], _ i: Int) -> Int32 {
            let h = s[i]
            if h >= 0xd800 && h < 0xdc00 && i + 1 < s.count, s[i + 1] >= 0xdc00 && s[i + 1] < 0xe000 {
                return Int32((Int(h) - 0xd800) << 10 + (Int(s[i + 1]) - 0xdc00) + 0x10000)
            }
            return Int32(h)
        }
        func cpBefore(_ s: [UInt16], _ i: Int) -> Int32 {
            let l = s[i - 1]
            if l >= 0xdc00 && l < 0xe000 && i >= 2, s[i - 2] >= 0xd800 && s[i - 2] < 0xdc00 {
                return Int32((Int(s[i - 2]) - 0xd800) << 10 + (Int(l) - 0xdc00) + 0x10000)
            }
            return Int32(l)
        }
        let CH = "Ljava/lang/Character;"
        // 文字の向き（双方向の種類。本物は ICU の u_charDirection）。表は使わず、文字の種類と範囲で決める
        func bidi(_ c: Int32) -> Int32 {
            guard let u = Unicode.Scalar(UInt32(max(0, c))) else { return -1 }
            let v = Int(c)
            switch v {
            case 0x0A, 0x0D, 0x1C...0x1E, 0x85, 0x2029: return 10          // B（段落の区切り）
            case 0x09, 0x0B, 0x1F: return 11                                 // S
            case 0x0C, 0x20, 0x2028: return 12                               // WS
            case 0x30...0x39, 0xB2, 0xB3, 0xB9, 0x6F0...0x6F9, 0xFF10...0xFF19: return 3   // EN
            case 0x2B, 0x2D, 0x207A, 0x207B, 0xFF0B, 0xFF0D: return 4       // ES
            case 0x23...0x25, 0xA2...0xA5, 0xB0, 0xB1, 0x20A0...0x20CF: return 5   // ET
            case 0x660...0x669, 0x66B, 0x66C: return 6                      // AN
            case 0x2C, 0x2E, 0x2F, 0x3A, 0xA0, 0x60C, 0x202F, 0x2044, 0xFF0C, 0xFF0E, 0xFF0F, 0xFF1A: return 7   // CS
            case 0x202A: return 14; case 0x202B: return 16; case 0x202C: return 18; case 0x202D: return 15; case 0x202E: return 17
            case 0x2066: return 19; case 0x2067: return 20; case 0x2068: return 21; case 0x2069: return 22
            case 0x200F: return 1; case 0x200E: return 0
            default: break
            }
            switch u.properties.generalCategory {
            case .nonspacingMark, .enclosingMark: return 8                  // NSM
            case .control, .format: return 9                                // BN
            case .spaceSeparator: return 12
            default: break
            }
            if (0x0590...0x05FF).contains(v) || (0x07C0...0x085F).contains(v) || (0xFB1D...0xFB4F).contains(v) || (0x10800...0x10FFF).contains(v) || (0x1E800...0x1EDFF).contains(v) { return 1 }   // R
            if (0x0600...0x07BF).contains(v) || (0x0860...0x08FF).contains(v) || (0xFB50...0xFDFF).contains(v) || (0xFE70...0xFEFF).contains(v) || (0x1EE00...0x1EEFF).contains(v) { return 2 }   // AL
            switch u.properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .spacingMark, .letterNumber, .decimalNumber, .privateUse: return 0
            case .unassigned: return 0
            default: return 13                                               // ON
            }
        }
        vm.addNative(CH, "getDirectionality", "(I)B", isStatic: true) { vm, a in vm.ret(bidi(vm.aI(a, 0))) }
        vm.addNative(CH, "getDirectionality", "(C)B", isStatic: true) { vm, a in vm.ret(bidi(vm.aI(a, 0) & 0xffff)) }
        vm.addNative(CH, "isMirrored", "(I)Z", isStatic: true) { vm, a in
            vm.ret(Unicode.Scalar(UInt32(max(0, vm.aI(a, 0))))?.properties.isBidiMirrored ?? false)
        }
        vm.addNative(CH, "isMirrored", "(C)Z", isStatic: true) { vm, a in
            vm.ret(Unicode.Scalar(UInt32(vm.aI(a, 0) & 0xffff))?.properties.isBidiMirrored ?? false)
        }
        vm.addNative(CH, "codePointAt", "(\(CS)I)I", isStatic: true) { vm, a in
            let s = try vm.chars(vm.aR(a, 0)), i = Int(vm.aI(a, 1))
            guard i >= 0 && i < s.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
            vm.ret(cpAt(s, i))
        }
        vm.addNative(CH, "codePointBefore", "(\(CS)I)I", isStatic: true) { vm, a in
            let s = try vm.chars(vm.aR(a, 0)), i = Int(vm.aI(a, 1))
            guard i >= 1 && i <= s.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
            vm.ret(cpBefore(s, i))
        }
        vm.addNative(CH, "codePointAt", "([CI)I", isStatic: true) { vm, a in
            let arr = try vm.nn(vm.aR(a, 0)) as! VMArray, i = Int(vm.aI(a, 1))
            guard i >= 0 && i < arr.count else { throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", nil) }
            vm.ret(cpAt(arr.p.map { UInt16(truncatingIfNeeded: $0) }, i))
        }
        n("codePointBefore", "(I)I") { vm, a in
            let s = me(vm, a), i = Int(vm.aI(a, 1))
            guard i >= 1 && i <= s.count else { throw try vm.makeThrow("Ljava/lang/StringIndexOutOfBoundsException;", nil) }
            vm.ret(cpBefore(s, i))
        }
        n("codePointCount", "(II)I") { vm, a in
            let s = me(vm, a), b = Int(vm.aI(a, 1)), e = Int(vm.aI(a, 2))
            guard b >= 0, e <= s.count, b <= e else { throw try vm.makeThrow("Ljava/lang/IndexOutOfBoundsException;", nil) }
            var c = 0, i = b
            while i < e { c += 1; i += (cpAt(s, i) >= 0x10000 && i + 1 < e) ? 2 : 1 }
            vm.ret(Int32(c))
        }

        // printf
        for name in ["printf", "format"] {
            vm.addNative("Ljava/io/PrintStream;", name, "(\(S)[Ljava/lang/Object;)Ljava/io/PrintStream;") { vm, a in
                vm.output(try vm.javaFormat(try vm.nnS(vm.aR(a, 1)).string, fmtArgs(vm, vm.aR(a, 2)))); vm.ret(vm.aR(a, 0))
            }
            vm.addNative("Ljava/io/PrintStream;", name, "(Ljava/util/Locale;\(S)[Ljava/lang/Object;)Ljava/io/PrintStream;") { vm, a in
                vm.output(try vm.javaFormat(try vm.nnS(vm.aR(a, 2)).string, fmtArgs(vm, vm.aR(a, 3)))); vm.ret(vm.aR(a, 0))
            }
        }

        // --- java.util.regex ---
        vm.defineClass("Ljava/util/regex/PatternSyntaxException;", super: "Ljava/lang/IllegalArgumentException;")
        vm.defineInterface("Ljava/util/regex/MatchResult;")
        let P = "Ljava/util/regex/Pattern;", M = "Ljava/util/regex/Matcher;"
        let pc = vm.defineClass(P, interfaces: ["Ljava/io/Serializable;"]) { b in
            func make(_ vm: VM, _ src: [UInt16], _ flags: Int32) throws -> VMPattern {
                let p = VMPattern(cls: try vm.findClass(P))
                var s = src
                if flags & 16 != 0 { s = Array("\\Q".utf16) + src + Array("\\E".utf16) }
                p.regex = try vm.compile(s, flags); p.source = src; p.flags = flags
                return p
            }
            b.staticMethod("compile", "(\(S))\(P)") { vm, a in vm.ret(try make(vm, try vm.chars(vm.aR(a, 0)), 0)) }
            b.staticMethod("compile", "(\(S)I)\(P)") { vm, a in vm.ret(try make(vm, try vm.chars(vm.aR(a, 0)), vm.aI(a, 1))) }
            b.staticMethod("matches", "(\(S)\(CS))Z") { vm, a in
                vm.ret(try vm.compile(try vm.chars(vm.aR(a, 0))).matchAt(try vm.chars(vm.aR(a, 1)), 0, full: true) != nil)
            }
            b.staticMethod("quote", "(\(S))\(S)") { vm, a in vm.ret(vm.str(Array("\\Q".utf16) + (try vm.chars(vm.aR(a, 0))) + Array("\\E".utf16))) }
            b.method("pattern", "()\(S)") { vm, a in vm.ret(vm.str((vm.aR(a, 0) as! VMPattern).source)) }
            b.method("toString", "()\(S)") { vm, a in vm.ret(vm.str((vm.aR(a, 0) as! VMPattern).source)) }
            b.method("flags", "()I") { vm, a in vm.ret((vm.aR(a, 0) as! VMPattern).flags) }
            b.method("split", "(\(CS))[\(S)") { vm, a in
                vm.ret(try vm.stringArray((vm.aR(a, 0) as! VMPattern).regex.split(try vm.chars(vm.aR(a, 1)), limit: 0)))
            }
            b.method("split", "(\(CS)I)[\(S)") { vm, a in
                vm.ret(try vm.stringArray((vm.aR(a, 0) as! VMPattern).regex.split(try vm.chars(vm.aR(a, 1)), limit: Int(vm.aI(a, 2)))))
            }
            b.method("matcher", "(\(CS))\(M)") { vm, a in
                let m = VMMatcher(cls: try vm.findClass(M))
                m.pattern = (vm.aR(a, 0) as! VMPattern); m.input = try vm.chars(vm.aR(a, 1))
                vm.ret(m)
            }
        }
        _ = pc
        vm.defineClass(M, interfaces: ["Ljava/util/regex/MatchResult;"]) { b in
            func me(_ vm: VM, _ a: Int) -> VMMatcher { vm.aR(a, 0) as! VMMatcher }
            func caps(_ vm: VM, _ m: VMMatcher) throws -> [Int] {
                guard let c = m.caps else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "No match found") }
                return c
            }
            func grp(_ vm: VM, _ m: VMMatcher, _ g: Int) throws -> Int {
                guard g >= 0 && g <= m.pattern.regex.groupCount else { throw try vm.makeThrow("Ljava/lang/IndexOutOfBoundsException;", "No group \(g)") }
                return g
            }
            b.method("matches", "()Z") { vm, a in
                let m = me(vm, a); m.hit = false; m.caps = m.pattern.regex.matchAt(m.input, m.regionStart, full: true, base: m.regionStart, hit: &m.hit)
                if let c = m.caps { m.from = c[1] }
                vm.ret(m.caps != nil)
            }
            b.method("lookingAt", "()Z") { vm, a in
                let m = me(vm, a); m.hit = false; m.caps = m.pattern.regex.matchAt(m.input, m.regionStart, full: false, base: m.regionStart, hit: &m.hit)
                if let c = m.caps { m.from = c[1] }
                vm.ret(m.caps != nil)
            }
            b.method("find", "()Z") { vm, a in
                let m = me(vm, a)
                m.hit = false
                guard m.from <= m.input.count else { m.caps = nil; m.hit = true; vm.ret(false); return }
                guard let c = m.pattern.regex.find(m.input, from: m.from, base: m.regionStart, hit: &m.hit) else { m.caps = nil; m.from = m.input.count + 1; vm.ret(false); return }
                m.caps = c; m.from = c[1] == c[0] ? c[1] + 1 : c[1]
                vm.ret(true)
            }
            b.method("find", "(I)Z") { vm, a in
                let m = me(vm, a), st = Int(vm.aI(a, 1))
                guard st >= 0 && st <= m.input.count else { throw try vm.makeThrow("Ljava/lang/IndexOutOfBoundsException;", "Illegal start index") }
                if let f = m.full { m.input = f; m.full = nil }; m.regionStart = 0; m.hit = false
                guard let c = m.pattern.regex.find(m.input, from: st, hit: &m.hit) else { m.caps = nil; vm.ret(false); return }
                m.caps = c; m.from = c[1] == c[0] ? c[1] + 1 : c[1]
                vm.ret(true)
            }
            b.method("group", "()\(S)") { vm, a in let m = me(vm, a), c = try caps(vm, m); vm.ret(vm.str(Array(m.input[c[0]..<c[1]]))) }
            b.method("group", "(I)\(S)") { vm, a in
                let m = me(vm, a), c = try caps(vm, m), g = try grp(vm, m, Int(vm.aI(a, 1)))
                vm.ret(c[g * 2] < 0 ? nil : vm.str(Array(m.input[c[g * 2]..<c[g * 2 + 1]])))
            }
            b.method("group", "(\(S))\(S)") { vm, a in
                let m = me(vm, a), c = try caps(vm, m)
                guard let g = m.pattern.regex.names[try vm.nnS(vm.aR(a, 1)).string] else {
                    throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "No group with name")
                }
                vm.ret(c[g * 2] < 0 ? nil : vm.str(Array(m.input[c[g * 2]..<c[g * 2 + 1]])))
            }
            b.method("groupCount", "()I") { vm, a in vm.ret(Int32(me(vm, a).pattern.regex.groupCount)) }
            b.method("start", "()I") { vm, a in vm.ret(Int32(try caps(vm, me(vm, a))[0])) }
            b.method("end", "()I") { vm, a in vm.ret(Int32(try caps(vm, me(vm, a))[1])) }
            b.method("start", "(I)I") { vm, a in let m = me(vm, a); vm.ret(Int32(try caps(vm, m)[try grp(vm, m, Int(vm.aI(a, 1))) * 2])) }
            b.method("end", "(I)I") { vm, a in let m = me(vm, a); vm.ret(Int32(try caps(vm, m)[try grp(vm, m, Int(vm.aI(a, 1))) * 2 + 1])) }
            b.method("hitEnd", "()Z") { vm, a in let m = me(vm, a); vm.ret(m.hit) }
            b.method("reset", "()\(M)") { vm, a in
                let m = me(vm, a); if let f = m.full { m.input = f; m.full = nil }; m.regionStart = 0; m.caps = nil; m.from = 0; m.appendPos = 0; m.hit = false; vm.ret(m)
            }
            // region: 終わりは文字を切って、始まりは regionStart で（添字は元のまま）
            b.method("region", "(II)\(M)") { vm, a in
                let m = me(vm, a), st = Int(vm.aI(a, 1)), en = Int(vm.aI(a, 2))
                let f = m.full ?? m.input
                guard st >= 0, st <= en, en <= f.count else { throw try vm.makeThrow("Ljava/lang/IndexOutOfBoundsException;", "region") }
                m.full = f; m.input = Array(f[0..<en]); m.regionStart = st; m.from = st; m.caps = nil; m.appendPos = 0
                vm.ret(m)
            }
            b.method("regionStart", "()I") { vm, a in vm.ret(Int32(me(vm, a).regionStart)) }
            b.method("regionEnd", "()I") { vm, a in vm.ret(Int32(me(vm, a).input.count)) }
            b.method("useAnchoringBounds", "(Z)\(M)") { vm, a in vm.ret(me(vm, a)) }
            b.method("useTransparentBounds", "(Z)\(M)") { vm, a in vm.ret(me(vm, a)) }
            b.method("hasAnchoringBounds", "()Z") { vm, _ in vm.ret(true) }
            b.method("hasTransparentBounds", "()Z") { vm, _ in vm.ret(false) }
            b.method("requireEnd", "()Z") { vm, _ in vm.ret(false) }
            b.method("reset", "(\(CS))\(M)") { vm, a in
                let m = me(vm, a); m.input = try vm.chars(vm.aR(a, 1)); m.full = nil; m.regionStart = 0; m.caps = nil; m.from = 0; m.appendPos = 0; vm.ret(m)
            }
            b.method("pattern", "()\(P)") { vm, a in vm.ret(me(vm, a).pattern) }
            b.method("replaceAll", "(\(S))\(S)") { vm, a in
                let m = me(vm, a); vm.ret(vm.str(try m.pattern.regex.replace(m.input, try vm.chars(vm.aR(a, 1)), all: true)))
            }
            b.method("replaceFirst", "(\(S))\(S)") { vm, a in
                let m = me(vm, a); vm.ret(vm.str(try m.pattern.regex.replace(m.input, try vm.chars(vm.aR(a, 1)), all: false)))
            }
            // appendReplacement・appendTail（StringBuilder と StringBuffer の両方。返すのは渡された物）
            for sb in ["Ljava/lang/StringBuilder;", "Ljava/lang/StringBuffer;"] {
                b.method("appendReplacement", "(\(sb)\(S))\(M)") { vm, a in
                    let m = me(vm, a), c = try caps(vm, m)
                    let text = Array(m.input[min(m.appendPos, c[0])..<c[0]]) + (try m.pattern.regex.expand(try vm.chars(vm.aR(a, 2)), m.input, c))
                    try vm.invokeVirtual(try vm.nn(vm.aR(a, 1)), "append(Ljava/lang/CharSequence;)\(sb)", args: [.ref(vm.str(text))])
                    m.appendPos = c[1]
                    vm.ret(m)
                }
                b.method("appendTail", "(\(sb))\(sb)") { vm, a in
                    let m = me(vm, a), out = try vm.nn(vm.aR(a, 1))
                    try vm.invokeVirtual(out, "append(Ljava/lang/CharSequence;)\(sb)", args: [.ref(vm.str(Array(m.input[min(m.appendPos, m.input.count)...])))])
                    vm.ret(out)
                }
            }
            b.method("toMatchResult", "()Ljava/util/regex/MatchResult;") { vm, a in
                let m = me(vm, a), r = VMMatcher(cls: m.cls)
                r.pattern = m.pattern; r.input = m.input; r.caps = m.caps; r.from = m.from
                r.regionStart = m.regionStart; r.full = m.full; r.appendPos = m.appendPos
                vm.ret(r)
            }
            b.staticMethod("quoteReplacement", "(\(S))\(S)") { vm, a in
                var o: [UInt16] = []
                for c in try vm.chars(vm.aR(a, 0)) { if c == 92 || c == 36 { o.append(92) }; o.append(c) }
                vm.ret(vm.str(o))
            }
        }
    }
}
