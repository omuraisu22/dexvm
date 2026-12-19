package dexvm.sys.crypto;

import com.android.org.bouncycastle.asn1.x9.X9ECParameters;
import com.android.org.bouncycastle.crypto.ec.CustomNamedCurves;
import java.math.BigInteger;
import java.security.*;
import java.security.interfaces.ECPrivateKey;
import java.security.interfaces.ECPublicKey;
import java.security.spec.*;
import javax.crypto.KeyAgreementSpi;
import javax.crypto.SecretKey;

/**
 * 楕円曲線 P-256・P-384・P-521 の鍵・ECDSA 署名・ECDH（本物は Conscrypt）。
 * 点の計算は Android に入っている本物の BouncyCastle の math.ec。
 */
public final class Ec {
    private Ec() {}

    /** 1 つの曲線の決まりごと */
    static final class Curve {
        final String name;
        final X9ECParameters x;
        final BigInteger n;
        final ECParameterSpec spec;
        final int size;          // 座標 1 つのバイト数（32・48・66）
        final byte[] oid;        // 曲線の名前の番号（DER の 06 …）
        final int bits;
        Curve(String name, String oidHex, int size) {
            this.name = name;
            this.x = CustomNamedCurves.getByName(name);
            this.n = x.getN();
            this.size = size;
            this.oid = Rsa.hex(oidHex);
            this.bits = n.bitLength();
            com.android.org.bouncycastle.math.ec.ECPoint g = x.getG().normalize();
            EllipticCurve c = new EllipticCurve(new ECFieldFp(x.getCurve().getField().getCharacteristic()),
                    x.getCurve().getA().toBigInteger(), x.getCurve().getB().toBigInteger());
            spec = new ECParameterSpec(c, new ECPoint(g.getAffineXCoord().toBigInteger(), g.getAffineYCoord().toBigInteger()), n, 1);
        }
        com.android.org.bouncycastle.math.ec.ECPoint bc(ECPoint w) { return x.getCurve().createPoint(w.getAffineX(), w.getAffineY()); }
        byte[] fixed(BigInteger v) { return Rsa.i2osp(v, size); }
        /** SubjectPublicKeyInfo（X.509 の形）の頭: SEQUENCE { AlgorithmIdentifier { ecPublicKey, 曲線 }, BIT STRING { 00 04 x y } } */
        byte[] spki(ECPoint w) {
            byte[] pt = new byte[1 + 2 * size + 1];
            pt[0] = 0; pt[1] = 4;
            System.arraycopy(fixed(w.getAffineX()), 0, pt, 2, size);
            System.arraycopy(fixed(w.getAffineY()), 0, pt, 2 + size, size);
            return der(0x30, cat(algId(), der(0x03, pt)));
        }
        byte[] algId() { return der(0x30, cat(EC_OID, oid)); }
        /** PKCS#8: SEQUENCE { 0, AlgorithmIdentifier, OCTET STRING { ECPrivateKey { 1, OCTET STRING d } } } */
        byte[] p8(BigInteger d) {
            byte[] ecpk = der(0x30, cat(Rsa.hex("020101"), der(0x04, fixed(d))));
            return der(0x30, cat(Rsa.hex("020100"), algId(), der(0x04, ecpk)));
        }
        BigInteger random() {
            BigInteger d;
            do { d = new BigInteger(bits, RND); } while (d.signum() == 0 || d.compareTo(n) >= 0);
            return d;
        }
    }

    static final byte[] EC_OID = Rsa.hex("06072a8648ce3d0201");
    static final Curve P256 = new Curve("secp256r1", "06082a8648ce3d030107", 32);
    static final Curve P384 = new Curve("secp384r1", "06052b81040022", 48);
    static final Curve P521 = new Curve("secp521r1", "06052b81040023", 66);
    static final Curve[] CURVES = { P256, P384, P521 };
    // 前からある名前（ほかのファイルが使う）
    static final ECParameterSpec SPEC = P256.spec;
    private static final SecureRandom RND = new SecureRandom();

