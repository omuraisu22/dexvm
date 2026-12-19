package android.animation;

import android.content.Context;

/** DexVM 版。XML の動きは読まず、何もしない動きを返す */
public class AnimatorInflater {
    public AnimatorInflater() {}
    public static Animator loadAnimator(Context c, int id) { return new AnimatorSet(); }
    public static StateListAnimator loadStateListAnimator(Context c, int id) { return new StateListAnimator(); }
}
