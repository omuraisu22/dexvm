// Regex.swift — 小さな正規表現（regex）のしくみ。String.split・replaceAll・matches、java.util.regex の中身
//
// 本物の Android は ICU（C++ の大きな部品）で正規表現を動かす。ここでは Swift で小さく作る。
// 「後戻り（バックトラック）」方式: うまくいかなかったら 1 つ前の分かれ道に戻って別の道を試す。
// 使えるもの（java.util.regex・ICU と同じ書き方）:
//   文字・. ・[a-z] [^…] [a[b]] [a-z&&[^aeiou]] [a-z&&def]・\d \w \s \h \v \R \X（と大文字）・\b \B \A \z \Z \G・^ $
//   \p{L} \p{Lu} \p{IsLatin} \p{InGreek} \p{script=Han} \p{Alpha} \p{javaLowerCase} など（と \P）
//   \x41 \x{1F600} A \0101 \cA \t \n \r \f \a \e・\Q…\E・\1 \k<名前>
//   * + ? {n,m}（後ろに ? で控えめ、+ で取りこみ）・( ) (?: ) (?<名前> ) (?= ) (?! ) (?<= ) (?<! ) (?> )・|
//   (?i) (?m) (?s) (?x) (?u) (?U) (?d) と (?i: …)
// Android（ICU）と同じく、\w \d \s \b と大文字小文字を無視するのは Unicode の文字にも効く。
// 絵文字のような 2 つの UTF-16 でできた文字は、. や [^…] で 1 文字として扱う。

final class Regex {
    indirect enum Node {
        case char(UInt16)
        case any                         // .（改行以外）
        case set([(UInt16, UInt16)], Bool) // 範囲の並び、true = 反対（[^…]）
        case cls(CharClass)              // Unicode の性質や 2 つの UTF-16 でできた文字を使う集まり
        case start, end, wordB, notWordB
        case lineStart, lineEnd, endStrict  // (?m) の ^ $、\z
        case gAnchor                     // \G
        case group(Node, Int)            // -1 = 番号なし
        case look(Node, Bool)            // 先読み、true = 否定
        case behind(Node, Bool, Int, Int) // 後読み、true = 否定・いちばん短い長さ・いちばん長い長さ
        case atomic(Node)                // (?>…)・X*+ など: 一度合ったら後戻りしない
        case seq([Node])
        case alt([Node])
        case rep(Node, Int, Int, Bool)   // 最小・最大（-1 = いくらでも）・欲張り
        case backref(Int)
    }

    struct BadPattern: Error { let message: String }

    let root: Node
    let groupCount: Int
    var names: [String: Int] = [:]
    var ignoreCase: Bool

    /// 合う長さの範囲（UTF-16 の数で、いちばん短い・いちばん長い。nil = 上限なし）
    static func widths(_ n: Node) -> (Int, Int?) {
        switch n {
        case .char: return (1, 1)
        case .any, .set, .cls: return (1, 2)
        case .start, .end, .wordB, .notWordB, .lineStart, .lineEnd, .endStrict, .gAnchor, .look, .behind: return (0, 0)
        case .group(let x, _), .atomic(let x): return widths(x)
        case .seq(let xs):
            var a = 0, b: Int? = 0
            for x in xs { let (p, q) = widths(x); a += p; if let bb = b, let q { b = bb + q } else { b = nil } }
            return (a, b)
        case .alt(let xs):
            var a = Int.max, b: Int? = 0
            for x in xs { let (p, q) = widths(x); a = Swift.min(a, p); if let bb = b, let q { b = Swift.max(bb, q) } else { b = nil } }
            return (xs.isEmpty ? 0 : a, b)
        case .rep(let x, let mn, let mx, _):
            let (p, q) = widths(x)
            if mx < 0 { return (p * mn, q == 0 ? 0 : nil) }
            if let q { return (p * mn, q * mx) }
            return (p * mn, nil)
        case .backref: return (0, nil)
        }
    }

    // MARK: 読み取り（パターン → Node）

    init(_ pattern: [UInt16], flags: Int32 = 0) throws {
        var p = Parser(s: pattern, ignoreCase: flags & 2 != 0)
        p.multiline = flags & 8 != 0; p.dotAll = flags & 32 != 0; p.comments = flags & 4 != 0
        let n = try p.parseAlt()
        if p.i < p.s.count { throw BadPattern(message: "Unmatched closing ')' near index \(p.i - 1)") }
        root = n; groupCount = p.groups; names = p.names; ignoreCase = p.ignoreCase
        _ = program   // 命令列はここで作っておく（あとで別のスレッドから同時に作らないように）
    }

    struct Parser {
        let s: [UInt16]
        var i = 0
        var groups = 0
        var names: [String: Int] = [:]
        var ignoreCase: Bool
        var multiline = false, dotAll = false, comments = false

        init(s: [UInt16], ignoreCase: Bool) { self.s = s; self.ignoreCase = ignoreCase }

        func peek(_ k: Int = 0) -> UInt16? { i + k < s.count ? s[i + k] : nil }
        func isC(_ c: UInt16?, _ ch: Character) -> Bool { c == ch.utf16.first! }

        /// (?x) の時: 空白と # から行の終わりまでを飛ばす
        mutating func skipSpace() {
            guard comments else { return }
            while let c = peek() {
                if c == 32 || (c >= 9 && c <= 13) { i += 1; continue }
                if c == 35 { while let d = peek(), d != 10 { i += 1 }; continue }
                break
            }
        }

        mutating func parseAlt() throws -> Node {
            var alts = [try parseSeq()]
            while isC(peek(), "|") { i += 1; alts.append(try parseSeq()) }
            return alts.count == 1 ? alts[0] : .alt(alts)
        }

        mutating func parseSeq() throws -> Node {
            var items: [Node] = []
            while true {
                skipSpace()
                guard let c = peek(), !isC(c, "|"), !isC(c, ")") else { break }
                // \Q…\E は文字そのまま
                var atom: Node
                if isC(c, "\\"), isC(peek(1), "Q") {
                    i += 2
                    var lits: [Node] = []
                    while i < s.count {
                        if isC(s[i], "\\"), isC(peek(1), "E") { i += 2; break }
                        lits.append(lit(s[i])); i += 1
                    }
                    // 後ろの量（\Qab\E+ の +）は最後の 1 文字に効く
                    guard let last = lits.popLast() else { continue }
                    items += lits
                    atom = last
                } else {
                    atom = try parseAtom()
                }
                // 量（* + ? {n,m}）
                while true {
                    skipSpace()
                    guard let q = peek() else { break }
                    var mn = 0, mx = -1
                    if isC(q, "*") { i += 1 }
                    else if isC(q, "+") { mn = 1; i += 1 }
                    else if isC(q, "?") { mx = 1; i += 1 }
                    else if isC(q, "{") {
                        guard let (a, b, len) = braces() else { throw BadPattern(message: "Illegal repetition near index \(i)") }
                        if b >= 0 && b < a { throw BadPattern(message: "Illegal repetition range near index \(i)") }
                        mn = a; mx = b; i += len
                    }
                    else { break }
                    var greedy = true
                    var possessive = false
                    if isC(peek(), "?") { greedy = false; i += 1 } else if isC(peek(), "+") { possessive = true; i += 1 }
                    atom = .rep(atom, mn, mx, greedy)
                    if possessive { atom = .atomic(atom) }
                }
                items.append(atom)
            }
            return items.count == 1 ? items[0] : .seq(items)
        }

        /// {n} {n,} {n,m} を読む（読めなければ nil = ただの文字）
        func braces() -> (Int, Int, Int)? {
            var j = i + 1, a = 0, b = -1, digits = 0
            while j < s.count, s[j] >= 48, s[j] <= 57 { a = a * 10 + Int(s[j] - 48); j += 1; digits += 1 }
            if digits == 0 { return nil }
            if j < s.count, isC(s[j], "}") { return (a, a, j + 1 - i) }
            guard j < s.count, isC(s[j], ",") else { return nil }
            j += 1
            var d2 = 0, bb = 0
            while j < s.count, s[j] >= 48, s[j] <= 57 { bb = bb * 10 + Int(s[j] - 48); j += 1; d2 += 1 }
            if d2 > 0 { b = bb }
            guard j < s.count, isC(s[j], "}") else { return nil }
            return (a, b, j + 1 - i)
        }

