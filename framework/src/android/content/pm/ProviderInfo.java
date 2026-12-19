package android.content.pm;

public class ProviderInfo extends ComponentInfo implements android.os.Parcelable {
    public String authority, readPermission, writePermission;
    public boolean grantUriPermissions, multiprocess;
    public int initOrder, flags;
    public ProviderInfo() {}
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
