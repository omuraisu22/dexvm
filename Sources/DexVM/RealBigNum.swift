// RealBigNum.swift — libcore.math.NativeBN（本物は BoringSSL の BIGNUM）
// Android 17 の java.math.BigInteger は OpenJDK のもので、大きな数の掛け算・割り算・べき乗の余りだけをここに頼む。
// 数はいつも 0 以上（符号は Java が持つ）。32 ビットの桁を小さい方から並べる。

final class SBigNum {
    var d: [UInt32] = []   // 小さい桁が先。上の 0 は持たない

    static func trim(_ x: inout [UInt32]) { while let l = x.last, l == 0 { x.removeLast() } }

    static func cmp(_ a: [UInt32], _ b: [UInt32]) -> Int {
        if a.count != b.count { return a.count < b.count ? -1 : 1 }
        var i = a.count - 1
        while i >= 0 { if a[i] != b[i] { return a[i] < b[i] ? -1 : 1 }; i -= 1 }
        return 0
    }

    static func mul(_ a: [UInt32], _ b: [UInt32]) -> [UInt32] {
        if a.isEmpty || b.isEmpty { return [] }
        var r = [UInt32](repeating: 0, count: a.count + b.count)
        r.withUnsafeMutableBufferPointer { rp in
            a.withUnsafeBufferPointer { ap in
                b.withUnsafeBufferPointer { bp in
                    for i in 0..<ap.count {
                        let x = UInt64(ap[i])
                        if x == 0 { continue }
                        var carry: UInt64 = 0
                        for j in 0..<bp.count {
                            let t = x * UInt64(bp[j]) + UInt64(rp[i + j]) + carry
                            rp[i + j] = UInt32(truncatingIfNeeded: t)
                            carry = t >> 32
                        }
                        var k = i + bp.count
                        while carry != 0 {
                            let t = UInt64(rp[k]) + carry
                            rp[k] = UInt32(truncatingIfNeeded: t); carry = t >> 32; k += 1
                        }
                    }
                }
            }
        }
        trim(&r)
        return r
    }

    /// 割り算（Knuth の算法 D）。商と余り
    static func divmod(_ a: [UInt32], _ b: [UInt32]) -> ([UInt32], [UInt32]) {
        precondition(!b.isEmpty, "division by zero")
        if cmp(a, b) < 0 { return ([], a) }
        if b.count == 1 {
            let dv = UInt64(b[0])
            var q = [UInt32](repeating: 0, count: a.count)
            var rem: UInt64 = 0
            var i = a.count - 1
            while i >= 0 {
                let cur = (rem << 32) | UInt64(a[i])
                q[i] = UInt32(cur / dv); rem = cur % dv
                i -= 1
            }
            trim(&q)
            return (q, rem == 0 ? [] : [UInt32(rem)])
        }
        let s = UInt32(b.last!.leadingZeroBitCount)
        func shl(_ x: [UInt32], _ extra: Int) -> [UInt32] {
            var r = [UInt32](repeating: 0, count: x.count + extra)
            if s == 0 { for i in 0..<x.count { r[i] = x[i] }; return r }
            var carry: UInt32 = 0
            for i in 0..<x.count { r[i] = (x[i] << s) | carry; carry = x[i] >> (32 - s) }
            if extra > 0 { r[x.count] = carry }
            return r
        }
        let v = shl(b, 0)
        var u = shl(a, 1)
        let n = v.count, m = a.count - n
        var q = [UInt32](repeating: 0, count: m + 1)
        let vTop = UInt64(v[n - 1]), vNext = UInt64(v[n - 2])
        var j = m
        while j >= 0 {
            let num = (UInt64(u[j + n]) << 32) | UInt64(u[j + n - 1])
            var qhat = num / vTop
            var rhat = num % vTop
            while qhat > 0xffff_ffff || qhat * vNext > ((rhat << 32) | UInt64(u[j + n - 2])) {
                qhat -= 1; rhat += vTop
                if rhat > 0xffff_ffff { break }
            }
            // u[j..j+n] -= qhat * v
            var borrow: Int64 = 0
            var carry: UInt64 = 0
            for i in 0..<n {
                let p = qhat * UInt64(v[i]) + carry
                carry = p >> 32
                let t = Int64(u[i + j]) - Int64(p & 0xffff_ffff) + borrow
                u[i + j] = UInt32(truncatingIfNeeded: t)
                borrow = t >> 32
            }
            let t = Int64(u[j + n]) - Int64(carry) + borrow
            u[j + n] = UInt32(truncatingIfNeeded: t)
            if t < 0 {
                // 引きすぎたので 1 回足し戻す
                qhat -= 1
                var c: UInt64 = 0
                for i in 0..<n {
                    let s2 = UInt64(u[i + j]) + UInt64(v[i]) + c
                    u[i + j] = UInt32(truncatingIfNeeded: s2); c = s2 >> 32
                }
                u[j + n] = UInt32(truncatingIfNeeded: UInt64(u[j + n]) + c)
            }
            q[j] = UInt32(truncatingIfNeeded: qhat)
            j -= 1
        }
        trim(&q)
        // 余りは u の下 n 桁を右に戻す
        var r = [UInt32](repeating: 0, count: n)
        if s == 0 { for i in 0..<n { r[i] = u[i] } }
        else { for i in 0..<n { r[i] = (u[i] >> s) | (u[i + 1] << (32 - s)) } }
        trim(&r)
        return (q, r)
    }

