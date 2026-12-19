package android.util;

import java.io.UnsupportedEncodingException;

/** android.util.Base64（本物と同じ flags: 既定は 76 文字ごとに改行・最後にも改行、NO_WRAP・NO_PADDING・URL_SAFE・CRLF） */
public class Base64 {
    public static final int DEFAULT = 0, NO_PADDING = 1, NO_WRAP = 2, CRLF = 4, URL_SAFE = 8, NO_CLOSE = 16;
    private static final char[] STD = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".toCharArray();
    private static final char[] WEB = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_".toCharArray();
    private Base64() {}

    public static byte[] decode(String str, int flags) { return decode(str.getBytes(), flags); }
    public static byte[] decode(byte[] input, int flags) { return decode(input, 0, input.length, flags); }
    public static byte[] decode(byte[] input, int offset, int len, int flags) {
        byte[] out = new byte[len * 3 / 4 + 3];
        int op = 0, acc = 0, n = 0;
        boolean ended = false;
        for (int i = offset; i < offset + len; i++) {
            int c = input[i] & 0xff, v;
            if (c >= 'A' && c <= 'Z') v = c - 'A';
            else if (c >= 'a' && c <= 'z') v = c - 'a' + 26;
            else if (c >= '0' && c <= '9') v = c - '0' + 52;
            else if (c == '+' || c == '-') v = 62;
            else if (c == '/' || c == '_') v = 63;
            else if (c == '=') { ended = true; continue; }
            else if (c == ' ' || c == '\n' || c == '\r' || c == '\t') continue;
            else throw new IllegalArgumentException("bad base-64");
            if (ended) throw new IllegalArgumentException("bad base-64");
            acc = (acc << 6) | v; n++;
            if (n == 4) {
                out[op++] = (byte) (acc >> 16); out[op++] = (byte) (acc >> 8); out[op++] = (byte) acc;
                acc = 0; n = 0;
            }
        }
        if (n == 1) throw new IllegalArgumentException("bad base-64");
        if (n == 2) out[op++] = (byte) (acc >> 4);
        else if (n == 3) { out[op++] = (byte) (acc >> 10); out[op++] = (byte) (acc >> 2); }
        byte[] r = new byte[op];
        System.arraycopy(out, 0, r, 0, op);
        return r;
    }

    public static String encodeToString(byte[] input, int flags) {
        try { return new String(encode(input, flags), "US-ASCII"); } catch (UnsupportedEncodingException e) { throw new AssertionError(e); }
    }
    public static String encodeToString(byte[] input, int offset, int len, int flags) {
        try { return new String(encode(input, offset, len, flags), "US-ASCII"); } catch (UnsupportedEncodingException e) { throw new AssertionError(e); }
    }
    public static byte[] encode(byte[] input, int flags) { return encode(input, 0, input.length, flags); }
    public static byte[] encode(byte[] input, int offset, int len, int flags) {
        char[] tab = (flags & URL_SAFE) != 0 ? WEB : STD;
        boolean pad = (flags & NO_PADDING) == 0, wrap = (flags & NO_WRAP) == 0, crlf = (flags & CRLF) != 0;
        StringBuilder sb = new StringBuilder(len * 4 / 3 + 8);
        int line = 0;
        int i = offset, end = offset + len;
        while (i < end) {
            int b0 = input[i++] & 0xff;
            int b1 = i < end ? input[i] & 0xff : -1; if (b1 >= 0) i++;
            int b2 = (b1 >= 0 && i < end) ? input[i] & 0xff : -1; if (b2 >= 0) i++;
            sb.append(tab[b0 >> 2]);
            sb.append(tab[((b0 & 3) << 4) | (b1 < 0 ? 0 : b1 >> 4)]);
            if (b1 >= 0) sb.append(tab[((b1 & 15) << 2) | (b2 < 0 ? 0 : b2 >> 6)]); else if (pad) sb.append('=');
            if (b2 >= 0) sb.append(tab[b2 & 63]); else if (pad) sb.append('=');
            if (wrap && ++line == 19) { if (crlf) sb.append('\r'); sb.append('\n'); line = 0; }
        }
        if (wrap && line > 0) { if (crlf) sb.append('\r'); sb.append('\n'); }
        byte[] r = new byte[sb.length()];
        for (int k = 0; k < r.length; k++) r[k] = (byte) sb.charAt(k);
        return r;
    }
}
