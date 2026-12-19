import ArmSIMD
// Arm64.swift — ARM64（AArch64）の命令を 1 つずつ読んで実行する
// .so の中の機械語を、iPad の上でそのまま動かせないので、ここで真似をする（いわゆるインタプリタ）。
// 番地 hostBase より上は「Swift の関数」（libc や JNI の代わり）。そこへ飛んだら Swift を呼んで、x30 へ戻る。

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif

struct ArmUndefined: Error, CustomStringConvertible {
    let pc: UInt64, insn: UInt32, note: String
    var description: String {
        "ARM64 の未対応の命令: " + String(format8(insn)) + " @0x" + String(pc, radix: 16) + (note.isEmpty ? "" : "（" + note + "）")
    }
}
@inline(__always) func format8(_ v: UInt32) -> String {
    let s = String(v, radix: 16); return String(repeating: "0", count: max(0, 8 - s.count)) + s
}

@inline(__always) func sx(_ v: UInt64, _ bits: Int) -> UInt64 {
    let s = UInt64(64 - bits); return UInt64(bitPattern: Int64(bitPattern: v << s) >> Int64(s))
}
@inline(__always) func ones(_ n: Int) -> UInt64 { n >= 64 ? ~0 : (UInt64(1) << UInt64(n)) &- 1 }
@inline(__always) func ror(_ v: UInt64, _ r: Int, _ w: Int) -> UInt64 {
    let r = r % w
    if r == 0 { return v & ones(w) }
    return ((v >> UInt64(r)) | (v << UInt64(w - r))) & ones(w)
}

final class Arm64 {
    static let hostBase: UInt64 = 0x10_0000_0000
    static let returnToHost: UInt64 = hostBase   // 0 番 = Swift へ戻る

    let mem: GuestMem
    /// x0〜x30 と 31 番 = SP
    let x: UnsafeMutablePointer<UInt64>
    /// v0〜v31（128 ビット = 下 64・上 64）
    let vr: UnsafeMutablePointer<UInt64>
    var pc: UInt64 = 0
    var npc: UInt64 = 0
    var fn = false, fz = false, fc = false, fv = false
    var tpidr: UInt64 = 0
    var fpcr: UInt64 = 0, fpsr: UInt64 = 0
    /// NEON の命令（前のエミュレーターの CPU+SIMD）
    lazy var simd = SIMDUnit(x: x, v: vr)
    var excl: UInt64 = ~0
    /// Swift の関数を呼ぶ（番号）。戻ると pc = x30
    var host: (Arm64, Int) throws -> Void = { _, _ in }
    var svc: (Arm64) throws -> Void = { _ in }
    /// 26 万命令ごとに呼ぶ（ほかのスレッドに順番をゆずる）
    var tick: (() -> Void)?
    var steps: UInt64 = 0
    var stackBase: UInt64 = 0, tls: UInt64 = 0
    /// wasm に変える仕組み（ArmJit.swift）。nil なら解釈だけ
    var jit: ArmJit?
    var jitNext = false, jitRecheck = false
    /// JIT の作業場所（ArmJit.swift の上の説明）
    let scr: UnsafeMutableRawPointer

    init(mem: GuestMem) {
        self.mem = mem
        x = .allocate(capacity: 32); x.initialize(repeating: 0, count: 32)
        vr = .allocate(capacity: 64); vr.initialize(repeating: 0, count: 64)
        scr = .allocate(byteCount: 72, alignment: 8)
        scr.initializeMemory(as: UInt8.self, repeating: 0, count: 72)
        scr.storeBytes(of: UInt32(truncatingIfNeeded: UInt(bitPattern: vr)), toByteOffset: 40, as: UInt32.self)
        // +64: この cpu（JIT の中から解釈に頼む時に使う。ArmJit.vecHelper）
        scr.storeBytes(of: UInt(bitPattern: Unmanaged.passUnretained(self).toOpaque()), toByteOffset: 64, as: UInt.self)
    }
    deinit { x.deallocate(); vr.deallocate(); scr.deallocate() }

    // MARK: レジスタ
    @inline(__always) func X(_ r: Int) -> UInt64 { r == 31 ? 0 : x[r] }
    @inline(__always) func XS(_ r: Int) -> UInt64 { x[r] }
    @inline(__always) func setX(_ r: Int, _ v: UInt64) { if r != 31 { x[r] = v } }
    @inline(__always) func setXS(_ r: Int, _ v: UInt64) { x[r] = v }
    @inline(__always) func R(_ r: Int, _ sf: Bool) -> UInt64 { sf ? X(r) : X(r) & 0xffff_ffff }
    @inline(__always) func setR(_ r: Int, _ v: UInt64, _ sf: Bool) { setX(r, sf ? v : v & 0xffff_ffff) }
    var sp: UInt64 { get { x[31] } set { x[31] = newValue } }

