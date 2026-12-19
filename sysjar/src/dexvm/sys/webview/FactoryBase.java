package dexvm.sys.webview;

// tools/genwv.py が作ります（手で直さない）
@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})
public class FactoryBase implements android.webkit.WebViewFactoryProvider {
    @Override public android.webkit.WebViewProvider createWebView(android.webkit.WebView p0, android.webkit.WebView.PrivateAccess p1) { return null; }
    @Override public android.webkit.CookieManager getCookieManager() { return null; }
    @Override public android.webkit.GeolocationPermissions getGeolocationPermissions() { return null; }
    @Override public android.webkit.ServiceWorkerController getServiceWorkerController() { return null; }
    @Override public android.webkit.WebViewFactoryProvider.Statics getStatics() { return null; }
    @Override public android.webkit.TokenBindingService getTokenBindingService() { return null; }
    @Override public android.webkit.TracingController getTracingController() { return null; }
    @Override public android.webkit.WebIconDatabase getWebIconDatabase() { return null; }
    @Override public android.webkit.WebStorage getWebStorage() { return null; }
    @Override public java.lang.ClassLoader getWebViewClassLoader() { return null; }
    @Override public android.webkit.WebViewDatabase getWebViewDatabase(android.content.Context p0) { return null; }
}
