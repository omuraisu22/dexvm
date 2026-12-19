#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

// MARK: - Advanced SIMD（NEON）
//
// 命令の形ごとに関数を分けている（ARM ARM の分類と同じ）。
//   q    = bit30（1 なら 128 ビット、0 なら 64 ビット）
//   u    = bit29
//   size = bit23:22（要素の幅 8 << size ビット）
// スカラー版（Dn などを使う）は同じ関数を elements = 1 で使う。

/// DexVM の ARM64 から NEON の命令を受け持つ（前のエミュレーターの CPU+SIMD をそのまま使う）
public final class SIMDUnit {
    let regs: UnsafeMutablePointer<UInt64>
    let vregs: UnsafeMutablePointer<UInt64>
    public var fpcr: UInt64 = 0
    public init(x: UnsafeMutablePointer<UInt64>, v: UnsafeMutablePointer<UInt64>) { regs = x; vregs = v }
    public struct Undefined: Error { public let insn: UInt32 }
    func undefined(_ i: UInt32) -> Error { Undefined(insn: i) }
    @inline(__always) func vread(_ n: Int) -> V128 { V128(vregs[n &<< 1], vregs[(n &<< 1) &+ 1]) }
    @inline(__always) func vwrite(_ n: Int, _ v: V128) { vregs[n &<< 1] = v.lo; vregs[(n &<< 1) &+ 1] = v.hi }
    @inline(__always) func vwrite(_ n: Int, _ v: V128, q: Bool) { vregs[n &<< 1] = v.lo; vregs[(n &<< 1) &+ 1] = q ? v.hi : 0 }
    @inline(__always) func vreadScalar(_ n: Int, _ width: Int) -> UInt64 { vregs[n &<< 1] & mask(width) }
    @inline(__always) func vwriteScalar(_ n: Int, _ value: UInt64, _ width: Int) { vregs[n &<< 1] = value & mask(width); vregs[(n &<< 1) &+ 1] = 0 }
    var fpcrRounding: FloatingPointRoundingRule { roundingRule(Int((fpcr &>> 22) & 3)) }
}

extension SIMDUnit {
    /// 入口（AdvSIMD の命令を 1 つ）
    public func exec(_ i: UInt32) throws { try execSIMD(i) }
    func execSIMD(_ i: UInt32) throws {
        // ベクトル
        if i & 0x9F20_0400 == 0x0E20_0400 { try simdThreeSame(i, scalar: false); return }
        if i & 0x9F20_0C00 == 0x0E20_0000 { try simdThreeDiff(i, scalar: false); return }
        if i & 0x9F3E_0C00 == 0x0E20_0800 { try simdTwoRegMisc(i, scalar: false); return }
        if i & 0x9F3E_0C00 == 0x0E30_0800 { try simdAcrossLanes(i); return }
        if i & 0x9FE0_8400 == 0x0E00_0400 { try simdCopy(i); return }
        if i & 0x9F00_0400 == 0x0F00_0000 { try simdIndexed(i, scalar: false); return }
        if i & 0x9FF8_0400 == 0x0F00_0400 { try simdModifiedImmediate(i); return }
        if i & 0x9F80_0400 == 0x0F00_0400 { try simdShiftImmediate(i, scalar: false); return }
        if i & 0xBF20_8C00 == 0x0E00_0000 { try simdTable(i); return }
        if i & 0xBF20_8C00 == 0x0E00_0800 { try simdPermute(i); return }
        if i & 0xBF20_8400 == 0x2E00_0000 { try simdExtract(i); return }
        // スカラー
        if i & 0xDF20_0400 == 0x5E20_0400 { try simdThreeSame(i, scalar: true); return }
        if i & 0xDF20_0C00 == 0x5E20_0000 { try simdThreeDiff(i, scalar: true); return }
        if i & 0xDF3E_0C00 == 0x5E20_0800 { try simdTwoRegMisc(i, scalar: true); return }
        if i & 0xDF3E_0C00 == 0x5E30_0800 { try simdScalarPairwise(i); return }
        if i & 0xDFE0_8400 == 0x5E00_0400 { try simdScalarCopy(i); return }
        if i & 0xDF00_0400 == 0x5F00_0000 { try simdIndexed(i, scalar: true); return }
        if i & 0xDF80_0400 == 0x5F00_0400 { try simdShiftImmediate(i, scalar: true); return }
        // 暗号命令（AES/SHA1/SHA256）。DexVM は getauxval で「ある」と答えているので持つ
        if try execCrypto(i) { return }
        throw undefined(i)
    }

    /// 結果の書き込み（スカラーなら esize ビットだけ残して他は 0）
    @inline(__always)
    private func writeResult(_ rd: Int, _ r: V128, q: Bool, scalar: Bool, esize: Int) {
        if scalar {
            vwriteScalar(rd, r.lo, esize)
        } else {
            vwrite(rd, r, q: q)
        }
    }

    /// 細くした結果（64 ビット分）の書き込み。q = 1（…2 命令）なら上半分に入れ、下半分は残す
    @inline(__always)
    private func writeNarrow(_ rd: Int, _ r: UInt64, q: Bool, scalar: Bool, esize: Int) {
        if scalar {
            vwriteScalar(rd, r, esize)
        } else if q {
            vregs[(rd &<< 1) &+ 1] = r
        } else {
            vregs[rd &<< 1] = r
            vregs[(rd &<< 1) &+ 1] = 0
        }
    }

    // MARK: 3つの同じ形（ADD, SUB, AND, CMEQ, FADD, FMUL など）

