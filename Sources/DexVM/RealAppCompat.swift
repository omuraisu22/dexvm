// RealAppCompat.swift — よく使われるライブラリのうち、ART の中身（メモリの並び）を直接いじるものの代わり
// DexVM は ART ではないので、そういう技は動かない。結果だけ同じにする。

extension VM {
    func installAppCompat() {
        func n(_ c: String, _ sig: String, _ f: @escaping NativeFn) { natives[c, default: [:]][sig] = f }
        // org.lsposed.hiddenapibypass.HiddenApiBypass（Termux などが使う）
        // Unsafe で ArtMethod を読み書きして「隠し API の制限」を外す。DexVM はその制限をしていないので、成功したことにする。
        let HB = "Lorg/lsposed/hiddenapibypass/HiddenApiBypass;"
        n(HB, "<clinit>()V") { vm, _ in vm.retP = 0 }
        n(HB, "addHiddenApiExemptions([Ljava/lang/String;)Z") { vm, _ in vm.ret(Int32(1)) }
        n(HB, "setHiddenApiExemptions([Ljava/lang/String;)Z") { vm, _ in vm.ret(Int32(1)) }
        n(HB, "clearHiddenApiExemptions()Z") { vm, _ in vm.ret(Int32(1)) }

        // android.os.SELinux: ふつうのアプリと同じ答え（SELinux は無効扱い、ラベルは untrusted_app）
        let SE = "Landroid/os/SELinux;"
        let ctx = "u:r:untrusted_app:s0:c512,c768"
        n(SE, "isSELinuxEnabled()Z") { vm, _ in vm.ret(Int32(0)) }
        n(SE, "isSELinuxEnforced()Z") { vm, _ in vm.ret(Int32(0)) }
        n(SE, "getContext()Ljava/lang/String;") { vm, _ in vm.ret(vm.str(ctx)) }
        n(SE, "getPidContext(I)Ljava/lang/String;") { vm, _ in vm.ret(vm.str(ctx)) }
        n(SE, "getPeerContext(Ljava/io/FileDescriptor;)Ljava/lang/String;") { vm, _ in vm.ret(vm.str(ctx)) }
        n(SE, "getFileContext(Ljava/lang/String;)Ljava/lang/String;") { vm, _ in vm.ret(vm.str("u:object_r:app_data_file:s0")) }
        n(SE, "getFileContext(Ljava/io/FileDescriptor;)Ljava/lang/String;") { vm, _ in vm.ret(vm.str("u:object_r:app_data_file:s0")) }
        n(SE, "fileSelabelLookup(Ljava/lang/String;)Ljava/lang/String;") { vm, _ in vm.ret(vm.str("u:object_r:app_data_file:s0")) }
        n(SE, "checkSELinuxAccess(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Z") { vm, _ in vm.ret(Int32(1)) }
        n(SE, "getGenfsLabelsVersion()I") { vm, _ in vm.ret(Int32(1)) }
        for sig in ["native_restorecon(Ljava/lang/String;I)Z", "setFSCreateContext(Ljava/lang/String;)Z", "setFileContext(Ljava/lang/String;Ljava/lang/String;)Z"] {
            n(SE, sig) { vm, _ in vm.ret(Int32(1)) }
        }
    }
}
