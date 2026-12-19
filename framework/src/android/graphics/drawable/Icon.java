package android.graphics.drawable;

import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Bitmap;
import android.net.Uri;

/** 小さな絵の入れ物（通知・ショートカット用） */
public final class Icon implements android.os.Parcelable {
    public static final int TYPE_BITMAP = 1, TYPE_RESOURCE = 2, TYPE_DATA = 3, TYPE_URI = 4, TYPE_ADAPTIVE_BITMAP = 5, TYPE_URI_ADAPTIVE_BITMAP = 6;
    private final int type; private int res; private String pkg; private Bitmap bmp; private Uri uri;
    private Icon(int t) { type = t; }
    public static Icon createWithResource(Context c, int id) { Icon i = new Icon(TYPE_RESOURCE); i.res = id; i.pkg = c.getPackageName(); return i; }
    public static Icon createWithResource(String pkg, int id) { Icon i = new Icon(TYPE_RESOURCE); i.res = id; i.pkg = pkg; return i; }
    public static Icon createWithBitmap(Bitmap b) { Icon i = new Icon(TYPE_BITMAP); i.bmp = b; return i; }
    public static Icon createWithAdaptiveBitmap(Bitmap b) { Icon i = new Icon(TYPE_ADAPTIVE_BITMAP); i.bmp = b; return i; }
    public static Icon createWithData(byte[] d, int off, int len) { return new Icon(TYPE_DATA); }
    public static Icon createWithContentUri(String u) { Icon i = new Icon(TYPE_URI); i.uri = Uri.parse(u); return i; }
    public static Icon createWithContentUri(Uri u) { Icon i = new Icon(TYPE_URI); i.uri = u; return i; }
    public static Icon createWithAdaptiveBitmapContentUri(Uri u) { Icon i = new Icon(TYPE_URI_ADAPTIVE_BITMAP); i.uri = u; return i; }
    public int getType() { return type; }
    public int getResId() { return res; }
    public String getResPackage() { return pkg; }
    public Uri getUri() { return uri; }
    public Icon setTint(int c) { return this; }
    public Icon setTintList(ColorStateList l) { return this; }
    public Icon setTintMode(android.graphics.PorterDuff.Mode m) { return this; }
    public Drawable loadDrawable(Context c) {
        if (type == TYPE_RESOURCE) return c.getDrawable(res);
        if (bmp != null) return new BitmapDrawable(c.getResources(), bmp);
        return null;
    }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
