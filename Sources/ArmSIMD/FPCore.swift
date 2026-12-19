// 前のエミュレーター（android-emu）の CPU+FPCore.swift（CPU の窓口を除く）
#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

// MARK: - 浮動小数点・SIMD の土台
//
// V0〜V31 は 128 ビットのレジスタ。CPU.vregs に UInt64 を 64 個並べて置く。
//   V[n] の下位 64 ビット = vregs[2n]、上位 64 ビット = vregs[2n+1]
// スカラー命令（S0, D0 など）は V レジスタの下の方だけを使い、書き込むと残りは 0 になる。

/// 128 ビットのベクトル値
struct V128 {
    var lo: UInt64 = 0
    var hi: UInt64 = 0
    
    init() {}
    
    init(_ lo: UInt64, _ hi: UInt64) {
        self.lo = lo
        self.hi = hi
    }
    
    /// 要素 i を取り出す（esize = 要素の幅のビット数: 8/16/32/64）
    @inline(__always)
    func get(_ i: Int, _ esize: Int) -> UInt64 {
        let pos = i &* esize
        let w = pos < 64 ? lo : hi
        if esize >= 64 { return w }
        return (w &>> toU64(pos & 63)) & ((UInt64(1) &<< toU64(esize)) &- 1)
    }
    
    /// 要素 i に書き込む（ほかの要素はそのまま）
    @inline(__always)
    mutating func set(_ i: Int, _ esize: Int, _ v: UInt64) {
        let pos = i &* esize
        if esize >= 64 {
            if pos < 64 { lo = v } else { hi = v }
            return
        }
        let sh = toU64(pos & 63)
        let m = (UInt64(1) &<< toU64(esize)) &- 1
        if pos < 64 {
            lo = (lo & ~(m &<< sh)) | ((v & m) &<< sh)
        } else {
            hi = (hi & ~(m &<< sh)) | ((v & m) &<< sh)
        }
    }
}

// MARK: - 浮動小数点の値の小道具（ビット列 ⇔ 数値）

@inline(__always) func f32(_ v: UInt64) -> Float { Float(bitPattern: toU32(v)) }
@inline(__always) func f64(_ v: UInt64) -> Double { Double(bitPattern: v) }
@inline(__always) func b32(_ f: Float) -> UInt64 { UInt64(f.bitPattern) }
@inline(__always) func b64(_ d: Double) -> UInt64 { d.bitPattern }

/// 要素を符号つき整数として読む
@inline(__always) func sx(_ v: UInt64, _ esize: Int) -> Int64 {
    Int64(bitPattern: signExtend(v, esize))
}

/// 2 の n 乗（Double）
@inline(__always) func pow2(_ n: Int) -> Double {
    Double(sign: .plus, exponent: n, significand: 1)
}

/// 丸めモード番号（FPCR.RMode や命令の rmode）→ Swift の丸め方
/// 0 = 最近接偶数, 1 = +∞方向, 2 = -∞方向, 3 = 0方向, 4 = 最近接（0から遠い方）
func roundingRule(_ r: Int) -> FloatingPointRoundingRule {
    switch r {
    case 0: return .toNearestOrEven
    case 1: return .up
    case 2: return .down
    case 3: return .towardZero
    default: return .toNearestOrAwayFromZero
    }
}

/// 半精度（16ビット）→ Double（必ず正確に表せる）
func halfToDouble(_ h: UInt64) -> Double {
    let sign: UInt64 = (h &>> 15) & 1
    let e = Int((h &>> 10) & 0x1F)
    let f = h & 0x3FF
    if e == 0x1F {
        if f == 0 { return f64((sign &<< 63) | 0x7FF0_0000_0000_0000) }
        // NaN: 中身を保ったまま「静かな NaN」にする
        return f64((sign &<< 63) | 0x7FF8_0000_0000_0000 | (f &<< 42))
    }
    if e == 0 {
        let mag = Double(f) * pow2(-24)
        return sign == 1 ? -mag : mag
    }
    return f64((sign &<< 63) | (UInt64(e - 15 + 1023) &<< 52) | (f &<< 42))
}

