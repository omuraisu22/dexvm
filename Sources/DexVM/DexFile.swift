// DexFile.swift — classes.dex（Android アプリの本体）を読む
//
// DEX の形式: https://source.android.com/docs/core/runtime/dex-format
// ここでは「表」を読むだけ。実行は Interpreter.swift。

public struct DexError: Error, CustomStringConvertible {
    public let description: String
    init(_ s: String) { description = s }
}

/// メソッドの中身（code_item）
public final class DexCode {
    public let registersSize: Int
    public let insSize: Int
    public let outsSize: Int
    public let insns: [UInt16]
    public let tries: [DexTry]

    init(registersSize: Int, insSize: Int, outsSize: Int, insns: [UInt16], tries: [DexTry]) {
        self.registersSize = registersSize
        self.insSize = insSize
        self.outsSize = outsSize
        self.insns = insns
        self.tries = tries
    }
}

/// try ブロックと、そこで受け止める例外の一覧
public struct DexTry {
    public let start: Int      // 命令の位置（16 ビット単位）
    public let end: Int
    public let handlers: [(typeIdx: Int, addr: Int)]
    public let catchAll: Int?  // catch (Throwable) / finally
}

public struct DexMethodRef {
    public let classIdx: Int
    public let protoIdx: Int
    public let nameIdx: Int
}

public struct DexFieldRef {
    public let classIdx: Int
    public let typeIdx: Int
    public let nameIdx: Int
}

public struct DexProto {
    public let shortyIdx: Int
    public let returnTypeIdx: Int
    public let params: [Int]   // type の番号
}

public struct DexEncodedMethod {
    public let methodIdx: Int
    public let access: UInt32
    /// code_item の場所（0 = 中身なし）。中身は使う時に読む（全部を先に読むとメモリを大きく使うため）
    let codeOff: Int
    unowned let dex: DexFile
    public var code: DexCode? { codeOff == 0 ? nil : dex.parseCode(codeOff) }
}

public struct DexEncodedField {
    public let fieldIdx: Int
    public let access: UInt32
}

public final class DexClassDef {
    public let classIdx: Int
    public let access: UInt32
    public let superIdx: Int?
    public let interfaces: [Int]
    /// annotations_directory_item の場所（0 なら注釈なし）
    public var annotationsOff = 0
    // フィールド・メソッドの一覧と static の初期値は、初めて使う時に読む（クラスの多くは使われないので）
    unowned let dex: DexFile
    let classDataOff: Int, staticValuesOff: Int
    private var loaded = false
    private var sf: [DexEncodedField] = [], inf: [DexEncodedField] = []
    private var dm: [DexEncodedMethod] = [], vm: [DexEncodedMethod] = []
    private var sv: [DexValue] = []
    private func load() {
        if loaded { return }
        loaded = true
        if classDataOff != 0 { (sf, inf, dm, vm) = dex.parseClassData(classDataOff) }
        if staticValuesOff != 0 { var o = staticValuesOff; sv = dex.parseEncodedArray(&o) }
    }
    public var staticFields: [DexEncodedField] { load(); return sf }
    public var instanceFields: [DexEncodedField] { load(); return inf }
    public var directMethods: [DexEncodedMethod] { load(); return dm }
    public var virtualMethods: [DexEncodedMethod] { load(); return vm }
    public var staticValues: [DexValue] { load(); return sv }

    init(classIdx: Int, access: UInt32, superIdx: Int?, interfaces: [Int], dex: DexFile, classDataOff: Int, staticValuesOff: Int) {
        self.classIdx = classIdx
        self.access = access
        self.superIdx = superIdx
        self.interfaces = interfaces
        self.dex = dex
        self.classDataOff = classDataOff
        self.staticValuesOff = staticValuesOff
    }
}

