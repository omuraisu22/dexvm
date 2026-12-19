package dexvm.sys.crypto;

import java.security.Key;
import java.security.MessageDigest;
import java.security.spec.AlgorithmParameterSpec;
import javax.crypto.MacSpi;

/** HMAC（本物は Conscrypt の BoringSSL）。Java の MessageDigest で計算する */
public class Hmac extends MacSpi implements Cloneable {
    private final String digestName;
    private final int block;
    private MessageDigest inner, outer;
    private byte[] ipad, opad;

    protected Hmac(String digestName, int block) { this.digestName = digestName; this.block = block; }

    @Override protected int engineGetMacLength() { return md().getDigestLength(); }
    private MessageDigest md() {
        try { return MessageDigest.getInstance(digestName); } catch (Exception e) { throw new IllegalStateException(e); }
    }
    @Override protected void engineInit(Key key, AlgorithmParameterSpec params) throws java.security.InvalidKeyException {
        if (key == null) throw new java.security.InvalidKeyException("key is null");
        byte[] k = key.getEncoded();
        if (k == null) throw new java.security.InvalidKeyException("key has no encoding");
        inner = md(); outer = md();
        if (k.length > block) k = md().digest(k);
        ipad = new byte[block]; opad = new byte[block];
        for (int i = 0; i < block; i++) {
            byte b = i < k.length ? k[i] : 0;
            ipad[i] = (byte) (b ^ 0x36); opad[i] = (byte) (b ^ 0x5c);
        }
        engineReset();
    }
    @Override protected void engineUpdate(byte input) { inner.update(input); }
    @Override protected void engineUpdate(byte[] input, int off, int len) { inner.update(input, off, len); }
    @Override protected byte[] engineDoFinal() {
        byte[] h = inner.digest();
        outer.reset(); outer.update(opad); outer.update(h);
        byte[] r = outer.digest();
        engineReset();
        return r;
    }
    @Override protected void engineReset() { if (inner != null) { inner.reset(); inner.update(ipad); } }
    @Override public Object clone() throws CloneNotSupportedException {
        Hmac c = (Hmac) super.clone();
        try {
            if (inner != null) c.inner = (MessageDigest) inner.clone();
            if (outer != null) c.outer = (MessageDigest) outer.clone();
        } catch (CloneNotSupportedException e) { throw e; }
        return c;
    }

    public static final class MD5 extends Hmac { public MD5() { super("MD5", 64); } }
    public static final class SHA1 extends Hmac { public SHA1() { super("SHA-1", 64); } }
    public static final class SHA224 extends Hmac { public SHA224() { super("SHA-224", 64); } }
    public static final class SHA256 extends Hmac { public SHA256() { super("SHA-256", 64); } }
    public static final class SHA384 extends Hmac { public SHA384() { super("SHA-384", 128); } }
    public static final class SHA512 extends Hmac { public SHA512() { super("SHA-512", 128); } }
}
