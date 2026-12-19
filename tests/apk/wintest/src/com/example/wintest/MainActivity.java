package com.example.wintest;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.util.Log;
import android.widget.TextView;

public class MainActivity extends Activity {
    int n = 0; TextView tv; final Handler h = new Handler();
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        tv = new TextView(this); tv.setTextSize(30); tv.setText("start"); setContentView(tv);
        h.postDelayed(this::step, 800);
    }
    void step() {
        n++;
        if (n <= 6) {
            final AlertDialog d = new AlertDialog.Builder(this).setTitle("dialog " + n).setMessage("hello").create();
            d.show();
            h.postDelayed(() -> { d.dismiss(); tv.setText("after dialog " + n); Log.i("WT", "dismissed " + n); h.postDelayed(this::step, 400); }, 500);
        } else if (n <= 9) {
            startActivity(new Intent(this, Second.class));
            h.postDelayed(this::step, 1500);
        } else {
            tv.setText("end " + n); Log.i("WT", "end");
        }
    }
    @Override protected void onResume() { super.onResume(); if (tv != null) tv.setText("resumed " + n); Log.i("WT", "resumed " + n); }
}
