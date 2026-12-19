package com.google.android.material.switchmaterial;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class SwitchMaterial extends androidx.appcompat.widget.SwitchCompat {
    public SwitchMaterial(Context c) { super(c); dexvmInit(); }
    public SwitchMaterial(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public SwitchMaterial(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() {}
    public void setUseMaterialThemeColors(boolean b) {}
}
