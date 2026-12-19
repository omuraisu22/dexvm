package dexvm.sys;

import android.app.ActivityManager;
import android.app.IActivityClientController;
import android.app.IActivityTaskManager;
import android.app.IApplicationThread;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.pm.ResolveInfo;
import android.os.Bundle;
import android.os.IBinder;

/** 本物の ActivityTaskManagerService の代わり（Activity の積み重ねは ActivityClientController が持つ） */
public abstract class ActivityTaskManagerService extends ActivityTaskManagerServiceDefaults {
    @Override public IActivityClientController getActivityClientController() { return ActivityClientController.get(); }

    @Override public int startActivity(IApplicationThread caller, String callingPackage, String callingFeatureId, Intent intent, String resolvedType,
            IBinder resultTo, String resultWho, int requestCode, int flags, android.app.ProfilerInfo profilerInfo, Bundle options) {
        if (DocPicker.handles(intent)) {
            DocPicker.start(intent, resultTo, resultWho, requestCode);
            return ActivityManager.START_SUCCESS;
        }
        PackageManagerService pm = (PackageManagerService) ServiceManager.INSTANCE.getService("package");
        ResolveInfo ri = pm.resolveIntent(intent, resolvedType, 0, 0);
        if (ri == null || ri.activityInfo == null) {
            // 端末の「設定」アプリの画面（android.settings.…）: DexVM には設定アプリが無い。本物の端末ならかならずある画面なので、
            // アプリは確かめずに開くことが多い（NewPipe の「アプリの言語」など）。開けなかったことにすると例外でアプリが落ちるので、
            // 開いたことにして何もしない（アプリはそのまま続く）
            if (isSystemSettings(intent)) {
                Sys.log("端末の設定の画面は DexVM に無いので、開いたことにしました: " + intent);
                return ActivityManager.START_SUCCESS;
            }
            Sys.log("開ける Activity が無い: " + intent);
            return ActivityManager.START_INTENT_NOT_RESOLVED;
        }
        ActivityInfo info = ri.activityInfo;
        Intent it = new Intent(intent);
        it.setComponent(new android.content.ComponentName(info.packageName, info.name));
        ActivityClientController.start(caller, info, it, resultTo, resultWho, requestCode);
        // この画面が前に出る前にアプリが自分を終わらせたら（ProcessPhoenix などの「ひらき直し」）、本物と同じくこの画面を新しいプロセスで開く
        synchronized (ActivityClientController.class) {
            ActivityClientController.Rec top = ActivityClientController.stack.isEmpty() ? null : ActivityClientController.stack.get(ActivityClientController.stack.size() - 1);
            ActivityClientController.pendingStart = top != null ? top.token : null;
        }
        Sys.procNote(1, info.packageName + "/" + info.name);
        return ActivityManager.START_SUCCESS;
    }
    /** 端末の設定アプリが受ける Intent か（アプリ自身の中に受け手があれば、そちらが先に見つかっている） */
    static boolean isSystemSettings(Intent intent) {
        if (intent == null) return false;
        String a = intent.getAction();
        if (a == null) return false;
        if (intent.getComponent() != null && !"com.android.settings".equals(intent.getComponent().getPackageName())) return false;
        return a.startsWith("android.settings.") || a.startsWith("android.provider.Settings.") || a.equals("android.intent.action.MANAGE_APP_PERMISSIONS")
            || a.equals("android.intent.action.POWER_USAGE_SUMMARY") || a.equals("android.app.action.SET_NEW_PASSWORD");
    }

    @Override public int startActivityAsUser(IApplicationThread caller, String callingPackage, String callingFeatureId, Intent intent, String resolvedType,
            IBinder resultTo, String resultWho, int requestCode, int flags, android.app.ProfilerInfo profilerInfo, Bundle options, int userId) {
        return startActivity(caller, callingPackage, callingFeatureId, intent, resolvedType, resultTo, resultWho, requestCode, flags, profilerInfo, options);
    }

