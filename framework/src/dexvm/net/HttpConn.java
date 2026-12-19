package dexvm.net;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.FileNotFoundException;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.CookieHandler;
import java.net.ProtocolException;
import java.net.URI;
import java.net.URL;
import java.security.cert.Certificate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import javax.net.ssl.HttpsURLConnection;

/**
 * HttpURLConnection（http・https 両方）。HTTP/1.1 をここで話す。接続と https の暗号は iPad のアプリ（Net）。
 * 中身は縮めずに受け取る（Accept-Encoding: identity）。1 回ごとに接続を閉じる（Connection: close）
 */
public class HttpConn extends HttpsURLConnection {
    private final LinkedHashMap<String, List<String>> req = new LinkedHashMap<>();
    private ByteArrayOutputStream body;
    private NetStreams.Conn conn;
    private InputStream raw;            // 返事の中身（頭のあと）
    private int code = -1;
    private String message, statusLine;
    private final ArrayList<String[]> headers = new ArrayList<>();
    private boolean sent;
    private IOException failure;

    public HttpConn(URL u) { super(u); }

    // --- 頼みの頭 ---
    private String findKey(String k) {
        for (String e : req.keySet()) if (e.equalsIgnoreCase(k)) return e;
        return null;
    }
    @Override public void setRequestProperty(String k, String v) {
        if (connected) throw new IllegalStateException("Already connected");
        if (k == null) throw new NullPointerException("key is null");
        String e = findKey(k);
        if (e != null) req.remove(e);
        ArrayList<String> l = new ArrayList<>(); l.add(v); req.put(k, l);
    }
    @Override public void addRequestProperty(String k, String v) {
        if (connected) throw new IllegalStateException("Already connected");
        if (k == null) throw new NullPointerException("key is null");
        String e = findKey(k);
        if (e == null) { req.put(k, new ArrayList<>()); e = k; }
        req.get(e).add(v);
    }
    @Override public String getRequestProperty(String k) {
        if (k == null) return null;
        String e = findKey(k);
        if (e == null) return null;
        List<String> l = req.get(e);
        return l.isEmpty() ? null : l.get(l.size() - 1);
    }
    @Override public Map<String, List<String>> getRequestProperties() {
        if (connected) throw new IllegalStateException("Already connected");
        return Collections.unmodifiableMap(new LinkedHashMap<>(req));
    }

    @Override public OutputStream getOutputStream() throws IOException {
        if (!doOutput) throw new ProtocolException("cannot write to a URLConnection if doOutput=false - call setDoOutput(true)");
        if (sent) throw new ProtocolException("cannot write request body after response has been read");
        if (method.equals("GET")) method = "POST";
        if (body == null) body = new ByteArrayOutputStream();
        connected = true;
        return body;
    }

    @Override public void connect() throws IOException { connected = true; }
    @Override public void disconnect() { if (conn != null) conn.close(); }
    @Override public boolean usingProxy() { return false; }

    // --- 送って、返事の頭を読む ---
    private void send() throws IOException {
        if (failure != null) throw failure;
        if (sent) return;
        sent = true;
        connected = true;
        try {
            URL u = url;
            for (int hop = 0; ; hop++) {
                exchange(u);
                if (!getInstanceFollowRedirects() || hop >= 20) break;
                if (code != 300 && code != 301 && code != 302 && code != 303 && code != 307 && code != 308) break;
                String loc = header("Location");
                if (loc == null) break;
                URL next = new URL(u, loc);
                if (!next.getProtocol().equals(u.getProtocol())) break;   // http と https をまたぐ転送はしない（Android と同じ）
                if (code == 303 || ((code == 301 || code == 302) && method.equals("POST"))) { method = "GET"; body = null; }
                if (raw != null) try { raw.close(); } catch (IOException e) {}
                u = next;
                url = next;
            }
        } catch (IOException e) {
            failure = e;
            throw e;
        }
    }

