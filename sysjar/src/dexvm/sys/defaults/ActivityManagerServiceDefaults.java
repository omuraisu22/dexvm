package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ActivityManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ActivityManagerServiceDefaults extends android.app.IActivityManager.Stub {
    protected ActivityManagerServiceDefaults() { super(); }
    protected ActivityManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addInstrumentationResults(android.app.IApplicationThread p0, android.os.Bundle p1) { /* 本物と同じ答え */ }
    @Override public void addOverridePermissionState(int p0, int p1, java.lang.String p2, int p3) { throw DefHit.denyMsg("ActivityManagerService.addOverridePermissionState", "Only root can override permissions."); }
    @Override public void addPackageDependency(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void addStartInfoTimestamp(int p0, long p1, int p2) { /* 本物と同じ答え */ }
    @Override public void addUidToObserver(android.os.IBinder p0, java.lang.String p1, int p2) { DefHit.need("ActivityManagerService.addUidToObserver", "android.permission.PACKAGE_USAGE_STATS");}
    @Override public void appNotRespondingViaProvider(android.os.IBinder p0) { throw DefHit.deny("ActivityManagerService.appNotRespondingViaProvider", "android.permission.REMOVE_TASKS"); }
    @Override public void attachNativeApplication(android.os.IBinder p0, long p1) { throw DefHit.deny("ActivityManagerService.attachNativeApplication", "@system"); }
    @Override public void backgroundAllowlistUid(int p0) { throw DefHit.denyMsg("ActivityManagerService.backgroundAllowlistUid", "Only the OS may call backgroundAllowlistUid()"); }
    @Override public void backupAgentCreated(java.lang.String p0, android.os.IBinder p1, int p2) { /* 本物と同じ答え */ }
    @Override public boolean bindBackupAgent(java.lang.String p0, int p1, int p2, int p3, boolean p4) { throw DefHit.deny("ActivityManagerService.bindBackupAgent", "android.permission.CONFIRM_FULL_BACKUP"); }
    @Override public void bootAnimationComplete() { /* 本物と同じ答え */ }
    @Override public void cancelTaskWindowTransition(int p0) { throw DefHit.deny("ActivityManagerService.cancelTaskWindowTransition", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void clearAllOverridePermissionStates(int p0) { throw DefHit.denyMsg("ActivityManagerService.clearAllOverridePermissionStates", "Only root can override permissions."); }
    @Override public boolean clearApplicationUserDataWithoutPermissionReset(java.lang.String p0, boolean p1, android.content.pm.IPackageDataObserver p2, int p3) { throw DefHit.deny("ActivityManagerService.clearApplicationUserDataWithoutPermissionReset", "android.permission.CLEAR_APP_USER_DATA"); }
    @Override public void clearOverridePermissionStates(int p0, int p1) { throw DefHit.denyMsg("ActivityManagerService.clearOverridePermissionStates", "Only root can override permissions."); }
    @Override public void closeSystemDialogs(java.lang.String p0) { throw DefHit.deny("ActivityManagerService.closeSystemDialogs", "android.permission.BROADCAST_CLOSE_SYSTEM_DIALOGS"); }
    @Override public void crashApplicationWithType(int p0, int p1, java.lang.String p2, int p3, java.lang.String p4, boolean p5, int p6) { throw DefHit.deny("ActivityManagerService.crashApplicationWithType", "android.permission.FORCE_STOP_PACKAGES"); }
    @Override public void crashApplicationWithTypeWithExtras(int p0, int p1, java.lang.String p2, int p3, java.lang.String p4, boolean p5, int p6, android.os.Bundle p7) { throw DefHit.deny("ActivityManagerService.crashApplicationWithTypeWithExtras", "android.permission.FORCE_STOP_PACKAGES"); }
    @Override public void dumpBitmapsProto(android.os.ParcelFileDescriptor p0, java.lang.String[] p1, int p2, boolean p3, java.lang.String p4) { throw DefHit.deny("ActivityManagerService.dumpBitmapsProto", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public boolean dumpHeap(java.lang.String p0, int p1, boolean p2, boolean p3, boolean p4, java.lang.String p5, java.lang.String p6, android.os.ParcelFileDescriptor p7, android.os.RemoteCallback p8) { throw DefHit.deny("ActivityManagerService.dumpHeap", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void dumpHeapFinished(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void enterSafeMode() { /* 本物と同じ答え */ }
    @Override public void finishHeavyWeightApp() { throw DefHit.deny("ActivityManagerService.finishHeavyWeightApp", "android.permission.FORCE_STOP_PACKAGES"); }
    @Override public void finishInstrumentation(android.app.IApplicationThread p0, int p1, android.os.Bundle p2) { /* 本物と同じ答え */ }
    @Override public void forceDelayBroadcastDelivery(java.lang.String p0, long p1) { throw DefHit.deny("ActivityManagerService.forceDelayBroadcastDelivery", "android.permission.DUMP"); }
    @Override public void forceStopPackage(java.lang.String p0, int p1) { throw DefHit.deny("ActivityManagerService.forceStopPackage", "android.permission.FORCE_STOP_PACKAGES"); }
    @Override public void forceStopPackageEvenWhenStopping(java.lang.String p0, int p1) { throw DefHit.deny("ActivityManagerService.forceStopPackageEvenWhenStopping", "android.permission.FORCE_STOP_PACKAGES"); }
    @Override public void frozenBinderTransactionDetected(int p0, int p1, int p2, int p3) { /* 本物と同じ答え */ }
    @Override public java.util.List<android.app.ActivityTaskManager.RootTaskInfo> getAllRootTaskInfos() { throw DefHit.deny("ActivityManagerService.getAllRootTaskInfos", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public int getBackgroundRestrictionExemptionReason(int p0) { throw DefHit.deny("ActivityManagerService.getBackgroundRestrictionExemptionReason", "android.permission.DEVICE_POWER"); }
    @Override public java.util.List<java.lang.String> getBugreportWhitelistedPackages() { throw DefHit.deny("ActivityManagerService.getBugreportWhitelistedPackages", "android.permission.MANAGE_DEBUGGING"); }
    @Override public android.app.ContentProviderHolder getContentProviderExternal(java.lang.String p0, int p1, android.os.IBinder p2, java.lang.String p3) { throw DefHit.deny("ActivityManagerService.getContentProviderExternal", "android.permission.ACCESS_CONTENT_PROVIDERS_EXTERNALLY"); }
    @Override public java.util.List<java.lang.String> getDelegatedShellPermissions() { throw DefHit.denyMsg("ActivityManagerService.getDelegatedShellPermissions", "Only the shell can get delegated permissions"); }
    @Override public int[] getDisplayIdsForStartingVisibleBackgroundUsers() { throw DefHit.deny("ActivityManagerService.getDisplayIdsForStartingVisibleBackgroundUsers", "android.permission.INTERACT_ACROSS_USERS"); }
    @Override public android.app.ActivityTaskManager.RootTaskInfo getFocusedRootTaskInfo() { throw DefHit.deny("ActivityManagerService.getFocusedRootTaskInfo", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public android.os.ParcelFileDescriptor getLifeMonitor() { throw DefHit.denyMsg("ActivityManagerService.getLifeMonitor", "Only shell can call it"); }
    @Override public int getLockTaskModeState() { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getMemoryTrimLevel() { /* 本物と同じ答え */ return (int) 0; }
    @Override public java.util.List<android.content.IntentFilter> getRegisteredIntentFilters(android.content.IIntentReceiver p0) { /* 本物と同じ答え */ return new java.util.ArrayList<>(); }
    @Override public java.util.List<android.content.pm.ApplicationInfo> getRunningExternalApplications() { /* 本物と同じ答え */ return new java.util.ArrayList<>(); }
    @Override public java.util.List<android.app.ActivityManager.ConnectionInfo> getRunningServiceConnections(android.content.ComponentName p0) { throw DefHit.deny("ActivityManagerService.getRunningServiceConnections", "android.permission.DUMP"); }
    @Override public java.lang.String getSwitchingFromUserMessage(int p0) { throw DefHit.deny("ActivityManagerService.getSwitchingFromUserMessage", "android.permission.MANAGE_USERS"); }
    @Override public java.lang.String getSwitchingToUserMessage(int p0) { throw DefHit.deny("ActivityManagerService.getSwitchingToUserMessage", "android.permission.MANAGE_USERS"); }
    @Override public android.graphics.Rect getTaskBounds(int p0) { throw DefHit.deny("ActivityManagerService.getTaskBounds", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void handleApplicationCrash(android.os.IBinder p0, android.app.ApplicationErrorReport.ParcelableCrashInfo p1) { /* 本物と同じ答え */ }
    @Override public void handleApplicationStrictModeViolation(android.os.IBinder p0, int p1, android.os.StrictMode.ViolationInfo p2) { /* 本物と同じ答え */ }
    @Override public void hang(android.os.IBinder p0, boolean p1) { throw DefHit.deny("ActivityManagerService.hang", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void holdLock(android.os.IBinder p0, int p1) { /* 本物と同じ答え */ }
    @Override public boolean isAppFreezerEnabled() { /* 本物と同じ答え */ return false; }
    @Override public boolean isAppFreezerSupported() { /* 本物と同じ答え */ return false; }
    @Override public boolean isInLockTaskMode() { /* 本物と同じ答え */ return false; }
    @Override public boolean isProcessFrozen(int p0) { throw DefHit.deny("ActivityManagerService.isProcessFrozen", "android.permission.DUMP"); }
    @Override public boolean isVrModePackageEnabled(android.content.ComponentName p0) { throw new java.lang.UnsupportedOperationException("VR mode not supported on this device!"); }
    @Override public void killAllBackgroundProcesses() { throw DefHit.deny("ActivityManagerService.killAllBackgroundProcesses", "android.permission.KILL_ALL_BACKGROUND_PROCESSES"); }
    @Override public void killApplication(java.lang.String p0, int p1, int p2, java.lang.String p3, int p4) { throw DefHit.deny("ActivityManagerService.killApplication", "@system"); }
    @Override public void killApplicationProcess(java.lang.String p0, int p1) { throw DefHit.deny("ActivityManagerService.killApplicationProcess", "@system"); }
    @Override public void killBackgroundProcesses(java.lang.String p0, int p1) { DefHit.need("ActivityManagerService.killBackgroundProcesses", "android.permission.KILL_BACKGROUND_PROCESSES");}
    @Override public void killPackageDependents(java.lang.String p0, int p1) { throw DefHit.deny("ActivityManagerService.killPackageDependents", "android.permission.KILL_UID"); }
    @Override public boolean killPids(int[] p0, java.lang.String p1, boolean p2) { throw DefHit.denyMsg("ActivityManagerService.killPids", "killPids only available to the system"); }
    @Override public boolean killProcessesBelowForeground(java.lang.String p0) { throw DefHit.denyMsg("ActivityManagerService.killProcessesBelowForeground", "killProcessesBelowForeground() only available to system"); }
    @Override public void killProcessesWhenImperceptible(int[] p0, java.lang.String p1) { throw DefHit.deny("ActivityManagerService.killProcessesWhenImperceptible", "android.permission.FORCE_STOP_PACKAGES"); }
    @Override public void killUid(int p0, int p1, java.lang.String p2) { throw DefHit.deny("ActivityManagerService.killUid", "android.permission.KILL_UID"); }
    @Override public void killUidForPermissionChange(int p0, int p1, java.lang.String p2) { throw DefHit.deny("ActivityManagerService.killUidForPermissionChange", "android.permission.KILL_UID"); }
    @Override public boolean launchBugReportHandlerApp() { throw DefHit.deny("ActivityManagerService.launchBugReportHandlerApp", "android.permission.DUMP"); }
    @Override public void logFgsApiBegin(int p0, int p1, int p2) { throw DefHit.deny("ActivityManagerService.logFgsApiBegin", "android.permission.LOG_FOREGROUND_RESOURCE_USE"); }
    @Override public void logFgsApiEnd(int p0, int p1, int p2) { throw DefHit.deny("ActivityManagerService.logFgsApiEnd", "android.permission.LOG_FOREGROUND_RESOURCE_USE"); }
    @Override public void logFgsApiStateChanged(int p0, int p1, int p2, int p3) { throw DefHit.deny("ActivityManagerService.logFgsApiStateChanged", "android.permission.LOG_FOREGROUND_RESOURCE_USE"); }
    @Override public boolean logoutUser(int p0) { throw DefHit.deny("ActivityManagerService.logoutUser", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void makePackageIdle(java.lang.String p0, int p1) { throw DefHit.deny("ActivityManagerService.makePackageIdle", "android.permission.FORCE_STOP_PACKAGES"); }
    @Override public void moveTaskToRootTask(int p0, int p1, boolean p2) { throw DefHit.deny("ActivityManagerService.moveTaskToRootTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void noteAlarmFinish(android.content.IIntentSender p0, android.os.WorkSource p1, int p2, java.lang.String p3) { throw DefHit.deny("ActivityManagerService.noteAlarmFinish", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteAlarmStart(android.content.IIntentSender p0, android.os.WorkSource p1, int p2, java.lang.String p3) { throw DefHit.deny("ActivityManagerService.noteAlarmStart", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void noteAppRestrictionEnabled(java.lang.String p0, int p1, int p2, boolean p3, int p4, java.lang.String p5, int p6, long p7) { throw DefHit.deny("ActivityManagerService.noteAppRestrictionEnabled", "android.permission.DEVICE_POWER"); }
    @Override public void noteWakeupAlarm(android.content.IIntentSender p0, android.os.WorkSource p1, int p2, java.lang.String p3, java.lang.String p4) { throw DefHit.deny("ActivityManagerService.noteWakeupAlarm", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void notifyCleartextNetwork(int p0, byte[] p1) { /* 本物と同じ答え */ }
    @Override public void notifyLockedProfile(int p0) { throw DefHit.denyMsg("ActivityManagerService.notifyLockedProfile", "Only privileged app can call notifyLockedProfile"); }
    @Override public android.os.ParcelFileDescriptor openContentUri(java.lang.String p0) { throw DefHit.denyMsg("ActivityManagerService.openContentUri", "openContentUri may only be used by vendor/system/product."); }
    @Override public void performIdleMaintenance() { throw DefHit.deny("ActivityManagerService.performIdleMaintenance", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public boolean profileControl(java.lang.String p0, int p1, boolean p2, android.app.ProfilerInfo p3, int p4) { throw DefHit.deny("ActivityManagerService.profileControl", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public android.content.pm.ParceledListSlice queryIntentComponentsForIntentSender(android.content.IIntentSender p0, int p1) { throw DefHit.deny("ActivityManagerService.queryIntentComponentsForIntentSender", "android.permission.GET_INTENT_SENDER_INTENT"); }
    @Override public android.os.IBinder refreshIntentCreatorToken(android.content.Intent p0) { throw DefHit.deny("ActivityManagerService.refreshIntentCreatorToken", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void registerAnrWarningListener(android.app.IAnrWarningCallback p0) { /* 本物と同じ答え */ }
    @Override public void registerProcessObserver(android.app.IProcessObserver p0) { throw DefHit.deny("ActivityManagerService.registerProcessObserver", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void registerStrictModeCallback(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void registerTaskStackListener(android.app.ITaskStackListener p0) { throw DefHit.deny("ActivityManagerService.registerTaskStackListener", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void registerUidFrozenStateChangedCallback(android.app.IUidFrozenStateChangedCallback p0) { DefHit.need("ActivityManagerService.registerUidFrozenStateChangedCallback", "android.permission.PACKAGE_USAGE_STATS");}
    @Override public void registerUidObserver(android.app.IUidObserver p0, int p1, int p2, java.lang.String p3) { DefHit.need("ActivityManagerService.registerUidObserver", "android.permission.PACKAGE_USAGE_STATS");}
    @Override public void registerUserSwitchObserver(android.app.IUserSwitchObserver p0, java.lang.String p1) { throw DefHit.deny("ActivityManagerService.registerUserSwitchObserver", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void removeContentProviderExternal(java.lang.String p0, android.os.IBinder p1) { throw DefHit.deny("ActivityManagerService.removeContentProviderExternal", "android.permission.ACCESS_CONTENT_PROVIDERS_EXTERNALLY"); }
    @Override public void removeContentProviderExternalAsUser(java.lang.String p0, android.os.IBinder p1, int p2) { throw DefHit.deny("ActivityManagerService.removeContentProviderExternalAsUser", "android.permission.ACCESS_CONTENT_PROVIDERS_EXTERNALLY"); }
    @Override public void removeOverridePermissionState(int p0, int p1, java.lang.String p2) { throw DefHit.denyMsg("ActivityManagerService.removeOverridePermissionState", "Only root can override permissions."); }
    @Override public boolean removeTask(int p0) { throw DefHit.deny("ActivityManagerService.removeTask", "android.permission.REMOVE_TASKS"); }
    @Override public void removeUidFromObserver(android.os.IBinder p0, java.lang.String p1, int p2) { DefHit.need("ActivityManagerService.removeUidFromObserver", "android.permission.PACKAGE_USAGE_STATS");}
    @Override public void reportStartInfoViewTimestamps(long p0, long p1) { /* 本物と同じ答え */ }
    @Override public void requestBugReport(int p0) { throw DefHit.deny("ActivityManagerService.requestBugReport", "android.permission.DUMP"); }
    @Override public void requestBugReportWithDescription(java.lang.String p0, java.lang.String p1, int p2) { throw DefHit.deny("ActivityManagerService.requestBugReportWithDescription", "android.permission.DUMP"); }
    @Override public void requestBugReportWithExtraAttachments(java.util.List<android.net.Uri> p0) { throw DefHit.deny("ActivityManagerService.requestBugReportWithExtraAttachments", "android.permission.DUMP"); }
    @Override public void requestFullBugReport() { throw DefHit.deny("ActivityManagerService.requestFullBugReport", "android.permission.DUMP"); }
    @Override public void requestInteractiveBugReport() { throw DefHit.deny("ActivityManagerService.requestInteractiveBugReport", "android.permission.DUMP"); }
    @Override public void requestInteractiveBugReportWithDescription(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("ActivityManagerService.requestInteractiveBugReportWithDescription", "android.permission.DUMP"); }
    @Override public void requestRemoteBugReport(long p0) { throw DefHit.deny("ActivityManagerService.requestRemoteBugReport", "android.permission.DUMP"); }
    @Override public void requestSystemServerHeapDump() { throw DefHit.denyMsg("ActivityManagerService.requestSystemServerHeapDump", "Only the system process is allowed to request a system heap dump"); }
    @Override public void requestTelephonyBugReport(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("ActivityManagerService.requestTelephonyBugReport", "android.permission.DUMP"); }
    @Override public void requestWifiBugReport(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("ActivityManagerService.requestWifiBugReport", "android.permission.DUMP"); }
    @Override public void resetAppErrors() { throw DefHit.deny("ActivityManagerService.resetAppErrors", "android.permission.RESET_APP_ERRORS"); }
    @Override public void resizeTask(int p0, android.graphics.Rect p1, int p2) { throw DefHit.deny("ActivityManagerService.resizeTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void restart() { throw DefHit.deny("ActivityManagerService.restart", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public int restartUserInBackground(int p0, int p1) { throw DefHit.deny("ActivityManagerService.restartUserInBackground", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void resumeAppSwitches() { throw DefHit.deny("ActivityManagerService.resumeAppSwitches", "android.permission.STOP_APP_SWITCHES"); }
    @Override public void scheduleApplicationInfoChanged(java.util.List<java.lang.String> p0, int p1) { throw DefHit.deny("ActivityManagerService.scheduleApplicationInfoChanged", "android.permission.CHANGE_CONFIGURATION"); }
    @Override public void sendIdleJobTrigger() { throw DefHit.deny("ActivityManagerService.sendIdleJobTrigger", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void setActivityController(android.app.IActivityController p0, boolean p1) { throw DefHit.deny("ActivityManagerService.setActivityController", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void setAgentApp(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("ActivityManagerService.setAgentApp", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void setAlwaysFinish(boolean p0) { throw DefHit.deny("ActivityManagerService.setAlwaysFinish", "android.permission.SET_ALWAYS_FINISH"); }
    @Override public void setDebugApp(java.lang.String p0, boolean p1, boolean p2) { throw DefHit.deny("ActivityManagerService.setDebugApp", "android.permission.SET_DEBUG_APP"); }
    @Override public void setDeterministicUidIdle(boolean p0) { /* 本物と同じ答え */ }
    @Override public void setFocusedRootTask(int p0) { throw DefHit.deny("ActivityManagerService.setFocusedRootTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void setHasTopUi(boolean p0) { throw DefHit.deny("ActivityManagerService.setHasTopUi", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void setPackageScreenCompatMode(java.lang.String p0, int p1) { throw DefHit.deny("ActivityManagerService.setPackageScreenCompatMode", "android.permission.SET_SCREEN_COMPATIBILITY"); }
    @Override public void setPersistentVrThread(int p0) { throw DefHit.deny("ActivityManagerService.setPersistentVrThread", "android.permission.RESTRICTED_VR_ACCESS"); }
    @Override public void setProcessImportant(android.os.IBinder p0, int p1, boolean p2, java.lang.String p3) { throw DefHit.deny("ActivityManagerService.setProcessImportant", "android.permission.SET_PROCESS_LIMIT"); }
    @Override public void setProcessLimit(int p0) { throw DefHit.deny("ActivityManagerService.setProcessLimit", "android.permission.SET_PROCESS_LIMIT"); }
    @Override public boolean setProcessMemoryTrimLevel(java.lang.String p0, int p1, int p2) { throw DefHit.denyMsg("ActivityManagerService.setProcessMemoryTrimLevel", "Only shell can call it"); }
    @Override public void setRenderThread(int p0) { /* 本物と同じ答え */ }
    @Override public void setRequestedOrientation(android.os.IBinder p0, int p1) { /* 本物と同じ答え */ }
    @Override public void setStopUserOnSwitch(int p0) { throw DefHit.deny("ActivityManagerService.setStopUserOnSwitch", "android.permission.MANAGE_USERS"); }
    @Override public void setTaskResizeable(int p0, int p1) { /* 本物と同じ答え */ }
    @Override public void setThemeOverlayReady(int p0) { throw DefHit.deny("ActivityManagerService.setThemeOverlayReady", "android.permission.SET_THEME_OVERLAY_CONTROLLER_READY"); }
    @Override public void setUserIsMonkey(boolean p0) { throw DefHit.denyMsg("ActivityManagerService.setUserIsMonkey", "Only an instrumentation process with a UiAutomation can call setUserIsMonkey"); }
    @Override public void showBootMessage(java.lang.CharSequence p0, boolean p1) { throw DefHit.deny("ActivityManagerService.showBootMessage", "@system"); }
    @Override public void showWaitingForDebugger(android.app.IApplicationThread p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public boolean shutdown(int p0) { throw DefHit.deny("ActivityManagerService.shutdown", "android.permission.SHUTDOWN"); }
    @Override public void signalPersistentProcesses(int p0) { throw DefHit.deny("ActivityManagerService.signalPersistentProcesses", "android.permission.SIGNAL_PERSISTENT_PROCESSES"); }
    @Override public int startActivityFromRecents(int p0, android.os.Bundle p1) { throw DefHit.deny("ActivityManagerService.startActivityFromRecents", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public boolean startBinderTracking() { throw DefHit.deny("ActivityManagerService.startBinderTracking", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void startConfirmDeviceCredentialIntent(android.content.Intent p0, android.os.Bundle p1) { /* 本物と同じ答え */ }
    @Override public void startDelegateShellPermissionIdentity(int p0, java.lang.String[] p1) { throw DefHit.denyMsg("ActivityManagerService.startDelegateShellPermissionIdentity", "Only the shell can delegate its permissions"); }
    @Override public boolean startInstrumentation(android.content.ComponentName p0, java.lang.String p1, int p2, android.os.Bundle p3, android.app.IInstrumentationWatcher p4, android.app.IUiAutomationConnection p5, int p6, java.lang.String p7) { /* 本物と同じ答え */ return false; }
    @Override public boolean startProfile(int p0) { throw DefHit.deny("ActivityManagerService.startProfile", "android.permission.MANAGE_USERS"); }
    @Override public boolean startProfileWithListener(int p0, android.os.IProgressListener p1) { throw DefHit.deny("ActivityManagerService.startProfileWithListener", "android.permission.MANAGE_USERS"); }
    @Override public void startSystemLockTaskMode(int p0) { throw DefHit.deny("ActivityManagerService.startSystemLockTaskMode", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public boolean startUserInBackgroundVisibleOnDisplay(int p0, int p1, android.os.IProgressListener p2) { throw DefHit.deny("ActivityManagerService.startUserInBackgroundVisibleOnDisplay", "android.permission.INTERACT_ACROSS_USERS"); }
    @Override public boolean startUserInBackgroundWithListener(int p0, android.os.IProgressListener p1) { throw DefHit.deny("ActivityManagerService.startUserInBackgroundWithListener", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public boolean startUserInForegroundWithListener(int p0, android.os.IProgressListener p1) { throw DefHit.deny("ActivityManagerService.startUserInForegroundWithListener", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void stopAppForUser(java.lang.String p0, int p1) { throw DefHit.deny("ActivityManagerService.stopAppForUser", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public void stopAppSwitches() { throw DefHit.deny("ActivityManagerService.stopAppSwitches", "android.permission.STOP_APP_SWITCHES"); }
    @Override public boolean stopBinderTrackingAndDump(android.os.ParcelFileDescriptor p0) { throw DefHit.deny("ActivityManagerService.stopBinderTrackingAndDump", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void stopDelegateShellPermissionIdentity() { throw DefHit.denyMsg("ActivityManagerService.stopDelegateShellPermissionIdentity", "Only the shell can delegate its permissions"); }
    @Override public boolean stopProfile(int p0) { throw DefHit.deny("ActivityManagerService.stopProfile", "android.permission.MANAGE_USERS"); }
    @Override public int stopUser(int p0, boolean p1, android.app.IStopUserCallback p2) { throw DefHit.deny("ActivityManagerService.stopUser", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public int stopUserExceptCertainProfiles(int p0, boolean p1, android.app.IStopUserCallback p2) { throw DefHit.deny("ActivityManagerService.stopUserExceptCertainProfiles", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public int stopUserWithCallback(int p0, android.app.IStopUserCallback p1) { throw DefHit.deny("ActivityManagerService.stopUserWithCallback", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public int stopUserWithDelayedLocking(int p0, android.app.IStopUserCallback p1) { throw DefHit.deny("ActivityManagerService.stopUserWithDelayedLocking", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void suppressResizeConfigChanges(boolean p0) { throw DefHit.deny("ActivityManagerService.suppressResizeConfigChanges", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public void unbindBackupAgent(android.content.pm.ApplicationInfo p0) { throw DefHit.deny("ActivityManagerService.unbindBackupAgent", "android.permission.CONFIRM_FULL_BACKUP"); }
    @Override public void unhandledBack() { throw DefHit.deny("ActivityManagerService.unhandledBack", "android.permission.FORCE_BACK"); }
    @Override public boolean unlockUser(int p0, byte[] p1, byte[] p2, android.os.IProgressListener p3) { throw DefHit.deny("ActivityManagerService.unlockUser", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public boolean unlockUser2(int p0, android.os.IProgressListener p1) { throw DefHit.deny("ActivityManagerService.unlockUser2", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void unregisterAnrWarningListener(android.app.IAnrWarningCallback p0) { /* 本物と同じ答え */ }
    @Override public void unregisterProcessObserver(android.app.IProcessObserver p0) { /* 本物と同じ答え */ }
    @Override public void unregisterTaskStackListener(android.app.ITaskStackListener p0) { throw DefHit.deny("ActivityManagerService.unregisterTaskStackListener", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void unregisterUidFrozenStateChangedCallback(android.app.IUidFrozenStateChangedCallback p0) { DefHit.need("ActivityManagerService.unregisterUidFrozenStateChangedCallback", "android.permission.PACKAGE_USAGE_STATS");}
    @Override public void unregisterUidObserver(android.app.IUidObserver p0) { /* 本物と同じ答え */ }
    @Override public void unregisterUserSwitchObserver(android.app.IUserSwitchObserver p0) { /* 本物と同じ答え */ }
    @Override public void unstableProviderDied(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void updateLockTaskPackages(int p0, java.lang.String[] p1) { throw DefHit.deny("ActivityManagerService.updateLockTaskPackages", "android.permission.UPDATE_LOCK_TASK_PACKAGES"); }
    @Override public boolean updateMccMncConfiguration(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("ActivityManagerService.updateMccMncConfiguration", "android.permission.CHANGE_CONFIGURATION"); }
    @Override public void updatePersistentConfiguration(android.content.res.Configuration p0) { throw DefHit.deny("ActivityManagerService.updatePersistentConfiguration", "android.permission.CHANGE_CONFIGURATION"); }
    @Override public void updatePersistentConfigurationWithAttribution(android.content.res.Configuration p0, java.lang.String p1, java.lang.String p2) { throw DefHit.deny("ActivityManagerService.updatePersistentConfigurationWithAttribution", "android.permission.CHANGE_CONFIGURATION"); }
    @Override public void updateServiceBindings(java.util.List<android.app.BindUpdateInfo> p0) { /* 本物と同じ答え */ }
    @Override public void updateServiceGroup(android.app.IServiceConnection p0, int p1, int p2) { /* 本物と同じ答え */ }
    @Override public void waitForBroadcastBarrier() { throw DefHit.deny("ActivityManagerService.waitForBroadcastBarrier", "android.permission.DUMP"); }
    @Override public void waitForBroadcastIdle() { throw DefHit.deny("ActivityManagerService.waitForBroadcastIdle", "android.permission.DUMP"); }
    @Override public void waitForNetworkStateUpdate(long p0) { /* 本物と同じ答え */ }
}
