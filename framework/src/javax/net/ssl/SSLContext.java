package javax.net.ssl;

import java.security.KeyManagementException;
import java.security.Provider;
import java.security.SecureRandom;

/** DexVM 版。暗号は iPad がするので、ソケットを作る係（dexvm.net.TlsFactory）を返すだけ */
public class SSLContext {
    private static SSLContext def;
    private final String protocol;
    protected SSLContext(SSLContextSpi spi, Provider p, String protocol) { this.protocol = protocol; }
    private SSLContext(String protocol) { this.protocol = protocol; }
    public static synchronized SSLContext getDefault() { if (def == null) def = new SSLContext("Default"); return def; }
    public static synchronized void setDefault(SSLContext c) { if (c == null) throw new NullPointerException(); def = c; }
    public static SSLContext getInstance(String p) { if (p == null) throw new NullPointerException(); return new SSLContext(p); }
    public static SSLContext getInstance(String p, String prov) { return getInstance(p); }
    public static SSLContext getInstance(String p, Provider prov) { return getInstance(p); }
    public final String getProtocol() { return protocol; }
    public final Provider getProvider() { return null; }
    public final void init(KeyManager[] km, TrustManager[] tm, SecureRandom r) throws KeyManagementException {}
    public final SSLSocketFactory getSocketFactory() { return new dexvm.net.TlsFactory(); }
    public final SSLServerSocketFactory getServerSocketFactory() { throw new UnsupportedOperationException("DexVM: サーバーは作れない"); }
    public final SSLEngine createSSLEngine() { throw new UnsupportedOperationException("DexVM: SSLEngine は使えない"); }
    public final SSLEngine createSSLEngine(String h, int p) { return createSSLEngine(); }
    public final SSLSessionContext getServerSessionContext() { return null; }
    public final SSLSessionContext getClientSessionContext() { return null; }
    public final SSLParameters getDefaultSSLParameters() { return new SSLParameters(new String[] {"TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384", "TLS_CHACHA20_POLY1305_SHA256"}, new String[] {"TLSv1.2", "TLSv1.3"}); }
    public final SSLParameters getSupportedSSLParameters() { return getDefaultSSLParameters(); }
}
