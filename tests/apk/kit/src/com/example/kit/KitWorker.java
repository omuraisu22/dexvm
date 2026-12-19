package com.example.kit;
import android.content.Context;
import android.util.Log;
import androidx.work.*;
public class KitWorker extends Worker {
    public KitWorker(Context c, WorkerParameters p) { super(c, p); }
    @Override public Result doWork() { Log.i("KIT", "OK   WorkManager worker ran"); return Result.success(); }
}
