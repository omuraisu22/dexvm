package dexvm.sys.net;

import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.Socket;
import javax.net.ssl.SSLSocketFactory;

/** SSLContext.getSocketFactory() の中身（本物では Conscrypt の OpenSSLSocketFactoryImpl） */
public class TlsSocketFactory extends SSLSocketFactory {
    public TlsSocketFactory() {}
    @Override public String[] getDefaultCipherSuites() { return TlsSocket.SUITES.clone(); }
    @Override public String[] getSupportedCipherSuites() { return TlsSocket.SUITES.clone(); }
    /** 先につないだソケットの上に重ねる（OkHttp などはこれを使う） */
    @Override public Socket createSocket(Socket s, String host, int port, boolean autoClose) throws IOException {
        if (s == null) throw new NullPointerException("socket");
        if (!s.isConnected()) throw new java.net.SocketException("Socket is not connected.");
        return new TlsSocket(s, host, port, autoClose);
    }
    @Override public Socket createSocket() throws IOException { return new LazyTlsSocket(); }
    @Override public Socket createSocket(String host, int port) throws IOException {
        Socket s = new Socket(host, port);
        return new TlsSocket(s, host, port, true);
    }
    @Override public Socket createSocket(String host, int port, InetAddress la, int lp) throws IOException {
        Socket s = new Socket(host, port, la, lp);
        return new TlsSocket(s, host, port, true);
    }
    @Override public Socket createSocket(InetAddress a, int port) throws IOException {
        Socket s = new Socket(a, port);
        return new TlsSocket(s, a.getHostName(), port, true);
    }
    @Override public Socket createSocket(InetAddress a, int port, InetAddress la, int lp) throws IOException {
        Socket s = new Socket(a, port, la, lp);
        return new TlsSocket(s, a.getHostName(), port, true);
    }

    /** まだつないでいない SSLSocket（connect したら中に TlsSocket を作る） */
    static final class LazyTlsSocket extends javax.net.ssl.SSLSocket {
        private final Socket base = new Socket();
        private TlsSocket t;
        private TlsSocket t() throws IOException {
            if (t == null) {
                if (!base.isConnected()) throw new java.net.SocketException("Socket is not connected");
                InetSocketAddress ra = (InetSocketAddress) base.getRemoteSocketAddress();
                t = new TlsSocket(base, ra.getHostString(), ra.getPort(), true);
            }
            return t;
        }
        @Override public void connect(java.net.SocketAddress a, int timeout) throws IOException { base.connect(a, timeout); }
        @Override public void connect(java.net.SocketAddress a) throws IOException { base.connect(a); }
        @Override public boolean isConnected() { return base.isConnected(); }
        @Override public boolean isClosed() { return base.isClosed(); }
        @Override public void close() throws IOException { base.close(); }
        @Override public java.io.InputStream getInputStream() throws IOException { return t().getInputStream(); }
        @Override public java.io.OutputStream getOutputStream() throws IOException { return t().getOutputStream(); }
        @Override public void startHandshake() throws IOException { t().startHandshake(); }
        @Override public javax.net.ssl.SSLSession getSession() { try { return t().getSession(); } catch (IOException e) { return new TlsSession(null, -1, false); } }
        @Override public InetAddress getInetAddress() { return base.getInetAddress(); }
        @Override public int getPort() { return base.getPort(); }
        @Override public void setSoTimeout(int ms) throws java.net.SocketException { base.setSoTimeout(ms); }
        @Override public int getSoTimeout() throws java.net.SocketException { return base.getSoTimeout(); }
        @Override public String[] getSupportedCipherSuites() { return TlsSocket.SUITES.clone(); }
        @Override public String[] getEnabledCipherSuites() { return TlsSocket.SUITES.clone(); }
        @Override public void setEnabledCipherSuites(String[] s) {}
        @Override public String[] getSupportedProtocols() { return TlsSocket.PROTOS.clone(); }
        @Override public String[] getEnabledProtocols() { return TlsSocket.PROTOS.clone(); }
        @Override public void setEnabledProtocols(String[] p) {}
        @Override public void addHandshakeCompletedListener(javax.net.ssl.HandshakeCompletedListener l) {}
        @Override public void removeHandshakeCompletedListener(javax.net.ssl.HandshakeCompletedListener l) {}
        @Override public void setUseClientMode(boolean b) {}
        @Override public boolean getUseClientMode() { return true; }
        @Override public void setNeedClientAuth(boolean b) {}
        @Override public boolean getNeedClientAuth() { return false; }
        @Override public void setWantClientAuth(boolean b) {}
        @Override public boolean getWantClientAuth() { return false; }
        @Override public void setEnableSessionCreation(boolean b) {}
        @Override public boolean getEnableSessionCreation() { return true; }
    }
}
