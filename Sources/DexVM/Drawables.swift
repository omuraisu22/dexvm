// Drawables.swift — 画像（res/drawable）をページで出せる形にする
//
// ページへ送る形（「画像の印」）:
//   f:ファイルの場所      APK の中の PNG・JPEG・WebP・GIF（ページが dv_asset で中身をもらう）
//   s:<svg …>             ベクター画像（vector の XML を SVG に書き直したもの）
//   c:CSS                 色・shape（角の丸い四角など）を CSS で
// 大きさ（dp）も一緒に返す（画像そのものの大きさ。わからなければ 0）

public struct DrawableSpec {
    public var code: String
    public var width: Float
    public var height: Float
}

extension AndroidEnv {
    /// 値（@drawable/xxx・@color/xxx・#色）を画像の印にする
    func drawable(_ v: ResValue, depth: Int = 0) -> DrawableSpec? {
        guard depth < 6 else { return nil }
        var id: UInt32? = nil
        var val = v
        if case .ref(let r) = v { id = r; val = res?.values[r] ?? .null }
        switch val {
        case .color(let c): return DrawableSpec(code: "c:background:" + cssColor(Int32(bitPattern: c)), width: 0, height: 0)
        case .ref: return drawable(res?.resolve(val) ?? .null, depth: depth + 1)
        case .string(let path):
            let lower = path.lowercased()
            if lower.hasSuffix(".xml") {
                guard let bytes = try? apk.read(path), let xml = try? BinaryXml.parse(bytes) else { return nil }
                return xmlDrawable(xml, depth: depth)
            }
            guard let bytes = try? apk.read(path) else { return nil }
            let (w, h) = imageSize(bytes)
            // 画像の dpi → dp（xhdpi の 96px = 48dp）
            var dpi = id.flatMap { res?.densities[$0] } ?? 0
            if dpi == 0xffff { dpi = 320 }   // nodpi は拡大しない（画面の点 = 絵の点。この端末は 2 倍）
            else if dpi == 0 || dpi >= 0xfffe { dpi = 160 }
            let scale = 160 / Float(dpi)
            return DrawableSpec(code: "f:" + path, width: Float(w) * scale, height: Float(h) * scale)
        default:
            if let c = color(val) { return DrawableSpec(code: "c:background:" + cssColor(c), width: 0, height: 0) }
            return nil
        }
    }

    /// SVG の絵（s:…）の塗り・線の色を全部 c にする（Android の tint。SRC_IN と同じ見た目）
    func tintSpec(_ code: String, _ c: Int32) -> String {
        guard code.hasPrefix("s:") else { return code }
        let col = Array(cssColor(c).utf8), src = Array(code.utf8)
        let keys: [[UInt8]] = [Array("fill=\"".utf8), Array("stroke=\"".utf8)]
        var out: [UInt8] = []; var i = 0
        func at(_ k: [UInt8]) -> Bool { i + k.count <= src.count && Array(src[i..<i + k.count]) == k }
        while i < src.count {
            if let k = keys.first(where: at) {
                out += k; i += k.count
                var j = i; while j < src.count && src[j] != 34 { j += 1 }
                let val = Array(src[i..<j])
                out += val == Array("none".utf8) ? val : col; i = j
            } else { out.append(src[i]); i += 1 }
        }
        return String(decoding: out, as: UTF8.self)
    }

    func cssColor(_ c: Int32) -> String {
        let u = UInt32(bitPattern: c)
        let a = Float((u >> 24) & 255) / 255
        return "rgba(\((u >> 16) & 255),\((u >> 8) & 255),\(u & 255),\(Float(Int(a * 1000)) / 1000))"
    }

