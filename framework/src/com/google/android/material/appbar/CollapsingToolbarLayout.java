package com.google.android.material.appbar;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class CollapsingToolbarLayout extends android.widget.FrameLayout {
    public CollapsingToolbarLayout(Context c) { super(c); dexvmInit(); }
    public CollapsingToolbarLayout(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public CollapsingToolbarLayout(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() {}
    public void setTitle(CharSequence t) {}
    public void setTitleEnabled(boolean b) {}
}
