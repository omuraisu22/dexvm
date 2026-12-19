package android.graphics.drawable;
import android.graphics.Canvas;
import android.graphics.Rect;
/** 中の Drawable をそのまま見せる */
public class DrawableWrapper extends Drawable implements Drawable.Callback {
    private Drawable d;
    public DrawableWrapper(Drawable d) { setDrawable(d); }
    public void setDrawable(Drawable x) { if (d != null) d.setCallback(null); d = x; if (x != null) { x.setCallback(this); x.setBounds(getBounds()); } invalidateSelf(); }
    public Drawable getDrawable() { return d; }
    @Override public String dexvmSpec() { return dexvmTinted(d != null ? d.dexvmSpec() : dexvmCode); }
    @Override public void draw(Canvas c) { if (d != null) d.draw(c); }
    @Override protected void onBoundsChange(Rect b) { if (d != null) d.setBounds(b); }
    @Override public int getIntrinsicWidth() { return d != null ? d.getIntrinsicWidth() : -1; }
    @Override public int getIntrinsicHeight() { return d != null ? d.getIntrinsicHeight() : -1; }
    @Override public boolean getPadding(Rect p) { return d != null ? d.getPadding(p) : super.getPadding(p); }
    @Override public boolean isStateful() { return d != null && d.isStateful(); }
    @Override protected boolean onStateChange(int[] s) { return d != null && d.setState(s); }
    @Override protected boolean onLevelChange(int l) { return d != null && d.setLevel(l); }
    @Override public void setAlpha(int a) { super.setAlpha(a); if (d != null) d.setAlpha(a); }
    @Override public void setTint(int c) { if (d != null) d.setTint(c); }
    @Override public void setTintList(android.content.res.ColorStateList t) { if (d != null) d.setTintList(t); }
    @Override public void setColorFilter(android.graphics.ColorFilter f) { if (d != null) d.setColorFilter(f); }
    @Override public int getOpacity() { return d != null ? d.getOpacity() : -2; }
    public void invalidateDrawable(Drawable who) { invalidateSelf(); }
    public void scheduleDrawable(Drawable who, Runnable what, long when) { scheduleSelf(what, when); }
    public void unscheduleDrawable(Drawable who, Runnable what) { unscheduleSelf(what); }
}
