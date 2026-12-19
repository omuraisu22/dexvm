package com.google.android.material.materialswitch;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class MaterialSwitch extends androidx.appcompat.widget.SwitchCompat {
    public MaterialSwitch(Context c) { super(c); dexvmInit(); }
    public MaterialSwitch(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public MaterialSwitch(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() {}
}
