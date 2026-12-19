package android.text;

/** DexVM 版。タグを取り除いた文字にする（見た目の飾りは無し） */
public class Html {
    public static final int FROM_HTML_MODE_LEGACY = 0, FROM_HTML_MODE_COMPACT = 63, TO_HTML_PARAGRAPH_LINES_CONSECUTIVE = 0;
    public interface ImageGetter { android.graphics.drawable.Drawable getDrawable(String src); }
    public interface TagHandler { void handleTag(boolean opening, String tag, Editable out, org.xml.sax.XMLReader r); }
    public static Spanned fromHtml(String s) { return fromHtml(s, 0); }
    public static Spanned fromHtml(String s, int f) { return fromHtml(s, f, null, null); }
    public static Spanned fromHtml(String s, ImageGetter g, TagHandler h) { return fromHtml(s, 0, g, h); }
    public static Spanned fromHtml(String s, int f, ImageGetter g, TagHandler h) {
        if (s == null) s = "";
        String t = s.replaceAll("(?i)<br\\s*/?>", "\n").replaceAll("(?i)</p>", "\n\n").replaceAll("<[^>]*>", "");
        t = t.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&#39;", "'").replace("&nbsp;", " ").replace("&amp;", "&");
        return new SpannedString(t.trim());
    }
    public static String toHtml(Spanned s) { return TextUtils.htmlEncode(s.toString()); }
    public static String toHtml(Spanned s, int o) { return toHtml(s); }
    public static String escapeHtml(CharSequence s) { return TextUtils.htmlEncode(s.toString()); }
}