    static byte[] cat(byte[]... parts) {
        int n = 0;
        for (byte[] p : parts) n += p.length;
        byte[] r = new byte[n];
        int i = 0;
        for (byte[] p : parts) { System.arraycopy(p, 0, r, i, p.length); i += p.length; }
        return r;
    }
    /** DER の「型・長さ・中身」 */
    static byte[] der(int tag, byte[] body) {
        int n = body.length;
        byte[] len = n < 128 ? new byte[] { (byte) n } : n < 256 ? new byte[] { (byte) 0x81, (byte) n } : new byte[] { (byte) 0x82, (byte) (n >> 8), (byte) n };
        return cat(new byte[] { (byte) tag }, len, body);
    }
    static int indexOf(byte[] a, byte[] b) {
        outer:
        for (int i = 0; i + b.length <= a.length; i++) {
            for (int j = 0; j < b.length; j++) if (a[i + j] != b[j]) continue outer;
            return i;
        }
        return -1;
    }

    static Curve curveOf(ECParameterSpec p) throws InvalidKeyException {
        if (p == null) return P256;
        for (Curve c : CURVES) if (c.n.equals(p.getOrder())) return c;
        throw new InvalidKeyException("only P-256, P-384 and P-521 are supported");
    }
    static Curve curveNamed(String s) {
        String n = s.toLowerCase(java.util.Locale.ROOT);
        switch (n) {
            case "secp256r1": case "prime256v1": case "p-256": case "p256": case "1.2.840.10045.3.1.7": return P256;
            case "secp384r1": case "p-384": case "p384": case "1.3.132.0.34": return P384;
            case "secp521r1": case "p-521": case "p521": case "1.3.132.0.35": return P521;
            default: return null;
        }
    }
    /** X.509 の形の公開鍵を読む（曲線は中の番号から。点は圧縮した形も読める） */
    static Pub readSpki(byte[] e) throws InvalidKeySpecException {
        for (Curve c : CURVES) {
            if (indexOf(e, c.oid) < 0) continue;
            int un = 1 + 2 * c.size, co = 1 + c.size;
            byte[] pt;
            if (e.length >= un && e[e.length - un] == 4) { pt = new byte[un]; System.arraycopy(e, e.length - un, pt, 0, un); }
            else if (e.length >= co && (e[e.length - co] == 2 || e[e.length - co] == 3)) { pt = new byte[co]; System.arraycopy(e, e.length - co, pt, 0, co); }
            else throw new InvalidKeySpecException("cannot read EC point");
            try {
                com.android.org.bouncycastle.math.ec.ECPoint q = c.x.getCurve().decodePoint(pt).normalize();
                return new Pub(c, new ECPoint(q.getAffineXCoord().toBigInteger(), q.getAffineYCoord().toBigInteger()));
            } catch (RuntimeException x) { throw new InvalidKeySpecException("bad EC point"); }
        }
        throw new InvalidKeySpecException("only P-256, P-384 and P-521 keys are supported");
    }

    public static final class Pub implements ECPublicKey {
        final Curve c;
        final ECPoint w;
        Pub(Curve c, ECPoint w) { this.c = c; this.w = w; }
        Pub(ECPoint w) { this(P256, w); }
        @Override public ECPoint getW() { return w; }
        @Override public ECParameterSpec getParams() { return c.spec; }
        @Override public String getAlgorithm() { return "EC"; }
        @Override public String getFormat() { return "X.509"; }
        @Override public byte[] getEncoded() { return c.spki(w); }
        @Override public boolean equals(Object o) {
            return o instanceof ECPublicKey && ((ECPublicKey) o).getW().equals(w) && ((ECPublicKey) o).getParams() != null
                    && ((ECPublicKey) o).getParams().getOrder().equals(c.n);
        }
        @Override public int hashCode() { return w.hashCode(); }
        @Override public String toString() { return "EC public key (" + c.name + ")"; }
    }
    public static final class Priv implements ECPrivateKey {
        final Curve c;
        final BigInteger s;
        Priv(Curve c, BigInteger s) { this.c = c; this.s = s; }
        Priv(BigInteger s) { this(P256, s); }
        @Override public BigInteger getS() { return s; }
        @Override public ECParameterSpec getParams() { return c.spec; }
        @Override public String getAlgorithm() { return "EC"; }
        @Override public String getFormat() { return "PKCS#8"; }
        @Override public byte[] getEncoded() { return c.p8(s); }
        @Override public boolean equals(Object o) { return o instanceof ECPrivateKey && ((ECPrivateKey) o).getS().equals(s); }
        @Override public int hashCode() { return s.hashCode(); }
    }
    static Pub pubFor(Curve c, BigInteger d) {
        com.android.org.bouncycastle.math.ec.ECPoint q = c.x.getG().multiply(d).normalize();
        return new Pub(c, new ECPoint(q.getAffineXCoord().toBigInteger(), q.getAffineYCoord().toBigInteger()));
    }

