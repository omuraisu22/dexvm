// RealRenderNode.swift — android.graphics.RenderNode と Camera の native（本物では hwui の RenderNode・RenderProperties と Skia の Sk3DView）
// ソフトウェアで描くときも、View の位置・透明度・回転などは RenderNode に入れて、行列はここで作る。

/// Skia の Sk3DView（3D の回転と、カメラから見た投影）
final class Sk3D {
    /// 4×4 の行列（行ごと）
    var stack: [[Double]] = []
    var m: [Double] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
    var location: (Float, Float, Float) = (0, 0, -8)   // インチ（Skia は 1 インチ = 72）

    static func mul4(_ a: [Double], _ b: [Double]) -> [Double] {
        var r = [Double](repeating: 0, count: 16)
        for i in 0..<4 { for j in 0..<4 { var s = 0.0; for k in 0..<4 { s += a[i * 4 + k] * b[k * 4 + j] }; r[i * 4 + j] = s } }
        return r
    }
    static func rot(_ ax: (Double, Double, Double), _ deg: Float) -> [Double] {
        let t = Double(deg) * .pi / 180, c = cosD(t), s = sinD(t), C = 1 - c
        let (x, y, z) = ax
        return [x * x * C + c, x * y * C - z * s, x * z * C + y * s, 0,
                y * x * C + z * s, y * y * C + c, y * z * C - x * s, 0,
                z * x * C - y * s, z * y * C + x * s, z * z * C + c, 0,
                0, 0, 0, 1]
    }
    func save() { stack.append(m) }
    func restore() { if let s = stack.popLast() { m = s } }
    func rotateX(_ d: Float) { m = Sk3D.mul4(m, Sk3D.rot((1, 0, 0), d)) }
    func rotateY(_ d: Float) { m = Sk3D.mul4(m, Sk3D.rot((0, -1, 0), d)) }
    func rotateZ(_ d: Float) { m = Sk3D.mul4(m, Sk3D.rot((0, 0, 1), d)) }
    func translate(_ x: Float, _ y: Float, _ z: Float) {
        m = Sk3D.mul4(m, [1, 0, 0, Double(x), 0, 1, 0, Double(y), 0, 0, 1, Double(z), 0, 0, 0, 1])
    }
    /// 平面に写す 3×3（Skia の patchToMatrix と同じ結果: y は上向きの座標で回してから戻す）
    func matrix() -> [Float] {
        let d = -Double(location.2) * 72
        // y を反転して回す（F·M·F）
        var r = m
        for (i, j) in [(0, 1), (1, 0), (1, 2), (2, 1), (1, 3)] { r[i * 4 + j] = -r[i * 4 + j] }
        // 平行移動（3 列目）も入れる: (x, y, 0, 1) → (X, Y, Z)
        let a = r[0], b = r[1], tx = r[3], c = r[4], e = r[5], ty = r[7], g = r[8], h = r[9], tz = r[11]
        let out: [Double] = [a, b, tx, c, e, ty, g / d, h / d, (tz + d) / d]
        let w = out[8]
        return (w != 0 ? out.map { $0 / w } : out).map { Float($0) }
    }
}

