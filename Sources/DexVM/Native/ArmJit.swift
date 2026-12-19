// ArmJit.swift — .so の機械語（ARM64）を wasm に変えて速くする
//
// しくみ（Java の JIT.swift と同じ入口 JIT.hook を使う。ページの JS は変えない）:
//   ・飛び先の番地ごとに数を数え、何度も来た所から「よく通る所」（領域）を集める。
//     領域は B・B.cond・CBZ・TBZ の飛び先と、BL で呼ぶ関数（中に入れられれば）をたどって集める。
//   ・領域を wasm の関数 1 つに書く: レジスタ x0〜x30・SP は局所変数（i64）、フラグ N Z C V は i32。
//     メモリ（GuestMem の 1MB の塊）は塊の表を引いて読み書きする。
//   ・変えられない命令・メモリの外は「この番地から解釈して」と返す（2）。領域の外へ飛ぶ時は「ここへ飛んだ」と返す（1）。
//     どちらもレジスタとフラグを書き戻してから返すので、続きは今までどおり解釈できる（間違えても遅くなるだけ）。
//   ・後ろへの分岐・呼び出し・戻りを数え、65536 回で一度出る（ほかのスレッドに順番をゆずるため）。
//
// scr（cpu ごとの作業場所）:
//   +0 N  +4 Z  +8 C  +12 V（i32）  +24 出た所の pc（i64）  +32 数えた分岐の数（i32）
//   +40 v0〜v31 の場所（i32）  +48 tpidr（i64）  +56 排他の番地（i64）  +64 cpu（Arm64 の場所）
//
// step63: wasm の SIMD に直せないベクタ命令（飽和つきのシフト・SQDMULL・CLZ・FRECPE など）は、
//   領域から出ずに、その 1 命令だけ解釈に頼む（取り込み e.h = dv_arm_vec(scr, 命令)）。
//   v0〜v31 はいつもメモリにあるので、x のレジスタとフラグを書き戻さずに頼める。
//   頼めるのは x のレジスタ・フラグ・メモリ・pc に触らない形（ベクタとスカラーの Advanced SIMD。コピーの形は除く）だけ。
//   解釈が「その命令は無い」と言ったら（0 以外）、今までどおりそこで出て、解釈が続ける。
//   ページが e.h を渡せる時だけ（dv_jit_helper(1)）。渡せない古いページでは今までどおり出る。

final class ArmRegion {
    let id: Int32
    let bytes: UnsafeMutableRawPointer
    let len: Int32
    let entry: UInt64
    var dead = false
    var hasSIMD = false
    var runs = 0
    init(id: Int32, wasm: [UInt8], entry: UInt64) {
        self.id = id
        self.entry = entry
        let m = UnsafeMutableRawPointer.allocate(byteCount: max(wasm.count, 1), alignment: 8)
        wasm.withUnsafeBytes { m.copyMemory(from: $0.baseAddress!, byteCount: wasm.count) }
        bytes = m
        len = Int32(wasm.count)
    }
}

final class ArmEntry {
    let region: ArmRegion
    let blk: Int32
    var skip: Int32 = 0
    var backoff: Int32 = 0
    init(_ r: ArmRegion, _ b: Int32) { region = r; blk = b }
}

final class ArmJit {
    let mem: GuestMem
    var counts = [UInt16](repeating: 0, count: 65536)
    var cacheKey = [UInt64](repeating: ~0, count: 4096)
    var cacheVal = [ArmEntry?](repeating: nil, count: 4096)
    var entries: [UInt64: ArmEntry] = [:]
    var failed = Set<UInt64>()
    var sinceTick = 0
    static let threshold: UInt16 = 40
    static var regions = 0, insns = 0, runs = 0, bails = 0, deferred = 0, dropped = 0, failedCount = 0, wasmBytes = 0
    static var on = true
    /// ページが SIMD の入った wasm を作れなかった（以後ベクタ命令は解釈する）
    static var noSIMD = false
    /// ページが取り込み e.h（1 命令を解釈に頼む）を渡せる（step63）
    static var helperOK = false
    /// 解釈に頼む形で書いた命令の数・頼んだ回数・頼んだが無い命令だった回数
    static var helperInsns = 0, helperCalls = 0, helperUndef = 0

    /// JIT の中から: scr の cpu で 1 命令（ベクタ）を解釈する。0 = できた、1 = 無い命令など（そこで出る）
    static func vecHelper(_ scr: UnsafeMutableRawPointer, _ insn: UInt32) -> Int32 {
        let raw = scr.load(fromByteOffset: 64, as: UInt.self)
        guard let p = UnsafeRawPointer(bitPattern: raw) else { return 1 }
        let c = Unmanaged<Arm64>.fromOpaque(p).takeUnretainedValue()
        helperCalls &+= 1
        do { try c.simdFP(insn); return 0 } catch { helperUndef &+= 1; return 1 }
    }
    /// 1 命令を解釈に頼めるか（形だけで決める）: x・フラグ・メモリ・pc に触らないベクタ命令
    static func helperShape(_ i: UInt32) -> Bool {
        if i >> 31 == 0 && (i >> 24) & 0x1e == 0x0e {
            // ベクタの Advanced SIMD。コピー（DUP・INS・UMOV・SMOV）の形は x に触るので除く
            if i & 0x9fe0_8400 == 0x0e00_0400 { return false }
            return true
        }
        if (i >> 24) & 0xde == 0x5e {
            // スカラーの Advanced SIMD（d・s などの v のレジスタだけ）。コピーの形は除く
            if i & 0xdfe0_8400 == 0x5e00_0400 { return false }
            return true
        }
        return false
    }

    /// wasm の版で、ページが JIT を使わせている時だけ
    static var usable: Bool { on && JIT.active && MemoryLayout<Int>.size == 4 }

    init(mem: GuestMem) { self.mem = mem }

    /// 分岐した先（c.pc）で呼ぶ。動かしたら true（c.pc が変わっている）
    func run(_ c: Arm64) -> Bool {
        guard let hook = JIT.hook, JIT.on else { return false }
        let pc = c.pc
        let ci = Int(truncatingIfNeeded: (pc >> 2) & 4095)
        var found: ArmEntry? = nil
        if cacheKey[ci] == pc { found = cacheVal[ci] }
        if found == nil {
            let k = Int(truncatingIfNeeded: (pc >> 2) & 0xffff)
            let n = counts[k] &+ 1
            if n < ArmJit.threshold { counts[k] = n; return false }
            counts[k] = 0
            if let e = entries[pc] { found = e }
            else if !failed.contains(pc) { found = compile(pc) }
            guard let e = found else { return false }
            cacheKey[ci] = pc; cacheVal[ci] = e
        }
        guard let e = found else { return false }
        if e.skip > 0 { e.skip -= 1; return false }
        let r = e.region
        if r.dead { cacheKey[ci] = ~0; cacheVal[ci] = nil; entries[pc] = nil; return false }
        let s = c.scr
        s.storeBytes(of: Int32(c.fn ? 1 : 0), toByteOffset: 0, as: Int32.self)
        s.storeBytes(of: Int32(c.fz ? 1 : 0), toByteOffset: 4, as: Int32.self)
        s.storeBytes(of: Int32(c.fc ? 1 : 0), toByteOffset: 8, as: Int32.self)
        s.storeBytes(of: Int32(c.fv ? 1 : 0), toByteOffset: 12, as: Int32.self)
        s.storeBytes(of: c.tpidr, toByteOffset: 48, as: UInt64.self)
        s.storeBytes(of: c.excl, toByteOffset: 56, as: UInt64.self)
        let fp = UnsafeMutableRawPointer(c.x).assumingMemoryBound(to: Int64.self)
        let res = hook(r.id, UnsafeRawPointer(r.bytes), r.len, fp, s, e.blk)
        if res == -4 {
            // このスレッドでは今は作らない、とページが言った: しばらく解釈する
            e.backoff = min(max(e.backoff &* 2, 16), 4096)
            e.skip = e.backoff
            ArmJit.deferred &+= 1
            return false
        }
        if res < 0 {
            // wasm にできなかった（何も動かしていない）
            r.dead = true
            ArmJit.dropped &+= 1
            if r.hasSIMD && !ArmJit.noSIMD {
                ArmJit.noSIMD = true
                JIT.log?("[jit] この端末の wasm は SIMD を使えないので、ベクタ命令は解釈します")
            }
            if JIT.verbose { JIT.log?("[jit] ネイティブの領域を作れません: 0x" + String(r.entry, radix: 16)) }
            return false
        }
        e.backoff = 0
        r.runs &+= 1
        ArmJit.runs &+= 1
        c.fn = s.load(fromByteOffset: 0, as: Int32.self) != 0
        c.fz = s.load(fromByteOffset: 4, as: Int32.self) != 0
        c.fc = s.load(fromByteOffset: 8, as: Int32.self) != 0
        c.fv = s.load(fromByteOffset: 12, as: Int32.self) != 0
        c.tpidr = s.load(fromByteOffset: 48, as: UInt64.self)
        c.excl = s.load(fromByteOffset: 56, as: UInt64.self)
        c.pc = s.load(fromByteOffset: 24, as: UInt64.self)
        let be = Int(s.load(fromByteOffset: 32, as: Int32.self))
        c.steps &+= UInt64(be &* 8 &+ 8)
        sinceTick &+= be &+ 1
        if sinceTick > 40000 { sinceTick = 0; c.tick?() }
        if res == 2 { c.jitRecheck = true; ArmJit.bails &+= 1 }
        return true
    }

