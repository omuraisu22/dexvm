package dexvm.sys.webview;

// tools/genwv.py が作ります（手で直さない）
@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})
public class CookieBase extends android.webkit.CookieManager {
    @Override public boolean acceptCookie() { return false; }
    @Override public boolean acceptThirdPartyCookies(android.webkit.WebView p0) { return false; }
    @Override protected boolean allowFileSchemeCookiesImpl() { return false; }
    @Override public void flush() {  }
    @Override public java.lang.String getCookie(java.lang.String p0) { return null; }
    @Override public java.lang.String getCookie(java.lang.String p0, boolean p1) { return null; }
    @Override public boolean hasCookies() { return false; }
    @Override public boolean hasCookies(boolean p0) { return false; }
    @Override public void removeAllCookie() {  }
    @Override public void removeAllCookies(android.webkit.ValueCallback<java.lang.Boolean> p0) {  }
    @Override public void removeExpiredCookie() {  }
    @Override public void removeSessionCookie() {  }
    @Override public void removeSessionCookies(android.webkit.ValueCallback<java.lang.Boolean> p0) {  }
    @Override public void setAcceptCookie(boolean p0) {  }
    @Override protected void setAcceptFileSchemeCookiesImpl(boolean p0) {  }
    @Override public void setAcceptThirdPartyCookies(android.webkit.WebView p0, boolean p1) {  }
    @Override public void setCookie(java.lang.String p0, java.lang.String p1) {  }
    @Override public void setCookie(java.lang.String p0, java.lang.String p1, android.webkit.ValueCallback<java.lang.Boolean> p2) {  }
}