/// dex の文字列の表（使う時に MUTF-8 を読んで、覚えておく）
public final class DexStringTable {
    unowned let dex: DexFile
    let offs: [UInt32]   // string_data_item の場所
    private var s: [String?]
    private var u: [[UInt16]?]
    public var count: Int { offs.count }
    init(_ dex: DexFile, _ offs: [UInt32]) {
        self.dex = dex; self.offs = offs
        s = [String?](repeating: nil, count: offs.count)
        u = [[UInt16]?](repeating: nil, count: offs.count)
    }
    func utf16(_ i: Int) -> [UInt16] {
        if let x = u[i] { return x }
        var o = Int(offs[i])
        let n = dex.uleb(&o)
        let x = dex.decodeMUTF8(&o, count: n)
        u[i] = x
        return x
    }
    public subscript(_ i: Int) -> String {
        if let x = s[i] { return x }
        var o = Int(offs[i])
        let n = dex.uleb(&o)
        // ASCII だけなら [UInt16] を作らずに文字列にする（ほとんどの名前はこれ）
        let x = dex.data.asciiString(o, n) ?? String(decoding: utf16(i), as: UTF16.self)
        s[i] = x
        return x
    }
}
/// Java が使う UTF-16 の形（[[UInt16]] と同じ書き方で引ける）
public struct DexUTF16Table {
    let t: DexStringTable
    public var count: Int { t.count }
    public subscript(_ i: Int) -> [UInt16] { t.utf16(i) }
}
/// 型の名前の表（文字列の番号を持つだけ）
public struct DexTypeTable {
    let t: DexStringTable
    let idx: [UInt32]
    public var count: Int { idx.count }
    public subscript(_ i: Int) -> String { t[Int(idx[i])] }
}
/// プロトタイプの記述子 "(II)V"（使う時に作って覚える）
public final class DexProtoDescs {
    unowned let dex: DexFile
    private var c: [String?]
    init(_ dex: DexFile, _ n: Int) { self.dex = dex; c = [String?](repeating: nil, count: n) }
    public var count: Int { c.count }
    public subscript(_ i: Int) -> String {
        if let x = c[i] { return x }
        let p = dex.protos[i]
        let x = "(" + p.params.map { dex.types[$0] }.joined() + ")" + dex.types[p.returnTypeIdx]
        c[i] = x
        return x
    }
}

/// static フィールドの初期値など（encoded_value）
public enum DexValue {
    case int(Int64)        // byte/short/char/int/long/boolean
    case float(UInt32)
    case double(UInt64)
    case string(Int)
    case type(Int)
    case null
    case other
}

public final class DexFile {
    /// 中身（全部持つ形か、使う所だけ読む形。DexBytes.swift）
    public let data: DexBytes
    public private(set) var strings: DexStringTable!
    public var stringsUTF16: DexUTF16Table { DexUTF16Table(t: strings) }
    public private(set) var types: DexTypeTable!
    public private(set) var protos: [DexProto] = []
    public private(set) var fields: [DexFieldRef] = []
    public private(set) var methods: [DexMethodRef] = []
    public private(set) var classDefs: [DexClassDef] = []
    /// プロトタイプの記述子 "(II)V" の作り置き
    public private(set) var protoDescriptors: DexProtoDescs!

    public convenience init(_ data: [UInt8]) throws {
        try self.init(bytes: DexBytes(data))
    }

    /// 使う所だけ読む形（大きな dex 用。size は dex の大きさ、fetch(場所, 長さ) は中身を返す）
    public convenience init(paged size: Int, fetch: @escaping (Int, Int) -> [UInt8]?) throws {
        try self.init(bytes: DexBytes(count: size, fetch: fetch))
    }

    init(bytes data: DexBytes) throws {
        self.data = data
        guard data.count >= 0x70, data[0] == 0x64, data[1] == 0x65, data[2] == 0x78, data[3] == 0x0a else {
            throw DexError("classes.dex ではありません（先頭が dex\\n でない）")
        }
        try parse()
    }

    // MARK: - 小さな読み取り

    @inline(__always) func u1(_ o: Int) -> UInt8 { data[o] }
    @inline(__always) func u2(_ o: Int) -> Int { data.u2(o) }
    @inline(__always) func u4(_ o: Int) -> Int { data.u4(o) }
    @inline(__always) func u4old(_ o: Int) -> Int {
        Int(data[o]) | Int(data[o + 1]) << 8 | Int(data[o + 2]) << 16 | Int(data[o + 3]) << 24
    }

    func uleb(_ o: inout Int) -> Int {
        var result = 0, shift = 0
        while true {
            let b = Int(data[o]); o += 1
            result |= (b & 0x7f) << shift
            if b & 0x80 == 0 { break }
            shift += 7
        }
        return result
    }

    func sleb(_ o: inout Int) -> Int {
        var result = 0, shift = 0, b = 0
        repeat {
            b = Int(data[o]); o += 1
            result |= (b & 0x7f) << shift
            shift += 7
        } while b & 0x80 != 0
        if shift < 64 && (b & 0x40) != 0 { result |= -1 << shift }
        return result
    }

