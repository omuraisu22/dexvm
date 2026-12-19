package dexvm.sys.crypto;

import java.io.ByteArrayOutputStream;
import java.security.AlgorithmParameters;
import java.security.Key;
import java.security.SecureRandom;
import java.security.spec.AlgorithmParameterSpec;
import javax.crypto.Cipher;
import javax.crypto.CipherSpi;
import javax.crypto.spec.IvParameterSpec;

/**
 * ChaCha20-Poly1305（RFC 8439。本物の Android は Conscrypt の「ChaCha20/Poly1305/NoPadding」）。
 * Android に入っている BouncyCastle には無いので、ここで Java で書く。https（TlsClient）もこれを使う。
 * 鍵 32 バイト・nonce 12 バイト・確かめの印 16 バイト。
 */
public class ChaCha extends CipherSpi {
    // ---- ChaCha20 ----
    private static int rotl(int v, int c) { return (v << c) | (v >>> (32 - c)); }
    private static int le32(byte[] b, int i) { return (b[i] & 0xff) | (b[i + 1] & 0xff) << 8 | (b[i + 2] & 0xff) << 16 | (b[i + 3] & 0xff) << 24; }

    /** 64 バイトの鍵の流れを 1 つ作る */
    static void block(int[] key8, int counter, int[] nonce3, byte[] out) {
        int x0 = 0x61707865, x1 = 0x3320646e, x2 = 0x79622d32, x3 = 0x6b206574;
        int x4 = key8[0], x5 = key8[1], x6 = key8[2], x7 = key8[3], x8 = key8[4], x9 = key8[5], x10 = key8[6], x11 = key8[7];
        int x12 = counter, x13 = nonce3[0], x14 = nonce3[1], x15 = nonce3[2];
        int j0 = x0, j1 = x1, j2 = x2, j3 = x3, j4 = x4, j5 = x5, j6 = x6, j7 = x7, j8 = x8, j9 = x9, j10 = x10, j11 = x11, j12 = x12, j13 = x13, j14 = x14, j15 = x15;
        for (int r = 0; r < 10; r++) {
            x0 += x4; x12 = rotl(x12 ^ x0, 16); x8 += x12; x4 = rotl(x4 ^ x8, 12); x0 += x4; x12 = rotl(x12 ^ x0, 8); x8 += x12; x4 = rotl(x4 ^ x8, 7);
            x1 += x5; x13 = rotl(x13 ^ x1, 16); x9 += x13; x5 = rotl(x5 ^ x9, 12); x1 += x5; x13 = rotl(x13 ^ x1, 8); x9 += x13; x5 = rotl(x5 ^ x9, 7);
            x2 += x6; x14 = rotl(x14 ^ x2, 16); x10 += x14; x6 = rotl(x6 ^ x10, 12); x2 += x6; x14 = rotl(x14 ^ x2, 8); x10 += x14; x6 = rotl(x6 ^ x10, 7);
            x3 += x7; x15 = rotl(x15 ^ x3, 16); x11 += x15; x7 = rotl(x7 ^ x11, 12); x3 += x7; x15 = rotl(x15 ^ x3, 8); x11 += x15; x7 = rotl(x7 ^ x11, 7);
            x0 += x5; x15 = rotl(x15 ^ x0, 16); x10 += x15; x5 = rotl(x5 ^ x10, 12); x0 += x5; x15 = rotl(x15 ^ x0, 8); x10 += x15; x5 = rotl(x5 ^ x10, 7);
            x1 += x6; x12 = rotl(x12 ^ x1, 16); x11 += x12; x6 = rotl(x6 ^ x11, 12); x1 += x6; x12 = rotl(x12 ^ x1, 8); x11 += x12; x6 = rotl(x6 ^ x11, 7);
            x2 += x7; x13 = rotl(x13 ^ x2, 16); x8 += x13; x7 = rotl(x7 ^ x8, 12); x2 += x7; x13 = rotl(x13 ^ x2, 8); x8 += x13; x7 = rotl(x7 ^ x8, 7);
            x3 += x4; x14 = rotl(x14 ^ x3, 16); x9 += x14; x4 = rotl(x4 ^ x9, 12); x3 += x4; x14 = rotl(x14 ^ x3, 8); x9 += x14; x4 = rotl(x4 ^ x9, 7);
        }
        int[] s = { x0 + j0, x1 + j1, x2 + j2, x3 + j3, x4 + j4, x5 + j5, x6 + j6, x7 + j7, x8 + j8, x9 + j9, x10 + j10, x11 + j11, x12 + j12, x13 + j13, x14 + j14, x15 + j15 };
        for (int i = 0; i < 16; i++) { int v = s[i]; out[4 * i] = (byte) v; out[4 * i + 1] = (byte) (v >>> 8); out[4 * i + 2] = (byte) (v >>> 16); out[4 * i + 3] = (byte) (v >>> 24); }
    }
    static int[] words(byte[] b, int n) { int[] w = new int[n]; for (int i = 0; i < n; i++) w[i] = le32(b, 4 * i); return w; }

