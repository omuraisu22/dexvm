package dexvm.sys;

import android.app.IActivityClientController;
import android.app.IApplicationThread;
import android.app.ResultInfo;
import android.app.servertransaction.ActivityResultItem;
import android.app.servertransaction.ClientTransaction;
import android.app.servertransaction.ClientTransactionItem;
import android.app.servertransaction.DestroyActivityItem;
import android.app.servertransaction.LaunchActivityItem;
import android.app.servertransaction.PauseActivityItem;
import android.app.servertransaction.ResumeActivityItem;
import android.app.servertransaction.StopActivityItem;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.res.Configuration;
import android.os.Binder;
import android.os.Bundle;
import android.os.IBinder;
import java.util.ArrayList;
import java.util.Collections;

/**
 * Activity の積み重ね（本物の ActivityTaskManager の Task と ActivityRecord）と、Activity からの知らせを受ける係（本物の ActivityClientController）。
 * 起動・終わりの順番は本物と同じ: 前を pause → 新しいのを launch・resume → 前を stop。終わる時は pause → 下のを（結果があれば渡して）resume → destroy。
 */
public abstract class ActivityClientController extends ActivityClientControllerDefaults {
    // 画面ロックは無いので、KeyguardManager.requestDismissKeyguard にはすぐ「外れた」と知らせる
    @Override public void dismissKeyguard(android.os.IBinder token, com.android.internal.policy.IKeyguardDismissCallback cb, CharSequence msg) {
        if (cb != null) try { cb.onDismissSucceeded(); } catch (android.os.RemoteException e) {}
    }
    private static ActivityClientController sInstance;
    static synchronized ActivityClientController get() {
        if (sInstance == null) sInstance = (ActivityClientController) Sys.make("dexvm.sys.ActivityClientController");
        return sInstance;
    }

    static final class Rec {
        final IBinder token = new Binder();
        ActivityInfo info; Intent intent;
        Rec resultTo; String resultWho; int requestCode;
    }
    static final ArrayList<Rec> stack = new ArrayList<>();
    static IApplicationThread app;

    static Rec find(IBinder token) {
        for (Rec r : stack) if (r.token == token) return r;
        return null;
    }
    static void send(ClientTransactionItem... items) {
        ClientTransaction t = new ClientTransaction(app);
        for (ClientTransactionItem i : items) t.addTransactionItem(i);
        try { app.scheduleTransaction(t); } catch (android.os.RemoteException e) { throw new RuntimeException(e); }
    }

    /** Activity を起動して前に出す */
    static synchronized void start(IApplicationThread thread, ActivityInfo info, Intent intent, IBinder resultTo, String resultWho, int requestCode) {
        if (thread != null) app = thread;
        Rec prev = stack.isEmpty() ? null : stack.get(stack.size() - 1);
        Rec r = new Rec();
        r.info = info; r.intent = intent;
        r.resultTo = resultTo != null ? find(resultTo) : null; r.resultWho = resultWho; r.requestCode = requestCode;
        Sys.log("Activity を起動: " + info.name);
        // マニフェストで別のプロセス（android:process）に置かれた画面: DexVM はプロセスが 1 つなので同じ中で動かすが、
        // その画面がある間の killProcess(自分) は「別のプロセスから主のプロセスを終わらせる頼み」として扱う（RealExit.swift。ProcessPhoenix の形）
        if (info.processName != null && info.applicationInfo != null && info.applicationInfo.processName != null
                && !info.processName.equals(info.applicationInfo.processName)) {
            otherProcToken = r.token;
            Sys.procNote(4, info.processName);
        }
        if (prev != null) send(new PauseActivityItem(prev.token, false, true, false, false));
        stack.add(r);
        Configuration cfg = Apps.configuration();
        LaunchActivityItem launch = new LaunchActivityItem(
                r.token, intent, System.identityHashCode(r.token), info, cfg, new Configuration(), 0, null, null,
                android.app.ActivityManager.PROCESS_STATE_TOP, null, null, null, null, null, true, null,
                new Binder(), get(), new Binder(), false, null, null,
                new android.window.ActivityWindowInfo(), 0);
        send(launch, new ResumeActivityItem(r.token, true, false));
        if (prev != null) send(new StopActivityItem(prev.token));
    }

