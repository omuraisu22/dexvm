package android.widget;

/** ほかのアプリ（通知の場所など）に見せる画面。DexVM では覚えるだけ */
public class RemoteViews implements android.os.Parcelable {
    private final String pkg; private final int layout;
    public RemoteViews(String pkg, int layoutId) { this.pkg = pkg; this.layout = layoutId; }
    public String getPackage() { return pkg; }
    public int getLayoutId() { return layout; }
    public void setTextViewText(int id, CharSequence t) {}
    public void setImageViewResource(int id, int r) {}
    public void setImageViewBitmap(int id, android.graphics.Bitmap b) {}
    public void setViewVisibility(int id, int v) {}
    public void setOnClickPendingIntent(int id, android.app.PendingIntent p) {}
    public void setProgressBar(int id, int max, int p, boolean ind) {}
    public void setInt(int id, String m, int v) {}
    public void setTextColor(int id, int c) {}
    public void removeAllViews(int id) {}
    public void addView(int id, RemoteViews v) {}
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
