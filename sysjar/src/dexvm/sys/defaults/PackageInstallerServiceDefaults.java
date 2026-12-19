package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（PackageInstallerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class PackageInstallerServiceDefaults extends android.content.pm.IPackageInstaller.Stub {
    protected PackageInstallerServiceDefaults() { super(); }
    protected PackageInstallerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addDeveloperVerificationExperiment(java.lang.String p0, int p1, int[] p2) { throw DefHit.denyMsg("PackageInstallerService.addDeveloperVerificationExperiment", "Not allowed to add developer verification experiment"); }
    @Override public void bypassNextAllowedApexUpdateCheck(boolean p0) { throw DefHit.denyMsg("PackageInstallerService.bypassNextAllowedApexUpdateCheck", "Caller not allowed to bypass allowed apex update check"); }
    @Override public void bypassNextStagedInstallerCheck(boolean p0) { throw DefHit.denyMsg("PackageInstallerService.bypassNextStagedInstallerCheck", "Caller not allowed to bypass staged installer check"); }
    @Override public void clearDeveloperVerificationExperiment(java.lang.String p0) { throw DefHit.denyMsg("PackageInstallerService.clearDeveloperVerificationExperiment", "Not allowed to clear developer verification experiment"); }
    @Override public void disableVerificationForUid(int p0) { throw DefHit.denyMsg("PackageInstallerService.disableVerificationForUid", "Operation not allowed for caller"); }
    @Override public int getDeveloperVerificationPolicy(int p0) { throw DefHit.deny("PackageInstallerService.getDeveloperVerificationPolicy", "android.permission.DEVELOPER_VERIFICATION_AGENT"); }
    @Override public java.lang.String getDeveloperVerificationPolicyDelegatePackage(int p0) { throw DefHit.deny("PackageInstallerService.getDeveloperVerificationPolicyDelegatePackage", "android.permission.DEVELOPER_VERIFICATION_AGENT"); }
    @Override public android.content.ComponentName getDeveloperVerificationServiceProvider() { /* 本物と同じ答え */ return null; }
    @Override public android.content.pm.PackageInstaller.DeveloperVerificationUserConfirmationInfo getDeveloperVerificationUserConfirmationInfo(int p0) { throw DefHit.deny("PackageInstallerService.getDeveloperVerificationUserConfirmationInfo", "android.permission.SET_DEVELOPER_VERIFICATION_USER_RESPONSE"); }
    @Override public void installPackageArchived(android.content.pm.ArchivedPackageParcel p0, android.content.pm.PackageInstaller.SessionParams p1, android.content.IntentSender p2, java.lang.String p3, android.os.UserHandle p4) { throw DefHit.deny("PackageInstallerService.installPackageArchived", "android.permission.INSTALL_PACKAGES"); }
    @Override public void requestArchive(java.lang.String p0, java.lang.String p1, int p2, android.content.IntentSender p3, android.os.UserHandle p4) { DefHit.nofeat("PackageInstallerService.requestArchive", "アプリの一時退避（archive）は無い");}
    @Override public void requestUnarchive(java.lang.String p0, java.lang.String p1, android.content.IntentSender p2, android.os.UserHandle p3) { DefHit.nofeat("PackageInstallerService.requestUnarchive", "アプリの一時退避（archive）は無い");}
    @Override public void setAllowUnlimitedSilentUpdates(java.lang.String p0) { throw DefHit.denyMsg("PackageInstallerService.setAllowUnlimitedSilentUpdates", "Caller not allowed to unlimite silent updates"); }
    @Override public boolean setDeveloperVerificationPolicy(int p0, int p1) { throw DefHit.denyMsg("PackageInstallerService.setDeveloperVerificationPolicy", "Caller is not allowed to change the developer verification policy"); }
    @Override public void setDeveloperVerificationUserResponse(int p0, int p1) { throw DefHit.deny("PackageInstallerService.setDeveloperVerificationUserResponse", "android.permission.SET_DEVELOPER_VERIFICATION_USER_RESPONSE"); }
    @Override public void setPermissionsResult(int p0, boolean p1) { throw DefHit.deny("PackageInstallerService.setPermissionsResult", "android.permission.INSTALL_PACKAGES"); }
    @Override public void setSilentUpdatesThrottleTime(long p0) { throw DefHit.denyMsg("PackageInstallerService.setSilentUpdatesThrottleTime", "Caller not allowed to set silent updates throttle time"); }
    @Override public void uninstallExistingPackage(android.content.pm.VersionedPackage p0, java.lang.String p1, android.content.IntentSender p2, int p3) { throw DefHit.deny("PackageInstallerService.uninstallExistingPackage", "android.permission.DELETE_PACKAGES"); }
}
