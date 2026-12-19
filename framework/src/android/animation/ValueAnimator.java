package android.animation;

import java.util.ArrayList;
import java.util.HashMap;

/** DexVM 版。start() すると、次の出来事で「おわりの値」を 1 回知らせて終わる（くり返しは 1 回で止まったまま動いている扱い） */
public class ValueAnimator extends Animator {
    public static final int RESTART = 1, REVERSE = 2, INFINITE = -1;
    private static float durationScale = 1f;
    PropertyValuesHolder[] values;
    long duration = 300, delay;
    TimeInterpolator interp;
    int repeatCount, repeatMode = RESTART;
    boolean running, started, reversed;
    float fraction;
    ArrayList<AnimatorUpdateListener> updates;
    private final android.os.Handler h = new android.os.Handler(android.os.Looper.getMainLooper());
    private Runnable pending;
    public ValueAnimator() {}

    public static ValueAnimator ofFloat(float... v) { ValueAnimator a = new ValueAnimator(); a.setFloatValues(v); return a; }
    public static ValueAnimator ofInt(int... v) { ValueAnimator a = new ValueAnimator(); a.setIntValues(v); return a; }
    public static ValueAnimator ofArgb(int... v) { ValueAnimator a = new ValueAnimator(); a.setIntValues(v); a.setEvaluator(ArgbEvaluator.getInstance()); return a; }
    public static ValueAnimator ofObject(TypeEvaluator e, Object... v) { ValueAnimator a = new ValueAnimator(); a.setObjectValues(v); a.setEvaluator(e); return a; }
    public static ValueAnimator ofPropertyValuesHolder(PropertyValuesHolder... v) { ValueAnimator a = new ValueAnimator(); a.setValues(v); return a; }
    public static boolean areAnimatorsEnabled() { return true; }
    public static float getDurationScale() { return durationScale; }
    public static void setDurationScale(float s) { durationScale = s; }
    public static long getFrameDelay() { return 16; }
    public static void setFrameDelay(long d) {}

    public void setFloatValues(float... v) { if (values != null && values.length > 0) values[0].setFloatValues(v); else values = new PropertyValuesHolder[] { PropertyValuesHolder.ofFloat("", v) }; }
    public void setIntValues(int... v) { if (values != null && values.length > 0) values[0].setIntValues(v); else values = new PropertyValuesHolder[] { PropertyValuesHolder.ofInt("", v) }; }
    public void setObjectValues(Object... v) { if (values != null && values.length > 0) values[0].setObjectValues(v); else values = new PropertyValuesHolder[] { PropertyValuesHolder.ofObject("", null, v) }; }
    public void setValues(PropertyValuesHolder... v) { values = v; }
    public PropertyValuesHolder[] getValues() { return values; }
    public void setEvaluator(TypeEvaluator e) { if (values != null && values.length > 0) values[0].setEvaluator(e); }
    public ValueAnimator setDuration(long d) { if (d < 0) throw new IllegalArgumentException("duration < 0"); duration = d; return this; }
    public long getDuration() { return duration; }
    public long getTotalDuration() { return repeatCount == INFINITE ? DURATION_INFINITE : delay + duration * (repeatCount + 1); }
    public long getStartDelay() { return delay; }
    public void setStartDelay(long d) { delay = Math.max(0, d); }
    public void setInterpolator(TimeInterpolator i) { interp = i; }
    public TimeInterpolator getInterpolator() { return interp; }
    public void setRepeatCount(int c) { repeatCount = c; }
    public int getRepeatCount() { return repeatCount; }
    public void setRepeatMode(int m) { repeatMode = m; }
    public int getRepeatMode() { return repeatMode; }
    public void addUpdateListener(AnimatorUpdateListener l) { if (updates == null) updates = new ArrayList<>(); updates.add(l); }
    public void removeUpdateListener(AnimatorUpdateListener l) { if (updates != null) updates.remove(l); }
    public void removeAllUpdateListeners() { updates = null; }
    public Object getAnimatedValue() { return values == null || values.length == 0 ? null : values[0].animated; }
    public Object getAnimatedValue(String n) { if (values != null) for (PropertyValuesHolder v : values) if (n.equals(v.name)) return v.animated; return null; }
    public float getAnimatedFraction() { return fraction; }
    public long getCurrentPlayTime() { return (long) (fraction * duration); }
    public void setCurrentPlayTime(long t) { setCurrentFraction(duration == 0 ? 1 : (float) t / duration); }
    public void setCurrentFraction(float f) { animateValue(Math.max(0, Math.min(1, f))); }
    public boolean isRunning() { return running; }
    public boolean isStarted() { return started; }

    void animateValue(float f) {
        fraction = interp != null ? interp.getInterpolation(f) : f;
        if (values != null) for (PropertyValuesHolder v : values) { v.animated = v.valueAt(fraction); applyTo(v, fraction); }
        if (updates != null) for (AnimatorUpdateListener l : new ArrayList<>(updates)) l.onAnimationUpdate(this);
    }
    void applyTo(PropertyValuesHolder v, float f) {}
    void initValues() {}

    private void go(final boolean rev) {
        if (started) cancel();
        reversed = rev; started = true;
        initValues();
        fireStart(rev);
        animateValue(rev ? 1 : 0);
        pending = new Runnable() { public void run() {
            pending = null; running = true;
            animateValue(rev ? 0 : 1);
            if (repeatCount == INFINITE) return;   // ずっと動く（cancel まで）
            running = false; started = false;
            fireEnd(rev);
        } };
        h.postDelayed(pending, delay);
    }
    public void start() { go(false); }
    public void reverse() { go(true); }
    public void cancel() {
        if (!started) return;
        if (pending != null) { h.removeCallbacks(pending); pending = null; }
        running = false; started = false;
        fireCancel(); fireEnd(reversed);
    }
    public void end() {
        if (!started) { initValues(); animateValue(1); return; }
        if (pending != null) { h.removeCallbacks(pending); pending = null; }
        animateValue(reversed ? 0 : 1);
        running = false; started = false;
        fireEnd(reversed);
    }
    public ValueAnimator clone() {
        ValueAnimator a = (ValueAnimator) super.clone();
        if (values != null) { a.values = new PropertyValuesHolder[values.length]; for (int i = 0; i < values.length; i++) a.values[i] = values[i].clone(); }
        if (updates != null) a.updates = new ArrayList<>(updates);
        a.running = a.started = false; a.pending = null;
        return a;
    }
    public interface AnimatorUpdateListener { void onAnimationUpdate(ValueAnimator a); }
}
