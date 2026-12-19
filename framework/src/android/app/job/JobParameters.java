package android.app.job;
public class JobParameters {
    private final int id; private final android.os.PersistableBundle extras;
    public JobParameters(int id, android.os.PersistableBundle e) { this.id = id; extras = e; }
    public int getJobId() { return id; }
    public android.os.PersistableBundle getExtras() { return extras; }
    public android.os.Bundle getTransientExtras() { return new android.os.Bundle(); }
    public boolean isOverrideDeadlineExpired() { return false; }
    public android.net.Uri[] getTriggeredContentUris() { return null; }
    public String[] getTriggeredContentAuthorities() { return null; }
    public android.net.Network getNetwork() { return new android.net.Network(); }
    public JobWorkItem dequeueWork() { return null; }
    public void completeWork(JobWorkItem w) {}
    public int getStopReason() { return 0; }
}