    func compile(_ pc: UInt64) -> ArmEntry? {
        var b = ArmRegionBuilder(mem: mem, entry: pc)
        guard let wasm = b.build() else {
            failed.insert(pc); ArmJit.failedCount &+= 1
            return nil
        }
        let r = ArmRegion(id: JIT.nextId, wasm: wasm, entry: pc)
        r.hasSIMD = b.usedSIMD
        JIT.nextId &+= 1
        ArmJit.regions &+= 1
        ArmJit.insns &+= b.insnCount
        ArmJit.wasmBytes &+= wasm.count
        var first: ArmEntry? = nil
        for (lpc, blk) in b.entryBlocks {
            let e = ArmEntry(r, Int32(blk))
            if lpc == pc { first = e }
            if let old = entries[lpc], !old.region.dead, lpc != pc { continue }
            entries[lpc] = e
            let ci = Int(truncatingIfNeeded: (lpc >> 2) & 4095)
            if cacheKey[ci] == lpc { cacheKey[ci] = ~0; cacheVal[ci] = nil }
        }
        if JIT.verbose { JIT.log?("[jit] ネイティブ 0x" + String(pc, radix: 16) + "（\(b.insnCount) 命令 → \(wasm.count) バイト）") }
        return first
    }
}

// MARK: - 領域を集めて wasm を書く

struct ArmRegionBuilder {
    let mem: GuestMem
    let entry: UInt64
    static let maxInsns = 3000
    var insns: [UInt64: UInt32] = [:]
    var leaders = Set<UInt64>()
    var retSites: [UInt64] = []
    var insnCount = 0
    var entryBlocks: [(UInt64, Int)] = []
    var usedSIMD = false

    init(mem: GuestMem, entry: UInt64) { self.mem = mem; self.entry = entry }

    func read(_ p: UInt64) -> UInt32? {
        if p >= Arm64.hostBase || p & 3 != 0 { return nil }
        return try? mem.r32(p)
    }

    /// 命令の種類: 0 = ふつう、1 = 無条件の分岐（続かない）、2 = 条件分岐、3 = 呼ぶ、4 = レジスタへ飛ぶ（続かない）、5 = 呼ぶ（レジスタ）、6 = 止まる
    static func kind(_ i: UInt32) -> (Int, UInt64?) {
        if (i >> 26) & 0x1f == 0x05 {
            let off = sx(UInt64(i & 0x3ffffff) << 2, 28)
            return (i >> 31 == 1 ? 3 : 1, off)
        }
        if (i >> 25) & 0x3f == 0x1a || i >> 24 == 0x54 { return (2, sx(UInt64((i >> 5) & 0x7ffff) << 2, 21)) }
        if (i >> 25) & 0x3f == 0x1b { return (2, sx(UInt64((i >> 5) & 0x3fff) << 2, 16)) }
        if (i >> 25) & 0x7f == 0x6b {
            let opc = (i >> 21) & 0xf
            if opc == 1 || opc == 9 { return (5, nil) }
            return (4, nil)
        }
        if i >> 24 == 0xd4 && (i >> 21) & 7 == 1 { return (6, nil) }   // BRK
        return (0, nil)
    }

    mutating func build() -> [UInt8]? {
        // 1. 集める
        var work: [UInt64] = [entry]
        leaders.insert(entry)
        var calls: [UInt64] = []
        while let start = work.popLast() {
            var p = start
            while true {
                if insns[p] != nil { leaders.insert(p); break }
                guard insnCount < ArmRegionBuilder.maxInsns, let i = read(p) else { break }
                insns[p] = i; insnCount += 1
                let (k, off) = ArmRegionBuilder.kind(i)
                switch k {
                case 1:
                    let t = p &+ off!
                    if read(t) != nil { leaders.insert(t); work.append(t) }
                case 2:
                    let t = p &+ off!
                    if read(t) != nil { leaders.insert(t); work.append(t) }
                    leaders.insert(p &+ 4)
                    p &+= 4; continue
                case 3:
                    let t = p &+ off!
                    if read(t) != nil { calls.append(t) }
                    leaders.insert(p &+ 4); retSites.append(p &+ 4)
                    p &+= 4; continue
                case 5:
                    leaders.insert(p &+ 4); retSites.append(p &+ 4)
                    p &+= 4; continue
                case 0:
                    if !ArmRegionBuilder.supported(i) { leaders.insert(p &+ 4) }
                    p &+= 4; continue
                default: break
                }
                break
            }
            if work.isEmpty && !calls.isEmpty {
                // 呼ぶ関数も入れる（入る分だけ）
                while let t = calls.popLast() {
                    if insns[t] == nil && insnCount < ArmRegionBuilder.maxInsns - 64 { leaders.insert(t); work.append(t); break }
                    leaders.insert(t)
                }
            }
        }
        guard insnCount >= 2 else { return nil }
        // 2. ブロックに分ける（番地の順。続いていない所・頭の所で切る）
        let pcs = insns.keys.sorted()
        var blockStart: [UInt64] = []
        var blockOf: [UInt64: Int] = [:]
        var prev: UInt64 = ~0
        for p in pcs {
            if leaders.contains(p) || prev &+ 4 != p {
                blockOf[p] = blockStart.count
                blockStart.append(p)
            }
            prev = p
        }
        if blockStart.count > 4000 { return nil }
        for (p, bi) in blockOf { entryBlocks.append((p, bi)) }
        // 戻り先の候補（多すぎれば外へ出る）
        var rs: [(UInt64, Int)] = []
        for p in retSites { if let bi = blockOf[p] { rs.append((p, bi)) } }
        if rs.count > 24 { rs = [] }
        // 3. 書く
        var e = ArmEmit(chunks: UInt32(truncatingIfNeeded: UInt(bitPattern: mem.chunks)))
        e.blockOf = blockOf
        e.retSites = rs
        let m = e.module(blockStart: blockStart, insns: insns)
        usedSIMD = e.usesSIMD
        return m
    }

    static func supported(_ i: UInt32) -> Bool {
        var e = ArmEmit(chunks: 0)
        e.dry = true
        e.EXIT = e.open(0x02)
        e.LOOP = e.open(0x03)
        return e.insn(i, at: 0x1000)
    }
}