    /** アプリのタスクの一覧（DexVM はタスク 1 つ） */
    @Override public java.util.List<IBinder> getAppTasks(String pkg) {
        java.util.ArrayList<IBinder> l = new java.util.ArrayList<>();
        if (!ActivityClientController.stack.isEmpty()) l.add(((AppTask) Sys.make("dexvm.sys.AppTask")).asBinder());
        return l;
    }
    @Override public java.util.List<ActivityManager.RunningTaskInfo> getTasks(int max, boolean filterOnlyVisible, boolean keepIntentExtra, int displayId) {
        java.util.ArrayList<ActivityManager.RunningTaskInfo> l = new java.util.ArrayList<>();
        if (!ActivityClientController.stack.isEmpty() && max > 0) {
            ActivityManager.RunningTaskInfo r = new ActivityManager.RunningTaskInfo();
            AppTask.fill(r);
            l.add(r);
        }
        return l;
    }

    // --- step56j ---
    /** IntentSender.startIntentSenderForResult など: PendingIntent の中の Intent を、結果の受け手つきで開く */
    @Override public int startActivityIntentSender(IApplicationThread caller, android.content.IIntentSender target, IBinder whitelistToken,
            Intent fillInIntent, String resolvedType, IBinder resultTo, String resultWho, int requestCode, int flagsMask, int flagsValues, Bundle options) {
        Components.Sender s = Components.asSender(target);
        if (s == null || s.intents == null || s.intents.length == 0) return ActivityManager.START_CANCELED;
        if (s.type != ActivityManager.INTENT_SENDER_ACTIVITY) {
            // 本物も Activity 以外（放送・Service）はそのまま送るだけ
            try { Components.fire(s, 0, fillInIntent, null); } catch (android.os.RemoteException e) { return ActivityManager.START_CANCELED; }
            return ActivityManager.START_SUCCESS;
        }
        Intent it = new Intent(s.intents[s.intents.length - 1]);
        if (fillInIntent != null && (s.flags & android.app.PendingIntent.FLAG_IMMUTABLE) == 0) it.fillIn(fillInIntent, 0);
        flagsMask &= ~Intent.IMMUTABLE_FLAGS;
        it.setFlags((it.getFlags() & ~flagsMask) | (flagsValues & flagsMask));
        if ((s.flags & android.app.PendingIntent.FLAG_ONE_SHOT) != 0) Components.cancel(s);
        Bundle o = options != null ? options : s.options;
        return startActivity(caller, Sys.app("package"), null, it, resolvedType, resultTo, resultWho, requestCode, 0, null, o);
    }
    /** ActivityManager.addAppTask: DexVM はタスクを 1 つしか持てないので、新しいタスクは作れない（-1 = 作れなかった） */
    @Override public int addAppTask(IBinder activityToken, Intent intent, ActivityManager.TaskDescription description, android.graphics.Bitmap thumbnail) {
        Sys.log("新しいタスクは作れません（DexVM のタスクは 1 つだけ）: " + intent);
        return android.app.ActivityTaskManager.INVALID_TASK_ID;
    }

    // --- step50 ---
    @Override public int getLastResumedActivityUserId() { return 0; }
    @Override public int getPackageScreenCompatMode(String packageName) { return -2; }   // COMPAT_MODE_NEVER
    @Override public int getFrontActivityScreenCompatMode() { return -2; }
    @Override public boolean isActivityStartAllowedOnDisplay(int displayId, Intent intent, String resolvedType, int userId) { return displayId == 0; }
    @Override public boolean supportsLocalVoiceInteraction() { return false; }
    @Override public int startActivities(IApplicationThread caller, String callingPackage, String callingFeatureId, Intent[] intents, String[] resolvedTypes,
            IBinder resultTo, Bundle options, int userId) {
        int r = ActivityManager.START_SUCCESS;
        for (int i = 0; intents != null && i < intents.length; i++) {
            r = startActivity(caller, callingPackage, callingFeatureId, intents[i], resolvedTypes == null ? null : resolvedTypes[i], i == 0 ? resultTo : null, null, -1, 0, null, i == intents.length - 1 ? options : null);
            if (r < 0) break;
        }
        return r;
    }
    // step51: 端末の入力・GLES の版（ゲームが確かめる）
    @Override public android.content.pm.ConfigurationInfo getDeviceConfigurationInfo() {
        android.content.pm.ConfigurationInfo c = new android.content.pm.ConfigurationInfo();
        c.reqTouchScreen = android.content.res.Configuration.TOUCHSCREEN_FINGER;
        c.reqKeyboardType = android.content.res.Configuration.KEYBOARD_NOKEYS;
        c.reqNavigation = android.content.res.Configuration.NAVIGATION_NONAV;
        c.reqInputFeatures = 0;
        c.reqGlEsVersion = 0x00030002;
        return c;
    }

