package dexvm.sys;

import android.app.trust.ITrustManager;

/** 本物の TrustManagerService（"trust"、KeyguardManager が使う）の代わり。画面ロックは無い */
public abstract class TrustManagerService extends TrustManagerServiceDefaults {
    @Override public boolean isDeviceLocked(int userId, int deviceId) { return false; }
    @Override public boolean isDeviceSecure(int userId, int deviceId) { return false; }
}
