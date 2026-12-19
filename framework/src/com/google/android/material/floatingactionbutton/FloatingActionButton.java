package com.google.android.material.floatingactionbutton;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class FloatingActionButton extends android.widget.ImageButton {
    public FloatingActionButton(Context c) { super(c); dexvmInit(); }
    public FloatingActionButton(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public FloatingActionButton(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() { dexvm.Host.cls(this, "fab"); }
    public void show() { setVisibility(VISIBLE); }
    public void hide() { setVisibility(GONE); }
    public boolean isOrWillBeShown() { return getVisibility() == VISIBLE; }
    public boolean isOrWillBeHidden() { return getVisibility() != VISIBLE; }
    public void setSize(int s) {}
    public void setCustomSize(int s) {}
    public void setCompatElevation(float e) {}
    public void setBackgroundTintList(android.content.res.ColorStateList c) {}
    public void setRippleColor(int c) {}
    public void setImageTintList(android.content.res.ColorStateList c) {}
}