final class RNode {
    var name = ""
    var left: Int32 = 0, top: Int32 = 0, right: Int32 = 0, bottom: Int32 = 0
    var alpha: Float = 1, elevation: Float = 0
    var translationX: Float = 0, translationY: Float = 0, translationZ: Float = 0
    var rotation: Float = 0, rotationX: Float = 0, rotationY: Float = 0
    var scaleX: Float = 1, scaleY: Float = 1
    var pivotX: Float = 0, pivotY: Float = 0, pivotExplicit = false
    var cameraDistance: Float = -8
    var clipToBounds = true, clipToOutline = false
    var clipBounds: (Int32, Int32, Int32, Int32)? = nil
    var overlapping = true
    var layerType: Int32 = 0, layerPaint: Int64 = 0
    var projectBackwards = false, projectionReceiver = false
    var ambientShadowColor: Int32 = Int32(bitPattern: 0xff000000), spotShadowColor: Int32 = Int32(bitPattern: 0xff000000)
    var allowForceDark = true
    var usageHint: Int32 = 0
    var isTextureView = false
    var animationMatrix: [Float]? = nil, staticMatrix: [Float]? = nil
    var renderEffect: Int64 = 0, backdropEffect: Int64 = 0
    /// 影の形: 0 なし・1 空・2 角丸の長方形・3 道
    var outlineType = 0
    var outlineRect: (Int32, Int32, Int32, Int32) = (0, 0, 0, 0)
    var outlineRadius: Float = 0, outlineAlpha: Float = 0, outlinePath: Int64 = 0
    var reveal: (Bool, Float, Float, Float) = (false, 0, 0, 0)
    var stretch: (Float, Float, Float, Float)? = nil
    /// 描いた中身（ハードウェアの道で使う。今は「あるか」だけ）
    var displayList: AnyObject? = nil
    let uid: Int64
    nonisolated(unsafe) static var nextId: Int64 = 1
    init() { uid = RNode.nextId; RNode.nextId += 1 }

    var width: Int32 { right - left }
    var height: Int32 { bottom - top }

    /// hwui の RenderProperties::updateMatrix
    func transform() -> [Float] {
        let px = pivotExplicit ? pivotX : Float(width) / 2
        let py = pivotExplicit ? pivotY : Float(height) / 2
        let t = SkMat()
        if rotationX == 0 && rotationY == 0 {
            t.m = SkMat.translate(translationX, translationY)
            t.pre(SkMat.rotate(rotation, px, py))
            t.pre(SkMat.scale(scaleX, scaleY, px, py))
        } else {
            t.m = SkMat.scale(scaleX, scaleY, px, py)
            let cam = Sk3D()
            cam.location = (0, 0, cameraDistance)
            cam.rotateX(rotationX); cam.rotateY(rotationY); cam.rotateZ(-rotation)
            let m3 = SkMat(); m3.m = cam.matrix()
            m3.pre(SkMat.translate(-px, -py))
            m3.post(SkMat.translate(px + translationX, py + translationY))
            t.post(m3.m)
        }
        return t.m
    }
    var hasIdentity: Bool { let s = SkMat(); s.m = transform(); return s.isIdentity }
}

extension RealGfx {
    static func node(_ h: Int64) -> RNode { handles[h] as! RNode }
}

