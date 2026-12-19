// RealBitmap.swift — Bitmap・BitmapFactory・ImageDecoder・NinePatch の native（本物では hwui の Bitmap.cpp・ImageDecoder.cpp・NinePatchPeeker.cpp）
// PNG は Swift で画素まで読む（9-patch の npTc・npOl・npLb も）。JPEG・WebP・GIF は大きさだけ調べて、絵はページ（Safari）が描く。

/// PNG を読む（本物では libpng）
enum PNGDecoder {
    struct Image {
        var w: Int, h: Int
        var px: [UInt32]          // ARGB（アルファを掛けていない）
        var hasAlpha: Bool
        var chunks: [String: [UInt8]]
    }
    static func be32(_ d: [UInt8], _ i: Int) -> Int { Int(d[i]) << 24 | Int(d[i + 1]) << 16 | Int(d[i + 2]) << 8 | Int(d[i + 3]) }

    static func decode(_ d: [UInt8]) -> Image? {
        guard d.count > 33, d[0] == 0x89, d[1] == 0x50, d[2] == 0x4e, d[3] == 0x47 else { return nil }
        var i = 8
        var w = 0, h = 0, depth = 8, ctype = 6, interlace = 0
        var pal: [UInt32] = [], trns: [UInt8] = [], idat: [UInt8] = []
        var chunks: [String: [UInt8]] = [:]
        while i + 8 <= d.count {
            let len = be32(d, i)
            let type = String(decoding: d[(i + 4)..<(i + 8)], as: UTF8.self)
            let s = i + 8, e = s + len
            guard e <= d.count else { break }
            switch type {
            case "IHDR":
                w = be32(d, s); h = be32(d, s + 4); depth = Int(d[s + 8]); ctype = Int(d[s + 9]); interlace = Int(d[s + 12])
            case "PLTE":
                pal = stride(from: s, to: e - 2, by: 3).map { 0xff00_0000 | UInt32(d[$0]) << 16 | UInt32(d[$0 + 1]) << 8 | UInt32(d[$0 + 2]) }
            case "tRNS": trns = Array(d[s..<e])
            case "IDAT": idat += d[s..<e]
            case "IEND": i = d.count; continue
            default: chunks[type] = Array(d[s..<e])
            }
            i = e + 4
        }
        guard w > 0, h > 0, idat.count > 2 else { return nil }
        let chans = [0: 1, 2: 3, 3: 1, 4: 2, 6: 4][ctype] ?? 4
        let bitsPP = chans * depth
        let bpp = max(1, bitsPP / 8)
        // 必要な大きさ
        var expected = 0
        let passes: [(Int, Int, Int, Int)] = interlace == 1
            ? [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)]
            : [(0, 0, 1, 1)]
        for (x0, y0, dx, dy) in passes {
            let pw = (w - x0 + dx - 1) / dx, ph = (h - y0 + dy - 1) / dy
            if pw > 0 && ph > 0 { expected += ph * (1 + (pw * bitsPP + 7) / 8) }
        }
        guard let raw = try? Inflater.inflate(Array(idat[2...]), expected: expected), raw.count >= expected else { return nil }
        var px = [UInt32](repeating: 0, count: w * h)
        var hasAlpha = ctype == 4 || ctype == 6 || !trns.isEmpty
        var pos = 0
        let maxV = (1 << depth) - 1
        for (x0, y0, dx, dy) in passes {
            let pw = (w - x0 + dx - 1) / dx, ph = (h - y0 + dy - 1) / dy
            guard pw > 0 && ph > 0 else { continue }
            let rowLen = (pw * bitsPP + 7) / 8
            var prev = [UInt8](repeating: 0, count: rowLen)
            var cur = [UInt8](repeating: 0, count: rowLen)
            for y in 0..<ph {
                let f = raw[pos]; pos += 1
                for k in 0..<rowLen {
                    let x = raw[pos + k]
                    let a = k >= bpp ? Int(cur[k - bpp]) : 0
                    let b = Int(prev[k])
                    let c = k >= bpp ? Int(prev[k - bpp]) : 0
                    var v: Int
                    switch f {
                    case 1: v = Int(x) + a
                    case 2: v = Int(x) + b
                    case 3: v = Int(x) + (a + b) / 2
                    case 4:
                        let p = a + b - c, pa = abs(p - a), pb = abs(p - b), pc = abs(p - c)
                        v = Int(x) + (pa <= pb && pa <= pc ? a : (pb <= pc ? b : c))
                    default: v = Int(x)
                    }
                    cur[k] = UInt8(truncatingIfNeeded: v)
                }
                pos += rowLen
                // 画素へ
                func sample(_ idx: Int) -> Int {   // idx 番目の値（depth ビット）
                    if depth == 8 { return Int(cur[idx]) }
                    if depth == 16 { return Int(cur[idx * 2]) << 8 | Int(cur[idx * 2 + 1]) }
                    let bit = idx * depth
                    return (Int(cur[bit >> 3]) >> (8 - depth - (bit & 7))) & maxV
                }
                func to8(_ v: Int) -> UInt32 { depth == 16 ? UInt32(v >> 8) : (depth == 8 ? UInt32(v) : UInt32(v * 255 / maxV)) }
                let yy = y0 + y * dy
                for xi in 0..<pw {
                    let xx = x0 + xi * dx
                    var argb: UInt32
                    switch ctype {
                    case 0:
                        let v = sample(xi); let g = to8(v)
                        argb = 0xff00_0000 | g << 16 | g << 8 | g
                        if trns.count >= 2 && v == (Int(trns[0]) << 8 | Int(trns[1])) { argb &= 0x00ff_ffff }
                    case 2:
                        let r = sample(xi * 3), g = sample(xi * 3 + 1), b = sample(xi * 3 + 2)
                        argb = 0xff00_0000 | to8(r) << 16 | to8(g) << 8 | to8(b)
                        if trns.count >= 6 && r == (Int(trns[0]) << 8 | Int(trns[1])) && g == (Int(trns[2]) << 8 | Int(trns[3])) && b == (Int(trns[4]) << 8 | Int(trns[5])) { argb &= 0x00ff_ffff }
                    case 3:
                        let v = sample(xi)
                        argb = v < pal.count ? pal[v] : 0xff00_0000
                        if v < trns.count { argb = (argb & 0x00ff_ffff) | UInt32(trns[v]) << 24 }
                    case 4:
                        let g = to8(sample(xi * 2)), al = to8(sample(xi * 2 + 1))
                        argb = al << 24 | g << 16 | g << 8 | g
                    default:
                        argb = to8(sample(xi * 4 + 3)) << 24 | to8(sample(xi * 4)) << 16 | to8(sample(xi * 4 + 1)) << 8 | to8(sample(xi * 4 + 2))
                    }
                    px[yy * w + xx] = argb
                }
                swap(&prev, &cur)
                // swap したので、cur の中は前の行。フィルタは cur[k-bpp] を使うので次の行の前に 0 にしなくてよい（全部書き直す）
            }
        }
        if hasAlpha && ctype != 3 && ctype != 0 && ctype != 2 { hasAlpha = px.contains { $0 >> 24 != 0xff } || true }
        return Image(w: w, h: h, px: px, hasAlpha: hasAlpha, chunks: chunks)
    }

    /// PNG を書く（Bitmap.compress。圧縮はしない＝ deflate の「そのまま」の塊）
    static func encode(_ w: Int, _ h: Int, _ px: [UInt32]) -> [UInt8] {
        var raw: [UInt8] = []; raw.reserveCapacity(h * (w * 4 + 1))
        for y in 0..<h {
            raw.append(0)
            for x in 0..<w {
                let v = px[y * w + x]
                raw += [UInt8(truncatingIfNeeded: v >> 16), UInt8(truncatingIfNeeded: v >> 8), UInt8(truncatingIfNeeded: v), UInt8(truncatingIfNeeded: v >> 24)]
            }
        }
        var z: [UInt8] = [0x78, 0x01]
        var i = 0
        repeat {
            let n = min(65535, raw.count - i)
            let last: UInt8 = i + n >= raw.count ? 1 : 0
            z += [last, UInt8(n & 0xff), UInt8(n >> 8), UInt8(~n & 0xff), UInt8((~n >> 8) & 0xff)]
            z += raw[i..<(i + n)]
            i += n
        } while i < raw.count
        var a: UInt32 = 1, b: UInt32 = 0
        for c in raw { a = (a + UInt32(c)) % 65521; b = (b + a) % 65521 }
        let ad = b << 16 | a
        z += [UInt8(ad >> 24), UInt8((ad >> 16) & 0xff), UInt8((ad >> 8) & 0xff), UInt8(ad & 0xff)]
        var out: [UInt8] = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]
        func u32(_ v: Int) -> [UInt8] { [UInt8((v >> 24) & 0xff), UInt8((v >> 16) & 0xff), UInt8((v >> 8) & 0xff), UInt8(v & 0xff)] }
        func chunk(_ t: String, _ data: [UInt8]) {
            out += u32(data.count)
            let td = Array(t.utf8) + data
            out += td
            out += u32(Int(crc32(td)))
        }
        chunk("IHDR", u32(w) + u32(h) + [8, 6, 0, 0, 0])
        chunk("IDAT", z)
        chunk("IEND", [])
        return out
    }
    nonisolated(unsafe) static var crcTable: [UInt32] = {
        (0..<256).map { n -> UInt32 in
            var c = UInt32(n)
            for _ in 0..<8 { c = c & 1 != 0 ? 0xedb8_8320 ^ (c >> 1) : c >> 1 }
            return c
        }
    }()
    static func crc32(_ d: [UInt8]) -> UInt32 {
        var c: UInt32 = 0xffff_ffff
        for b in d { c = crcTable[Int((c ^ UInt32(b)) & 0xff)] ^ (c >> 8) }
        return c ^ 0xffff_ffff
    }
}

