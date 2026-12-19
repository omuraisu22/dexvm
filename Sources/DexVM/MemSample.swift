// MemSample.swift — 生きている 256B〜1MB の塊を少しずつ覚えておき（memstats.c）、
// 先頭の型の印（Swift の物ならクラス・配列の中身の型）で数を分けて [mem] の行に出す。
// 印を読むだけで、知らない印の先は見ない（wasm のメモリは読んでも落ちない）。
import CThreads

enum MemSample {
    nonisolated(unsafe) static var names: [UInt: String] = [:]

    static func meta(_ c: AnyClass) -> UInt { UInt(bitPattern: unsafeBitCast(c, to: Int.self)) }
    /// 配列の中身の型の印（中身の入れ物は Swift の物で、先頭が型の印）
    static func arrMeta<T>(_ t: T.Type) -> UInt {
        var a = [T](); a.reserveCapacity(4)
        return withExtendedLifetime(a) { unsafeBitCast(a, to: UnsafeRawPointer.self).load(as: UInt.self) }
    }
    static func dictMeta<K: Hashable, V>(_ k: K.Type, _ v: V.Type) -> UInt {
        var d = [K: V](); d.reserveCapacity(4)
        return withExtendedLifetime(d) { unsafeBitCast(d, to: UnsafeRawPointer.self).load(as: UInt.self) }
    }
    static func setMeta<K: Hashable>(_ k: K.Type) -> UInt {
        var d = Set<K>(); d.reserveCapacity(4)
        return withExtendedLifetime(d) { unsafeBitCast(d, to: UnsafeRawPointer.self).load(as: UInt.self) }
    }
    static func setup() {
        guard names.isEmpty else { return }
        let classes: [(AnyClass, String)] = [
            (VMObject.self, "VMObject"), (VMString.self, "VMString"), (VMArray.self, "VMArray"), (VMStringBuilder.self, "VMStringBuilder"),
            (VMClass.self, "VMClass"), (VMMethod.self, "VMMethod"), (VMField.self, "VMField"), (VMClassObject.self, "VMClassObject"),
            (PrimArray.self, "PrimArray"), (JThread.self, "JThread"), (VMMonitor.self, "VMMonitor"), (SSock.self, "SSock"),
            (DexFile.self, "DexFile"), (DexCode.self, "DexCode"), (DexClassDef.self, "DexClassDef"), (SBitmap.self, "SBitmap"),
            (SCanvas.self, "SCanvas"), (SPaint.self, "SPaint"), (SkPath.self, "SkPath"), (RNode.self, "RNode"), (SRegion.self, "SRegion"),
            (FWXmlTree.self, "FWXmlTree"), (FWXmlParser.self, "FWXmlParser"), (FWTheme.self, "FWTheme"), (SMeasured.self, "SMeasured"),
            (SLineResult.self, "SLineResult"), (SMotion.self, "SMotion"), (ParcelData.self, "ParcelData"), (SLayer.self, "SLayer"),
            (VMMatcher.self, "VMMatcher"), (VMPattern.self, "VMPattern"), (Regex.self, "Regex"), (SWindow.self, "SWindow"),
        ]
        for (c, n) in classes { names[meta(c)] = n }
        let arrs: [(UInt, String)] = [
            (arrMeta(Int64.self), "[Int64]"), (arrMeta(UInt8.self), "[UInt8]"), (arrMeta(UInt16.self), "[UInt16]"), (arrMeta(Int32.self), "[Int32]"),
            (arrMeta(UInt32.self), "[UInt32]"), (arrMeta(Int.self), "[Int]"), (arrMeta(Double.self), "[Double]"), (arrMeta(Float.self), "[Float]"),
            (arrMeta(VMObject?.self), "[VMObject?]"), (arrMeta(VMObject.self), "[VMObject]"), (arrMeta(String.self), "[String]"),
            (arrMeta(VMMethod.self), "[VMMethod]"), (arrMeta(VMMethod?.self), "[VMMethod?]"), (arrMeta(VMField.self), "[VMField]"),
            (arrMeta(VMClass.self), "[VMClass]"), (arrMeta(VMClass?.self), "[VMClass?]"), (arrMeta(Character.self), "[Character]"),
            (arrMeta(UInt64.self), "[UInt64]"), (arrMeta(Int16.self), "[Int16]"), (arrMeta(Bool.self), "[Bool]"), (arrMeta(Int8.self), "[Int8]"),
            (arrMeta([UInt8].self), "[[UInt8]]"), (arrMeta([Int64].self), "[[Int64]]"), (arrMeta(UnsafeMutableRawPointer?.self), "[ptr?]"),
            (arrMeta(AnyObject.self), "[AnyObject]"), (arrMeta(Any.self), "[Any]"), (arrMeta(JThread.self), "[JThread]"),
            (dictMeta(String.self, VMMethod.self), "[String:VMMethod]"), (dictMeta(String.self, VMField.self), "[String:VMField]"),
            (dictMeta(String.self, VMClass.self), "[String:VMClass]"), (dictMeta(String.self, Int.self), "[String:Int]"),
            (dictMeta(String.self, String.self), "[String:String]"), (dictMeta(Int.self, Int.self), "[Int:Int]"),
            (dictMeta(Int64.self, AnyObject.self), "[Int64:AnyObject]"), (dictMeta(Int32.self, Int32.self), "[Int32:Int32]"),
            (dictMeta(String.self, NativeFn.self), "[String:NativeFn]"), (dictMeta(Int.self, VMMethod.self), "[Int:VMMethod]"),
            (dictMeta(String.self, VMObject.self), "[String:VMObject]"), (dictMeta(Int.self, String.self), "[Int:String]"),
            (dictMeta(UInt32.self, Int.self), "[UInt32:Int]"), (dictMeta(Int32.self, Int.self), "[Int32:Int]"),
            (setMeta(String.self), "Set<String>"), (setMeta(Int.self), "Set<Int>"), (setMeta(UnsafeRawPointer.self), "Set<ptr>"),
        ]
        for (m, n) in arrs where names[m] == nil { names[m] = n }
    }