        mutating func parseAtom() throws -> Node {
            let c = s[i]
            if isC(c, "(") {
                let open = i
                i += 1
                var capture = true, look: Bool? = nil, atomic = false, behind: Bool? = nil
                var name: String? = nil
                // 組の中で (?i) などを変えても、組を出たら元に戻す
                let saved = (ignoreCase, multiline, dotAll, comments)
                if isC(peek(), "?") {
                    i += 1
                    if isC(peek(), ":") { capture = false; i += 1 }
                    else if isC(peek(), "=") { capture = false; look = false; i += 1 }
                    else if isC(peek(), "!") { capture = false; look = true; i += 1 }
                    else if isC(peek(), ">") { capture = false; atomic = true; i += 1 }
                    else if isC(peek(), "<"), isC(peek(1), "=") { capture = false; behind = false; i += 2 }
                    else if isC(peek(), "<"), isC(peek(1), "!") { capture = false; behind = true; i += 2 }
                    else if isC(peek(), "<") {
                        i += 1
                        var n: [UInt16] = []
                        while let d = peek(), !isC(d, ">") { n.append(d); i += 1 }
                        guard isC(peek(), ">"), !n.isEmpty else { throw BadPattern(message: "named capturing group is missing trailing '>' near index \(i)") }
                        i += 1
                        name = String(decoding: n, as: UTF16.self)
                        if names[name!] != nil { throw BadPattern(message: "Named capturing group <\(name!)> is already defined near index \(i)") }
                    } else {
                        // (?i) (?-i) (?x) などの印。(?i:…) はその組の中だけ
                        var on = true
                        while let d = peek(), !isC(d, ")"), !isC(d, ":") {
                            if isC(d, "-") { on = false }
                            else if isC(d, "i") { ignoreCase = on }
                            else if isC(d, "s") { dotAll = on }
                            else if isC(d, "m") { multiline = on }
                            else if isC(d, "x") { comments = on }
                            else if isC(d, "u") || isC(d, "U") || isC(d, "d") || isC(d, "c") {}
                            else { throw BadPattern(message: "Unknown inline modifier near index \(i)") }
                            i += 1
                        }
                        guard let e = peek() else { throw BadPattern(message: "Unclosed group near index \(i)") }
                        if isC(e, ")") { i += 1; return .seq([]) }
                        i += 1; capture = false
                    }
                }
                var idx = -1
                if capture { groups += 1; idx = groups; if let n = name { names[n] = idx } }
                let inner = try parseAlt()
                guard isC(peek(), ")") else { throw BadPattern(message: "Unclosed group near index \(s.count)") }
                i += 1
                (ignoreCase, multiline, dotAll, comments) = saved
                if let neg = look { return .look(inner, neg) }
                if let neg = behind {
                    // Java・ICU と同じく、後読みの中は長さに上限がないといけない
                    let (mn, mx) = Regex.widths(inner)
                    guard let mx else { throw BadPattern(message: "Look-behind group does not have an obvious maximum length near index \(open)") }
                    return .behind(inner, neg, mn, mx)
                }
                if atomic { return .atomic(inner) }
                return .group(inner, idx)
            }
            if isC(c, "[") { return try parseSet() }
            i += 1
            if isC(c, ".") { return dotAll ? .cls(CharClass.all) : .any }
            if isC(c, "^") { return multiline ? .lineStart : .start }
            if isC(c, "$") { return multiline ? .lineEnd : .end }
            if isC(c, "\\") { return try escapeNode() }
            if isC(c, "*") || isC(c, "+") || isC(c, "?") { throw BadPattern(message: "Dangling meta character '\(Character(UnicodeScalar(c)!))' near index \(i - 1)") }
            // 2 つの UTF-16 でできた文字は 1 つの塊にする（後ろの量が文字全体に効くように）
            if Regex.isHigh(c), let d = peek(), Regex.isLow(d) { i += 1; return .seq([.char(c), .char(d)]) }
            return lit(c)
        }

        func lit(_ c: UInt16) -> Node {
            if ignoreCase {
                let lo = Regex.lower16(c), up = Regex.upper16(c)
                if lo != c || up != c {
                    var r: [(UInt16, UInt16)] = [(c, c)]
                    if lo != c { r.append((lo, lo)) }
                    if up != c { r.append((up, up)) }
                    if let t = Regex.title16(c), t != c, t != up { r.append((t, t)) }
                    return .set(r, false)
                }
            }
            return .char(c)
        }

        func litCP(_ cp: UInt32) -> Node {
            if cp <= 0xffff { return lit(UInt16(cp)) }
            let v = cp - 0x10000
            return .seq([.char(UInt16(0xd800 + (v >> 10))), .char(UInt16(0xdc00 + (v & 0x3ff)))])
        }

        /// 集まりの外の \ の後ろ
        mutating func escapeNode() throws -> Node {
            guard let c = peek() else { throw BadPattern(message: "Unexpected internal error near index \(i)") }
            switch Character(UnicodeScalar(c) ?? "?") {
            case "b": i += 1; return .wordB
            case "B": i += 1; return .notWordB
            case "A": i += 1; return .start
            case "z": i += 1; return .endStrict
            case "Z": i += 1; return .end
            case "G": i += 1; return .gAnchor
            case "R":
                i += 1
                return .atomic(.alt([.seq([.char(13), .char(10)]), .set([(10, 13), (0x85, 0x85), (0x2028, 0x2029)], false)]))
            case "X":
                // 書記素（見た目の 1 文字）のおおよそ: 改行の組 or 印でない文字 + 印（組み合わせる記号）
                i += 1
                let mark = CharClass(props: [.gc(["Mn", "Mc", "Me"]), .joiner])
                return .atomic(.alt([.seq([.char(13), .char(10)]), .seq([.cls(CharClass.all), .rep(.cls(mark), 0, -1, true)])]))
            case "k":
                i += 1
                guard isC(peek(), "<") else { throw BadPattern(message: "\\k is not followed by '<' for named capturing group near index \(i)") }
                i += 1
                var n: [UInt16] = []
                while let d = peek(), !isC(d, ">") { n.append(d); i += 1 }
                i += 1
                let name = String(decoding: n, as: UTF16.self)
                guard let g = names[name] else { throw BadPattern(message: "named capturing group <\(name)> does not exist near index \(i)") }
                return .backref(g)
            case "1"..."9":
                // 後ろ参照（あるだけの桁を読む。組がその数より少なければ短くする）
                var g = Int(c - 48); i += 1
                while let d = peek(), d >= 48, d <= 57, g * 10 + Int(d - 48) <= groups { g = g * 10 + Int(d - 48); i += 1 }
                return .backref(g)
            default:
                let e = try parseEscape(inSet: false)
                switch e {
                case .cp(let v): return litCP(v)
                case .cls(let k): return k.simple(ignoreCase: ignoreCase).map { .set($0, k.neg) } ?? .cls(k.withCase(ignoreCase))
                }
            }
        }

        enum Esc { case cp(UInt32); case cls(CharClass) }

        /// \ の後ろ（集まりの中と外の両方で使う形）。i は \ の次
        mutating func parseEscape(inSet: Bool) throws -> Esc {
            guard let c = peek() else { throw BadPattern(message: "Unexpected internal error near index \(i)") }
            i += 1
            switch Character(UnicodeScalar(c) ?? "?") {
            case "d": return .cls(CharClass.digit)
            case "D": return .cls(CharClass.digit.negated)
            case "w": return .cls(CharClass.word)
            case "W": return .cls(CharClass.word.negated)
            case "s": return .cls(CharClass.space)
            case "S": return .cls(CharClass.space.negated)
            case "h": return .cls(CharClass.hspace)
            case "H": return .cls(CharClass.hspace.negated)
            case "v": return .cls(CharClass.vspace)
            case "V": return .cls(CharClass.vspace.negated)
            case "p", "P":
                let neg = c == 80
                var name: [UInt16] = []
                if isC(peek(), "{") {
                    i += 1
                    while let d = peek(), !isC(d, "}") { name.append(d); i += 1 }
                    guard isC(peek(), "}") else { throw BadPattern(message: "Unclosed character family near index \(i)") }
                    i += 1
                } else if let d = peek() { name = [d]; i += 1 }
                let nm = String(decoding: name, as: UTF16.self)
                guard let k = CharClass.property(nm) else { throw BadPattern(message: "Unknown character property name {\(nm)} near index \(i)") }
                return .cls(neg ? k.negated : k)
            case "n": return .cp(10)
            case "t": return .cp(9)
            case "r": return .cp(13)
            case "f": return .cp(12)
            case "a": return .cp(7)
            case "e": return .cp(27)
            case "c":
                guard let d = peek() else { throw BadPattern(message: "Illegal control escape sequence near index \(i)") }
                i += 1
                return .cp(UInt32(d ^ 64))
            case "0":
                // 8 進数: \0n \0nn \0mnn（m は 0〜3）
                var v: UInt32 = 0, k = 0
                while k < 3, let d = peek(), d >= 48, d <= 55 {
                    let nv = v * 8 + UInt32(d - 48)
                    if nv > 0o377 { break }
                    v = nv; i += 1; k += 1
                }
                guard k > 0 else { throw BadPattern(message: "Illegal octal escape sequence near index \(i)") }
                return .cp(v)
            case "x":
                var v: UInt32 = 0
                if isC(peek(), "{") {
                    i += 1
                    var k = 0
                    while let h = peek(), let d = Regex.hex(h) { v = v * 16 + d; i += 1; k += 1; if v > 0x10ffff { break } }
                    guard k > 0, isC(peek(), "}"), v <= 0x10ffff else { throw BadPattern(message: "Illegal hexadecimal escape sequence near index \(i)") }
                    i += 1
                    return .cp(v)
                }
                for _ in 0..<2 {
                    guard let h = peek(), let d = Regex.hex(h) else { throw BadPattern(message: "Illegal hexadecimal escape sequence near index \(i)") }
                    v = v * 16 + d; i += 1
                }
                return .cp(v)
            case "u":
                var v: UInt32 = 0
                for _ in 0..<4 {
                    guard let h = peek(), let d = Regex.hex(h) else { throw BadPattern(message: "Illegal Unicode escape sequence near index \(i)") }
                    v = v * 16 + d; i += 1
                }
                // 😀 のような組は 1 文字にする
                if Regex.isHigh(UInt16(v)), isC(peek(), "\\"), isC(peek(1), "u") {
                    var w: UInt32 = 0, ok = true
                    for k in 0..<4 { guard let h = peek(2 + k), let d = Regex.hex(h) else { ok = false; break }; w = w * 16 + d }
                    if ok, Regex.isLow(UInt16(w)) { i += 6; return .cp(0x10000 + ((v - 0xd800) << 10) + (w - 0xdc00)) }
                }
                return .cp(v)
            case "N":
                throw BadPattern(message: "\\N is not supported near index \(i)")
            default:
                // 英字の \ は決まった意味のあるものだけ（Java と同じく、知らないものは間違い）
                if (c >= 65 && c <= 90) || (c >= 97 && c <= 122) { throw BadPattern(message: "Illegal/unsupported escape sequence near index \(i - 1)") }
                if Regex.isHigh(c), let d = peek(), Regex.isLow(d) { i += 1; return .cp(0x10000 + ((UInt32(c) - 0xd800) << 10) + (UInt32(d) - 0xdc00)) }
                return .cp(UInt32(c))
            }
        }