struct ArmEmit {
    var out: [UInt8] = []
    var labels: [Int] = []
    var nextLabel = 0
    var LOOP = 0, EXIT = 0
    var used: UInt32 = 0, written: UInt32 = 0
    /// 解釈に頼んだ命令の数
    var helpers = 0
    /// 取り込み e.h（0 番の関数）があるなら 1。自分の関数の番号はその分ずれる（step63）
    let fb: UInt32 = ArmJit.helperOK ? 1 : 0
    var blockOf: [UInt64: Int] = [:]
    var retSites: [(UInt64, Int)] = []
    let chunks: UInt32
    var pc: UInt64 = 0
    var usesVR = false
    var usesSIMD = false
    var dry = false

    init(chunks: UInt32) { self.chunks = chunks }

    // 局所変数
    let FP: UInt32 = 0, SCR: UInt32 = 1, ENTRY: UInt32 = 2
    func R(_ r: Int) -> UInt32 { UInt32(3 + r) }
    let T0: UInt32 = 35, T1: UInt32 = 36, T2: UInt32 = 37, T3: UInt32 = 38, EXCL: UInt32 = 39, T4: UInt32 = 40
    let FN: UInt32 = 41, FZ: UInt32 = 42, FC: UInt32 = 43, FV: UInt32 = 44
    let BLK: UInt32 = 45, BUDGET: UInt32 = 46, CODE: UInt32 = 47, H: UInt32 = 48, U0: UInt32 = 49, U1: UInt32 = 50, VR: UInt32 = 51
    let D0: UInt32 = 52, D1: UInt32 = 53, S0: UInt32 = 54, S1: UInt32 = 55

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
    mutating func k64(_ v: UInt64) { i64(Int64(bitPattern: v)) }
    mutating func mem(_ op: UInt8, _ off: UInt32 = 0) { b(op); u(0); u(off) }
    mutating func open(_ op: UInt8, _ type: UInt8 = 0x40) -> Int { b(op, type); nextLabel += 1; labels.append(nextLabel); return nextLabel }
    mutating func end() { b(0x0b); labels.removeLast() }
    func depth(_ l: Int) -> UInt32 { UInt32(labels.count - 1 - labels.lastIndex(of: l)!) }
    mutating func br(_ l: Int) { b(0x0c); u(depth(l)) }
    mutating func ifThen(_ body: (inout ArmEmit) -> Void) { _ = open(0x04); body(&self); end() }

    // MARK: レジスタ
    mutating func x(_ r: Int) { if r == 31 { i64(0) } else { used |= 1 << UInt32(r); get(R(r)) } }
    mutating func xs(_ r: Int) { used |= 1 << UInt32(r); get(R(r)) }
    mutating func xw(_ r: Int, _ sf: Bool) { x(r); if !sf { m32() } }
    mutating func m32() { i64(0xffff_ffff); b(0x83) }
    mutating func setX(_ r: Int) { if r == 31 { b(0x1a) } else { used |= 1 << UInt32(r); written |= 1 << UInt32(r); set(R(r)) } }
    mutating func setXS(_ r: Int) { used |= 1 << UInt32(r); written |= 1 << UInt32(r); set(R(r)) }
    mutating func setR(_ r: Int, _ sf: Bool) { if !sf { m32() }; setX(r) }
    mutating func ones(_ w: Int) { i64(w == 64 ? -1 : 0xffff_ffff) }

    // ベクタのレジスタ（メモリ）
    mutating func vrAddr() { usesVR = true; get(VR) }
    /// 積んだ i64 を v[r] の下に置き、上は 0
    mutating func setVlo(_ r: Int) { set(T4); vrAddr(); get(T4); mem(0x37, UInt32(16 * r)); vrAddr(); i64(0); mem(0x37, UInt32(16 * r + 8)) }
    mutating func vlo(_ r: Int) { vrAddr(); mem(0x29, UInt32(16 * r)) }
    mutating func vhi(_ r: Int) { vrAddr(); mem(0x29, UInt32(16 * r + 8)) }
    mutating func fS(_ r: Int) { vrAddr(); mem(0x2a, UInt32(16 * r)) }
    mutating func fD(_ r: Int) { vrAddr(); mem(0x2b, UInt32(16 * r)) }
    mutating func setFS(_ r: Int) { b(0xbc, 0xad); setVlo(r) }   // f32 → v[r]
    mutating func setFD(_ r: Int) { b(0xbd); setVlo(r) }         // f64 → v[r]

    // MARK: 出る
    mutating func exitConst(_ code: Int32, _ target: UInt64) {
        get(SCR); k64(target); mem(0x37, 24); i32(code); set(CODE); br(EXIT)
    }
    mutating func exitDyn(_ code: Int32, _ l: UInt32) {
        get(SCR); get(l); mem(0x37, 24); i32(code); set(CODE); br(EXIT)
    }
    mutating func bail() { exitConst(2, pc) }
    /// この 1 命令を解釈に頼む（step63）。0 以外が返ったらここで出る
    mutating func vecHelperCall(_ i: UInt32) -> Bool {
        guard ArmJit.helperOK, ArmJit.helperShape(i) else { return false }
        if !dry { ArmJit.helperInsns &+= 1 }
        helpers += 1
        get(SCR); i32(Int32(bitPattern: i)); b(0x10); u(0); bailIf()
        return true
    }
    /// 積んだ i32 が 0 でなければ解釈へ
    mutating func bailIf() { ifThen { $0.bail() } }
    /// 数を増やし、多ければ target（定数か局所変数）へ出る
    mutating func bump(_ target: UInt64?, dyn: UInt32 = 0) {
        get(BUDGET); i32(1); b(0x6a); tee(BUDGET); i32(65536); b(0x4f)
        ifThen { if let t = target { $0.exitConst(1, t) } else { $0.exitDyn(1, dyn) } }
    }
    /// target へ飛ぶ（領域の中ならブロックへ、外なら出る）
    mutating func goTo(_ target: UInt64, count: Bool) {
        if let bi = blockOf[target] {
            if count || target <= pc { bump(target) }
            i32(Int32(bi)); set(BLK); br(LOOP)
        } else {
            exitConst(1, target)
        }
    }

    // MARK: メモリ
    /// T3 の番地を n バイト使えるようにする（H = wasm の番地）。できなければ解釈へ
    mutating func xlate(_ n: Int) {
        if dry { return }
        get(T3); i32(Int32(n)); b(0x10); u(1 + fb); tee(H); b(0x45); bailIf()
    }
    mutating func loadOp(_ n: Int, signed: Bool) -> UInt8 {
        switch n {
        case 1: return signed ? 0x30 : 0x31
        case 2: return signed ? 0x32 : 0x33
        case 4: return signed ? 0x34 : 0x35
        default: return 0x29
        }
    }
    func storeOp(_ n: Int) -> UInt8 { n == 1 ? 0x3c : n == 2 ? 0x3d : n == 4 ? 0x3e : 0x37 }

