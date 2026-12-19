package dexvm.sys;

import android.app.AlarmManager;
import android.app.IAlarmCompleteListener;
import android.app.IAlarmListener;
import android.app.IAlarmManager;
import android.app.PendingIntent;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import java.util.HashMap;

/** 本物の AlarmManagerService（"alarm"）の代わり。時間が来たら PendingIntent を送る・リスナーを呼ぶ（アプリが動いている間だけ） */
public abstract class AlarmManagerService extends AlarmManagerServiceDefaults {
    private Handler h;
    private final HashMap<Object, Runnable> pending = new HashMap<>();
    private Handler handler() { if (h == null) h = new Handler(Looper.getMainLooper()); return h; }
    private static Object key(PendingIntent op, IAlarmListener l) { return op != null ? op : l.asBinder(); }

    @Override public void set(String callingPackage, int type, long triggerAtTime, long windowLength, long interval, int flags,
            final PendingIntent operation, final IAlarmListener listener, String listenerTag, android.os.WorkSource ws, AlarmManager.AlarmClockInfo alarmClock) {
        if (operation == null && listener == null) return;
        final Object k = key(operation, listener);
        remove(operation, listener);
        boolean wall = type == AlarmManager.RTC || type == AlarmManager.RTC_WAKEUP;
        long now = wall ? System.currentTimeMillis() : SystemClock.elapsedRealtime();
        long delay = Math.max(0, triggerAtTime - now);
        final long repeat = interval;
        Runnable r = new Runnable() {
            @Override public void run() {
                synchronized (AlarmManagerService.this) { if (pending.get(k) != this) return; if (repeat <= 0) pending.remove(k); }
                try {
                    if (operation != null) operation.send();
                    else listener.doAlarm(new IAlarmCompleteListener.Stub() { @Override public void alarmComplete(android.os.IBinder who) {} });
                } catch (Exception e) { Sys.log("アラームを届けられなかった: " + e); }
                if (repeat > 0) handler().postDelayed(this, repeat);
            }
        };
        synchronized (this) { pending.put(k, r); }
        handler().postDelayed(r, delay);
    }
    @Override public synchronized void remove(PendingIntent operation, IAlarmListener listener) {
        if (operation == null && listener == null) return;
        Runnable r = pending.remove(key(operation, listener));
        if (r != null) handler().removeCallbacks(r);
    }
    @Override public boolean setTime(long millis) { return false; }
    @Override public void setTimeZone(String tz) {}
    @Override public AlarmManager.AlarmClockInfo getNextAlarmClock(int userId) { return null; }
    @Override public boolean canScheduleExactAlarms(String pkg) { return true; }
    @Override public boolean hasScheduleExactAlarm(String pkg, int userId) { return true; }
    // step51
    @Override public synchronized void removeAll(String pkg) {
        for (Runnable r : pending.values()) handler().removeCallbacks(r);
        pending.clear();
    }
    @Override public long getNextWakeFromIdleTime() { return Long.MAX_VALUE; }
    // --- step56k: 優先の目覚ましの間隔（本物の設定の既定は 9 分）
    @Override public long getPrioritizedAlarmDelay() { return 9 * 60 * 1000L; }
}