        /// 集まりの中の 1 文字（2 つの UTF-16 でできた文字は 1 つにまとめる）
        mutating func setChar() -> UInt32 {
            let c = s[i]; i += 1
            if Regex.isHigh(c), let d = peek(), Regex.isLow(d) { i += 1; return 0x10000 + ((UInt32(c) - 0xd800) << 10) + (UInt32(d) - 0xdc00) }
            return UInt32(c)
        }

        mutating func skipSetSpace() {
            guard comments else { return }
            while let c = peek(), c == 32 || (c >= 9 && c <= 13) { i += 1 }
        }

        /// [ … ]。中に [ ] を入れる（足し算）・&& で掛け算（両方にある文字）
        mutating func parseSetClass() throws -> CharClass {
            i += 1  // [
            var neg = false
            if isC(peek(), "^") { neg = true; i += 1 }
            var operands: [CharClass] = []
            var cur = CharClass()
            var first = true
            while true {
                skipSetSpace()
                guard let c = peek() else { throw BadPattern(message: "Unclosed character class near index \(s.count - 1)") }
                if isC(c, "]") && !first { break }
                first = false
                if isC(c, "&"), isC(peek(1), "&") {
                    i += 2
                    operands.append(cur); cur = CharClass()
                    continue
                }
                var lo: UInt32
                if isC(c, "\\") {
                    if isC(peek(1), "Q") {
                        i += 2
                        while i < s.count {
                            if isC(s[i], "\\"), isC(peek(1), "E") { i += 2; break }
                            let v = setChar(); cur.ranges.append((v, v))
                        }
                        continue
                    }
                    i += 1
                    switch try parseEscape(inSet: true) {
                    case .cp(let v): lo = v
                    case .cls(let k): cur.subs.append(k); continue
                    }
                } else if isC(c, "[") {
                    cur.subs.append(try parseSetClass())
                    continue
                } else { lo = setChar() }
                skipSetSpace()
                if isC(peek(), "-"), let nx = peek(1), !isC(nx, "]"), !isC(nx, "[") {
                    i += 1
                    skipSetSpace()
                    var hi: UInt32
                    if isC(peek(), "\\") {
                        i += 1
                        guard case .cp(let v) = try parseEscape(inSet: true) else { throw BadPattern(message: "Illegal character range near index \(i)") }
                        hi = v
                    } else { hi = setChar() }
                    guard hi >= lo else { throw BadPattern(message: "Illegal character range near index \(i - 1)") }
                    cur.ranges.append((lo, hi))
                } else {
                    cur.ranges.append((lo, lo))
                }
            }
            i += 1  // ]
            var k: CharClass
            if operands.isEmpty { k = cur }
            else { operands.append(cur); k = CharClass(); k.inters = operands.filter { !$0.isEmpty } }
            k.neg = neg
            return k
        }

        mutating func parseSet() throws -> Node {
            let k = try parseSetClass()
            if let r = k.simple(ignoreCase: ignoreCase) { return .set(r, k.neg) }
            return .cls(k.withCase(ignoreCase))
        }
    }

    // MARK: 文字の集まり（Unicode の性質・2 つの UTF-16 でできた文字・足し算と掛け算）

    enum Prop {
        case gc(Set<String>)           // 一般カテゴリ（Lu・Nd など）
        case alphabetic, lowercase, uppercase, whitespace, emoji, emojiPres, ideographic, hexDigit, dash, math
        case titlecase, defined, assigned, joiner, mirrored
        case word, digit                // ICU の \w \d
        case posix(String)              // \p{Alpha} など
        case java(String)               // \p{javaLowerCase} など
        case ranges([(UInt32, UInt32)]) // ブロック（\p{InGreek}）・文字体系（\p{IsHan}）のおおよその範囲
    }

    final class CharClass {
        var ranges: [(UInt32, UInt32)] = []
        var props: [Prop] = []
        var subs: [CharClass] = []      // 足し算
        var inters: [CharClass] = []    // 掛け算（全部にあること）
        var neg = false
        var fold = false                // 大文字小文字を無視する
        private var asciiTable: [Bool]? = nil

        init() {}
        init(props: [Prop]) { self.props = props }
        init(ranges: [(UInt32, UInt32)]) { self.ranges = ranges }

        var isEmpty: Bool { ranges.isEmpty && props.isEmpty && subs.isEmpty && inters.isEmpty && !neg }

        var negated: CharClass {
            let k = CharClass(); k.subs = [self]; k.neg = true; return k
        }

        static let all: CharClass = { let k = CharClass(); k.ranges = [(0, 0x10ffff)]; return k }()
        static let digit = CharClass(props: [.digit])
        static let word = CharClass(props: [.word])
        static let space = CharClass(props: [.whitespace])
        static let hspace = CharClass(ranges: [(9, 9), (32, 32), (0xa0, 0xa0), (0x1680, 0x1680), (0x180e, 0x180e), (0x2000, 0x200a), (0x202f, 0x202f), (0x205f, 0x205f), (0x3000, 0x3000)])
        static let vspace = CharClass(ranges: [(10, 13), (0x85, 0x85), (0x2028, 0x2029)])

        /// 速い形（BMP の範囲だけ）にできるなら、その範囲
        func simple(ignoreCase: Bool) -> [(UInt16, UInt16)]? {
            guard props.isEmpty, inters.isEmpty else { return nil }
            var out: [(UInt16, UInt16)] = []
            for (a, b) in ranges {
                guard b <= 0xffff, !(a <= 0xdfff && b >= 0xd800) else { return nil }
                out.append((UInt16(a), UInt16(b)))
            }
            for k in subs {
                guard !k.neg, let r = k.simple(ignoreCase: false) else { return nil }
                out += r
            }
            if ignoreCase {
                var extra: [(UInt16, UInt16)] = []
                for (a, b) in out where Int(b) - Int(a) < 400 {
                    for ch in a...b {
                        let l = Regex.lower16(ch), u = Regex.upper16(ch)
                        if l != ch { extra.append((l, l)) }
                        if u != ch { extra.append((u, u)) }
                    }
                }
                out += extra
            }
            return out
        }

        func withCase(_ ic: Bool) -> CharClass { fold = ic; return self }

        func contains(_ cp: UInt32) -> Bool {
            if cp < 128 {
                if asciiTable == nil { var t = [Bool](repeating: false, count: 128); for c in 0..<128 { t[c] = slow(UInt32(c)) }; asciiTable = t }
                return asciiTable![Int(cp)]
            }
            return slow(cp)
        }

        private func slow(_ cp: UInt32) -> Bool {
            if fold {
                if raw(cp) { return true }
                let l = Regex.lowerCP(cp), u = Regex.upperCP(cp)
                return (l != cp && raw(l)) || (u != cp && raw(u))
            }
            return raw(cp)
        }

        private func raw(_ cp: UInt32) -> Bool {
            var hit = false
            for (a, b) in ranges where cp >= a && cp <= b { hit = true; break }
            if !hit { for p in props where CharClass.has(p, cp) { hit = true; break } }
            if !hit { for k in subs where k.contains(cp) { hit = true; break } }
            if !inters.isEmpty {
                hit = true
                for k in inters where !k.contains(cp) { hit = false; break }
            }
            return hit != neg
        }