    private func simdThreeSame(_ i: UInt32, scalar: Bool) throws {
        let q = bit(i, 30)
        let u = bit(i, 29)
        let size = bits(i, 23, 22)
        let opcode = bits(i, 15, 11)
        let rd = bits(i, 4, 0)
        let rn = bits(i, 9, 5)
        let rm = bits(i, 20, 16)
        let a = vread(rn)
        let b = vread(rm)

        if opcode >= 0b11000 {
            try simdThreeSameFP(i, q: q, u: u, opcode: opcode, a: a, b: b, rd: rd, scalar: scalar)
            return
        }

        // 論理演算（ベクトルのみ）
        if opcode == 0b00011 {
            guard !scalar else { throw undefined(i) }
            let d = vread(rd)
            var r = V128()
            switch (u, size) {
            case (false, 0): r = V128(a.lo & b.lo, a.hi & b.hi)                     // AND
            case (false, 1): r = V128(a.lo & ~b.lo, a.hi & ~b.hi)                   // BIC
            case (false, 2): r = V128(a.lo | b.lo, a.hi | b.hi)                     // ORR（MOV）
            case (false, _): r = V128(a.lo | ~b.lo, a.hi | ~b.hi)                   // ORN
            case (true, 0): r = V128(a.lo ^ b.lo, a.hi ^ b.hi)                      // EOR
            case (true, 1):                                                          // BSL
                r = V128((d.lo & a.lo) | (~d.lo & b.lo), (d.hi & a.hi) | (~d.hi & b.hi))
            case (true, 2):                                                          // BIT
                r = V128((d.lo & ~b.lo) | (a.lo & b.lo), (d.hi & ~b.hi) | (a.hi & b.hi))
            default:                                                                 // BIF
                r = V128((d.lo & b.lo) | (a.lo & ~b.lo), (d.hi & b.hi) | (a.hi & ~b.hi))
            }
            vwrite(rd, r, q: q)
            return
        }

        let esize = 8 &<< size
        if scalar {
            // スカラーで使えるもの
            switch opcode {
            case 0b00001, 0b00101, 0b01001, 0b01011: break                  // 飽和加減算・飽和シフト
            case 0b00110, 0b00111, 0b01000, 0b01010, 0b10000, 0b10001:
                guard size == 3 else { throw undefined(i) }
            case 0b10110:
                guard size == 1 || size == 2 else { throw undefined(i) }
            default:
                throw undefined(i)
            }
        } else if size == 3 && !q {
            throw undefined(i)
        }
        let elements = scalar ? 1 : (q ? 128 : 64) / esize

        // ペアごとの演算（SMAXP, UMAXP, SMINP, UMINP, ADDP）
        if opcode == 0b10100 || opcode == 0b10101 || opcode == 0b10111 {
            guard !(opcode == 0b10111 && u), size != 3 || opcode == 0b10111 else { throw undefined(i) }
            var r = V128()
            let half = elements / 2
            for e in 0..<elements {
                let src = e < half ? a : b
                let k = e < half ? e : e &- half
                let x = src.get(2 &* k, esize)
                let y = src.get(2 &* k &+ 1, esize)
                let v: UInt64
                switch opcode {
                case 0b10111: v = x &+ y
                case 0b10100: v = u ? (x > y ? x : y) : (sx(x, esize) > sx(y, esize) ? x : y)
                default: v = u ? (x < y ? x : y) : (sx(x, esize) < sx(y, esize) ? x : y)
                }
                r.set(e, esize, v)
            }
            vwrite(rd, r, q: q)
            return
        }

        let d = vread(rd)
        let m = mask(esize)
        var r = V128()
        for e in 0..<elements {
            let x = a.get(e, esize)
            let y = b.get(e, esize)
            let v: UInt64
            switch opcode {
            case 0b00000:   // SHADD / UHADD
                v = u ? (x &>> 1) &+ (y &>> 1) &+ (x & y & 1)
                      : UInt64(bitPattern: (sx(x, esize) &>> 1) &+ (sx(y, esize) &>> 1) &+ (sx(x, esize) & sx(y, esize) & 1))
            case 0b00010:   // SRHADD / URHADD
                v = u ? (x &>> 1) &+ (y &>> 1) &+ ((x | y) & 1)
                      : UInt64(bitPattern: (sx(x, esize) &>> 1) &+ (sx(y, esize) &>> 1) &+ ((sx(x, esize) | sx(y, esize)) & 1))
            case 0b00100:   // SHSUB / UHSUB
                v = u ? (x &>> 1) &- (y &>> 1) &- (~x & y & 1)
                      : UInt64(bitPattern: (sx(x, esize) &>> 1) &- (sx(y, esize) &>> 1) &- (~sx(x, esize) & sx(y, esize) & 1))
            case 0b00001: v = u ? uqadd(x, y, esize) : sqadd(x, y, esize)
            case 0b00101: v = u ? uqsub(x, y) : sqsub(x, y, esize)
            case 0b00110:   // CMGT / CMHI
                v = (u ? x > y : sx(x, esize) > sx(y, esize)) ? m : 0
            case 0b00111:   // CMGE / CMHS
                v = (u ? x >= y : sx(x, esize) >= sx(y, esize)) ? m : 0
            case 0b01000: v = shiftByRegister(x, y, esize: esize, unsigned: u, rounding: false, saturating: false)
            case 0b01001: v = shiftByRegister(x, y, esize: esize, unsigned: u, rounding: false, saturating: true)
            case 0b01010: v = shiftByRegister(x, y, esize: esize, unsigned: u, rounding: true, saturating: false)
            case 0b01011: v = shiftByRegister(x, y, esize: esize, unsigned: u, rounding: true, saturating: true)
            case 0b01100:   // SMAX / UMAX
                v = (u ? x > y : sx(x, esize) > sx(y, esize)) ? x : y
            case 0b01101:   // SMIN / UMIN
                v = (u ? x < y : sx(x, esize) < sx(y, esize)) ? x : y
            case 0b01110, 0b01111:   // SABD / UABD / SABA / UABA
                let diff: UInt64
                if u {
                    diff = x > y ? x &- y : y &- x
                } else {
                    let sxv = sx(x, esize)
                    let syv = sx(y, esize)
                    diff = UInt64(bitPattern: sxv > syv ? sxv &- syv : syv &- sxv)
                }
                v = opcode == 0b01111 ? d.get(e, esize) &+ diff : diff
            case 0b10000: v = u ? x &- y : x &+ y                                        // ADD / SUB
            case 0b10001: v = (u ? x == y : (x & y) != 0) ? m : 0                         // CMEQ / CMTST
            case 0b10010:                                                                 // MLA / MLS
                v = u ? d.get(e, esize) &- x &* y : d.get(e, esize) &+ x &* y
            case 0b10011:                                                                 // MUL / PMUL
                if u {
                    guard size == 0 else { throw undefined(i) }
                    v = polyMul(x, y, 8)
                } else {
                    guard size != 3 else { throw undefined(i) }
                    v = x &* y
                }
            case 0b10110:                                                                 // SQDMULH / SQRDMULH
                guard size == 1 || size == 2 else { throw undefined(i) }
                v = sqdmulh(x, y, esize, round: u)
            default:
                throw undefined(i)
            }
            r.set(e, esize, v & m)
        }
        writeResult(rd, r, q: q, scalar: scalar, esize: esize)
    }

