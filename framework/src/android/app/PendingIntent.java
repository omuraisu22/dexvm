package android.app;

import android.content.Context;
import android.content.Intent;
import android.os.Bundle;

/** あとで送る Intent。DexVM では送ると、その場で activity なら startActivity する */
public final class PendingIntent implements android.os.Parcelable {
    public static final int FLAG_ONE_SHOT = 0x40000000, FLAG_NO_CREATE = 0x20000000, FLAG_CANCEL_CURRENT = 0x10000000,
        FLAG_UPDATE_CURRENT = 0x08000000, FLAG_IMMUTABLE = 0x04000000, FLAG_MUTABLE = 0x02000000;
    private final Context ctx; private final Intent intent; private final int kind; private boolean canceled;
    private PendingIntent(Context c, Intent i, int k) { ctx = c; intent = i; kind = k; }
    public static PendingIntent getActivity(Context c, int code, Intent i, int f) { return new PendingIntent(c, i, 0); }
    public static PendingIntent getActivity(Context c, int code, Intent i, int f, Bundle o) { return new PendingIntent(c, i, 0); }
    public static PendingIntent getActivities(Context c, int code, Intent[] i, int f) { return new PendingIntent(c, i[i.length - 1], 0); }
    public static PendingIntent getBroadcast(Context c, int code, Intent i, int f) { return new PendingIntent(c, i, 1); }
    public static PendingIntent getService(Context c, int code, Intent i, int f) { return new PendingIntent(c, i, 2); }
    public static PendingIntent getForegroundService(Context c, int code, Intent i, int f) { return new PendingIntent(c, i, 2); }
    public void send() throws CanceledException { send(null); }
    public void send(Bundle b) throws CanceledException {
        if (canceled) throw new CanceledException("canceled");
        if (kind == 0) { Intent i = new Intent(intent); if (b != null) i.putExtras(b); ctx.startActivity(i); }
    }
    public void send(int code) throws CanceledException { send(); }
    public void cancel() { canceled = true; }
    public String getCreatorPackage() { return ctx.getPackageName(); }
    public boolean isActivity() { return kind == 0; }
    public boolean isBroadcast() { return kind == 1; }
    public boolean isService() { return kind == 2; }
    public boolean isImmutable() { return true; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static class CanceledException extends android.util.AndroidException {
        public CanceledException() {}
        public CanceledException(String m) { super(m); }
        public CanceledException(Exception e) { super(e); }
    }
}
