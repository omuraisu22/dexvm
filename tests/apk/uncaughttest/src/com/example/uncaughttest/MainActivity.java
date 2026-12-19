package com.example.uncaughttest;
import android.app.Activity;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.widget.TextView;
// 受け止められなかった例外の試験（本物の Android と同じなら）:
// run 1: アプリ自身の係（前の係へ回す）+ ほかのスレッドで例外 → アプリの係のログ → アプリが落ちて終わる
// run 2: 主のスレッドで例外（Handler.post の中）→ 落ちて終わる
// run 3: アプリの係が飲み込む（前の係へ回さない）+ ほかのスレッドで例外 → アプリは動き続け、2 秒後に System.exit(0)
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        SharedPreferences p = getSharedPreferences("r", MODE_PRIVATE);
        final int n = p.getInt("n", 0) + 1;
        p.edit().putInt("n", n).commit();
        Log.i("uncaughttest", "run " + n + " default=" + (Thread.getDefaultUncaughtExceptionHandler() != null
                ? Thread.getDefaultUncaughtExceptionHandler().getClass().getName() : "null"));
        TextView t = new TextView(this); t.setText("run " + n); setContentView(t);
        final Handler h = new Handler(Looper.getMainLooper());
        if (n == 1) {
            final Thread.UncaughtExceptionHandler prev = Thread.getDefaultUncaughtExceptionHandler();
            Thread.setDefaultUncaughtExceptionHandler((th, e) -> {
                Log.i("uncaughttest", "own handler: " + th.getName() + " " + e.getMessage());
                if (prev != null) prev.uncaughtException(th, e);
            });
            h.postDelayed(() -> new Thread(() -> { throw new IllegalStateException("bg boom"); }, "boom").start(), 500);
            h.postDelayed(() -> Log.i("uncaughttest", "STILL ALIVE run 1 (wrong)"), 3000);
        } else if (n == 2) {
            h.postDelayed(() -> { throw new IllegalArgumentException("main boom"); }, 500);
            h.postDelayed(() -> Log.i("uncaughttest", "STILL ALIVE run 2 (wrong)"), 3000);
        } else if (n == 3) {
            Thread.setDefaultUncaughtExceptionHandler((th, e) -> Log.i("uncaughttest", "swallowed: " + e.getMessage()));
            h.postDelayed(() -> new Thread(() -> { throw new IllegalStateException("bg boom 3"); }, "boom3").start(), 500);
            h.postDelayed(() -> { Log.i("uncaughttest", "STILL ALIVE run 3 (right)"); System.exit(0); }, 2500);
        }
    }
}
