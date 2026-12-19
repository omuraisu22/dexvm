// Apk.swift — APK（zip）を開く。展開（DEFLATE）も自前（Wasm には zlib が無いため）

public struct ApkError: Error, CustomStringConvertible {
    public let description: String
    init(_ s: String) { description = s }
}

public final class ApkFile {
    public let data: [UInt8]
    public struct Entry { let method: Int; let compSize: Int; let size: Int; let localOff: Int }
    public private(set) var entries: [String: Entry] = [:]

    /// 中身を全部は持たず、使う時に一部だけ読む形（大きな framework-res.apk 用。drawable などは開いた時に読む）
    let reader: ((Int, Int) -> [UInt8]?)?
    public private(set) var lazySize = 0

    public init(_ data: [UInt8]) throws {
        self.data = data
        reader = nil
        try readCentralDirectory()
    }

    /// size バイトのファイルを、reader(場所, 長さ) で少しずつ読む
    public init(size: Int, reader: @escaping (Int, Int) -> [UInt8]?) throws {
        data = []
        self.reader = reader
        lazySize = size
        let tl = min(size, 22 + 65536)
        guard tl >= 22, let tail = reader(size - tl, tl), tail.count == tl else { throw ApkError("zip の終わりが読めません") }
        func t2(_ o: Int) -> Int { Int(tail[o]) | Int(tail[o + 1]) << 8 }
        func t4(_ o: Int) -> Int { t2(o) | t2(o + 2) << 16 }
        var e = tl - 22
        while e >= 0 {
            if tail[e] == 0x50 && tail[e + 1] == 0x4b && tail[e + 2] == 5 && tail[e + 3] == 6 { break }
            e -= 1
        }
        guard e >= 0 else { throw ApkError("zip ではありません（APK が壊れている？）") }
        let count = t2(e + 10), cdSize = t4(e + 12), cdOff = t4(e + 16)
        guard cdOff + cdSize <= size, let cd = reader(cdOff, cdSize), cd.count == cdSize else { throw ApkError("zip の目次が読めません") }
        try parseCentralDirectory(cd, at: 0, count: count)
    }

    private func parseCentralDirectory(_ b: [UInt8], at start: Int, count: Int) throws {
        func b2(_ o: Int) -> Int { Int(b[o]) | Int(b[o + 1]) << 8 }
        func b4(_ o: Int) -> Int { b2(o) | b2(o + 2) << 16 }
        var o = start
        for _ in 0..<count {
            guard o + 46 <= b.count, b4(o) == 0x02014b50 else { throw ApkError("zip の目次が壊れています") }
            let method = b2(o + 10)
            let comp = b4(o + 20), size = b4(o + 24)
            let nlen = b2(o + 28), xlen = b2(o + 30), clen = b2(o + 32)
            let local = b4(o + 42)
            guard o + 46 + nlen <= b.count else { throw ApkError("zip の目次が壊れています") }
            let name = String(decoding: b[(o + 46)..<(o + 46 + nlen)], as: UTF8.self)
            entries[name] = Entry(method: method, compSize: comp, size: size, localOff: local)
            o += 46 + nlen + xlen + clen
        }
    }

    func u2(_ o: Int) -> Int { Int(data[o]) | Int(data[o + 1]) << 8 }
    func u4(_ o: Int) -> Int { Int(data[o]) | Int(data[o + 1]) << 8 | Int(data[o + 2]) << 16 | Int(data[o + 3]) << 24 }

    private func readCentralDirectory() throws {
        // 終わりの記録（End of central directory）を後ろから探す
        var e = data.count - 22
        let stop = max(0, data.count - 22 - 65536)
        while e >= stop {
            if data[e] == 0x50 && data[e + 1] == 0x4b && data[e + 2] == 5 && data[e + 3] == 6 { break }
            e -= 1
        }
        guard e >= stop else { throw ApkError("zip ではありません（APK が壊れている？）") }
        let count = u2(e + 10)
        var o = u4(e + 16)
        for _ in 0..<count {
            guard u4(o) == 0x02014b50 else { throw ApkError("zip の目次が壊れています") }
            let method = u2(o + 10)
            let comp = u4(o + 20), size = u4(o + 24)
            let nlen = u2(o + 28), xlen = u2(o + 30), clen = u2(o + 32)
            let local = u4(o + 42)
            let name = String(decoding: data[(o + 46)..<(o + 46 + nlen)], as: UTF8.self)
            entries[name] = Entry(method: method, compSize: comp, size: size, localOff: local)
            o += 46 + nlen + xlen + clen
        }
    }

    public var names: [String] { Array(entries.keys) }