    @inline(__always) func vlo(_ r: Int) -> UInt64 { vr[2 * r] }
    @inline(__always) func vhi(_ r: Int) -> UInt64 { vr[2 * r + 1] }
    @inline(__always) func setV(_ r: Int, _ lo: UInt64, _ hi: UInt64) { vr[2 * r] = lo; vr[2 * r + 1] = hi }
    func S(_ r: Int) -> Float { Float(bitPattern: UInt32(truncatingIfNeeded: vr[2 * r])) }
    func D(_ r: Int) -> Double { Double(bitPattern: vr[2 * r]) }
    func setS(_ r: Int, _ f: Float) { setV(r, UInt64(f.bitPattern), 0) }
    func setD(_ r: Int, _ d: Double) { setV(r, d.bitPattern, 0) }
    @inline(__always) func velem(_ r: Int, _ i: Int, _ esz: Int) -> UInt64 {
        let off = i * esz
        let w = vr[2 * r + (off >> 3)]
        if esz == 8 { return w }
        return (w >> UInt64((off & 7) * 8)) & ones(esz * 8)
    }
    @inline(__always) func setVelem(_ r: Int, _ i: Int, _ esz: Int, _ v: UInt64) {
        let off = i * esz
        let idx = 2 * r + (off >> 3)
        if esz == 8 { vr[idx] = v; return }
        let sh = UInt64((off & 7) * 8), m = ones(esz * 8) << sh
        vr[idx] = (vr[idx] & ~m) | ((v << sh) & m)
    }

    // MARK: 条件・フラグ
    @inline(__always) func cond(_ c: UInt32) -> Bool {
        var r: Bool
        switch c >> 1 {
        case 0: r = fz
        case 1: r = fc
        case 2: r = fn
        case 3: r = fv
        case 4: r = fc && !fz
        case 5: r = fn == fv
        case 6: r = !fz && fn == fv
        default: r = true
        }
        if c & 1 == 1 && c != 15 { r = !r }
        return r
    }
    @inline(__always) func addc(_ a: UInt64, _ b: UInt64, _ carry: UInt64, _ sf: Bool, setFlags: Bool) -> UInt64 {
        if sf {
            let (r1, o1) = a.addingReportingOverflow(b)
            let (r, o2) = r1.addingReportingOverflow(carry)
            if setFlags {
                fn = r >> 63 == 1; fz = r == 0; fc = o1 || o2
                fv = ((a ^ r) & (b ^ r)) >> 63 == 1
            }
            return r
        } else {
            let a32 = a & 0xffff_ffff, b32 = b & 0xffff_ffff
            let full = a32 &+ b32 &+ carry
            let r = full & 0xffff_ffff
            if setFlags {
                fn = r >> 31 == 1; fz = r == 0; fc = full >> 32 != 0
                fv = ((a32 ^ r) & (b32 ^ r)) >> 31 & 1 == 1
            }
            return r
        }
    }
    @inline(__always) func setNZ(_ r: UInt64, _ sf: Bool) {
        fn = sf ? r >> 63 == 1 : (r >> 31) & 1 == 1
        fz = sf ? r == 0 : r & 0xffff_ffff == 0
        fc = false; fv = false
    }
    var nzcv: UInt64 {
        get { (fn ? 8 : 0) << 28 | (fz ? 4 : 0) << 28 | (fc ? 2 : 0) << 28 | (fv ? 1 : 0) << 28 }
        set { fn = newValue >> 31 & 1 == 1; fz = newValue >> 30 & 1 == 1; fc = newValue >> 29 & 1 == 1; fv = newValue >> 28 & 1 == 1 }
    }
    func setNZCV4(_ v: UInt32) { fn = v & 8 != 0; fz = v & 4 != 0; fc = v & 2 != 0; fv = v & 1 != 0 }

    @inline(__always) func shiftReg(_ v: UInt64, _ type: UInt32, _ amt: Int, _ sf: Bool) -> UInt64 {
        let w = sf ? 64 : 32
        let v = sf ? v : v & 0xffff_ffff
        if amt == 0 { return v }
        switch type {
        case 0: return (v << UInt64(amt)) & ones(w)
        case 1: return v >> UInt64(amt)
        case 2: return sf ? UInt64(bitPattern: Int64(bitPattern: v) >> Int64(amt)) : UInt64(UInt32(bitPattern: Int32(truncatingIfNeeded: v) >> Int32(min(amt, 31))))
        default: return ror(v, amt, w)
        }
    }
    @inline(__always) func extendReg(_ v: UInt64, _ option: UInt32, _ shift: Int) -> UInt64 {
        var r: UInt64
        switch option {
        case 0: r = v & 0xff
        case 1: r = v & 0xffff
        case 2: r = v & 0xffff_ffff
        case 3: r = v
        case 4: r = sx(v & 0xff, 8)
        case 5: r = sx(v & 0xffff, 16)
        case 6: r = sx(v & 0xffff_ffff, 32)
        default: r = v
        }
        return r << UInt64(shift)
    }

    static func decodeBitMasks(_ n: UInt32, _ imms: UInt32, _ immr: UInt32, _ immediate: Bool, _ w: Int) -> (UInt64, UInt64)? {
        let combined = (n << 6) | (~imms & 0x3f)
        if combined == 0 { return nil }
        let len = 31 - combined.leadingZeroBitCount
        if len < 1 { return nil }
        let levels = UInt32(ones(len))
        if immediate && (imms & levels) == levels { return nil }
        let s = Int(imms & levels), r = Int(immr & levels)
        let diff = (s - r) & Int(levels)
        let esize = 1 << len
        let d = diff & (esize - 1)
        let welem = ones(s + 1), telem = ones(d + 1)
        var wmask = ror(welem, r, esize), tmask = telem
        var e = esize
        while e < w { wmask |= wmask << UInt64(e); tmask |= tmask << UInt64(e); e *= 2 }
        return (wmask & ones(w), tmask & ones(w))
    }

