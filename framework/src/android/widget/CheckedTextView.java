package android.widget;
import android.content.Context;
import android.util.AttributeSet;
public class CheckedTextView extends TextView implements Checkable {
    private boolean checked;
    public CheckedTextView(Context c) { super(c); }
    public CheckedTextView(Context c, AttributeSet a) { super(c, a); }
    public CheckedTextView(Context c, AttributeSet a, int s) { super(c, a, s); }
    public void setChecked(boolean b) { checked = b; }
    public boolean isChecked() { return checked; }
    public void toggle() { setChecked(!checked); }
    public void setCheckMarkDrawable(int r) {}
    public void setCheckMarkDrawable(android.graphics.drawable.Drawable d) {}
    public android.graphics.drawable.Drawable getCheckMarkDrawable() { return null; }
    public void setCheckMarkTintList(android.content.res.ColorStateList c) {}
}
