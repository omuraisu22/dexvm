package android.content.pm;

public class FeatureInfo implements android.os.Parcelable {
    public String name; public int reqGlEsVersion, flags, version;
    public FeatureInfo() {}
    public String getGlEsVersion() { return ((reqGlEsVersion >> 16) & 0xffff) + "." + (reqGlEsVersion & 0xffff); }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
