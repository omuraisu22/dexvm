package java.security;

/** DexVM 版: 乱数は iPad（Swift）の安全な乱数から取る。本物は暗号の仕組み（Provider）を通るが重いので使わない */
public class SecureRandom extends java.util.Random {
    public SecureRandom() { super(0); }
    public SecureRandom(byte[] seed) { super(0); }
    public static SecureRandom getInstance(String algorithm) { return new SecureRandom(); }
    public static SecureRandom getInstance(String algorithm, String provider) { return new SecureRandom(); }
    public static SecureRandom getInstance(String algorithm, Provider provider) { return new SecureRandom(); }
    public static SecureRandom getInstanceStrong() { return new SecureRandom(); }
    public String getAlgorithm() { return "SHA1PRNG"; }
    public void setSeed(byte[] seed) {}
    @Override public void setSeed(long seed) {}
    @Override public void nextBytes(byte[] b) { dexvm.Host.randomBytes(b); }
    public byte[] generateSeed(int n) { byte[] b = new byte[n]; nextBytes(b); return b; }
    public static byte[] getSeed(int n) { return new SecureRandom().generateSeed(n); }
    @Override protected final int next(int bits) {
        byte[] b = new byte[4]; dexvm.Host.randomBytes(b);
        int v = ((b[0] & 0xff) << 24) | ((b[1] & 0xff) << 16) | ((b[2] & 0xff) << 8) | (b[3] & 0xff);
        return v >>> (32 - bits);
    }
}
