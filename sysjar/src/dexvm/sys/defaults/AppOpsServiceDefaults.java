package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（AppOpsService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class AppOpsServiceDefaults extends com.android.internal.app.IAppOpsService.Stub {
    protected AppOpsServiceDefaults() { super(); }
    protected AppOpsServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addHistoricalOps(android.app.AppOpsManager.HistoricalOps p0) { throw DefHit.deny("AppOpsService.addHistoricalOps", "android.permission.MANAGE_APPOPS"); }
    @Override public void clearHistory() { throw DefHit.deny("AppOpsService.clearHistory", "android.permission.MANAGE_APPOPS"); }
    @Override public void collectNoteOpCallsForValidation(java.lang.String p0, int p1, java.lang.String p2, long p3) { /* 本物と同じ答え */ }
    @Override public void finishOperation(android.os.IBinder p0, int p1, int p2, java.lang.String p3, java.lang.String p4) { /* 本物と同じ答え */ }
    @Override public void finishOperationForDevice(android.os.IBinder p0, int p1, int p2, java.lang.String p3, java.lang.String p4, int p5) { /* 本物と同じ答え */ }
    @Override public void finishProxyOperation(android.os.IBinder p0, int p1, android.content.AttributionSource p2, boolean p3) { /* 本物と同じ答え */ }
    @Override public void finishProxyOperationWithState(android.os.IBinder p0, int p1, android.content.AttributionSourceState p2, boolean p3) { /* 本物と同じ答え */ }
    @Override public void getHistoricalOps(int p0, java.lang.String p1, java.lang.String p2, java.util.List<java.lang.String> p3, int p4, int p5, long p6, long p7, int p8, android.os.RemoteCallback p9) { throw DefHit.deny("AppOpsService.getHistoricalOps", "android.permission.GET_APP_OPS_STATS"); }
    @Override public void getHistoricalOpsFromDiskRaw(int p0, java.lang.String p1, java.lang.String p2, java.util.List<java.lang.String> p3, int p4, int p5, long p6, long p7, int p8, android.os.RemoteCallback p9) { throw DefHit.deny("AppOpsService.getHistoricalOpsFromDiskRaw", "android.permission.MANAGE_APPOPS"); }
    @Override public android.content.pm.ParceledListSlice<android.app.AppOpsManager.PackageOps> getPackagesForOpsForDevice(int[] p0, java.lang.String p1) { throw DefHit.deny("AppOpsService.getPackagesForOpsForDevice", "android.permission.GET_APP_OPS_STATS"); }
    @Override public void noteOperationsInBatch(java.util.Map p0) { /* 本物と同じ答え */ }
    @Override public void offsetHistory(long p0) { throw DefHit.deny("AppOpsService.offsetHistory", "android.permission.MANAGE_APPOPS"); }
    @Override public void rebootHistory(long p0) { throw DefHit.deny("AppOpsService.rebootHistory", "android.permission.MANAGE_APPOPS"); }
    @Override public void reloadNonHistoricalState() { throw DefHit.deny("AppOpsService.reloadNonHistoricalState", "android.permission.MANAGE_APPOPS"); }
    @Override public void removeUser(int p0) { throw DefHit.deny("AppOpsService.removeUser", "@system"); }
    @Override public void resetAllModes(int p0, java.lang.String p1) { throw DefHit.deny("AppOpsService.resetAllModes", "android.permission.MANAGE_APP_OPS_MODES"); }
    @Override public void resetHistoryParameters() { throw DefHit.deny("AppOpsService.resetHistoryParameters", "android.permission.MANAGE_APPOPS"); }
    @Override public void resetPackageOpsNoHistory(java.lang.String p0) { throw DefHit.deny("AppOpsService.resetPackageOpsNoHistory", "android.permission.MANAGE_APPOPS"); }
    @Override public void setAudioRestriction(int p0, int[] p1, int p2, java.lang.String[] p3) { throw DefHit.deny("AppOpsService.setAudioRestriction", "android.permission.MANAGE_APP_OPS_MODES"); }
    @Override public void setCameraAudioRestriction(int p0) { throw DefHit.deny("AppOpsService.setCameraAudioRestriction", "android.permission.MANAGE_APP_OPS_MODES"); }
    @Override public void setHistoryParameters(int p0, long p1, int p2) { throw DefHit.deny("AppOpsService.setHistoryParameters", "android.permission.MANAGE_APPOPS"); }
    @Override public void setMode(int p0, int p1, java.lang.String p2, int p3) { throw DefHit.deny("AppOpsService.setMode", "android.permission.MANAGE_APP_OPS_MODES"); }
    @Override public void setUidMode(int p0, int p1, int p2) { throw DefHit.deny("AppOpsService.setUidMode", "android.permission.MANAGE_APP_OPS_MODES"); }
    @Override public void setUserRestriction(int p0, boolean p1, android.os.IBinder p2, int p3, android.os.PackageTagsList p4) { throw DefHit.deny("AppOpsService.setUserRestriction", "android.permission.GET_APP_OPS_STATS"); }
    @Override public void setUserRestrictions(android.os.Bundle p0, android.os.IBinder p1, int p2) { throw DefHit.deny("AppOpsService.setUserRestrictions", "@system"); }
    @Override public void startWatchingMode(int p0, java.lang.String p1, com.android.internal.app.IAppOpsCallback p2) { /* 本物と同じ答え */ }
    @Override public void startWatchingModeWithFlags(int p0, java.lang.String p1, int p2, com.android.internal.app.IAppOpsCallback p3) { /* 本物と同じ答え */ }
    @Override public void stopWatchingMode(com.android.internal.app.IAppOpsCallback p0) { /* 本物と同じ答え */ }
}
