// JIT.swift — よく呼ばれるメソッドを wasm に変えて速くする（段階 1: 数と、数の配列だけ）
//
// しくみ:
//   ・メソッドが JIT.threshold 回呼ばれるか、ループを何周もしたら、命令を wasm の関数 1 つに書き換える。
//     ページ（JS）の dexvm.jit がそれを WebAssembly.Module にして、同じメモリを使って動かす。
//   ・レジスタは wasm の局所変数（i64）に置く。値の入れ方は解釈する時と同じ（int は符号を広げる・float はビットのまま）。
//   ・オブジェクトは扱わない。入口で、レジスタにあるオブジェクトに番号（1〜）を付けて「表」に書く。
//     wasm は番号だけを動かし、配列なら表の「先頭アドレス・数・型」で中身を読み書きする。
//   ・変えられない命令（呼び出し・フィールド・new など）や、例外になる所（範囲の外・0 で割る・null）に来たら、
//     レジスタをメモリに書き戻して「この pc から続けて」と返す。続きは今までどおり解釈する（間違えても遅くなるだけ）。
//   ・ループは 4096 周ごとに一度出て、ほかのスレッドに順番をゆずってから、同じ所に戻る。
//
// 作業用のメモリ（scr = レジスタの上の空き。p + top）:
//   scr + 0         戻り値（i64）
//   scr + 8・12     0（番号 0 = オブジェクトでない、の表の型・幅）
//   scr + 16*k      k 番のオブジェクト: 先頭アドレス(i32)・数(i32)・型の文字(i32)・幅(i32)。数の配列でなければ型は 0（オブジェクトの配列は 'L'）
//   scr + ORIG      レジスタごとのオブジェクトの番号（i32 × regs）。ORIG = 16 * (regs + 1)
//   scr + ORIG + 4*regs  回ったループの数（i32）

public final class JitCode {
    public let id: Int32
    let bytes: UnsafeMutableRawPointer
    let len: Int32
    /// pc → ブロックの番号（ブロックの頭でなければ -1）
    let blockOf: [Int32]
    let blockPC: [Int]
    let regs: Int
    /// メソッドの入口から使ってよいか（false ならループの所からだけ使う）
    let entryOK: Bool
    var runs = 0, bails = 0
    init(id: Int32, wasm: [UInt8], blockOf: [Int32], blockPC: [Int], regs: Int, entryOK: Bool) {
        self.entryOK = entryOK
        self.id = id
        let mem = UnsafeMutableRawPointer.allocate(byteCount: max(wasm.count, 1), alignment: 8)
        wasm.withUnsafeBytes { mem.copyMemory(from: $0.baseAddress!, byteCount: wasm.count) }
        bytes = mem
        len = Int32(wasm.count)
        self.blockOf = blockOf; self.blockPC = blockPC; self.regs = regs
    }
}

public enum JIT {
    /// ページの dexvm.jit（id・wasm の場所・長さ・fp・scr・入るブロック → 結果）。nil なら JIT は使わない
    public static var hook: ((Int32, UnsafeRawPointer, Int32, UnsafeMutablePointer<Int64>, UnsafeMutableRawPointer, Int32) -> Int32)?
    /// スレッドあり（共有メモリ）か
    public static var shared = false
    public static var on = true
    /// 変えたメソッド・やめたメソッドを書き出す（ページの ?jit=2）
    public static var verbose = false
    public static var log: ((String) -> Void)?
    static let threshold = 400
    static var nextId: Int32 = 1
    public static var compiled = 0, rejected = 0, bailOff = 0
    /// wasm に書くのにかかった時間（ns）・書いた大きさの合計・ページが今は使わないと言った回数（-4）
    public static var compileNs: Int64 = 0, wasmBytes = 0, deferred = 0
    static let maxRegs = 240

    public static var active: Bool { on && hook != nil }

    /// m を wasm に変える。変えられなければ jitState = 2
    static func compile(_ m: VMMethod) {
        m.jitState = 2
        guard let code = m.code, code.registersSize <= maxRegs, code.insns.count < 20000, code.insns.count > 0 else { rejected += 1; return }
        var c = JitCompiler(cu: code.insns, regs: code.registersSize)
        guard let wasm = c.compile() else { rejected += 1; return }
        let j = JitCode(id: nextId, wasm: wasm, blockOf: c.blockOfPC, blockPC: c.blocks, regs: code.registersSize, entryOK: c.entryOK)
        nextId &+= 1
        m.jit = j
        m.jitState = 1
        compiled += 1
        wasmBytes += wasm.count
        if verbose { log?("[jit] 変えた: \(m.fullName)（\(code.insns.count) → \(wasm.count) バイト\(c.entryOK ? "" : "・ループだけ")）") }
    }
}

// MARK: - 動かす

