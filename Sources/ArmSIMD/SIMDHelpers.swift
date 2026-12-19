#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

// MARK: - Advanced SIMD の要素ごとの計算部品（整数）
//
// 要素は UInt64 に入れて渡す（幅 esize ビット、上は 0）。
// 符号つきとして扱うときは sx() で符号拡張する。

/// 算術右シフト（n が 64 以上でもよい）
@inline(__always) func asr64(_ x: Int64, _ n: Int) -> Int64 {
    n >= 64 ? (x < 0 ? -1 : 0) : x &>> Int64(n)
}

/// 論理右シフト（n が 64 以上なら 0）
@inline(__always) func lsr64(_ x: UInt64, _ n: Int) -> UInt64 {
    n >= 64 ? 0 : x &>> UInt64(n)
}

/// 左シフト（n が 64 以上なら 0）
@inline(__always) func lsl64(_ x: UInt64, _ n: Int) -> UInt64 {
    n >= 64 ? 0 : x &<< UInt64(n)
}

/// 符号つきの最大値・最小値（esize ビット）
@inline(__always) func sMax(_ esize: Int) -> Int64 { Int64(bitPattern: mask(esize - 1)) }
@inline(__always) func sMin(_ esize: Int) -> Int64 { ~sMax(esize) }

/// 符号つきの値を esize ビットの範囲に飽和させる
@inline(__always) func satS(_ v: Int64, _ esize: Int) -> UInt64 {
    let hi = sMax(esize)
    let lo = sMin(esize)
    return UInt64(bitPattern: v > hi ? hi : (v < lo ? lo : v)) & mask(esize)
}

/// 符号つきの値を符号なし esize ビットの範囲に飽和させる
@inline(__always) func satSU(_ v: Int64, _ esize: Int) -> UInt64 {
    if v < 0 { return 0 }
    let u = UInt64(v)
    return u > mask(esize) ? mask(esize) : u
}

/// 符号なしの値を esize ビットの範囲に飽和させる
@inline(__always) func satU(_ v: UInt64, _ esize: Int) -> UInt64 {
    v > mask(esize) ? mask(esize) : v
}

func sqadd(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    if esize == 64 {
        let x = Int64(bitPattern: a)
        let (r, o) = x.addingReportingOverflow(Int64(bitPattern: b))
        if o { return UInt64(bitPattern: x < 0 ? Int64.min : Int64.max) }
        return UInt64(bitPattern: r)
    }
    return satS(sx(a, esize) &+ sx(b, esize), esize)
}

func uqadd(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    let (r, o) = a.addingReportingOverflow(b)
    if o { return UInt64.max }
    return satU(r, esize)
}

func sqsub(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    if esize == 64 {
        let x = Int64(bitPattern: a)
        let (r, o) = x.subtractingReportingOverflow(Int64(bitPattern: b))
        if o { return UInt64(bitPattern: x < 0 ? Int64.min : Int64.max) }
        return UInt64(bitPattern: r)
    }
    return satS(sx(a, esize) &- sx(b, esize), esize)
}

@inline(__always) func uqsub(_ a: UInt64, _ b: UInt64) -> UInt64 {
    a > b ? a &- b : 0
}

/// SUQADD: 符号つき a + 符号なし b → 符号つきで飽和
func suqadd(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    if esize < 64 { return satS(sx(a, esize) &+ Int64(b & mask(esize)), esize) }
    let x = Int64(bitPattern: a)
    if b > UInt64(Int64.max) {
        if x >= 0 { return UInt64(Int64.max) }
        let r = a &+ b
        return r > UInt64(Int64.max) ? UInt64(Int64.max) : r
    }
    let (r, o) = x.addingReportingOverflow(Int64(b))
    return o ? UInt64(Int64.max) : UInt64(bitPattern: r)
}

/// USQADD: 符号なし a + 符号つき b → 符号なしで飽和
func usqadd(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    let y = sx(b, esize)
    if esize < 64 {
        let r = Int64(a & mask(esize)) &+ y
        return satSU(r, esize)
    }
    if y >= 0 {
        let (r, o) = a.addingReportingOverflow(UInt64(y))
        return o ? UInt64.max : r
    }
    let mag = 0 &- UInt64(bitPattern: y)
    return a >= mag ? a &- mag : 0
}

/// 飽和つき左シフト（符号つき）
func sqshlValue(_ v: Int64, _ sh: Int, _ esize: Int) -> UInt64 {
    if v == 0 { return 0 }
    let hi = sMax(esize)
    let lo = sMin(esize)
    if sh >= esize { return UInt64(bitPattern: v < 0 ? lo : hi) & mask(esize) }
    let r = v &<< Int64(sh)
    if (r &>> Int64(sh)) != v || r > hi || r < lo {
        return UInt64(bitPattern: v < 0 ? lo : hi) & mask(esize)
    }
    return UInt64(bitPattern: r) & mask(esize)
}

