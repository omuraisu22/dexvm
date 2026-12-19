import ArmSIMD
// Arm64FP.swift — 浮動小数点と SIMD（NEON）の命令

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif

@inline(__always) func f32(_ b: UInt64) -> Float { Float(bitPattern: UInt32(truncatingIfNeeded: b)) }
@inline(__always) func f64(_ b: UInt64) -> Double { Double(bitPattern: b) }
@inline(__always) func b32(_ f: Float) -> UInt64 { UInt64(f.bitPattern) }
@inline(__always) func b64(_ d: Double) -> UInt64 { d.bitPattern }

/// 半精度（16 ビット）⇔ 単精度
func halfToFloat(_ h: UInt16) -> Float {
    let s = UInt32(h >> 15) << 31
    let e = Int((h >> 10) & 0x1f), m = UInt32(h & 0x3ff)
    if e == 0 {
        if m == 0 { return Float(bitPattern: s) }
        let f = Float(m) / 1024.0 / 16384.0
        return s != 0 ? -f : f
    }
    if e == 31 { return Float(bitPattern: s | 0x7f80_0000 | (m << 13)) }
    return Float(bitPattern: s | UInt32(e - 15 + 127) << 23 | (m << 13))
}
func floatToHalf(_ f: Float) -> UInt16 {
    let b = f.bitPattern
    let s = UInt16((b >> 16) & 0x8000)
    if f.isNaN { return s | 0x7e00 }
    let a = abs(f)
    if a >= 65520 { return s | 0x7c00 }
    if a < 6.103515625e-05 { return s | UInt16((a * 16777216.0).rounded(.toNearestOrEven)) }
    var e = Int((b >> 23) & 0xff) - 127 + 15
    var m = (b & 0x7f_ffff) + 0x1000
    if m & 0x80_0000 != 0 { m = 0; e += 1 }
    if e >= 31 { return s | 0x7c00 }
    return s | UInt16(e) << 10 | UInt16(m >> 13)
}

/// 浮動小数点 → 整数（飽和・NaN は 0）
func fcvtInt(_ d: Double, signed: Bool, bits: Int) -> UInt64 {
    if d.isNaN { return 0 }
    if signed {
        let mx = bits == 64 ? 9.223372036854775807e18 : Double(Int32.max)
        let mn = bits == 64 ? -9.223372036854775808e18 : Double(Int32.min)
        if d >= mx { return bits == 64 ? UInt64(bitPattern: Int64.max) : UInt64(UInt32(bitPattern: Int32.max)) }
        if d <= mn { return bits == 64 ? UInt64(bitPattern: Int64.min) : UInt64(UInt32(bitPattern: Int32.min)) }
        let v = Int64(d)
        return bits == 64 ? UInt64(bitPattern: v) : UInt64(UInt32(bitPattern: Int32(truncatingIfNeeded: v)))
    } else {
        if d <= 0 { return 0 }
        if bits == 64 { return d >= 1.8446744073709552e19 ? UInt64.max : UInt64(d) }
        return d >= 4294967295.0 ? 0xffff_ffff : UInt64(UInt32(d))
    }
}
func roundMode(_ d: Double, _ m: Int) -> Double {
    switch m {
    case 0: return d.rounded(.toNearestOrEven)
    case 1: return d.rounded(.up)
    case 2: return d.rounded(.down)
    case 3: return d.rounded(.towardZero)
    default: return d.rounded(.toNearestOrAwayFromZero)
    }
}
func fmaxIEEE(_ a: Double, _ b: Double, nm: Bool, isMax: Bool) -> Double {
    if a.isNaN || b.isNaN {
        if nm { if a.isNaN && !b.isNaN { return b }; if b.isNaN && !a.isNaN { return a } }
        return .nan
    }
    if a == 0 && b == 0 { // ±0
        if isMax { return (a.sign == .plus || b.sign == .plus) ? 0.0 : -0.0 }
        return (a.sign == .minus || b.sign == .minus) ? -0.0 : 0.0
    }
    return isMax ? (a > b ? a : b) : (a < b ? a : b)
}

extension Arm64 {
    func fpGet(_ r: Int, _ type: UInt32) -> Double {
        switch type {
        case 0: return Double(S(r))
        case 1: return D(r)
        default: return Double(halfToFloat(UInt16(truncatingIfNeeded: vlo(r))))
        }
    }
    func fpSet(_ r: Int, _ type: UInt32, _ d: Double) {
        switch type {
        case 0: setS(r, Float(d))
        case 1: setD(r, d)
        default: setV(r, UInt64(floatToHalf(Float(d))), 0)
        }
    }
    /// 計算は Double で（単精度の結果は Float に丸める。足し算・掛け算は同じ結果になる）
    func fpOp2(_ op: UInt32, _ a: Double, _ b: Double, single: Bool) -> Double {
        if single {
            let x = Float(a), y = Float(b)
            switch op {
            case 0: return Double(x * y)
            case 1: return Double(x / y)
            case 2: return Double(x + y)
            case 3: return Double(x - y)
            case 8: return Double(-(x * y))
            default: break
            }
        } else {
            switch op {
            case 0: return a * b
            case 1: return a / b
            case 2: return a + b
            case 3: return a - b
            case 8: return -(a * b)
            default: break
            }
        }
        switch op {
        case 4: return fmaxIEEE(a, b, nm: false, isMax: true)
        case 5: return fmaxIEEE(a, b, nm: false, isMax: false)
        case 6: return fmaxIEEE(a, b, nm: true, isMax: true)
        default: return fmaxIEEE(a, b, nm: true, isMax: false)
        }
    }
    func fcmpFlags(_ a: Double, _ b: Double) {
        if a.isNaN || b.isNaN { setNZCV4(0b0011) }
        else if a == b { setNZCV4(0b0110) }
        else if a < b { setNZCV4(0b1000) }
        else { setNZCV4(0b0010) }
    }
    static func vfpExpand(_ imm8: UInt32, _ n: Int) -> UInt64 {
        let e = n == 32 ? 8 : (n == 64 ? 11 : 5)
        let f = n - e - 1
        let sign = UInt64((imm8 >> 7) & 1)
        let b6 = UInt64((imm8 >> 6) & 1)
        let exp = ((b6 ^ 1) << UInt64(e - 1)) | (b6 == 1 ? ones(e - 3) << 2 : 0) | UInt64((imm8 >> 4) & 3)
        let frac = UInt64(imm8 & 0xf) << UInt64(f - 4)
        return sign << UInt64(n - 1) | exp << UInt64(f) | frac
    }