    /// 3つの同じ形の浮動小数点（FADD, FMUL, FMLA, FCMEQ, FMAXP など）
    private func simdThreeSameFP(_ i: UInt32, q: Bool, u: Bool, opcode: Int, a: V128, b: V128,
                                 rd: Int, scalar: Bool) throws {
        let hiBit = bit(i, 23)
        let sz = bit(i, 22)
        let esize = sz ? 64 : 32
        if sz && !q && !scalar { throw undefined(i) }
        let elements = scalar ? 1 : (q ? 128 : 64) / esize
        let ones = mask(esize)

        enum Kind {
            case bin(FPOp)
            case pair(FPOp)
            case fma(Bool)            // true = FMLS
            case cmp(Int, Bool)       // 0=EQ 1=GE 2=GT, 絶対値で比べるか
        }
        let kind: Kind
        switch (u, hiBit, opcode) {
        case (false, false, 0b11000): kind = .bin(.maxnm)
        case (false, true, 0b11000): kind = .bin(.minnm)
        case (true, false, 0b11000): kind = .pair(.maxnm)
        case (true, true, 0b11000): kind = .pair(.minnm)
        case (false, false, 0b11001): kind = .fma(false)
        case (false, true, 0b11001): kind = .fma(true)
        case (false, false, 0b11010): kind = .bin(.add)
        case (false, true, 0b11010): kind = .bin(.sub)
        case (true, false, 0b11010): kind = .pair(.add)
        case (true, true, 0b11010): kind = .bin(.abd)
        case (false, false, 0b11011): kind = .bin(.mulx)
        case (true, false, 0b11011): kind = .bin(.mul)
        case (false, false, 0b11100): kind = .cmp(0, false)
        case (true, false, 0b11100): kind = .cmp(1, false)
        case (true, true, 0b11100): kind = .cmp(2, false)
        case (true, false, 0b11101): kind = .cmp(1, true)
        case (true, true, 0b11101): kind = .cmp(2, true)
        case (false, false, 0b11110): kind = .bin(.max)
        case (false, true, 0b11110): kind = .bin(.min)
        case (true, false, 0b11110): kind = .pair(.max)
        case (true, true, 0b11110): kind = .pair(.min)
        case (false, false, 0b11111): kind = .bin(.recps)
        case (false, true, 0b11111): kind = .bin(.rsqrts)
        case (true, false, 0b11111): kind = .bin(.div)
        default: throw undefined(i)
        }

        if scalar {
            switch kind {
            case .bin(let op) where op == .mulx || op == .recps || op == .rsqrts || op == .abd: break
            case .cmp: break
            default: throw undefined(i)
            }
        }

        var r = V128()
        switch kind {
        case .bin(let op):
            for e in 0..<elements {
                r.set(e, esize, fpBinary(op, a.get(e, esize), b.get(e, esize), esize))
            }
        case .pair(let op):
            let half = elements / 2
            for e in 0..<elements {
                let src = e < half ? a : b
                let k = e < half ? e : e &- half
                r.set(e, esize, fpBinary(op, src.get(2 &* k, esize), src.get(2 &* k &+ 1, esize), esize))
            }
        case .fma(let negate):
            let d = vread(rd)
            for e in 0..<elements {
                r.set(e, esize, fpMulAdd(d.get(e, esize), a.get(e, esize), b.get(e, esize), esize,
                                         negProduct: negate, negAddend: false))
            }
        case .cmp(let k, let absolute):
            for e in 0..<elements {
                let t = fpCompareOp(k, a.get(e, esize), b.get(e, esize), esize, absolute: absolute)
                r.set(e, esize, t ? ones : 0)
            }
        }
        writeResult(rd, r, q: q, scalar: scalar, esize: esize)
    }

    // MARK: 3つの違う形（SADDL, UMULL, ADDHN など。結果が広い/狭い）

    private func simdThreeDiff(_ i: UInt32, scalar: Bool) throws {
        let q = bit(i, 30)
        let u = bit(i, 29)
        let size = bits(i, 23, 22)
        let opcode = bits(i, 15, 12)
        let rd = bits(i, 4, 0)
        let a = vread(bits(i, 9, 5))
        let b = vread(bits(i, 20, 16))
        let d = vread(rd)
        if size == 3 && opcode == 0b1110 && !u && !scalar {   // PMULL/PMULL2（64 ビット → 128 ビット）
            let x = q ? a.hi : a.lo, y = q ? b.hi : b.lo
            let (lo, hi) = clmul64(x, y)
            vwrite(rd, V128(lo, hi)); return
        }
        guard size != 3 else { throw undefined(i) }
        let esize = 8 &<< size
        let wide = esize &* 2
        let wm = mask(wide)
        let elements = scalar ? 1 : 64 / esize
        let off = (q && !scalar) ? elements : 0

        if scalar {
            guard !u, size == 1 || size == 2,
                  opcode == 0b1001 || opcode == 0b1011 || opcode == 0b1101 else { throw undefined(i) }
        }

        /// 要素を広げる（符号つきなら符号拡張）
        @inline(__always) func ext(_ v: UInt64) -> UInt64 {
            u ? v : signExtend(v, esize) & wm
        }

        // 細くする命令（ADDHN, RADDHN, SUBHN, RSUBHN）
        if opcode == 0b0100 || opcode == 0b0110 {
            var r = V128()
            for e in 0..<elements {
                let x = a.get(e, wide)
                let y = b.get(e, wide)
                var s = opcode == 0b0100 ? x &+ y : x &- y
                if u { s = s &+ (UInt64(1) &<< UInt64(esize - 1)) }       // R 付き = 丸め
                r.set(e, esize, (s & wm) &>> UInt64(esize))
            }
            writeNarrow(rd, r.lo, q: q, scalar: false, esize: esize)
            return
        }

        var r = V128()
        for e in 0..<elements {
            let xn = a.get(e &+ off, esize)
            let xm = b.get(e &+ off, esize)
            let acc = d.get(e, wide)
            let v: UInt64
            switch opcode {
            case 0b0000: v = ext(xn) &+ ext(xm)                         // SADDL / UADDL
            case 0b0001: v = a.get(e, wide) &+ ext(xm)                   // SADDW / UADDW
            case 0b0010: v = ext(xn) &- ext(xm)                         // SSUBL / USUBL
            case 0b0011: v = a.get(e, wide) &- ext(xm)                   // SSUBW / USUBW
            case 0b0101, 0b0111:                                         // SABAL/UABAL, SABDL/UABDL
                let diff: UInt64
                if u {
                    diff = xn > xm ? xn &- xm : xm &- xn
                } else {
                    let p = sx(xn, esize)
                    let qv = sx(xm, esize)
                    diff = UInt64(bitPattern: p > qv ? p &- qv : qv &- p)
                }
                v = opcode == 0b0101 ? acc &+ diff : diff
            case 0b1000: v = acc &+ ext(xn) &* ext(xm)                  // SMLAL / UMLAL
            case 0b1010: v = acc &- ext(xn) &* ext(xm)                  // SMLSL / UMLSL
            case 0b1100: v = ext(xn) &* ext(xm)                         // SMULL / UMULL
            case 0b1001, 0b1011, 0b1101:                                 // SQDMLAL / SQDMLSL / SQDMULL
                guard !u, size == 1 || size == 2 else { throw undefined(i) }
                let p = sqdmull(xn, xm, esize)
                switch opcode {
                case 0b1001: v = sqadd(acc, p, wide)
                case 0b1011: v = sqsub(acc, p, wide)
                default: v = p
                }
            case 0b1110:                                                 // PMULL（8ビット → 16ビット）
                guard !u, size == 0 else { throw undefined(i) }
                v = polyMul(xn, xm, 8)
            default:
                throw undefined(i)
            }
            r.set(e, wide, v & wm)
        }
        if scalar {
            vwriteScalar(rd, r.lo, wide)
        } else {
            vwrite(rd, r)
        }
    }

