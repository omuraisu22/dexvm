// ArmJitSIMD.swift — .so のベクタ命令（NEON）を wasm の SIMD 命令に変える
//
// v0〜v31 は今までどおりメモリ（scr+40 の場所）に置き、命令ごとに v128 で読み書きする。
// 決まった形の命令だけ変える。それ以外は false を返し、その命令は解釈する（間違えるより遅い方がよい）。
// ページが SIMD の入った wasm を作れなかった時は ArmJit.noSIMD を立て、以後はベクタ命令を変えない。

extension ArmEmit {
    // v128 の局所変数（56〜65。SIMD を使う領域だけ宣言する）
    var VA: UInt32 { 56 }
    var VB: UInt32 { 57 }
    var VC: UInt32 { 58 }
    var VD: UInt32 { 59 }
    var VE: UInt32 { 60 }
    var VF: UInt32 { 61 }
    var VG: UInt32 { 62 }
    var VH: UInt32 { 63 }
    var VI: UInt32 { 64 }
    var VT: UInt32 { 65 }

    // MARK: 道具
    mutating func vop(_ op: UInt32) { usesSIMD = true; b(0xfd); u(op) }
    mutating func lane(_ op: UInt32, _ l: Int) { vop(op); b(UInt8(l)) }
    mutating func vld(_ r: Int) { vrAddr(); vop(0x00); u(0); u(UInt32(16 * (r & 31))) }
    /// 積んだ v128 を v[r] に書く（q でなければ上の 64 ビットは 0）
    mutating func vput(_ r: Int, _ q: Bool) {
        if !q { i64(0); lane(0x1e, 1) }
        set(VT); vrAddr(); get(VT); vop(0x0b); u(0); u(UInt32(16 * (r & 31)))
    }
    mutating func vconst(_ lo: UInt64, _ hi: UInt64) {
        vop(0x0c)
        for k in 0..<8 { b(UInt8(truncatingIfNeeded: lo >> UInt64(8 * k))) }
        for k in 0..<8 { b(UInt8(truncatingIfNeeded: hi >> UInt64(8 * k))) }
    }
    mutating func vzero() { vconst(0, 0) }
    mutating func shuf(_ idx: [Int]) { vop(0x0d); for k in 0..<16 { b(UInt8(idx[k] & 31)) } }
    /// 大きさ s（0〜3）の要素に v を並べた定数
    mutating func splatK(_ s: Int, _ v: UInt64) {
        let e = 8 << s
        let m: UInt64 = e == 64 ? ~0 : (UInt64(1) << UInt64(e)) - 1
        var x: UInt64 = 0
        var k = 0
        while k < 64 { x |= (v & m) << UInt64(k); k += e }
        vconst(x, x)
    }
    /// 結果が下の 8 バイトにある v128 を、q なら rd の上に、でなければ下に置く
    mutating func narrowPut(_ rd: Int, _ q: Bool) {
        if q {
            set(VI); vld(rd); get(VI)
            shuf([0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23])
            vput(rd, true)
        } else { vput(rd, false) }
    }
    /// 積んだ v128 の要素ごとの幅 2E から下の E を取る（XTN と同じ）
    mutating func truncHalf(_ s: Int, high: Bool) {
        let e = 1 << s
        var idx = [Int](repeating: 0, count: 16)
        for k in 0..<8 { let el = k / e, bb = k % e; idx[k] = el * 2 * e + bb + (high ? e : 0) }
        set(VI); get(VI); get(VI); shuf(idx)
    }

    static let addOp: [UInt32] = [0x6e, 0x8e, 0xae, 0xce]
    static let subOp: [UInt32] = [0x71, 0x91, 0xb1, 0xd1]
    static let negOp: [UInt32] = [0x61, 0x81, 0xa1, 0xc1]
    static let absOp: [UInt32] = [0x60, 0x80, 0xa0, 0xc0]
    static let shlOp: [UInt32] = [0x6b, 0x8b, 0xab, 0xcb]
    static let shrSOp: [UInt32] = [0x6c, 0x8c, 0xac, 0xcc]
    static let shrUOp: [UInt32] = [0x6d, 0x8d, 0xad, 0xcd]
    static let eqOp: [UInt32] = [0x23, 0x2d, 0x37, 0xd6]
    static let neOp: [UInt32] = [0x24, 0x2e, 0x38, 0xd7]
    static let ltSOp: [UInt32] = [0x25, 0x2f, 0x39, 0xd8]
    static let gtSOp: [UInt32] = [0x27, 0x31, 0x3b, 0xd9]
    static let leSOp: [UInt32] = [0x29, 0x33, 0x3d, 0xda]
    static let geSOp: [UInt32] = [0x2b, 0x35, 0x3f, 0xdb]
    static let gtUOp: [UInt32] = [0x28, 0x32, 0x3c, 0]
    static let geUOp: [UInt32] = [0x2c, 0x36, 0x40, 0]
    static let minSOp: [UInt32] = [0x76, 0x96, 0xb6, 0]
    static let minUOp: [UInt32] = [0x77, 0x97, 0xb7, 0]
    static let maxSOp: [UInt32] = [0x78, 0x98, 0xb8, 0]
    static let maxUOp: [UInt32] = [0x79, 0x99, 0xb9, 0]
    static let mulOp: [UInt32] = [0, 0x95, 0xb5, 0xd5]
    static let splatOp: [UInt32] = [0x0f, 0x10, 0x11, 0x12]
    static let extLoS: [UInt32] = [0x87, 0xa7, 0xc7]
    static let extHiS: [UInt32] = [0x88, 0xa8, 0xc8]
    static let extLoU: [UInt32] = [0x89, 0xa9, 0xc9]
    static let extHiU: [UInt32] = [0x8a, 0xaa, 0xca]
    static let extmulLoS: [UInt32] = [0x9c, 0xbc, 0xdc]
    static let extmulHiS: [UInt32] = [0x9d, 0xbd, 0xdd]
    static let extmulLoU: [UInt32] = [0x9e, 0xbe, 0xde]
    static let extmulHiU: [UInt32] = [0x9f, 0xbf, 0xdf]
    static let replOp: [UInt32] = [0x17, 0x1a, 0x1c, 0x1e]

