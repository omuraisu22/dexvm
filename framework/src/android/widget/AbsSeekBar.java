package android.widget;
import android.content.Context;
import android.content.res.ColorStateList;
import android.content.res.TypedArray;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.util.AttributeSet;

/** 本物と同じく thumb・thumbOffset・splitTrack を XML・スタイルから読む。無ければ丸い thumb（seekbar_thumb_material と同じ大きさ） */
public abstract class AbsSeekBar extends ProgressBar {
    private static final int[] ATTRS = { 0x01010142 /* thumb */, 0x01010143 /* thumbOffset */, 0x0101044c /* splitTrack */ };
    private Drawable thumb, tickMark;
    private int thumbOffset, keyInc = 1;
    private boolean splitTrack;
    private ColorStateList thumbTint;
    boolean isUserSeekable = true;

    public AbsSeekBar(Context c) { this(c, null); }
    public AbsSeekBar(Context c, AttributeSet a) { this(c, a, 0x0101007b /* seekBarStyle */); }
    public AbsSeekBar(Context c, AttributeSet a, int s) { this(c, a, s, 0); }
    public AbsSeekBar(Context c, AttributeSet a, int s, int r) {
        super(c, a, s, r);
        TypedArray t = c.obtainStyledAttributes(a, ATTRS, s, r);
        Drawable th = t.getDrawable(0);
        if (th == null) {
            GradientDrawable g = new GradientDrawable();
            g.setShape(GradientDrawable.OVAL); g.setColor(accent(c)); g.setSize(dp(c, 20), dp(c, 20));
            th = g;
        }
        setThumb(th);
        thumbOffset = t.getDimensionPixelOffset(1, th.getIntrinsicWidth() / 2);
        splitTrack = t.getBoolean(2, false);
        t.recycle();
    }
    public void setThumb(Drawable d) {
        if (thumb == d) return;
        if (thumb != null) thumb.setCallback(null);
        thumb = d;
        if (d != null) { d.setCallback(this); if (thumbTint != null) d.setTintList(thumbTint); thumbOffset = d.getIntrinsicWidth() / 2; }
        invalidate();
    }
    public Drawable getThumb() { return thumb; }
    public void setThumbOffset(int o) { thumbOffset = o; invalidate(); }
    public int getThumbOffset() { return thumbOffset; }
    public void setThumbTintList(ColorStateList c) { thumbTint = c; if (thumb != null && c != null) thumb.setTintList(c); }
    public ColorStateList getThumbTintList() { return thumbTint; }
    public void setTickMark(Drawable d) { tickMark = d; invalidate(); }
    public Drawable getTickMark() { return tickMark; }
    public void setKeyProgressIncrement(int i) { keyInc = i < 0 ? -i : i; }
    public int getKeyProgressIncrement() { return keyInc; }
    public void setSplitTrack(boolean b) { splitTrack = b; invalidate(); }
    public boolean getSplitTrack() { return splitTrack; }
    @Override public synchronized void setMax(int m) {
        super.setMax(m);
        int range = getMax() - getMin();
        if (keyInc == 0 || range / keyInc > 20) setKeyProgressIncrement(Math.max(1, Math.round(range / 20f)));
    }
    public CharSequence getAccessibilityClassName() { return AbsSeekBar.class.getName(); }
}
