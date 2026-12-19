package android.view;
public interface WindowInsetsController {
    int APPEARANCE_LIGHT_STATUS_BARS = 8, APPEARANCE_LIGHT_NAVIGATION_BARS = 16, BEHAVIOR_DEFAULT = 1, BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE = 2, BEHAVIOR_SHOW_BARS_BY_SWIPE = 1, BEHAVIOR_SHOW_BARS_BY_TOUCH = 0;
    void show(int types); void hide(int types);
    void setSystemBarsAppearance(int a, int mask); int getSystemBarsAppearance();
    void setSystemBarsBehavior(int b); int getSystemBarsBehavior();
    interface OnControllableInsetsChangedListener { void onControllableInsetsChanged(WindowInsetsController c, int types); }
}