    /// 二つ積んだ v128 の掛け算（大きさ s）。8 ビットは 16 ビットで掛けて下を取る
    mutating func vmul(_ s: Int) {
        if s != 0 { vop(ArmEmit.mulOp[s]); return }
        set(VH); set(VG)
        get(VG); get(VH); vop(0x9e)
        get(VG); get(VH); vop(0x9f)
        shuf([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30])
    }
    /// 積んだ v128 を幅を広げる（下か上の半分）
    mutating func vext(_ s: Int, signed: Bool, high: Bool) {
        if signed { vop(high ? ArmEmit.extHiS[s] : ArmEmit.extLoS[s]) } else { vop(high ? ArmEmit.extHiU[s] : ArmEmit.extLoU[s]) }
    }
    mutating func vextmul(_ s: Int, signed: Bool, high: Bool) {
        if signed { vop(high ? ArmEmit.extmulHiS[s] : ArmEmit.extmulLoS[s]) } else { vop(high ? ArmEmit.extmulHiU[s] : ArmEmit.extmulLoU[s]) }
    }
    /// 要素の並べ替えの番号（要素 e 個の a・b を合わせた並びの el 番目の要素の、バイト bb）
    static func elemByte(_ el: Int, _ bb: Int, n: Int, e: Int) -> Int {
        el < n ? el * e + bb : 16 + (el - n) * e + bb
    }
    static func permIdx(_ kind: Int, _ s: Int, _ q: Bool) -> [Int] {
        let e = 1 << s, n = (q ? 16 : 8) / e
        var idx = [Int](repeating: 0, count: 16)
        for j in 0..<n {
            var src = 0
            switch kind {
            case 1: src = 2 * j                                   // UZP1
            case 5: src = 2 * j + 1                               // UZP2
            case 2: src = j & 1 == 0 ? j : n + j - 1              // TRN1
            case 6: src = j & 1 == 0 ? j + 1 : n + j              // TRN2
            case 3: src = j & 1 == 0 ? j / 2 : n + j / 2          // ZIP1
            default: src = j & 1 == 0 ? n / 2 + j / 2 : n + n / 2 + j / 2  // ZIP2
            }
            for bb in 0..<e { idx[j * e + bb] = elemByte(src, bb, n: n, e: e) }
        }
        return idx
    }
    /// 積んだ v128（VA にも入れる）を op で一つにまとめる。n 個の要素
    mutating func reduce(_ s: Int, _ n: Int, _ op: (inout ArmEmit) -> Void) {
        var m = n
        let e = 1 << s
        while m > 1 {
            m /= 2
            set(VA); get(VA); get(VA); get(VA)
            var idx = [Int](repeating: 0, count: 16)
            for k in 0..<16 { idx[k] = (k + m * e) & 15 }
            shuf(idx)
            op(&self)
        }
    }
    /// 一番下の要素を符号なしで i64 にする
    mutating func lane0U64(_ s: Int) {
        switch s {
        case 0: lane(0x16, 0); b(0xad)
        case 1: lane(0x19, 0); b(0xad)
        case 2: lane(0x1b, 0); b(0xad)
        default: lane(0x1d, 0)
        }
    }

    // MARK: 入口（ベクタの命令）
    mutating func simdVec(_ i: UInt32) -> Bool {
        if (i >> 24) & 1 == 1 {
            if (i >> 10) & 1 == 1 {
                if (i >> 19) & 0x1f == 0 { return modImm(i) }
                if (i >> 23) & 1 == 1 { return false }
                return shiftImm(i)
            }
            return byElem(i)
        }
        let b21 = (i >> 21) & 1 == 1, b10 = (i >> 10) & 1 == 1
        if b21 {
            if b10 { return threeSame(i) }
            if (i >> 11) & 1 == 0 { return threeDiff(i) }
            if (i >> 17) & 0x1f == 0x10 && (i >> 10) & 3 == 2 { return twoMisc(i) }
            if (i >> 17) & 0x1f == 0x18 && (i >> 10) & 3 == 2 { return across(i) }
            return false
        }
        // bit21 = 0
        if (i >> 21) & 0xff == 0x70 && (i >> 15) & 1 == 0 && b10 { return copy(i) }
        if (i >> 29) & 1 == 0 && (i >> 15) & 1 == 0 && (i >> 10) & 3 == 2 && (i >> 24) & 0x3f == 0x0e { return permute(i) }
        if (i >> 24) & 0x3f == 0x2e && (i >> 21) & 7 == 0 && (i >> 15) & 1 == 0 && !b10 { return ext(i) }
        if (i >> 24) & 0x3f == 0x0e && (i >> 21) & 7 == 0 && (i >> 15) & 1 == 0 && (i >> 10) & 3 == 0 { return table(i) }
        return false
    }

    // MARK: 同じ形の三つ
    mutating func threeSame(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, U = (i >> 29) & 1 == 1, s = Int((i >> 22) & 3)
        let rm = Int((i >> 16) & 31), opc = (i >> 11) & 31, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if opc >= 0x18 { return fpThreeSame(i) }
        if opc == 3 {
            if !U {
                switch s {
                case 0: vld(rn); vld(rm); vop(0x4e)
                case 1: vld(rn); vld(rm); vop(0x4f)
                case 2: vld(rn); vld(rm); vop(0x50)
                default: vld(rn); vld(rm); vop(0x4d); vop(0x50)
                }
            } else {
                switch s {
                case 0: vld(rn); vld(rm); vop(0x51)
                case 1: vld(rn); vld(rm); vld(rd); vop(0x52)
                case 2: vld(rn); vld(rd); vld(rm); vop(0x52)
                default: vld(rd); vld(rn); vld(rm); vop(0x52)
                }
            }
            vput(rd, q); return true
        }
        if s == 3 && !q { return false }
        switch opc {
        case 0x00:  // SHADD・UHADD
            if s == 3 { return false }
            vld(rn); vld(rm); vop(0x4e)
            vld(rn); vld(rm); vop(0x51); i32(1); vop(U ? ArmEmit.shrUOp[s] : ArmEmit.shrSOp[s])
            vop(ArmEmit.addOp[s])
        case 0x01, 0x05:  // SQADD・UQADD・SQSUB・UQSUB
            if s > 1 { return false }
            vld(rn); vld(rm)
            let add = opc == 1
            let ops: [UInt32] = add ? (U ? [0x70, 0x90] : [0x6f, 0x8f]) : (U ? [0x73, 0x93] : [0x72, 0x92])
            vop(ops[s])
        case 0x02:  // SRHADD・URHADD
            if s > 1 { return false }
            let avg: UInt32 = s == 0 ? 0x7b : 0x9b
            if U { vld(rn); vld(rm); vop(avg) } else {
                let bias: UInt64 = s == 0 ? 0x80 : 0x8000
                vld(rn); splatK(s, bias); vop(0x51)
                vld(rm); splatK(s, bias); vop(0x51)
                vop(avg); splatK(s, bias); vop(0x51)
            }
        case 0x06, 0x07:  // CMGT・CMHI・CMGE・CMHS
            let op: UInt32 = opc == 6 ? (U ? ArmEmit.gtUOp[s] : ArmEmit.gtSOp[s]) : (U ? ArmEmit.geUOp[s] : ArmEmit.geSOp[s])
            if op == 0 { return false }
            vld(rn); vld(rm); vop(op)
        case 0x11:  // CMTST・CMEQ
            if U { vld(rn); vld(rm); vop(ArmEmit.eqOp[s]) } else { vld(rn); vld(rm); vop(0x4e); vzero(); vop(ArmEmit.neOp[s]) }
        case 0x0c, 0x0d:  // SMAX・UMAX・SMIN・UMIN
            let op = opc == 0x0c ? (U ? ArmEmit.maxUOp[s] : ArmEmit.maxSOp[s]) : (U ? ArmEmit.minUOp[s] : ArmEmit.minSOp[s])
            if op == 0 { return false }
            vld(rn); vld(rm); vop(op)
        case 0x0e, 0x0f:  // SABD・UABD・SABA・UABA
            if s == 3 { return false }
            if opc == 0x0f { vld(rd) }
            vabd(s, U, rn, rm)
            if opc == 0x0f { vop(ArmEmit.addOp[s]) }
        case 0x10:
            vld(rn); vld(rm); vop(U ? ArmEmit.subOp[s] : ArmEmit.addOp[s])
        case 0x12:  // MLA・MLS
            if s == 3 { return false }
            vld(rd); vld(rn); vld(rm); vmul(s); vop(U ? ArmEmit.subOp[s] : ArmEmit.addOp[s])
        case 0x13:
            if U || s == 3 { return false }
            vld(rn); vld(rm); vmul(s)
        case 0x14, 0x15, 0x17:  // 対の MAX・MIN・ADDP
            if opc == 0x17 && U { return false }
            var op: UInt32 = ArmEmit.addOp[s]
            if opc == 0x14 { op = U ? ArmEmit.maxUOp[s] : ArmEmit.maxSOp[s] }
            if opc == 0x15 { op = U ? ArmEmit.minUOp[s] : ArmEmit.minSOp[s] }
            if op == 0 { return false }
            pairwise(s, q, rn, rm); vop(op)
        case 0x16:
            vld(rn); set(VA); vld(rm); set(VB)
            if !qdmulh(s, rounding: U) { return false }
        default: return false
        }
        vput(rd, q); return true
    }

