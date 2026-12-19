package android.text;
public class TextPaint extends android.graphics.Paint {
    public int bgColor, baselineShift, linkColor;
    public int[] drawableState;
    public float density = 2f;
    public int underlineColor;
    public TextPaint() { super(); }
    public TextPaint(int flags) { super(flags); }
    public TextPaint(android.graphics.Paint p) { super(p); }
    public void set(TextPaint tp) { bgColor = tp.bgColor; baselineShift = tp.baselineShift; linkColor = tp.linkColor; drawableState = tp.drawableState; density = tp.density; }
}
