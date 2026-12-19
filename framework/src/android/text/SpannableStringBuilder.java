package android.text;

public class SpannableStringBuilder implements Editable, GetChars {
    private final StringBuilder b = new StringBuilder();
    private final SpanSet spans = new SpanSet();
    private InputFilter[] filters = new InputFilter[0];
    public SpannableStringBuilder() {}
    public SpannableStringBuilder(CharSequence s) { this(s, 0, s.length()); }
    public SpannableStringBuilder(CharSequence s, int st, int en) { b.append(s, st, en); spans.copyFrom(s, st, en, 0); }
    public static SpannableStringBuilder valueOf(CharSequence s) { return s instanceof SpannableStringBuilder ? (SpannableStringBuilder) s : new SpannableStringBuilder(s); }
    public int length() { return b.length(); }
    public char charAt(int i) { return b.charAt(i); }
    public CharSequence subSequence(int s, int e) { return new SpannableStringBuilder(this, s, e); }
    public String toString() { return b.toString(); }
    public void getChars(int s, int e, char[] d, int o) { b.getChars(s, e, d, o); }
    public SpannableStringBuilder replace(int st, int en, CharSequence src, int s, int e) {
        for (InputFilter f : filters) { CharSequence r = f.filter(src, s, e, this, st, en); if (r != null) { src = r; s = 0; e = r.length(); } }
        b.replace(st, en, src.subSequence(s, e).toString());
        spans.replaced(st, en, e - s);
        spans.copyFrom(src, s, e, st);
        return this;
    }
    public SpannableStringBuilder replace(int st, int en, CharSequence t) { return replace(st, en, t, 0, t.length()); }
    public SpannableStringBuilder insert(int w, CharSequence t, int s, int e) { return replace(w, w, t, s, e); }
    public SpannableStringBuilder insert(int w, CharSequence t) { return replace(w, w, t, 0, t.length()); }
    public SpannableStringBuilder delete(int s, int e) { return replace(s, e, "", 0, 0); }
    public SpannableStringBuilder append(CharSequence t) { if (t == null) t = "null"; return replace(length(), length(), t, 0, t.length()); }
    public SpannableStringBuilder append(CharSequence t, int s, int e) { if (t == null) t = "null"; return replace(length(), length(), t, s, e); }
    public SpannableStringBuilder append(char c) { return append(String.valueOf(c)); }
    public SpannableStringBuilder append(CharSequence t, Object what, int flags) { int s = length(); append(t); setSpan(what, s, length(), flags); return this; }
    public void clear() { replace(0, length(), "", 0, 0); }
    public void clearSpans() { spans.list.clear(); }
    public void setFilters(InputFilter[] f) { filters = f == null ? new InputFilter[0] : f; }
    public InputFilter[] getFilters() { return filters; }
    public void setSpan(Object w, int s, int e, int f) { spans.set(w, s, e, f); }
    public void removeSpan(Object w) { spans.remove(w); }
    public <T> T[] getSpans(int s, int e, Class<T> t) { return spans.get(s, e, t); }
    public int getSpanStart(Object o) { return spans.start(o); }
    public int getSpanEnd(Object o) { return spans.end(o); }
    public int getSpanFlags(Object o) { return spans.flags(o); }
    public int nextSpanTransition(int s, int l, Class t) { return spans.next(s, l, t); }
    public boolean equals(Object o) { return o instanceof CharSequence && toString().equals(o.toString()); }
    public int hashCode() { return toString().hashCode(); }
}
