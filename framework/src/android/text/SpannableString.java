package android.text;

public class SpannableString implements Spannable, GetChars {
    private final String text;
    private final SpanSet spans = new SpanSet();
    public SpannableString(CharSequence s) { text = s.toString(); spans.copyFrom(s, 0, s.length(), 0); }
    public SpannableString(CharSequence s, boolean ignoreNoCopy) { this(s); }
    public static SpannableString valueOf(CharSequence s) { return s instanceof SpannableString ? (SpannableString) s : new SpannableString(s); }
    public int length() { return text.length(); }
    public char charAt(int i) { return text.charAt(i); }
    public CharSequence subSequence(int s, int e) { SpannableString r = new SpannableString(text.substring(s, e)); r.spans.copyFrom(this, s, e, 0); return r; }
    public String toString() { return text; }
    public void getChars(int s, int e, char[] d, int o) { text.getChars(s, e, d, o); }
    public void setSpan(Object w, int s, int e, int f) { spans.set(w, s, e, f); }
    public void removeSpan(Object w) { spans.remove(w); }
    public <T> T[] getSpans(int s, int e, Class<T> t) { return spans.get(s, e, t); }
    public int getSpanStart(Object o) { return spans.start(o); }
    public int getSpanEnd(Object o) { return spans.end(o); }
    public int getSpanFlags(Object o) { return spans.flags(o); }
    public int nextSpanTransition(int s, int l, Class t) { return spans.next(s, l, t); }
    public boolean equals(Object o) { return o instanceof Spanned && text.equals(o.toString()); }
    public int hashCode() { return text.hashCode(); }
}
