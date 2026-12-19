import CThreads
// RealCanvas.swift — android.graphics.Canvas・BaseCanvas の native（本物では hwui の SkiaCanvas）
// DexVM では Skia で画素を塗る代わりに、描く命令をページへ送る（ページの canvas 2D が描く）。
// 行列と切り抜きは Swift でも持つ（getClipBounds・quickReject・getMatrix に答えるため）。
//
// 命令の流れ（GfxOut）: 命令は \u{1e} 区切り、項目は \u{1f} 区切り。
//   T 番号 幅 高さ           … 描く先（Bitmap の番号。0 番台は窓）
//   S / R                    … save / restore（ページの ctx.save・restore）
//   M a b c d e f            … 行列（ctx.setTransform）
//   C 形 op …               … 切り抜き（形: r 長方形・p 道。op: 0 外す・1 重ねる）
//   L alpha l t r b          … saveLayer（ページは別の canvas に描いて restore で重ねる）
//   描く: r 長方形・o 楕円・rr 角丸・c 円・a 弧・l 線・ls 線たち・pt 点たち・p 道・k 色で塗る・pa 全部塗る・g 文字・b 画像
//   塗り方（Paint）は最後の項目に「色,形,太さ,端,角,旗,影…」

#if canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#endif

/// ページへ送る描画の命令
public enum GfxOut {
    nonisolated(unsafe) static var ops: [String] = []
    nonisolated(unsafe) static var target: Int64 = -1
    nonisolated(unsafe) static var fontsSent: Set<Int32> = []
    nonisolated(unsafe) static var count = 0
    static func emit(_ parts: [String]) { ops.append(parts.joined(separator: "\u{1f}")); count += 1 }
    static func f(_ v: Float) -> String {
        if v == v.rounded() && abs(v) < 1e7 { return String(Int(v)) }
        return String(Float(Int(v * 100).signum() == 0 && v != 0 ? v : (v * 100).rounded() / 100))
    }
    /// 溜めた命令を取り出す（ページへ送る時）
    /// 画像の中身（BI・BP の鍵）
    public static func blob(_ key: String) -> [UInt8]? { RealGfx.blobs[key] }
    public static var blobKeys: [String] { Array(RealGfx.blobs.keys) }
    /// ページが受け取った画像の中身を消す（ページの方で覚えている）
    public static func dropBlob(_ key: String) { RealGfx.blobs[key] = nil }
    public static func take() -> String { let s = ops.joined(separator: "\u{1e}"); ops = []; return s }
}

/// Bitmap（本物では SkBitmap + 画素。DexVM では画素はページの canvas にある）
final class SBitmap {
    var width: Int32, height: Int32
    var config: Int32            // Bitmap.Config の native の番号（ARGB_8888 = 5 など）
    var hasAlpha = true, premul = true, mutable = true, mipmap = false
    var density: Int32 = 0
    var colorSpace: Int64 = 0
    var genId: Int32 = 1
    var sourceId: Int64 = -1
    /// 画像のファイル（BitmapFactory で読んだもの）: ページはこれを絵にする
    var encoded: [UInt8]? = nil
    /// Swift で持つ画素（setPixels などで書いたもの。ARGB）
    var pixels: [UInt32]? = nil
    /// ページの canvas がこの絵の本当の中身を持っている（Canvas で描いた後）。Swift の pixels は古いので、ページへ送り直さない
    var onPage = false
    let id: Int64
    nonisolated(unsafe) static var nextId: Int64 = 1000
    init(width: Int32, height: Int32, config: Int32) {
        self.width = width; self.height = height; self.config = config
        SBitmap.nextId += 1; id = SBitmap.nextId
    }
    /// 窓（Surface）の描き先。番号は 1〜999（ページはこの番号の窓の canvas に描く）
    init(window: Int64, width: Int32, height: Int32) {
        self.width = width; self.height = height; config = 5; id = window
    }
}

final class SCanvas {
    struct State { var m: [Float]; var clip: (Float, Float, Float, Float); var layer: Bool }
    var bitmap: SBitmap?
    var stack: [State]
    /// ページの ctx の save の深さごとの、送った行列
    var sent: [[Float]?] = [nil]
    var hcText = false
    init(_ b: SBitmap?) {
        bitmap = b
        let w = Float(b?.width ?? 0), h = Float(b?.height ?? 0)
        stack = [State(m: [1, 0, 0, 0, 1, 0, 0, 0, 1], clip: (0, 0, w, h), layer: false)]
    }
    var top: State { get { stack[stack.count - 1] } set { stack[stack.count - 1] = newValue } }
    var mat: SkMat { let s = SkMat(); s.m = top.m; return s }
    func reset(_ b: SBitmap?) {
        bitmap = b
        stack = [State(m: [1, 0, 0, 0, 1, 0, 0, 0, 1], clip: (0, 0, Float(b?.width ?? 0), Float(b?.height ?? 0)), layer: false)]
        sent = [nil]
    }