/// 9-patch の情報（本物の NinePatchPeeker）
struct NinePatchInfo {
    var chunk: [UInt8]                       // Res_png_9patch を端末の並び（リトルエンディアン）にしたもの
    var optical: (Int32, Int32, Int32, Int32)? = nil
    var outline: (Int32, Int32, Int32, Int32, Float, Int32)? = nil

    /// PNG の npTc（ファイルではビッグエンディアン）→ 端末の並び
    init?(png chunks: [String: [UInt8]]) {
        guard let t = chunks["npTc"], t.count >= 32 else { return nil }
        let nx = Int(t[1]), ny = Int(t[2]), nc = Int(t[3])
        guard t.count >= 32 + 4 * (nx + ny + nc) else { return nil }
        func be(_ i: Int) -> UInt32 { UInt32(t[i]) << 24 | UInt32(t[i + 1]) << 16 | UInt32(t[i + 2]) << 8 | UInt32(t[i + 3]) }
        var c: [UInt8] = [0, t[1], t[2], t[3]]
        func le(_ v: UInt32) { c += [UInt8(v & 0xff), UInt8((v >> 8) & 0xff), UInt8((v >> 16) & 0xff), UInt8(v >> 24)] }
        le(32); le(UInt32(32 + 4 * nx))                       // xDivsOffset・yDivsOffset
        for k in 0..<4 { le(be(12 + 4 * k)) }                // padding 左右上下
        le(UInt32(32 + 4 * (nx + ny)))                       // colorsOffset
        for k in 0..<(nx + ny + nc) { le(be(32 + 4 * k)) }
        chunk = c
        if let o = chunks["npOl"], o.count >= 16 {
            func ob(_ i: Int) -> Int32 { Int32(bitPattern: UInt32(o[i]) << 24 | UInt32(o[i + 1]) << 16 | UInt32(o[i + 2]) << 8 | UInt32(o[i + 3])) }
            optical = (ob(0), ob(4), ob(8), ob(12))
        }
        if let o = chunks["npLb"], o.count >= 24 {
            func ob(_ i: Int) -> Int32 { Int32(bitPattern: UInt32(o[i]) << 24 | UInt32(o[i + 1]) << 16 | UInt32(o[i + 2]) << 8 | UInt32(o[i + 3])) }
            outline = (ob(0), ob(4), ob(8), ob(12), Float(bitPattern: UInt32(bitPattern: ob(16))), ob(20) & 0xff)
        }
    }
    static func le32(_ c: [UInt8], _ i: Int) -> Int32 { Int32(bitPattern: UInt32(c[i]) | UInt32(c[i + 1]) << 8 | UInt32(c[i + 2]) << 16 | UInt32(c[i + 3]) << 24) }
    var padding: (Int32, Int32, Int32, Int32) { (Self.le32(chunk, 12), Self.le32(chunk, 20), Self.le32(chunk, 16), Self.le32(chunk, 24)) }   // 左 上 右 下

    /// 大きさを変えた時（本物の scaleNinePatchChunk）
    mutating func scale(_ sx: Float, _ sy: Float, _ w: Int, _ h: Int) {
        let nx = Int(chunk[1]), ny = Int(chunk[2])
        func get(_ i: Int) -> Int32 { Self.le32(chunk, i) }
        func set(_ i: Int, _ v: Int32) { let u = UInt32(bitPattern: v); for k in 0..<4 { chunk[i + k] = UInt8((u >> (8 * UInt32(k))) & 0xff) } }
        // padding（左右上下の順）
        set(12, Int32(Float(get(12)) * sx + 0.5)); set(16, Int32(Float(get(16)) * sx + 0.5))
        set(20, Int32(Float(get(20)) * sy + 0.5)); set(24, Int32(Float(get(24)) * sy + 0.5))
        func divs(_ off: Int, _ n: Int, _ s: Float, _ maxV: Int) {
            var last: Int32 = 0
            for k in 0..<n {
                let o = off + 4 * k
                var v = Int32(Float(get(o)) * s + 0.5)
                if k > 0 && v == last { v += 1 }
                if v > Int32(maxV) { v = Int32(maxV) }
                set(o, v); last = v
            }
        }
        divs(32, nx, sx, w); divs(32 + 4 * nx, ny, sy, h)
    }
    func toChunk() -> NinePatchChunk {
        let c = NinePatchChunk()
        let nx = Int(chunk[1]), ny = Int(chunk[2]), nc = Int(chunk[3])
        c.xDivs = (0..<nx).map { Self.le32(chunk, 32 + 4 * $0) }
        c.yDivs = (0..<ny).map { Self.le32(chunk, 32 + 4 * (nx + $0)) }
        c.padding = padding
        c.colors = (0..<nc).map { UInt32(bitPattern: Self.le32(chunk, 32 + 4 * (nx + ny + $0))) }
        return c
    }
}

