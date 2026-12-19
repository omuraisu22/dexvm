package com.example.deeptest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
public class MainActivity extends Activity {
    static int max;
    static int f(int n, long a, Object o) {
        max = n;
        long x = a * 3 + n; String s = o == null ? "" : "a";
        return f(n + 1, x, s) + s.length();
    }
    static int g(int n) { max = n; return h(n) + 1; }
    static int h(int n) { return k(n) + 1; }
    static int k(int n) { return n > 100000 ? 0 : new Object().hashCode() * 0 + g(n + 1); }
    static void run(String who) {
        try { f(0, 1, null); } catch (StackOverflowError e) { Log.i("DT", who + " f depth " + max); }
        try { g(0); } catch (StackOverflowError e) { Log.i("DT", who + " ghk depth " + (max * 3)); }
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        run("main");
        Thread t = new Thread(() -> run("thread"));
        t.start();
        try { t.join(); } catch (InterruptedException e) {}
        Log.i("DT", "done");
    }
}