    private void exchange(URL u) throws IOException {
        String proto = u.getProtocol();
        boolean tls = proto.equals("https");
        if (!tls && !proto.equals("http")) throw new IOException("使えない種類: " + proto);
        String host = u.getHost();
        int port = u.getPort() < 0 ? (tls ? 443 : 80) : u.getPort();
        if (host.startsWith("[") && host.endsWith("]")) host = host.substring(1, host.length() - 1);
        StringBuilder sb = new StringBuilder();
        String path = u.getFile();
        if (path == null || path.isEmpty()) path = "/";
        sb.append(method).append(' ').append(path).append(" HTTP/1.1\r\n");
        boolean defPort = port == (tls ? 443 : 80);
        if (findKey("Host") == null) sb.append("Host: ").append(u.getHost()).append(defPort ? "" : ":" + port).append("\r\n");
        if (findKey("User-Agent") == null) {
            String ua = System.getProperty("http.agent");
            sb.append("User-Agent: ").append(ua != null ? ua : "Dalvik/2.1.0 (Linux; U; Android 17; DexVM)").append("\r\n");
        }
        if (findKey("Accept") == null) sb.append("Accept: */*\r\n");
        sb.append("Accept-Encoding: identity\r\n");
        sb.append("Connection: close\r\n");
        // クッキー
        CookieHandler ch = CookieHandler.getDefault();
        if (ch != null) {
            try {
                Map<String, List<String>> got = ch.get(u.toURI(), new LinkedHashMap<String, List<String>>(req));
                for (Map.Entry<String, List<String>> e : got.entrySet()) {
                    if (e.getValue().isEmpty()) continue;
                    if (!e.getKey().equalsIgnoreCase("Cookie") && !e.getKey().equalsIgnoreCase("Cookie2")) continue;
                    sb.append(e.getKey()).append(": ").append(String.join("; ", e.getValue())).append("\r\n");
                }
            } catch (java.net.URISyntaxException e) {}
        }
        for (Map.Entry<String, List<String>> e : req.entrySet()) {
            String k = e.getKey();
            if (k.equalsIgnoreCase("Connection") || k.equalsIgnoreCase("Accept-Encoding") || k.equalsIgnoreCase("Content-Length")) continue;
            for (String v : e.getValue()) sb.append(k).append(": ").append(v == null ? "" : v).append("\r\n");
        }
        byte[] b = body != null ? body.toByteArray() : null;
        if (b != null || method.equals("POST") || method.equals("PUT") || method.equals("PATCH")) {
            sb.append("Content-Length: ").append(b == null ? 0 : b.length).append("\r\n");
        }
        sb.append("\r\n");
        byte[] head = sb.toString().getBytes("UTF-8");
        conn = new NetStreams.Conn();
        conn.timeout = getReadTimeout();
        conn.id = Net.open(host, null, port, tls, tls ? host : null, getConnectTimeout());
        conn.tls = tls;
        Net.write(conn.id, head, 0, head.length);
        if (b != null) Net.write(conn.id, b, 0, b.length);

        // 返事
        InputStream in = new java.io.BufferedInputStream(new NetStreams.In(conn), 16384);
        headers.clear();
        while (true) {
            statusLine = line(in);
            if (statusLine == null) throw new IOException("unexpected end of stream on " + u);
            String[] p = statusLine.split(" ", 3);
            if (p.length < 2 || !p[0].startsWith("HTTP/")) throw new java.net.ProtocolException("Unexpected status line: " + statusLine);
            code = Integer.parseInt(p[1]);
            message = p.length > 2 ? p[2] : "";
            headers.clear();
            String l;
            while ((l = line(in)) != null && !l.isEmpty()) {
                int c = l.indexOf(':');
                if (c > 0) headers.add(new String[]{l.substring(0, c).trim(), l.substring(c + 1).trim()});
            }
            if (code != 100) break;                       // 100 Continue は読み飛ばす
        }
        if (ch != null) {
            try { ch.put(u.toURI(), getHeaderFields()); } catch (java.net.URISyntaxException e) {}
        }
        // 中身
        String te = header("Transfer-Encoding"), cl = header("Content-Length");
        if (method.equals("HEAD") || code == 204 || code == 304 || (code >= 100 && code < 200)) raw = new ByteArrayInputStream(new byte[0]);
        else if (te != null && te.toLowerCase().contains("chunked")) raw = new Chunked(in);
        else if (cl != null) {
            long n = 0;
            try { n = Long.parseLong(cl.trim()); } catch (NumberFormatException e) {}
            raw = new Limited(in, n);
        } else raw = in;
        raw = new Closer(raw, conn);
    }

    private static String line(InputStream in) throws IOException {
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        int c;
        while ((c = in.read()) >= 0) {
            if (c == '\n') break;
            if (c != '\r') b.write(c);
            if (b.size() > 65536) throw new IOException("頭の行が長すぎます");
        }
        if (c < 0 && b.size() == 0) return null;
        return b.toString("ISO-8859-1");
    }

    private String header(String k) {
        String r = null;
        for (String[] h : headers) if (h[0].equalsIgnoreCase(k)) r = h[1];
        return r;
    }

