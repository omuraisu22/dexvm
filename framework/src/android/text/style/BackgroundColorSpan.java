package android.text.style;
public class BackgroundColorSpan extends CharacterStyle implements UpdateAppearance {
    private final int c;
    public BackgroundColorSpan(int c) { this.c = c; }
    public int getBackgroundColor() { return c; }
    public void updateDrawState(android.text.TextPaint tp) { tp.bgColor = c; }
}
