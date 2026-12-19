package dexvm.sys;

import android.content.ComponentName;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.pm.ApplicationInfo;
import android.content.pm.FeatureInfo;
import android.content.pm.IPackageManager;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.PackageParser;
import android.content.pm.ParceledListSlice;
import android.content.pm.ProviderInfo;
import android.content.pm.ResolveInfo;
import android.content.pm.ServiceInfo;
import android.content.pm.pkg.FrameworkPackageUserState;
import java.util.ArrayList;
import java.util.List;

/**
 * 本物の PackageManagerService の代わり。入っているアプリは 1 つだけ（動かしているアプリ）。
 * マニフェストは本物の PackageParser で読む。
 */
public abstract class PackageManagerService extends PackageManagerServiceDefaults {
    private static final int USER = 0;

    private static FrameworkPackageUserState state() { return FrameworkPackageUserState.DEFAULT; }
    private static boolean isMe(String pkg) { return pkg != null && pkg.equals(Sys.app("package")); }
    private static PackageParser.Package pkg() { return Apps.pkg(); }

    @Override public String[] getPackagesForUid(int uid) {
        return uid == android.os.Process.myUid() ? new String[] { Sys.app("package") } : null;
    }
    @Override public String getNameForUid(int uid) { return uid == android.os.Process.myUid() ? Sys.app("package") : null; }
    @Override public int getPackageUid(String pkg, long flags, int userId) { return isMe(pkg) ? android.os.Process.myUid() : "android".equals(pkg) ? android.os.Process.SYSTEM_UID : -1; }
    @Override public boolean isPackageAvailable(String pkg, int userId) { return isMe(pkg) || "android".equals(pkg); }

    /** システムそのもの（パッケージ名 "android"）。アプリが版や署名を尋ねることがあるので、それらしく答える */
    private static ApplicationInfo sysApp;
    private static ApplicationInfo systemApp() {
        if (sysApp != null) return sysApp;
        ApplicationInfo ai = new ApplicationInfo();
        ai.packageName = "android";
        ai.processName = "system";
        ai.uid = android.os.Process.SYSTEM_UID;
        ai.flags = ApplicationInfo.FLAG_SYSTEM | ApplicationInfo.FLAG_PERSISTENT | ApplicationInfo.FLAG_INSTALLED | ApplicationInfo.FLAG_HAS_CODE;
        ai.enabled = true;
        ai.targetSdkVersion = android.os.Build.VERSION.SDK_INT;
        ai.minSdkVersion = android.os.Build.VERSION.SDK_INT;
        ai.sourceDir = ai.publicSourceDir = "/system/framework/framework-res.apk";
        ai.dataDir = "/data/system";
        ai.nativeLibraryDir = "/system/lib64";
        sysApp = ai;
        return ai;
    }
    private static PackageInfo systemPackage(long flags) {
        PackageInfo pi = new PackageInfo();
        pi.packageName = "android";
        pi.versionName = android.os.Build.VERSION.RELEASE;
        pi.setLongVersionCode(android.os.Build.VERSION.SDK_INT);
        pi.sharedUserId = "android.uid.system";
        pi.applicationInfo = systemApp();
        pi.firstInstallTime = pi.lastUpdateTime = 1230768000000L;
        Signing.fill(pi, Signing.SYSTEM, flags);
        return pi;
    }
    @Override public int getTargetSdkVersion(String pkg) { return isMe(pkg) ? Apps.applicationInfo().targetSdkVersion : -1; }

