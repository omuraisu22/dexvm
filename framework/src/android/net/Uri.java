package android.net;

import android.os.Parcel;
import android.os.Parcelable;
import java.io.File;
import java.util.*;

/**
 * DexVM 版の Uri（"scheme:ssp#fragment"）。文字列を持って、聞かれたときに分ける。
 * 本物と同じく、getPath などは「元に戻した（decode した）」文字、getEncodedPath などはそのままの文字を返す
 */
public class Uri implements Parcelable, Comparable<Uri> {
    public static final Uri EMPTY = new Uri("");
    private final String s;
    private Uri(String s) { this.s = s; }

    public static Uri parse(String s) { if (s == null) throw new NullPointerException("uriString"); return new Uri(s); }
    public static Uri fromFile(File f) { return new Builder().scheme("file").authority("").path(f.getAbsolutePath()).build(); }
    public static Uri fromParts(String scheme, String ssp, String fragment) {
        StringBuilder b = new StringBuilder(scheme).append(':').append(encode(ssp, "@:/?"));
        if (fragment != null) b.append('#').append(encode(fragment));
        return new Uri(b.toString());
    }
    public static Uri withAppendedPath(Uri base, String seg) { return base.buildUpon().appendEncodedPath(seg).build(); }

    // --- 分ける ---
    private int schemeEnd() {
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == ':') return i;
            if (c == '/' || c == '?' || c == '#') return -1;
        }
        return -1;
    }
    private int fragStart() { return s.indexOf('#'); }
    public String getScheme() { int e = schemeEnd(); return e < 0 ? null : s.substring(0, e); }
    public String getEncodedSchemeSpecificPart() {
        int a = schemeEnd() + 1, f = fragStart();
        return f < 0 ? s.substring(a) : s.substring(a, f);
    }
    public String getSchemeSpecificPart() { return decode(getEncodedSchemeSpecificPart()); }
    public String getEncodedFragment() { int f = fragStart(); return f < 0 ? null : s.substring(f + 1); }
    public String getFragment() { return decode(getEncodedFragment()); }
    public boolean isHierarchical() { int e = schemeEnd(); return e < 0 || (s.length() > e + 1 && s.charAt(e + 1) == '/'); }
    public boolean isOpaque() { return !isHierarchical(); }
    public boolean isRelative() { return schemeEnd() < 0; }
    public boolean isAbsolute() { return !isRelative(); }

    private String hier() {   // "//auth/path?query" の部分
        String ssp = getEncodedSchemeSpecificPart();
        return ssp;
    }
    public String getEncodedAuthority() {
        if (!isHierarchical()) return null;
        String h = hier();
        if (!h.startsWith("//")) return null;
        int end = h.length();
        for (int i = 2; i < h.length(); i++) { char c = h.charAt(i); if (c == '/' || c == '?') { end = i; break; } }
        return h.substring(2, end);
    }
    public String getAuthority() { return decode(getEncodedAuthority()); }
    public String getEncodedPath() {
        if (!isHierarchical()) return null;
        String h = hier();
        int a = 0;
        if (h.startsWith("//")) { a = h.length(); for (int i = 2; i < h.length(); i++) { char c = h.charAt(i); if (c == '/' || c == '?') { a = i; break; } } }
        int q = h.indexOf('?', a);
        return q < 0 ? h.substring(a) : h.substring(a, q);
    }
    public String getPath() { return decode(getEncodedPath()); }
    public String getEncodedQuery() {
        if (!isHierarchical()) return null;
        String h = hier(); int q = h.indexOf('?');
        return q < 0 ? null : h.substring(q + 1);
    }
    public String getQuery() { return decode(getEncodedQuery()); }
    public String getEncodedUserInfo() { String a = getEncodedAuthority(); if (a == null) return null; int at = a.lastIndexOf('@'); return at < 0 ? null : a.substring(0, at); }
    public String getUserInfo() { return decode(getEncodedUserInfo()); }
    public String getHost() {
        String a = getEncodedAuthority(); if (a == null) return null;
        int at = a.lastIndexOf('@'); if (at >= 0) a = a.substring(at + 1);
        if (a.startsWith("[")) { int e = a.indexOf(']'); return e < 0 ? a : a.substring(0, e + 1); }
        int c = a.lastIndexOf(':'); if (c >= 0) a = a.substring(0, c);
        return decode(a);
    }
    public int getPort() {
        String a = getEncodedAuthority(); if (a == null) return -1;
        int at = a.lastIndexOf('@'); if (at >= 0) a = a.substring(at + 1);
        int c = a.lastIndexOf(':'); if (c < 0 || a.indexOf(']', c) >= 0) return -1;
        try { return Integer.parseInt(decode(a.substring(c + 1))); } catch (NumberFormatException e) { return -1; }
    }
    public List<String> getPathSegments() {
        String p = getEncodedPath(); ArrayList<String> l = new ArrayList<>();
        if (p == null) return l;
        for (String x : p.split("/")) if (!x.isEmpty()) l.add(decode(x));
        return Collections.unmodifiableList(l);
    }
    public String getLastPathSegment() { List<String> l = getPathSegments(); return l.isEmpty() ? null : l.get(l.size() - 1); }

    public Set<String> getQueryParameterNames() {
        String q = getEncodedQuery(); LinkedHashSet<String> r = new LinkedHashSet<>();
        if (q == null) return r;
        for (String kv : q.split("&")) { if (kv.isEmpty()) continue; int e = kv.indexOf('='); r.add(decode(e < 0 ? kv : kv.substring(0, e))); }
        return Collections.unmodifiableSet(r);
    }
    public List<String> getQueryParameters(String key) {
        String q = getEncodedQuery(); ArrayList<String> r = new ArrayList<>();
        if (q == null) return r;
        for (String kv : q.split("&")) {
            int e = kv.indexOf('=');
            String k = decode(e < 0 ? kv : kv.substring(0, e));
            if (k.equals(key)) r.add(e < 0 ? "" : decodePlus(kv.substring(e + 1)));
        }
        return Collections.unmodifiableList(r);
    }
    public String getQueryParameter(String key) { List<String> l = getQueryParameters(key); return l.isEmpty() ? null : l.get(0); }
    public boolean getBooleanQueryParameter(String key, boolean def) {
        String v = getQueryParameter(key); if (v == null) return def;
        v = v.toLowerCase(Locale.ROOT); return !"false".equals(v) && !"0".equals(v);
    }
    private static String decodePlus(String v) { return decode(v.replace('+', ' ')); }

    public Uri normalizeScheme() { String sc = getScheme(); if (sc == null || sc.equals(sc.toLowerCase(Locale.ROOT))) return this; return new Uri(sc.toLowerCase(Locale.ROOT) + s.substring(sc.length())); }
    public Builder buildUpon() {
        Builder b = new Builder().scheme(getScheme()).encodedFragment(getEncodedFragment());
        if (isHierarchical()) b.encodedAuthority(getEncodedAuthority()).encodedPath(getEncodedPath()).encodedQuery(getEncodedQuery());
        else b.encodedOpaquePart(getEncodedSchemeSpecificPart());
        return b;
    }

    public String toString() { return s; }
    public boolean equals(Object o) { return o instanceof Uri && ((Uri) o).s.equals(s); }
    public int hashCode() { return s.hashCode(); }
    public int compareTo(Uri o) { return s.compareTo(o.s); }
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) { p.writeString(s); }
    public static void writeToParcel(Parcel p, Uri u) { p.writeString(u == null ? null : u.s); }
    public static final Parcelable.Creator<Uri> CREATOR = new Parcelable.Creator<Uri>() {
        public Uri createFromParcel(Parcel p) { String x = p.readString(); return x == null ? null : new Uri(x); }
        public Uri[] newArray(int n) { return new Uri[n]; }
    };

    // --- % の書き方 ---
    public static String encode(String v) { return encode(v, null); }
    public static String encode(String v, String allow) {
        if (v == null) return null;
        StringBuilder b = null;
        byte[] bytes = null;
        for (int i = 0; i < v.length(); i++) {
            char c = v.charAt(i);
            boolean ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || "_-!.~'()*".indexOf(c) >= 0 || (allow != null && allow.indexOf(c) >= 0);
            if (ok) { if (b != null) b.append(c); continue; }
            if (b == null) { b = new StringBuilder(); b.append(v, 0, i); }
            int end = i + 1;
            if (Character.isHighSurrogate(c) && end < v.length()) end++;
            for (byte x : v.substring(i, end).getBytes(java.nio.charset.StandardCharsets.UTF_8)) {
                b.append('%').append("0123456789ABCDEF".charAt((x >> 4) & 15)).append("0123456789ABCDEF".charAt(x & 15));
            }
            i = end - 1;
        }
        return b == null ? v : b.toString();
    }
    public static String decode(String v) {
        if (v == null) return null;
        if (v.indexOf('%') < 0) return v;
        java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
        for (int i = 0; i < v.length(); i++) {
            char c = v.charAt(i);
            if (c == '%' && i + 2 < v.length()) {
                int h = Character.digit(v.charAt(i + 1), 16), l = Character.digit(v.charAt(i + 2), 16);
                if (h >= 0 && l >= 0) { out.write(h * 16 + l); i += 2; continue; }
            }
            byte[] bs = String.valueOf(c).getBytes(java.nio.charset.StandardCharsets.UTF_8);
            out.write(bs, 0, bs.length);
        }
        return new String(out.toByteArray(), java.nio.charset.StandardCharsets.UTF_8);
    }

    public static final class Builder {
        private String scheme, opaque, authority, path, query, fragment;
        public Builder() {}
        public Builder scheme(String s) { scheme = s; return this; }
        public Builder opaquePart(String o) { opaque = encode(o, "@:/?"); return this; }
        public Builder encodedOpaquePart(String o) { opaque = o; return this; }
        public Builder authority(String a) { opaque = null; authority = encode(a, "@:[]"); return this; }
        public Builder encodedAuthority(String a) { opaque = null; authority = a; return this; }
        public Builder path(String p) { opaque = null; path = encode(p, "/"); return this; }
        public Builder encodedPath(String p) { opaque = null; path = p; return this; }
        public Builder appendPath(String seg) { return appendEncodedPath(encode(seg)); }
        public Builder appendEncodedPath(String seg) {
            opaque = null;
            if (path == null || path.isEmpty()) { path = seg.startsWith("/") ? seg : "/" + seg; return this; }
            if (path.endsWith("/") && seg.startsWith("/")) path = path + seg.substring(1);
            else if (path.endsWith("/") || seg.startsWith("/")) path = path + seg;
            else path = path + "/" + seg;
            return this;
        }
        public Builder query(String q) { opaque = null; query = encode(q, "=&"); return this; }
        public Builder encodedQuery(String q) { opaque = null; query = q; return this; }
        public Builder fragment(String f) { fragment = encode(f); return this; }
        public Builder encodedFragment(String f) { fragment = f; return this; }
        public Builder appendQueryParameter(String k, String v) {
            opaque = null;
            String kv = encode(k) + "=" + encode(v);
            query = query == null || query.isEmpty() ? kv : query + "&" + kv;
            return this;
        }
        public Builder clearQuery() { query = null; return this; }
        public Uri build() {
            StringBuilder b = new StringBuilder();
            if (scheme != null) b.append(scheme).append(':');
            if (opaque != null) b.append(opaque);
            else {
                if (authority != null) b.append("//").append(authority);
                if (path != null) {
                    if (authority != null && !path.isEmpty() && !path.startsWith("/")) b.append('/');
                    b.append(path);
                }
                if (query != null) b.append('?').append(query);
            }
            if (fragment != null) b.append('#').append(fragment);
            return new Uri(b.toString());
        }
        public String toString() { return build().toString(); }
    }
}
