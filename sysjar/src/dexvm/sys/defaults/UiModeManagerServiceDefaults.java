package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（UiModeManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class UiModeManagerServiceDefaults extends android.app.IUiModeManager.Stub {
    protected UiModeManagerServiceDefaults() { super(); }
    protected UiModeManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addOnProjectionStateChangedListener(android.app.IOnProjectionStateChangedListener p0, int p1) { throw DefHit.deny("UiModeManagerService.addOnProjectionStateChangedListener", "android.permission.READ_PROJECTION_STATE"); }
    @Override public int getActiveProjectionTypes() { throw DefHit.deny("UiModeManagerService.getActiveProjectionTypes", "android.permission.READ_PROJECTION_STATE"); }
    @Override public int getAttentionModeThemeOverlay() { throw DefHit.deny("UiModeManagerService.getAttentionModeThemeOverlay", "android.permission.MODIFY_DAY_NIGHT_MODE"); }
    @Override public java.util.List<java.lang.String> getProjectingPackages(int p0) { throw DefHit.deny("UiModeManagerService.getProjectingPackages", "android.permission.READ_PROJECTION_STATE"); }
    @Override public boolean releaseProjection(int p0, java.lang.String p1) { throw DefHit.deny("UiModeManagerService.releaseProjection", "android.permission.TOGGLE_AUTOMOTIVE_PROJECTION"); }
    @Override public void removeCallback(android.app.IUiModeManagerCallback p0, int p1) { /* 本物と同じ答え */ }
    @Override public void removeOnProjectionStateChangedListener(android.app.IOnProjectionStateChangedListener p0) { throw DefHit.deny("UiModeManagerService.removeOnProjectionStateChangedListener", "android.permission.READ_PROJECTION_STATE"); }
    @Override public boolean requestProjection(android.os.IBinder p0, int p1, java.lang.String p2) { throw DefHit.deny("UiModeManagerService.requestProjection", "android.permission.TOGGLE_AUTOMOTIVE_PROJECTION"); }
    @Override public void setAttentionModeThemeOverlay(int p0) { throw DefHit.deny("UiModeManagerService.setAttentionModeThemeOverlay", "android.permission.MODIFY_DAY_NIGHT_MODE"); }
    @Override public boolean setForceInvertOverrideState(int p0, java.lang.String p1, int p2) { DefHit.need("UiModeManagerService.setForceInvertOverrideState", "android.permission.WRITE_SETTINGS"); return false; }
    @Override public void setNightModeCustomType(int p0) { throw DefHit.deny("UiModeManagerService.setNightModeCustomType", "android.permission.MODIFY_DAY_NIGHT_MODE"); }
}