    /// |a - b|（大きさ s、符号は U で）を積む
    mutating func vabd(_ s: Int, _ U: Bool, _ rn: Int, _ rm: Int) {
        vld(rn); vld(rm); vop(U ? ArmEmit.maxUOp[s] : ArmEmit.maxSOp[s])
        vld(rn); vld(rm); vop(U ? ArmEmit.minUOp[s] : ArmEmit.minSOp[s])
        vop(ArmEmit.subOp[s])
    }
    /// UZP1・UZP2 を積む（対の命令用）
    mutating func pairwise(_ s: Int, _ q: Bool, _ rn: Int, _ rm: Int) {
        vld(rn); vld(rm); shuf(ArmEmit.permIdx(1, s, q))
        vld(rn); vld(rm); shuf(ArmEmit.permIdx(5, s, q))
    }
    /// VA・VB の SQDMULH・SQRDMULH（16・32 ビット）
    mutating func qdmulh(_ s: Int, rounding: Bool) -> Bool {
        if s == 1 {
            if rounding { get(VA); get(VB); vop(0x82); return true }
            get(VA); get(VB); vop(0xbc); i32(15); vop(0xac)
            get(VA); get(VB); vop(0xbd); i32(15); vop(0xac)
            vop(0x85)
            return true
        }
        if s == 2 {
            for high in [false, true] {
                get(VA); get(VB); vop(high ? 0xdd : 0xdc)
                if rounding { k64(1 << 30); vop(0x12); vop(0xce) }
                i32(31); vop(0xcc)
            }
            shuf([0, 1, 2, 3, 8, 9, 10, 11, 16, 17, 18, 19, 24, 25, 26, 27])
            set(VC); get(VC); get(VC); i32(Int32(bitPattern: 0x8000_0000)); vop(0x11); vop(0x37); vop(0x51)
            return true
        }
        return false
    }

    // MARK: 浮動小数点（同じ形の三つ）
    static let fAdd: [UInt32] = [0xe4, 0xf0], fSub: [UInt32] = [0xe5, 0xf1], fMul: [UInt32] = [0xe6, 0xf2], fDiv: [UInt32] = [0xe7, 0xf3]
    static let fMin: [UInt32] = [0xe8, 0xf4], fMax: [UInt32] = [0xe9, 0xf5], fAbs: [UInt32] = [0xe0, 0xec], fNeg: [UInt32] = [0xe1, 0xed], fSqrt: [UInt32] = [0xe3, 0xef]
    static let fEq: [UInt32] = [0x41, 0x47], fGe: [UInt32] = [0x46, 0x4c], fGt: [UInt32] = [0x44, 0x4a], fLt: [UInt32] = [0x43, 0x49], fLe: [UInt32] = [0x45, 0x4b], fNe: [UInt32] = [0x42, 0x48]

    mutating func fpThreeSame(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, U = (i >> 29) & 1 == 1, a = (i >> 23) & 1 == 1, d = Int((i >> 22) & 1)
        let rm = Int((i >> 16) & 31), opc = (i >> 11) & 31, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if d == 1 && !q { return false }
        switch (U, a, opc) {
        case (false, false, 0x1a): vld(rn); vld(rm); vop(ArmEmit.fAdd[d])
        case (false, true, 0x1a): vld(rn); vld(rm); vop(ArmEmit.fSub[d])
        case (true, false, 0x1b): vld(rn); vld(rm); vop(ArmEmit.fMul[d])
        case (true, false, 0x1f): vld(rn); vld(rm); vop(ArmEmit.fDiv[d])
        case (false, false, 0x1e): vld(rn); vld(rm); vop(ArmEmit.fMax[d])
        case (false, true, 0x1e): vld(rn); vld(rm); vop(ArmEmit.fMin[d])
        case (false, _, 0x18):  // FMAXNM・FMINNM
            vld(rn); set(VA); vld(rm); set(VB)
            fnm(d, max: !a)
        case (false, false, 0x1c): vld(rn); vld(rm); vop(ArmEmit.fEq[d])
        case (true, false, 0x1c): vld(rn); vld(rm); vop(ArmEmit.fGe[d])
        case (true, true, 0x1c): vld(rn); vld(rm); vop(ArmEmit.fGt[d])
        case (true, _, 0x1d):  // FACGE・FACGT
            vld(rn); vop(ArmEmit.fAbs[d]); vld(rm); vop(ArmEmit.fAbs[d]); vop(a ? ArmEmit.fGt[d] : ArmEmit.fGe[d])
        case (true, true, 0x1a): vld(rn); vld(rm); vop(ArmEmit.fSub[d]); vop(ArmEmit.fAbs[d])
        case (true, false, 0x1a): pairwise(2 + d, q, rn, rm); vop(ArmEmit.fAdd[d])
        case (true, _, 0x1e): pairwise(2 + d, q, rn, rm); vop(a ? ArmEmit.fMin[d] : ArmEmit.fMax[d])
        case (false, _, 0x19):  // FMLA・FMLS（f32 だけ）
            if d == 1 { return false }
            vld(rn); if a { vop(0xe1) }; set(VA)
            vld(rm); set(VB)
            vld(rd); set(VC)
            fma32()
        default: return false
        }
        vput(rd, q); return true
    }

    /// VA・VB の FMAXNM・FMINNM（NaN でない方を取る）
    mutating func fnm(_ d: Int, max: Bool) {
        get(VB); get(VA); get(VA); get(VA); vop(ArmEmit.fNe[d]); vop(0x52)
        get(VA); get(VB); get(VB); get(VB); vop(ArmEmit.fNe[d]); vop(0x52)
        vop(max ? ArmEmit.fMax[d] : ArmEmit.fMin[d])
    }

