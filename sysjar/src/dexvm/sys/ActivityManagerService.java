package dexvm.sys;

import android.app.IActivityManager;
import android.app.IApplicationThread;
import android.content.pm.ApplicationInfo;
import android.content.res.CompatibilityInfo;
import android.content.res.Configuration;
import android.os.Bundle;

/** 本物の system_server の ActivityManagerService の代わり（アプリのプロセスから見える所だけ） */
public abstract class ActivityManagerService extends ActivityManagerServiceDefaults {
    IApplicationThread app;

    @Override
    public void attachApplication(IApplicationThread thread, long startSeq) {
        app = thread;
        Sys.log("attachApplication");
        // 本物の AndroidKeyStoreProvider.install() の代わり（鍵はソフトウェアで持つ）
        try { java.security.Security.addProvider(new dexvm.sys.crypto.KeyStoreProvider()); } catch (Throwable t) { Sys.log("AndroidKeyStore を入れられなかった: " + t); }
        // GPU（RenderThread・hwui）は無いので、本物の「ソフトウェアで描く」道（ViewRootImpl.drawSoftware）を使う
        android.view.ThreadedRenderer.sRendererEnabled = false;
        // WebView: ページが iPad の WKWebView を重ねられる時だけ、WebView の係を入れる（webview/WV.java）
        dexvm.sys.webview.WV.install();
        ApplicationInfo ai = Apps.applicationInfo();
        Configuration cfg = Apps.configuration();
        try {
            // system_server と同じく、共有メモリを作って読むだけの形で渡す
            com.android.internal.os.ApplicationSharedMemory asm = com.android.internal.os.ApplicationSharedMemory.create();
            asm.writeSystemFeaturesCache(new android.content.pm.SystemFeaturesCache(Features.list()).getSdkFeatureVersions());
            java.io.FileDescriptor shm;
            try { shm = asm.getReadOnlyFileDescriptor(); } catch (java.io.IOException e) { throw new RuntimeException(e); }
            thread.bindApplication(ai.processName, ai, null, null, false,
                    android.content.pm.ProviderInfoList.fromList(appProviders(ai)), null, null, null, null, null,
                    0, false, false, false, false, cfg, CompatibilityInfo.DEFAULT_COMPATIBILITY_INFO,
                    new java.util.HashMap<String, android.os.IBinder>(), new Bundle(), null, null, null,
                    Compat.disabledChanges(ai.targetSdkVersion), null, null, false, null, shm, android.os.SystemClock.elapsedRealtime(), android.os.SystemClock.uptimeMillis());
        } catch (android.os.RemoteException e) {
            throw new RuntimeException(e);
        }
    }

    /** 本物の generateApplicationProvidersLocked: このアプリ（プロセス）の ContentProvider を PackageManager から集める */
    private static java.util.List<android.content.pm.ProviderInfo> appProviders(ApplicationInfo ai) {
        java.util.ArrayList<android.content.pm.ProviderInfo> out = new java.util.ArrayList<>();
        PackageManagerService pm = (PackageManagerService) ServiceManager.INSTANCE.getService("package");
        android.content.pm.ParceledListSlice l = pm.queryContentProviders(ai.processName, ai.uid, 0x0C00, null);
        if (l != null) for (Object o : l.getList()) {
            android.content.pm.ProviderInfo pi = (android.content.pm.ProviderInfo) o;
            if (pi != null && (pi.processName == null || pi.processName.equals(ai.processName))) out.add(pi);
        }
        return out;
    }
    /** アプリが作った ContentProvider（authority → 入れ物） */
    private static final java.util.HashMap<String, android.app.ContentProviderHolder> published = new java.util.HashMap<>();
    @Override public void publishContentProviders(IApplicationThread caller, java.util.List<android.app.ContentProviderHolder> providers) {
        if (providers == null) return;
        for (android.app.ContentProviderHolder h : providers) {
            if (h == null || h.info == null || h.info.authority == null) continue;
            for (String a : h.info.authority.split(";")) published.put(a, h);
        }
    }
    @Override public boolean refContentProvider(android.os.IBinder connection, int stable, int unstable) { return true; }
    @Override public void removeContentProvider(android.os.IBinder connection, boolean stable) {}

