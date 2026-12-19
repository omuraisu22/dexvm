package dexvm.sys.webview;

import android.content.Context;
import android.webkit.CookieManager;
import android.webkit.GeolocationPermissions;
import android.webkit.WebStorage;
import android.webkit.WebView;
import android.webkit.WebViewDatabase;
import android.webkit.WebViewFactoryProvider;
import android.webkit.WebViewProvider;

/** WebViewFactory.sProviderInstance に入れる係。WebView を作ると DexWebView（iPad の WKWebView を重ねる）になる */
public final class DexFactory extends FactoryBase {
    final DexStatics statics = new DexStatics();
    WebStorage storage;
    GeolocationPermissions geo;
    WebViewDatabase db;

    @Override public WebViewProvider createWebView(WebView webView, WebView.PrivateAccess access) { return new DexWebView(webView, access); }
    @Override public CookieManager getCookieManager() { return DexCookies.get(); }
    @Override public WebViewFactoryProvider.Statics getStatics() { return statics; }
    @Override public WebStorage getWebStorage() { if (storage == null) storage = new WebStorage(); return storage; }
    @Override public GeolocationPermissions getGeolocationPermissions() { if (geo == null) geo = new GeolocationPermissions(); return geo; }
    @Override public WebViewDatabase getWebViewDatabase(Context c) { if (db == null) db = new DatabaseBase(); return db; }
    @Override public ClassLoader getWebViewClassLoader() { return DexFactory.class.getClassLoader(); }

    static final class DexStatics extends StaticsBase {
        /** Android の WebView に似せた UA（アプリが後ろに足して setUserAgentString することが多い） */
        static final String UA = "Mozilla/5.0 (Linux; Android 17; DexVM; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/131.0.0.0 Mobile Safari/537.36";
        @Override public String getDefaultUserAgent(Context c) { return UA; }
        @Override public void initSafeBrowsing(Context c, android.webkit.ValueCallback<Boolean> cb) { if (cb != null) cb.onReceiveValue(false); }
    }
}
