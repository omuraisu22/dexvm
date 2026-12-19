package android.text;

public final class SpannedString implements Spanned, GetChars {
    private final SpannableString s;
    public SpannedString(CharSequence t) { s = new SpannableString(t); }
    public static SpannedString valueOf(CharSequence t) { return t instanceof SpannedString ? (SpannedString) t : new SpannedString(t); }
    public int length() { return s.length(); }
    public char charAt(int i) { return s.charAt(i); }
    public CharSequence subSequence(int a, int b) { return new SpannedString(s.subSequence(a, b)); }
    public String toString() { return s.toString(); }
    public void getChars(int a, int b, char[] d, int o) { s.getChars(a, b, d, o); }
    public <T> T[] getSpans(int a, int b, Class<T> t) { return s.getSpans(a, b, t); }
    public int getSpanStart(Object o) { return s.getSpanStart(o); }
    public int getSpanEnd(Object o) { return s.getSpanEnd(o); }
    public int getSpanFlags(Object o) { return s.getSpanFlags(o); }
    public int nextSpanTransition(int a, int l, Class t) { return s.nextSpanTransition(a, l, t); }
    public boolean equals(Object o) { return o instanceof Spanned && toString().equals(o.toString()); }
    public int hashCode() { return toString().hashCode(); }
}