    /// この canvas の描く先にする（必要なら T を送る）
    func begin() {
        let id = bitmap?.id ?? 0
        // Bitmap に描く時: 先にページへ今の中身を送る（後で drawBitmap の時に送ると、描いた絵を古い画素で消してしまう）
        if let b = bitmap, id >= 1000, !b.onPage || RealGfx.bitmapSent[id] != b.genId {
            RealGfx.sendBitmap(b)
            b.onPage = true
        }
        if GfxOut.target != id {
            GfxOut.target = id
            GfxOut.emit(["T", String(id), String(bitmap?.width ?? 0), String(bitmap?.height ?? 0)])
            // 描く先が変わったら、ページの状態は先の canvas のものなので、行列をもう一度送る
            for i in 0..<sent.count { sent[i] = nil }
        }
        if sent[sent.count - 1] != top.m {
            let m = top.m
            GfxOut.emit(["M", GfxOut.f(m[0]), GfxOut.f(m[3]), GfxOut.f(m[1]), GfxOut.f(m[4]), GfxOut.f(m[2]), GfxOut.f(m[5])])
            sent[sent.count - 1] = m
        }
    }
    func save(layer: Bool = false) -> Int32 {
        let n = Int32(stack.count)
        stack.append(top); stack[stack.count - 1].layer = layer
        if !layer { begin(); GfxOut.emit(["S"]) }
        sent.append(sent.last ?? nil)
        return n
    }
    func restore() -> Bool {
        guard stack.count > 1 else { return false }
        begin()
        GfxOut.emit([top.layer ? "LR" : "R"])
        stack.removeLast(); sent.removeLast()
        return true
    }
    func clipRect(_ l: Float, _ t: Float, _ r: Float, _ b: Float, op: Int32) {
        begin()
        GfxOut.emit(["C", "r", String(op), GfxOut.f(l), GfxOut.f(t), GfxOut.f(r), GfxOut.f(b)])
        if op == 1 {
            let d = mat.mapRect(l, t, r, b), c = top.clip
            top.clip = (max(c.0, d.0), max(c.1, d.1), min(c.2, d.2), min(c.3, d.3))
            if top.clip.2 < top.clip.0 || top.clip.3 < top.clip.1 { top.clip = (0, 0, 0, 0) }
        }
    }
    var clipEmpty: Bool { top.clip.2 <= top.clip.0 || top.clip.3 <= top.clip.1 }
}

extension RealGfx {
    /// メモリの手がかりの 1 行（Java の物の数・配列・native の物・絵）
    static func memoryLine() -> String {
        var bitmaps = 0, px = 0, enc = 0
        for (_, o) in handles {
            if let b = o as? SBitmap { bitmaps += 1; px += (b.pixels?.count ?? 0) * 4; enc += b.encoded?.count ?? 0 }
        }
        var line = "[mem] Java の物 \(VMStats.objects) 個・配列 \(VMStats.arrayBytes >> 20) MB・native の物 \(handles.count) 個・絵 \(bitmaps) 枚（画素 \(px >> 20) MB・画像ファイル \(enc >> 20) MB）"
        if NativeMem.pagesRead > 0 { line += "・端末のファイルを使う所だけ読んだ 64KB の数 \(NativeMem.pagesRead)" }
        if FWBytes.pagesRead > 0 { line += "・資源の表（resources.arsc）を使う所だけ読んだ 64KB の数 \(FWBytes.pagesRead)" }
        var m = [Int64](repeating: 0, count: 36)
        m.withUnsafeMutableBufferPointer { dexvm_malloc_stats($0.baseAddress!) }
        if m[3] > 0 {
            // malloc で使用中の量と、wasm のメモリの大きさ（差はすき間）。大きさの段ごとの多い順に 4 つ
            let top = (0..<32).map { ($0, m[4 + $0]) }.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.prefix(4)
            let fmt: (Int) -> String = { b in b >= 20 ? "\(1 << (b - 20))MB" : b >= 10 ? "\(1 << (b - 10))KB" : "\(1 << b)B" }
            line += "\n[mem] malloc 使用中 \(m[0] >> 20) MB（\(m[1]) 個、いちばん多い時 \(m[2] >> 20) MB）・wasm のメモリ \(m[3] >> 20) MB・大きさ別: "
                + top.map { "\(fmt($0.0))台 \($0.1 >> 20) MB" }.joined(separator: "・")
            var big = [Int64](repeating: 0, count: 256)
            let nb = Int(big.withUnsafeMutableBufferPointer { dexvm_malloc_big($0.baseAddress!, 256) })
            let bs = big.prefix(nb).sorted(by: >)
            line += "\n[mem] 1MB 以上の塊 \(nb) 個（合計 \(bs.reduce(0, +) >> 20) MB）: " + bs.prefix(24).map { "\($0 >> 20).\((($0 & 0xfffff) * 10) >> 20)" }.joined(separator: " ")
            let bl = MemSample.bigLine(top: 4)
            if !bl.isEmpty { line += "\n[mem] 4MB 以上の塊の中身: " + bl }
            // 256B〜1MB の段で多い 2 つは、何の塊か（Swift の型の印で分ける。4 個に 1 個を見た推定）
            var mids: [(Int, Int64)] = []
            for b in 8..<20 where m[4 + b] >= Int64(4 << 20) { mids.append((b, m[4 + b])) }
            mids.sort { $0.1 > $1.1 }
            for (b, v) in mids.prefix(2) {
                let t = MemSample.line(lo: Int64(1) << b, hi: Int64(1) << (b + 1), top: 4)
                if !t.isEmpty { line += "\n[mem] \(fmt(b))台（\(v >> 20) MB）の中身: " + t }
            }
        }
        line += "\n[mem] 多い型: " + GCReg.histogram(top: 8)
        line += "\n" + GCReg.stringLine(top: 3)
        return line
    }
    static func canvas(_ h: Int64) -> SCanvas { handles[h] as! SCanvas }
    static func bitmap(_ h: Int64) -> SBitmap? { handles[h] as? SBitmap }
    /// 塗り方を文字にする: 色,形,太さ,端,角,旗,影,shader,maskfilter,xfermode,colorFilter,pathEffect
    static func paintSpec(_ h: Int64) -> String {
        guard h != 0 else { return "ff000000,0,0,0,0,1" }
        let p = paint(h)
        var s = [String(UInt32(bitPattern: p.color), radix: 16), String(p.style), GfxOut.f(p.strokeWidth), String(p.cap), String(p.join), String(p.flags)]
        if let sh = p.shadow { s.append("\(GfxOut.f(sh.radius)) \(GfxOut.f(sh.dx)) \(GfxOut.f(sh.dy)) \(String(UInt32(bitPattern: sh.color), radix: 16))") } else { s.append("") }
        if p.shader != 0 { sendShaderBitmaps(p.shader) }
        s.append(p.shader != 0 ? shaderSpec(p.shader) : "")
        s.append(p.maskFilter != 0 ? maskSpec(p.maskFilter) : "")
        s.append(p.xfermode != 3 ? String(p.xfermode) : "")
        s.append(p.colorFilter != 0 ? colorFilterSpec(p.colorFilter) : "")
        s.append(p.pathEffect != 0 ? pathEffectSpec(p.pathEffect) : "")
        s.append(GfxOut.f(p.strokeMiter))
        while s.last == "" { s.removeLast() }
        return s.joined(separator: ",")
    }
    // shader などは作られた時の中身を文字で持つ（RealShader.swift）
    nonisolated(unsafe) static var specs: [Int64: String] = [:]
    static func shaderSpec(_ h: Int64) -> String { specs[h] ?? "" }
    static func maskSpec(_ h: Int64) -> String { specs[h] ?? "" }
    static func colorFilterSpec(_ h: Int64) -> String { specs[h] ?? "" }
    static func pathEffectSpec(_ h: Int64) -> String { specs[h] ?? "" }

