package com.example.gotestl;
import android.app.Activity;
import android.app.ActivityManager;
import android.os.Bundle;
import android.util.Log;
public class MainActivity extends Activity {
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    ActivityManager am = (ActivityManager) getSystemService(ACTIVITY_SERVICE);
    ActivityManager.MemoryInfo mi = new ActivityManager.MemoryInfo();
    am.getMemoryInfo(mi);
    Log.i("GO", "lowRam = " + am.isLowRamDevice());
    Log.i("GO", "memoryClass = " + am.getMemoryClass() + " / large " + am.getLargeMemoryClass());
    Log.i("GO", "maxMemory MB = " + (Runtime.getRuntime().maxMemory() >> 20));
    Log.i("GO", "totalMem MB = " + (mi.totalMem >> 20) + " avail " + (mi.availMem >> 20));
    Log.i("GO", "DONE");
  }
}
