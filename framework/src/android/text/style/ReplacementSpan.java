package android.text.style;
public abstract class ReplacementSpan extends MetricAffectingSpan {
    public abstract int getSize(android.graphics.Paint p, CharSequence t, int s, int e, android.graphics.Paint.FontMetricsInt fm);
    public abstract void draw(android.graphics.Canvas c, CharSequence t, int s, int e, float x, int top, int y, int bottom, android.graphics.Paint p);
    public void updateMeasureState(android.text.TextPaint tp) {}
    public void updateDrawState(android.text.TextPaint tp) {}
}