        static func has(_ p: Prop, _ cp: UInt32) -> Bool {
            switch p {
            case .ranges(let r):
                for (a, b) in r where cp >= a && cp <= b { return true }
                return false
            case .word:
                if cp < 128 { return (cp >= 48 && cp <= 57) || (cp >= 65 && cp <= 90) || (cp >= 97 && cp <= 122) || cp == 95 }
                if cp == 0x200c || cp == 0x200d { return true }
                guard let u = Unicode.Scalar(cp) else { return false }
                if u.properties.isAlphabetic { return true }
                switch u.properties.generalCategory {
                case .nonspacingMark, .spacingMark, .enclosingMark, .decimalNumber, .connectorPunctuation: return true
                default: return false
                }
            case .digit:
                if cp < 128 { return cp >= 48 && cp <= 57 }
                return Unicode.Scalar(cp)?.properties.generalCategory == .decimalNumber
            default: break
            }
            guard let u = Unicode.Scalar(cp) else { return false }
            let pr = u.properties
            switch p {
            case .gc(let set): return set.contains(gcName(pr.generalCategory))
            case .alphabetic: return pr.isAlphabetic
            case .lowercase: return pr.isLowercase
            case .uppercase: return pr.isUppercase
            case .titlecase: return pr.generalCategory == .titlecaseLetter
            case .whitespace: return pr.isWhitespace
            case .emoji: return pr.isEmoji
            case .emojiPres: return pr.isEmojiPresentation
            case .ideographic: return pr.isIdeographic
            case .hexDigit: return pr.isHexDigit
            case .dash: return pr.isDash
            case .math: return pr.isMath
            case .mirrored: return pr.isBidiMirrored
            case .defined, .assigned: return pr.generalCategory != .unassigned
            case .joiner: return cp == 0x200c || cp == 0x200d
            case .posix(let n):
                switch n {
                case "alpha": return pr.isAlphabetic
                case "lower": return pr.isLowercase
                case "upper": return pr.isUppercase
                case "digit": return pr.generalCategory == .decimalNumber
                case "alnum": return pr.isAlphabetic || pr.generalCategory == .decimalNumber
                case "xdigit": return pr.generalCategory == .decimalNumber || pr.isHexDigit
                case "space": return pr.isWhitespace
                case "blank": return cp == 9 || pr.generalCategory == .spaceSeparator
                case "cntrl": return pr.generalCategory == .control
                case "punct": return gcName(pr.generalCategory).hasPrefix("P") || (cp < 128 && "$+<=>^`|~".unicodeScalars.contains(u))
                case "graph": return !pr.isWhitespace && ![.control, .surrogate, .unassigned].contains(pr.generalCategory)
                case "print": return (!pr.isWhitespace || pr.generalCategory == .spaceSeparator) && ![.control, .surrogate, .unassigned].contains(pr.generalCategory)
                case "ascii": return cp < 128
                default: return false
                }
            case .java(let n):
                switch n {
                case "lowercase": return pr.isLowercase
                case "uppercase": return pr.isUppercase
                case "titlecase": return pr.generalCategory == .titlecaseLetter
                case "whitespace": return (pr.isWhitespace && cp != 0xa0 && cp != 0x2007 && cp != 0x202f) || (cp >= 0x1c && cp <= 0x1f)
                case "spacechar": return [.spaceSeparator, .lineSeparator, .paragraphSeparator].contains(pr.generalCategory)
                case "mirrored": return pr.isBidiMirrored
                case "letter": return gcName(pr.generalCategory).hasPrefix("L")
                case "digit": return pr.generalCategory == .decimalNumber
                case "letterordigit": return gcName(pr.generalCategory).hasPrefix("L") || pr.generalCategory == .decimalNumber
                case "alphabetic": return pr.isAlphabetic
                case "ideographic": return pr.isIdeographic
                case "defined": return pr.generalCategory != .unassigned
                case "isocontrol": return cp <= 0x1f || (cp >= 0x7f && cp <= 0x9f)
                case "identifierignorable": return (cp <= 8) || (cp >= 0xe && cp <= 0x1b) || (cp >= 0x7f && cp <= 0x9f) || pr.generalCategory == .format
                case "javaidentifierstart", "unicodeidentifierstart": return pr.isIDStart || (n == "javaidentifierstart" && (cp == 36 || cp == 95 || pr.generalCategory == .currencySymbol || pr.generalCategory == .connectorPunctuation))
                case "javaidentifierpart", "unicodeidentifierpart": return pr.isIDContinue || cp == 36 || pr.generalCategory == .currencySymbol || pr.generalCategory == .format
                default: return false
                }
            default: return false
            }
        }

        static func gcName(_ g: Unicode.GeneralCategory) -> String {
            switch g {
            case .uppercaseLetter: return "Lu"; case .lowercaseLetter: return "Ll"; case .titlecaseLetter: return "Lt"
            case .modifierLetter: return "Lm"; case .otherLetter: return "Lo"
            case .nonspacingMark: return "Mn"; case .spacingMark: return "Mc"; case .enclosingMark: return "Me"
            case .decimalNumber: return "Nd"; case .letterNumber: return "Nl"; case .otherNumber: return "No"
            case .connectorPunctuation: return "Pc"; case .dashPunctuation: return "Pd"; case .openPunctuation: return "Ps"
            case .closePunctuation: return "Pe"; case .initialPunctuation: return "Pi"; case .finalPunctuation: return "Pf"
            case .otherPunctuation: return "Po"
            case .mathSymbol: return "Sm"; case .currencySymbol: return "Sc"; case .modifierSymbol: return "Sk"; case .otherSymbol: return "So"
            case .spaceSeparator: return "Zs"; case .lineSeparator: return "Zl"; case .paragraphSeparator: return "Zp"
            case .control: return "Cc"; case .format: return "Cf"; case .surrogate: return "Cs"; case .privateUse: return "Co"
            case .unassigned: return "Cn"
            @unknown default: return "Cn"
            }
        }

        static let gcAll = ["Lu", "Ll", "Lt", "Lm", "Lo", "Mn", "Mc", "Me", "Nd", "Nl", "No", "Pc", "Pd", "Ps", "Pe", "Pi", "Pf", "Po", "Sm", "Sc", "Sk", "So", "Zs", "Zl", "Zp", "Cc", "Cf", "Cs", "Co", "Cn"]
        static let gcLong: [String: String] = [
            "letter": "L", "uppercaseletter": "Lu", "lowercaseletter": "Ll", "titlecaseletter": "Lt", "casedletter": "LC", "modifierletter": "Lm", "otherletter": "Lo",
            "mark": "M", "combiningmark": "M", "nonspacingmark": "Mn", "spacingmark": "Mc", "enclosingmark": "Me",
            "number": "N", "decimalnumber": "Nd", "digit": "Nd", "letternumber": "Nl", "othernumber": "No",
            "punctuation": "P", "connectorpunctuation": "Pc", "dashpunctuation": "Pd", "openpunctuation": "Ps", "closepunctuation": "Pe",
            "initialpunctuation": "Pi", "finalpunctuation": "Pf", "otherpunctuation": "Po",
            "symbol": "S", "mathsymbol": "Sm", "currencysymbol": "Sc", "modifiersymbol": "Sk", "othersymbol": "So",
            "separator": "Z", "spaceseparator": "Zs", "lineseparator": "Zl", "paragraphseparator": "Zp",
            "other": "C", "control": "Cc", "format": "Cf", "surrogate": "Cs", "privateuse": "Co", "unassigned": "Cn",
        ]

        static func gcClass(_ name: String) -> CharClass? {
            var n = name
            if let l = gcLong[n.lowercased()] { n = l }
            if n == "LC" || n == "L&" { return CharClass(props: [.gc(["Lu", "Ll", "Lt"])]) }
            if n.count == 1 {
                let set = Set(gcAll.filter { $0.hasPrefix(n) })
                return set.isEmpty ? nil : CharClass(props: [.gc(set)])
            }
            if n.count == 2, gcAll.contains(n) { return CharClass(props: [.gc([n])]) }
            // 小文字の lu なども通す
            if n.count == 2, let k = gcAll.first(where: { $0.lowercased() == n.lowercased() }) { return CharClass(props: [.gc([k])]) }
            return nil
        }

        /// 名前の比べ方（大文字小文字・空白・- _ を見ない）
        static func key(_ s: String) -> String { String(s.lowercased().unicodeScalars.filter { $0 != " " && $0 != "_" && $0 != "-" }.map(Character.init)) }

        static func property(_ raw: String) -> CharClass? {
            var name = raw
            // script=Han・sc=Han・blk=Greek・gc=Lu・general_category=Lu
            if let eq = name.firstIndex(of: "=") ?? name.firstIndex(of: ":") {
                let k = key(String(name[..<eq])), v = String(name[name.index(after: eq)...])
                switch k {
                case "script", "sc", "scriptextensions", "scx": return script(key(v))
                case "block", "blk": return block(key(v))
                case "generalcategory", "gc": return gcClass(v)
                default: return nil
                }
            }
            if let k = gcClass(name) { return k }
            let kk = key(name)
            if kk.hasPrefix("in") && kk.count > 2, let b = block(String(kk.dropFirst(2))) { return b }
            if kk.hasPrefix("is") && kk.count > 2 {
                let rest = String(kk.dropFirst(2))
                name = String(name.dropFirst(2))
                if let k = gcClass(name) { return k }
                if let k = binary(rest) { return k }
                if let k = script(rest) { return k }
                return nil
            }
            if kk.hasPrefix("java") { return javaProp(kk) }
            if let k = posix(kk) { return k }
            if let k = binary(kk) { return k }
            if let k = script(kk) { return k }
            if let k = block(kk) { return k }
            return nil
        }

        static func javaProp(_ k: String) -> CharClass? {
            let names = ["javalowercase", "javauppercase", "javatitlecase", "javawhitespace", "javaspacechar", "javamirrored", "javaletter", "javadigit", "javaletterordigit",
                         "javaalphabetic", "javaideographic", "javadefined", "javaisocontrol", "javaidentifierignorable", "javajavaidentifierstart", "javajavaidentifierpart",
                         "javaunicodeidentifierstart", "javaunicodeidentifierpart"]
            guard names.contains(k) else { return nil }
            return CharClass(props: [.java(String(k.dropFirst(4)))])
        }

        static func posix(_ k: String) -> CharClass? {
            switch k {
            case "lower", "upper", "alpha", "digit", "alnum", "punct", "graph", "print", "blank", "cntrl", "xdigit", "space", "ascii":
                return CharClass(props: [.posix(k)])
            default: return nil
            }
        }