    @Override public ApplicationInfo getApplicationInfo(String pkg, long flags, int userId) {
        return isMe(pkg) ? Apps.applicationInfo() : "android".equals(pkg) ? systemApp() : null;
    }
    @Override public PackageInfo getPackageInfo(String pkg, long flags, int userId) {
        if ("android".equals(pkg)) return systemPackage(flags);
        if (!isMe(pkg)) return null;
        PackageInfo pi = PackageParser.generatePackageInfo(pkg(), null, (int) flags);
        if (pi == null) return null;
        pi.applicationInfo = Apps.applicationInfo();
        Signing.fill(pi, Sys.app("apk"), flags);
        // 許可の「持っている」印: checkPermission と同じ答えにする（普通のアプリに持てない許可だけ持っていない）
        if (pi.requestedPermissions != null && pi.requestedPermissionsFlags != null)
            for (int i = 0; i < pi.requestedPermissions.length && i < pi.requestedPermissionsFlags.length; i++)
                if (Unheld.held(pi.requestedPermissions[i], android.os.Process.myUid())) pi.requestedPermissionsFlags[i] |= PackageInfo.REQUESTED_PERMISSION_GRANTED;
                else pi.requestedPermissionsFlags[i] &= ~PackageInfo.REQUESTED_PERMISSION_GRANTED;
        // generatePackageInfo が部品の一覧を空のままにすることがあるので自分で埋める
        int f = (int) flags;
        if ((f & PackageManager.GET_ACTIVITIES) != 0 && pi.activities == null) {
            ArrayList<ActivityInfo> l = new ArrayList<>();
            for (PackageParser.Activity a : pkg().activities) { ActivityInfo x = fixApp(PackageParser.generateActivityInfo(a, f, state(), USER)); if (x != null) l.add(x); }
            pi.activities = l.toArray(new ActivityInfo[0]);
        }
        if ((f & PackageManager.GET_RECEIVERS) != 0 && pi.receivers == null) {
            ArrayList<ActivityInfo> l = new ArrayList<>();
            for (PackageParser.Activity a : pkg().receivers) { ActivityInfo x = fixApp(PackageParser.generateActivityInfo(a, f, state(), USER)); if (x != null) l.add(x); }
            pi.receivers = l.toArray(new ActivityInfo[0]);
        }
        if ((f & PackageManager.GET_SERVICES) != 0 && pi.services == null) {
            ArrayList<ServiceInfo> l = new ArrayList<>();
            for (PackageParser.Service a : pkg().services) { ServiceInfo x = PackageParser.generateServiceInfo(a, f, state(), USER); if (x != null) { x.applicationInfo = Apps.applicationInfo(); l.add(x); } }
            pi.services = l.toArray(new ServiceInfo[0]);
        }
        if ((f & PackageManager.GET_PROVIDERS) != 0 && pi.providers == null) {
            ArrayList<ProviderInfo> l = new ArrayList<>();
            for (PackageParser.Provider a : pkg().providers) { ProviderInfo x = provider(a, flags); if (x != null) l.add(x); }
            pi.providers = l.toArray(new ProviderInfo[0]);
        }
        return pi;
    }
    @Override public android.content.pm.PackageInfoList getInstalledPackages(long flags, int userId) {
        ArrayList<PackageInfo> l = new ArrayList<>();
        PackageInfo pi = getPackageInfo(Sys.app("package"), flags, userId);
        if (pi != null) l.add(pi);
        return new android.content.pm.PackageInfoList(l);
    }
    @Override public ParceledListSlice getInstalledApplications(long flags, int userId) {
        ArrayList<ApplicationInfo> l = new ArrayList<>();
        l.add(Apps.applicationInfo());
        return new ParceledListSlice<>(l);
    }
    @Override public ParceledListSlice queryIntentServices(Intent intent, String type, long flags, int userId) {
        ArrayList<ResolveInfo> out = new ArrayList<>();
        ComponentName c = intent.getComponent();
        for (PackageParser.Service s : pkg().services) {
            boolean match = false;
            if (c != null) match = isMe(c.getPackageName()) && s.className.equals(c.getClassName());
            else if (intent.getPackage() == null || isMe(intent.getPackage())) {
                for (PackageParser.ServiceIntentInfo f : s.intents)
                    if (f.match(intent.getAction(), type, intent.getScheme(), intent.getData(), intent.getCategories(), "dexvm") >= 0) { match = true; break; }
            }
            if (!match) continue;
            ServiceInfo si = PackageParser.generateServiceInfo(s, (int) flags, state(), USER);
            if (si == null) continue;
            si.applicationInfo = Apps.applicationInfo();
            ResolveInfo ri = new ResolveInfo();
            ri.serviceInfo = si;
            ri.match = IntentFilterMatch.EXACT;
            out.add(ri);
        }
        return new ParceledListSlice<>(out);
    }
    /** Intent に合う ContentProvider（このアプリの中だけ） */
    @Override public ParceledListSlice queryIntentContentProviders(Intent intent, String type, long flags, int userId) {
        ArrayList<ResolveInfo> out = new ArrayList<>();
        ComponentName c = intent.getComponent();
        for (PackageParser.Provider p : pkg().providers) {
            boolean match = false;
            if (c != null) match = isMe(c.getPackageName()) && p.className.equals(c.getClassName());
            else if (intent.getPackage() == null || isMe(intent.getPackage())) {
                for (PackageParser.ProviderIntentInfo f : p.intents)
                    if (f.match(intent.getAction(), type, intent.getScheme(), intent.getData(), intent.getCategories(), "dexvm") >= 0) { match = true; break; }
            }
            if (!match) continue;
            ProviderInfo pi = provider(p, flags);
            if (pi == null) continue;
            ResolveInfo ri = new ResolveInfo();
            ri.providerInfo = pi;
            ri.match = IntentFilterMatch.EXACT;
            out.add(ri);
        }
        return new ParceledListSlice<>(out);
    }
    @Override public ParceledListSlice queryIntentReceivers(Intent intent, String type, long flags, int userId) {
        ArrayList<ResolveInfo> out = new ArrayList<>();
        ComponentName c = intent.getComponent();
        for (PackageParser.Activity a : pkg().receivers) {
            boolean match = false;
            if (c != null) match = isMe(c.getPackageName()) && a.className.equals(c.getClassName());
            else if (intent.getPackage() == null || isMe(intent.getPackage())) {
                for (PackageParser.ActivityIntentInfo f : a.intents)
                    if (f.match(intent.getAction(), type, intent.getScheme(), intent.getData(), intent.getCategories(), "dexvm") >= 0) { match = true; break; }
            }
            if (!match) continue;
            ResolveInfo ri = new ResolveInfo();
            ri.activityInfo = fixApp(PackageParser.generateActivityInfo(a, (int) flags, state(), USER));
            ri.match = IntentFilterMatch.EXACT;
            out.add(ri);
        }
        return new ParceledListSlice<>(out);
    }
    @Override public ResolveInfo resolveService(Intent intent, String type, long flags, int userId) {
        java.util.List l = queryIntentServices(intent, type, flags, userId).getList();
        return l.isEmpty() ? null : (ResolveInfo) l.get(0);
    }
    @Override public String getSdkSandboxPackageName() { return "com.android.sdksandbox"; }
    @Override public ActivityInfo getActivityInfo(ComponentName c, long flags, int userId) {
        if (c == null || !isMe(c.getPackageName())) return null;
        for (PackageParser.Activity a : pkg().activities) {
            if (a.className.equals(c.getClassName())) return fixApp(PackageParser.generateActivityInfo(a, (int) flags, state(), USER));
        }
        return null;
    }
    @Override public ActivityInfo getReceiverInfo(ComponentName c, long flags, int userId) {
        if (c == null || !isMe(c.getPackageName())) return null;
        for (PackageParser.Activity a : pkg().receivers) {
            if (a.className.equals(c.getClassName())) return fixApp(PackageParser.generateActivityInfo(a, (int) flags, state(), USER));
        }
        return null;
    }
    @Override public ServiceInfo getServiceInfo(ComponentName c, long flags, int userId) {
        if (c == null || !isMe(c.getPackageName())) return null;
        for (PackageParser.Service s : pkg().services) {
            if (s.className.equals(c.getClassName())) {
                ServiceInfo si = PackageParser.generateServiceInfo(s, (int) flags, state(), USER);
                if (si != null) si.applicationInfo = Apps.applicationInfo();
                return si;
            }
        }
        return null;
    }
    @Override public ProviderInfo getProviderInfo(ComponentName c, long flags, int userId) {
        if (c == null || !isMe(c.getPackageName())) return null;
        for (PackageParser.Provider p : pkg().providers) {
            if (p.className.equals(c.getClassName())) return provider(p, flags);
        }
        return null;
    }
    @Override public ProviderInfo resolveContentProvider(String authority, long flags, int userId) {
        for (PackageParser.Provider p : pkg().providers) {
            if (p.info.authority == null) continue;
            for (String a : p.info.authority.split(";")) if (a.equals(authority)) return provider(p, flags);
        }
        return null;
    }
    @Override public ParceledListSlice queryContentProviders(String processName, int uid, long flags, String metaDataKey) {
        ArrayList<ProviderInfo> out = new ArrayList<>();
        for (PackageParser.Provider p : pkg().providers) out.add(provider(p, flags));
        return new ParceledListSlice<>(out);
    }
    private static ProviderInfo provider(PackageParser.Provider p, long flags) {
        ProviderInfo pi = PackageParser.generateProviderInfo(p, (int) flags, state(), USER);
        if (pi != null) pi.applicationInfo = Apps.applicationInfo();
        return pi;
    }
    private static ActivityInfo fixApp(ActivityInfo ai) {
        if (ai != null) ai.applicationInfo = Apps.applicationInfo();
        return ai;
    }