    // MARK: フラグ
    /// T0 = a、T1 = b（引く時は ~b）、cin: 0・1・-1（C を使う）。答えは T2
    mutating func addc(_ sf: Bool, _ cin: Int, flags: Bool) {
        get(T0); get(T1); b(0x7c)
        if cin == 1 { i64(1); b(0x7c) } else if cin < 0 { get(FC); b(0xad); b(0x7c) }
        set(T2)
        if sf {
            if !flags { return }
            get(T2); i64(0); b(0x53); set(FN)
            get(T2); b(0x50); set(FZ)
            switch cin {
            case 0: get(T2); get(T0); b(0x54)
            case 1: get(T2); get(T0); b(0x58)
            default: get(T2); get(T0); b(0x54); get(FC); get(T2); get(T0); b(0x51); b(0x71); b(0x72)
            }
            set(FC)
            get(T0); get(T2); b(0x85); get(T1); get(T2); b(0x85); b(0x83); i64(0); b(0x53); set(FV)
        } else {
            if flags { get(T2); i64(32); b(0x88); i64(0); b(0x52); set(FC) }
            get(T2); m32(); set(T2)
            if !flags { return }
            get(T2); i64(31); b(0x88); b(0xa7); set(FN)
            get(T2); b(0x50); set(FZ)
            get(T0); get(T2); b(0x85); get(T1); get(T2); b(0x85); b(0x83); i64(31); b(0x88); i64(1); b(0x83); b(0xa7); set(FV)
        }
    }
    /// T2 から N Z、C = V = 0
    mutating func setNZ(_ sf: Bool) {
        if sf { get(T2); i64(0); b(0x53) } else { get(T2); i64(31); b(0x88); i64(1); b(0x83); b(0xa7) }
        set(FN)
        get(T2); if !sf { m32() }; b(0x50); set(FZ)
        i32(0); set(FC); i32(0); set(FV)
    }
    mutating func nzcv(_ v: UInt32) {
        i32(Int32((v >> 3) & 1)); set(FN); i32(Int32((v >> 2) & 1)); set(FZ)
        i32(Int32((v >> 1) & 1)); set(FC); i32(Int32(v & 1)); set(FV)
    }
    /// 条件を i32 で積む
    mutating func cond(_ c: UInt32) {
        switch c >> 1 {
        case 0: get(FZ)
        case 1: get(FC)
        case 2: get(FN)
        case 3: get(FV)
        case 4: get(FC); get(FZ); b(0x45); b(0x71)
        case 5: get(FN); get(FV); b(0x46)
        case 6: get(FZ); b(0x45); get(FN); get(FV); b(0x46); b(0x71)
        default: i32(1)
        }
        if c & 1 == 1 && c != 15 { b(0x45) }
    }

    // MARK: 値を変える
    /// 積んだ値（R(r,sf) の形）をずらす
    mutating func shift(_ type: UInt32, _ amt: Int, _ sf: Bool) {
        if amt == 0 { return }
        if sf {
            i64(Int64(amt))
            switch type { case 0: b(0x86); case 1: b(0x88); case 2: b(0x87); default: b(0x8a) }
        } else {
            b(0xa7); i32(Int32(amt))
            switch type { case 0: b(0x74); case 1: b(0x76); case 2: b(0x75); default: b(0x78) }
            b(0xad)
        }
    }
    mutating func extend(_ option: UInt32, _ sh: Int) {
        switch option {
        case 0: i64(0xff); b(0x83)
        case 1: i64(0xffff); b(0x83)
        case 2: m32()
        case 4: i64(56); b(0x86); i64(56); b(0x87)
        case 5: i64(48); b(0x86); i64(48); b(0x87)
        case 6: i64(32); b(0x86); i64(32); b(0x87)
        default: break
        }
        if sh != 0 { i64(Int64(sh)); b(0x86) }
    }

    // MARK: 1 命令
    /// 書けたら true（false なら何も書いていないので、呼ぶ側が解釈へ戻す）
    mutating func insn(_ i: UInt32, at p: UInt64) -> Bool {
        pc = p
        let op0 = (i >> 25) & 0xf
        switch op0 {
        case 0x8, 0x9: return dpImm(i)
        case 0xa, 0xb: return branchSys(i)
        case 0x4, 0x6, 0xc, 0xe: return loadStore(i)
        case 0x5, 0xd: return dpReg(i)
        case 0x7, 0xf: return simdFP(i)
        default: return false
        }
    }

    mutating func dpImm(_ i: UInt32) -> Bool {
        let sf = i >> 31 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        switch (i >> 23) & 7 {
        case 0, 1:
            let imm = sx(UInt64((i >> 5) & 0x7ffff) << 2 | UInt64((i >> 29) & 3), 21)
            if i >> 31 == 1 { k64((pc & ~0xfff) &+ (imm << 12)) } else { k64(pc &+ imm) }
            setX(rd)
        case 2:
            var imm = UInt64((i >> 10) & 0xfff)
            if (i >> 22) & 1 == 1 { imm <<= 12 }
            let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
            if !s && sf {
                xs(rn); k64(imm); b(sub ? 0x7d : 0x7c); setXS(rd)
                return true
            }
            xs(rn); if !sf { m32() }; set(T0)
            k64(sub ? (sf ? ~imm : ~imm & 0xffff_ffff) : imm); set(T1)
            addc(sf, sub ? 1 : 0, flags: s)
            get(T2)
            if s { setR(rd, sf) } else { setXS(rd) }
        case 4:
            let w = sf ? 64 : 32
            guard let (imm, _) = Arm64.decodeBitMasks((i >> 22) & 1, (i >> 10) & 0x3f, (i >> 16) & 0x3f, true, w) else { return false }
            let opc = (i >> 29) & 3
            xw(rn, sf); k64(imm)
            switch opc { case 0, 3: b(0x83); case 1: b(0x84); default: b(0x85) }
            if opc == 3 { tee(T2); setR(rd, sf); setNZ(sf) } else { setXS(rd) }
        case 5:
            let hw = UInt64((i >> 21) & 3) * 16
            let imm = UInt64((i >> 5) & 0xffff)
            switch (i >> 29) & 3 {
            case 0: k64(~(imm << hw)); setR(rd, sf)
            case 2: k64(imm << hw); setR(rd, sf)
            case 3: x(rd); k64(~(0xffff << hw)); b(0x83); k64(imm << hw); b(0x84); setR(rd, sf)
            default: return false
            }
        case 6:
            let w = sf ? 64 : 32
            let immr = Int((i >> 16) & 0x3f), imms = Int((i >> 10) & 0x3f)
            guard let (wmask, tmask) = Arm64.decodeBitMasks((i >> 22) & 1, UInt32(imms), UInt32(immr), false, w) else { return false }
            if !sf && (immr >= 32 || imms >= 32) { return false }
            // rot = ror(src, immr, w) → T0
            xw(rn, sf)
            if immr != 0 {
                if sf { i64(Int64(immr)); b(0x8a) } else { b(0xa7); i32(Int32(immr)); b(0x78); b(0xad) }
            }
            set(T0)
            switch (i >> 29) & 3 {
            case 0: // SBFM
                xw(rn, sf); i64(Int64(63 - imms)); b(0x86); i64(63); b(0x87)   // top
                k64(~tmask); b(0x83)
                get(T0); k64(wmask & tmask); b(0x83); b(0x84)
            case 1: // BFM
                xw(rd, sf); set(T1)
                get(T1); k64(~wmask); b(0x83); get(T0); k64(wmask); b(0x83); b(0x84)   // bot
                k64(tmask); b(0x83)
                get(T1); k64(~tmask); b(0x83); b(0x84)
            case 2: get(T0); k64(wmask & tmask); b(0x83)
            default: return false
            }
            if !sf { m32() }
            setR(rd, sf)
        case 7:
            let rm = Int((i >> 16) & 31), lsb = Int((i >> 10) & 0x3f)
            let w = sf ? 64 : 32
            if lsb >= w { return false }
            if lsb == 0 { xw(rm, sf) } else {
                xw(rm, sf); i64(Int64(lsb)); b(0x88)
                xw(rn, sf); i64(Int64(w - lsb)); b(0x86); b(0x84)
                if !sf { m32() }
            }
            setR(rd, sf)
        default: return false
        }
        return true
    }