    /// VA * VB + VC（f32 を 4 つ、丸めは一度）を積む。f64 で計算し、ちょうど真ん中の時だけ誤差で直す
    mutating func fma32() {
        for high in [false, true] {
            // P = a * b（f64 で正確）
            get(VA); if high { get(VA); shuf([8, 9, 10, 11, 12, 13, 14, 15, 8, 9, 10, 11, 12, 13, 14, 15]) }; vop(0x5f)
            get(VB); if high { get(VB); shuf([8, 9, 10, 11, 12, 13, 14, 15, 8, 9, 10, 11, 12, 13, 14, 15]) }; vop(0x5f)
            vop(0xf2); set(VD)
            get(VC); if high { get(VC); shuf([8, 9, 10, 11, 12, 13, 14, 15, 8, 9, 10, 11, 12, 13, 14, 15]) }; vop(0x5f); set(VE)
            get(VD); get(VE); vop(0xf0); set(VF)                       // S
            get(VF); get(VD); vop(0xf1); set(VG)                       // BB = S - P
            get(VD); get(VF); get(VG); vop(0xf1); vop(0xf1)             // P - (S - BB)
            get(VE); get(VG); vop(0xf1); vop(0xf0); set(VE)             // E
            // 真ん中なら S の最後の 1 ビットを E の向きへ
            get(VF)
            get(VF); splatK(3, 0x1fff_ffff); vop(0x4e); splatK(3, 0x1000_0000); vop(0xd6)
            get(VE); vzero(); vop(0x48); vop(0x4e)
            get(VF); get(VE); vop(0x51); i32(63); vop(0xcc); splatK(3, 1); vop(0x50)
            vop(0x4e); vop(0xce)
            vop(0x5e)
            if !high { set(VH) }
        }
        set(VI); get(VH); get(VI)
        shuf([0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23])
    }

    // MARK: 違う形の三つ（広げる・狭める）
    mutating func threeDiff(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, U = (i >> 29) & 1 == 1, s = Int((i >> 22) & 3)
        let rm = Int((i >> 16) & 31), opc = (i >> 12) & 15, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if s == 3 { return false }
        let w = s + 1
        switch opc {
        case 0x0, 0x2:
            vld(rn); vext(s, signed: !U, high: q); vld(rm); vext(s, signed: !U, high: q)
            vop(opc == 0 ? ArmEmit.addOp[w] : ArmEmit.subOp[w])
        case 0x1, 0x3:
            vld(rn); vld(rm); vext(s, signed: !U, high: q)
            vop(opc == 1 ? ArmEmit.addOp[w] : ArmEmit.subOp[w])
        case 0x5, 0x7:
            if opc == 5 { vld(rd) }
            vabd(s, U, rn, rm); vext(s, signed: false, high: q)
            if opc == 5 { vop(ArmEmit.addOp[w]) }
        case 0x8, 0xa:
            vld(rd); vld(rn); vld(rm); vextmul(s, signed: !U, high: q)
            vop(opc == 8 ? ArmEmit.addOp[w] : ArmEmit.subOp[w])
        case 0xc:
            vld(rn); vld(rm); vextmul(s, signed: !U, high: q)
        case 0x4, 0x6:  // ADDHN・RADDHN・SUBHN・RSUBHN
            vld(rn); vld(rm); vop(opc == 4 ? ArmEmit.addOp[w] : ArmEmit.subOp[w])
            if U { splatK(w, UInt64(1) << UInt64((8 << s) - 1)); vop(ArmEmit.addOp[w]) }
            truncHalf(s, high: true)
            narrowPut(rd, q); return true
        default: return false
        }
        vput(rd, true); return true
    }

    // MARK: 二つ（いろいろ）
    mutating func twoMisc(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, U = (i >> 29) & 1 == 1, s = Int((i >> 22) & 3)
        let opc = (i >> 12) & 31, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        let a = s >> 1 == 1, d = s & 1
        // 浮動小数点
        if opc >= 0x16 || (opc >= 0x0c && opc <= 0x0f) {
            if opc == 0x16 {   // FCVTN（f64 → f32）
                if U || a || d == 0 { return false }
                vld(rn); vop(0x5e); narrowPut(rd, q); return true
            }
            if opc == 0x17 {   // FCVTL（f32 → f64）
                if U || a || d == 0 { return false }
                vld(rn); if q { set(VA); get(VA); get(VA); shuf([8, 9, 10, 11, 12, 13, 14, 15, 8, 9, 10, 11, 12, 13, 14, 15]) }
                vop(0x5f); vput(rd, true); return true
            }
            if d == 1 && !q { return false }
            let rnd: [UInt32] = d == 0 ? [0x6a, 0x68, 0x67, 0x69] : [0x94, 0x75, 0x74, 0x7a]  // 近い・下・上・0 へ
            switch (U, a, opc) {
            case (_, false, 0x18): if U { return false }; vld(rn); vop(rnd[0])
            case (false, false, 0x19): vld(rn); vop(rnd[1])
            case (false, true, 0x18): vld(rn); vop(rnd[2])
            case (false, true, 0x19): vld(rn); vop(rnd[3])
            case (true, _, 0x19): vld(rn); vop(rnd[0])
            case (_, _, 0x1a), (_, _, 0x1b):   // FCVTN・M・P・Z（S・U）
                if d == 1 { return false }
                vld(rn)
                if !(a && opc == 0x1b) { vop(rnd[a ? 2 : (opc == 0x1a ? 0 : 1)]) }
                vop(U ? 0xf9 : 0xf8)
            case (_, false, 0x1d):
                if d == 1 { return false }
                vld(rn); vop(U ? 0xfb : 0xfa)
            case (false, true, 0x0c): vld(rn); vzero(); vop(ArmEmit.fGt[d])
            case (true, true, 0x0c): vld(rn); vzero(); vop(ArmEmit.fGe[d])
            case (false, true, 0x0d): vld(rn); vzero(); vop(ArmEmit.fEq[d])
            case (true, true, 0x0d): vld(rn); vzero(); vop(ArmEmit.fLe[d])
            case (false, true, 0x0e): vld(rn); vzero(); vop(ArmEmit.fLt[d])
            case (false, true, 0x0f): vld(rn); vop(ArmEmit.fAbs[d])
            case (true, true, 0x0f): vld(rn); vop(ArmEmit.fNeg[d])
            case (true, true, 0x1f): vld(rn); vop(ArmEmit.fSqrt[d])
            default: return false
            }
            vput(rd, q); return true
        }
        switch opc {
        case 0x00, 0x01:  // REV64・REV32・REV16
            let c = opc == 1 ? 2 : (U ? 4 : 8)
            if opc == 1 && U { return false }
            let e = 1 << s
            if e >= c { return false }
            var idx = [Int](repeating: 0, count: 16)
            for k in 0..<16 {
                let base = k - k % c, w = k % c, el = w / e, bb = w % e
                idx[k] = base + (c / e - 1 - el) * e + bb
            }
            vld(rn); vld(rn); shuf(idx)
        case 0x02, 0x06:  // SADDLP・UADDLP・SADALP・UADALP
            if s > 1 { return false }
            if opc == 6 { vld(rd) }
            vld(rn)
            vop(s == 0 ? (U ? 0x7d : 0x7c) : (U ? 0x7f : 0x7e))
            if opc == 6 { vop(ArmEmit.addOp[s + 1]) }
        case 0x05:
            if s != 0 { return false }
            vld(rn); vop(U ? 0x4d : 0x62)
        case 0x07:  // SQABS・SQNEG
            if s > 1 { return false }
            if U { vzero(); vld(rn); vop(s == 0 ? 0x72 : 0x92) } else {
                vld(rn); vop(ArmEmit.absOp[s]); splatK(s, s == 0 ? 0x7f : 0x7fff); vop(ArmEmit.minUOp[s])
            }
        case 0x08, 0x09, 0x0a:
            if s == 3 && !q { return false }
            if opc == 0x0a && U { return false }
            vld(rn); vzero()
            if opc == 8 { vop(U ? ArmEmit.geSOp[s] : ArmEmit.gtSOp[s]) }
            else if opc == 9 { vop(U ? ArmEmit.leSOp[s] : ArmEmit.eqOp[s]) }
            else { vop(ArmEmit.ltSOp[s]) }
        case 0x0b:
            if s == 3 && !q { return false }
            vld(rn); vop(U ? ArmEmit.negOp[s] : ArmEmit.absOp[s])
        case 0x12:  // XTN・SQXTUN
            if s == 3 { return false }
            vld(rn)
            if U {
                if s == 2 { return false }
                set(VA); get(VA); get(VA); vop(s == 0 ? 0x66 : 0x86)
            } else { truncHalf(s, high: false) }
            narrowPut(rd, q); return true
        case 0x14:  // SQXTN・UQXTN
            if s > 1 { return false }
            vld(rn)
            if U { splatK(s + 1, s == 0 ? 0xff : 0xffff); vop(ArmEmit.minUOp[s + 1]) }
            set(VA); get(VA); get(VA)
            vop(s == 0 ? (U ? 0x66 : 0x65) : (U ? 0x86 : 0x85))
            narrowPut(rd, q); return true
        case 0x13:  // SHLL
            if !U || s == 3 { return false }
            vld(rn); vext(s, signed: false, high: q); i32(Int32(8 << s)); vop(ArmEmit.shlOp[s + 1])
            vput(rd, true); return true
        default: return false
        }
        vput(rd, q); return true
    }