extension VM {
    /// j を block から動かす。返り値: -1 = return した（retP に値）、それ以外 = 続きを解釈する pc
    func jitRun(_ m: VMMethod, _ j: JitCode, base: Int, top: Int, block: Int32) throws -> Int {
        guard let hook = JIT.hook else { return j.blockPC[Int(block)] }
        let n = j.regs
        let fp = p + base, fr = r + base
        let scr = UnsafeMutableRawPointer(p + top)
        let orig = scr + 16 &* (n &+ 1)
        var blk = block
        while true {
            // 入口: レジスタのオブジェクトに番号を付けて表を作る
            scr.storeBytes(of: UInt64(0), toByteOffset: 8, as: UInt64.self)
            var nobj = 0
            var i = 0
            while i < n {
                var id: Int32 = 0
                if let o = fr[i] {
                    var k = 0
                    while k < nobj { if r[top &+ k] === o { id = Int32(k &+ 1); break }; k &+= 1 }
                    if id == 0 {
                        r[top &+ nobj] = o
                        nobj &+= 1
                        id = Int32(nobj)
                        let e = scr + 16 &* nobj
                        var b: UInt32 = 0, cnt: Int32 = 0, kind: Int32 = 0, width: Int32 = 0
                        if o.cls.isArray {
                            let a = unsafeDowncast(o, to: VMArray.self)
                            cnt = Int32(truncatingIfNeeded: a.count)
                            if a.isRef { kind = 0x4c } else {
                                b = UInt32(truncatingIfNeeded: UInt(bitPattern: a.p.base))
                                kind = Int32(a.p.kind); width = Int32(a.p.width)
                            }
                        }
                        e.storeBytes(of: b, toByteOffset: 0, as: UInt32.self)
                        e.storeBytes(of: cnt, toByteOffset: 4, as: Int32.self)
                        e.storeBytes(of: kind, toByteOffset: 8, as: Int32.self)
                        e.storeBytes(of: width, toByteOffset: 12, as: Int32.self)
                    }
                }
                orig.storeBytes(of: id, toByteOffset: 4 &* i, as: Int32.self)
                i &+= 1
            }
            let res = hook(j.id, UnsafeRawPointer(j.bytes), j.len, fp, scr, blk)
            j.runs &+= 1
            if res == -1 {
                let loops = Int(orig.load(fromByteOffset: 4 &* n, as: Int32.self))
                executed &+= loops &* 16 &+ 8
                retP = scr.load(as: Int64.self)
                var k = 0
                while k < nobj { r[top &+ k] = nil; k &+= 1 }
                return -1
            }
            if res == -4 {
                // ページが「このスレッドでは今は解釈して」と言った（Worker ごとに Module を作りすぎないため。変えたものは捨てない）
                var k = 0
                while k < nobj { r[top &+ k] = nil; k &+= 1 }
                JIT.deferred &+= 1
                return j.blockPC[Int(blk)]
            }
            if res < -1 {
                // ページで wasm にできなかった（何も動かしていない）
                var k = 0
                while k < nobj { r[top &+ k] = nil; k &+= 1 }
                m.jit = nil; m.jitState = 2; JIT.rejected &+= 1
                if res == -3 { JIT.on = false }
                return j.blockPC[Int(blk)]
            }
            let loops = Int(orig.load(fromByteOffset: 4 &* n, as: Int32.self))
            executed &+= loops &* 16 &+ 8
            // wasm がレジスタを fp と表に書き戻した。オブジェクトのレジスタを戻す
            i = 0
            while i < n {
                let o = Int(orig.load(fromByteOffset: 4 &* i, as: Int32.self))
                if o == 0 { if fr[i] != nil { fr[i] = nil } } else { fr[i] = r[top &+ o &- 1] }
                i &+= 1
            }
            var k = 0
            while k < nobj { r[top &+ k] = nil; k &+= 1 }
            if res & 1 == 1 {
                // ループを回し続けている: 順番をゆずってから同じ所に戻る
                blk = res >> 1
                if executed >= yieldAt { checkYield() }
                if executed >= watchNext { try watchCheck() }
                continue
            }
            j.bails &+= 1
            if j.bails > 64 && j.bails &* 4 > j.runs {
                // ほとんど途中で解釈に戻っている: もう使わない
                m.jit = nil; m.jitState = 2; JIT.bailOff &+= 1
                if JIT.verbose { log("[jit] やめた: \(m.fullName)（\(j.runs) 回のうち \(j.bails) 回、途中で戻った。最後は pc \(res >> 1)）") }
            }
            return Int(res >> 1)
        }
    }
}

// MARK: - wasm を書く

struct JitCompiler {
    let cu: [UInt16]
    let n: Int
    var blocks: [Int] = []        // ブロックの頭の pc
    var blockOfPC: [Int32] = []
    var out: [UInt8] = []
    var labels: [Int] = []        // 開いている block・loop・if（番号）
    var nextLabel = 0
    var LOOP = 0, EXIT = 0
    var entryOK = true

    init(cu: [UInt16], regs: Int) { self.cu = cu; self.n = regs }

