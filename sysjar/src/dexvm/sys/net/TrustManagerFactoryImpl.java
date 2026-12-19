package dexvm.sys.net;

import java.net.Socket;
import java.security.KeyStore;
import java.security.cert.X509Certificate;
import javax.net.ssl.ManagerFactoryParameters;
import javax.net.ssl.SSLEngine;
import javax.net.ssl.TrustManager;
import javax.net.ssl.TrustManagerFactorySpi;
import javax.net.ssl.X509ExtendedTrustManager;

/**
 * TrustManagerFactory "PKIX"（本物では Conscrypt の TrustManagerFactoryImpl）。
 * 証明書の確かめは iPad の TLS（Apple の信頼の設定）がつなぐときに済ませているので、Java 側では何もしない。
 */
public final class TrustManagerFactoryImpl extends TrustManagerFactorySpi {
    public TrustManagerFactoryImpl() {}
    @Override protected void engineInit(KeyStore ks) {}
    @Override protected void engineInit(ManagerFactoryParameters p) {}
    @Override protected TrustManager[] engineGetTrustManagers() { return new TrustManager[]{ new DeviceTrust() }; }

    public static final class DeviceTrust extends X509ExtendedTrustManager {
        public void checkClientTrusted(X509Certificate[] c, String a) {}
        public void checkServerTrusted(X509Certificate[] c, String a) {}
        public void checkClientTrusted(X509Certificate[] c, String a, Socket s) {}
        public void checkServerTrusted(X509Certificate[] c, String a, Socket s) {}
        public void checkClientTrusted(X509Certificate[] c, String a, SSLEngine e) {}
        public void checkServerTrusted(X509Certificate[] c, String a, SSLEngine e) {}
        /** android.net.http.X509TrustManagerExtensions が呼ぶ（本物の TrustManagerImpl にある形） */
        public java.util.List<X509Certificate> checkServerTrusted(X509Certificate[] c, String a, String host) { return java.util.Arrays.asList(c); }
        public boolean isUserAddedCertificate(X509Certificate c) { return false; }
        public X509Certificate[] getAcceptedIssuers() { return new X509Certificate[0]; }
    }
}