extension VM {
    func installRealRenderNode() {
        let RN = "Landroid/graphics/RenderNode;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[RN, default: [:]][sig] = f }
        func N(_ vm: VM, _ a: Int) -> RNode { RealGfx.node(vm.aJ(a, 0)) }
        n("nCreate(Ljava/lang/String;)J") { vm, a in
            let r = RNode(); r.name = (vm.aR(a, 0) as? VMString)?.string ?? ""
            vm.ret(RealGfx.newHandle(r))
        }
        n("nGetNativeFinalizer()J") { vm, _ in vm.ret(Int64(0)) }
        // 数の性質（float）: 変わったら true
        let floats: [(String, ReferenceWritableKeyPath<RNode, Float>)] = [
            ("Alpha", \.alpha), ("Elevation", \.elevation), ("TranslationX", \.translationX), ("TranslationY", \.translationY),
            ("TranslationZ", \.translationZ), ("Rotation", \.rotation), ("RotationX", \.rotationX), ("RotationY", \.rotationY),
            ("ScaleX", \.scaleX), ("ScaleY", \.scaleY), ("CameraDistance", \.cameraDistance),
        ]
        for (k, kp) in floats {
            n("nGet\(k)(J)F") { vm, a in vm.ret(N(vm, a)[keyPath: kp]) }
            n("nSet\(k)(JF)Z") { vm, a in
                var v = vm.aF(a, 2)
                if k == "Alpha" { v = min(max(v, 0), 1) }
                let x = N(vm, a); let ch = x[keyPath: kp] != v; x[keyPath: kp] = v; vm.ret(ch)
            }
        }
        for (k, kp) in [("PivotX", \RNode.pivotX), ("PivotY", \RNode.pivotY)] {
            n("nGet\(k)(J)F") { vm, a in
                let x = N(vm, a)
                vm.ret(x.pivotExplicit ? x[keyPath: kp] : Float(k == "PivotX" ? x.width : x.height) / 2)
            }
            n("nSet\(k)(JF)Z") { vm, a in
                let x = N(vm, a), v = vm.aF(a, 2)
                let ch = x[keyPath: kp] != v || !x.pivotExplicit
                x[keyPath: kp] = v; x.pivotExplicit = true; vm.ret(ch)
            }
        }
        n("nIsPivotExplicitlySet(J)Z") { vm, a in vm.ret(N(vm, a).pivotExplicit) }
        n("nResetPivot(J)Z") { vm, a in let x = N(vm, a); let ch = x.pivotExplicit; x.pivotExplicit = false; vm.ret(ch) }
        let ints: [(String, ReferenceWritableKeyPath<RNode, Int32>)] = [("Left", \.left), ("Top", \.top), ("Right", \.right), ("Bottom", \.bottom),
                                                                      ("AmbientShadowColor", \.ambientShadowColor), ("SpotShadowColor", \.spotShadowColor)]
        for (k, kp) in ints {
            n("nGet\(k)(J)I") { vm, a in vm.ret(N(vm, a)[keyPath: kp]) }
            n("nSet\(k)(JI)Z") { vm, a in let x = N(vm, a), v = vm.aI(a, 2); let ch = x[keyPath: kp] != v; x[keyPath: kp] = v; vm.ret(ch) }
        }
        n("nGetWidth(J)I") { vm, a in vm.ret(N(vm, a).width) }
        n("nGetHeight(J)I") { vm, a in vm.ret(N(vm, a).height) }
        n("nSetLeftTopRightBottom(JIIII)Z") { vm, a in
            let x = N(vm, a)
            let v = (vm.aI(a, 2), vm.aI(a, 3), vm.aI(a, 4), vm.aI(a, 5))
            let ch = (x.left, x.top, x.right, x.bottom) != v
            (x.left, x.top, x.right, x.bottom) = v
            vm.ret(ch)
        }
        n("nOffsetLeftAndRight(JI)Z") { vm, a in let x = N(vm, a), d = vm.aI(a, 2); if d != 0 { x.left += d; x.right += d }; vm.ret(d != 0) }
        n("nOffsetTopAndBottom(JI)Z") { vm, a in let x = N(vm, a), d = vm.aI(a, 2); if d != 0 { x.top += d; x.bottom += d }; vm.ret(d != 0) }
        let bools: [(String, ReferenceWritableKeyPath<RNode, Bool>)] = [("ClipToBounds", \.clipToBounds), ("ClipToOutline", \.clipToOutline),
                                                                      ("AllowForceDark", \.allowForceDark)]
        for (k, kp) in bools {
            n("nGet\(k)(J)Z") { vm, a in vm.ret(N(vm, a)[keyPath: kp]) }
            n("nSet\(k)(JZ)Z") { vm, a in let x = N(vm, a), v = vm.aI(a, 2) != 0; let ch = x[keyPath: kp] != v; x[keyPath: kp] = v; vm.ret(ch) }
        }
        n("nHasOverlappingRendering(J)Z") { vm, a in vm.ret(N(vm, a).overlapping) }
        n("nSetHasOverlappingRendering(JZ)Z") { vm, a in let x = N(vm, a), v = vm.aI(a, 2) != 0; let ch = x.overlapping != v; x.overlapping = v; vm.ret(ch) }
        n("nSetProjectBackwards(JZ)Z") { vm, a in N(vm, a).projectBackwards = vm.aI(a, 2) != 0; vm.ret(true) }
        n("nSetProjectionReceiver(JZ)Z") { vm, a in N(vm, a).projectionReceiver = vm.aI(a, 2) != 0; vm.ret(true) }
        n("nGetLayerType(J)I") { vm, a in vm.ret(N(vm, a).layerType) }
        n("nSetLayerType(JI)Z") { vm, a in let x = N(vm, a), v = vm.aI(a, 2); let ch = x.layerType != v; x.layerType = v; vm.ret(ch) }
        n("nSetLayerPaint(JJ)Z") { vm, a in N(vm, a).layerPaint = vm.aJ(a, 2); vm.ret(true) }
        n("nSetClipBounds(JIIII)Z") { vm, a in N(vm, a).clipBounds = (vm.aI(a, 2), vm.aI(a, 3), vm.aI(a, 4), vm.aI(a, 5)); vm.ret(true) }
        n("nSetClipBoundsEmpty(J)Z") { vm, a in let x = N(vm, a); let ch = x.clipBounds != nil; x.clipBounds = nil; vm.ret(ch) }
        n("nSetOutlineRoundRect(JIIIIFF)Z") { vm, a in
            let x = N(vm, a)
            x.outlineType = 2; x.outlineRect = (vm.aI(a, 2), vm.aI(a, 3), vm.aI(a, 4), vm.aI(a, 5))
            x.outlineRadius = vm.aF(a, 6); x.outlineAlpha = vm.aF(a, 7); vm.ret(true)
        }
        n("nSetOutlinePath(JJF)Z") { vm, a in let x = N(vm, a); x.outlineType = 3; x.outlinePath = vm.aJ(a, 2); x.outlineAlpha = vm.aF(a, 4); vm.ret(true) }
        n("nSetOutlineEmpty(J)Z") { vm, a in N(vm, a).outlineType = 1; vm.ret(true) }
        n("nSetOutlineNone(J)Z") { vm, a in N(vm, a).outlineType = 0; vm.ret(true) }
        n("nHasShadow(J)Z") { vm, a in
            let x = N(vm, a)
            vm.ret(x.elevation + x.translationZ > 0 && x.outlineType >= 2 && x.outlineAlpha > 0)
        }
        n("nSetRevealClip(JZFFF)Z") { vm, a in N(vm, a).reveal = (vm.aI(a, 2) != 0, vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5)); vm.ret(true) }
        n("nSetStaticMatrix(JJ)Z") { vm, a in let h = vm.aJ(a, 2); N(vm, a).staticMatrix = h != 0 ? RealGfx.mat(h).m : nil; vm.ret(true) }
        n("nSetAnimationMatrix(JJ)Z") { vm, a in let h = vm.aJ(a, 2); N(vm, a).animationMatrix = h != 0 ? RealGfx.mat(h).m : nil; vm.ret(true) }
        n("nGetAnimationMatrix(JJ)Z") { vm, a in
            guard let m = N(vm, a).animationMatrix else { vm.ret(false); return }
            RealGfx.mat(vm.aJ(a, 2)).m = m; vm.ret(true)
        }
        n("nSetRenderEffect(JJ)Z") { vm, a in N(vm, a).renderEffect = vm.aJ(a, 2); vm.ret(true) }
        n("nSetBackdropRenderEffect(JJ)Z") { vm, a in N(vm, a).backdropEffect = vm.aJ(a, 2); vm.ret(true) }
        n("nStretch(JFFFF)Z") { vm, a in N(vm, a).stretch = (vm.aF(a, 2), vm.aF(a, 3), vm.aF(a, 4), vm.aF(a, 5)); vm.ret(true) }
        n("nClearStretch(J)Z") { vm, a in let x = N(vm, a); let ch = x.stretch != nil; x.stretch = nil; vm.ret(ch) }
        n("nSetUsageHint(JI)V") { vm, a in N(vm, a).usageHint = vm.aI(a, 2) }
        n("nSetIsTextureView(J)V") { vm, a in N(vm, a).isTextureView = true }
        n("nGetTransformMatrix(JJ)V") { vm, a in RealGfx.mat(vm.aJ(a, 2)).m = N(vm, a).transform() }
        n("nGetInverseTransformMatrix(JJ)V") { vm, a in
            let s = SkMat(); s.m = N(vm, a).transform()
            RealGfx.mat(vm.aJ(a, 2)).m = s.inverted() ?? [1, 0, 0, 0, 1, 0, 0, 0, 1]
        }
        n("nHasIdentityMatrix(J)Z") { vm, a in vm.ret(N(vm, a).hasIdentity) }
        n("nIsValid(J)Z") { vm, a in vm.ret(N(vm, a).displayList != nil) }
        n("nDiscardDisplayList(J)V") { vm, a in N(vm, a).displayList = nil }
        n("nGetUniqueId(J)J") { vm, a in vm.ret(N(vm, a).uid) }
        n("nGetAllocatedSize(J)I") { vm, _ in vm.ret(Int32(0)) }
        n("nGetUsageSize(J)I") { vm, _ in vm.ret(Int32(0)) }
        n("nOutput(J)V") { vm, a in let x = N(vm, a); vm.log("RenderNode \(x.name) (\(x.left),\(x.top),\(x.right),\(x.bottom))") }
        for s in ["nAddAnimator(JJ)V", "nEndAllAnimators(J)V", "nForceEndAnimators(J)V", "nRequestPositionUpdates(JLjava/lang/ref/WeakReference;)V"] {
            n(s) { _, _ in }
        }

