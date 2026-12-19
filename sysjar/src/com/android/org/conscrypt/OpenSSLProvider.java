package com.android.org.conscrypt;

import java.security.Provider;

/**
 * 本物の Android では Conscrypt（BoringSSL）が「AndroidOpenSSL」という名前で暗号を出している。
 * DexVM では同じ名前・同じクラス名で、Java で書いた計算（dexvm.sys.Digests）を出す。今は MessageDigest と、証明書の読み取り（BouncyCastle の本物）。
 */
public final class OpenSSLProvider extends Provider {
    public OpenSSLProvider() { this("AndroidOpenSSL"); }
    public OpenSSLProvider(String name) {
        super(name, 1.0, "Android's OpenSSL-backed security provider (DexVM)");
        String d = "dexvm.sys.Digests$";
        put("MessageDigest.MD5", d + "Md5");
        put("MessageDigest.SHA-1", d + "Sha1");
        put("Alg.Alias.MessageDigest.SHA1", "SHA-1");
        put("Alg.Alias.MessageDigest.SHA", "SHA-1");
        put("MessageDigest.SHA-224", d + "Sha224");
        put("Alg.Alias.MessageDigest.SHA224", "SHA-224");
        put("MessageDigest.SHA-256", d + "Sha256");
        put("Alg.Alias.MessageDigest.SHA256", "SHA-256");
        put("MessageDigest.SHA-384", d + "Sha384");
        put("Alg.Alias.MessageDigest.SHA384", "SHA-384");
        put("MessageDigest.SHA-512", d + "Sha512");
        put("Alg.Alias.MessageDigest.SHA512", "SHA-512");
        // 乱数（本物と同じ名前 SHA1PRNG）
        put("SecureRandom.SHA1PRNG", "com.android.org.conscrypt.OpenSSLRandom");
        put("SecureRandom.SHA1PRNG ImplementedIn", "Software");
        // 証明書の読み取り（X.509）: Android に入っている本物の BouncyCastle のものを使う
        put("CertificateFactory.X509", "com.android.org.bouncycastle.jcajce.provider.asymmetric.x509.CertificateFactory");
        put("Alg.Alias.CertificateFactory.X.509", "X509");
        // https（本物は Conscrypt の OpenSSLContextImpl。DexVM は暗号を iPad がする: dexvm.sys.net.*）
        String n = "dexvm.sys.net.";
        put("SSLContext.TLS", n + "TlsContext");
        put("SSLContext.Default", n + "TlsContext");
        put("SSLContext.TLSv1.2", n + "TlsContext");
        put("SSLContext.TLSv1.3", n + "TlsContext");
        put("Alg.Alias.SSLContext.SSL", "TLS");
        put("Alg.Alias.SSLContext.TLSv1", "TLS");
        put("Alg.Alias.SSLContext.TLSv1.1", "TLS");
        put("TrustManagerFactory.PKIX", n + "TrustManagerFactoryImpl");
        put("Alg.Alias.TrustManagerFactory.X509", "PKIX");

        // 共通鍵・HMAC・RSA 署名・P-256（本物は BoringSSL。DexVM は dexvm.sys.crypto の Java と、Android の BouncyCastle の部品）
        String c = "dexvm.sys.crypto.";
        put("Cipher.AES", c + "AesCipher");
        put("Cipher.AES SupportedModes", "ECB|CBC|CTR|GCM");
        put("Cipher.AES SupportedPaddings", "NOPADDING|PKCS5PADDING|PKCS7PADDING");
        put("Cipher.AES/GCM/NoPadding", c + "AesCipher$GcmNoPadding");
        put("Cipher.AES/CBC/PKCS5Padding", c + "AesCipher$CbcPkcs5");
        put("Alg.Alias.Cipher.AES/CBC/PKCS7Padding", "AES/CBC/PKCS5Padding");
        put("Alg.Alias.Cipher.AES_128", "AES");
        put("Alg.Alias.Cipher.AES_256", "AES");
        put("Cipher.ChaCha20/Poly1305/NoPadding", c + "ChaCha");
        put("AlgorithmParameters.GCM", c + "Params$GCM");
        put("AlgorithmParameters.AES", c + "Params$AES");
        for (String k : new String[] { "AES", "ChaCha20", "DESede", "HmacMD5", "HmacSHA1", "HmacSHA224", "HmacSHA256", "HmacSHA384", "HmacSHA512" })
            put("KeyGenerator." + k, c + "SecretKeyGen$" + k);
        for (String k : new String[] { "MD5", "SHA1", "SHA224", "SHA256", "SHA384", "SHA512" })
            put("Mac.Hmac" + k, c + "Hmac$" + k);
        put("Alg.Alias.Mac.HmacSHA-1", "HmacSHA1");
        put("Alg.Alias.Mac.HmacSHA-256", "HmacSHA256");
        String bc = "com.android.org.bouncycastle.jcajce.provider.asymmetric.rsa.";
        put("KeyPairGenerator.RSA", bc + "KeyPairGeneratorSpi");
        put("KeyFactory.RSA", bc + "KeyFactorySpi");
        put("Cipher.RSA", bc + "CipherSpi$NoPadding");
        put("Cipher.RSA SupportedPaddings", "NOPADDING|PKCS1PADDING|OAEPPADDING|OAEPWITHSHA-1ANDMGF1PADDING|OAEPWITHSHA-256ANDMGF1PADDING");
        for (String k : new String[] { "SHA1", "SHA224", "SHA256", "SHA384", "SHA512" }) {
            put("Signature." + k + "withRSA", c + "Rsa$" + k);
            put("Signature." + k + "withECDSA", c + "Ec$" + k);
        }
        put("Signature.NONEwithECDSA", c + "Ec$NONE");
        put("KeyPairGenerator.EC", c + "Ec$KeyPairGen");
        put("KeyFactory.EC", c + "Ec$Factory");
        put("KeyAgreement.ECDH", c + "Ec$Ecdh");
        put("Alg.Alias.KeyPairGenerator.ECDSA", "EC");
        put("Alg.Alias.KeyFactory.ECDSA", "EC");
        // Android の BouncyCastle は証明書の公開鍵を KeyFactory.getInstance("番号") で作る。
        // 本物は Conscrypt が証明書を読むので EC の番号が無い → 足さないと EC の証明書の getPublicKey() が null になる
        // 証明書の署名は名前でなく番号（OID）で探される
        String[][] sigOids = {
            { "1.2.840.10045.4.1", "SHA1withECDSA" }, { "1.2.840.10045.4.3.1", "SHA224withECDSA" }, { "1.2.840.10045.4.3.2", "SHA256withECDSA" },
            { "1.2.840.10045.4.3.3", "SHA384withECDSA" }, { "1.2.840.10045.4.3.4", "SHA512withECDSA" },
            { "1.2.840.113549.1.1.5", "SHA1withRSA" }, { "1.2.840.113549.1.1.14", "SHA224withRSA" }, { "1.2.840.113549.1.1.11", "SHA256withRSA" },
            { "1.2.840.113549.1.1.12", "SHA384withRSA" }, { "1.2.840.113549.1.1.13", "SHA512withRSA" },
        };
        for (String[] o : sigOids) { put("Alg.Alias.Signature." + o[0], o[1]); put("Alg.Alias.Signature.OID." + o[0], o[1]); }
        put("Alg.Alias.KeyFactory.1.2.840.10045.2.1", "EC");
        put("Alg.Alias.KeyFactory.OID.1.2.840.10045.2.1", "EC");
        put("Alg.Alias.KeyFactory.1.2.840.113549.1.1.1", "RSA");
        put("Alg.Alias.KeyFactory.OID.1.2.840.113549.1.1.1", "RSA");
    }
}
