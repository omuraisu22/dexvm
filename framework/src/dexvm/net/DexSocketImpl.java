package dexvm.net;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.SocketAddress;
import java.net.SocketException;
import java.net.SocketImpl;
import java.net.SocketOptions;

/** java.net.Socket の中身。iPad のアプリの接続を使う（Swift が Socket.setImpl を差し替えてこれを入れる） */
public class DexSocketImpl extends SocketImpl {
    final NetStreams.Conn c = new NetStreams.Conn();
    private InputStream in;
    private OutputStream out;

    public DexSocketImpl() {}

    public int dexvmId() { return c.id; }
    public NetStreams.Conn dexvmConn() { return c; }

    @Override protected void create(boolean stream) throws IOException {
        if (!stream) throw new SocketException("UDP はまだ使えません");
    }
    @Override protected void connect(String host, int port) throws IOException { connect(new InetSocketAddress(host, port), 0); }
    @Override protected void connect(InetAddress a, int port) throws IOException { connect(new InetSocketAddress(a, port), 0); }
    @Override protected void connect(SocketAddress sa, int timeout) throws IOException {
        InetSocketAddress isa = (InetSocketAddress) sa;
        InetAddress a = isa.getAddress();
        if (a == null) c.id = Net.open(isa.getHostName(), null, isa.getPort(), false, null, timeout);
        else c.id = Net.open(null, a.getAddress(), isa.getPort(), false, null, timeout);
        address = a;
        port = isa.getPort();
        localport = 49152 + (c.id & 0x3fff);
    }
    @Override protected void bind(InetAddress host, int port) throws IOException { localport = port; }
    @Override protected void listen(int backlog) throws IOException { throw new SocketException("サーバー（待ち受け）はまだ使えません"); }
    @Override protected void accept(SocketImpl s) throws IOException { throw new SocketException("サーバー（待ち受け）はまだ使えません"); }
    @Override protected InputStream getInputStream() throws IOException {
        if (in == null) in = new NetStreams.In(c);
        return in;
    }
    @Override protected OutputStream getOutputStream() throws IOException {
        if (out == null) out = new NetStreams.Out(c);
        return out;
    }
    @Override protected int available() throws IOException { return c.closed ? 0 : Net.available(c.id); }
    @Override protected void close() throws IOException { c.close(); }
    @Override protected void shutdownInput() throws IOException { c.eof = true; }
    @Override protected void shutdownOutput() throws IOException {}
    @Override protected void sendUrgentData(int data) throws IOException { throw new SocketException("使えません"); }
    @Override public void setOption(int opt, Object v) throws SocketException {
        if (opt == SocketOptions.SO_TIMEOUT && v instanceof Integer) c.timeout = (Integer) v;
    }
    @Override public Object getOption(int opt) throws SocketException {
        switch (opt) {
            case SocketOptions.SO_TIMEOUT: return c.timeout;
            case SocketOptions.TCP_NODELAY: return Boolean.TRUE;
            case SocketOptions.SO_KEEPALIVE: return Boolean.FALSE;
            case SocketOptions.SO_RCVBUF: case SocketOptions.SO_SNDBUF: return 65536;
            case SocketOptions.SO_LINGER: return -1;
            case SocketOptions.SO_REUSEADDR: return Boolean.FALSE;
            case SocketOptions.SO_BINDADDR: return null;
        }
        return null;
    }
}
