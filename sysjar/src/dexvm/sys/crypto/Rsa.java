package dexvm.sys.crypto;

import java.io.ByteArrayOutputStream;
import java.math.BigInteger;
import java.security.InvalidKeyException;
import java.security.MessageDigest;
import java.security.PrivateKey;
import java.security.PublicKey;
import java.security.SignatureException;
import java.security.SignatureSpi;
import java.security.interfaces.RSAPrivateCrtKey;
import java.security.interfaces.RSAPrivateKey;
import java.security.interfaces.RSAPublicKey;

/** RSA の署名 SHA*withRSA（PKCS#1 v1.5。本物は Conscrypt）。計算は Java の BigInteger */
public class Rsa extends SignatureSpi {
    private final String digest;
    private final byte[] prefix;
    private MessageDigest md;
    private RSAPrivateKey priv;
    private RSAPublicKey pub;

    protected Rsa(String digest, String prefixHex) { this.digest = digest; this.prefix = hex(prefixHex); }
    static byte[] hex(String s) {
        byte[] b = new byte[s.length() / 2];
        for (int i = 0; i < b.length; i++) b[i] = (byte) Integer.parseInt(s.substring(i * 2, i * 2 + 2), 16);
        return b;
    }
    private void start() {
        try { md = MessageDigest.getInstance(digest); } catch (Exception e) { throw new IllegalStateException(e); }
    }
    @Override protected void engineInitVerify(PublicKey k) throws InvalidKeyException {
        if (!(k instanceof RSAPublicKey)) throw new InvalidKeyException("not an RSA public key");
        pub = (RSAPublicKey) k; priv = null; start();
    }
    @Override protected void engineInitSign(PrivateKey k) throws InvalidKeyException {
        if (!(k instanceof RSAPrivateKey)) throw new InvalidKeyException("not an RSA private key");
        priv = (RSAPrivateKey) k; pub = null; start();
    }
    @Override protected void engineUpdate(byte b) { md.update(b); }
    @Override protected void engineUpdate(byte[] b, int off, int len) { md.update(b, off, len); }
    private byte[] em(int k) throws SignatureException {
        byte[] h = md.digest();
        int t = prefix.length + h.length;
        if (k < t + 11) throw new SignatureException("key too short");
        byte[] e = new byte[k];
        e[1] = 1;
        for (int i = 2; i < k - t - 1; i++) e[i] = (byte) 0xff;
        System.arraycopy(prefix, 0, e, k - t, prefix.length);
        System.arraycopy(h, 0, e, k - h.length, h.length);
        return e;
    }
    static byte[] i2osp(BigInteger x, int k) {
        byte[] b = x.toByteArray();
        if (b.length == k) return b;
        byte[] r = new byte[k];
        if (b.length > k) System.arraycopy(b, b.length - k, r, 0, k);
        else System.arraycopy(b, 0, r, k - b.length, b.length);
        return r;
    }
    static BigInteger privOp(RSAPrivateKey key, BigInteger m) {
        if (key instanceof RSAPrivateCrtKey) {
            RSAPrivateCrtKey c = (RSAPrivateCrtKey) key;
            if (c.getPrimeP() != null && c.getPrimeP().signum() > 0) {
                BigInteger m1 = m.modPow(c.getPrimeExponentP(), c.getPrimeP());
                BigInteger m2 = m.modPow(c.getPrimeExponentQ(), c.getPrimeQ());
                BigInteger h = c.getCrtCoefficient().multiply(m1.subtract(m2)).mod(c.getPrimeP());
                return m2.add(h.multiply(c.getPrimeQ()));
            }
        }
        return m.modPow(key.getPrivateExponent(), key.getModulus());
    }
    @Override protected byte[] engineSign() throws SignatureException {
        if (priv == null) throw new SignatureException("not initialized for signing");
        int k = (priv.getModulus().bitLength() + 7) / 8;
        return i2osp(privOp(priv, new BigInteger(1, em(k))), k);
    }
    @Override protected boolean engineVerify(byte[] sig) throws SignatureException {
        if (pub == null) throw new SignatureException("not initialized for verification");
        int k = (pub.getModulus().bitLength() + 7) / 8;
        BigInteger s = new BigInteger(1, sig);
        if (s.compareTo(pub.getModulus()) >= 0) return false;
        return MessageDigest.isEqual(i2osp(s.modPow(pub.getPublicExponent(), pub.getModulus()), k), em(k));
    }
    @Override protected void engineSetParameter(String p, Object v) { throw new java.security.InvalidParameterException(); }
    @Override protected Object engineGetParameter(String p) { return null; }

    public static final class SHA1 extends Rsa { public SHA1() { super("SHA-1", "3021300906052b0e03021a05000414"); } }
    public static final class SHA224 extends Rsa { public SHA224() { super("SHA-224", "302d300d06096086480165030402040500041c"); } }
    public static final class SHA256 extends Rsa { public SHA256() { super("SHA-256", "3031300d060960864801650304020105000420"); } }
    public static final class SHA384 extends Rsa { public SHA384() { super("SHA-384", "3041300d060960864801650304020205000430"); } }
    public static final class SHA512 extends Rsa { public SHA512() { super("SHA-512", "3051300d060960864801650304020305000440"); } }
}
