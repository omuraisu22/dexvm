package com.example.jittest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;

/** JIT の確かめ: 数と配列の命令をいろいろ使うメソッドを何度も呼び、答えを出す（JIT あり・なしで同じになること） */
public class MainActivity extends Activity {
    static int ints(int a, int b) {
        int r = a + b; r ^= a - b; r += a * b;
        if (b != 0) { r += a / b; r ^= a % b; }
        r += (a << (b & 7)) ^ (a >> 3) ^ (a >>> 5);
        r += -a + ~b + (a & b) + (a | b);
        r += a / -1 + a % -1;
        r += (byte) a + (char) b + (short) (a * 3);
        r = r * 7 / 3 % 1000003;
        r += 100 - a; r += a * 255; r += a / 7; r += a % 9; r ^= a << 2;
        return r;
    }
    static long longs(long a, long b) {
        long r = a + b; r ^= a - b; r += a * b;
        if (b != 0) { r += a / b; r ^= a % b; }
        r += (a << (int) (b & 63)) ^ (a >> 3) ^ (a >>> 5);
        r += -a + ~b + (a & b) + (a | b);
        r += a / -1L;
        r += (a < b ? 1 : 0) + (a == b ? 2 : 0) + (a > b ? 4 : 0);
        return r + (int) a + (long) (int) b;
    }
    static float floats(float a, float b) {
        float r = a + b; r *= a - b; r = r / (b == 0 ? 1 : b);
        r += -a; r += (float) (int) a + (float) (long) b;
        r += (a < b ? 1f : 0f) + (a > b ? 2f : 0f) + (a == b ? 4f : 0f);
        r += (float) (double) a;
        return r;
    }
    static double doubles(double a, double b) {
        double r = a + b; r *= a - b; r = r / (b == 0 ? 1 : b);
        r += -a; r += (double) (int) a + (double) (long) b + (double) (float) b;
        r += (a < b ? 1 : 0) + (a > b ? 2 : 0) + (a == b ? 4 : 0) + (a <= b ? 8 : 0);
        return r;
    }
    static int conv(double d, float f) {
        return (int) d + (int) f + (int) (long) d + (int) ((long) f >> 3);
    }
    static int sw(int x) {
        switch (x) {
            case 0: return 10; case 1: return 11; case 2: return 15; case 3: return 99;
            case 4: return -4; case 5: return 55; case 6: return 6;
            default: break;
        }
        switch (x * 1000) {
            case 7000: return 7; case 50000: return 500; case -3000: return -3;
            case 123000: return 1; default: return x * 2;
        }
    }
    static long arrays(int[] ia, long[] la, byte[] ba, char[] ca, short[] sa, boolean[] za, float[] fa, double[] da) {
        long s = 0;
        for (int i = 0; i < ia.length; i++) { ia[i] = ia[i] * 3 + i; s += ia[i]; }
        for (int i = 0; i < la.length; i++) { la[i] += (long) i << 33; s ^= la[i]; }
        for (int i = 0; i < ba.length; i++) { ba[i] = (byte) (ba[i] + 77); s += ba[i]; }
        for (int i = 0; i < ca.length; i++) { ca[i] = (char) (ca[i] + 60000); s += ca[i]; }
        for (int i = 0; i < sa.length; i++) { sa[i] = (short) (sa[i] - 30000); s += sa[i]; }
        for (int i = 0; i < za.length; i++) { za[i] = !za[i]; s += za[i] ? 1 : 2; }
        for (int i = 0; i < fa.length; i++) { fa[i] = fa[i] * 1.5f; s += (long) fa[i]; }
        for (int i = 0; i < da.length; i++) { da[i] = da[i] / 3; s += (long) (da[i] * 100); }
        return s;
    }
    static int bounds(int[] a, int i) {
        try { return a[i] + 1; } catch (ArrayIndexOutOfBoundsException e) { return -100; }
    }
    static int divz(int a, int b) {
        try { return a / b; } catch (ArithmeticException e) { return -200; }
    }
    static int nul(int[] a) {
        try { return a.length; } catch (NullPointerException e) { return -300; }
    }
    static boolean same(Object a, Object b) { return a == b; }
    static int sum2d(int[][] m) {
        int s = 0;
        for (int i = 0; i < m.length; i++) { int[] row = m[i]; for (int j = 0; j < row.length; j++) s += row[j]; }
        return s;
    }
    static int longLoop(int n) {
        int h = 1;
        for (int i = 0; i < n; i++) h = h * 1103515245 + 12345;
        return h;
    }

    @Override protected void onCreate(Bundle bundle) {
        super.onCreate(bundle);
        long ci = 0, cl = 0, cc = 0, cs = 0, ca = 0, cx = 0;
        double cf = 0, cd = 0;
        int[] vals = { 0, 1, -1, 2, 7, 13, -13, 100, 65535, 65536, Integer.MAX_VALUE, Integer.MIN_VALUE, 123456789, -987654321 };
        for (int round = 0; round < 300; round++) {
            for (int x : vals) for (int y : vals) {
                ci = ci * 31 + ints(x + round, y);
                cl = cl * 31 + longs((long) x * round + x, (long) y << (round & 31));
            }
            float[] fv = { 0f, 1.5f, -2.25f, 1e20f, -1e-20f, Float.NaN, Float.POSITIVE_INFINITY, 3e9f, -3e9f };
            for (float x : fv) for (float y : fv) {
                float r = floats(x + round, y);
                cf += Float.isNaN(r) ? 7 : (Float.isInfinite(r) ? 3 : r % 1000);
                double rd = doubles(x * 1.0 + round, y);
                cd += Double.isNaN(rd) ? 7 : (Double.isInfinite(rd) ? 3 : rd % 1000);
                cc += conv(x * 1e10 + round, y);
            }
            for (int k = -5; k < 130; k++) cs += sw(k) * (round + 1);
            int n = 10 + round % 7;
            int[] ia = new int[n]; long[] la = new long[n]; byte[] ba = new byte[n]; char[] ch = new char[n];
            short[] sa = new short[n]; boolean[] za = new boolean[n]; float[] fa = new float[n]; double[] da = new double[n];
            for (int i = 0; i < n; i++) { ia[i] = i * round; la[i] = i - round; ba[i] = (byte) (i * 50); ch[i] = (char) (i * 9000); sa[i] = (short) (i * 7000); za[i] = (i & 1) == 0; fa[i] = i * 0.75f; da[i] = i * 1.25; }
            ca = ca * 31 + arrays(ia, la, ba, ch, sa, za, fa, da);
            ca = ca * 31 + arrays(ia, la, ba, ch, sa, za, fa, da);
            cx += bounds(ia, round % 20) + divz(round, round % 3) + nul(round % 5 == 0 ? null : ia);
            cx += same(ia, ia) ? 1 : 0; cx += same(ia, la) ? 10 : 0; cx += same(null, null) ? 100 : 0;
            int[][] m = { ia, { 1, 2, 3 }, new int[round % 4] };
            cx += sum2d(m);
        }
        Log.i("R", "JT ints=" + ci);
        Log.i("R", "JT longs=" + cl);
        Log.i("R", "JT floats=" + cf);
        Log.i("R", "JT doubles=" + cd);
        Log.i("R", "JT conv=" + cc);
        Log.i("R", "JT switch=" + cs);
        Log.i("R", "JT arrays=" + ca);
        Log.i("R", "JT misc=" + cx);
        Log.i("R", "JT loop=" + longLoop(3000000));
        Log.i("R", "JT done");
    }
}