    public static final class KeyPairGen extends KeyPairGeneratorSpi {
        private Curve c = P256;
        @Override public void initialize(int keysize, SecureRandom random) {
            if (keysize == 256) c = P256; else if (keysize == 384) c = P384; else if (keysize == 521) c = P521;
            else throw new InvalidParameterException("only 256, 384 and 521-bit EC keys are supported");
        }
        @Override public void initialize(AlgorithmParameterSpec params, SecureRandom random) throws InvalidAlgorithmParameterException {
            if (params instanceof ECGenParameterSpec) {
                Curve k = curveNamed(((ECGenParameterSpec) params).getName());
                if (k == null) throw new InvalidAlgorithmParameterException("unsupported curve: " + ((ECGenParameterSpec) params).getName());
                c = k;
            } else if (params instanceof ECParameterSpec) {
                try { c = curveOf((ECParameterSpec) params); } catch (InvalidKeyException e) { throw new InvalidAlgorithmParameterException(e.getMessage()); }
            } else if (params != null) throw new InvalidAlgorithmParameterException("unsupported " + params);
        }
        @Override public KeyPair generateKeyPair() {
            BigInteger d = c.random();
            return new KeyPair(pubFor(c, d), new Priv(c, d));
        }
    }

    public static final class Factory extends KeyFactorySpi {
        @Override protected PublicKey engineGeneratePublic(KeySpec spec) throws InvalidKeySpecException {
            if (spec instanceof ECPublicKeySpec) {
                try { return new Pub(curveOf(((ECPublicKeySpec) spec).getParams()), ((ECPublicKeySpec) spec).getW()); }
                catch (InvalidKeyException e) { throw new InvalidKeySpecException(e.getMessage()); }
            }
            if (spec instanceof X509EncodedKeySpec) return readSpki(((X509EncodedKeySpec) spec).getEncoded());
            throw new InvalidKeySpecException("unsupported " + spec);
        }
        @Override protected PrivateKey engineGeneratePrivate(KeySpec spec) throws InvalidKeySpecException {
            if (spec instanceof ECPrivateKeySpec) {
                try { return new Priv(curveOf(((ECPrivateKeySpec) spec).getParams()), ((ECPrivateKeySpec) spec).getS()); }
                catch (InvalidKeyException e) { throw new InvalidKeySpecException(e.getMessage()); }
            }
            if (spec instanceof PKCS8EncodedKeySpec) {
                byte[] e = ((PKCS8EncodedKeySpec) spec).getEncoded();
                for (Curve c : CURVES) {
                    if (indexOf(e, c.oid) < 0) continue;
                    // ECPrivateKey ::= SEQUENCE { version 1, privateKey OCTET STRING(size) ... }
                    byte[] head = { 2, 1, 1, 4, (byte) c.size };
                    int i = indexOf(e, head);
                    if (i >= 0 && i + 5 + c.size <= e.length) {
                        byte[] d = new byte[c.size];
                        System.arraycopy(e, i + 5, d, 0, c.size);
                        return new Priv(c, new BigInteger(1, d));
                    }
                }
                throw new InvalidKeySpecException("cannot read EC private key");
            }
            throw new InvalidKeySpecException("unsupported " + spec);
        }
        @Override protected <T extends KeySpec> T engineGetKeySpec(Key key, Class<T> c) throws InvalidKeySpecException {
            if (key instanceof ECPublicKey) {
                if (c.isAssignableFrom(ECPublicKeySpec.class)) return c.cast(new ECPublicKeySpec(((ECPublicKey) key).getW(), ((ECPublicKey) key).getParams()));
                if (c.isAssignableFrom(X509EncodedKeySpec.class)) return c.cast(new X509EncodedKeySpec(key.getEncoded()));
            } else if (key instanceof ECPrivateKey) {
                if (c.isAssignableFrom(ECPrivateKeySpec.class)) return c.cast(new ECPrivateKeySpec(((ECPrivateKey) key).getS(), ((ECPrivateKey) key).getParams()));
                if (c.isAssignableFrom(PKCS8EncodedKeySpec.class)) return c.cast(new PKCS8EncodedKeySpec(key.getEncoded()));
            }
            throw new InvalidKeySpecException("unsupported " + c);
        }
        @Override protected Key engineTranslateKey(Key key) throws InvalidKeyException {
            if (key instanceof ECPublicKey) return new Pub(curveOf(((ECPublicKey) key).getParams()), ((ECPublicKey) key).getW());
            if (key instanceof ECPrivateKey) return new Priv(curveOf(((ECPrivateKey) key).getParams()), ((ECPrivateKey) key).getS());
            throw new InvalidKeyException("not an EC key");
        }
    }