    /// 4MB 以上の塊の上位 n 個が何か（型の印か、中身の先頭）
    static func bigLine(top: Int) -> String {
        setup()
        var ptrs = [UInt](repeating: 0, count: 256), sizes = [Int64](repeating: 0, count: 256)
        let n = Int(ptrs.withUnsafeMutableBufferPointer { pp in sizes.withUnsafeMutableBufferPointer { sp in
            dexvm_malloc_bigp(pp.baseAddress!, sp.baseAddress!, 256) } })
        let idx = (0..<n).filter { sizes[$0] >= 4 << 20 }.sorted { sizes[$0] > sizes[$1] }.prefix(top)
        return idx.compactMap { i -> String? in
            guard let p = UnsafeRawPointer(bitPattern: ptrs[i]) else { return nil }
            let m = p.load(as: UInt.self)
            let sz = "\(sizes[i] >> 20).\(((sizes[i] & 0xfffff) * 10) >> 20)"
            if let nm = names[m] {
                let cnt = p.load(fromByteOffset: 2 * MemoryLayout<UInt>.size, as: UInt.self)
                return "\(sz) \(nm)（数 \(cnt)）"
            }
            let w = (1...3).map { String(p.load(fromByteOffset: $0 * MemoryLayout<UInt>.size, as: UInt.self), radix: 16) }.joined(separator: ",")
            var t = ""
            for k in 0..<40 { let b = p.load(fromByteOffset: k, as: UInt8.self); t.append(b >= 0x20 && b < 0x7f ? Character(Unicode.Scalar(b)) : ".") }
            return "\(sz) ?\(String(m, radix: 16))(\(w) \(t))"
        }.joined(separator: "・")
    }

    /// 大きさが lo 以上 hi 未満の、覚えておいた塊を型の印で分けて、多い順に top 個
    static func line(lo: Int64, hi: Int64, top: Int) -> String {
        setup()
        let max = 65536
        var ptrs = [UInt](repeating: 0, count: max), sizes = [Int64](repeating: 0, count: max)
        let n = Int(ptrs.withUnsafeMutableBufferPointer { pp in sizes.withUnsafeMutableBufferPointer { sp in
            dexvm_malloc_samples(pp.baseAddress!, sp.baseAddress!, Int32(max), lo, hi) } })
        guard n > 0 else { return "" }
        var groups: [UInt: (Int, Int64, UInt)] = [:]
        for i in 0..<n {
            guard let p = UnsafeRawPointer(bitPattern: ptrs[i]) else { continue }
            let m = p.load(as: UInt.self)
            let g = groups[m] ?? (0, 0, ptrs[i])
            groups[m] = (g.0 + 1, g.1 + sizes[i], g.2)
        }
        let s = groups.sorted { $0.value.1 > $1.value.1 }.prefix(top)
        return s.map { (m, g) -> String in
            var name = names[m] ?? "?\(String(m, radix: 16))"
            if names[m] == nil, let p = UnsafeRawPointer(bitPattern: g.2) {
                // 知らない印: 中身の先の方を見せる（文字なら読める）
                let w = (1...3).map { String(p.load(fromByteOffset: $0 * MemoryLayout<UInt>.size, as: UInt.self), radix: 16) }.joined(separator: ",")
                var t = ""
                for k in 8..<56 { let b = p.load(fromByteOffset: k, as: UInt8.self); t.append(b >= 0x20 && b < 0x7f ? Character(Unicode.Scalar(b)) : ".") }
                name += "(\(w) \(t))"
            }
            return "\(name) \(g.0 * 4) 個くらい \((g.1 * 4) >> 20) MB"
        }.joined(separator: "・")
    }
}
