package android.content.pm;

import android.content.ComponentName;
import android.content.Intent;
import dexvm.Host;
import java.util.ArrayList;
import java.util.List;

/** DexVM 版。入っているアプリは自分 1 つだけ。答えはマニフェストから作る */
public class PackageManager {
    public static final int GET_ACTIVITIES = 1, GET_RECEIVERS = 2, GET_SERVICES = 4, GET_PROVIDERS = 8, GET_INSTRUMENTATION = 16,
        GET_SIGNATURES = 64, GET_META_DATA = 128, GET_PERMISSIONS = 4096, GET_SIGNING_CERTIFICATES = 0x8000000, MATCH_DEFAULT_ONLY = 0x10000,
        MATCH_ALL = 0x20000, MATCH_DISABLED_COMPONENTS = 0x200, GET_RESOLVED_FILTER = 64;
    public static final int PERMISSION_GRANTED = 0, PERMISSION_DENIED = -1;
    public static final int COMPONENT_ENABLED_STATE_DEFAULT = 0, COMPONENT_ENABLED_STATE_ENABLED = 1, COMPONENT_ENABLED_STATE_DISABLED = 2;
    public static final int DONT_KILL_APP = 1, SIGNATURE_MATCH = 0, CERT_INPUT_RAW_X509 = 0, CERT_INPUT_SHA256 = 1;
    public static final String FEATURE_TOUCHSCREEN = "android.hardware.touchscreen", FEATURE_WIFI = "android.hardware.wifi",
        FEATURE_LEANBACK = "android.software.leanback", FEATURE_TELEVISION = "android.hardware.type.television",
        FEATURE_WATCH = "android.hardware.type.watch", FEATURE_AUTOMOTIVE = "android.hardware.type.automotive",
        FEATURE_PICTURE_IN_PICTURE = "android.software.picture_in_picture", FEATURE_CAMERA = "android.hardware.camera",
        FEATURE_FAKETOUCH = "android.hardware.faketouch", FEATURE_WEBVIEW = "android.software.webview";
    private ApplicationInfo app;
    public PackageManager() {}

    public static class NameNotFoundException extends android.util.AndroidException {
        public NameNotFoundException() {}
        public NameNotFoundException(String m) { super(m); }
    }
    public static final class PackageInfoFlags {
        final long v; private PackageInfoFlags(long v) { this.v = v; }
        public static PackageInfoFlags of(long v) { return new PackageInfoFlags(v); }
        public long getValue() { return v; }
    }
    public static final class ApplicationInfoFlags {
        final long v; private ApplicationInfoFlags(long v) { this.v = v; }
        public static ApplicationInfoFlags of(long v) { return new ApplicationInfoFlags(v); }
        public long getValue() { return v; }
    }
    public static final class ResolveInfoFlags {
        final long v; private ResolveInfoFlags(long v) { this.v = v; }
        public static ResolveInfoFlags of(long v) { return new ResolveInfoFlags(v); }
        public long getValue() { return v; }
    }
    public static final class ComponentInfoFlags {
        final long v; private ComponentInfoFlags(long v) { this.v = v; }
        public static ComponentInfoFlags of(long v) { return new ComponentInfoFlags(v); }
        public long getValue() { return v; }
    }

    private static String me() { return Host.packageName(); }
    private static int num(String s, int d) { if (s == null) return d; try { return Integer.parseInt(s.trim()); } catch (NumberFormatException e) { return d; } }
    private void check(String pkg) throws NameNotFoundException { if (pkg == null || !(pkg.equals(me()) || pkg.equals("android"))) throw new NameNotFoundException(pkg); }
    private ApplicationInfo sys;

