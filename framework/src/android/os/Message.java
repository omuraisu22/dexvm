package android.os;

/** DexVM 版。Handler に送る知らせ */
public final class Message implements Parcelable {
    public int what, arg1, arg2;
    public Object obj;
    public Messenger replyTo;
    public int sendingUid = -1;
    long when;
    Bundle data;
    Handler target;
    Runnable callback;
    boolean async;
    public Message() {}
    public static Message obtain() { return new Message(); }
    public static Message obtain(Message o) {
        Message m = new Message();
        m.what = o.what; m.arg1 = o.arg1; m.arg2 = o.arg2; m.obj = o.obj; m.replyTo = o.replyTo; m.sendingUid = o.sendingUid;
        if (o.data != null) m.data = new Bundle(o.data);
        m.target = o.target; m.callback = o.callback;
        return m;
    }
    public static Message obtain(Handler h) { Message m = new Message(); m.target = h; return m; }
    public static Message obtain(Handler h, Runnable cb) { Message m = obtain(h); m.callback = cb; return m; }
    public static Message obtain(Handler h, int what) { Message m = obtain(h); m.what = what; return m; }
    public static Message obtain(Handler h, int what, Object obj) { Message m = obtain(h, what); m.obj = obj; return m; }
    public static Message obtain(Handler h, int what, int a1, int a2) { Message m = obtain(h, what); m.arg1 = a1; m.arg2 = a2; return m; }
    public static Message obtain(Handler h, int what, int a1, int a2, Object obj) { Message m = obtain(h, what, a1, a2); m.obj = obj; return m; }
    public void recycle() {}
    public void copyFrom(Message o) { what = o.what; arg1 = o.arg1; arg2 = o.arg2; obj = o.obj; replyTo = o.replyTo; sendingUid = o.sendingUid; data = o.data == null ? null : new Bundle(o.data); }
    public long getWhen() { return when; }
    public void setTarget(Handler h) { target = h; }
    public Handler getTarget() { return target; }
    public Runnable getCallback() { return callback; }
    public Bundle getData() { if (data == null) data = new Bundle(); return data; }
    public Bundle peekData() { return data; }
    public void setData(Bundle b) { data = b; }
    public void sendToTarget() { target.sendMessage(this); }
    public boolean isAsynchronous() { return async; }
    public void setAsynchronous(boolean b) { async = b; }
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) {}
    public String toString() { return "{ what=" + what + " target=" + target + " }"; }
    public static final Parcelable.Creator<Message> CREATOR = new Parcelable.Creator<Message>() {
        public Message createFromParcel(Parcel p) { return new Message(); }
        public Message[] newArray(int n) { return new Message[n]; }
    };
}
