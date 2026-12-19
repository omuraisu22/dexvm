package android.graphics.drawable.shapes;
import android.graphics.Canvas;
import android.graphics.Paint;
public abstract class Shape implements Cloneable {
    private float w, h;
    public final float getWidth() { return w; }
    public final float getHeight() { return h; }
    public abstract void draw(Canvas c, Paint p);
    public final void resize(float w, float h) { this.w = Math.max(0, w); this.h = Math.max(0, h); onResize(this.w, this.h); }
    protected void onResize(float w, float h) {}
    public boolean hasAlpha() { return true; }
    public void getOutline(android.graphics.Outline o) {}
    public Shape clone() throws CloneNotSupportedException { return (Shape) super.clone(); }
}
