// RealZip.swift — java.util.zip.Inflater の native（本物では zlib）。jar の中のファイル（security.properties など）や gzip を読むのに要る。
// DexVM の DEFLATE（Apk.swift の Inflater.inflateCore）は途中から続けられないので、入ってきた分をためておき、
// 最後まで解けたら中身を少しずつ渡す（まだ足りなければ「全部使った・出力 0」で続きを待つ）。

final class SInflater {
    let nowrap: Bool
    var input: [UInt8] = []        // ためた入力（まだ解けていない）
    var output: [UInt8]? = nil     // 解けた中身
    var outPos = 0
    var adler: UInt32 = 1
    init(_ nowrap: Bool) { self.nowrap = nowrap }
    func reset() { input = []; output = nil; outPos = 0; adler = 1 }

    /// ためた入力を解いてみる。解けたら、この回の入力のうち使ったバイト数（足りなければ nil）
    func tryDecode(newBytes: Int) throws -> Int? {
        let head = nowrap ? 0 : 2
        guard input.count >= head else { return nil }
        if !nowrap {
            let cmf = input[0], flg = input[1]
            guard cmf & 0x0f == 8, (UInt16(cmf) << 8 | UInt16(flg)) % 31 == 0 else { throw InflaterError.bad("incorrect header check") }
            if flg & 0x20 != 0 { throw InflaterError.needDict }
        }
        do {
            let r = try Inflater.inflateCore(input, from: head, expected: input.count * 3)
            var used = head + r.used
            if !nowrap { used += 4; guard input.count >= used else { return nil } }   // 最後の adler32
            output = r.out; outPos = 0
            var a: UInt32 = 1, b: UInt32 = 0
            for x in r.out { a = (a + UInt32(x)) % 65521; b = (b + a) % 65521 }
            adler = b << 16 | a
            let before = input.count - newBytes
            return max(0, used - before)
        } catch is Inflater.InflateTruncated {
            return nil
        } catch {
            throw InflaterError.bad("invalid stored block lengths")
        }
    }
}
enum InflaterError: Error { case bad(String), needDict }

