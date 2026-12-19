package android.app;

import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import java.util.HashMap;

/** 時刻になったら PendingIntent を送る。アプリが開いている間だけ動く（DexVM には裏で起こす仕組みが無い） */
public class AlarmManager {
    public static final int RTC_WAKEUP = 0, RTC = 1, ELAPSED_REALTIME_WAKEUP = 2, ELAPSED_REALTIME = 3;
    public static final long INTERVAL_FIFTEEN_MINUTES = 15 * 60 * 1000L, INTERVAL_HALF_HOUR = 2 * INTERVAL_FIFTEEN_MINUTES,
        INTERVAL_HOUR = 2 * INTERVAL_HALF_HOUR, INTERVAL_HALF_DAY = 12 * INTERVAL_HOUR, INTERVAL_DAY = 2 * INTERVAL_HALF_DAY;
    public interface OnAlarmListener { void onAlarm(); }
    private final Handler h = new Handler(Looper.getMainLooper());
    private final HashMap<Object, Runnable> pending = new HashMap<>();
    public AlarmManager() {}

    private long delay(int type, long at) {
        long now = (type == RTC || type == RTC_WAKEUP) ? System.currentTimeMillis() : SystemClock.elapsedRealtime();
        return Math.max(0, at - now);
    }
    private void schedule(final Object key, int type, long at, final long repeat, final Runnable act) {
        cancelKey(key);
        Runnable r = new Runnable() {
            public void run() {
                if (repeat > 0) h.postDelayed(this, repeat); else pending.remove(key);
                act.run();
            }
        };
        pending.put(key, r);
        h.postDelayed(r, delay(type, at));
    }
    private void cancelKey(Object key) { Runnable r = pending.remove(key); if (r != null) h.removeCallbacks(r); }
    private static Runnable sender(final PendingIntent op) {
        return new Runnable() { public void run() { try { op.send(); } catch (PendingIntent.CanceledException e) { } } };
    }

    public void set(int type, long at, PendingIntent op) { schedule(op, type, at, 0, sender(op)); }
    public void setExact(int type, long at, PendingIntent op) { set(type, at, op); }
    public void setAndAllowWhileIdle(int type, long at, PendingIntent op) { set(type, at, op); }
    public void setExactAndAllowWhileIdle(int type, long at, PendingIntent op) { set(type, at, op); }
    public void setWindow(int type, long at, long win, PendingIntent op) { set(type, at, op); }
    public void setRepeating(int type, long at, long interval, PendingIntent op) { schedule(op, type, at, interval, sender(op)); }
    public void setInexactRepeating(int type, long at, long interval, PendingIntent op) { setRepeating(type, at, interval, op); }
    public void set(int type, long at, String tag, final OnAlarmListener l, Handler handler) {
        schedule(l, type, at, 0, new Runnable() { public void run() { l.onAlarm(); } });
    }
    public void setExact(int type, long at, String tag, OnAlarmListener l, Handler handler) { set(type, at, tag, l, handler); }
    public void cancel(PendingIntent op) { cancelKey(op); }
    public void cancel(OnAlarmListener l) { cancelKey(l); }
    public boolean canScheduleExactAlarms() { return true; }
}
