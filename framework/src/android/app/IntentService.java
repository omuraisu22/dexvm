package android.app;
import android.content.Intent;
public abstract class IntentService extends Service {
    public IntentService(String name) {}
    public void setIntentRedelivery(boolean b) {}
    @Override public int onStartCommand(Intent i, int flags, int id) { onHandleIntent(i); stopSelf(id); return START_NOT_STICKY; }
    @Override public android.os.IBinder onBind(Intent i) { return null; }
    protected abstract void onHandleIntent(Intent i);
}
