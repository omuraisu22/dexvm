package android.text.method;
public class QwertyKeyListener extends BaseKeyListener {
    public QwertyKeyListener(TextKeyListener.Capitalize c, boolean auto) {}
    public static QwertyKeyListener getInstance(boolean auto, TextKeyListener.Capitalize c) { return new QwertyKeyListener(c, auto); }
    public static QwertyKeyListener getInstanceForFullKeyboard() { return new QwertyKeyListener(TextKeyListener.Capitalize.NONE, false); }
    public int getInputType() { return 1; }
}
