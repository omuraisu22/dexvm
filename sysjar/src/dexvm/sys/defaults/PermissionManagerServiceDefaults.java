package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（PermissionManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class PermissionManagerServiceDefaults extends android.permission.IPermissionManager.Stub {
    protected PermissionManagerServiceDefaults() { super(); }
    protected PermissionManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addOnPermissionsChangeListener(android.permission.IOnPermissionsChangeListener p0) { throw DefHit.deny("PermissionManagerService.addOnPermissionsChangeListener", "android.permission.OBSERVE_GRANT_REVOKE_PERMISSIONS"); }
    @Override public void grantRuntimePermission(java.lang.String p0, java.lang.String p1, java.lang.String p2, int p3) { throw DefHit.deny("PermissionManagerService.grantRuntimePermission", "android.permission.GRANT_RUNTIME_PERMISSIONS"); }
    @Override public void removeOnPermissionsChangeListener(android.permission.IOnPermissionsChangeListener p0) { /* 本物と同じ答え */ }
    @Override public void revokePostNotificationPermissionWithoutKillForTest(java.lang.String p0, int p1) { throw DefHit.deny("PermissionManagerService.revokePostNotificationPermissionWithoutKillForTest", "android.permission.REVOKE_POST_NOTIFICATIONS_WITHOUT_KILL"); }
    @Override public void startOneTimePermissionSession(java.lang.String p0, int p1, int p2, long p3, long p4) { throw DefHit.deny("PermissionManagerService.startOneTimePermissionSession", "android.permission.MANAGE_ONE_TIME_PERMISSION_SESSIONS"); }
    @Override public void stopOneTimePermissionSession(java.lang.String p0, int p1) { throw DefHit.deny("PermissionManagerService.stopOneTimePermissionSession", "android.permission.MANAGE_ONE_TIME_PERMISSION_SESSIONS"); }
    @Override public void updatePermissionFlags(java.lang.String p0, java.lang.String p1, int p2, int p3, boolean p4, java.lang.String p5, int p6) { throw DefHit.denyMsg("PermissionManagerService.updatePermissionFlags", "updatePermissionFlags requires android.permission.GRANT_RUNTIME_PERMISSIONS or android.permission.REVOKE_RUNTIME_PERMISSIONS"); }
    @Override public void updatePermissionFlagsForAllApps(int p0, int p1, int p2) { throw DefHit.denyMsg("PermissionManagerService.updatePermissionFlagsForAllApps", "updatePermissionFlagsForAllApps requires android.permission.GRANT_RUNTIME_PERMISSIONS or android.permission.REVOKE_RUNTIME_PERMISSIONS"); }
}
