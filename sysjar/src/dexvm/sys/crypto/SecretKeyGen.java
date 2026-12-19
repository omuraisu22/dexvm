package dexvm.sys.crypto;

import java.security.SecureRandom;
import java.security.spec.AlgorithmParameterSpec;
import javax.crypto.KeyGeneratorSpi;
import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;

/** 共通鍵を作る（AES・HMAC・ChaCha20・DESede） */
public class SecretKeyGen extends KeyGeneratorSpi {
    private final String alg;
    private int bits;
    private SecureRandom rnd;
    protected SecretKeyGen(String alg, int bits) { this.alg = alg; this.bits = bits; }
    @Override protected void engineInit(SecureRandom random) { rnd = random; }
    @Override protected void engineInit(AlgorithmParameterSpec params, SecureRandom random) throws java.security.InvalidAlgorithmParameterException {
        throw new java.security.InvalidAlgorithmParameterException("parameters not supported");
    }
    @Override protected void engineInit(int keysize, SecureRandom random) {
        if (alg.equals("AES") && keysize != 128 && keysize != 192 && keysize != 256) throw new java.security.InvalidParameterException("bad AES key size " + keysize);
        bits = keysize; rnd = random;
    }
    @Override protected SecretKey engineGenerateKey() {
        if (rnd == null) rnd = new SecureRandom();
        byte[] k = new byte[(bits + 7) / 8];
        rnd.nextBytes(k);
        return new SecretKeySpec(k, alg);
    }
    public static final class AES extends SecretKeyGen { public AES() { super("AES", 128); } }
    public static final class ChaCha20 extends SecretKeyGen { public ChaCha20() { super("ChaCha20", 256); } }
    public static final class DESede extends SecretKeyGen { public DESede() { super("DESede", 192); } }
    public static final class HmacMD5 extends SecretKeyGen { public HmacMD5() { super("HmacMD5", 128); } }
    public static final class HmacSHA1 extends SecretKeyGen { public HmacSHA1() { super("HmacSHA1", 160); } }
    public static final class HmacSHA224 extends SecretKeyGen { public HmacSHA224() { super("HmacSHA224", 224); } }
    public static final class HmacSHA256 extends SecretKeyGen { public HmacSHA256() { super("HmacSHA256", 256); } }
    public static final class HmacSHA384 extends SecretKeyGen { public HmacSHA384() { super("HmacSHA384", 384); } }
    public static final class HmacSHA512 extends SecretKeyGen { public HmacSHA512() { super("HmacSHA512", 512); } }
}
