package dexvm.sys.webview;

// tools/genwv.py が作ります（手で直さない）
@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})
public class HistoryItemBase extends android.webkit.WebHistoryItem {
    @Override protected android.webkit.WebHistoryItem clone() { return null; }
    @Override public android.graphics.Bitmap getFavicon() { return null; }
    @Override public int getId() { return 0; }
    @Override public java.lang.String getOriginalUrl() { return null; }
    @Override public java.lang.String getTitle() { return null; }
    @Override public java.lang.String getUrl() { return null; }
}
