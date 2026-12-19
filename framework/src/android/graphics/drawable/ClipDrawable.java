package android.graphics.drawable;
public class ClipDrawable extends DrawableWrapper {
    public static final int HORIZONTAL = 1, VERTICAL = 2;
    public ClipDrawable(Drawable d, int gravity, int orientation) { super(d); }
}