    // MARK: 2つのレジスタ（NOT, CNT, REV, ABS, NEG, XTN, FABS, FCVTZS, SCVTF など）

    private func simdTwoRegMisc(_ i: UInt32, scalar: Bool) throws {
        let q = bit(i, 30)
        let u = bit(i, 29)
        let size = bits(i, 23, 22)
        let opcode = bits(i, 16, 12)
        let rd = bits(i, 4, 0)
        let a = vread(bits(i, 9, 5))

        // 浮動小数点のもの
        if opcode >= 0b10110 || (opcode >= 0b01100 && opcode <= 0b01111 && size >= 2) {
            try simdTwoRegMiscFP(i, q: q, u: u, opcode: opcode, a: a, rd: rd, scalar: scalar)
            return
        }

        let esize = 8 &<< size
        let m = mask(esize)

        // 細くする命令（XTN, SQXTN, UQXTN, SQXTUN）: size は結果の要素の幅
        if opcode == 0b10010 || opcode == 0b10100 {
            guard size != 3 else { throw undefined(i) }
            let wide = esize &* 2
            let elements = scalar ? 1 : 64 / esize
            if scalar && opcode == 0b10010 && !u { throw undefined(i) }      // XTN にスカラー版はない
            var r = V128()
            for e in 0..<elements {
                let x = a.get(e, wide)
                let v: UInt64
                switch (opcode, u) {
                case (0b10010, false): v = x & m                              // XTN
                case (0b10010, true): v = satSU(sx(x, wide), esize)          // SQXTUN
                case (0b10100, false): v = satS(sx(x, wide), esize)          // SQXTN
                default: v = satU(x, esize)                                   // UQXTN
                }
                r.set(e, esize, v)
            }
            writeNarrow(rd, r.lo, q: q, scalar: scalar, esize: esize)
            return
        }

        // SHLL / SHLL2（要素の幅だけ左シフトして広げる）
        if opcode == 0b10011 {
            guard u, !scalar, size != 3 else { throw undefined(i) }
            let wide = esize &* 2
            let elements = 64 / esize
            let off = q ? elements : 0
            var r = V128()
            for e in 0..<elements {
                r.set(e, wide, a.get(e &+ off, esize) &<< UInt64(esize))
            }
            vwrite(rd, r)
            return
        }

        if scalar {
            switch opcode {
            case 0b00011, 0b00111: break                                         // SUQADD/USQADD, SQABS/SQNEG
            case 0b01000, 0b01001, 0b01010, 0b01011:
                guard size == 3 else { throw undefined(i) }
            default:
                throw undefined(i)
            }
        } else if size == 3 && !q {
            throw undefined(i)
        }
        let elements = scalar ? 1 : (q ? 128 : 64) / esize
        var r = V128()

        // ペアを足して広げる（SADDLP, UADDLP, SADALP, UADALP）
        if opcode == 0b00010 || opcode == 0b00110 {
            guard size != 3 else { throw undefined(i) }
            let wide = esize &* 2
            let d = vread(rd)
            let outs = elements / 2
            for e in 0..<outs {
                var x = a.get(2 &* e, esize)
                var y = a.get(2 &* e &+ 1, esize)
                if !u {
                    x = signExtend(x, esize)
                    y = signExtend(y, esize)
                }
                var s = x &+ y
                if opcode == 0b00110 { s = s &+ d.get(e, wide) }
                r.set(e, wide, s & mask(wide))
            }
            vwrite(rd, r, q: q)
            return
        }

        // 要素の並びを逆にする（REV16, REV32, REV64）
        if opcode == 0b00000 || opcode == 0b00001 {
            let container: Int
            switch (u, opcode) {
            case (false, 0b00000): container = 64
            case (true, 0b00000): container = 32
            case (false, 0b00001): container = 16
            default: throw undefined(i)
            }
            guard esize < container else { throw undefined(i) }
            let per = container / esize
            for e in 0..<elements {
                let base = e - e % per
                let k = base &+ (per &- 1 &- (e - base))
                r.set(e, esize, a.get(k, esize))
            }
            vwrite(rd, r, q: q)
            return
        }

        // RBIT（size=01 だが中身はバイトごと）
        if u && opcode == 0b00101 && size == 1 {
            guard !scalar else { throw undefined(i) }
            for e in 0..<(q ? 16 : 8) { r.set(e, 8, reverseBits(a.get(e, 8), 8)) }
            vwrite(rd, r, q: q)
            return
        }

        let d = vread(rd)
        for e in 0..<elements {
            let x = a.get(e, esize)
            let v: UInt64
            switch (u, opcode) {
            case (false, 0b00011): v = suqadd(d.get(e, esize), x, esize)          // SUQADD
            case (true, 0b00011): v = usqadd(d.get(e, esize), x, esize)           // USQADD
            case (false, 0b00100): v = clsElement(x, esize)                        // CLS
            case (true, 0b00100): v = clzElement(x, esize)                         // CLZ
            case (false, 0b00101):                                                 // CNT
                guard size == 0 else { throw undefined(i) }
                v = UInt64(x.nonzeroBitCount)
            case (true, 0b00101):                                                  // NOT
                guard size == 0 else { throw undefined(i) }
                v = ~x & m
            case (false, 0b00111):                                                 // SQABS
                let s = sx(x, esize)
                v = s == sMin(esize) ? mask(esize - 1) : UInt64(bitPattern: s < 0 ? -s : s)
            case (true, 0b00111):                                                  // SQNEG
                let s = sx(x, esize)
                v = s == sMin(esize) ? mask(esize - 1) : UInt64(bitPattern: -s)
            case (false, 0b01000): v = sx(x, esize) > 0 ? m : 0                    // CMGT #0
            case (true, 0b01000): v = sx(x, esize) >= 0 ? m : 0                    // CMGE #0
            case (false, 0b01001): v = x == 0 ? m : 0                              // CMEQ #0
            case (true, 0b01001): v = sx(x, esize) <= 0 ? m : 0                    // CMLE #0
            case (false, 0b01010): v = sx(x, esize) < 0 ? m : 0                    // CMLT #0
            case (false, 0b01011):                                                 // ABS
                let s = sx(x, esize)
                v = UInt64(bitPattern: s < 0 ? 0 &- s : s)
            case (true, 0b01011): v = 0 &- x                                       // NEG
            default:
                throw undefined(i)
            }
            r.set(e, esize, v & m)
        }
        writeResult(rd, r, q: q, scalar: scalar, esize: esize)
    }