    // 局所変数の番号
    var FP: UInt32 { 0 }
    var SCR: UInt32 { 1 }
    var ENTRY: UInt32 { 2 }
    func V(_ r: Int) -> UInt32 { UInt32(3 + r) }
    func O(_ r: Int) -> UInt32 { UInt32(3 + n + r) }
    var BLK: UInt32 { UInt32(3 + 2 * n) }
    var BUDGET: UInt32 { BLK + 1 }
    var CODE: UInt32 { BLK + 2 }
    var T0: UInt32 { BLK + 3 }
    var T1: UInt32 { BLK + 4 }
    var L0: UInt32 { BLK + 5 }
    var F0: UInt32 { BLK + 6 }
    var F1: UInt32 { BLK + 7 }
    var D0: UInt32 { BLK + 8 }
    var D1: UInt32 { BLK + 9 }
    var ORIG: UInt32 { UInt32(16 * (n + 1)) }

    // MARK: 書く道具
    mutating func b(_ x: UInt8...) { out += x }
    mutating func u(_ v: UInt32) { var v = v; repeat { var x = UInt8(v & 0x7f); v >>= 7; if v != 0 { x |= 0x80 }; out.append(x) } while v != 0 }
    mutating func s(_ v: Int64) {
        var v = v
        while true {
            let x = UInt8(v & 0x7f); v >>= 7
            if (v == 0 && x & 0x40 == 0) || (v == -1 && x & 0x40 != 0) { out.append(x); return }
            out.append(x | 0x80)
        }
    }
    mutating func get(_ l: UInt32) { b(0x20); u(l) }
    mutating func set(_ l: UInt32) { b(0x21); u(l) }
    mutating func tee(_ l: UInt32) { b(0x22); u(l) }
    mutating func i32(_ v: Int32) { b(0x41); s(Int64(v)) }
    mutating func i64(_ v: Int64) { b(0x42); s(v) }
    mutating func mem(_ op: UInt8, _ align: UInt32, _ off: UInt32) { b(op); u(align); u(off) }
    mutating func open(_ op: UInt8, _ type: UInt8 = 0x40) -> Int { b(op, type); nextLabel += 1; labels.append(nextLabel); return nextLabel }
    mutating func end() { b(0x0b); labels.removeLast() }
    func depth(_ l: Int) -> UInt32 { UInt32(labels.count - 1 - labels.lastIndex(of: l)!) }
    mutating func br(_ l: Int) { b(0x0c); u(depth(l)) }

    // レジスタ
    mutating func gi(_ r: Int) { get(V(r)); b(0xa7) }
    mutating func gl(_ r: Int) { get(V(r)) }
    mutating func gf(_ r: Int) { get(V(r)); b(0xa7, 0xbe) }
    mutating func gd(_ r: Int) { get(V(r)); b(0xbf) }
    mutating func num(_ r: Int) { set(V(r)); i32(0); set(O(r)) }
    mutating func si(_ r: Int) { b(0xac); num(r) }   // 積んだ i32 → int
    mutating func sl(_ r: Int) { num(r) }
    mutating func sf(_ r: Int) { b(0xbc, 0xad); num(r) }
    mutating func sd(_ r: Int) { b(0xbd); num(r) }

    /// その pc から解釈に戻る
    mutating func bail(_ pc: Int) { i32(Int32(pc * 2)); set(CODE); br(EXIT) }
    /// cond（i32）が 0 でなければ解釈に戻る
    mutating func bailIf(_ pc: Int) { _ = open(0x04); bail(pc); end() }

    /// target へ飛ぶ。後ろへ戻る時は回った数を数え、多ければ一度出る
    mutating func goTo(_ target: Int, from pc: Int) {
        let bi = Int32(blockOfPC[target])
        if target <= pc {
            get(BUDGET); i32(1); b(0x6a); tee(BUDGET); i32(4096); b(0x4f)
            _ = open(0x04)
            i32(bi * 2 + 1); set(CODE); br(EXIT)
            end()
        }
        i32(bi); set(BLK); br(LOOP)
    }

    // MARK: 命令の形

    func length(_ pc: Int) -> Int {
        let w = cu[pc], op = Int(w & 0xff)
        if op == 0 {
            switch w {
            case 0x0100: return 4 + Int(cu[pc + 1]) * 2
            case 0x0200: return 2 + Int(cu[pc + 1]) * 4
            case 0x0300:
                let width = Int(cu[pc + 1]), count = Int(cu[pc + 2]) | Int(cu[pc + 3]) << 16
                return 4 + (count * width + 1) / 2
            default: return 1
            }
        }
        switch op {
        case 0x02, 0x05, 0x08, 0x13, 0x15, 0x16, 0x19, 0x1a, 0x1c, 0x1f, 0x20, 0x22, 0x23, 0x29: return 2
        case 0x03, 0x06, 0x09, 0x14, 0x17, 0x1b, 0x24, 0x25, 0x26, 0x2a, 0x2b, 0x2c: return 3
        case 0x18: return 5
        case 0x2d...0x3d, 0x44...0x6d, 0x90...0xaf, 0xd0...0xe2, 0xfe, 0xff: return 2
        case 0x6e...0x72, 0x74...0x78, 0xfc, 0xfd: return 3
        case 0xfa, 0xfb: return 4
        default: return 1
        }
    }
    func isPayload(_ pc: Int) -> Bool { cu[pc] == 0x0100 || cu[pc] == 0x0200 || cu[pc] == 0x0300 }
    func i32at(_ pc: Int) -> Int32 { Int32(bitPattern: UInt32(cu[pc]) | UInt32(cu[pc + 1]) << 16) }

