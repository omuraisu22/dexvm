package android.text.style;
public class AbsoluteSizeSpan extends MetricAffectingSpan {
    private final int s; private final boolean dip;
    public AbsoluteSizeSpan(int s) { this(s, false); }
    public AbsoluteSizeSpan(int s, boolean dip) { this.s = s; this.dip = dip; }
    public int getSize() { return s; }
    public boolean getDip() { return dip; }
    public void updateDrawState(android.text.TextPaint tp) {}
    public void updateMeasureState(android.text.TextPaint tp) {}
}
