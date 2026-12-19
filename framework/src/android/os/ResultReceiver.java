package android.os;
public class ResultReceiver implements Parcelable {
    private final Handler h;
    public ResultReceiver(Handler h) { this.h = h; }
    public void send(final int code, final Bundle data) {
        if (h != null) h.post(new Runnable() { public void run() { onReceiveResult(code, data); } });
        else onReceiveResult(code, data);
    }
    protected void onReceiveResult(int code, Bundle data) {}
    public static final Creator<ResultReceiver> CREATOR = new Creator<ResultReceiver>() {
        public ResultReceiver createFromParcel(Parcel p) { return new ResultReceiver(null); }
        public ResultReceiver[] newArray(int n) { return new ResultReceiver[n]; }
    };
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) {}
}
