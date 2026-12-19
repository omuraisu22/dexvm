package android.widget;
import android.content.Context;
import android.content.res.ColorStateList;
import android.content.res.TypedArray;
import android.graphics.drawable.ClipDrawable;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.LayerDrawable;
import android.util.AttributeSet;

/**
 * 本物と同じく、XML・スタイル（progressBarStyle など）から progressDrawable・indeterminateDrawable・max などを読む。
 * Android 本体の絵（progress_horizontal_material など）は APK に無いので、同じ形のものを GradientDrawable で作る。
 * 進み具合は本物どおり Drawable の level（0〜10000）で伝える。
 */
public class ProgressBar extends android.view.View {
    static final int MAX_LEVEL = 10000;
    // 並びは本物の styleable と同じく番号の小さい順
    static final int A_MAX = 0x01010136, A_PROGRESS = 0x01010137, A_SECONDARY = 0x01010138, A_INDET = 0x01010139,
            A_INDET_ONLY = 0x0101013a, A_INDET_DRAWABLE = 0x0101013b, A_PROGRESS_DRAWABLE = 0x0101013c, A_MIN = 0x01010539;
    private static final int[] ATTRS = { A_MAX, A_PROGRESS, A_SECONDARY, A_INDET, A_INDET_ONLY, A_INDET_DRAWABLE, A_PROGRESS_DRAWABLE, A_MIN };
    static final int ID_BACKGROUND = 0x01020000, ID_PROGRESS = 0x0102000d, ID_SECONDARY = 0x0102000f;

    private int progress, secondary, max = 100, min;
    private boolean indeterminate, onlyIndeterminate;
    private Drawable progressDrawable, indeterminateDrawable, current;
    private ColorStateList progressTint, progressBgTint, secondaryTint, indetTint;

    public ProgressBar(Context c) { this(c, null); }
    public ProgressBar(Context c, AttributeSet a) { this(c, a, 0x01010077 /* progressBarStyle */); }
    public ProgressBar(Context c, AttributeSet a, int s) { this(c, a, s, 0); }
    public ProgressBar(Context c, AttributeSet a, int s, int r) {
        super(c, a, s);
        boolean horizontal = s == 0x01010078 || s == 0x0101007b || s == 0x0101007c || this instanceof AbsSeekBar;
        TypedArray t = c.obtainStyledAttributes(a, ATTRS, s, r);
        Drawable pd = t.getDrawable(6), id = t.getDrawable(5);
        int mx = t.getInt(0, 100), mn = t.getInt(7, 0);
        int p = t.getInt(1, 0), sp = t.getInt(2, 0);
        // 本物: Widget.Material.ProgressBar は indeterminateOnly=true、横長・SeekBar は false
        onlyIndeterminate = t.getBoolean(4, !horizontal);
        boolean ind = t.getBoolean(3, false);
        t.recycle();
        if (pd == null && horizontal) pd = defaultHorizontal(c);
        if (id == null) id = horizontal ? defaultHorizontal(c) : defaultCircle(c);
        if (pd != null) setProgressDrawable(pd);
        setIndeterminateDrawable(id);
        min = mn; max = Math.max(mx, mn);
        setProgressInternal(p, false); setSecondaryProgress(sp);
        setIndeterminate(onlyIndeterminate || ind);
    }

    static int themeColor(Context c, int attr, int def) {
        try {
            TypedArray t = c.obtainStyledAttributes(new int[] { attr });
            int v = t.getColor(0, def); t.recycle(); return v;
        } catch (RuntimeException e) { return def; }
    }
    static int accent(Context c) {
        int def = themeColor(c, 0x01010435 /* colorAccent */, 0xff009688);
        return themeColor(c, 0x0101042a /* colorControlActivated */, def);
    }
    static int dp(Context c, float v) { return Math.round(v * c.getResources().getDisplayMetrics().density); }

    /** progress_horizontal_material と同じ 3 層（背景・2 つ目の進み・進み） */
    static Drawable defaultHorizontal(Context c) {
        int ac = accent(c);
        int normal = themeColor(c, 0x01010429 /* colorControlNormal */, 0x8a000000);
        GradientDrawable bg = new GradientDrawable(); bg.setColor((normal & 0x00ffffff) | 0x4c000000); bg.setSize(-1, dp(c, 4));
        GradientDrawable sec = new GradientDrawable(); sec.setColor((ac & 0x00ffffff) | 0x4c000000);
        GradientDrawable pr = new GradientDrawable(); pr.setColor(ac);
        LayerDrawable l = new LayerDrawable(new Drawable[] { bg, new ClipDrawable(sec, 3, ClipDrawable.HORIZONTAL), new ClipDrawable(pr, 3, ClipDrawable.HORIZONTAL) });
        l.setId(0, ID_BACKGROUND); l.setId(1, ID_SECONDARY); l.setId(2, ID_PROGRESS);
        return l;
    }
    /** progress_medium_material（回る輪）の代わり */
    static Drawable defaultCircle(Context c) {
        GradientDrawable g = new GradientDrawable();
        g.setShape(GradientDrawable.OVAL); g.setStroke(dp(c, 4), accent(c)); g.setSize(dp(c, 48), dp(c, 48));
        return g;
    }

