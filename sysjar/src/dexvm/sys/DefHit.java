package dexvm.sys;

// まだ中身を書いていないメソッドが呼ばれたら、1 回だけ記録に出す（どれを先に書くか決めるため）
public final class DefHit {
    private static final java.util.HashSet<String> seen = new java.util.HashSet<>();
    private DefHit() {}
    public static void hit(String name) {
        synchronized (seen) { if (!seen.add(name)) return; }
        android.util.Log.i("DexVM", "まだ中身の無いメソッド: " + name);
    }
    /** 中身を書いたメソッドの、1 回だけの記録（同じ key では 2 回目から出さない） */
    public static void once(String key, String msg) {
        synchronized (seen) { if (!seen.add("once:" + key)) return; }
        android.util.Log.w("DexVM", msg);
    }
    // 本物の Android でも普通のアプリには持てない許可が要るメソッド。本物と同じく SecurityException を返す（投げるのは呼ぶ側）。
    // 嘘の「成功」は返さない。記録はメソッドごとに 1 回。
    // perm が "@system"・"@systemui"・"@voice" の時は、許可ではなく「呼べる相手」が決まっているメソッド（本物の確かめに合わせた文）
    public static SecurityException deny(String name, String perm) {
        boolean first;
        synchronized (seen) { first = seen.add("deny:" + name); }
        String who = "@system".equals(perm) ? "システム（system・root）だけが呼べる" : "@systemui".equals(perm) ? "システムか SystemUI だけが呼べる"
            : "@voice".equals(perm) ? "今の音声アシスタントだけが呼べる" : null;
        if (first) android.util.Log.w("DexVM", "許可が無いので断った: " + name + "（" + (who != null ? who : "要るのは " + perm + "。普通のアプリには持てません") + "）");
        int uid = android.os.Binder.getCallingUid();
        String m = name.substring(name.indexOf('.') + 1);
        if ("@voice".equals(perm)) return new SecurityException("Caller is not the current voice interaction service");
        if (who != null) return new SecurityException("Disallowed call for uid " + uid + " (" + m + ")");
        return new SecurityException(m + ": Neither user " + uid + " nor current process has " + perm + ".");
    }

    // ---------------- step56k ----------------
    /** 普通のアプリが宣言すれば持てる許可が要るメソッド。本物と同じく、マニフェストに宣言していなければ SecurityException */
    public static void need(String name, String perm) {
        int uid = android.os.Binder.getCallingUid();
        if (android.os.UserHandle.getAppId(uid) < android.os.Process.FIRST_APPLICATION_UID) return;
        if (Unheld.held(perm, uid) && declared(perm)) return;
        boolean first;
        synchronized (seen) { first = seen.add("need:" + name); }
        if (first) android.util.Log.w("DexVM", "許可が無いので断った: " + name + "（要るのは " + perm + "。アプリのマニフェストに宣言がありません）");
        throw new SecurityException(name.substring(name.indexOf('.') + 1) + ": Neither user " + uid + " nor current process has " + perm + ".");
    }
    /** 許可を持っているか（宣言していて、普通のアプリに持てる許可）。例外は投げない */
    public static boolean holds(String perm) {
        int uid = android.os.Binder.getCallingUid();
        if (android.os.UserHandle.getAppId(uid) < android.os.Process.FIRST_APPLICATION_UID) return true;
        return Unheld.held(perm, uid) && declared(perm);
    }
    /** アプリのマニフェストに <uses-permission> があるか（アプリ自身が <permission> で作った許可も持っている扱い） */
    public static boolean declared(String perm) {
        try {
            android.content.pm.PackageParser.Package p = Apps.pkg();
            if (p == null) return true;
            if (p.requestedPermissions != null && p.requestedPermissions.contains(perm)) return true;
            if (p.permissions != null) for (android.content.pm.PackageParser.Permission x : p.permissions) if (x.info != null && perm.equals(x.info.name)) return true;
            return false;
        } catch (Throwable t) { return true; }
    }
    /** 本物の確かめと同じ文の SecurityException（許可の名前ではなく、本物の文をそのまま使う） */
    public static SecurityException denyMsg(String name, String msg) {
        boolean first;
        synchronized (seen) { first = seen.add("deny:" + name); }
        if (first) android.util.Log.w("DexVM", "断った: " + name + "（本物も普通のアプリには断る: " + msg + "）");
        return new SecurityException(msg);
    }
    /** DexVM に無い機能。本物の「その機能が無い機器」と同じ答えを返し、記録はメソッドごとに 1 回 */
    public static void nofeat(String name, String what) {
        synchronized (seen) { if (!seen.add("nofeat:" + name)) return; }
        android.util.Log.w("DexVM", "DexVM に無い機能なので何もしない: " + name + "（" + what + "）");
    }
}