    /// switch の飛び先（値・pc）
    func switchCases(_ pc: Int) -> [(Int32, Int)]? {
        let op = cu[pc] & 0xff
        let t = pc + Int(i32at(pc + 1))
        guard t > 0, t + 1 < cu.count else { return nil }
        let size = Int(cu[t + 1])
        var r: [(Int32, Int)] = []
        if op == 0x2b {
            guard cu[t] == 0x0100, t + 4 + size * 2 <= cu.count else { return nil }
            let first = i32at(t + 2)
            for k in 0..<size { r.append((first &+ Int32(k), pc + Int(i32at(t + 4 + k * 2)))) }
        } else {
            guard cu[t] == 0x0200, t + 2 + size * 4 <= cu.count else { return nil }
            for k in 0..<size { r.append((i32at(t + 2 + k * 2), pc + Int(i32at(t + 2 + size * 2 + k * 2)))) }
        }
        return r
    }

    /// 飛び先（なければ空）
    func targets(_ pc: Int) -> [Int]? {
        let w = cu[pc], op = w & 0xff
        switch op {
        case 0x28: return [pc + Int(Int8(truncatingIfNeeded: w >> 8))]
        case 0x29: return [pc + Int(Int16(bitPattern: cu[pc + 1]))]
        case 0x2a: return [pc + Int(i32at(pc + 1))]
        case 0x32...0x3d: return [pc + Int(Int16(bitPattern: cu[pc + 1]))]
        case 0x2b, 0x2c: return switchCases(pc)?.map { $0.1 }
        default: return []
        }
    }

    // MARK: 全体