/// 飽和つき左シフト（符号なし）
func uqshlValue(_ x: UInt64, _ sh: Int, _ esize: Int) -> UInt64 {
    if x == 0 { return 0 }
    if sh >= esize { return mask(esize) }
    let r = x &<< UInt64(sh)
    if (r &>> UInt64(sh)) != x || r > mask(esize) { return mask(esize) }
    return r
}

/// レジスタの値でのシフト（SSHL/USHL/SRSHL/URSHL/SQSHL/UQSHL/SQRSHL/UQRSHL）
/// シフト量は shByte の下位 8 ビットを符号つきとして使う（負なら右シフト）
func shiftByRegister(_ x: UInt64, _ shByte: UInt64, esize: Int, unsigned: Bool,
                     rounding: Bool, saturating: Bool) -> UInt64 {
    let sh = Int(toI8(shByte))
    let m = mask(esize)
    if sh >= 0 {
        if saturating {
            return unsigned ? uqshlValue(x & m, sh, esize) : sqshlValue(sx(x, esize), sh, esize)
        }
        return lsl64(x, sh) & m
    }
    let n = -sh
    if unsigned {
        let v = x & m
        var r = lsr64(v, n)
        if rounding { r = r &+ (lsr64(v, n - 1) & 1) }
        return r & m
    }
    let v = sx(x, esize)
    var r = asr64(v, n)
    if rounding { r = r &+ (asr64(v, n - 1) & 1) }
    return UInt64(bitPattern: r) & m
}

/// 右シフト（即値。丸めあり/なし）。結果は 64 ビットのまま返す（呼び出し側で切る）
@inline(__always)
func shiftRightImm(_ x: UInt64, _ n: Int, esize: Int, unsigned: Bool, rounding: Bool) -> Int64 {
    if unsigned {
        let v = x & mask(esize)
        var r = lsr64(v, n)
        if rounding { r = r &+ (lsr64(v, n - 1) & 1) }
        return Int64(bitPattern: r)
    }
    let v = sx(x, esize)
    var r = asr64(v, n)
    if rounding { r = r &+ (asr64(v, n - 1) & 1) }
    return r
}

/// SQDMULH / SQRDMULH（2倍して上半分。esize = 16/32）
func sqdmulh(_ a: UInt64, _ b: UInt64, _ esize: Int, round: Bool) -> UInt64 {
    let x = sx(a, esize)
    let y = sx(b, esize)
    let lo = sMin(esize)
    if x == lo && y == lo { return mask(esize - 1) }
    var p = 2 &* x &* y
    if round { p = p &+ (Int64(1) &<< Int64(esize - 1)) }
    return UInt64(bitPattern: p &>> Int64(esize)) & mask(esize)
}

/// SQDMULL（2倍の積、結果は 2*esize ビット。esize = 16/32）
func sqdmull(_ a: UInt64, _ b: UInt64, _ esize: Int) -> UInt64 {
    let x = sx(a, esize)
    let y = sx(b, esize)
    let lo = sMin(esize)
    if x == lo && y == lo { return mask(2 &* esize - 1) }
    return UInt64(bitPattern: 2 &* x &* y) & mask(2 &* esize)
}

/// 多項式の掛け算（繰り上がりなし）。a, b は bits ビット
func polyMul(_ a: UInt64, _ b: UInt64, _ bits: Int) -> UInt64 {
    var r: UInt64 = 0
    for k in 0..<bits where (b &>> UInt64(k)) & 1 == 1 {
        r ^= a &<< UInt64(k)
    }
    return r
}

/// 先頭から続く 0 の数（esize ビットの値として）
@inline(__always) func clzElement(_ x: UInt64, _ esize: Int) -> UInt64 {
    let v = x & mask(esize)
    return UInt64(v.leadingZeroBitCount - (64 - esize))
}

/// 先頭から続く「符号ビットと同じビット」の数（符号ビット自身は数えない）
@inline(__always) func clsElement(_ x: UInt64, _ esize: Int) -> UInt64 {
    let v = x & mask(esize)
    let t = (v ^ (v &>> 1)) & mask(esize - 1)
    return clzElement(t, esize) &- 1
}

/// ビットの並びを逆にする（esize ビット）
func reverseBits(_ x: UInt64, _ esize: Int) -> UInt64 {
    var r: UInt64 = 0
    for k in 0..<esize where (x &>> UInt64(k)) & 1 == 1 {
        r |= UInt64(1) &<< UInt64(esize - 1 - k)
    }
    return r
}