    /** Intent に合う Activity（このアプリの中だけ） */
    private static List<ResolveInfo> activitiesFor(Intent intent, String type, long flags) {
        ArrayList<ResolveInfo> out = new ArrayList<>();
        ComponentName c = intent.getComponent();
        for (PackageParser.Activity a : pkg().activities) {
            boolean match;
            int m = 0;
            if (c != null) {
                match = isMe(c.getPackageName()) && a.className.equals(c.getClassName());
            } else {
                match = false;
                for (PackageParser.ActivityIntentInfo f : a.intents) {
                    m = f.match(intent.getAction(), type, intent.getScheme(), intent.getData(), intent.getCategories(), "dexvm");
                    if (m >= 0) { match = true; break; }
                }
            }
            if (!match) continue;
            ResolveInfo ri = new ResolveInfo();
            ri.activityInfo = fixApp(PackageParser.generateActivityInfo(a, (int) flags, state(), USER));
            ri.match = m > 0 ? m : IntentFilterMatch.EXACT;
            out.add(ri);
        }
        return out;
    }
    private static final class IntentFilterMatch { static final int EXACT = 0x00108000; }

    @Override public ResolveInfo resolveIntent(Intent intent, String type, long flags, int userId) {
        List<ResolveInfo> l = activitiesWithPicker(intent, type, flags);
        return l.isEmpty() ? null : l.get(0);
    }
    @Override public ParceledListSlice queryIntentActivities(Intent intent, String type, long flags, int userId) {
        return new ParceledListSlice<>(activitiesWithPicker(intent, type, flags));
    }
    /** アプリの Activity ＋「ファイル」アプリ（DocPicker。画面は無いが、保存先などを選んだことにして返す）。開く前に受け手があるか確かめるアプリのため */
    private static List<ResolveInfo> activitiesWithPicker(Intent intent, String type, long flags) {
        List<ResolveInfo> l = activitiesFor(intent, type, flags);
        if (l.isEmpty() && DocPicker.handles(intent)) {
            ResolveInfo ri = new ResolveInfo();
            ActivityInfo ai = new ActivityInfo();
            ai.packageName = "com.android.documentsui"; ai.name = "com.android.documentsui.picker.PickActivity"; ai.exported = true;
            ai.applicationInfo = new ApplicationInfo(); ai.applicationInfo.packageName = ai.packageName; ai.applicationInfo.enabled = true;
            ai.nonLocalizedLabel = "ファイル"; ai.applicationInfo.nonLocalizedLabel = "ファイル";
            ri.activityInfo = ai; ri.match = IntentFilterMatch.EXACT; ri.nonLocalizedLabel = "ファイル";
            l.add(ri);
        }
        return l;
    }