    mutating func branchSys(_ i: UInt32) -> Bool {
        if (i >> 26) & 0x1f == 0x05 {
            let t = pc &+ sx(UInt64(i & 0x3ffffff) << 2, 28)
            if i >> 31 == 1 { k64(pc &+ 4); setXS(30); goTo(t, count: true) } else { goTo(t, count: false) }
            return true
        }
        if (i >> 25) & 0x3f == 0x1a {
            let sf = i >> 31 == 1
            xw(Int(i & 31), sf); b(0x50)
            if (i >> 24) & 1 == 1 { b(0x45) }
            let t = pc &+ sx(UInt64((i >> 5) & 0x7ffff) << 2, 21)
            ifThen { $0.goTo(t, count: false) }
            return true
        }
        if (i >> 25) & 0x3f == 0x1b {
            let bit = Int64((i >> 31) << 5 | (i >> 19) & 0x1f)
            x(Int(i & 31)); i64(bit); b(0x88); i64(1); b(0x83); b(0xa7)
            if (i >> 24) & 1 == 0 { b(0x45) }
            let t = pc &+ sx(UInt64((i >> 5) & 0x3fff) << 2, 16)
            ifThen { $0.goTo(t, count: false) }
            return true
        }
        if i >> 24 == 0x54 {
            if (i >> 4) & 1 == 1 { return false }
            let t = pc &+ sx(UInt64((i >> 5) & 0x7ffff) << 2, 21)
            if i & 0xf == 14 || i & 0xf == 15 { goTo(t, count: false); return true }
            cond(i & 0xf)
            ifThen { $0.goTo(t, count: false) }
            return true
        }
        if i >> 22 == 0x354 { return system(i) }
        if (i >> 25) & 0x7f == 0x6b {
            let opc = (i >> 21) & 0xf
            guard [0, 1, 2, 8, 9].contains(opc) else { return false }
            x(Int((i >> 5) & 31)); set(T3)
            if opc == 1 || opc == 9 { k64(pc &+ 4); setXS(30) }
            bump(nil, dyn: T3)
            for (sp, bi) in retSites {
                get(T3); k64(sp); b(0x51)
                ifThen { $0.i32(Int32(bi)); $0.set($0.BLK); $0.br($0.LOOP) }
            }
            exitDyn(1, T3)
            return true
        }
        return false
    }

    mutating func system(_ i: UInt32) -> Bool {
        let l = (i >> 21) & 1
        let op0 = (i >> 19) & 3, op1 = (i >> 16) & 7, crn = (i >> 12) & 0xf, crm = (i >> 8) & 0xf, op2 = (i >> 5) & 7
        let rt = Int(i & 31)
        if op0 == 0 || op0 == 1 { return true }
        let key = (op0 << 14) | (op1 << 11) | (crn << 7) | (crm << 3) | op2
        let tp: UInt32 = (3 << 14) | (3 << 11) | (13 << 7) | (0 << 3) | 2
        guard key == tp else { return false }
        if l == 1 { get(SCR); mem(0x29, 48); setX(rt) } else { get(SCR); x(rt); mem(0x37, 48) }
        return true
    }

    mutating func dpReg(_ i: UInt32) -> Bool {
        let sf = i >> 31 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let op1 = (i >> 28) & 1, op2 = (i >> 21) & 0xf
        let w = sf ? 64 : 32
        if op1 == 0 {
            if op2 & 8 == 0 {
                let amt = Int((i >> 10) & 0x3f)
                if amt >= w { return false }
                let inv = (i >> 21) & 1 == 1
                let opc = (i >> 29) & 3
                // MOV（ORR rd, xzr, rm）
                if opc == 1 && rn == 31 && !inv && amt == 0 { xw(rm, sf); setR(rd, sf); return true }
                xw(rn, sf)
                xw(rm, sf); shift((i >> 22) & 3, amt, sf)
                if inv { ones(w); b(0x85) }
                switch opc { case 0, 3: b(0x83); case 1: b(0x84); default: b(0x85) }
                if opc == 3 { tee(T2); setR(rd, sf); setNZ(sf) } else { setR(rd, sf) }
            } else if op2 & 1 == 0 {
                let amt = Int((i >> 10) & 0x3f)
                if amt >= w || (i >> 22) & 3 == 3 { return false }
                let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
                if !s && sf {
                    x(rn); x(rm); shift((i >> 22) & 3, amt, sf); b(sub ? 0x7d : 0x7c); setX(rd)
                    return true
                }
                xw(rn, sf); set(T0)
                xw(rm, sf); shift((i >> 22) & 3, amt, sf)
                if sub { ones(w); b(0x85) }
                set(T1)
                addc(sf, sub ? 1 : 0, flags: s)
                get(T2); setR(rd, sf)
            } else {
                let sh = Int((i >> 10) & 7)
                if sh > 4 { return false }
                let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
                xs(rn); if !sf { m32() }; set(T0)
                x(rm); extend((i >> 13) & 7, sh)
                if sub { i64(-1); b(0x85) }
                if !sf { m32() }
                set(T1)
                addc(sf, sub ? 1 : 0, flags: s)
                get(T2)
                if s { setR(rd, sf) } else { setXS(rd) }
            }
            return true
        }
        switch op2 {
        case 0:
            if (i >> 10) & 0x3f != 0 { return false }
            let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
            xw(rn, sf); set(T0)
            xw(rm, sf); if sub { ones(w); b(0x85) }; set(T1)
            addc(sf, -1, flags: s)
            get(T2); setR(rd, sf)
        case 2:
            if (i >> 10) & 1 == 1 || (i >> 4) & 1 == 1 { return false }
            let isImm = (i >> 11) & 1 == 1
            let sub = (i >> 30) & 1 == 1
            cond((i >> 12) & 0xf)
            _ = open(0x04)
            xw(rn, sf); set(T0)
            if isImm { i64(Int64((i >> 16) & 31)) } else { xw(rm, sf) }
            if sub { ones(w); b(0x85) }
            set(T1)
            addc(sf, sub ? 1 : 0, flags: true)
            b(0x05)
            nzcv(i & 0xf)
            end()
        case 4:
            if (i >> 11) & 1 == 1 || (i >> 29) & 1 == 1 { return false }
            let o = ((i >> 30) & 1) << 1 | ((i >> 10) & 1)
            xw(rn, sf)
            xw(rm, sf)
            switch o {
            case 0: break
            case 1: i64(1); b(0x7c)
            case 2: ones(w); b(0x85)
            default: set(T1); i64(0); get(T1); b(0x7d)
            }
            if !sf { m32() }
            cond((i >> 12) & 0xf)
            b(0x1b)
            setR(rd, sf)
        case 6:
            if (i >> 29) & 1 == 1 { return false }
            if (i >> 30) & 1 == 0 {
                let op = (i >> 10) & 0x3f
                switch op {
                case 2, 3:
                    if sf {
                        x(rn); set(T0); x(rm); set(T1)
                        get(T1); b(0x50)
                        _ = open(0x04, 0x7e); i64(0); b(0x05)
                        if op == 3 {
                            get(T0); i64(Int64.min); b(0x51); get(T1); i64(-1); b(0x51); b(0x71)
                            _ = open(0x04, 0x7e); get(T0); b(0x05); get(T0); get(T1); b(0x7f); end()
                        } else { get(T0); get(T1); b(0x80) }
                        end()
                    } else {
                        x(rn); b(0xa7); set(U0); x(rm); b(0xa7); set(U1)
                        get(U1); b(0x45)
                        _ = open(0x04, 0x7f); i32(0); b(0x05)
                        if op == 3 {
                            get(U0); i32(Int32.min); b(0x46); get(U1); i32(-1); b(0x46); b(0x71)
                            _ = open(0x04, 0x7f); get(U0); b(0x05); get(U0); get(U1); b(0x6d); end()
                        } else { get(U0); get(U1); b(0x6e) }
                        end()
                        b(0xad)
                    }
                case 8, 9, 10, 11:
                    let opc: [UInt8] = sf ? [0x86, 0x88, 0x87, 0x8a] : [0x74, 0x76, 0x75, 0x78]
                    if sf { x(rn); x(rm) } else { x(rn); b(0xa7); x(rm); b(0xa7) }
                    b(opc[Int(op - 8)])
                    if !sf { b(0xad) }
                default: return false
                }
                setR(rd, sf)
            } else {
                let opc2 = (i >> 16) & 31
                if opc2 == 1 { return true }
                if opc2 != 0 { return false }
                switch (i >> 10) & 0x3f {
                case 4:
                    if sf { x(rn); b(0x79) } else { x(rn); b(0xa7); b(0x67); b(0xad) }
                    setR(rd, sf)
                default: return false
                }
            }
        default:
            if op2 & 8 != 0 {
                let ra = Int((i >> 10) & 31), o0 = (i >> 15) & 1
                let op = (i >> 21) & 7
                if (i >> 29) & 3 != 0 { return false }
                switch op {
                case 0:
                    x(ra)
                    if sf { x(rn); x(rm) } else { x(rn); m32(); x(rm); m32() }
                    b(0x7e); b(o0 == 0 ? 0x7c : 0x7d)
                    setR(rd, sf)
                case 1, 5:
                    if !sf { return false }
                    x(ra)
                    if op == 1 { x(rn); b(0xa7); b(0xac); x(rm); b(0xa7); b(0xac) } else { x(rn); m32(); x(rm); m32() }
                    b(0x7e); b(o0 == 0 ? 0x7c : 0x7d)
                    setX(rd)
                case 2, 6:
                    if !sf || ra != 31 || o0 != 0 { return false }
                    x(rn); x(rm); b(0x10); u(2 + fb)
                    if op == 2 {
                        x(rn); i64(63); b(0x87); x(rm); b(0x83); b(0x7d)
                        x(rm); i64(63); b(0x87); x(rn); b(0x83); b(0x7d)
                    }
                    setX(rd)
                default: return false
                }
                return true
            }
            return false
        }
        return true
    }

