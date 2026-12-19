package android.graphics;
public final class Outline {
    public Rect mRect = new Rect(); public float mRadius; public float alpha = 1;
    public int mMode;
    public Outline() {}
    public Outline(Outline o) { set(o); }
    public void set(Outline o) { mRect.set(o.mRect); mRadius = o.mRadius; alpha = o.alpha; mMode = o.mMode; }
    public void setEmpty() { mMode = 0; mRect.setEmpty(); }
    public boolean isEmpty() { return mMode == 0; }
    public boolean canClip() { return mMode != 3; }
    public void setAlpha(float a) { alpha = a; }
    public float getAlpha() { return alpha; }
    public void setRect(int l, int t, int r, int b) { setRoundRect(l, t, r, b, 0); }
    public void setRect(Rect r) { setRect(r.left, r.top, r.right, r.bottom); }
    public void setRoundRect(int l, int t, int r, int b, float rad) { mMode = 1; mRect.set(l, t, r, b); mRadius = rad; }
    public void setRoundRect(Rect r, float rad) { setRoundRect(r.left, r.top, r.right, r.bottom, rad); }
    public void setOval(int l, int t, int r, int b) { mMode = 1; mRect.set(l, t, r, b); mRadius = Math.min(r - l, b - t) / 2f; }
    public void setOval(Rect r) { setOval(r.left, r.top, r.right, r.bottom); }
    public void setConvexPath(Path p) { mMode = 2; }
    public void setPath(Path p) { mMode = 2; }
    public boolean getRect(Rect out) { if (mMode != 1) return false; out.set(mRect); return true; }
    public float getRadius() { return mRadius; }
    public void offset(int dx, int dy) { mRect.offset(dx, dy); }
}