    static func modexp(_ base: [UInt32], _ e: [UInt32], _ m: [UInt32]) -> [UInt32] {
        if m.isEmpty { return [] }
        if m.count == 1 && m[0] == 1 { return [] }
        var b = divmod(base, m).1
        var r: [UInt32] = [1]
        if e.isEmpty { return r }
        let bits = e.count * 32 - e.last!.leadingZeroBitCount
        // 左から（上の桁から）2 乗と掛け算
        var started = false
        var i = bits - 1
        while i >= 0 {
            if started { r = divmod(mul(r, r), m).1 }
            if (e[i / 32] >> UInt32(i % 32)) & 1 == 1 {
                r = started ? divmod(mul(r, b), m).1 : b
                started = true
            }
            i -= 1
        }
        _ = b; b = []
        return started ? r : [1]
    }
}

extension VM {
    func installNativeBN() {
        let C = "Llibcore/math/NativeBN;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[C, default: [:]][sig] = f }
        func bn(_ vm: VM, _ h: Int64) throws -> SBigNum {
            guard let x = RealGfx.handles[h] as? SBigNum else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "BIGNUM がありません") }
            return x
        }
        n("BN_new()J") { vm, _ in vm.ret(RealGfx.newHandle(SBigNum())) }
        n("BN_free(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n("litEndInts2bn([IIZJ)V") { vm, a in
            let arr = vm.aR(a, 0) as? VMArray, len = Int(vm.aI(a, 1))
            let x = try bn(vm, vm.aJ(a, 3))
            var d = [UInt32](repeating: 0, count: max(0, len))
            if let arr = arr { for i in 0..<min(len, arr.count) { d[i] = UInt32(truncatingIfNeeded: arr.p[i]) } }
            SBigNum.trim(&d)
            x.d = d
        }
        n("bn2litEndInts(J)[I") { vm, a in
            let x = try bn(vm, vm.aJ(a, 0))
            let out = try vm.newArray("[I", x.d.count)
            for (i, v) in x.d.enumerated() { out.p[i] = Int64(Int32(bitPattern: v)) }
            vm.ret(out)
        }
        n("BN_mul(JJJ)V") { vm, a in
            let r = try bn(vm, vm.aJ(a, 0)), x = try bn(vm, vm.aJ(a, 2)), y = try bn(vm, vm.aJ(a, 4))
            r.d = SBigNum.mul(x.d, y.d)
        }
        n("BN_div(JJJJ)V") { vm, a in
            let q = try bn(vm, vm.aJ(a, 0)), rem = try bn(vm, vm.aJ(a, 2)), x = try bn(vm, vm.aJ(a, 4)), y = try bn(vm, vm.aJ(a, 6))
            if y.d.isEmpty { throw try vm.makeThrow("Ljava/lang/ArithmeticException;", "BigInteger divide by zero") }
            let (qq, rr) = SBigNum.divmod(x.d, y.d)
            q.d = qq; rem.d = rr
        }
        n("BN_mod_exp(JJJJ)V") { vm, a in
            let r = try bn(vm, vm.aJ(a, 0)), x = try bn(vm, vm.aJ(a, 2)), p = try bn(vm, vm.aJ(a, 4)), m = try bn(vm, vm.aJ(a, 6))
            if m.d.isEmpty { throw try vm.makeThrow("Ljava/lang/ArithmeticException;", "BigInteger: modulus not positive") }
            r.d = SBigNum.modexp(x.d, p.d, m.d)
        }
    }
}
