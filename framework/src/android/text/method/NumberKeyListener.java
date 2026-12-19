package android.text.method;
public abstract class NumberKeyListener extends BaseKeyListener implements android.text.InputFilter {
    protected abstract char[] getAcceptedChars();
    public CharSequence filter(CharSequence src, int s, int e, android.text.Spanned dst, int ds, int de) {
        char[] ok = getAcceptedChars();
        StringBuilder b = null;
        for (int i = s; i < e; i++) {
            char c = src.charAt(i); boolean good = false;
            for (char x : ok) if (x == c) { good = true; break; }
            if (!good) { if (b == null) b = new StringBuilder(src.subSequence(s, i)); }
            else if (b != null) b.append(c);
        }
        return b;
    }
}
