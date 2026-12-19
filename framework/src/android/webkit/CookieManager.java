package android.webkit;

import java.util.HashMap;

/** DexVM 版。クッキーを覚えておくだけ（ページの WebView とは分かれている） */
public class CookieManager {
    private static final CookieManager I = new CookieManager();
    private final HashMap<String, String> jar = new HashMap<>();
    private boolean accept = true;
    protected CookieManager() {}
    public static CookieManager getInstance() { return I; }
    private static String host(String url) { try { return android.net.Uri.parse(url).getHost(); } catch (Exception e) { return url; } }
    public synchronized String getCookie(String url) { return jar.get(host(url)); }
    public synchronized void setCookie(String url, String v) {
        String h = host(url); String nv = v.split(";")[0].trim(); String name = nv.split("=")[0];
        String old = jar.get(h); StringBuilder b = new StringBuilder();
        if (old != null) for (String p : old.split("; ")) if (!p.split("=")[0].equals(name) && !p.isEmpty()) { if (b.length() > 0) b.append("; "); b.append(p); }
        if (b.length() > 0) b.append("; "); b.append(nv);
        jar.put(h, b.toString());
    }
    public void setCookie(String url, String v, ValueCallback<Boolean> cb) { setCookie(url, v); if (cb != null) cb.onReceiveValue(true); }
    public synchronized void removeAllCookies(ValueCallback<Boolean> cb) { boolean had = !jar.isEmpty(); jar.clear(); if (cb != null) cb.onReceiveValue(had); }
    public void removeSessionCookies(ValueCallback<Boolean> cb) { if (cb != null) cb.onReceiveValue(false); }
    public void removeAllCookie() { jar.clear(); }
    public boolean hasCookies() { return !jar.isEmpty(); }
    public void flush() {}
    public void setAcceptCookie(boolean a) { accept = a; }
    public boolean acceptCookie() { return accept; }
}
