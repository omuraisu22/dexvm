package dexvm.sys;

import android.os.IPowerManager;

/** 本物の PowerManagerService（"power"）の代わり。画面はいつも点いていて、省電力ではない。WakeLock は受け取るだけ */
public abstract class PowerManagerService extends PowerManagerServiceDefaults {
    @Override public void acquireWakeLock(android.os.IBinder lock, int flags, String tag, String pkg, android.os.WorkSource ws, String historyTag, int displayId, android.os.IWakeLockCallback cb) {
        // step56k: 本物と同じく WAKE_LOCK が要る（普通の許可。マニフェストの宣言が要る）
        DefHit.need("PowerManagerService.acquireWakeLock", "android.permission.WAKE_LOCK");
    }
    @Override public void releaseWakeLock(android.os.IBinder lock, int flags) {}
    @Override public boolean isInteractive() { return true; }
    @Override public boolean isPowerSaveMode() { return false; }
    @Override public boolean isDeviceIdleMode() { return false; }
    @Override public boolean isLightDeviceIdleMode() { return false; }
    @Override public boolean isDisplayInteractive(int displayId) { return true; }

    // ---- step49: 残り（省電力の機能は無い・画面はいつもついている） ----
    @Override public boolean isWakeLockLevelSupported(int level) { return level == 1 || level == 6 || level == 10 || level == 26 || level == 32; }
    @Override public boolean isWakeLockLevelSupportedWithDisplayId(int level, int displayId) { return isWakeLockLevelSupported(level); }
    @Override public boolean isBatterySaverSupported() { return false; }
    @Override public boolean areAutoPowerSaveModesEnabled() { return false; }
    @Override public boolean setPowerSaveModeEnabled(boolean on) { return false; }
    @Override public boolean setAdaptivePowerSaveEnabled(boolean on) { return false; }
    @Override public boolean setDynamicPowerSaveHint(boolean on, int threshold) { return false; }
    @Override public int getPowerSaveModeTrigger() { return 0; }
    @Override public boolean isAmbientDisplayAvailable() { return false; }
    @Override public boolean isAmbientDisplaySuppressed() { return false; }
    @Override public boolean isAmbientDisplaySuppressedForToken(String t) { return false; }
    @Override public boolean isAmbientDisplaySuppressedForTokenByApp(String t, int uid) { return false; }
    @Override public boolean isScreenBrightnessBoosted() { return false; }
    @Override public boolean isLowPowerStandbySupported() { return false; }
    @Override public boolean isLowPowerStandbyEnabled() { return false; }
    @Override public boolean isExemptFromLowPowerStandby() { return true; }
    @Override public boolean isFeatureAllowedInLowPowerStandby(String f) { return true; }
    @Override public boolean isReasonAllowedInLowPowerStandby(int r) { return true; }
    @Override public boolean isBatteryDischargePredictionPersonalized() { return false; }
    @Override public android.os.ParcelDuration getBatteryDischargePrediction() { return null; }
    @Override public int getLastShutdownReason() { return 0; }
    @Override public int getLastSleepReason() { return 0; }
    @Override public boolean forceSuspend() { return false; }
    @Override public android.os.PowerSaveState getPowerSaveState(int serviceType) {
        return new android.os.PowerSaveState.Builder().setBatterySaverEnabled(false).setGlobalBatterySaverEnabled(false).setBrightnessFactor(1f).build();
    }
    // ---------------- step56k: 起きている印（wake lock）の非同期の版・持ち主の付け替え ----------------
    @Override public void acquireWakeLockAsync(android.os.IBinder lock, int flags, String tag, String pkg, android.os.WorkSource ws, String historyTag) {
        acquireWakeLock(lock, flags, tag, pkg, ws, historyTag, android.view.Display.INVALID_DISPLAY, null);
    }
    @Override public void releaseWakeLockAsync(android.os.IBinder lock, int flags) { releaseWakeLock(lock, flags); }
    // 本物: WAKE_LOCK が要り、持ち主（WorkSource）を付ける時はさらに UPDATE_DEVICE_STATS（普通のアプリには持てない）
    @Override public void updateWakeLockWorkSource(android.os.IBinder lock, android.os.WorkSource ws, String historyTag) {
        DefHit.need("PowerManagerService.updateWakeLockWorkSource", "android.permission.WAKE_LOCK");
        if (ws != null && !ws.isEmpty()) throw DefHit.deny("PowerManagerService.updateWakeLockWorkSource", "android.permission.UPDATE_DEVICE_STATS");
    }
    @Override public void updateWakeLockUids(android.os.IBinder lock, int[] uids) {
        android.os.WorkSource ws = null;
        if (uids != null) { ws = new android.os.WorkSource(); for (int u : uids) ws.add(u); }
        updateWakeLockWorkSource(lock, ws, null);
    }
    @Override public void updateWakeLockUidsAsync(android.os.IBinder lock, int[] uids) { updateWakeLockUids(lock, uids); }
}
