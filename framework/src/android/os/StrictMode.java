package android.os;

/** DexVM 版。決まりを覚えるだけで、何も見張らない */
public final class StrictMode {
    private StrictMode() {}
    private static ThreadPolicy thread = ThreadPolicy.LAX;
    private static VmPolicy vm = VmPolicy.LAX;
    public static void setThreadPolicy(ThreadPolicy p) { thread = p; }
    public static ThreadPolicy getThreadPolicy() { return thread; }
    public static ThreadPolicy allowThreadDiskWrites() { return thread; }
    public static ThreadPolicy allowThreadDiskReads() { return thread; }
    public static void setVmPolicy(VmPolicy p) { vm = p; }
    public static VmPolicy getVmPolicy() { return vm; }
    public static void enableDefaults() {}
    public static void noteSlowCall(String name) {}

    public static final class ThreadPolicy {
        public static final ThreadPolicy LAX = new ThreadPolicy();
        public static final class Builder {
            public Builder() {}
            public Builder(ThreadPolicy p) {}
            public Builder detectAll() { return this; }
            public Builder permitAll() { return this; }
            public Builder detectNetwork() { return this; }
            public Builder permitNetwork() { return this; }
            public Builder detectDiskReads() { return this; }
            public Builder permitDiskReads() { return this; }
            public Builder detectDiskWrites() { return this; }
            public Builder permitDiskWrites() { return this; }
            public Builder detectCustomSlowCalls() { return this; }
            public Builder detectResourceMismatches() { return this; }
            public Builder detectUnbufferedIo() { return this; }
            public Builder penaltyLog() { return this; }
            public Builder penaltyDeath() { return this; }
            public Builder penaltyDialog() { return this; }
            public Builder penaltyFlashScreen() { return this; }
            public Builder penaltyDropBox() { return this; }
            public ThreadPolicy build() { return new ThreadPolicy(); }
        }
    }
    public static final class VmPolicy {
        public static final VmPolicy LAX = new VmPolicy();
        public static final class Builder {
            public Builder() {}
            public Builder(VmPolicy p) {}
            public Builder detectAll() { return this; }
            public Builder detectLeakedSqlLiteObjects() { return this; }
            public Builder detectLeakedClosableObjects() { return this; }
            public Builder detectActivityLeaks() { return this; }
            public Builder detectFileUriExposure() { return this; }
            public Builder detectCleartextNetwork() { return this; }
            public Builder detectContentUriWithoutPermission() { return this; }
            public Builder detectUntaggedSockets() { return this; }
            public Builder detectNonSdkApiUsage() { return this; }
            public Builder permitNonSdkApiUsage() { return this; }
            public Builder detectUnsafeIntentLaunch() { return this; }
            public Builder permitUnsafeIntentLaunch() { return this; }
            public Builder penaltyLog() { return this; }
            public Builder penaltyDeath() { return this; }
            public Builder penaltyDropBox() { return this; }
            public VmPolicy build() { return new VmPolicy(); }
        }
    }
}
