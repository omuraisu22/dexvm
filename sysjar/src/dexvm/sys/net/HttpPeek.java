package dexvm.sys.net;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

/**
 * https の中身を、ログのためだけに横から見る（中身は変えない）。
 * サーバーが 4xx・5xx を返した時に、その頼みの形（方法・場所・見出しの名前・URL の項目の名前）を 1 行ログに出す。
 * 署名などの値は出さない（URL の値は c・range・rn など短い物だけ）。
 */
final class HttpPeek {
    private static int logged, okLogged;
    private final String host, family;
    private String pending;            // 最後に送った頼みの要約
    private boolean waitStatus;
    private final StringBuilder head = new StringBuilder();
    private boolean inHead;

    HttpPeek(String host, java.net.InetAddress a) {
        this.host = host == null ? "?" : host;
        this.family = a == null ? "?" : (a.getAddress().length == 16 ? "IPv6" : "IPv4");
    }

    OutputStream out(final OutputStream o) {
        return new OutputStream() {
            @Override public void write(int b) throws IOException { see(new byte[]{(byte) b}, 0, 1); o.write(b); }
            @Override public void write(byte[] b, int off, int len) throws IOException { see(b, off, len); o.write(b, off, len); }
            @Override public void flush() throws IOException { o.flush(); }
            @Override public void close() throws IOException { o.close(); }
        };
    }

    InputStream in(final InputStream i) {
        return new InputStream() {
            @Override public int read() throws IOException { int c = i.read(); if (c >= 0) got(new byte[]{(byte) c}, 0, 1); return c; }
            @Override public int read(byte[] b, int off, int len) throws IOException { int n = i.read(b, off, len); if (n > 0) got(b, off, n); return n; }
            @Override public int available() throws IOException { return i.available(); }
            @Override public void close() throws IOException { i.close(); }
            @Override public long skip(long n) throws IOException { return i.skip(n); }
        };
    }

    private synchronized void see(byte[] b, int off, int len) {
        try {
            if (!inHead) {
                // 新しい頼みの始まり（方法の名前から始まる）
                String s = new String(b, off, Math.min(len, 8), "ISO-8859-1");
                if (!(s.startsWith("GET ") || s.startsWith("POST ") || s.startsWith("HEAD ") || s.startsWith("PUT "))) return;
                inHead = true; head.setLength(0);
            }
            for (int k = off; k < off + len && head.length() < 16384; k++) head.append((char) (b[k] & 0xff));
            int end = head.indexOf("\r\n\r\n");
            if (end >= 0 || head.length() >= 16384) {
                inHead = false;
                pending = summary(end >= 0 ? head.substring(0, end) : head.toString());
                waitStatus = true;
            }
        } catch (Throwable t) { }
    }

    private synchronized void got(byte[] b, int off, int len) {
        if (!waitStatus) return;
        waitStatus = false;
        try {
            String s = new String(b, off, Math.min(len, 1024), "ISO-8859-1");
            if (!s.startsWith("HTTP/")) return;
            int sp = s.indexOf(' ');
            int code = Integer.parseInt(s.substring(sp + 1, sp + 4));
            boolean video = host.contains("googlevideo");
            if (code >= 400 && logged < 30) {
                logged++;
                StringBuilder names = new StringBuilder();
                int he = s.indexOf("\r\n\r\n"); if (he >= 0) s = s.substring(0, he);
                for (String line : s.split("\r\n")) { int c = line.indexOf(':'); if (c > 0 && !line.startsWith("HTTP/")) names.append(line, 0, c).append(','); }
                dexvm.sys.Sys.log("[http] " + code + " " + host + "（" + family + "）" + pending + " ／返事の見出し: " + names);
            } else if (code < 400 && video && okLogged < 3) {
                okLogged++;
                dexvm.sys.Sys.log("[http] " + code + " " + host + "（" + family + "）" + pending);
            }
        } catch (Throwable t) { }
    }

    private String summary(String h) {
        String[] lines = h.split("\r\n");
        String[] first = lines[0].split(" ");
        String method = first[0], target = first.length > 1 ? first[1] : "";
        int q = target.indexOf('?');
        String path = q >= 0 ? target.substring(0, q) : target;
        StringBuilder sb = new StringBuilder(" ").append(method).append(' ').append(path.length() > 60 ? path.substring(0, 60) + "…" : path);
        if (q >= 0) {
            sb.append(" ／URLの項目: ");
            for (String kv : target.substring(q + 1).split("&")) {
                int e = kv.indexOf('=');
                String k = e >= 0 ? kv.substring(0, e) : kv, v = e >= 0 ? kv.substring(e + 1) : "";
                sb.append(k);
                if (k.equals("c") || k.equals("range") || k.equals("rn") || k.equals("itag") || k.equals("mime") || k.equals("cver") || k.equals("expire") || k.equals("ump") || k.equals("alr")) sb.append('=').append(v.length() > 24 ? v.substring(0, 24) : v);
                else if (k.equals("ip")) sb.append('=').append(v.contains("%3A") || v.contains(":") ? "IPv6" : "IPv4");
                else if (k.equals("n") || k.equals("pot") || k.equals("sig") || k.equals("lsig")) sb.append("(").append(v.length()).append("文字)");
                sb.append(',');
            }
        }
        sb.append(" ／見出し: ");
        for (int i = 1; i < lines.length; i++) {
            int c = lines[i].indexOf(':');
            if (c <= 0) continue;
            String k = lines[i].substring(0, c), v = lines[i].substring(c + 1).trim();
            sb.append(k);
            String kl = k.toLowerCase();
            if (kl.equals("user-agent") || kl.equals("range") || kl.equals("origin") || kl.equals("referer") || kl.equals("content-length") || kl.equals("accept-encoding")) sb.append('=').append(v.length() > 80 ? v.substring(0, 80) : v);
            sb.append(',');
        }
        return sb.toString();
    }
}