/// 読みかけの画像（本物の ImageDecoder の native 側）
final class SImageSource {
    let data: [UInt8]
    let w: Int, h: Int
    let mime: String
    let png: PNGDecoder.Image?
    let nine: NinePatchInfo?
    init?(_ d: [UInt8]) {
        guard let hd = imageHeader(d) else { return nil }
        data = d; mime = hd.mime
        if hd.mime == "image/png" {
            png = PNGDecoder.decode(d)
            w = png?.w ?? hd.w; h = png?.h ?? hd.h
            nine = png.flatMap { NinePatchInfo(png: $0.chunks) }
        } else { png = nil; nine = nil; w = hd.w; h = hd.h }
    }
    /// 大きさ w×h の SBitmap にする
    func bitmap(_ tw: Int, _ th: Int, config: Int32 = 5) -> SBitmap {
        let b = SBitmap(width: Int32(tw), height: Int32(th), config: config)
        if let p = png {
            b.pixels = (tw == p.w && th == p.h) ? p.px : RealGfx.resample(p.px, p.w, p.h, tw, th)
            b.hasAlpha = p.hasAlpha
        } else {
            b.encoded = data
            b.hasAlpha = mime != "image/jpeg"
        }
        b.mutable = false
        return b
    }
}

extension RealGfx {
    /// 画素を拡大縮小（双一次）
    static func resample(_ src: [UInt32], _ sw: Int, _ sh: Int, _ dw: Int, _ dh: Int) -> [UInt32] {
        guard dw > 0, dh > 0, sw > 0, sh > 0 else { return [] }
        var out = [UInt32](repeating: 0, count: dw * dh)
        let fx = Float(sw) / Float(dw), fy = Float(sh) / Float(dh)
        for y in 0..<dh {
            let syf = max(0, (Float(y) + 0.5) * fy - 0.5)
            let y0 = min(sh - 1, Int(syf)), y1 = min(sh - 1, y0 + 1), ty = syf - Float(y0)
            for x in 0..<dw {
                let sxf = max(0, (Float(x) + 0.5) * fx - 0.5)
                let x0 = min(sw - 1, Int(sxf)), x1 = min(sw - 1, x0 + 1), tx = sxf - Float(x0)
                let c00 = src[y0 * sw + x0], c10 = src[y0 * sw + x1], c01 = src[y1 * sw + x0], c11 = src[y1 * sw + x1]
                var v: UInt32 = 0
                for sh8 in stride(from: 0, to: 32, by: 8) {
                    func ch(_ c: UInt32) -> Float { Float((c >> UInt32(sh8)) & 0xff) }
                    let top = ch(c00) + (ch(c10) - ch(c00)) * tx, bot = ch(c01) + (ch(c11) - ch(c01)) * tx
                    v |= UInt32(max(0, min(255, (top + (bot - top) * ty).rounded()))) << UInt32(sh8)
                }
                out[y * dw + x] = v
            }
        }
        return out
    }
    static func bytesPerPixel(_ config: Int32) -> Int32 {
        switch config { case 1: return 1; case 3, 4: return 2; case 6: return 8; default: return 4 }
    }
    /// 画素を持っていなければ作る（ファイルのままの絵は中身が分からないので透明）
    static func ensurePixels(_ b: SBitmap) -> [UInt32] {
        if let p = b.pixels { return p }
        let p = [UInt32](repeating: 0, count: Int(b.width) * Int(b.height))
        return p
    }
}

extension VM {
    /// Java の Bitmap を作る（本物の bitmap::createBitmap）
    func javaBitmap(_ b: SBitmap, chunk: [UInt8]? = nil, insets: VMObject? = nil, density: Int32 = -1) throws -> VMObject {
        let h = RealGfx.newHandle(b)
        let c = try findClass("Landroid/graphics/Bitmap;"); try ensureInit(c)
        let o = newObject(c)
        var chunkArr: VMObject? = nil
        if let ch = chunk {
            let a = try newArray("[B", ch.count)
            for (i, v) in ch.enumerated() { a.p[i] = Int64(Int8(bitPattern: v)) }
            chunkArr = a
        }
        _ = try invoke(c.findMethod("<init>(JIIIZ[BLandroid/graphics/NinePatch$InsetStruct;)V")!,
                       args: [.ref(o), .int(h), .int(0), .int(Int64(b.width)), .int(Int64(b.height)), .int(Int64(density)), .int(b.premul ? 1 : 0), .ref(chunkArr), .ref(insets)])
        return o
    }
    func insetStruct(_ n: NinePatchInfo, scale: Float) throws -> VMObject? {
        guard n.optical != nil || n.outline != nil else { return nil }
        let c = try findClass("Landroid/graphics/NinePatch$InsetStruct;"); try ensureInit(c)
        let o = newObject(c)
        let op = n.optical ?? (0, 0, 0, 0), ol = n.outline ?? (0, 0, 0, 0, 0, 0)
        func i(_ v: Int32) -> Arg { .int(Int64(v)) }
        func f(_ v: Float) -> Arg { .int(Int64(v.bitPattern)) }
        _ = try invoke(c.findMethod("<init>(IIIIIIIIFIF)V")!, args: [.ref(o), i(op.0), i(op.1), i(op.2), i(op.3), i(ol.0), i(ol.1), i(ol.2), i(ol.3), f(ol.4), i(ol.5), f(scale)])
        return o
    }
    /// InputStream を全部読む
    func readAll(_ s: VMObject, _ storage: VMObject?) throws -> [UInt8] {
        let buf = try (storage as? VMArray) ?? newArray("[B", 16384)
        var out: [UInt8] = []
        while true {
            try invokeVirtual(s, "read([BII)I", args: [.ref(buf), .int(0), .int(Int64(buf.count))])
            let n = Int(Int32(truncatingIfNeeded: retP))
            if n < 0 { break }
            for k in 0..<n { out.append(UInt8(truncatingIfNeeded: buf.p[k])) }
        }
        return out
    }
    func byteArray(_ o: VMObject?, _ off: Int, _ len: Int) -> [UInt8] {
        guard let a = o as? VMArray else { return [] }
        return (off..<min(a.count, off + len)).map { UInt8(truncatingIfNeeded: a.p[$0]) }
    }
    func staticR(_ cls: String, _ name: String) throws -> VMObject? {
        let c = try findClass(cls); try ensureInit(c)
        guard let f = c.findField(name) else { return nil }
        return f.owner.sr[f.slot]
    }
    func setFieldR(_ o: VMObject, _ name: String, _ v: VMObject?) {
        if let f = o.cls.findField(name) { o.fr[f.slot] = v }
    }
    func srgbColorSpace() throws -> VMObject? {
        let named = try staticR("Landroid/graphics/ColorSpace$Named;", "SRGB")
        let c = try findClass("Landroid/graphics/ColorSpace;"); try ensureInit(c)
        _ = try invoke(c.findMethod("get(Landroid/graphics/ColorSpace$Named;)Landroid/graphics/ColorSpace;")!, args: [.ref(named)])
        return retR
    }

