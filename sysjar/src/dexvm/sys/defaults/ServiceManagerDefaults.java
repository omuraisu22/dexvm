package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ServiceManager）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ServiceManagerDefaults extends android.os.IServiceManager.Stub {
    protected ServiceManagerDefaults() { super(); }
    @Override public boolean checkServiceAccess(android.os.IServiceManager.CallerContext p0, java.lang.String p1, java.lang.String p2) { /* 本物と同じ答え */ return false; }
    @Override public android.os.ConnectionInfo getConnectionInfo(java.lang.String p0) { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String[] getDeclaredInstances(java.lang.String p0) { /* 宣言された部品は無い */ return new String[0]; }
    @Override public android.os.ServiceDebugInfo[] getServiceDebugInfo() { throw DefHit.denyMsg("ServiceManager.getServiceDebugInfo", "SELinux denied."); }
    @Override public java.lang.String[] getUpdatableNames(java.lang.String p0) { /* 更新できる部品は無い */ return new String[0]; }
    @Override public void registerClientCallback(java.lang.String p0, android.os.IBinder p1, android.os.IClientCallback p2) { throw new java.lang.IllegalArgumentException("Can only register client callback for registered service"); }
    @Override public void registerForNotifications(java.lang.String p0, android.os.IServiceCallback p1) { /* 本物と同じ答え */ }
    @Override public void tryUnregisterService(java.lang.String p0, android.os.IBinder p1) { throw DefHit.denyMsg("ServiceManager.tryUnregisterService", "SELinux denied."); }
    @Override public void unregisterForNotifications(java.lang.String p0, android.os.IServiceCallback p1) { /* 本物と同じ答え */ }
    @Override public java.lang.String updatableViaApex(java.lang.String p0) { /* 本物と同じ答え */ return null; }
}
