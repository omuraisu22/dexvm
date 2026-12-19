package android.graphics.drawable;

import android.graphics.Bitmap;

public class BitmapDrawable extends Drawable {
    private final Bitmap bitmap;
    public BitmapDrawable(Bitmap b) { bitmap = b; }
    public BitmapDrawable(android.content.res.Resources r, Bitmap b) { bitmap = b; }
    public final Bitmap getBitmap() { return bitmap; }
    @Override public String dexvmSpec() { return bitmap == null ? null : bitmap.dexvmSpec(); }
    @Override public int getIntrinsicWidth() { return bitmap == null ? -1 : bitmap.getWidth(); }
    @Override public int getIntrinsicHeight() { return bitmap == null ? -1 : bitmap.getHeight(); }
}
