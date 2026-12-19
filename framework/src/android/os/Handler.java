package android.os;

import java.util.ArrayList;

/**
 * DexVM 版。仕事は Swift のタイマー（dexvm.Host.post）に入れる。
 * Handler ごとに「まだ動いていない仕事」を覚えておき、removeMessages などはこの Handler の分だけ消す（本物と同じ）
 */
public class Handler {
    public interface Callback { boolean handleMessage(Message m); }
    private final Callback cb;
    private final Looper looper;
    private final ArrayList<Entry> pending = new ArrayList<>();

    private final class Entry implements Runnable {
        final Runnable r; final Message m; final Object token;
        Entry(Runnable r, Message m, Object token) { this.r = r; this.m = m; this.token = token; }
        public void run() {
            pending.remove(this);
            if (m != null) dispatchMessage(m); else r.run();
        }
    }

    public Handler() { this(Looper.getMainLooper(), null); }
    public Handler(Callback c) { this(Looper.getMainLooper(), c); }
    public Handler(Looper l) { this(l, null); }
    public Handler(Looper l, Callback c) { looper = l != null ? l : Looper.getMainLooper(); cb = c; }
    public Handler(boolean async) { this(Looper.getMainLooper(), null); }
    public Handler(Callback c, boolean async) { this(Looper.getMainLooper(), c); }
    public Handler(Looper l, Callback c, boolean async) { this(l, c); }
    public static Handler createAsync(Looper l) { return new Handler(l); }
    public static Handler createAsync(Looper l, Callback c) { return new Handler(l, c); }

    public void handleMessage(Message m) {}
    public void dispatchMessage(Message m) {
        if (m.callback != null) { m.callback.run(); return; }
        if (cb != null && cb.handleMessage(m)) return;
        handleMessage(m);
    }
    public String getMessageName(Message m) { return m.callback != null ? m.callback.getClass().getName() : "0x" + Integer.toHexString(m.what); }
    public final Looper getLooper() { return looper; }

    private boolean enqueue(Entry e, long delay) {
        pending.add(e);
        dexvm.Host.post(e, Math.max(0, delay));
        return true;
    }
    private static long now() { return SystemClock.uptimeMillis(); }

    // MARK: Runnable
    public final boolean post(Runnable r) { return enqueue(new Entry(r, null, null), 0); }
    public final boolean postDelayed(Runnable r, long d) { return enqueue(new Entry(r, null, null), d); }
    public final boolean postDelayed(Runnable r, Object token, long d) { return enqueue(new Entry(r, null, token), d); }
    public final boolean postAtTime(Runnable r, long t) { return enqueue(new Entry(r, null, null), t - now()); }
    public final boolean postAtTime(Runnable r, Object token, long t) { return enqueue(new Entry(r, null, token), t - now()); }
    public final boolean postAtFrontOfQueue(Runnable r) { return enqueue(new Entry(r, null, null), 0); }
    public final boolean runWithScissors(Runnable r, long timeout) { r.run(); return true; }

    // MARK: Message
    public final Message obtainMessage() { return Message.obtain(this); }
    public final Message obtainMessage(int what) { return Message.obtain(this, what); }
    public final Message obtainMessage(int what, Object obj) { return Message.obtain(this, what, obj); }
    public final Message obtainMessage(int what, int a1, int a2) { return Message.obtain(this, what, a1, a2); }
    public final Message obtainMessage(int what, int a1, int a2, Object obj) { return Message.obtain(this, what, a1, a2, obj); }
    public final boolean sendMessage(Message m) { return sendMessageDelayed(m, 0); }
    public final boolean sendMessageDelayed(Message m, long d) { return sendMessageAtTime(m, now() + Math.max(0, d)); }
    public boolean sendMessageAtTime(Message m, long t) {
        m.target = this; m.when = t;
        return enqueue(new Entry(null, m, null), t - now());
    }
    public final boolean sendMessageAtFrontOfQueue(Message m) { m.target = this; return enqueue(new Entry(null, m, null), 0); }
    public final boolean sendEmptyMessage(int what) { return sendMessage(obtainMessage(what)); }
    public final boolean sendEmptyMessageDelayed(int what, long d) { return sendMessageDelayed(obtainMessage(what), d); }
    public final boolean sendEmptyMessageAtTime(int what, long t) { return sendMessageAtTime(obtainMessage(what), t); }

    // MARK: 消す・調べる
    private interface Match { boolean test(Entry e); }
    private void remove(Match f) {
        for (int i = pending.size() - 1; i >= 0; i--) {
            Entry e = pending.get(i);
            if (f.test(e)) { pending.remove(i); dexvm.Host.cancel(e); }
        }
    }
    private boolean has(Match f) { for (Entry e : pending) if (f.test(e)) return true; return false; }
    private static Runnable rOf(Entry e) { return e.m != null ? e.m.callback : e.r; }
    public final void removeCallbacks(final Runnable r) { remove(e -> rOf(e) == r); }
    public final void removeCallbacks(final Runnable r, final Object token) { remove(e -> rOf(e) == r && (token == null || e.token == token || (e.m != null && e.m.obj == token))); }
    public final void removeMessages(final int what) { remove(e -> e.m != null && e.m.callback == null && e.m.what == what); }
    public final void removeMessages(final int what, final Object obj) { remove(e -> e.m != null && e.m.callback == null && e.m.what == what && (obj == null || e.m.obj == obj)); }
    public final void removeEqualMessages(final int what, final Object obj) { remove(e -> e.m != null && e.m.what == what && (obj == null || obj.equals(e.m.obj))); }
    public final void removeCallbacksAndMessages(final Object token) {
        remove(e -> token == null || e.token == token || (e.m != null && e.m.obj == token));
    }
    public final boolean hasMessages(final int what) { return has(e -> e.m != null && e.m.callback == null && e.m.what == what); }
    public final boolean hasMessages(final int what, final Object obj) { return has(e -> e.m != null && e.m.callback == null && e.m.what == what && (obj == null || e.m.obj == obj)); }
    public final boolean hasCallbacks(final Runnable r) { return has(e -> rOf(e) == r); }
    public final boolean hasMessagesOrCallbacks() { return !pending.isEmpty(); }
    public String toString() { return "Handler (" + getClass().getName() + ") {" + Integer.toHexString(System.identityHashCode(this)) + "}"; }
}
