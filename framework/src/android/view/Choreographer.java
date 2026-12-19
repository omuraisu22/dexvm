package android.view;

import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;

/** 画面の 1 コマごとの知らせ。DexVM では Handler で約 16ms ごと */
public final class Choreographer {
    public interface FrameCallback { void doFrame(long frameTimeNanos); }
    private static Choreographer inst;
    private final Handler h = new Handler(Looper.getMainLooper());
    private final java.util.HashMap<Object, Runnable> posted = new java.util.HashMap<>();
    private Choreographer() {}
    public static Choreographer getInstance() { if (inst == null) inst = new Choreographer(); return inst; }
    public static Choreographer getMainThreadChoreographer() { return getInstance(); }
    public void postFrameCallback(FrameCallback cb) { postFrameCallbackDelayed(cb, 0); }
    public void postFrameCallbackDelayed(final FrameCallback cb, long delay) {
        Runnable r = new Runnable() { public void run() { posted.remove(cb); cb.doFrame(SystemClock.uptimeMillis() * 1000000L); } };
        Runnable old = posted.put(cb, r);
        if (old != null) h.removeCallbacks(old);
        h.postDelayed(r, 16 + delay);
    }
    public void removeFrameCallback(FrameCallback cb) { Runnable r = posted.remove(cb); if (r != null) h.removeCallbacks(r); }
    public long getFrameTime() { return SystemClock.uptimeMillis(); }
    public long getFrameTimeNanos() { return SystemClock.uptimeMillis() * 1000000L; }
    public static long getFrameDelay() { return 16; }
}
