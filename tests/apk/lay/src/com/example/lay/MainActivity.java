package com.example.lay;

import android.app.Activity;
import android.os.Bundle;
import android.view.View;
import android.widget.TextView;
import android.widget.ImageView;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ImageDecoder;
import android.os.Looper;

public class MainActivity extends Activity {
    FlowLayout flow; SquareView sq; TextView info;
    int n = 0;
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.main);
        flow = (FlowLayout) findViewById(R.id.flow);
        sq = (SquareView) findViewById(R.id.sq);
        info = (TextView) findViewById(R.id.info);
        findViewById(R.id.add).setOnClickListener(v -> {
            TextView t = new TextView(this);
            t.setText("タグ" + (++n));
            t.setPadding(12, 12, 12, 12);
            t.setBackgroundColor(0xFFC8E6C9);
            FlowLayout.LayoutParams lp = new FlowLayout.LayoutParams(-2, -2);
            lp.setMargins(8, 8, 8, 8);
            flow.addView(t, lp);
            flow.post(this::report);
        });
        flow.post(this::report);
        // android.widget.Toolbar（本物と同じ並べ方: 題名・副題・右に寄せた部品・メニュー）
        android.widget.Toolbar tb = (android.widget.Toolbar) findViewById(R.id.tb);
        tb.setSubtitle("副題");
        tb.setSubtitleTextColor(0xFFC5CAE9);
        tb.getMenu().add("メニュー");
        tb.setOnMenuItemClickListener(it -> { tb.setTitle("押した: " + it.getTitle()); return true; });
        // 画像: BitmapFactory（JPEG・大きさだけ先に）と ImageDecoder（WebP・縮める）。裏のスレッドでは Looper が無いこと
        TextView ii = (TextView) findViewById(R.id.imginfo);
        java.util.concurrent.Executors.newSingleThreadExecutor().execute(() -> {
            final boolean bg = Looper.myLooper() == null;
            try {
                byte[] j = java.util.Base64.getDecoder().decode(Pics.JPG);
                BitmapFactory.Options o = new BitmapFactory.Options();
                o.inJustDecodeBounds = true;
                BitmapFactory.decodeByteArray(j, 0, j.length, o);
                final String b1 = o.outWidth + "x" + o.outHeight + " " + o.outMimeType;
                final Bitmap bm1 = BitmapFactory.decodeStream(new java.io.ByteArrayInputStream(j));
                byte[] w = java.util.Base64.getDecoder().decode(Pics.WEBP);
                final String[] hd = {""};
                final Bitmap bm2 = ImageDecoder.decodeBitmap(ImageDecoder.createSource(java.nio.ByteBuffer.wrap(w)), (d, info, src) -> {
                    hd[0] = info.getSize() + " " + info.getMimeType(); d.setTargetSize(60, 34); });
                runOnUiThread(() -> {
                    ((ImageView) findViewById(R.id.img1)).setImageBitmap(bm1);
                    ((ImageView) findViewById(R.id.img2)).setImageBitmap(bm2);
                    ii.setText("bg=" + bg + " ui=" + (Looper.myLooper() != null) + " / " + b1 + " / " + bm1.getWidth() + "x" + bm1.getHeight()
                        + " / " + hd[0] + " → " + bm2.getWidth() + "x" + bm2.getHeight());
                });
            } catch (Exception e) { runOnUiThread(() -> ii.setText("例外 " + e)); }
        });
    }
    void report() {
        View c0 = flow.getChildAt(0);
        info.setText("flow " + flow.getWidth() + "x" + flow.getHeight() + " 行" + flow.rows
            + " / 子1 " + c0.getLeft() + "," + c0.getTop() + " " + c0.getWidth() + "x" + c0.getHeight()
            + " / 子数 " + flow.getChildCount()
            + " / sq " + sq.getWidth() + "x" + sq.getHeight() + " 大きさ変化" + sq.sizes);
    }
}
