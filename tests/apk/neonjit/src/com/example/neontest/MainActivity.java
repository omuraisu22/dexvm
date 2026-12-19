package com.example.neontest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;

public class MainActivity extends Activity {
    static void log(String s) { Log.i("NE", s); }
    interface T { Object run() throws Throwable; }
    static void t(String name, T t) {
        try { log(name + " = " + t.run()); } catch (Throwable e) { log(name + " ! " + e); }
    }
    static native int neonOnce();
    static native int neonLoop(int n);     // 間違えた数 * 1000 + 試験の数
    static native long neonBench(int n);
    static native int cryptoLoop(int n);
    static native int fuzzCheck(int rounds);   // 命令ごとの答えを解釈の答えと比べる（違った数）

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        t("load", () -> { System.loadLibrary("neon"); System.loadLibrary("crypto2"); System.loadLibrary("fuzz"); return "ok"; });
        t("once", () -> neonOnce());
        t("loop", () -> { long t0 = System.nanoTime(); int r = neonLoop(60); return r + " in " + (System.nanoTime() - t0) / 1000000 + "ms"; });
        t("crypto", () -> cryptoLoop(60));
        t("bench", () -> { long t0 = System.nanoTime(); long r = neonBench(200); return r + " in " + (System.nanoTime() - t0) / 1000000 + "ms"; });
        t("once2", () -> neonOnce());
        t("fuzz", () -> { long t0 = System.nanoTime(); int r = fuzzCheck(45); return r + " in " + (System.nanoTime() - t0) / 1000000 + "ms"; });
        log("DONE");
    }
}
