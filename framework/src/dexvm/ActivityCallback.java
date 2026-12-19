package dexvm;

import android.app.Activity;
import android.view.*;

/** Activity を Window.Callback として渡すためのもの（DexVM の Activity は Swift の中なので、つなぎ役） */
public final class ActivityCallback implements Window.Callback {
    private final Activity a;
    public ActivityCallback(Activity a) { this.a = a; }
    public boolean dispatchKeyEvent(KeyEvent e) { return false; }
    public boolean dispatchKeyShortcutEvent(KeyEvent e) { return false; }
    public boolean dispatchTouchEvent(MotionEvent e) { return false; }
    public boolean dispatchTrackballEvent(MotionEvent e) { return false; }
    public boolean dispatchGenericMotionEvent(MotionEvent e) { return false; }
    public boolean dispatchPopulateAccessibilityEvent(android.view.accessibility.AccessibilityEvent e) { return false; }
    public View onCreatePanelView(int f) { return null; }
    public boolean onCreatePanelMenu(int f, Menu m) { return a.onCreatePanelMenu(f, m); }
    public boolean onPreparePanel(int f, View v, Menu m) { return a.onPreparePanel(f, v, m); }
    public boolean onMenuOpened(int f, Menu m) { return a.onMenuOpened(f, m); }
    public boolean onMenuItemSelected(int f, MenuItem i) { return a.onMenuItemSelected(f, i); }
    public void onWindowAttributesChanged(WindowManager.LayoutParams p) {}
    public void onContentChanged() { a.onContentChanged(); }
    public void onWindowFocusChanged(boolean b) { a.onWindowFocusChanged(b); }
    public void onAttachedToWindow() { a.onAttachedToWindow(); }
    public void onDetachedFromWindow() { a.onDetachedFromWindow(); }
    public void onPanelClosed(int f, Menu m) {}
    public boolean onSearchRequested() { return false; }
    public boolean onSearchRequested(SearchEvent e) { return false; }
    public ActionMode onWindowStartingActionMode(ActionMode.Callback c) { return null; }
    public ActionMode onWindowStartingActionMode(ActionMode.Callback c, int t) { return null; }
    public void onActionModeStarted(ActionMode m) {}
    public void onActionModeFinished(ActionMode m) {}
}