    @Override public boolean hasSystemFeature(String name, int version) { return Features.has(name); }
    @Override public ParceledListSlice getSystemAvailableFeatures() { return new ParceledListSlice<>(Features.list()); }

    // 権限はぜんぶ許す（本物の画面で聞く仕組みはまだ無い）
    @Override public int checkPermission(String perm, String pkg, int userId) { return isMe(pkg) ? Unheld.check(perm, android.os.Process.myUid()) : PackageManager.PERMISSION_GRANTED; }
    @Override public int checkUidPermission(String perm, int uid) { return Unheld.check(perm, uid); }
    @Override public boolean isSafeMode() { return false; }
    @Override public boolean isInstantApp(String pkg, int userId) { return false; }
    @Override public String getInstallerPackageName(String pkg) { return null; }
    @Override public String getPermissionControllerPackageName() { return "com.android.permissioncontroller"; }
    // 署名の証明書を持っているか（type 0 = 証明書そのもの、1 = SHA-256）
    @Override public boolean hasSigningCertificate(String pkg, byte[] cert, int type) {
        String apk = "android".equals(pkg) ? Signing.SYSTEM : isMe(pkg) ? Sys.app("apk") : null;
        return apk != null && Signing.has(apk, cert, type);
    }
    @Override public boolean hasUidSigningCertificate(int uid, byte[] cert, int type) {
        String apk = uid == android.os.Process.myUid() ? Sys.app("apk") : uid == 1000 ? Signing.SYSTEM : null;
        return apk != null && Signing.has(apk, cert, type);
    }
    @Override public boolean activitySupportsIntentAsUser(ComponentName c, Intent intent, String type, int userId) {
        if (c == null || intent == null) return false;
        Intent i = new Intent(intent);
        i.setComponent(null);
        ParceledListSlice l = queryIntentActivities(i, type, 0, userId);
        if (l == null) return false;
        for (Object o : l.getList()) {
            ResolveInfo r = (ResolveInfo) o;
            if (r.activityInfo != null && c.getPackageName().equals(r.activityInfo.packageName)
                    && c.getClassName().equals(r.activityInfo.name)) return true;
        }
        return false;
    }

