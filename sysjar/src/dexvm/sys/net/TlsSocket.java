package dexvm.sys.net;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.Socket;
import java.net.SocketAddress;
import java.net.SocketException;
import javax.net.ssl.HandshakeCompletedListener;
import javax.net.ssl.SSLParameters;
import javax.net.ssl.SSLSession;
import javax.net.ssl.SSLSocket;

/**
 * https の暗号つきのソケット（本物では Conscrypt の ConscryptFileDescriptorSocket / ConscryptEngineSocket）。
 * 暗号は iPad がする: startHandshake で、下のソケットの番号（FileDescriptor）の接続を暗号つきにしてもらい、
 * そのあとは下のソケットで暗号の外の中身をそのまま読み書きする。
 */
public final class TlsSocket extends SSLSocket {
    private final Socket base;
    private final String host;
    private final int port;
    private final boolean autoClose;
    private boolean shook, closed;
    private TlsSession session;
    private String[] enabledProtocols = PROTOS.clone();
    private String[] enabledSuites = SUITES.clone();
    private final java.util.ArrayList<HandshakeCompletedListener> listeners = new java.util.ArrayList<>();

    static final String[] SUITES = {"TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384", "TLS_CHACHA20_POLY1305_SHA256",
        "TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256", "TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256",
        "TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384", "TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384"};
    static final String[] PROTOS = {"TLSv1.2", "TLSv1.3"};

    TlsSocket(Socket base, String host, int port, boolean autoClose) {
        this.base = base; this.host = host; this.port = port; this.autoClose = autoClose;
    }

    @Override public synchronized void startHandshake() throws IOException {
        if (shook) return;
        if (closed) throw new SocketException("Socket is closed");
        if (!base.isConnected()) throw new SocketException("Socket is not connected");
        dexvm.sys.Sys.tlsUpgrade(base.getFileDescriptor$(), host);
        shook = true;
        byte[][] chain = null;
        try { chain = dexvm.sys.Sys.tlsPeerChain(base.getFileDescriptor$()); } catch (Throwable t) {}
        session = new TlsSession(host, port, true, chain);
        if (!listeners.isEmpty()) {
            javax.net.ssl.HandshakeCompletedEvent ev = new javax.net.ssl.HandshakeCompletedEvent(this, session);
            for (HandshakeCompletedListener l : new java.util.ArrayList<>(listeners)) l.handshakeCompleted(ev);
        }
    }
    // ログのためだけに https の中身を横から見る（4xx・5xx の時に頼みの形を 1 行出す。中身は変えない）
    private HttpPeek peek;
    private InputStream pin;
    private OutputStream pout;
    private synchronized HttpPeek peek() { if (peek == null) peek = new HttpPeek(host, base.getInetAddress()); return peek; }
    @Override public InputStream getInputStream() throws IOException {
        startHandshake();
        synchronized (this) { if (pin == null) pin = peek().in(base.getInputStream()); return pin; }
    }
    @Override public OutputStream getOutputStream() throws IOException {
        startHandshake();
        synchronized (this) { if (pout == null) pout = peek().out(base.getOutputStream()); return pout; }
    }
    @Override public synchronized void close() throws IOException {
        if (closed) return;
        closed = true;
        if (autoClose) base.close();
    }
    @Override public void connect(SocketAddress a, int timeout) throws IOException { base.connect(a, timeout); }
    @Override public void connect(SocketAddress a) throws IOException { base.connect(a); }
    @Override public void bind(SocketAddress a) throws IOException { base.bind(a); }
    @Override public boolean isConnected() { return base.isConnected(); }
    @Override public boolean isBound() { return base.isBound(); }
    @Override public boolean isClosed() { return closed || base.isClosed(); }
    @Override public boolean isInputShutdown() { return base.isInputShutdown(); }
    @Override public boolean isOutputShutdown() { return base.isOutputShutdown(); }
    @Override public InetAddress getInetAddress() { return base.getInetAddress(); }
    @Override public InetAddress getLocalAddress() { return base.getLocalAddress(); }
    @Override public int getPort() { return base.getPort(); }
    @Override public int getLocalPort() { return base.getLocalPort(); }
    @Override public SocketAddress getRemoteSocketAddress() { return base.getRemoteSocketAddress(); }
    @Override public SocketAddress getLocalSocketAddress() { return base.getLocalSocketAddress(); }
    @Override public void setSoTimeout(int t) throws SocketException { base.setSoTimeout(t); }
    @Override public int getSoTimeout() throws SocketException { return base.getSoTimeout(); }
    @Override public void setTcpNoDelay(boolean on) throws SocketException { base.setTcpNoDelay(on); }
    @Override public boolean getTcpNoDelay() throws SocketException { return base.getTcpNoDelay(); }
    @Override public void setKeepAlive(boolean on) throws SocketException { base.setKeepAlive(on); }
    @Override public boolean getKeepAlive() throws SocketException { return base.getKeepAlive(); }
    @Override public void setSendBufferSize(int n) throws SocketException { base.setSendBufferSize(n); }
    @Override public int getSendBufferSize() throws SocketException { return base.getSendBufferSize(); }
    @Override public void setReceiveBufferSize(int n) throws SocketException { base.setReceiveBufferSize(n); }
    @Override public int getReceiveBufferSize() throws SocketException { return base.getReceiveBufferSize(); }
    @Override public void setSoLinger(boolean on, int s) throws SocketException { base.setSoLinger(on, s); }
    @Override public int getSoLinger() throws SocketException { return base.getSoLinger(); }
    @Override public void shutdownInput() throws IOException { throw new UnsupportedOperationException("shutdownInput() not supported on SSL Sockets"); }
    @Override public void shutdownOutput() throws IOException { throw new UnsupportedOperationException("shutdownOutput() not supported on SSL Sockets"); }
    @Override public java.io.FileDescriptor getFileDescriptor$() { return base.getFileDescriptor$(); }

