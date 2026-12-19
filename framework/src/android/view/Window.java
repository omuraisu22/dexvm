package android.view;

import android.content.Context;
import android.widget.FrameLayout;

/**
 * 窓。DexVM 版。
 * 窓の一番上の部品（decor）は FrameLayout で、その中に android.R.id.content の FrameLayout がある（本物と同じ形）。
 * setContentView で、decor を Activity の画面にする（AppCompat の本物の setContentView がこれを使う）
 */
public class Window {
    public static final int FEATURE_OPTIONS_PANEL = 0, FEATURE_NO_TITLE = 1, FEATURE_PROGRESS = 2, FEATURE_LEFT_ICON = 3, FEATURE_RIGHT_ICON = 4,
        FEATURE_INDETERMINATE_PROGRESS = 5, FEATURE_CONTEXT_MENU = 6, FEATURE_CUSTOM_TITLE = 7, FEATURE_ACTION_BAR = 8,
        FEATURE_ACTION_BAR_OVERLAY = 9, FEATURE_ACTION_MODE_OVERLAY = 10, FEATURE_SWIPE_TO_DISMISS = 11, FEATURE_CONTENT_TRANSITIONS = 12,
        FEATURE_ACTIVITY_TRANSITIONS = 13;
    public static final int ID_ANDROID_CONTENT = 0x01020002;
    public static final int DECOR_CAPTION_SHADE_AUTO = 0;
    private final Context ctx;
    private FrameLayout decor, content;
    private final WindowManager.LayoutParams attrs = new WindowManager.LayoutParams();
    private Callback callback;
    private int features;
    private int statusColor = 0xff000000, navColor = 0xff000000;
    public Window() { this(null); }
    public Window(Context c) { ctx = c; }
    private void ensureDecor() {
        if (decor != null) return;
        decor = new FrameLayout(ctx);
        content = new FrameLayout(ctx);
        content.setId(ID_ANDROID_CONTENT);
        decor.addView(content, new FrameLayout.LayoutParams(-1, -1));
    }
    public View getDecorView() { ensureDecor(); return decor; }
    public View peekDecorView() { return decor; }
    public <T extends View> T findViewById(int id) { ensureDecor(); return decor.findViewById(id); }
    public final <T extends View> T requireViewById(int id) {
        T v = findViewById(id);
        if (v == null) throw new IllegalArgumentException("ID does not reference a View inside this Window");
        return v;
    }
    public void setContentView(View v) { setContentView(v, new ViewGroup.LayoutParams(-1, -1)); }
    public void setContentView(View v, ViewGroup.LayoutParams lp) {
        ensureDecor();
        // AppCompat は自分の部品（subDecor）ごと渡してくる。content の中身を取りかえる
        ViewGroup into = content;
        if (content.getParent() == null || content.getId() != ID_ANDROID_CONTENT) into = decor;
        into.removeAllViews();
        into.addView(v, lp);
        dexvm.Host.setRoot(ctx, decor);
        if (callback != null) callback.onContentChanged();
    }
    public void setContentView(int layout) {
        ensureDecor();
        content.removeAllViews();
        LayoutInflater.from(ctx).inflate(layout, content, true);
        dexvm.Host.setRoot(ctx, decor);
        if (callback != null) callback.onContentChanged();
    }
    public void addContentView(View v, ViewGroup.LayoutParams lp) { ensureDecor(); content.addView(v, lp); }
    public View getCurrentFocus() { return null; }
    public LayoutInflater getLayoutInflater() { return LayoutInflater.from(ctx); }
    public Context getContext() { return ctx; }
    public WindowManager.LayoutParams getAttributes() { return attrs; }
    public void setAttributes(WindowManager.LayoutParams a) { if (a != null && a != attrs) attrs.copyFrom(a); }
    public void setLayout(int w, int h) {}
    public void setGravity(int g) {}
    public void setType(int t) {}
    public void setFormat(int f) {}
    public void setWindowAnimations(int a) {}
    public void setBackgroundDrawable(android.graphics.drawable.Drawable d) {}
    public void setBackgroundDrawableResource(int id) {}
    public void setSoftInputMode(int m) {}
    public void addFlags(int f) { attrs.flags |= f; }
    public void clearFlags(int f) { attrs.flags &= ~f; }
    public void setFlags(int f, int m) { attrs.flags = (attrs.flags & ~m) | (f & m); }
    public void setStatusBarColor(int c) { statusColor = c; }
    public void setNavigationBarColor(int c) { navColor = c; }
    public int getStatusBarColor() { return statusColor; }
    public int getNavigationBarColor() { return navColor; }
    public void setNavigationBarDividerColor(int c) {}
    public void setStatusBarContrastEnforced(boolean b) {}
    public void setNavigationBarContrastEnforced(boolean b) {}
    public void setDecorFitsSystemWindows(boolean b) {}
    public WindowInsetsController getInsetsController() { return null; }
    public void setDimAmount(float a) {}
    public boolean requestFeature(int f) { features |= 1 << f; return true; }
    public boolean hasFeature(int f) { return (features & (1 << f)) != 0; }
    public final int getFeatures() { return features; }
    public void setTitle(CharSequence t) {}
    public void setTitleColor(int c) {}
    public void setCallback(Callback c) { callback = c; }
    public final Callback getCallback() {
        if (callback == null && ctx instanceof android.app.Activity) callback = new dexvm.ActivityCallback((android.app.Activity) ctx);
        return callback;
    }
    public boolean isFloating() { return false; }
    public boolean isActive() { return true; }
    public void makeActive() {}
    public void invalidatePanelMenu(int f) {}
    public void closePanel(int f) {}
    public void closeAllPanels() {}
    public void openPanel(int f, KeyEvent e) {}
    public boolean performPanelShortcut(int f, int k, KeyEvent e, int fl) { return false; }
    public boolean performContextMenuIdentifierAction(int id, int fl) { return false; }
    public void setElevation(float e) {}
    public void setClipToOutline(boolean b) {}
    public void setSustainedPerformanceMode(boolean b) {}
    public void setAllowEnterTransitionOverlap(boolean b) {}
    public void setAllowReturnTransitionOverlap(boolean b) {}
    public void setSharedElementsUseOverlay(boolean b) {}
    public void setUiOptions(int o) {}
    public void setLocalFocus(boolean a, boolean b) {}
    public void takeKeyEvents(boolean b) {}
    public boolean isShortcutKey(int k, KeyEvent e) { return false; }
    public WindowManager getWindowManager() { return ctx == null ? null : (WindowManager) ctx.getSystemService("window"); }
    public void setWindowManager(WindowManager wm, android.os.IBinder t, String n) {}
    public void setColorMode(int m) {}
    public int getColorMode() { return 0; }
    public void setHideOverlayWindows(boolean b) {}
    public void setDecorCaptionShade(int s) {}
    public void setResizingCaptionDrawable(android.graphics.drawable.Drawable d) {}
    public void setRestrictedCaptionAreaListener(Object l) {}
    public void setPreferMinimalPostProcessing(boolean b) {}
    public void injectInputEvent(InputEvent e) {}
    public android.transition.TransitionManager getTransitionManager() { return null; }
    public void setFeatureInt(int f, int v) {}
    public void setFeatureDrawable(int f, android.graphics.drawable.Drawable d) {}
    public void setFeatureDrawableResource(int f, int r) {}
    public void setIcon(int r) {}
    public void setLogo(int r) {}
    public void setDefaultIcon(int r) {}
    public void setDefaultLogo(int r) {}
    public void setVolumeControlStream(int s) {}
    public int getVolumeControlStream() { return 3; }
    public void setChildDrawable(int f, android.graphics.drawable.Drawable d) {}
    public void setChildInt(int f, int v) {}
    public boolean superDispatchKeyEvent(KeyEvent e) { return false; }
    public boolean superDispatchKeyShortcutEvent(KeyEvent e) { return false; }
    public boolean superDispatchTouchEvent(MotionEvent e) { return false; }
    public boolean superDispatchTrackballEvent(MotionEvent e) { return false; }
    public boolean superDispatchGenericMotionEvent(MotionEvent e) { return false; }
    public void togglePanel(int f, KeyEvent e) {}
    public void saveHierarchyState(android.os.Bundle b) {}
    public android.os.Bundle saveHierarchyState() { return new android.os.Bundle(); }
    public void restoreHierarchyState(android.os.Bundle b) {}
    public void onConfigurationChanged(android.content.res.Configuration c) {}
    public void onActive() {}