    func simdFP(_ i: UInt32) throws {
        if (i >> 24) & 0x5f == 0x1e { try scalarFP(i); return }
        if (i >> 24) & 0xff == 0x1f { // FMADD など
            let type = (i >> 22) & 3
            let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31), ra = Int((i >> 10) & 31)
            let o1 = (i >> 21) & 1, o0 = (i >> 15) & 1
            if type == 0 {
                let a = S(ra), n = S(rn), m = S(rm)
                var r: Float
                switch (o1, o0) {
                case (0, 0): r = (n * m + a); r = fmaf(n, m, a)
                case (0, 1): r = fmaf(-n, m, a)
                case (1, 0): r = fmaf(-n, m, -a)
                default: r = fmaf(n, m, -a)
                }
                setS(rd, r)
            } else {
                let a = fpGet(ra, type), n = fpGet(rn, type), m = fpGet(rm, type)
                var r: Double
                switch (o1, o0) {
                case (0, 0): r = fma(n, m, a)
                case (0, 1): r = fma(-n, m, a)
                case (1, 0): r = fma(-n, m, -a)
                default: r = fma(n, m, -a)
                }
                fpSet(rd, type, r)
            }
            return
        }
        if i >> 31 == 0 { try advSIMD(i); return }
        throw undef(i)
    }

    func scalarFP(_ i: UInt32) throws {
        let type = (i >> 22) & 3
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let sf = i >> 31 == 1
        if (i >> 21) & 1 == 0 { // 固定小数点との変換
            let rmode = (i >> 19) & 3, opcode = (i >> 16) & 7
            let fbits = 64 - Int((i >> 10) & 0x3f)
            let scale = Double(sign: .plus, exponent: fbits, significand: 1)
            switch (rmode, opcode) {
            case (0, 2): fpSet(rd, type, Double(Int64(bitPattern: sf ? X(rn) : sx(X(rn), 32))) / scale)
            case (0, 3): fpSet(rd, type, Double(sf ? X(rn) : X(rn) & 0xffff_ffff) / scale)
            case (3, 0): setR(rd, fcvtInt((fpGet(rn, type) * scale).rounded(.towardZero), signed: true, bits: sf ? 64 : 32), sf)
            case (3, 1): setR(rd, fcvtInt((fpGet(rn, type) * scale).rounded(.towardZero), signed: false, bits: sf ? 64 : 32), sf)
            default: throw undef(i)
            }
            return
        }
        switch (i >> 10) & 3 {
        case 0:
            if (i >> 10) & 0x3f == 0 { // 整数との変換・FMOV
                let rmode = (i >> 19) & 3, opcode = (i >> 16) & 7
                switch opcode {
                case 0, 1, 4, 5: // FCVT*S/U
                    let signed = opcode & 1 == 0
                    let m: Int = opcode >= 4 ? 4 : Int(rmode)
                    let d = roundMode(fpGet(rn, type), m)
                    setR(rd, fcvtInt(d, signed: signed, bits: sf ? 64 : 32), sf)
                case 2: fpSet(rd, type, sf ? Double(Int64(bitPattern: X(rn))) : Double(Int32(truncatingIfNeeded: X(rn))))
                case 3:
                    if type == 0 { setS(rd, sf ? Float(X(rn)) : Float(UInt32(truncatingIfNeeded: X(rn)))) }
                    else { fpSet(rd, type, sf ? Double(X(rn)) : Double(UInt32(truncatingIfNeeded: X(rn)))) }
                case 6: // FMOV 汎用 ← FP
                    if rmode == 1 { setX(rd, vhi(rn)) }
                    else if type == 3 { setR(rd, vlo(rn) & 0xffff, sf) }
                    else { setR(rd, sf ? vlo(rn) : vlo(rn) & 0xffff_ffff, sf) }
                case 7: // FMOV FP ← 汎用
                    if rmode == 1 { setV(rd, vlo(rd), X(rn)) }
                    else if type == 3 { setV(rd, X(rn) & 0xffff, 0) }
                    else { setV(rd, sf ? X(rn) : X(rn) & 0xffff_ffff, 0) }
                default: throw undef(i)
                }
                return
            }
            if (i >> 10) & 0x1f == 0x10 { // 1 つの元
                let opcode = (i >> 15) & 0x3f
                let a = fpGet(rn, type)
                switch opcode {
                case 0: setV(rd, type == 1 ? vlo(rn) : (type == 0 ? vlo(rn) & 0xffff_ffff : vlo(rn) & 0xffff), 0)
                case 1: fpSet(rd, type, abs(a))
                case 2:
                    if type == 1 { setV(rd, vlo(rn) ^ (1 << 63), 0) } else if type == 0 { setV(rd, (vlo(rn) ^ 0x8000_0000) & 0xffff_ffff, 0) } else { setV(rd, (vlo(rn) ^ 0x8000) & 0xffff, 0) }
                case 3: if type == 0 { setS(rd, S(rn).squareRoot()) } else { fpSet(rd, type, a.squareRoot()) }
                case 4: setS(rd, type == 3 ? halfToFloat(UInt16(truncatingIfNeeded: vlo(rn))) : Float(a))
                case 5: setD(rd, a)
                case 7: setV(rd, UInt64(floatToHalf(type == 1 ? Float(a) : S(rn))), 0)
                case 8...15:
                    let m: Int
                    switch opcode { case 8: m = 0; case 9: m = 1; case 10: m = 2; case 11: m = 3; case 12: m = 4; default: m = 0 }
                    if type == 0 { setS(rd, Float(roundMode(Double(S(rn)), m))) } else { fpSet(rd, type, roundMode(a, m)) }
                default: throw undef(i)
                }
                return
            }
            if (i >> 10) & 0xf == 0x8 { // FCMP
                let a = fpGet(rn, type)
                let b = (i >> 3) & 1 == 1 ? 0.0 : fpGet(rm, type)
                fcmpFlags(a, b)
                return
            }
            if (i >> 10) & 7 == 4 { // FMOV 即値
                let imm8 = (i >> 13) & 0xff
                switch type {
                case 0: setV(rd, Arm64.vfpExpand(imm8, 32), 0)
                case 1: setV(rd, Arm64.vfpExpand(imm8, 64), 0)
                default: setV(rd, Arm64.vfpExpand(imm8, 16), 0)
                }
                return
            }
            throw undef(i)
        case 1: // FCCMP
            if cond((i >> 12) & 0xf) { fcmpFlags(fpGet(rn, type), fpGet(rm, type)) } else { setNZCV4(i & 0xf) }
        case 2: // 2 つの元
            let op = (i >> 12) & 0xf
            if op > 8 { throw undef(i) }
            fpSet(rd, type, fpOp2(op, fpGet(rn, type), fpGet(rm, type), single: type == 0))
        default: // FCSEL
            let src = cond((i >> 12) & 0xf) ? rn : rm
            setV(rd, type == 1 ? vlo(src) : (type == 0 ? vlo(src) & 0xffff_ffff : vlo(src) & 0xffff), 0)
        }
    }

    // MARK: NEON
    func advSIMD(_ i: UInt32) throws {
        // まず前のエミュレーターの NEON（全部の形がある）。無い形だけ古い方
        simd.fpcr = fpcr
        do { try simd.exec(i); return } catch is SIMDUnit.Undefined {}
        try advSIMDOld(i)
    }
    func advSIMDOld(_ i: UInt32) throws {
        let q = (i >> 30) & 1 == 1, u = (i >> 29) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let scalar = (i >> 28) & 1 == 1
        let b2824 = (i >> 24) & 0x1f
        if b2824 == 0x0e || b2824 == 0x1e {
            if (i >> 21) & 1 == 1 {
                switch (i >> 10) & 3 {
                case 1, 3: try threeSame(i, scalar: scalar)
                case 0: try threeDiff(i)
                default:
                    if (i >> 17) & 0xf == 0 { try twoMisc(i, scalar: scalar) }
                    else if (i >> 17) & 0xf == 8 { try acrossLanes(i, scalar: scalar) }
                    else { throw undef(i) }
                }
                return
            }
            // bit21 = 0
            if (i >> 21) & 0xff == 0x70 || (i >> 21) & 0xff == 0xf0 { try copy(i, scalar: scalar); return }
            if scalar { throw undef(i) }
            if (i >> 29) & 1 == 0 && (i >> 15) & 1 == 0 && (i >> 10) & 3 == 2 { try permute(i); return }
            if (i >> 29) & 1 == 0 && (i >> 15) & 1 == 0 && (i >> 10) & 3 == 0 { try tbl(i); return }
            if (i >> 29) & 1 == 1 && (i >> 15) & 1 == 0 && (i >> 10) & 1 == 0 { // EXT
                let idx = Int((i >> 11) & 0xf)
                let n = q ? 16 : 8
                var bytes = [UInt8](repeating: 0, count: 32)
                for k in 0..<n { bytes[k] = UInt8(velem(rn, k, 1)); bytes[n + k] = UInt8(velem(rm, k, 1)) }
                var lo: UInt64 = 0, hi: UInt64 = 0
                for k in 0..<n {
                    let b = UInt64(bytes[idx + k])
                    if k < 8 { lo |= b << UInt64(k * 8) } else { hi |= b << UInt64((k - 8) * 8) }
                }
                setV(rd, lo, hi)
                return
            }
            throw undef(i)
        }
        if b2824 == 0x0f || b2824 == 0x1f {
            if (i >> 10) & 1 == 1 {
                if (i >> 19) & 0xf == 0 && !scalar { try modImm(i); return }
                try shiftImm(i, scalar: scalar); return
            }
            try byElement(i, scalar: scalar); return
        }
        _ = u
        throw undef(i)
    }

    func modImm(_ i: UInt32) throws {
        let q = (i >> 30) & 1 == 1, op = (i >> 29) & 1
        let rd = Int(i & 31)
        let cmode = (i >> 12) & 0xf
        let imm8 = UInt64(((i >> 16) & 7) << 5 | ((i >> 5) & 0x1f))
        var imm: UInt64
        switch cmode >> 1 {
        case 0: imm = imm8 | imm8 << 32
        case 1: imm = (imm8 << 8) | (imm8 << 40)
        case 2: imm = (imm8 << 16) | (imm8 << 48)
        case 3: imm = (imm8 << 24) | (imm8 << 56)
        case 4: imm = imm8 * 0x0001_0001_0001_0001
        case 5: imm = (imm8 << 8) * 0x0001_0001_0001_0001
        case 6:
            let e: UInt64 = cmode & 1 == 0 ? (imm8 << 8) | 0xff : (imm8 << 16) | 0xffff
            imm = e | e << 32
        default:
            if cmode & 1 == 0 {
                if op == 0 { imm = imm8 * 0x0101_0101_0101_0101 }
                else {
                    imm = 0
                    for b in 0..<8 where (imm8 >> UInt64(b)) & 1 == 1 { imm |= 0xff << UInt64(b * 8) }
                }
            } else {
                if op == 0 {
                    let e = Arm64.vfpExpand(UInt32(imm8), 32)
                    imm = e | e << 32
                } else { imm = Arm64.vfpExpand(UInt32(imm8), 64) }
            }
        }
        let isOrrBic = (cmode < 8 && cmode & 1 == 1) || (cmode >= 8 && cmode < 12 && cmode & 1 == 1)
        let isMvn = op == 1 && (cmode < 12 || cmode == 12 || cmode == 13) && !isOrrBic
        if isOrrBic {
            if op == 0 { setV(rd, vlo(rd) | imm, q ? vhi(rd) | imm : 0) }
            else { setV(rd, vlo(rd) & ~imm, q ? vhi(rd) & ~imm : 0) }
            return
        }
        if isMvn { imm = ~imm }
        setV(rd, imm, q ? imm : 0)
    }

    func copy(_ i: UInt32, scalar: Bool) throws {
        let q = (i >> 30) & 1 == 1, op = (i >> 29) & 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        let imm5 = (i >> 16) & 0x1f, imm4 = (i >> 11) & 0xf
        let size = imm5.trailingZeroBitCount
        if size > 3 { throw undef(i) }
        let esz = 1 << size
        let index = Int(imm5 >> UInt32(size + 1))
        if scalar { // DUP（スカラー）= MOV
            setV(rd, velem(rn, index, esz), 0); return
        }
        if op == 1 { // INS（要素）
            let i2 = Int(imm4 >> UInt32(size))
            setVelem(rd, index, esz, velem(rn, i2, esz)); return
        }
        switch imm4 {
        case 0: // DUP 要素
            let v = velem(rn, index, esz)
            let lanes = (q ? 16 : 8) / esz
            setV(rd, 0, 0)
            for k in 0..<lanes { setVelem(rd, k, esz, v) }
        case 1: // DUP 汎用
            let v = X(rn) & ones(esz * 8)
            let lanes = (q ? 16 : 8) / esz
            setV(rd, 0, 0)
            for k in 0..<lanes { setVelem(rd, k, esz, v) }
        case 3: setVelem(rd, index, esz, X(rn)) // INS 汎用
        case 5: setR(rd, sx(velem(rn, index, esz), esz * 8), q)  // SMOV
        case 7: setX(rd, velem(rn, index, esz))                    // UMOV
        default: throw undef(i)
        }
    }

    func permute(_ i: UInt32) throws {
        let q = (i >> 30) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let esz = 1 << Int((i >> 22) & 3)
        let lanes = (q ? 16 : 8) / esz
        let opc = (i >> 12) & 7
        var out = [UInt64](repeating: 0, count: lanes)
        let half = lanes / 2
        for k in 0..<lanes {
            switch opc {
            case 1: out[k] = k < half ? velem(rn, 2 * k, esz) : velem(rm, 2 * (k - half), esz)            // UZP1
            case 5: out[k] = k < half ? velem(rn, 2 * k + 1, esz) : velem(rm, 2 * (k - half) + 1, esz)    // UZP2
            case 2: out[k] = k & 1 == 0 ? velem(rn, k & ~1, esz) : velem(rm, k & ~1, esz)                  // TRN1
            case 6: out[k] = k & 1 == 0 ? velem(rn, k | 1, esz) : velem(rm, k | 1, esz)                    // TRN2
            case 3: out[k] = k & 1 == 0 ? velem(rn, k / 2, esz) : velem(rm, k / 2, esz)                    // ZIP1
            case 7: out[k] = k & 1 == 0 ? velem(rn, half + k / 2, esz) : velem(rm, half + k / 2, esz)      // ZIP2
            default: throw undef(i)
            }
        }
        setV(rd, 0, 0)
        for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
    }

    func tbl(_ i: UInt32) throws {
        let q = (i >> 30) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let len = Int((i >> 13) & 3) + 1, tbx = (i >> 12) & 1 == 1
        var table = [UInt8](); for r in 0..<len { for k in 0..<16 { table.append(UInt8(velem((rn + r) & 31, k, 1))) } }
        let n = q ? 16 : 8
        var res = [UInt64](repeating: 0, count: 16)
        for k in 0..<n {
            let idx = Int(velem(rm, k, 1))
            res[k] = idx < table.count ? UInt64(table[idx]) : (tbx ? velem(rd, k, 1) : 0)
        }
        setV(rd, 0, 0)
        for k in 0..<n { setVelem(rd, k, 1, res[k]) }
    }

    func threeSame(_ i: UInt32, scalar: Bool) throws {
        let q = (i >> 30) & 1 == 1 || scalar, u = (i >> 29) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let size = Int((i >> 22) & 3), opcode = (i >> 11) & 0x1f
        if opcode >= 0x18 { try threeSameFP(i, scalar: scalar); return }
        if opcode == 3 { // 論理
            let a = (vlo(rn), vhi(rn)), b = (vlo(rm), vhi(rm)), d = (vlo(rd), vhi(rd))
            var r: (UInt64, UInt64)
            switch (u, size) {
            case (false, 0): r = (a.0 & b.0, a.1 & b.1)
            case (false, 1): r = (a.0 & ~b.0, a.1 & ~b.1)
            case (false, 2): r = (a.0 | b.0, a.1 | b.1)
            case (false, _): r = (a.0 | ~b.0, a.1 | ~b.1)
            case (true, 0): r = (a.0 ^ b.0, a.1 ^ b.1)
            case (true, 1): r = ((d.0 & a.0) | (~d.0 & b.0), (d.1 & a.1) | (~d.1 & b.1))   // BSL
            case (true, 2): r = ((d.0 & ~b.0) | (a.0 & b.0), (d.1 & ~b.1) | (a.1 & b.1))   // BIT
            default: r = ((d.0 & b.0) | (a.0 & ~b.0), (d.1 & b.1) | (a.1 & ~b.1))          // BIF
            }
            setV(rd, r.0, (i >> 30) & 1 == 1 ? r.1 : 0)
            return
        }
        let esz = 1 << size, w = esz * 8
        let lanes = scalar ? 1 : (q ? 16 : 8) / esz
        let m = ones(w)
        var out = [UInt64](repeating: 0, count: lanes)
        @inline(__always) func s(_ v: UInt64) -> Int64 { Int64(bitPattern: sx(v, w)) }
        if opcode == 0x14 || opcode == 0x15 || opcode == 0x17 { // 対ごと
            if lanes < 2 { throw undef(i) }
            for k in 0..<lanes {
                let src = k < lanes / 2 ? rn : rm
                let j = (k % (lanes / 2)) * 2
                let a = velem(src, j, esz), b = velem(src, j + 1, esz)
                switch opcode {
                case 0x17: out[k] = (a &+ b) & m
                case 0x14: out[k] = u ? max(a, b) : (s(a) > s(b) ? a : b)
                default: out[k] = u ? min(a, b) : (s(a) < s(b) ? a : b)
                }
            }
        } else {
            for k in 0..<lanes {
                let a = velem(rn, k, esz), b = velem(rm, k, esz)
                var r: UInt64
                switch opcode {
                case 0x00: r = u ? (a &+ b) >> 1 : UInt64(bitPattern: (s(a) &+ s(b)) >> 1)
                case 0x02: r = u ? (a &+ b &+ 1) >> 1 : UInt64(bitPattern: (s(a) &+ s(b) &+ 1) >> 1)
                case 0x04: r = u ? (a &- b) >> 1 : UInt64(bitPattern: (s(a) &- s(b)) >> 1)
                case 0x01: // SQADD/UQADD
                    if u { let t = a &+ b; r = (w < 64 ? t > m : t < a) ? m : t }
                    else { r = UInt64(bitPattern: satS(s(a).addingReportingOverflow(s(b)), s(a), w)) }
                case 0x05:
                    if u { r = a > b ? a &- b : 0 }
                    else { r = UInt64(bitPattern: satS(s(a).subtractingReportingOverflow(s(b)), s(a) &- 0, w, sub: true, b: s(b))) }
                case 0x06: r = (u ? a > b : s(a) > s(b)) ? m : 0
                case 0x07: r = (u ? a >= b : s(a) >= s(b)) ? m : 0
                case 0x08, 0x0a: // SSHL/USHL（下のバイトの符号付きの数でずらす）
                    let sh = Int(Int8(truncatingIfNeeded: b))
                    if sh >= 0 { r = sh >= w ? 0 : a << UInt64(sh) }
                    else if u { r = -sh >= w ? 0 : a >> UInt64(-sh) }
                    else { r = UInt64(bitPattern: s(a) >> Int64(min(-sh, w - 1))) }
                case 0x0c: r = u ? max(a, b) : (s(a) > s(b) ? a : b)
                case 0x0d: r = u ? min(a, b) : (s(a) < s(b) ? a : b)
                case 0x0e: r = u ? (a > b ? a - b : b - a) : UInt64(bitPattern: abs(s(a) &- s(b)))
                case 0x0f: r = velem(rd, k, esz) &+ (u ? (a > b ? a - b : b - a) : UInt64(bitPattern: abs(s(a) &- s(b))))
                case 0x10: r = u ? a &- b : a &+ b
                case 0x11: r = u ? (a == b ? m : 0) : ((a & b) != 0 ? m : 0)
                case 0x12: r = u ? velem(rd, k, esz) &- a &* b : velem(rd, k, esz) &+ a &* b
                case 0x13:
                    if u { // PMUL
                        var p: UInt64 = 0
                        for bit in 0..<w where (b >> UInt64(bit)) & 1 == 1 { p ^= a << UInt64(bit) }
                        r = p
                    } else { r = a &* b }
                case 0x16: // SQDMULH / SQRDMULH
                    let prod = s(a) &* s(b) &* 2 &+ (u ? Int64(1) << Int64(w - 1) : 0)
                    r = UInt64(bitPattern: prod >> Int64(w))
                default: throw undef(i)
                }
                out[k] = r & m
            }
        }
        setV(rd, 0, 0)
        for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
    }
    func satS(_ r: (partialValue: Int64, overflow: Bool), _ a: Int64, _ w: Int, sub: Bool = false, b: Int64 = 0) -> Int64 {
        let mx = w == 64 ? Int64.max : (Int64(1) << Int64(w - 1)) - 1
        let mn = w == 64 ? Int64.min : -(Int64(1) << Int64(w - 1))
        if r.overflow { return a < 0 ? mn : mx }
        return min(max(r.partialValue, mn), mx)
    }

    func threeSameFP(_ i: UInt32, scalar: Bool) throws {
        let q = (i >> 30) & 1 == 1, u = (i >> 29) & 1 == 1, a23 = (i >> 23) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let dbl = (i >> 22) & 1 == 1
        let esz = dbl ? 8 : 4
        let lanes = scalar ? 1 : (q ? 16 : 8) / esz
        let opcode = (i >> 11) & 0x1f
        @inline(__always) func g(_ r: Int, _ k: Int) -> Double { dbl ? f64(velem(r, k, 8)) : Double(f32(velem(r, k, 4))) }
        @inline(__always) func p(_ d: Double) -> UInt64 { dbl ? b64(d) : b32(Float(d)) }
        let m = ones(esz * 8)
        var out = [UInt64](repeating: 0, count: lanes)
        let pairwise = u && !a23 && (opcode == 0x18 || opcode == 0x1a || opcode == 0x1e) || u && a23 && (opcode == 0x18 || opcode == 0x1e)
        for k in 0..<lanes {
            var a: Double, b: Double
            if pairwise {
                let src = k < lanes / 2 ? rn : rm
                let j = (k % max(1, lanes / 2)) * 2
                a = g(src, j); b = g(src, j + 1)
            } else { a = g(rn, k); b = g(rm, k) }
            var r: UInt64
            switch (u, a23, opcode) {
            case (false, false, 0x18), (true, false, 0x18): r = p(fmaxIEEE(a, b, nm: true, isMax: true))
            case (false, true, 0x18), (true, true, 0x18): r = p(fmaxIEEE(a, b, nm: true, isMax: false))
            case (false, false, 0x19): r = dbl ? b64(fma(a, b, g(rd, k))) : b32(fmaf(Float(a), Float(b), Float(g(rd, k))))
            case (false, true, 0x19): r = dbl ? b64(fma(-a, b, g(rd, k))) : b32(fmaf(-Float(a), Float(b), Float(g(rd, k))))
            case (false, false, 0x1a), (true, false, 0x1a): r = p(fpOp2(2, a, b, single: !dbl))
            case (false, true, 0x1a): r = p(fpOp2(3, a, b, single: !dbl))
            case (true, true, 0x1a): r = p(abs(fpOp2(3, a, b, single: !dbl)))
            case (false, false, 0x1b), (true, false, 0x1b): r = p(fpOp2(0, a, b, single: !dbl))
            case (false, false, 0x1c): r = a == b ? m : 0
            case (true, false, 0x1c): r = a >= b ? m : 0
            case (true, true, 0x1c): r = a > b ? m : 0
            case (true, false, 0x1d): r = abs(a) >= abs(b) ? m : 0
            case (true, true, 0x1d): r = abs(a) > abs(b) ? m : 0
            case (_, false, 0x1e): r = p(fmaxIEEE(a, b, nm: false, isMax: true))
            case (_, true, 0x1e): r = p(fmaxIEEE(a, b, nm: false, isMax: false))
            case (true, false, 0x1f): r = p(fpOp2(1, a, b, single: !dbl))
            case (false, false, 0x1f): r = p(2.0 - a * b)          // FRECPS
            case (false, true, 0x1f): r = p((3.0 - a * b) / 2.0)   // FRSQRTS
            default: throw undef(i)
            }
            out[k] = r & m
        }
        setV(rd, 0, 0)
        for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
    }

    func threeDiff(_ i: UInt32) throws {
        let q = (i >> 30) & 1 == 1, u = (i >> 29) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        let size = Int((i >> 22) & 3), opcode = (i >> 12) & 0xf
        let esz = 1 << size, w = esz * 8, ew = 2 * esz
        let lanes = 8 / esz
        let base = q ? lanes : 0
        @inline(__always) func ext(_ v: UInt64) -> UInt64 { u ? v : sx(v, w) }
        var out = [UInt64](repeating: 0, count: lanes)
        let m2 = ones(ew * 8)
        if opcode == 4 || opcode == 6 { // ADDHN / SUBHN
            for k in 0..<lanes {
                let a = velem(rn, k, ew), b = velem(rm, k, ew)
                let r = opcode == 4 ? a &+ b : a &- b
                out[k] = (r >> UInt64(w)) & ones(w)
            }
            if !q { setV(rd, 0, 0) }
            for k in 0..<lanes { setVelem(rd, base + k, esz, out[k]) }
            return
        }
        for k in 0..<lanes {
            let b = ext(velem(rm, base + k, esz))
            let a: UInt64 = (opcode == 1 || opcode == 3) ? velem(rn, k, ew) : ext(velem(rn, base + k, esz))
            var r: UInt64
            switch opcode {
            case 0, 1: r = a &+ b
            case 2, 3: r = a &- b
            case 5, 7: r = (a > b ? a &- b : b &- a); if !u { r = UInt64(bitPattern: abs(Int64(bitPattern: a) &- Int64(bitPattern: b))) }; if opcode == 5 { r = velem(rd, k, ew) &+ r }
            case 8: r = velem(rd, k, ew) &+ a &* b
            case 10: r = velem(rd, k, ew) &- a &* b
            case 12: r = a &* b
            case 14:
                var p: UInt64 = 0
                let aa = velem(rn, base + k, esz), bb = velem(rm, base + k, esz)
                for bit in 0..<w where (bb >> UInt64(bit)) & 1 == 1 { p ^= aa << UInt64(bit) }
                r = p
            default: throw undef(i)
            }
            out[k] = r & m2
        }
        setV(rd, 0, 0)
        for k in 0..<lanes { setVelem(rd, k, ew, out[k]) }
    }

    func twoMisc(_ i: UInt32, scalar: Bool) throws {
        let q = (i >> 30) & 1 == 1, u = (i >> 29) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        let size = Int((i >> 22) & 3), opcode = (i >> 12) & 0x1f
        let b23 = (i >> 23) & 1 == 1
        // 浮動小数点のもの
        if opcode >= 0x0c && (b23 || opcode >= 0x16) && !(opcode == 0x12 || opcode == 0x13 || opcode == 0x14) {
            if opcode == 0x16 || opcode == 0x17 { try fcvtnl(i); return }
            let dbl = (i >> 22) & 1 == 1
            let esz = dbl ? 8 : 4
            let lanes = scalar ? 1 : (q ? 16 : 8) / esz
            let m = ones(esz * 8)
            var out = [UInt64](repeating: 0, count: lanes)
            for k in 0..<lanes {
                let raw = velem(rn, k, esz)
                let a = dbl ? f64(raw) : Double(f32(raw))
                @inline(__always) func p(_ d: Double) -> UInt64 { dbl ? b64(d) : b32(Float(d)) }
                var r: UInt64
                switch (u, b23, opcode) {
                case (false, true, 0x0c): r = a > 0 ? m : 0
                case (false, true, 0x0d): r = a == 0 ? m : 0
                case (false, true, 0x0e): r = a < 0 ? m : 0
                case (true, true, 0x0c): r = a >= 0 ? m : 0
                case (true, true, 0x0d): r = a <= 0 ? m : 0
                case (false, true, 0x0f): r = raw & (m >> 1)
                case (true, true, 0x0f): r = raw ^ (1 << UInt64(esz * 8 - 1))
                case (true, true, 0x1f): r = dbl ? b64(a.squareRoot()) : b32(Float(a).squareRoot())
                case (false, false, 0x18): r = p(roundMode(a, 0))
                case (false, true, 0x18): r = p(roundMode(a, 1))
                case (false, false, 0x19): r = p(roundMode(a, 2))
                case (false, true, 0x19): r = p(roundMode(a, 3))
                case (true, false, 0x18): r = p(roundMode(a, 4))
                case (true, false, 0x19), (true, true, 0x19): r = p(roundMode(a, 0))
                case (false, false, 0x1a): r = fcvtInt(roundMode(a, 0), signed: true, bits: esz * 8)
                case (false, true, 0x1a): r = fcvtInt(roundMode(a, 1), signed: true, bits: esz * 8)
                case (false, false, 0x1b): r = fcvtInt(roundMode(a, 2), signed: true, bits: esz * 8)
                case (false, true, 0x1b): r = fcvtInt(roundMode(a, 3), signed: true, bits: esz * 8)
                case (false, false, 0x1c): r = fcvtInt(roundMode(a, 4), signed: true, bits: esz * 8)
                case (true, false, 0x1a): r = fcvtInt(roundMode(a, 0), signed: false, bits: esz * 8)
                case (true, true, 0x1a): r = fcvtInt(roundMode(a, 1), signed: false, bits: esz * 8)
                case (true, false, 0x1b): r = fcvtInt(roundMode(a, 2), signed: false, bits: esz * 8)
                case (true, true, 0x1b): r = fcvtInt(roundMode(a, 3), signed: false, bits: esz * 8)
                case (true, false, 0x1c): r = fcvtInt(roundMode(a, 4), signed: false, bits: esz * 8)
                case (false, false, 0x1d): r = dbl ? b64(Double(Int64(bitPattern: raw))) : b32(Float(Int32(truncatingIfNeeded: raw)))
                case (true, false, 0x1d): r = dbl ? b64(Double(raw)) : b32(Float(UInt32(truncatingIfNeeded: raw)))
                case (false, true, 0x1d): r = p(1.0 / a)                 // FRECPE（おおよそ）
                case (true, true, 0x1d): r = p(1.0 / a.squareRoot())     // FRSQRTE
                default: throw undef(i)
                }
                out[k] = r & m
            }
            setV(rd, 0, 0)
            for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
            return
        }
        let esz = 1 << size, w = esz * 8, m = ones(w)
        let lanes = scalar ? 1 : (q ? 16 : 8) / esz
        @inline(__always) func s(_ v: UInt64) -> Int64 { Int64(bitPattern: sx(v, w)) }
        switch (u, opcode) {
        case (false, 0x12), (false, 0x14), (true, 0x12), (true, 0x14): // XTN / SQXTN / SQXTUN / UQXTN
            let nl = 8 / esz
            var out = [UInt64](repeating: 0, count: nl)
            for k in 0..<nl {
                let v = velem(rn, k, 2 * esz)
                switch (u, opcode) {
                case (false, 0x12): out[k] = v & m
                case (false, 0x14):
                    let sv = Int64(bitPattern: sx(v, 2 * w)); let mx = Int64(m >> 1), mn = -mx - 1
                    out[k] = UInt64(bitPattern: min(max(sv, mn), mx)) & m
                case (true, 0x12):
                    let sv = Int64(bitPattern: sx(v, 2 * w)); out[k] = sv < 0 ? 0 : min(UInt64(sv), m)
                default: out[k] = min(v, m)
                }
            }
            if !q { setV(rd, 0, 0) }
            for k in 0..<nl { setVelem(rd, (q ? nl : 0) + k, esz, out[k]) }
            return
        case (true, 0x13): // SHLL
            let nl = 8 / esz
            var out = [UInt64](repeating: 0, count: nl)
            for k in 0..<nl { out[k] = velem(rn, (q ? nl : 0) + k, esz) << UInt64(w) }
            setV(rd, 0, 0)
            for k in 0..<nl { setVelem(rd, k, 2 * esz, out[k]) }
            return
        case (false, 0x02), (true, 0x02), (false, 0x06), (true, 0x06): // ADDLP / ADALP
            let nl = (q ? 16 : 8) / (2 * esz)
            var out = [UInt64](repeating: 0, count: nl)
            for k in 0..<nl {
                let a = velem(rn, 2 * k, esz), b = velem(rn, 2 * k + 1, esz)
                var r = u ? a &+ b : UInt64(bitPattern: s(a) &+ s(b))
                if opcode == 6 { r = r &+ velem(rd, k, 2 * esz) }
                out[k] = r & ones(2 * w)
            }
            setV(rd, 0, 0)
            for k in 0..<nl { setVelem(rd, k, 2 * esz, out[k]) }
            return
        default: break
        }
        var out = [UInt64](repeating: 0, count: lanes)
        if opcode <= 1 && esz >= (opcode == 1 ? 2 : (u ? 4 : 8)) { throw undef(i) }
        for k in 0..<lanes {
            let a = velem(rn, k, esz)
            var r: UInt64
            switch (u, opcode) {
            case (false, 0x00): r = velem(rn, (k / (8 / esz)) * (8 / esz) + (8 / esz - 1 - k % (8 / esz)), esz)  // REV64
            case (true, 0x00): r = velem(rn, (k / (4 / esz)) * (4 / esz) + (4 / esz - 1 - k % (4 / esz)), esz)   // REV32
            case (false, 0x01): r = velem(rn, (k / (2 / esz)) * (2 / esz) + (2 / esz - 1 - k % (2 / esz)), esz)  // REV16
            case (false, 0x04): // CLS
                let v = sx(a, w); let t = v >> 63 == 1 ? ~v : v
                r = UInt64(max(0, t.leadingZeroBitCount - (64 - w) - 1))
            case (true, 0x04): r = UInt64(a.leadingZeroBitCount - (64 - w))
            case (false, 0x05): r = UInt64(a.nonzeroBitCount)
            case (true, 0x05): r = size == 0 ? ~a : UInt64(UInt8(truncatingIfNeeded: a).bitSwapped8)
            case (false, 0x08): r = s(a) > 0 ? m : 0
            case (false, 0x09): r = a == 0 ? m : 0
            case (false, 0x0a): r = s(a) < 0 ? m : 0
            case (true, 0x08): r = s(a) >= 0 ? m : 0
            case (true, 0x09): r = s(a) <= 0 ? m : 0
            case (false, 0x0b): r = UInt64(bitPattern: abs(s(a)))
            case (true, 0x0b): r = 0 &- a
            case (false, 0x07): r = UInt64(bitPattern: s(a) == Int64(bitPattern: sx(1 << UInt64(w - 1), w)) ? Int64(m >> 1) : abs(s(a)))
            default: throw undef(i)
            }
            out[k] = r & m
        }
        setV(rd, 0, 0)
        for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
    }

    func fcvtnl(_ i: UInt32) throws {
        let q = (i >> 30) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        let dbl = (i >> 22) & 1 == 1
        let opcode = (i >> 12) & 0x1f
        if opcode == 0x16 { // FCVTN: 広い → 狭い
            var out: [UInt64] = []
            if dbl { for k in 0..<2 { out.append(b32(Float(f64(velem(rn, k, 8))))) } }
            else { for k in 0..<4 { out.append(UInt64(floatToHalf(f32(velem(rn, k, 4))))) } }
            let esz = dbl ? 4 : 2
            if !q { setV(rd, 0, 0) }
            for (k, v) in out.enumerated() { setVelem(rd, (q ? out.count : 0) + k, esz, v) }
        } else { // FCVTL
            var out: [UInt64] = []
            if dbl { for k in 0..<2 { out.append(b64(Double(f32(velem(rn, (q ? 2 : 0) + k, 4))))) } }
            else { for k in 0..<4 { out.append(b32(halfToFloat(UInt16(velem(rn, (q ? 4 : 0) + k, 2))))) } }
            setV(rd, 0, 0)
            for (k, v) in out.enumerated() { setVelem(rd, k, dbl ? 8 : 4, v) }
        }
    }

    func acrossLanes(_ i: UInt32, scalar: Bool) throws {
        let q = (i >> 30) & 1 == 1, u = (i >> 29) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        let size = Int((i >> 22) & 3), opcode = (i >> 12) & 0x1f
        if scalar { // ADDP（スカラー）・FADDP など
            switch (u, opcode) {
            case (false, 0x1b): setV(rd, velem(rn, 0, 8) &+ velem(rn, 1, 8), 0)
            case (true, 0x0d), (true, 0x0c), (true, 0x0f):
                let dbl = size & 1 == 1
                let a = dbl ? f64(velem(rn, 0, 8)) : Double(f32(velem(rn, 0, 4)))
                let b = dbl ? f64(velem(rn, 1, 8)) : Double(f32(velem(rn, 1, 4)))
                var r: Double
                switch opcode {
                case 0x0d: r = dbl ? a + b : Double(Float(a) + Float(b))
                case 0x0c: r = fmaxIEEE(a, b, nm: true, isMax: size < 2)
                default: r = fmaxIEEE(a, b, nm: false, isMax: size < 2)
                }
                setV(rd, dbl ? b64(r) : b32(Float(r)), 0)
            default: throw undef(i)
            }
            return
        }
        let esz = 1 << size, w = esz * 8
        let lanes = (q ? 16 : 8) / esz
        @inline(__always) func s(_ v: UInt64) -> Int64 { Int64(bitPattern: sx(v, w)) }
        switch (u, opcode) {
        case (_, 0x03): // SADDLV/UADDLV
            var acc: UInt64 = 0
            for k in 0..<lanes { let v = velem(rn, k, esz); acc = acc &+ (u ? v : UInt64(bitPattern: s(v))) }
            setV(rd, acc & ones(2 * w), 0)
        case (false, 0x1b):
            var acc: UInt64 = 0
            for k in 0..<lanes { acc = acc &+ velem(rn, k, esz) }
            setV(rd, acc & ones(w), 0)
        case (_, 0x0a), (_, 0x1a):
            var best = velem(rn, 0, esz)
            for k in 1..<lanes {
                let v = velem(rn, k, esz)
                if opcode == 0x0a { if u ? v > best : s(v) > s(best) { best = v } }
                else { if u ? v < best : s(v) < s(best) { best = v } }
            }
            setV(rd, best, 0)
        case (true, 0x0c), (true, 0x0f): // FMAXNMV/FMINNMV/FMAXV/FMINV（単精度 4 つ）
            var best = Double(f32(velem(rn, 0, 4)))
            for k in 1..<4 { best = fmaxIEEE(best, Double(f32(velem(rn, k, 4))), nm: opcode == 0x0c, isMax: size < 2) }
            setV(rd, b32(Float(best)), 0)
        default: throw undef(i)
        }
    }

    func shiftImm(_ i: UInt32, scalar: Bool) throws {
        let q = (i >> 30) & 1 == 1, u = (i >> 29) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        let immh = (i >> 19) & 0xf, immb = (i >> 16) & 7
        let opcode = (i >> 11) & 0x1f
        let hb = 31 - immh.leadingZeroBitCount   // 0..3
        let esz = 1 << hb, w = esz * 8
        let immhb = Int(immh << 3 | immb)
        let rshift = 2 * w - immhb, lshift = immhb - w
        let lanes = scalar ? 1 : (q ? 16 : 8) / esz
        let m = ones(w)
        @inline(__always) func s(_ v: UInt64) -> Int64 { Int64(bitPattern: sx(v, w)) }
        switch opcode {
        case 0x14: // SSHLL/USHLL
            let nl = 8 / esz
            var out = [UInt64](repeating: 0, count: nl)
            for k in 0..<nl {
                let v = velem(rn, (q ? nl : 0) + k, esz)
                out[k] = ((u ? v : sx(v, w)) << UInt64(lshift)) & ones(2 * w)
            }
            setV(rd, 0, 0)
            for k in 0..<nl { setVelem(rd, k, 2 * esz, out[k]) }
            return
        case 0x10, 0x11, 0x12, 0x13: // SHRN/RSHRN/SQSHRN/UQSHRN/SQSHRUN
            let nl = 8 / esz
            var out = [UInt64](repeating: 0, count: nl)
            for k in 0..<nl {
                let v = velem(rn, k, 2 * esz)
                let round: UInt64 = (opcode & 1 == 1) ? (1 << UInt64(rshift - 1)) : 0
                switch (u, opcode) {
                case (false, 0x10), (false, 0x11): out[k] = ((v &+ round) >> UInt64(rshift)) & m
                case (true, 0x12), (true, 0x13):
                    out[k] = min((v &+ round) >> UInt64(rshift), m)
                case (false, 0x12), (false, 0x13):
                    let sv = Int64(bitPattern: sx(v, 2 * w)) >> Int64(rshift)
                    let mx = Int64(m >> 1); out[k] = UInt64(bitPattern: min(max(sv, -mx - 1), mx)) & m
                default: // SQSHRUN
                    let sv = Int64(bitPattern: sx(v, 2 * w)) >> Int64(rshift)
                    out[k] = sv < 0 ? 0 : min(UInt64(sv), m)
                }
            }
            if !q { setV(rd, 0, 0) }
            for k in 0..<nl { setVelem(rd, (q ? nl : 0) + k, esz, out[k]) }
            return
        case 0x1c, 0x1f: // SCVTF/UCVTF・FCVTZS/FCVTZU（固定小数点）
            let fb = rshift
            let scale = Double(sign: .plus, exponent: fb, significand: 1)
            var out = [UInt64](repeating: 0, count: lanes)
            for k in 0..<lanes {
                let v = velem(rn, k, esz)
                if opcode == 0x1c {
                    let d = (u ? Double(v) : Double(s(v))) / scale
                    out[k] = esz == 8 ? b64(d) : b32(Float(d))
                } else {
                    let d = esz == 8 ? f64(v) : Double(f32(v))
                    out[k] = fcvtInt((d * scale).rounded(.towardZero), signed: !u, bits: w)
                }
            }
            setV(rd, 0, 0)
            for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
            return
        default: break
        }
        var out = [UInt64](repeating: 0, count: lanes)
        for k in 0..<lanes {
            let a = velem(rn, k, esz), d = velem(rd, k, esz)
            var r: UInt64
            @inline(__always) func shr(_ v: UInt64, _ round: Bool) -> UInt64 {
                if u {
                    let rb: UInt64 = round ? (v >> UInt64(rshift - 1)) & 1 : 0
                    return (rshift >= 64 ? 0 : v >> UInt64(rshift)) &+ rb
                }
                let sv = s(v)
                let rb: Int64 = round ? (sv >> Int64(rshift - 1)) & 1 : 0
                return UInt64(bitPattern: (sv >> Int64(min(rshift, 63))) &+ rb)
            }
            switch opcode {
            case 0x00: r = shr(a, false)
            case 0x02: r = d &+ shr(a, false)
            case 0x04: r = shr(a, true)
            case 0x06: r = d &+ shr(a, true)
            case 0x08: // SRI
                let mk = rshift >= w ? 0 : m >> UInt64(rshift)
                r = (d & ~mk) | (rshift >= w ? 0 : a >> UInt64(rshift))
            case 0x0a:
                if u { let mk = (m << UInt64(lshift)) & m; r = (d & ~mk) | ((a << UInt64(lshift)) & mk) }  // SLI
                else { r = a << UInt64(lshift) }                                                          // SHL
            case 0x0c, 0x0e: // SQSHL(U)
                let v = u ? a << UInt64(lshift) : UInt64(bitPattern: s(a) << Int64(lshift))
                r = v
            default: throw undef(i)
            }
            out[k] = r & m
        }
        setV(rd, 0, 0)
        for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
    }

    func byElement(_ i: UInt32, scalar: Bool) throws {
        let q = (i >> 30) & 1 == 1, u = (i >> 29) & 1 == 1
        let rd = Int(i & 31), rn = Int((i >> 5) & 31)
        let size = Int((i >> 22) & 3), opcode = (i >> 12) & 0xf
        let l = Int((i >> 21) & 1), mbit = Int((i >> 20) & 1), h = Int((i >> 11) & 1)
        var rm = Int((i >> 16) & 0xf)
        var index: Int, esz: Int
        let isFP = opcode == 1 || opcode == 5 || opcode == 9
        if isFP {
            rm |= mbit << 4
            if size & 1 == 1 { esz = 8; index = h } else { esz = 4; index = h << 1 | l }
        } else if size == 1 { esz = 2; index = h << 2 | l << 1 | mbit }
        else { esz = 4; index = h << 1 | l; rm |= mbit << 4 }
        let lanes = scalar ? 1 : (q ? 16 : 8) / esz
        let w = esz * 8, m = ones(w)
        let e = velem(rm, index, esz)
        if isFP {
            let dbl = esz == 8
            let b = dbl ? f64(e) : Double(f32(e))
            var out = [UInt64](repeating: 0, count: lanes)
            for k in 0..<lanes {
                let a = dbl ? f64(velem(rn, k, esz)) : Double(f32(velem(rn, k, esz)))
                let acc = dbl ? f64(velem(rd, k, esz)) : Double(f32(velem(rd, k, esz)))
                var r: Double
                switch opcode {
                case 1: r = dbl ? fma(a, b, acc) : Double(fmaf(Float(a), Float(b), Float(acc)))
                case 5: r = dbl ? fma(-a, b, acc) : Double(fmaf(-Float(a), Float(b), Float(acc)))
                default: r = dbl ? a * b : Double(Float(a) * Float(b))
                }
                out[k] = dbl ? b64(r) : b32(Float(r))
            }
            setV(rd, 0, 0)
            for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
            return
        }
        switch opcode {
        case 0x8, 0x0, 0x4: // MUL / MLA / MLS
            var out = [UInt64](repeating: 0, count: lanes)
            for k in 0..<lanes {
                let p = velem(rn, k, esz) &* e
                switch opcode {
                case 0x8: out[k] = p & m
                case 0x0: out[k] = (velem(rd, k, esz) &+ p) & m
                default: out[k] = (velem(rd, k, esz) &- p) & m
                }
                if !u && opcode != 0x8 { _ = 0 }
            }
            setV(rd, 0, 0)
            for k in 0..<lanes { setVelem(rd, k, esz, out[k]) }
        case 0xa, 0x2, 0x6: // SMULL/UMULL・SMLAL/UMLAL・SMLSL/UMLSL（要素）
            let nl = 8 / esz
            var out = [UInt64](repeating: 0, count: nl)
            let be = u ? e : sx(e, w)
            for k in 0..<nl {
                let a = velem(rn, (q ? nl : 0) + k, esz)
                let p = (u ? a : sx(a, w)) &* be
                switch opcode {
                case 0xa: out[k] = p
                case 0x2: out[k] = velem(rd, k, 2 * esz) &+ p
                default: out[k] = velem(rd, k, 2 * esz) &- p
                }
                out[k] &= ones(2 * w)
            }
            setV(rd, 0, 0)
            for k in 0..<nl { setVelem(rd, k, 2 * esz, out[k]) }
        default: throw undef(i)
        }
    }
}

extension UInt8 {
    var bitSwapped8: UInt8 {
        var v = self, r: UInt8 = 0
        for _ in 0..<8 { r = (r << 1) | (v & 1); v >>= 1 }
        return r
    }
}