    // --- step50 ---
    private static String apkOf(String pkg) { return "android".equals(pkg) ? Signing.SYSTEM : isMe(pkg) ? Sys.app("apk") : null; }
    @Override public int checkSignatures(String pkg1, String pkg2, int userId) {
        if (apkOf(pkg1) == null || apkOf(pkg2) == null) return PackageManager.SIGNATURE_UNKNOWN_PACKAGE;
        return (isMe(pkg1) == isMe(pkg2)) ? PackageManager.SIGNATURE_MATCH : PackageManager.SIGNATURE_NO_MATCH;
    }
    @Override public int checkUidSignatures(int uid1, int uid2) {
        boolean k1 = uid1 == android.os.Process.myUid() || uid1 == 1000, k2 = uid2 == android.os.Process.myUid() || uid2 == 1000;
        if (!k1 || !k2) return PackageManager.SIGNATURE_UNKNOWN_PACKAGE;
        return uid1 == uid2 ? PackageManager.SIGNATURE_MATCH : PackageManager.SIGNATURE_NO_MATCH;
    }
    @Override public String[] getNamesForUids(int[] uids) {
        String[] r = new String[uids == null ? 0 : uids.length];
        for (int i = 0; i < r.length; i++) r[i] = getNameForUid(uids[i]);
        return r;
    }
    @Override public java.util.List<String> getAllPackages() { java.util.ArrayList<String> l = new java.util.ArrayList<>(); l.add(Sys.app("package")); l.add("android"); return l; }
    @Override public android.content.pm.InstallSourceInfo getInstallSourceInfo(String pkg, int userId) {
        return apkOf(pkg) == null ? null : new android.content.pm.InstallSourceInfo(null, null, null, null);
    }
    @Override public int getInstallReason(String pkg, int userId) { return PackageManager.INSTALL_REASON_UNKNOWN; }
    @Override public int getInstallLocation() { return 0; /* INSTALL_LOCATION_AUTO */ }
    @Override public boolean isFirstBoot() { return false; }
    @Override public boolean isDeviceUpgrading() { return false; }
    @Override public boolean isStorageLow() { return false; }
    @Override public boolean isPackageSuspendedForUser(String pkg, int userId) { return false; }
    @Override public boolean isPackageStoppedForUser(String pkg, int userId) { return false; }
    @Override public boolean isPackageQuarantinedForUser(String pkg, int userId) { return false; }
    @Override public boolean isProtectedBroadcast(String actionName) { return false; }
    @Override public boolean isUidPrivileged(int uid) { return uid == 1000; }
    @Override public boolean canRequestPackageInstalls(String pkg, int userId) { return false; }
    @Override public boolean getApplicationHiddenSettingAsUser(String pkg, int userId) { return false; }
    @Override public boolean getBlockUninstallForUser(String pkg, int userId) { return false; }
    @Override public int getFlagsForUid(int uid) { return uid == android.os.Process.myUid() ? Apps.applicationInfo().flags : uid == 1000 ? ApplicationInfo.FLAG_SYSTEM : 0; }
    @Override public int getPrivateFlagsForUid(int uid) { return uid == android.os.Process.myUid() ? Apps.applicationInfo().privateFlags : 0; }
    @Override public int getUidForSharedUser(String sharedUserName) { return "android.uid.system".equals(sharedUserName) ? 1000 : -1; }
    @Override public boolean isPackageDeviceAdminOnAnyUser(String pkg) { return false; }
    @Override public boolean isAutoRevokeWhitelisted(String pkg) { return false; }
    @Override public int getMoveStatus(int moveId) { return PackageManager.MOVE_FAILED_INTERNAL_ERROR; }
    @Override public String getSetupWizardPackageName() { return null; }
    @Override public String getSplashScreenTheme(String pkg, int userId) { return null; }
    @Override public int getRuntimePermissionsVersion(int userId) { return 1; }
    @Override public int getIntentVerificationStatus(String pkg, int userId) { return PackageManager.INTENT_FILTER_DOMAIN_VERIFICATION_STATUS_UNDEFINED; }
    @Override public boolean isAppArchivable(String pkg, android.os.UserHandle user) { return false; }
    @Override public boolean isPageSizeCompatEnabled(String pkg) { return false; }
    @Override public int getUserMinAspectRatio(String pkg, int userId) { return 0; }
    // step51: よく使うもの
    @Override public String[] canonicalToCurrentPackageNames(String[] names) { return names == null ? null : names.clone(); }
    @Override public String[] currentToCanonicalPackageNames(String[] names) { return names == null ? null : names.clone(); }
    @Override public boolean[] canPackageQuery(String src, String[] targets, int userId) {
        boolean[] r = new boolean[targets == null ? 0 : targets.length];
        for (int i = 0; i < r.length; i++) r[i] = isMe(targets[i]) || "android".equals(targets[i]);
        return r;
    }
    @Override public String[] getSystemSharedLibraryNames() { return new String[] { "android.test.base", "android.test.mock", "android.test.runner", "org.apache.http.legacy" }; }
    @Override public int[] getPackageGids(String pkg, long flags, int userId) { return isMe(pkg) ? new int[] { 3003 } : null; }
    @Override public ComponentName getHomeActivities(List<ResolveInfo> out) { return null; }
    @Override public android.content.pm.PermissionGroupInfo getPermissionGroupInfo(String name, int flags) { return null; }
    @Override public void notifyPackageUse(String pkg, int reason) { }
    @Override public void notifyDexLoad(String loadingPkg, java.util.Map<String, String> classLoaderContextMap, String loaderIsa) { }
    @Override public boolean isPackageStateProtected(String pkg, int userId) { return false; }
    @Override public CharSequence getHarmfulAppWarning(String pkg, int userId) { return null; }
    @Override public boolean hasSystemUidErrors() { return false; }

