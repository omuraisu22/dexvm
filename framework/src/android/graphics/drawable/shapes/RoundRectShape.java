package android.graphics.drawable.shapes;
import android.graphics.Canvas;
import android.graphics.Paint;
public class RoundRectShape extends RectShape {
    private final float[] outer;
    public RoundRectShape(float[] outer, android.graphics.RectF inset, float[] inner) { this.outer = outer; }
    @Override public void draw(Canvas c, Paint p) { float r = outer != null && outer.length > 0 ? outer[0] : 0; c.drawRoundRect(rect(), r, r, p); }
}
