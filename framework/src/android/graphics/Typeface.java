package android.graphics;

public class Typeface {
    public static final int NORMAL = 0, BOLD = 1, ITALIC = 2, BOLD_ITALIC = 3;
    public static final Typeface DEFAULT = new Typeface("sans-serif", 0);
    public static final Typeface DEFAULT_BOLD = new Typeface("sans-serif", 1);
    public static final Typeface SANS_SERIF = new Typeface("sans-serif", 0);
    public static final Typeface SERIF = new Typeface("serif", 0);
    public static final Typeface MONOSPACE = new Typeface("monospace", 0);
    public final String dexvmFamily;
    public final int dexvmStyle;
    private Typeface(String f, int s) { dexvmFamily = f; dexvmStyle = s; }
    public int getStyle() { return dexvmStyle; }
    public final boolean isBold() { return (dexvmStyle & 1) != 0; }
    public final boolean isItalic() { return (dexvmStyle & 2) != 0; }
    public static Typeface create(String family, int style) { return new Typeface(family == null ? "sans-serif" : family, style); }
    public static Typeface create(Typeface f, int style) { return new Typeface(f == null ? "sans-serif" : f.dexvmFamily, style); }
    /** 太さ（100〜1000）と斜体を指定して作る。DexVM の字は太字か普通かだけ（600 以上を太字） */
    public static Typeface create(Typeface f, int weight, boolean italic) {
        return new Typeface(f == null ? "sans-serif" : f.dexvmFamily, (weight >= 600 ? BOLD : 0) | (italic ? ITALIC : 0));
    }
    public static Typeface createFromFile(String path) { return new Typeface("sans-serif", 0); }
    public static Typeface createFromFile(java.io.File f) { return new Typeface("sans-serif", 0); }
    public int getWeight() { return isBold() ? 700 : 400; }
    @Override public boolean equals(Object o) { return o instanceof Typeface && ((Typeface) o).dexvmFamily.equals(dexvmFamily) && ((Typeface) o).dexvmStyle == dexvmStyle; }
    @Override public int hashCode() { return dexvmFamily.hashCode() * 31 + dexvmStyle; }
    public static Typeface defaultFromStyle(int style) { return new Typeface("sans-serif", style); }
}