    /// 2つのレジスタの浮動小数点（FABS, FNEG, FSQRT, FRINT*, FCVT*, SCVTF, FCMxx #0, FCVTN/L）
    private func simdTwoRegMiscFP(_ i: UInt32, q: Bool, u: Bool, opcode: Int, a: V128,
                                  rd: Int, scalar: Bool) throws {
        let hiBit = bit(i, 23)
        let sz = bit(i, 22)

        // FCVTN / FCVTXN（細く）と FCVTL（広く）
        if opcode == 0b10110 || opcode == 0b10111 {
            guard !hiBit else { throw undefined(i) }
            let narrow = sz ? 32 : 16       // 細い方の幅
            let wideW = narrow &* 2
            if opcode == 0b10110 {
                if u { guard sz else { throw undefined(i) } }    // FCVTXN は double → single のみ
                else { guard !scalar else { throw undefined(i) } }
                let elements = scalar ? 1 : 64 / narrow
                var r = V128()
                for e in 0..<elements {
                    let x = a.get(e, wideW)
                    r.set(e, narrow, u ? fcvtRoundToOdd(x) : fpConvert(x, from: wideW, to: narrow))
                }
                writeNarrow(rd, r.lo, q: q, scalar: scalar, esize: narrow)
            } else {
                guard !u, !scalar else { throw undefined(i) }
                let elements = 64 / narrow
                let off = q ? elements : 0
                var r = V128()
                for e in 0..<elements {
                    r.set(e, wideW, fpConvert(a.get(e &+ off, narrow), from: narrow, to: wideW))
                }
                vwrite(rd, r)
            }
            return
        }

        let esize = sz ? 64 : 32
        if sz && !q && !scalar { throw undefined(i) }
        let elements = scalar ? 1 : (q ? 128 : 64) / esize
        let ones = mask(esize)
        var r = V128()

        for e in 0..<elements {
            let x = a.get(e, esize)
            let v: UInt64
            switch (u, hiBit, opcode) {
            case (false, true, 0b01100): v = fpCompareOp(2, x, 0, esize) ? ones : 0    // FCMGT #0
            case (true, true, 0b01100): v = fpCompareOp(1, x, 0, esize) ? ones : 0     // FCMGE #0
            case (false, true, 0b01101): v = fpCompareOp(0, x, 0, esize) ? ones : 0    // FCMEQ #0
            case (true, true, 0b01101): v = fpCompareOp(1, 0, x, esize) ? ones : 0     // FCMLE #0
            case (false, true, 0b01110): v = fpCompareOp(2, 0, x, esize) ? ones : 0    // FCMLT #0
            case (false, true, 0b01111):                                                // FABS
                guard !scalar else { throw undefined(i) }
                v = fpUnary(.abs, x, esize)
            case (true, true, 0b01111):                                                 // FNEG
                guard !scalar else { throw undefined(i) }
                v = fpUnary(.neg, x, esize)
            case (true, true, 0b11111):                                                 // FSQRT
                guard !scalar else { throw undefined(i) }
                v = fpUnary(.sqrt, x, esize)
            case (_, _, 0b11000), (_, _, 0b11001):                                      // FRINT*
                guard !scalar else { throw undefined(i) }
                let rule: FloatingPointRoundingRule
                switch (u, hiBit, opcode) {
                case (false, false, 0b11000): rule = .toNearestOrEven       // FRINTN
                case (false, true, 0b11000): rule = .up                     // FRINTP
                case (false, false, 0b11001): rule = .down                  // FRINTM
                case (false, true, 0b11001): rule = .towardZero             // FRINTZ
                case (true, false, 0b11000): rule = .toNearestOrAwayFromZero // FRINTA
                case (true, false, 0b11001), (true, true, 0b11001): rule = fpcrRounding   // FRINTX / FRINTI
                default: throw undefined(i)
                }
                v = fpUnary(.round(rule), x, esize)
            case (_, _, 0b11010), (_, _, 0b11011):                                      // FCVT[NPMZ][SU]
                let mode = ((opcode & 1) &<< 1) | (hiBit ? 1 : 0)
                // mode: 0=N, 1=P, 2=M, 3=Z
                v = fpToInt(x, fsize: esize, rule: roundingRule(mode), signed: !u, ibits: esize)
            case (_, false, 0b11100):                                                   // FCVTAS / FCVTAU
                v = fpToInt(x, fsize: esize, rule: .toNearestOrAwayFromZero, signed: !u, ibits: esize)
            case (_, false, 0b11101):                                                   // SCVTF / UCVTF
                v = intToFP(x, ibits: esize, signed: !u, fsize: esize)
            case (false, true, 0b11101):                                                // FRECPE
                v = fpRecipEstimate(x, esize)
            case (true, true, 0b11101):                                                 // FRSQRTE
                v = fpRecipSqrtEstimate(x, esize)
            default:
                throw undefined(i)
            }
            r.set(e, esize, v)
        }
        writeResult(rd, r, q: q, scalar: scalar, esize: esize)
    }

    /// FCVTXN: double → single を「奇数への丸め」で
    private func fcvtRoundToOdd(_ x: UInt64) -> UInt64 {
        let d = f64(x)
        if d.isNaN || d.isInfinite { return b32(Float(d)) }
        var f = Float(d)
        if Double(f) != d {
            // 0 方向に切り捨ててから、最下位ビットを 1 にする
            if Double(f).magnitude > d.magnitude {
                f = f.sign == .minus ? f.nextUp : f.nextDown
            }
            return b32(f) | 1
        }
        return b32(f)
    }

    // MARK: 全要素をまとめる（ADDV, UMAXV, SADDLV, FMAXV など）

    private func simdAcrossLanes(_ i: UInt32) throws {
        let q = bit(i, 30)
        let u = bit(i, 29)
        let size = bits(i, 23, 22)
        let opcode = bits(i, 16, 12)
        let rd = bits(i, 4, 0)
        let a = vread(bits(i, 9, 5))

        // 浮動小数点（FMAXNMV, FMINNMV, FMAXV, FMINV）: 4S のみ
        if opcode == 0b01100 || opcode == 0b01111 {
            guard u, q, size & 1 == 0 else { throw undefined(i) }
            let op: FPOp
            switch (opcode, bit(i, 23)) {
            case (0b01100, false): op = .maxnm
            case (0b01100, true): op = .minnm
            case (0b01111, false): op = .max
            default: op = .min
            }
            let x = fpBinary(op, a.get(0, 32), a.get(1, 32), 32)
            let y = fpBinary(op, a.get(2, 32), a.get(3, 32), 32)
            vwriteScalar(rd, fpBinary(op, x, y, 32), 32)
            return
        }

        guard size != 3, !(size == 2 && !q) else { throw undefined(i) }
        let esize = 8 &<< size
        let elements = (q ? 128 : 64) / esize
        switch (u, opcode) {
        case (_, 0b00011):                         // SADDLV / UADDLV
            var s: UInt64 = 0
            for e in 0..<elements {
                let x = a.get(e, esize)
                s = s &+ (u ? x : signExtend(x, esize))
            }
            vwriteScalar(rd, s, esize &* 2)
        case (_, 0b01010), (_, 0b11010):            // SMAXV/UMAXV, SMINV/UMINV
            let isMax = opcode == 0b01010
            var best = a.get(0, esize)
            for e in 1..<elements {
                let x = a.get(e, esize)
                let better: Bool
                if u {
                    better = isMax ? x > best : x < best
                } else {
                    better = isMax ? sx(x, esize) > sx(best, esize) : sx(x, esize) < sx(best, esize)
                }
                if better { best = x }
            }
            vwriteScalar(rd, best, esize)
        case (false, 0b11011):                      // ADDV
            var s: UInt64 = 0
            for e in 0..<elements { s = s &+ a.get(e, esize) }
            vwriteScalar(rd, s, esize)
        default:
            throw undefined(i)
        }
    }

