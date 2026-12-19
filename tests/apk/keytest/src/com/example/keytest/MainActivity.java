package com.example.keytest;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.os.Bundle;
import android.util.Log;
import android.view.KeyEvent;
import android.view.View;

public class MainActivity extends Activity {
    static class KeyView extends View {
        KeyView(Context c) { super(c); setFocusable(true); setFocusableInTouchMode(true); }
        @Override protected void onDraw(Canvas c) { c.drawColor(Color.rgb(30, 90, 60)); }
        @Override public boolean onKeyDown(int code, KeyEvent e) {
            Log.i("KT", "down " + code + " char=" + (char) e.getUnicodeChar() + " shift=" + e.isShiftPressed());
            return true;
        }
        @Override public boolean onKeyUp(int code, KeyEvent e) { return true; }
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        KeyView v = new KeyView(this);
        setContentView(v);
        v.requestFocus();
        Log.i("KT", "ready");
    }
}
