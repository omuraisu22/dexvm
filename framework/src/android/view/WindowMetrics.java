package android.view;
public final class WindowMetrics {
    public WindowMetrics() {}
    public android.graphics.Rect getBounds() { android.util.DisplayMetrics m = dexvm.Host.displayMetrics(); return new android.graphics.Rect(0, 0, m.widthPixels, m.heightPixels); }
    public WindowInsets getWindowInsets() { return WindowInsets.CONSUMED; }
    public float getDensity() { return 2f; }
}
