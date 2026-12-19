package android.graphics.drawable;
/** 動かない。最初の絵（中の VectorDrawable）を見せる */
public class AnimatedVectorDrawable extends Drawable implements Animatable2 {
    private boolean running;
    private final java.util.ArrayList<AnimationCallback> cbs = new java.util.ArrayList<>();
    public AnimatedVectorDrawable() {}
    public void start() { running = true; for (AnimationCallback c : new java.util.ArrayList<>(cbs)) c.onAnimationStart(this); running = false; for (AnimationCallback c : new java.util.ArrayList<>(cbs)) c.onAnimationEnd(this); }
    public void stop() { running = false; }
    public boolean isRunning() { return running; }
    public void reset() {}
    public void reverse() {}
    public boolean canReverse() { return false; }
    public void registerAnimationCallback(AnimationCallback c) { cbs.add(c); }
    public boolean unregisterAnimationCallback(AnimationCallback c) { return cbs.remove(c); }
    public void clearAnimationCallbacks() { cbs.clear(); }
}
