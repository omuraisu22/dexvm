package android.view.animation;

/** DexVM 版の（古い形の）動き。View.startAnimation で、次の出来事に「始まり・終わり」を知らせる */
public abstract class Animation implements Cloneable {
    public static final int INFINITE = -1, RESTART = 1, REVERSE = 2, START_ON_FIRST_FRAME = -1,
        ABSOLUTE = 0, RELATIVE_TO_SELF = 1, RELATIVE_TO_PARENT = 2, ZORDER_NORMAL = 0, ZORDER_TOP = 1, ZORDER_BOTTOM = -1;
    long duration, startOffset, startTime = START_ON_FIRST_FRAME;
    boolean fillAfter, fillBefore = true, fillEnabled, started, ended;
    int repeatCount, repeatMode = RESTART;
    Interpolator interp = new AccelerateDecelerateInterpolator();
    AnimationListener listener;
    public Animation() {}
    public Animation(android.content.Context c, android.util.AttributeSet a) {}
    public void reset() { started = false; ended = false; startTime = START_ON_FIRST_FRAME; }
    public void cancel() { if (started && !ended) { ended = true; if (listener != null) listener.onAnimationEnd(this); } }
    public void start() { startTime = START_ON_FIRST_FRAME; }
    public void startNow() { startTime = android.view.animation.AnimationUtils.currentAnimationTimeMillis(); }
    public void setStartTime(long t) { startTime = t; }
    public long getStartTime() { return startTime; }
    public void setDuration(long d) { duration = d; }
    public long getDuration() { return duration; }
    public long computeDurationHint() { return startOffset + duration; }
    public void setStartOffset(long o) { startOffset = o; }
    public long getStartOffset() { return startOffset; }
    public void setInterpolator(Interpolator i) { interp = i; }
    public void setInterpolator(android.content.Context c, int id) { interp = new LinearInterpolator(); }
    public Interpolator getInterpolator() { return interp; }
    public void setRepeatCount(int c) { repeatCount = c; }
    public int getRepeatCount() { return repeatCount; }
    public void setRepeatMode(int m) { repeatMode = m; }
    public int getRepeatMode() { return repeatMode; }
    public void setFillAfter(boolean b) { fillAfter = b; }
    public boolean getFillAfter() { return fillAfter; }
    public void setFillBefore(boolean b) { fillBefore = b; }
    public boolean getFillBefore() { return fillBefore; }
    public void setFillEnabled(boolean b) { fillEnabled = b; }
    public boolean isFillEnabled() { return fillEnabled; }
    public void setZAdjustment(int z) {}
    public void setBackgroundColor(int c) {}
    public void setDetachWallpaper(boolean b) {}
    public void initialize(int w, int h, int pw, int ph) {}
    public boolean isInitialized() { return true; }
    public boolean hasStarted() { return started; }
    public boolean hasEnded() { return ended; }
    public boolean willChangeBounds() { return true; }
    public boolean willChangeTransformationMatrix() { return true; }
    public void setAnimationListener(AnimationListener l) { listener = l; }
    protected void applyTransformation(float t, Transformation tr) {}
    protected float resolveSize(int type, float v, int size, int psize) { return type == ABSOLUTE ? v : type == RELATIVE_TO_SELF ? size * v : psize * v; }
    protected void ensureInterpolator() { if (interp == null) interp = new AccelerateDecelerateInterpolator(); }
    public boolean getTransformation(long now, Transformation out) {
        if (startTime == START_ON_FIRST_FRAME) startTime = now;
        float t = duration == 0 ? 1 : Math.min(1, Math.max(0, (float) (now - startTime - startOffset) / duration));
        if (!started) { started = true; if (listener != null) listener.onAnimationStart(this); }
        applyTransformation(interp == null ? t : interp.getInterpolation(t), out);
        if (t >= 1 && !ended && repeatCount != INFINITE) { ended = true; if (listener != null) listener.onAnimationEnd(this); }
        return !ended;
    }
    public boolean getTransformation(long now, Transformation out, float scale) { return getTransformation(now, out); }
    /** DexVM: View.startAnimation から。次の出来事で、終わりの形まで進める */
    public void dexvmRun() {
        reset();
        new android.os.Handler(android.os.Looper.getMainLooper()).post(new Runnable() { public void run() {
            if (ended) return;
            Transformation t = new Transformation();
            startTime = 0;
            getTransformation(startOffset + duration, t);
            if (!ended && repeatCount == INFINITE) return;
            if (!ended) { ended = true; if (listener != null) listener.onAnimationEnd(Animation.this); }
        } });
    }
    protected Animation clone() throws CloneNotSupportedException { return (Animation) super.clone(); }
    public interface AnimationListener {
        void onAnimationStart(Animation a);
        void onAnimationEnd(Animation a);
        void onAnimationRepeat(Animation a);
    }
}