/// Double → 半精度（最近接偶数に丸める）
func doubleToHalf(_ d: Double) -> UInt64 {
    let b = d.bitPattern
    let sign = (b &>> 48) & 0x8000
    let exp = Int((b &>> 52) & 0x7FF)
    let frac = b & 0x000F_FFFF_FFFF_FFFF
    if exp == 0x7FF {
        if frac == 0 { return sign | 0x7C00 }
        return sign | 0x7E00 | ((frac &>> 42) & 0x1FF)
    }
    if exp == 0 { return sign }                     // Double の非正規化数は半精度では 0
    let e = exp - 1023
    if e > 15 { return sign | 0x7C00 }              // 大きすぎる → ∞
    let mant = frac | (UInt64(1) &<< 52)
    var hexp = e + 15
    var shift = 42
    if hexp <= 0 {
        shift += 1 - hexp
        hexp = 0
    }
    if shift >= 64 { return sign }
    let m = mant &>> UInt64(shift)
    let rem = mant & ((UInt64(1) &<< UInt64(shift)) &- 1)
    let half = UInt64(1) &<< UInt64(shift - 1)
    var r = m
    if rem > half || (rem == half && m & 1 == 1) { r &+= 1 }
    var result = r
    if hexp > 0 { result = (UInt64(hexp) &<< 10) &+ r &- 0x400 }
    if result >= 0x7C00 { return sign | 0x7C00 }
    return sign | result
}

/// 浮動小数点の値（ビット列）を Double にする（fsize = 16/32/64）
@inline(__always)
func fpToDouble(_ v: UInt64, _ fsize: Int) -> Double {
    switch fsize {
    case 64: return f64(v)
    case 32: return Double(f32(v))
    default: return halfToDouble(v)
    }
}

/// 浮動小数点 → 整数（ARM の規則: NaN は 0、範囲外は飽和）
/// fbits > 0 なら固定小数点（2^fbits 倍してから変換）
func fpToInt(_ v: UInt64, fsize: Int, rule: FloatingPointRoundingRule,
             signed: Bool, ibits: Int, fbits: Int = 0) -> UInt64 {
    var x = fpToDouble(v, fsize)
    if x.isNaN { return 0 }
    if fbits > 0 { x = x * pow2(fbits) }
    let r = x.rounded(rule)
    if signed {
        let lim = pow2(ibits - 1)
        if r >= lim { return mask(ibits - 1) }
        if r < -lim { return UInt64(1) &<< UInt64(ibits - 1) }
        return UInt64(bitPattern: Int64(r)) & mask(ibits)
    }
    if r >= pow2(ibits) { return mask(ibits) }
    if r <= 0 { return 0 }
    return UInt64(r)
}

/// 整数 → 浮動小数点（fsize = 32/64）。fbits > 0 なら固定小数点（2^fbits で割る）
func intToFP(_ v: UInt64, ibits: Int, signed: Bool, fsize: Int, fbits: Int = 0) -> UInt64 {
    if fsize == 64 {
        var d: Double = signed ? Double(sx(v, ibits)) : Double(v & mask(ibits))
        if fbits > 0 { d = d * pow2(-fbits) }
        return b64(d)
    }
    if fsize == 32 {
        var f: Float = signed ? Float(sx(v, ibits)) : Float(v & mask(ibits))
        if fbits > 0 { f = f * Float(pow2(-fbits)) }
        return b32(f)
    }
    let d: Double = signed ? Double(sx(v, ibits)) : Double(v & mask(ibits))
    return doubleToHalf(d * pow2(-fbits))
}

/// 浮動小数点の幅を変える（FCVT）。from/to = 16/32/64
func fpConvert(_ v: UInt64, from: Int, to: Int) -> UInt64 {
    if from == to { return v }
    switch (from, to) {
    case (32, 64): return b64(Double(f32(v)))
    case (64, 32): return b32(Float(f64(v)))
    case (16, 32): return b32(Float(halfToDouble(v)))
    case (16, 64): return b64(halfToDouble(v))
    case (32, 16): return doubleToHalf(Double(f32(v)))
    default: return doubleToHalf(f64(v))       // (64, 16)
    }
}

