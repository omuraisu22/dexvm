package android.os;

public final class CancellationSignal {
    private boolean canceled; private OnCancelListener l;
    public CancellationSignal() {}
    public boolean isCanceled() { return canceled; }
    public void throwIfCanceled() { if (canceled) throw new OperationCanceledException(); }
    public void cancel() { if (canceled) return; canceled = true; if (l != null) l.onCancel(); }
    public void setOnCancelListener(OnCancelListener x) { l = x; if (canceled && x != null) x.onCancel(); }
    public interface OnCancelListener { void onCancel(); }
}