    // --- 返事を読む ---
    @Override public int getResponseCode() throws IOException { send(); return code; }
    @Override public String getResponseMessage() throws IOException { send(); return message; }
    @Override public InputStream getInputStream() throws IOException {
        if (!doInput) throw new ProtocolException("Cannot read from URLConnection if doInput=false (call setDoInput(true))");
        send();
        if (code >= 400) {
            if (code == 404 || code == 410) throw new FileNotFoundException(url.toString());
            throw new IOException("Server returned HTTP response code: " + code + " for URL: " + url);
        }
        return raw;
    }
    @Override public InputStream getErrorStream() {
        if (!sent || failure != null || code < 400) return null;
        return raw;
    }
    @Override public String getHeaderField(String k) {
        try { send(); } catch (IOException e) { return null; }
        if (k == null) return statusLine;
        return header(k);
    }
    @Override public String getHeaderField(int n) {
        try { send(); } catch (IOException e) { return null; }
        if (n == 0) return statusLine;
        return n - 1 < headers.size() ? headers.get(n - 1)[1] : null;
    }
    @Override public String getHeaderFieldKey(int n) {
        try { send(); } catch (IOException e) { return null; }
        if (n == 0) return null;
        return n - 1 < headers.size() ? headers.get(n - 1)[0] : null;
    }
    @Override public Map<String, List<String>> getHeaderFields() {
        try { send(); } catch (IOException e) { return Collections.emptyMap(); }
        TreeMap<String, List<String>> m = new TreeMap<>(new java.util.Comparator<String>() {
            public int compare(String a, String b) {
                if (a == b) return 0;
                if (a == null) return -1;
                if (b == null) return 1;
                return a.compareToIgnoreCase(b);
            }
        });
        if (statusLine != null) m.put(null, Collections.singletonList(statusLine));
        for (String[] h : headers) {
            List<String> l = m.get(h[0]);
            if (l == null) { l = new ArrayList<>(); m.put(h[0], l); }
            l.add(h[1]);
        }
        for (Map.Entry<String, List<String>> e : m.entrySet()) e.setValue(Collections.unmodifiableList(e.getValue()));
        return Collections.unmodifiableMap(m);
    }

    // --- https ---
    @Override public String getCipherSuite() { return "TLS_AES_128_GCM_SHA256"; }
    @Override public Certificate[] getLocalCertificates() { return null; }
    @Override public Certificate[] getServerCertificates() { return new Certificate[0]; }

    // --- 中身の読み方 ---
    /** 長さの決まった中身 */
    static final class Limited extends InputStream {
        final InputStream in; long left;
        Limited(InputStream in, long n) { this.in = in; left = n; }
        @Override public int read() throws IOException { if (left <= 0) return -1; int c = in.read(); if (c >= 0) left--; return c; }
        @Override public int read(byte[] b, int off, int len) throws IOException {
            if (left <= 0) return -1;
            int n = in.read(b, off, (int) Math.min(len, left));
            if (n > 0) left -= n;
            else if (n < 0) throw new IOException("unexpected end of stream");
            return n;
        }
        @Override public int available() throws IOException { return (int) Math.min(in.available(), left); }
    }
    /** Transfer-Encoding: chunked */
    static final class Chunked extends InputStream {
        final InputStream in; long left = 0; boolean done;
        Chunked(InputStream in) { this.in = in; }
        private boolean next() throws IOException {
            if (done) return false;
            if (left == 0) {
                String l = line(in);
                if (l != null && l.isEmpty()) l = line(in);   // 前のかたまりの終わりの改行
                if (l == null) { done = true; return false; }
                int semi = l.indexOf(';');
                left = Long.parseLong((semi >= 0 ? l.substring(0, semi) : l).trim(), 16);
                if (left == 0) {
                    String t;
                    while ((t = line(in)) != null && !t.isEmpty()) {}   // 最後の頭（trailer）
                    done = true;
                    return false;
                }
            }
            return true;
        }
        @Override public int read() throws IOException {
            if (!next()) return -1;
            int c = in.read(); if (c >= 0) left--; return c;
        }
        @Override public int read(byte[] b, int off, int len) throws IOException {
            if (!next()) return -1;
            int n = in.read(b, off, (int) Math.min(len, left));
            if (n > 0) left -= n;
            return n;
        }
    }
    /** 閉じたら接続も閉じる */
    static final class Closer extends java.io.FilterInputStream {
        final NetStreams.Conn c;
        Closer(InputStream in, NetStreams.Conn c) { super(in); this.c = c; }
        @Override public int read() throws IOException { int r = super.read(); if (r < 0) c.close(); return r; }
        @Override public int read(byte[] b, int off, int len) throws IOException {
            int r = super.read(b, off, len); if (r < 0) c.close(); return r;
        }
        @Override public void close() throws IOException { c.close(); }
    }
}
