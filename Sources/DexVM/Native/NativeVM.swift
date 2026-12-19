// NativeVM.swift — VM にネイティブ部品（.so）を読む力を付ける
extension VM {
    /// System.loadLibrary・System.load と、native メソッドの結び付けを有効にする
    public func enableNative() {
        let rt = NativeRuntime(vm: self)
        nativeRuntime = rt
        var apk: ApkFile?
        rt.libraryProvider = { [unowned self] name in
            if apk == nil, let p = VM.appInfo["apk"] {
                if let (size, rd) = self.vfs.files.ranged(VFS.norm(p)) { apk = try? ApkFile(size: size, reader: rd) }
                else if let b = self.vfs.files[VFS.norm(p)] { apk = try? ApkFile(b) }
            }
            for dir in ["lib/arm64-v8a/"] {
                if let b = try? apk?.read(dir + name) { return b }
            }
            return nil
        }
        libraryLoader = { [unowned self, unowned rt] name, isPath in
            if isPath {
                let base = name.split(separator: "/").last.map(String.init) ?? name
                let b = self.vfs.files[VFS.norm(name)] ?? rt.libraryProvider?(base)
                guard let bytes = b else { self.warnOnce("ネイティブのライブラリが見つかりません: \(name)"); return }
                self.loadOrWarn(rt, base, bytes)
            } else {
                let file = "lib" + name + ".so"
                // 見つからない・読めない時は、これまでどおり先に進む（中身の native を呼んだ時に UnsatisfiedLinkError になる）
                guard let bytes = rt.libraryProvider?(file) else { self.warnOnce("ネイティブのライブラリが APK の lib/arm64-v8a にありません: \(file)"); return }
                self.loadOrWarn(rt, file, bytes)
            }
        }
        nativeHook = { [unowned rt] owner, name, desc, isStatic in
            guard let fn = rt.nativeFor(owner, name, desc) else { return nil }
            guard let m = try? rt.vm.findClass(owner).methods[name + desc] else { return nil }
            let f = rt.bridge(m, fn)
            m.native = f
            return f
        }
    }

    func loadOrWarn(_ rt: NativeRuntime, _ name: String, _ bytes: [UInt8]) {
        do { try rt.loadJNILibrary(name, bytes: bytes) }
        catch let e as JavaThrow { log("\(name) の JNI_OnLoad で例外: " + throwableText(e.obj)) }
        catch { log("ネイティブのライブラリを読めませんでした: \(name): \(error)") }
    }
}