    mutating func compile() -> [UInt8]? {
        // 命令の頭と、ブロックの頭
        var isInsn = [Bool](repeating: false, count: cu.count)
        var leader = [Bool](repeating: false, count: cu.count + 1)
        leader[0] = true
        var pc = 0
        var supported = 0
        while pc < cu.count {
            let len = length(pc)
            guard pc + len <= cu.count else { return nil }
            if cu[pc] & 0xff == 0 && isPayload(pc) { pc += len; continue }
            isInsn[pc] = true
            guard let ts = targets(pc) else { return nil }
            for t in ts { guard t >= 0 && t < cu.count else { return nil }; leader[t] = true }
            let op = cu[pc] & 0xff
            if !ts.isEmpty || (0x0e...0x11).contains(op) || op == 0x27 { leader[pc + len] = true }
            if JitCompiler.handles(op) { supported += 1 }
            pc += len
        }
        guard supported >= 3 else { return nil }
        blockOfPC = [Int32](repeating: -1, count: cu.count)
        for p in 0..<cu.count where leader[p] && isInsn[p] {
            blockOfPC[p] = Int32(blocks.count); blocks.append(p)
        }
        for p in 0..<cu.count where leader[p] && !isInsn[p] && !isPayload(p) && p != 0 {
            // 命令の途中を指している
            if blockOfPC.indices.contains(p) && blockOfPC[p] < 0 { return nil }
        }
        // 飛び先がすべて命令の頭か
        for p in 0..<cu.count where isInsn[p] {
            for t in targets(p) ?? [] where blockOfPC[t] < 0 { return nil }
        }
        // 変えられない命令が「よく通る所」にあるか調べる。
        // 例外を作って投げるだけのブロック（throw で終わる）・例外を受けるブロック（move-exception）は通らないものとみなす
        var hotBad: [Int] = []
        for (bi, start) in blocks.enumerated() {
            let stop = bi + 1 < blocks.count ? blocks[bi + 1] : cu.count
            var q = start, bad: [Int] = [], cold = false
            while q < stop {
                if isInsn[q] {
                    let op = cu[q] & 0xff
                    if op == 0x27 || op == 0x0d { cold = true }
                    if !JitCompiler.handles(op) { bad.append(q) }
                }
                q += length(q)
            }
            if !cold { hotBad += bad }
        }
        if !hotBad.isEmpty {
            // 変えられない命令の無いループがあれば、そこからだけ使う
            var loopOK = false
            for q in 0..<cu.count where isInsn[q] {
                for t in targets(q) ?? [] where t <= q {
                    if !hotBad.contains(where: { $0 >= t && $0 <= q }) { loopOK = true }
                }
            }
            if !loopOK { return nil }
            entryOK = false
        }
        let nb = blocks.count

        // 関数の中身
        out = []
        // 入口: レジスタと、オブジェクトの番号を読む
        for r in 0..<n { get(FP); mem(0x29, 3, UInt32(8 * r)); set(V(r)) }
        for r in 0..<n { get(SCR); mem(0x28, 2, ORIG + UInt32(4 * r)); set(O(r)) }
        get(ENTRY); set(BLK)
        EXIT = open(0x02)
        LOOP = open(0x03)
        var caseLabels: [Int] = []
        for _ in 0..<nb { caseLabels.append(open(0x02)) }
        caseLabels.reverse()   // caseLabels[i] = ブロック i の label（i=0 が一番内側）
        get(BLK); b(0x0e); u(UInt32(nb)); for i in 0..<nb { u(UInt32(i)) }; u(0)
        for bi in 0..<nb {
            end()   // ここからブロック bi
            var p = blocks[bi]
            let stop = bi + 1 < nb ? blocks[bi + 1] : cu.count
            var fell = true
            while p < stop {
                if !isInsn[p] { p += length(p); continue }
                if !emit(p) { fell = false; break }
                p += length(p)
            }
            if fell {
                // 次のブロックへ流れる
                var q = p
                while q < cu.count && !isInsn[q] { q += length(q) }
                if q < cu.count { goTo(q, from: p - 1) } else { b(0x00) }
            }
        }
        end()      // loop
        b(0x00)    // ここには来ない
        end()      // exit
        // 出口: レジスタと番号を書き戻す
        for r in 0..<n { get(FP); get(V(r)); mem(0x37, 3, UInt32(8 * r)) }
        for r in 0..<n { get(SCR); get(O(r)); mem(0x36, 2, ORIG + UInt32(4 * r)) }
        get(SCR); get(BUDGET); mem(0x36, 2, ORIG + UInt32(4 * n))
        get(CODE)
        b(0x0b)
        guard labels.isEmpty else { return nil }

        // 局所変数: v は i64 × n、番号は i32 × n と BLK・BUDGET・CODE・T0・T1、L0、F0・F1、D0・D1
        var body: [UInt8] = []
        func leb(_ v: Int) -> [UInt8] { var v = UInt32(v); var o: [UInt8] = []; repeat { var x = UInt8(v & 0x7f); v >>= 7; if v != 0 { x |= 0x80 }; o.append(x) } while v != 0; return o }
        var decls: [(Int, UInt8)] = []
        if n > 0 { decls.append((n, 0x7e)) }
        decls.append((n + 5, 0x7f))
        decls.append((1, 0x7e))
        decls.append((2, 0x7d))
        decls.append((2, 0x7c))
        body += leb(decls.count)
        for (c, t) in decls { body += leb(c); body.append(t) }
        body += out
        func section(_ id: UInt8, _ c: [UInt8]) -> [UInt8] { [id] + leb(c.count) + c }
        func name(_ s: String) -> [UInt8] { leb(s.utf8.count) + Array(s.utf8) }
        var mod: [UInt8] = [0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0]
        mod += section(1, [1, 0x60, 3, 0x7f, 0x7f, 0x7f, 1, 0x7f])
        let memType: [UInt8] = JIT.shared ? [0x03] + leb(1) + leb(65536) : [0x00] + leb(1)
        mod += section(2, [1] + name("e") + name("m") + [0x02] + memType)
        mod += section(3, [1, 0])
        mod += section(7, [1] + name("f") + [0x00, 0])
        mod += section(10, [1] + leb(body.count) + body)
        return mod
    }

    /// 変えられる命令か（ほかは「解釈に戻る」所になる）
    static func handles(_ op: UInt16) -> Bool {
        switch op {
        case 0x00...0x09, 0x0e...0x10, 0x12...0x19, 0x21, 0x28...0x3d, 0x44, 0x45, 0x47...0x4c, 0x4e...0x51, 0x7b...0xa9, 0xab...0xae, 0xb0...0xc9, 0xcb...0xce, 0xd0...0xe2:
            return true
        default: return false
        }
    }