    /** 鍵の流れを data に重ねる（counter から） */
    static void xor(byte[] key, byte[] nonce, int counter, byte[] in, int inOff, int len, byte[] out, int outOff) {
        int[] k = words(key, 8), n = words(nonce, 3);
        byte[] ks = new byte[64];
        for (int i = 0; i < len; i += 64) {
            block(k, counter++, n, ks);
            int m = Math.min(64, len - i);
            for (int j = 0; j < m; j++) out[outOff + i + j] = (byte) (in[inOff + i + j] ^ ks[j]);
        }
    }

    // ---- Poly1305（26 ビットずつ 5 つに分けて計算する形） ----
    static byte[] poly1305(byte[] otk, byte[] msg, int off, int len) {
        int r0 = le32(otk, 0) & 0x3ffffff, r1 = (le32(otk, 3) >>> 2) & 0x3ffff03, r2 = (le32(otk, 6) >>> 4) & 0x3ffc0ff,
            r3 = (le32(otk, 9) >>> 6) & 0x3f03fff, r4 = (le32(otk, 12) >>> 8) & 0x00fffff;
        int s1 = r1 * 5, s2 = r2 * 5, s3 = r3 * 5, s4 = r4 * 5;
        int h0 = 0, h1 = 0, h2 = 0, h3 = 0, h4 = 0;
        byte[] blk = new byte[17];
        for (int i = 0; i < len; i += 16) {
            int m = Math.min(16, len - i);
            java.util.Arrays.fill(blk, (byte) 0);
            System.arraycopy(msg, off + i, blk, 0, m);
            blk[m] = 1;
            int t0 = le32(blk, 0), t1 = le32(blk, 4), t2 = le32(blk, 8), t3 = le32(blk, 12), hi = blk[16] & 0xff;
            h0 += t0 & 0x3ffffff;
            h1 += (int) ((((long) t1 << 32) | (t0 & 0xffffffffL)) >>> 26) & 0x3ffffff;
            h2 += (int) ((((long) t2 << 32) | (t1 & 0xffffffffL)) >>> 20) & 0x3ffffff;
            h3 += (int) ((((long) t3 << 32) | (t2 & 0xffffffffL)) >>> 14) & 0x3ffffff;
            h4 += (t3 >>> 8) | (hi << 24);
            long d0 = (long) h0 * r0 + (long) h1 * s4 + (long) h2 * s3 + (long) h3 * s2 + (long) h4 * s1;
            long d1 = (long) h0 * r1 + (long) h1 * r0 + (long) h2 * s4 + (long) h3 * s3 + (long) h4 * s2;
            long d2 = (long) h0 * r2 + (long) h1 * r1 + (long) h2 * r0 + (long) h3 * s4 + (long) h4 * s3;
            long d3 = (long) h0 * r3 + (long) h1 * r2 + (long) h2 * r1 + (long) h3 * r0 + (long) h4 * s4;
            long d4 = (long) h0 * r4 + (long) h1 * r3 + (long) h2 * r2 + (long) h3 * r1 + (long) h4 * r0;
            long c;
            c = d0 >>> 26; h0 = (int) d0 & 0x3ffffff; d1 += c;
            c = d1 >>> 26; h1 = (int) d1 & 0x3ffffff; d2 += c;
            c = d2 >>> 26; h2 = (int) d2 & 0x3ffffff; d3 += c;
            c = d3 >>> 26; h3 = (int) d3 & 0x3ffffff; d4 += c;
            c = d4 >>> 26; h4 = (int) d4 & 0x3ffffff; h0 += (int) (c * 5);
            c = h0 >>> 26; h0 &= 0x3ffffff; h1 += (int) c;
        }
        // 最後の繰り上がりと、2^130-5 で割った余り
        int c = h1 >>> 26; h1 &= 0x3ffffff; h2 += c;
        c = h2 >>> 26; h2 &= 0x3ffffff; h3 += c;
        c = h3 >>> 26; h3 &= 0x3ffffff; h4 += c;
        c = h4 >>> 26; h4 &= 0x3ffffff; h0 += c * 5;
        c = h0 >>> 26; h0 &= 0x3ffffff; h1 += c;
        int g0 = h0 + 5; c = g0 >>> 26; g0 &= 0x3ffffff;
        int g1 = h1 + c; c = g1 >>> 26; g1 &= 0x3ffffff;
        int g2 = h2 + c; c = g2 >>> 26; g2 &= 0x3ffffff;
        int g3 = h3 + c; c = g3 >>> 26; g3 &= 0x3ffffff;
        int g4 = h4 + c - (1 << 26);
        int mask = (g4 >>> 31) - 1;   // g4 が負でなければ（h >= p）g を使う
        h0 = (h0 & ~mask) | (g0 & mask); h1 = (h1 & ~mask) | (g1 & mask); h2 = (h2 & ~mask) | (g2 & mask);
        h3 = (h3 & ~mask) | (g3 & mask); h4 = (h4 & ~mask) | (g4 & mask);
        long f0 = ((h0) | ((long) h1 << 26)) & 0xffffffffL;
        long f1 = ((h1 >>> 6) | ((long) h2 << 20)) & 0xffffffffL;
        long f2 = ((h2 >>> 12) | ((long) h3 << 14)) & 0xffffffffL;
        long f3 = ((h3 >>> 18) | ((long) h4 << 8)) & 0xffffffffL;
        long f;
        f = f0 + (le32(otk, 16) & 0xffffffffL); f0 = f & 0xffffffffL;
        f = f1 + (le32(otk, 20) & 0xffffffffL) + (f >>> 32); f1 = f & 0xffffffffL;
        f = f2 + (le32(otk, 24) & 0xffffffffL) + (f >>> 32); f2 = f & 0xffffffffL;
        f = f3 + (le32(otk, 28) & 0xffffffffL) + (f >>> 32); f3 = f & 0xffffffffL;
        byte[] tag = new byte[16];
        long[] fs = { f0, f1, f2, f3 };
        for (int i = 0; i < 4; i++) { int v = (int) fs[i]; tag[4 * i] = (byte) v; tag[4 * i + 1] = (byte) (v >>> 8); tag[4 * i + 2] = (byte) (v >>> 16); tag[4 * i + 3] = (byte) (v >>> 24); }
        return tag;
    }