extension VM {
    func installRealZip() {
        let C = "Ljava/util/zip/Inflater;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[C, default: [:]][sig] = f }
        n("init(Z)J") { vm, a in vm.ret(RealGfx.newHandle(SInflater(vm.aI(a, 0) != 0))) }
        n("end(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n("reset(J)V") { vm, a in (RealGfx.handles[vm.aJ(a, 0)] as? SInflater)?.reset() }
        n("getAdler(J)I") { vm, a in vm.ret(Int32(bitPattern: (RealGfx.handles[vm.aJ(a, 0)] as? SInflater)?.adler ?? 1)) }
        n("setDictionary(J[BII)V") { vm, _ in throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "辞書つきの圧縮は未対応") }
        // inflateBytesBytes(addr, in, inOff, inLen, out, outOff, outLen)（インスタンスのメソッド: 0 は this）
        // 返す値: 読んだ数 | 書いた数 << 31 | 終わった << 62 | 辞書が要る << 63（本物の Inflater.c と同じ形）
        n("inflateBytesBytes(J[BII[BII)J") { vm, a in
            guard let z = RealGfx.handles[vm.aJ(a, 1)] as? SInflater else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "Inflater has been closed") }
            let inA = vm.aR(a, 3) as? VMArray, inOff = Int(vm.aI(a, 4)), inLen = Int(vm.aI(a, 5))
            let outA = vm.aR(a, 6) as? VMArray, outOff = Int(vm.aI(a, 7)), outLen = Int(vm.aI(a, 8))
            var read = 0
            if z.output == nil, let ia = inA, inLen > 0 {
                for i in 0..<inLen { z.input.append(UInt8(truncatingIfNeeded: ia.p[inOff + i])) }
                do {
                    if let used = try z.tryDecode(newBytes: inLen) { read = used; z.input = [] }
                    else { read = inLen }
                } catch InflaterError.needDict {
                    z.input.removeLast(inLen)
                    vm.ret(Int64(bitPattern: 1 << 63)); return
                } catch InflaterError.bad(let m) {
                    throw try vm.makeThrow("Ljava/util/zip/DataFormatException;", m)
                }
            }
            var written = 0
            if let o = z.output, let oa = outA {
                written = min(outLen, o.count - z.outPos)
                for i in 0..<written { oa.p[outOff + i] = Int64(Int8(bitPattern: o[z.outPos + i])) }
                z.outPos += written
            }
            let finished: Int64 = (z.output != nil && z.outPos >= z.output!.count) ? 1 << 62 : 0
            vm.ret(Int64(read) | Int64(written) << 31 | finished)
        }

        // CRC32・Adler32（本物は zlib の crc32・adler32）。gzip（GZIPInputStream・okio の GzipSource）が使う
        let crcTable: [UInt32] = (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 { c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1 }
            return c
        }
        func crc(_ start: Int32, _ arr: VMArray?, _ off: Int, _ len: Int) -> Int32 {
            var c = ~UInt32(bitPattern: start)
            if let arr = arr, off >= 0, len > 0, off + len <= arr.count {
                for i in off..<(off + len) { c = crcTable[Int((c ^ UInt32(truncatingIfNeeded: arr.p[i])) & 0xff)] ^ (c >> 8) }
            }
            return Int32(bitPattern: ~c)
        }
        func adler(_ start: Int32, _ bytes: [UInt8]) -> Int32 {
            var a = UInt32(bitPattern: start) & 0xffff, b = UInt32(bitPattern: start) >> 16
            for x in bytes { a = (a + UInt32(x)) % 65521; b = (b + a) % 65521 }
            return Int32(bitPattern: b << 16 | a)
        }
        let CRC = "Ljava/util/zip/CRC32;", AD = "Ljava/util/zip/Adler32;"
        natives[CRC, default: [:]]["update(II)I"] = { vm, a in
            let arr = try vm.newArray("[B", 1); arr.p[0] = Int64(vm.aI(a, 1))
            vm.ret(crc(vm.aI(a, 0), arr, 0, 1))
        }
        natives[CRC, default: [:]]["updateBytes0(I[BII)I"] = { vm, a in
            vm.ret(crc(vm.aI(a, 0), vm.aR(a, 1) as? VMArray, Int(vm.aI(a, 2)), Int(vm.aI(a, 3))))
        }
        natives[AD, default: [:]]["update(II)I"] = { vm, a in vm.ret(adler(vm.aI(a, 0), [UInt8(truncatingIfNeeded: vm.aI(a, 1))])) }
        natives[AD, default: [:]]["updateBytes(I[BII)I"] = { vm, a in
            guard let arr = vm.aR(a, 1) as? VMArray else { vm.ret(vm.aI(a, 0)); return }
            let off = Int(vm.aI(a, 2)), len = Int(vm.aI(a, 3))
            guard off >= 0, len >= 0, off + len <= arr.count else { vm.ret(vm.aI(a, 0)); return }
            vm.ret(adler(vm.aI(a, 0), arr.p[off..<(off + len)].map { UInt8(truncatingIfNeeded: $0) }))
        }
    }
}

