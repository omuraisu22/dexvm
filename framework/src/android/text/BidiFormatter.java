package android.text;
public final class BidiFormatter {
    private static final BidiFormatter I = new BidiFormatter();
    public static BidiFormatter getInstance() { return I; }
    public static BidiFormatter getInstance(boolean rtl) { return I; }
    public static BidiFormatter getInstance(java.util.Locale l) { return I; }
    public boolean isRtlContext() { return false; }
    public boolean isRtl(String s) { return false; }
    public boolean isRtl(CharSequence s) { return false; }
    public String unicodeWrap(String s) { return s; }
    public CharSequence unicodeWrap(CharSequence s) { return s; }
    public String unicodeWrap(String s, TextDirectionHeuristic h) { return s; }
    public CharSequence unicodeWrap(CharSequence s, TextDirectionHeuristic h) { return s; }
    public String unicodeWrap(String s, TextDirectionHeuristic h, boolean b) { return s; }
    public CharSequence unicodeWrap(CharSequence s, TextDirectionHeuristic h, boolean b) { return s; }
    public String unicodeWrap(String s, boolean b) { return s; }
    public CharSequence unicodeWrap(CharSequence s, boolean b) { return s; }
}
