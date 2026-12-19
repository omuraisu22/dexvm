package android.graphics.drawable.shapes;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.RectF;
public class RectShape extends Shape {
    private final RectF r = new RectF();
    protected final RectF rect() { return r; }
    @Override protected void onResize(float w, float h) { r.set(0, 0, w, h); }
    @Override public void draw(Canvas c, Paint p) { c.drawRect(r, p); }
}
