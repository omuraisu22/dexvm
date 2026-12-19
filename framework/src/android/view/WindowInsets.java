package android.view;
import android.graphics.Insets;
/** DexVM 版。画面のふち（ステータスバーなど）は無いので、すべて 0 */
public final class WindowInsets {
    public static final WindowInsets CONSUMED = new WindowInsets();
    private final Insets[] typed = new Insets[10];
    private boolean consumed;
    public WindowInsets() { for (int i = 0; i < typed.length; i++) typed[i] = Insets.NONE; }
    public WindowInsets(WindowInsets o) { this(); if (o != null) { System.arraycopy(o.typed, 0, typed, 0, typed.length); consumed = o.consumed; } }
    private static int idx(int mask) { return Integer.numberOfTrailingZeros(mask) % 10; }
    public Insets getInsets(int types) { Insets r = Insets.NONE; for (int i = 0; i < 10; i++) if ((types & (1 << i)) != 0) r = Insets.max(r, typed[i]); return r; }
    public Insets getInsetsIgnoringVisibility(int types) { return getInsets(types); }
    public boolean isVisible(int types) { return true; }
    public int getSystemWindowInsetLeft() { return getInsets(Type.systemBars()).left; }
    public int getSystemWindowInsetTop() { return getInsets(Type.systemBars()).top; }
    public int getSystemWindowInsetRight() { return getInsets(Type.systemBars()).right; }
    public int getSystemWindowInsetBottom() { return getInsets(Type.systemBars()).bottom; }
    public Insets getSystemWindowInsets() { return getInsets(Type.systemBars()); }
    public int getStableInsetLeft() { return 0; } public int getStableInsetTop() { return 0; } public int getStableInsetRight() { return 0; } public int getStableInsetBottom() { return 0; }
    public Insets getStableInsets() { return Insets.NONE; }
    public Insets getSystemGestureInsets() { return Insets.NONE; }
    public Insets getMandatorySystemGestureInsets() { return Insets.NONE; }
    public Insets getTappableElementInsets() { return Insets.NONE; }
    public boolean hasSystemWindowInsets() { return !getSystemWindowInsets().equals(Insets.NONE); }
    public boolean hasInsets() { return hasSystemWindowInsets(); }
    public boolean hasStableInsets() { return false; }
    public boolean isConsumed() { return consumed; }
    public boolean isRound() { return false; }
    public DisplayCutout getDisplayCutout() { return null; }
    public RoundedCorner getRoundedCorner(int p) { return null; }
    public WindowInsets consumeSystemWindowInsets() { WindowInsets w = new WindowInsets(this); w.consumed = true; return w; }
    public WindowInsets consumeStableInsets() { return this; }
    public WindowInsets consumeDisplayCutout() { return this; }
    public WindowInsets replaceSystemWindowInsets(int l, int t, int r, int b) { WindowInsets w = new WindowInsets(this); w.typed[0] = Insets.of(l, t, r, b); return w; }
    public WindowInsets replaceSystemWindowInsets(android.graphics.Rect r) { return replaceSystemWindowInsets(r.left, r.top, r.right, r.bottom); }
    public WindowInsets inset(int l, int t, int r, int b) { return this; }
    public WindowInsets inset(Insets i) { return this; }
    public boolean equals(Object o) { return o instanceof WindowInsets; }
    public int hashCode() { return 0; }
    public static final class Builder {
        private final WindowInsets w;
        public Builder() { w = new WindowInsets(); }
        public Builder(WindowInsets i) { w = new WindowInsets(i); }
        public Builder setInsets(int types, Insets i) { for (int k = 0; k < 10; k++) if ((types & (1 << k)) != 0) w.typed[k] = i; return this; }
        public Builder setInsetsIgnoringVisibility(int types, Insets i) { return this; }
        public Builder setVisible(int types, boolean v) { return this; }
        public Builder setSystemWindowInsets(Insets i) { w.typed[0] = i; return this; }
        public Builder setSystemGestureInsets(Insets i) { return this; }
        public Builder setMandatorySystemGestureInsets(Insets i) { return this; }
        public Builder setTappableElementInsets(Insets i) { return this; }
        public Builder setStableInsets(Insets i) { return this; }
        public Builder setDisplayCutout(DisplayCutout c) { return this; }
        public Builder setRoundedCorner(int p, RoundedCorner c) { return this; }
        public WindowInsets build() { return new WindowInsets(w); }
    }
    public static final class Type {
        public static int statusBars() { return 1; } public static int navigationBars() { return 2; } public static int captionBar() { return 4; }
        public static int ime() { return 8; } public static int systemGestures() { return 16; } public static int mandatorySystemGestures() { return 32; }
        public static int tappableElement() { return 64; } public static int displayCutout() { return 128; } public static int systemOverlays() { return 256; }
        public static int systemBars() { return 7; } public static int all() { return 0x1ff; }
    }
    public static final class Side { public static final int LEFT = 1, TOP = 2, RIGHT = 4, BOTTOM = 8; public static int all() { return 15; } }
}
