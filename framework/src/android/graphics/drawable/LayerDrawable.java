package android.graphics.drawable;
import android.graphics.Canvas;
import android.graphics.Rect;
import java.util.ArrayList;
/** 重ねた Drawable。ページに送る印は一番下の層（DexVM は 1 つしか出せない） */
public class LayerDrawable extends Drawable implements Drawable.Callback {
    public static final int PADDING_MODE_NEST = 0, PADDING_MODE_STACK = 1, INSET_UNDEFINED = Integer.MIN_VALUE;
    static final class Layer { Drawable d; int id = -1, l, t, r, b, w = -1, h = -1, gravity; }
    final ArrayList<Layer> layers = new ArrayList<>();
    private int paddingMode;
    public LayerDrawable(Drawable[] ds) { if (ds != null) for (Drawable d : ds) addLayer(d); }
    public int addLayer(Drawable d) { Layer x = new Layer(); x.d = d; if (d != null) d.setCallback(this); layers.add(x); return layers.size() - 1; }
    public int getNumberOfLayers() { return layers.size(); }
    public Drawable getDrawable(int i) { return layers.get(i).d; }
    public void setDrawable(int i, Drawable d) { Layer x = layers.get(i); x.d = d; if (d != null) { d.setCallback(this); d.setBounds(getBounds()); } invalidateSelf(); }
    public Drawable findDrawableByLayerId(int id) { for (int i = layers.size() - 1; i >= 0; i--) if (layers.get(i).id == id) return layers.get(i).d; return null; }
    public int findIndexByLayerId(int id) { for (int i = 0; i < layers.size(); i++) if (layers.get(i).id == id) return i; return -1; }
    public void setId(int i, int id) { layers.get(i).id = id; }
    public int getId(int i) { return layers.get(i).id; }
    public boolean setDrawableByLayerId(int id, Drawable d) { int i = findIndexByLayerId(id); if (i < 0) return false; setDrawable(i, d); return true; }
    public void setLayerInset(int i, int l, int t, int r, int b) { Layer x = layers.get(i); x.l = l; x.t = t; x.r = r; x.b = b; onBoundsChange(getBounds()); }
    public void setLayerInsetRelative(int i, int s, int t, int e, int b) { setLayerInset(i, s, t, e, b); }
    public void setLayerInsetLeft(int i, int v) { layers.get(i).l = v; }
    public void setLayerInsetTop(int i, int v) { layers.get(i).t = v; }
    public void setLayerInsetRight(int i, int v) { layers.get(i).r = v; }
    public void setLayerInsetBottom(int i, int v) { layers.get(i).b = v; }
    public void setLayerInsetStart(int i, int v) { layers.get(i).l = v; }
    public void setLayerInsetEnd(int i, int v) { layers.get(i).r = v; }
    public void setLayerSize(int i, int w, int h) { layers.get(i).w = w; layers.get(i).h = h; }
    public void setLayerWidth(int i, int w) { layers.get(i).w = w; }
    public void setLayerHeight(int i, int h) { layers.get(i).h = h; }
    public int getLayerWidth(int i) { return layers.get(i).w; }
    public int getLayerHeight(int i) { return layers.get(i).h; }
    public void setLayerGravity(int i, int g) { layers.get(i).gravity = g; }
    public int getLayerGravity(int i) { return layers.get(i).gravity; }
    public void setPaddingMode(int m) { paddingMode = m; }
    public int getPaddingMode() { return paddingMode; }
    public void setPadding(int l, int t, int r, int b) {}
    @Override public String dexvmSpec() {
        for (Layer x : layers) if (x.d != null) { String s = x.d.dexvmSpec(); if (s != null) return s; }
        return null;
    }
    @Override public void draw(Canvas c) { for (Layer x : layers) if (x.d != null) x.d.draw(c); }
    @Override protected void onBoundsChange(Rect b) { for (Layer x : layers) if (x.d != null) x.d.setBounds(b.left + x.l, b.top + x.t, b.right - x.r, b.bottom - x.b); }
    @Override public int getIntrinsicWidth() { int m = -1; for (Layer x : layers) if (x.d != null) { int w = x.w >= 0 ? x.w : x.d.getIntrinsicWidth(); if (w >= 0) m = Math.max(m, w + x.l + x.r); } return m; }
    @Override public int getIntrinsicHeight() { int m = -1; for (Layer x : layers) if (x.d != null) { int h = x.h >= 0 ? x.h : x.d.getIntrinsicHeight(); if (h >= 0) m = Math.max(m, h + x.t + x.b); } return m; }
    @Override public boolean isStateful() { for (Layer x : layers) if (x.d != null && x.d.isStateful()) return true; return false; }
    @Override protected boolean onStateChange(int[] s) { boolean ch = false; for (Layer x : layers) if (x.d != null) ch |= x.d.setState(s); return ch; }
    @Override protected boolean onLevelChange(int l) { boolean ch = false; for (Layer x : layers) if (x.d != null) ch |= x.d.setLevel(l); return ch; }
    @Override public void setAlpha(int a) { super.setAlpha(a); for (Layer x : layers) if (x.d != null) x.d.setAlpha(a); }
    @Override public void setTintList(android.content.res.ColorStateList t) { for (Layer x : layers) if (x.d != null) x.d.setTintList(t); }
    @Override public void setColorFilter(android.graphics.ColorFilter f) { for (Layer x : layers) if (x.d != null) x.d.setColorFilter(f); }
    @Override public int getOpacity() { return -3; }
    @Override public Drawable mutate() { for (Layer x : layers) if (x.d != null) x.d.mutate(); return this; }
    public void invalidateDrawable(Drawable who) { invalidateSelf(); }
    public void scheduleDrawable(Drawable who, Runnable what, long when) { scheduleSelf(what, when); }
    public void unscheduleDrawable(Drawable who, Runnable what) { unscheduleSelf(what); }
}
