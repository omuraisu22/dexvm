package android.graphics;

public class PointF {
    public float x, y;
    public PointF() {}
    public PointF(float x, float y) { this.x = x; this.y = y; }
    public PointF(PointF p) { x = p.x; y = p.y; }
    public final void set(float x, float y) { this.x = x; this.y = y; }
    public final void set(PointF p) { x = p.x; y = p.y; }
    public final void offset(float dx, float dy) { x += dx; y += dy; }
    public final float length() { return (float) Math.hypot(x, y); }
    public static float length(float x, float y) { return (float) Math.hypot(x, y); }
    @Override public String toString() { return "PointF(" + x + ", " + y + ")"; }
}
