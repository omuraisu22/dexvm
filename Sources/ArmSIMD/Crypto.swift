// Crypto.swift — ARMv8 の暗号命令（AES・SHA1・SHA256）と 64 ビットの PMULL
// （DexVM は getauxval(AT_HWCAP) でこれらが「ある」と答えるので、BoringSSL などが使う）

/// 繰り上がりなしの 64×64 → 128 ビットの掛け算
func clmul64(_ a: UInt64, _ b: UInt64) -> (UInt64, UInt64) {
    var lo: UInt64 = 0, hi: UInt64 = 0
    for k in 0..<64 where (b &>> UInt64(k)) & 1 == 1 {
        lo ^= a &<< UInt64(k)
        if k > 0 { hi ^= a &>> UInt64(64 - k) }
    }
    return (lo, hi)
}

private let sbox: [UInt8] = {
    var s = [UInt8](repeating: 0, count: 256)
    var p: UInt8 = 1, q: UInt8 = 1
    repeat {
        p = p ^ (p << 1) ^ (p & 0x80 != 0 ? 0x1b : 0)
        q ^= q << 1; q ^= q << 2; q ^= q << 4; if q & 0x80 != 0 { q ^= 0x09 }
        let x = q ^ (q << 1 | q >> 7) ^ (q << 2 | q >> 6) ^ (q << 3 | q >> 5) ^ (q << 4 | q >> 4)
        s[Int(p)] = x ^ 0x63
    } while p != 1
    s[0] = 0x63
    return s
}()
private let invSbox: [UInt8] = { var r = [UInt8](repeating: 0, count: 256); for k in 0..<256 { r[Int(sbox[k])] = UInt8(k) }; return r }()

@inline(__always) private func xt(_ b: UInt8) -> UInt8 { (b << 1) ^ (b & 0x80 != 0 ? 0x1b : 0) }
private func gmul(_ a: UInt8, _ b: UInt8) -> UInt8 {
    var a = a, b = b, r: UInt8 = 0
    while b != 0 { if b & 1 != 0 { r ^= a }; a = xt(a); b >>= 1 }
    return r
}

private func bytes(_ v: V128) -> [UInt8] { (0..<16).map { UInt8(truncatingIfNeeded: v.get($0, 8)) } }
private func v128(_ b: [UInt8]) -> V128 { var r = V128(); for k in 0..<16 { r.set(k, 8, UInt64(b[k])) }; return r }

@inline(__always) private func rol32(_ x: UInt32, _ n: UInt32) -> UInt32 { (x << n) | (x >> (32 - n)) }
@inline(__always) private func ror32(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }

extension SIMDUnit {
    @inline(__always) func w32(_ v: V128, _ k: Int) -> UInt32 { UInt32(truncatingIfNeeded: v.get(k, 32)) }
    func vw(_ w: [UInt32]) -> V128 { var r = V128(); for k in 0..<4 { r.set(k, 32, UInt64(w[k])) }; return r }