// MARK: - sun.nio.fs.UnixNativeDispatcher（java.nio.file の Linux の係。ZipFile が Files.readAttributes で使う）
// 本物の native は NativeBuffer（Unsafe のメモリ）に道の名前を入れて渡すので、その 1 つ上の Java のメソッドを置き換えて、
// 道の名前（UnixPath.path の byte[]）を libcore の Os（DexVM のファイル: Files.swift）に聞く。
extension VM {
    func installRealNioFs() {
        let C = "Lsun/nio/fs/UnixNativeDispatcher;", P = "Lsun/nio/fs/UnixPath;", A = "Lsun/nio/fs/UnixFileAttributes;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[C, default: [:]][sig] = f }
        func pathOf(_ vm: VM, _ o: VMObject?) throws -> String {
            let p = try vm.nn(o)
            guard let f = p.cls.findField("path"), let arr = p.fr[f.slot] as? VMArray else { return "" }
            return String(decoding: arr.p.map { UInt8(truncatingIfNeeded: $0) }, as: UTF8.self)
        }
        func unixError(_ vm: VM, _ e: Int32) throws -> Error {
            let c = try vm.findClass("Lsun/nio/fs/UnixException;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(I)V")!, args: [.ref(o), .int(Int64(e))])
            return JavaThrow(obj: o)
        }
        /// libcore の Os の stat/lstat/fstat を呼ぶ。ErrnoException なら UnixException に
        func os(_ vm: VM, _ m: String, _ args: [VM.Arg]) throws -> VMObject {
            guard let osObj = try vm.staticR("Llibcore/io/Libcore;", "os") else { throw try unixError(vm, 2) }
            do {
                try vm.invokeVirtual(osObj, m, args: args)
                return try vm.nn(vm.retR)
            } catch let t as JavaThrow {
                if t.obj.cls.name == "Landroid/system/ErrnoException;" { throw try unixError(vm, vm.fieldI(t.obj, "errno")) }
                throw t
            }
        }
        func copy(_ vm: VM, _ st: VMObject, _ to: VMObject?) {
            guard let to = to else { return }
            func J(_ o: VMObject, _ n: String) -> Int64 { o.cls.findField(n).map { o.fp[$0.slot] } ?? 0 }
            func set(_ n: String, _ v: Int64) { if let f = to.cls.findField(n) { to.fp[f.slot] = v } }
            for k in ["st_mode", "st_ino", "st_dev", "st_rdev", "st_nlink", "st_uid", "st_gid", "st_size"] { set(k, J(st, k)) }
            for k in ["atime", "mtime", "ctime"] { set("st_\(k)_sec", J(st, "st_\(k)")); set("st_\(k)_nsec", 0) }
            set("st_birthtime_sec", J(st, "st_mtime"))
        }
        let S = "(Ljava/lang/String;)Landroid/system/StructStat;"
        n("init()I") { vm, _ in vm.ret(Int32(0)) }        // openat・futimes・birthtime は使わない
        n("getcwd()[B") { vm, _ in let b = try vm.newArray("[B", 1); b.p[0] = 47; vm.ret(b) }
        n("stat(\(P)\(A))V") { vm, a in copy(vm, try os(vm, "stat" + S, [.ref(vm.str(try pathOf(vm, vm.aR(a, 0))))]), vm.aR(a, 1)) }
        n("lstat(\(P)\(A))V") { vm, a in copy(vm, try os(vm, "lstat" + S, [.ref(vm.str(try pathOf(vm, vm.aR(a, 0))))]), vm.aR(a, 1)) }
        n("fstat(I\(A))V") { vm, a in
            let FD = try vm.findClass("Ljava/io/FileDescriptor;"); try vm.ensureInit(FD)
            let fd = vm.newObject(FD); _ = try vm.invoke(FD.findMethod("<init>()V")!, args: [.ref(fd)])
            try vm.invokeVirtual(fd, "setInt$(I)V", args: [.int(Int64(vm.aI(a, 0)))])
            copy(vm, try os(vm, "fstat(Ljava/io/FileDescriptor;)Landroid/system/StructStat;", [.ref(fd)]), vm.aR(a, 1))
        }
        n("stat(\(P))I") { vm, a in
            do { let st = try os(vm, "stat" + S, [.ref(vm.str(try pathOf(vm, vm.aR(a, 0))))]); vm.ret(vm.fieldI(st, "st_mode")) }
            catch is JavaThrow { vm.ret(Int32(0)) }
        }
        n("exists(\(P))Z") { vm, a in
            do { _ = try os(vm, "stat" + S, [.ref(vm.str(try pathOf(vm, vm.aR(a, 0))))]); vm.ret(true) }
            catch is JavaThrow { vm.ret(false) }
        }
        n("access(\(P)I)V") { vm, a in _ = try os(vm, "stat" + S, [.ref(vm.str(try pathOf(vm, vm.aR(a, 0))))]) }
    }
}

