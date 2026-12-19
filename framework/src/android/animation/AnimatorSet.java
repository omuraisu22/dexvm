package android.animation;

import java.util.ArrayList;
import java.util.Collection;
import java.util.List;

/** いくつかの動きをまとめる。DexVM ではみんな一緒に始めて、最後のが終わったら終わり */
public final class AnimatorSet extends Animator {
    private final ArrayList<Animator> kids = new ArrayList<>();
    private long duration = -1, delay;
    private TimeInterpolator interp;
    private boolean started;
    private int left;
    public AnimatorSet() {}
    public void playTogether(Animator... a) { for (Animator x : a) if (x != null && !kids.contains(x)) kids.add(x); }
    public void playTogether(Collection<Animator> a) { for (Animator x : a) if (x != null && !kids.contains(x)) kids.add(x); }
    public void playSequentially(Animator... a) { playTogether(a); }
    public void playSequentially(List<Animator> a) { playTogether(a); }
    public Builder play(Animator a) { playTogether(a); return new Builder(); }
    public ArrayList<Animator> getChildAnimations() { return new ArrayList<>(kids); }
    public AnimatorSet setDuration(long d) { duration = d; return this; }
    public long getDuration() { return duration; }
    public long getStartDelay() { return delay; }
    public void setStartDelay(long d) { delay = d; }
    public void setInterpolator(TimeInterpolator i) { interp = i; }
    public TimeInterpolator getInterpolator() { return interp; }
    public boolean isRunning() { for (Animator a : kids) if (a.isRunning()) return true; return false; }
    public boolean isStarted() { return started; }
    public void setTarget(Object t) { for (Animator a : kids) a.setTarget(t); }
    public void start() {
        if (started) cancel();
        started = true;
        fireStart(false);
        left = kids.size();
        if (left == 0) { started = false; fireEnd(false); return; }
        final AnimatorListenerAdapter done = new AnimatorListenerAdapter() {
            public void onAnimationEnd(Animator a) {
                a.removeListener(this);
                if (--left == 0 && started) { started = false; fireEnd(false); }
            }
        };
        for (Animator a : new ArrayList<>(kids)) {
            if (duration >= 0) a.setDuration(duration);
            if (interp != null) a.setInterpolator(interp);
            if (delay > 0) a.setStartDelay(a.getStartDelay() + delay);
            a.addListener(done);
            a.start();
        }
    }
    public void cancel() { if (!started) return; started = false; fireCancel(); for (Animator a : new ArrayList<>(kids)) a.cancel(); fireEnd(false); }
    public void end() { for (Animator a : new ArrayList<>(kids)) a.end(); }
    public AnimatorSet clone() { AnimatorSet s = (AnimatorSet) super.clone(); return s; }
    public class Builder {
        Builder() {}
        public Builder with(Animator a) { playTogether(a); return this; }
        public Builder before(Animator a) { playTogether(a); return this; }
        public Builder after(Animator a) { playTogether(a); return this; }
        public Builder after(long d) { return this; }
    }
}
