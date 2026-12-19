// Patches.swift — よく使われる androidx の部品のうち、DexVM の画面の作り（HTML）と合わないところを、ネイティブで置き換える。
// アプリの中の部品はそのまま使い（名前が縮められていても動くように）、合わないメソッドだけを差し替える。

extension Builtins {
    static func installPatches(_ vm: VM) {
        installDrawerLayout(vm)
        installCoroutines(vm)
        installOkHttpTaskRunner(vm)
    }

    /// OkHttp の TaskRunner（裏の仕事の係）。本物は「係のスレッドが待っていたら notify で起こす」が、
    /// DexVM はスレッドが 1 本なので、待っている係はいつも今の呼び出しの下にいて、起きられない
    /// （接続の仕事が動かず、接続を待つ側が回り続けて止まった）。そこで、いつも新しい係を頼む（startAnotherThread）。
    /// 新しい係は、前倒しで動かす仕事（pumpOne）として、待っている間に動く
    static func installOkHttpTaskRunner(_ vm: VM) {
        let TR = "Lokhttp3/internal/concurrent/TaskRunner;"
        vm.natives[TR, default: [:]]["kickCoordinator$okhttp(Lokhttp3/internal/concurrent/TaskQueue;)V"] = { vm, a in
            let me = try vm.nn(vm.aR(a, 0)), q = try vm.nn(vm.aR(a, 1))
            func ref(_ o: VMObject, _ n: String) -> VMObject? {
                guard let f = o.cls.findField(n), !f.isStatic else { return nil }
                return o.fr[f.slot]
            }
            if let active = q.cls.findField("activeTask"), q.fr[active.slot] == nil,
               let future = ref(q, "futureTasks"), let ready = ref(me, "readyQueues") {
                try vm.invokeVirtual(future, "isEmpty()Z")
                if vm.retP == 0 {
                    try vm.invokeVirtual(ready, "contains(Ljava/lang/Object;)Z", args: [.ref(q)])
                    if vm.retP == 0 { try vm.invokeVirtual(ready, "add(Ljava/lang/Object;)Z", args: [.ref(q)]) }
                } else {
                    try vm.invokeVirtual(ready, "remove(Ljava/lang/Object;)Z", args: [.ref(q)])
                }
            }
            try vm.invokeVirtual(me, "startAnotherThread()V")
        }
    }

    /// kotlinx.coroutines の Dispatchers.Default・IO（CoroutineScheduler）。本物は仕事を待つスレッドを作るが、
    /// DexVM はスレッドが 1 本なので、仕事は「裏のスレッドとして、あとで順番に」動かす（dexvm.LoopExecutor.w）
    static func installCoroutines(_ vm: VM) {
        let CS = "Lkotlinx/coroutines/scheduling/CoroutineScheduler;"
        let later: NativeFn = { vm, a in
            let c = try vm.findClass("Ldexvm/LoopExecutor;"); try vm.ensureInit(c)
            try vm.invoke(c.findMethod("w(Ljava/lang/Runnable;)Ljava/lang/Runnable;")!, args: [.ref(try vm.nn(vm.aR(a, 1)))])
            vm.post(vm.retR!, delay: 0)
        }
        vm.natives[CS, default: [:]]["dispatch(Ljava/lang/Runnable;ZZ)V"] = later
        vm.natives[CS, default: [:]]["execute(Ljava/lang/Runnable;)V"] = later
        vm.natives[CS, default: [:]]["tryCreateWorker(J)Z"] = { vm, _ in vm.ret(false) }
        vm.natives[CS, default: [:]]["createNewWorker()I"] = { vm, _ in vm.ret(Int32(0)) }
        vm.natives[CS, default: [:]]["tryUnpark()Z"] = { vm, _ in vm.ret(false) }
    }

