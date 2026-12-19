package android.text.style;
public class RelativeSizeSpan extends MetricAffectingSpan {
    private final float p;
    public RelativeSizeSpan(float p) { this.p = p; }
    public float getSizeChange() { return p; }
    public void updateDrawState(android.text.TextPaint tp) {}
    public void updateMeasureState(android.text.TextPaint tp) {}
}