// MARK: - java.util.zip.Deflater の native（本物は zlib）。gzip で送る・zip を作る時に要る
// 入ってきた分はためておき、FINISH・SYNC_FLUSH・FULL_FLUSH の時に、決まった形のハフマン（固定ハフマン）＋ LZ77 で圧縮して出す。

final class SDeflater {
    let nowrap: Bool
    var pending: [UInt8] = []      // まだ圧縮していない入力
    var out: [UInt8] = []          // まだ渡していない出力
    var outPos = 0
    var headerDone = false
    var finished = false
    var adler: UInt32 = 1
    var level: Int32
    // ビットを書く
    var bitBuf: UInt32 = 0, bitCnt: UInt32 = 0
    init(level: Int32, nowrap: Bool) { self.level = level; self.nowrap = nowrap }
    func reset() { pending = []; out = []; outPos = 0; headerDone = false; finished = false; adler = 1; bitBuf = 0; bitCnt = 0 }

    func bits(_ v: UInt32, _ n: UInt32) {
        bitBuf |= v << bitCnt; bitCnt += n
        while bitCnt >= 8 { out.append(UInt8(bitBuf & 0xff)); bitBuf >>= 8; bitCnt -= 8 }
    }
    /// ハフマンの符号は上の桁から書く
    func code(_ c: UInt32, _ n: UInt32) {
        var r: UInt32 = 0
        for i in 0..<n { r |= ((c >> i) & 1) << (n - 1 - i) }
        bits(r, n)
    }
    func alignByte() { if bitCnt > 0 { out.append(UInt8(bitBuf & 0xff)); bitBuf = 0; bitCnt = 0 } }
    func lit(_ v: Int) {
        if v < 144 { code(UInt32(0x30 + v), 8) }
        else if v < 256 { code(UInt32(0x190 + v - 144), 9) }
        else if v < 280 { code(UInt32(v - 256), 7) }
        else { code(UInt32(0xc0 + v - 280), 8) }
    }
    static let lenBase = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258]
    static let lenExtra = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0]
    static let distBase = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
    static let distExtra = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13]
    func match(_ len: Int, _ dist: Int) {
        var li = 28
        while SDeflater.lenBase[li] > len { li -= 1 }
        lit(257 + li)
        if SDeflater.lenExtra[li] > 0 { bits(UInt32(len - SDeflater.lenBase[li]), UInt32(SDeflater.lenExtra[li])) }
        var di = 29
        while SDeflater.distBase[di] > dist { di -= 1 }
        code(UInt32(di), 5)
        if SDeflater.distExtra[di] > 0 { bits(UInt32(dist - SDeflater.distBase[di]), UInt32(SDeflater.distExtra[di])) }
    }
    /// ためた入力を 1 つの固定ハフマンの塊にする（last: 最後の塊）
    func compressPending(last: Bool) {
        if !headerDone {
            headerDone = true
            if !nowrap { out.append(0x78); out.append(0x9c) }
        }
        let d = pending
        var a = adler & 0xffff, b = adler >> 16
        for x in d { a = (a + UInt32(x)) % 65521; b = (b + a) % 65521 }
        adler = b << 16 | a
        bits(last ? 1 : 0, 1); bits(1, 2)   // 固定ハフマン
        if level == 0 {
            for x in d { lit(Int(x)) }
        } else {
            var head = [Int32](repeating: -1, count: 1 << 15)
            var prev = [Int32](repeating: -1, count: max(1, d.count))
            func h(_ i: Int) -> Int { (Int(d[i]) << 10 ^ Int(d[i + 1]) << 5 ^ Int(d[i + 2])) & 0x7fff }
            var i = 0
            let n = d.count
            while i < n {
                var bestLen = 0, bestDist = 0
                if i + 2 < n {
                    let k = h(i)
                    var j = Int(head[k]), tries = 0
                    while j >= 0 && i - j <= 32768 && tries < 48 {
                        var l = 0
                        while l < 258 && i + l < n && d[j + l] == d[i + l] { l += 1 }
                        if l > bestLen { bestLen = l; bestDist = i - j; if l == 258 { break } }
                        j = Int(prev[j]); tries += 1
                    }
                    prev[i] = head[k]; head[k] = Int32(i)
                }
                if bestLen >= 3 {
                    match(bestLen, bestDist)
                    for m in 1..<bestLen where i + m + 2 < n { let k = h(i + m); prev[i + m] = head[k]; head[k] = Int32(i + m) }
                    i += bestLen
                } else { lit(Int(d[i])); i += 1 }
            }
        }
        lit(256)
        pending = []
        if last {
            alignByte()
            if !nowrap { for s in [24, 16, 8, 0] { out.append(UInt8((adler >> UInt32(s)) & 0xff)) } }
        } else {
            // SYNC_FLUSH: 空の「そのまま」の塊でバイトの切れ目にそろえる
            bits(0, 1); bits(0, 2); alignByte()
            out += [0, 0, 0xff, 0xff]
        }
    }
}

