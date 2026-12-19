package android.text;
public interface InputFilter {
    CharSequence filter(CharSequence source, int start, int end, Spanned dest, int dstart, int dend);
    class LengthFilter implements InputFilter {
        private final int max;
        public LengthFilter(int m) { max = m; }
        public int getMax() { return max; }
        public CharSequence filter(CharSequence s, int st, int en, Spanned d, int ds, int de) {
            int keep = max - (d.length() - (de - ds));
            if (keep <= 0) return "";
            if (keep >= en - st) return null;
            return s.subSequence(st, st + keep);
        }
    }
    class AllCaps implements InputFilter {
        public CharSequence filter(CharSequence s, int st, int en, Spanned d, int ds, int de) { return s.subSequence(st, en).toString().toUpperCase(); }
    }
}