        static func binary(_ k: String) -> CharClass? {
            switch k {
            case "alphabetic", "alpha": return CharClass(props: [.alphabetic])
            case "lowercase": return CharClass(props: [.lowercase])
            case "uppercase": return CharClass(props: [.uppercase])
            case "titlecase": return CharClass(props: [.titlecase])
            case "whitespace", "wspace", "space": return CharClass(props: [.whitespace])
            case "emoji": return CharClass(props: [.emoji])
            case "emojipresentation": return CharClass(props: [.emojiPres])
            case "ideographic", "ideo": return CharClass(props: [.ideographic])
            case "hexdigit", "hex", "asciihexdigit": return CharClass(props: [.hexDigit])
            case "dash": return CharClass(props: [.dash])
            case "math": return CharClass(props: [.math])
            case "bidimirrored", "mirrored": return CharClass(props: [.mirrored])
            case "assigned", "defined": return CharClass(props: [.assigned])
            case "any", "all": return CharClass.all
            case "letter": return gcClass("L")
            case "digit": return CharClass.digit
            case "punctuation": return gcClass("P")
            case "control": return gcClass("Cc")
            case "noncharactercodepoint": return CharClass(ranges: [(0xfdd0, 0xfdef), (0xfffe, 0xffff)])
            case "joincontrol": return CharClass(props: [.joiner])
            case "word": return CharClass.word
            default: return nil
            }
        }

        /// ブロック（\p{InGreek} など）: よく使うものの範囲
        static let blocks: [String: (UInt32, UInt32)] = [
            "basiclatin": (0x0000, 0x007f), "latin1supplement": (0x0080, 0x00ff), "latin1": (0x0080, 0x00ff), "latinextendeda": (0x0100, 0x017f), "latinextendedb": (0x0180, 0x024f),
            "ipaextensions": (0x0250, 0x02af), "spacingmodifierletters": (0x02b0, 0x02ff), "combiningdiacriticalmarks": (0x0300, 0x036f),
            "greek": (0x0370, 0x03ff), "greekandcoptic": (0x0370, 0x03ff), "cyrillic": (0x0400, 0x04ff), "cyrillicsupplement": (0x0500, 0x052f), "cyrillicsupplementary": (0x0500, 0x052f),
            "armenian": (0x0530, 0x058f), "hebrew": (0x0590, 0x05ff), "arabic": (0x0600, 0x06ff), "syriac": (0x0700, 0x074f), "arabicsupplement": (0x0750, 0x077f),
            "thaana": (0x0780, 0x07bf), "devanagari": (0x0900, 0x097f), "bengali": (0x0980, 0x09ff), "gurmukhi": (0x0a00, 0x0a7f), "gujarati": (0x0a80, 0x0aff),
            "oriya": (0x0b00, 0x0b7f), "tamil": (0x0b80, 0x0bff), "telugu": (0x0c00, 0x0c7f), "kannada": (0x0c80, 0x0cff), "malayalam": (0x0d00, 0x0d7f),
            "sinhala": (0x0d80, 0x0dff), "thai": (0x0e00, 0x0e7f), "lao": (0x0e80, 0x0eff), "tibetan": (0x0f00, 0x0fff), "myanmar": (0x1000, 0x109f),
            "georgian": (0x10a0, 0x10ff), "hanguljamo": (0x1100, 0x11ff), "ethiopic": (0x1200, 0x137f), "cherokee": (0x13a0, 0x13ff), "khmer": (0x1780, 0x17ff),
            "mongolian": (0x1800, 0x18af), "phoneticextensions": (0x1d00, 0x1d7f), "latinextendedadditional": (0x1e00, 0x1eff), "greekextended": (0x1f00, 0x1fff),
            "generalpunctuation": (0x2000, 0x206f), "superscriptsandsubscripts": (0x2070, 0x209f), "currencysymbols": (0x20a0, 0x20cf),
            "combiningdiacriticalmarksforsymbols": (0x20d0, 0x20ff), "combiningmarksforsymbols": (0x20d0, 0x20ff), "letterlikesymbols": (0x2100, 0x214f), "numberforms": (0x2150, 0x218f),
            "arrows": (0x2190, 0x21ff), "mathematicaloperators": (0x2200, 0x22ff), "miscellaneoustechnical": (0x2300, 0x23ff), "controlpictures": (0x2400, 0x243f),
            "enclosedalphanumerics": (0x2460, 0x24ff), "boxdrawing": (0x2500, 0x257f), "blockelements": (0x2580, 0x259f), "geometricshapes": (0x25a0, 0x25ff),
            "miscellaneoussymbols": (0x2600, 0x26ff), "dingbats": (0x2700, 0x27bf), "braillepatterns": (0x2800, 0x28ff), "supplementalarrowsb": (0x2900, 0x297f),
            "miscellaneoussymbolsandarrows": (0x2b00, 0x2bff), "latinextendedc": (0x2c60, 0x2c7f), "cyrillicextendeda": (0x2de0, 0x2dff), "supplementalpunctuation": (0x2e00, 0x2e7f),
            "cjkradicalssupplement": (0x2e80, 0x2eff), "kangxiradicals": (0x2f00, 0x2fdf), "cjksymbolsandpunctuation": (0x3000, 0x303f), "hiragana": (0x3040, 0x309f),
            "katakana": (0x30a0, 0x30ff), "bopomofo": (0x3100, 0x312f), "hangulcompatibilityjamo": (0x3130, 0x318f), "kanbun": (0x3190, 0x319f),
            "katakanaphoneticextensions": (0x31f0, 0x31ff), "enclosedcjklettersandmonths": (0x3200, 0x32ff), "cjkcompatibility": (0x3300, 0x33ff),
            "cjkunifiedideographsextensiona": (0x3400, 0x4dbf), "yijinghexagramsymbols": (0x4dc0, 0x4dff), "cjkunifiedideographs": (0x4e00, 0x9fff),
            "yisyllables": (0xa000, 0xa48f), "cyrillicextendedb": (0xa640, 0xa69f), "latinextendedd": (0xa720, 0xa7ff), "hangulsyllables": (0xac00, 0xd7af),
            "highsurrogates": (0xd800, 0xdb7f), "lowsurrogates": (0xdc00, 0xdfff), "privateusearea": (0xe000, 0xf8ff), "privateuse": (0xe000, 0xf8ff),
            "cjkcompatibilityideographs": (0xf900, 0xfaff), "alphabeticpresentationforms": (0xfb00, 0xfb4f), "arabicpresentationformsa": (0xfb50, 0xfdff),
            "variationselectors": (0xfe00, 0xfe0f), "verticalforms": (0xfe10, 0xfe1f), "combininghalfmarks": (0xfe20, 0xfe2f), "cjkcompatibilityforms": (0xfe30, 0xfe4f),
            "smallformvariants": (0xfe50, 0xfe6f), "arabicpresentationformsb": (0xfe70, 0xfeff), "halfwidthandfullwidthforms": (0xff00, 0xffef), "specials": (0xfff0, 0xffff),
            "mahjongtiles": (0x1f000, 0x1f02f), "dominotiles": (0x1f030, 0x1f09f), "playingcards": (0x1f0a0, 0x1f0ff), "enclosedalphanumericsupplement": (0x1f100, 0x1f1ff),
            "enclosedideographicsupplement": (0x1f200, 0x1f2ff), "miscellaneoussymbolsandpictographs": (0x1f300, 0x1f5ff), "emoticons": (0x1f600, 0x1f64f),
            "transportandmapsymbols": (0x1f680, 0x1f6ff), "supplementalsymbolsandpictographs": (0x1f900, 0x1f9ff), "symbolsandpictographsextendeda": (0x1fa70, 0x1faff),
            "cjkunifiedideographsextensionb": (0x20000, 0x2a6df), "supplementaryprivateuseareaa": (0xf0000, 0xfffff),
        ]

        static func block(_ k: String) -> CharClass? {
            guard let r = blocks[k] else { return nil }
            return CharClass(props: [.ranges([r])])
        }

