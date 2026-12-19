package android.security;

/** DexVM 版。暗号なしの通信も許す */
public class NetworkSecurityPolicy {
    private static final NetworkSecurityPolicy INSTANCE = new NetworkSecurityPolicy();
    public static NetworkSecurityPolicy getInstance() { return INSTANCE; }
    public boolean isCleartextTrafficPermitted() { return true; }
    public boolean isCleartextTrafficPermitted(String hostname) { return true; }
    public boolean isCertificateTransparencyVerificationRequired(String hostname) { return false; }
}
