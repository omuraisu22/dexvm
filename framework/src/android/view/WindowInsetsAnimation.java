package android.view;
public final class WindowInsetsAnimation {
    private final int type; private float fraction, alpha = 1; private final long dur;
    public WindowInsetsAnimation(int t, android.view.animation.Interpolator i, long d) { type = t; dur = d; }
    public int getTypeMask() { return type; } public float getFraction() { return fraction; } public float getInterpolatedFraction() { return fraction; }
    public void setFraction(float f) { fraction = f; } public long getDurationMillis() { return dur; } public float getAlpha() { return alpha; } public void setAlpha(float a) { alpha = a; }
    public android.view.animation.Interpolator getInterpolator() { return null; }
    public static final class Bounds {
        private final android.graphics.Insets lo, hi;
        public Bounds(android.graphics.Insets l, android.graphics.Insets h) { lo = l; hi = h; }
        public android.graphics.Insets getLowerBound() { return lo; } public android.graphics.Insets getUpperBound() { return hi; }
        public Bounds inset(android.graphics.Insets i) { return this; }
    }
    public abstract static class Callback {
        public static final int DISPATCH_MODE_STOP = 0, DISPATCH_MODE_CONTINUE_ON_SUBTREE = 1;
        private final int mode;
        public Callback(int m) { mode = m; }
        public final int getDispatchMode() { return mode; }
        public void onPrepare(WindowInsetsAnimation a) {}
        public Bounds onStart(WindowInsetsAnimation a, Bounds b) { return b; }
        public abstract WindowInsets onProgress(WindowInsets i, java.util.List<WindowInsetsAnimation> r);
        public void onEnd(WindowInsetsAnimation a) {}
    }
}
