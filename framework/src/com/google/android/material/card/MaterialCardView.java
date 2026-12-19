package com.google.android.material.card;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class MaterialCardView extends androidx.cardview.widget.CardView {
    public MaterialCardView(Context c) { super(c); dexvmInit(); }
    public MaterialCardView(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public MaterialCardView(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() {}
    private boolean checkable, checked;
    public void setStrokeColor(int c) {}
    public void setStrokeColor(android.content.res.ColorStateList c) {}
    public void setStrokeWidth(int w) {}
    public void setCheckable(boolean b) { checkable = b; }
    public boolean isCheckable() { return checkable; }
    public void setChecked(boolean b) { checked = b; }
    public boolean isChecked() { return checked; }
    public void toggle() { checked = !checked; }
    public void setRippleColor(android.content.res.ColorStateList c) {}
}
