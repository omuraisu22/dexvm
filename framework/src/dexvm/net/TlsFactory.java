package dexvm.net;

import java.io.IOException;
import java.net.InetAddress;
import java.net.Socket;
import javax.net.ssl.SSLSocketFactory;

/** SSLSocketFactory.getDefault() の中身 */
public class TlsFactory extends SSLSocketFactory {
    public TlsFactory() {}
    @Override public String[] getDefaultCipherSuites() { return TlsSocket.SUITES.clone(); }
    @Override public String[] getSupportedCipherSuites() { return TlsSocket.SUITES.clone(); }
    @Override public Socket createSocket(Socket s, String host, int port, boolean autoClose) throws IOException {
        TlsSocket t = new TlsSocket(s, host, autoClose);
        return t;
    }
    @Override public Socket createSocket(String host, int port) throws IOException {
        TlsSocket t = new TlsSocket(new Socket(host, port), host, true);
        t.startHandshake();
        return t;
    }
    @Override public Socket createSocket(String host, int port, InetAddress la, int lp) throws IOException { return createSocket(host, port); }
    @Override public Socket createSocket(InetAddress a, int port) throws IOException {
        TlsSocket t = new TlsSocket(new Socket(a, port), a.getHostName(), true);
        t.startHandshake();
        return t;
    }
    @Override public Socket createSocket(InetAddress a, int port, InetAddress la, int lp) throws IOException { return createSocket(a, port); }
}