    public static class Sig extends SignatureSpi {
        private final String digest;
        private MessageDigest md;
        private java.io.ByteArrayOutputStream raw;
        private BigInteger d;
        private ECPoint q;
        private Curve c;
        protected Sig(String digest) { this.digest = digest; }
        private void start() {
            if (digest == null) { raw = new java.io.ByteArrayOutputStream(); return; }
            try { md = MessageDigest.getInstance(digest); } catch (Exception e) { throw new IllegalStateException(e); }
        }
        @Override protected void engineInitVerify(PublicKey k) throws InvalidKeyException {
            if (!(k instanceof ECPublicKey)) {
                // ほかの形の EC 公開鍵（X.509 の形で読み直す）
                if (k != null && "EC".equals(k.getAlgorithm()) && k.getEncoded() != null) {
                    try { k = readSpki(k.getEncoded()); } catch (InvalidKeySpecException e) { throw new InvalidKeyException(e.getMessage()); }
                } else throw new InvalidKeyException("not an EC public key");
            }
            c = curveOf(((ECPublicKey) k).getParams());
            q = ((ECPublicKey) k).getW(); d = null; start();
        }
        @Override protected void engineInitSign(PrivateKey k) throws InvalidKeyException {
            if (!(k instanceof ECPrivateKey)) throw new InvalidKeyException("not an EC private key");
            c = curveOf(((ECPrivateKey) k).getParams());
            d = ((ECPrivateKey) k).getS(); q = null; start();
        }
        @Override protected void engineUpdate(byte b) { if (md != null) md.update(b); else raw.write(b); }
        @Override protected void engineUpdate(byte[] b, int off, int len) { if (md != null) md.update(b, off, len); else raw.write(b, off, len); }
        private BigInteger e() {
            byte[] h = md != null ? md.digest() : raw.toByteArray();
            if (raw != null) raw.reset();
            BigInteger e = new BigInteger(1, h);
            if (h.length * 8 > c.bits) e = e.shiftRight(h.length * 8 - c.bits);
            return e;
        }
        @Override protected byte[] engineSign() throws SignatureException {
            if (d == null) throw new SignatureException("not initialized for signing");
            BigInteger e = e(), r, s, n = c.n;
            do {
                BigInteger k = c.random();
                r = c.x.getG().multiply(k).normalize().getAffineXCoord().toBigInteger().mod(n);
                s = k.modInverse(n).multiply(e.add(r.multiply(d))).mod(n);
            } while (r.signum() == 0 || s.signum() == 0);
            return derSig(r, s);
        }
        @Override protected boolean engineVerify(byte[] sig) throws SignatureException {
            if (q == null) throw new SignatureException("not initialized for verification");
            BigInteger[] rs = undoDer(sig);
            BigInteger r = rs[0], s = rs[1], n = c.n;
            if (r.signum() <= 0 || s.signum() <= 0 || r.compareTo(n) >= 0 || s.compareTo(n) >= 0) return false;
            BigInteger w = s.modInverse(n), e = e();
            com.android.org.bouncycastle.math.ec.ECPoint p;
            try {
                p = c.x.getG().multiply(e.multiply(w).mod(n)).add(c.bc(q).multiply(r.multiply(w).mod(n))).normalize();
            } catch (RuntimeException x) { return false; }
            if (p.isInfinity()) return false;
            return p.getAffineXCoord().toBigInteger().mod(n).equals(r);
        }
        static byte[] derSig(BigInteger r, BigInteger s) { return der(0x30, cat(der(2, r.toByteArray()), der(2, s.toByteArray()))); }
        static BigInteger[] undoDer(byte[] b) throws SignatureException {
            try {
                if (b[0] != 0x30) throw new SignatureException("bad signature");
                int i = 2;
                if ((b[1] & 0x80) != 0) i += b[1] & 0x7f;
                BigInteger[] out = new BigInteger[2];
                for (int k = 0; k < 2; k++) {
                    if (b[i] != 2) throw new SignatureException("bad signature");
                    int l = b[i + 1] & 0xff, h = 2;
                    if (l == 0x81) { l = b[i + 2] & 0xff; h = 3; }
                    else if (l > 0x80) throw new SignatureException("bad signature");
                    byte[] v = new byte[l]; System.arraycopy(b, i + h, v, 0, l);
                    out[k] = new BigInteger(v);
                    i += h + l;
                }
                return out;
            } catch (ArrayIndexOutOfBoundsException | NegativeArraySizeException e) { throw new SignatureException("bad signature"); }
        }
        @Override protected void engineSetParameter(String p, Object v) { throw new InvalidParameterException(); }
        @Override protected Object engineGetParameter(String p) { return null; }
    }
    public static final class NONE extends Sig { public NONE() { super(null); } }
    public static final class SHA1 extends Sig { public SHA1() { super("SHA-1"); } }
    public static final class SHA224 extends Sig { public SHA224() { super("SHA-224"); } }
    public static final class SHA256 extends Sig { public SHA256() { super("SHA-256"); } }
    public static final class SHA384 extends Sig { public SHA384() { super("SHA-384"); } }
    public static final class SHA512 extends Sig { public SHA512() { super("SHA-512"); } }