    // --- step53 ---
    // 最近使ったタスク: DexVM のタスクは 1 つ（動いているアプリ）だけ
    @Override public android.content.pm.ParceledListSlice<ActivityManager.RecentTaskInfo> getRecentTasks(int max, int flags, int userId) {
        java.util.ArrayList<ActivityManager.RecentTaskInfo> l = new java.util.ArrayList<>();
        if (!ActivityClientController.stack.isEmpty() && max > 0) {
            ActivityManager.RecentTaskInfo r = new ActivityManager.RecentTaskInfo();
            AppTask.fill(r);
            r.persistentId = r.taskId;
            l.add(r);
        }
        return new android.content.pm.ParceledListSlice<>(l);
    }
    // タスクは 1 つで、いつも前にある
    @Override public void moveTaskToFront(IApplicationThread app, String callingPackage, int taskId, int flags, Bundle options) {}
    @Override public int getLockTaskModeState() { return ActivityManager.LOCK_TASK_MODE_NONE; }
    // 最近使ったアプリの一覧の絵の大きさ（本物は画面の大きさから決まる。ここでは画面の半分）
    @Override public android.graphics.Point getAppTaskThumbnailSize() {
        android.util.DisplayMetrics dm = android.content.res.Resources.getSystem().getDisplayMetrics();
        return new android.graphics.Point(Math.max(1, dm.widthPixels / 2), Math.max(1, dm.heightPixels / 2));
    }
    // 画面を撮った時の知らせ: iPad の画面の写真はアプリに伝わらないので、知らせることは無い
    @Override public void registerScreenCaptureObserver(IBinder activityToken, android.app.IScreenCaptureObserver observer) {}
    @Override public void unregisterScreenCaptureObserver(IBinder activityToken, android.app.IScreenCaptureObserver observer) {}
    // --- step56k
    // 本物: 置き場が「recent_images」でない道は IllegalArgumentException。DexVM は最近の画面の絵を保存しないので、正しい道でも null
    @Override public android.graphics.Bitmap getTaskDescriptionIcon(String filePath, int userId) {
        java.io.File f = filePath == null ? null : new java.io.File(filePath);
        if (f == null || f.getParentFile() == null || !"recent_images".equals(f.getParentFile().getName()))
            throw new IllegalArgumentException("Bad file path: " + filePath + " passed for userId " + userId);
        return null;
    }
    // 起動して待つ: 起動そのものは startActivity と同じ。DexVM の起動は同じスレッドで順に進むので、結果はすぐ分かる
    @Override public android.app.WaitResult startActivityAndWait(IApplicationThread caller, String callingPackage, String callingFeatureId, Intent intent, String resolvedType,
            IBinder resultTo, String resultWho, int requestCode, int flags, android.app.ProfilerInfo profilerInfo, Bundle options, int userId) {
        long t0 = android.os.SystemClock.uptimeMillis();
        android.app.WaitResult w = new android.app.WaitResult();
        w.result = startActivity(caller, callingPackage, callingFeatureId, intent, resolvedType, resultTo, resultWho, requestCode, flags, profilerInfo, options);
        w.who = intent == null ? null : intent.getComponent();
        w.totalTime = android.os.SystemClock.uptimeMillis() - t0;
        w.launchState = android.app.WaitResult.LAUNCH_STATE_WARM;
        return w;
    }
}