    /** 画面を出さない「選ぶ係」の結果を渡す: 呼んだ Activity を pause → 結果を渡して resume（本物で別の画面が前に出て戻る時と同じ順） */
    static synchronized void deliverResult(IBinder resultTo, String resultWho, int requestCode, int resultCode, Intent data) {
        Rec r = find(resultTo);
        if (r == null || app == null) return;
        send(new PauseActivityItem(r.token, false, true, false, false));
        ResultInfo ri = new ResultInfo(resultWho, requestCode, resultCode, data);
        send(new ActivityResultItem(r.token, Collections.singletonList(ri)), new ResumeActivityItem(r.token, true, false));
    }

    @Override public boolean finishActivity(IBinder token, int resultCode, Intent resultData, int finishTask) {
        Rec r; boolean endedOther = false;
        synchronized (ActivityClientController.class) {
            r = find(token);
            if (r == null) return false;
            int i = stack.indexOf(r);
            boolean top = i == stack.size() - 1;
            stack.remove(i);
            Sys.log("Activity を終える: " + r.info.name);
            if (r.token == otherProcToken) { otherProcToken = null; endedOther = true; }
            if (top) send(new PauseActivityItem(r.token, true, false, false, false));
            Rec next = stack.isEmpty() ? null : stack.get(stack.size() - 1);
            if (top && next != null) {
                if (r.resultTo == next && r.requestCode >= 0) {
                    ResultInfo ri = new ResultInfo(r.resultWho, r.requestCode, resultCode, resultData);
                    send(new ActivityResultItem(next.token, Collections.singletonList(ri)), new ResumeActivityItem(next.token, true, false));
                } else {
                    send(new ResumeActivityItem(next.token, true, false));
                }
            }
            send(new DestroyActivityItem(r.token, true));
            if (stack.isEmpty()) Sys.log("Activity がもう無い（アプリの画面が閉じた）");
        }
        // 別のプロセスの画面が終わった（頼まれていれば、ここで主のプロセスも終わる）。鍵の外で知らせる
        if (endedOther) Sys.procNote(5, null);
        return true;
    }
    @Override public boolean finishActivityAffinity(IBinder token) { return finishActivity(token, 0, null, 0); }
    // 戻るボタン（Android 13 からは Activity.onBackPressed がここへ聞きに来て、「終えて」と言われた時だけ終える）。
    // 本物: 家の画面から開いた一番下の画面なら終えずに後ろへ下げる。それ以外は終える。
    // DexVM には家の画面が無いので、一番下の画面（ランチャーから開いたもの）はそのまま残す（下げても戻る先が無いため）。
    private static boolean toldRootBack;
    @Override public void onBackPressed(IBinder token, android.app.IRequestFinishCallback cb) {
        boolean finish;
        synchronized (ActivityClientController.class) {
            Rec r = find(token);
            if (r == null) return;
            boolean root = stack.indexOf(r) == 0;
            boolean launcher = r.intent != null && Intent.ACTION_MAIN.equals(r.intent.getAction()) && r.intent.hasCategory(Intent.CATEGORY_LAUNCHER);
            finish = !(root && launcher);
            if (!finish && !toldRootBack) { toldRootBack = true; Sys.log("戻る: 一番下の画面なので終えません（本物は家の画面へ下げますが、DexVM には家の画面がありません）"); }
        }
        if (finish && cb != null) try { cb.requestFinish(); } catch (android.os.RemoteException e) {}
    }
    // Activity.finishActivity(requestCode): この画面が結果を待って開いた画面を終える（本物の finishSubActivity）
    @Override public void finishSubActivity(IBinder token, String resultWho, int requestCode) {
        ArrayList<Rec> hit = new ArrayList<>();
        synchronized (ActivityClientController.class) {
            Rec me = find(token);
            if (me == null) return;
            for (Rec r : stack) if (r.resultTo == me && r.requestCode == requestCode && (resultWho == null ? r.resultWho == null : resultWho.equals(r.resultWho))) hit.add(r);
        }
        for (Rec r : hit) finishActivity(r.token, android.app.Activity.RESULT_CANCELED, null, 0);
    }
    @Override public boolean moveActivityTaskToBack(IBinder token, boolean nonRoot) { return false; }
    /** アプリが開くよう頼んだ画面で、まだ前に出ていないもの（この間にアプリが自分を終わらせたら、本物と同じく新しいプロセスで開く） */
    static IBinder pendingStart;
    /** 別のプロセス（android:process）に置かれた画面のうち、今あるもの */
    static IBinder otherProcToken;
    @Override public void activityResumed(IBinder token, boolean handleSplashScreenExit) {
        synchronized (ActivityClientController.class) {
            if (token == null || token != pendingStart) return;
            pendingStart = null;
        }
        Sys.procNote(3, null);   // 頼まれた画面はこのプロセスで出た（もう「開き直す」ものは無い）
    }
    @Override public void activityPaused(IBinder token) { }
    @Override public void activityStopped(IBinder token, Bundle state, android.os.PersistableBundle persistentState,
            android.app.HandoffActivityData handoff, CharSequence description) { }
    @Override public void activityDestroyed(IBinder token) { }
    @Override public void activityIdle(IBinder token, Configuration config, boolean stopProfiling) {}
    @Override public void activityTopResumedStateLost(IBinder token) {}
    @Override public void setTaskDescription(IBinder token, android.app.ActivityManager.TaskDescription td) {}
    @Override public void reportSizeConfigurations(IBinder token, android.window.SizeConfigurationBuckets sizeConfigurations) {}
    @Override public boolean isTopOfTask(IBinder token) { synchronized (ActivityClientController.class) { return !stack.isEmpty() && stack.get(stack.size() - 1).token == token; } }
    @Override public int getTaskForActivity(IBinder token, boolean onlyRoot) { return 1; }
    @Override public android.content.ComponentName getCallingActivity(IBinder token) {
        Rec r = find(token);
        return r != null && r.resultTo != null ? new android.content.ComponentName(r.resultTo.info.packageName, r.resultTo.info.name) : null;
    }
    @Override public String getCallingPackage(IBinder token) {
        Rec r = find(token);
        return r != null && r.resultTo != null ? r.resultTo.info.packageName : null;
    }

