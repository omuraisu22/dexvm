package android.text;
public class DynamicLayout extends Layout {
    public DynamicLayout(CharSequence b, TextPaint p, int w, Alignment a, float m, float add, boolean pad) { super(b, p, w, a, m, add); }
    public static final class Builder {
        private CharSequence t; private TextPaint p; private int w;
        public static Builder obtain(CharSequence b, TextPaint p, int w) { Builder x = new Builder(); x.t = b; x.p = p; x.w = w; return x; }
        public Builder setAlignment(Alignment a) { return this; }
        public Builder setIncludePad(boolean b) { return this; }
        public Builder setLineSpacing(float a, float m) { return this; }
        public DynamicLayout build() { return new DynamicLayout(t, p, w, Alignment.ALIGN_NORMAL, 1, 0, true); }
    }
    static class ChangeWatcher implements TextWatcher, SpanWatcher {
        public void beforeTextChanged(CharSequence s, int a, int b, int c) {}
        public void onTextChanged(CharSequence s, int a, int b, int c) {}
        public void afterTextChanged(Editable s) {}
        public void onSpanAdded(Spannable t, Object w, int s, int e) {}
        public void onSpanRemoved(Spannable t, Object w, int s, int e) {}
        public void onSpanChanged(Spannable t, Object w, int a, int b, int c, int d) {}
    }
}