    // MARK: コピー（DUP, INS, UMOV, SMOV）

    private func simdCopy(_ i: UInt32) throws {
        let q = bit(i, 30)
        let op = bit(i, 29)
        let imm5 = bits(i, 20, 16)
        let imm4 = bits(i, 14, 11)
        let rd = bits(i, 4, 0)
        let rn = bits(i, 9, 5)
        let size = imm5.trailingZeroBitCount
        guard size <= 3 else { throw undefined(i) }
        let esize = 8 &<< size
        let index = imm5 &>> (size &+ 1)

        if op {
            // INS（要素）: MOV Vd.T[index1], Vn.T[index2]
            guard q else { throw undefined(i) }
            let index2 = imm4 &>> size
            var r = vread(rd)
            r.set(index, esize, vread(rn).get(index2, esize))
            vwrite(rd, r)
            return
        }

        switch imm4 {
        case 0b0000:   // DUP（要素）
            guard !(size == 3 && !q) else { throw undefined(i) }
            let v = vread(rn).get(index, esize)
            var r = V128()
            for e in 0..<((q ? 128 : 64) / esize) { r.set(e, esize, v) }
            vwrite(rd, r, q: q)
        case 0b0001:   // DUP（汎用レジスタ）
            guard !(size == 3 && !q) else { throw undefined(i) }
            let v = readX(regs, rn) & mask(esize)
            var r = V128()
            for e in 0..<((q ? 128 : 64) / esize) { r.set(e, esize, v) }
            vwrite(rd, r, q: q)
        case 0b0011:   // INS（汎用レジスタ）: MOV Vd.T[index], Xn
            guard q else { throw undefined(i) }
            var r = vread(rd)
            r.set(index, esize, readX(regs, rn))
            vwrite(rd, r)
        case 0b0101:   // SMOV
            guard size < 3, !(size == 2 && !q) else { throw undefined(i) }
            let v = signExtend(vread(rn).get(index, esize), esize)
            writeX(regs, rd, q ? v : v & 0xFFFF_FFFF)
        case 0b0111:   // UMOV
            guard q ? size == 3 : size < 3 else { throw undefined(i) }
            writeX(regs, rd, vread(rn).get(index, esize))
        default:
            throw undefined(i)
        }
    }

    /// スカラーの DUP（MOV Sd, Vn.S[1] など）
    private func simdScalarCopy(_ i: UInt32) throws {
        guard !bit(i, 29), bits(i, 14, 11) == 0 else { throw undefined(i) }
        let imm5 = bits(i, 20, 16)
        let size = imm5.trailingZeroBitCount
        guard size <= 3 else { throw undefined(i) }
        let esize = 8 &<< size
        let index = imm5 &>> (size &+ 1)
        vwriteScalar(bits(i, 4, 0), vread(bits(i, 9, 5)).get(index, esize), esize)
    }

    /// スカラーのペア演算（ADDP Dd, Vn.2D / FADDP Sd, Vn.2S / FMAXP など）
    private func simdScalarPairwise(_ i: UInt32) throws {
        let u = bit(i, 29)
        let size = bits(i, 23, 22)
        let opcode = bits(i, 16, 12)
        let rd = bits(i, 4, 0)
        let a = vread(bits(i, 9, 5))
        if !u {
            guard opcode == 0b11011, size == 3 else { throw undefined(i) }   // ADDP（D のみ）
            vwriteScalar(rd, a.lo &+ a.hi, 64)
            return
        }
        let esize = bit(i, 22) ? 64 : 32
        let op: FPOp
        switch (opcode, bit(i, 23)) {
        case (0b01100, false): op = .maxnm
        case (0b01100, true): op = .minnm
        case (0b01101, false): op = .add
        case (0b01111, false): op = .max
        case (0b01111, true): op = .min
        default: throw undefined(i)
        }
        vwriteScalar(rd, fpBinary(op, a.get(0, esize), a.get(1, esize), esize), esize)
    }

    // MARK: 即値（MOVI, MVNI, ORR, BIC, FMOV）

    private func simdModifiedImmediate(_ i: UInt32) throws {
        let q = bit(i, 30)
        let op = bit(i, 29)
        let cmode = bits(i, 15, 12)
        let rd = bits(i, 4, 0)
        guard !bit(i, 11) else { throw undefined(i) }       // o2 = 1 は半精度の FMOV（持っていない）
        let imm8 = UInt64((bits(i, 18, 16) &<< 5) | bits(i, 9, 5))

        // 64 ビットの即値を作る
        var imm: UInt64
        switch cmode &>> 1 {
        case 0, 1, 2, 3:
            let v = imm8 &<< UInt64(8 &* (cmode &>> 1))
            imm = v | (v &<< 32)
        case 4, 5:
            let v = imm8 &<< UInt64(8 &* ((cmode &>> 1) & 1))
            imm = v | (v &<< 16) | (v &<< 32) | (v &<< 48)
        case 6:
            let v = (cmode & 1) == 0 ? (imm8 &<< 8) | 0xFF : (imm8 &<< 16) | 0xFFFF
            imm = v | (v &<< 32)
        default:
            if cmode == 0b1110 {
                if op {
                    // 各ビットを 1 バイトに広げる
                    imm = 0
                    for k in 0..<8 where (imm8 &>> UInt64(k)) & 1 == 1 {
                        imm |= UInt64(0xFF) &<< UInt64(k &* 8)
                    }
                } else {
                    imm = imm8 &* 0x0101_0101_0101_0101
                }
            } else {
                // FMOV（ベクトル・即値）
                if op {
                    guard q else { throw undefined(i) }
                    imm = vfpExpandImm(Int(imm8), 64)
                } else {
                    let s = vfpExpandImm(Int(imm8), 32)
                    imm = s | (s &<< 32)
                }
            }
        }

        let isOrrBic = (cmode & 1) == 1 && (cmode &>> 2) != 3 && cmode < 12
        if isOrrBic {
            let d = vread(rd)
            let r: V128
            if op {   // BIC
                r = V128(d.lo & ~imm, d.hi & ~imm)
            } else {  // ORR
                r = V128(d.lo | imm, d.hi | imm)
            }
            vwrite(rd, r, q: q)
            return
        }
        // MOVI / MVNI / FMOV
        if op && cmode != 0b1110 && cmode != 0b1111 { imm = ~imm }
        vwrite(rd, V128(imm, imm), q: q)
    }

    // MARK: 即値シフト（SHL, USHR, SSHR, SHRN, USHLL, SCVTF #fbits など）

