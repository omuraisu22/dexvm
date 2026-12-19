package com.example.timer;

import android.app.Activity;
import android.os.Bundle;
import android.os.Handler;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

// レイアウトの XML を使わず、全部コードで画面を作る例
public class TimerActivity extends Activity {
    private final Handler handler = new Handler();
    private TextView time;
    private Button startStop;
    private boolean running;
    private long startAt, elapsed;
    private final Runnable tick = new Runnable() {
        @Override public void run() {
            show(elapsed + (System.currentTimeMillis() - startAt));
            handler.postDelayed(this, 30);
        }
    };

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER_HORIZONTAL);
        root.setPadding(32, 64, 32, 32);
        time = new TextView(this);
        time.setTextSize(56);
        time.setText("00:00.00");
        root.addView(time);
        LinearLayout row = new LinearLayout(this);
        startStop = new Button(this);
        startStop.setText("スタート");
        startStop.setOnClickListener(v -> toggle());
        Button reset = new Button(this);
        reset.setText("リセット");
        reset.setOnClickListener(v -> { elapsed = 0; startAt = System.currentTimeMillis(); show(0); });
        row.addView(startStop);
        row.addView(reset);
        root.addView(row);
        setContentView(root);
    }

    private void toggle() {
        if (running) {
            handler.removeCallbacks(tick);
            elapsed += System.currentTimeMillis() - startAt;
            startStop.setText("スタート");
        } else {
            startAt = System.currentTimeMillis();
            handler.post(tick);
            startStop.setText("ストップ");
        }
        running = !running;
    }

    private void show(long ms) {
        long cs = ms / 10;
        time.setText(two(cs / 6000) + ":" + two(cs / 100 % 60) + "." + two(cs % 100));
    }
    private static String two(long v) { return v < 10 ? "0" + v : String.valueOf(v); }
}
