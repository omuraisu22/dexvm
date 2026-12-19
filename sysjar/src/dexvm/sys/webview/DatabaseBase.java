package dexvm.sys.webview;

// tools/genwv.py が作ります（手で直さない）
@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})
public class DatabaseBase extends android.webkit.WebViewDatabase {
    @Override public void clearFormData() {  }
    @Override public void clearHttpAuthUsernamePassword() {  }
    @Override public void clearUsernamePassword() {  }
    @Override public java.lang.String[] getHttpAuthUsernamePassword(java.lang.String p0, java.lang.String p1) { return null; }
    @Override public boolean hasFormData() { return false; }
    @Override public boolean hasHttpAuthUsernamePassword() { return false; }
    @Override public boolean hasUsernamePassword() { return false; }
    @Override public void setHttpAuthUsernamePassword(java.lang.String p0, java.lang.String p1, java.lang.String p2, java.lang.String p3) {  }
}
