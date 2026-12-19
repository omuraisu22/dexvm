package dexvm.sys.crypto;

import android.security.keystore.KeyGenParameterSpec;
import java.io.*;
import java.security.*;
import java.security.cert.Certificate;
import java.security.spec.*;
import java.util.*;
import javax.crypto.KeyGeneratorSpi;
import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;

/**
 * 「AndroidKeyStore」の代わり。本物は鍵を keystore2（TEE）の中に置き、取り出せない。
 * DexVM は鍵をふつうの鍵として作り、アプリの no_backup フォルダのファイルに書いて覚えておく（ハードウェアの守りは無い）。
 */
public final class KeyStoreProvider extends Provider {
    public KeyStoreProvider() {
        super("AndroidKeyStore", 1.0, "Android KeyStore security provider (DexVM, software)");
        String p = "dexvm.sys.crypto.KeyStoreProvider$";
        put("KeyStore.AndroidKeyStore", p + "Store");
        put("KeyGenerator.AES", p + "SecretGen$AES");
        put("KeyGenerator.HmacSHA1", p + "SecretGen$HmacSHA1");
        put("KeyGenerator.HmacSHA224", p + "SecretGen$HmacSHA224");
        put("KeyGenerator.HmacSHA256", p + "SecretGen$HmacSHA256");
        put("KeyGenerator.HmacSHA384", p + "SecretGen$HmacSHA384");
        put("KeyGenerator.HmacSHA512", p + "SecretGen$HmacSHA512");
        put("KeyPairGenerator.RSA", p + "PairGen$RSA");
        put("KeyPairGenerator.EC", p + "PairGen$EC");
    }

    // ---- 鍵のしまい場所（プロセスで 1 つ） ----
    static final class Entry {
        SecretKey secret; PrivateKey priv; PublicKey pub; Date date = new Date();
    }
    static final LinkedHashMap<String, Entry> keys = new LinkedHashMap<>();
    static boolean loaded;

    static File file() {
        try {
            android.app.Application a = android.app.ActivityThread.currentApplication();
            if (a != null) return new File(a.getNoBackupFilesDir(), "dexvm-androidkeystore.bin");
        } catch (Throwable ignored) {}
        return null;
    }
    static synchronized void load() {
        if (loaded) return;
        File f = file();
        if (f == null) return;
        loaded = true;
        if (!f.exists()) return;
        try (DataInputStream in = new DataInputStream(new BufferedInputStream(new FileInputStream(f)))) {
            int n = in.readInt();
            for (int i = 0; i < n; i++) {
                String alias = in.readUTF(); int type = in.readByte(); String alg = in.readUTF();
                Entry e = new Entry(); e.date = new Date(in.readLong());
                byte[] a = new byte[in.readInt()]; in.readFully(a);
                if (type == 0) e.secret = new SecretKeySpec(a, alg);
                else {
                    byte[] b = new byte[in.readInt()]; in.readFully(b);
                    KeyFactory kf = KeyFactory.getInstance(alg);
                    e.priv = kf.generatePrivate(new PKCS8EncodedKeySpec(a));
                    e.pub = kf.generatePublic(new X509EncodedKeySpec(b));
                }
                keys.put(alias, e);
            }
        } catch (Exception ex) { dexvm.sys.Sys.log("AndroidKeyStore のファイルを読めなかった: " + ex); }
    }
    static synchronized void save() {
        File f = file();
        if (f == null) return;
        try {
            f.getParentFile().mkdirs();
            File tmp = new File(f.getPath() + ".tmp");
            try (DataOutputStream out = new DataOutputStream(new BufferedOutputStream(new FileOutputStream(tmp)))) {
                out.writeInt(keys.size());
                for (Map.Entry<String, Entry> m : keys.entrySet()) {
                    Entry e = m.getValue();
                    out.writeUTF(m.getKey());
                    out.writeByte(e.secret != null ? 0 : 1);
                    out.writeUTF(e.secret != null ? e.secret.getAlgorithm() : e.priv.getAlgorithm());
                    out.writeLong(e.date.getTime());
                    byte[] a = e.secret != null ? e.secret.getEncoded() : e.priv.getEncoded();
                    out.writeInt(a.length); out.write(a);
                    if (e.secret == null) { byte[] b = e.pub.getEncoded(); out.writeInt(b.length); out.write(b); }
                }
            }
            tmp.renameTo(f);
        } catch (Exception ex) { dexvm.sys.Sys.log("AndroidKeyStore のファイルに書けなかった: " + ex); }
    }
    static synchronized void put(String alias, Entry e) { load(); keys.put(alias, e); save(); }