    // MARK: 要素をまとめる
    mutating func across(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, U = (i >> 29) & 1 == 1, s = Int((i >> 22) & 3)
        let opc = (i >> 12) & 31, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        let n = (q ? 16 : 8) >> s
        switch opc {
        case 0x1b, 0x0a, 0x1a:
            if U && opc == 0x1b { return false }
            if s == 3 || (s == 2 && !q) { return false }
            var op = ArmEmit.addOp[s]
            if opc == 0x0a { op = U ? ArmEmit.maxUOp[s] : ArmEmit.maxSOp[s] }
            if opc == 0x1a { op = U ? ArmEmit.minUOp[s] : ArmEmit.minSOp[s] }
            vld(rn)
            reduce(s, n) { $0.vop(op) }
            lane0U64(s); setVlo(rd)
        case 0x03:  // SADDLV・UADDLV
            if s == 3 || (s == 2 && !q) { return false }
            vld(rn)
            if s < 2 {
                vop(s == 0 ? (U ? 0x7d : 0x7c) : (U ? 0x7f : 0x7e))
                let w = s + 1
                reduce(w, n / 2) { $0.vop(ArmEmit.addOp[w]) }
                lane0U64(w)
            } else {
                set(VA); get(VA); vext(2, signed: !U, high: false); get(VA); vext(2, signed: !U, high: true)
                vop(0xce); reduce(3, 2) { $0.vop(0xce) }
                lane0U64(3)
            }
            setVlo(rd)
        case 0x0f, 0x0c:  // FMAXV・FMINV・FMAXNMV・FMINNMV
            if !U || s & 1 == 1 || !q { return false }
            let mn = s >> 1 == 1
            vld(rn)
            if opc == 0x0f {
                reduce(2, 4) { $0.vop(mn ? 0xe8 : 0xe9) }
            } else {
                reduce(2, 4) { e in e.set(e.VB); e.set(e.VA); e.fnm(0, max: !mn) }
            }
            lane0U64(2); setVlo(rd)
        default: return false
        }
        return true
    }

    // MARK: 要素を移す
    mutating func copy(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, op = (i >> 29) & 1 == 1
        let imm5 = (i >> 16) & 31, imm4 = (i >> 11) & 15, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if imm5 & 15 == 0 { return false }
        let s = imm5.trailingZeroBitCount
        let idx = Int(imm5 >> UInt32(s + 1))
        let e = 1 << s
        if op {
            if !q { return false }
            let si = Int(imm4 >> UInt32(s))
            vld(rd); vld(rn)
            switch s {
            case 0: lane(0x16, si)
            case 1: lane(0x19, si)
            case 2: lane(0x1b, si)
            default: lane(0x1d, si)
            }
            lane(ArmEmit.replOp[s], idx)
            vput(rd, true); return true
        }
        switch imm4 {
        case 0:  // DUP（要素）
            if s == 3 && !q { return false }
            var ix = [Int](repeating: 0, count: 16)
            for k in 0..<16 { ix[k] = idx * e + k % e }
            vld(rn); vld(rn); shuf(ix); vput(rd, q)
        case 1:  // DUP（汎用）
            if s == 3 && !q { return false }
            x(rn); if s < 3 { b(0xa7) }
            vop(ArmEmit.splatOp[s]); vput(rd, q)
        case 3:  // INS（汎用）
            if !q { return false }
            vld(rd); x(rn); if s < 3 { b(0xa7) }
            lane(ArmEmit.replOp[s], idx); vput(rd, true)
        case 5:  // SMOV
            if s == 3 || (s == 2 && !q) { return false }
            vld(rn)
            switch s {
            case 0: lane(0x15, idx)
            case 1: lane(0x18, idx)
            default: lane(0x1b, idx)
            }
            b(q ? 0xac : 0xad)
            setX(rd)
        case 7:  // UMOV
            if (s == 3) != q { return false }
            vld(rn)
            switch s {
            case 0: lane(0x16, idx); b(0xad)
            case 1: lane(0x19, idx); b(0xad)
            case 2: lane(0x1b, idx); b(0xad)
            default: lane(0x1d, idx)
            }
            setX(rd)
        default: return false
        }
        return true
    }

    mutating func permute(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, s = Int((i >> 22) & 3)
        let rm = Int((i >> 16) & 31), opc = Int((i >> 12) & 7), rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if opc == 0 || opc == 4 { return false }
        if s == 3 && !q { return false }
        vld(rn); vld(rm); shuf(ArmEmit.permIdx(opc, s, q)); vput(rd, q)
        return true
    }

    mutating func ext(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1
        let rm = Int((i >> 16) & 31), imm = Int((i >> 11) & 15), rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if !q && imm >= 8 { return false }
        var idx = [Int](repeating: 0, count: 16)
        for k in 0..<16 {
            let p = k + imm
            if q { idx[k] = p } else { idx[k] = k >= 8 ? 0 : (p < 8 ? p : 16 + p - 8) }
        }
        vld(rn); vld(rm); shuf(idx); vput(rd, q)
        return true
    }

