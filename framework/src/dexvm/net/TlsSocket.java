package dexvm.net;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.Socket;
import java.net.SocketAddress;
import javax.net.ssl.HandshakeCompletedListener;
import javax.net.ssl.SSLSession;
import javax.net.ssl.SSLSocket;

/** https の暗号つきの接続。暗号は iPad がする（ここは、もとの接続を包むだけ） */
public class TlsSocket extends SSLSocket {
    private final Socket base;
    private final String host;
    private boolean shook;
    private final boolean autoClose;

    TlsSocket(Socket base, String host, boolean autoClose) { this.base = base; this.host = host; this.autoClose = autoClose; }

    private DexSocketImpl impl() throws IOException {
        Object o = dexvm.Host.socketImpl(base);
        if (!(o instanceof DexSocketImpl)) throw new IOException("この接続は暗号にできません");
        return (DexSocketImpl) o;
    }
    @Override public synchronized void startHandshake() throws IOException {
        if (shook) return;
        DexSocketImpl i = impl();
        if (!base.isConnected()) throw new IOException("まだつながっていません");
        Net.tls(i.dexvmId(), host);
        i.dexvmConn().tls = true;
        shook = true;
    }
    @Override public InputStream getInputStream() throws IOException { startHandshake(); return base.getInputStream(); }
    @Override public OutputStream getOutputStream() throws IOException { startHandshake(); return base.getOutputStream(); }
    @Override public synchronized void close() throws IOException { if (autoClose) base.close(); }
    @Override public void connect(SocketAddress a, int timeout) throws IOException { base.connect(a, timeout); }
    @Override public void connect(SocketAddress a) throws IOException { base.connect(a); }
    @Override public boolean isConnected() { return base.isConnected(); }
    @Override public boolean isClosed() { return base.isClosed(); }
    @Override public InetAddress getInetAddress() { return base.getInetAddress(); }
    @Override public int getPort() { return base.getPort(); }
    @Override public int getLocalPort() { return base.getLocalPort(); }
    @Override public SocketAddress getRemoteSocketAddress() { return base.getRemoteSocketAddress(); }
    @Override public synchronized void setSoTimeout(int t) throws java.net.SocketException { base.setSoTimeout(t); }
    @Override public synchronized int getSoTimeout() throws java.net.SocketException { return base.getSoTimeout(); }
    @Override public void setTcpNoDelay(boolean on) {}
    @Override public void setKeepAlive(boolean on) {}
    @Override public void shutdownInput() throws IOException { base.shutdownInput(); }
    @Override public void shutdownOutput() throws IOException { base.shutdownOutput(); }

    static final String[] SUITES = {"TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384", "TLS_CHACHA20_POLY1305_SHA256"};
    static final String[] PROTOS = {"TLSv1.2", "TLSv1.3"};
    @Override public String[] getSupportedCipherSuites() { return SUITES.clone(); }
    @Override public String[] getEnabledCipherSuites() { return SUITES.clone(); }
    @Override public void setEnabledCipherSuites(String[] s) {}
    @Override public String[] getSupportedProtocols() { return PROTOS.clone(); }
    @Override public String[] getEnabledProtocols() { return PROTOS.clone(); }
    @Override public void setEnabledProtocols(String[] p) {}
    private TlsSession session;
    @Override public SSLSession getSession() {
        try { startHandshake(); } catch (IOException e) { return new TlsSession(host, base.getPort()); }
        if (session == null) session = new TlsSession(host, base.getPort());
        return session;
    }
    @Override public SSLSession getHandshakeSession() { return session; }
    @Override public String getApplicationProtocol() { return alpn; }
    @Override public String getHandshakeApplicationProtocol() { return alpn; }
    /** OkHttp などが http/2 を頼んでも、iPad 側は http/1.1 でつなぐ */
    private String alpn = null;
    @Override public javax.net.ssl.SSLParameters getSSLParameters() { javax.net.ssl.SSLParameters p = new javax.net.ssl.SSLParameters(SUITES.clone(), PROTOS.clone()); return p; }
    @Override public void setSSLParameters(javax.net.ssl.SSLParameters p) {}
    @Override public void addHandshakeCompletedListener(HandshakeCompletedListener l) {}
    @Override public void removeHandshakeCompletedListener(HandshakeCompletedListener l) {}
    @Override public void setUseClientMode(boolean b) {}
    @Override public boolean getUseClientMode() { return true; }
    @Override public void setNeedClientAuth(boolean b) {}
    @Override public boolean getNeedClientAuth() { return false; }
    @Override public void setWantClientAuth(boolean b) {}
    @Override public boolean getWantClientAuth() { return false; }
    @Override public void setEnableSessionCreation(boolean b) {}
    @Override public boolean getEnableSessionCreation() { return true; }
}
