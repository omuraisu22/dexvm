package android.text.method;
public class PasswordTransformationMethod implements TransformationMethod {
    private static PasswordTransformationMethod inst;
    public static PasswordTransformationMethod getInstance() { if (inst == null) inst = new PasswordTransformationMethod(); return inst; }
    public CharSequence getTransformation(CharSequence s, android.view.View v) { char[] c = new char[s.length()]; java.util.Arrays.fill(c, '•'); return new String(c); }
    public void onFocusChanged(android.view.View v, CharSequence s, boolean f, int d, android.graphics.Rect p) {}
}