    /// 色（res/color の selector XML も。状態の無い item の色を使う）
    func colorDeep(_ v: ResValue) -> Int32? {
        if let c = color(v) { return c }
        let r = res?.resolve(v) ?? v
        if case .string(let path) = r, path.hasSuffix(".xml"), let b = try? apk.read(path), let x = try? BinaryXml.parse(b) {
            let items = x.children.filter { $0.name == "item" }
            let plain = items.last { item in !item.attrs.contains { $0.name.hasPrefix("state_") } } ?? items.last
            if let item = plain, let cv = item.attr("color"), var c = colorDeep(cv) {
                if case .float(let a)? = item.attr("alpha") {
                    let u = UInt32(bitPattern: c)
                    c = Int32(bitPattern: (UInt32(Float(u >> 24) * a) << 24) | (u & 0xffffff))
                }
                return c
            }
        }
        return nil
    }

    func xmlDrawable(_ x: XmlElement, depth: Int) -> DrawableSpec? {
        switch x.name {
        case "vector": return vectorToSvg(x)
        case "shape": return shapeToCss(x)
        case "selector", "animated-selector":
            // ふだんの状態（state_ の無い item）を使う
            let items = x.children.filter { $0.name == "item" }
            let plain = items.last { item in !item.attrs.contains { $0.name.hasPrefix("state_") && $0.value.description != "false" } } ?? items.last
            guard let it = plain else { return nil }
            if let d = it.attr("drawable") { return drawable(d, depth: depth + 1) }
            if let c = it.children.first { return xmlDrawable(c, depth: depth + 1) }
            return nil
        case "layer-list":
            // いちばん下の層だけ（簡単のため）
            for it in x.children where it.name == "item" {
                if let d = it.attr("drawable") { return drawable(d, depth: depth + 1) }
                if let c = it.children.first { return xmlDrawable(c, depth: depth + 1) }
            }
            return nil
        case "inset", "scale", "clip", "rotate":
            if let d = x.attr("drawable") { return drawable(d, depth: depth + 1) }
            if let c = x.children.first { return xmlDrawable(c, depth: depth + 1) }
            return nil
        case "bitmap", "nine-patch":
            return x.attr("src").flatMap { drawable($0, depth: depth + 1) }
        case "ripple":
            // 押したときの波は無し。中身（item）だけ
            for it in x.children where it.name == "item" && it.attr("id")?.description != "@0x102002e" {
                if let d = it.attr("drawable") { return drawable(d, depth: depth + 1) }
                if let c = it.children.first { return xmlDrawable(c, depth: depth + 1) }
            }
            return nil
        case "adaptive-icon":
            // 前景だけ（背景は色のことが多い）
            for part in ["foreground", "background"] {
                if let it = x.children.first(where: { $0.name == part }) {
                    if let d = it.attr("drawable") { return drawable(d, depth: depth + 1) }
                    if let c = it.children.first { return xmlDrawable(c, depth: depth + 1) }
                }
            }
            return nil
        case "color":
            return x.attr("color").flatMap { colorDeep($0) }.map { DrawableSpec(code: "c:background:" + cssColor($0), width: 0, height: 0) }
        default:
            return nil
        }
    }

