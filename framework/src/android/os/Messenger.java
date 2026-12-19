package android.os;
/** DexVM 版（ほかのプロセスは無いので、同じアプリの Handler に送るだけ） */
public final class Messenger implements Parcelable {
    private final Handler h;
    public Messenger(Handler h) { this.h = h; }
    public Messenger(IBinder b) { h = null; }
    public void send(Message m) throws RemoteException { if (h != null) h.sendMessage(m); }
    public IBinder getBinder() { return new Binder(); }
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) {}
    public static final Parcelable.Creator<Messenger> CREATOR = new Parcelable.Creator<Messenger>() {
        public Messenger createFromParcel(Parcel p) { return new Messenger((Handler) null); }
        public Messenger[] newArray(int n) { return new Messenger[n]; }
    };
}