    // MARK: - 全体を読む

    private func parse() throws {
        let stringIdsSize = u4(56), stringIdsOff = u4(60)
        let typeIdsSize = u4(64), typeIdsOff = u4(68)
        let protoIdsSize = u4(72), protoIdsOff = u4(76)
        let fieldIdsSize = u4(80), fieldIdsOff = u4(84)
        let methodIdsSize = u4(88), methodIdsOff = u4(92)
        let classDefsSize = u4(96), classDefsOff = u4(100)

        strings = DexStringTable(self, (0..<stringIdsSize).map { UInt32(truncatingIfNeeded: u4(stringIdsOff + $0 * 4)) })
        types = DexTypeTable(t: strings, idx: (0..<typeIdsSize).map { UInt32(truncatingIfNeeded: u4(typeIdsOff + $0 * 4)) })
        protos.reserveCapacity(protoIdsSize)
        for i in 0..<protoIdsSize {
            let b = protoIdsOff + i * 12
            let paramsOff = u4(b + 8)
            var params: [Int] = []
            if paramsOff != 0 {
                let n = u4(paramsOff)
                for j in 0..<n { params.append(u2(paramsOff + 4 + j * 2)) }
            }
            let p = DexProto(shortyIdx: u4(b), returnTypeIdx: u4(b + 4), params: params)
            protos.append(p)
        }
        protoDescriptors = DexProtoDescs(self, protoIdsSize)
        fields.reserveCapacity(fieldIdsSize); methods.reserveCapacity(methodIdsSize); classDefs.reserveCapacity(classDefsSize)
        for i in 0..<fieldIdsSize {
            let b = fieldIdsOff + i * 8
            fields.append(DexFieldRef(classIdx: u2(b), typeIdx: u2(b + 2), nameIdx: u4(b + 4)))
        }
        for i in 0..<methodIdsSize {
            let b = methodIdsOff + i * 8
            methods.append(DexMethodRef(classIdx: u2(b), protoIdx: u2(b + 2), nameIdx: u4(b + 4)))
        }
        for i in 0..<classDefsSize {
            let b = classDefsOff + i * 32
            let superRaw = u4(b + 8)
            let ifOff = u4(b + 12)
            var ifs: [Int] = []
            if ifOff != 0 {
                let n = u4(ifOff)
                for j in 0..<n { ifs.append(u2(ifOff + 4 + j * 2)) }
            }
            let cd = DexClassDef(classIdx: u4(b), access: UInt32(truncatingIfNeeded: u4(b + 4)),
                                 superIdx: UInt32(truncatingIfNeeded: superRaw) == 0xffff_ffff ? nil : superRaw, interfaces: ifs,
                                 dex: self, classDataOff: u4(b + 24), staticValuesOff: u4(b + 28))
            cd.annotationsOff = u4(b + 20)
            classDefs.append(cd)
        }
    }

    /// MUTF-8（Java の少し変わった UTF-8）→ UTF-16
    func decodeMUTF8(_ o: inout Int, count: Int) -> [UInt16] {
        var out: [UInt16] = []
        out.reserveCapacity(count)
        while out.count < count {
            let a = UInt16(data[o]); o += 1
            if a < 0x80 {
                out.append(a)
            } else if a & 0xe0 == 0xc0 {
                let b = UInt16(data[o]); o += 1
                out.append((a & 0x1f) << 6 | (b & 0x3f))
            } else {
                let b = UInt16(data[o]), c = UInt16(data[o + 1]); o += 2
                out.append((a & 0x0f) << 12 | (b & 0x3f) << 6 | (c & 0x3f))
            }
        }
        return out
    }

