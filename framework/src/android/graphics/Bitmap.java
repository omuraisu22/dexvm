package android.graphics;

/** 書き方合わせ用（実行時は Swift の Bitmap）。enum だけ使う */
public class Bitmap {
    public enum Config { ALPHA_8, RGB_565, ARGB_4444, ARGB_8888, RGBA_F16, HARDWARE, RGBA_1010102 }
    public enum CompressFormat { JPEG, PNG, WEBP, WEBP_LOSSY, WEBP_LOSSLESS }
    public String dexvmSpec() { return null; }
    public int getWidth() { return 0; }
    public int getHeight() { return 0; }
    public static Bitmap createScaledBitmap(Bitmap b, int w, int h, boolean filter) { return b; }
}
