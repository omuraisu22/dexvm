package android.text.style;
public class TypefaceSpan extends MetricAffectingSpan {
    private final String f; private android.graphics.Typeface t;
    public TypefaceSpan(String f) { this.f = f; }
    public TypefaceSpan(android.graphics.Typeface t) { this.f = null; this.t = t; }
    public String getFamily() { return f; }
    public android.graphics.Typeface getTypeface() { return t; }
    public void updateDrawState(android.text.TextPaint tp) {}
    public void updateMeasureState(android.text.TextPaint tp) {}
}
