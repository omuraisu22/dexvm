package android.animation;

public class LayoutTransition {
    public static final int CHANGE_APPEARING = 0, CHANGE_DISAPPEARING = 1, APPEARING = 2, DISAPPEARING = 3, CHANGING = 4;
    public LayoutTransition() {}
    public void enableTransitionType(int t) {}
    public void disableTransitionType(int t) {}
    public void setDuration(long d) {}
    public void setDuration(int t, long d) {}
    public void setAnimateParentHierarchy(boolean b) {}
    public void setAnimator(int t, Animator a) {}
    public boolean isRunning() { return false; }
}