    // --- step53 ---
    // 部品（Activity・Receiver など）を使う・使わないの設定を覚える（アプリが自分で切り替えて読み返す）
    private static final java.util.HashMap<ComponentName, Integer> compState = new java.util.HashMap<>();
    private static final java.util.HashMap<String, Integer> appState = new java.util.HashMap<>();
    @Override public void setComponentEnabledSetting(ComponentName c, int newState, int flags, int userId, String callingPackage) {
        if (c == null) throw new IllegalArgumentException("ComponentName が null です");
        synchronized (compState) { if (newState == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT) compState.remove(c); else compState.put(c, newState); }
    }
    @Override public void setComponentEnabledSettings(List<PackageManager.ComponentEnabledSetting> settings, int userId, String callingPackage) {
        if (settings == null) return;
        for (PackageManager.ComponentEnabledSetting e : settings) {
            if (e.isComponent()) setComponentEnabledSetting(e.getComponentName(), e.getEnabledState(), e.getEnabledFlags(), userId, callingPackage);
            else setApplicationEnabledSetting(e.getPackageName(), e.getEnabledState(), e.getEnabledFlags(), userId, callingPackage);
        }
    }
    @Override public int getComponentEnabledSetting(ComponentName c, int userId) {
        synchronized (compState) { Integer v = compState.get(c); return v == null ? PackageManager.COMPONENT_ENABLED_STATE_DEFAULT : v; }
    }
    @Override public void setApplicationEnabledSetting(String pkg, int newState, int flags, int userId, String callingPackage) {
        synchronized (compState) { if (newState == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT) appState.remove(pkg); else appState.put(pkg, newState); }
    }
    @Override public int getApplicationEnabledSetting(String pkg, int userId) {
        synchronized (compState) { Integer v = appState.get(pkg); return v == null ? PackageManager.COMPONENT_ENABLED_STATE_DEFAULT : v; }
    }
    // 版を指定した getPackageInfo（入っているのは今の版だけなので、版が合う時か「どの版でも」の時に答える）
    @Override public PackageInfo getPackageInfoVersioned(android.content.pm.VersionedPackage vp, long flags, int userId) {
        if (vp == null) return null;
        PackageInfo pi = getPackageInfo(vp.getPackageName(), flags, userId);
        if (pi == null) return null;
        long want = vp.getLongVersionCode();
        return want == PackageManager.VERSION_CODE_HIGHEST || want == pi.getLongVersionCode() ? pi : null;
    }
    // 選んだ Intent の順に、受けられる Activity を並べる（specifics が先、そのあと intent）
    @Override public ParceledListSlice queryIntentActivityOptions(ComponentName caller, Intent[] specifics, String[] specificTypes, Intent intent, String resolvedType, long flags, int userId) {
        ArrayList<ResolveInfo> out = new ArrayList<>();
        java.util.HashSet<String> seen = new java.util.HashSet<>();
        if (specifics != null) for (int k = 0; k < specifics.length; k++) {
            if (specifics[k] == null) continue;
            for (ResolveInfo ri : activitiesWithPicker(specifics[k], specificTypes != null && k < specificTypes.length ? specificTypes[k] : null, flags)) {
                ri.specificIndex = k;
                if (ri.activityInfo == null || seen.add(ri.activityInfo.packageName + "/" + ri.activityInfo.name)) out.add(ri);
            }
        }
        if (intent != null) for (ResolveInfo ri : activitiesWithPicker(intent, resolvedType, flags)) {
            if (ri.activityInfo == null || seen.add(ri.activityInfo.packageName + "/" + ri.activityInfo.name)) out.add(ri);
        }
        return new ParceledListSlice<>(out);
    }
    // MIME の組（manifest の mimeGroup）: アプリが入れた型を覚える
    private static final java.util.HashMap<String, List<String>> mimeGroups = new java.util.HashMap<>();
    @Override public void setMimeGroup(String pkg, String group, List<String> types) { synchronized (mimeGroups) { mimeGroups.put(group, types == null ? new ArrayList<String>() : new ArrayList<>(types)); } }
    @Override public List<String> getMimeGroup(String pkg, String group) { synchronized (mimeGroups) { List<String> l = mimeGroups.get(group); return l == null ? new ArrayList<String>() : new ArrayList<>(l); } }
    // インスタントアプリのクッキー（このアプリの分だけ。本物は 16KB まで）
    private static byte[] cookie = new byte[0];
    @Override public byte[] getInstantAppCookie(String pkg, int userId) { synchronized (mimeGroups) { return cookie.clone(); } }
    @Override public boolean setInstantAppCookie(String pkg, byte[] c, int userId) {
        if (c != null && c.length > 16384) return false;
        synchronized (mimeGroups) { cookie = c == null ? new byte[0] : c.clone(); } return true;
    }
    // ほかのアプリを入れる係（PackageInstaller）。入れる仕組みは無いので、一覧は空・作ろうとすると断る
    private static android.content.pm.IPackageInstaller installer;
    @Override public synchronized android.content.pm.IPackageInstaller getPackageInstaller() {
        if (installer == null) installer = (android.content.pm.IPackageInstaller) Sys.make("dexvm.sys.PackageInstallerService");
        return installer;
    }
    @Override public void setApplicationCategoryHint(String pkg, int categoryHint, String callerPackageName) {}