        /// 文字体系（\p{IsHan} など）: よく使うもののおおよその範囲
        static let scripts: [String: [(UInt32, UInt32)]] = [
            "latin": [(0x41, 0x5a), (0x61, 0x7a), (0xaa, 0xaa), (0xba, 0xba), (0xc0, 0xd6), (0xd8, 0xf6), (0xf8, 0x2b8), (0x2e0, 0x2e4), (0x1d00, 0x1d25), (0x1d2c, 0x1d5c), (0x1d62, 0x1d65), (0x1d6b, 0x1d77), (0x1d79, 0x1dbe), (0x1e00, 0x1eff), (0x2071, 0x2071), (0x207f, 0x207f), (0x2090, 0x209c), (0x212a, 0x212b), (0x2132, 0x2132), (0x214e, 0x214e), (0x2160, 0x2188), (0x2c60, 0x2c7f), (0xa722, 0xa787), (0xa78b, 0xa7ff), (0xab30, 0xab5a), (0xab5c, 0xab64), (0xfb00, 0xfb06), (0xff21, 0xff3a), (0xff41, 0xff5a)],
            "greek": [(0x370, 0x373), (0x375, 0x377), (0x37a, 0x37d), (0x37f, 0x37f), (0x384, 0x384), (0x386, 0x386), (0x388, 0x3e1), (0x3f0, 0x3ff), (0x1d26, 0x1d2a), (0x1f00, 0x1ffe), (0x2126, 0x2126)],
            "cyrillic": [(0x400, 0x484), (0x487, 0x52f), (0x1c80, 0x1c88), (0x1d2b, 0x1d2b), (0x2de0, 0x2dff), (0xa640, 0xa69f)],
            "armenian": [(0x531, 0x556), (0x559, 0x58a), (0x58d, 0x58f), (0xfb13, 0xfb17)],
            "hebrew": [(0x591, 0x5c7), (0x5d0, 0x5ea), (0x5ef, 0x5f4), (0xfb1d, 0xfb4f)],
            "arabic": [(0x600, 0x604), (0x606, 0x60b), (0x60d, 0x61a), (0x61c, 0x61e), (0x620, 0x63f), (0x641, 0x64a), (0x656, 0x66f), (0x671, 0x6dc), (0x6de, 0x6ff), (0x750, 0x77f), (0x8a0, 0x8ff), (0xfb50, 0xfdff), (0xfe70, 0xfefc)],
            "syriac": [(0x700, 0x74f)], "thaana": [(0x780, 0x7b1)],
            "devanagari": [(0x900, 0x950), (0x955, 0x963), (0x966, 0x97f), (0xa8e0, 0xa8ff)],
            "bengali": [(0x980, 0x9fe)], "gurmukhi": [(0xa01, 0xa76)], "gujarati": [(0xa81, 0xaff)], "oriya": [(0xb01, 0xb77)], "tamil": [(0xb82, 0xbfa)],
            "telugu": [(0xc00, 0xc7f)], "kannada": [(0xc80, 0xcf2)], "malayalam": [(0xd00, 0xd7f)], "sinhala": [(0xd81, 0xdf4)],
            "thai": [(0xe01, 0xe3a), (0xe40, 0xe5b)], "lao": [(0xe81, 0xedf)], "tibetan": [(0xf00, 0xfd4), (0xfd9, 0xfda)], "myanmar": [(0x1000, 0x109f), (0xa9e0, 0xa9fe), (0xaa60, 0xaa7f)],
            "georgian": [(0x10a0, 0x10fa), (0x10fc, 0x10ff), (0x1c90, 0x1cbf), (0x2d00, 0x2d2d)],
            "hangul": [(0x1100, 0x11ff), (0x302e, 0x302f), (0x3131, 0x318e), (0x3200, 0x321e), (0x3260, 0x327e), (0xa960, 0xa97c), (0xac00, 0xd7a3), (0xd7b0, 0xd7fb), (0xffa0, 0xffdc)],
            "ethiopic": [(0x1200, 0x139f), (0x2d80, 0x2dde)], "cherokee": [(0x13a0, 0x13fd), (0xab70, 0xabbf)], "khmer": [(0x1780, 0x17f9), (0x19e0, 0x19ff)],
            "mongolian": [(0x1800, 0x1801), (0x1804, 0x1804), (0x1806, 0x18aa)],
            "hiragana": [(0x3041, 0x3096), (0x309d, 0x309f), (0x1b001, 0x1b11f), (0x1f200, 0x1f200)],
            "katakana": [(0x30a1, 0x30fa), (0x30fd, 0x30ff), (0x31f0, 0x31ff), (0x32d0, 0x32fe), (0x3300, 0x3357), (0xff66, 0xff6f), (0xff71, 0xff9d), (0x1b000, 0x1b000)],
            "bopomofo": [(0x2ea, 0x2eb), (0x3105, 0x312f), (0x31a0, 0x31bf)],
            "han": [(0x2e80, 0x2e99), (0x2e9b, 0x2ef3), (0x2f00, 0x2fd5), (0x3005, 0x3005), (0x3007, 0x3007), (0x3021, 0x3029), (0x3038, 0x303b), (0x3400, 0x4dbf), (0x4e00, 0x9fff), (0xf900, 0xfa6d), (0xfa70, 0xfad9), (0x20000, 0x3134a)],
            "yi": [(0xa000, 0xa48c), (0xa490, 0xa4c6)],
        ]
        static let scriptAlias: [String: String] = [
            "latn": "latin", "grek": "greek", "cyrl": "cyrillic", "armn": "armenian", "hebr": "hebrew", "arab": "arabic", "syrc": "syriac", "thaa": "thaana",
            "deva": "devanagari", "beng": "bengali", "guru": "gurmukhi", "gujr": "gujarati", "orya": "oriya", "taml": "tamil", "telu": "telugu", "knda": "kannada",
            "mlym": "malayalam", "sinh": "sinhala", "laoo": "lao", "tibt": "tibetan", "mymr": "myanmar", "geor": "georgian", "hang": "hangul", "ethi": "ethiopic",
            "cher": "cherokee", "khmr": "khmer", "mong": "mongolian", "hira": "hiragana", "kana": "katakana", "bopo": "bopomofo", "hani": "han", "yiii": "yi",
        ]

        static func script(_ k0: String) -> CharClass? {
            let k = scriptAlias[k0] ?? k0
            if let r = scripts[k] { return CharClass(props: [.ranges(r)]) }
            switch k {
            case "common", "zyyy":
                // おおよそ: ほかの文字体系にも、組み合わせる印にも入らない文字
                let other = CharClass(); other.props = scripts.values.map { .ranges($0) } + [.gc(["Mn", "Me"])]
                let k = CharClass(); k.subs = [other]; k.neg = true
                return k
            case "inherited", "zinh", "qaai": return CharClass(props: [.gc(["Mn", "Me"])])
            case "unknown", "zzzz": return CharClass(props: [.gc(["Cn"])])
            default: return nil
            }
        }
    }

    // MARK: 照らし合わせ
    //
    // パターンを小さな命令の列にしてから、1 つのループで動かす。
    // 「後戻り」の分かれ道は自分で持つ積み荷（配列）に積むので、長い文字列で何万回くり返しても
    // 関数の呼び出しは深くならない（前は 1 文字ごとに呼び出しが深くなり、スレッドのスタックがあふれた）。

    enum Test {
        case char(UInt16)
        case any
        case set([(UInt16, UInt16)], Bool)
        case cls(CharClass)
    }

    enum Op {
        case one(Test)                 // 1 文字
        case start, end, endStrict, lineStart, lineEnd, gAnchor
        case wordB(Bool)               // true = \B
        case split(Int, Int)           // 先に 1 つ目へ。だめなら 2 つ目へ
        case jmp(Int)
        case gstart(Int)               // 組の始まりを仮の場所に覚える
        case gend(Int, Int)            // 組の番号・仮の場所
        case look(Int, Bool)           // 先読みの命令列・否定
        case behind(Int, Bool, Int, Int, Int) // 後読みの命令列・否定・短い長さ・長い長さ・終わりの位置を置く場所
        case endAt(Int)                // 今の位置が、場所に置いた位置と同じなら進む（後読みの終わり）
        case atomic(Int)               // 命令列を 1 回だけ合わせて、その終わりへ進む（中には後戻りしない）
        case backref(Int)
        case star(Test, Int, Int, Bool) // 1 文字のくり返し（最小・最大・欲張り）
        case rset(Int, Int)            // 数える場所 = 値
        case incr(Int)
        case jge(Int, Int, Int)        // 数える場所 ≧ n なら飛ぶ
        case mark(Int)                 // 位置を覚える
        case progress(Int, Int)        // 覚えた位置から進んでいなければ、くり返しを抜ける（Java と同じ）
        case match
    }

    enum Back {
        case br(Int, Int)              // 命令・位置
        case slot(Int, Int)            // 場所・前の値
        case all([Int])
        case down(Int, Int, Int)       // 欲張りの 1 文字くり返し: 命令・いちばん短い位置・次に試す位置
        case more(Int, Test, Int, Int) // 控えめの 1 文字くり返し: 命令・文字・位置・あと何回（-1 = いくらでも）
    }

    final class Program {
        var progs: [[Op]] = []
        var nslots = 0
        var baseSlot = 0, gSlot = 0     // 範囲の始まり（^ と後読みの限り）・\G の位置
    }

    private var _prog: Program?
    var program: Program {
        if let p = _prog { return p }
        let p = Program()
        p.nslots = (groupCount + 1) * 2 + (groupCount + 1)   // 組の位置 + 組ごとの仮の始まり
        p.baseSlot = p.nslots; p.gSlot = p.nslots + 1; p.nslots += 2
        p.progs.append([])
        var code: [Op] = []
        compile(root, &code, p)
        code.append(.match)
        p.progs[0] = code
        _prog = p
        return p
    }