        // Camera（本物は Sk3DView。Java の native_instance に番号）
        let CA = "Landroid/graphics/Camera;"
        func c(_ sig: String, _ f: @escaping NativeFn) { natives[CA, default: [:]][sig] = f }
        func cam(_ vm: VM, _ a: Int) -> Sk3D {
            let o = vm.aR(a, 0)!
            guard let f = o.cls.findField("native_instance") else { return Sk3D() }
            return RealGfx.handles[o.fp[f.slot]] as? Sk3D ?? Sk3D()
        }
        c("nativeConstructor()V") { vm, a in
            let o = vm.aR(a, 0)!
            if let f = o.cls.findField("native_instance") { o.fp[f.slot] = RealGfx.newHandle(Sk3D()) }
        }
        c("nativeDestructor()V") { _, _ in }
        c("save()V") { vm, a in cam(vm, a).save() }
        c("restore()V") { vm, a in cam(vm, a).restore() }
        c("translate(FFF)V") { vm, a in cam(vm, a).translate(vm.aF(a, 1), vm.aF(a, 2), vm.aF(a, 3)) }
        c("rotateX(F)V") { vm, a in cam(vm, a).rotateX(vm.aF(a, 1)) }
        c("rotateY(F)V") { vm, a in cam(vm, a).rotateY(vm.aF(a, 1)) }
        c("rotateZ(F)V") { vm, a in cam(vm, a).rotateZ(vm.aF(a, 1)) }
        c("rotate(FFF)V") { vm, a in let k = cam(vm, a); k.rotateX(vm.aF(a, 1)); k.rotateY(vm.aF(a, 2)); k.rotateZ(vm.aF(a, 3)) }
        c("setLocation(FFF)V") { vm, a in cam(vm, a).location = (vm.aF(a, 1), vm.aF(a, 2), vm.aF(a, 3)) }
        c("getLocationX()F") { vm, a in vm.ret(cam(vm, a).location.0) }
        c("getLocationY()F") { vm, a in vm.ret(cam(vm, a).location.1) }
        c("getLocationZ()F") { vm, a in vm.ret(cam(vm, a).location.2) }
        c("nativeGetMatrix(J)V") { vm, a in RealGfx.mat(vm.aJ(a, 1)).m = cam(vm, a).matrix() }
        c("dotWithNormal(FFF)F") { vm, a in
            let k = cam(vm, a), m = k.m
            // 回したあとの面の向き（z 軸）と (x, y, z) の内積
            let nx = m[2], ny = m[6], nz = m[10]
            vm.ret(Float(nx * Double(vm.aF(a, 1)) + ny * Double(vm.aF(a, 2)) + nz * Double(vm.aF(a, 3))))
        }
    }
}
