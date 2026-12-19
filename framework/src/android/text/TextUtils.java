package android.text;

public class TextUtils {
    public static boolean isEmpty(CharSequence s) { return s == null || s.length() == 0; }
    public static boolean equals(CharSequence a, CharSequence b) {
        if (a == b) return true;
        if (a == null || b == null) return false;
        return a.toString().equals(b.toString());
    }
    public static String join(CharSequence sep, Iterable<?> items) {
        StringBuilder b = new StringBuilder();
        boolean first = true;
        for (Object o : items) { if (!first) b.append(sep); b.append(o); first = false; }
        return b.toString();
    }
    public static String join(CharSequence sep, Object[] items) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < items.length; i++) { if (i > 0) b.append(sep); b.append(items[i]); }
        return b.toString();
    }
    public static int getTrimmedLength(CharSequence s) { return s.toString().trim().length(); }
    public static String htmlEncode(String s) {
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&#39;");
    }
    public enum TruncateAt { START, MIDDLE, END, MARQUEE, END_SMALL }
    public static final int CAP_MODE_CHARACTERS = 4096, CAP_MODE_WORDS = 8192, CAP_MODE_SENTENCES = 16384;
    public static final android.os.Parcelable.Creator<CharSequence> CHAR_SEQUENCE_CREATOR = null;
    public interface EllipsizeCallback { void ellipsized(int s, int e); }
    public static boolean isDigitsOnly(CharSequence s) { for (int i = 0; i < s.length(); i++) if (!Character.isDigit(s.charAt(i))) return false; return true; }
    public static boolean isGraphic(CharSequence s) { for (int i = 0; i < s.length(); i++) if (!Character.isWhitespace(s.charAt(i))) return true; return false; }
    public static CharSequence concat(CharSequence... t) { SpannableStringBuilder b = new SpannableStringBuilder(); for (CharSequence c : t) b.append(c); return b; }
    public static String[] split(String s, String re) { return s.isEmpty() ? new String[0] : s.split(re, -1); }
    public static String[] split(String s, java.util.regex.Pattern p) { return s.isEmpty() ? new String[0] : p.split(s, -1); }
    public static int indexOf(CharSequence s, char c) { return s.toString().indexOf(c); }
    public static int indexOf(CharSequence s, char c, int from) { return s.toString().indexOf(c, from); }
    public static int indexOf(CharSequence s, CharSequence t) { return s.toString().indexOf(t.toString()); }
    public static int lastIndexOf(CharSequence s, char c) { return s.toString().lastIndexOf(c); }
    public static String substring(CharSequence s, int a, int b) { return s.toString().substring(a, b); }
    public static void getChars(CharSequence s, int a, int b, char[] d, int o) { for (int i = a; i < b; i++) d[o++] = s.charAt(i); }
    public static boolean regionMatches(CharSequence a, int ao, CharSequence b, int bo, int len) { return a.toString().regionMatches(ao, b.toString(), bo, len); }
    public static CharSequence stringOrSpannedString(CharSequence s) { return s == null ? null : s instanceof Spanned ? new SpannedString(s) : s.toString(); }
    public static CharSequence ellipsize(CharSequence t, TextPaint p, float avail, TruncateAt w) { return t; }
    public static CharSequence ellipsize(CharSequence t, TextPaint p, float avail, TruncateAt w, boolean pre, EllipsizeCallback cb) { return t; }
    public static int getLayoutDirectionFromLocale(java.util.Locale l) { return 0; }
    public static int getCapsMode(CharSequence s, int off, int modes) { return 0; }
    public static void copySpansFrom(Spanned src, int s, int e, Class k, Spannable dst, int off) {
        for (Object o : src.getSpans(s, e, k == null ? Object.class : k)) dst.setSpan(o, Math.max(s, src.getSpanStart(o)) - s + off, Math.min(e, src.getSpanEnd(o)) - s + off, src.getSpanFlags(o));
    }
    public static void writeToParcel(CharSequence s, android.os.Parcel p, int f) { p.writeString(s == null ? null : s.toString()); }
    public static String expandTemplate(CharSequence t, CharSequence... v) { String r = t.toString(); for (int i = 0; i < v.length; i++) r = r.replace("^" + (i + 1), v[i]); return r; }
    public static CharSequence commaEllipsize(CharSequence t, TextPaint p, float a, String one, String more) { return t; }
    public static String nullIfEmpty(String s) { return isEmpty(s) ? null : s; }
    public static String emptyIfNull(String s) { return s == null ? "" : s; }
    public static int length(String s) { return s == null ? 0 : s.length(); }
}
