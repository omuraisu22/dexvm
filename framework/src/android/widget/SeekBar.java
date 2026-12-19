package android.widget;
import android.content.Context;
import android.util.AttributeSet;
public class SeekBar extends AbsSeekBar {
    public interface OnSeekBarChangeListener {
        void onProgressChanged(SeekBar s, int p, boolean fromUser);
        void onStartTrackingTouch(SeekBar s);
        void onStopTrackingTouch(SeekBar s);
    }
    private OnSeekBarChangeListener l;
    public SeekBar(Context c) { this(c, null); }
    public SeekBar(Context c, AttributeSet a) { this(c, a, 0x0101007b /* seekBarStyle */); }
    public SeekBar(Context c, AttributeSet a, int s) { this(c, a, s, 0); }
    public SeekBar(Context c, AttributeSet a, int s, int r) { super(c, a, s, r); }
    public void setOnSeekBarChangeListener(OnSeekBarChangeListener x) { l = x; }
    @Override void onProgressRefresh(float scale, boolean fromUser, int p) { if (l != null) l.onProgressChanged(this, p, fromUser); }
    public CharSequence getAccessibilityClassName() { return SeekBar.class.getName(); }
}
