package com.example.regex2;
import android.app.Activity; import android.os.Bundle; import android.util.Log;
public class MainActivity extends Activity {
  @Override protected void onCreate(Bundle s) { super.onCreate(s);
    try { for (String l : Cases.run()) Log.i("R2", l); } catch (Throwable e) { Log.e("R2", "FAIL " + e); }
    Log.i("R2", "DONE");
  }
}