    // MARK: 読み書き
    mutating func loadStore(_ i: UInt32) -> Bool {
        let b2927 = (i >> 27) & 7, v = (i >> 26) & 1 == 1
        let rt = Int(i & 31), rn = Int((i >> 5) & 31)
        if (i >> 24) & 0x3f == 0x08 { return exclusive(i) }
        if i >> 31 == 0 && (i >> 24) & 0x3e == 0x0c && v { return ArmJit.noSIMD ? false : simdLS(i) }
        if (i >> 24) & 0x3b == 0x18 {
            let addr = pc &+ sx(UInt64((i >> 5) & 0x7ffff) << 2, 21)
            let opc = i >> 30
            if opc == 3 && !v { return true }   // PRFM
            if opc == 3 { return false }
            k64(addr); set(T3)
            if v {
                let n = opc == 0 ? 4 : (opc == 1 ? 8 : 16)
                xlate(n)
                if n == 16 { q16load(rt) } else { get(H); mem(loadOp(n, signed: false)); setVlo(rt) }
            } else {
                let n = opc == 1 ? 8 : 4
                xlate(n)
                get(H); mem(loadOp(n, signed: opc == 2)); setX(rt)
            }
            return true
        }
        if b2927 == 5 { return pair(i) }
        guard b2927 == 7 else { return false }
        let size = Int(i >> 30), opc = (i >> 22) & 3
        var post: Int64? = nil, pre = false
        if (i >> 24) & 1 == 1 {
            var scale = size
            if v && opc & 2 != 0 { scale = 4 }
            xs(rn); k64(UInt64((i >> 10) & 0xfff) << UInt64(scale)); b(0x7c); set(T3)
        } else if (i >> 21) & 1 == 0 {
            let imm = Int64(bitPattern: sx(UInt64((i >> 12) & 0x1ff), 9))
            switch (i >> 10) & 3 {
            case 0, 2: xs(rn); i64(imm); b(0x7c); set(T3)
            case 1: xs(rn); set(T3); post = imm
            default: xs(rn); i64(imm); b(0x7c); set(T3); pre = true
            }
        } else if (i >> 10) & 3 == 2 {
            var scale = size
            if v && opc & 2 != 0 { scale = 4 }
            let sh = (i >> 12) & 1 == 1 ? scale : 0
            let option = (i >> 13) & 7
            if option & 2 == 0 { return false }
            xs(rn); x(Int((i >> 16) & 31)); extend(option, sh); b(0x7c); set(T3)
        } else if (i >> 10) & 3 == 0 && !v {
            return atomic(i)
        } else { return false }
        // 書き戻す値（先に取る）
        if let imm = post { xs(rn); i64(imm); b(0x7c); set(T2) }
        if v {
            let n: Int = opc & 2 != 0 ? 16 : 1 << size
            if opc & 2 != 0 && size != 0 { return false }
            let saved = post != nil
            xlate(n)
            if opc & 1 == 1 {
                if n == 16 { q16load(rt) } else { get(H); mem(loadOp(n, signed: false)); setVlo(rt) }
            } else {
                if n == 16 { get(H); vlo(rt); mem(0x37); get(H); vhi(rt); mem(0x37, 8) }
                else { get(H); vlo(rt); mem(storeOp(n)) }
            }
            if saved { get(T2); setXS(rn) } else if pre { get(T3); setXS(rn) }
            return true
        }
        let n = 1 << size
        switch opc {
        case 0:
            xlate(n); get(H); x(rt); mem(storeOp(n))
        case 1:
            xlate(n); get(H); mem(loadOp(n, signed: false)); setX(rt)
        case 2:
            if size == 3 { return post == nil && !pre }  // PRFM
            xlate(n); get(H); mem(loadOp(n, signed: true)); setX(rt)
        default:
            if size >= 2 { return false }
            xlate(n); get(H); mem(loadOp(n, signed: true)); m32(); setX(rt)
        }
        if post != nil { get(T2); setXS(rn) } else if pre { get(T3); setXS(rn) }
        return true
    }

    mutating func q16load(_ rt: Int) {
        vrAddr(); get(H); mem(0x29); mem(0x37, UInt32(16 * rt))
        vrAddr(); get(H); mem(0x29, 8); mem(0x37, UInt32(16 * rt + 8))
    }

    mutating func pair(_ i: UInt32) -> Bool {
        let opc = i >> 30, v = (i >> 26) & 1 == 1, l = (i >> 22) & 1 == 1
        let rt = Int(i & 31), rn = Int((i >> 5) & 31), rt2 = Int((i >> 10) & 31)
        if opc == 3 || (!v && opc == 1 && !l) { return false }
        let scale: Int = v ? 2 + Int(opc) : (opc == 2 ? 3 : 2)
        let n = 1 << scale
        let off = Int64(bitPattern: sx(UInt64((i >> 15) & 0x7f), 7) << UInt64(scale))
        let mode = (i >> 23) & 3
        if mode == 1 { xs(rn); set(T3); xs(rn); i64(off); b(0x7c); set(T2) }
        else { xs(rn); i64(off); b(0x7c); set(T3) }
        xlate(2 * n)
        let un = UInt32(n)
        if v {
            if l {
                if n == 16 {
                    vrAddr(); get(H); mem(0x29); mem(0x37, UInt32(16 * rt))
                    vrAddr(); get(H); mem(0x29, 8); mem(0x37, UInt32(16 * rt + 8))
                    vrAddr(); get(H); mem(0x29, 16); mem(0x37, UInt32(16 * rt2))
                    vrAddr(); get(H); mem(0x29, 24); mem(0x37, UInt32(16 * rt2 + 8))
                } else {
                    get(H); mem(loadOp(n, signed: false)); set(T0)
                    get(H); mem(loadOp(n, signed: false), un); set(T1)
                    get(T0); setVlo(rt); get(T1); setVlo(rt2)
                }
            } else {
                if n == 16 {
                    get(H); vlo(rt); mem(0x37); get(H); vhi(rt); mem(0x37, 8)
                    get(H); vlo(rt2); mem(0x37, 16); get(H); vhi(rt2); mem(0x37, 24)
                } else {
                    get(H); vlo(rt); mem(storeOp(n)); get(H); vlo(rt2); mem(storeOp(n), un)
                }
            }
        } else {
            if l {
                let sg = opc == 1
                get(H); mem(loadOp(n, signed: sg)); set(T0)
                get(H); mem(loadOp(n, signed: sg), un); set(T1)
                get(T0); setX(rt); get(T1); setX(rt2)
            } else {
                get(H); x(rt); mem(storeOp(n)); get(H); x(rt2); mem(storeOp(n), un)
            }
        }
        if mode == 1 { get(T2); setXS(rn) } else if mode == 3 { get(T3); setXS(rn) }
        return true
    }