    /// 命令 1 つを書く。false = ここでブロックが終わる（この後は来ない）
    mutating func emit(_ pc: Int) -> Bool {
        let w = cu[pc], op = w & 0xff
        let a8 = Int(w >> 8), a4 = Int((w >> 8) & 0xf), b4 = Int(w >> 12)
        let w1 = pc + 1 < cu.count ? cu[pc + 1] : 0
        let b8 = Int(w1 & 0xff), c8 = Int(w1 >> 8)
        func reg16(_ k: Int) -> Int { Int(cu[pc + k]) }
        switch op {
        case 0x00: return true
        case 0x01, 0x04: gl(b4); sl(a4)
        case 0x02, 0x05: gl(reg16(1)); sl(a8)
        case 0x03, 0x06: gl(reg16(2)); sl(reg16(1))
        case 0x07, 0x08, 0x09:
            let (d, s) = op == 0x07 ? (a4, b4) : op == 0x08 ? (a8, reg16(1)) : (reg16(1), reg16(2))
            guard d < n && s < n else { bail(pc); return false }
            get(V(s)); set(V(d)); get(O(s)); set(O(d))
        case 0x0e:
            get(SCR); get(BUDGET); mem(0x36, 2, ORIG + UInt32(4 * n))
            i32(-1); b(0x0f); return false
        case 0x0f, 0x10:
            get(SCR); gl(a8); mem(0x37, 3, 0)
            get(SCR); get(BUDGET); mem(0x36, 2, ORIG + UInt32(4 * n))
            i32(-1); b(0x0f); return false
        case 0x12: i32(Int32(Int16(bitPattern: w) >> 12)); si(a4)
        case 0x13: i32(Int32(Int16(bitPattern: w1))); si(a8)
        case 0x14: i32(i32at(pc + 1)); si(a8)
        case 0x15: i32(Int32(bitPattern: UInt32(w1) << 16)); si(a8)
        case 0x16: i64(Int64(Int16(bitPattern: w1))); sl(a8)
        case 0x17: i64(Int64(i32at(pc + 1))); sl(a8)
        case 0x18:
            var v: UInt64 = 0
            for k in 0..<4 { v |= UInt64(cu[pc + 1 + k]) << (16 * UInt64(k)) }
            i64(Int64(bitPattern: v)); sl(a8)
        case 0x19: i64(Int64(Int16(bitPattern: w1)) << 48); sl(a8)
        case 0x21: // array-length（数の配列・オブジェクトの配列。配列でなければ戻る）
            entry(b4)
            get(T0); mem(0x28, 2, 8); b(0x45); bailIf(pc)
            get(T0); mem(0x28, 2, 4); si(a4)
        case 0x28, 0x29, 0x2a:
            goTo(targets(pc)![0], from: pc); return false
        case 0x2b:
            let cs = switchCases(pc)!
            if cs.count > 512 { bail(pc); return false }
            gi(a8); i32(cs.first?.0 ?? 0); b(0x6b); set(T0)
            let dflt = open(0x02)
            var ls: [Int] = []
            for _ in 0..<cs.count { ls.append(open(0x02)) }
            get(T0); b(0x0e); u(UInt32(cs.count)); for k in 0..<cs.count { u(UInt32(k)) }; u(UInt32(cs.count))
            for k in 0..<cs.count {
                end()
                goTo(cs[k].1, from: pc)
            }
            _ = ls; _ = dflt
            end()
        case 0x2c:
            let cs = switchCases(pc)!
            if cs.count > 512 { bail(pc); return false }
            gi(a8); set(T0)
            for (key, t) in cs {
                get(T0); i32(key); b(0x46)
                _ = open(0x04); goTo(t, from: pc); end()
            }
        case 0x2d, 0x2e:
            gf(b8); set(F0); gf(c8); set(F1)
            i32(-1); i32(0); i32(1); i32(op == 0x2d ? -1 : 1)
            get(F0); get(F1); b(0x5e, 0x1b)
            get(F0); get(F1); b(0x5b, 0x1b)
            get(F0); get(F1); b(0x5d, 0x1b)
            si(a8)
        case 0x2f, 0x30:
            gd(b8); set(D0); gd(c8); set(D1)
            i32(-1); i32(0); i32(1); i32(op == 0x2f ? -1 : 1)
            get(D0); get(D1); b(0x64, 0x1b)
            get(D0); get(D1); b(0x61, 0x1b)
            get(D0); get(D1); b(0x63, 0x1b)
            si(a8)
        case 0x31:
            gl(b8); gl(c8); b(0x55); gl(b8); gl(c8); b(0x53); b(0x6b); si(a8)
        case 0x32, 0x33:
            gl(a4); gl(b4); b(0x51); get(O(a4)); get(O(b4)); b(0x46, 0x71)
            if op == 0x33 { b(0x45) }
            _ = open(0x04); goTo(targets(pc)![0], from: pc); end()
        case 0x34...0x37:
            gi(a4); gi(b4); b([0x48, 0x4e, 0x4a, 0x4c][Int(op - 0x34)])
            _ = open(0x04); goTo(targets(pc)![0], from: pc); end()
        case 0x38...0x3d:
            gi(a8)
            switch op {
            case 0x38: b(0x45)
            case 0x39: break
            case 0x3a: i32(0); b(0x48)
            case 0x3b: i32(0); b(0x4e)
            case 0x3c: i32(0); b(0x4a)
            default: i32(0); b(0x4c)
            }
            _ = open(0x04); goTo(targets(pc)![0], from: pc); end()
        case 0x44, 0x45, 0x47, 0x48, 0x49, 0x4a: // aget（数）
            entry(b8)
            // 型を確かめる
            get(T0); mem(0x28, 2, 8); set(T1)
            switch op {
            case 0x44: get(T1); i32(0x49); b(0x46); get(T1); i32(0x46); b(0x46, 0x72)
            case 0x45: get(T1); i32(0x4a); b(0x46); get(T1); i32(0x44); b(0x46, 0x72)
            case 0x47: get(T1); i32(0x5a); b(0x46)
            case 0x48: get(T1); i32(0x42); b(0x46)
            case 0x49: get(T1); i32(0x43); b(0x46)
            default: get(T1); i32(0x53); b(0x46)
            }
            b(0x45); bailIf(pc)
            address(c8, pc, shift: op == 0x45 ? 3 : op == 0x44 ? 2 : (op == 0x49 || op == 0x4a) ? 1 : 0)
            switch op {
            case 0x44: mem(0x34, 2, 0)
            case 0x45: mem(0x29, 3, 0)
            case 0x47: mem(0x31, 0, 0)
            case 0x48: mem(0x30, 0, 0)
            case 0x49: mem(0x33, 1, 0)
            default: mem(0x32, 1, 0)
            }
            sl(a8)
        case 0x4b, 0x4c, 0x4e, 0x4f, 0x50, 0x51: // aput（数）
            entry(b8)
            let width: Int32 = op == 0x4c ? 8 : op == 0x4b ? 4 : (op == 0x50 || op == 0x51) ? 2 : 1
            get(T0); mem(0x28, 2, 12); i32(width); b(0x47); bailIf(pc)
            address(c8, pc, shift: width == 8 ? 3 : width == 4 ? 2 : width == 2 ? 1 : 0)
            switch op {
            case 0x4c: gl(a8); mem(0x37, 3, 0)
            case 0x4b: gi(a8); mem(0x36, 2, 0)
            case 0x4e: gi(a8); i32(1); b(0x71); mem(0x3a, 0, 0)
            case 0x4f: gi(a8); mem(0x3a, 0, 0)
            default: gi(a8); mem(0x3b, 1, 0)
            }
        case 0x7b...0x8f:
            switch op {
            case 0x7b: i32(0); gi(b4); b(0x6b); si(a4)
            case 0x7c: gi(b4); i32(-1); b(0x73); si(a4)
            case 0x7d: i64(0); gl(b4); b(0x7d); sl(a4)
            case 0x7e: gl(b4); i64(-1); b(0x85); sl(a4)
            case 0x7f: gf(b4); b(0x8c); sf(a4)
            case 0x80: gd(b4); b(0x9a); sd(a4)
            case 0x81: gi(b4); b(0xac); sl(a4)
            case 0x82: gi(b4); b(0xb2); sf(a4)
            case 0x83: gi(b4); b(0xb7); sd(a4)
            case 0x84: gl(b4); b(0xa7); si(a4)
            case 0x85: gl(b4); b(0xb4); sf(a4)
            case 0x86: gl(b4); b(0xb9); sd(a4)
            case 0x87: gf(b4); b(0xfc, 0x00); si(a4)
            case 0x88: gf(b4); b(0xfc, 0x04); sl(a4)
            case 0x89: gf(b4); b(0xbb); sd(a4)
            case 0x8a: gd(b4); b(0xfc, 0x02); si(a4)
            case 0x8b: gd(b4); b(0xfc, 0x06); sl(a4)
            case 0x8c: gd(b4); b(0xb6); sf(a4)
            case 0x8d: gi(b4); b(0xc0); si(a4)
            case 0x8e: gi(b4); i32(0xffff); b(0x71); si(a4)
            default: gi(b4); b(0xc1); si(a4)
            }
        case 0x90...0xaf:
            if !binop(UInt8(op - 0x90), a8, b8, c8, pc) { return false }
        case 0xb0...0xcf:
            if !binop(UInt8(op - 0xb0), a4, a4, b4, pc) { return false }
        case 0xd0...0xd7:
            if !litop(Int(op - 0xd0), a4, b4, Int32(Int16(bitPattern: w1)), pc) { return false }
        case 0xd8...0xe2:
            if !litop(Int(op - 0xd8), a8, b8, Int32(Int8(truncatingIfNeeded: w1 >> 8)), pc) { return false }
        default:
            bail(pc); return false
        }
        return true
    }

