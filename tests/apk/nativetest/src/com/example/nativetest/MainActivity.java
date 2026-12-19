package com.example.nativetest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.nio.ByteBuffer;

public class MainActivity extends Activity {
    static void log(String s) { Log.i("NT", s); }
    interface T { Object run() throws Throwable; }
    static void t(String name, T t) {
        try { log(name + " = " + t.run()); } catch (Throwable e) { log(name + " ! " + e); }
    }
    static int onloadSeen;                      // JNI_OnLoad が static フィールドに書く
    int counter = 5;                            // ネイティブが読み書きする
    static String hello(String who) { return "hello " + who; }   // ネイティブから呼ぶ
    int twice(int x) { return x * 2; }

    static native int add(int a, int b);
    static native String concat(String a, String b);
    static native int sumArray(int[] a);
    static native void fillBytes(byte[] b, int v);
    static native String callBack(String who);
    native int bump(int by);
    native int callTwice(int x);
    static native void throwIt(String msg);
    static native long fib(int n);
    static native double harmonic(int n);
    static native String sprintfTest(int i, double d, String s);
    static native int directSum(ByteBuffer b);
    static native String[] makeStrings(int n);
    static native long bench(int n);            // 1 秒あたりの命令数を測る用（fib を回す）
    static native int registered(int x);        // RegisterNatives で結ぶ
    static native String mallocTest(int n);
    static native int threadTest(int n);        // pthread_create・pthread_join
    static native int lockTest();
    static native long mix(int n);
    static native long loopBench(int n);               // 4 本で mutex・cond（80000 なら正しい）

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        t("load", () -> { System.loadLibrary("nt"); return "ok"; });
        t("onload", () -> onloadSeen);
        t("add", () -> add(40, 2));
        t("concat", () -> concat("あい", "uえ"));
        t("sumArray", () -> sumArray(new int[]{1, 2, 3, 4, 100}));
        t("fillBytes", () -> { byte[] a = new byte[4]; fillBytes(a, 7); return a[0] + a[1] + a[2] + a[3]; });
        t("callBack", () -> callBack("dexvm"));
        t("bump", () -> bump(10) + "/" + counter);
        t("callTwice", () -> callTwice(21));
        t("throwIt", () -> { try { throwIt("oops"); return "no throw"; } catch (IllegalStateException e) { return "caught " + e.getMessage(); } });
        t("fib", () -> fib(25));
        t("harmonic", () -> String.format("%.6f", harmonic(1000)));
        t("sprintf", () -> sprintfTest(-12, 3.25, "xyz"));
        t("direct", () -> { ByteBuffer bb = ByteBuffer.allocateDirect(8); for (int i = 0; i < 8; i++) bb.put(i, (byte) (i + 1)); return directSum(bb); });
        t("strings", () -> String.join(",", makeStrings(3)));
        t("registered", () -> registered(5));
        t("malloc", () -> mallocTest(1000));
        t("thread", () -> threadTest(3));
        t("lock", () -> lockTest());
        t("mix", () -> Long.toHexString(mix(20000)));
        t("loopBench", () -> { long t0 = System.nanoTime(); long r = loopBench(200); long ms = (System.nanoTime() - t0) / 1000000; return r + " in " + ms + "ms"; });
        t("bench", () -> { long t0 = System.nanoTime(); long r = bench(27); long ms = (System.nanoTime() - t0) / 1000000; return r + " in " + ms + "ms"; });
        log("DONE");
    }
}