extension VM {
    func installRealDeflater() {
        let C = "Ljava/util/zip/Deflater;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[C, default: [:]][sig] = f }
        func z(_ vm: VM, _ h: Int64) throws -> SDeflater {
            guard let d = RealGfx.handles[h] as? SDeflater else { throw try vm.makeThrow("Ljava/lang/NullPointerException;", "Deflater has been closed") }
            return d
        }
        n("init(IIZ)J") { vm, a in vm.ret(RealGfx.newHandle(SDeflater(level: vm.aI(a, 0), nowrap: vm.aI(a, 2) != 0))) }
        n("end(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n("reset(J)V") { vm, a in try z(vm, vm.aJ(a, 0)).reset() }
        n("getAdler(J)I") { vm, a in vm.ret(Int32(bitPattern: try z(vm, vm.aJ(a, 0)).adler)) }
        n("setDictionary(J[BII)V") { vm, _ in throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "辞書つきの圧縮は未対応") }
        // deflateBytesBytes(addr, in, inOff, inLen, out, outOff, outLen, flush, params)（インスタンス: 0 は this）
        // 返す値: 読んだ数 | 書いた数 << 31 | 終わった << 62 | params をまだ使っていない << 63（本物の Deflater.c と同じ形）
        n("deflateBytesBytes(J[BII[BIIII)J") { vm, a in
            let d = try z(vm, vm.aJ(a, 1))
            let inA = vm.aR(a, 3) as? VMArray, inOff = Int(vm.aI(a, 4)), inLen = Int(vm.aI(a, 5))
            let outA = vm.aR(a, 6) as? VMArray, outOff = Int(vm.aI(a, 7)), outLen = Int(vm.aI(a, 8))
            let flush = vm.aI(a, 9), params = vm.aI(a, 10)
            if params & 1 != 0 { d.level = (params >> 3) == 0 ? 0 : 6; vm.ret(Int64(0)); return }   // 強さを変えただけ
            var read = 0
            if !d.finished, let ia = inA, inLen > 0 {
                for i in 0..<inLen { d.pending.append(UInt8(truncatingIfNeeded: ia.p[inOff + i])) }
                read = inLen
            }
            if d.outPos >= d.out.count && !d.finished {
                d.out = []; d.outPos = 0
                if flush == 4 { d.compressPending(last: true); d.finished = true }
                else if (flush == 2 || flush == 3) && (!d.pending.isEmpty || !d.headerDone) { d.compressPending(last: false) }
            }
            var written = 0
            if let oa = outA, outLen > 0 {
                written = min(outLen, d.out.count - d.outPos)
                for i in 0..<written { oa.p[outOff + i] = Int64(Int8(bitPattern: d.out[d.outPos + i])) }
                d.outPos += written
            }
            let done: Int64 = (d.finished && d.outPos >= d.out.count) ? 1 << 62 : 0
            vm.ret(Int64(read) | Int64(written) << 31 | done)
        }
    }
}
