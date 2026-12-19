package android.os;
public final class PowerManager {
    public static final int PARTIAL_WAKE_LOCK = 1, SCREEN_DIM_WAKE_LOCK = 6, SCREEN_BRIGHT_WAKE_LOCK = 10, FULL_WAKE_LOCK = 26, ACQUIRE_CAUSES_WAKEUP = 0x10000000, ON_AFTER_RELEASE = 0x20000000;
    public static final String ACTION_POWER_SAVE_MODE_CHANGED = "android.os.action.POWER_SAVE_MODE_CHANGED", ACTION_DEVICE_IDLE_MODE_CHANGED = "android.os.action.DEVICE_IDLE_MODE_CHANGED";
    public PowerManager() {}
    public WakeLock newWakeLock(int f, String tag) { return new WakeLock(); }
    public boolean isInteractive() { return true; }
    public boolean isScreenOn() { return true; }
    public boolean isPowerSaveMode() { return false; }
    public boolean isDeviceIdleMode() { return false; }
    public boolean isIgnoringBatteryOptimizations(String p) { return true; }
    public boolean isSustainedPerformanceModeSupported() { return false; }
    public int getCurrentThermalStatus() { return 0; }
    public final class WakeLock {
        private int held;
        public void acquire() { held++; }
        public void acquire(long t) { held++; }
        public void release() { if (held > 0) held--; }
        public void release(int f) { release(); }
        public boolean isHeld() { return held > 0; }
        public void setReferenceCounted(boolean b) {}
        public void setWorkSource(WorkSource w) {}
    }
}
