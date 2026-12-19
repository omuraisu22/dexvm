package android.util;
public class StateSet {
    public static final int[] WILD_CARD = new int[0];
    public static final int[] NOTHING = new int[] { 0 };
    public static boolean isWildCard(int[] s) { return s.length == 0 || s[0] == 0; }
    public static boolean stateSetMatches(int[] spec, int[] state) {
        if (state == null) return spec == null || isWildCard(spec);
        for (int s : spec) {
            if (s == 0) return true;
            boolean must = s > 0, found = false;
            int want = must ? s : -s;
            for (int x : state) { if (x == 0) break; if (x == want) { found = true; break; } }
            if (must != found) return false;
        }
        return true;
    }
    public static boolean stateSetMatches(int[] spec, int state) {
        for (int s : spec) { if (s == 0) return true; if (s > 0 ? s != state : -s == state) return false; }
        return true;
    }
    public static int[] trimStateSet(int[] s, int n) { int[] r = new int[n]; System.arraycopy(s, 0, r, 0, n); return r; }
    public static String dump(int[] s) { return java.util.Arrays.toString(s); }
}