    func installRealBitmap() {
        let G = "Landroid/graphics/"
        func n(_ cls: String, _ sig: String, _ f: @escaping NativeFn) { natives[G + cls + ";", default: [:]][sig] = f }
        func bm(_ vm: VM, _ a: Int, _ i: Int = 0) throws -> SBitmap {
            guard let b = RealGfx.bitmap(vm.aJ(a, i)) else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "Bitmap がありません") }
            return b
        }
        func touched(_ b: SBitmap) {
            b.genId &+= 1
            // ページが中身を持っている絵は、すぐ送る（描く命令との順番を守る。eraseColor の後に描くなど）
            if b.onPage { RealGfx.sendBitmap(b) }
        }
        func newBitmap(_ vm: VM, _ src: SBitmap, config: Int32, mutable: Bool) throws -> VMObject {
            let b = SBitmap(width: src.width, height: src.height, config: config)
            b.pixels = src.pixels; b.encoded = src.encoded; b.hasAlpha = src.hasAlpha; b.premul = src.premul
            b.mutable = mutable; b.density = src.density
            if src.onPage {
                // 元の中身はページの canvas にある: ページで写す
                GfxOut.emit(["BC", String(b.id), String(src.id), String(b.width), String(b.height)])
                b.onPage = true; RealGfx.bitmapSent[b.id] = b.genId
            }
            return try vm.javaBitmap(b)
        }

        // MARK: Bitmap
        n("Bitmap", "nativeGetNativeFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n("Bitmap", "nativeGetNativeNoop()J") { vm, _ in vm.ret(Int64(0)) }
        // nativeCreate(colors, offset, stride, w, h, config, mutable, colorSpace)
        n("Bitmap", "nativeCreate([IIIIIIZJ)Landroid/graphics/Bitmap;") { vm, a in
            let w = Int(vm.aI(a, 3)), h = Int(vm.aI(a, 4))
            var cfg = vm.aI(a, 5)
            if cfg == 0 || cfg == 2 || cfg == 4 { cfg = 5 }   // 使えない形は ARGB_8888（本物も ARGB_4444 は 8888）
            let b = SBitmap(width: Int32(w), height: Int32(h), config: cfg)
            b.mutable = vm.aI(a, 6) != 0
            var px = [UInt32](repeating: 0, count: w * h)
            if let colors = vm.aR(a, 0) as? VMArray {
                let off = Int(vm.aI(a, 1)), st = Int(vm.aI(a, 2))
                for y in 0..<h { for x in 0..<w {
                    let k = off + y * st + x
                    if k >= 0 && k < colors.count { px[y * w + x] = UInt32(truncatingIfNeeded: colors.p[k]) }
                } }
            }
            if cfg == 3 { for k in 0..<px.count { px[k] |= 0xff00_0000 } ; b.hasAlpha = false }
            b.pixels = px
            vm.ret(try vm.javaBitmap(b))
        }
        n("Bitmap", "nativeCopy(JIZ)Landroid/graphics/Bitmap;") { vm, a in
            let s = try bm(vm, a); var cfg = vm.aI(a, 2); if cfg == 0 { cfg = s.config }
            vm.ret(try newBitmap(vm, s, config: cfg, mutable: vm.aI(a, 3) != 0))
        }
        n("Bitmap", "nativeCopyAshmem(J)Landroid/graphics/Bitmap;") { vm, a in let s = try bm(vm, a); vm.ret(try newBitmap(vm, s, config: s.config, mutable: false)) }
        n("Bitmap", "nativeCopyAshmemConfig(JI)Landroid/graphics/Bitmap;") { vm, a in let s = try bm(vm, a); vm.ret(try newBitmap(vm, s, config: vm.aI(a, 2), mutable: false)) }
        n("Bitmap", "nativeCopyPreserveInternalConfig(J)Landroid/graphics/Bitmap;") { vm, a in let s = try bm(vm, a); vm.ret(try newBitmap(vm, s, config: s.config, mutable: false)) }
        n("Bitmap", "nativeCreateEmptyAshmemBitmap(IIIJ)Landroid/graphics/Bitmap;") { vm, a in
            let b = SBitmap(width: vm.aI(a, 0), height: vm.aI(a, 1), config: vm.aI(a, 2))
            b.pixels = [UInt32](repeating: 0, count: Int(b.width) * Int(b.height))
            vm.ret(try vm.javaBitmap(b))
        }
        n("Bitmap", "nativeRecycle(J)V") { vm, a in
            guard let b = RealGfx.bitmap(vm.aJ(a, 0)) else { return }
            b.pixels = nil; b.encoded = nil
            // ページの canvas も消す（使い終わった絵の分のメモリを返す）
            if b.onPage || RealGfx.bitmapSent[b.id] != nil { GfxOut.emit(["BX", String(b.id)]) }
            b.onPage = false; RealGfx.bitmapSent[b.id] = nil
        }
        n("Bitmap", "nativeReconfigure(JIIIZ)V") { vm, a in
            let b = try bm(vm, a)
            b.width = vm.aI(a, 2); b.height = vm.aI(a, 3); b.config = vm.aI(a, 4); b.premul = vm.aI(a, 5) != 0
            b.pixels = [UInt32](repeating: 0, count: Int(b.width) * Int(b.height)); b.encoded = nil; touched(b)
        }
        n("Bitmap", "nativeCompress(JIILjava/io/OutputStream;[B)Z") { vm, a in
            let b = try bm(vm, a)
            guard let os = vm.aR(a, 4) else { vm.ret(false); return }
            let data: [UInt8]
            if let e = b.encoded, vm.aI(a, 2) == 0 && imageHeader(e)?.mime == "image/jpeg" { data = e }
            else {
                if vm.aI(a, 2) != 1 { vm.logOnce("Bitmap.compress: JPEG・WebP は PNG で書きます") }
                data = PNGDecoder.encode(Int(b.width), Int(b.height), RealGfx.ensurePixels(b))
            }
            let arr = try vm.newArray("[B", data.count)
            for (i, v) in data.enumerated() { arr.p[i] = Int64(Int8(bitPattern: v)) }
            try vm.invokeVirtual(os, "write([BII)V", args: [.ref(arr), .int(0), .int(Int64(data.count))])
            vm.ret(true)
        }
        n("Bitmap", "nativeErase(JI)V") { vm, a in
            let b = try bm(vm, a)
            b.pixels = [UInt32](repeating: UInt32(bitPattern: vm.aI(a, 2)), count: Int(b.width) * Int(b.height)); b.encoded = nil; touched(b)
        }
        n("Bitmap", "nativeErase(JJJ)V") { vm, a in
            let b = try bm(vm, a)
            b.pixels = [UInt32](repeating: UInt32(bitPattern: Int32(truncatingIfNeeded: RealGfx.argb(fromLong: vm.aJ(a, 4)))), count: Int(b.width) * Int(b.height)); b.encoded = nil; touched(b)
        }
        n("Bitmap", "nativeRowBytes(J)I") { vm, a in let b = try bm(vm, a); vm.ret(b.width * RealGfx.bytesPerPixel(b.config)) }
        n("Bitmap", "nativeConfig(J)I") { vm, a in vm.ret(try bm(vm, a).config) }
        n("Bitmap", "nativeGetPixel(JII)I") { vm, a in
            let b = try bm(vm, a); let x = Int(vm.aI(a, 2)), y = Int(vm.aI(a, 3))
            guard let p = b.pixels, x >= 0, y >= 0, x < Int(b.width), y < Int(b.height) else { vm.ret(Int32(0)); return }
            vm.ret(Int32(bitPattern: p[y * Int(b.width) + x]))
        }
        n("Bitmap", "nativeGetColor(JII)J") { vm, a in
            let b = try bm(vm, a); let x = Int(vm.aI(a, 2)), y = Int(vm.aI(a, 3))
            guard let p = b.pixels, x >= 0, y >= 0, x < Int(b.width), y < Int(b.height) else { vm.ret(Int64(0)); return }
            vm.ret(Int64(p[y * Int(b.width) + x]) << 32)   // sRGB の色の long
        }
        // nativeGetPixels(bitmap, pixels, offset, stride, x, y, w, h)
        n("Bitmap", "nativeGetPixels(J[IIIIIII)V") { vm, a in
            let b = try bm(vm, a)
            guard let arr = vm.aR(a, 2) as? VMArray else { return }
            let src = RealGfx.ensurePixels(b), bw = Int(b.width)
            let off = Int(vm.aI(a, 3)), st = Int(vm.aI(a, 4)), x0 = Int(vm.aI(a, 5)), y0 = Int(vm.aI(a, 6)), w = Int(vm.aI(a, 7)), h = Int(vm.aI(a, 8))
            for y in 0..<h { for x in 0..<w {
                let k = off + y * st + x
                if k >= 0 && k < arr.count { arr.p[k] = Int64(Int32(bitPattern: src[(y0 + y) * bw + x0 + x])) }
            } }
        }
        n("Bitmap", "nativeSetPixel(JIII)V") { vm, a in
            let b = try bm(vm, a); let x = Int(vm.aI(a, 2)), y = Int(vm.aI(a, 3))
            guard x >= 0, y >= 0, x < Int(b.width), y < Int(b.height) else { return }
            var p = RealGfx.ensurePixels(b); p[y * Int(b.width) + x] = UInt32(bitPattern: vm.aI(a, 4)); b.pixels = p; b.encoded = nil; touched(b)
        }
        n("Bitmap", "nativeSetPixels(J[IIIIIII)V") { vm, a in
            let b = try bm(vm, a)
            guard let arr = vm.aR(a, 2) as? VMArray else { return }
            var p = RealGfx.ensurePixels(b); let bw = Int(b.width)
            let off = Int(vm.aI(a, 3)), st = Int(vm.aI(a, 4)), x0 = Int(vm.aI(a, 5)), y0 = Int(vm.aI(a, 6)), w = Int(vm.aI(a, 7)), h = Int(vm.aI(a, 8))
            for y in 0..<h { for x in 0..<w {
                let k = off + y * st + x
                if k >= 0 && k < arr.count { p[(y0 + y) * bw + x0 + x] = UInt32(truncatingIfNeeded: arr.p[k]) }
            } }
            b.pixels = p; b.encoded = nil; touched(b)
        }
        // Buffer との写し（Skia の N32 = メモリの上で R G B A、アルファを掛けた値）
        func heapBuf(_ vm: VM, _ buf: VMObject) -> (VMArray, Int, Int)? {
            guard let hb = vm.fieldR(buf, "hb") as? VMArray else { return nil }
            return (hb, Int(vm.fieldI(buf, "offset")), Int(vm.fieldI(buf, "position")))
        }
        func premulBytes(_ v: UInt32) -> [UInt8] {
            let al = v >> 24
            func m(_ c: UInt32) -> UInt8 { UInt8((c * al + 127) / 255) }
            return [m((v >> 16) & 0xff), m((v >> 8) & 0xff), m(v & 0xff), UInt8(al)]
        }
        n("Bitmap", "nativeCopyPixelsToBuffer(JLjava/nio/Buffer;)V") { vm, a in
            let b = try bm(vm, a)
            guard let buf = vm.aR(a, 2), let (hb, off, pos) = heapBuf(vm, buf) else { vm.logOnce("copyPixelsToBuffer: direct の Buffer は未対応"); return }
            let src = RealGfx.ensurePixels(b)
            let isByte = hb.cls.name == "[B"
            for (i, v) in src.enumerated() {
                let by = premulBytes(v)
                if isByte { for k in 0..<4 { let j = off + pos + i * 4 + k; if j < hb.count { hb.p[j] = Int64(Int8(bitPattern: by[k])) } } }
                else { let j = off + pos + i; if j < hb.count { hb.p[j] = Int64(Int32(bitPattern: UInt32(by[0]) | UInt32(by[1]) << 8 | UInt32(by[2]) << 16 | UInt32(by[3]) << 24)) } }
            }
        }
        n("Bitmap", "nativeCopyPixelsFromBuffer(JLjava/nio/Buffer;)V") { vm, a in
            let b = try bm(vm, a)
            guard let buf = vm.aR(a, 2), let (hb, off, pos) = heapBuf(vm, buf) else { vm.logOnce("copyPixelsFromBuffer: direct の Buffer は未対応"); return }
            var p = RealGfx.ensurePixels(b)
            let isByte = hb.cls.name == "[B"
            for i in 0..<p.count {
                var by = [UInt8](repeating: 0, count: 4)
                if isByte { for k in 0..<4 { let j = off + pos + i * 4 + k; if j < hb.count { by[k] = UInt8(truncatingIfNeeded: hb.p[j]) } } }
                else { let j = off + pos + i; if j < hb.count { let u = UInt32(truncatingIfNeeded: hb.p[j]); by = [UInt8(u & 0xff), UInt8((u >> 8) & 0xff), UInt8((u >> 16) & 0xff), UInt8(u >> 24)] } }
                let al = UInt32(by[3])
                func un(_ c: UInt8) -> UInt32 { al == 0 ? 0 : min(255, (UInt32(c) * 255 + al / 2) / al) }
                p[i] = al << 24 | un(by[0]) << 16 | un(by[1]) << 8 | un(by[2])
            }
            b.pixels = p; b.encoded = nil; touched(b)
        }
        n("Bitmap", "nativeGenerationId(J)I") { vm, a in vm.ret(try bm(vm, a).genId) }
        n("Bitmap", "nativeGetAllocationByteCount(J)I") { vm, a in let b = try bm(vm, a); vm.ret(b.width * b.height * RealGfx.bytesPerPixel(b.config)) }
        n("Bitmap", "nativeGetAshmemFD(J)I") { vm, _ in vm.ret(Int32(-1)) }
        n("Bitmap", "nativeIsBackedByAshmem(J)Z") { vm, _ in vm.ret(false) }
        n("Bitmap", "nativeHasAlpha(J)Z") { vm, a in vm.ret(try bm(vm, a).hasAlpha) }
        n("Bitmap", "nativeSetHasAlpha(JZZ)V") { vm, a in let b = try bm(vm, a); b.hasAlpha = vm.aI(a, 2) != 0; b.premul = vm.aI(a, 3) != 0 }
        n("Bitmap", "nativeIsPremultiplied(J)Z") { vm, a in vm.ret(try bm(vm, a).premul) }
        n("Bitmap", "nativeSetPremultiplied(JZ)V") { vm, a in try bm(vm, a).premul = vm.aI(a, 2) != 0 }
        n("Bitmap", "nativeHasMipMap(J)Z") { vm, a in vm.ret(try bm(vm, a).mipmap) }
        n("Bitmap", "nativeSetHasMipMap(JZ)V") { vm, a in try bm(vm, a).mipmap = vm.aI(a, 2) != 0 }
        n("Bitmap", "nativeIsImmutable(J)Z") { vm, a in vm.ret(!(try bm(vm, a).mutable)) }
        n("Bitmap", "nativeSetImmutable(J)V") { vm, a in try bm(vm, a).mutable = false }
        n("Bitmap", "nativePrepareToDraw(J)V") { _, _ in }
        n("Bitmap", "nativeSameAs(JJ)Z") { vm, a in
            let x = try bm(vm, a), y = try bm(vm, a, 2)
            vm.ret(x === y || (x.width == y.width && x.height == y.height && x.config == y.config && RealGfx.ensurePixels(x) == RealGfx.ensurePixels(y)))
        }
        n("Bitmap", "nativeExtractAlpha(JJ[I)Landroid/graphics/Bitmap;") { vm, a in
            let s = try bm(vm, a)
            let b = SBitmap(width: s.width, height: s.height, config: 1)
            b.pixels = RealGfx.ensurePixels(s).map { $0 & 0xff00_0000 }
            if let off = vm.aR(a, 4) as? VMArray, off.count >= 2 { off.p[0] = 0; off.p[1] = 0 }
            vm.ret(try vm.javaBitmap(b))
        }
        n("Bitmap", "nativeComputeColorSpace(J)Landroid/graphics/ColorSpace;") { vm, a in
            vm.ret(try bm(vm, a).config == 1 ? nil : try vm.srgbColorSpace())
        }
        n("Bitmap", "nativeSetColorSpace(JJ)V") { vm, a in try bm(vm, a).colorSpace = vm.aJ(a, 2) }
        n("Bitmap", "nativeIsSRGB(J)Z") { vm, _ in vm.ret(true) }
        n("Bitmap", "nativeIsSRGBLinear(J)Z") { vm, _ in vm.ret(false) }
        n("Bitmap", "nativeGetSourceId(J)J") { vm, a in vm.ret(try bm(vm, a).sourceId) }
        n("Bitmap", "nativeSetSourceId(JJ)V") { vm, a in try bm(vm, a).sourceId = vm.aJ(a, 2) }
        n("Bitmap", "nativeHasGainmap(J)Z") { vm, _ in vm.ret(false) }
        n("Bitmap", "nativeExtractGainmap(J)Landroid/graphics/Gainmap;") { vm, _ in vm.ret(nil as VMObject?) }
        n("Bitmap", "nativeSetGainmap(JJ)V") { _, _ in }
        n("Bitmap", "nativeGetHardwareBuffer(J)Landroid/hardware/HardwareBuffer;") { vm, _ in vm.ret(nil as VMObject?) }
        n("Bitmap", "nativeWrapHardwareBufferBitmap(Landroid/hardware/HardwareBuffer;J)Landroid/graphics/Bitmap;") { vm, _ in vm.ret(nil as VMObject?) }
        // Parcel: プロセスは 1 つなので、Bitmap の番号を書く（本物は画素を blob で）
        n("Bitmap", "nativeWriteToParcel(JILandroid/os/Parcel;)Z") { vm, a in
            guard let p = vm.aR(a, 3) else { vm.ret(false); return }
            try vm.invokeVirtual(p, "writeLong(J)V", args: [.int(vm.aJ(a, 0)), .int(0)])
            try vm.invokeVirtual(p, "writeInt(I)V", args: [.int(Int64(vm.aI(a, 2)))])
            vm.ret(true)
        }
        n("Bitmap", "nativeCreateFromParcel(Landroid/os/Parcel;)Landroid/graphics/Bitmap;") { vm, a in
            guard let p = vm.aR(a, 0) else { vm.ret(nil as VMObject?); return }
            try vm.invokeVirtual(p, "readLong()J"); let h = vm.retP
            try vm.invokeVirtual(p, "readInt()I"); let dens = Int32(truncatingIfNeeded: vm.retP)
            guard let s = RealGfx.bitmap(h) else { vm.ret(nil as VMObject?); return }
            let b = SBitmap(width: s.width, height: s.height, config: s.config)
            b.pixels = s.pixels; b.encoded = s.encoded; b.hasAlpha = s.hasAlpha; b.premul = s.premul; b.mutable = s.mutable
            if s.onPage {
                GfxOut.emit(["BC", String(b.id), String(s.id), String(b.width), String(b.height)])
                b.onPage = true; RealGfx.bitmapSent[b.id] = b.genId
            }
            vm.ret(try vm.javaBitmap(b, density: dens))
        }

        // MARK: 画像を読む
        /// BitmapFactory の本体（本物の doDecode）
        func doDecode(_ vm: VM, _ bytes: [UInt8], _ padding: VMObject?, _ opts: VMObject?) throws -> VMObject? {
            var sample: Int32 = 1, justBounds = false, mutable = false, scale: Float = 1
            var config: Int32 = 5
            if let o = opts {
                sample = max(1, vm.fieldI(o, "inSampleSize"))
                justBounds = vm.fieldI(o, "inJustDecodeBounds") != 0
                mutable = vm.fieldI(o, "inMutable") != 0
                vm.setFieldI(o, "outWidth", -1); vm.setFieldI(o, "outHeight", -1)
                vm.setFieldR(o, "outMimeType", nil)
                if let pc = vm.fieldR(o, "inPreferredConfig") {
                    try vm.invokeVirtual(pc, "ordinal()I")
                    // Config の並び: ALPHA_8 RGB_565 ARGB_4444 ARGB_8888 RGBA_F16 HARDWARE RGBA_1010102
                    let nativeOf: [Int32] = [1, 3, 4, 5, 6, 7, 8]
                    let ord = Int(vm.retP)
                    if ord < nativeOf.count { config = nativeOf[ord] }
                    if config == 4 || config == 7 { config = 5 }
                }
                if vm.fieldI(o, "inScaled") != 0 {
                    let d = vm.fieldI(o, "inDensity"), t = vm.fieldI(o, "inTargetDensity"), s = vm.fieldI(o, "inScreenDensity")
                    if d != 0 && t != 0 && d != s { scale = Float(t) / Float(d) }
                }
            }
            guard let src = SImageSource(bytes) else { return nil }
            var w = src.w / Int(sample), h = src.h / Int(sample)
            if scale != 1 { w = Int(Float(w) * scale + 0.5); h = Int(Float(h) * scale + 0.5) }
            if let o = opts {
                vm.setFieldI(o, "outWidth", Int32(w)); vm.setFieldI(o, "outHeight", Int32(h))
                vm.setFieldR(o, "outMimeType", vm.str(src.mime))
                let cfgC = try vm.findClass("Landroid/graphics/Bitmap$Config;"); try vm.ensureInit(cfgC)
                _ = try vm.invoke(cfgC.findMethod("nativeToConfig(I)Landroid/graphics/Bitmap$Config;")!, args: [.int(Int64(config))])
                vm.setFieldR(o, "outConfig", vm.retR)
                vm.setFieldR(o, "outColorSpace", try vm.srgbColorSpace())
            }
            var nine = src.nine
            if var np = nine, w != src.w || h != src.h {
                np.scale(Float(w) / Float(src.w), Float(h) / Float(src.h), w, h); nine = np
            }
            if let p = padding {
                let pd = nine?.padding ?? (-1, -1, -1, -1)
                vm.setFieldI(p, "left", pd.0); vm.setFieldI(p, "top", pd.1); vm.setFieldI(p, "right", pd.2); vm.setFieldI(p, "bottom", pd.3)
            }
            if justBounds { return nil }
            let b = src.bitmap(w, h, config: config)
            b.mutable = mutable
            return try vm.javaBitmap(b, chunk: nine?.chunk, insets: try nine.flatMap { try vm.insetStruct($0, scale: scale) })
        }
        let BF = "BitmapFactory"
        n(BF, "nativeDecodeStream(Ljava/io/InputStream;[BLandroid/graphics/Rect;Landroid/graphics/BitmapFactory$Options;JJ)Landroid/graphics/Bitmap;") { vm, a in
            let s = try vm.nn(vm.aR(a, 0))
            vm.ret(try doDecode(vm, try vm.readAll(s, vm.aR(a, 1)), vm.aR(a, 2), vm.aR(a, 3)))
        }
        n(BF, "nativeDecodeByteArray([BIILandroid/graphics/BitmapFactory$Options;JJ)Landroid/graphics/Bitmap;") { vm, a in
            vm.ret(try doDecode(vm, vm.byteArray(vm.aR(a, 0), Int(vm.aI(a, 1)), Int(vm.aI(a, 2))), nil, vm.aR(a, 3)))
        }
        n(BF, "nativeDecodeAsset(JLandroid/graphics/Rect;Landroid/graphics/BitmapFactory$Options;JJ)Landroid/graphics/Bitmap;") { vm, a in
            guard let (d, _) = FWNative.asset[vm.aJ(a, 0)] else { vm.ret(nil as VMObject?); return }
            vm.ret(try doDecode(vm, d, vm.aR(a, 2), vm.aR(a, 3)))
        }
        n(BF, "nativeDecodeFileDescriptor(Ljava/io/FileDescriptor;Landroid/graphics/Rect;Landroid/graphics/BitmapFactory$Options;JJ)Landroid/graphics/Bitmap;") { vm, a in
            // FileDescriptor から読む: FileInputStream を作って全部読む
            let c = try vm.findClass("Ljava/io/FileInputStream;"); try vm.ensureInit(c)
            let fis = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(Ljava/io/FileDescriptor;)V")!, args: [.ref(fis), .ref(vm.aR(a, 0))])
            vm.ret(try doDecode(vm, try vm.readAll(fis, nil), vm.aR(a, 1), vm.aR(a, 2)))
        }
        n(BF, "nativeIsSeekable(Ljava/io/FileDescriptor;)Z") { vm, _ in vm.ret(true) }

        // ImageDecoder
        let ID = "ImageDecoder"
        func newDecoder(_ vm: VM, _ bytes: [UInt8], _ source: VMObject?) throws -> VMObject {
            guard let src = SImageSource(bytes) else {
                // 本物: ImageDecoder.DecodeException（Error.SOURCE_MALFORMED_DATA = 3? → throwDecodeException）
                throw try vm.makeThrow("Ljava/io/IOException;", "Failed to create image decoder with message 'unimplemented'Input contained an error.")
            }
            let h = RealGfx.newHandle(src)
            let c = try vm.findClass(G + ID + ";"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            let animated = src.mime == "image/gif" && bytes.count > 0
            _ = try vm.invoke(c.findMethod("<init>(JIIZZ)V")!, args: [.ref(o), .int(h), .int(0), .int(Int64(src.w)), .int(Int64(src.h)), .int(animated ? 0 : 0), .int(src.nine != nil ? 1 : 0)])
            _ = source
            return o
        }
        n(ID, "nCreate(Ljava/io/InputStream;[BZLandroid/graphics/ImageDecoder$Source;)Landroid/graphics/ImageDecoder;") { vm, a in
            let s = try vm.nn(vm.aR(a, 0))
            vm.ret(try newDecoder(vm, try vm.readAll(s, vm.aR(a, 1)), vm.aR(a, 3)))
        }
        n(ID, "nCreate([BIIZLandroid/graphics/ImageDecoder$Source;)Landroid/graphics/ImageDecoder;") { vm, a in
            vm.ret(try newDecoder(vm, vm.byteArray(vm.aR(a, 0), Int(vm.aI(a, 1)), Int(vm.aI(a, 2))), vm.aR(a, 4)))
        }
        n(ID, "nCreate(JZLandroid/graphics/ImageDecoder$Source;)Landroid/graphics/ImageDecoder;") { vm, a in
            guard let (d, _) = FWNative.asset[vm.aJ(a, 0)] else { throw try vm.makeThrow("Ljava/io/IOException;", "asset がありません") }
            vm.ret(try newDecoder(vm, d, vm.aR(a, 3)))
        }
        n(ID, "nCreate(Ljava/nio/ByteBuffer;IIZLandroid/graphics/ImageDecoder$Source;)Landroid/graphics/ImageDecoder;") { vm, a in
            let bb = try vm.nn(vm.aR(a, 0))
            let pos = Int(vm.aI(a, 1)), lim = Int(vm.aI(a, 2))
            var d: [UInt8]
            if let (hb, off, _) = heapBuf(vm, bb) { d = (0..<(lim - pos)).map { UInt8(truncatingIfNeeded: hb.p[off + pos + $0]) } }
            else { let (addr, _) = try vm.bufferAddress(bb); d = NativeMem.read(addr + Int64(pos), lim - pos) ?? [] }
            vm.ret(try newDecoder(vm, d, vm.aR(a, 4)))
        }
        n(ID, "nCreate(Ljava/io/FileDescriptor;JZLandroid/graphics/ImageDecoder$Source;)Landroid/graphics/ImageDecoder;") { vm, a in
            let c = try vm.findClass("Ljava/io/FileInputStream;"); try vm.ensureInit(c)
            let fis = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(Ljava/io/FileDescriptor;)V")!, args: [.ref(fis), .ref(vm.aR(a, 0))])
            var d = try vm.readAll(fis, nil)
            let skip = Int(vm.aJ(a, 1)); if skip > 0 && skip < d.count { d = Array(d[skip...]) }
            vm.ret(try newDecoder(vm, d, vm.aR(a, 4)))
        }
        // nDecodeBitmap(ptr, decoder, postProcess, w, h, crop, mutable, allocator, unpremul, conserve, alphaMask, colorSpace, extended, limit)
        n(ID, "nDecodeBitmap(JLandroid/graphics/ImageDecoder;ZIILandroid/graphics/Rect;ZIZZZJZJ)Landroid/graphics/Bitmap;") { vm, a in
            guard let src = RealGfx.handles[vm.aJ(a, 0)] as? SImageSource else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "ImageDecoder がありません") }
            var w = Int(vm.aI(a, 4)), h = Int(vm.aI(a, 5))
            if w <= 0 || h <= 0 { w = src.w; h = src.h }
            let b = src.bitmap(w, h, config: vm.aI(a, 11) != 0 ? 1 : 5)
            b.mutable = vm.aI(a, 7) != 0
            b.premul = vm.aI(a, 9) == 0
            var nine = src.nine
            if var np = nine, w != src.w || h != src.h { np.scale(Float(w) / Float(src.w), Float(h) / Float(src.h), w, h); nine = np }
            // 切り抜き
            if let crop = vm.aR(a, 6), let px = b.pixels {
                let l = Int(vm.fieldI(crop, "left")), t = Int(vm.fieldI(crop, "top")), r = Int(vm.fieldI(crop, "right")), bo = Int(vm.fieldI(crop, "bottom"))
                let cw = max(0, r - l), ch = max(0, bo - t)
                var out = [UInt32](repeating: 0, count: cw * ch)
                for y in 0..<ch { for x in 0..<cw {
                    let sx = l + x, sy = t + y
                    if sx >= 0 && sy >= 0 && sx < w && sy < h { out[y * cw + x] = px[sy * w + sx] }
                } }
                b.pixels = out; b.width = Int32(cw); b.height = Int32(ch)
                nine = nil
            }
            let scale = Float(w) / Float(max(1, src.w))
            let bmp = try vm.javaBitmap(b, chunk: nine?.chunk, insets: try nine.flatMap { try vm.insetStruct($0, scale: scale) })
            if vm.aI(a, 3) != 0, let dec = vm.aR(a, 2) {
                // PostProcessor: Canvas を作って decoder.postProcessAndRelease(canvas) を呼ぶ
                let cc = try vm.findClass(G + "Canvas;"); try vm.ensureInit(cc)
                let canvas = vm.newObject(cc)
                _ = try vm.invoke(cc.findMethod("<init>(Landroid/graphics/Bitmap;)V")!, args: [.ref(canvas), .ref(bmp)])
                try vm.invokeVirtual(dec, "postProcessAndRelease(Landroid/graphics/Canvas;)I", args: [.ref(canvas)])
            }
            vm.ret(bmp)
        }
        n(ID, "nGetSampledSize(JI)Landroid/util/Size;") { vm, a in
            guard let src = RealGfx.handles[vm.aJ(a, 0)] as? SImageSource else { vm.ret(nil as VMObject?); return }
            let s = max(1, Int(vm.aI(a, 2)))
            let c = try vm.findClass("Landroid/util/Size;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(II)V")!, args: [.ref(o), .int(Int64((src.w + s - 1) / s)), .int(Int64((src.h + s - 1) / s))])
            vm.ret(o)
        }
        n(ID, "nGetPadding(JLandroid/graphics/Rect;)V") { vm, a in
            guard let r = vm.aR(a, 2) else { return }
            let pd = (RealGfx.handles[vm.aJ(a, 0)] as? SImageSource)?.nine?.padding ?? (-1, -1, -1, -1)
            vm.setFieldI(r, "left", pd.0); vm.setFieldI(r, "top", pd.1); vm.setFieldI(r, "right", pd.2); vm.setFieldI(r, "bottom", pd.3)
        }
        n(ID, "nClose(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n(ID, "nGetMimeType(J)Ljava/lang/String;") { vm, a in vm.ret((RealGfx.handles[vm.aJ(a, 0)] as? SImageSource)?.mime ?? "") }
        n(ID, "nGetColorSpace(J)Landroid/graphics/ColorSpace;") { vm, _ in vm.ret(try vm.srgbColorSpace()) }

        // NinePatch
        n("NinePatch", "isNinePatchChunk([B)Z") { vm, a in
            guard let arr = vm.aR(a, 0) as? VMArray, arr.count >= 32 else { vm.ret(false); return }
            vm.ret(Int8(truncatingIfNeeded: arr.p[0]) != -1)
        }
        n("NinePatch", "validateNinePatchChunk([B)J") { vm, a in
            guard let arr = vm.aR(a, 0) as? VMArray, arr.count >= 32 else { throw try vm.makeThrow("Ljava/lang/RuntimeException;", "invalid nine-patch chunk") }
            let c = (0..<arr.count).map { UInt8(truncatingIfNeeded: arr.p[$0]) }
            let nx = Int(c[1]), ny = Int(c[2]), nc = Int(c[3])
            guard c.count >= 32 + 4 * (nx + ny + nc) else { throw try vm.makeThrow("Ljava/lang/RuntimeException;", "invalid nine-patch chunk") }
            let ch = NinePatchChunk()
            ch.xDivs = (0..<nx).map { NinePatchInfo.le32(c, 32 + 4 * $0) }
            ch.yDivs = (0..<ny).map { NinePatchInfo.le32(c, 32 + 4 * (nx + $0)) }
            ch.padding = (NinePatchInfo.le32(c, 12), NinePatchInfo.le32(c, 20), NinePatchInfo.le32(c, 16), NinePatchInfo.le32(c, 24))
            ch.colors = (0..<nc).map { UInt32(bitPattern: NinePatchInfo.le32(c, 32 + 4 * (nx + ny + $0))) }
            vm.ret(RealGfx.newHandle(ch))
        }
        n("NinePatch", "nativeFinalize(J)V") { vm, a in RealGfx.handles[vm.aJ(a, 0)] = nil }
        n("NinePatch", "nativeGetTransparentRegion(JJLandroid/graphics/Rect;)J") { vm, _ in vm.ret(Int64(0)) }
    }
}