/// FMOV（即値）などで使う 8 ビット即値の展開（VFPExpandImm）
func vfpExpandImm(_ imm8: Int, _ fsize: Int) -> UInt64 {
    let sign = UInt64((imm8 &>> 7) & 1)
    let b6 = (imm8 &>> 6) & 1
    let top = UInt64((imm8 &>> 4) & 3)
    let low = UInt64(imm8 & 0xF)
    switch fsize {
    case 64:
        let exp = (UInt64(b6 ^ 1) &<< 10) | (b6 == 1 ? 0xFF &<< 2 : 0) | top
        return (sign &<< 63) | (exp &<< 52) | (low &<< 48)
    case 32:
        let exp = (UInt64(b6 ^ 1) &<< 7) | (b6 == 1 ? 0x1F &<< 2 : 0) | top
        return (sign &<< 31) | (exp &<< 23) | (low &<< 19)
    default:
        let exp = (UInt64(b6 ^ 1) &<< 4) | (b6 == 1 ? 0x3 &<< 2 : 0) | top
        return (sign &<< 15) | (exp &<< 10) | (low &<< 6)
    }
}

// MARK: - 浮動小数点の演算（ARM の決まりごと: NaN の扱い、±0 の max/min など）

enum FPOp {
    case add, sub, mul, div, max, min, maxnm, minnm, nmul, abd, mulx, recps, rsqrts
}

// NaN の判定と「静かな NaN」への変換はビット列で行う
// （x * 1 のような計算で静かにすると、最適化ビルドでは掛け算ごと消されてしまうため）

@inline(__always) func fpIsNaN(_ v: UInt64, _ esize: Int) -> Bool {
    if esize == 64 { return v & 0x7FF0_0000_0000_0000 == 0x7FF0_0000_0000_0000 && v & 0x000F_FFFF_FFFF_FFFF != 0 }
    return v & 0x7F80_0000 == 0x7F80_0000 && v & 0x007F_FFFF != 0
}

@inline(__always) func fpIsSNaN(_ v: UInt64, _ esize: Int) -> Bool {
    fpIsNaN(v, esize) && v & fpQuietBit(esize) == 0
}

@inline(__always) func fpQuietBit(_ esize: Int) -> UInt64 {
    esize == 64 ? 0x0008_0000_0000_0000 : 0x0040_0000
}

