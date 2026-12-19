package com.example.paint;

import android.app.Activity;
import android.app.AlertDialog;
import android.view.Menu;
import android.view.MenuItem;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.os.Bundle;
import android.widget.ImageView;
import android.widget.TextView;

public class MainActivity extends Activity {
    DrawView d;
    boolean thick;
    @Override public boolean onCreateOptionsMenu(Menu m) {
        getMenuInflater().inflate(R.menu.main, m);
        return true;
    }
    @Override public boolean onPrepareOptionsMenu(Menu m) {
        m.findItem(R.id.act_thick).setChecked(thick);
        return true;
    }
    @Override public boolean onOptionsItemSelected(MenuItem it) {
        int id = it.getItemId();
        if (id == R.id.act_clear) {
            new AlertDialog.Builder(this).setTitle("ぜんぶ消しますか？").setMessage("描いた線がなくなります。")
                .setPositiveButton("消す", (dlg, w) -> d.clear())
                .setNegativeButton("やめる", null).show();
            return true;
        }
        if (id == R.id.act_color) {
            final String[] names = {"赤", "青", "緑"};
            final int[] cols = {0xFFE91E63, 0xFF2196F3, 0xFF4CAF50};
            new AlertDialog.Builder(this).setTitle("色")
                .setItems(names, (dlg, w) -> { d.setColor(cols[w]); getActionBar().setSubtitle(names[w] + "で描きます"); }).show();
            return true;
        }
        if (id == R.id.act_thick) { thick = !thick; d.setWidth(thick ? 24 : 10); return true; }
        if (id == R.id.act_about) {
            new AlertDialog.Builder(this).setMessage("DexVM のおえかき（試験用）").setPositiveButton(android.R.string.ok, null).show();
            return true;
        }
        return super.onOptionsItemSelected(it);
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.main);
        d = (DrawView) findViewById(R.id.draw);
        final TextView info = (TextView) findViewById(R.id.info);
        findViewById(R.id.clear).setOnClickListener(v -> d.clear());
        d.listener = n -> info.setText("線の数: " + n);
        // Bitmap に描いて ImageView に出す
        Bitmap bm = Bitmap.createBitmap(80, 80, Bitmap.Config.ARGB_8888);
        Canvas c = new Canvas(bm);
        Paint p = new Paint();
        p.setColor(0xFF9C27B0);
        c.drawCircle(40, 40, 36, p);
        p.setColor(0xFFFFFFFF);
        p.setTextSize(36);
        p.setTextAlign(Paint.Align.CENTER);
        c.drawText("描", 40, 52, p);
        ((ImageView) findViewById(R.id.star)).setOnClickListener(v -> ((ImageView) v).setImageBitmap(bm));
        float dp = getResources().getDisplayMetrics().density;
        info.append("（1dp=" + dp + "px）");
    }
}
