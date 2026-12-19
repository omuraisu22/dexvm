package android.content.pm;

public class ApplicationInfo extends PackageItemInfo implements android.os.Parcelable {
    public static final int FLAG_SYSTEM = 1, FLAG_DEBUGGABLE = 2, FLAG_HAS_CODE = 4, FLAG_PERSISTENT = 8, FLAG_ALLOW_BACKUP = 0x8000,
        FLAG_LARGE_HEAP = 0x100000, FLAG_SUPPORTS_RTL = 0x400000, FLAG_INSTALLED = 0x800000, FLAG_EXTRACT_NATIVE_LIBS = 0x10000000;
    public int flags = FLAG_HAS_CODE | FLAG_INSTALLED | FLAG_SUPPORTS_RTL, theme, uid = 10123, targetSdkVersion = 34, minSdkVersion = 21, category = -1;
    public String processName, className, sourceDir, publicSourceDir, dataDir, nativeLibraryDir, taskAffinity, permission;
    public String[] splitSourceDirs, sharedLibraryFiles;
    public boolean enabled = true;
    public ApplicationInfo() {}
    public ApplicationInfo(ApplicationInfo o) { super(o); flags = o.flags; uid = o.uid; targetSdkVersion = o.targetSdkVersion; processName = o.processName; sourceDir = o.sourceDir; dataDir = o.dataDir; className = o.className; }
    public boolean isProfileableByShell() { return false; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
