package android.net.wifi;
public class WifiManager {
    public static final int WIFI_MODE_FULL = 1, WIFI_MODE_FULL_HIGH_PERF = 3, WIFI_MODE_FULL_LOW_LATENCY = 4;
    public WifiManager() {}
    public boolean isWifiEnabled() { return true; }
    public WifiLock createWifiLock(int m, String tag) { return new WifiLock(); }
    public WifiLock createWifiLock(String tag) { return new WifiLock(); }
    public MulticastLock createMulticastLock(String tag) { return new MulticastLock(); }
    public class WifiLock {
        private boolean held;
        public void acquire() { held = true; }
        public void release() { held = false; }
        public boolean isHeld() { return held; }
        public void setReferenceCounted(boolean b) {}
    }
    public class MulticastLock {
        private boolean held;
        public void acquire() { held = true; }
        public void release() { held = false; }
        public boolean isHeld() { return held; }
        public void setReferenceCounted(boolean b) {}
    }
}
