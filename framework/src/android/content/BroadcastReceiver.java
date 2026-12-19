package android.content;
public abstract class BroadcastReceiver {
    private PendingResult pending;
    public BroadcastReceiver() {}
    public abstract void onReceive(Context c, Intent i);
    public final PendingResult goAsync() { return pending = new PendingResult(); }
    public final boolean isInitialStickyBroadcast() { return false; }
    public final boolean isOrderedBroadcast() { return false; }
    public final void setResultCode(int c) {}
    public final int getResultCode() { return 0; }
    public final void setResultData(String d) {}
    public final String getResultData() { return null; }
    public final void abortBroadcast() {}
    public android.os.IBinder peekService(Context c, Intent s) { return null; }
    public static class PendingResult {
        public final void finish() {}
        public final void setResultCode(int c) {}
        public final void setResultData(String d) {}
        public final void abortBroadcast() {}
    }
}
