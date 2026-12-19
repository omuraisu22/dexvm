package android.text.style;
public class ImageSpan extends ReplacementSpan {
    private final android.graphics.drawable.Drawable d;
    public ImageSpan(android.graphics.drawable.Drawable d) { this.d = d; }
    public ImageSpan(android.graphics.drawable.Drawable d, int a) { this.d = d; }
    public android.graphics.drawable.Drawable getDrawable() { return d; }
    public int getSize(android.graphics.Paint p, CharSequence t, int s, int e, android.graphics.Paint.FontMetricsInt fm) { return d.getBounds().width(); }
    public void draw(android.graphics.Canvas c, CharSequence t, int s, int e, float x, int top, int y, int bottom, android.graphics.Paint p) {}
}
