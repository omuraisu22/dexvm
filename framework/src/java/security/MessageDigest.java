package java.security;

import java.nio.ByteBuffer;

/**
 * DexVM 版。Android の暗号の部品（Conscrypt）は C で書かれていて動かないので、よく使うものを Java で書いた。
 * MD5・SHA-1・SHA-224・SHA-256・SHA-384・SHA-512
 */
public abstract class MessageDigest extends MessageDigestSpi {
    private final String algorithm;
    protected MessageDigest(String algorithm) { this.algorithm = algorithm; }

    public static MessageDigest getInstance(String algorithm) throws NoSuchAlgorithmException {
        String a = algorithm.toUpperCase(java.util.Locale.ROOT).replace("_", "-");
        switch (a) {
            case "MD5": return new dexvm.Digests.Md5(algorithm);
            case "SHA-1": case "SHA1": case "SHA": return new dexvm.Digests.Sha1(algorithm);
            case "SHA-224": case "SHA224": return new dexvm.Digests.Sha256(algorithm, true);
            case "SHA-256": case "SHA256": return new dexvm.Digests.Sha256(algorithm, false);
            case "SHA-384": case "SHA384": return new dexvm.Digests.Sha512(algorithm, true);
            case "SHA-512": case "SHA512": return new dexvm.Digests.Sha512(algorithm, false);
        }
        throw new NoSuchAlgorithmException(algorithm + " MessageDigest not available");
    }
    public static MessageDigest getInstance(String algorithm, String provider) throws NoSuchAlgorithmException, NoSuchProviderException { return getInstance(algorithm); }
    public static MessageDigest getInstance(String algorithm, Provider provider) throws NoSuchAlgorithmException { return getInstance(algorithm); }

    public final Provider getProvider() { return null; }
    public final String getAlgorithm() { return algorithm; }
    public final int getDigestLength() { return engineGetDigestLength(); }
    public void update(byte input) { engineUpdate(input); }
    public void update(byte[] input, int offset, int len) {
        if (input == null || offset < 0 || len < 0 || offset + len > input.length) throw new IllegalArgumentException("Bad arguments");
        engineUpdate(input, offset, len);
    }
    public void update(byte[] input) { engineUpdate(input, 0, input.length); }
    public final void update(ByteBuffer input) {
        byte[] b = new byte[input.remaining()]; input.get(b); engineUpdate(b, 0, b.length);
    }
    public byte[] digest() { byte[] r = engineDigest(); engineReset(); return r; }
    public int digest(byte[] buf, int offset, int len) throws DigestException {
        byte[] r = digest();
        if (len < r.length) throw new DigestException("partial digests not returned");
        System.arraycopy(r, 0, buf, offset, r.length); return r.length;
    }
    public byte[] digest(byte[] input) { update(input); return digest(); }
    public void reset() { engineReset(); }
    public String toString() { return algorithm + " Message Digest from DexVM"; }
    public Object clone() throws CloneNotSupportedException { return super.clone(); }
    public static boolean isEqual(byte[] a, byte[] b) {
        if (a == b) return true; if (a == null || b == null || a.length != b.length) return false;
        int r = 0; for (int i = 0; i < a.length; i++) r |= a[i] ^ b[i]; return r == 0;
    }
}
