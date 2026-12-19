// Dialogs.swift — ダイアログ・メニュー（右上の ⋮）・題名の帯
//
// 画面の命令:
//   W id         ダイアログを出す（id = 中身の一番上の部品）
//   w id         ダイアログを消す
//   M 項目…      メニュー（項目は \u{1e} 区切り、項目の中は 題 \u{1f} 画像の印 \u{1f} showAsAction \u{1f} 押せる \u{1f} チェック）
//   m            メニュー（⋮）を開く
//   H 0|1        戻る矢印（←）を出す
//   B 0|1        題名の帯を出す・隠す
//   U 文字       副題
// ページ → Swift: dv_menu(i)（i 番目を押した。-1 = ⋮ を開く、-2 = ←）・dv_dialog_out()（ダイアログの外を押した）

/// 出ているダイアログ
final class DialogRecord {
    let obj: VMObject
    let view: VMView
    weak var owner: ActivityRecord?
    init(obj: VMObject, view: VMView, owner: ActivityRecord?) { self.obj = obj; self.view = view; self.owner = owner }
}

extension VM {
    /// メニューを作り直す（onCreateOptionsMenu → onPrepareOptionsMenu）
    func buildMenu(_ rec: ActivityRecord) throws {
        let c = try findClass("Ldexvm/MenuImpl;"); try ensureInit(c)
        let m = newObject(c)
        try invoke(c.findMethod("<init>(Landroid/content/Context;)V")!, args: [.ref(m), .ref(rec.obj)])
        try invokeVirtual(rec.obj, "onCreateOptionsMenu(Landroid/view/Menu;)Z", args: [.ref(m)])
        guard retP != 0 else { rec.menu = nil; rec.menuText = ""; emitBar(rec); return }
        rec.menu = m
        try prepareMenu(rec)
    }

    func prepareMenu(_ rec: ActivityRecord) throws {
        guard let m = rec.menu else { return }
        try invokeVirtual(rec.obj, "onPrepareOptionsMenu(Landroid/view/Menu;)Z", args: [.ref(m)])
        if retP == 0 { rec.menuText = "" } else {
            try invokeVirtual(m, "dexvmItems()Ljava/lang/String;")
            rec.menuText = (retR as? VMString)?.string ?? ""
        }
        emitBar(rec)
    }

    /// 帯（メニュー・←・出す隠す・副題）をページへ
    func emitBar(_ rec: ActivityRecord) {
        guard rec === android.stack.last else { return }
        let env = android
        env.emit("M", rec.menuText)
        env.emit("H", rec.homeUp ? "1" : "0")
        env.emit("B", rec.barShown ? "1" : "0")
        env.emit("U", rec.subtitle)
        env.emit("C", rec.primary.map { String($0) } ?? "", rec.accent.map { String($0) } ?? "")
    }

    /// ページから: メニューの i 番目を押した（-1 = ⋮ を開く、-2 = ←）
    public func menu(_ i: Int) throws {
        guard let rec = android.stack.last else { return }
        if i == -1 {
            try prepareMenu(rec)
            android.emit("m")
        } else if i == -2 {
            let h = try findClass("Ldexvm/MenuImpl;").findMethod("dexvmHome()Landroid/view/MenuItem;")!
            try invoke(h, args: [])
            try invokeVirtual(rec.obj, "onOptionsItemSelected(Landroid/view/MenuItem;)Z", args: [.ref(retR)])
            if retP == 0 { requestFinish(rec.obj) }   // 何もしなければ閉じる（ほとんどのアプリが望む動き）
        } else if let m = rec.menu {
            try invokeVirtual(m, "dexvmItem(I)Landroid/view/MenuItem;", args: [.int(Int64(i))])
            guard let item = retR else { return }
            let click = try findClass("Ldexvm/MenuImpl;").findMethod("dexvmClick(Landroid/view/MenuItem;)Z")!
            try invoke(click, args: [.ref(item)])
            if retP == 0 {
                try invokeVirtual(rec.obj, "onOptionsItemSelected(Landroid/view/MenuItem;)Z", args: [.ref(item)])
            }
        }
        try settle()
    }

    /// ページから: ダイアログの外を押した
    public func dialogOutside() throws {
        guard let d = android.dialogs.last else { return }
        try invokeVirtual(d.obj, "dexvmOutside()V")
        try settle()
    }