    /** ContentProvider を探す: アプリ自身のもの（publish されたもの）と Settings（本物では別のプロセスの SettingsProvider） */
    @Override public android.app.ContentProviderHolder getContentProvider(IApplicationThread caller, String callingPackage,
            String name, int userId, boolean stable) {
        String auth = name;
        int at = auth.indexOf('@');
        if (at >= 0) auth = auth.substring(at + 1);
        android.app.ContentProviderHolder mine = published.get(auth);
        if (mine != null) {
            android.app.ContentProviderHolder h = new android.app.ContentProviderHolder(mine.info);
            h.provider = mine.provider;
            h.noReleaseNeeded = true;
            return h;
        }
        if (SettingsProvider.AUTHORITY.equals(auth)) {
            android.content.pm.ProviderInfo pi = new android.content.pm.ProviderInfo();
            pi.authority = auth; pi.name = "com.android.providers.settings.SettingsProvider";
            pi.packageName = "com.android.providers.settings"; pi.exported = true;
            pi.applicationInfo = new ApplicationInfo(); pi.applicationInfo.packageName = pi.packageName;
            android.app.ContentProviderHolder h = new android.app.ContentProviderHolder(pi);
            h.provider = SettingsProvider.get();
            h.noReleaseNeeded = true;
            return h;
        }
        if (DocsProvider.AUTHORITY.equals(auth)) return DocsProvider.holder();
        Sys.log("無い ContentProvider: " + name);
        return null;
    }

    // 権限はぜんぶ許す
    @Override public int checkUriPermission(android.net.Uri uri, int pid, int uid, int mode, int userId, android.os.IBinder callerToken) { return android.content.pm.PackageManager.PERMISSION_GRANTED; }
    @Override public int[] checkUriPermissions(java.util.List<android.net.Uri> uris, int pid, int uid, int mode, int userId, android.os.IBinder callerToken) {
        return new int[uris == null ? 0 : uris.size()];
    }
    @Override public int checkContentUriPermissionFull(android.net.Uri uri, int pid, int uid, int mode, int userId) { return android.content.pm.PackageManager.PERMISSION_GRANTED; }
    @Override public void grantUriPermission(IApplicationThread caller, String targetPkg, android.net.Uri uri, int mode, int userId) {}
    @Override public void revokeUriPermission(IApplicationThread caller, String targetPkg, android.net.Uri uri, int mode, int userId) {}
    // ContentResolver.getType は、手に入らない提供者の型をここで聞いて、答えを待つ（答えないと時間切れまで止まる）。
    // DexVM の中で手に入らない提供者は他に無いので、本物と同じく「分からない（null）」とすぐ答える
    @Override public void getMimeTypeFilterAsync(android.net.Uri uri, int userId, android.os.RemoteCallback cb) {
        if (cb == null) return;
        android.os.Bundle b = new android.os.Bundle(); b.putString(android.content.ContentResolver.REMOTE_CALLBACK_RESULT, null);
        cb.sendResult(b);
    }
    @Override public int checkPermission(String perm, int pid, int uid) { return Unheld.check(perm, uid); }
    @Override public int checkPermissionForDevice(String perm, int pid, int uid, int deviceId) { return Unheld.check(perm, uid); }
    /** Log.wtf など: ログに出すだけ（アプリは終わらせない） */
    @Override public boolean handleApplicationWtf(android.os.IBinder app, String tag, boolean system,
            android.app.ApplicationErrorReport.ParcelableCrashInfo info, int pid) {
        Sys.log("wtf: " + tag + ": " + (info != null ? info.exceptionMessage : ""));
        return false;
    }

