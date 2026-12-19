package com.google.android.material.textfield;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class TextInputEditText extends androidx.appcompat.widget.AppCompatEditText {
    public TextInputEditText(Context c) { super(c); dexvmInit(); }
    public TextInputEditText(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public TextInputEditText(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() {}
}
