package android.text.style;
public class LocaleSpan extends MetricAffectingSpan {
    private final java.util.Locale l;
    public LocaleSpan(java.util.Locale l) { this.l = l; }
    public LocaleSpan(android.os.LocaleList l) { this.l = l.get(0); }
    public java.util.Locale getLocale() { return l; }
    public void updateDrawState(android.text.TextPaint tp) {}
    public void updateMeasureState(android.text.TextPaint tp) {}
}