    /// res/menu の XML を行にする
    func menuRows(_ id: Int32) -> [String]? {
        let env = android
        guard let res = env.res, case .string(let path)? = res.values[UInt32(bitPattern: id)],
              let bytes = try? env.apk.read(path), let xml = try? BinaryXml.parse(bytes) else { return nil }
        var rows: [String] = []
        func intOf(_ v: ResValue?) -> Int32 { if case .int(let i)? = v { return i }; return 0 }
        func boolOf(_ v: ResValue?, _ d: Bool) -> String {
            if case .bool(let b)? = v { return b ? "1" : "0" }
            return d ? "1" : "0"
        }
        func walk(_ el: XmlElement, group: Int32) {
            for c in el.children {
                if c.name == "group" {
                    var g: Int32 = 0
                    if case .ref(let r)? = c.attr("id") { g = Int32(bitPattern: r) }
                    walk(c, group: g)
                } else if c.name == "item" {
                    var iid: Int32 = 0
                    if case .ref(let r)? = c.attr("id") { iid = Int32(bitPattern: r) }
                    let title = c.attr("title").map { env.resString($0) } ?? ""
                    let icon = c.attr("icon").flatMap { env.drawable($0) }?.code ?? ""
                    if icon.hasPrefix("f:") { env.emit("i", icon) }
                    let f = [String(iid), String(title.map { $0 == "\t" ? " " : $0 }), icon, String(intOf(c.attr("showAsAction"))),
                             String(intOf(c.attr("orderInCategory"))), boolOf(c.attr("checkable"), false), boolOf(c.attr("checked"), false),
                             boolOf(c.attr("visible"), true), boolOf(c.attr("enabled"), true), String(group)]
                    rows.append(f.joined(separator: "\t"))
                }
            }
        }
        walk(xml, group: 0)
        return rows
    }
}

extension Builtins {
    static func installDialogs(_ vm: VM) {
        let H = "Ldexvm/Host;"
        vm.natives[H, default: [:]]["showDialog(Ljava/lang/Object;Landroid/view/View;)V"] = { vm, a in
            let d = try vm.nn(vm.aR(a, 0)), v = try vm.nn(vm.aR(a, 1)) as! VMView
            let env = vm.android
            env.dialogs.removeAll { $0.obj === d }
            env.dialogs.append(DialogRecord(obj: d, view: v, owner: env.stack.last))
            env.emit("W", String(v.domId))
        }
        vm.natives[H, default: [:]]["hideDialog(Ljava/lang/Object;)V"] = { vm, a in
            let env = vm.android, d = vm.aR(a, 0)
            for r in env.dialogs where r.obj === d { env.emit("w", String(r.view.domId)) }
            env.dialogs.removeAll { $0.obj === d }
        }
        vm.natives[H, default: [:]]["menuXml(I)[Ljava/lang/String;"] = { vm, a in
            guard let rows = vm.menuRows(vm.aI(a, 0)) else { vm.ret(nil as VMObject?); return }
            let arr = try vm.newArray("[Ljava/lang/String;", rows.count)
            for (i, r) in rows.enumerated() { arr.r[i] = vm.str(r) }
            vm.ret(arr)
        }
        vm.natives[H, default: [:]]["drawableSpec(I)Ljava/lang/String;"] = { vm, a in
            let env = vm.android
            guard let d = env.drawable(.ref(UInt32(bitPattern: vm.aI(a, 0)))) else { vm.ret(nil as VMObject?); return }
            if d.code.hasPrefix("f:") { env.emit("i", d.code) }
            vm.ret(d.code)
        }
        vm.natives[H, default: [:]]["bar(Ljava/lang/Object;ILjava/lang/String;)V"] = { vm, a in
            guard let rec = vm.record(for: vm.aR(a, 0)) else { return }
            let s = (vm.aR(a, 2) as? VMString)?.string ?? ""
            switch vm.aI(a, 1) {
            case 0: if s != "\u{0}" { rec.title = s }; if rec === vm.android.stack.last { vm.android.emit("T", rec.title) }
            case 1: rec.homeUp = s == "1"
            case 2: rec.barShown = s == "1"
            default: rec.subtitle = s
            }
            vm.emitBar(rec)
        }
    }
}
