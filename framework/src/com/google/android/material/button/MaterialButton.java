package com.google.android.material.button;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class MaterialButton extends androidx.appcompat.widget.AppCompatButton {
    public MaterialButton(Context c) { super(c); dexvmInit(); }
    public MaterialButton(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public MaterialButton(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() { dexvm.Host.cls(this, "mbtn"); }
    private boolean checkable, checked;
    public void setIcon(android.graphics.drawable.Drawable d) {}
    public void setIconResource(int id) {}
    public void setIconTint(android.content.res.ColorStateList c) {}
    public void setIconGravity(int g) {}
    public void setIconPadding(int p) {}
    public void setIconSize(int s) {}
    public void setCornerRadius(int r) {}
    public void setCornerRadiusResource(int id) {}
    public void setStrokeColor(android.content.res.ColorStateList c) {}
    public void setStrokeWidth(int w) {}
    public void setRippleColor(android.content.res.ColorStateList c) {}
    public void setBackgroundTintList(android.content.res.ColorStateList c) {}
    public void setCheckable(boolean b) { checkable = b; }
    public boolean isCheckable() { return checkable; }
    public void setChecked(boolean b) { checked = b; }
    public boolean isChecked() { return checked; }
    public void toggle() { checked = !checked; }
}
