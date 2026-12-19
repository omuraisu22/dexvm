package android.text;
/** DexVM 版。文字の並べ方は、ページ（ブラウザ）がするので、ここは見積もりだけ */
public abstract class Layout {
    public enum Alignment { ALIGN_NORMAL, ALIGN_OPPOSITE, ALIGN_CENTER, ALIGN_LEFT, ALIGN_RIGHT }
    public static final int BREAK_STRATEGY_SIMPLE = 0, BREAK_STRATEGY_HIGH_QUALITY = 1, BREAK_STRATEGY_BALANCED = 2;
    public static final int HYPHENATION_FREQUENCY_NONE = 0, HYPHENATION_FREQUENCY_NORMAL = 1, HYPHENATION_FREQUENCY_FULL = 2;
    public static final int JUSTIFICATION_MODE_NONE = 0, JUSTIFICATION_MODE_INTER_WORD = 1, DIR_LEFT_TO_RIGHT = 1, DIR_RIGHT_TO_LEFT = -1;
    protected final CharSequence text; protected final TextPaint paint; protected final int width;
    protected Layout(CharSequence t, TextPaint p, int w, Alignment a, float mult, float add) { text = t; paint = p; width = w; }
    public CharSequence getText() { return text; }
    public TextPaint getPaint() { return paint; }
    public int getWidth() { return width; }
    public int getLineCount() { return 1; }
    public int getHeight() { return getLineBottom(getLineCount() - 1); }
    public int getLineTop(int l) { return l * 40; }
    public int getLineBottom(int l) { return (l + 1) * 40; }
    public int getLineBaseline(int l) { return getLineTop(l) + 30; }
    public int getLineAscent(int l) { return -30; }
    public int getLineDescent(int l) { return 10; }
    public int getLineStart(int l) { return 0; }
    public int getLineEnd(int l) { return text.length(); }
    public int getLineVisibleEnd(int l) { return text.length(); }
    public float getLineWidth(int l) { return paint == null ? 0 : paint.measureText(text.toString()); }
    public float getLineMax(int l) { return getLineWidth(l); }
    public float getLineLeft(int l) { return 0; }
    public float getLineRight(int l) { return getLineWidth(l); }
    public int getLineForOffset(int o) { return 0; }
    public int getLineForVertical(int v) { return 0; }
    public int getOffsetForHorizontal(int l, float h) { return 0; }
    public float getPrimaryHorizontal(int o) { return 0; }
    public int getEllipsisCount(int l) { return 0; }
    public int getEllipsisStart(int l) { return 0; }
    public int getParagraphDirection(int l) { return 1; }
    public Alignment getAlignment() { return Alignment.ALIGN_NORMAL; }
    public float getSpacingMultiplier() { return 1; }
    public float getSpacingAdd() { return 0; }
    public void draw(android.graphics.Canvas c) {}
    public static float getDesiredWidth(CharSequence s, TextPaint p) { return p == null ? 0 : p.measureText(s.toString()); }
    public static float getDesiredWidth(CharSequence s, int st, int en, TextPaint p) { return getDesiredWidth(s.subSequence(st, en), p); }
}
