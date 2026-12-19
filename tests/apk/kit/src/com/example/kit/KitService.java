package com.example.kit;

import android.app.Service;
import android.content.Intent;
import android.os.Binder;
import android.os.IBinder;
import android.util.Log;

/** Service の作成・開始・結びつけを確かめる */
public class KitService extends Service {
    public class Local extends Binder { public String hello() { return "hello from service"; } }
    @Override public void onCreate() { Log.i("KIT", "ASYNC OK   Service.onCreate"); }
    @Override public int onStartCommand(Intent i, int flags, int startId) {
        Log.i("KIT", "ASYNC OK   Service.onStartCommand id=" + startId + " x=" + i.getStringExtra("x"));
        stopSelf(startId);
        return START_NOT_STICKY;
    }
    @Override public IBinder onBind(Intent i) { return new Local(); }
    @Override public void onDestroy() { Log.i("KIT", "ASYNC OK   Service.onDestroy"); }
}
