package com.example.sttest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        StackTraceElement[] st = inner();
        Log.i("ST", "len=" + st.length);
        for (int i = 0; i < Math.min(4, st.length); i++) Log.i("ST", i + ": " + st[i]);
        Log.i("ST", "DONE");
    }
    static StackTraceElement[] inner() { return Thread.currentThread().getStackTrace(); }
}
