package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（AlarmManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class AlarmManagerServiceDefaults extends android.app.IAlarmManager.Stub {
    protected AlarmManagerServiceDefaults() { super(); }
    protected AlarmManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public int getConfigVersion() { throw DefHit.deny("AlarmManagerService.getConfigVersion", "android.permission.DUMP"); }
}
