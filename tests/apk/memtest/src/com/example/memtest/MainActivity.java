package com.example.memtest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

// 大きな JSON の文字列を作っては読み捨てるのを繰り返して、メモリが戻るかを見る
public class MainActivity extends Activity {
    static String big(int n, int round) {
        StringBuilder sb = new StringBuilder();
        sb.append("{\"items\":[");
        for (int i = 0; i < n; i++) {
            if (i > 0) sb.append(',');
            sb.append("{\"id\":\"v").append(round).append('_').append(i).append("\",\"title\":\"動画のタイトル ").append(i)
              .append(" とても長い説明文がここに入ります abcdefghijklmnopqrstuvwxyz\",\"views\":").append(i * 37)
              .append(",\"thumb\":\"https://example.invalid/vi/").append(i).append("/hqdefault.jpg\",\"tags\":[\"a\",\"b\",\"c\"]}");
        }
        sb.append("]}");
        return sb.toString();
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        TextView tv = new TextView(this); tv.setText("memtest"); setContentView(tv);
        new Thread(() -> {
            Pattern p = Pattern.compile("\"id\":\"(v\\d+_\\d+)\"");
            List<Object> keep = new ArrayList<>();
            for (int r = 0; r < 12; r++) {
                try {
                    String s = big(6000, r);
                    JSONObject o = new JSONObject(s);
                    JSONArray a = o.getJSONArray("items");
                    int sum = 0;
                    for (int i = 0; i < a.length(); i++) sum += a.getJSONObject(i).getInt("views");
                    Matcher m = p.matcher(s); int c = 0; while (m.find()) c++;
                    String[] parts = s.split(",");
                    byte[] u = s.getBytes("UTF-8");
                    String back = new String(u, "UTF-8");
                    // 循環する参照（Java では消えるが、数え方式だと残る）
                    for (int i = 0; i < 2000; i++) { Object[] x = new Object[1]; Object[] y = new Object[]{x}; x[0] = y; }
                    keep.add(a.getJSONObject(0).getString("id"));
                    Log.i("MT", "round " + r + " len=" + s.length() + " sum=" + sum + " ids=" + c + " parts=" + parts.length + " bytes=" + u.length + " same=" + back.equals(s));
                    Thread.sleep(3000);
                } catch (Exception e) { Log.e("MT", "err " + e); }
            }
            Log.i("MT", "done " + keep.size());
        }).start();
    }
}
