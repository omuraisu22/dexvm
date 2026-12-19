package androidx.cardview.widget;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版（見た目はページの CSS） */
public class CardView extends android.widget.FrameLayout {
    public CardView(Context c) { super(c); dexvmInit(); }
    public CardView(Context c, AttributeSet a) { super(c, a); dexvmInit(); }
    public CardView(Context c, AttributeSet a, int s) { super(c, a); dexvmInit(); }
    private void dexvmInit() { dexvm.Host.cls(this, "card"); }
    public void setCardBackgroundColor(int c) { setBackgroundColor(c); }
    public void setCardBackgroundColor(android.content.res.ColorStateList c) { if (c != null) setBackgroundColor(c.getDefaultColor()); }
    public void setRadius(float r) {}
    public float getRadius() { return 8; }
    public void setCardElevation(float e) {}
    public float getCardElevation() { return 2; }
    public void setMaxCardElevation(float e) {}
    public void setUseCompatPadding(boolean b) {}
    public void setPreventCornerOverlap(boolean b) {}
    public void setContentPadding(int l, int t, int r, int b) { setPadding(l, t, r, b); }
}
