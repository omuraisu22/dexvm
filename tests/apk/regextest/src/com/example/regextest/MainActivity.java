package com.example.regextest;
import android.app.Activity; import android.os.Bundle; import android.util.Log;
public class MainActivity extends Activity {
  @Override protected void onCreate(Bundle s) { super.onCreate(s);
    long t = System.currentTimeMillis();
    try { for (String l : Cases.run()) Log.i("R", l); } catch (Throwable e) { Log.e("R", "FAIL " + e); }
    Log.i("R", "done " + (System.currentTimeMillis() - t) + "ms");
    new Thread(() -> { try { for (String l : Cases.run()) Log.i("RT", l); Log.i("RT", "thread done"); } catch (Throwable e) { Log.e("RT", "FAIL " + e); } }).start();
  }
}
