package android.view.animation;

import android.content.Context;

/** DexVM 版。XML の動きは読まず、すぐ終わる動きを返す */
public class AnimationUtils {
    public AnimationUtils() {}
    public static long currentAnimationTimeMillis() { return android.os.SystemClock.uptimeMillis(); }
    public static Animation loadAnimation(Context c, int id) { return new AlphaAnimation(1, 1); }
    public static Interpolator loadInterpolator(Context c, int id) {
        switch (id) {
            case 0x010a0004: return new LinearInterpolator();
            case 0x010a0005: return new AccelerateInterpolator();
            case 0x010a0006: return new DecelerateInterpolator();
            default: return new PathInterpolator(0.4f, 0f, 0.2f, 1f);
        }
    }
    public static LayoutAnimationController loadLayoutAnimation(Context c, int id) { return new LayoutAnimationController(new AlphaAnimation(1, 1)); }
}
