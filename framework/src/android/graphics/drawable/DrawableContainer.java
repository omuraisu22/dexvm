package android.graphics.drawable;
import android.graphics.Canvas;
import android.graphics.Rect;
import java.util.ArrayList;
public class DrawableContainer extends Drawable implements Drawable.Callback {
    final ArrayList<Drawable> children = new ArrayList<>();
    int cur = -1;
    public boolean selectDrawable(int i) {
        if (i == cur) return false;
        cur = i >= 0 && i < children.size() ? i : -1;
        Drawable d = getCurrent();
        if (d != null) { d.setBounds(getBounds()); d.setState(getState()); d.setLevel(getLevel()); }
        invalidateSelf();
        return true;
    }
    int addChild(Drawable d) { children.add(d); if (d != null) d.setCallback(this); return children.size() - 1; }
    @Override public Drawable getCurrent() { return cur >= 0 ? children.get(cur) : null; }
    public int getCurrentIndex() { return cur; }
    @Override public String dexvmSpec() { Drawable d = getCurrent(); if (d == null && !children.isEmpty()) d = children.get(0); return d != null ? d.dexvmSpec() : null; }
    @Override public void draw(Canvas c) { Drawable d = getCurrent(); if (d != null) d.draw(c); }
    @Override protected void onBoundsChange(Rect b) { Drawable d = getCurrent(); if (d != null) d.setBounds(b); }
    @Override public int getIntrinsicWidth() { Drawable d = getCurrent(); return d != null ? d.getIntrinsicWidth() : -1; }
    @Override public int getIntrinsicHeight() { Drawable d = getCurrent(); return d != null ? d.getIntrinsicHeight() : -1; }
    @Override public boolean getPadding(Rect p) { Drawable d = getCurrent(); return d != null ? d.getPadding(p) : super.getPadding(p); }
    @Override public void setAlpha(int a) { super.setAlpha(a); for (Drawable d : children) if (d != null) d.setAlpha(a); }
    @Override public void setTintList(android.content.res.ColorStateList t) { for (Drawable d : children) if (d != null) d.setTintList(t); }
    @Override public void setColorFilter(android.graphics.ColorFilter f) { for (Drawable d : children) if (d != null) d.setColorFilter(f); }
    @Override public int getOpacity() { return -3; }
    public void setEnterFadeDuration(int ms) {}
    public void setExitFadeDuration(int ms) {}
    public void invalidateDrawable(Drawable who) { invalidateSelf(); }
    public void scheduleDrawable(Drawable who, Runnable what, long when) { scheduleSelf(what, when); }
    public void unscheduleDrawable(Drawable who, Runnable what) { unscheduleSelf(what); }
}