    mutating func table(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1
        let rm = Int((i >> 16) & 31), len = Int((i >> 13) & 3), tbx = (i >> 12) & 1 == 1, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        vld(rm); set(VA)
        for k in 0...len {
            vld(rn + k)
            get(VA); if k > 0 { i32(Int32(16 * k)); vop(0x0f); vop(0x71) }
            vop(0x0e)
            if k > 0 { vop(0x50) }
        }
        if tbx {
            vld(rd); get(VA); i32(Int32(16 * (len + 1) - 1)); vop(0x0f); vop(0x28); vop(0x4e); vop(0x50)
        }
        vput(rd, q)
        return true
    }

    // MARK: 定数
    static func expandImm(_ op: Bool, _ cmode: UInt32, _ imm8: UInt32) -> UInt64? {
        let v = UInt64(imm8)
        func rep32(_ x: UInt64) -> UInt64 { x | (x << 32) }
        func rep16(_ x: UInt64) -> UInt64 { x | (x << 16) | (x << 32) | (x << 48) }
        switch cmode >> 1 {
        case 0: return rep32(v)
        case 1: return rep32(v << 8)
        case 2: return rep32(v << 16)
        case 3: return rep32(v << 24)
        case 4: return rep16(v)
        case 5: return rep16(v << 8)
        case 6: return cmode & 1 == 0 ? rep32((v << 8) | 0xff) : rep32((v << 16) | 0xffff)
        default:
            if cmode & 1 == 0 {
                if !op { var r: UInt64 = 0; for k in 0..<8 { r |= v << UInt64(8 * k) }; return r }
                var r: UInt64 = 0
                for k in 0..<8 where (imm8 >> UInt32(k)) & 1 == 1 { r |= UInt64(0xff) << UInt64(8 * k) }
                return r
            }
            if !op { return rep32(Arm64.vfpExpand(imm8, 32)) }
            return Arm64.vfpExpand(imm8, 64)
        }
    }

    mutating func modImm(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, op = (i >> 29) & 1 == 1, cmode = (i >> 12) & 15, rd = Int(i & 31)
        if (i >> 11) & 1 == 1 { return false }
        let imm8 = ((i >> 16) & 7) << 5 | ((i >> 5) & 31)
        if op && cmode == 15 && !q { return false }
        guard let imm = ArmEmit.expandImm(op, cmode, imm8) else { return false }
        let shifted = (cmode < 8 && cmode & 1 == 1) || (cmode >= 8 && cmode < 12 && cmode & 1 == 1)
        let lo: UInt64, hi: UInt64
        if shifted {
            // ORR・BIC
            if op { vld(rd); vconst(~imm, ~imm); vop(0x4e) } else { vld(rd); vconst(imm, imm); vop(0x50) }
            vput(rd, q); return true
        }
        let inv = op && cmode < 14
        lo = inv ? ~imm : imm
        hi = q ? lo : 0
        vconst(lo, hi); vput(rd, true)
        return true
    }

    // MARK: 定数でずらす
    mutating func shiftImm(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, U = (i >> 29) & 1 == 1
        let immh = (i >> 19) & 15, immhb = Int((i >> 16) & 127), opc = (i >> 11) & 31
        let rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if immh == 0 { return false }
        let s = immh & 8 != 0 ? 3 : (immh & 4 != 0 ? 2 : (immh & 2 != 0 ? 1 : 0))
        let e = 8 << s
        let shr = 2 * e - immhb, shl = immhb - e
        let narrow = opc >= 0x10 && opc <= 0x13, long = opc == 0x14
        if (narrow || long) && s == 3 { return false }
        if !narrow && !long && s == 3 && !q { return false }
        switch opc {
        case 0x00, 0x02, 0x04, 0x06:
            // 0x02・0x06 は足し込む（SSRA・SRSRA）、0x04・0x06 は丸める
            let acc = opc & 2 != 0
            if acc { vld(rd) }
            vld(rn); shiftR(s, shr, signed: !U)
            if opc & 4 != 0 { vld(rn); i32(Int32(shr - 1)); vop(ArmEmit.shrUOp[s]); splatK(s, 1); vop(0x4e); vop(ArmEmit.addOp[s]) }
            if acc { vop(ArmEmit.addOp[s]) }
        case 0x08:  // SRI
            if !U { return false }
            let m: UInt64 = (e == 64 ? ~0 : (UInt64(1) << UInt64(e)) - 1)
            vld(rn); i32(Int32(shr)); vop(ArmEmit.shrUOp[s]); vld(rd)
            splatK(s, shr >= 64 ? 0 : m >> UInt64(shr)); vop(0x52)
        case 0x0a:  // SHL・SLI
            vld(rn); i32(Int32(shl)); vop(ArmEmit.shlOp[s])
            if U {
                let m: UInt64 = (e == 64 ? ~0 : (UInt64(1) << UInt64(e)) - 1)
                vld(rd); splatK(s, (m << UInt64(shl)) & m); vop(0x52)
            }
        case 0x0c, 0x0e:  // SQSHLU・SQSHL・UQSHL（8・16 ビット）
            if s > 1 { return false }
            if opc == 0x0c && !U { return false }
            let signedIn = !(opc == 0x0e && U)
            let unsignedOut = U
            vld(rn); set(VA)
            for high in [false, true] {
                get(VA); vext(s, signed: signedIn, high: high); i32(Int32(shl)); vop(ArmEmit.shlOp[s + 1])
            }
            vop(s == 0 ? (unsignedOut ? 0x66 : 0x65) : (unsignedOut ? 0x86 : 0x85))
        case 0x10, 0x11, 0x12, 0x13:  // 狭める
            // ここの s は狭めた先の大きさ。元は s + 1
            let w = s + 1
            let sat = opc >= 0x12 || U
            let round = opc & 1 == 1
            let signedIn = opc >= 0x12 ? !U : true
            vld(rn); set(VA)
            get(VA); shiftR(w, shr, signed: signedIn)
            if round { get(VA); i32(Int32(shr - 1)); vop(ArmEmit.shrUOp[w]); splatK(w, 1); vop(0x4e); vop(ArmEmit.addOp[w]) }
            if !sat { truncHalf(s, high: false) } else {
                if s == 2 { return false }
                let unsignedOut = opc < 0x12 ? true : U
                if opc >= 0x12 && U { splatK(w, s == 0 ? 0xff : 0xffff); vop(ArmEmit.minUOp[w]) }
                set(VB); get(VB); get(VB)
                vop(s == 0 ? (unsignedOut ? 0x66 : 0x65) : (unsignedOut ? 0x86 : 0x85))
            }
            narrowPut(rd, q); return true
        case 0x14:  // SSHLL・USHLL
            vld(rn); vext(s, signed: !U, high: q); i32(Int32(shl)); vop(ArmEmit.shlOp[s + 1])
            vput(rd, true); return true
        case 0x1c, 0x1f:  // 固定小数点（f32 だけ）
            if s != 2 { return false }
            let k = Float(sign: .plus, exponent: opc == 0x1c ? -shr : shr, significand: 1)
            vld(rn)
            if opc == 0x1c {
                vop(U ? 0xfb : 0xfa); b(0x43); for x in withUnsafeBytes(of: k.bitPattern.littleEndian, Array.init) { b(x) }; vop(0x13); vop(0xe6)
            } else {
                b(0x43); for x in withUnsafeBytes(of: k.bitPattern.littleEndian, Array.init) { b(x) }; vop(0x13); vop(0xe6); vop(U ? 0xf9 : 0xf8)
            }
        default: return false
        }
        vput(rd, q); return true
    }