    mutating func exclusive(_ i: UInt32) -> Bool {
        let size = Int(i >> 30), o2 = (i >> 23) & 1, l = (i >> 22) & 1, o1 = (i >> 21) & 1
        let rs = Int((i >> 16) & 31), rn = Int((i >> 5) & 31), rt = Int(i & 31)
        let n = 1 << size
        let mask: UInt64 = n == 8 ? ~0 : (UInt64(1) << UInt64(n * 8)) - 1
        if o2 == 0 && o1 == 1 { return false }   // LDXP・STXP・CASP
        xs(rn); set(T3)
        if o2 == 1 && o1 == 1 { // CAS
            xlate(n)
            get(H); mem(loadOp(n, signed: false)); set(T0)
            get(T0); x(rs); k64(mask); b(0x83); b(0x51)
            ifThen { $0.get($0.H); $0.x(rt); $0.mem($0.storeOp(n)) }
            get(T0); setX(rs)
            return true
        }
        if o2 == 1 {
            xlate(n)
            if l == 1 { get(H); mem(loadOp(n, signed: false)); setX(rt) } else { get(H); x(rt); mem(storeOp(n)) }
            return true
        }
        if l == 1 {
            xlate(n); get(H); mem(loadOp(n, signed: false)); setX(rt)
            get(T3); set(EXCL)
        } else {
            get(EXCL); get(T3); b(0x51)
            _ = open(0x04)
            xlate(n); get(H); x(rt); mem(storeOp(n)); i64(0); setX(rs)
            b(0x05)
            i64(1); setX(rs)
            end()
            i64(-1); set(EXCL)
        }
        return true
    }

    mutating func atomic(_ i: UInt32) -> Bool {
        let size = Int(i >> 30)
        let rs = Int((i >> 16) & 31), rn = Int((i >> 5) & 31), rt = Int(i & 31)
        let o3 = (i >> 15) & 1, opc = (i >> 12) & 7
        let n = 1 << size
        let mask: UInt64 = n == 8 ? ~0 : (UInt64(1) << UInt64(n * 8)) - 1
        if o3 == 1 && opc != 0 && opc != 4 { return false }
        if o3 == 0 && opc > 3 { return false }
        xs(rn); set(T3)
        xlate(n)
        get(H); mem(loadOp(n, signed: false)); set(T0)
        if o3 == 1 && opc == 4 { get(T0); setX(rt); return true }
        get(H)
        if o3 == 1 { x(rs) } else {
            get(T0); x(rs); k64(mask); b(0x83)
            switch opc {
            case 0: b(0x7c)
            case 1: i64(-1); b(0x85); b(0x83)
            case 2: b(0x85)
            default: b(0x84)
            }
        }
        mem(storeOp(n))
        get(T0); setX(rt)
        return true
    }

    // MARK: 浮動小数点（よく使うものだけ）
    mutating func simdFP(_ i: UInt32) -> Bool {
        if i >> 31 == 0 && (i >> 24) & 0x1e == 0x0e {
            if !ArmJit.noSIMD {
                let save = out.count
                if simdVec(i) { return true }
                out.removeSubrange(save...)
            }
            return vecHelperCall(i)
        }
        if (i >> 24) & 0xde == 0x5e {
            if !ArmJit.noSIMD {
                let save = out.count
                if simdScalar(i) { return true }
                out.removeSubrange(save...)
            }
            return vecHelperCall(i)
        }
        guard (i >> 24) & 0x5f == 0x1e, i >> 29 & 1 == 0 else { return false }
        let type = (i >> 22) & 3
        guard type < 2 else { return false }
        let single = type == 0
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let sf = i >> 31 == 1
        if (i >> 21) & 1 == 0 { return false }
        switch (i >> 10) & 3 {
        case 0:
            if (i >> 10) & 0x3f == 0 {
                let rmode = (i >> 19) & 3, opcode = (i >> 16) & 7
                switch opcode {
                case 0, 1:
                    if rmode != 3 { return false }
                    let signed = opcode == 0
                    if single { fS(rn) } else { fD(rn) }
                    let k: UInt8 = (sf ? 4 : 0) + (single ? 0 : 2) + (signed ? 0 : 1)
                    b(0xfc); u(UInt32(k))
                    if !sf { b(0xad) }
                    setR(rd, sf)
                case 2, 3:
                    if rmode != 0 { return false }
                    x(rn)
                    if !sf { if opcode == 2 { b(0xa7); b(0xac) } else { m32() } }
                    if single { b(opcode == 2 ? 0xb4 : 0xb5); setFS(rd) } else { b(opcode == 2 ? 0xb9 : 0xba); setFD(rd) }
                case 6:
                    if rmode != 0 { return false }
                    vlo(rn); if !sf || single { m32() }
                    setR(rd, sf)
                case 7:
                    if rmode != 0 { return false }
                    x(rn); if !sf { m32() }
                    setVlo(rd)
                default: return false
                }
                return true
            }
            if (i >> 10) & 0x1f == 0x10 {
                let opcode = (i >> 15) & 0x3f
                switch opcode {
                case 0: vlo(rn); if single { m32() }; setVlo(rd)
                case 1: if single { fS(rn); b(0x8b); setFS(rd) } else { fD(rn); b(0x99); setFD(rd) }
                case 2: if single { fS(rn); b(0x8c); setFS(rd) } else { fD(rn); b(0x9a); setFD(rd) }
                case 3: if single { fS(rn); b(0x91); setFS(rd) } else { fD(rn); b(0x9f); setFD(rd) }
                case 4: if single { return false }; fD(rn); b(0xb6); setFS(rd)
                case 5: if single { fS(rn); b(0xbb); setFD(rd) } else { fD(rn); setFD(rd) }
                default: return false
                }
                return true
            }
            if (i >> 10) & 0xf == 0x8 {
                if i & 7 != 0 { return false }
                fcmp(single, rn, (i >> 3) & 1 == 1 ? -1 : rm)
                return true
            }
            if (i >> 10) & 7 == 4 {
                if (i >> 5) & 31 != 0 { return false }
                let imm8 = (i >> 13) & 0xff
                k64(Arm64.vfpExpand(imm8, single ? 32 : 64)); setVlo(rd)
                return true
            }
            return false
        case 1:
            if (i >> 4) & 1 == 1 { return false }
            cond((i >> 12) & 0xf)
            _ = open(0x04)
            fcmp(single, rn, rm)
            b(0x05)
            nzcv(i & 0xf)
            end()
            return true
        case 2:
            let op = (i >> 12) & 0xf
            let ops: [UInt32: (UInt8, UInt8)] = [0: (0x94, 0xa2), 1: (0x95, 0xa3), 2: (0x92, 0xa0), 3: (0x93, 0xa1)]
            if op == 8 {
                if single { fS(rn); fS(rm); b(0x94, 0x8c); setFS(rd) } else { fD(rn); fD(rm); b(0xa2, 0x9a); setFD(rd) }
                return true
            }
            guard let o = ops[op] else { return false }
            if single { fS(rn); fS(rm); b(o.0); setFS(rd) } else { fD(rn); fD(rm); b(o.1); setFD(rd) }
            return true
        default:
            vlo(rn); if single { m32() }
            vlo(rm); if single { m32() }
            cond((i >> 12) & 0xf)
            b(0x1b)
            setVlo(rd)
            return true
        }
    }