    @Override public String[] getSupportedCipherSuites() { return SUITES.clone(); }
    @Override public String[] getEnabledCipherSuites() { return enabledSuites.clone(); }
    @Override public void setEnabledCipherSuites(String[] s) { if (s != null) enabledSuites = s.clone(); }
    @Override public String[] getSupportedProtocols() { return PROTOS.clone(); }
    @Override public String[] getEnabledProtocols() { return enabledProtocols.clone(); }
    @Override public void setEnabledProtocols(String[] p) { if (p != null) enabledProtocols = p.clone(); }
    @Override public SSLSession getSession() {
        try { startHandshake(); } catch (IOException e) { return new TlsSession(null, -1, false); }
        return session;
    }
    @Override public SSLSession getHandshakeSession() { return shook ? null : null; }
    /** ALPN: iPad 側は http/1.1 でつなぐので、h2 などは決まらない（null = 決まっていない） */
    /** 本物の Conscrypt と同じく、ALPN で決まらなかったときは null（iPad は ALPN を出さないので、いつも http/1.1） */
    @Override public String getApplicationProtocol() { return null; }
    @Override public String getHandshakeApplicationProtocol() { return null; }
    @Override public SSLParameters getSSLParameters() {
        SSLParameters p = new SSLParameters(enabledSuites.clone(), enabledProtocols.clone());
        return p;
    }
    @Override public void setSSLParameters(SSLParameters p) {
        if (p.getCipherSuites() != null) enabledSuites = p.getCipherSuites().clone();
        if (p.getProtocols() != null) enabledProtocols = p.getProtocols().clone();
    }
    @Override public void addHandshakeCompletedListener(HandshakeCompletedListener l) { if (l == null) throw new IllegalArgumentException(); listeners.add(l); }
    @Override public void removeHandshakeCompletedListener(HandshakeCompletedListener l) { if (!listeners.remove(l)) throw new IllegalArgumentException(); }
    @Override public void setUseClientMode(boolean b) { if (!b) throw new IllegalArgumentException("DexVM: サーバー側の https は使えません"); }
    @Override public boolean getUseClientMode() { return true; }
    @Override public void setNeedClientAuth(boolean b) {}
    @Override public boolean getNeedClientAuth() { return false; }
    @Override public void setWantClientAuth(boolean b) {}
    @Override public boolean getWantClientAuth() { return false; }
    @Override public void setEnableSessionCreation(boolean b) {}
    @Override public boolean getEnableSessionCreation() { return true; }
    @Override public String toString() { return "SSLSocket[" + base + "]"; }
}
