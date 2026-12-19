package com.example.jitbench;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;

/** JIT の試算用: 数と配列だけで回るループ（hot）を時間を測って何度か回す */
public class MainActivity extends Activity {
    static int hot(int[] a, int rounds) {
        int h = 0;
        for (int k = 0; k < rounds; k++) {
            for (int i = 0; i < a.length; i++) {
                h = 31 * h + a[i];
                h ^= h >>> 7;
            }
        }
        return h;
    }

    static int tiny(int x) { return (x & 0xff) + 1; }
    static int mid(int[] a, int x) { int s = 0; for (int i = 0; i < 8; i++) s += a[(x + i) & 7] * i; return s; }
    static int tinyLoop(int n) { int s = 0; for (int i = 0; i < n; i++) s += tiny(i); return s; }
    static int midLoop(int[] a, int n) { int s = 0; for (int i = 0; i < n; i++) s += mid(a, i); return s; }
    static class Box { int v; int inc(int d) { v += d; return v; } }
    static int calls(Box b, int n) {
        int s = 0;
        for (int i = 0; i < n; i++) s ^= b.inc(i & 7);
        return s;
    }
    static int allocs(int n) {
        int s = 0;
        for (int i = 0; i < n; i++) { Box b = new Box(); b.v = i; s += b.v; }
        return s;
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        int[] a = new int[1000];
        for (int i = 0; i < a.length; i++) a[i] = i * 7 + 3;
        for (int t = 0; t < 3; t++) {
            long t0 = System.nanoTime();
            int r = hot(a, 200);
            long ms = (System.nanoTime() - t0) / 1000000;
            Log.i("R", "JB hot rounds=200 n=1000 result=" + r + " ms=" + ms);
            t0 = System.nanoTime(); r = tinyLoop(200000);
            Log.i("R", "JB tiny n=200000 result=" + r + " ms=" + (System.nanoTime() - t0) / 1000000);
            t0 = System.nanoTime(); r = midLoop(a, 100000);
            Log.i("R", "JB mid n=100000 result=" + r + " ms=" + (System.nanoTime() - t0) / 1000000);
            t0 = System.nanoTime(); r = calls(new Box(), 200000);
            Log.i("R", "JB calls n=200000 result=" + r + " ms=" + (System.nanoTime() - t0) / 1000000);
            t0 = System.nanoTime(); r = allocs(200000);
            Log.i("R", "JB allocs n=200000 result=" + r + " ms=" + (System.nanoTime() - t0) / 1000000);
        }
    }
}
