package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（PowerManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class PowerManagerServiceDefaults extends android.os.IPowerManager.Stub {
    protected PowerManagerServiceDefaults() { super(); }
    @Override public void acquireLowPowerStandbyPorts(android.os.IBinder p0, java.util.List<android.os.IPowerManager.LowPowerStandbyPortDescription> p1) { throw DefHit.deny("PowerManagerService.acquireLowPowerStandbyPorts", "android.permission.SET_LOW_POWER_STANDBY_PORTS"); }
    @Override public void acquireWakeLockWithUid(android.os.IBinder p0, int p1, java.lang.String p2, java.lang.String p3, int p4, int p5, android.os.IWakeLockCallback p6) { throw DefHit.deny("PowerManagerService.acquireWakeLockWithUid", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void addScreenTimeoutPolicyListener(int p0, android.os.IScreenTimeoutPolicyListener p1) { throw DefHit.deny("PowerManagerService.addScreenTimeoutPolicyListener", "android.permission.DEVICE_POWER"); }
    @Override public void boostScreenBrightness(long p0) { throw DefHit.deny("PowerManagerService.boostScreenBrightness", "android.permission.DEVICE_POWER"); }
    @Override public void crash(java.lang.String p0) { throw DefHit.deny("PowerManagerService.crash", "android.permission.REBOOT"); }
    @Override public void forceLowPowerStandbyActive(boolean p0) { throw DefHit.deny("PowerManagerService.forceLowPowerStandbyActive", "android.permission.DEVICE_POWER"); }
    @Override public java.util.List<android.os.IPowerManager.LowPowerStandbyPortDescription> getActiveLowPowerStandbyPorts() { throw DefHit.deny("PowerManagerService.getActiveLowPowerStandbyPorts", "android.permission.DEVICE_POWER"); }
    @Override public float getBrightnessConstraint(int p0, int p1) { /* 本物と同じ答え */ return (float) 0; }
    @Override public android.os.BatterySaverPolicyConfig getFullPowerSavePolicy() { /* 本物と同じ答え */ return null; }
    @Override public android.os.IPowerManager.LowPowerStandbyPolicy getLowPowerStandbyPolicy() { throw DefHit.deny("PowerManagerService.getLowPowerStandbyPolicy", "android.permission.DEVICE_POWER"); }
    @Override public void goToSleep(long p0, int p1, int p2) { throw DefHit.deny("PowerManagerService.goToSleep", "android.permission.DEVICE_POWER"); }
    @Override public void goToSleepWithDisplayId(int p0, long p1, int p2, int p3) { throw DefHit.deny("PowerManagerService.goToSleepWithDisplayId", "android.permission.DEVICE_POWER"); }
    @Override public void nap(long p0) { throw DefHit.deny("PowerManagerService.nap", "android.permission.DEVICE_POWER"); }
    @Override public void reboot(boolean p0, java.lang.String p1, boolean p2) { throw DefHit.deny("PowerManagerService.reboot", "android.permission.REBOOT"); }
    @Override public void rebootSafeMode(boolean p0, boolean p1) { throw DefHit.deny("PowerManagerService.rebootSafeMode", "android.permission.REBOOT"); }
    @Override public void releaseLowPowerStandbyPorts(android.os.IBinder p0) { throw DefHit.deny("PowerManagerService.releaseLowPowerStandbyPorts", "android.permission.SET_LOW_POWER_STANDBY_PORTS"); }
    @Override public void removeScreenTimeoutPolicyListener(int p0, android.os.IScreenTimeoutPolicyListener p1) { throw DefHit.deny("PowerManagerService.removeScreenTimeoutPolicyListener", "android.permission.DEVICE_POWER"); }
    @Override public boolean setAdaptivePowerSavePolicy(android.os.BatterySaverPolicyConfig p0) { throw DefHit.deny("PowerManagerService.setAdaptivePowerSavePolicy", "android.permission.DEVICE_POWER"); }
    @Override public void setAttentionLight(boolean p0, int p1) { throw DefHit.deny("PowerManagerService.setAttentionLight", "android.permission.DEVICE_POWER"); }
    @Override public void setBatteryDischargePrediction(android.os.ParcelDuration p0, boolean p1) { throw DefHit.deny("PowerManagerService.setBatteryDischargePrediction", "android.permission.BATTERY_PREDICTION"); }
    @Override public void setDozeAfterScreenOff(boolean p0) { throw DefHit.deny("PowerManagerService.setDozeAfterScreenOff", "android.permission.DEVICE_POWER"); }
    @Override public boolean setFullPowerSavePolicy(android.os.BatterySaverPolicyConfig p0) { throw DefHit.deny("PowerManagerService.setFullPowerSavePolicy", "android.permission.DEVICE_POWER"); }
    @Override public void setLowPowerStandbyActiveDuringMaintenance(boolean p0) { throw DefHit.deny("PowerManagerService.setLowPowerStandbyActiveDuringMaintenance", "android.permission.DEVICE_POWER"); }
    @Override public void setLowPowerStandbyEnabled(boolean p0) { throw DefHit.deny("PowerManagerService.setLowPowerStandbyEnabled", "android.permission.DEVICE_POWER"); }
    @Override public void setLowPowerStandbyPolicy(android.os.IPowerManager.LowPowerStandbyPolicy p0) { throw DefHit.deny("PowerManagerService.setLowPowerStandbyPolicy", "android.permission.DEVICE_POWER"); }
    @Override public void setPowerBoost(int p0, int p1) { throw DefHit.deny("PowerManagerService.setPowerBoost", "android.permission.DEVICE_POWER"); }
    @Override public void setPowerMode(int p0, boolean p1) { throw DefHit.deny("PowerManagerService.setPowerMode", "android.permission.DEVICE_POWER"); }
    @Override public boolean setPowerModeChecked(int p0, boolean p1) { throw DefHit.deny("PowerManagerService.setPowerModeChecked", "android.permission.DEVICE_POWER"); }
    @Override public void setStayOnSetting(int p0) { /* 本物と同じ答え */ }
    @Override public void shutdown(boolean p0, java.lang.String p1, boolean p2) { throw DefHit.deny("PowerManagerService.shutdown", "android.permission.REBOOT"); }
    @Override public void suppressAmbientDisplay(java.lang.String p0, boolean p1) { throw DefHit.deny("PowerManagerService.suppressAmbientDisplay", "android.permission.WRITE_DREAM_STATE"); }
    @Override public void suppressAmbientDisplayBehavior(java.lang.String p0, int p1) { throw DefHit.deny("PowerManagerService.suppressAmbientDisplayBehavior", "android.permission.WRITE_DREAM_STATE"); }
    @Override public void updateWakeLockCallback(android.os.IBinder p0, android.os.IWakeLockCallback p1) { DefHit.need("PowerManagerService.updateWakeLockCallback", "android.permission.WAKE_LOCK");}
    @Override public void userActivity(int p0, long p1, int p2, int p3) { /* 本物と同じ答え */ }
    @Override public void wakeUp(long p0, int p1, java.lang.String p2, java.lang.String p3) { throw DefHit.deny("PowerManagerService.wakeUp", "android.permission.DEVICE_POWER"); }
    @Override public void wakeUpWithDisplayId(long p0, int p1, java.lang.String p2, java.lang.String p3, int p4) { throw DefHit.deny("PowerManagerService.wakeUpWithDisplayId", "android.permission.DEVICE_POWER"); }
}
