package android.os;

/**
 * Looper を持つスレッド。DexVM はスレッドが 1 本なので、Looper は main と同じものを使う
 * （このスレッド宛ての仕事は、main の順番待ちに並んで動く）。
 */
public class HandlerThread extends Thread {
    private final int priority;
    private boolean quit;
    private Handler handler;
    public HandlerThread(String name) { this(name, Process.THREAD_PRIORITY_DEFAULT); }
    public HandlerThread(String name, int priority) { super(name); this.priority = priority; }
    protected void onLooperPrepared() {}
    @Override public void run() {
        Looper.prepare();
        onLooperPrepared();
        Looper.loop();
    }
    public Looper getLooper() { return quit ? null : Looper.getMainLooper(); }
    public Handler getThreadHandler() {
        if (handler == null) handler = new Handler(getLooper());
        return handler;
    }
    public boolean quit() { boolean was = !quit; quit = true; return was; }
    public boolean quitSafely() { return quit(); }
    public int getThreadId() { return Process.myTid(); }
}