    public synchronized int getProgress() { return indeterminate ? 0 : progress; }
    public synchronized void setProgress(int p) { setProgressInternal(p, false); }
    public void setProgress(int p, boolean anim) { setProgressInternal(p, false); }
    synchronized boolean setProgressInternal(int p, boolean fromUser) {
        if (indeterminate) return false;
        p = Math.max(min, Math.min(max, p));
        if (p == progress) return false;
        progress = p;
        refresh(ID_PROGRESS, p);
        onProgressRefresh(scale(p), fromUser, p);
        return true;
    }
    float scale(int p) { int r = max - min; return r > 0 ? (p - min) / (float) r : 0; }
    void refresh(int id, int p) {
        Drawable d = progressDrawable;
        int level = (int) (scale(p) * MAX_LEVEL);
        if (d instanceof LayerDrawable) {
            Drawable x = ((LayerDrawable) d).findDrawableByLayerId(id);
            if (x != null) x.setLevel(level);
            else if (id == ID_PROGRESS) d.setLevel(level);
        } else if (d != null && id == ID_PROGRESS) d.setLevel(level);
        invalidate();
    }
    void onProgressRefresh(float scale, boolean fromUser, int progress) {}
    public synchronized int getSecondaryProgress() { return indeterminate ? 0 : secondary; }
    public synchronized void setSecondaryProgress(int p) {
        if (indeterminate) return;
        p = Math.max(min, Math.min(max, p));
        if (p != secondary) { secondary = p; refresh(ID_SECONDARY, p); }
    }
    public synchronized int getMax() { return max; }
    public synchronized void setMax(int m) {
        if (m < min) m = min;
        if (m != max) { max = m; if (progress > m) progress = m; refresh(ID_PROGRESS, progress); refresh(ID_SECONDARY, secondary); }
    }
    public synchronized int getMin() { return min; }
    public synchronized void setMin(int m) {
        if (m > max) m = max;
        if (m != min) { min = m; if (progress < m) progress = m; refresh(ID_PROGRESS, progress); refresh(ID_SECONDARY, secondary); }
    }
    public final synchronized void incrementProgressBy(int d) { setProgress(progress + d); }
    public final synchronized void incrementSecondaryProgressBy(int d) { setSecondaryProgress(secondary + d); }
    public synchronized boolean isIndeterminate() { return indeterminate; }
    public synchronized void setIndeterminate(boolean b) {
        if (onlyIndeterminate && !b) return;
        indeterminate = b;
        current = b ? indeterminateDrawable : progressDrawable;
        invalidate();
    }
    public Drawable getCurrentDrawable() { return current; }
    public Drawable getProgressDrawable() { return progressDrawable; }
    public void setProgressDrawable(Drawable d) {
        if (progressDrawable == d) return;
        if (progressDrawable != null) progressDrawable.setCallback(null);
        progressDrawable = d;
        if (d != null) { d.setCallback(this); applyProgressTints(); }
        if (!indeterminate) current = d;
        refresh(ID_PROGRESS, progress); refresh(ID_SECONDARY, secondary);
    }
    public void setProgressDrawableTiled(Drawable d) { setProgressDrawable(d); }
    public Drawable getIndeterminateDrawable() { return indeterminateDrawable; }
    public void setIndeterminateDrawable(Drawable d) {
        if (indeterminateDrawable == d) return;
        if (indeterminateDrawable != null) indeterminateDrawable.setCallback(null);
        indeterminateDrawable = d;
        if (d != null) { d.setCallback(this); if (indetTint != null) d.setTintList(indetTint); }
        if (indeterminate) current = d;
        invalidate();
    }
    public void setIndeterminateDrawableTiled(Drawable d) { setIndeterminateDrawable(d); }
    private Drawable layer(int id) {
        if (progressDrawable instanceof LayerDrawable) return ((LayerDrawable) progressDrawable).findDrawableByLayerId(id);
        return id == ID_PROGRESS ? progressDrawable : null;
    }
    private void applyProgressTints() {
        Drawable x;
        if (progressTint != null && (x = layer(ID_PROGRESS)) != null) x.setTintList(progressTint);
        if (progressBgTint != null && (x = layer(ID_BACKGROUND)) != null) x.setTintList(progressBgTint);
        if (secondaryTint != null && (x = layer(ID_SECONDARY)) != null) x.setTintList(secondaryTint);
    }
    public void setProgressTintList(ColorStateList c) { progressTint = c; applyProgressTints(); }
    public ColorStateList getProgressTintList() { return progressTint; }
    public void setProgressBackgroundTintList(ColorStateList c) { progressBgTint = c; applyProgressTints(); }
    public ColorStateList getProgressBackgroundTintList() { return progressBgTint; }
    public void setSecondaryProgressTintList(ColorStateList c) { secondaryTint = c; applyProgressTints(); }
    public ColorStateList getSecondaryProgressTintList() { return secondaryTint; }
    public void setIndeterminateTintList(ColorStateList c) { indetTint = c; if (indeterminateDrawable != null && c != null) indeterminateDrawable.setTintList(c); }
    public ColorStateList getIndeterminateTintList() { return indetTint; }
    public void setInterpolator(android.view.animation.Interpolator i) {}
    public void setInterpolator(Context c, int resID) {}
    public android.view.animation.Interpolator getInterpolator() { return null; }
    public boolean isAnimating() { return indeterminate && getVisibility() == VISIBLE; }
    public CharSequence getAccessibilityClassName() { return ProgressBar.class.getName(); }
}
