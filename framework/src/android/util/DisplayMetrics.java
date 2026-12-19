package android.util;

/** 画面の大きさと細かさ。DexVM では 1dp = 2px（xhdpi） */
public class DisplayMetrics {
    public static final int DENSITY_DEFAULT = 160;
    public static final int DENSITY_XHIGH = 320;
    public static final int DENSITY_DEVICE_STABLE = 320;
    public int widthPixels = 1080, heightPixels = 1920;
    public float density = 2f, scaledDensity = 2f, xdpi = 320f, ydpi = 320f;
    public int densityDpi = 320;
    public DisplayMetrics() {}
    public void setTo(DisplayMetrics o) {
        widthPixels = o.widthPixels; heightPixels = o.heightPixels; density = o.density; scaledDensity = o.scaledDensity;
        xdpi = o.xdpi; ydpi = o.ydpi; densityDpi = o.densityDpi;
    }
    public void setToDefaults() { density = 2f; scaledDensity = 2f; densityDpi = 320; }
}