    /** 鍵の組の「証明書」（本物は自己署名の X.509。DexVM は公開鍵を持つだけの入れ物） */
    static final class Cert extends Certificate {
        final PublicKey pub;
        Cert(PublicKey pub) { super("X.509"); this.pub = pub; }
        @Override public byte[] getEncoded() { return pub.getEncoded(); }
        @Override public void verify(PublicKey key) {}
        @Override public void verify(PublicKey key, String sigProvider) {}
        @Override public String toString() { return "DexVM AndroidKeyStore certificate (" + pub.getAlgorithm() + ")"; }
        @Override public PublicKey getPublicKey() { return pub; }
    }

    public static final class Store extends KeyStoreSpi {
        @Override public Key engineGetKey(String alias, char[] password) {
            synchronized (KeyStoreProvider.class) { load(); Entry e = keys.get(alias); return e == null ? null : e.secret != null ? e.secret : e.priv; }
        }
        @Override public Certificate[] engineGetCertificateChain(String alias) {
            Certificate c = engineGetCertificate(alias);
            return c == null ? null : new Certificate[] { c };
        }
        @Override public Certificate engineGetCertificate(String alias) {
            synchronized (KeyStoreProvider.class) { load(); Entry e = keys.get(alias); return e == null || e.pub == null ? null : new Cert(e.pub); }
        }
        @Override public Date engineGetCreationDate(String alias) {
            synchronized (KeyStoreProvider.class) { load(); Entry e = keys.get(alias); return e == null ? null : e.date; }
        }
        @Override public void engineSetKeyEntry(String alias, Key key, char[] password, Certificate[] chain) throws KeyStoreException {
            Entry e = new Entry();
            if (key instanceof SecretKey) e.secret = (SecretKey) key;
            else if (key instanceof PrivateKey && chain != null && chain.length > 0) { e.priv = (PrivateKey) key; e.pub = chain[0].getPublicKey(); }
            else throw new KeyStoreException("unsupported key entry");
            put(alias, e);
        }
        @Override public void engineSetKeyEntry(String alias, byte[] key, Certificate[] chain) throws KeyStoreException { throw new KeyStoreException("not supported"); }
        @Override public void engineSetCertificateEntry(String alias, Certificate cert) throws KeyStoreException { throw new KeyStoreException("not supported"); }
        @Override public void engineDeleteEntry(String alias) { synchronized (KeyStoreProvider.class) { load(); if (keys.remove(alias) != null) save(); } }
        @Override public Enumeration<String> engineAliases() { synchronized (KeyStoreProvider.class) { load(); return Collections.enumeration(new ArrayList<>(keys.keySet())); } }
        @Override public boolean engineContainsAlias(String alias) { synchronized (KeyStoreProvider.class) { load(); return keys.containsKey(alias); } }
        @Override public int engineSize() { synchronized (KeyStoreProvider.class) { load(); return keys.size(); } }
        @Override public boolean engineIsKeyEntry(String alias) { return engineContainsAlias(alias); }
        @Override public boolean engineIsCertificateEntry(String alias) { return false; }
        @Override public String engineGetCertificateAlias(Certificate cert) {
            synchronized (KeyStoreProvider.class) {
                load();
                for (Map.Entry<String, Entry> m : keys.entrySet()) if (m.getValue().pub != null && m.getValue().pub.equals(cert.getPublicKey())) return m.getKey();
            }
            return null;
        }
        @Override public void engineStore(OutputStream stream, char[] password) { save(); }
        @Override public void engineLoad(InputStream stream, char[] password) { load(); }
    }

