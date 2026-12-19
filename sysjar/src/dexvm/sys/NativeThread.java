package dexvm.sys;

/**
 * ネイティブ部品（.so）の pthread_create で作るスレッド。中身（ゲストの関数）は Swift の run0 が動かす。
 * Java のスレッドにしておくと、鍵（GIL）・待ち方・Java の呼び出しが、ほかのスレッドと同じ仕組みで動く。
 */
public final class NativeThread extends Thread {
    private final long fn, arg, handle;
    public NativeThread(String name, long fn, long arg, long handle) {
        super(name);
        this.fn = fn; this.arg = arg; this.handle = handle;
        setDaemon(true);
    }
    @Override public void run() { run0(fn, arg, handle); }
    private static native void run0(long fn, long arg, long handle);
}
