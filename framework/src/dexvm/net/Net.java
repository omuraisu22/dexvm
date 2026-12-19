package dexvm.net;

import dexvm.Host;
import java.io.IOException;
import java.net.InetAddress;
import java.net.UnknownHostException;
import java.net.URLEncoder;

/** インターネットの窓口。中身は iPad のアプリ（DoH で名前を調べ、IP でつなぐ。https の暗号は iPad） */
public final class Net {
    private Net() {}

    static String enc(String s) {
        try { return URLEncoder.encode(s, "UTF-8"); } catch (Exception e) { return s; }
    }
    static String hex(byte[] b) {
        StringBuilder sb = new StringBuilder();
        for (byte x : b) { sb.append(Character.forDigit((x >> 4) & 15, 16)).append(Character.forDigit(x & 15, 16)); }
        return sb.toString();
    }

    /** つなぐ。host（名前）か ip のどちらか。番号を返す */
    public static int open(String host, byte[] ip, int port, boolean tls, String sni, int timeoutMs) throws IOException {
        String q = "open?port=" + port + "&tls=" + (tls ? 1 : 0) + "&timeout=" + timeoutMs;
        if (ip != null) q += "&ip=" + hex(ip); else q += "&host=" + enc(host);
        if (sni != null) q += "&sni=" + enc(sni);
        byte[] r = Host.net(q, null);
        return Integer.parseInt(new String(r, "UTF-8").trim());
    }
    public static void tls(int id, String sni) throws IOException { Host.net("tls?id=" + id + "&sni=" + enc(sni), null); }
    /** 読む。相手が閉じたら -1 */
    public static int read(int id, byte[] b, int off, int len, int timeoutMs) throws IOException {
        if (len == 0) return 0;
        byte[] r = Host.net("read?id=" + id + "&max=" + Math.min(len, 65536) + "&timeout=" + timeoutMs, null);
        if (r == null) return -1;
        System.arraycopy(r, 0, b, off, r.length);
        return r.length;
    }
    public static void write(int id, byte[] b, int off, int len) throws IOException {
        if (len <= 0) return;
        byte[] part = new byte[len];
        System.arraycopy(b, off, part, 0, len);
        Host.net("write?id=" + id, part);
    }
    public static int available(int id) throws IOException {
        byte[] r = Host.net("avail?id=" + id, null);
        return r == null ? 0 : Integer.parseInt(new String(r, "UTF-8").trim());
    }
    public static void close(int id) {
        try { Host.net("close?id=" + id, null); } catch (IOException e) {}
    }

    /** 名前を調べる（InetAddress.getAllByName から） */
    public static InetAddress[] lookup(String host) throws UnknownHostException {
        if (host == null || host.isEmpty() || host.equals("localhost")) {
            return new InetAddress[]{ InetAddress.getByAddress("localhost", new byte[]{127, 0, 0, 1}) };
        }
        byte[] r;
        try { r = Host.net("dns?host=" + enc(host), null); }
        catch (UnknownHostException e) { throw e; }
        catch (IOException e) { throw new UnknownHostException(host + ": " + e.getMessage()); }
        if (r == null || r.length == 0) throw new UnknownHostException("Unable to resolve host \"" + host + "\": No address associated with hostname");
        java.util.ArrayList<InetAddress> out = new java.util.ArrayList<>();
        int i = 0;
        while (i < r.length) {
            int n = r[i] & 255;
            if (n != 4 && n != 16 || i + 1 + n > r.length) break;
            byte[] a = new byte[n];
            System.arraycopy(r, i + 1, a, 0, n);
            out.add(InetAddress.getByAddress(host, a));
            i += 1 + n;
        }
        return out.toArray(new InetAddress[0]);
    }

    /** 数字の IP アドレス（"1.2.3.4"・"::1"・"[::1]"）。数字でなければ null */
    public static InetAddress parseNumeric(String s) {
        if (s == null || s.isEmpty()) return null;
        if (s.startsWith("[") && s.endsWith("]")) s = s.substring(1, s.length() - 1);
        try {
            if (s.indexOf(':') < 0) {
                String[] p = s.split("\\.", -1);
                if (p.length != 4) return null;
                byte[] a = new byte[4];
                for (int i = 0; i < 4; i++) {
                    if (p[i].isEmpty() || p[i].length() > 3) return null;
                    for (int k = 0; k < p[i].length(); k++) if (!Character.isDigit(p[i].charAt(k))) return null;
                    int v = Integer.parseInt(p[i]);
                    if (v > 255) return null;
                    a[i] = (byte) v;
                }
                return InetAddress.getByAddress(null, a);
            }
            int pct = s.indexOf('%');
            if (pct >= 0) s = s.substring(0, pct);
            byte[] a = new byte[16];
            String[] halves = s.split("::", -1);
            if (halves.length > 2) return null;
            int[] head = groups(halves[0]), tail = halves.length == 2 ? groups(halves[1]) : new int[0];
            if (head == null || tail == null) return null;
            if (halves.length == 1 && head.length != 8) return null;
            if (head.length + tail.length > 8) return null;
            for (int i = 0; i < head.length; i++) { a[2 * i] = (byte) (head[i] >> 8); a[2 * i + 1] = (byte) head[i]; }
            for (int i = 0; i < tail.length; i++) { int j = 8 - tail.length + i; a[2 * j] = (byte) (tail[i] >> 8); a[2 * j + 1] = (byte) tail[i]; }
            return InetAddress.getByAddress(null, a);
        } catch (Exception e) {
            return null;
        }
    }
    private static int[] groups(String s) {
        if (s.isEmpty()) return new int[0];
        String[] p = s.split(":", -1);
        int[] r = new int[p.length];
        for (int i = 0; i < p.length; i++) {
            if (p[i].isEmpty() || p[i].length() > 4) return null;
            r[i] = Integer.parseInt(p[i], 16);
        }
        return r;
    }

    /** IP アドレスを数字の文字に（libcore の getnameinfo の代わり。名前は引かない） */
    public static String nameInfo(InetAddress a, int flags) {
        byte[] b = a.getAddress();
        if (b.length == 4) return (b[0] & 255) + "." + (b[1] & 255) + "." + (b[2] & 255) + "." + (b[3] & 255);
        int[] g = new int[8];
        for (int k = 0; k < 8; k++) g[k] = (b[2 * k] & 255) << 8 | (b[2 * k + 1] & 255);
        // いちばん長い 0 の並び（2 つ以上）を :: にする
        int best = -1, bestLen = 1;
        for (int k = 0; k < 8; ) {
            if (g[k] != 0) { k++; continue; }
            int e = k;
            while (e < 8 && g[e] == 0) e++;
            if (e - k > bestLen) { best = k; bestLen = e - k; }
            k = e;
        }
        StringBuilder sb = new StringBuilder();
        for (int k = 0; k < 8; k++) {
            if (k == best) { sb.append(k == 0 ? "::" : ":"); k += bestLen - 1; continue; }
            sb.append(Integer.toHexString(g[k]));
            if (k < 7) sb.append(':');
        }
        return sb.toString();
    }
}
