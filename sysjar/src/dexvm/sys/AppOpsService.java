package dexvm.sys;

import android.app.AppOpsManager;
import com.android.internal.app.IAppOpsService;

/** 本物の AppOpsService（"appops"）の代わり。アプリの操作はいつも許す（MODE_ALLOWED） */
public abstract class AppOpsService extends AppOpsServiceDefaults {
    @Override public int checkOperation(int code, int uid, String pkg) { return AppOpsManager.MODE_ALLOWED; }
    @Override public int checkOperationRaw(int code, int uid, String pkg, String attr) { return AppOpsManager.MODE_ALLOWED; }
    @Override public int checkAudioOperation(int code, int usage, int uid, String pkg) { return AppOpsManager.MODE_ALLOWED; }
    @Override public int checkPackage(int uid, String pkg) { return AppOpsManager.MODE_ALLOWED; }

    // 操作の記録（note/start）はいつも許す。記録そのものは持たない
    private static android.app.SyncNotedAppOp ok(int code, String tag, String pkg) { return new android.app.SyncNotedAppOp(AppOpsManager.MODE_ALLOWED, code, tag, pkg); }
    // step56k: 見張り（startWatchingNoted・Started）に知らせる。記録するのはこのアプリ自身の操作だけ
    private static android.app.SyncNotedAppOp noted(int code, int uid, String tag, String pkg) {
        for (Object[] w : snap56k(noted56k)) if (has56k((int[]) w[0], code))
            try { ((com.android.internal.app.IAppOpsNotedCallback) w[1]).opNoted(code, uid, pkg, tag, 0, AppOpsManager.OP_FLAG_SELF, AppOpsManager.MODE_ALLOWED); } catch (Exception e) { }
        return ok(code, tag, pkg);
    }
    private static android.app.SyncNotedAppOp started(int code, int uid, String tag, String pkg) {
        for (Object[] w : snap56k(started56k)) if (has56k((int[]) w[0], code))
            try { ((com.android.internal.app.IAppOpsStartedCallback) w[1]).opStarted(code, uid, pkg, tag, 0, AppOpsManager.OP_FLAG_SELF, AppOpsManager.MODE_ALLOWED, 0, 0, -1); } catch (Exception e) { }
        return ok(code, tag, pkg);
    }
    private static Object[][] snap56k(java.util.ArrayList<Object[]> l) { synchronized (l) { return l.toArray(new Object[0][]); } }
    private static boolean has56k(int[] ops, int code) { for (int o : ops) if (o == code) return true; return false; }
    @Override public int checkOperationForDevice(int code, int uid, String pkg, String dev, int vd) { return AppOpsManager.MODE_ALLOWED; }
    @Override public int checkOperationRawForDevice(int code, int uid, String pkg, String attr, int vd) { return AppOpsManager.MODE_ALLOWED; }
    @Override public android.app.SyncNotedAppOp noteOperation(int code, int uid, String pkg, String tag, boolean b, String msg, boolean s) { return noted(code, uid, tag, pkg); }
    @Override public android.app.SyncNotedAppOp noteOperationForDevice(int code, int uid, String pkg, String tag, int vd, boolean b, String msg, boolean s) { return noted(code, uid, tag, pkg); }
    @Override public android.app.SyncNotedAppOp noteProxyOperation(int code, android.content.AttributionSource a, boolean b, String msg, boolean s, boolean t) { return ok(code, a == null ? null : a.getAttributionTag(), a == null ? null : a.getPackageName()); }
    @Override public android.app.SyncNotedAppOp noteProxyOperationWithState(int code, android.content.AttributionSourceState a, boolean b, String msg, boolean s, boolean t) { return ok(code, a == null ? null : a.attributionTag, a == null ? null : a.packageName); }
    @Override public android.app.SyncNotedAppOp startOperation(android.os.IBinder t, int code, int uid, String pkg, String tag, boolean a, boolean b, String msg, boolean c, int d, int e) { return started(code, uid, tag, pkg); }
    @Override public android.app.SyncNotedAppOp startOperationForDevice(android.os.IBinder t, int code, int uid, String pkg, String tag, int vd, boolean a, boolean b, String msg, boolean c, int d, int e) { return started(code, uid, tag, pkg); }
    @Override public android.app.SyncNotedAppOp startProxyOperation(android.os.IBinder t, int code, android.content.AttributionSource a, boolean x, boolean y, String msg, boolean z, boolean w, int d, int e, int f) { return ok(code, a == null ? null : a.getAttributionTag(), a == null ? null : a.getPackageName()); }
    @Override public android.app.SyncNotedAppOp startProxyOperationWithState(android.os.IBinder t, int code, android.content.AttributionSourceState a, boolean x, boolean y, String msg, boolean z, boolean w, int d, int e, int f) { return ok(code, a == null ? null : a.attributionTag, a == null ? null : a.packageName); }
    @Override public int permissionToOpCode(String perm) { return AppOpsManager.permissionToOpCode(perm); }
    @Override public boolean shouldCollectNotes(int code) { return false; }
    @Override public boolean isOperationActive(int code, int uid, String pkg) { return false; }
    @Override public boolean isProxying(int op, String proxy, String tag, int uid, String pkg) { return false; }
    @Override public java.util.List extractAsyncOps(String pkg) { return new java.util.ArrayList(); }
    @Override public java.util.List getOpsForPackage(int uid, String pkg, int[] ops) { return null; }
    @Override public java.util.List getPackagesForOps(int[] ops) { return null; }
    @Override public java.util.List getUidOps(int uid, int[] ops) { return null; }
    @Override public java.util.List getPackagesWithNonDefaultUidMode(int a, int b, int c) { return new java.util.ArrayList(); }
    @Override public android.app.RuntimeAppOpAccessMessage collectRuntimeAppOpAccessMessage() { return null; }
    @Override public com.android.internal.app.MessageSamplingConfig reportRuntimeAppOpAccessMessageAndGetConfig(String pkg, android.app.SyncNotedAppOp op, String msg) { return new com.android.internal.app.MessageSamplingConfig(-1, 0, 0); }

