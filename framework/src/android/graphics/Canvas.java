package android.graphics;

/** 書き方合わせ用（実行時は Swift の Canvas） */
public class Canvas {
    public void dexvmDrawSpec(String spec, int l, int t, int r, int b) {}
    public void drawColor(int c) {}
    public int save() { return 0; }
    public void restore() {}
    public void translate(float x, float y) {}
    public void drawRect(RectF r, Paint p) {}
    public void drawOval(RectF r, Paint p) {}
    public void drawRoundRect(RectF r, float rx, float ry, Paint p) {}
}
