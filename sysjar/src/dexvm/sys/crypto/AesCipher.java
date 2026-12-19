package dexvm.sys.crypto;

import com.android.org.bouncycastle.crypto.engines.AESEngine;
import com.android.org.bouncycastle.crypto.modes.GCMBlockCipher;
import com.android.org.bouncycastle.crypto.params.AEADParameters;
import com.android.org.bouncycastle.crypto.params.KeyParameter;
import java.io.ByteArrayOutputStream;
import java.security.AlgorithmParameters;
import java.security.Key;
import java.security.SecureRandom;
import java.security.spec.AlgorithmParameterSpec;
import javax.crypto.Cipher;
import javax.crypto.CipherSpi;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.IvParameterSpec;

/**
 * AES（本物は Conscrypt の BoringSSL）。ECB・CBC・CTR・GCM、詰め物は NoPadding・PKCS5/PKCS7。
 * 1 ブロックの計算は Android に入っている本物の BouncyCastle の AESEngine、GCM は GCMBlockCipher。
 * 入力は doFinal までためておく（update は空を返す。JCA ではそれでよい）。
 */
public class AesCipher extends CipherSpi {
    private String mode = "ECB";
    private boolean pad;
    private int opmode;
    private byte[] key, iv;
    private int tagBits = 128;
    private final ByteArrayOutputStream buf = new ByteArrayOutputStream();
    private final ByteArrayOutputStream aad = new ByteArrayOutputStream();

    public AesCipher() {}
    protected AesCipher(String mode, boolean pad) { this.mode = mode; this.pad = pad; }

