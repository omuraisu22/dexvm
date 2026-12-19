package android.view;

import android.animation.Animator;
import android.animation.TimeInterpolator;

/**
 * DexVM 版。本物と同じ流れ: start()（または次の番）で始まり、onAnimationStart・withStartAction を呼ぶ。
 * startDelay + duration たったら値を最後の値にして、onAnimationEnd・withEndAction（途中の値は描かない）。
 * 動いている間に cancel() すると、そのときの listener に onAnimationCancel → onAnimationEnd を知らせる（withEndAction は呼ばない）。
 * listener は本物と同じく、知らせるときの値を使う（setListener(null) のあとの cancel は知らせない）
 */
public class ViewPropertyAnimator {
    private final View v;
    private long duration = 300, delay;
    private Animator.AnimatorListener listener;
    private Runnable start, end;
    private final java.util.ArrayList<Runnable> sets = new java.util.ArrayList<>();
    private boolean posted;
    // 動いているもの
    private java.util.ArrayList<Runnable> running;
    private Runnable runningEnd;
    private int gen;
    public ViewPropertyAnimator(View v) { this.v = v; }
    private android.animation.ValueAnimator anim;
    private Animator anim() { if (anim == null) anim = new android.animation.ValueAnimator(); return anim; }
    private ViewPropertyAnimator add(Runnable r) { sets.add(r); schedule(); return this; }
    private void schedule() { if (!posted) { posted = true; v.post(this::starter); } }
    private void starter() { posted = false; startNow(); }
    private void startNow() {
        if (sets.isEmpty() && start == null && end == null) return;
        // 前のがまだ動いていれば、新しいのが取って代わる（本物はぶつかる値の分を取り消す）
        if (running != null) cancelRunning();
        Runnable s = start;
        running = new java.util.ArrayList<>(sets); sets.clear();
        runningEnd = end; start = null; end = null;
        final int my = ++gen;
        if (s != null) s.run();
        Animator.AnimatorListener l = listener;
        if (l != null) l.onAnimationStart(anim());
        Runnable fin = () -> finish(my);
        long t = Math.max(0, delay) + Math.max(0, duration);
        if (t <= 0) fin.run(); else v.postDelayed(fin, t);
    }
    private void finish(int my) {
        if (my != gen || running == null) return;
        java.util.ArrayList<Runnable> todo = running; Runnable e = runningEnd;
        running = null; runningEnd = null;
        for (Runnable r : todo) r.run();
        Animator.AnimatorListener l = listener;
        if (l != null) l.onAnimationEnd(anim());
        if (e != null) e.run();
    }
    private void cancelRunning() {
        running = null; runningEnd = null; gen++;
        Animator.AnimatorListener l = listener;
        if (l != null) { l.onAnimationCancel(anim()); l.onAnimationEnd(anim()); }
    }
    public ViewPropertyAnimator setDuration(long d) { duration = d; return this; }
    public long getDuration() { return duration; }
    public ViewPropertyAnimator setStartDelay(long d) { delay = d; return this; }
    public long getStartDelay() { return delay; }
    public ViewPropertyAnimator setInterpolator(TimeInterpolator i) { return this; }
    public TimeInterpolator getInterpolator() { return null; }
    public ViewPropertyAnimator setListener(Animator.AnimatorListener l) { listener = l; return this; }
    public ViewPropertyAnimator setUpdateListener(android.animation.ValueAnimator.AnimatorUpdateListener l) { return this; }
    public ViewPropertyAnimator withStartAction(Runnable r) { start = r; schedule(); return this; }
    public ViewPropertyAnimator withEndAction(Runnable r) { end = r; schedule(); return this; }
    public ViewPropertyAnimator withLayer() { return this; }
    public void start() { startNow(); }
    public void cancel() {
        sets.clear(); start = null; end = null;
        if (running != null) cancelRunning();
    }
    public ViewPropertyAnimator alpha(float a) { return add(() -> v.setAlpha(a)); }
    public ViewPropertyAnimator alphaBy(float a) { return add(() -> v.setAlpha(v.getAlpha() + a)); }
    public ViewPropertyAnimator translationX(float a) { return add(() -> v.setTranslationX(a)); }
    public ViewPropertyAnimator translationY(float a) { return add(() -> v.setTranslationY(a)); }
    public ViewPropertyAnimator translationZ(float a) { return this; }
    public ViewPropertyAnimator translationXBy(float a) { return add(() -> v.setTranslationX(v.getTranslationX() + a)); }
    public ViewPropertyAnimator translationYBy(float a) { return add(() -> v.setTranslationY(v.getTranslationY() + a)); }
    public ViewPropertyAnimator x(float a) { return add(() -> v.setX(a)); }
    public ViewPropertyAnimator y(float a) { return add(() -> v.setY(a)); }
    public ViewPropertyAnimator z(float a) { return this; }
    public ViewPropertyAnimator scaleX(float a) { return add(() -> v.setScaleX(a)); }
    public ViewPropertyAnimator scaleY(float a) { return add(() -> v.setScaleY(a)); }
    public ViewPropertyAnimator scaleXBy(float a) { return this; }
    public ViewPropertyAnimator scaleYBy(float a) { return this; }
    public ViewPropertyAnimator rotation(float a) { return add(() -> v.setRotation(a)); }
    public ViewPropertyAnimator rotationBy(float a) { return this; }
    public ViewPropertyAnimator rotationX(float a) { return this; }
    public ViewPropertyAnimator rotationY(float a) { return this; }
}
