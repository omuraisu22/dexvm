package android.animation;

import java.util.ArrayList;

/** DexVM 版の動き（アニメーション）。時間はかけず、次の出来事で終わりの値まで進める */
public abstract class Animator implements Cloneable {
    public static final long DURATION_INFINITE = -1;
    ArrayList<AnimatorListener> listeners;
    ArrayList<AnimatorPauseListener> pauseListeners;
    boolean paused;
    public Animator() {}
    public void start() {}
    public void cancel() {}
    public void end() {}
    public void pause() { if (isStarted() && !paused) { paused = true; if (pauseListeners != null) for (AnimatorPauseListener l : new ArrayList<>(pauseListeners)) l.onAnimationPause(this); } }
    public void resume() { if (paused) { paused = false; if (pauseListeners != null) for (AnimatorPauseListener l : new ArrayList<>(pauseListeners)) l.onAnimationResume(this); } }
    public boolean isPaused() { return paused; }
    public abstract long getStartDelay();
    public abstract void setStartDelay(long d);
    public abstract Animator setDuration(long d);
    public abstract long getDuration();
    public long getTotalDuration() { return getStartDelay() + getDuration(); }
    public abstract void setInterpolator(TimeInterpolator i);
    public TimeInterpolator getInterpolator() { return null; }
    public abstract boolean isRunning();
    public boolean isStarted() { return isRunning(); }
    public void addListener(AnimatorListener l) { if (listeners == null) listeners = new ArrayList<>(); listeners.add(l); }
    public void removeListener(AnimatorListener l) { if (listeners != null) listeners.remove(l); }
    public ArrayList<AnimatorListener> getListeners() { return listeners; }
    public void addPauseListener(AnimatorPauseListener l) { if (pauseListeners == null) pauseListeners = new ArrayList<>(); pauseListeners.add(l); }
    public void removePauseListener(AnimatorPauseListener l) { if (pauseListeners != null) pauseListeners.remove(l); }
    public void removeAllListeners() { listeners = null; pauseListeners = null; }
    public void setTarget(Object t) {}
    public void setupStartValues() {}
    public void setupEndValues() {}
    public Animator clone() {
        try {
            Animator a = (Animator) super.clone();
            if (listeners != null) a.listeners = new ArrayList<>(listeners);
            if (pauseListeners != null) a.pauseListeners = new ArrayList<>(pauseListeners);
            return a;
        } catch (CloneNotSupportedException e) { throw new AssertionError(); }
    }
    ArrayList<AnimatorListener> copy() { return listeners == null ? new ArrayList<AnimatorListener>() : new ArrayList<>(listeners); }
    void fireStart(boolean rev) { for (AnimatorListener l : copy()) l.onAnimationStart(this, rev); }
    void fireEnd(boolean rev) { for (AnimatorListener l : copy()) l.onAnimationEnd(this, rev); }
    void fireCancel() { for (AnimatorListener l : copy()) l.onAnimationCancel(this); }
    void fireRepeat() { for (AnimatorListener l : copy()) l.onAnimationRepeat(this); }

    public interface AnimatorListener {
        default void onAnimationStart(Animator a, boolean isReverse) { onAnimationStart(a); }
        default void onAnimationEnd(Animator a, boolean isReverse) { onAnimationEnd(a); }
        void onAnimationStart(Animator a);
        void onAnimationEnd(Animator a);
        void onAnimationCancel(Animator a);
        void onAnimationRepeat(Animator a);
    }
    public interface AnimatorPauseListener {
        void onAnimationPause(Animator a);
        void onAnimationResume(Animator a);
    }
}
