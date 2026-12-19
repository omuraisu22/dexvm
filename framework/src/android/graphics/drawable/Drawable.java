package android.graphics.drawable;

import android.graphics.Canvas;
import android.graphics.ColorFilter;
import android.graphics.Rect;

/** DexVM の Drawable。中身は「画像の印」（dexvm 用の文字。Drawables.swift を参照）と大きさ（dp） */
public abstract class Drawable {
    protected String dexvmCode;
    protected float dexvmW, dexvmH;
    private final Rect bounds = new Rect();
    private int alpha = 255;
    private int level;
    private int[] state = new int[0];
    private Callback callback;

    public interface Callback {
        void invalidateDrawable(Drawable who);
        void scheduleDrawable(Drawable who, Runnable what, long when);
        void unscheduleDrawable(Drawable who, Runnable what);
    }

    public Drawable() {}

    /** DexVM 用: ページに送る印（無ければ null） */
    public String dexvmSpec() { return dexvmTinted(dexvmCode); }
    /** 色の塗りかえ（setTint・setTintList・setColorFilter）。SVG の絵は色を書きかえる */
    private int tintColor; private boolean hasTint;
    private android.content.res.ColorStateList tintList;
    protected String dexvmTinted(String code) {
        if (code == null || !code.startsWith("s:")) return code;
        int c;
        if (tintList != null) c = tintList.getColorForState(getState(), tintList.getDefaultColor());
        else if (hasTint) c = tintColor;
        else return code;
        return dexvm.Host.tintSpec(code, c);
    }

    public void draw(Canvas canvas) { canvas.dexvmDrawSpec(dexvmSpec(), bounds.left, bounds.top, bounds.right, bounds.bottom); }
    public void setAlpha(int a) { alpha = a; }
    public int getAlpha() { return alpha; }
    public void setColorFilter(ColorFilter f) {
        if (f instanceof android.graphics.PorterDuffColorFilter) { tintList = null; tintColor = ((android.graphics.PorterDuffColorFilter) f).getColor(); hasTint = true; }
        else if (f instanceof android.graphics.BlendModeColorFilter) { tintList = null; tintColor = ((android.graphics.BlendModeColorFilter) f).getColor(); hasTint = true; }
        else if (f == null) { hasTint = false; tintList = null; }
    }
    public void setTint(int color) { tintList = null; tintColor = color; hasTint = true; }
    public void setTintList(android.content.res.ColorStateList t) { tintList = t; hasTint = t != null; }
    public int getOpacity() { return -3; }
    public int getIntrinsicWidth() { return dexvmW > 0 ? Math.round(dexvmW * 2) : -1; }
    public int getIntrinsicHeight() { return dexvmH > 0 ? Math.round(dexvmH * 2) : -1; }
    public int getMinimumWidth() { return Math.max(0, getIntrinsicWidth()); }
    public int getMinimumHeight() { return Math.max(0, getIntrinsicHeight()); }
    public void setBounds(int l, int t, int r, int b) { bounds.set(l, t, r, b); onBoundsChange(bounds); }
    public void setBounds(Rect r) { setBounds(r.left, r.top, r.right, r.bottom); }
    public final Rect getBounds() { return bounds; }
    public Rect copyBounds() { return new Rect(bounds); }
    protected void onBoundsChange(Rect b) {}
    public boolean setState(int[] s) { if (java.util.Arrays.equals(state, s)) return false; state = s; return onStateChange(s); }
    protected boolean onStateChange(int[] s) { return false; }
    protected boolean onLevelChange(int l) { return false; }
    public int[] getState() { return state; }
    public boolean isStateful() { return false; }
    public final boolean setLevel(int l) { if (level == l) return false; level = l; return onLevelChange(l); }
    public final int getLevel() { return level; }
    public Drawable mutate() { return this; }
    public void invalidateSelf() { if (callback != null) callback.invalidateDrawable(this); }
    public final void setCallback(Callback c) { callback = c; }
    public Callback getCallback() { return callback; }
    public boolean setVisible(boolean v, boolean restart) { boolean ch = visible != v; visible = v; if (ch) invalidateSelf(); return ch; }
    public Drawable getCurrent() { return this; }
    private boolean visible = true, autoMirrored;
    private int layoutDir, changing;
    public final boolean isVisible() { return visible; }
    public boolean getPadding(Rect p) { p.set(0, 0, 0, 0); return false; }
    public android.graphics.Insets getOpticalInsets() { return android.graphics.Insets.NONE; }
    public void getOutline(android.graphics.Outline o) { o.setRect(bounds); o.setAlpha(0); }
    public void setHotspot(float x, float y) {}
    public void setHotspotBounds(int l, int t, int r, int b) {}
    public void getHotspotBounds(Rect o) { o.set(bounds); }
    public boolean setLayoutDirection(int d) { if (layoutDir == d) return false; layoutDir = d; return onLayoutDirectionChanged(d); }
    public boolean onLayoutDirectionChanged(int d) { return false; }
    public int getLayoutDirection() { return layoutDir; }
    public void setAutoMirrored(boolean m) { autoMirrored = m; }
    public boolean isAutoMirrored() { return autoMirrored; }
    public void setTintMode(android.graphics.PorterDuff.Mode m) {}
    public void setTintBlendMode(android.graphics.BlendMode m) {}
    public ColorFilter getColorFilter() { return null; }
    public void setColorFilter(int color, android.graphics.PorterDuff.Mode m) { setTint(color); }
    public void clearColorFilter() { hasTint = false; tintList = null; }
    public void setDither(boolean d) {}
    public void setFilterBitmap(boolean f) {}
    public boolean isFilterBitmap() { return false; }
    public void jumpToCurrentState() {}
    public boolean hasFocusStateSpecified() { return false; }
    public Rect getDirtyBounds() { return bounds; }
    public void setChangingConfigurations(int c) { changing = c; }
    public int getChangingConfigurations() { return changing; }
    public boolean canApplyTheme() { return false; }
    public void applyTheme(android.content.res.Resources.Theme t) {}
    public void inflate(android.content.res.Resources r, org.xmlpull.v1.XmlPullParser p, android.util.AttributeSet a) {}
    public void inflate(android.content.res.Resources r, org.xmlpull.v1.XmlPullParser p, android.util.AttributeSet a, android.content.res.Resources.Theme t) {}
    public android.graphics.Region getTransparentRegion() { return null; }
    public final void copyBounds(Rect o) { o.set(bounds); }
    public void scheduleSelf(Runnable what, long when) { if (callback != null) callback.scheduleDrawable(this, what, when); }
    public void unscheduleSelf(Runnable what) { if (callback != null) callback.unscheduleDrawable(this, what); }
    public static int resolveOpacity(int a, int b) { return a == b ? a : -3; }
    public ConstantState getConstantState() { return null; }
    public static abstract class ConstantState {
        public abstract Drawable newDrawable();
        public Drawable newDrawable(android.content.res.Resources r) { return newDrawable(); }
        public int getChangingConfigurations() { return 0; }
    }
}