    /** アプリが落ちた（KillApplicationHandler: 受け止められなかった例外）。本物はここで「問題が発生しました」を出し、
     *  この後アプリが killProcess で自分を終わらせる。DexVM は覚えておき、終わった時に「ひらき直し」をしない（落ちる → 開く の繰り返しを防ぐ） */
    @Override public void handleApplicationCrash(android.os.IBinder app, android.app.ApplicationErrorReport.ParcelableCrashInfo info) {
        Sys.log("アプリが落ちました: " + (info != null ? info.exceptionClassName + ": " + info.exceptionMessage
                + (info.throwClassName != null ? "（" + info.throwClassName + "." + info.throwMethodName + " " + info.throwLineNumber + " 行）" : "") : "（詳しいことは分かりません）"));
        Sys.procNote(2, null);
    }

    /** bindApplication の後: 本物の ActivityTaskManager と同じく、起動の Activity を作って前に出す（LaunchActivityItem → ResumeActivityItem） */
    @Override public void finishAttachApplication(long startSeq, long timestamp) {
        android.content.pm.ActivityInfo info = Apps.launcherActivity();
        // ひらき直し: 前の起動でアプリが終わる直前に開くよう頼んだ Activity（ページが Sys.app("start") で渡す）。
        // このアプリの Activity で、外から開けるか自分の中で開くもの（マニフェストにある）だけ。Intent の中身（extras）は前のプロセスと一緒に無くなっている
        String want = Sys.app("start");
        if (want != null && !want.isEmpty()) {
            android.content.pm.ActivityInfo w = Apps.activity(want);
            if (w != null) { Sys.log("ひらき直し: アプリが頼んだ " + w.name + " を開きます（前の Intent の中身は引き継げません）"); info = w; }
            else Sys.log("ひらき直し: 頼まれた " + want + " はこのアプリの Activity ではないので、いつもの起動の画面を開きます");
        }
        if (info == null) { Sys.log("起動する Activity がありません"); return; }
        android.content.Intent intent = new android.content.Intent(android.content.Intent.ACTION_MAIN);
        if (info.name.equals(launcherName())) intent.addCategory(android.content.Intent.CATEGORY_LAUNCHER);
        intent.setComponent(new android.content.ComponentName(info.packageName, info.name));
        intent.setFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK | android.content.Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
        ActivityClientController.start(app, info, intent, null, null, -1);
    }
    private static String launcherName() {
        android.content.pm.ActivityInfo l = Apps.launcherActivity();
        return l != null ? l.name : "";
    }

    // ---- Service（Components に任せる） ----
    @Override public android.content.ComponentName startService(IApplicationThread caller, android.content.Intent service, String resolvedType,
            boolean requireForeground, String callingPackage, String callingFeatureId, int userId) throws android.os.RemoteException {
        return Components.startService(service);
    }
    @Override public int stopService(IApplicationThread caller, android.content.Intent service, String resolvedType, int userId) throws android.os.RemoteException {
        return Components.stopService(service);
    }
    @Override public boolean stopServiceToken(android.content.ComponentName className, android.os.IBinder token, int startId) throws android.os.RemoteException {
        return Components.stopServiceToken(token, startId);
    }
    @Override public int bindService(IApplicationThread caller, android.os.IBinder token, android.content.Intent service, String resolvedType,
            android.app.IServiceConnection connection, long flags, String callingPackage, int userId) throws android.os.RemoteException {
        return Components.bindService(service, connection);
    }
    @Override public int bindServiceInstance(IApplicationThread caller, android.os.IBinder token, android.content.Intent service, String resolvedType,
            android.app.IServiceConnection connection, long flags, String instanceName, String callingPackage, int userId) throws android.os.RemoteException {
        return Components.bindService(service, connection);
    }
    @Override public boolean unbindService(android.app.IServiceConnection connection) throws android.os.RemoteException { return Components.unbindService(connection); }
    @Override public void publishService(android.os.IBinder token, android.os.IBinder bindToken, android.os.IBinder service) throws android.os.RemoteException {
        Components.publishService(token, service);
    }
    @Override public void unbindFinished(android.os.IBinder token, android.os.IBinder bindToken) {}
    @Override public void serviceDoneExecuting(android.os.IBinder token, int type, int startId, int res) {}
    @Override public void setServiceForeground(android.content.ComponentName className, android.os.IBinder token, int id,
            android.app.Notification notification, int flags, int foregroundServiceType) {
        if (notification != null) Sys.log("前景の Service: " + className.getClassName());
    }
    @Override public android.os.IBinder peekService(android.content.Intent service, String resolvedType, String callingPackage) { return Components.peekService(service); }
    @Override public java.util.List<android.app.ActivityManager.RunningServiceInfo> getServices(int maxNum, int flags) { return Components.running(); }

