package com.example.loadtest;

import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.os.Bundle;
import android.os.Handler;
import android.util.Log;
import android.view.LayoutInflater;
import android.view.View;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;

// NewPipe の一覧の読み込みに似せた負荷: JSON・例外（長い文）・一覧の項目を XML から作っては捨てる・小さな絵
public class MainActivity extends Activity {
    LinearLayout list; Handler h = new Handler(); int round = 0;
    static String longText(int n) { StringBuilder sb = new StringBuilder(); for (int i = 0; i < n; i++) sb.append("id=0x7f14").append(i % 1000).append(" style/Base.V").append(i % 35).append(".LightTheme, "); return sb.toString(); }
    void deep(int d, String msg) { if (d > 0) { deep(d - 1, msg); return; } throw new UnsupportedOperationException("Failed to resolve attribute at index 0: theme={" + msg + "}"); }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        ScrollView sv = new ScrollView(this); list = new LinearLayout(this); list.setOrientation(LinearLayout.VERTICAL); sv.addView(list); setContentView(sv);
        final String msg = longText(60);
        Runnable r = new Runnable() { public void run() {
            try {
                StringBuilder sb = new StringBuilder("{\"items\":[");
                for (int i = 0; i < 300; i++) { if (i > 0) sb.append(','); sb.append("{\"title\":\"動画 ").append(round).append('_').append(i).append(" の題名\",\"views\":").append(i * 13).append("}"); }
                JSONArray a = new JSONObject(sb.append("]}").toString()).getJSONArray("items");
                list.removeAllViews();
                LayoutInflater inf = LayoutInflater.from(MainActivity.this);
                int exc = 0;
                for (int i = 0; i < 60; i++) {
                    View v = inf.inflate(R.layout.item, list, false);
                    ((TextView) v.findViewById(R.id.title)).setText(a.getJSONObject(i).getString("title"));
                    ((TextView) v.findViewById(R.id.up)).setText("ch " + i);
                    ((TextView) v.findViewById(R.id.meta)).setText(a.getJSONObject(i).getInt("views") + " 回");
                    Bitmap bm = Bitmap.createBitmap(32, 18, Bitmap.Config.ARGB_8888); new Canvas(bm).drawColor(Color.rgb(i * 4, 100, 200));
                    ((ImageView) v.findViewById(R.id.thumb)).setImageBitmap(bm);
                    try { deep(40, msg); } catch (UnsupportedOperationException e) { Log.w("LT", "Failed to inflate", e); exc++; }
                    list.addView(v);
                }
                Log.i("LT", "round " + round + " views=" + list.getChildCount() + " exc=" + exc);
            } catch (Exception e) { Log.e("LT", "err " + e); }
            if (++round < 25) h.postDelayed(this, 1500);
            else Log.i("LT", "done");
        } };
        h.postDelayed(r, 1000);
    }
}
