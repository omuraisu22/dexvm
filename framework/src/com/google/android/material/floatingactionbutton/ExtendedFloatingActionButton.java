package com.google.android.material.floatingactionbutton;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class ExtendedFloatingActionButton extends com.google.android.material.button.MaterialButton {
    public ExtendedFloatingActionButton(Context c) { super(c); dexvmInit(); }
    public ExtendedFloatingActionButton(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public ExtendedFloatingActionButton(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() { dexvm.Host.cls(this, "fab"); }
    public void show() { setVisibility(VISIBLE); }
    public void hide() { setVisibility(GONE); }
    public void extend() {}
    public void shrink() {}
    public boolean isExtended() { return true; }
}