    // ---- 放送 ----
    @Override public android.content.Intent registerReceiverWithFeature(IApplicationThread caller, String callerPackage, String callingFeatureId,
            String receiverId, android.content.IIntentReceiver receiver, android.content.IntentFilter filter, String requiredPermission, int userId, int flags) {
        return Components.register(receiver, filter);
    }
    @Override public android.content.Intent registerReceiver(IApplicationThread caller, String callerPackage, android.content.IIntentReceiver receiver,
            android.content.IntentFilter filter, String requiredPermission, int userId, int flags) {
        return Components.register(receiver, filter);
    }
    @Override public void unregisterReceiver(android.content.IIntentReceiver receiver) { Components.unregister(receiver); }
    @Override public int broadcastIntentWithFeature(IApplicationThread caller, String callingFeatureId, android.content.Intent intent, String resolvedType,
            android.content.IIntentReceiver resultTo, int resultCode, String resultData, Bundle resultExtras, String[] requiredPermissions,
            String[] excludedPermissions, String[] excludedPackages, int appOp, Bundle bOptions, boolean serialized, boolean sticky, int userId) throws android.os.RemoteException {
        return Components.broadcast(intent, resultTo, resultCode, resultData, resultExtras, serialized, sticky);
    }
    @Override public int broadcastIntent(IApplicationThread caller, android.content.Intent intent, String resolvedType, android.content.IIntentReceiver resultTo,
            int resultCode, String resultData, Bundle map, String[] requiredPermissions, int appOp, Bundle options, boolean serialized, boolean sticky, int userId) throws android.os.RemoteException {
        return Components.broadcast(intent, resultTo, resultCode, resultData, map, serialized, sticky);
    }
    @Override public void finishReceiver(android.os.IBinder who, int resultCode, String resultData, Bundle map, boolean abortBroadcast, int flags) {}

    // ---- PendingIntent ----
    @Override public android.content.IIntentSender getIntentSenderWithFeature(int type, String packageName, String featureId, android.os.IBinder token,
            String resultWho, int requestCode, android.content.Intent[] intents, String[] resolvedTypes, int flags, Bundle bOptions, int userId) {
        return Components.getSender(type, requestCode, intents, resolvedTypes, flags, bOptions);
    }
    @Override public android.content.IIntentSender getIntentSender(int type, String packageName, android.os.IBinder token, String resultWho,
            int requestCode, android.content.Intent[] intents, String[] resolvedTypes, int flags, Bundle bOptions, int userId) {
        return Components.getSender(type, requestCode, intents, resolvedTypes, flags, bOptions);
    }
    @Override public int sendIntentSender(IApplicationThread caller, android.content.IIntentSender target, android.os.IBinder whitelistToken, int code,
            android.content.Intent intent, String resolvedType, android.content.IIntentReceiver finishedReceiver, String requiredPermission, Bundle options) throws android.os.RemoteException {
        return Components.fire(Components.asSender(target), code, intent, finishedReceiver);
    }
    @Override public void cancelIntentSender(android.content.IIntentSender sender) { Components.cancel(sender); }
    @Override public android.content.Intent getIntentForIntentSender(android.content.IIntentSender sender) {
        Components.Sender s = Components.asSender(sender);
        return s == null || s.intents == null || s.intents.length == 0 ? null : new android.content.Intent(s.intents[s.intents.length - 1]);
    }
    @Override public boolean isIntentSenderAnActivity(android.content.IIntentSender sender) {
        Components.Sender s = Components.asSender(sender);
        return s != null && s.type == android.app.ActivityManager.INTENT_SENDER_ACTIVITY;
    }
    @Override public boolean isIntentSenderTargetedToPackage(android.content.IIntentSender sender) { return true; }
    @Override public android.app.ActivityManager.PendingIntentInfo getInfoForIntentSender(android.content.IIntentSender sender) {
        Components.Sender s = Components.asSender(sender);
        return new android.app.ActivityManager.PendingIntentInfo(Sys.app("package"), android.os.Process.myUid(),
                s != null && (s.flags & android.app.PendingIntent.FLAG_IMMUTABLE) != 0, s == null ? 0 : s.type);
    }
    // step56k: 取り消されたら知らせる（本物と同じ）。もう取り消されていたら false
    @Override public boolean registerIntentSenderCancelListenerEx(android.content.IIntentSender sender, com.android.internal.os.IResultReceiver receiver) { return Components.addCancelListener(sender, receiver); }