    func compile(_ n: Node, _ c: inout [Op], _ p: Program) {
        switch n {
        case .char(let ch): c.append(.one(.char(ch)))
        case .any: c.append(.one(.any))
        case .set(let r, let neg): c.append(.one(.set(r, neg)))
        case .cls(let k): c.append(.one(.cls(k)))
        case .start: c.append(.start)
        case .end: c.append(.end)
        case .endStrict: c.append(.endStrict)
        case .lineStart: c.append(.lineStart)
        case .lineEnd: c.append(.lineEnd)
        case .gAnchor: c.append(.gAnchor)
        case .wordB: c.append(.wordB(false))
        case .notWordB: c.append(.wordB(true))
        case .backref(let g): c.append(.backref(g))
        case .group(let inner, let idx):
            if idx < 0 { compile(inner, &c, p); return }
            let tmp = (groupCount + 1) * 2 + idx
            c.append(.gstart(tmp))
            compile(inner, &c, p)
            c.append(.gend(idx, tmp))
        case .look(let inner, let neg):
            let k = p.progs.count
            p.progs.append([])
            var sub: [Op] = []
            compile(inner, &sub, p)
            sub.append(.match)
            p.progs[k] = sub
            c.append(.look(k, neg))
        case .behind(let inner, let neg, let mn, let mx):
            let k = p.progs.count, at = p.nslots
            p.nslots += 1
            p.progs.append([])
            var sub: [Op] = []
            compile(inner, &sub, p)
            sub.append(.endAt(at))
            sub.append(.match)
            p.progs[k] = sub
            c.append(.behind(k, neg, mn, mx, at))
        case .atomic(let inner):
            let k = p.progs.count
            p.progs.append([])
            var sub: [Op] = []
            compile(inner, &sub, p)
            sub.append(.match)
            p.progs[k] = sub
            c.append(.atomic(k))
        case .seq(let items):
            for it in items { compile(it, &c, p) }
        case .alt(let alts):
            var jumps: [Int] = []
            for (k, a) in alts.enumerated() {
                if k == alts.count - 1 { compile(a, &c, p); break }
                let sp = c.count
                c.append(.split(sp + 1, -1))
                compile(a, &c, p)
                jumps.append(c.count)
                c.append(.jmp(-1))
                c[sp] = .split(sp + 1, c.count)
            }
            for j in jumps { c[j] = .jmp(c.count) }
        case .rep(let inner, let mn, let mx, let greedy):
            // 1 文字のくり返しは専用の命令（いちばんよく使う .* \d+ [^,]* など）
            var t: Test? = nil
            switch inner {
            case .char(let ch): t = .char(ch)
            case .any: t = .any
            case .set(let r, let neg): t = .set(r, neg)
            case .cls(let k): t = .cls(k)
            default: break
            }
            if let t = t { c.append(.star(t, mn, mx, greedy)); return }
            let cnt = p.nslots, mk = p.nslots + 1
            p.nslots += 2
            c.append(.rset(cnt, 0))
            if mn > 0 {
                // 決まった回数（最小）まで
                let top = c.count
                c.append(.jge(cnt, mn, -1))
                compile(inner, &c, p)
                c.append(.incr(cnt))
                c.append(.jmp(top))
                c[top] = .jge(cnt, mn, c.count)
            }
            if mx == mn { return }
            // ここから先は「してもしなくてもよい」くり返し
            let top = c.count
            if mx >= 0 { c.append(.jge(cnt, mx, -1)) }
            let sp = c.count
            c.append(.split(-1, -1))
            let body = c.count
            c.append(.mark(mk))
            compile(inner, &c, p)
            let pg = c.count
            c.append(.progress(mk, -1))
            c.append(.incr(cnt))
            c.append(.jmp(top))
            let exit = c.count
            c[pg] = .progress(mk, exit)
            c[sp] = greedy ? .split(body, exit) : .split(exit, body)
            if mx >= 0 { c[top] = .jge(cnt, mx, exit) }
        }
    }

    @inline(__always) static func isHigh(_ c: UInt16) -> Bool { c & 0xfc00 == 0xd800 }
    @inline(__always) static func isLow(_ c: UInt16) -> Bool { c & 0xfc00 == 0xdc00 }
    static func hex(_ c: UInt16) -> UInt32? {
        if c >= 48 && c <= 57 { return UInt32(c - 48) }
        if c >= 65 && c <= 70 { return UInt32(c - 55) }
        if c >= 97 && c <= 102 { return UInt32(c - 87) }
        return nil
    }

    /// 位置 i の 1 文字に合えば、その長さ（1 か 2）。合わなければ 0
    @inline(__always)
    static func test(_ t: Test, _ s: [UInt16], _ i: Int) -> Int {
        let c = s[i]
        switch t {
        case .char(let x): return c == x ? 1 : 0
        case .any:
            if c == 10 || c == 13 || c == 0x85 || c == 0x2028 || c == 0x2029 { return 0 }
            return isHigh(c) && i + 1 < s.count && isLow(s[i + 1]) ? 2 : 1
        case .set(let r, let neg):
            if neg && isHigh(c) && i + 1 < s.count && isLow(s[i + 1]) { return 2 }   // BMP の外の文字は [^…] に入る
            var hit = false
            for (a, b) in r where c >= a && c <= b { hit = true; break }
            return hit != neg ? 1 : 0
        case .cls(let k):
            if isHigh(c) && i + 1 < s.count && isLow(s[i + 1]) {
                let cp = 0x10000 + ((UInt32(c) - 0xd800) << 10) + (UInt32(s[i + 1]) - 0xdc00)
                return k.contains(cp) ? 2 : 0
            }
            return k.contains(UInt32(c)) ? 1 : 0
        }
    }

    /// i の 1 つ前の文字の始まり（2 つの UTF-16 でできた文字の途中にしない）
    @inline(__always)
    static func prevB(_ s: [UInt16], _ x: Int, _ lo: Int) -> Int {
        if x - 2 >= lo && isLow(s[x - 1]) && isHigh(s[x - 2]) { return x - 2 }
        return x - 1
    }

    static func isWordAt(_ s: [UInt16], _ i: Int, before: Bool) -> Bool {
        // ICU と同じく Unicode の文字（\w）で見る
        if before {
            guard i > 0 else { return false }
            let c = s[i - 1]
            if isLow(c), i >= 2, isHigh(s[i - 2]) { return CharClass.has(.word, 0x10000 + ((UInt32(s[i - 2]) - 0xd800) << 10) + (UInt32(c) - 0xdc00)) }
            return CharClass.has(.word, UInt32(c))
        }
        guard i < s.count else { return false }
        let c = s[i]
        if isHigh(c), i + 1 < s.count, isLow(s[i + 1]) { return CharClass.has(.word, 0x10000 + ((UInt32(c) - 0xd800) << 10) + (UInt32(s[i + 1]) - 0xdc00)) }
        return CharClass.has(.word, UInt32(c))
    }

    /// 命令列 prog を位置 start から動かす。一致したら終わりの位置。hit = 文字の終わりまで見に行ったか（hitEnd）
    func run(_ prog: Int, _ s: [UInt16], _ start: Int, _ slots: inout [Int], full: Bool, hit: inout Bool) -> Int? {
        let pr = program
        let code = pr.progs[prog]
        var stack: [Back] = []
        var pc = 0, i = start
        let n = s.count
        let base = slots[pr.baseSlot]
        @inline(__always) func put(_ k: Int, _ v: Int, _ slots: inout [Int], _ stack: inout [Back]) {
            stack.append(.slot(k, slots[k])); slots[k] = v
        }
        while true {
            var ok = true
            switch code[pc] {
            case .one(let t):
                if i < n {
                    let w = Regex.test(t, s, i)
                    if w > 0 { i += w; pc += 1 } else { ok = false }
                } else { hit = true; ok = false }
            case .start:
                if i == base { pc += 1 } else { ok = false }
            case .end:
                // Java の $: 終わり、または最後の改行の直前
                if i == n { hit = true }
                if i == n || (i == n - 1 && (s[i] == 10 || s[i] == 13)) || (i == n - 2 && s[i] == 13 && s[i + 1] == 10) { pc += 1 } else { ok = false }
            case .endStrict:
                if i == n { hit = true; pc += 1 } else { ok = false }
            case .lineStart:
                if i == base || (i > base && s[i - 1] == 10 && i < n) || (i > base && s[i - 1] == 13 && i < n && s[i] != 10) { pc += 1 } else { ok = false }
            case .lineEnd:
                if i == n { hit = true }
                if i == n || s[i] == 10 || (s[i] == 13) { pc += 1 } else { ok = false }
            case .gAnchor:
                if i == slots[pr.gSlot] { pc += 1 } else { ok = false }
            case .wordB(let not):
                if i >= n { hit = true }
                let a = i > base && Regex.isWordAt(s, i, before: true), b = Regex.isWordAt(s, i, before: false)
                if (a != b) != not { pc += 1 } else { ok = false }
            case .split(let x, let y):
                stack.append(.br(y, i)); pc = x
            case .jmp(let x):
                pc = x
            case .gstart(let tmp):
                put(tmp, i, &slots, &stack); pc += 1
            case .gend(let idx, let tmp):
                put(idx * 2, slots[tmp], &slots, &stack)
                put(idx * 2 + 1, i, &slots, &stack)
                pc += 1
            case .look(let sub, let neg):
                let saved = slots
                let r = run(sub, s, i, &slots, full: false, hit: &hit)
                if neg {
                    slots = saved
                    if r == nil { pc += 1 } else { ok = false }
                } else if r == nil {
                    slots = saved; ok = false
                } else {
                    stack.append(.all(saved)); pc += 1
                }
            case .behind(let sub, let neg, let mn, let mx, let at):
                // 後読み: 今の位置で終わる一致を、mn〜mx 文字前から始めて探す（範囲の始まりより前は見ない）
                let saved = slots
                var found = false
                var q = i - mn
                while q >= base && q >= i - mx {
                    slots[at] = i
                    if run(sub, s, q, &slots, full: false, hit: &hit) != nil { found = true; break }
                    slots = saved
                    q -= 1
                }
                if neg {
                    slots = saved
                    if !found { pc += 1 } else { ok = false }
                } else if !found {
                    slots = saved; ok = false
                } else {
                    stack.append(.all(saved)); pc += 1
                }
            case .endAt(let k):
                if i == slots[k] { pc += 1 } else { ok = false }
            case .atomic(let sub):
                let saved = slots
                if let e = run(sub, s, i, &slots, full: false, hit: &hit) {
                    stack.append(.all(saved)); i = e; pc += 1
                } else {
                    slots = saved; ok = false
                }
            case .backref(let g):
                if g * 2 + 1 >= (groupCount + 1) * 2 || slots[g * 2] < 0 { ok = false; break }
                let a = slots[g * 2], len = slots[g * 2 + 1] - a
                if i + len > n { hit = true; ok = false; break }
                for t in 0..<len where s[a + t] != s[i + t] {
                    if !(ignoreCase && Regex.lower16(s[a + t]) == Regex.lower16(s[i + t])) { ok = false; break }
                }
                if ok { i += len; pc += 1 }
            case .star(let t, let mn, let mx, let greedy):
                if greedy {
                    var k = 0, pos = i, posMn = i
                    while mx < 0 || k < mx {
                        if pos >= n { hit = true; break }
                        let w = Regex.test(t, s, pos)
                        if w == 0 { break }
                        pos += w; k += 1
                        if k == mn { posMn = pos }
                    }
                    if k < mn { ok = false; break }
                    if mn == 0 { posMn = i }
                    if k > mn { stack.append(.down(pc + 1, posMn, Regex.prevB(s, pos, posMn))) }
                    i = pos; pc += 1
                } else {
                    var k = 0, pos = i
                    while k < mn {
                        if pos >= n { hit = true; break }
                        let w = Regex.test(t, s, pos)
                        if w == 0 { break }
                        pos += w; k += 1
                    }
                    if k < mn { ok = false; break }
                    i = pos
                    let rem = mx < 0 ? -1 : mx - mn
                    if rem != 0 { stack.append(.more(pc + 1, t, i, rem)) }
                    pc += 1
                }
            case .rset(let k, let v):
                put(k, v, &slots, &stack); pc += 1
            case .incr(let k):
                put(k, slots[k] + 1, &slots, &stack); pc += 1
            case .jge(let k, let v, let x):
                pc = slots[k] >= v ? x : pc + 1
            case .mark(let k):
                put(k, i, &slots, &stack); pc += 1
            case .progress(let k, let exit):
                pc = slots[k] != i ? pc + 1 : exit
            case .match:
                if full && i != n { ok = false } else { return i }
            }
            if ok { continue }
            // 後戻り: 積み荷から次の分かれ道を取り出す
            var resumed = false
            while !resumed {
                guard let e = stack.popLast() else { return nil }
                switch e {
                case .slot(let k, let v): slots[k] = v
                case .all(let a): slots = a
                case .br(let p, let q): pc = p; i = q; resumed = true
                case .down(let p, let lo, let hi):
                    if hi > lo { stack.append(.down(p, lo, Regex.prevB(s, hi, lo))) }
                    pc = p; i = hi; resumed = true
                case .more(let p, let t, let pos, let rem):
                    if pos >= n { hit = true; break }
                    let w = Regex.test(t, s, pos)
                    if w > 0 {
                        let r2 = rem < 0 ? rem : rem - 1
                        if r2 != 0 { stack.append(.more(p, t, pos + w, r2)) }
                        pc = p; i = pos + w; resumed = true
                    }
                }
            }
        }
    }

