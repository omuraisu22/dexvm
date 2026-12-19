package com.example.jointest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.util.ArrayList;

// スレッドの上限と、動けなくなったスレッドの join を確かめる（step56）
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        new Thread(this::test, "jointest").start();
    }
    void test() {
        // 1) 短いスレッドを 6 本: 全部 join で戻ること（動けなくなった番号の Worker があっても）
        ArrayList<Thread> a = new ArrayList<>();
        for (int i = 0; i < 6; i++) { final int k = i; Thread t = new Thread(() -> { try { Thread.sleep(300); } catch (InterruptedException e) {} Log.i("JT", "short " + k + " ran"); }, "short-" + i); t.start(); a.add(t); }
        int joined = 0;
        for (Thread t : a) { try { t.join(); joined++; } catch (InterruptedException e) {} }
        Log.i("JT", "short joined " + joined);
        // 2) 3 秒眠るスレッドを 100 本: 上限を超えた分は OutOfMemoryError で作れない
        ArrayList<Thread> b = new ArrayList<>();
        int started = 0, failed = 0;
        for (int i = 0; i < 100; i++) {
            Thread t = new Thread(() -> { try { Thread.sleep(3000); } catch (InterruptedException e) {} }, "long-" + i);
            try { t.start(); started++; b.add(t); } catch (OutOfMemoryError e) { failed++; if (failed == 1) Log.i("JT", "OOM: " + e.getMessage()); }
        }
        Log.i("JT", "long started " + started + " failed " + failed);
        int j2 = 0;
        for (Thread t : b) { try { t.join(); j2++; } catch (InterruptedException e) {} }
        Log.i("JT", "long joined " + j2);
        // 3) 上限のあとでも、また作れる
        Thread c = new Thread(() -> Log.i("JT", "after ran"), "after");
        c.start(); try { c.join(); } catch (InterruptedException e) {}
        Log.i("JT", "DONE");
    }
}
