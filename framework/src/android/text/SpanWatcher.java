package android.text;
public interface SpanWatcher extends NoCopySpan {
    void onSpanAdded(Spannable t, Object what, int s, int e);
    void onSpanRemoved(Spannable t, Object what, int s, int e);
    void onSpanChanged(Spannable t, Object what, int os, int oe, int ns, int ne);
}
