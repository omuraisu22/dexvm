package com.example.restarttest;
import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.widget.TextView;
// 再起動の試験: 1 回目は「起動し直す」頼みを出してから自分を終わらせる（ProcessPhoenix と同じやり方）。
// 2 回目は System.exit ではなく killProcess(myPid) で、3 回目はそのまま動き続ける
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        SharedPreferences p = getSharedPreferences("r", MODE_PRIVATE);
        final int n = p.getInt("n", 0) + 1;
        p.edit().putInt("n", n).commit();
        Log.i("restarttest", "run " + n + " pid " + android.os.Process.myPid());
        TextView t = new TextView(this); t.setText("run " + n); setContentView(t);
        if (n >= 3) { Log.i("restarttest", "RESTART OK"); return; }
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            Intent i = getPackageManager().getLaunchIntentForPackage(getPackageName());
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
            startActivity(i);
            Log.i("restarttest", "exiting " + n);
            if (n == 1) Runtime.getRuntime().exit(0);
            else android.os.Process.killProcess(android.os.Process.myPid());
            Log.i("restarttest", "STILL RUNNING AFTER EXIT " + n);
        }, 1000);
    }
}
