package android.widget;
import android.content.Context;
import android.view.View;
/** 浮かぶ窓。DexVM ではまだ出さない（中身は覚えるだけ） */
public class PopupWindow {
    public static final int INPUT_METHOD_FROM_FOCUSABLE = 0, INPUT_METHOD_NEEDED = 1, INPUT_METHOD_NOT_NEEDED = 2;
    public interface OnDismissListener { void onDismiss(); }
    private View content; private int w, h; private boolean showing, focusable, touchable = true, outside;
    private OnDismissListener dismiss; private android.graphics.drawable.Drawable bg;
    public PopupWindow() {}
    public PopupWindow(Context c) {}
    public PopupWindow(Context c, android.util.AttributeSet a) {}
    public PopupWindow(Context c, android.util.AttributeSet a, int s) {}
    public PopupWindow(Context c, android.util.AttributeSet a, int s, int r) {}
    public PopupWindow(View v) { content = v; }
    public PopupWindow(int w, int h) { this.w = w; this.h = h; }
    public PopupWindow(View v, int w, int h) { content = v; this.w = w; this.h = h; }
    public PopupWindow(View v, int w, int h, boolean f) { this(v, w, h); focusable = f; }
    public void setContentView(View v) { content = v; }
    public View getContentView() { return content; }
    public void setWidth(int x) { w = x; }
    public int getWidth() { return w; }
    public void setHeight(int x) { h = x; }
    public int getHeight() { return h; }
    public void setFocusable(boolean b) { focusable = b; }
    public boolean isFocusable() { return focusable; }
    public void setTouchable(boolean b) { touchable = b; }
    public boolean isTouchable() { return touchable; }
    public void setOutsideTouchable(boolean b) { outside = b; }
    public boolean isOutsideTouchable() { return outside; }
    public void setBackgroundDrawable(android.graphics.drawable.Drawable d) { bg = d; }
    public android.graphics.drawable.Drawable getBackground() { return bg; }
    public void setElevation(float e) {}
    public float getElevation() { return 0; }
    public void setAnimationStyle(int s) {}
    public void setInputMethodMode(int m) {}
    public int getInputMethodMode() { return 0; }
    public void setSoftInputMode(int m) {}
    public void setClippingEnabled(boolean b) {}
    public void setSplitTouchEnabled(boolean b) {}
    public void setAttachedInDecor(boolean b) {}
    public void setOverlapAnchor(boolean b) {}
    public boolean getOverlapAnchor() { return false; }
    public void setWindowLayoutType(int t) {}
    public void setTouchInterceptor(View.OnTouchListener l) {}
    public void setEnterTransition(android.transition.Transition t) {}
    public void setExitTransition(android.transition.Transition t) {}
    public void setEpicenterBounds(android.graphics.Rect r) {}
    public void setIsClippedToScreen(boolean b) {}
    public void setOnDismissListener(OnDismissListener l) { dismiss = l; }
    public boolean isShowing() { return showing; }
    public int getMaxAvailableHeight(View a) { return dexvm.Host.displayMetrics().heightPixels; }
    public int getMaxAvailableHeight(View a, int y) { return getMaxAvailableHeight(a); }
    public int getMaxAvailableHeight(View a, int y, boolean ime) { return getMaxAvailableHeight(a); }
    public void showAsDropDown(View a) { showing = true; }
    public void showAsDropDown(View a, int x, int y) { showing = true; }
    public void showAsDropDown(View a, int x, int y, int g) { showing = true; }
    public void showAtLocation(View p, int g, int x, int y) { showing = true; }
    public void update() {}
    public void update(int w, int h) {}
    public void update(int x, int y, int w, int h) {}
    public void update(View a, int w, int h) {}
    public void update(View a, int x, int y, int w, int h) {}
    public void dismiss() { if (!showing) return; showing = false; if (dismiss != null) dismiss.onDismiss(); }
}