    // MARK: 実行
    /// 今の pc から、pc が stop になるまで動かす
    func run(until stop: UInt64 = Arm64.returnToHost) throws {
        while true {
            if pc >= Arm64.hostBase {
                if pc == stop { return }
                let idx = Int((pc - Arm64.hostBase) >> 2)
                let ret = x[30]
                pc = ret
                try host(self, idx)
                jitNext = jit != nil
                continue
            }
            if jitNext {
                jitNext = false
                if let j = jit, j.run(self) { jitNext = !jitRecheck; continue }
            }
            let insn = try mem.r32(pc)
            npc = pc &+ 4
            try exec(insn)
            if npc != pc &+ 4 || jitRecheck { jitNext = jit != nil; jitRecheck = false }
            pc = npc
            steps &+= 1
            if steps & 0x3ffff == 0, let t = tick { t() }
        }
    }

    func undef(_ insn: UInt32, _ note: String = "") -> ArmUndefined { ArmUndefined(pc: pc, insn: insn, note: note) }

    @inline(__always) func exec(_ i: UInt32) throws {
        let op0 = (i >> 25) & 0xf
        switch op0 {
        case 0x8, 0x9: try dpImm(i)
        case 0xa, 0xb: try branchSys(i)
        case 0x4, 0x6, 0xc, 0xe: try loadStore(i)
        case 0x5, 0xd: try dpReg(i)
        case 0x7, 0xf: try simdFP(i)
        default: throw undef(i)
        }
    }

    // MARK: データ処理（即値）
    func dpImm(_ i: UInt32) throws {
        let sf = i >> 31 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        switch (i >> 23) & 7 {
        case 0, 1: // ADR / ADRP
            let imm = sx(UInt64((i >> 5) & 0x7ffff) << 2 | UInt64((i >> 29) & 3), 21)
            if i >> 31 == 1 { setX(rd, (pc & ~0xfff) &+ (imm << 12)) } else { setX(rd, pc &+ imm) }
        case 2: // ADD/SUB 即値
            var imm = UInt64((i >> 10) & 0xfff)
            if (i >> 22) & 1 == 1 { imm <<= 12 }
            let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
            let a = sf ? XS(rn) : XS(rn) & 0xffff_ffff
            let r = sub ? addc(a, ~imm, 1, sf, setFlags: s) : addc(a, imm, 0, sf, setFlags: s)
            if s { setR(rd, r, sf) } else { setXS(rd, sf ? r : r & 0xffff_ffff) }
        case 3: throw undef(i, "tag")
        case 4: // 論理 即値
            let w = sf ? 64 : 32
            guard let (imm, _) = Arm64.decodeBitMasks((i >> 22) & 1, (i >> 10) & 0x3f, (i >> 16) & 0x3f, true, w) else { throw undef(i) }
            let a = R(rn, sf)
            let opc = (i >> 29) & 3
            var r: UInt64
            switch opc {
            case 0: r = a & imm
            case 1: r = a | imm
            case 2: r = a ^ imm
            default: r = a & imm; setNZ(r, sf)
            }
            if opc == 3 { setR(rd, r, sf) } else { setXS(rd, sf ? r : r & 0xffff_ffff) }
        case 5: // MOVN/MOVZ/MOVK
            let hw = UInt64((i >> 21) & 3) * 16
            let imm = UInt64((i >> 5) & 0xffff)
            switch (i >> 29) & 3 {
            case 0: setR(rd, ~(imm << hw), sf)
            case 2: setR(rd, imm << hw, sf)
            case 3: setR(rd, (X(rd) & ~(0xffff << hw)) | (imm << hw), sf)
            default: throw undef(i)
            }
        case 6: // ビットフィールド
            let w = sf ? 64 : 32
            let immr = Int((i >> 16) & 0x3f), imms = Int((i >> 10) & 0x3f)
            guard let (wmask, tmask) = Arm64.decodeBitMasks((i >> 22) & 1, UInt32(imms), UInt32(immr), false, w) else { throw undef(i) }
            let src = R(rn, sf)
            let rot = ror(src, immr, w)
            var r: UInt64
            switch (i >> 29) & 3 {
            case 0: // SBFM
                let bot = rot & wmask
                let top: UInt64 = (src >> UInt64(imms)) & 1 == 1 ? ones(w) : 0
                r = (top & ~tmask) | (bot & tmask)
            case 1: // BFM
                let dst = R(rd, sf)
                let bot = (dst & ~wmask) | (rot & wmask)
                r = (dst & ~tmask) | (bot & tmask)
            case 2: r = rot & wmask & tmask // UBFM
            default: throw undef(i)
            }
            setR(rd, r & ones(w), sf)
        default: // EXTR
            let rm = Int((i >> 16) & 31), lsb = Int((i >> 10) & 0x3f)
            let w = sf ? 64 : 32
            let hi = R(rn, sf), lo = R(rm, sf)
            let r: UInt64 = lsb == 0 ? lo : ((lo >> UInt64(lsb)) | (hi << UInt64(w - lsb))) & ones(w)
            setR(rd, r, sf)
        }
    }