    // --- step53: 「どのアプリが今カメラやマイクを使っているか」の知らせ。使い始め・終わりを記録していないので、知らせは来ない
    @Override public void startWatchingActive(int[] ops, com.android.internal.app.IAppOpsActiveCallback cb) {}
    @Override public void stopWatchingActive(com.android.internal.app.IAppOpsActiveCallback cb) {}
    // --- step56k: 「操作を記録した・始めた」の見張り。DexVM はこのアプリ自身の記録（noteOperation・startOperation）の時に知らせる
    static final java.util.ArrayList<Object[]> noted56k = new java.util.ArrayList<>(), started56k = new java.util.ArrayList<>();
    private static void watch56k(java.util.ArrayList<Object[]> l, int[] ops, android.os.IInterface cb) {
        if (ops == null || ops.length == 0) throw new IllegalArgumentException("Ops cannot be null or empty");
        if (cb == null) throw new IllegalArgumentException("Callback cannot be null");
        synchronized (l) { l.add(new Object[] { ops.clone(), cb }); }
    }
    private static void unwatch56k(java.util.ArrayList<Object[]> l, android.os.IInterface cb) {
        if (cb == null) throw new IllegalArgumentException("Callback cannot be null");
        synchronized (l) { l.removeIf(x -> ((android.os.IInterface) x[1]).asBinder() == cb.asBinder()); }
    }
    @Override public void startWatchingNoted(int[] ops, com.android.internal.app.IAppOpsNotedCallback cb) { watch56k(noted56k, ops, cb); }
    @Override public void stopWatchingNoted(com.android.internal.app.IAppOpsNotedCallback cb) { unwatch56k(noted56k, cb); }
    @Override public void startWatchingStarted(int[] ops, com.android.internal.app.IAppOpsStartedCallback cb) { watch56k(started56k, ops, cb); }
    @Override public void stopWatchingStarted(com.android.internal.app.IAppOpsStartedCallback cb) { unwatch56k(started56k, cb); }
    // 非同期の記録の見張り: 本物は自分のパッケージの分だけ見られる（よその分は SecurityException）
    private final java.util.ArrayList<com.android.internal.app.IAppOpsAsyncNotedCallback> async56k = new java.util.ArrayList<>();
    @Override public void startWatchingAsyncNoted(String pkg, com.android.internal.app.IAppOpsAsyncNotedCallback cb) {
        if (pkg == null || !pkg.equals(Sys.app("package"))) throw new SecurityException("Specified package " + pkg + " under uid " + android.os.Binder.getCallingUid() + " but it is not");
        if (cb != null) synchronized (async56k) { async56k.add(cb); }
    }
    @Override public void stopWatchingAsyncNoted(String pkg, com.android.internal.app.IAppOpsAsyncNotedCallback cb) {
        if (pkg == null || !pkg.equals(Sys.app("package"))) throw new SecurityException("Specified package " + pkg + " under uid " + android.os.Binder.getCallingUid() + " but it is not");
        if (cb != null) synchronized (async56k) { async56k.removeIf(x -> x.asBinder() == cb.asBinder()); }
    }
}
