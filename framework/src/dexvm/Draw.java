package dexvm;

import android.graphics.drawable.Drawable;

/** Swift が作る Drawable（画像の印を持つだけ） */
public final class Draw extends Drawable {
    public Draw(String code, float w, float h) { dexvmCode = code; dexvmW = w; dexvmH = h; }
}