    /// 圧縮なし（stored）で入っているものの、data の中の場所
    public func storedRange(_ name: String) -> Range<Int>? {
        guard reader == nil, let en = entries[name], en.method == 0 else { return nil }
        let l = en.localOff
        let start = l + 30 + u2(l + 26) + u2(l + 28)
        guard start + en.size <= data.count else { return nil }
        return start..<(start + en.size)
    }
    /// 一部ずつ読む形の時、圧縮なしの中身の場所（局所見出しを読む）
    public func storedRangeLazy(_ name: String) -> Range<Int>? {
        guard let rd = reader, let en = entries[name], en.method == 0 else { return nil }
        guard let h = rd(en.localOff, 30), h.count == 30 else { return nil }
        let start = en.localOff + 30 + (Int(h[26]) | Int(h[27]) << 8) + (Int(h[28]) | Int(h[29]) << 8)
        guard start + en.size <= lazySize else { return nil }
        return start..<(start + en.size)
    }
    public func read(_ name: String) throws -> [UInt8]? {
        guard let en = entries[name] else { return nil }
        let raw: [UInt8]
        if let rd = reader {
            guard let h = rd(en.localOff, 30), h.count == 30 else { throw ApkError("\(name): 読めません") }
            let start = en.localOff + 30 + (Int(h[26]) | Int(h[27]) << 8) + (Int(h[28]) | Int(h[29]) << 8)
            if en.compSize == 0 { raw = [] }
            else {
                guard start + en.compSize <= lazySize, let b = rd(start, en.compSize), b.count == en.compSize else { throw ApkError("\(name): 読めません") }
                raw = b
            }
        } else {
            let l = en.localOff
            let start = l + 30 + u2(l + 26) + u2(l + 28)
            raw = Array(data[start..<(start + en.compSize)])
        }
        switch en.method {
        case 0: return raw
        case 8: return try Inflater.inflate(raw, expected: en.size)
        default: throw ApkError("\(name): 未対応の圧縮 \(en.method)")
        }
    }
}

/// DEFLATE（RFC 1951）の展開
enum Inflater {
    struct Huffman {
        var counts = [Int](repeating: 0, count: 16)
        var symbols: [Int] = []
        init(_ lengths: [Int]) {
            for l in lengths { counts[l] += 1 }
            counts[0] = 0
            var offs = [Int](repeating: 0, count: 16)
            for i in 1..<16 { offs[i] = offs[i - 1] + counts[i - 1] }
            symbols = [Int](repeating: 0, count: lengths.count)
            for (s, l) in lengths.enumerated() where l != 0 {
                symbols[offs[l]] = s; offs[l] += 1
            }
        }
    }

