package com.example.crashtest;
import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.widget.TextView;
// 終わり方の試験: 1 回目は自分の画面を開くよう頼んでから、ほかのスレッドで受け止めない例外（落ちる → 起動し直さない）。
// 2 回目は何も開かずに System.exit(3)（ふつうの終わり）
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        SharedPreferences p = getSharedPreferences("r", MODE_PRIVATE);
        final int n = p.getInt("n", 0) + 1;
        p.edit().putInt("n", n).commit();
        Log.i("crashtest", "run " + n);
        TextView t = new TextView(this); t.setText("run " + n); setContentView(t);
        if (n > 2) return;
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            if (n == 1) {
                Intent i = getPackageManager().getLaunchIntentForPackage(getPackageName());
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                startActivity(i);
                new Thread(() -> { throw new IllegalStateException("crashtest boom"); }, "boom").start();
            } else {
                Log.i("crashtest", "plain exit");
                System.exit(3);
            }
        }, 1000);
    }
}
