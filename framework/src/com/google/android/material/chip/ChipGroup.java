package com.google.android.material.chip;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class ChipGroup extends android.widget.LinearLayout {
    public ChipGroup(Context c) { super(c); dexvmInit(); }
    public ChipGroup(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public ChipGroup(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() { dexvm.Host.cls(this, "chips"); }
    public void setSingleSelection(boolean b) {}
    public void setSelectionRequired(boolean b) {}
    public void check(int id) { android.view.View v = findViewById(id); if (v instanceof android.widget.CompoundButton) ((android.widget.CompoundButton) v).setChecked(true); }
    public void clearCheck() { for (int i = 0; i < getChildCount(); i++) if (getChildAt(i) instanceof android.widget.CompoundButton) ((android.widget.CompoundButton) getChildAt(i)).setChecked(false); }
    public int getCheckedChipId() { for (int i = 0; i < getChildCount(); i++) { android.view.View v = getChildAt(i); if (v instanceof android.widget.CompoundButton && ((android.widget.CompoundButton) v).isChecked()) return v.getId(); } return -1; }
    public java.util.List<Integer> getCheckedChipIds() { java.util.List<Integer> r = new java.util.ArrayList<>(); for (int i = 0; i < getChildCount(); i++) { android.view.View v = getChildAt(i); if (v instanceof android.widget.CompoundButton && ((android.widget.CompoundButton) v).isChecked()) r.add(v.getId()); } return r; }
}