    static let lenBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    static let lenExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    static let distBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073,
                           4097, 6145, 8193, 12289, 16385, 24577]
    static let distExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

    static func inflate(_ src: [UInt8], expected: Int) throws -> [UInt8] {
        do { return try inflateCore(src, from: 0, expected: expected).out }
        catch is InflateTruncated { throw ApkError("圧縮データが途中で終わっています") }
    }
    /// 圧縮データが途中で終わった（続きが来れば解ける）
    struct InflateTruncated: Error {}
    /// DEFLATE を解く。out = 中身、used = 使ったバイト数（from から数える。最後のブロックの残りのビットは使ったことにする）
    static func inflateCore(_ src: [UInt8], from start: Int, expected: Int) throws -> (out: [UInt8], used: Int) {
        var out: [UInt8] = []
        out.reserveCapacity(expected)
        var pos = start, bitBuf = 0, bitCnt = 0

        func bits(_ n: Int) throws -> Int {
            while bitCnt < n {
                guard pos < src.count else { throw InflateTruncated() }
                bitBuf |= Int(src[pos]) << bitCnt; pos += 1; bitCnt += 8
            }
            let v = bitBuf & ((1 << n) - 1)
            bitBuf >>= n; bitCnt -= n
            return v
        }
        func decode(_ h: Huffman) throws -> Int {
            var code = 0, first = 0, index = 0
            for len in 1..<16 {
                code |= try bits(1)
                let count = h.counts[len]
                if code - count < first { return h.symbols[index + (code - first)] }
                index += count; first += count
                first <<= 1; code <<= 1
            }
            throw ApkError("圧縮データが壊れています")
        }

        var fixedLit: Huffman?
        var fixedDist: Huffman?
        while true {
            let last = try bits(1)
            let type = try bits(2)
            if type == 0 {
                bitBuf = 0; bitCnt = 0
                guard pos + 4 <= src.count else { throw InflateTruncated() }
                let len = Int(src[pos]) | Int(src[pos + 1]) << 8
                pos += 4
                guard pos + len <= src.count else { throw InflateTruncated() }
                out += src[pos..<(pos + len)]
                pos += len
            } else {
                var lit: Huffman, dist: Huffman
                if type == 1 {
                    if fixedLit == nil {
                        var l = [Int](repeating: 8, count: 288)
                        for i in 144..<256 { l[i] = 9 }
                        for i in 256..<280 { l[i] = 7 }
                        fixedLit = Huffman(l)
                        fixedDist = Huffman([Int](repeating: 5, count: 30))
                    }
                    lit = fixedLit!; dist = fixedDist!
                } else if type == 2 {
                    let hlit = try bits(5) + 257, hdist = try bits(5) + 1, hclen = try bits(4) + 4
                    let order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
                    var cl = [Int](repeating: 0, count: 19)
                    for i in 0..<hclen { cl[order[i]] = try bits(3) }
                    let clh = Huffman(cl)
                    var lengths: [Int] = []
                    while lengths.count < hlit + hdist {
                        let sym = try decode(clh)
                        if sym < 16 { lengths.append(sym) }
                        else if sym == 16 {
                            guard let prev = lengths.last else { throw ApkError("圧縮データが壊れています") }
                            for _ in 0..<(3 + (try bits(2))) { lengths.append(prev) }
                        } else if sym == 17 {
                            for _ in 0..<(3 + (try bits(3))) { lengths.append(0) }
                        } else {
                            for _ in 0..<(11 + (try bits(7))) { lengths.append(0) }
                        }
                    }
                    lit = Huffman(Array(lengths[0..<hlit]))
                    dist = Huffman(Array(lengths[hlit..<(hlit + hdist)]))
                } else {
                    throw ApkError("圧縮データが壊れています（種類 3）")
                }
                while true {
                    let sym = try decode(lit)
                    if sym < 256 { out.append(UInt8(sym)); continue }
                    if sym == 256 { break }
                    let li = sym - 257
                    guard li < 29 else { throw ApkError("圧縮データが壊れています") }
                    let len = lenBase[li] + (try bits(lenExtra[li]))
                    let di = try decode(dist)
                    guard di < 30 else { throw ApkError("圧縮データが壊れています") }
                    let d = distBase[di] + (try bits(distExtra[di]))
                    guard d <= out.count else { throw ApkError("圧縮データが壊れています（距離）") }
                    let s = out.count - d
                    for k in 0..<len { out.append(out[s + k]) }
                }
            }
            if last == 1 { break }
        }
        return (out, pos - bitCnt / 8 - start)
    }
}

extension VM {
    /// ライブラリ（classes.dex か、dex の入った .jar/.apk）を読み込む。読み込んだ dex の数を返す
    @discardableResult
    public func addLibrary(_ bytes: [UInt8]) throws -> Int {
        if bytes.count >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4b {   // "PK" = zip
            let z = try ApkFile(bytes)
            var n = 1
            while let d = try z.read(n == 1 ? "classes.dex" : "classes\(n).dex") {
                addDex(try DexFile(d))
                n += 1
            }
            return n - 1
        }
        addDex(try DexFile(bytes))
        return 1
    }

    /// ライブラリを、全部は読まずに読み込む（size バイトのファイルを reader(場所, 長さ) で読む）。
    /// 圧縮なしで入っている大きな dex は、使う所だけ読む形にする（DexBytes.swift）。小さいものや圧縮されたものは全部読む。
    /// 読み込んだ dex の数を返す
    @discardableResult
    public func addLibraryRanged(size: Int, reader: @escaping (Int, Int) -> [UInt8]?) throws -> Int {
        guard size >= 4, let head = reader(0, 4), head.count == 4 else { throw ApkError("ライブラリの先頭が読めません") }
        if !(head[0] == 0x50 && head[1] == 0x4b) {
            if size >= DexBytes.pagedMin {
                addDex(try DexFile(paged: size, fetch: reader))
            } else {
                guard let all = reader(0, size), all.count == size else { throw ApkError("ライブラリが読めません") }
                addDex(try DexFile(all))
            }
            return 1
        }
        let z = try ApkFile(size: size, reader: reader)
        var n = 1
        while true {
            let name = n == 1 ? "classes.dex" : "classes\(n).dex"
            if let r = z.storedRangeLazy(name), r.count >= DexBytes.pagedMin {
                let base = r.lowerBound
                addDex(try DexFile(paged: r.count, fetch: { reader(base + $0, $1) }))
            } else if let d = try z.read(name) {
                addDex(try DexFile(d))
            } else { break }
            n += 1
        }
        return n - 1
    }
}
