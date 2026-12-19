package android.app.job;
public final class JobWorkItem {
    private final android.content.Intent i;
    public JobWorkItem(android.content.Intent i) { this.i = i; }
    public android.content.Intent getIntent() { return i; }
}
