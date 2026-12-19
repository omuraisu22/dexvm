// RealAnimation.swift — android.animation.PropertyValuesHolder の native（本物では JNI の GetMethodID と CallVoidMethod）
// 「setXxx(F)V」などのメソッドを名前で探して番号を返し、その番号で呼ぶ。

extension VM {
    func installRealAnimation() {
        // 使わなくなった native の物を消す係（Cleaner。片付け（CycleGC.swift）が Java の物を消す時に呼ぶ）。
        // 番号の表（RealGfx.handles）から外せば ARC が消す。1 つの Java の物だけが使う種類だけ外す
        natives["Llibcore/util/NativeAllocationRegistry;", default: [:]]["applyFreeFunction(JJ)V"] = { vm, a in
            let h = vm.aJ(a, 2)
            guard let o = RealGfx.handles[h] else { return }
            switch o {
            case let b as SBitmap:
                b.pixels = nil; b.encoded = nil
                if b.onPage || RealGfx.bitmapSent[b.id] != nil { GfxOut.emit(["BX", String(b.id)]) }
                b.onPage = false; RealGfx.bitmapSent[b.id] = nil
            case let l as SLayer:
                // SurfaceControl.release()（本物の Android 17 は nativeRelease ではなくこの係を通る）
                l.handles -= 1
                if l.handles <= 0 { l.remove(vm) }
            case is SPaint, is SkPath, is SkPathIter, is SkMeasure, is SRegion, is RNode, is SMeasured, is SMeasuredBuilder,
                 is SLineResult, is SVelocity, is SShaderInfo, is SkMat, is SMotion:
                break
            default: return
            }
            RealGfx.handles[h] = nil
            RealGfx.freedHandles &+= 1
        }
        let PVH = "Landroid/animation/PropertyValuesHolder;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[PVH, default: [:]][sig] = f }
        // 番号 → メソッドの鍵（"setAlpha(F)V"）。呼ぶ時は相手のクラスで仮想メソッドとして探す（本物の CallVoidMethod と同じ）
        func getMethod(_ vm: VM, _ a: Int, _ params: String) throws {
            guard let co = vm.aR(a, 0) as? VMClassObject, let name = (vm.aR(a, 1) as? VMString)?.string else { vm.ret(Int64(0)); return }
            let key = "\(name)(\(params))V"
            // 本物: 見つからなければ例外を消して 0
            guard co.of.findVirtual(key) != nil || co.of.findMethod(key) != nil else { vm.ret(Int64(0)); return }
            vm.ret(RealGfx.newHandle(key))
        }
        n("nGetIntMethod(Ljava/lang/Class;Ljava/lang/String;)J") { vm, a in try getMethod(vm, a, "I") }
        n("nGetFloatMethod(Ljava/lang/Class;Ljava/lang/String;)J") { vm, a in try getMethod(vm, a, "F") }
        n("nGetMultipleIntMethod(Ljava/lang/Class;Ljava/lang/String;I)J") { vm, a in
            try getMethod(vm, a, String(repeating: "I", count: Int(vm.aI(a, 2))))
        }
        n("nGetMultipleFloatMethod(Ljava/lang/Class;Ljava/lang/String;I)J") { vm, a in
            try getMethod(vm, a, String(repeating: "F", count: Int(vm.aI(a, 2))))
        }
        func call(_ vm: VM, _ a: Int, _ args: [VM.Arg]) throws {
            guard let o = vm.aR(a, 0), let key = RealGfx.handles[vm.aJ(a, 1)] as? String else { return }
            try vm.invokeVirtual(o, key, args: args)
        }
        // 引数: target(0) method(1,2) 値(3〜)
        n("nCallIntMethod(Ljava/lang/Object;JI)V") { vm, a in try call(vm, a, [.int(Int64(vm.aI(a, 3)))]) }
        n("nCallFloatMethod(Ljava/lang/Object;JF)V") { vm, a in try call(vm, a, [.int(vm.aJ(a, 3) & 0xffff_ffff)]) }
        n("nCallTwoIntMethod(Ljava/lang/Object;JII)V") { vm, a in try call(vm, a, (3...4).map { .int(Int64(vm.aI(a, $0))) }) }
        n("nCallFourIntMethod(Ljava/lang/Object;JIIII)V") { vm, a in try call(vm, a, (3...6).map { .int(Int64(vm.aI(a, $0))) }) }
        n("nCallTwoFloatMethod(Ljava/lang/Object;JFF)V") { vm, a in try call(vm, a, (3...4).map { .int(vm.aJ(a, $0) & 0xffff_ffff) }) }
        n("nCallFourFloatMethod(Ljava/lang/Object;JFFFF)V") { vm, a in try call(vm, a, (3...6).map { .int(vm.aJ(a, $0) & 0xffff_ffff) }) }
        n("nCallMultipleIntMethod(Ljava/lang/Object;J[I)V") { vm, a in
            guard let arr = vm.aR(a, 3) as? VMArray else { return }
            try call(vm, a, (0..<arr.count).map { .int(arr.p[$0]) })
        }
        n("nCallMultipleFloatMethod(Ljava/lang/Object;J[F)V") { vm, a in
            guard let arr = vm.aR(a, 3) as? VMArray else { return }
            try call(vm, a, (0..<arr.count).map { .int(arr.p[$0]) })
        }
    }
}
