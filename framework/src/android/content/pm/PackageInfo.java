package android.content.pm;

public class PackageInfo implements android.os.Parcelable {
    public String packageName, versionName, sharedUserId;
    public int versionCode, versionCodeMajor, baseRevisionCode;
    public long firstInstallTime, lastUpdateTime;
    public ApplicationInfo applicationInfo;
    public ActivityInfo[] activities, receivers;
    public ServiceInfo[] services;
    public ProviderInfo[] providers;
    public String[] requestedPermissions, splitNames;
    public int[] requestedPermissionsFlags;
    public Signature[] signatures;
    public SigningInfo signingInfo;
    public FeatureInfo[] reqFeatures;
    public PackageInfo() {}
    public long getLongVersionCode() { return ((long) versionCodeMajor << 32) | (versionCode & 0xffffffffL); }
    public void setLongVersionCode(long v) { versionCodeMajor = (int) (v >>> 32); versionCode = (int) v; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
