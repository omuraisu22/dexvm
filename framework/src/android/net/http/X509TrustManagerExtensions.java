package android.net.http;

import java.security.cert.CertificateException;
import java.security.cert.X509Certificate;
import java.util.Arrays;
import java.util.List;
import javax.net.ssl.X509TrustManager;

/** DexVM 版。証明書は iPad が確かめるので、渡された並びをそのまま返す */
public class X509TrustManagerExtensions {
    public X509TrustManagerExtensions(X509TrustManager tm) {}
    public List<X509Certificate> checkServerTrusted(X509Certificate[] chain, String authType, String host) throws CertificateException { return Arrays.asList(chain); }
    public boolean isUserAddedCertificate(X509Certificate c) { return false; }
    public boolean isSameTrustConfiguration(String a, String b) { return true; }
}
