package android.graphics.drawable;
public class ColorStateListDrawable extends Drawable {
    private android.content.res.ColorStateList c;
    public ColorStateListDrawable() {}
    public ColorStateListDrawable(android.content.res.ColorStateList c) { this.c = c; }
    public void setColorStateList(android.content.res.ColorStateList x) { c = x; invalidateSelf(); }
    public android.content.res.ColorStateList getColorStateList() { return c; }
    @Override public boolean isStateful() { return c != null && c.isStateful(); }
    @Override public String dexvmSpec() { return c == null ? null : "k:" + c.getColorForState(getState(), c.getDefaultColor()); }
    @Override public void draw(android.graphics.Canvas cv) { if (c != null) cv.drawColor(c.getColorForState(getState(), c.getDefaultColor())); }
}
