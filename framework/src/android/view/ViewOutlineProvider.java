package android.view;
public abstract class ViewOutlineProvider {
    public abstract void getOutline(View v, android.graphics.Outline o);
    public static final ViewOutlineProvider BACKGROUND = new ViewOutlineProvider() {
        public void getOutline(View v, android.graphics.Outline o) { o.setRect(0, 0, v.getWidth(), v.getHeight()); o.setAlpha(0); }
    };
    public static final ViewOutlineProvider BOUNDS = new ViewOutlineProvider() {
        public void getOutline(View v, android.graphics.Outline o) { o.setRect(0, 0, v.getWidth(), v.getHeight()); }
    };
    public static final ViewOutlineProvider PADDED_BOUNDS = new ViewOutlineProvider() {
        public void getOutline(View v, android.graphics.Outline o) { o.setRect(v.getPaddingLeft(), v.getPaddingTop(), v.getWidth() - v.getPaddingRight(), v.getHeight() - v.getPaddingBottom()); }
    };
}
