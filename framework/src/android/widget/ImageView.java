package android.widget;

/** 書き方合わせ用（実行時は Swift の ImageView）。ScaleType だけ使う */
public class ImageView extends android.view.View {
    public ImageView(android.content.Context c) { super(c); }
    public ImageView(android.content.Context c, android.util.AttributeSet a) { super(c, a); }
    // 以下は型合わせだけ（実行時は Swift の同じ名前のメソッド）
    public void setImageDrawable(android.graphics.drawable.Drawable d) {}
    public android.graphics.drawable.Drawable getDrawable() { return null; }
    public void setImageResource(int id) {}
    public enum ScaleType { MATRIX, FIT_XY, FIT_START, FIT_CENTER, FIT_END, CENTER, CENTER_CROP, CENTER_INSIDE }
}
