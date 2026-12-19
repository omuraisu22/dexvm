package com.example.cryptotest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import android.widget.Toast;
import java.security.*;
import javax.crypto.*;
import javax.crypto.spec.*;
import javax.net.ssl.*;
public class MainActivity extends Activity {
    interface T { Object run() throws Throwable; }
    static void t(String name, T f) {
        try { Object r = f.run(); Log.i("CT", name + " ok " + r); }
        catch (Throwable e) {
            StringBuilder sb = new StringBuilder(name + " FAIL " + e);
            StackTraceElement[] st = e.getStackTrace();
            for (int i = 0; i < Math.min(6, st.length); i++) sb.append("\n    at ").append(st[i]);
            if (e.getCause() != null) sb.append("\n  cause ").append(e.getCause());
            Log.i("CT", sb.toString());
        }
    }
    static String hex(byte[] b) { StringBuilder s = new StringBuilder(); for (int i = 0; i < Math.min(8, b.length); i++) s.append(String.format("%02x", b[i])); return s.toString(); }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Toast.makeText(this, "toast test", Toast.LENGTH_SHORT).show();
        new Thread(() -> {
            byte[] data = "hello".getBytes();
            t("fmtbyte", () -> String.format("%02x %x %d", (byte) -86, (byte) -1, (byte) -5) + " " + ((Object) Byte.valueOf((byte) -86)).getClass().getName());
            t("fmtshort", () -> String.format("%x", (short) -2));
            t("sha256", () -> hex(MessageDigest.getInstance("SHA-256").digest(data)));
            t("md5", () -> hex(MessageDigest.getInstance("MD5").digest(data)));
            t("sha1", () -> hex(MessageDigest.getInstance("SHA-1").digest(data)));
            t("hmac", () -> { Mac m = Mac.getInstance("HmacSHA256"); m.init(new SecretKeySpec(new byte[16], "HmacSHA256")); return hex(m.doFinal(data)); });
            t("aes-cbc", () -> { Cipher c = Cipher.getInstance("AES/CBC/PKCS5Padding"); c.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(new byte[16], "AES"), new IvParameterSpec(new byte[16])); return hex(c.doFinal(data)); });
            t("aes-gcm", () -> { Cipher c = Cipher.getInstance("AES/GCM/NoPadding"); c.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(new byte[16], "AES"), new GCMParameterSpec(128, new byte[12])); return hex(c.doFinal(data)); });
            t("aes-ecb", () -> { Cipher c = Cipher.getInstance("AES/ECB/NoPadding"); c.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(new byte[16], "AES")); return hex(c.doFinal(new byte[16])); });
            t("keygen", () -> { KeyGenerator k = KeyGenerator.getInstance("AES"); k.init(128); return k.generateKey().getEncoded().length; });
            t("random", () -> { byte[] r = new byte[8]; new SecureRandom().nextBytes(r); return r.length; });
            t("pbkdf2", () -> hex(SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(new PBEKeySpec("pw".toCharArray(), new byte[8], 1000, 256)).getEncoded()));
            t("rsa-gen", () -> { KeyPairGenerator g = KeyPairGenerator.getInstance("RSA"); g.initialize(1024); return g.generateKeyPair().getPublic().getAlgorithm(); });
            t("ec-gen", () -> { KeyPairGenerator g = KeyPairGenerator.getInstance("EC"); g.initialize(256); KeyPair kp = g.generateKeyPair(); Signature s = Signature.getInstance("SHA256withECDSA"); s.initSign(kp.getPrivate()); s.update(data); byte[] sig = s.sign(); s.initVerify(kp.getPublic()); s.update(data); return s.verify(sig); });
            t("certfactory", () -> java.security.cert.CertificateFactory.getInstance("X.509").getType());
            t("sslcontext", () -> { SSLContext c = SSLContext.getInstance("TLS"); c.init(null, null, null); return c.getProtocol() + " " + c.getSocketFactory().getClass().getName(); });
            t("ssldefault", () -> SSLContext.getDefault().getSocketFactory().getDefaultCipherSuites().length);
            t("tmf", () -> { TrustManagerFactory f = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm()); f.init((KeyStore) null); return f.getTrustManagers()[0].getClass().getName(); });
            t("x509ext", () -> { TrustManagerFactory f = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm()); f.init((KeyStore) null); return new android.net.http.X509TrustManagerExtensions((X509TrustManager) f.getTrustManagers()[0]).getClass().getSimpleName(); });
            t("engine", () -> { SSLContext c = SSLContext.getInstance("TLS"); c.init(null, null, null); SSLEngine e = c.createSSLEngine("example.com", 443); return e.getSupportedCipherSuites().length; });
            t("providers", () -> { StringBuilder s = new StringBuilder(); for (Provider p : Security.getProviders()) s.append(p.getName()).append(' '); return s; });
            Log.i("CT", "done");
        }).start();
    }
}
