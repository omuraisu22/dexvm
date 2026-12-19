package dexvm.sys.webview;

// tools/genwv.py が作ります（手で直さない）
@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})
public class StaticsBase implements android.webkit.WebViewFactoryProvider.Statics {
    @Override public void clearClientCertPreferences(java.lang.Runnable p0) {  }
    @Override public void enableSlowWholeDocumentDraw() {  }
    @Override public java.lang.String findAddress(java.lang.String p0) { return null; }
    @Override public void freeMemoryForTests() {  }
    @Override public java.lang.String getDefaultUserAgent(android.content.Context p0) { return null; }
    @Override public android.net.Uri getSafeBrowsingPrivacyPolicyUrl() { return null; }
    @Override public void initSafeBrowsing(android.content.Context p0, android.webkit.ValueCallback<java.lang.Boolean> p1) {  }
    @Override public android.net.Uri[] parseFileChooserResult(int p0, android.content.Intent p1) { return null; }
    @Override public void setSafeBrowsingWhitelist(java.util.List<java.lang.String> p0, android.webkit.ValueCallback<java.lang.Boolean> p1) {  }
    @Override public void setWebContentsDebuggingEnabled(boolean p0) {  }
}
