package android.graphics;
public class Region {
    public enum Op { DIFFERENCE, INTERSECT, UNION, XOR, REVERSE_DIFFERENCE, REPLACE }
    private final Rect r = new Rect();
    public Region() {}
    public Region(Rect r) { this.r.set(r); }
    public Region(int l, int t, int ri, int b) { r.set(l, t, ri, b); }
    public Region(Region o) { r.set(o.r); }
    public boolean set(Rect x) { r.set(x); return true; }
    public boolean set(int l, int t, int ri, int b) { r.set(l, t, ri, b); return true; }
    public boolean set(Region o) { r.set(o.r); return true; }
    public void setEmpty() { r.setEmpty(); }
    public boolean setPath(Path p, Region clip) { r.set(clip.r); return true; }
    public boolean isEmpty() { return r.isEmpty(); }
    public boolean isRect() { return true; }
    public boolean isComplex() { return false; }
    public Rect getBounds() { return new Rect(r); }
    public boolean getBounds(Rect o) { o.set(r); return !r.isEmpty(); }
    public boolean contains(int x, int y) { return r.contains(x, y); }
    public boolean op(Rect x, Op o) { if (o == Op.UNION) r.union(x); else if (o == Op.INTERSECT) r.intersect(x); else if (o == Op.REPLACE) r.set(x); return !r.isEmpty(); }
    public boolean op(Region x, Op o) { return op(x.r, o); }
    public boolean op(int l, int t, int ri, int b, Op o) { return op(new Rect(l, t, ri, b), o); }
    public boolean union(Rect x) { return op(x, Op.UNION); }
    public void translate(int dx, int dy) { r.offset(dx, dy); }
    public boolean quickReject(Rect x) { return !Rect.intersects(r, x); }
    public boolean quickContains(Rect x) { return r.contains(x); }
}