/// NaN が含まれていたときの結果（ARM の FPProcessNaNs）。含まれていなければ nil
@inline(__always)
func fpProcessNaNs(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64? {
    if fpIsSNaN(a, esize) { return a | fpQuietBit(esize) }
    if fpIsSNaN(b, esize) { return b | fpQuietBit(esize) }
    if fpIsNaN(a, esize) { return a }
    if fpIsNaN(b, esize) { return b }
    return nil
}

/// NaN を含まない値どうしの演算（NaN の扱いは fpBinary で済ませてある）
func fpBinaryT<T: BinaryFloatingPoint>(_ op: FPOp, _ a: T, _ b: T) -> T {
    switch op {
    case .add: return a + b
    case .sub: return a - b
    case .mul: return a * b
    case .div: return a / b
    case .nmul: return -(a * b)
    case .abd: return (a - b).magnitude
    case .max, .min, .maxnm, .minnm:
        if a == 0 && b == 0 && a.sign != b.sign {
            return (op == .max || op == .maxnm) ? T(0) : -T(0)
        }
        if op == .max || op == .maxnm { return a > b ? a : b }
        return a < b ? a : b
    case .mulx:
        if (a.isInfinite && b == 0) || (a == 0 && b.isInfinite) {
            return (a.sign == b.sign) ? T(2) : -T(2)
        }
        return a * b
    case .recps:
        // 2 - a*b（1回の丸め）。∞×0 は 2
        if (a.isInfinite && b == 0) || (a == 0 && b.isInfinite) { return T(2) }
        return T(2).addingProduct(-a, b)
    case .rsqrts:
        // (3 - a*b) / 2。∞×0 は 1.5
        if (a.isInfinite && b == 0) || (a == 0 && b.isInfinite) { return T(1.5) }
        return T(3).addingProduct(-a, b) / 2
    }
}

/// 2項演算（ビット列で受け取り、ビット列で返す。esize = 32/64）
func fpBinary(_ op: FPOp, _ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    var x = a
    var y = b
    switch op {
    case .add, .sub, .mul, .div, .nmul, .abd, .mulx:
        // 四則演算の NaN の扱いは CPU（ハードウェア）に任せる
        if fpIsNaN(x, esize) || fpIsNaN(y, esize) {
            if let n = fpProcessNaNs(x, y, esize) {
                // FNMUL は結果の符号を反転、FABD は符号を消す（NaN でも同じ）
                let signBit = UInt64(1) &<< UInt64(esize - 1)
                if op == .nmul { return n ^ signBit }
                if op == .abd { return n & ~signBit }
                return n
            }
        }
    case .maxnm, .minnm:
        // 片方だけが静かな NaN なら、それを ∓∞ に置き換える（もう片方が答えになる）
        let inf: UInt64 = esize == 64 ? 0x7FF0_0000_0000_0000 : 0x7F80_0000
        let signBit: UInt64 = UInt64(1) &<< UInt64(esize - 1)
        let replacement = op == .maxnm ? inf | signBit : inf
        let xq = fpIsNaN(x, esize) && !fpIsSNaN(x, esize)
        let yq = fpIsNaN(y, esize) && !fpIsSNaN(y, esize)
        if xq && !yq {
            x = replacement
        } else if !xq && yq {
            y = replacement
        }
        if let n = fpProcessNaNs(x, y, esize) { return n }
    case .max, .min, .recps, .rsqrts:
        if let n = fpProcessNaNs(x, y, esize) { return n }
    }
    if esize == 64 { return b64(fpBinaryT(op, f64(x), f64(y))) }
    return b32(fpBinaryT(op, f32(x), f32(y)))
}

/// 積和 a + n*m（1回の丸め）。negProduct で n*m の符号、negAddend で a の符号を反転
func fpMulAdd(_ a: UInt64, _ n: UInt64, _ m: UInt64, _ esize: Int,
              negProduct: Bool, negAddend: Bool) -> UInt64 {
    if esize == 64 {
        let x = negAddend ? -f64(a) : f64(a)
        let y = negProduct ? -f64(n) : f64(n)
        return b64(x.addingProduct(y, f64(m)))
    }
    let x = negAddend ? -f32(a) : f32(a)
    let y = negProduct ? -f32(n) : f32(n)
    return b32(x.addingProduct(y, f32(m)))
}

/// 比較して NZCV（bit31〜28）を返す。等しい=0110, 小さい=1000, 大きい=0010, 比較不能=0011
func fpCompareNZCV(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    let x = fpToDouble(a, esize)
    let y = fpToDouble(b, esize)
    if x.isNaN || y.isNaN { return 0x3000_0000 }
    if x == y { return 0x6000_0000 }
    if x < y { return 0x8000_0000 }
    return 0x2000_0000
}

/// 符号・絶対値・平方根・整数への丸め（1引数の演算）
enum FPUnary {
    case abs, neg, sqrt
    case round(FloatingPointRoundingRule)
}

func fpUnary(_ op: FPUnary, _ v: UInt64, _ esize: Int) -> UInt64 {
    switch op {
    case .abs:
        return v & ~(UInt64(1) &<< UInt64(esize - 1))
    case .neg:
        return v ^ (UInt64(1) &<< UInt64(esize - 1))
    case .sqrt:
        if esize == 64 { return b64(f64(v).squareRoot()) }
        return b32(f32(v).squareRoot())
    case .round(let rule):
        if fpIsNaN(v, esize) { return v | fpQuietBit(esize) }
        if esize == 64 { return b64(f64(v).rounded(rule)) }
        return b32(f32(v).rounded(rule))
    }
}

/// 浮動小数点どうしの比較（ベクトル比較命令用）。0=EQ 1=GE 2=GT
func fpCompareOp(_ kind: Int, _ a: UInt64, _ b: UInt64, _ esize: Int, absolute: Bool = false) -> Bool {
    var x = fpToDouble(a, esize)
    var y = fpToDouble(b, esize)
    if absolute {
        x = x.magnitude
        y = y.magnitude
    }
    switch kind {
    case 0: return x == y
    case 1: return x >= y
    default: return x > y
    }
}

// MARK: - FRECPE / FRSQRTE（逆数・平方根の逆数の近似。ARM の決まった計算方法どおりに 8 ビット精度）

private func recipEstimate(_ a0: Int) -> Int {
    let a = a0 * 2 + 1
    let b = (1 << 19) / a
    return (b + 1) / 2
}

private func recipSqrtEstimate(_ a0: Int) -> Int {
    var a = a0
    if a < 256 {
        a = a * 2 + 1
    } else {
        a = (a >> 1) << 1
        a = (a + 1) * 2
    }
    var b = 512
    while a * (b + 1) * (b + 1) < (1 << 28) { b += 1 }
    return (b + 1) / 2
}

/// FRECPE（esize 32 か 64）
func fpRecipEstimate(_ v: UInt64, _ esize: Int) -> UInt64 {
    let signBit = UInt64(1) &<< UInt64(esize - 1)
    let sign = v & signBit
    if fpIsNaN(v, esize) { return v | fpQuietBit(esize) }
    let expBits = esize == 64 ? 11 : 8
    let fracBits = esize == 64 ? 52 : 23
    let expMax = (1 << expBits) - 1
    var exp = Int((v >> UInt64(fracBits)) & UInt64(expMax))
    var fraction = (v & ((UInt64(1) << UInt64(fracBits)) - 1)) << UInt64(52 - fracBits)   // 52 ビットにそろえる
    let infBits = UInt64(expMax) << UInt64(fracBits)
    if exp == expMax { return sign }                                  // ±∞ → ±0
    if exp == 0 && fraction == 0 { return sign | infBits }            // ±0 → ±∞
    // とても小さい数（結果があふれる）: 2^-128（単精度）/ 2^-1024（倍精度）より小さい
    if exp == 0 && (fraction >> 50) == 0 { return sign | infBits }
    if exp == 0 {
        if fraction >> 51 == 0 {
            exp = -1
            fraction = (fraction << 2) & ((1 << 52) - 1)
        } else {
            fraction = (fraction << 1) & ((1 << 52) - 1)
        }
    }
    let scaled = 256 | Int(fraction >> 44)
    var resultExp = (esize == 64 ? 2045 : 253) - exp
    let estimate = recipEstimate(scaled)
    fraction = UInt64(estimate & 0xFF) << 44
    if resultExp == 0 {
        fraction = (1 << 51) | (fraction >> 1)
    } else if resultExp == -1 {
        fraction = (1 << 50) | (fraction >> 2)
        resultExp = 0
    }
    return sign | (UInt64(resultExp) << UInt64(fracBits)) | (fraction >> UInt64(52 - fracBits))
}

/// FRSQRTE（esize 32 か 64）
func fpRecipSqrtEstimate(_ v: UInt64, _ esize: Int) -> UInt64 {
    let signBit = UInt64(1) &<< UInt64(esize - 1)
    let sign = v & signBit
    if fpIsNaN(v, esize) { return v | fpQuietBit(esize) }
    let expBits = esize == 64 ? 11 : 8
    let fracBits = esize == 64 ? 52 : 23
    let expMax = (1 << expBits) - 1
    var exp = Int((v >> UInt64(fracBits)) & UInt64(expMax))
    var fraction = (v & ((UInt64(1) << UInt64(fracBits)) - 1)) << UInt64(52 - fracBits)
    let infBits = UInt64(expMax) << UInt64(fracBits)
    let defaultNaN = infBits | (UInt64(1) << UInt64(fracBits - 1))
    if exp == 0 && fraction == 0 { return sign | infBits }            // ±0 → ±∞
    if sign != 0 { return defaultNaN }                                // 負の数 → NaN
    if exp == expMax { return 0 }                                     // +∞ → +0
    if exp == 0 {
        while fraction >> 51 == 0 {
            fraction = (fraction << 1) & ((1 << 52) - 1)
            exp -= 1
        }
        fraction = (fraction << 1) & ((1 << 52) - 1)
    }
    let scaled = exp & 1 == 0 ? (256 | Int(fraction >> 44)) : (128 | Int(fraction >> 45))
    let base = esize == 64 ? 3068 : 380
    let resultExp = Int((Double(base - exp) / 2).rounded(.down))
    let estimate = recipSqrtEstimate(scaled)
    return (UInt64(resultExp & expMax) << UInt64(fracBits)) | (UInt64(estimate & 0xFF) << UInt64(fracBits - 8))
}
