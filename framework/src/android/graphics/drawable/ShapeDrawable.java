package android.graphics.drawable;
import android.graphics.Paint;
import android.graphics.drawable.shapes.Shape;
public class ShapeDrawable extends Drawable {
    private Shape shape;
    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private int w = -1, h = -1;
    public ShapeDrawable() {}
    public ShapeDrawable(Shape s) { shape = s; }
    public Shape getShape() { return shape; }
    public void setShape(Shape s) { shape = s; invalidateSelf(); }
    public Paint getPaint() { return paint; }
    public void setIntrinsicWidth(int x) { w = x; }
    public void setIntrinsicHeight(int x) { h = x; }
    public void setPadding(int l, int t, int r, int b) {}
    @Override public int getIntrinsicWidth() { return w; }
    @Override public int getIntrinsicHeight() { return h; }
    @Override public String dexvmSpec() {
        int c = paint.getColor();
        String css = "rgba(" + ((c >> 16) & 255) + "," + ((c >> 8) & 255) + "," + (c & 255) + "," + (((c >>> 24) & 255) / 255f) + ")";
        return "c:background:" + css + (shape instanceof android.graphics.drawable.shapes.OvalShape ? ";border-radius:50%" : "");
    }
    @Override public void draw(android.graphics.Canvas c) { if (shape != null) { shape.resize(getBounds().width(), getBounds().height()); c.save(); c.translate(getBounds().left, getBounds().top); shape.draw(c, paint); c.restore(); } }
}
