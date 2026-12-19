package com.google.android.material.appbar;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class MaterialToolbar extends androidx.appcompat.widget.Toolbar {
    public MaterialToolbar(Context c) { super(c); dexvmInit(); }
    public MaterialToolbar(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public MaterialToolbar(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() {}
    public void setNavigationIconTint(int c) {}
    public void setTitleCentered(boolean b) {}
}
