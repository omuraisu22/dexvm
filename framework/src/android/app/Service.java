package android.app;
import android.content.Intent;
import android.os.IBinder;
/** 同じスレッドで動くサービス（dexvm.Services が一生を呼ぶ） */
public abstract class Service extends android.content.ContextWrapper implements android.content.ComponentCallbacks2 {
    public static final int START_STICKY_COMPATIBILITY = 0, START_STICKY = 1, START_NOT_STICKY = 2, START_REDELIVER_INTENT = 3;
    public static final int STOP_FOREGROUND_REMOVE = 1, STOP_FOREGROUND_DETACH = 2, START_FLAG_REDELIVERY = 1, START_FLAG_RETRY = 2;
    public Service() { super(null); }
    public void onCreate() {}
    @Deprecated public void onStart(Intent i, int id) {}
    public int onStartCommand(Intent i, int flags, int id) { onStart(i, id); return START_STICKY; }
    public void onDestroy() {}
    public abstract IBinder onBind(Intent i);
    public boolean onUnbind(Intent i) { return false; }
    public void onRebind(Intent i) {}
    public void onTaskRemoved(Intent i) {}
    public void onConfigurationChanged(android.content.res.Configuration c) {}
    public void onLowMemory() {}
    public void onTrimMemory(int l) {}
    public final Application getApplication() { return (Application) getApplicationContext(); }
    public final void stopSelf() { dexvm.Services.stop(this); }
    public final void stopSelf(int id) { dexvm.Services.stop(this); }
    public final boolean stopSelfResult(int id) { dexvm.Services.stop(this); return true; }
    public final void startForeground(int id, Notification n) {}
    public final void startForeground(int id, Notification n, int type) {}
    public final void stopForeground(boolean remove) {}
    public final void stopForeground(int flags) {}
    public final int getForegroundServiceType() { return 0; }
}
