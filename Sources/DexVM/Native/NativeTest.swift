// NativeTest.swift — パソコンでの試し（dexrun --armtest lib.so 関数名）
#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif
extension VM {
    public func armTest(_ bytes: [UInt8], name: String, fn: String) -> String {
        let rt = NativeRuntime(vm: self)
        do {
            guard let im = try rt.loadLibrary(name, bytes: bytes), let f = im.exports[fn] else { return "関数がありません: \(fn)" }
            let r = try rt.call(f)
            let c = rt.cpu()
            return "戻り値 \(Int64(bitPattern: r.x0))（命令 \(c.steps) 個）"
        } catch { return "止まりました: \(error)" }
    }

    /// 試験用: ネイティブの JIT がこの命令を wasm に変えられるか
    public static func armJitSupported(_ i: UInt32) -> Bool { ArmRegionBuilder.supported(i) }
    /// ページが取り込み e.h を渡せる（step63。dexwasm の dv_jit_helper）
    public static func armJitHelper(_ on: Bool) { ArmJit.helperOK = on }
    /// JIT の wasm の中から 1 命令を解釈に頼む（dexwasm の dv_arm_vec）
    public static func armJitVec(_ scr: UnsafeMutableRawPointer, _ insn: UInt32) -> Int32 { ArmJit.vecHelper(scr, insn) }
    /// 試験用（step63）: 0 = wasm に直す・1 = 領域の中で解釈に頼む・2 = 出て解釈する・3 = 命令ではない（解釈も無いと言う）
    public static func armJitCover(_ i: UInt32) -> Int {
        let was = ArmJit.helperOK
        defer { ArmJit.helperOK = was }
        ArmJit.helperOK = false
        if ArmRegionBuilder.supported(i) { return 0 }
        let c = Arm64(mem: GuestMem())
        let valid: Bool
        do { try c.simdFP(i); valid = true } catch { valid = false }
        if !valid { return 3 }
        return ArmJit.helperShape(i) ? 1 : 2
    }

    /// 試験用: .so の名前が prefix で始まる関数ごとに、ネイティブの JIT が書く wasm を dir に出す（node で確かめる）
    public func armJitDump(_ bytes: [UInt8], name: String, dir: String, prefix: String) -> String {
        let rt = NativeRuntime(vm: self)
        do {
            guard let im = try rt.loadLibrary(name, bytes: bytes) else { return "読めません" }
            var n = 0, none = 0
            for (fn, addr) in im.exports where fn.hasPrefix(prefix) {
                var b = ArmRegionBuilder(mem: rt.mem, entry: addr)
                guard let w = b.build() else { none += 1; continue }
                #if !os(WASI)
                // wasm 版では書かない（fopen が余計な wasi の取り込みを増やすため）
                let path = dir + "/" + fn + ".wasm"
                guard let fp = fopen(path, "wb") else { continue }
                _ = w.withUnsafeBytes { fwrite($0.baseAddress, 1, w.count, fp) }
                fclose(fp)
                #endif
                n += 1
            }
            return "書いた \(n)・作れない \(none)"
        } catch { return "止まりました: \(error)" }
    }
}