    /// i から始まる一致（full = 全体が一致すること）。一致したら組の位置の配列を返す
    /// base = 範囲の始まり（^ と後読みはここより前を見ない）、g = \G の位置
    func matchAt(_ s: [UInt16], _ i: Int, full: Bool, base: Int = 0, g: Int? = nil, hit: UnsafeMutablePointer<Bool>? = nil) -> [Int]? {
        let pr = program
        var slots = [Int](repeating: -1, count: pr.nslots)
        slots[pr.baseSlot] = base; slots[pr.gSlot] = g ?? i
        var h = false
        let e = run(0, s, i, &slots, full: full, hit: &h)
        if let hit { hit.pointee = hit.pointee || h }
        guard let e else { return nil }
        var caps = Array(slots[0..<((groupCount + 1) * 2)])
        caps[0] = i; caps[1] = e
        return caps
    }

    /// from から先で最初に一致する場所を探す
    func find(_ s: [UInt16], from: Int, base: Int = 0, hit: UnsafeMutablePointer<Bool>? = nil) -> [Int]? {
        var i = from
        // 最初の命令がただの 1 文字なら、その文字のある所だけ試す
        var first: UInt16? = nil
        if case .one(.char(let c))? = program.progs[0].first { first = c }
        while i <= s.count {
            if let f = first {
                while i < s.count && s[i] != f { i += 1 }
                if i >= s.count { hit?.pointee = true; return nil }
            }
            if let c = matchAt(s, i, full: false, base: base, g: from, hit: hit) { return c }
            // 2 つの UTF-16 でできた文字の途中からは始めない
            i += (i + 1 < s.count && Regex.isHigh(s[i]) && Regex.isLow(s[i + 1])) ? 2 : 1
        }
        return nil
    }

    // MARK: よく使う操作（Java と同じ決まりで）

    func split(_ s: [UInt16], limit: Int) -> [[UInt16]] {
        var out: [[UInt16]] = []
        var index = 0, from = 0
        while let c = find(s, from: from) {
            let ms = c[0], me = c[1]
            if me == 0 && ms == 0 { from = 1; if from > s.count { break }; continue }   // 先頭の 0 文字の一致は数えない
            if limit > 0 && out.count == limit - 1 { break }
            out.append(Array(s[index..<ms]))
            index = me
            from = me == ms ? me + 1 : me
            if from > s.count { break }
        }
        if out.isEmpty && index == 0 { return [s] }
        out.append(Array(s[index...]))
        if limit == 0 { while let l = out.last, l.isEmpty, out.count > 0 { out.removeLast() } }
        return out
    }

    /// $1 ${name} \$ のある置き換え文字を組み立てる
    func expand(_ rep: [UInt16], _ s: [UInt16], _ caps: [Int]) throws -> [UInt16] {
        var o: [UInt16] = []
        var i = 0
        while i < rep.count {
            let c = rep[i]
            if c == 92, i + 1 < rep.count { o.append(rep[i + 1]); i += 2; continue }   // \
            if c == 36 {   // $
                i += 1
                var g = -1
                if i < rep.count, rep[i] == 123 {   // {name}
                    var n: [UInt16] = []
                    i += 1
                    while i < rep.count, rep[i] != 125 { n.append(rep[i]); i += 1 }
                    i += 1
                    guard let gi = names[String(decoding: n, as: UTF16.self)] else { throw BadPattern(message: "No group with name {\(String(decoding: n, as: UTF16.self))}") }
                    g = gi
                } else {
                    guard i < rep.count, rep[i] >= 48, rep[i] <= 57 else { throw BadPattern(message: "Illegal group reference") }
                    g = Int(rep[i] - 48); i += 1
                    while i < rep.count, rep[i] >= 48, rep[i] <= 57, g * 10 + Int(rep[i] - 48) <= groupCount { g = g * 10 + Int(rep[i] - 48); i += 1 }
                }
                guard g <= groupCount else { throw BadPattern(message: "No group \(g)") }
                let a = caps[g * 2], b = caps[g * 2 + 1]
                if a >= 0 { o += s[a..<b] }
                continue
            }
            o.append(c); i += 1
        }
        return o
    }

    func replace(_ s: [UInt16], _ rep: [UInt16], all: Bool) throws -> [UInt16] {
        var o: [UInt16] = []
        var last = 0, from = 0
        while from <= s.count, let c = find(s, from: from) {
            o += s[last..<c[0]]
            o += try expand(rep, s, c)
            last = c[1]
            from = c[1] == c[0] ? c[1] + 1 : c[1]
            if c[1] == c[0] && c[0] < s.count { o.append(s[c[0]]); last = c[0] + 1 }
            if !all { break }
        }
        if last <= s.count { o += s[last...] }
        return o
    }

    // MARK: 大文字・小文字（Unicode。1 文字が 1 文字になるものだけ）

    static func lowerCP(_ c: UInt32) -> UInt32 {
        if c < 128 { return (c >= 65 && c <= 90) ? c + 32 : c }
        guard let u = Unicode.Scalar(c) else { return c }
        let m = u.properties.lowercaseMapping.unicodeScalars
        return m.count == 1 ? m.first!.value : c
    }
    static func upperCP(_ c: UInt32) -> UInt32 {
        if c < 128 { return (c >= 97 && c <= 122) ? c - 32 : c }
        guard let u = Unicode.Scalar(c) else { return c }
        let m = u.properties.uppercaseMapping.unicodeScalars
        return m.count == 1 ? m.first!.value : c
    }
    static func lower16(_ c: UInt16) -> UInt16 {
        if c < 128 { return (c >= 65 && c <= 90) ? c + 32 : c }
        if isHigh(c) || isLow(c) { return c }
        let v = lowerCP(UInt32(c)); return v <= 0xffff ? UInt16(v) : c
    }
    static func upper16(_ c: UInt16) -> UInt16 {
        if c < 128 { return (c >= 97 && c <= 122) ? c - 32 : c }
        if isHigh(c) || isLow(c) { return c }
        let v = upperCP(UInt32(c)); return v <= 0xffff ? UInt16(v) : c
    }
    static func title16(_ c: UInt16) -> UInt16? {
        if c < 128 || isHigh(c) || isLow(c) { return nil }
        guard let u = Unicode.Scalar(UInt32(c)) else { return nil }
        let m = u.properties.titlecaseMapping.unicodeScalars
        return m.count == 1 && m.first!.value <= 0xffff ? UInt16(m.first!.value) : nil
    }
}

func lower(_ c: UInt16) -> UInt16? { (c >= 65 && c <= 90) ? c + 32 : c }
func upper(_ c: UInt16) -> UInt16? { (c >= 97 && c <= 122) ? c - 32 : c }
