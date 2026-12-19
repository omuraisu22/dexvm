package android.content.pm;

public class ResolveInfo implements android.os.Parcelable {
    public ActivityInfo activityInfo; public ServiceInfo serviceInfo; public ProviderInfo providerInfo;
    public android.content.IntentFilter filter;
    public int priority, preferredOrder, match, specificIndex = -1, labelRes, icon;
    public boolean isDefault;
    public CharSequence nonLocalizedLabel;
    public String resolvePackageName;
    public ResolveInfo() {}
    ComponentInfo info() { return activityInfo != null ? activityInfo : serviceInfo != null ? serviceInfo : providerInfo; }
    public CharSequence loadLabel(PackageManager pm) { if (nonLocalizedLabel != null) return nonLocalizedLabel; ComponentInfo c = info(); return c == null ? "" : c.loadLabel(pm); }
    public android.graphics.drawable.Drawable loadIcon(PackageManager pm) { return null; }
    public int getIconResource() { return icon; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