    public static final class Ecdh extends KeyAgreementSpi {
        private BigInteger d;
        private Curve c;
        private byte[] secret;
        @Override protected void engineInit(Key key, SecureRandom random) throws InvalidKeyException {
            if (!(key instanceof ECPrivateKey)) throw new InvalidKeyException("not an EC private key");
            c = curveOf(((ECPrivateKey) key).getParams());
            d = ((ECPrivateKey) key).getS(); secret = null;
        }
        @Override protected void engineInit(Key key, AlgorithmParameterSpec params, SecureRandom random) throws InvalidKeyException { engineInit(key, random); }
        @Override protected Key engineDoPhase(Key key, boolean lastPhase) throws InvalidKeyException {
            if (!(key instanceof ECPublicKey)) throw new InvalidKeyException("not an EC public key");
            if (curveOf(((ECPublicKey) key).getParams()) != c) throw new InvalidKeyException("keys are on different curves");
            com.android.org.bouncycastle.math.ec.ECPoint p = c.bc(((ECPublicKey) key).getW()).multiply(d).normalize();
            secret = c.fixed(p.getAffineXCoord().toBigInteger());
            return null;
        }
        @Override protected byte[] engineGenerateSecret() { byte[] s = secret; secret = null; return s; }
        @Override protected int engineGenerateSecret(byte[] out, int off) throws javax.crypto.ShortBufferException {
            if (out.length - off < secret.length) throw new javax.crypto.ShortBufferException();
            int n = secret.length;
            System.arraycopy(secret, 0, out, off, n); secret = null; return n;
        }
        @Override protected SecretKey engineGenerateSecret(String alg) { return new javax.crypto.spec.SecretKeySpec(engineGenerateSecret(), alg); }
    }
}
