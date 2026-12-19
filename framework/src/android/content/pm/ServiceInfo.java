package android.content.pm;

public class ServiceInfo extends ComponentInfo implements android.os.Parcelable {
    public static final int FOREGROUND_SERVICE_TYPE_NONE = 0, FOREGROUND_SERVICE_TYPE_DATA_SYNC = 1, FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK = 2, FOREGROUND_SERVICE_TYPE_MANIFEST = -1;
    public String permission;
    public int flags;
    public ServiceInfo() {}
    public int getForegroundServiceType() { return 0; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
