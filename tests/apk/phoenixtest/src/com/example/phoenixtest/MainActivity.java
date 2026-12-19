package com.example.phoenixtest;
import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.widget.TextView;
import java.util.ArrayList;
// ProcessPhoenix と同じ形の再起動: 別のプロセス（:phoenix）の画面が主のプロセスを終わらせ、次の画面を頼んでから自分も終わる
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        SharedPreferences p = getSharedPreferences("r", MODE_PRIVATE);
        final int n = p.getInt("n", 0) + 1;
        p.edit().putInt("n", n).commit();
        Log.i("phoenixtest", "run " + n);
        TextView t = new TextView(this); t.setText("run " + n); setContentView(t);
        if (n >= 2) { Log.i("phoenixtest", "PHOENIX OK"); return; }
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            Intent next = getPackageManager().getLaunchIntentForPackage(getPackageName());
            next.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
            ArrayList<Intent> list = new ArrayList<>(); list.add(next);
            Intent i = new Intent(this, Phoenix.class);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            i.putParcelableArrayListExtra("restart", list);
            i.putExtra("pid", android.os.Process.myPid());
            startActivity(i);
            Log.i("phoenixtest", "asked phoenix");
        }, 1000);
    }
}
