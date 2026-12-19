package com.example.wintest;

import android.app.Activity;
import android.os.Bundle;
import android.os.Handler;
import android.widget.TextView;

public class Second extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        TextView t = new TextView(this); t.setText("second"); setContentView(t);
        new Handler().postDelayed(this::finish, 600);
    }
}
