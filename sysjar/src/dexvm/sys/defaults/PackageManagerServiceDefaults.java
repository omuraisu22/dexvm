package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（PackageManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class PackageManagerServiceDefaults extends android.content.pm.IPackageManager.Stub {
    protected PackageManagerServiceDefaults() { super(); }
    protected PackageManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addCrossProfileIntentFilter(android.content.IntentFilter p0, java.lang.String p1, int p2, int p3, int p4) { throw DefHit.deny("PackageManagerService.addCrossProfileIntentFilter", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void addPersistentPreferredActivity(android.content.IntentFilter p0, android.content.ComponentName p1, int p2) { throw DefHit.denyMsg("PackageManagerService.addPersistentPreferredActivity", "addPersistentPreferredActivity can only be run by the system"); }
    @Override public boolean canForwardTo(android.content.Intent p0, java.lang.String p1, int p2, int p3) { /* 本物と同じ答え */ return false; }
    @Override public void checkPackageStartable(java.lang.String p0, int p1) { /* 本物と同じ答え */ }
    @Override public void clearApplicationProfileData(java.lang.String p0) { throw DefHit.denyMsg("PackageManagerService.clearApplicationProfileData", "Only the system or shell can clear all profile data"); }
    @Override public void clearApplicationUserData(java.lang.String p0, android.content.pm.IPackageDataObserver p1, int p2, boolean p3) { throw DefHit.deny("PackageManagerService.clearApplicationUserData", "android.permission.CLEAR_APP_USER_DATA"); }
    @Override public void clearCrossProfileIntentFilters(int p0, java.lang.String p1) { throw DefHit.deny("PackageManagerService.clearCrossProfileIntentFilters", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void clearPackagePersistentPreferredActivities(java.lang.String p0, int p1) { throw DefHit.denyMsg("PackageManagerService.clearPackagePersistentPreferredActivities", "clearPackagePersistentPreferredActivities can only be run by the system"); }
    @Override public void clearPersistentPreferredActivity(android.content.IntentFilter p0, int p1) { throw DefHit.denyMsg("PackageManagerService.clearPersistentPreferredActivity", "clearPersistentPreferredActivity can only be run by the system"); }
    @Override public void deleteApplicationCacheFiles(java.lang.String p0, android.content.pm.IPackageDataObserver p1) { throw DefHit.deny("PackageManagerService.deleteApplicationCacheFiles", "android.permission.DELETE_CACHE_FILES"); }
    @Override public void deleteApplicationCacheFilesAsUser(java.lang.String p0, int p1, android.content.pm.IPackageDataObserver p2) { throw DefHit.deny("PackageManagerService.deleteApplicationCacheFilesAsUser", "android.permission.DELETE_CACHE_FILES"); }
    @Override public void deleteExistingPackageAsUser(android.content.pm.VersionedPackage p0, android.content.pm.IPackageDeleteObserver2 p1, int p2) { throw DefHit.deny("PackageManagerService.deleteExistingPackageAsUser", "android.permission.DELETE_PACKAGES"); }
    @Override public void deletePackageAsUser(java.lang.String p0, int p1, android.content.pm.IPackageDeleteObserver p2, int p3, int p4) { throw DefHit.deny("PackageManagerService.deletePackageAsUser", "android.permission.DELETE_PACKAGES"); }
    @Override public void deletePackageVersioned(android.content.pm.VersionedPackage p0, android.content.pm.IPackageDeleteObserver2 p1, int p2, int p3) { throw DefHit.deny("PackageManagerService.deletePackageVersioned", "android.permission.DELETE_PACKAGES"); }
    @Override public void deletePreloadsFileCache() { throw DefHit.deny("PackageManagerService.deletePreloadsFileCache", "android.permission.CLEAR_APP_CACHE"); }
    @Override public void enterSafeMode() { throw DefHit.deny("PackageManagerService.enterSafeMode", "@system"); }
    @Override public android.content.pm.ResolveInfo findPersistentPreferredActivity(android.content.Intent p0, int p1) { throw DefHit.denyMsg("PackageManagerService.findPersistentPreferredActivity", "findPersistentPreferredActivity can only be run by the system"); }
    @Override public void finishPackageInstall(int p0, boolean p1) { throw DefHit.deny("PackageManagerService.finishPackageInstall", "@system"); }
    @Override public void flushPackageRestrictionsAsUser(int p0) { /* 本物と同じ答え */ }
    @Override public void freeStorage(java.lang.String p0, long p1, int p2, android.content.IntentSender p3) { throw DefHit.deny("PackageManagerService.freeStorage", "android.permission.CLEAR_APP_CACHE"); }
    @Override public void freeStorageAndNotify(java.lang.String p0, long p1, int p2, android.content.pm.IPackageDataObserver p3) { throw DefHit.deny("PackageManagerService.freeStorageAndNotify", "android.permission.CLEAR_APP_CACHE"); }
    @Override public java.util.List<java.lang.String> getAllApexDirectories() { throw DefHit.deny("PackageManagerService.getAllApexDirectories", "@system"); }
    @Override public android.content.pm.ParceledListSlice getAllIntentFilters(java.lang.String p0) { /* 本物と同じ答え */ return android.content.pm.ParceledListSlice.emptyList(); }
    @Override public android.os.ParcelFileDescriptor getAppMetadataFd(java.lang.String p0, int p1) { throw DefHit.deny("PackageManagerService.getAppMetadataFd", "android.permission.GET_APP_METADATA"); }
    @Override public int getAppMetadataSource(java.lang.String p0, int p1) { throw DefHit.deny("PackageManagerService.getAppMetadataSource", "android.permission.GET_APP_METADATA"); }
    @Override public java.lang.String[] getAppOpPermissionPackages(java.lang.String p0, int p1) { /* 本物と同じ答え */ return new java.lang.String[0]; }
    @Override public java.lang.String getAppPredictionServicePackageName() { /* 本物と同じ答え */ return null; }
    @Override public int getAppUidForPrivateComputeCoreUid(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public android.graphics.Bitmap getArchivedAppIcon(java.lang.String p0, android.os.UserHandle p1, java.lang.String p2) { /* 本物と同じ答え */ return null; }
    @Override public android.content.pm.ArchivedPackageParcel getArchivedPackage(java.lang.String p0, int p1) { /* 本物と同じ答え */ return null; }
    @Override public android.content.pm.dex.IArtManager getArtManager() { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String getAttentionServicePackageName() { /* 本物と同じ答え */ return null; }
    @Override public android.content.pm.ParceledListSlice getDeclaredSharedLibraries(java.lang.String p0, long p1, int p2) { throw DefHit.deny("PackageManagerService.getDeclaredSharedLibraries", "android.permission.ACCESS_SHARED_LIBRARIES"); }
    @Override public byte[] getDefaultAppsBackup(int p0) { throw DefHit.denyMsg("PackageManagerService.getDefaultAppsBackup", "Only the system may call getDefaultAppsBackup()"); }
    @Override public java.lang.String getDefaultTextClassifierPackageName() { /* 本物と同じ答え */ return null; }
    @Override public android.content.ComponentName getDomainVerificationAgent(int p0) { throw DefHit.denyMsg("PackageManagerService.getDomainVerificationAgent", "Not allowed to query domain verification agent"); }
    @Override public byte[] getDomainVerificationBackup(int p0) { throw DefHit.denyMsg("PackageManagerService.getDomainVerificationBackup", "Only the system may call getDomainVerificationBackup()"); }
    @Override public android.app.PendingIntent getEnableAppLockIntentForPackage(java.lang.String p0, boolean p1) { throw DefHit.deny("PackageManagerService.getEnableAppLockIntentForPackage", "android.permission.LOCK_APPS"); }
    @Override public android.os.IBinder getHoldLockToken() { throw DefHit.deny("PackageManagerService.getHoldLockToken", "android.permission.INJECT_EVENTS"); }
    @Override public java.lang.String getIncidentReportApproverPackageName() { /* 本物と同じ答え */ return null; }
    @Override public java.util.List<java.lang.String> getInitialNonStoppedSystemPackages() { /* 本物と同じ答え */ return new java.util.ArrayList<>(); }
    @Override public java.lang.String getInstantAppAndroidId(java.lang.String p0, int p1) { throw DefHit.deny("PackageManagerService.getInstantAppAndroidId", "android.permission.ACCESS_INSTANT_APPS"); }
    @Override public android.graphics.Bitmap getInstantAppIcon(java.lang.String p0, int p1) { throw DefHit.deny("PackageManagerService.getInstantAppIcon", "android.permission.ACCESS_INSTANT_APPS"); }
    @Override public android.content.ComponentName getInstantAppInstallerComponent() { /* 本物と同じ答え */ return null; }
    @Override public android.content.ComponentName getInstantAppResolverComponent() { /* 本物と同じ答え */ return null; }
    @Override public android.content.ComponentName getInstantAppResolverSettingsComponent() { /* 本物と同じ答え */ return null; }
    @Override public android.content.pm.ParceledListSlice getInstantApps(int p0) { throw DefHit.deny("PackageManagerService.getInstantApps", "android.permission.ACCESS_INSTANT_APPS"); }
    @Override public android.content.pm.ParceledListSlice getIntentFilterVerifications(java.lang.String p0) { /* 本物と同じ答え */ return android.content.pm.ParceledListSlice.emptyList(); }
    @Override public android.content.pm.KeySet getKeySetByAlias(java.lang.String p0, java.lang.String p1) { /* 本物と同じ答え */ return null; }
    @Override public android.content.pm.ResolveInfo getLastChosenActivity(android.content.Intent p0, java.lang.String p1, int p2) { /* 本物と同じ答え */ return null; }
    @Override public void getPackageSizeInfo(java.lang.String p0, int p1, android.content.pm.IPackageStatsObserver p2) { throw new java.lang.UnsupportedOperationException("Shame on you for calling the hidden API getPackageSizeInfo(). Shame!"); }
    @Override public java.lang.String getPageSizeCompatWarningMessage(java.lang.String p0) { throw DefHit.denyMsg("PackageManagerService.getPageSizeCompatWarningMessage", "Caller must be the system or root."); }
    @Override public android.content.pm.ParceledListSlice getPersistentApplications(int p0) { /* 本物と同じ答え */ return android.content.pm.ParceledListSlice.emptyList(); }
    @Override public byte[] getPreferredActivityBackup(int p0) { throw DefHit.denyMsg("PackageManagerService.getPreferredActivityBackup", "Only the system may call getPreferredActivityBackup()"); }
    @Override public java.lang.String getRotationResolverPackageName() { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String getServicesSystemSharedLibraryPackageName() { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String getSharedSystemSharedLibraryPackageName() { /* 本物と同じ答え */ return null; }
    @Override public android.content.pm.KeySet getSigningKeySet(java.lang.String p0) { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String getSuspendingPackage(java.lang.String p0, int p1) { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String getSystemCaptionsServicePackageName() { /* 本物と同じ答え */ return null; }
    @Override public java.util.Map<java.lang.String, java.lang.String> getSystemSharedLibraryNamesAndPaths() { /* 本物と同じ答え */ return new java.util.HashMap<>(); }
    @Override public java.lang.String getSystemTextClassifierPackageName() { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String[] getUnsuspendablePackagesForUser(java.lang.String[] p0, int p1) { throw DefHit.deny("PackageManagerService.getUnsuspendablePackagesForUser", "android.permission.SUSPEND_APPS"); }
    @Override public android.content.pm.VerifierDeviceIdentity getVerifierDeviceIdentity() { throw DefHit.deny("PackageManagerService.getVerifierDeviceIdentity", "android.permission.PACKAGE_VERIFICATION_AGENT"); }
    @Override public int getVirtualGamepadUserOption(java.lang.String p0, int p1) { throw DefHit.deny("PackageManagerService.getVirtualGamepadUserOption", "android.permission.INJECT_EVENTS"); }
    @Override public java.lang.String getWellbeingPackageName() { /* 本物と同じ答え */ return null; }
    @Override public void grantRuntimePermission(java.lang.String p0, java.lang.String p1, int p2) { throw DefHit.deny("PackageManagerService.grantRuntimePermission", "android.permission.GRANT_RUNTIME_PERMISSIONS"); }
    @Override public void holdLock(android.os.IBinder p0, int p1) { /* 本物と同じ答え */ }
    @Override public int installExistingPackageAsUser(java.lang.String p0, int p1, int p2, int p3, java.util.List<java.lang.String> p4) { throw DefHit.deny("PackageManagerService.installExistingPackageAsUser", "android.permission.INSTALL_PACKAGES"); }
    @Override public boolean isPackageAppLockEnabled(java.lang.String p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public boolean isPackageSignedByKeySet(java.lang.String p0, android.content.pm.KeySet p1) { /* 本物と同じ答え */ return false; }
    @Override public boolean isPackageSignedByKeySetExactly(java.lang.String p0, android.content.pm.KeySet p1) { /* 本物と同じ答え */ return false; }
    @Override public void logAppProcessStartIfNeeded(java.lang.String p0, java.lang.String p1, int p2, java.lang.String p3, java.lang.String p4, int p5) { /* 本物と同じ答え */ }
    @Override public void makeProviderVisible(int p0, java.lang.String p1) { /* 本物と同じ答え */ }
    @Override public void makeUidVisible(int p0, int p1) { throw DefHit.deny("PackageManagerService.makeUidVisible", "android.permission.MAKE_UID_VISIBLE"); }
    @Override public int movePackage(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("PackageManagerService.movePackage", "android.permission.MOVE_PACKAGE"); }
    @Override public int movePrimaryStorage(java.lang.String p0) { throw DefHit.deny("PackageManagerService.movePrimaryStorage", "android.permission.MOVE_PACKAGE"); }
    @Override public void notifyPackagesReplacedReceived(java.lang.String[] p0) { /* 本物と同じ答え */ }
    @Override public void overrideLabelAndIcon(android.content.ComponentName p0, java.lang.String p1, int p2, int p3) { throw DefHit.deny("PackageManagerService.overrideLabelAndIcon", "@system"); }
    @Override public void querySyncProviders(java.util.List<java.lang.String> p0, java.util.List<android.content.pm.ProviderInfo> p1) { /* 本物と同じ答え */ }
    @Override public void registerMoveCallback(android.content.pm.IPackageMoveObserver p0) { throw DefHit.deny("PackageManagerService.registerMoveCallback", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void registerPackageMonitorCallback(android.os.IRemoteCallback p0, int p1) { /* 本物と同じ答え */ }
    @Override public boolean removeCrossProfileIntentFilter(android.content.IntentFilter p0, java.lang.String p1, int p2, int p3, int p4) { throw DefHit.deny("PackageManagerService.removeCrossProfileIntentFilter", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void replacePreferredActivity(android.content.IntentFilter p0, int p1, android.content.ComponentName[] p2, android.content.ComponentName p3, int p4) { throw DefHit.deny("PackageManagerService.replacePreferredActivity", "android.permission.SET_PREFERRED_APPLICATIONS"); }
    @Override public void resetApplicationPreferences(int p0) { throw DefHit.deny("PackageManagerService.resetApplicationPreferences", "android.permission.SET_PREFERRED_APPLICATIONS"); }
    @Override public void restoreDefaultApps(byte[] p0, int p1) { throw DefHit.denyMsg("PackageManagerService.restoreDefaultApps", "Only the system may call restoreDefaultApps()"); }
    @Override public void restoreDomainVerification(byte[] p0, int p1) { throw DefHit.denyMsg("PackageManagerService.restoreDomainVerification", "Only the system may call restoreDomainVerification()"); }
    @Override public void restoreLabelAndIcon(android.content.ComponentName p0, int p1) { throw DefHit.deny("PackageManagerService.restoreLabelAndIcon", "@system"); }
    @Override public void restorePreferredActivities(byte[] p0, int p1) { throw DefHit.denyMsg("PackageManagerService.restorePreferredActivities", "Only the system may call restorePreferredActivities()"); }
    @Override public void sendDeviceCustomizationReadyBroadcast() { throw DefHit.deny("PackageManagerService.sendDeviceCustomizationReadyBroadcast", "android.permission.SEND_DEVICE_CUSTOMIZATION_READY"); }
    @Override public boolean setApplicationHiddenSettingAsUser(java.lang.String p0, boolean p1, int p2) { throw DefHit.deny("PackageManagerService.setApplicationHiddenSettingAsUser", "android.permission.MANAGE_USERS"); }
    @Override public boolean setBlockUninstallForUser(java.lang.String p0, boolean p1, int p2) { throw DefHit.deny("PackageManagerService.setBlockUninstallForUser", "android.permission.DELETE_PACKAGES"); }
    @Override public java.lang.String[] setDistractingPackageRestrictionsAsUser(java.lang.String[] p0, int p1, int p2) { throw DefHit.deny("PackageManagerService.setDistractingPackageRestrictionsAsUser", "android.permission.SUSPEND_APPS"); }
    @Override public void setHarmfulAppWarning(java.lang.String p0, java.lang.CharSequence p1, int p2) { throw DefHit.deny("PackageManagerService.setHarmfulAppWarning", "android.permission.SET_HARMFUL_APP_WARNINGS"); }
    @Override public void setHomeActivity(android.content.ComponentName p0, int p1) { throw DefHit.deny("PackageManagerService.setHomeActivity", "android.permission.SET_PREFERRED_APPLICATIONS"); }
    @Override public boolean setInstallLocation(int p0) { throw DefHit.deny("PackageManagerService.setInstallLocation", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setKeepUninstalledPackages(java.util.List<java.lang.String> p0) { throw DefHit.deny("PackageManagerService.setKeepUninstalledPackages", "android.permission.KEEP_UNINSTALLED_PACKAGES"); }
    @Override public void setLastChosenActivity(android.content.Intent p0, java.lang.String p1, int p2, android.content.IntentFilter p3, int p4, android.content.ComponentName p5) { throw DefHit.deny("PackageManagerService.setLastChosenActivity", "android.permission.SET_PREFERRED_APPLICATIONS"); }
    @Override public boolean setPackageAppLockEnabled(java.lang.String p0, int p1, boolean p2) { throw DefHit.deny("PackageManagerService.setPackageAppLockEnabled", "android.permission.LOCK_APPS"); }
    @Override public void setPackageStoppedState(java.lang.String p0, boolean p1, int p2) { throw DefHit.deny("PackageManagerService.setPackageStoppedState", "android.permission.CHANGE_COMPONENT_ENABLED_STATE"); }
    @Override public java.lang.String[] setPackagesSuspendedAsUser(java.lang.String[] p0, boolean p1, android.os.PersistableBundle p2, android.os.PersistableBundle p3, android.content.pm.SuspendDialogInfo p4, int p5, java.lang.String p6, int p7, int p8) { throw DefHit.deny("PackageManagerService.setPackagesSuspendedAsUser", "android.permission.SUSPEND_APPS"); }
    @Override public void setPageSizeAppCompatFlagsSettingsOverride(java.lang.String p0, boolean p1) { throw DefHit.denyMsg("PackageManagerService.setPageSizeAppCompatFlagsSettingsOverride", "Caller must be the system or root."); }
    @Override public boolean setRequiredForSystemUser(java.lang.String p0, boolean p1) { throw DefHit.deny("PackageManagerService.setRequiredForSystemUser", "@system"); }
    @Override public void setRuntimePermissionsVersion(int p0, int p1) { throw DefHit.deny("PackageManagerService.setRuntimePermissionsVersion", "android.permission.ADJUST_RUNTIME_PERMISSIONS_POLICY"); }
    @Override public void setSystemAppHiddenUntilInstalled(java.lang.String p0, boolean p1) { throw DefHit.deny("PackageManagerService.setSystemAppHiddenUntilInstalled", "android.permission.SUSPEND_APPS"); }
    @Override public boolean setSystemAppInstallState(java.lang.String p0, boolean p1, int p2) { throw DefHit.deny("PackageManagerService.setSystemAppInstallState", "android.permission.INSTALL_PACKAGES"); }
    @Override public void setUpdateAvailable(java.lang.String p0, boolean p1) { throw DefHit.deny("PackageManagerService.setUpdateAvailable", "android.permission.INSTALL_PACKAGES"); }
    @Override public void setUserMinAspectRatio(java.lang.String p0, int p1, int p2) { throw DefHit.deny("PackageManagerService.setUserMinAspectRatio", "android.permission.INSTALL_PACKAGES"); }
    @Override public void setVirtualGamepadUserOption(java.lang.String p0, int p1, int p2) { throw DefHit.deny("PackageManagerService.setVirtualGamepadUserOption", "android.permission.INJECT_EVENTS"); }
    @Override public void unregisterMoveCallback(android.content.pm.IPackageMoveObserver p0) { throw DefHit.deny("PackageManagerService.unregisterMoveCallback", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void unregisterPackageMonitorCallback(android.os.IRemoteCallback p0) { /* 本物と同じ答え */ }
    @Override public boolean updateIntentVerificationStatus(java.lang.String p0, int p1, int p2) { /* 本物と同じ答え */ return false; }
    @Override public void verifyIntentFilter(int p0, int p1, java.util.List<java.lang.String> p2) { throw DefHit.deny("PackageManagerService.verifyIntentFilter", "android.permission.INTENT_FILTER_VERIFICATION_AGENT"); }
    @Override public boolean waitForHandler(long p0, boolean p1) { /* 本物と同じ答え */ return false; }
}