    // --- step50 ---
    private static final java.util.HashMap<IBinder, Integer> orient = new java.util.HashMap<>();
    @Override public void setRequestedOrientation(IBinder token, int requestedOrientation) { synchronized (orient) { orient.put(token, requestedOrientation); } }
    @Override public int getRequestedOrientation(IBinder token) {
        synchronized (orient) { Integer o = orient.get(token); if (o != null) return o; }
        synchronized (ActivityClientController.class) { Rec r = find(token); return r != null && r.info != null ? r.info.screenOrientation : -1; }
    }
    @Override public int getLaunchedFromUid(IBinder token) { return android.os.Process.myUid(); }
    @Override public int getActivityCallerUid(IBinder activityToken, IBinder callerToken) { return android.os.Process.myUid(); }
    @Override public boolean willActivityBeVisible(IBinder token) { return true; }
    @Override public boolean convertToTranslucent(IBinder token, Bundle options) { return false; }
    @Override public boolean convertFromTranslucent(IBinder token) { return false; }
    @Override public boolean releaseActivityInstance(IBinder token) { return false; }
    @Override public boolean shouldUpRecreateTask(IBinder token, String destAffinity) { return false; }
    /** 上へ戻る: 積み重ねの下に行き先があれば、その上を全部終える */
    @Override public boolean navigateUpTo(IBinder token, Intent destIntent, String resolvedType, int resultCode, Intent resultData) {
        if (destIntent == null || destIntent.getComponent() == null) return false;
        String cls = destIntent.getComponent().getClassName();
        java.util.ArrayList<IBinder> above = new java.util.ArrayList<>();
        synchronized (ActivityClientController.class) {
            Rec self = find(token);
            if (self == null) return false;
            int i = stack.indexOf(self), dest = -1;
            for (int k = i - 1; k >= 0; k--) if (stack.get(k).info != null && cls.equals(stack.get(k).info.name)) { dest = k; break; }
            if (dest < 0) return false;
            for (int k = stack.size() - 1; k > dest; k--) above.add(stack.get(k).token);
        }
        for (int k = 0; k < above.size(); k++) finishActivity(above.get(k), k == above.size() - 1 ? resultCode : 0, k == above.size() - 1 ? resultData : null, 0);
        return true;
    }
    // step51
    @Override public String getLaunchedFromPackage(IBinder token) { return Sys.app("package"); }