    private func simdShiftImmediate(_ i: UInt32, scalar: Bool) throws {
        let q = bit(i, 30)
        let u = bit(i, 29)
        let immh = bits(i, 22, 19)
        let immhb = bits(i, 22, 16)
        let opcode = bits(i, 15, 11)
        let rd = bits(i, 4, 0)
        let a = vread(bits(i, 9, 5))
        guard immh != 0 else { throw undefined(i) }
        let hsb = 3 &- (immh.leadingZeroBitCount &- (Int.bitWidth &- 4))
        let esize = 8 &<< hsb
        let shiftR = esize &* 2 &- immhb
        let shiftL = immhb &- esize
        let m = mask(esize)

        // 細くする右シフト（SHRN, RSHRN, SQSHRN, UQSHRN, SQRSHRN, UQRSHRN, SQSHRUN, SQRSHRUN）
        if opcode >= 0b10000 && opcode <= 0b10011 {
            guard immh & 8 == 0 else { throw undefined(i) }
            if scalar && opcode <= 0b10001 && !u { throw undefined(i) }   // SHRN/RSHRN にスカラー版はない
            let wide = esize &* 2
            let rounding = opcode & 1 == 1
            let elements = scalar ? 1 : 64 / esize
            var r = V128()
            for e in 0..<elements {
                let x = a.get(e, wide)
                let v: UInt64
                switch (u, opcode &>> 1) {
                case (false, 0b1000):   // SHRN / RSHRN
                    v = UInt64(bitPattern: shiftRightImm(x, shiftR, esize: wide, unsigned: true, rounding: rounding)) & m
                case (true, 0b1000):    // SQSHRUN / SQRSHRUN
                    v = satSU(shiftRightImm(x, shiftR, esize: wide, unsigned: false, rounding: rounding), esize)
                case (false, _):        // SQSHRN / SQRSHRN
                    v = satS(shiftRightImm(x, shiftR, esize: wide, unsigned: false, rounding: rounding), esize)
                default:                // UQSHRN / UQRSHRN
                    v = satU(UInt64(bitPattern: shiftRightImm(x, shiftR, esize: wide, unsigned: true, rounding: rounding)), esize)
                }
                r.set(e, esize, v)
            }
            writeNarrow(rd, r.lo, q: q, scalar: scalar, esize: esize)
            return
        }

        // 広げる左シフト（SSHLL, USHLL = SXTL, UXTL）
        if opcode == 0b10100 {
            guard immh & 8 == 0, !scalar else { throw undefined(i) }
            let wide = esize &* 2
            let elements = 64 / esize
            let off = q ? elements : 0
            var r = V128()
            for e in 0..<elements {
                var x = a.get(e &+ off, esize)
                if !u { x = signExtend(x, esize) }
                r.set(e, wide, (x &<< UInt64(shiftL)) & mask(wide))
            }
            vwrite(rd, r)
            return
        }

        if scalar {
            switch opcode {
            case 0b01110, 0b01100, 0b11100, 0b11111: break      // 飽和シフト・固定小数点変換
            default:
                guard immh & 8 != 0 else { throw undefined(i) } // ほかは D のみ
            }
        } else if immh & 8 != 0 && !q {
            throw undefined(i)
        }
        let elements = scalar ? 1 : (q ? 128 : 64) / esize

        // 固定小数点 ⇔ 浮動小数点（SCVTF, UCVTF, FCVTZS, FCVTZU）
        if opcode == 0b11100 || opcode == 0b11111 {
            guard esize >= 32 else { throw undefined(i) }
            var r = V128()
            for e in 0..<elements {
                let x = a.get(e, esize)
                let v = opcode == 0b11100
                    ? intToFP(x, ibits: esize, signed: !u, fsize: esize, fbits: shiftR)
                    : fpToInt(x, fsize: esize, rule: .towardZero, signed: !u, ibits: esize, fbits: shiftR)
                r.set(e, esize, v)
            }
            writeResult(rd, r, q: q, scalar: scalar, esize: esize)
            return
        }

        let d = vread(rd)
        var r = V128()
        for e in 0..<elements {
            let x = a.get(e, esize)
            let v: UInt64
            switch (u, opcode) {
            case (_, 0b00000):    // SSHR / USHR
                v = UInt64(bitPattern: shiftRightImm(x, shiftR, esize: esize, unsigned: u, rounding: false))
            case (_, 0b00010):    // SSRA / USRA
                v = d.get(e, esize) &+ UInt64(bitPattern: shiftRightImm(x, shiftR, esize: esize, unsigned: u, rounding: false))
            case (_, 0b00100):    // SRSHR / URSHR
                v = UInt64(bitPattern: shiftRightImm(x, shiftR, esize: esize, unsigned: u, rounding: true))
            case (_, 0b00110):    // SRSRA / URSRA
                v = d.get(e, esize) &+ UInt64(bitPattern: shiftRightImm(x, shiftR, esize: esize, unsigned: u, rounding: true))
            case (true, 0b01000): // SRI
                let mk = lsr64(m, shiftR)
                v = (d.get(e, esize) & ~mk) | lsr64(x, shiftR)
            case (false, 0b01010): // SHL
                v = x &<< UInt64(shiftL)
            case (true, 0b01010):  // SLI
                let mk = (m &<< UInt64(shiftL)) & m
                v = (d.get(e, esize) & ~mk) | ((x &<< UInt64(shiftL)) & mk)
            case (true, 0b01100):  // SQSHLU
                let s = sx(x, esize)
                v = s < 0 ? 0 : uqshlValue(UInt64(s), shiftL, esize)
            case (false, 0b01110): // SQSHL（即値）
                v = sqshlValue(sx(x, esize), shiftL, esize)
            case (true, 0b01110):  // UQSHL（即値）
                v = uqshlValue(x, shiftL, esize)
            default:
                throw undefined(i)
            }
            r.set(e, esize, v & m)
        }
        writeResult(rd, r, q: q, scalar: scalar, esize: esize)
    }

    // MARK: 表引き（TBL, TBX）・並べ替え（ZIP, UZP, TRN）・EXT

    private func simdTable(_ i: UInt32) throws {
        guard bits(i, 23, 22) == 0 else { throw undefined(i) }
        let q = bit(i, 30)
        let len = bits(i, 14, 13) &+ 1
        let isTBX = bit(i, 12)
        let rd = bits(i, 4, 0)
        let rn = bits(i, 9, 5)
        let idx = vread(bits(i, 20, 16))
        var table = [V128]()
        for k in 0..<len { table.append(vread((rn &+ k) & 31)) }
        var r = isTBX ? vread(rd) : V128()
        let n = q ? 16 : 8
        for e in 0..<n {
            let k = Int(idx.get(e, 8))
            if k < len &* 16 {
                r.set(e, 8, table[k &>> 4].get(k & 15, 8))
            } else if !isTBX {
                r.set(e, 8, 0)
            }
        }
        vwrite(rd, r, q: q)
    }

