package dexvm.sys.webview;

import android.webkit.ValueCallback;
import android.webkit.WebView;
import java.util.ArrayList;
import java.util.LinkedHashMap;

/** CookieManager。iPad の WKWebView の Cookie と同じものを持つ（ページが変わるたびにページから全部届く）。
 *  getCookie はすぐ答える必要があるので、手元の写しから答える */
public final class DexCookies extends CookieBase {
    static DexCookies inst;
    public static DexCookies get() { if (inst == null) inst = new DexCookies(); return inst; }

    /** 名前の鍵（ドメイン + パス + 名前）→ [ドメイン, パス, 名前, 値] */
    final LinkedHashMap<String, String[]> jar = new LinkedHashMap<>();
    boolean accept = true;

    static String host(String url) {
        try { String h = android.net.Uri.parse(url).getHost(); return h == null ? "" : h.toLowerCase(); } catch (Throwable t) { return ""; }
    }
    static String path(String url) {
        try { String p = android.net.Uri.parse(url).getPath(); return p == null || p.isEmpty() ? "/" : p; } catch (Throwable t) { return "/"; }
    }
    static boolean domainMatch(String host, String dom) {
        if (dom.startsWith(".")) dom = dom.substring(1);
        return host.equals(dom) || host.endsWith("." + dom);
    }

    /** ページからの全部の写し: cookies␟domain␟path␟name␟value␟domain… */
    void fromPage(String[] f) {
        jar.clear();
        for (int i = 1; i + 3 < f.length; i += 4) jar.put(f[i] + "|" + f[i + 1] + "|" + f[i + 2], new String[] { f[i], f[i + 1], f[i + 2], f[i + 3] });
    }

    @Override public boolean acceptCookie() { return accept; }
    @Override public void setAcceptCookie(boolean b) { accept = b; }
    @Override public boolean acceptThirdPartyCookies(WebView v) { return true; }

    @Override public String getCookie(String url) {
        String h = host(url), p = path(url);
        StringBuilder sb = new StringBuilder();
        for (String[] c : jar.values()) {
            if (!domainMatch(h, c[0]) || !p.startsWith(c[1])) continue;
            if (sb.length() > 0) sb.append("; ");
            sb.append(c[2]).append('=').append(c[3]);
        }
        return sb.length() == 0 ? null : sb.toString();
    }
    @Override public String getCookie(String url, boolean priv) { return getCookie(url); }

    @Override public void setCookie(String url, String value) { setCookie(url, value, null); }
    @Override public void setCookie(String url, String value, ValueCallback<Boolean> cb) {
        if (url == null || value == null) { if (cb != null) cb.onReceiveValue(false); return; }
        // 手元の写しにもすぐ入れる（すぐ getCookie されることがある）
        String[] parts = value.split(";");
        int eq = parts[0].indexOf('=');
        if (eq > 0) {
            String dom = host(url), pth = "/";
            for (int i = 1; i < parts.length; i++) {
                String s = parts[i].trim(), l = s.toLowerCase();
                if (l.startsWith("domain=")) dom = s.substring(7).trim();
                else if (l.startsWith("path=")) pth = s.substring(5).trim();
            }
            String name = parts[0].substring(0, eq).trim(), v = parts[0].substring(eq + 1).trim();
            jar.put(dom + "|" + pth + "|" + name, new String[] { dom, pth, name, v });
        }
        WV.call(WV.COOKIE, 0, WV.join(url, value), 0, 0);
        if (cb != null) cb.onReceiveValue(true);
    }

    @Override public boolean hasCookies() { return !jar.isEmpty(); }
    @Override public boolean hasCookies(boolean p) { return hasCookies(); }
    @Override public void removeAllCookie() { removeAllCookies(null); }
    @Override public void removeAllCookies(ValueCallback<Boolean> cb) {
        boolean had = !jar.isEmpty();
        jar.clear();
        WV.call(WV.CLEAR_COOKIES, 0, "all", 0, 0);
        if (cb != null) cb.onReceiveValue(had);
    }
    @Override public void removeSessionCookie() { removeSessionCookies(null); }
    @Override public void removeSessionCookies(ValueCallback<Boolean> cb) {
        WV.call(WV.CLEAR_COOKIES, 0, "session", 0, 0);
        if (cb != null) cb.onReceiveValue(true);
    }
    @Override public void flush() {}
}