    /// rm = -1 なら 0 と比べる
    mutating func fcmp(_ single: Bool, _ rn: Int, _ rm: Int) {
        if single {
            fS(rn); b(0x21); u(S0)
            if rm < 0 { b(0x43, 0, 0, 0, 0) } else { fS(rm) }
            b(0x21); u(S1)
            get(S0); get(S1); b(0x5d); tee(U0); set(FN)
            get(S0); get(S1); b(0x5b); set(FZ)
            get(U0); b(0x45); set(FC)
            get(S0); get(S0); b(0x5c); get(S1); get(S1); b(0x5c); b(0x72); set(FV)
        } else {
            fD(rn); set(D0)
            if rm < 0 { b(0x44, 0, 0, 0, 0, 0, 0, 0, 0) } else { fD(rm) }
            set(D1)
            get(D0); get(D1); b(0x63); tee(U0); set(FN)
            get(D0); get(D1); b(0x61); set(FZ)
            get(U0); b(0x45); set(FC)
            get(D0); get(D0); b(0x62); get(D1); get(D1); b(0x62); b(0x72); set(FV)
        }
    }

    // MARK: 全体
    mutating func module(blockStart: [UInt64], insns: [UInt64: UInt32]) -> [UInt8]? {
        let nb = blockStart.count
        out = []
        EXIT = open(0x02)
        LOOP = open(0x03)
        var caseLabels: [Int] = []
        for _ in 0..<nb { caseLabels.append(open(0x02)) }
        get(BLK); b(0x0e); u(UInt32(nb)); for k in 0..<nb { u(UInt32(k)) }; u(0)
        for bi in 0..<nb {
            end()
            var p = blockStart[bi]
            let stop: UInt64 = bi + 1 < nb ? blockStart[bi + 1] : ~0
            var fell = true
            while p < stop, let i = insns[p] {
                let save = out.count, su = used, sw = written
                if !insn(i, at: p) {
                    out.removeSubrange(save...); used = su; written = sw
                    pc = p; bail(); fell = false; break
                }
                let (k, _) = ArmRegionBuilder.kind(i)
                if k == 1 || k == 4 { fell = false; break }
                p &+= 4
            }
            if fell {
                if !(bi + 1 < nb && blockStart[bi + 1] == p) { pc = p; exitConst(1, p) }
            }
        }
        end()      // loop
        b(0x00)
        end()      // exit
        guard labels.isEmpty else { return nil }
        // 出口
        var epi: [UInt8] = []
        swap(&out, &epi)
        for r in 0..<32 where written & (1 << UInt32(r)) != 0 { get(FP); get(R(r)); mem(0x37, UInt32(8 * r)) }
        get(SCR); get(FN); mem(0x36, 0); get(SCR); get(FZ); mem(0x36, 4)
        get(SCR); get(FC); mem(0x36, 8); get(SCR); get(FV); mem(0x36, 12)
        get(SCR); get(BUDGET); mem(0x36, 32)
        get(SCR); get(EXCL); mem(0x37, 56)
        get(CODE)
        b(0x0b)
        swap(&out, &epi)
        // 入口
        var pro: [UInt8] = []
        swap(&out, &pro)
        for r in 0..<32 where used & (1 << UInt32(r)) != 0 { get(FP); mem(0x29, UInt32(8 * r)); set(R(r)) }
        get(SCR); mem(0x28, 0); set(FN); get(SCR); mem(0x28, 4); set(FZ)
        get(SCR); mem(0x28, 8); set(FC); get(SCR); mem(0x28, 12); set(FV)
        get(SCR); mem(0x29, 56); set(EXCL)
        if usesVR { get(SCR); mem(0x28, 40); set(VR) }
        get(ENTRY); set(BLK)
        swap(&out, &pro)
        let body = pro + out + epi

        func leb(_ v: Int) -> [UInt8] { var v = UInt32(v); var o: [UInt8] = []; repeat { var x = UInt8(v & 0x7f); v >>= 7; if v != 0 { x |= 0x80 }; o.append(x) } while v != 0; return o }
        func section(_ id: UInt8, _ c: [UInt8]) -> [UInt8] { [id] + leb(c.count) + c }
        func name(_ s: String) -> [UInt8] { leb(s.utf8.count) + Array(s.utf8) }
        var f0: [UInt8] = []
        f0 += leb(usesSIMD ? 5 : 4)
        f0 += leb(38) + [0x7e]
        f0 += leb(11) + [0x7f]
        f0 += leb(2) + [0x7c]
        f0 += leb(2) + [0x7d]
        if usesSIMD { f0 += leb(10) + [0x7b] }
        f0 += body
        // tr(a i64, n i32) -> i32: 番地 a から n バイトの wasm の番地（無ければ 0）
        var t = ArmEmit(chunks: chunks)
        t.get(0); t.i64(20); t.b(0x88); t.set(2)                         // ci
        t.get(2); t.i64(8192); t.b(0x5a); t.b(0x04, 0x40); t.i32(0); t.b(0x0f); t.b(0x0b)
        t.get(0); t.b(0xa7); t.i32(0xfffff); t.b(0x71); t.tee(3)       // off
        t.get(1); t.b(0x6a); t.i32(0x100000); t.b(0x4b); t.b(0x04, 0x40); t.i32(0); t.b(0x0f); t.b(0x0b)
        t.get(2); t.b(0xa7); t.i32(2); t.b(0x74); t.b(0x28); t.u(2); t.u(chunks); t.tee(4)
        t.b(0x45); t.b(0x04, 0x40); t.i32(0); t.b(0x0f); t.b(0x0b)
        t.get(4); t.get(3); t.b(0x6a)
        t.b(0x0b)
        let f1: [UInt8] = leb(2) + leb(1) + [0x7e] + leb(2) + [0x7f] + t.out
        // umulh(a, b) -> i64
        var m = ArmEmit(chunks: chunks)
        // 2: alo 3: ahi 4: blo 5: bhi 6: p1 7: p2 8: mid
        m.get(0); m.i64(0xffff_ffff); m.b(0x83); m.set(2)
        m.get(0); m.i64(32); m.b(0x88); m.set(3)
        m.get(1); m.i64(0xffff_ffff); m.b(0x83); m.set(4)
        m.get(1); m.i64(32); m.b(0x88); m.set(5)
        m.get(2); m.get(5); m.b(0x7e); m.set(6)
        m.get(3); m.get(4); m.b(0x7e); m.set(7)
        m.get(2); m.get(4); m.b(0x7e); m.i64(32); m.b(0x88)
        m.get(6); m.i64(0xffff_ffff); m.b(0x83); m.b(0x7c)
        m.get(7); m.i64(0xffff_ffff); m.b(0x83); m.b(0x7c); m.set(8)
        m.get(3); m.get(5); m.b(0x7e)
        m.get(6); m.i64(32); m.b(0x88); m.b(0x7c)
        m.get(7); m.i64(32); m.b(0x88); m.b(0x7c)
        m.get(8); m.i64(32); m.b(0x88); m.b(0x7c)
        m.b(0x0b)
        let f2: [UInt8] = leb(1) + leb(7) + [0x7e] + m.out

        var mod: [UInt8] = [0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0]
        // 型 3 = (i32, i32) -> i32: 取り込み e.h（1 命令を解釈に頼む）
        mod += section(1, [4, 0x60, 3, 0x7f, 0x7f, 0x7f, 1, 0x7f, 0x60, 2, 0x7e, 0x7f, 1, 0x7f, 0x60, 2, 0x7e, 0x7e, 1, 0x7e, 0x60, 2, 0x7f, 0x7f, 1, 0x7f])
        let memType: [UInt8] = JIT.shared ? [0x03] + leb(1) + leb(65536) : [0x00] + leb(1)
        if fb == 1 {
            var imp: [UInt8] = [2]
            imp += name("e"); imp += name("m"); imp += [0x02]; imp += memType
            imp += name("e"); imp += name("h"); imp += [0x00, 3]
            mod += section(2, imp)
        } else {
            mod += section(2, [1] + name("e") + name("m") + [0x02] + memType)
        }
        mod += section(3, [3, 0, 1, 2])
        mod += section(7, [1] + name("f") + [0x00, UInt8(fb)])
        var code: [UInt8] = [3]
        code += leb(f0.count); code += f0
        code += leb(f1.count); code += f1
        code += leb(f2.count); code += f2
        mod += section(10, code)
        return mod
    }
}
