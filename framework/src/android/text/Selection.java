package android.text;
public final class Selection {
    public static final Object SELECTION_START = new NoCopySpan.Concrete(), SELECTION_END = new NoCopySpan.Concrete();
    public static int getSelectionStart(CharSequence t) { return t instanceof Spanned ? ((Spanned) t).getSpanStart(SELECTION_START) : -1; }
    public static int getSelectionEnd(CharSequence t) { return t instanceof Spanned ? ((Spanned) t).getSpanStart(SELECTION_END) : -1; }
    public static void setSelection(Spannable t, int s, int e) { t.setSpan(SELECTION_START, s, s, 0x111); t.setSpan(SELECTION_END, e, e, 0x22); }
    public static void setSelection(Spannable t, int i) { setSelection(t, i, i); }
    public static void selectAll(Spannable t) { setSelection(t, 0, t.length()); }
    public static void removeSelection(Spannable t) { t.removeSpan(SELECTION_START); t.removeSpan(SELECTION_END); }
    public static void extendSelection(Spannable t, int i) { t.setSpan(SELECTION_END, i, i, 0x22); }
}