    // MARK: 分岐・システム
    func branchSys(_ i: UInt32) throws {
        if (i >> 26) & 0x1f == 0x05 { // B / BL
            let off = sx(UInt64(i & 0x3ffffff) << 2, 28)
            if i >> 31 == 1 { x[30] = pc &+ 4 }
            npc = pc &+ off; return
        }
        if (i >> 25) & 0x3f == 0x1a { // CBZ/CBNZ
            let sf = i >> 31 == 1
            let v = R(Int(i & 31), sf)
            let nz = (i >> 24) & 1 == 1
            if (v != 0) == nz { npc = pc &+ sx(UInt64((i >> 5) & 0x7ffff) << 2, 21) }
            return
        }
        if (i >> 25) & 0x3f == 0x1b { // TBZ/TBNZ
            let bit = UInt64((i >> 31) << 5 | (i >> 19) & 0x1f)
            let v = (X(Int(i & 31)) >> bit) & 1
            let nz = (i >> 24) & 1 == 1
            if (v != 0) == nz { npc = pc &+ sx(UInt64((i >> 5) & 0x3fff) << 2, 16) }
            return
        }
        if i >> 24 == 0x54 { // B.cond
            if cond(i & 0xf) { npc = pc &+ sx(UInt64((i >> 5) & 0x7ffff) << 2, 21) }
            return
        }
        if i >> 24 == 0xd4 { // SVC / BRK など
            let opc = (i >> 21) & 7, ll = i & 3
            if opc == 0 && ll == 1 { try svc(self); return }
            if opc == 1 { throw undef(i, "BRK（プログラムが自分で止まった: abort など）") }
            throw undef(i)
        }
        if i >> 22 == 0x354 { try system(i); return }
        if (i >> 25) & 0x7f == 0x6b { // BR/BLR/RET（PAC 付きも同じに扱う）
            let opc = (i >> 21) & 0xf
            let target = X(Int((i >> 5) & 31))
            switch opc {
            case 0: npc = target
            case 1: x[30] = pc &+ 4; npc = target
            case 2: npc = target
            case 8: npc = target          // BRAAZ など
            case 9: x[30] = pc &+ 4; npc = target
            default: throw undef(i)
            }
            return
        }
        throw undef(i)
    }

    func system(_ i: UInt32) throws {
        let l = (i >> 21) & 1
        let op0 = (i >> 19) & 3, op1 = (i >> 16) & 7, crn = (i >> 12) & 0xf, crm = (i >> 8) & 0xf, op2 = (i >> 5) & 7
        let rt = Int(i & 31)
        if op0 == 0 { // ヒント・バリア・PSTATE
            if crn == 2 && rt == 31 {   // NOP・YIELD・PACIASP・AUTIASP・BTI など
                return
            }
            if crn == 3 { return }        // CLREX・DSB・DMB・ISB・SB
            if crn == 4 { return }        // MSR (PSTATE)
            return
        }
        if op0 == 1 { return }            // SYS: DC・IC・TLBI など（キャッシュの掃除）
        let key = (op0 << 14) | (op1 << 11) | (crn << 7) | (crm << 3) | op2
        if l == 1 { // MRS
            var v: UInt64
            switch key {
            case (3 << 14) | (3 << 11) | (13 << 7) | (0 << 3) | 2: v = tpidr
            case (3 << 14) | (3 << 11) | (4 << 7) | (4 << 3) | 0: v = fpcr
            case (3 << 14) | (3 << 11) | (4 << 7) | (4 << 3) | 1: v = fpsr
            case (3 << 14) | (3 << 11) | (4 << 7) | (2 << 3) | 0: v = nzcv
            case (3 << 14) | (3 << 11) | (14 << 7) | (0 << 3) | 0: v = 1_000_000_000      // CNTFRQ_EL0
            case (3 << 14) | (3 << 11) | (14 << 7) | (0 << 3) | 2, (3 << 14) | (3 << 11) | (14 << 7) | (0 << 3) | 1: // CNTVCT/CNTPCT
                v = UInt64(bitPattern: NativeClock.mono())
            case (3 << 14) | (3 << 11) | (0 << 7) | (0 << 3) | 7: v = 0x10                // DCZID_EL0: DC ZVA を使わせない
            case (3 << 14) | (3 << 11) | (0 << 7) | (0 << 3) | 1: v = 0x8444_c004          // CTR_EL0
            case (3 << 14) | (0 << 11) | (0 << 7) | (0 << 3) | 0: v = 0x410f_d034          // MIDR_EL1（Cortex-A53）
            case (3 << 14) | (0 << 11) | (0 << 7) | (0 << 3) | 5: v = 0x8000_0000          // MPIDR_EL1
            case (3 << 14) | (3 << 11) | (13 << 7) | (0 << 3) | 3: v = 0                   // TPIDRRO_EL0
            default:
                if op0 == 3 && op1 == 0 && crn == 0 { v = 0 }   // ID_AA64* などの機能のレジスタ: 何も無いと答える
                else { throw undef(i, "MRS") }
            }
            setX(rt, v)
        } else { // MSR
            let v = X(rt)
            switch key {
            case (3 << 14) | (3 << 11) | (13 << 7) | (0 << 3) | 2: tpidr = v
            case (3 << 14) | (3 << 11) | (4 << 7) | (4 << 3) | 0: fpcr = v
            case (3 << 14) | (3 << 11) | (4 << 7) | (4 << 3) | 1: fpsr = v
            case (3 << 14) | (3 << 11) | (4 << 7) | (2 << 3) | 0: nzcv = v
            default: throw undef(i, "MSR")
            }
        }
    }

