package dexvm.net;

import java.security.Principal;
import java.security.cert.Certificate;
import javax.net.ssl.SSLPeerUnverifiedException;
import javax.net.ssl.SSLSession;
import javax.net.ssl.SSLSessionContext;

/** 暗号つきの接続の情報（中身の証明書は iPad しか知らない） */
public class TlsSession implements SSLSession {
    private final String host; private final int port;
    private final long created = System.currentTimeMillis();
    private final java.util.HashMap<String, Object> values = new java.util.HashMap<>();
    public TlsSession(String host, int port) { this.host = host; this.port = port; }
    public byte[] getId() { return new byte[0]; }
    public SSLSessionContext getSessionContext() { return null; }
    public long getCreationTime() { return created; }
    public long getLastAccessedTime() { return created; }
    public void invalidate() {}
    public boolean isValid() { return true; }
    public void putValue(String n, Object v) { values.put(n, v); }
    public Object getValue(String n) { return values.get(n); }
    public void removeValue(String n) { values.remove(n); }
    public String[] getValueNames() { return values.keySet().toArray(new String[0]); }
    public Certificate[] getPeerCertificates() throws SSLPeerUnverifiedException { throw new SSLPeerUnverifiedException("DexVM: 証明書は iPad が確かめています"); }
    public Certificate[] getLocalCertificates() { return null; }
    public javax.security.cert.X509Certificate[] getPeerCertificateChain() throws SSLPeerUnverifiedException { throw new SSLPeerUnverifiedException("DexVM"); }
    public Principal getPeerPrincipal() throws SSLPeerUnverifiedException { throw new SSLPeerUnverifiedException("DexVM"); }
    public Principal getLocalPrincipal() { return null; }
    public String getCipherSuite() { return "TLS_AES_128_GCM_SHA256"; }
    public String getProtocol() { return "TLSv1.3"; }
    public String getPeerHost() { return host; }
    public int getPeerPort() { return port; }
    public int getPacketBufferSize() { return 16709; }
    public int getApplicationBufferSize() { return 16384; }
}
