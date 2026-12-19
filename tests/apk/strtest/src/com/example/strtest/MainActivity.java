package com.example.strtest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.util.ArrayList;
public class MainActivity extends Activity {
    static ArrayList<String> keep = new ArrayList<>();
    static String pad(int n) { StringBuilder b = new StringBuilder(); for (int i = 0; i < n; i++) b.append('x'); return b.toString(); }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        String big = pad(4000);
        char[] cs = big.toCharArray();
        String mode = "ABCDEFG";
        for (char m : mode.toCharArray()) {
            int before = keep.size();
            StringBuilder sb = new StringBuilder(big);
            for (int i = 0; i < 3000; i++) {
                String s;
                switch (m) {
                    case 'A': sb.setLength(0); sb.append("key").append(i); s = sb.toString(); break;
                    case 'B': sb.setLength(0); for (char c : ("k" + i).toCharArray()) sb.append(c); s = sb.toString(); break;
                    case 'C': sb.delete(0, sb.length()); sb.append("key").append(i); s = sb.toString(); break;
                    case 'D': s = new String(cs, i, 5); break;
                    case 'E': s = big.substring(i, i + 5); break;
                    case 'F': sb.append("k" + i); s = sb.toString(); sb.setLength(0); sb.append(big); break;
                    default: s = ("k" + i + big).substring(0, 6).trim(); break;
                }
                keep.add(s);
            }
            Log.i("ST", m + " " + (keep.size() - before));
        }
        Log.i("ST", "done " + keep.size());
        // ここで片付けを起こすために物を作る
        ArrayList<Object> junk = new ArrayList<>();
        for (int i = 0; i < 40000; i++) { junk.add(new Object()); if (junk.size() > 1000) junk.clear(); }
        Log.i("ST", "end");
    }
}