    /// <shape> → CSS（色・枠・角の丸み・丸）
    func shapeToCss(_ x: XmlElement) -> DrawableSpec {
        var css: [String] = []
        var w: Float = 0, h: Float = 0
        let kind: Int32 = x.attr("shape").flatMap { if case .int(let i) = $0 { return i } else { return nil } } ?? 0   // 0 四角 1 丸 2 線 3 輪
        for c in x.children {
            switch c.name {
            case "solid":
                if let v = c.attr("color"), let col = colorDeep(v) { css.append("background:" + cssColor(col)) }
            case "stroke":
                let sw = c.attr("width").flatMap { dimen($0) } ?? 1
                if let v = c.attr("color"), let col = colorDeep(v) {
                    let dashed = (c.attr("dashWidth").flatMap { dimen($0) } ?? 0) > 0
                    css.append("border:\(sw)px \(dashed ? "dashed" : "solid") " + cssColor(col))
                }
            case "corners":
                let r = c.attr("radius").flatMap { dimen($0) } ?? 0
                let tl = c.attr("topLeftRadius").flatMap { dimen($0) } ?? r
                let tr = c.attr("topRightRadius").flatMap { dimen($0) } ?? r
                let br = c.attr("bottomRightRadius").flatMap { dimen($0) } ?? r
                let bl = c.attr("bottomLeftRadius").flatMap { dimen($0) } ?? r
                css.append("border-radius:\(tl)px \(tr)px \(br)px \(bl)px")
            case "gradient":
                let a = c.attr("startColor").flatMap { colorDeep($0) }, b = c.attr("endColor").flatMap { colorDeep($0) }
                let m = c.attr("centerColor").flatMap { colorDeep($0) }
                let angle = c.attr("angle").flatMap { v -> Float? in
                    switch v { case .float(let f): return f; case .int(let i): return Float(i); default: return nil } } ?? 0
                if let a = a, let b = b {
                    let stops = [a] + (m.map { [$0] } ?? []) + [b]
                    let isRadial = c.attr("type").map { $0.description == "1" } ?? false
                    css.append(isRadial ? "background:radial-gradient(" + stops.map { cssColor($0) }.joined(separator: ",") + ")"
                                        : "background:linear-gradient(\(90 - angle)deg," + stops.map { cssColor($0) }.joined(separator: ",") + ")")
                }
            case "size":
                w = c.attr("width").flatMap { dimen($0) } ?? 0
                h = c.attr("height").flatMap { dimen($0) } ?? 0
            case "padding": break
            default: break
            }
        }
        if kind == 1 { css.append("border-radius:50%") }
        css.append("background-clip:padding-box")
        return DrawableSpec(code: "c:" + css.joined(separator: ";"), width: w, height: h)
    }

    /// <vector> → SVG
    func vectorToSvg(_ x: XmlElement) -> DrawableSpec {
        let w = x.attr("width").flatMap { dimen($0) } ?? 24
        let h = x.attr("height").flatMap { dimen($0) } ?? 24
        func num(_ v: ResValue?) -> Float? {
            switch v { case .float(let f)?: return f; case .int(let i)?: return Float(i); case .dimen(let f, _)?: return f; default: return nil }
        }
        let vw = num(x.attr("viewportWidth")) ?? w, vh = num(x.attr("viewportHeight")) ?? h
        // tint（色をまとめて変える）。テーマの色（?attr）はわからないので黒っぽい灰色にする
        var tint: Int32? = nil
        if let t = x.attr("tint") {
            if case .attr = t { tint = Int32(bitPattern: 0x8a00_0000) } else { tint = colorDeep(t) }
        }
        func colorAttr(_ v: ResValue?) -> String? {
            guard let v = v else { return nil }
            if let t = tint { return cssColor(t) }
            if case .attr = v { return cssColor(Int32(bitPattern: 0xff00_0000)) }
            return colorDeep(v).map { cssColor($0) }
        }
        func esc(_ s: String) -> String {
            var o = ""
            for ch in s { switch ch { case "<": o += "&lt;"; case ">": o += "&gt;"; case "&": o += "&amp;"; case "\"": o += "&quot;"; default: o.append(ch) } }
            return o
        }
        func body(_ el: XmlElement) -> String {
            var o = ""
            for c in el.children {
                switch c.name {
                case "path":
                    guard case .string(let d)? = c.attr("pathData") else { continue }
                    var a = "<path d=\"\(esc(d))\""
                    a += " fill=\"\(colorAttr(c.attr("fillColor")) ?? "none")\""
                    if let fa = num(c.attr("fillAlpha")) { a += " fill-opacity=\"\(fa)\"" }
                    if let sc = colorAttr(c.attr("strokeColor")) {
                        a += " stroke=\"\(sc)\" stroke-width=\"\(num(c.attr("strokeWidth")) ?? 0)\""
                        if let sa = num(c.attr("strokeAlpha")) { a += " stroke-opacity=\"\(sa)\"" }
                        if case .int(let cap)? = c.attr("strokeLineCap") { a += " stroke-linecap=\"\(["butt", "round", "square"][Int(min(max(cap, 0), 2))])\"" }
                        if case .int(let j)? = c.attr("strokeLineJoin") { a += " stroke-linejoin=\"\(["miter", "round", "bevel"][Int(min(max(j, 0), 2))])\"" }
                    }
                    if case .int(let ft)? = c.attr("fillType"), ft == 1 { a += " fill-rule=\"evenodd\"" }
                    o += a + "/>"
                case "group":
                    let tx = num(c.attr("translateX")) ?? 0, ty = num(c.attr("translateY")) ?? 0
                    let rot = num(c.attr("rotation")) ?? 0
                    let px = num(c.attr("pivotX")) ?? 0, py = num(c.attr("pivotY")) ?? 0
                    let sx = num(c.attr("scaleX")) ?? 1, sy = num(c.attr("scaleY")) ?? 1
                    let tr = "translate(\(tx + px) \(ty + py)) rotate(\(rot)) scale(\(sx) \(sy)) translate(\(-px) \(-py))"
                    o += "<g transform=\"\(tr)\">" + body(c) + "</g>"
                case "clip-path":
                    break   // 切り抜きは無視（たいていは見た目に影響しない）
                default: break
                }
            }
            return o
        }
        let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(w)\" height=\"\(h)\" viewBox=\"0 0 \(vw) \(vh)\">" + body(x) + "</svg>"
        return DrawableSpec(code: "s:" + svg, width: w, height: h)
    }
}

