package dexvm;
import android.view.Display;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
/** getSystemService("window") */
public class WindowManagerImpl implements WindowManager {
    private final Display d = new Display();
    public WindowManagerImpl() {}
    public Display getDefaultDisplay() { return d; }
    public void addView(View v, ViewGroup.LayoutParams lp) {}
    public void updateViewLayout(View v, ViewGroup.LayoutParams lp) {}
    public void removeView(View v) {}
    public void removeViewImmediate(View v) {}
    public android.view.WindowMetrics getCurrentWindowMetrics() { return new android.view.WindowMetrics(); }
    public android.view.WindowMetrics getMaximumWindowMetrics() { return new android.view.WindowMetrics(); }
}
