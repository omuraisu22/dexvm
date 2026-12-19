package com.google.android.material.chip;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class Chip extends androidx.appcompat.widget.AppCompatCheckBox {
    public Chip(Context c) { super(c); dexvmInit(); }
    public Chip(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public Chip(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() { dexvm.Host.cls(this, "chip"); }
    public void setCheckable(boolean b) {}
    public void setChipIcon(android.graphics.drawable.Drawable d) {}
    public void setChipIconResource(int id) {}
    public void setCloseIconVisible(boolean b) {}
    public void setOnCloseIconClickListener(android.view.View.OnClickListener l) {}
    public void setChipBackgroundColorResource(int id) {}
}
