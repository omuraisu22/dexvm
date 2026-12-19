package javax.net.ssl;

import java.security.KeyStore;
import java.security.Provider;

/** DexVM 版。証明書の確認は iPad がするので、何でも通す TrustManager を返す */
public class TrustManagerFactory {
    private final String alg;
    protected TrustManagerFactory(TrustManagerFactorySpi spi, Provider p, String alg) { this.alg = alg; }
    private TrustManagerFactory(String alg) { this.alg = alg; }
    public static final String getDefaultAlgorithm() { return "PKIX"; }
    public final String getAlgorithm() { return alg; }
    public static final TrustManagerFactory getInstance(String a) { return new TrustManagerFactory(a); }
    public static final TrustManagerFactory getInstance(String a, String p) { return new TrustManagerFactory(a); }
    public static final TrustManagerFactory getInstance(String a, Provider p) { return new TrustManagerFactory(a); }
    public final Provider getProvider() { return null; }
    public final void init(KeyStore ks) {}
    public final void init(ManagerFactoryParameters p) {}
    public final TrustManager[] getTrustManagers() { return new TrustManager[] { new dexvm.net.TrustAll() }; }
}
