package android.graphics.drawable;
import android.graphics.Rect;
public class InsetDrawable extends DrawableWrapper {
    private final int l, t, r, b;
    public InsetDrawable(Drawable d, int inset) { this(d, inset, inset, inset, inset); }
    public InsetDrawable(Drawable d, float f) { this(d, 0); }
    public InsetDrawable(Drawable d, int l, int t, int r, int b) { super(d); this.l = l; this.t = t; this.r = r; this.b = b; }
    public InsetDrawable(Drawable d, float l, float t, float r, float b) { this(d, 0); }
    @Override protected void onBoundsChange(Rect x) { if (getDrawable() != null) getDrawable().setBounds(x.left + l, x.top + t, x.right - r, x.bottom - b); }
    @Override public boolean getPadding(Rect p) { boolean h = super.getPadding(p); p.left += l; p.top += t; p.right += r; p.bottom += b; return h || (l | t | r | b) != 0; }
    @Override public int getIntrinsicWidth() { int w = super.getIntrinsicWidth(); return w < 0 ? -1 : w + l + r; }
    @Override public int getIntrinsicHeight() { int h = super.getIntrinsicHeight(); return h < 0 ? -1 : h + t + b; }
}