    public interface Callback {
        boolean dispatchKeyEvent(KeyEvent e);
        boolean dispatchKeyShortcutEvent(KeyEvent e);
        boolean dispatchTouchEvent(MotionEvent e);
        boolean dispatchTrackballEvent(MotionEvent e);
        boolean dispatchGenericMotionEvent(MotionEvent e);
        boolean dispatchPopulateAccessibilityEvent(android.view.accessibility.AccessibilityEvent e);
        View onCreatePanelView(int f);
        boolean onCreatePanelMenu(int f, Menu m);
        boolean onPreparePanel(int f, View v, Menu m);
        boolean onMenuOpened(int f, Menu m);
        boolean onMenuItemSelected(int f, MenuItem i);
        void onWindowAttributesChanged(WindowManager.LayoutParams a);
        void onContentChanged();
        void onWindowFocusChanged(boolean b);
        void onAttachedToWindow();
        void onDetachedFromWindow();
        void onPanelClosed(int f, Menu m);
        boolean onSearchRequested();
        boolean onSearchRequested(SearchEvent e);
        ActionMode onWindowStartingActionMode(ActionMode.Callback c);
        ActionMode onWindowStartingActionMode(ActionMode.Callback c, int t);
        void onActionModeStarted(ActionMode m);
        void onActionModeFinished(ActionMode m);
        default void onProvideKeyboardShortcuts(java.util.List<KeyboardShortcutGroup> d, Menu m, int id) {}
        default void onPointerCaptureChanged(boolean b) {}
    }

    public interface OnFrameMetricsAvailableListener {}
    public interface OnRestrictedCaptionAreaChangedListener {}
}
