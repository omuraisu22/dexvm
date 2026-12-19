package com.google.android.material.appbar;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class AppBarLayout extends android.widget.LinearLayout {
    public AppBarLayout(Context c) { super(c); dexvmInit(); }
    public AppBarLayout(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public AppBarLayout(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() { setOrientation(VERTICAL); }
    public void setExpanded(boolean b) {}
    public void setExpanded(boolean b, boolean anim) {}
    public void setLiftOnScroll(boolean b) {}
    public void setLifted(boolean b) {}
}