    /// 道を文字にする（conic は 3 次ベジェに直す）
    static func pathSpec(_ p: SkPath) -> String {
        var out: [String] = [p.fillType & 1 == 1 ? "e" : "n"]
        var pi = 0, wi = 0
        var last: (Float, Float) = (0, 0)
        func P(_ q: (Float, Float)) -> String { GfxOut.f(q.0) + " " + GfxOut.f(q.1) }
        for v in p.verbs {
            switch v {
            case .move: last = p.pts[pi]; out.append("M " + P(last)); pi += 1
            case .line: last = p.pts[pi]; out.append("L " + P(last)); pi += 1
            case .quad: out.append("Q " + P(p.pts[pi]) + " " + P(p.pts[pi + 1])); last = p.pts[pi + 1]; pi += 2
            case .conic:
                let c = p.pts[pi], e = p.pts[pi + 1], w = p.weights[wi]
                let k = 4 * w / (3 * (1 + w))
                let c1 = (last.0 + (c.0 - last.0) * k, last.1 + (c.1 - last.1) * k)
                let c2 = (e.0 + (c.0 - e.0) * k, e.1 + (c.1 - e.1) * k)
                out.append("C " + P(c1) + " " + P(c2) + " " + P(e)); last = e; pi += 2; wi += 1
            case .cubic: out.append("C " + P(p.pts[pi]) + " " + P(p.pts[pi + 1]) + " " + P(p.pts[pi + 2])); last = p.pts[pi + 2]; pi += 3
            case .close: out.append("Z")
            }
        }
        return out.joined(separator: " ")
    }
}