    func parseClassData(_ off: Int) -> ([DexEncodedField], [DexEncodedField], [DexEncodedMethod], [DexEncodedMethod]) {
        var o = off
        let sfn = uleb(&o), ifn = uleb(&o), dmn = uleb(&o), vmn = uleb(&o)
        var sf: [DexEncodedField] = [], inf: [DexEncodedField] = [], dm: [DexEncodedMethod] = [], vm: [DexEncodedMethod] = []
        sf.reserveCapacity(sfn); inf.reserveCapacity(ifn); dm.reserveCapacity(dmn); vm.reserveCapacity(vmn)
        var idx = 0
        for _ in 0..<sfn {
            idx += uleb(&o)
            sf.append(DexEncodedField(fieldIdx: idx, access: UInt32(uleb(&o))))
        }
        idx = 0
        for _ in 0..<ifn {
            idx += uleb(&o)
            inf.append(DexEncodedField(fieldIdx: idx, access: UInt32(uleb(&o))))
        }
        idx = 0
        for _ in 0..<dmn {
            idx += uleb(&o)
            let acc = UInt32(uleb(&o)), codeOff = uleb(&o)
            dm.append(DexEncodedMethod(methodIdx: idx, access: acc, codeOff: codeOff, dex: self))
        }
        idx = 0
        for _ in 0..<vmn {
            idx += uleb(&o)
            let acc = UInt32(uleb(&o)), codeOff = uleb(&o)
            vm.append(DexEncodedMethod(methodIdx: idx, access: acc, codeOff: codeOff, dex: self))
        }
        return (sf, inf, dm, vm)
    }

    func parseCode(_ off: Int) -> DexCode {
        let regs = u2(off), ins = u2(off + 2), outs = u2(off + 4), triesSize = u2(off + 6)
        let n = u4(off + 12)
        var insns = [UInt16](repeating: 0, count: n)
        for i in 0..<n { insns[i] = UInt16(u2(off + 16 + i * 2)) }
        var tries: [DexTry] = []
        if triesSize > 0 {
            var t = off + 16 + n * 2
            if n & 1 == 1 { t += 2 }
            let listOff = t + triesSize * 8
            for i in 0..<triesSize {
                let b = t + i * 8
                let start = u4(b), count = u2(b + 4), hOff = u2(b + 6)
                var o = listOff + hOff
                let size = sleb(&o)
                var hs: [(Int, Int)] = []
                for _ in 0..<abs(size) {
                    let ty = uleb(&o), addr = uleb(&o)
                    hs.append((ty, addr))
                }
                let all: Int? = size <= 0 ? uleb(&o) : nil
                tries.append(DexTry(start: start, end: start + count, handlers: hs.map { (typeIdx: $0.0, addr: $0.1) }, catchAll: all))
            }
        }
        return DexCode(registersSize: regs, insSize: ins, outsSize: outs, insns: insns, tries: tries)
    }

    func parseEncodedArray(_ o: inout Int) -> [DexValue] {
        let n = uleb(&o)
        var out: [DexValue] = []
        for _ in 0..<n { out.append(parseEncodedValue(&o)) }
        return out
    }

    private func parseEncodedValue(_ o: inout Int) -> DexValue {
        let h = Int(data[o]); o += 1
        let type = h & 0x1f, arg = h >> 5
        let size = arg + 1
        func readLE(signed: Bool) -> Int64 {
            var v: UInt64 = 0
            for i in 0..<size { v |= UInt64(data[o + i]) << (8 * UInt64(i)) }
            o += size
            if signed && size < 8 {
                let shift = UInt64(64 - size * 8)
                return Int64(bitPattern: v << shift) >> Int64(shift)
            }
            return Int64(bitPattern: v)
        }
        switch type {
        case 0x00, 0x02, 0x04, 0x06: return .int(readLE(signed: true))
        case 0x03: return .int(readLE(signed: false))
        case 0x10:
            let v = UInt64(bitPattern: readLE(signed: false)) << UInt64((4 - size) * 8)
            return .float(UInt32(truncatingIfNeeded: v))
        case 0x11:
            let v = UInt64(bitPattern: readLE(signed: false)) << UInt64((8 - size) * 8)
            return .double(v)
        case 0x17: return .string(Int(readLE(signed: false)))
        case 0x18: return .type(Int(readLE(signed: false)))
        case 0x1c:
            _ = parseEncodedArray(&o); return .other
        case 0x1d:
            _ = uleb(&o)
            let n = uleb(&o)
            for _ in 0..<n { _ = uleb(&o); _ = parseEncodedValue(&o) }
            return .other
        case 0x1e: return .null
        case 0x1f: return .int(Int64(arg))
        default:
            o += size
            return .other
        }
    }

    // MARK: - 便利

    public func methodName(_ idx: Int) -> String { strings[methods[idx].nameIdx] }
    public func methodClass(_ idx: Int) -> String { types[methods[idx].classIdx] }
    public func methodDesc(_ idx: Int) -> String { protoDescriptors[methods[idx].protoIdx] }
    public func shorty(_ idx: Int) -> String { strings[protos[methods[idx].protoIdx].shortyIdx] }
}