    // MARK: データ処理（レジスタ）
    func dpReg(_ i: UInt32) throws {
        let sf = i >> 31 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let op1 = (i >> 28) & 1, op2 = (i >> 21) & 0xf
        if op1 == 0 {
            if op2 & 8 == 0 { // 論理（シフト付き）
                let b = shiftReg(R(rm, sf), (i >> 22) & 3, Int((i >> 10) & 0x3f), sf)
                let nb = (i >> 21) & 1 == 1 ? ~b & ones(sf ? 64 : 32) : b
                let a = R(rn, sf)
                var r: UInt64
                switch (i >> 29) & 3 {
                case 0: r = a & nb
                case 1: r = a | nb
                case 2: r = a ^ nb
                default: r = a & nb; setNZ(r, sf)
                }
                setR(rd, r, sf)
            } else if op2 & 1 == 0 { // ADD/SUB（シフト付き）
                let b = shiftReg(R(rm, sf), (i >> 22) & 3, Int((i >> 10) & 0x3f), sf)
                let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
                let a = R(rn, sf)
                let r = sub ? addc(a, ~b, 1, sf, setFlags: s) : addc(a, b, 0, sf, setFlags: s)
                setR(rd, r, sf)
            } else { // ADD/SUB（拡張）
                let b = extendReg(X(rm), (i >> 13) & 7, Int((i >> 10) & 7))
                let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
                let a = sf ? XS(rn) : XS(rn) & 0xffff_ffff
                let r = sub ? addc(a, ~b, 1, sf, setFlags: s) : addc(a, b, 0, sf, setFlags: s)
                if s { setR(rd, r, sf) } else { setXS(rd, sf ? r : r & 0xffff_ffff) }
            }
            return
        }
        switch op2 {
        case 0: // ADC/SBC
            let sub = (i >> 30) & 1 == 1, s = (i >> 29) & 1 == 1
            let a = R(rn, sf), b = R(rm, sf)
            let r = addc(a, sub ? ~b : b, fc ? 1 : 0, sf, setFlags: s)
            setR(rd, r, sf)
        case 2: // CCMN/CCMP
            let a = R(rn, sf)
            let b: UInt64 = (i >> 11) & 1 == 1 ? UInt64((i >> 16) & 31) : R(rm, sf)
            if cond((i >> 12) & 0xf) {
                if (i >> 30) & 1 == 1 { _ = addc(a, ~b, 1, sf, setFlags: true) } else { _ = addc(a, b, 0, sf, setFlags: true) }
            } else { setNZCV4(i & 0xf) }
        case 4: // CSEL など
            let o = ((i >> 30) & 1) << 1 | ((i >> 10) & 1)
            var r: UInt64
            if cond((i >> 12) & 0xf) { r = R(rn, sf) } else {
                let b = R(rm, sf)
                switch o {
                case 0: r = b
                case 1: r = b &+ 1
                case 2: r = ~b
                default: r = 0 &- b
                }
            }
            setR(rd, r, sf)
        case 6:
            if (i >> 30) & 1 == 0 { // 2 つの元
                let a = R(rn, sf), b = R(rm, sf)
                let w = sf ? 64 : 32
                var r: UInt64
                switch (i >> 10) & 0x3f {
                case 2: r = b == 0 ? 0 : a / b
                case 3:
                    if b == 0 { r = 0 } else if sf {
                        let sa = Int64(bitPattern: a), sb = Int64(bitPattern: b)
                        r = (sa == .min && sb == -1) ? a : UInt64(bitPattern: sa / sb)
                    } else {
                        let sa = Int32(truncatingIfNeeded: a), sb = Int32(truncatingIfNeeded: b)
                        r = (sa == .min && sb == -1) ? a : UInt64(UInt32(bitPattern: sa / sb))
                    }
                case 8: r = (a << (b % UInt64(w))) & ones(w)
                case 9: r = a >> (b % UInt64(w))
                case 10: r = shiftReg(a, 2, Int(b % UInt64(w)), sf)
                case 11: r = ror(a, Int(b % UInt64(w)), w)
                case 0x10...0x17: r = crc32(i, a, b)
                default: throw undef(i)
                }
                setR(rd, r, sf)
            } else { // 1 つの元
                let a = R(rn, sf)
                let w = sf ? 64 : 32
                let opc2 = (i >> 16) & 31
                if opc2 == 1 { // PAC の命令: 何もしない（XPAC なら上のビットを消すが、PAC を付けていないので同じ）
                    return
                }
                var r: UInt64
                switch (i >> 10) & 0x3f {
                case 0: r = sf ? a.bitSwapped64 : UInt64(UInt32(truncatingIfNeeded: a).bitSwapped32)
                case 1: // REV16
                    r = ((a & 0x00ff_00ff_00ff_00ff) << 8) | ((a >> 8) & 0x00ff_00ff_00ff_00ff)
                    r &= ones(w)
                case 2:
                    if sf { // REV32
                        let lo = UInt32(truncatingIfNeeded: a).byteSwapped, hi = UInt32(truncatingIfNeeded: a >> 32).byteSwapped
                        r = UInt64(hi) << 32 | UInt64(lo)
                    } else { r = UInt64(UInt32(truncatingIfNeeded: a).byteSwapped) }
                case 3: r = a.byteSwapped
                case 4: r = UInt64(sf ? a.leadingZeroBitCount : UInt32(truncatingIfNeeded: a).leadingZeroBitCount)
                case 5:
                    let v = sf ? a : sx(a, 32)
                    let s = v >> 63 == 1 ? ~v : v
                    r = UInt64(max(0, (sf ? s.leadingZeroBitCount : UInt32(truncatingIfNeeded: s).leadingZeroBitCount) - 1))
                default: throw undef(i)
                }
                setR(rd, r, sf)
            }
        default:
            if op2 & 8 != 0 { // 3 つの元（掛け算）
                let ra = Int((i >> 10) & 31), o0 = (i >> 15) & 1
                let a = X(rn), b = X(rm), c = X(ra)
                var r: UInt64
                switch (i >> 21) & 7 {
                case 0:
                    let p = sf ? a &* b : (a & 0xffff_ffff) &* (b & 0xffff_ffff)
                    r = o0 == 0 ? c &+ p : c &- p
                case 1:
                    let p = UInt64(bitPattern: Int64(Int32(truncatingIfNeeded: a)) &* Int64(Int32(truncatingIfNeeded: b)))
                    r = o0 == 0 ? c &+ p : c &- p
                case 2: r = UInt64(bitPattern: Int64(bitPattern: a).multipliedFullWidth(by: Int64(bitPattern: b)).high)
                case 5:
                    let p = (a & 0xffff_ffff) &* (b & 0xffff_ffff)
                    r = o0 == 0 ? c &+ p : c &- p
                case 6: r = a.multipliedFullWidth(by: b).high
                default: throw undef(i)
                }
                setR(rd, r, sf || (i >> 21) & 7 != 0)
                return
            }
            throw undef(i)
        }
    }