    private static byte[] macData(byte[] aad, byte[] ct, int ctOff, int ctLen) {
        int pa = (16 - aad.length % 16) % 16, pc = (16 - ctLen % 16) % 16;
        byte[] m = new byte[aad.length + pa + ctLen + pc + 16];
        System.arraycopy(aad, 0, m, 0, aad.length);
        System.arraycopy(ct, ctOff, m, aad.length + pa, ctLen);
        int i = m.length - 16;
        long a = aad.length, c = ctLen;
        for (int k = 0; k < 8; k++) { m[i + k] = (byte) (a >>> (8 * k)); m[i + 8 + k] = (byte) (c >>> (8 * k)); }
        return m;
    }
    private static byte[] otk(byte[] key, byte[] nonce) {
        byte[] b = new byte[64];
        block(words(key, 8), 0, words(nonce, 3), b);
        return java.util.Arrays.copyOf(b, 32);
    }

    /** 暗号にする: 返事は 暗号 + 確かめの印 16 バイト */
    public static byte[] seal(byte[] key, byte[] nonce, byte[] aad, byte[] pt, int off, int len) {
        byte[] out = new byte[len + 16];
        xor(key, nonce, 1, pt, off, len, out, 0);
        byte[] m = macData(aad, out, 0, len);
        System.arraycopy(poly1305(otk(key, nonce), m, 0, m.length), 0, out, len, 16);
        return out;
    }
    /** 暗号を戻す。確かめの印が合わなければ null */
    public static byte[] open(byte[] key, byte[] nonce, byte[] aad, byte[] ct, int off, int len) {
        if (len < 16) return null;
        int n = len - 16;
        byte[] m = macData(aad, ct, off, n);
        byte[] tag = poly1305(otk(key, nonce), m, 0, m.length);
        int d = 0;
        for (int i = 0; i < 16; i++) d |= tag[i] ^ ct[off + n + i];
        if (d != 0) return null;
        byte[] out = new byte[n];
        xor(key, nonce, 1, ct, off, n, out, 0);
        return out;
    }

    // ---- JCA の Cipher「ChaCha20/Poly1305/NoPadding」 ----
    private int opmode;
    private byte[] key, nonce;
    private final ByteArrayOutputStream buf = new ByteArrayOutputStream(), aad = new ByteArrayOutputStream();
    private boolean usedForEncrypt;
    private byte[] lastKey, lastNonce;

