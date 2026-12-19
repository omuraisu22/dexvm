package dexvm.sys;

import android.content.pm.IPackageInstaller;
import android.content.pm.ParceledListSlice;

/**
 * 本物の PackageInstallerService（ほかのアプリを入れる・消す係）の代わり。DexVM は 1 つのアプリだけを動かすので、
 * 入れる途中の物（セッション）はいつも無い。新しく入れようとすると断る（本物でも許しの無いアプリは断られる）。
 */
public abstract class PackageInstallerService extends PackageInstallerServiceDefaults {
    @Override public ParceledListSlice getAllSessions(int userId) { return ParceledListSlice.emptyList(); }
    @Override public ParceledListSlice getMySessions(String installerPackageName, int userId) { return ParceledListSlice.emptyList(); }
    @Override public ParceledListSlice getStagedSessions() { return ParceledListSlice.emptyList(); }
    @Override public android.content.pm.PackageInstaller.SessionInfo getSessionInfo(int sessionId) { return null; }
    @Override public int createSession(android.content.pm.PackageInstaller.SessionParams params, String installerPackageName, String installerAttributionTag, int userId) {
        throw new SecurityException("DexVM ではほかのアプリを入れられません");
    }
    @Override public android.content.pm.IPackageInstallerSession openSession(int sessionId) { throw new SecurityException("その番号の入れる途中の物はありません: " + sessionId); }
    @Override public void abandonSession(int sessionId) { throw new SecurityException("その番号の入れる途中の物はありません: " + sessionId); }
    @Override public void registerCallback(android.content.pm.IPackageInstallerCallback cb, int userId) {}
    @Override public void unregisterCallback(android.content.pm.IPackageInstallerCallback cb) {}

    // --- step56j: 結果は IntentSender で返す（本物と同じ。返さないと、アプリは結果を待ち続ける）
    private static void status(android.content.IntentSender to, int st, String msg, String pkg) {
        if (to == null) return;
        android.content.Intent fill = new android.content.Intent();
        fill.putExtra(android.content.pm.PackageInstaller.EXTRA_STATUS, st);
        fill.putExtra(android.content.pm.PackageInstaller.EXTRA_STATUS_MESSAGE, msg);
        if (pkg != null) fill.putExtra(android.content.pm.PackageInstaller.EXTRA_PACKAGE_NAME, pkg);
        send(to, fill);
    }
    private static void send(android.content.IntentSender to, android.content.Intent fill) {
        try { Components.fire(Components.asSender(to.getTarget()), 0, fill, null); }
        catch (Exception e) { Sys.log("入れる・消すの結果を返せなかった: " + e); }
    }
    private static boolean isMe(String pkg) { return pkg != null && pkg.equals(Sys.app("package")); }
    /** アプリを消す: DexVM はアプリを消せない（消す確かめの画面も無い）。ほかのアプリはそもそも無い */
    @Override public void uninstall(android.content.pm.VersionedPackage vp, String callerPackageName, int flags, android.content.IntentSender to, int userId) {
        String pkg = vp == null ? null : vp.getPackageName();
        Sys.log("アプリを消す頼みは断りました（DexVM ではアプリを消せません）: " + pkg);
        status(to, android.content.pm.PackageInstaller.STATUS_FAILURE, isMe(pkg) ? "DexVM cannot uninstall apps" : "Package not found: " + pkg, pkg);
    }
    /** 別のユーザーに入っているアプリをこのユーザーにも入れる: このアプリ自身はもう入っている。ほかのアプリは無い */
    @Override public void installExistingPackage(String pkg, int installFlags, int installReason, android.content.IntentSender to, int userId, java.util.List whiteList) {
        if (isMe(pkg)) status(to, android.content.pm.PackageInstaller.STATUS_SUCCESS, "INSTALL_SUCCEEDED", pkg);
        else status(to, android.content.pm.PackageInstaller.STATUS_FAILURE_INVALID, "Package not found: " + pkg, pkg);
    }
    /** 入れ替えてよい時か: 端末は使われている（休んでいない）。ほかのアプリは動いていない。このアプリ自身は前にいる */
    private static boolean ok(java.util.List<String> pkgs, android.content.pm.PackageInstaller.InstallConstraints c) {
        if (c.isDeviceIdleRequired()) return false;
        boolean me = false;
        if (pkgs != null) for (String p : pkgs) if (isMe(p)) me = true;
        return !(me && (c.isAppNotForegroundRequired() || c.isAppNotInteractingRequired() || c.isAppNotTopVisibleRequired()));
    }
    @Override public void checkInstallConstraints(String installer, java.util.List<String> pkgs, android.content.pm.PackageInstaller.InstallConstraints c, android.os.RemoteCallback cb) {
        java.util.Objects.requireNonNull(pkgs); java.util.Objects.requireNonNull(c);
        android.os.Bundle b = new android.os.Bundle();
        b.putParcelable("result", new android.content.pm.PackageInstaller.InstallConstraintsResult(ok(pkgs, c)));
        if (cb != null) cb.sendResult(b);
    }
    /** 条件がそろうまで待つ: そろっていればすぐ、そろわなければ（この先も変わらないので）時間切れの時に「そろわなかった」と返す */
    @Override public void waitForInstallConstraints(String installer, java.util.List<String> pkgs, android.content.pm.PackageInstaller.InstallConstraints c,
            android.content.IntentSender to, long timeoutMillis) {
        java.util.Objects.requireNonNull(pkgs); java.util.Objects.requireNonNull(c); java.util.Objects.requireNonNull(to);
        final boolean r = ok(pkgs, c);
        final android.content.Intent fill = new android.content.Intent();
        fill.putExtra(android.content.pm.PackageInstaller.EXTRA_PACKAGE_NAMES, pkgs.toArray(new String[0]));
        fill.putExtra(android.content.pm.PackageInstaller.EXTRA_INSTALL_CONSTRAINTS, c);
        fill.putExtra(android.content.pm.PackageInstaller.EXTRA_INSTALL_CONSTRAINTS_RESULT, new android.content.pm.PackageInstaller.InstallConstraintsResult(r));
        if (r) { send(to, fill); return; }
        long wait = Math.max(0, Math.min(timeoutMillis, 7L * 24 * 3600 * 1000));
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> send(to, fill), wait);
    }
    // --- step56k: 入れる途中の物（セッション）は作れないので、どの番号も「持ち主でない」（本物と同じ SecurityException）
    @Override public void updateSessionAppIcon(int sessionId, android.graphics.Bitmap icon) { throw new SecurityException("Caller has no access to session " + sessionId); }
    @Override public void updateSessionAppLabel(int sessionId, String label) { throw new SecurityException("Caller has no access to session " + sessionId); }
    // 一時退避からの戻しの報告: 戻しの頼みは来ないので、その番号は無い
    @Override public void reportUnarchivalStatus(int unarchiveId, int status, long requiredBytes, android.app.PendingIntent pi, android.os.UserHandle user) {
        throw new android.os.ParcelableException(new android.content.pm.PackageManager.NameNotFoundException("Invalid unarchiveId: " + unarchiveId));
    }
}