    public static class SecretGen extends KeyGeneratorSpi {
        private final String alg; private final int defBits;
        private String alias; private int bits;
        protected SecretGen(String alg, int defBits) { this.alg = alg; this.defBits = defBits; this.bits = defBits; }
        @Override protected void engineInit(SecureRandom r) { throw new IllegalStateException("AndroidKeyStore needs KeyGenParameterSpec"); }
        @Override protected void engineInit(int keysize, SecureRandom r) { throw new IllegalStateException("AndroidKeyStore needs KeyGenParameterSpec"); }
        @Override protected void engineInit(AlgorithmParameterSpec params, SecureRandom r) throws InvalidAlgorithmParameterException {
            if (!(params instanceof KeyGenParameterSpec)) throw new InvalidAlgorithmParameterException("KeyGenParameterSpec required");
            KeyGenParameterSpec s = (KeyGenParameterSpec) params;
            alias = s.getKeystoreAlias();
            bits = s.getKeySize() > 0 ? s.getKeySize() : defBits;
        }
        @Override protected SecretKey engineGenerateKey() {
            if (alias == null) throw new IllegalStateException("not initialized");
            byte[] k = new byte[bits / 8];
            new SecureRandom().nextBytes(k);
            Entry e = new Entry(); e.secret = new SecretKeySpec(k, alg);
            put(alias, e);
            return e.secret;
        }
        public static final class AES extends SecretGen { public AES() { super("AES", 256); } }
        public static final class HmacSHA1 extends SecretGen { public HmacSHA1() { super("HmacSHA1", 160); } }
        public static final class HmacSHA224 extends SecretGen { public HmacSHA224() { super("HmacSHA224", 224); } }
        public static final class HmacSHA256 extends SecretGen { public HmacSHA256() { super("HmacSHA256", 256); } }
        public static final class HmacSHA384 extends SecretGen { public HmacSHA384() { super("HmacSHA384", 384); } }
        public static final class HmacSHA512 extends SecretGen { public HmacSHA512() { super("HmacSHA512", 512); } }
    }

    public static class PairGen extends KeyPairGeneratorSpi {
        private final String alg; private String alias; private AlgorithmParameterSpec inner; private int bits;
        protected PairGen(String alg) { this.alg = alg; }
        @Override public void initialize(int keysize, SecureRandom r) { throw new IllegalStateException("AndroidKeyStore needs KeyGenParameterSpec"); }
        @Override public void initialize(AlgorithmParameterSpec params, SecureRandom r) throws InvalidAlgorithmParameterException {
            if (!(params instanceof KeyGenParameterSpec)) throw new InvalidAlgorithmParameterException("KeyGenParameterSpec required");
            KeyGenParameterSpec s = (KeyGenParameterSpec) params;
            alias = s.getKeystoreAlias(); inner = s.getAlgorithmParameterSpec(); bits = s.getKeySize();
        }
        @Override public KeyPair generateKeyPair() {
            if (alias == null) throw new IllegalStateException("not initialized");
            try {
                KeyPairGenerator g = KeyPairGenerator.getInstance(alg, "AndroidOpenSSL");
                if (inner != null) g.initialize(inner);
                else g.initialize(bits > 0 ? bits : alg.equals("EC") ? 256 : 2048);
                KeyPair kp = g.generateKeyPair();
                Entry e = new Entry(); e.priv = kp.getPrivate(); e.pub = kp.getPublic();
                put(alias, e);
                return kp;
            } catch (GeneralSecurityException ex) { throw new ProviderException(ex); }
        }
        public static final class RSA extends PairGen { public RSA() { super("RSA"); } }
        public static final class EC extends PairGen { public EC() { super("EC"); } }
    }
}
