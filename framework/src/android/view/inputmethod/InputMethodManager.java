package android.view.inputmethod;
import android.view.View;
public final class InputMethodManager {
    public static final int SHOW_IMPLICIT = 1, SHOW_FORCED = 2, HIDE_IMPLICIT_ONLY = 1, HIDE_NOT_ALWAYS = 2, RESULT_SHOWN = 2, RESULT_HIDDEN = 3;
    public InputMethodManager() {}
    public boolean showSoftInput(View v, int f) { return true; }
    public boolean showSoftInput(View v, int f, android.os.ResultReceiver r) { return true; }
    public boolean hideSoftInputFromWindow(android.os.IBinder t, int f) { return true; }
    public boolean hideSoftInputFromWindow(android.os.IBinder t, int f, android.os.ResultReceiver r) { return true; }
    public void toggleSoftInput(int a, int b) {}
    public boolean isActive() { return false; }
    public boolean isActive(View v) { return false; }
    public boolean isAcceptingText() { return false; }
    public void restartInput(View v) {}
    public void updateSelection(View v, int a, int b, int c, int d) {}
    public void displayCompletions(View v, CompletionInfo[] c) {}
    public void viewClicked(View v) {}
    public void updateCursorAnchorInfo(View v, CursorAnchorInfo c) {}
    public boolean isFullscreenMode() { return false; }
    public java.util.List<InputMethodInfo> getEnabledInputMethodList() { return new java.util.ArrayList<>(); }
    public java.util.List<InputMethodInfo> getInputMethodList() { return new java.util.ArrayList<>(); }
}