/// 画像ファイルの大きさ（px）を頭のところだけ読んで調べる
func imageSize(_ b: [UInt8]) -> (Int, Int) {
    func be32(_ o: Int) -> Int { o + 3 < b.count ? Int(b[o]) << 24 | Int(b[o + 1]) << 16 | Int(b[o + 2]) << 8 | Int(b[o + 3]) : 0 }
    func be16(_ o: Int) -> Int { o + 1 < b.count ? Int(b[o]) << 8 | Int(b[o + 1]) : 0 }
    func le16(_ o: Int) -> Int { o + 1 < b.count ? Int(b[o]) | Int(b[o + 1]) << 8 : 0 }
    func le24(_ o: Int) -> Int { o + 2 < b.count ? Int(b[o]) | Int(b[o + 1]) << 8 | Int(b[o + 2]) << 16 : 0 }
    if b.count > 24 && b[0] == 0x89 && b[1] == 0x50 { return (be32(16), be32(20)) }                 // PNG
    if b.count > 10 && b[0] == 0x47 && b[1] == 0x49 { return (le16(6), le16(8)) }                    // GIF
    if b.count > 30 && b[0] == 0x52 && b[1] == 0x49 && b[8] == 0x57 {                               // WebP
        if b[12] == 0x56 && b[13] == 0x50 && b[14] == 0x38 {
            if b[15] == 0x20 { return (le16(26) & 0x3fff, le16(28) & 0x3fff) }                    // VP8
            if b[15] == 0x4c { let v = Int(b[21]) | Int(b[22]) << 8 | Int(b[23]) << 16 | Int(b[24]) << 24
                               return ((v & 0x3fff) + 1, ((v >> 14) & 0x3fff) + 1) }               // VP8L
            if b[15] == 0x58 { return (le24(24) + 1, le24(27) + 1) }                               // VP8X
        }
    }
    if b.count > 4 && b[0] == 0xff && b[1] == 0xd8 {                                                // JPEG
        var o = 2
        while o + 9 < b.count {
            guard b[o] == 0xff else { o += 1; continue }
            let m = b[o + 1]
            if m >= 0xc0 && m <= 0xcf && m != 0xc4 && m != 0xc8 && m != 0xcc { return (be16(o + 7), be16(o + 5)) }
            o += 2 + be16(o + 2)
        }
    }
    return (0, 0)
}
