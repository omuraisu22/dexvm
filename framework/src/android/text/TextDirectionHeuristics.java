package android.text;
public class TextDirectionHeuristics {
    static final class L implements TextDirectionHeuristic {
        public boolean isRtl(char[] a, int s, int c) { return false; }
        public boolean isRtl(CharSequence cs, int s, int c) { return false; }
    }
    public static final TextDirectionHeuristic LTR = new L(), RTL = new L(), FIRSTSTRONG_LTR = new L(), FIRSTSTRONG_RTL = new L(), ANYRTL_LTR = new L(), LOCALE = new L();
}
