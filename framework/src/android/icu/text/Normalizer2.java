package android.icu.text;

/** DexVM 版。正規化はせず、そのまま返す（ASCII ならこれで正しい） */
public abstract class Normalizer2 {
    public enum Mode { COMPOSE, DECOMPOSE, FCD, COMPOSE_CONTIGUOUS }
    private static final class Same extends Normalizer2 {
        public StringBuilder normalize(CharSequence src, StringBuilder dest) { dest.append(src); return dest; }
        public Appendable normalize(CharSequence src, Appendable dest) {
            try { dest.append(src); } catch (java.io.IOException e) { throw new RuntimeException(e); }
            return dest;
        }
        public StringBuilder normalizeSecondAndAppend(StringBuilder first, CharSequence second) { return first.append(second); }
        public StringBuilder append(StringBuilder first, CharSequence second) { return first.append(second); }
        public String getDecomposition(int c) { return null; }
        public boolean isNormalized(CharSequence s) { return true; }
        public int spanQuickCheckYes(CharSequence s) { return s.length(); }
        public boolean hasBoundaryBefore(int c) { return true; }
        public boolean hasBoundaryAfter(int c) { return true; }
        public boolean isInert(int c) { return true; }
    }
    private static final Normalizer2 SAME = new Same();
    public static Normalizer2 getNFCInstance() { return SAME; }
    public static Normalizer2 getNFDInstance() { return SAME; }
    public static Normalizer2 getNFKCInstance() { return SAME; }
    public static Normalizer2 getNFKDInstance() { return SAME; }
    public static Normalizer2 getNFKCCasefoldInstance() { return SAME; }
    public static Normalizer2 getInstance(java.io.InputStream data, String name, Mode mode) { return SAME; }
    public String normalize(CharSequence src) { return normalize(src, new StringBuilder()).toString(); }
    public abstract StringBuilder normalize(CharSequence src, StringBuilder dest);
    public abstract Appendable normalize(CharSequence src, Appendable dest);
    public abstract StringBuilder normalizeSecondAndAppend(StringBuilder first, CharSequence second);
    public abstract StringBuilder append(StringBuilder first, CharSequence second);
    public abstract String getDecomposition(int c);
    public String getRawDecomposition(int c) { return null; }
    public int composePair(int a, int b) { return -1; }
    public int getCombiningClass(int c) { return 0; }
    public abstract boolean isNormalized(CharSequence s);
    public Normalizer.QuickCheckResult quickCheck(CharSequence s) { return Normalizer.YES; }
    public abstract int spanQuickCheckYes(CharSequence s);
    public abstract boolean hasBoundaryBefore(int c);
    public abstract boolean hasBoundaryAfter(int c);
    public abstract boolean isInert(int c);
}
