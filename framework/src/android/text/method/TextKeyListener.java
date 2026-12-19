package android.text.method;
public class TextKeyListener extends BaseKeyListener {
    public enum Capitalize { NONE, SENTENCES, WORDS, CHARACTERS }
    private final Capitalize cap;
    public TextKeyListener(Capitalize c, boolean auto) { cap = c; }
    public static TextKeyListener getInstance() { return new TextKeyListener(Capitalize.NONE, false); }
    public static TextKeyListener getInstance(boolean auto, Capitalize c) { return new TextKeyListener(c, auto); }
    public static void clear(android.text.Editable e) {}
    public int getInputType() { return 1; }
}