    /// 表の k 番の場所（scr + 16 * 番号）を T0 に
    mutating func entry(_ r: Int) {
        get(O(r)); i32(4); b(0x74); get(SCR); b(0x6a); set(T0)
    }
    /// 添え字 c を確かめて、要素のアドレスを積む（T0 は表の場所）
    mutating func address(_ c: Int, _ pc: Int, shift: Int32) {
        gi(c); tee(T1); get(T0); mem(0x28, 2, 4); b(0x4f); bailIf(pc)
        get(T0); mem(0x28, 2, 0); get(T1)
        if shift > 0 { i32(shift); b(0x74) }
        b(0x6a)
    }

    mutating func binop(_ k: UInt8, _ d: Int, _ x: Int, _ y: Int, _ pc: Int) -> Bool {
        switch k {
        case 0x00, 0x01, 0x02, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a:
            gi(x); gi(y)
            b([0x6a, 0x6b, 0x6c, 0, 0, 0x71, 0x72, 0x73, 0x74, 0x75, 0x76][Int(k)]); si(d)
        case 0x03, 0x04:
            gi(y); b(0x45); bailIf(pc)
            if k == 0x03 {
                gi(y); i32(-1); b(0x46)
                _ = open(0x04, 0x7f); i32(0); gi(x); b(0x6b); b(0x05); gi(x); gi(y); b(0x6d); end()
            } else { gi(x); gi(y); b(0x6f) }
            si(d)
        case 0x0b, 0x0c, 0x0d, 0x10, 0x11, 0x12:
            gl(x); gl(y); b([0x7c, 0x7d, 0x7e, 0, 0, 0x83, 0x84, 0x85][Int(k - 0x0b)]); sl(d)
        case 0x13, 0x14, 0x15:
            gl(x); gi(y); b(0xad); b([0x86, 0x87, 0x88][Int(k - 0x13)]); sl(d)
        case 0x0e, 0x0f:
            gl(y); b(0x50); bailIf(pc)
            if k == 0x0e {
                gl(y); i64(-1); b(0x51)
                _ = open(0x04, 0x7e); i64(0); gl(x); b(0x7d); b(0x05); gl(x); gl(y); b(0x7f); end()
            } else { gl(x); gl(y); b(0x81) }
            sl(d)
        case 0x16, 0x17, 0x18, 0x19:
            gf(x); gf(y); b([0x92, 0x93, 0x94, 0x95][Int(k - 0x16)]); sf(d)
        case 0x1b, 0x1c, 0x1d, 0x1e:
            gd(x); gd(y); b([0xa0, 0xa1, 0xa2, 0xa3][Int(k - 0x1b)]); sd(d)
        default:
            // rem-float・rem-double は解釈に任せる
            bail(pc); return false
        }
        return true
    }

