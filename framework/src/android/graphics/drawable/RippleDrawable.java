package android.graphics.drawable;
/** 波紋は描かない。中身（content）と mask の層だけ */
public class RippleDrawable extends LayerDrawable {
    public static final int RADIUS_AUTO = -1;
    private android.content.res.ColorStateList color;
    private int radius = -1;
    public RippleDrawable(android.content.res.ColorStateList color, Drawable content, Drawable mask) {
        super(content != null ? new Drawable[] { content } : new Drawable[0]);
        this.color = color;
    }
    public void setColor(android.content.res.ColorStateList c) { color = c; }
    public android.content.res.ColorStateList getEffectColor() { return color; }
    public void setEffectColor(android.content.res.ColorStateList c) { color = c; }
    public void setRadius(int r) { radius = r; }
    public int getRadius() { return radius; }
    @Override public boolean isStateful() { return true; }
}
