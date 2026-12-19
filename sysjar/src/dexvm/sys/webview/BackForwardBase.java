package dexvm.sys.webview;

// tools/genwv.py が作ります（手で直さない）
@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})
public class BackForwardBase extends android.webkit.WebBackForwardList {
    @Override protected android.webkit.WebBackForwardList clone() { return null; }
    @Override public int getCurrentIndex() { return 0; }
    @Override public android.webkit.WebHistoryItem getCurrentItem() { return null; }
    @Override public android.webkit.WebHistoryItem getItemAtIndex(int p0) { return null; }
    @Override public int getSize() { return 0; }
}
