package android.graphics.drawable;

/** DexVM 版。中身は Swift が SVG にした「画像の印」（AppCompat はクラスの名前で VectorDrawable かを確かめる） */
public class VectorDrawable extends Drawable {
    public VectorDrawable() {}
    public VectorDrawable(String code, float w, float h) { dexvmCode = code; dexvmW = w; dexvmH = h; }
}
