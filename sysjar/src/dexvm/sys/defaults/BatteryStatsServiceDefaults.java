package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（BatteryStatsService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class BatteryStatsServiceDefaults extends com.android.internal.app.IBatteryStats.Stub {
    protected BatteryStatsServiceDefaults() { super(); }
    protected BatteryStatsServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public long computeBatteryScreenOffRealtimeMs() { throw DefHit.deny("BatteryStatsService.computeBatteryScreenOffRealtimeMs", "android.permission.BATTERY_STATS"); }
    @Override public long getAwakeTimeBattery() { throw DefHit.deny("BatteryStatsService.getAwakeTimeBattery", "android.permission.BATTERY_STATS"); }
    @Override public long getAwakeTimePlugged() { throw DefHit.deny("BatteryStatsService.getAwakeTimePlugged", "android.permission.BATTERY_STATS"); }
    @Override public java.util.List<android.os.BatteryUsageStats> getBatteryUsageStats(java.util.List<android.os.BatteryUsageStatsQuery> p0) { throw DefHit.deny("BatteryStatsService.getBatteryUsageStats", "android.permission.BATTERY_STATS"); }
    @Override public android.os.BluetoothBatteryStats getBluetoothBatteryStats() { throw DefHit.deny("BatteryStatsService.getBluetoothBatteryStats", "android.permission.BATTERY_STATS"); }
    @Override public android.os.connectivity.CellularBatteryStats getCellularBatteryStats() { throw DefHit.deny("BatteryStatsService.getCellularBatteryStats", "android.permission.BATTERY_STATS"); }
    @Override public android.os.connectivity.GpsBatteryStats getGpsBatteryStats() { throw DefHit.deny("BatteryStatsService.getGpsBatteryStats", "android.permission.BATTERY_STATS"); }
    @Override public long getScreenOffDischargeMah() { throw DefHit.deny("BatteryStatsService.getScreenOffDischargeMah", "android.permission.BATTERY_STATS"); }
    @Override public android.os.WakeLockStats getWakeLockStats() { throw DefHit.deny("BatteryStatsService.getWakeLockStats", "android.permission.BATTERY_STATS"); }
    @Override public android.os.connectivity.WifiBatteryStats getWifiBatteryStats() { throw DefHit.deny("BatteryStatsService.getWifiBatteryStats", "android.permission.BATTERY_STATS"); }
    @Override public void noteBleScanReset() { throw DefHit.deny("BatteryStatsService.noteBleScanReset", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteBleScanResults(android.os.WorkSource p0, int p1) { throw DefHit.deny("BatteryStatsService.noteBleScanResults", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteBleScanStarted(android.os.WorkSource p0, boolean p1) { throw DefHit.deny("BatteryStatsService.noteBleScanStarted", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteBleScanStopped(android.os.WorkSource p0, boolean p1) { throw DefHit.deny("BatteryStatsService.noteBleScanStopped", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteBluetoothControllerActivity(android.bluetooth.BluetoothActivityEnergyInfo p0) { throw DefHit.deny("BatteryStatsService.noteBluetoothControllerActivity", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteChangeWakelockFromSource(android.os.WorkSource p0, int p1, java.lang.String p2, java.lang.String p3, int p4, android.os.WorkSource p5, int p6, java.lang.String p7, java.lang.String p8, int p9, boolean p10) { throw DefHit.deny("BatteryStatsService.noteChangeWakelockFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteConnectivityChanged(int p0, java.lang.String p1) { throw DefHit.deny("BatteryStatsService.noteConnectivityChanged", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteDeviceIdleMode(int p0, java.lang.String p1, int p2) { throw DefHit.deny("BatteryStatsService.noteDeviceIdleMode", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteEvent(int p0, java.lang.String p1, int p2) { throw DefHit.deny("BatteryStatsService.noteEvent", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteFlashlightOff(int p0) { throw DefHit.deny("BatteryStatsService.noteFlashlightOff", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteFlashlightOn(int p0) { throw DefHit.deny("BatteryStatsService.noteFlashlightOn", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteFullWifiLockAcquired(int p0) { throw DefHit.deny("BatteryStatsService.noteFullWifiLockAcquired", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteFullWifiLockAcquiredFromSource(android.os.WorkSource p0) { throw DefHit.deny("BatteryStatsService.noteFullWifiLockAcquiredFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteFullWifiLockReleased(int p0) { throw DefHit.deny("BatteryStatsService.noteFullWifiLockReleased", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteFullWifiLockReleasedFromSource(android.os.WorkSource p0) { throw DefHit.deny("BatteryStatsService.noteFullWifiLockReleasedFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteGpsChanged(android.os.WorkSource p0, android.os.WorkSource p1) { throw DefHit.deny("BatteryStatsService.noteGpsChanged", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteGpsSignalQuality(int p0) { throw DefHit.deny("BatteryStatsService.noteGpsSignalQuality", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteInteractive(boolean p0) { throw DefHit.deny("BatteryStatsService.noteInteractive", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteJobFinish(java.lang.String p0, int p1, int p2) { throw DefHit.deny("BatteryStatsService.noteJobFinish", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteJobStart(java.lang.String p0, int p1) { throw DefHit.deny("BatteryStatsService.noteJobStart", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteLongPartialWakelockFinish(java.lang.String p0, java.lang.String p1, int p2) { throw DefHit.deny("BatteryStatsService.noteLongPartialWakelockFinish", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteLongPartialWakelockFinishFromSource(java.lang.String p0, java.lang.String p1, android.os.WorkSource p2) { throw DefHit.deny("BatteryStatsService.noteLongPartialWakelockFinishFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteLongPartialWakelockStart(java.lang.String p0, java.lang.String p1, int p2) { throw DefHit.deny("BatteryStatsService.noteLongPartialWakelockStart", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteLongPartialWakelockStartFromSource(java.lang.String p0, java.lang.String p1, android.os.WorkSource p2) { throw DefHit.deny("BatteryStatsService.noteLongPartialWakelockStartFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteMobileRadioPowerState(int p0, long p1, int p2) { throw DefHit.deny("BatteryStatsService.noteMobileRadioPowerState", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteModemControllerActivity(android.telephony.ModemActivityInfo p0) { throw DefHit.deny("BatteryStatsService.noteModemControllerActivity", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteNetworkInterfaceForTransports(java.lang.String p0, int[] p1) { throw DefHit.deny("BatteryStatsService.noteNetworkInterfaceForTransports", "android.permission.NETWORK_STACK"); }
    @Override public void noteNetworkStatsEnabled() { throw DefHit.deny("BatteryStatsService.noteNetworkStatsEnabled", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void notePhoneDataConnectionState(int p0, boolean p1, int p2, int p3, int p4) { throw DefHit.deny("BatteryStatsService.notePhoneDataConnectionState", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void notePhoneOff() { throw DefHit.deny("BatteryStatsService.notePhoneOff", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void notePhoneOn() { throw DefHit.deny("BatteryStatsService.notePhoneOn", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void notePhoneSignalStrength(android.telephony.SignalStrength p0) { throw DefHit.deny("BatteryStatsService.notePhoneSignalStrength", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void notePhoneState(int p0) { throw DefHit.deny("BatteryStatsService.notePhoneState", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteResetAudio() { throw DefHit.deny("BatteryStatsService.noteResetAudio", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteResetCamera() { throw DefHit.deny("BatteryStatsService.noteResetCamera", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteResetFlashlight() { throw DefHit.deny("BatteryStatsService.noteResetFlashlight", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteResetVideo() { throw DefHit.deny("BatteryStatsService.noteResetVideo", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteScreenBrightness(int p0, int p1) { throw DefHit.deny("BatteryStatsService.noteScreenBrightness", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteScreenState(int p0, int p1, int p2) { throw DefHit.deny("BatteryStatsService.noteScreenState", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStartAudio(int p0) { throw DefHit.deny("BatteryStatsService.noteStartAudio", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStartCamera(int p0) { throw DefHit.deny("BatteryStatsService.noteStartCamera", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStartSensor(int p0, int p1) { throw DefHit.deny("BatteryStatsService.noteStartSensor", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStartVideo(int p0) { throw DefHit.deny("BatteryStatsService.noteStartVideo", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStartWakelock(int p0, int p1, java.lang.String p2, java.lang.String p3, int p4, boolean p5) { throw DefHit.deny("BatteryStatsService.noteStartWakelock", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStartWakelockFromSource(android.os.WorkSource p0, int p1, java.lang.String p2, java.lang.String p3, int p4, boolean p5) { throw DefHit.deny("BatteryStatsService.noteStartWakelockFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStopAudio(int p0) { throw DefHit.deny("BatteryStatsService.noteStopAudio", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStopCamera(int p0) { throw DefHit.deny("BatteryStatsService.noteStopCamera", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStopSensor(int p0, int p1) { throw DefHit.deny("BatteryStatsService.noteStopSensor", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStopVideo(int p0) { throw DefHit.deny("BatteryStatsService.noteStopVideo", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStopWakelock(int p0, int p1, java.lang.String p2, java.lang.String p3, int p4) { throw DefHit.deny("BatteryStatsService.noteStopWakelock", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteStopWakelockFromSource(android.os.WorkSource p0, int p1, java.lang.String p2, java.lang.String p3, int p4) { throw DefHit.deny("BatteryStatsService.noteStopWakelockFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteSyncFinish(java.lang.String p0, int p1) { throw DefHit.deny("BatteryStatsService.noteSyncFinish", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteSyncStart(java.lang.String p0, int p1) { throw DefHit.deny("BatteryStatsService.noteSyncStart", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteUserActivity(int p0, int p1) { throw DefHit.deny("BatteryStatsService.noteUserActivity", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteVibratorOff(int p0) { throw DefHit.deny("BatteryStatsService.noteVibratorOff", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteVibratorOn(int p0, long p1) { throw DefHit.deny("BatteryStatsService.noteVibratorOn", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWakeUp(java.lang.String p0, int p1) { throw DefHit.deny("BatteryStatsService.noteWakeUp", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWakeupSensorEvent(long p0, int p1, int p2) { throw DefHit.deny("BatteryStatsService.noteWakeupSensorEvent", "@system"); }
    @Override public void noteWifiBatchedScanStartedFromSource(android.os.WorkSource p0, int p1) { throw DefHit.deny("BatteryStatsService.noteWifiBatchedScanStartedFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiBatchedScanStoppedFromSource(android.os.WorkSource p0) { throw DefHit.deny("BatteryStatsService.noteWifiBatchedScanStoppedFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiControllerActivity(android.os.connectivity.WifiActivityEnergyInfo p0) { throw DefHit.deny("BatteryStatsService.noteWifiControllerActivity", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiMulticastDisabled(int p0) { throw DefHit.deny("BatteryStatsService.noteWifiMulticastDisabled", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiMulticastEnabled(int p0) { throw DefHit.deny("BatteryStatsService.noteWifiMulticastEnabled", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiOff() { throw DefHit.deny("BatteryStatsService.noteWifiOff", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiOn() { throw DefHit.deny("BatteryStatsService.noteWifiOn", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiRadioPowerState(int p0, long p1, int p2) { throw DefHit.deny("BatteryStatsService.noteWifiRadioPowerState", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiRssiChanged(int p0) { throw DefHit.deny("BatteryStatsService.noteWifiRssiChanged", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiRunning(android.os.WorkSource p0) { throw DefHit.deny("BatteryStatsService.noteWifiRunning", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiRunningChanged(android.os.WorkSource p0, android.os.WorkSource p1) { throw DefHit.deny("BatteryStatsService.noteWifiRunningChanged", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiScanStarted(int p0) { throw DefHit.deny("BatteryStatsService.noteWifiScanStarted", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiScanStartedFromSource(android.os.WorkSource p0) { throw DefHit.deny("BatteryStatsService.noteWifiScanStartedFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiScanStopped(int p0) { throw DefHit.deny("BatteryStatsService.noteWifiScanStopped", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiScanStoppedFromSource(android.os.WorkSource p0) { throw DefHit.deny("BatteryStatsService.noteWifiScanStoppedFromSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiState(int p0, java.lang.String p1) { throw DefHit.deny("BatteryStatsService.noteWifiState", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiStopped(android.os.WorkSource p0) { throw DefHit.deny("BatteryStatsService.noteWifiStopped", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteWifiSupplicantStateChanged(int p0, boolean p1) { throw DefHit.deny("BatteryStatsService.noteWifiSupplicantStateChanged", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void resetBattery(boolean p0) { throw DefHit.deny("BatteryStatsService.resetBattery", "android.permission.DEVICE_POWER"); }
    @Override public void setBatteryLevel(int p0, boolean p1) { throw DefHit.deny("BatteryStatsService.setBatteryLevel", "android.permission.DEVICE_POWER"); }
    @Override public void setBatteryState(int p0, int p1, int p2, int p3, int p4, int p5, int p6, int p7, long p8) { throw DefHit.deny("BatteryStatsService.setBatteryState", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void setChargerAcOnline(boolean p0, boolean p1) { throw DefHit.deny("BatteryStatsService.setChargerAcOnline", "android.permission.DEVICE_POWER"); }
    @Override public boolean setChargingStateUpdateDelayMillis(int p0) { throw DefHit.deny("BatteryStatsService.setChargingStateUpdateDelayMillis", "android.permission.POWER_SAVER"); }
    @Override public void suspendBatteryInput() { throw DefHit.deny("BatteryStatsService.suspendBatteryInput", "android.permission.DEVICE_POWER"); }
    @Override public void unplugBattery(boolean p0) { throw DefHit.deny("BatteryStatsService.unplugBattery", "android.permission.DEVICE_POWER"); }
}
