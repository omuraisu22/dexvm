package android.view.animation;

public class AlphaAnimation extends Animation {
    private final float from, to;
    public AlphaAnimation(float from, float to) { this.from = from; this.to = to; }
    public AlphaAnimation(android.content.Context c, android.util.AttributeSet a) { from = 1; to = 1; }
    protected void applyTransformation(float t, Transformation tr) { tr.setAlpha(from + (to - from) * t); }
    public boolean willChangeBounds() { return false; }
}