    // --- step53 ---
    private final java.util.WeakHashMap<IBinder, Boolean> immersive = new java.util.WeakHashMap<>();
    @Override public void setImmersive(IBinder token, boolean on) { synchronized (immersive) { immersive.put(token, on); } }
    @Override public boolean isImmersive(IBinder token) { synchronized (immersive) { Boolean b = immersive.get(token); return b != null && b; } }
    // 画面の移り変わりのアニメーションは DexVM のページでは描かない（すぐ切り替わる）。指定は受け取るだけ
    @Override public void overridePendingTransition(IBinder token, String pkg, int enterAnim, int exitAnim, int backgroundColor) {}
    @Override public void overrideActivityTransition(IBinder token, boolean open, int enterAnim, int exitAnim, int backgroundColor) {}
    @Override public void clearOverrideActivityTransition(IBinder token, boolean open) {}
    @Override public void reportActivityFullyDrawn(IBinder token, boolean restoredFromBundle) { Sys.log("画面を描き終わりました（reportFullyDrawn）"); }
    // 鍵をかけた画面（ロック画面）は無いので、ロックの上に出す・画面をつける指定は何もしなくてよい
    @Override public void setShowWhenLocked(IBinder token, boolean show) {}
    @Override public void setInheritShowWhenLocked(IBinder token, boolean inherit) {}
    @Override public void setTurnScreenOn(IBinder token, boolean turnOn) {}
    // 最近使ったアプリの一覧の絵・大きな重ね表示: 一覧は無い
    @Override public void setRecentsScreenshotEnabled(IBinder token, boolean enabled) {}
    @Override public void setShouldDockBigOverlays(IBinder token, boolean shouldDock) {}
    @Override public void invalidateHomeTaskSnapshot(IBinder token) {}
    // 小さい窓（ピクチャーインピクチャー）・VR・アシスタント・声の操作は無い（本物でも、その部品の無い端末ではこう答える）
    @Override public void setPictureInPictureParams(IBinder token, android.app.PictureInPictureParams params) {}
    @Override public boolean enterPictureInPictureMode(IBinder token, android.app.PictureInPictureParams params) { return false; }
    @Override public int setVrMode(IBinder token, boolean enabled, android.content.ComponentName packageName) { return enabled ? -1 : 0; }
    @Override public boolean showAssistFromActivity(IBinder token, Bundle args) { return false; }
    @Override public void startLocalVoiceInteraction(IBinder token, Bundle options) {}
    @Override public void stopLocalVoiceInteraction(IBinder token) {}
    @Override public void showLockTaskEscapeMessage(IBinder token) {}
    @Override public void registerRemoteAnimations(IBinder token, android.view.RemoteAnimationDefinition definition) {}
    @Override public void unregisterRemoteAnimations(IBinder token) {}
    @Override public void setForceSendResultForMediaProjection(IBinder token) {}

    // --- step53: 画面分割は無いので、全画面にする・戻すの頼みには「できない」と答える（本物も同じ形で返す）
    @Override public void requestMultiwindowFullscreen(android.os.IBinder token, int req, android.os.IRemoteCallback cb) {
        if (cb == null) return;
        android.os.Bundle b = new android.os.Bundle();
        b.putString("error", "このアプリは画面分割の中にいません");
        try { cb.sendResult(b); } catch (Exception e) { }
    }
    // --- step56k
    // 呼び出し元のパッケージ: 画面を開いたのは同じアプリ（本物も、呼び出し元が分かる時だけ名前を返す）
    @Override public String getActivityCallerPackage(IBinder activityToken, IBinder callerToken) { return getCallingPackage(activityToken); }
    // 1 つ下の画面: 同じタスクの中で、すぐ下にある画面
    @Override public IBinder getActivityTokenBelow(IBinder token) {
        synchronized (ActivityClientController.class) {
            for (int i = stack.size() - 1; i > 0; i--) if (stack.get(i).token == token) return stack.get(i - 1).token;
        }
        return null;
    }
    // タスクの設定: タスクは 1 つで、画面全体。アプリの設定と同じ
    @Override public Configuration getTaskConfiguration(IBinder token) { return new Configuration(Apps.configuration()); }
    @Override public void setTaskDescriptionOneWay(IBinder token, android.app.ActivityManager.TaskDescription td) { setTaskDescription(token, td); }
}
