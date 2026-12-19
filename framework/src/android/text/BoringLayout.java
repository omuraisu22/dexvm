package android.text;
public class BoringLayout extends Layout {
    public static class Metrics extends android.graphics.Paint.FontMetricsInt { public int width; }
    public BoringLayout(CharSequence s, TextPaint p, int w, Alignment a, float m, float add, Metrics mt, boolean pad) { super(s, p, w, a, m, add); }
    public static Metrics isBoring(CharSequence s, TextPaint p) { return null; }
    public static Metrics isBoring(CharSequence s, TextPaint p, Metrics m) { return null; }
}
