package android.view;

/** 部品の木の知らせ。DexVM では知らせない（入れるだけ） */
public final class ViewTreeObserver {
    public interface OnDrawListener { void onDraw(); }
    public interface OnGlobalLayoutListener { void onGlobalLayout(); }
    public interface OnPreDrawListener { boolean onPreDraw(); }
    public interface OnScrollChangedListener { void onScrollChanged(); }
    public interface OnGlobalFocusChangeListener { void onGlobalFocusChanged(View o, View n); }
    public interface OnTouchModeChangeListener { void onTouchModeChanged(boolean b); }
    public interface OnWindowFocusChangeListener { void onWindowFocusChanged(boolean b); }
    public interface OnWindowAttachListener { void onWindowAttached(); void onWindowDetached(); }
    public boolean isAlive() { return true; }
    public void addOnDrawListener(OnDrawListener l) {}
    public void removeOnDrawListener(OnDrawListener l) {}
    public void addOnGlobalLayoutListener(OnGlobalLayoutListener l) {}
    public void removeOnGlobalLayoutListener(OnGlobalLayoutListener l) {}
    public void removeGlobalOnLayoutListener(OnGlobalLayoutListener l) {}
    public void addOnPreDrawListener(OnPreDrawListener l) {}
    public void removeOnPreDrawListener(OnPreDrawListener l) {}
    public void addOnScrollChangedListener(OnScrollChangedListener l) {}
    public void removeOnScrollChangedListener(OnScrollChangedListener l) {}
    public void addOnGlobalFocusChangeListener(OnGlobalFocusChangeListener l) {}
    public void removeOnGlobalFocusChangeListener(OnGlobalFocusChangeListener l) {}
    public void addOnTouchModeChangeListener(OnTouchModeChangeListener l) {}
    public void removeOnTouchModeChangeListener(OnTouchModeChangeListener l) {}
    public void addOnWindowFocusChangeListener(OnWindowFocusChangeListener l) {}
    public void removeOnWindowFocusChangeListener(OnWindowFocusChangeListener l) {}
    public void addOnWindowAttachListener(OnWindowAttachListener l) {}
    public void removeOnWindowAttachListener(OnWindowAttachListener l) {}
}
