package android.view;
import android.graphics.Point;
import android.util.DisplayMetrics;
public class Display {
    public static final int DEFAULT_DISPLAY = 0, STATE_ON = 2;
    public Display() {}
    private DisplayMetrics dm() { return dexvm.Host.displayMetrics(); }
    public int getDisplayId() { return 0; }
    public String getName() { return "DexVM"; }
    public void getMetrics(DisplayMetrics m) { m.setTo(dm()); }
    public void getRealMetrics(DisplayMetrics m) { m.setTo(dm()); }
    public void getSize(Point p) { DisplayMetrics m = dm(); p.set(m.widthPixels, m.heightPixels); }
    public void getRealSize(Point p) { getSize(p); }
    public void getRectSize(android.graphics.Rect r) { DisplayMetrics m = dm(); r.set(0, 0, m.widthPixels, m.heightPixels); }
    public void getCurrentSizeRange(Point small, Point large) {
        DisplayMetrics m = dm(); int a = Math.min(m.widthPixels, m.heightPixels), b = Math.max(m.widthPixels, m.heightPixels);
        small.set(a, a); large.set(b, b);
    }
    public int getPixelFormat() { return 1; }   // PixelFormat.RGBA_8888
    public int getWidth() { return dm().widthPixels; }
    public int getHeight() { return dm().heightPixels; }
    public int getRotation() { return 0; }
    public int getOrientation() { return 0; }
    public float getRefreshRate() { return 60f; }
    public int getState() { return STATE_ON; }
    public boolean isValid() { return true; }
    public Mode getMode() { return new Mode(); }
    public Mode[] getSupportedModes() { return new Mode[] { new Mode() }; }
    public float[] getSupportedRefreshRates() { return new float[] { 60f }; }
    public HdrCapabilities getHdrCapabilities() { return new HdrCapabilities(); }
    public boolean isHdr() { return false; }
    public int getFlags() { return 0; }
    public DisplayCutout getCutout() { return null; }
    public static final class Mode {
        public int getModeId() { return 1; }
        public int getPhysicalWidth() { return dexvm.Host.displayMetrics().widthPixels; }
        public int getPhysicalHeight() { return dexvm.Host.displayMetrics().heightPixels; }
        public float getRefreshRate() { return 60f; }
        public float[] getAlternativeRefreshRates() { return new float[0]; }
    }
    public static final class HdrCapabilities {
        public static final int HDR_TYPE_DOLBY_VISION = 1, HDR_TYPE_HDR10 = 2, HDR_TYPE_HLG = 3, HDR_TYPE_HDR10_PLUS = 4;
        public int[] getSupportedHdrTypes() { return new int[0]; }
        public float getDesiredMaxLuminance() { return 500; }
        public float getDesiredMaxAverageLuminance() { return 500; }
        public float getDesiredMinLuminance() { return 0; }
    }
}
