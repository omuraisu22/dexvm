// 前のエミュレーター（android-emu）の CPU+Run.swift から、ビットの部品だけを持ってきた
#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif
// Swift Playgrounds はデバッグビルド（最適化なし）なので、小さな関数でも
// 毎回「関数呼び出し」になって遅くなる。@_transparent を付けると、
// デバッグビルドでも呼び出し元に直接埋め込まれる。
// また、シフトは「&<<」「&>>」（同じ型どうし）を使う。普通の「<<」「>>」は
// デバッグビルドだと汎用版の遅い処理になるため。

/// 命令 i のビット [hi:lo] を取り出す（幅は31ビットまで）
@_transparent
func bits(_ i: UInt32, _ hi: Int, _ lo: Int) -> Int {
    let width = toU32(hi &- lo &+ 1)
    let shifted = i &>> toU32(lo)
    return toInt(shifted & ((UInt32(1) &<< width) &- 1))
}

/// 命令 i のビット n が 1 か
@_transparent
func bit(_ i: UInt32, _ n: Int) -> Bool {
    (i &>> toU32(n)) & 1 == 1
}

/// 下位 width ビットが 1 のマスク（width は 0〜64）
@_transparent
func mask(_ width: Int) -> UInt64 {
    width >= 64 ? UInt64.max : (UInt64(1) &<< toU64(width)) &- 1
}

/// アクセスサイズ（1, 2, 4, 8 バイト）に対応するマスク
@_transparent
func sizeMask(_ size: Int) -> UInt64 {
    size >= 8 ? UInt64.max : (UInt64(1) &<< toU64(size &* 8)) &- 1
}

/// 下位 width ビットを符号拡張して 64 ビットにする（width は 1〜64）
@_transparent
func signExtend(_ v: UInt64, _ width: Int) -> UInt64 {
    let s = toU64(64 &- width)
    return UInt64(bitPattern: Int64(bitPattern: v &<< s) &>> Int64(bitPattern: s))
}

/// 結果の最上位ビット（N フラグ）
@_transparent
func signBit(_ v: UInt64, _ is64: Bool) -> Bool {
    (v &>> (is64 ? 63 : 31)) & 1 == 1
}

// MARK: - 整数の型変換（速い版）
//
// Int(truncatingIfNeeded:) や UInt64(x) は「どんな整数型でも受け取れる」汎用の関数なので、
// デバッグビルドでは 1 回 10〜40 ナノ秒かかる（命令1つ分の時間の何割にもなる）。
// 型ごとに決まった変換（_lowWord と _truncatingBits）を使うと、ほぼ 0 になる。

@_transparent func toInt(_ v: UInt64) -> Int { Int(bitPattern: v._lowWord) }
@_transparent func toInt(_ v: UInt32) -> Int { Int(bitPattern: v._lowWord) }
@_transparent func toInt(_ v: UInt16) -> Int { Int(bitPattern: v._lowWord) }
@_transparent func toInt(_ v: UInt8) -> Int { Int(bitPattern: v._lowWord) }
@_transparent func toInt(_ v: Int64) -> Int { Int(bitPattern: v._lowWord) }
@_transparent func toInt(_ v: Int32) -> Int { Int(bitPattern: v._lowWord) }
@_transparent func toInt(_ v: Int8) -> Int { Int(bitPattern: v._lowWord) }
@_transparent func toInt(_ v: UInt) -> Int { Int(bitPattern: v) }

#if os(WASI)
// Web 版（Wasm）では Int が 32 ビット。負の数を正しく 64 ビットに広げる（符号拡張）
@_transparent func toU64(_ v: Int) -> UInt64 { UInt64(bitPattern: Int64(v)) }
#else
@_transparent func toU64(_ v: Int) -> UInt64 { UInt64(_truncatingBits: UInt(bitPattern: v)) }
#endif
@_transparent func toU64(_ v: UInt32) -> UInt64 { UInt64(_truncatingBits: v._lowWord) }
@_transparent func toU64(_ v: UInt16) -> UInt64 { UInt64(_truncatingBits: v._lowWord) }
@_transparent func toU64(_ v: UInt8) -> UInt64 { UInt64(_truncatingBits: v._lowWord) }
@_transparent func toU64(_ v: Int64) -> UInt64 { UInt64(_truncatingBits: v._lowWord) }
@_transparent func toU64(_ v: Int32) -> UInt64 { UInt64(_truncatingBits: v._lowWord) }
@_transparent func toU64(_ v: UInt64) -> UInt64 { v }

@_transparent func toU32(_ v: Int) -> UInt32 { UInt32(_truncatingBits: UInt(bitPattern: v)) }
@_transparent func toU32(_ v: UInt64) -> UInt32 { UInt32(_truncatingBits: v._lowWord) }
@_transparent func toU32(_ v: Int64) -> UInt32 { UInt32(_truncatingBits: v._lowWord) }
@_transparent func toU32(_ v: UInt8) -> UInt32 { UInt32(_truncatingBits: v._lowWord) }
@_transparent func toU32(_ v: UInt32) -> UInt32 { v }

@_transparent func toU8(_ v: Int) -> UInt8 { UInt8(_truncatingBits: UInt(bitPattern: v)) }
@_transparent func toU8(_ v: UInt64) -> UInt8 { UInt8(_truncatingBits: v._lowWord) }
@_transparent func toU8(_ v: UInt32) -> UInt8 { UInt8(_truncatingBits: v._lowWord) }

#if os(WASI)
@_transparent func toI64(_ v: Int) -> Int64 { Int64(v) }
#else
@_transparent func toI64(_ v: Int) -> Int64 { Int64(_truncatingBits: UInt(bitPattern: v)) }
#endif
@_transparent func toI64(_ v: UInt8) -> Int64 { Int64(_truncatingBits: v._lowWord) }
@_transparent func toI32(_ v: UInt64) -> Int32 { Int32(_truncatingBits: v._lowWord) }
@_transparent func toI8(_ v: UInt64) -> Int8 { Int8(_truncatingBits: v._lowWord) }

// DexVM の汎用レジスタは x[0...30]、x[31] は SP。命令の 31 は XZR として読み書きする
@_transparent
func readX(_ r: UnsafeMutablePointer<UInt64>, _ n: Int) -> UInt64 { n == 31 ? 0 : r[n] }
@_transparent
func writeX(_ r: UnsafeMutablePointer<UInt64>, _ n: Int, _ v: UInt64) { if n != 31 { r[n] = v } }
func reverseBits64(_ value: UInt64) -> UInt64 {
    var v = value, r: UInt64 = 0
    for _ in 0..<64 { r = (r &<< 1) | (v & 1); v &>>= 1 }
    return r
}
