package android.os;
public class Binder implements IBinder {
    private IInterface owner; private String desc;
    public Binder() {}
    public Binder(String d) { desc = d; }
    public void attachInterface(IInterface o, String d) { owner = o; desc = d; }
    public IInterface queryLocalInterface(String d) { return d != null && d.equals(desc) ? owner : null; }
    public String getInterfaceDescriptor() { return desc; }
    public static int getCallingUid() { return Process.myUid(); }
    public static int getCallingPid() { return Process.myPid(); }
    public static long clearCallingIdentity() { return 0; }
    public static void restoreCallingIdentity(long t) {}
    protected boolean onTransact(int code, Parcel d, Parcel r, int f) { return false; }
}