    /// 暗号命令なら実行して true
    func execCrypto(_ i: UInt32) throws -> Bool {
        let rd = Int(i & 31), rn = Int((i >> 5) & 31), rm = Int((i >> 16) & 31)
        // AES: 0100 1110 0010 1000 0100 1x xxxxx xxxxx（opcode bits 16:12）
        if i & 0xFFFF_0C00 == 0x4E28_0800 {
            let opc = (i >> 12) & 0x1f
            var s = bytes(vread(rd))
            let k = bytes(vread(rn))
            switch opc {
            case 0b00100, 0b00101:   // AESE / AESD
                for j in 0..<16 { s[j] ^= k[j] }
                var t = [UInt8](repeating: 0, count: 16)
                if opc == 0b00100 {
                    for c in 0..<4 { for r in 0..<4 { t[c * 4 + r] = sbox[Int(s[((c + r) % 4) * 4 + r])] } }
                } else {
                    for c in 0..<4 { for r in 0..<4 { t[((c + r) % 4) * 4 + r] = invSbox[Int(s[c * 4 + r])] } }
                }
                vwrite(rd, v128(t))
            case 0b00110:   // AESMC
                var t = [UInt8](repeating: 0, count: 16)
                for c in 0..<4 {
                    let a0 = k[c * 4], a1 = k[c * 4 + 1], a2 = k[c * 4 + 2], a3 = k[c * 4 + 3]
                    t[c * 4] = xt(a0) ^ (xt(a1) ^ a1) ^ a2 ^ a3
                    t[c * 4 + 1] = a0 ^ xt(a1) ^ (xt(a2) ^ a2) ^ a3
                    t[c * 4 + 2] = a0 ^ a1 ^ xt(a2) ^ (xt(a3) ^ a3)
                    t[c * 4 + 3] = (xt(a0) ^ a0) ^ a1 ^ a2 ^ xt(a3)
                }
                vwrite(rd, v128(t))
            case 0b00111:   // AESIMC
                var t = [UInt8](repeating: 0, count: 16)
                for c in 0..<4 {
                    let a = (0..<4).map { k[c * 4 + $0] }
                    t[c * 4] = gmul(a[0], 14) ^ gmul(a[1], 11) ^ gmul(a[2], 13) ^ gmul(a[3], 9)
                    t[c * 4 + 1] = gmul(a[0], 9) ^ gmul(a[1], 14) ^ gmul(a[2], 11) ^ gmul(a[3], 13)
                    t[c * 4 + 2] = gmul(a[0], 13) ^ gmul(a[1], 9) ^ gmul(a[2], 14) ^ gmul(a[3], 11)
                    t[c * 4 + 3] = gmul(a[0], 11) ^ gmul(a[1], 13) ^ gmul(a[2], 9) ^ gmul(a[3], 14)
                }
                vwrite(rd, v128(t))
            default: throw undefined(i)
            }
            return true
        }
        // SHA 3 つ: 0101 1110 000 Rm 0 opc 00 Rn Rd
        if i & 0xFFE0_8C00 == 0x5E00_0000 {
            let opc = (i >> 12) & 7
            let d = vread(rd), n = vread(rn), m = vread(rm)
            switch opc {
            case 0, 1, 2:   // SHA1C / SHA1P / SHA1M
                var x = (0..<4).map { w32(d, $0) }
                var y = UInt32(truncatingIfNeeded: n.lo)
                for e in 0..<4 {
                    let t: UInt32
                    switch opc {
                    case 0: t = (x[1] & x[2]) | (~x[1] & x[3])
                    case 1: t = x[1] ^ x[2] ^ x[3]
                    default: t = (x[1] & x[2]) | (x[1] & x[3]) | (x[2] & x[3])
                    }
                    y = y &+ rol32(x[0], 5) &+ t &+ w32(m, e)
                    x[1] = rol32(x[1], 30)
                    let ny = x[3]; x[3] = x[2]; x[2] = x[1]; x[1] = x[0]; x[0] = y; y = ny
                }
                vwrite(rd, vw(x))
            case 3:   // SHA1SU0
                let t = V128(d.hi, n.lo)
                vwrite(rd, V128(t.lo ^ d.lo ^ m.lo, t.hi ^ d.hi ^ m.hi))
            case 4, 5:   // SHA256H / SHA256H2
                var x = (0..<4).map { w32(d, $0) }, y = (0..<4).map { w32(n, $0) }
                if opc == 5 { swap(&x, &y) }
                for e in 0..<4 {
                    let chs = (y[0] & y[1]) ^ (~y[0] & y[2])
                    let maj = (x[0] & x[1]) ^ (x[0] & x[2]) ^ (x[1] & x[2])
                    let t = y[3] &+ (ror32(y[0], 6) ^ ror32(y[0], 11) ^ ror32(y[0], 25)) &+ chs &+ w32(m, e)
                    let x3 = x[3] &+ t
                    y[3] = y[2]; y[2] = y[1]; y[1] = y[0]; y[0] = x3
                    let nx0 = t &+ (ror32(x[0], 2) ^ ror32(x[0], 13) ^ ror32(x[0], 22)) &+ maj
                    x[3] = x[2]; x[2] = x[1]; x[1] = x[0]; x[0] = nx0
                }
                vwrite(rd, vw(opc == 4 ? x : y))
            case 6:   // SHA256SU1
                var r = [UInt32](repeating: 0, count: 4)
                let t2 = [w32(n, 1), w32(n, 2), w32(n, 3), w32(m, 0)]
                for e in 0..<2 {
                    let el = w32(m, e + 2)
                    let s1 = ror32(el, 17) ^ ror32(el, 19) ^ (el >> 10)
                    r[e] = s1 &+ w32(d, e) &+ t2[e]
                }
                for e in 2..<4 {
                    let el = r[e - 2]
                    let s1 = ror32(el, 17) ^ ror32(el, 19) ^ (el >> 10)
                    r[e] = s1 &+ w32(d, e) &+ t2[e]
                }
                vwrite(rd, vw(r))
            default: throw undefined(i)
            }
            return true
        }
        // SHA 2 つ: 0101 1110 0010 1000 0 opc 10 Rn Rd
        if i & 0xFFFF_8C00 == 0x5E28_0800 {
            let opc = (i >> 12) & 7
            let d = vread(rd), n = vread(rn)
            switch opc {
            case 0:   // SHA1H
                vwrite(rd, V128(UInt64(rol32(UInt32(truncatingIfNeeded: n.lo), 30)), 0))
            case 1:   // SHA1SU1
                let t = [w32(d, 0) ^ w32(n, 1), w32(d, 1) ^ w32(n, 2), w32(d, 2) ^ w32(n, 3), w32(d, 3)]
                var r = t.map { rol32($0, 1) }
                r[3] ^= rol32(t[0], 2)
                vwrite(rd, vw(r))
            case 2:   // SHA256SU0
                let t = [w32(d, 1), w32(d, 2), w32(d, 3), w32(n, 0)]
                var r = [UInt32](repeating: 0, count: 4)
                for e in 0..<4 {
                    let el = t[e]
                    r[e] = (ror32(el, 7) ^ ror32(el, 18) ^ (el >> 3)) &+ w32(d, e)
                }
                vwrite(rd, vw(r))
            default: throw undefined(i)
            }
            return true
        }
        return false
    }
}