    func crc32(_ i: UInt32, _ acc: UInt64, _ val: UInt64) -> UInt64 {
        let sz = Int((i >> 10) & 3), c = (i >> 12) & 1 == 1
        let poly: UInt32 = c ? 0x82F6_3B78 : 0xEDB8_8320
        var crc = UInt32(truncatingIfNeeded: acc)
        let bytes = 1 << sz
        for k in 0..<bytes {
            crc ^= UInt32((val >> UInt64(k * 8)) & 0xff)
            for _ in 0..<8 { crc = crc & 1 == 1 ? (crc >> 1) ^ poly : crc >> 1 }
        }
        return UInt64(crc)
    }

    // MARK: 読み書き
    func loadStore(_ i: UInt32) throws {
        let b2927 = (i >> 27) & 7, v = (i >> 26) & 1 == 1
        let rt = Int(i & 31), rn = Int((i >> 5) & 31)
        if (i >> 24) & 0x3f == 0x08 { try exclusive(i); return }
        if (i >> 24) & 0x3b == 0x18 { // 番地が pc から（リテラル）
            let addr = pc &+ sx(UInt64((i >> 5) & 0x7ffff) << 2, 21)
            let opc = i >> 30
            if v {
                switch opc {
                case 0: setV(rt, UInt64(try mem.r32(addr)), 0)
                case 1: setV(rt, try mem.r64(addr), 0)
                case 2: setV(rt, try mem.r64(addr), try mem.r64(addr + 8))
                default: throw undef(i)
                }
            } else {
                switch opc {
                case 0: setX(rt, UInt64(try mem.r32(addr)))
                case 1: setX(rt, try mem.r64(addr))
                case 2: setX(rt, sx(UInt64(try mem.r32(addr)), 32))
                default: break // PRFM
                }
            }
            return
        }
        if b2927 == 5 { try pair(i); return }
        if (i >> 24) & 0x3f == 0x0c || (i >> 24) & 0x3f == 0x0d { try simdLdSt(i); return }
        guard b2927 == 7 else { throw undef(i) }
        let size = Int(i >> 30), opc = (i >> 22) & 3
        var addr: UInt64
        var wb: UInt64? = nil
        if (i >> 24) & 1 == 1 { // 符号なしオフセット
            var scale = size
            if v && opc & 2 != 0 { scale = 4 }
            addr = XS(rn) &+ (UInt64((i >> 10) & 0xfff) << UInt64(scale))
        } else if (i >> 21) & 1 == 0 {
            let imm = sx(UInt64((i >> 12) & 0x1ff), 9)
            switch (i >> 10) & 3 {
            case 0, 2: addr = XS(rn) &+ imm
            case 1: addr = XS(rn); wb = XS(rn) &+ imm
            default: addr = XS(rn) &+ imm; wb = addr
            }
        } else if (i >> 10) & 3 == 2 { // レジスタのオフセット
            var scale = size
            if v && opc & 2 != 0 { scale = 4 }
            let s = (i >> 12) & 1 == 1 ? scale : 0
            addr = XS(rn) &+ extendReg(X(Int((i >> 16) & 31)), (i >> 13) & 7, s)
        } else if (i >> 10) & 3 == 0 && !v {
            try atomic(i); return
        } else { throw undef(i) }

        if v {
            let n: Int = opc & 2 != 0 ? 16 : 1 << size
            if opc & 1 == 1 { // 読む
                if n == 16 { setV(rt, try mem.r64(addr), try mem.r64(addr &+ 8)) }
                else { setV(rt, try mem.rN(addr, n), 0) }
            } else {
                if n == 16 { try mem.w64(addr, vlo(rt)); try mem.w64(addr &+ 8, vhi(rt)) }
                else { try mem.wN(addr, n, vlo(rt)) }
            }
        } else {
            let n = 1 << size
            switch opc {
            case 0: try mem.wN(addr, n, X(rt))
            case 1: setX(rt, try mem.rN(addr, n))
            case 2:
                if size == 3 { break } // PRFM
                setX(rt, sx(try mem.rN(addr, n), n * 8))
            default:
                if size >= 2 { throw undef(i) }
                setX(rt, sx(try mem.rN(addr, n), n * 8) & 0xffff_ffff)
            }
        }
        if let w = wb { setXS(rn, w) }
    }

