package dexvm.sys;

import android.content.pm.PackageManager;
import android.content.pm.permission.SplitPermissionInfoParcelable;
import android.permission.IPermissionManager;
import java.util.ArrayList;
import java.util.List;

/** 本物の PermissionManagerService の代わり。権限はぜんぶ許す（聞く画面はまだ無い） */
public abstract class PermissionManagerService extends PermissionManagerServiceDefaults {
    @Override public List<SplitPermissionInfoParcelable> getSplitPermissions(boolean includeAll) { return new ArrayList<>(); }
    @Override public int checkPermission(String pkg, String perm, String deviceId, int userId) { return Sys.app("package").equals(pkg) ? Unheld.check(perm, android.os.Process.myUid()) : PackageManager.PERMISSION_GRANTED; }
    @Override public int checkUidPermission(int uid, String perm, int deviceId) { return Unheld.check(perm, uid); }

    @Override public int getPermissionFlags(String pkg, String perm, String dev, int u) { return PackageManager.FLAG_PERMISSION_GRANTED_BY_DEFAULT; }
    @Override public boolean shouldShowRequestPermissionRationale(String perm, String pkg, int a, int b) { return false; }
    @Override public boolean isPermissionRevokedByPolicy(String perm, String pkg, int a, int b) { return false; }
    @Override public int getPermissionRequestState(String pkg, String perm, int dev) { return 0; }
    @Override public android.content.pm.PermissionInfo getPermissionInfo(String perm, String pkg, int flags) {
        if (perm == null) return null;
        android.content.pm.PermissionInfo pi = new android.content.pm.PermissionInfo();
        pi.name = perm; pi.packageName = "android"; pi.protectionLevel = android.content.pm.PermissionInfo.PROTECTION_NORMAL;
        return pi;
    }
    @Override public android.content.pm.PermissionGroupInfo getPermissionGroupInfo(String g, int flags) { return null; }
    @Override public android.content.pm.ParceledListSlice getAllPermissionGroups(int flags) { return new android.content.pm.ParceledListSlice(new ArrayList()); }
    @Override public android.content.pm.ParceledListSlice queryPermissionsByGroup(String g, int flags) { return new android.content.pm.ParceledListSlice(new ArrayList()); }
    @Override public java.util.Map getAllPermissionStates(String pkg, String dev, int u) { return new java.util.HashMap(); }
    @Override public boolean addPermission(android.content.pm.PermissionInfo pi, boolean async) { return false; }
    @Override public List getAllowlistedRestrictedPermissions(String pkg, int f, int u) { return new ArrayList(); }
    @Override public boolean addAllowlistedRestrictedPermission(String pkg, String perm, int f, int u) { return true; }
    @Override public boolean removeAllowlistedRestrictedPermission(String pkg, String perm, int f, int u) { return true; }
    @Override public boolean setAutoRevokeExempted(String pkg, boolean e, int u) { return true; }
    @Override public boolean isAutoRevokeExempted(String pkg, int u) { return true; }
    @Override public List getAutoRevokeExemptionRequestedPackages(int u) { return new ArrayList(); }
    @Override public List getAutoRevokeExemptionGrantedPackages(int u) { return new ArrayList(); }
    @Override public android.os.IBinder registerAttributionSource(android.content.AttributionSourceState s) { return s == null ? null : s.token; }
    @Override public boolean isRegisteredAttributionSource(android.content.AttributionSourceState s) { return true; }
    @Override public int getRegisteredAttributionSourceCount(int uid) { return 0; }

    // --- step53: アプリが後から足した権限は覚えていないので、消す物も無い
    @Override public void removePermission(String name) {}
    // --- step56k: 許可を取り消す。本物は、自分の許可を自分で取り消す時（revokeSelfPermissionsOnKill）以外は REVOKE_RUNTIME_PERMISSIONS が要る
    @Override public void revokeRuntimePermission(String pkg, String perm, String deviceId, int userId, String reason) {
        throw DefHit.deny("PermissionManagerService.revokeRuntimePermission", "android.permission.REVOKE_RUNTIME_PERMISSIONS");
    }
}