extension VM {
    func installRealCanvas() {
        let CV = "Landroid/graphics/Canvas;", BC = "Landroid/graphics/BaseCanvas;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[CV, default: [:]][sig] = f }
        func d(_ sig: String, _ f: @escaping NativeFn) { natives[BC, default: [:]][sig] = f }
        func C(_ vm: VM, _ a: Int) -> SCanvas { RealGfx.canvas(vm.aJ(a, 0)) }
        func F(_ vm: VM, _ a: Int, _ i: Int) -> Float { vm.aF(a, i) }
        func fs(_ v: [Float]) -> [String] { v.map(GfxOut.f) }

        // CanvasProperty（RenderThread で動かす値。本物は hwui の CanvasPropertyPrimitive・CanvasPropertyPaint）。
        // ソフトウェアで描く時は使われないので、値を持つだけ
        final class SCanvasPropF { var v: Float; init(_ v: Float) { self.v = v } }
        final class SCanvasPropP { var paint: SPaint; init(_ p: SPaint) { paint = p } }
        natives["Landroid/graphics/CanvasProperty;", default: [:]]["nCreateFloat(F)J"] = { vm, a in vm.ret(RealGfx.newHandle(SCanvasPropF(vm.aF(a, 0)))) }
        natives["Landroid/graphics/CanvasProperty;", default: [:]]["nCreatePaint(J)J"] = { vm, a in vm.ret(RealGfx.newHandle(SCanvasPropP(RealGfx.paint(vm.aJ(a, 0))))) }
        n("nGetNativeFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        n("nInitRaster(J)J") { vm, a in vm.ret(RealGfx.newHandle(SCanvas(RealGfx.bitmap(vm.aJ(a, 0))))) }
        n("nSetBitmap(JJ)V") { vm, a in C(vm, a).reset(RealGfx.bitmap(vm.aJ(a, 2))) }
        n("nFreeCaches()V") { _, _ in }
        n("nFreeTextLayoutCaches()V") { _, _ in }
        n("nSetDrawFilter(JJ)V") { _, _ in }
        n("nIsHighContrastText(J)Z") { vm, a in vm.ret(C(vm, a).hcText) }
        n("nIsOpaque(J)Z") { vm, a in vm.ret(!(C(vm, a).bitmap?.hasAlpha ?? true)) }
        n("nGetWidth(J)I") { vm, a in vm.ret(C(vm, a).bitmap?.width ?? 0) }
        n("nGetHeight(J)I") { vm, a in vm.ret(C(vm, a).bitmap?.height ?? 0) }
        n("nGetSaveCount(J)I") { vm, a in vm.ret(Int32(C(vm, a).stack.count)) }
        n("nSave(JI)I") { vm, a in vm.ret(C(vm, a).save()) }
        // saveLayer(l, t, r, b, paint): 透明度は paint の色の alpha
        n("nSaveLayer(JFFFFJ)I") { vm, a in
            let c = C(vm, a); c.begin()
            let ph = vm.aJ(a, 6)
            let alpha = ph != 0 ? (UInt32(bitPattern: RealGfx.paint(ph).color) >> 24) : 255
            let n = c.save(layer: true)
            GfxOut.emit(["L", String(alpha), GfxOut.f(F(vm, a, 2)), GfxOut.f(F(vm, a, 3)), GfxOut.f(F(vm, a, 4)), GfxOut.f(F(vm, a, 5)), ph != 0 ? RealGfx.paintSpec(ph) : ""])
            vm.ret(n)
        }
        n("nSaveLayerAlpha(JFFFFI)I") { vm, a in
            let c = C(vm, a); c.begin()
            let n = c.save(layer: true)
            GfxOut.emit(["L", String(vm.aI(a, 6) & 0xff), GfxOut.f(F(vm, a, 2)), GfxOut.f(F(vm, a, 3)), GfxOut.f(F(vm, a, 4)), GfxOut.f(F(vm, a, 5))])
            vm.ret(n)
        }
        n("nSaveUnclippedLayer(JIIII)I") { vm, a in
            let c = C(vm, a); c.begin()
            let n = c.save(layer: true)
            GfxOut.emit(["L", "255", String(vm.aI(a, 2)), String(vm.aI(a, 3)), String(vm.aI(a, 4)), String(vm.aI(a, 5))])
            vm.ret(n)
        }
        n("nRestoreUnclippedLayer(JIJ)V") { vm, a in
            let c = C(vm, a), to = Int(vm.aI(a, 2))
            while c.stack.count > max(1, to) { _ = c.restore() }
        }
        n("nRestore(J)Z") { vm, a in vm.ret(C(vm, a).restore()) }
        n("nRestoreToCount(JI)V") { vm, a in
            let c = C(vm, a), to = Int(vm.aI(a, 2))
            while c.stack.count > max(1, to) { _ = c.restore() }
        }
        n("nTranslate(JFF)V") { vm, a in let c = C(vm, a); let m = c.mat; m.pre(SkMat.translate(F(vm, a, 2), F(vm, a, 3))); c.top.m = m.m }
        n("nScale(JFF)V") { vm, a in let c = C(vm, a); let m = c.mat; m.pre(SkMat.scale(F(vm, a, 2), F(vm, a, 3))); c.top.m = m.m }
        n("nRotate(JF)V") { vm, a in let c = C(vm, a); let m = c.mat; m.pre(SkMat.rotate(F(vm, a, 2))); c.top.m = m.m }
        n("nSkew(JFF)V") { vm, a in let c = C(vm, a); let m = c.mat; m.pre(SkMat.skew(F(vm, a, 2), F(vm, a, 3))); c.top.m = m.m }
        n("nConcat(JJ)V") { vm, a in let c = C(vm, a); let h = vm.aJ(a, 2); guard h != 0 else { return }; let m = c.mat; m.pre(RealGfx.mat(h).m); c.top.m = m.m }
        n("nConcat(J[F)V") { vm, a in
            let c = C(vm, a)
            guard let arr = vm.aR(a, 2) as? VMArray else { return }
            // 4×4 の行列（列ごと）から 3×3 を取る
            let v = (0..<16).map { Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[$0])) }
            let m3: [Float] = [v[0], v[4], v[12], v[1], v[5], v[13], v[3], v[7], v[15]]
            let m = c.mat; m.pre(m3); c.top.m = m.m
        }
        n("nSetMatrix(JJ)V") { vm, a in
            let c = C(vm, a), h = vm.aJ(a, 2)
            c.top.m = h != 0 ? RealGfx.mat(h).m : [1, 0, 0, 0, 1, 0, 0, 0, 1]
        }
        n("nGetMatrix(JJ)V") { vm, a in RealGfx.mat(vm.aJ(a, 2)).m = C(vm, a).top.m }
        n("nClipRect(JFFFFI)Z") { vm, a in
            let c = C(vm, a)
            c.clipRect(F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5), op: vm.aI(a, 6))
            vm.ret(!c.clipEmpty)
        }
        n("nClipPath(JJI)Z") { vm, a in
            let c = C(vm, a), p = RealGfx.path(vm.aJ(a, 2)), op = vm.aI(a, 4)
            c.begin()
            GfxOut.emit(["C", "p", String(op), RealGfx.pathSpec(p)])
            if op == 1 {
                let b = p.bounds, d = c.mat.mapRect(b.0, b.1, b.2, b.3), k = c.top.clip
                c.top.clip = (max(k.0, d.0), max(k.1, d.1), min(k.2, d.2), min(k.3, d.3))
                if c.clipEmpty { c.top.clip = (0, 0, 0, 0) }
            }
            vm.ret(!c.clipEmpty)
        }
        n("nClipShader(JJI)V") { vm, a in
            let c = C(vm, a); c.begin()
            GfxOut.emit(["C", "s", String(vm.aI(a, 4)), RealGfx.shaderSpec(vm.aJ(a, 2))])
        }
        n("nGetClipBounds(JLandroid/graphics/Rect;)Z") { vm, a in
            let c = C(vm, a)
            let k = c.top.clip
            let dev = (k.0.rounded(.down), k.1.rounded(.down), k.2.rounded(.up), k.3.rounded(.up))
            var r: (Float, Float, Float, Float) = (0, 0, 0, 0)
            let ok = !c.clipEmpty
            if ok, let inv = c.mat.inverted() {
                let im = SkMat(); im.m = inv
                r = im.mapRect(dev.0, dev.1, dev.2, dev.3)
            }
            if let o = vm.aR(a, 2) {
                vm.setFieldI(o, "left", Int32(r.0.rounded())); vm.setFieldI(o, "top", Int32(r.1.rounded()))
                vm.setFieldI(o, "right", Int32(r.2.rounded())); vm.setFieldI(o, "bottom", Int32(r.3.rounded()))
            }
            vm.ret(ok)
        }
        func reject(_ c: SCanvas, _ l: Float, _ t: Float, _ r: Float, _ b: Float) -> Bool {
            if c.clipEmpty || r <= l || b <= t { return true }
            let d = c.mat.mapRect(l, t, r, b), k = c.top.clip
            return d.2 <= k.0 || d.0 >= k.2 || d.3 <= k.1 || d.1 >= k.3
        }
        n("nQuickReject(JFFFF)Z") { vm, a in vm.ret(reject(C(vm, a), F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5))) }
        n("nQuickReject(JJ)Z") { vm, a in let b = RealGfx.path(vm.aJ(a, 2)).bounds; vm.ret(reject(C(vm, a), b.0, b.1, b.2, b.3)) }

        // 描く（引数: canvas J = 0・1、そのあと）
        func draw(_ vm: VM, _ a: Int, _ parts: [String]) { let c = C(vm, a); c.begin(); GfxOut.emit(parts) }
        d("nDrawColor(JII)V") { vm, a in draw(vm, a, ["k", String(UInt32(bitPattern: vm.aI(a, 2)), radix: 16), String(vm.aI(a, 3))]) }
        d("nDrawColor(JJJI)V") { vm, a in draw(vm, a, ["k", String(UInt32(bitPattern: RealGfx.argb(fromLong: vm.aJ(a, 4))), radix: 16), String(vm.aI(a, 6))]) }
        d("nDrawPaint(JJ)V") { vm, a in draw(vm, a, ["pa", RealGfx.paintSpec(vm.aJ(a, 2))]) }
        d("nDrawPoint(JFFJ)V") { vm, a in draw(vm, a, ["pt"] + fs([F(vm, a, 2), F(vm, a, 3)]) + [RealGfx.paintSpec(vm.aJ(a, 4))]) }
        func floats(_ vm: VM, _ o: VMObject?, _ off: Int, _ n: Int) -> [String] {
            guard let arr = o as? VMArray else { return [] }
            return (off..<min(arr.count, off + n)).map { GfxOut.f(Float(bitPattern: UInt32(truncatingIfNeeded: arr.p[$0]))) }
        }
        d("nDrawPoints(J[FIIJ)V") { vm, a in draw(vm, a, ["pts", floats(vm, vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))).joined(separator: " "), RealGfx.paintSpec(vm.aJ(a, 5))]) }
        d("nDrawLine(JFFFFJ)V") { vm, a in draw(vm, a, ["l"] + fs([F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5)]) + [RealGfx.paintSpec(vm.aJ(a, 6))]) }
        d("nDrawLines(J[FIIJ)V") { vm, a in draw(vm, a, ["ls", floats(vm, vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))).joined(separator: " "), RealGfx.paintSpec(vm.aJ(a, 5))]) }
        d("nDrawRect(JFFFFJ)V") { vm, a in draw(vm, a, ["r"] + fs([F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5)]) + [RealGfx.paintSpec(vm.aJ(a, 6))]) }
        d("nDrawOval(JFFFFJ)V") { vm, a in draw(vm, a, ["o"] + fs([F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5)]) + [RealGfx.paintSpec(vm.aJ(a, 6))]) }
        d("nDrawCircle(JFFFJ)V") { vm, a in draw(vm, a, ["c"] + fs([F(vm, a, 2), F(vm, a, 3), F(vm, a, 4)]) + [RealGfx.paintSpec(vm.aJ(a, 5))]) }
        d("nDrawArc(JFFFFFFZJ)V") { vm, a in
            draw(vm, a, ["a"] + fs([F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5), F(vm, a, 6), F(vm, a, 7)]) + [String(vm.aI(a, 8)), RealGfx.paintSpec(vm.aJ(a, 9))])
        }
        d("nDrawRoundRect(JFFFFFFJ)V") { vm, a in
            draw(vm, a, ["rr"] + fs([F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5), F(vm, a, 6), F(vm, a, 7)]) + [RealGfx.paintSpec(vm.aJ(a, 8))])
        }
        d("nDrawDoubleRoundRect(JFFFFFFFFFFFFJ)V") { vm, a in
            let p = SkPath(); p.fillType = 1
            let o = (0..<6).map { F(vm, a, 2 + $0) }, i = (0..<6).map { F(vm, a, 8 + $0) }
            p.addRoundRect(o[0], o[1], o[2], o[3], [o[4], o[5], o[4], o[5], o[4], o[5], o[4], o[5]], ccw: false)
            p.addRoundRect(i[0], i[1], i[2], i[3], [i[4], i[5], i[4], i[5], i[4], i[5], i[4], i[5]], ccw: false)
            draw(vm, a, ["p", RealGfx.pathSpec(p), RealGfx.paintSpec(vm.aJ(a, 14))])
        }
        d("nDrawDoubleRoundRect(JFFFF[FFFFF[FJ)V") { vm, a in
            func radii(_ o: VMObject?) -> [Float] { (o as? VMArray).map { r in (0..<8).map { Float(bitPattern: UInt32(truncatingIfNeeded: r.p[$0])) } } ?? [Float](repeating: 0, count: 8) }
            let p = SkPath(); p.fillType = 1
            p.addRoundRect(F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5), radii(vm.aR(a, 6)), ccw: false)
            p.addRoundRect(F(vm, a, 7), F(vm, a, 8), F(vm, a, 9), F(vm, a, 10), radii(vm.aR(a, 11)), ccw: false)
            draw(vm, a, ["p", RealGfx.pathSpec(p), RealGfx.paintSpec(vm.aJ(a, 12))])
        }
        d("nDrawPath(JJJ)V") { vm, a in draw(vm, a, ["p", RealGfx.pathSpec(RealGfx.path(vm.aJ(a, 2))), RealGfx.paintSpec(vm.aJ(a, 4))]) }
        d("nDrawRegion(JJJ)V") { vm, a in
            let p = SkPath()
            for r in RealGfx.region(vm.aJ(a, 2)).rects { p.addRect(Float(r.0), Float(r.1), Float(r.2), Float(r.3), ccw: false) }
            draw(vm, a, ["p", RealGfx.pathSpec(p), RealGfx.paintSpec(vm.aJ(a, 4))])
        }
        d("nPunchHole(JFFFFFFF)V") { vm, a in
            draw(vm, a, ["ph"] + fs([F(vm, a, 2), F(vm, a, 3), F(vm, a, 4), F(vm, a, 5), F(vm, a, 6), F(vm, a, 7), F(vm, a, 8)]))
        }

        // 文字
        func drawText(_ vm: VM, _ a: Int, _ s: [UInt16], _ st: Int, _ en: Int, _ x0: Float, _ y: Float, _ ph: Int64) {
            let c = C(vm, a)
            let p = RealGfx.paint(ph)
            let gl = RealText.layout(p, s, st, en)
            let width = gl.reduce(0) { $0 + $1.advance }
            var x = x0
            if p.align == 1 { x -= width / 2 } else if p.align == 2 { x -= width }
            c.begin()
            // フォントごとに分けて送る: g フォント 大きさ 横の倍率 傾き 太字 x y "字" x y "字" … 塗り方
            var i = 0
            var startX = x
            while i < gl.count {
                let f = gl[i].font
                var parts = ["g", String(f.sourceId), GfxOut.f(p.textSize), GfxOut.f(p.textScaleX), GfxOut.f(p.textSkewX)]
                vm.sendFont(f)
                var items: [String] = []
                while i < gl.count && gl[i].font === f {
                    let g = gl[i]
                    items.append(GfxOut.f(x) + " " + GfxOut.f(y) + " " + String(decoding: s[g.start..<(g.start + g.count)], as: UTF16.self))
                    x += g.advance; i += 1
                }
                parts.append(items.joined(separator: "\u{1d}"))
                parts.append(RealGfx.paintSpec(ph))
                GfxOut.emit(parts)
            }
            // 下線・打ち消し線（本物は hwui の drawTextDecorations）
            if p.flags & (8 | 16) != 0, width > 0 {
                let size = p.textSize
                if p.flags & 8 != 0 {
                    let pos = size / 9, th = max(1, size / 18)
                    GfxOut.emit(["r", GfxOut.f(startX), GfxOut.f(y + pos - th / 2), GfxOut.f(startX + width), GfxOut.f(y + pos + th / 2), RealGfx.solidSpec(p)])
                }
                if p.flags & 16 != 0 {
                    let pos = -size * 0.3, th = max(1, size / 18)
                    GfxOut.emit(["r", GfxOut.f(startX), GfxOut.f(y + pos - th / 2), GfxOut.f(startX + width), GfxOut.f(y + pos + th / 2), RealGfx.solidSpec(p)])
                }
            }
            startX = x
        }
        // nDrawText(canvas, char[], index, count, x, y, bidi, paint)・nDrawText(canvas, String, start, end, x, y, bidi, paint)
        d("nDrawText(J[CIIFFIJ)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 2)), st = Int(vm.aI(a, 3))
            drawText(vm, a, s, st, st + Int(vm.aI(a, 4)), F(vm, a, 5), F(vm, a, 6), vm.aJ(a, 8))
        }
        d("nDrawText(JLjava/lang/String;IIFFIJ)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 2))
            drawText(vm, a, s, Int(vm.aI(a, 3)), Int(vm.aI(a, 4)), F(vm, a, 5), F(vm, a, 6), vm.aJ(a, 8))
        }
        // nDrawTextRun(canvas, text, start, end, contextStart, contextEnd, x, y, isRtl, paint[, measuredText])
        d("nDrawTextRun(J[CIIIIFFZJJ)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 2)), st = Int(vm.aI(a, 3))
            // char[] の版は (index, count, contextIndex, contextCount)
            drawText(vm, a, s, st, st + Int(vm.aI(a, 4)), F(vm, a, 7), F(vm, a, 8), vm.aJ(a, 10))
        }
        d("nDrawTextRun(JLjava/lang/String;IIIIFFZJ)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 2))
            drawText(vm, a, s, Int(vm.aI(a, 3)), Int(vm.aI(a, 4)), F(vm, a, 7), F(vm, a, 8), vm.aJ(a, 10))
        }
        d("nDrawTextOnPath(J[CIIJFFIJ)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 2)), st = Int(vm.aI(a, 3))
            let m = SkMeasure(RealGfx.path(vm.aJ(a, 5)), false)
            let start = m.posTan(F(vm, a, 7)).map { $0.0 } ?? (0, 0)
            drawText(vm, a, s, st, st + Int(vm.aI(a, 4)), start.0, start.1 + F(vm, a, 8), vm.aJ(a, 10))
        }
        d("nDrawTextOnPath(JLjava/lang/String;JFFIJ)V") { vm, a in
            let s = try vm.utf16(vm.aR(a, 2))
            let m = SkMeasure(RealGfx.path(vm.aJ(a, 3)), false)
            let start = m.posTan(F(vm, a, 5)).map { $0.0 } ?? (0, 0)
            drawText(vm, a, s, 0, s.count, start.0, start.1 + F(vm, a, 6), vm.aJ(a, 8))
        }
        // nDrawGlyphs(canvas, glyphIds, positions, glyphOffset, positionOffset, glyphCount, font, paint)
        d("nDrawGlyphs(J[I[FIIIJJ)V") { vm, a in
            guard let ids = vm.aR(a, 2) as? VMArray, let pos = vm.aR(a, 3) as? VMArray, let f = FWFonts.fonts[vm.aJ(a, 7)] else { return }
            let go = Int(vm.aI(a, 4)), po = Int(vm.aI(a, 5)), n = Int(vm.aI(a, 6))
            let c = C(vm, a); c.begin(); vm.sendFont(f)
            let p = RealGfx.paint(vm.aJ(a, 9))
            var items: [String] = []
            for i in 0..<n {
                let cp = RealGfx.codePointOf(f, Int(ids.p[go + i]))
                let x = Float(bitPattern: UInt32(truncatingIfNeeded: pos.p[po + i * 2])), y = Float(bitPattern: UInt32(truncatingIfNeeded: pos.p[po + i * 2 + 1]))
                var u: [UInt16] = []
                if cp >= 0x10000 { let v = cp - 0x10000; u = [UInt16(0xD800 + (v >> 10)), UInt16(0xDC00 + (v & 0x3ff))] } else { u = [UInt16(cp)] }
                items.append(GfxOut.f(x) + " " + GfxOut.f(y) + " " + String(decoding: u, as: UTF16.self))
            }
            GfxOut.emit(["g", String(f.sourceId), GfxOut.f(p.textSize), GfxOut.f(p.textScaleX), GfxOut.f(p.textSkewX), items.joined(separator: "\u{1d}"), RealGfx.paintSpec(vm.aJ(a, 9))])
        }

        // 画像
        // nDrawBitmap(canvas, bitmap, left, top, paint, canvasDensity, screenDensity, bitmapDensity)
        d("nDrawBitmap(JJFFJIII)V") { vm, a in
            guard let b = RealGfx.bitmap(vm.aJ(a, 2)) else { return }
            vm.sendBitmap(b)
            var w = Float(b.width), h = Float(b.height)
            let cd = vm.aI(a, 8), bd = vm.aI(a, 10)
            if cd != 0 && bd != 0 && cd != bd { w = w * Float(cd) / Float(bd); h = h * Float(cd) / Float(bd) }
            let x = F(vm, a, 4), y = F(vm, a, 5)
            draw(vm, a, ["b", String(b.id), "0", "0", String(b.width), String(b.height)] + fs([x, y, x + w, y + h]) + [RealGfx.paintSpec(vm.aJ(a, 6))])
        }
        // nDrawBitmap(canvas, bitmap, srcL, srcT, srcR, srcB, dstL, dstT, dstR, dstB, paint, screenDensity, bitmapDensity)
        d("nDrawBitmap(JJFFFFFFFFJII)V") { vm, a in
            guard let b = RealGfx.bitmap(vm.aJ(a, 2)) else { return }
            vm.sendBitmap(b)
            draw(vm, a, ["b", String(b.id)] + fs((4..<12).map { F(vm, a, $0) }) + [RealGfx.paintSpec(vm.aJ(a, 12))])
        }
        d("nDrawBitmapMatrix(JJJJ)V") { vm, a in
            guard let b = RealGfx.bitmap(vm.aJ(a, 2)) else { return }
            vm.sendBitmap(b)
            let c = C(vm, a)
            _ = c.save()
            let mh = vm.aJ(a, 4)
            if mh != 0 { let m = c.mat; m.pre(RealGfx.mat(mh).m); c.top.m = m.m }
            draw(vm, a, ["b", String(b.id), "0", "0", String(b.width), String(b.height), "0", "0", String(b.width), String(b.height), RealGfx.paintSpec(vm.aJ(a, 6))])
            _ = c.restore()
        }
        // nDrawBitmap(canvas, int[] colors, offset, stride, x, y, width, height, hasAlpha, paint)
        d("nDrawBitmap(J[IIIFFIIZJ)V") { vm, a in
            guard let arr = vm.aR(a, 2) as? VMArray else { return }
            let off = Int(vm.aI(a, 3)), stride = Int(vm.aI(a, 4)), w = Int(vm.aI(a, 7)), h = Int(vm.aI(a, 8))
            let b = SBitmap(width: Int32(w), height: Int32(h), config: 5)
            var px = [UInt32](repeating: 0, count: w * h)
            for y in 0..<h { for x in 0..<w { px[y * w + x] = UInt32(truncatingIfNeeded: arr.p[off + y * stride + x]) } }
            b.pixels = px
            vm.sendBitmap(b)
            let x = F(vm, a, 5), y = F(vm, a, 6)
            draw(vm, a, ["b", String(b.id), "0", "0", String(w), String(h)] + fs([x, y, x + Float(w), y + Float(h)]) + [RealGfx.paintSpec(vm.aJ(a, 10))])
        }
        // nDrawNinePatch(canvas, bitmap, chunk, left, top, right, bottom, paint, screenDensity, bitmapDensity)
        d("nDrawNinePatch(JJJFFFFJII)V") { vm, a in
            guard let b = RealGfx.bitmap(vm.aJ(a, 2)) else { return }
            vm.sendBitmap(b)
            let chunk = RealGfx.handles[vm.aJ(a, 4)] as? NinePatchChunk
            let divs = chunk.map { ($0.xDivs.map(String.init).joined(separator: " "), $0.yDivs.map(String.init).joined(separator: " ")) } ?? ("", "")
            draw(vm, a, ["n9", String(b.id)] + fs([F(vm, a, 6), F(vm, a, 7), F(vm, a, 8), F(vm, a, 9)]) + [divs.0, divs.1, RealGfx.paintSpec(vm.aJ(a, 10))])
        }
        d("nDrawBitmapMesh(JJII[FI[IIJ)V") { vm, a in
            guard let b = RealGfx.bitmap(vm.aJ(a, 2)) else { return }
            vm.sendBitmap(b)
            vm.logOnce("drawBitmapMesh は形を変えずに描きます")
            draw(vm, a, ["b", String(b.id), "0", "0", String(b.width), String(b.height), "0", "0", String(b.width), String(b.height), RealGfx.paintSpec(vm.aJ(a, 10))])
        }
        d("nDrawVertices(JII[FI[FI[II[SIIJ)V") { vm, _ in vm.logOnce("drawVertices はまだ描きません") }
        d("nDrawMesh(JJIJ)V") { vm, _ in vm.logOnce("drawMesh はまだ描きません") }
    }

    /// フォントをページに知らせる（初めての時だけ）: F 番号 場所 ttc の番号 太さ 斜体
    func sendFont(_ f: FWFont) {
        guard !GfxOut.fontsSent.contains(f.sourceId) else { return }
        GfxOut.fontsSent.insert(f.sourceId)
        GfxOut.emit(["F", String(f.sourceId), f.path, String(f.index), String(f.weight), f.italic ? "1" : "0",
                     f.axes.map { "\($0.0) \($0.1)" }.joined(separator: ",")])
        let t = GfxOut.target; GfxOut.target = t
    }
    /// Bitmap の中身をページに知らせる（Swift が画素や画像ファイルを持っているもの。変わった時だけ）
    func sendBitmap(_ b: SBitmap) { RealGfx.sendBitmap(b) }
}
extension RealGfx {
    static func sendBitmap(_ b: SBitmap) {
        if RealGfx.bitmapSent[b.id] == b.genId { return }
        RealGfx.bitmapSent[b.id] = b.genId
        if let e = b.encoded {
            let key = "#bm/\(b.id)"
            RealGfx.blobs[key] = e
            GfxOut.emit(["BI", String(b.id), String(b.width), String(b.height), key])
        } else if let px = b.pixels, let v = px.first, px.allSatisfy({ $0 == v }) {
            // 1 色だけ（作ったばかり・eraseColor）: 画素を送らず、ページで塗る
            GfxOut.emit(["T", String(b.id), String(b.width), String(b.height)])
            GfxOut.emit(["k", String(v, radix: 16), v == 0 ? "0" : "1"])
            GfxOut.target = b.id
        } else if let px = b.pixels {
            let key = "#bm/\(b.id)"
            var bytes = [UInt8](); bytes.reserveCapacity(px.count * 4)
            for v in px { bytes += [UInt8(truncatingIfNeeded: v >> 16), UInt8(truncatingIfNeeded: v >> 8), UInt8(truncatingIfNeeded: v), UInt8(truncatingIfNeeded: v >> 24)] }
            RealGfx.blobs[key] = bytes
            GfxOut.emit(["BP", String(b.id), String(b.width), String(b.height), key])
            // ページは canvas の大きさを入れ直す（状態が消える）ので、描いている Canvas に T と M を送り直させる
            if b.onPage { GfxOut.target = -1 }
        }
    }
}
extension VM {
    func logOnce(_ s: String) {
        if RealGfx.logged.contains(s) { return }
        RealGfx.logged.insert(s); log("[gfx] " + s)
    }
}