    // ---- プロセスとメモリ ----
    @Override public java.util.List<android.app.ActivityManager.RunningAppProcessInfo> getRunningAppProcesses() {
        android.app.ActivityManager.RunningAppProcessInfo p = new android.app.ActivityManager.RunningAppProcessInfo(
                Apps.applicationInfo().processName, android.os.Process.myPid(), new String[] { Sys.app("package") });
        p.uid = android.os.Process.myUid();
        p.importance = android.app.ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND;
        java.util.ArrayList<android.app.ActivityManager.RunningAppProcessInfo> l = new java.util.ArrayList<>();
        l.add(p);
        return l;
    }
    @Override public void getMyMemoryState(android.app.ActivityManager.RunningAppProcessInfo out) {
        out.processName = Apps.applicationInfo().processName; out.pid = android.os.Process.myPid(); out.uid = android.os.Process.myUid();
        out.importance = android.app.ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND;
    }
    @Override public void getMemoryInfo(android.app.ActivityManager.MemoryInfo out) {
        // Go 版（メモリの少ない端末）として動かす時は、1GB の端末の値を答える（ページの「Go 版」のスイッチ。ro.config.low_ram）
        if (android.app.ActivityManager.isLowRamDeviceStatic()) {
            out.totalMem = 1L << 30; out.availMem = 400L << 20; out.threshold = 96L << 20; out.lowMemory = false;
            return;
        }
        out.totalMem = 4L << 30; out.availMem = 2L << 30; out.threshold = 256L << 20; out.lowMemory = false;
    }
    @Override public android.content.pm.ParceledListSlice<android.app.ApplicationExitInfo> getHistoricalProcessExitReasons(String pkg, int pid, int maxNum, int userId) {
        return new android.content.pm.ParceledListSlice<>(new java.util.ArrayList<android.app.ApplicationExitInfo>());
    }
    @Override public void reportOptimizationInfo(android.os.IBinder token, String a, String b) {}
    @Override public boolean isUserAMonkey() { return false; }
    @Override public boolean isUserRunning(int userId, int flags) { return userId == 0 || userId == -2; }