    @Override protected void engineSetMode(String m) throws java.security.NoSuchAlgorithmException {
        String u = m.toUpperCase(java.util.Locale.ROOT);
        if (!u.equals("ECB") && !u.equals("CBC") && !u.equals("CTR") && !u.equals("GCM")) throw new java.security.NoSuchAlgorithmException("mode " + m);
        mode = u;
    }
    @Override protected void engineSetPadding(String p) throws javax.crypto.NoSuchPaddingException {
        String u = p.toUpperCase(java.util.Locale.ROOT);
        if (u.equals("NOPADDING")) pad = false;
        else if (u.equals("PKCS5PADDING") || u.equals("PKCS7PADDING")) pad = true;
        else throw new javax.crypto.NoSuchPaddingException("padding " + p);
    }
    @Override protected int engineGetBlockSize() { return 16; }
    @Override protected int engineGetOutputSize(int inputLen) {
        int n = buf.size() + inputLen;
        if (mode.equals("GCM")) return opmode == Cipher.ENCRYPT_MODE || opmode == Cipher.WRAP_MODE ? n + tagBits / 8 : Math.max(0, n - tagBits / 8);
        if (pad && (opmode == Cipher.ENCRYPT_MODE || opmode == Cipher.WRAP_MODE)) return (n / 16 + 1) * 16;
        return n;
    }
    @Override protected byte[] engineGetIV() { return iv == null ? null : iv.clone(); }
    @Override protected AlgorithmParameters engineGetParameters() {
        if (iv == null) return null;
        try {
            if (mode.equals("GCM")) {
                AlgorithmParameters p = AlgorithmParameters.getInstance("GCM");
                p.init(new GCMParameterSpec(tagBits, iv));
                return p;
            }
            AlgorithmParameters p = AlgorithmParameters.getInstance("AES");
            p.init(new IvParameterSpec(iv));
            return p;
        } catch (Exception e) { return null; }
    }
    @Override protected void engineInit(int op, Key k, SecureRandom random) throws java.security.InvalidKeyException {
        try { engineInit(op, k, (AlgorithmParameterSpec) null, random); }
        catch (java.security.InvalidAlgorithmParameterException e) { throw new java.security.InvalidKeyException(e.getMessage()); }
    }
    @Override protected void engineInit(int op, Key k, AlgorithmParameters params, SecureRandom random)
            throws java.security.InvalidKeyException, java.security.InvalidAlgorithmParameterException {
        AlgorithmParameterSpec spec = null;
        if (params != null) {
            try { spec = params.getParameterSpec(mode.equals("GCM") ? GCMParameterSpec.class : (Class) IvParameterSpec.class); }
            catch (Exception e) { throw new java.security.InvalidAlgorithmParameterException(e.getMessage()); }
        }
        engineInit(op, k, spec, random);
    }
    @Override protected void engineInit(int op, Key k, AlgorithmParameterSpec params, SecureRandom random)
            throws java.security.InvalidKeyException, java.security.InvalidAlgorithmParameterException {
        if (k == null || k.getEncoded() == null) throw new java.security.InvalidKeyException("no key");
        byte[] kb = k.getEncoded();
        if (kb.length != 16 && kb.length != 24 && kb.length != 32) throw new java.security.InvalidKeyException("bad AES key length " + kb.length);
        opmode = op; key = kb.clone(); iv = null; tagBits = 128;
        boolean enc = op == Cipher.ENCRYPT_MODE || op == Cipher.WRAP_MODE;
        if (params instanceof GCMParameterSpec) { iv = ((GCMParameterSpec) params).getIV(); tagBits = ((GCMParameterSpec) params).getTLen(); }
        else if (params instanceof IvParameterSpec) iv = ((IvParameterSpec) params).getIV();
        else if (params != null) throw new java.security.InvalidAlgorithmParameterException("unsupported " + params);
        if (!mode.equals("ECB") && iv == null) {
            if (!enc) throw new java.security.InvalidAlgorithmParameterException("IV required");
            iv = new byte[mode.equals("GCM") ? 12 : 16];
            (random != null ? random : new SecureRandom()).nextBytes(iv);
        }
        if ((mode.equals("CBC") || mode.equals("CTR")) && iv.length != 16) throw new java.security.InvalidAlgorithmParameterException("IV must be 16 bytes");
        buf.reset(); aad.reset();
    }
    @Override protected void engineUpdateAAD(byte[] src, int off, int len) { aad.write(src, off, len); }
    @Override protected byte[] engineUpdate(byte[] in, int off, int len) { if (len > 0) buf.write(in, off, len); return new byte[0]; }
    @Override protected int engineUpdate(byte[] in, int off, int len, byte[] out, int outOff) { if (len > 0) buf.write(in, off, len); return 0; }
    @Override protected int engineDoFinal(byte[] in, int off, int len, byte[] out, int outOff)
            throws javax.crypto.ShortBufferException, javax.crypto.IllegalBlockSizeException, javax.crypto.BadPaddingException {
        byte[] r = engineDoFinal(in, off, len);
        if (out.length - outOff < r.length) throw new javax.crypto.ShortBufferException();
        System.arraycopy(r, 0, out, outOff, r.length);
        return r.length;
    }
    @Override protected byte[] engineDoFinal(byte[] in, int off, int len) throws javax.crypto.IllegalBlockSizeException, javax.crypto.BadPaddingException {
        if (key == null) throw new IllegalStateException("not initialized");
        if (in != null && len > 0) buf.write(in, off, len);
        byte[] data = buf.toByteArray();
        buf.reset();
        boolean enc = opmode == Cipher.ENCRYPT_MODE || opmode == Cipher.WRAP_MODE;
        try {
            switch (mode) {
                case "GCM": return gcm(enc, data);
                case "CTR": return ctr(data);
                case "CBC": return block(enc, data, true);
                default: return block(enc, data, false);
            }
        } finally { aad.reset(); }
    }
    private byte[] gcm(boolean enc, byte[] data) throws javax.crypto.BadPaddingException {
        GCMBlockCipher g = new GCMBlockCipher(new AESEngine());
        byte[] a = aad.toByteArray();
        g.init(enc, new AEADParameters(new KeyParameter(key), tagBits, iv, a.length == 0 ? null : a));
        byte[] out = new byte[g.getOutputSize(data.length)];
        int n = g.processBytes(data, 0, data.length, out, 0);
        try { n += g.doFinal(out, n); }
        catch (Exception e) { throw new javax.crypto.AEADBadTagException(e.getMessage()); }
        if (n == out.length) return out;
        byte[] r = new byte[n]; System.arraycopy(out, 0, r, 0, n); return r;
    }
    private AESEngine engine(boolean enc) { AESEngine e = new AESEngine(); e.init(enc, new KeyParameter(key)); return e; }
    private byte[] ctr(byte[] data) {
        AESEngine e = engine(true);
        byte[] ctr = iv.clone(), ks = new byte[16], out = new byte[data.length];
        for (int i = 0; i < data.length; i += 16) {
            e.processBlock(ctr, 0, ks, 0);
            for (int j = 0; j < 16 && i + j < data.length; j++) out[i + j] = (byte) (data[i + j] ^ ks[j]);
            for (int j = 15; j >= 0; j--) if (++ctr[j] != 0) break;
        }
        return out;
    }
    private byte[] block(boolean enc, byte[] data, boolean cbc) throws javax.crypto.IllegalBlockSizeException, javax.crypto.BadPaddingException {
        if (enc && pad) {
            int p = 16 - data.length % 16;
            byte[] d = new byte[data.length + p];
            System.arraycopy(data, 0, d, 0, data.length);
            for (int i = data.length; i < d.length; i++) d[i] = (byte) p;
            data = d;
        }
        if (data.length % 16 != 0) throw new javax.crypto.IllegalBlockSizeException("input length not multiple of 16 bytes");
        AESEngine e = engine(enc);
        byte[] out = new byte[data.length], prev = cbc ? iv.clone() : null, tmp = new byte[16];
        for (int i = 0; i < data.length; i += 16) {
            if (enc) {
                if (cbc) { for (int j = 0; j < 16; j++) tmp[j] = (byte) (data[i + j] ^ prev[j]); e.processBlock(tmp, 0, out, i); System.arraycopy(out, i, prev, 0, 16); }
                else e.processBlock(data, i, out, i);
            } else {
                e.processBlock(data, i, out, i);
                if (cbc) { for (int j = 0; j < 16; j++) out[i + j] ^= prev[j]; System.arraycopy(data, i, prev, 0, 16); }
            }
        }
        if (!enc && pad) {
            if (out.length == 0) throw new javax.crypto.BadPaddingException("empty");
            int p = out[out.length - 1] & 0xff;
            if (p < 1 || p > 16) throw new javax.crypto.BadPaddingException("bad padding");
            for (int i = out.length - p; i < out.length; i++) if ((out[i] & 0xff) != p) throw new javax.crypto.BadPaddingException("bad padding");
            byte[] r = new byte[out.length - p]; System.arraycopy(out, 0, r, 0, r.length); return r;
        }
        return out;
    }
    @Override protected byte[] engineWrap(Key k) throws javax.crypto.IllegalBlockSizeException, java.security.InvalidKeyException {
        try { return engineDoFinal(k.getEncoded(), 0, k.getEncoded().length); } catch (javax.crypto.BadPaddingException e) { throw new java.security.InvalidKeyException(e); }
    }
    @Override protected Key engineUnwrap(byte[] w, String alg, int type) throws java.security.InvalidKeyException, java.security.NoSuchAlgorithmException {
        try {
            byte[] raw = engineDoFinal(w, 0, w.length);
            if (type == Cipher.SECRET_KEY) return new javax.crypto.spec.SecretKeySpec(raw, alg);
            java.security.KeyFactory f = java.security.KeyFactory.getInstance(alg);
            if (type == Cipher.PRIVATE_KEY) return f.generatePrivate(new java.security.spec.PKCS8EncodedKeySpec(raw));
            return f.generatePublic(new java.security.spec.X509EncodedKeySpec(raw));
        } catch (java.security.GeneralSecurityException e) { throw new java.security.InvalidKeyException(e); }
    }

    public static final class GcmNoPadding extends AesCipher { public GcmNoPadding() { super("GCM", false); } }
    public static final class CbcPkcs5 extends AesCipher { public CbcPkcs5() { super("CBC", true); } }
}