    /// 積んだ v128 を右へ sh（1〜要素の幅）ずらす
    mutating func shiftR(_ s: Int, _ sh: Int, signed: Bool) {
        let e = 8 << s
        if sh >= e {
            if signed { i32(Int32(e - 1)); vop(ArmEmit.shrSOp[s]) } else { b(0x1a); vzero() }
            return
        }
        i32(Int32(sh)); vop(signed ? ArmEmit.shrSOp[s] : ArmEmit.shrUOp[s])
    }

    // MARK: 要素を掛ける
    mutating func byElem(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, U = (i >> 29) & 1 == 1, s = Int((i >> 22) & 3)
        let L = Int((i >> 21) & 1), M = Int((i >> 20) & 1), H = Int((i >> 11) & 1)
        let opc = (i >> 12) & 15, rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if (i >> 10) & 1 == 1 { return false }
        let fp = opc == 1 || opc == 5 || opc == 9
        var rm = Int((i >> 16) & 15), idx = 0, es = 0
        if fp {
            if s >> 1 == 0 { return false }
            let d = s & 1
            if d == 0 { idx = H << 1 | L } else { if L == 1 || !q { return false }; idx = H }
            rm |= M << 4; es = 2 + d
        } else {
            if s == 1 { idx = H << 2 | L << 1 | M } else if s == 2 { idx = H << 1 | L; rm |= M << 4 } else { return false }
            es = s
        }
        let e = 1 << es
        var ix = [Int](repeating: 0, count: 16)
        for k in 0..<16 { ix[k] = idx * e + k % e }
        vld(rm); vld(rm); shuf(ix); set(VB)
        if fp {
            let d = es - 2
            switch (U, opc) {
            case (false, 9): vld(rn); get(VB); vop(ArmEmit.fMul[d])
            case (false, 1), (false, 5):
                if d == 1 { return false }
                vld(rn); if opc == 5 { vop(0xe1) }; set(VA)
                vld(rd); set(VC)
                fma32()
            default: return false
            }
            vput(rd, q); return true
        }
        switch (U, opc) {
        case (true, 0), (true, 4):
            vld(rd); vld(rn); get(VB); vmul(s); vop(opc == 0 ? ArmEmit.addOp[s] : ArmEmit.subOp[s])
        case (false, 8):
            vld(rn); get(VB); vmul(s)
        case (_, 2), (_, 6):
            vld(rd); vld(rn); get(VB); vextmul(s, signed: !U, high: q); vop(opc == 2 ? ArmEmit.addOp[s + 1] : ArmEmit.subOp[s + 1])
            vput(rd, true); return true
        case (_, 0xa):
            vld(rn); get(VB); vextmul(s, signed: !U, high: q)
            vput(rd, true); return true
        case (false, 0xc), (false, 0xd):
            vld(rn); set(VA)
            if !qdmulh(s, rounding: opc == 0xd) { return false }
        default: return false
        }
        vput(rd, q); return true
    }

    // MARK: スカラーの AdvSIMD（よく出るものだけ）
    mutating func simdScalar(_ i: UInt32) -> Bool {
        let rn = Int((i >> 5) & 31), rd = Int(i & 31)
        if i & 0xffe0_fc00 == 0x5e00_0400 {   // DUP（要素 → スカラー）
            let imm5 = (i >> 16) & 31
            if imm5 & 15 == 0 { return false }
            let s = imm5.trailingZeroBitCount
            let idx = Int(imm5 >> UInt32(s + 1))
            vld(rn)
            switch s {
            case 0: lane(0x16, idx); b(0xad)
            case 1: lane(0x19, idx); b(0xad)
            case 2: lane(0x1b, idx); b(0xad)
            default: lane(0x1d, idx)
            }
            setVlo(rd); return true
        }
        if i & 0xffff_fc00 == 0x5ef1_b800 {   // ADDP d
            vlo(rn); vhi(rn); b(0x7c); setVlo(rd); return true
        }
        if i & 0xffbf_fc00 == 0x7e30_d800 {   // FADDP（スカラー）
            if (i >> 22) & 1 == 0 {
                fS(rn); vrAddr(); mem(0x2a, UInt32(16 * rn + 4)); b(0x92); setFS(rd)
            } else {
                fD(rn); vrAddr(); mem(0x2b, UInt32(16 * rn + 8)); b(0xa0); setFD(rd)
            }
            return true
        }
        // 64 ビットの三つ（ADD・SUB・CMEQ・CMGT など）
        if i & 0xdf20_0400 == 0x5e20_0400 && (i >> 22) & 3 == 3 {
            let U = (i >> 29) & 1 == 1, rm = Int((i >> 16) & 31), opc = (i >> 11) & 31
            switch (opc, U) {
            case (0x10, false): vlo(rn); vlo(rm); b(0x7c)
            case (0x10, true): vlo(rn); vlo(rm); b(0x7d)
            // 0 - (比べた結果 0/1) で全部 1 か 0 にする
            case (0x11, true): i64(0); vlo(rn); vlo(rm); b(0x51); b(0xad); b(0x7d)
            case (0x11, false): i64(0); vlo(rn); vlo(rm); b(0x83); i64(0); b(0x52); b(0xad); b(0x7d)
            case (0x06, false): i64(0); vlo(rn); vlo(rm); b(0x55); b(0xad); b(0x7d)
            case (0x06, true): i64(0); vlo(rn); vlo(rm); b(0x56); b(0xad); b(0x7d)
            case (0x07, false): i64(0); vlo(rn); vlo(rm); b(0x59); b(0xad); b(0x7d)
            case (0x07, true): i64(0); vlo(rn); vlo(rm); b(0x5a); b(0xad); b(0x7d)
            default: return false
            }
            setVlo(rd); return true
        }
        // 64 ビットを定数でずらす（SSHR・USHR・SSRA・USRA・SHL）
        if i & 0xdf80_0400 == 0x5f00_0400 && (i >> 22) & 1 == 1 {
            let U = (i >> 29) & 1 == 1, immhb = Int((i >> 16) & 127), opc = (i >> 11) & 31
            let shr = 128 - immhb, shl = immhb - 64
            switch opc {
            case 0x00, 0x02:
                if opc == 2 { vlo(rd) }
                vlo(rn)
                if shr >= 64 { if U { b(0x1a); i64(0) } else { i64(63); b(0x87) } } else { i64(Int64(shr)); b(U ? 0x88 : 0x87) }
                if opc == 2 { b(0x7c) }
            case 0x0a:
                if U { return false }
                vlo(rn); i64(Int64(shl)); b(0x86)
            default: return false
            }
            setVlo(rd); return true
        }
        // FMUL（スカラー、要素）
        if i & 0xff80_f400 == 0x5f80_9000 {
            let d = (i >> 22) & 1, L = (i >> 21) & 1, H = (i >> 11) & 1, rm = Int((i >> 16) & 31)
            if d == 0 {
                let idx = Int(H << 1 | L)
                fS(rn); vrAddr(); mem(0x2a, UInt32(16 * rm + 4 * idx)); b(0x94); setFS(rd)
            } else {
                if L == 1 { return false }
                fD(rn); vrAddr(); mem(0x2b, UInt32(16 * rm + 8 * Int(H))); b(0xa2); setFD(rd)
            }
            return true
        }
        // FCVTZS・FCVTZU・SCVTF・UCVTF（スカラー、同じ幅）
        switch i & 0xffff_fc00 {
        case 0x5ea1_b800: fS(rn); b(0xfc); u(0); b(0xad); setVlo(rd)
        case 0x7ea1_b800: fS(rn); b(0xfc); u(1); b(0xad); setVlo(rd)
        case 0x5ee1_b800: fD(rn); b(0xfc); u(6); setVlo(rd)
        case 0x7ee1_b800: fD(rn); b(0xfc); u(7); setVlo(rd)
        case 0x5e21_d800: vlo(rn); b(0xa7); b(0xb2); setFS(rd)
        case 0x7e21_d800: vlo(rn); b(0xa7); b(0xb3); setFS(rd)
        case 0x5e61_d800: vlo(rn); b(0xb9); setFD(rd)
        case 0x7e61_d800: vlo(rn); b(0xba); setFD(rd)
        default: return false
        }
        return true
    }

