package android.text.style;
public interface LeadingMarginSpan extends ParagraphStyle {
    int getLeadingMargin(boolean first);
    void drawLeadingMargin(android.graphics.Canvas c, android.graphics.Paint p, int x, int dir, int top, int baseline, int bottom, CharSequence t, int s, int e, boolean first, android.text.Layout l);
    class Standard implements LeadingMarginSpan {
        private final int f, r;
        public Standard(int f, int r) { this.f = f; this.r = r; }
        public Standard(int e) { this(e, e); }
        public int getLeadingMargin(boolean first) { return first ? f : r; }
        public void drawLeadingMargin(android.graphics.Canvas c, android.graphics.Paint p, int x, int dir, int top, int baseline, int bottom, CharSequence t, int s, int e, boolean first, android.text.Layout l) {}
    }
}
