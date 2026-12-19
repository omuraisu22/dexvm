package dexvm.sys.net;

import java.security.Principal;
import java.security.cert.Certificate;
import javax.net.ssl.SSLPeerUnverifiedException;
import javax.net.ssl.SSLSession;
import javax.net.ssl.SSLSessionContext;

/** 暗号つきの接続の情報。証明書の確かめは iPad が済ませている。相手の証明書の鎖は iPad から受け取る（古い iPad のアプリでは無い） */
final class TlsSession implements SSLSession {
    private final String host; private final int port; private final boolean valid;
    private final long created = System.currentTimeMillis();
    private final java.util.HashMap<String, Object> values = new java.util.HashMap<>();
    private final byte[] id = new byte[32];
    private final java.security.cert.X509Certificate[] peer;
    TlsSession(String host, int port) { this(host, port, true, null); }
    TlsSession(String host, int port, boolean valid) { this(host, port, valid, null); }
    private String protocol = "TLSv1.3", suite = "TLS_AES_128_GCM_SHA256";
    /** SSLEngine の握手で本当に決まった版と暗号の組 */
    TlsSession(String host, int port, byte[][] chain, String protocol, String suite) {
        this(host, port, true, chain);
        this.protocol = protocol; this.suite = suite;
    }
    TlsSession(String host, int port, boolean valid, byte[][] chain) {
        this.host = host; this.port = port; this.valid = valid;
        if (valid) dexvm.sys.Sys.randomBytes(id);
        this.peer = parse(chain);
    }
    private static java.security.cert.X509Certificate[] parse(byte[][] chain) {
        if (chain == null || chain.length == 0) return null;
        try {
            java.security.cert.CertificateFactory cf = java.security.cert.CertificateFactory.getInstance("X.509");
            java.security.cert.X509Certificate[] out = new java.security.cert.X509Certificate[chain.length];
            for (int i = 0; i < chain.length; i++)
                out[i] = (java.security.cert.X509Certificate) cf.generateCertificate(new java.io.ByteArrayInputStream(chain[i]));
            return out;
        } catch (Exception e) {
            dexvm.sys.Sys.log("証明書の鎖が読めません: " + e);
            return null;
        }
    }
    public byte[] getId() { return valid ? id.clone() : new byte[0]; }
    public SSLSessionContext getSessionContext() { return null; }
    public long getCreationTime() { return created; }
    public long getLastAccessedTime() { return created; }
    public void invalidate() {}
    public boolean isValid() { return valid; }
    public void putValue(String n, Object v) { values.put(n, v); }
    public Object getValue(String n) { return values.get(n); }
    public void removeValue(String n) { values.remove(n); }
    public String[] getValueNames() { return values.keySet().toArray(new String[0]); }
    public Certificate[] getPeerCertificates() throws SSLPeerUnverifiedException {
        if (peer == null) throw new SSLPeerUnverifiedException("DexVM: 証明書は iPad が確かめています");
        return peer.clone();
    }
    public Certificate[] getLocalCertificates() { return null; }
    public javax.security.cert.X509Certificate[] getPeerCertificateChain() throws SSLPeerUnverifiedException {
        if (peer == null) throw new SSLPeerUnverifiedException("DexVM: 証明書は iPad が確かめています");
        try {
            javax.security.cert.X509Certificate[] out = new javax.security.cert.X509Certificate[peer.length];
            for (int i = 0; i < peer.length; i++) out[i] = javax.security.cert.X509Certificate.getInstance(peer[i].getEncoded());
            return out;
        } catch (Exception e) { throw new SSLPeerUnverifiedException(String.valueOf(e)); }
    }
    public Principal getPeerPrincipal() throws SSLPeerUnverifiedException {
        if (peer == null) throw new SSLPeerUnverifiedException("DexVM");
        return peer[0].getSubjectX500Principal();
    }
    public Principal getLocalPrincipal() { return null; }
    public String getCipherSuite() { return valid ? suite : "SSL_NULL_WITH_NULL_NULL"; }
    public String getProtocol() { return valid ? protocol : "NONE"; }
    public String getPeerHost() { return host; }
    public int getPeerPort() { return port; }
    public int getPacketBufferSize() { return 16709; }
    public int getApplicationBufferSize() { return 16384; }
}
