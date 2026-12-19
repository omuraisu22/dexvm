package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（TrustManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class TrustManagerServiceDefaults extends android.app.trust.ITrustManager.Stub {
    protected TrustManagerServiceDefaults() { super(); }
    protected TrustManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void clearAllBiometricRecognized(android.hardware.biometrics.BiometricSourceType p0, int p1) { throw DefHit.deny("TrustManagerService.clearAllBiometricRecognized", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public boolean isActiveUnlockRunning(int p0) { /* 本物と同じ答え */ return false; }
    @Override public boolean isInSignificantPlace() { DefHit.need("TrustManagerService.isInSignificantPlace", "android.permission.ACCESS_FINE_LOCATION"); return false; }
    @Override public boolean isTrustUsuallyManaged(int p0) { throw DefHit.deny("TrustManagerService.isTrustUsuallyManaged", "android.permission.TRUST_LISTENER"); }
    @Override public void registerDeviceLockedStateListener(com.android.internal.policy.IDeviceLockedStateListener p0, int p1) { throw DefHit.deny("TrustManagerService.registerDeviceLockedStateListener", "android.permission.SUBSCRIBE_TO_KEYGUARD_LOCKED_STATE"); }
    @Override public void registerTrustListener(android.app.trust.ITrustListener p0) { throw DefHit.deny("TrustManagerService.registerTrustListener", "android.permission.TRUST_LISTENER"); }
    @Override public void reportEnabledTrustAgentsChanged(int p0) { throw DefHit.deny("TrustManagerService.reportEnabledTrustAgentsChanged", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void reportKeyguardShowingChanged() { throw DefHit.deny("TrustManagerService.reportKeyguardShowingChanged", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void reportUnlockAttempt(boolean p0, int p1) { throw DefHit.deny("TrustManagerService.reportUnlockAttempt", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void reportUnlockLockout(int p0, int p1) { throw DefHit.deny("TrustManagerService.reportUnlockLockout", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void reportUserMayRequestUnlock(int p0) { throw DefHit.deny("TrustManagerService.reportUserMayRequestUnlock", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void reportUserRequestedUnlock(int p0, boolean p1) { throw DefHit.deny("TrustManagerService.reportUserRequestedUnlock", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void setDeviceLockedForUser(int p0, boolean p1) { throw DefHit.deny("TrustManagerService.setDeviceLockedForUser", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void unlockedByBiometricForUser(int p0, android.hardware.biometrics.BiometricSourceType p1) { throw DefHit.deny("TrustManagerService.unlockedByBiometricForUser", "android.permission.ACCESS_KEYGUARD_SECURE_STORAGE"); }
    @Override public void unregisterDeviceLockedStateListener(com.android.internal.policy.IDeviceLockedStateListener p0) { throw DefHit.deny("TrustManagerService.unregisterDeviceLockedStateListener", "android.permission.SUBSCRIBE_TO_KEYGUARD_LOCKED_STATE"); }
    @Override public void unregisterTrustListener(android.app.trust.ITrustListener p0) { throw DefHit.deny("TrustManagerService.unregisterTrustListener", "android.permission.TRUST_LISTENER"); }
}
