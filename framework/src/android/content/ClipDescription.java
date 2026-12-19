package android.content;
public class ClipDescription {
    public static final String MIMETYPE_TEXT_PLAIN = "text/plain", MIMETYPE_TEXT_HTML = "text/html", MIMETYPE_TEXT_URILIST = "text/uri-list", MIMETYPE_TEXT_INTENT = "text/vnd.android.intent";
    private final CharSequence label;
    private final String[] types;
    public ClipDescription(CharSequence label, String[] types) { this.label = label; this.types = types; }
    public CharSequence getLabel() { return label; }
    public int getMimeTypeCount() { return types.length; }
    public String getMimeType(int i) { return types[i]; }
    public boolean hasMimeType(String t) { for (String x : types) if (compareMimeTypes(x, t)) return true; return false; }
    public static boolean compareMimeTypes(String a, String b) {
        if (a.equals(b)) return true;
        if (b.endsWith("/*")) return a.startsWith(b.substring(0, b.length() - 1));
        return "*/*".equals(b);
    }
    public android.os.PersistableBundle getExtras() { return null; }
    public void setExtras(android.os.PersistableBundle b) {}
}