extension RealGfx {
    nonisolated(unsafe) static var bitmapSent: [Int64: Int32] = [:]
    /// ページが取りに来る中身（画像のファイル・画素）
    nonisolated(unsafe) static var blobs: [String: [UInt8]] = [:]
    nonisolated(unsafe) static var logged: Set<String> = []
    nonisolated(unsafe) static var reverseCmap: [ObjectIdentifier: [Int: UInt32]] = [:]
    /// 字の番号 → 文字（cmap を逆に引く）
    static func codePointOf(_ f: FWFont, _ g: Int) -> UInt32 {
        let k = ObjectIdentifier(f)
        if let m = reverseCmap[k] { return m[g] ?? 0xFFFD }
        var m: [Int: UInt32] = [:]
        let ranges: [ClosedRange<UInt32>] = [0x20...0x7E, 0xA0...0x24F, 0x370...0x52F, 0x2000...0x2BFF, 0x3000...0x30FF, 0x4E00...0x9FFF, 0xAC00...0xD7A3, 0xFF00...0xFFEF, 0x1F300...0x1FAFF]
        for r in ranges { for cp in r { let gg = f.sfnt.glyph(cp); if gg != 0 && m[gg] == nil { m[gg] = cp } } }
        reverseCmap[k] = m
        return m[g] ?? 0xFFFD
    }
    /// 下線用: 同じ色で塗るだけ
    static func solidSpec(_ p: SPaint) -> String { String(UInt32(bitPattern: p.color), radix: 16) + ",0,0,0,0," + String(p.flags) }
}

/// NinePatch の区切り（RealBitmap.swift で作る）
final class NinePatchChunk {
    var xDivs: [Int32] = [], yDivs: [Int32] = []
    var padding: (Int32, Int32, Int32, Int32) = (0, 0, 0, 0)
    var colors: [UInt32] = []
}
