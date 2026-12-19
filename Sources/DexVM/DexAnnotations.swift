// DexAnnotations.swift — dex の注釈（annotation）を読む（本物では ART の dex_file_annotations.cc）
// 注釈の置き場所: クラスごとの annotations_directory_item（クラス・フィールド・メソッド・引数）→ annotation_set → annotation_item

/// 注釈の値（encoded_value をそのまま）
public indirect enum DexAnnValue {
    case byte(Int64), short(Int64), char(Int64), int(Int64), long(Int64), boolean(Bool)
    case float(UInt32), double(UInt64)
    case string(Int), type(Int), field(Int), method(Int), enumField(Int), methodType(Int), methodHandle(Int)
    case array([DexAnnValue])
    case annotation(DexAnnotation)
    case null
}

public struct DexAnnotation {
    public static let build: UInt8 = 0, runtime: UInt8 = 1, system: UInt8 = 2
    public let visibility: UInt8
    public let typeIdx: Int
    public let elements: [(name: Int, value: DexAnnValue)]
}

public final class DexAnnotationsDir {
    public var classSet: [DexAnnotation] = []
    public var fields: [Int: [DexAnnotation]] = [:]       // field_idx →
    public var methods: [Int: [DexAnnotation]] = [:]      // method_idx →
    public var params: [Int: [[DexAnnotation]]] = [:]     // method_idx → 引数ごと
}

nonisolated(unsafe) private var annDirCache: [ObjectIdentifier: [Int: DexAnnotationsDir]] = [:]

extension DexFile {
    /// クラス定義の注釈の一覧（無ければ nil）。一度読んだら覚えておく
    public func annotations(_ cd: DexClassDef) -> DexAnnotationsDir? {
        let off = cd.annotationsOff
        guard off != 0 else { return nil }
        if let d = annDirCache[ObjectIdentifier(self)]?[off] { return d }
        let d = DexAnnotationsDir()
        d.classSet = annotationSet(u4(off))
        let nf = u4(off + 4), nm = u4(off + 8), np = u4(off + 12)
        var o = off + 16
        for _ in 0..<nf { d.fields[u4(o)] = annotationSet(u4(o + 4)); o += 8 }
        for _ in 0..<nm { d.methods[u4(o)] = annotationSet(u4(o + 4)); o += 8 }
        for _ in 0..<np {
            let mi = u4(o), lo = u4(o + 4); o += 8
            var list: [[DexAnnotation]] = []
            if lo != 0 { let n = u4(lo); for j in 0..<n { list.append(annotationSet(u4(lo + 4 + j * 4))) } }
            d.params[mi] = list
        }
        annDirCache[ObjectIdentifier(self), default: [:]][off] = d
        return d
    }

    func annotationSet(_ off: Int) -> [DexAnnotation] {
        guard off != 0 else { return [] }
        let n = u4(off)
        var out: [DexAnnotation] = []
        for i in 0..<n {
            var o = u4(off + 4 + i * 4)
            let vis = data[o]; o += 1
            out.append(encodedAnnotation(&o, visibility: vis))
        }
        return out
    }

    func encodedAnnotation(_ o: inout Int, visibility: UInt8) -> DexAnnotation {
        let t = uleb(&o), n = uleb(&o)
        var els: [(name: Int, value: DexAnnValue)] = []
        for _ in 0..<n { let nm = uleb(&o); els.append((nm, annValue(&o))) }
        return DexAnnotation(visibility: visibility, typeIdx: t, elements: els)
    }

    func annValue(_ o: inout Int) -> DexAnnValue {
        let h = Int(data[o]); o += 1
        let type = h & 0x1f, arg = h >> 5, size = arg + 1
        func le(signed: Bool) -> Int64 {
            var v: UInt64 = 0
            for i in 0..<size { v |= UInt64(data[o + i]) << (8 * UInt64(i)) }
            o += size
            if signed && size < 8 { let sh = UInt64(64 - size * 8); return Int64(bitPattern: v << sh) >> Int64(sh) }
            return Int64(bitPattern: v)
        }
        switch type {
        case 0x00: return .byte(le(signed: true))
        case 0x02: return .short(le(signed: true))
        case 0x03: return .char(le(signed: false))
        case 0x04: return .int(le(signed: true))
        case 0x06: return .long(le(signed: true))
        case 0x10: return .float(UInt32(truncatingIfNeeded: UInt64(bitPattern: le(signed: false)) << UInt64((4 - size) * 8)))
        case 0x11: return .double(UInt64(bitPattern: le(signed: false)) << UInt64((8 - size) * 8))
        case 0x15: return .methodType(Int(le(signed: false)))
        case 0x16: return .methodHandle(Int(le(signed: false)))
        case 0x17: return .string(Int(le(signed: false)))
        case 0x18: return .type(Int(le(signed: false)))
        case 0x19: return .field(Int(le(signed: false)))
        case 0x1a: return .method(Int(le(signed: false)))
        case 0x1b: return .enumField(Int(le(signed: false)))
        case 0x1c:
            let n = uleb(&o); var a: [DexAnnValue] = []
            for _ in 0..<n { a.append(annValue(&o)) }
            return .array(a)
        case 0x1d: return .annotation(encodedAnnotation(&o, visibility: DexAnnotation.runtime))
        case 0x1e: return .null
        case 0x1f: return .boolean(arg != 0)
        default: o += size; return .null
        }
    }
}
