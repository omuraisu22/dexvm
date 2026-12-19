package dexvm.sys;

import android.content.pm.PackageInfo;
import android.webkit.IWebViewUpdateService;
import android.webkit.WebViewProviderInfo;
import android.webkit.WebViewProviderResponse;

/** 本物の WebViewUpdateService（"webviewupdate"）の代わり。WebView の入っていない端末として答える。
 *  係が無いと WebView.getCurrentWebViewPackage() が「WebView not supported by device」を投げてしまう（本物の端末では null が返る） */
public abstract class WebViewUpdateService extends IWebViewUpdateService.Stub {
    /** iPad の WKWebView を使える時は、本物の端末に似せて WebView の包みがあることにする */
    static PackageInfo fake() {
        if (!dexvm.sys.webview.WV.installed) return null;
        PackageInfo pi = new PackageInfo();
        pi.packageName = "com.google.android.webview";
        pi.versionName = "131.0.6778.39";
        pi.setLongVersionCode(677803933L);
        pi.applicationInfo = new android.content.pm.ApplicationInfo();
        pi.applicationInfo.packageName = pi.packageName;
        pi.applicationInfo.enabled = true;
        return pi;
    }
    @Override public PackageInfo getCurrentWebViewPackage() { return fake(); }
    @Override public String getCurrentWebViewPackageName() { PackageInfo p = fake(); return p == null ? null : p.packageName; }
    @Override public WebViewProviderInfo[] getValidWebViewPackages() { return new WebViewProviderInfo[0]; }
    @Override public WebViewProviderInfo[] getAllWebViewPackages() { return new WebViewProviderInfo[0]; }
    @Override public WebViewProviderInfo getDefaultWebViewPackage() { return null; }
    @Override public String changeProviderAndSetting(String p) { return null; }
    @Override public void notifyRelroCreationCompleted() {}
    @Override public WebViewProviderResponse waitForAndGetProvider() {
        return new WebViewProviderResponse(null, WebViewProviderResponse.STATUS_FAILED_LISTING_WEBVIEW_PACKAGES);
    }
}
