package android.text.method;
public interface TransformationMethod {
    CharSequence getTransformation(CharSequence src, android.view.View v);
    void onFocusChanged(android.view.View v, CharSequence src, boolean focused, int dir, android.graphics.Rect prev);
}