    mutating func litop(_ k: Int, _ d: Int, _ x: Int, _ lit: Int32, _ pc: Int) -> Bool {
        switch k {
        case 0: gi(x); i32(lit); b(0x6a)
        case 1: i32(lit); gi(x); b(0x6b)
        case 2: gi(x); i32(lit); b(0x6c)
        case 3:
            if lit == 0 { bail(pc); return false }
            if lit == -1 { i32(0); gi(x); b(0x6b) } else { gi(x); i32(lit); b(0x6d) }
        case 4:
            if lit == 0 { bail(pc); return false }
            gi(x); i32(lit); b(0x6f)
        case 5: gi(x); i32(lit); b(0x71)
        case 6: gi(x); i32(lit); b(0x72)
        case 7: gi(x); i32(lit); b(0x73)
        case 8: gi(x); i32(lit & 31); b(0x74)
        case 9: gi(x); i32(lit & 31); b(0x75)
        default: gi(x); i32(lit & 31); b(0x76)
        }
        si(d)
        return true
    }
}

// MARK: - どこで時間を使っているか（試験用。dexrun の DEXPROF=1）

public enum VMProf {
    nonisolated(unsafe) public static var on = false
    nonisolated(unsafe) static var hits: [ObjectIdentifier: (VMMethod, Int)] = [:]
    nonisolated(unsafe) static var total = 0
    static func hit(_ m: VMMethod) {
        total &+= 1
        let k = ObjectIdentifier(m)
        if let e = hits[k] { hits[k] = (m, e.1 &+ 1) } else { hits[k] = (m, 1) }
    }
    /// 多い順に n 個。JIT にできるか・できない命令も添える
    public static func report(_ n: Int) -> [String] {
        var out = ["[prof] 見本 \(total) 個（20 万命令ごと）"]
        var jitOK = 0, loopOnly = 0, rej = 0
        var opHits: [UInt16: Int] = [:]
        for (_, (m, c)) in hits {
            guard let code = m.code else { continue }
            var jc = JitCompiler(cu: code.insns, regs: code.registersSize)
            let ok = code.registersSize <= JIT.maxRegs && jc.compile() != nil
            if ok { if jc.entryOK { jitOK += c } else { loopOnly += c } } else { rej += c }
            if !ok || !jc.entryOK {
                var seen = Set<UInt16>()
                var pc = 0
                while pc < code.insns.count {
                    let op = code.insns[pc] & 0xff
                    if op == 0 && pc + 1 < code.insns.count && (code.insns[pc] == 0x0100 || code.insns[pc] == 0x0200 || code.insns[pc] == 0x0300) { pc += jc.length(pc); continue }
                    if !JitCompiler.handles(op) { seen.insert(op) }
                    pc += max(1, jc.length(pc))
                }
                for o in seen { opHits[o, default: 0] += c }
            }
        }
        out.append("[prof] JIT にできる \(jitOK)・ループだけ \(loopOnly)・できない \(rej)")
        out.append("[prof] できないメソッドにある命令（見本の数）: " + opHits.sorted { $0.value > $1.value }.prefix(30).map { String($0.key, radix: 16) + ":" + String($0.value) }.joined(separator: " "))
        for (m, c) in hits.values.sorted(by: { $0.1 > $1.1 }).prefix(n) {
            guard let code = m.code else { out.append("[prof] \(c) \(m.fullName)（中身なし）"); continue }
            var jc = JitCompiler(cu: code.insns, regs: code.registersSize)
            let ok = code.registersSize <= JIT.maxRegs && jc.compile() != nil
            out.append("[prof] \(c) \(m.fullName) 命令 \(code.insns.count) \(ok ? (jc.entryOK ? "JIT可" : "ループだけ") : "不可")")
        }
        return out
    }
}
