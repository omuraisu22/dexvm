package android.text.style;
public class ForegroundColorSpan extends CharacterStyle implements UpdateAppearance {
    private final int c;
    public ForegroundColorSpan(int c) { this.c = c; }
    public int getForegroundColor() { return c; }
    public void updateDrawState(android.text.TextPaint tp) { tp.setColor(c); }
}