    // --- step50: よく聞かれる問い ---
    private static boolean mine(int uid) { return uid == android.os.Process.myUid() || uid == android.os.Process.myUid() % 100000; }
    private static boolean minePkg(String pkg) { return pkg == null || pkg.equals(Sys.app("package")); }
    @Override public int getCurrentUserId() { return 0; }
    @Override public android.content.pm.UserInfo getCurrentUser() { return new android.content.pm.UserInfo(0, "Owner", android.content.pm.UserInfo.FLAG_PRIMARY | android.content.pm.UserInfo.FLAG_ADMIN | android.content.pm.UserInfo.FLAG_FULL); }
    @Override public int[] getRunningUserIds() { return new int[] { 0 }; }
    @Override public int handleIncomingUser(int callingPid, int callingUid, int userId, boolean allowAll, boolean requireFull, String name, String callerPackage) {
        return userId == -2 || userId == -3 || userId == -1 && !allowAll ? 0 : userId;
    }
    @Override public Configuration getConfiguration() { return new Configuration(android.content.res.Resources.getSystem().getConfiguration()); }
    @Override public boolean updateConfiguration(Configuration values) { return false; }
    @Override public int getUidProcessState(int uid, String callingPackage) { return mine(uid) ? android.app.ActivityManager.PROCESS_STATE_TOP : android.app.ActivityManager.PROCESS_STATE_NONEXISTENT; }
    @Override public int getPackageProcessState(String packageName, String callingPackage) { return minePkg(packageName) ? android.app.ActivityManager.PROCESS_STATE_TOP : android.app.ActivityManager.PROCESS_STATE_NONEXISTENT; }
    @Override public int getBindingUidProcessState(int uid, String callingPackage) { return getUidProcessState(uid, callingPackage); }
    @Override public int getUidProcessCapabilities(int uid, String callingPackage) { return mine(uid) ? 0x3f : 0; }
    @Override public boolean isUidActive(int uid, String callingPackage) { return mine(uid); }
    @Override public int getProcessLimit() { return -1; }
    @Override public int getLaunchedFromUid(android.os.IBinder activityToken) { return android.os.Process.myUid(); }
    @Override public String getLaunchedFromPackage(android.os.IBinder activityToken) { return Sys.app("package"); }
    @Override public int getTaskForActivity(android.os.IBinder token, boolean onlyRoot) { return 1; }
    @Override public boolean isTopOfTask(android.os.IBinder token) { return true; }
    @Override public long[] getProcessPss(int[] pids) {
        long[] r = new long[pids == null ? 0 : pids.length];
        long kb = (Runtime.getRuntime().totalMemory() - Runtime.getRuntime().freeMemory()) / 1024;
        for (int i = 0; i < r.length; i++) r[i] = pids[i] == android.os.Process.myPid() ? kb : 0;
        return r;
    }
    @Override public android.os.Debug.MemoryInfo[] getProcessMemoryInfo(int[] pids) {
        android.os.Debug.MemoryInfo[] r = new android.os.Debug.MemoryInfo[pids == null ? 0 : pids.length];
        for (int i = 0; i < r.length; i++) {
            r[i] = new android.os.Debug.MemoryInfo();
            if (pids[i] == android.os.Process.myPid()) { try { android.os.Debug.getMemoryInfo(r[i]); } catch (Throwable t) {} }
        }
        return r;
    }
    @Override public int getForegroundServiceType(android.content.ComponentName className, android.os.IBinder token) { return 0; }
    @Override public boolean startUserInBackground(int userId) { return userId == 0; }
    @Override public boolean switchUser(int userId) { return userId == 0; }
    @Override public boolean isTopActivityImmersive() { return false; }
    @Override public boolean registerForegroundServiceObserver(android.app.IForegroundServiceObserver callback) { return true; }
    @Override public boolean shouldServiceTimeOut(android.content.ComponentName className, android.os.IBinder token) { return false; }
    @Override public boolean hasServiceTimeLimitExceeded(android.content.ComponentName className, android.os.IBinder token) { return false; }
    @Override public long getUidLastIdleElapsedTime(int uid, String callingPackage) { return 0; }
    @Override public boolean enableAppFreezer(boolean enable) { return false; }
    @Override public boolean enableFgsNotificationRateLimit(boolean enable) { return true; }
    @Override public java.util.List<android.app.ActivityManager.RunningTaskInfo> getTasks(int maxNum) { try { return ActivityTaskManager().getTasks(maxNum, false, false, -1); } catch (android.os.RemoteException e) { throw e.rethrowFromSystemServer(); } }
    private static android.app.IActivityTaskManager ActivityTaskManager() { return android.app.ActivityTaskManager.getService(); }
    @Override public int startActivity(IApplicationThread caller, String callingPackage, android.content.Intent intent, String resolvedType,
            android.os.IBinder resultTo, String resultWho, int requestCode, int flags, android.app.ProfilerInfo profilerInfo, Bundle options) {
        try { return ActivityTaskManager().startActivity(caller, callingPackage, null, intent, resolvedType, resultTo, resultWho, requestCode, flags, profilerInfo, options); }
        catch (android.os.RemoteException e) { throw e.rethrowFromSystemServer(); }
    }
    @Override public int startActivityWithFeature(IApplicationThread caller, String callingPackage, String callingFeatureId, android.content.Intent intent, String resolvedType,
            android.os.IBinder resultTo, String resultWho, int requestCode, int flags, android.app.ProfilerInfo profilerInfo, Bundle options) {
        return startActivity(caller, callingPackage, intent, resolvedType, resultTo, resultWho, requestCode, flags, profilerInfo, options);
    }
    @Override public int startActivityAsUser(IApplicationThread caller, String callingPackage, android.content.Intent intent, String resolvedType,
            android.os.IBinder resultTo, String resultWho, int requestCode, int flags, android.app.ProfilerInfo profilerInfo, Bundle options, int userId) {
        return startActivity(caller, callingPackage, intent, resolvedType, resultTo, resultWho, requestCode, flags, profilerInfo, options);
    }
    @Override public int startActivityAsUserWithFeature(IApplicationThread caller, String callingPackage, String callingFeatureId, android.content.Intent intent, String resolvedType,
            android.os.IBinder resultTo, String resultWho, int requestCode, int flags, android.app.ProfilerInfo profilerInfo, Bundle options, int userId) {
        return startActivity(caller, callingPackage, intent, resolvedType, resultTo, resultWho, requestCode, flags, profilerInfo, options);
    }