    private func simdPermute(_ i: UInt32) throws {
        let q = bit(i, 30)
        let size = bits(i, 23, 22)
        guard !(size == 3 && !q) else { throw undefined(i) }
        let opcode = bits(i, 14, 12)
        let rd = bits(i, 4, 0)
        let a = vread(bits(i, 9, 5))
        let b = vread(bits(i, 20, 16))
        let esize = 8 &<< size
        let elements = (q ? 128 : 64) / esize
        let half = elements / 2
        var r = V128()
        switch opcode {
        case 0b001, 0b101:   // UZP1 / UZP2
            let part = opcode == 0b101 ? 1 : 0
            for e in 0..<elements {
                let k = 2 &* e &+ part
                r.set(e, esize, k < elements ? a.get(k, esize) : b.get(k &- elements, esize))
            }
        case 0b010, 0b110:   // TRN1 / TRN2
            let part = opcode == 0b110 ? 1 : 0
            for p in 0..<half {
                r.set(2 &* p, esize, a.get(2 &* p &+ part, esize))
                r.set(2 &* p &+ 1, esize, b.get(2 &* p &+ part, esize))
            }
        case 0b011, 0b111:   // ZIP1 / ZIP2
            let base = opcode == 0b111 ? half : 0
            for p in 0..<half {
                r.set(2 &* p, esize, a.get(base &+ p, esize))
                r.set(2 &* p &+ 1, esize, b.get(base &+ p, esize))
            }
        default:
            throw undefined(i)
        }
        vwrite(rd, r, q: q)
    }

    private func simdExtract(_ i: UInt32) throws {
        guard bits(i, 23, 22) == 0 else { throw undefined(i) }
        let q = bit(i, 30)
        let pos = bits(i, 14, 11)
        if !q && pos >= 8 { throw undefined(i) }
        let a = vread(bits(i, 9, 5))
        let b = vread(bits(i, 20, 16))
        let n = q ? 16 : 8
        var r = V128()
        for e in 0..<n {
            let k = pos &+ e
            r.set(e, 8, k < n ? a.get(k, 8) : b.get(k &- n, 8))
        }
        vwrite(bits(i, 4, 0), r, q: q)
    }

    // MARK: 要素を指定する演算（MUL/MLA/FMUL/FMLA by element, SMULL by element など）

    private func simdIndexed(_ i: UInt32, scalar: Bool) throws {
        let q = bit(i, 30)
        let u = bit(i, 29)
        let size = bits(i, 23, 22)
        let opcode = bits(i, 15, 12)
        let l = bits(i, 21, 21)
        let mBit = bits(i, 20, 20)
        let h = bits(i, 11, 11)
        let rd = bits(i, 4, 0)
        let a = vread(bits(i, 9, 5))

        let isFP = (!u && (opcode == 0b0001 || opcode == 0b0101 || opcode == 0b1001)) || (u && opcode == 0b1001)
        if isFP {
            guard size & 2 != 0 else { throw undefined(i) }
            let sz = size & 1 == 1
            let esize = sz ? 64 : 32
            let index: Int
            if sz {
                guard l == 0, q || scalar else { throw undefined(i) }
                index = h
            } else {
                index = (h &<< 1) | l
            }
            let rm = (mBit &<< 4) | bits(i, 19, 16)
            let y = vread(rm).get(index, esize)
            let elements = scalar ? 1 : (q ? 128 : 64) / esize
            let d = vread(rd)
            var r = V128()
            for e in 0..<elements {
                let x = a.get(e, esize)
                let v: UInt64
                switch (u, opcode) {
                case (false, 0b0001): v = fpMulAdd(d.get(e, esize), x, y, esize, negProduct: false, negAddend: false)
                case (false, 0b0101): v = fpMulAdd(d.get(e, esize), x, y, esize, negProduct: true, negAddend: false)
                case (false, _): v = fpBinary(.mul, x, y, esize)
                default: v = fpBinary(.mulx, x, y, esize)
                }
                r.set(e, esize, v)
            }
            writeResult(rd, r, q: q, scalar: scalar, esize: esize)
            return
        }

        let index: Int
        let rm: Int
        switch size {
        case 1:
            index = (h &<< 2) | (l &<< 1) | mBit
            rm = bits(i, 19, 16)
        case 2:
            index = (h &<< 1) | l
            rm = (mBit &<< 4) | bits(i, 19, 16)
        default:
            throw undefined(i)
        }
        let esize = 8 &<< size
        let m = mask(esize)
        let y = vread(rm).get(index, esize)
        let d = vread(rd)

        // 広げる演算（SMULL, UMLAL, SQDMULL など）
        let isLong = opcode == 0b0010 || opcode == 0b0110 || opcode == 0b1010 ||
                     (!u && (opcode == 0b0011 || opcode == 0b0111 || opcode == 0b1011))
        if isLong {
            if scalar && (u || opcode == 0b0010 || opcode == 0b0110 || opcode == 0b1010) { throw undefined(i) }
            let wide = esize &* 2
            let wm = mask(wide)
            let elements = scalar ? 1 : 64 / esize
            let off = (q && !scalar) ? elements : 0
            let ey = u ? y : signExtend(y, esize) & wm
            var r = V128()
            for e in 0..<elements {
                let x0 = a.get(e &+ off, esize)
                let x = u ? x0 : signExtend(x0, esize) & wm
                let acc = d.get(e, wide)
                let v: UInt64
                switch opcode {
                case 0b0010: v = acc &+ x &* ey                        // SMLAL / UMLAL
                case 0b0110: v = acc &- x &* ey                        // SMLSL / UMLSL
                case 0b1010: v = x &* ey                               // SMULL / UMULL
                case 0b0011: v = sqadd(acc, sqdmull(x0, y, esize), wide)   // SQDMLAL
                case 0b0111: v = sqsub(acc, sqdmull(x0, y, esize), wide)   // SQDMLSL
                default: v = sqdmull(x0, y, esize)                     // SQDMULL
                }
                r.set(e, wide, v & wm)
            }
            if scalar {
                vwriteScalar(rd, r.lo, wide)
            } else {
                vwrite(rd, r)
            }
            return
        }

        let elements = scalar ? 1 : (q ? 128 : 64) / esize
        if scalar && !(opcode == 0b1100 || opcode == 0b1101) { throw undefined(i) }
        var r = V128()
        for e in 0..<elements {
            let x = a.get(e, esize)
            let v: UInt64
            switch (u, opcode) {
            case (true, 0b0000): v = d.get(e, esize) &+ x &* y       // MLA
            case (true, 0b0100): v = d.get(e, esize) &- x &* y       // MLS
            case (false, 0b1000): v = x &* y                          // MUL
            case (false, 0b1100): v = sqdmulh(x, y, esize, round: false)   // SQDMULH
            case (false, 0b1101): v = sqdmulh(x, y, esize, round: true)    // SQRDMULH
            default: throw undefined(i)
            }
            r.set(e, esize, v & m)
        }
        writeResult(rd, r, q: q, scalar: scalar, esize: esize)
    }
}
