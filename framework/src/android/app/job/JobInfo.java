package android.app.job;
public class JobInfo implements android.os.Parcelable {
    public static final int NETWORK_TYPE_NONE = 0, NETWORK_TYPE_ANY = 1, NETWORK_TYPE_UNMETERED = 2, NETWORK_TYPE_NOT_ROAMING = 3, NETWORK_TYPE_CELLULAR = 4;
    public static final int BACKOFF_POLICY_LINEAR = 0, BACKOFF_POLICY_EXPONENTIAL = 1;
    public static final long DEFAULT_INITIAL_BACKOFF_MILLIS = 30000L, MAX_BACKOFF_DELAY_MILLIS = 18000000L;
    private final int id;
    private final android.content.ComponentName service;
    private final android.os.PersistableBundle extras;
    private final long period;
    JobInfo(Builder b) { id = b.id; service = b.service; extras = b.extras; period = b.period; }
    public int getId() { return id; }
    public android.content.ComponentName getService() { return service; }
    public android.os.PersistableBundle getExtras() { return extras; }
    public boolean isPeriodic() { return period > 0; }
    public long getIntervalMillis() { return period; }
    public static long getMinPeriodMillis() { return 900000L; }
    public static long getMinFlexMillis() { return 300000L; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final class TriggerContentUri {
        public static final int FLAG_NOTIFY_FOR_DESCENDANTS = 1;
        private final android.net.Uri u; private final int f;
        public TriggerContentUri(android.net.Uri u, int f) { this.u = u; this.f = f; }
        public android.net.Uri getUri() { return u; }
        public int getFlags() { return f; }
    }
    public static final class Builder {
        int id; android.content.ComponentName service; android.os.PersistableBundle extras = new android.os.PersistableBundle(); long period;
        public Builder(int id, android.content.ComponentName s) { this.id = id; service = s; }
        public Builder setExtras(android.os.PersistableBundle e) { extras = e; return this; }
        public Builder setTransientExtras(android.os.Bundle e) { return this; }
        public Builder setRequiredNetworkType(int t) { return this; }
        public Builder setRequiredNetwork(android.net.NetworkRequest r) { return this; }
        public Builder setEstimatedNetworkBytes(long a, long b) { return this; }
        public Builder setRequiresCharging(boolean b) { return this; }
        public Builder setRequiresBatteryNotLow(boolean b) { return this; }
        public Builder setRequiresDeviceIdle(boolean b) { return this; }
        public Builder setRequiresStorageNotLow(boolean b) { return this; }
        public Builder addTriggerContentUri(TriggerContentUri u) { return this; }
        public Builder setTriggerContentUpdateDelay(long d) { return this; }
        public Builder setTriggerContentMaxDelay(long d) { return this; }
        public Builder setPeriodic(long p) { period = p; return this; }
        public Builder setPeriodic(long p, long f) { period = p; return this; }
        public Builder setMinimumLatency(long l) { return this; }
        public Builder setOverrideDeadline(long d) { return this; }
        public Builder setBackoffCriteria(long t, int p) { return this; }
        public Builder setPersisted(boolean b) { return this; }
        public Builder setImportantWhileForeground(boolean b) { return this; }
        public Builder setPrefetch(boolean b) { return this; }
        public Builder setExpedited(boolean b) { return this; }
        public Builder setUserInitiated(boolean b) { return this; }
        public JobInfo build() { return new JobInfo(this); }
    }
}
