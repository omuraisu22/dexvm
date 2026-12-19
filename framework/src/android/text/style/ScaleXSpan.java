package android.text.style;
public class ScaleXSpan extends MetricAffectingSpan {
    private final float p;
    public ScaleXSpan(float p) { this.p = p; }
    public float getScaleX() { return p; }
    public void updateDrawState(android.text.TextPaint tp) {}
    public void updateMeasureState(android.text.TextPaint tp) {}
}
