package android.graphics;

/** 書き方合わせ用（実行時は Swift の Paint）。中の enum と FontMetrics だけ使う */
public class Paint {
    public static final int ANTI_ALIAS_FLAG = 1;
    public enum Style { FILL, STROKE, FILL_AND_STROKE }
    public enum Align { LEFT, CENTER, RIGHT }
    public enum Cap { BUTT, ROUND, SQUARE }
    public enum Join { MITER, ROUND, BEVEL }
    public static class FontMetrics { public float top, ascent, descent, bottom, leading; }
    public static class FontMetricsInt {
        public int top, ascent, descent, bottom, leading;
        @Override public String toString() { return "FontMetricsInt: top=" + top + " ascent=" + ascent + " descent=" + descent + " bottom=" + bottom + " leading=" + leading; }
    }
    // 以下は書き方合わせだけ（中身は Swift）
    public Paint() {}
    public Paint(int flags) {}
    public Paint(Paint p) {}
    public float measureText(String s) { return 0; }
    public void setColor(int c) {}
    public int getColor() { return 0; }
    public void setUnderlineText(boolean b) {}
    public void setStrikeThruText(boolean b) {}
    public void setFakeBoldText(boolean b) {}
    public void setTextSize(float s) {}
    public float getTextSize() { return 0; }
    public void setTypeface(Typeface t) {}
    public void setAntiAlias(boolean b) {}
}
