package android.app;

/** 題名の帯。DexVM ではページ上の帯を変える */
public class ActionBar {
    public static final int DISPLAY_HOME_AS_UP = 4, DISPLAY_SHOW_TITLE = 8, DISPLAY_SHOW_HOME = 2, DISPLAY_USE_LOGO = 1, DISPLAY_SHOW_CUSTOM = 16;
    private final Object act;
    private boolean showing = true;
    private CharSequence title, subtitle;
    private int options = DISPLAY_SHOW_TITLE;
    public ActionBar(Object activity) { act = activity; }
    /** 帯の中に置く部品の決まり（Toolbar.LayoutParams の親） */
    public static class LayoutParams extends android.view.ViewGroup.MarginLayoutParams {
        public int gravity = 0;
        public LayoutParams(android.content.Context c, android.util.AttributeSet a) { super(c, a); }
        public LayoutParams(int w, int h) { super(w, h); gravity = 0x800013; }
        public LayoutParams(int w, int h, int g) { super(w, h); gravity = g; }
        public LayoutParams(int g) { this(-2, -1, g); }
        public LayoutParams(LayoutParams o) { super(o); gravity = o.gravity; }
        public LayoutParams(android.view.ViewGroup.LayoutParams o) { super(o); }
    }
    public Object dexvmActivity() { return act; }
    public void setTitle(CharSequence t) { title = t; dexvm.Host.bar(act, 0, t == null ? "" : t.toString()); }
    public void setTitle(int id) { setTitle(((android.content.Context) act).getString(id)); }
    public CharSequence getTitle() { return title; }
    public void setSubtitle(CharSequence t) { subtitle = t; dexvm.Host.bar(act, 3, t == null ? "" : t.toString()); }
    public void setSubtitle(int id) { setSubtitle(((android.content.Context) act).getString(id)); }
    public CharSequence getSubtitle() { return subtitle; }
    public void setDisplayHomeAsUpEnabled(boolean b) { setDisplayOptions(b ? DISPLAY_HOME_AS_UP : 0, DISPLAY_HOME_AS_UP); }
    public void setHomeButtonEnabled(boolean b) {}
    public void setDisplayShowHomeEnabled(boolean b) {}
    public void setDisplayShowTitleEnabled(boolean b) { dexvm.Host.bar(act, 0, b ? (title == null ? "\u0000" : title.toString()) : ""); }
    public void setDisplayUseLogoEnabled(boolean b) {}
    public void setDisplayShowCustomEnabled(boolean b) {}
    public void setDisplayOptions(int o) { setDisplayOptions(o, -1); }
    public void setDisplayOptions(int o, int mask) {
        options = (options & ~mask) | (o & mask);
        dexvm.Host.bar(act, 1, (options & DISPLAY_HOME_AS_UP) != 0 ? "1" : "0");
    }
    public int getDisplayOptions() { return options; }
    public void setHomeAsUpIndicator(int id) {}
    public void setHomeAsUpIndicator(android.graphics.drawable.Drawable d) {}
    public void setIcon(int id) {}
    public void setLogo(int id) {}
    public void setElevation(float e) {}
    public void setBackgroundDrawable(android.graphics.drawable.Drawable d) {}
    public void setCustomView(android.view.View v) {}
    public void show() { showing = true; dexvm.Host.bar(act, 2, "1"); }
    public void hide() { showing = false; dexvm.Host.bar(act, 2, "0"); }
    public boolean isShowing() { return showing; }
    public int getHeight() { return showing ? 112 : 0; }
}