    // MARK: 読み書き（LD1〜LD4・ST1〜ST4）
    /// srcs の局所変数から、出力の 16 バイトそれぞれを (src, byte) で集めて積む
    mutating func gather(_ srcs: [UInt32], _ map: [(Int, Int)]) {
        if srcs.count <= 2 {
            get(srcs[0]); get(srcs.count == 2 ? srcs[1] : srcs[0])
            var idx = [Int](repeating: 0, count: 16)
            for k in 0..<16 { let (sI, bb) = map[k]; idx[k] = sI < 0 ? 0 : sI * 16 + bb }
            shuf(idx); return
        }
        let half = (srcs.count + 1) / 2
        let left = Array(srcs[0..<half]), right = Array(srcs[half...])
        var lm = [(Int, Int)](repeating: (-1, 0), count: 16), rmap = lm
        var idx = [Int](repeating: 0, count: 16)
        for k in 0..<16 {
            let (sI, bb) = map[k]
            if sI >= 0 && sI < half { lm[k] = (sI, bb); idx[k] = k }
            else if sI >= half { rmap[k] = (sI - half, bb); idx[k] = 16 + k }
        }
        gather(left, lm); set(VH)
        gather(right, rmap); set(VI)
        get(VH); get(VI); shuf(idx)
    }

    mutating func simdLS(_ i: UInt32) -> Bool {
        let q = (i >> 30) & 1 == 1, single = (i >> 24) & 1 == 1, post = (i >> 23) & 1 == 1, l = (i >> 22) & 1 == 1
        let rm = Int((i >> 16) & 31), rn = Int((i >> 5) & 31), rt = Int(i & 31)
        if !post && (i >> 16) & 31 != 0 { return false }
        var total = 0
        if !single {
            if (i >> 21) & 1 == 1 { return false }
            let opcode = (i >> 12) & 15, s = Int((i >> 10) & 3)
            var nregs = 0, selem = 0
            switch opcode {
            case 0x0: nregs = 4; selem = 4
            case 0x2: nregs = 4; selem = 1
            case 0x4: nregs = 3; selem = 3
            case 0x6: nregs = 3; selem = 1
            case 0x7: nregs = 1; selem = 1
            case 0x8: nregs = 2; selem = 2
            case 0xa: nregs = 2; selem = 1
            default: return false
            }
            if s == 3 && !q && selem > 1 { return false }
            let cb = q ? 16 : 8
            total = nregs * cb
            xs(rn); set(T3); xlate(total)
            if selem == 1 {
                for k in 0..<nregs {
                    if l { get(H); if q { vop(0x00) } else { vop(0x5d) }; u(0); u(UInt32(k * cb)); vput(rt + k, true) }
                    else { get(H); vld(rt + k); if q { vop(0x0b); u(0); u(UInt32(k * cb)) } else { vop(0x5b); u(0); u(UInt32(k * cb)); b(0) } }
                }
            } else {
                let e = 1 << s, n = selem
                let locs: [UInt32] = [VA, VB, VC, VD]
                if l {
                    for c in 0..<n { get(H); if q { vop(0x00) } else { vop(0x5d) }; u(0); u(UInt32(c * cb)); set(locs[c]) }
                    for r in 0..<n {
                        var map = [(Int, Int)](repeating: (-1, 0), count: 16)
                        for k in 0..<cb { let j = k / e, bb = k % e; let pos = (j * n + r) * e + bb; map[k] = (pos / cb, pos % cb) }
                        gather(Array(locs[0..<n]), map)
                        vput(rt + r, q)
                    }
                } else {
                    for r in 0..<n { vld(rt + r); set(locs[r]) }
                    for c in 0..<n {
                        var map = [(Int, Int)](repeating: (-1, 0), count: 16)
                        for p in 0..<cb { let pos = c * cb + p; let el = pos / e, bb = pos % e; let j = el / n, r = el % n; map[p] = (r, j * e + bb) }
                        gather(Array(locs[0..<n]), map); set(VE)
                        get(H); get(VE)
                        if q { vop(0x0b); u(0); u(UInt32(c * cb)) } else { vop(0x5b); u(0); u(UInt32(c * cb)); b(0) }
                    }
                }
            }
        } else {
            let R = Int((i >> 21) & 1), opcode = Int((i >> 13) & 7), S = Int((i >> 12) & 1), size = Int((i >> 10) & 3)
            let selem = ((opcode & 1) << 1 | R) + 1
            let scale = opcode >> 1
            let qi = q ? 1 : 0
            if scale == 3 {
                if !l || S == 1 { return false }
                let e = 1 << size
                total = selem * e
                xs(rn); set(T3); xlate(total)
                for r in 0..<selem { get(H); vop(UInt32(0x07 + size)); u(0); u(UInt32(r * e)); vput(rt + r, q) }
            } else {
                var s = 0, idx = 0
                switch scale {
                case 0: s = 0; idx = qi << 3 | S << 2 | size
                case 1: if size & 1 == 1 { return false }; s = 1; idx = qi << 2 | S << 1 | size >> 1
                default:
                    if size == 0 { s = 2; idx = qi << 1 | S } else if size == 1 && S == 0 { s = 3; idx = qi } else { return false }
                }
                let e = 1 << s
                total = selem * e
                xs(rn); set(T3); xlate(total)
                for r in 0..<selem {
                    get(H); vld(rt + r)
                    vop(UInt32((l ? 0x54 : 0x58) + s)); u(0); u(UInt32(r * e)); b(UInt8(idx))
                    if l { vput(rt + r, true) }
                }
            }
        }
        if post {
            xs(rn)
            if rm == 31 { i64(Int64(total)) } else { x(rm) }
            b(0x7c); setXS(rn)
        }
        return true
    }
}
