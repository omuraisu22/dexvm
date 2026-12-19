package arr;

import java.util.Arrays;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;

public class Arr {
    static long h(long a, long v) { return a * 31 + v; }
    public static void main(String[] x) throws Exception {
        byte[] b = new byte[300];
        for (int i = 0; i < b.length; i++) b[i] = (byte) (i * 7 - 100);
        long hb = 0; for (byte v : b) hb = h(hb, v);
        System.out.println("byte " + b[0] + " " + b[33] + " " + b[299] + " " + hb);
        b[5] += 200; b[6] = (byte) 255; b[7]++;
        System.out.println("byte2 " + b[5] + " " + b[6] + " " + b[7] + " " + (b[6] & 0xff));
        boolean[] z = new boolean[9]; z[3] = true; z[8] = !z[3];
        System.out.println("bool " + z[3] + " " + z[8] + " " + Arrays.toString(z));
        char[] c = new char[4]; c[0] = 0xffff; c[1] = 'あ'; c[2] = (char) -1; c[3] = (char) (c[1] + 1);
        System.out.println("char " + (int) c[0] + " " + (int) c[1] + " " + (int) c[2] + " " + c[3]);
        short[] s = { -32768, 32767, -1, 1234 }; s[3] *= 100;
        System.out.println("short " + Arrays.toString(s));
        int[] in = { Integer.MIN_VALUE, Integer.MAX_VALUE, -1, 0 }; in[3] = in[0] - 1;
        System.out.println("int " + Arrays.toString(in));
        float[] f = { 1.5f, -0.0f, Float.NaN, Float.MAX_VALUE, Float.MIN_VALUE, -3.25f };
        System.out.println("float " + Arrays.toString(f) + " " + Float.floatToRawIntBits(f[1]) + " " + Float.floatToRawIntBits(f[5]));
        long[] l = { Long.MIN_VALUE, Long.MAX_VALUE, -1L, 1L << 40 };
        System.out.println("long " + Arrays.toString(l));
        double[] d = { Math.PI, -0.0, Double.NaN, 1e300 };
        System.out.println("double " + Arrays.toString(d));
        // arraycopy (overlapping) and clone
        int[] a = new int[10]; for (int i = 0; i < 10; i++) a[i] = i - 3;
        System.arraycopy(a, 0, a, 2, 7); System.out.println("copy1 " + Arrays.toString(a));
        System.arraycopy(a, 3, a, 0, 7); System.out.println("copy2 " + Arrays.toString(a));
        byte[] bc = b.clone(); bc[0] = 9; System.out.println("clone " + b[0] + " " + bc[0] + " " + bc[299] + " " + bc.length);
        char[] cc = c.clone(); System.out.println("cclone " + (int) cc[0] + " " + cc[3]);
        long[][] ll = new long[3][4]; ll[2][3] = -5; System.out.println("multi " + ll[2][3] + " " + ll[0].length);
        Arrays.fill(b, (byte) -2); System.out.println("fill " + b[0] + " " + b[299]);
        int[] so = { 5, -3, 9, 0, -100 }; Arrays.sort(so); System.out.println("sort " + Arrays.toString(so));
        // strings and buffers
        String str = "日本語 abc é";
        byte[] u = str.getBytes("UTF-8");
        System.out.println("utf8 " + Arrays.toString(u) + " " + new String(u, "UTF-8"));
        char[] tc = str.toCharArray(); System.out.println("chars " + tc.length + " " + new String(tc, 1, 3) + " " + String.valueOf(tc));
        ByteBuffer bb = ByteBuffer.wrap(new byte[16]).order(ByteOrder.LITTLE_ENDIAN);
        bb.putInt(-2).putShort((short) -3).putLong(0x0102030405060708L);
        byte[] arr = bb.array(); System.out.println("bb " + Arrays.toString(arr));
        ByteBuffer rb = ByteBuffer.wrap(arr).order(ByteOrder.LITTLE_ENDIAN);
        System.out.println("bbr " + rb.getInt() + " " + rb.getShort() + " " + Long.toHexString(rb.getLong()));
        StringBuilder sb = new StringBuilder(); sb.append(new char[]{'x', 'y'}); sb.append(tc, 0, 2); System.out.println("sb " + sb);
        int[] big = new int[1 << 20]; big[(1 << 20) - 1] = 42; System.out.println("big " + big[(1 << 20) - 1] + " " + big.length);
        System.out.println("done");
    }
}