    // --- step53: 「いつもこのアプリで開く」の設定。Android 10 以降は普通のアプリには使えないので、何も覚えない（本物も同じ）
    @Override public void addPreferredActivity(android.content.IntentFilter f, int match, android.content.ComponentName[] set, android.content.ComponentName act, int userId, boolean removeExisting) {}
    @Override public void clearPackagePreferredActivities(String pkg) {}
    @Override public int getPreferredActivities(java.util.List<android.content.IntentFilter> f, java.util.List<android.content.ComponentName> a, String pkg) { return 0; }
    // 前回から変わったアプリは無い（入れ替えが起きないので null）
    @Override public android.content.pm.ChangedPackages getChangedPackages(int seq, int userId) { return null; }
    // システムの更新部品（Mainline）は無い
    @Override public java.util.List<android.content.pm.ModuleInfo> getInstalledModules(int flags) { return new java.util.ArrayList<>(); }
    @Override public android.content.pm.ModuleInfo getModuleInfo(String pkg, int flags) { return null; }
    // 試験用の部品（instrumentation）は動かさない
    @Override public android.content.pm.InstrumentationInfo getInstrumentationInfoAsUser(android.content.ComponentName c, int flags, int userId) { return null; }
    @Override public android.content.pm.ParceledListSlice queryInstrumentationAsUser(String pkg, int flags, int userId) { return android.content.pm.ParceledListSlice.emptyList(); }
    // 共有ライブラリは無い
    @Override public android.content.pm.ParceledListSlice getSharedLibraries(String pkg, long flags, int userId) { return android.content.pm.ParceledListSlice.emptyList(); }
    // アプリの停止（suspend）はしないので、その付録も無い
    @Override public android.os.Bundle getSuspendedPackageAppExtras(String pkg, int userId) { return null; }
    // インストールの確認・入れ替えの持ち主は無い（インストールの仕組みが無い）
    @Override public void verifyPendingInstall(int id, int code) {}
    @Override public void extendVerificationTimeout(int id, int code, long delay) {}
    @Override public void relinquishUpdateOwnership(String pkg) {}
    @Override public void setInstallerPackageName(String target, String installer) {
        throw new SecurityException("インストールしたアプリの名前は変えられません: " + target);
    }
    // マニフェストの <property> は読んでいないので無し（PackageManager は「見つからない」として扱う）
    @Override public android.content.pm.PackageManager.Property getPropertyAsUser(String name, String pkg, String cls, int userId) { return null; }
    @Override public android.content.pm.ParceledListSlice queryProperty(String name, int type) { return android.content.pm.ParceledListSlice.emptyList(); }
    // その権限を持つアプリの一覧: 入っているアプリから、権限を宣言しているものを選ぶ
    @Override public android.content.pm.ParceledListSlice getPackagesHoldingPermissions(String[] perms, long flags, int userId) {
        java.util.ArrayList<android.content.pm.PackageInfo> out = new java.util.ArrayList<>();
        try {
            for (String p : getAllPackages()) {
                android.content.pm.PackageInfo pi = getPackageInfo(p, flags | android.content.pm.PackageManager.GET_PERMISSIONS, userId);
                if (pi == null || pi.requestedPermissions == null || perms == null) continue;
                boolean hit = false;
                for (String want : perms) for (String have : pi.requestedPermissions) if (want != null && want.equals(have)) hit = true;
                if (hit) out.add(pi);
            }
        } catch (Exception e) { }
        return new android.content.pm.ParceledListSlice<>(out);
    }
    // 起動用の IntentSender は作れない（PendingIntent の係が無い）
    @Override public android.content.IntentSender getLaunchIntentSenderForPackage(String pkg, String caller, String tag, int userId) { return null; }
    // ---------------- step56k ----------------
    // 後から許可を足す（古い仕組み）: 本物は、アプリが <permission-tree> を宣言していないと SecurityException
    @Override public boolean addPermission(android.content.pm.PermissionInfo info) { throw new SecurityException("No permission tree found for " + (info == null ? null : info.name)); }
    @Override public boolean addPermissionAsync(android.content.pm.PermissionInfo info) { return addPermission(info); }
    @Override public void removePermission(String name) { throw new SecurityException("No permission tree found for " + name); }
    // 追加の dex の登録: 本物の今の版はもう使っておらず、知らせで「受け付けない」と返す
    @Override public void registerDexModule(String pkg, String dexPath, boolean isShared, android.content.pm.IDexModuleRegisterCallback cb) {
        if (cb != null) try { cb.onDexModuleRegistered(dexPath, false, "Ignored unsupported registerDexModule call for " + dexPath); } catch (Exception e) { }
    }
    // パッケージの確かめ値（checksum）: 自分の apk の SHA-256 などを計算して返す
    @Override public void requestPackageChecksums(String pkg, boolean includeSplits, int optional, int required, java.util.List trusted,
            android.content.pm.IOnChecksumsReadyListener l, int userId) {
        if (!isMe(pkg) && !"android".equals(pkg)) throw new android.os.ParcelableException(new android.content.pm.PackageManager.NameNotFoundException(pkg));
        final String apk = isMe(pkg) ? Sys.app("apk") : null;
        // 本物: required の種類は計算して返す。optional は「もう計算済みの物があれば」なので、DexVM では返さない
        final int want = required;
        new Thread(() -> {
            java.util.ArrayList<android.content.pm.ApkChecksum> out = new java.util.ArrayList<>();
            if (apk != null) {
                int[] types = { android.content.pm.Checksum.TYPE_WHOLE_MD5, android.content.pm.Checksum.TYPE_WHOLE_SHA1,
                                android.content.pm.Checksum.TYPE_WHOLE_SHA256, android.content.pm.Checksum.TYPE_WHOLE_SHA512 };
                String[] alg = { "MD5", "SHA-1", "SHA-256", "SHA-512" };
                for (int k = 0; k < types.length; k++) {
                    if ((want & types[k]) == 0) continue;
                    try (java.io.InputStream in = new java.io.FileInputStream(apk)) {
                        java.security.MessageDigest md = java.security.MessageDigest.getInstance(alg[k]);
                        byte[] buf = new byte[1 << 16]; int n;
                        while ((n = in.read(buf)) > 0) md.update(buf, 0, n);
                        out.add(new android.content.pm.ApkChecksum(null, types[k], md.digest()));
                    } catch (Exception e) { Sys.log("確かめ値を作れませんでした: " + e); }
                }
                int merkle = want & (android.content.pm.Checksum.TYPE_WHOLE_MERKLE_ROOT_4K_SHA256 | android.content.pm.Checksum.TYPE_PARTIAL_MERKLE_ROOT_1M_SHA256 | android.content.pm.Checksum.TYPE_PARTIAL_MERKLE_ROOT_1M_SHA512);
                if (merkle != 0) DefHit.once("checksum-merkle", "確かめ値のうち Merkle 木の種類（" + merkle + "）は DexVM では計算しません（返す一覧に入れません）");
            }
            try { l.onChecksumsReady(out); } catch (Exception e) { }
        }, "Checksums").start();
    }
    // uid を指定して provider を探す: このアプリの uid の時だけ、ふつうの探し方と同じ
    @Override public ProviderInfo resolveContentProviderForUid(String authority, long flags, int userId, int filterUid) {
        return filterUid == android.os.Process.myUid() || android.os.UserHandle.getAppId(filterUid) < android.os.Process.FIRST_APPLICATION_UID
            ? resolveContentProvider(authority, flags, userId) : null;
    }
    // 起動画面のテーマ: 自分の分だけ覚える
    private volatile String splash56k;
    @Override public void setSplashScreenTheme(String pkg, String theme, int userId) { if (isMe(pkg)) splash56k = theme; }
}