    func pair(_ i: UInt32) throws {
        let opc = i >> 30, v = (i >> 26) & 1 == 1, l = (i >> 22) & 1 == 1
        let rt = Int(i & 31), rn = Int((i >> 5) & 31), rt2 = Int((i >> 10) & 31)
        let scale: Int = v ? 2 + Int(opc) : (opc == 2 ? 3 : 2)
        let n = 1 << scale
        let off = sx(UInt64((i >> 15) & 0x7f), 7) << UInt64(scale)
        var addr: UInt64
        var wb: UInt64? = nil
        switch (i >> 23) & 3 {
        case 1: addr = XS(rn); wb = addr &+ off
        case 3: addr = XS(rn) &+ off; wb = addr
        default: addr = XS(rn) &+ off
        }
        let a2 = addr &+ UInt64(n)
        if v {
            if l {
                if n == 16 {
                    let a = (try mem.r64(addr), try mem.r64(addr &+ 8)), b = (try mem.r64(a2), try mem.r64(a2 &+ 8))
                    setV(rt, a.0, a.1); setV(rt2, b.0, b.1)
                } else {
                    let a = try mem.rN(addr, n), b = try mem.rN(a2, n)
                    setV(rt, a, 0); setV(rt2, b, 0)
                }
            } else {
                if n == 16 {
                    try mem.w64(addr, vlo(rt)); try mem.w64(addr &+ 8, vhi(rt))
                    try mem.w64(a2, vlo(rt2)); try mem.w64(a2 &+ 8, vhi(rt2))
                } else { try mem.wN(addr, n, vlo(rt)); try mem.wN(a2, n, vlo(rt2)) }
            }
        } else {
            if l {
                var a = try mem.rN(addr, n), b = try mem.rN(a2, n)
                if opc == 1 { a = sx(a, 32); b = sx(b, 32) }
                setX(rt, a); setX(rt2, b)
            } else { try mem.wN(addr, n, X(rt)); try mem.wN(a2, n, X(rt2)) }
        }
        if let w = wb { setXS(rn, w) }
    }

    func exclusive(_ i: UInt32) throws {
        let size = Int(i >> 30), o2 = (i >> 23) & 1, l = (i >> 22) & 1, o1 = (i >> 21) & 1
        let rs = Int((i >> 16) & 31), rt2 = Int((i >> 10) & 31), rn = Int((i >> 5) & 31), rt = Int(i & 31)
        let addr = XS(rn)
        let n = 1 << size
        if o2 == 1 && o1 == 1 { // CAS
            let cur = try mem.rN(addr, n)
            let cmp = X(rs) & ones(n * 8)
            if cur == cmp { try mem.wN(addr, n, X(rt)) }
            setX(rs, cur)
            return
        }
        if o2 == 0 && o1 == 1 && i >> 31 == 0 { // CASP
            let n2 = size & 1 == 1 ? 8 : 4
            let c1 = try mem.rN(addr, n2), c2 = try mem.rN(addr &+ UInt64(n2), n2)
            if c1 == X(rs) & ones(n2 * 8) && c2 == X(rs + 1) & ones(n2 * 8) {
                try mem.wN(addr, n2, X(rt)); try mem.wN(addr &+ UInt64(n2), n2, X(rt + 1))
            }
            setX(rs, c1); setX(rs + 1, c2)
            return
        }
        if o2 == 1 { // LDAR / STLR
            if l == 1 { setX(rt, try mem.rN(addr, n)) } else { try mem.wN(addr, n, X(rt)) }
            return
        }
        if o1 == 0 { // LDXR / STXR
            if l == 1 { setX(rt, try mem.rN(addr, n)); excl = addr }
            else {
                if excl == addr { try mem.wN(addr, n, X(rt)); setX(rs, 0) } else { setX(rs, 1) }
                excl = ~0
            }
        } else { // LDXP / STXP
            let n2 = size == 3 ? 8 : 4
            if l == 1 { setX(rt, try mem.rN(addr, n2)); setX(rt2, try mem.rN(addr &+ UInt64(n2), n2)); excl = addr }
            else {
                if excl == addr { try mem.wN(addr, n2, X(rt)); try mem.wN(addr &+ UInt64(n2), n2, X(rt2)); setX(rs, 0) } else { setX(rs, 1) }
                excl = ~0
            }
        }
    }