    @Override protected void engineSetMode(String m) throws java.security.NoSuchAlgorithmException {
        if (!m.equalsIgnoreCase("Poly1305") && !m.equalsIgnoreCase("NONE")) throw new java.security.NoSuchAlgorithmException("mode " + m);
    }
    @Override protected void engineSetPadding(String p) throws javax.crypto.NoSuchPaddingException {
        if (!p.equalsIgnoreCase("NoPadding")) throw new javax.crypto.NoSuchPaddingException("padding " + p);
    }
    @Override protected int engineGetBlockSize() { return 0; }
    @Override protected int engineGetOutputSize(int n) {
        int t = buf.size() + n;
        return opmode == Cipher.ENCRYPT_MODE || opmode == Cipher.WRAP_MODE ? t + 16 : Math.max(0, t - 16);
    }
    @Override protected byte[] engineGetIV() { return nonce == null ? null : nonce.clone(); }
    @Override protected AlgorithmParameters engineGetParameters() { return null; }
    @Override protected void engineInit(int op, Key k, SecureRandom r) throws java.security.InvalidKeyException {
        try { engineInit(op, k, (AlgorithmParameterSpec) null, r); }
        catch (java.security.InvalidAlgorithmParameterException e) { throw new java.security.InvalidKeyException(e.getMessage()); }
    }
    @Override protected void engineInit(int op, Key k, AlgorithmParameters p, SecureRandom r)
            throws java.security.InvalidKeyException, java.security.InvalidAlgorithmParameterException {
        AlgorithmParameterSpec s = null;
        if (p != null) { try { s = p.getParameterSpec(IvParameterSpec.class); } catch (Exception e) { throw new java.security.InvalidAlgorithmParameterException(e.getMessage()); } }
        engineInit(op, k, s, r);
    }
    @Override protected void engineInit(int op, Key k, AlgorithmParameterSpec p, SecureRandom r)
            throws java.security.InvalidKeyException, java.security.InvalidAlgorithmParameterException {
        if (k == null || k.getEncoded() == null || k.getEncoded().length != 32) throw new java.security.InvalidKeyException("ChaCha20 key must be 32 bytes");
        boolean enc = op == Cipher.ENCRYPT_MODE || op == Cipher.WRAP_MODE;
        byte[] n;
        if (p instanceof IvParameterSpec) n = ((IvParameterSpec) p).getIV();
        else if (p == null && enc) { n = new byte[12]; (r != null ? r : new SecureRandom()).nextBytes(n); }
        else throw new java.security.InvalidAlgorithmParameterException("a 12-byte nonce is required");
        if (n.length != 12) throw new java.security.InvalidAlgorithmParameterException("nonce must be 12 bytes");
        byte[] kb = k.getEncoded();
        // 本物（Conscrypt）と同じく、同じ鍵と nonce での暗号を 2 度続けては作らせない
        if (enc && lastKey != null && java.util.Arrays.equals(kb, lastKey) && java.util.Arrays.equals(n, lastNonce))
            throw new java.security.InvalidAlgorithmParameterException("cannot reuse nonce for ChaCha20-Poly1305 encryption");
        opmode = op; key = kb.clone(); nonce = n.clone();
        if (enc) { lastKey = key.clone(); lastNonce = nonce.clone(); }
        buf.reset(); aad.reset();
    }
    @Override protected void engineUpdateAAD(byte[] src, int off, int len) { aad.write(src, off, len); }
    @Override protected byte[] engineUpdate(byte[] in, int off, int len) { if (len > 0) buf.write(in, off, len); return new byte[0]; }
    @Override protected int engineUpdate(byte[] in, int off, int len, byte[] out, int outOff) { if (len > 0) buf.write(in, off, len); return 0; }
    @Override protected byte[] engineDoFinal(byte[] in, int off, int len) throws javax.crypto.AEADBadTagException {
        if (key == null) throw new IllegalStateException("not initialized");
        if (in != null && len > 0) buf.write(in, off, len);
        byte[] d = buf.toByteArray(), a = aad.toByteArray();
        buf.reset(); aad.reset();
        if (opmode == Cipher.ENCRYPT_MODE || opmode == Cipher.WRAP_MODE) {
            byte[] r = seal(key, nonce, a, d, 0, d.length);
            key = null;   // 次の暗号には新しい nonce で init が要る
            return r;
        }
        byte[] r = open(key, nonce, a, d, 0, d.length);
        if (r == null) throw new javax.crypto.AEADBadTagException("mac check in ChaCha20-Poly1305 failed");
        return r;
    }
    @Override protected int engineDoFinal(byte[] in, int off, int len, byte[] out, int outOff)
            throws javax.crypto.ShortBufferException, javax.crypto.AEADBadTagException {
        byte[] r = engineDoFinal(in, off, len);
        if (out.length - outOff < r.length) throw new javax.crypto.ShortBufferException();
        System.arraycopy(r, 0, out, outOff, r.length);
        return r.length;
    }
}
