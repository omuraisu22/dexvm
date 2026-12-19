package android.graphics.drawable;
public class AnimationDrawable extends DrawableContainer implements Animatable, Runnable {
    private final java.util.ArrayList<Integer> durations = new java.util.ArrayList<>();
    private boolean oneShot, running;
    public void addFrame(Drawable d, int ms) { addChild(d); durations.add(ms); if (cur < 0) selectDrawable(0); }
    public int getNumberOfFrames() { return children.size(); }
    public Drawable getFrame(int i) { return children.get(i); }
    public int getDuration(int i) { return durations.get(i); }
    public void setOneShot(boolean b) { oneShot = b; }
    public boolean isOneShot() { return oneShot; }
    public void start() { running = true; }
    public void stop() { running = false; }
    public boolean isRunning() { return running; }
    public void run() {}
}
