package android.view.animation;

public class Transformation {
    public static final int TYPE_IDENTITY = 0, TYPE_ALPHA = 1, TYPE_MATRIX = 2, TYPE_BOTH = 3;
    private float alpha = 1;
    private final android.graphics.Matrix matrix = new android.graphics.Matrix();
    public Transformation() {}
    public void clear() { alpha = 1; matrix.reset(); }
    public float getAlpha() { return alpha; }
    public void setAlpha(float a) { alpha = a; }
    public android.graphics.Matrix getMatrix() { return matrix; }
    public void set(Transformation t) { alpha = t.alpha; }
    public void compose(Transformation t) { alpha *= t.alpha; }
    public int getTransformationType() { return TYPE_BOTH; }
}