    public ApplicationInfo getApplicationInfo(String pkg, int flags) throws NameNotFoundException {
        check(pkg);
        if (pkg.equals("android") && !pkg.equals(me())) {
            // Android 本体（システムの部品・資源の持ち主）
            if (sys == null) { sys = new ApplicationInfo(); sys.packageName = sys.processName = "android"; sys.targetSdkVersion = 34; sys.minSdkVersion = 1;
                sys.flags = 1; sys.sourceDir = sys.publicSourceDir = "/system/framework/framework-res.apk"; sys.dataDir = "/data/system"; }
            return sys;
        }
        if (app == null) {
            ApplicationInfo a = new ApplicationInfo();
            a.packageName = me(); a.processName = me();
            a.className = Host.manifestAttr("application", null, "name");
            a.nonLocalizedLabel = Host.manifestAttr("application", null, "label");
            a.metaData = dexvm.Providers.meta("application", null);
            a.targetSdkVersion = num(Host.manifestAttr("uses-sdk", null, "targetSdkVersion"), 34);
            a.minSdkVersion = num(Host.manifestAttr("uses-sdk", null, "minSdkVersion"), 21);
            a.sourceDir = a.publicSourceDir = "/data/app/" + me() + "/base.apk";
            a.dataDir = "/data/user/0/" + me();
            a.nativeLibraryDir = "/data/app/" + me() + "/lib";
            app = a;
        }
        return app;
    }
    public ApplicationInfo getApplicationInfo(String pkg, ApplicationInfoFlags f) throws NameNotFoundException { return getApplicationInfo(pkg, (int) f.v); }
    public PackageInfo getPackageInfo(String pkg, int flags) throws NameNotFoundException {
        check(pkg);
        PackageInfo p = new PackageInfo();
        p.packageName = pkg;
        if (pkg.equals("android") && !pkg.equals(me())) {
            p.versionName = "14"; p.versionCode = 34; p.applicationInfo = getApplicationInfo(pkg, 0);
            p.requestedPermissions = new String[0]; p.requestedPermissionsFlags = new int[0];
            Signature[] sg = { new Signature("646578766d2d706c6174666f726d") };   // 仮の署名（"dexvm-platform"）
            p.signatures = sg; p.signingInfo = new SigningInfo(sg);
            return p;
        }
        p.versionName = Host.manifestAttr("manifest", null, "versionName");
        p.versionCode = num(Host.manifestAttr("manifest", null, "versionCode"), 1);
        p.applicationInfo = getApplicationInfo(pkg, 0);
        p.firstInstallTime = p.lastUpdateTime = 1700000000000L;
        p.requestedPermissions = new String[0]; p.requestedPermissionsFlags = new int[0];
        Signature[] sg = { new Signature("646578766d2d617070") };   // 仮の署名（"dexvm-app"）
        p.signatures = sg; p.signingInfo = new SigningInfo(sg);
        return p;
    }
    public PackageInfo getPackageInfo(String pkg, PackageInfoFlags f) throws NameNotFoundException { return getPackageInfo(pkg, (int) f.v); }
    private <T extends ComponentInfo> T fill(T c, String tag, ComponentName n) throws NameNotFoundException {
        if (n == null || !me().equals(n.getPackageName())) throw new NameNotFoundException(String.valueOf(n));
        c.name = n.getClassName(); c.packageName = me(); c.applicationInfo = getApplicationInfo(me(), 0);
        c.processName = me(); c.exported = "true".equals(Host.manifestAttr(tag, c.name, "exported"));
        String l = Host.manifestAttr(tag, c.name, "label"); if (l != null) c.nonLocalizedLabel = l;
        c.metaData = dexvm.Providers.meta(tag, c.name);
        return c;
    }
    public ActivityInfo getActivityInfo(ComponentName n, int flags) throws NameNotFoundException {
        ActivityInfo a = fill(new ActivityInfo(), "activity", n);
        a.parentActivityName = Host.manifestAttr("activity", a.name, "parentActivityName");
        if (a.parentActivityName != null && a.parentActivityName.startsWith(".")) a.parentActivityName = me() + a.parentActivityName;
        a.launchMode = num(Host.manifestAttr("activity", a.name, "launchMode"), 0);
        return a;
    }
    public ActivityInfo getActivityInfo(ComponentName n, ComponentInfoFlags f) throws NameNotFoundException { return getActivityInfo(n, (int) f.v); }
    public ServiceInfo getServiceInfo(ComponentName n, int flags) throws NameNotFoundException { return fill(new ServiceInfo(), "service", n); }
    public ProviderInfo getProviderInfo(ComponentName n, int flags) throws NameNotFoundException {
        ProviderInfo p = fill(new ProviderInfo(), "provider", n);
        p.authority = Host.manifestAttr("provider", p.name, "authorities");
        p.grantUriPermissions = "true".equals(Host.manifestAttr("provider", p.name, "grantUriPermissions"));
        return p;
    }
    public ActivityInfo getReceiverInfo(ComponentName n, int flags) throws NameNotFoundException { return fill(new ActivityInfo(), "receiver", n); }
    public ProviderInfo resolveContentProvider(String authority, int flags) { return null; }
    public String[] getPackagesForUid(int uid) { return new String[] { me() }; }
    public String getNameForUid(int uid) { return me(); }
    public int checkPermission(String perm, String pkg) { return PERMISSION_GRANTED; }
    public boolean hasSystemFeature(String f) { return FEATURE_TOUCHSCREEN.equals(f) || FEATURE_WIFI.equals(f) || FEATURE_FAKETOUCH.equals(f); }
    public boolean hasSystemFeature(String f, int v) { return hasSystemFeature(f); }
    public FeatureInfo[] getSystemAvailableFeatures() {
        String[] n = { FEATURE_TOUCHSCREEN, FEATURE_WIFI, FEATURE_FAKETOUCH };
        FeatureInfo[] r = new FeatureInfo[n.length + 1];
        for (int i = 0; i < n.length; i++) { r[i] = new FeatureInfo(); r[i].name = n[i]; }
        r[n.length] = new FeatureInfo(); r[n.length].reqGlEsVersion = 0x30000;
        return r;
    }
    public boolean hasSigningCertificate(String pkg, byte[] cert, int type) { return false; }
    public boolean hasSigningCertificate(int uid, byte[] cert, int type) { return false; }
    public int getComponentEnabledSetting(ComponentName n) { return COMPONENT_ENABLED_STATE_DEFAULT; }
    public void setComponentEnabledSetting(ComponentName n, int state, int flags) {}
    public int getApplicationEnabledSetting(String pkg) { return COMPONENT_ENABLED_STATE_DEFAULT; }
    public Intent getLaunchIntentForPackage(String pkg) { return null; }
    public Intent getLeanbackLaunchIntentForPackage(String pkg) { return null; }
    public List<ResolveInfo> queryIntentActivities(Intent i, int flags) { return new ArrayList<>(); }
    public List<ResolveInfo> queryIntentActivities(Intent i, ResolveInfoFlags f) { return new ArrayList<>(); }
    public List<ResolveInfo> queryIntentActivityOptions(ComponentName c, Intent[] s, Intent i, int flags) { return new ArrayList<>(); }
    public List<ResolveInfo> queryIntentServices(Intent i, int flags) { return new ArrayList<>(); }
    public List<ResolveInfo> queryBroadcastReceivers(Intent i, int flags) { return new ArrayList<>(); }
    public List<ResolveInfo> queryIntentContentProviders(Intent i, int flags) { return new ArrayList<>(); }
    public ResolveInfo resolveActivity(Intent i, int flags) { return null; }
    public ResolveInfo resolveService(Intent i, int flags) { return null; }
    public List<PackageInfo> getInstalledPackages(int flags) { List<PackageInfo> l = new ArrayList<>(); try { l.add(getPackageInfo(me(), flags)); } catch (NameNotFoundException e) {} return l; }
    public List<ApplicationInfo> getInstalledApplications(int flags) { List<ApplicationInfo> l = new ArrayList<>(); try { l.add(getApplicationInfo(me(), flags)); } catch (NameNotFoundException e) {} return l; }
    public CharSequence getApplicationLabel(ApplicationInfo a) { return a.loadLabel(this); }
    public android.graphics.drawable.Drawable getApplicationIcon(String pkg) throws NameNotFoundException { check(pkg); return null; }
    public android.graphics.drawable.Drawable getApplicationIcon(ApplicationInfo a) { return null; }
    public android.graphics.drawable.Drawable getDefaultActivityIcon() { return null; }
    // 資源は 1 つにまとめてある（Android 本体の名前を引くと 0 が返る）
    public android.content.res.Resources getResourcesForApplication(String pkg) throws NameNotFoundException { check(pkg); return dexvm.Styles.resources(); }
    public android.content.res.Resources getResourcesForApplication(ApplicationInfo a) throws NameNotFoundException { return getResourcesForApplication(a.packageName); }
    public String getInstallerPackageName(String pkg) { return null; }
    public boolean isInstantApp() { return false; }
    public boolean canRequestPackageInstalls() { return false; }
}
