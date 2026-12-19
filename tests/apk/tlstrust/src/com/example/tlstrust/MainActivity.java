package com.example.tlstrust;

import android.app.Activity;
import android.net.http.X509TrustManagerExtensions;
import android.os.Bundle;
import android.util.Log;
import java.net.URL;
import java.security.KeyStore;
import java.security.cert.Certificate;
import java.security.cert.X509Certificate;
import java.util.List;
import javax.net.ssl.HttpsURLConnection;
import javax.net.ssl.SSLContext;
import javax.net.ssl.TrustManager;
import javax.net.ssl.TrustManagerFactory;
import javax.net.ssl.X509TrustManager;

public class MainActivity extends Activity {
    static X509Certificate selfSigned(java.security.cert.CertificateFactory cf) throws Exception {
        byte[] der = android.util.Base64.decode(SELFPEM, 0);
        return (X509Certificate) cf.generateCertificate(new java.io.ByteArrayInputStream(der));
    }
    static String SELFPEM = "MIIBfTCCASOgAwIBAgIUPsPWlLfnu0+z7qhxI356ZLYcAYowCgYIKoZIzj0EAwIwFDESMBAGA1UEAwwJc2VsZi50ZXN0MB4XDTI2MTIxMzA0MzMwNVoXDTM2MTIxMDA0MzMwNVowFDESMBAGA1UEAwwJc2VsZi50ZXN0MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEChVe3gQqWsLDOuqh++Y3Iu9G48xg314aPAEa3ldBYvPbmG0WAfW6Y04fILNOHk/rNKNy2U9ZXapfLNc48b8966NTMFEwHQYDVR0OBBYEFJxbW1VtByWA/JJhsQ3TecT8PAHyMB8GA1UdIwQYMBaAFJxbW1VtByWA/JJhsQ3TecT8PAHyMA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZIzj0EAwIDSAAwRQIhAN7RjW1q3tgVQtkfMG6Ay40ZjN+2OlndC4cc/BIyyZEDAiAQpobmO87Zs9AC/I4e6y/z2HVgtwK4kzlSmPuUAV5yxQ==";
    static void log(String s) { Log.i("TT", s); }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        new Thread(() -> {
            try {
                String[] cs = SSLContext.getDefault().getSupportedSSLParameters().getCipherSuites();
                log("suites " + cs.length);
            } catch (Throwable t) { log("suites err " + t); }
            try {
                Class<?> nc = Class.forName("com.android.org.conscrypt.NativeCrypto");
                log("NativeCrypto ok " + (nc != null));
            } catch (Throwable t) { log("NativeCrypto err " + t); }
            try {
                TrustManagerFactory f = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm());
                f.init((KeyStore) null);
                X509TrustManager tm = null;
                for (TrustManager t : f.getTrustManagers()) if (t instanceof X509TrustManager) tm = (X509TrustManager) t;
                log("tm " + tm.getClass().getName() + " issuers=" + (tm.getAcceptedIssuers().length > 0));
                X509TrustManagerExtensions ext = new X509TrustManagerExtensions(tm);
                java.io.File dir = new java.io.File("/system/etc/security/cacerts");
                String[] names = dir.list();
                log("cacerts " + (names == null ? -1 : names.length));
                if (names != null && names.length > 0) {
                    java.util.Arrays.sort(names);
                    java.security.cert.CertificateFactory cf = java.security.cert.CertificateFactory.getInstance("X.509");
                    X509Certificate root;
                    try (java.io.FileInputStream in = new java.io.FileInputStream(new java.io.File(dir, names[0]))) { root = (X509Certificate) cf.generateCertificate(in); }
                    // 根の証明書の自分への署名を全部確かめる（RSA・EC の P-256・P-384・P-521）
                    int ok = 0, bad = 0; java.util.TreeMap<String, Integer> kinds = new java.util.TreeMap<>();
                    for (String nm : names) {
                        try (java.io.FileInputStream in = new java.io.FileInputStream(new java.io.File(dir, nm))) {
                            X509Certificate c = (X509Certificate) cf.generateCertificate(in);
                            String k = c.getSigAlgName() + "/" + (c.getPublicKey() == null ? "null" : c.getPublicKey().getAlgorithm()
                                    + (c.getPublicKey() instanceof java.security.interfaces.ECPublicKey ? ((java.security.interfaces.ECPublicKey) c.getPublicKey()).getParams().getOrder().bitLength() : ""));
                            kinds.merge(k, 1, Integer::sum);
                            c.verify(c.getPublicKey()); ok++;
                        } catch (Throwable t) { bad++; if (bad < 4) log("verify " + nm + " " + t); }
                    }
                    log("selfsig ok=" + ok + " bad=" + bad + " " + kinds);
                    try { List<X509Certificate> r = ext.checkServerTrusted(new X509Certificate[] { root }, "RSA", "x.example"); log("root ok " + r.size()); }
                    catch (Throwable t) { log("root err " + t); for (StackTraceElement e : t.getStackTrace()) log("  " + e); }
                    // 自分で作った（どこにもつながらない）証明書は断られるはず
                    try { ext.checkServerTrusted(new X509Certificate[] { selfSigned(cf) }, "RSA", "x.example"); log("self accepted (BAD)"); }
                    catch (java.security.cert.CertificateException t) { log("self refused " + t.getClass().getSimpleName()); }
                    catch (Throwable t) { log("self err " + t); }
                }
                // 鎖が空（古い iPad のアプリ）: 断らずに空の一覧（iPad の確認を信じる）
                try { log("empty " + ext.checkServerTrusted(new X509Certificate[0], "RSA", "x.example").size()); }
                catch (Throwable t) { log("empty err " + t); }
                // cacerts が無い時は受け入れる（iPad の確認を使う）、ある時は断る
                try { ext.checkServerTrusted(new X509Certificate[] { selfSigned(java.security.cert.CertificateFactory.getInstance("X.509")) }, "RSA", "self.test"); log("self2 accepted"); }
                catch (java.security.cert.CertificateException t) { log("self2 refused"); }
                catch (Throwable t) { log("self2 err " + t); }
                HttpsURLConnection c = (HttpsURLConnection) new URL("https://example.com/").openConnection();
                c.getResponseCode();
                Certificate[] chain = c.getServerCertificates();
                X509Certificate[] x = new X509Certificate[chain.length];
                for (int i = 0; i < chain.length; i++) x[i] = (X509Certificate) chain[i];
                List<X509Certificate> clean = ext.checkServerTrusted(x, "RSA", "example.com");
                log("clean " + clean.size() + " root=" + clean.get(clean.size() - 1).getSubjectX500Principal().getName().length());
                try { ext.checkServerTrusted(x, "RSA", "wrong.invalid"); log("wrong host accepted"); } catch (Throwable t) { log("wrong host refused " + t.getClass().getSimpleName()); }
            } catch (Throwable t) { log("trust err " + t); for (StackTraceElement e : t.getStackTrace()) log("  " + e); }
            log("DONE");
        }).start();
    }
}