    /// androidx の DrawerLayout（横から出てくる引き出し）。
    /// 本物は onLayout で引き出しを画面の外に置くが、DexVM は onLayout を呼ばないので、
    /// 引き出しは「隠す・見せる」で開け閉めする
    static func installDrawerLayout(_ vm: VM) {
        // 本物の measure・layout があるときは、DrawerLayout は本物のまま動かす（引き出しは onLayout と computeScroll で出し入れ）
        if vm.realLayout { return }
        let DL = "Landroidx/drawerlayout/widget/DrawerLayout;"
        let V = "Landroid/view/View;"
        var listeners: [ObjectIdentifier: [VMObject]] = [:]
        func lp(_ vm: VM, _ child: VMObject) throws -> VMObject? {
            try vm.invokeVirtual(child, "getLayoutParams()Landroid/view/ViewGroup$LayoutParams;")
            return vm.retR
        }
        func isDrawer(_ vm: VM, _ child: VMObject) throws -> Bool {
            guard let p = try lp(vm, child), let f = p.cls.findField("gravity"), !f.isStatic else { return false }
            let g = Int32(truncatingIfNeeded: p.fp[f.slot])
            return (g & 0x800007) & ~0x800000 != 0 && (g & 7) != 0 || (g & 0x800007) == 0x800003 || (g & 0x800007) == 0x800005
        }
        func setOpen(_ vm: VM, _ dl: VMObject, _ child: VMObject, _ open: Bool) throws {
            if let p = try lp(vm, child) {
                if let f = p.cls.findField("openState"), !f.isStatic { p.fp[f.slot] = open ? 1 : 0 }
                if let f = p.cls.findField("onScreen"), !f.isStatic { p.fp[f.slot] = Int64(Float(open ? 1 : 0).bitPattern) }
            }
            try vm.invokeVirtual(child, "setVisibility(I)V", args: [.int(open ? 0 : 8)])
            for l in listeners[ObjectIdentifier(dl)] ?? [] {
                if let m = l.cls.findVirtual(open ? "onDrawerOpened(\(V))V" : "onDrawerClosed(\(V))V") {
                    try vm.invoke(m, args: [.ref(l), .ref(child)])
                }
            }
        }
        func drawers(_ vm: VM, _ dl: VMObject) throws -> [VMObject] {
            try vm.invokeVirtual(dl, "getChildCount()I")
            let n = Int(Int32(truncatingIfNeeded: vm.retP))
            var r: [VMObject] = []
            for i in 0..<n {
                try vm.invokeVirtual(dl, "getChildAt(I)\(V)", args: [.int(Int64(i))])
                if let c = vm.retR, try isDrawer(vm, c) { r.append(c) }
            }
            return r
        }
        var n = vm.natives[DL, default: [:]]
        n["addView(\(V)ILandroid/view/ViewGroup$LayoutParams;)V"] = { vm, a in
            let me = vm.aR(a, 0)!, child = try vm.nn(vm.aR(a, 1))
            let vg = try vm.findClass("Landroid/view/ViewGroup;")
            try vm.invoke(vg.findMethod("addView(\(V)ILandroid/view/ViewGroup$LayoutParams;)V")!,
                          args: [.ref(me), .ref(child), .int(Int64(vm.aI(a, 2))), .ref(vm.aR(a, 3))])
            if try isDrawer(vm, child) { try vm.invokeVirtual(child, "setVisibility(I)V", args: [.int(8)]) }
        }
        n["addDrawerListener(Landroidx/drawerlayout/widget/DrawerLayout$DrawerListener;)V"] = { vm, a in
            if let l = vm.aR(a, 1) { listeners[ObjectIdentifier(vm.aR(a, 0)!), default: []].append(l) }
        }
        n["setDrawerListener(Landroidx/drawerlayout/widget/DrawerLayout$DrawerListener;)V"] = { vm, a in
            listeners[ObjectIdentifier(vm.aR(a, 0)!)] = vm.aR(a, 1).map { [$0] } ?? []
        }
        n["removeDrawerListener(Landroidx/drawerlayout/widget/DrawerLayout$DrawerListener;)V"] = { vm, a in
            let k = ObjectIdentifier(vm.aR(a, 0)!)
            listeners[k] = (listeners[k] ?? []).filter { $0 !== vm.aR(a, 1) }
        }
        n["openDrawer(\(V))V"] = { vm, a in try setOpen(vm, vm.aR(a, 0)!, try vm.nn(vm.aR(a, 1)), true) }
        n["openDrawer(\(V)Z)V"] = { vm, a in try setOpen(vm, vm.aR(a, 0)!, try vm.nn(vm.aR(a, 1)), true) }
        n["openDrawer(I)V"] = { vm, a in if let d = try drawers(vm, vm.aR(a, 0)!).first { try setOpen(vm, vm.aR(a, 0)!, d, true) } }
        n["openDrawer$1()V"] = { vm, a in if let d = try drawers(vm, vm.aR(a, 0)!).first { try setOpen(vm, vm.aR(a, 0)!, d, true) } }
        n["closeDrawer(\(V)Z)V"] = { vm, a in try setOpen(vm, vm.aR(a, 0)!, try vm.nn(vm.aR(a, 1)), false) }
        n["closeDrawer(\(V))V"] = { vm, a in try setOpen(vm, vm.aR(a, 0)!, try vm.nn(vm.aR(a, 1)), false) }
        let closeAll: NativeFn = { vm, a in
            let me = vm.aR(a, 0)!
            for d in try drawers(vm, me) {
                if let p = try lp(vm, d), let f = p.cls.findField("openState"), !f.isStatic, p.fp[f.slot] & 1 == 0 { continue }
                try setOpen(vm, me, d, false)
            }
        }
        n["closeDrawer(Z)V"] = closeAll
        n["closeDrawer(I)V"] = closeAll
        n["closeDrawers(Z)V"] = closeAll
        n["closeDrawers()V"] = closeAll
        // 本物の measure・layout がある（Layout.swift）ときは、onMeasure・onLayout はアプリのものを動かす
        for k in (vm.realLayout ? [] : ["onMeasure(II)V", "onLayout(ZIIII)V", "requestLayout()V"]) + ["computeScroll()V", "onDraw(Landroid/graphics/Canvas;)V"] {
            n[k] = { _, _ in }
        }
        vm.natives[DL] = n
    }
}
