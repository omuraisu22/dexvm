package android.text;
public class StaticLayout extends Layout {
    public StaticLayout(CharSequence s, TextPaint p, int w, Alignment a, float m, float add, boolean pad) { super(s, p, w, a, m, add); }
    public static final class Builder {
        private CharSequence t; private TextPaint p; private int w; private Alignment a = Alignment.ALIGN_NORMAL;
        private Builder() {}
        public static Builder obtain(CharSequence s, int st, int en, TextPaint p, int w) { Builder b = new Builder(); b.t = s.subSequence(st, en); b.p = p; b.w = w; return b; }
        public Builder setAlignment(Alignment a) { this.a = a; return this; }
        public Builder setTextDirection(TextDirectionHeuristic h) { return this; }
        public Builder setLineSpacing(float add, float mult) { return this; }
        public Builder setIncludePad(boolean b) { return this; }
        public Builder setUseLineSpacingFromFallbacks(boolean b) { return this; }
        public Builder setBreakStrategy(int s) { return this; }
        public Builder setHyphenationFrequency(int f) { return this; }
        public Builder setJustificationMode(int m) { return this; }
        public Builder setEllipsize(TextUtils.TruncateAt e) { return this; }
        public Builder setEllipsizedWidth(int w) { return this; }
        public Builder setMaxLines(int n) { return this; }
        public Builder setIndents(int[] l, int[] r) { return this; }
        public Builder setLineBreakConfig(android.graphics.text.LineBreakConfig c) { return this; }
        public StaticLayout build() { return new StaticLayout(t, p, w, a, 1, 0, true); }
    }
}
