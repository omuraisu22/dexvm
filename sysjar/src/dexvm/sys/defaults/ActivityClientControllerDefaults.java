package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ActivityClientController）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ActivityClientControllerDefaults extends android.app.IActivityClientController.Stub {
    protected ActivityClientControllerDefaults() { super(); }
    @Override public void activityLocalRelaunch(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void activityRefreshed(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void activityRelaunched(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public int checkActivityCallerContentUriPermission(android.os.IBinder p0, android.os.IBinder p1, android.net.Uri p2, int p3, int p4) { /* 呼び出し元から URI の許しを受け取る仕組みが無い */ return android.content.pm.PackageManager.PERMISSION_DENIED; }
    @Override public void enableTaskLocaleOverride(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public int getDisplayId(android.os.IBinder p0) { /* 画面は 1 つ */ return android.view.Display.DEFAULT_DISPLAY; }
    @Override public android.app.HandoffActivityParams getHandoffActivityParams(android.os.IBinder p0) { /* 本物と同じ答え */ return null; }
    @Override public boolean isRequestedToLaunchInTaskFragment(android.os.IBinder p0, android.os.IBinder p1) { /* 本物と同じ答え */ return false; }
    @Override public boolean isRootVoiceInteraction(android.os.IBinder p0) { /* 本物と同じ答え */ return false; }
    @Override public void setActivityRecordInputSinkEnabled(android.os.IBinder p0, boolean p1) { throw DefHit.deny("ActivityClientController.setActivityRecordInputSinkEnabled", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void setAllowCrossUidActivitySwitchFromBelow(android.os.IBinder p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void setHandoffEnabled(android.os.IBinder p0, boolean p1, android.app.HandoffActivityParams p2) { /* 本物と同じ答え */ }
    @Override public void splashScreenAttached(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void startLockTaskModeByToken(android.os.IBinder p0) { DefHit.nofeat("ActivityClientController.startLockTaskModeByToken", "画面の固定（lock task）は無い");}
    @Override public void stopLockTaskModeByToken(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void toggleFreeformWindowingMode(android.os.IBinder p0) { throw new java.lang.IllegalStateException("This activity is currently not freeform-enabled"); }
}
