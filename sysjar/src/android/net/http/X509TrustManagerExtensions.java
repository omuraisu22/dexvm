package android.net.http;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.security.cert.CertificateException;
import java.security.cert.X509Certificate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import javax.net.ssl.X509TrustManager;

/**
 * 本物と同じ形（アプリ・OkHttp が証明書の鎖を確かめる時に使う）。
 * DexVM の https は iPad が暗号と証明書の確認をするので、次の 2 つの時は iPad の確認を信じる:
 * - 鎖が空（古い iPad のアプリは鎖を渡さない）
 * - 端末の信頼する証明書（/system/etc/security/cacerts）が無くて、Java では確かめられない
 */
public class X509TrustManagerExtensions {
    private final X509TrustManager tm;
    private final Method check;
    private final Method isUser;
    private final Method sameConfig;

    public X509TrustManagerExtensions(X509TrustManager tm) throws IllegalArgumentException {
        this.tm = tm;
        try {
            check = tm.getClass().getMethod("checkServerTrusted", X509Certificate[].class, String.class, String.class);
        } catch (NoSuchMethodException e) {
            throw new IllegalArgumentException("Required method checkServerTrusted(X509Certificate[], String, String) missing");
        }
        Method u = null, s = null;
        try { u = tm.getClass().getMethod("isUserAddedCertificate", X509Certificate.class); } catch (NoSuchMethodException e) {}
        try { s = tm.getClass().getMethod("isSameTrustConfiguration", String.class, String.class); } catch (NoSuchMethodException e) {}
        isUser = u; sameConfig = s;
    }

    @SuppressWarnings("unchecked")
    public List<X509Certificate> checkServerTrusted(X509Certificate[] chain, String authType, String host)
            throws CertificateException {
        if (chain == null || chain.length == 0) return new ArrayList<>();
        Throwable c;
        try {
            return (List<X509Certificate>) check.invoke(tm, chain, authType, host);
        } catch (IllegalAccessException e) {
            throw new CertificateException("Failed to call checkServerTrusted", e);
        } catch (InvocationTargetException e) {
            c = e.getCause();
        } catch (RuntimeException e) {   // 包まずに投げられた時（CertificateException は検査例外なので、ここでは Throwable として受ける）
            throw e;
        } catch (Exception e) {
            c = e;
        }
        if (c instanceof CertificateException && !systemCaPresent()) {
            dexvm.sys.Sys.log("証明書: 端末の信頼する証明書（cacerts）が無いので、iPad の確認を使います（" + host + "）");
            return new ArrayList<>(Arrays.asList(chain));
        }
        if (c instanceof CertificateException) throw (CertificateException) c;
        if (c instanceof RuntimeException) throw (RuntimeException) c;
        throw new CertificateException(c);
    }

    public boolean isUserAddedCertificate(X509Certificate cert) {
        if (isUser == null) return false;
        try { return (Boolean) isUser.invoke(tm, cert); } catch (Exception e) { return false; }
    }

    public boolean isSameTrustConfiguration(String hostname1, String hostname2) {
        if (sameConfig == null) return true;
        try { return (Boolean) sameConfig.invoke(tm, hostname1, hostname2); } catch (Exception e) { return true; }
    }

    private static volatile Boolean caPresent;
    /** 端末の信頼する証明書があるか（1 回だけ調べる） */
    static boolean systemCaPresent() {
        Boolean b = caPresent;
        if (b == null) {
            boolean any = false;
            for (String d : new String[] {"/system/etc/security/cacerts", "/apex/com.android.conscrypt/cacerts"}) {
                String[] l = new java.io.File(d).list();
                if (l != null && l.length > 0) { any = true; break; }
            }
            caPresent = b = any;
        }
        return b;
    }
}