    // --- step53 ---
    // 止まっている（応答の無い・落ちた）プロセスは無い。本物も無い時は null を返す
    @Override public java.util.List<android.app.ActivityManager.ProcessErrorStateInfo> getProcessesInErrorState() { return null; }
    @Override public boolean isBackgroundRestricted(String pkg) { return false; }
    private static byte[] stateSummary;
    @Override public void setProcessStateSummary(byte[] state) {
        if (state != null && state.length > 128) throw new IllegalArgumentException("128 バイトまでです");
        stateSummary = state == null ? null : state.clone();
    }
    @Override public void appNotResponding(String reason) { Sys.log("アプリが「応答なし」を知らせました: " + reason); }
    @Override public void setActivityLocusContext(android.content.ComponentName activity, android.content.LocusId locusId, android.os.IBinder appToken) {}
    @Override public void setDumpHeapDebugLimit(String processName, int uid, long maxMemSize, String reportPackage) {}
    @Override public android.app.PendingIntent getRunningServiceControlPanel(android.content.ComponentName service) { return null; }
    // ---------------- step56k ----------------
    // 起動の記録の「終わった」知らせ: このアプリの起動はもう終わっているので、登録されたら記録を 1 つ返す
    private final java.util.ArrayList<android.app.IApplicationStartInfoCompleteListener> startListeners56k = new java.util.ArrayList<>();
    @Override public void addApplicationStartInfoCompleteListener(android.app.IApplicationStartInfoCompleteListener l, int userId) {
        if (l == null) return;
        synchronized (startListeners56k) { startListeners56k.add(l); }
    }
    @Override public void removeApplicationStartInfoCompleteListener(android.app.IApplicationStartInfoCompleteListener l, int userId) {
        if (l == null) return;
        synchronized (startListeners56k) { startListeners56k.removeIf(x -> x.asBinder() == l.asBinder()); }
    }
    // 起動の理由の記録: DexVM はアプリの起動を記録していない（本物も記録が無ければ空）
    @Override public android.content.pm.ParceledListSlice<android.app.ApplicationStartInfo> getHistoricalProcessStartReasons(String pkg, int max, int userId) {
        return android.content.pm.ParceledListSlice.emptyList();
    }
    // 自分のアプリのデータを消す: 本物はデータを消してからアプリを止める。DexVM はアプリの記憶を消すとそのまま動けなくなるので、
    // 本物と同じく「消した」知らせを返してからアプリを終える
    @Override public boolean clearApplicationUserData(String pkg, boolean keepState, android.content.pm.IPackageDataObserver observer, int userId) {
        String me = Sys.app("package");
        if (pkg == null || !pkg.equals(me)) throw DefHit.deny("ActivityManagerService.clearApplicationUserData", "android.permission.CLEAR_APP_USER_DATA");
        String dir = Apps.applicationInfo().dataDir;
        boolean ok = dir != null && wipe56k(new java.io.File(dir), true);
        Sys.log("アプリのデータを消しました（clearApplicationUserData）: " + dir + (ok ? "" : "（一部消せませんでした）"));
        if (observer != null) try { observer.onRemoveCompleted(pkg, ok); } catch (Exception e) { }
        android.os.Process.killProcess(android.os.Process.myPid());
        return true;
    }
    private static boolean wipe56k(java.io.File f, boolean top) {
        boolean ok = true;
        java.io.File[] l = f.listFiles();
        if (l != null) for (java.io.File c : l) {
            // 本物と同じく lib（.so の置き場）は残す
            if (top && c.getName().equals("lib")) continue;
            ok &= wipe56k(c, false);
        }
        if (!top) ok &= f.delete();
        return ok;
    }
    @Override public boolean finishActivity(android.os.IBinder token, int resultCode, android.content.Intent resultData, int finishTask) {
        return ActivityClientController.get().finishActivity(token, resultCode, resultData, finishTask);
    }
    @Override public android.content.pm.ParceledListSlice getRecentTasks(int max, int flags, int userId) {
        return ((ActivityTaskManagerService) ServiceManager.INSTANCE.getService("activity_task")).getRecentTasks(max, flags, userId);
    }
    // 本物の getTagForIntentSenderLocked と同じ形: 頭の文字 + アクション（無ければ部品の短い名前、それも無ければ "?"）
    @Override public String getTagForIntentSender(android.content.IIntentSender sender, String prefix) {
        android.content.Intent it = getIntentForIntentSender(sender);
        if (it == null) return null;
        StringBuilder sb = new StringBuilder(128);
        if (prefix != null) sb.append(prefix);
        if (it.getAction() != null) sb.append(it.getAction());
        else if (it.getComponent() != null) it.getComponent().appendShortString(sb);
        else sb.append('?');
        return sb.toString();
    }
    // 止めている（凍らせている）プロセスは無い
    @Override public int[] getUidFrozenState(int[] uids) {
        int[] r = new int[uids == null ? 0 : uids.length];
        java.util.Arrays.fill(r, android.app.ActivityManager.UidFrozenStateChangedCallback.UID_FROZEN_STATE_UNFROZEN);
        return r;
    }
    @Override public boolean moveActivityTaskToBack(android.os.IBinder token, boolean nonRoot) {
        return ActivityClientController.get().moveActivityTaskToBack(token, nonRoot);
    }
    @Override public void moveTaskToFront(android.app.IApplicationThread app, String pkg, int taskId, int flags, android.os.Bundle options) {
        DefHit.need("ActivityManagerService.moveTaskToFront", "android.permission.REORDER_TASKS");
        ((ActivityTaskManagerService) ServiceManager.INSTANCE.getService("activity_task")).moveTaskToFront(app, pkg, taskId, flags, options);
    }
    // 決まった uid だけの見張り: 本物は PACKAGE_USAGE_STATS が要る。見張りの印（Binder）を返し、後で uid を足し引きする
    @Override public android.os.IBinder registerUidObserverForUids(android.app.IUidObserver o, int which, int cutpoint, String pkg, int[] uids) {
        DefHit.need("ActivityManagerService.registerUidObserverForUids", "android.permission.PACKAGE_USAGE_STATS");
        // DexVM の uid はこのアプリ 1 つで、状態は変わらないので知らせは来ない
        return new android.os.Binder();
    }
    // 残る放送を取り消す: 本物は BROADCAST_STICKY が要る
    @Override public void unbroadcastIntent(android.app.IApplicationThread caller, android.content.Intent intent, int userId) {
        DefHit.need("ActivityManagerService.unbroadcastIntent", "android.permission.BROADCAST_STICKY");
        Components.unsticky(intent);
    }
    // 取り消しの知らせ: 登録は registerIntentSenderCancelListenerEx。外すだけ
    @Override public void unregisterIntentSenderCancelListener(android.content.IIntentSender sender, com.android.internal.os.IResultReceiver receiver) {
        Components.removeCancelListener(sender, receiver);
    }
}
