package com.example.rawsys;
import android.app.Activity; import android.os.Bundle; import android.util.Log;
public class MainActivity extends Activity {
  static native String run(String dir);
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    new Thread(() -> {
      try { System.loadLibrary("rs"); for (String l : run(getFilesDir().getPath()).split("\n")) Log.i("RS", l); }
      catch (Throwable t) { Log.i("RS", "error " + t); }
      Log.i("RS", "RS: done");
    }).start();
  }
}
