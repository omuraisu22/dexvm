package android.text.style;
public interface AlignmentSpan extends ParagraphStyle {
    android.text.Layout.Alignment getAlignment();
    class Standard implements AlignmentSpan {
        private final android.text.Layout.Alignment a;
        public Standard(android.text.Layout.Alignment a) { this.a = a; }
        public android.text.Layout.Alignment getAlignment() { return a; }
    }
}
