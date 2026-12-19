package android.text.style;
public class StyleSpan extends MetricAffectingSpan {
    private final int s;
    public StyleSpan(int s) { this.s = s; }
    public int getStyle() { return s; }
    public void updateDrawState(android.text.TextPaint tp) {}
    public void updateMeasureState(android.text.TextPaint tp) {}
}
