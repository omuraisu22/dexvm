package dexvm.net;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

/** 接続の番号から読む・書く */
final class NetStreams {
    private NetStreams() {}

    static final class In extends InputStream {
        final Conn c;
        In(Conn c) { this.c = c; }
        @Override public int read() throws IOException {
            byte[] one = new byte[1];
            int n = read(one, 0, 1);
            return n <= 0 ? -1 : one[0] & 255;
        }
        @Override public int read(byte[] b, int off, int len) throws IOException {
            if (c.closed) throw new java.net.SocketException("Socket closed");
            if (c.eof) return -1;
            int n = Net.read(c.id, b, off, len, c.timeout);
            if (n < 0) c.eof = true;
            return n;
        }
        @Override public int available() throws IOException { return c.closed || c.eof ? 0 : Net.available(c.id); }
        @Override public void close() throws IOException { c.close(); }
    }

    static final class Out extends OutputStream {
        final Conn c;
        Out(Conn c) { this.c = c; }
        @Override public void write(int b) throws IOException { write(new byte[]{(byte) b}, 0, 1); }
        @Override public void write(byte[] b, int off, int len) throws IOException {
            if (c.closed) throw new java.net.SocketException("Socket closed");
            Net.write(c.id, b, off, len);
        }
        @Override public void close() throws IOException { c.close(); }
    }

    /** 1 本の接続 */
    static final class Conn {
        int id = -1;
        int timeout;
        boolean closed, eof, tls;
        void close() { if (!closed && id >= 0) { closed = true; Net.close(id); } }
    }
}