    func atomic(_ i: UInt32) throws {
        let size = Int(i >> 30)
        let rs = Int((i >> 16) & 31), rn = Int((i >> 5) & 31), rt = Int(i & 31)
        let o3 = (i >> 15) & 1, opc = (i >> 12) & 7
        let n = 1 << size, w = n * 8
        let addr = XS(rn)
        let old = try mem.rN(addr, n)
        let s = X(rs) & ones(w)
        var nv: UInt64
        if o3 == 1 {
            if opc == 0 { nv = s } else if opc == 4 { setX(rt, old); return } // LDAPR
            else { throw undef(i) }
        } else {
            switch opc {
            case 0: nv = old &+ s
            case 1: nv = old & ~s
            case 2: nv = old ^ s
            case 3: nv = old | s
            case 4: nv = Int64(bitPattern: sx(old, w)) > Int64(bitPattern: sx(s, w)) ? old : s
            case 5: nv = Int64(bitPattern: sx(old, w)) < Int64(bitPattern: sx(s, w)) ? old : s
            case 6: nv = max(old, s)
            default: nv = min(old, s)
            }
        }
        try mem.wN(addr, n, nv)
        setX(rt, old)
    }

    // MARK: SIMD の読み書き（LD1/ST1 など）
    func simdLdSt(_ i: UInt32) throws {
        let q = (i >> 30) & 1 == 1, l = (i >> 22) & 1 == 1, post = (i >> 23) & 1 == 1
        let rt = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let opcode = (i >> 12) & 0xf, size = Int((i >> 10) & 3)
        let single = (i >> 24) & 1 == 1
        var addr = XS(rn)
        let start = addr
        let esz = 1 << size
        if !single {
            var regs = 0, sel = 0
            switch opcode {
            case 0x7: regs = 1; sel = 1
            case 0xa: regs = 2; sel = 1
            case 0x6: regs = 3; sel = 1
            case 0x2: regs = 4; sel = 1
            case 0x8: regs = 2; sel = 2   // LD2/ST2
            case 0x4: regs = 3; sel = 3
            case 0x0: regs = 4; sel = 4
            default: throw undef(i)
            }
            let bytes = q ? 16 : 8
            let lanes = bytes / esz
            if sel == 1 {
                for r in 0..<regs {
                    let t = (rt + r) & 31
                    if l {
                        let lo = try mem.r64(addr), hi = q ? try mem.r64(addr &+ 8) : 0
                        setV(t, lo, hi)
                    } else {
                        try mem.w64(addr, vlo(t)); if q { try mem.w64(addr &+ 8, vhi(t)) }
                    }
                    addr &+= UInt64(bytes)
                }
            } else { // 交互に並んだもの（LD2〜4）
                if l { for r in 0..<sel { setV((rt + r) & 31, 0, 0) } }
                for e in 0..<lanes {
                    for r in 0..<sel {
                        let t = (rt + r) & 31
                        if l { setVelem(t, e, esz, try mem.rN(addr, esz)) } else { try mem.wN(addr, esz, velem(t, e, esz)) }
                        addr &+= UInt64(esz)
                    }
                }
            }
            if post { setXS(rn, rm == 31 ? start &+ UInt64(regs * bytes) : start &+ X(rm)) }
            return
        }
        // 1 つの要素（LD1 {v.s}[i]・LD1R など）
        let r = (i >> 21) & 1
        let s = (i >> 12) & 1, opc3 = (i >> 13) & 7
        let selem = Int((((opc3 & 1) << 1) | r) + 1)
        var esz2: Int, index: Int
        switch opc3 >> 1 {
        case 0: esz2 = 1; index = Int(((q ? 1 : 0) << 3) | (s << 2) | UInt32(size))
        case 1: esz2 = 2; index = Int(((q ? 1 : 0) << 2) | (s << 1) | UInt32(size >> 1))
        case 2:
            if size & 1 == 0 { esz2 = 4; index = Int(((q ? 1 : 0) << 1) | s) } else { esz2 = 8; index = q ? 1 : 0 }
        default: // LD1R など（全部の要素に同じ値）
            esz2 = esz; index = -1
        }
        for k in 0..<selem {
            let t = (rt + k) & 31
            if index < 0 {
                let val = try mem.rN(addr, esz2)
                let lanes = (q ? 16 : 8) / esz2
                setV(t, 0, 0)
                for e in 0..<lanes { setVelem(t, e, esz2, val) }
            } else if l { setVelem(t, index, esz2, try mem.rN(addr, esz2)) }
            else { try mem.wN(addr, esz2, velem(t, index, esz2)) }
            addr &+= UInt64(esz2)
        }
        if post { setXS(rn, rm == 31 ? start &+ UInt64(selem * esz2) : start &+ X(rm)) }
    }
}

extension UInt64 {
    var bitSwapped64: UInt64 {
        var v = self, r: UInt64 = 0
        for _ in 0..<64 { r = (r << 1) | (v & 1); v >>= 1 }
        return r
    }
}
extension UInt32 {
    var bitSwapped32: UInt32 {
        var v = self, r: UInt32 = 0
        for _ in 0..<32 { r = (r << 1) | (v & 1); v >>= 1 }
        return r
    }
}
