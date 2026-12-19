package dexvm.net;

import java.security.cert.X509Certificate;
import javax.net.ssl.X509TrustManager;

/** 証明書の確認は iPad（Network.framework）がつなぐときにする。ここでは何もしない */
public class TrustAll implements X509TrustManager {
    public void checkClientTrusted(X509Certificate[] c, String a) {}
    public void checkServerTrusted(X509Certificate[] c, String a) {}
    public X509Certificate[] getAcceptedIssuers() { return new X509Certificate[0]; }
}
