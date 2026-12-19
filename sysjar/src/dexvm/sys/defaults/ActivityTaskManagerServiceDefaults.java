package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ActivityTaskManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ActivityTaskManagerServiceDefaults extends android.app.IActivityTaskManager.Stub {
    protected ActivityTaskManagerServiceDefaults() { super(); }
    protected ActivityTaskManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void alwaysShowUnsupportedCompileSdkWarning(android.content.ComponentName p0) { /* 本物と同じ答え */ }
    @Override public boolean canBeUniversalResizeable(android.content.pm.ApplicationInfo p0) { /* 本物と同じ答え */ return false; }
    @Override public void cancelTaskWindowTransition(int p0) { throw DefHit.deny("ActivityTaskManagerService.cancelTaskWindowTransition", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void clearLaunchParamsForPackages(java.util.List<java.lang.String> p0) { throw DefHit.deny("ActivityTaskManagerService.clearLaunchParamsForPackages", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void detachNavigationBarFromApp(android.os.IBinder p0) { throw DefHit.deny("ActivityTaskManagerService.detachNavigationBarFromApp", "android.permission.CONTROL_REMOTE_APP_TRANSITION_ANIMATIONS"); }
    @Override public void finishVoiceTask(android.service.voice.IVoiceInteractionSession p0) { /* 本物と同じ答え */ }
    @Override public void focusTopTask(int p0) { throw DefHit.deny("ActivityTaskManagerService.focusTopTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public java.util.List<android.app.ActivityTaskManager.RootTaskInfo> getAllRootTaskInfos() { throw DefHit.deny("ActivityTaskManagerService.getAllRootTaskInfos", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public java.util.List<android.app.ActivityTaskManager.RootTaskInfo> getAllRootTaskInfosOnDisplay(int p0) { throw DefHit.deny("ActivityTaskManagerService.getAllRootTaskInfosOnDisplay", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public android.os.Bundle getAssistContextExtras(int p0) { throw DefHit.deny("ActivityTaskManagerService.getAssistContextExtras", "android.permission.GET_TOP_ACTIVITY_INFO"); }
    @Override public java.lang.String getDestinationPackage(java.lang.String p0) { throw DefHit.deny("ActivityTaskManagerService.getDestinationPackage", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public android.app.ActivityTaskManager.RootTaskInfo getFocusedRootTaskInfo() { throw DefHit.deny("ActivityTaskManagerService.getFocusedRootTaskInfo", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public boolean getPackageAskScreenCompat(java.lang.String p0) { /* 本物と同じ答え */ return false; }
    @Override public android.app.ActivityTaskManager.RootTaskInfo getRootTaskInfo(int p0, int p1) { throw DefHit.deny("ActivityTaskManagerService.getRootTaskInfo", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public android.app.ActivityTaskManager.RootTaskInfo getRootTaskInfoOnDisplay(int p0, int p1, int p2) { throw DefHit.deny("ActivityTaskManagerService.getRootTaskInfoOnDisplay", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public android.graphics.Rect getTaskBounds(int p0) { throw DefHit.deny("ActivityTaskManagerService.getTaskBounds", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public android.window.ITaskSnapshotManager getTaskSnapshotManager() { throw DefHit.deny("ActivityTaskManagerService.getTaskSnapshotManager", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public java.lang.String getVoiceInteractorPackageName(android.os.IBinder p0) { /* 本物と同じ答え */ return null; }
    @Override public android.window.IWindowOrganizerController getWindowOrganizerController() { /* 本物と同じ答え */ return null; }
    @Override public boolean isInLockTaskMode() { /* 本物と同じ答え */ return false; }
    @Override public boolean isTopActivityImmersive() { /* 本物と同じ答え */ return false; }
    @Override public void keyguardGoingAway(int p0) { throw DefHit.deny("ActivityTaskManagerService.keyguardGoingAway", "android.permission.CONTROL_KEYGUARD"); }
    @Override public void moveRootTaskToDisplay(int p0, int p1) { throw DefHit.deny("ActivityTaskManagerService.moveRootTaskToDisplay", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void moveRootTaskToDisplayOnTopOrBottom(int p0, int p1, boolean p2) { throw DefHit.deny("ActivityTaskManagerService.moveRootTaskToDisplayOnTopOrBottom", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void moveTaskToRootTask(int p0, int p1, boolean p2) { throw DefHit.deny("ActivityTaskManagerService.moveTaskToRootTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void onPictureInPictureUiStateChanged(android.app.PictureInPictureUiState p0, int p1) { throw DefHit.deny("ActivityTaskManagerService.onPictureInPictureUiStateChanged", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void onSplashScreenViewCopyFinished(int p0, android.window.SplashScreenView.SplashScreenViewParcelable p1) { throw DefHit.deny("ActivityTaskManagerService.onSplashScreenViewCopyFinished", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public void preloadRecentsActivity(android.content.Intent p0) { throw DefHit.deny("ActivityTaskManagerService.preloadRecentsActivity", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void rebuildSystemLockTaskPinnedMode() { throw DefHit.deny("ActivityTaskManagerService.rebuildSystemLockTaskPinnedMode", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public boolean registerBackgroundActivityStartCallback(android.os.IBinder p0) { /* 登録はできる（裏からの起動を止めることは無いので呼ばれない） */ return true; }
    @Override public void registerRemoteAnimationForNextActivityStart(java.lang.String p0, android.view.RemoteAnimationAdapter p1, android.os.IBinder p2) { throw DefHit.deny("ActivityTaskManagerService.registerRemoteAnimationForNextActivityStart", "android.permission.CONTROL_REMOTE_APP_TRANSITION_ANIMATIONS"); }
    @Override public void registerRemoteAnimationsForDisplay(int p0, android.view.RemoteAnimationDefinition p1) { throw DefHit.deny("ActivityTaskManagerService.registerRemoteAnimationsForDisplay", "android.permission.CONTROL_REMOTE_APP_TRANSITION_ANIMATIONS"); }
    @Override public void registerTaskStackListener(android.app.ITaskStackListener p0) { throw DefHit.deny("ActivityTaskManagerService.registerTaskStackListener", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void releaseSomeActivities(android.app.IApplicationThread p0) { /* 本物と同じ答え */ }
    @Override public void removeAllVisibleRecentTasks() { throw DefHit.deny("ActivityTaskManagerService.removeAllVisibleRecentTasks", "android.permission.REMOVE_TASKS"); }
    @Override public void removeRootTasksInWindowingModes(int[] p0) { throw DefHit.deny("ActivityTaskManagerService.removeRootTasksInWindowingModes", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void removeRootTasksWithActivityTypes(int[] p0) { throw DefHit.deny("ActivityTaskManagerService.removeRootTasksWithActivityTypes", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public boolean removeTask(int p0) { throw DefHit.deny("ActivityTaskManagerService.removeTask", "android.permission.REMOVE_TASKS"); }
    @Override public void reportAssistContextExtras(android.os.IBinder p0, android.os.Bundle p1, android.app.assist.AssistStructure p2, android.app.assist.AssistContent p3, android.net.Uri p4) { /* 本物と同じ答え */ }
    @Override public void reportHandoffActivityData(android.os.IBinder p0, java.util.List<android.app.HandoffActivityData> p1) { /* 本物と同じ答え */ }
    @Override public boolean requestAssistContextExtras(int p0, android.app.IAssistDataReceiver p1, android.os.Bundle p2, android.os.IBinder p3, boolean p4, boolean p5) { throw DefHit.deny("ActivityTaskManagerService.requestAssistContextExtras", "android.permission.GET_TOP_ACTIVITY_INFO"); }
    @Override public boolean requestAssistDataForTask(android.app.IAssistDataReceiver p0, int p1, java.lang.String p2, java.lang.String p3, boolean p4) { throw DefHit.deny("ActivityTaskManagerService.requestAssistDataForTask", "android.permission.GET_TOP_ACTIVITY_INFO"); }
    @Override public boolean requestAutofillData(android.app.IAssistDataReceiver p0, android.os.Bundle p1, android.os.IBinder p2, int p3) { throw DefHit.deny("ActivityTaskManagerService.requestAutofillData", "android.permission.GET_TOP_ACTIVITY_INFO"); }
    @Override public void requestOpenInBrowserEducation(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void resizeTask(int p0, android.graphics.Rect p1, int p2) { throw DefHit.deny("ActivityTaskManagerService.resizeTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void resumeAppSwitches() { throw DefHit.deny("ActivityTaskManagerService.resumeAppSwitches", "android.permission.STOP_APP_SWITCHES"); }
    @Override public void setActivityController(android.app.IActivityController p0, boolean p1) { throw DefHit.deny("ActivityTaskManagerService.setActivityController", "android.permission.SET_ACTIVITY_WATCHER"); }
    @Override public void setFocusedRootTask(int p0) { throw DefHit.deny("ActivityTaskManagerService.setFocusedRootTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void setFocusedTask(int p0) { throw DefHit.deny("ActivityTaskManagerService.setFocusedTask", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void setFrontActivityScreenCompatMode(int p0) { throw DefHit.deny("ActivityTaskManagerService.setFrontActivityScreenCompatMode", "android.permission.SET_SCREEN_COMPATIBILITY"); }
    @Override public void setLockScreenShown(boolean p0, boolean p1) { throw DefHit.deny("ActivityTaskManagerService.setLockScreenShown", "android.permission.DEVICE_POWER"); }
    @Override public void setPackageAskScreenCompat(java.lang.String p0, boolean p1) { throw DefHit.deny("ActivityTaskManagerService.setPackageAskScreenCompat", "android.permission.SET_SCREEN_COMPATIBILITY"); }
    @Override public void setPackageScreenCompatMode(java.lang.String p0, int p1) { throw DefHit.deny("ActivityTaskManagerService.setPackageScreenCompatMode", "android.permission.SET_SCREEN_COMPATIBILITY"); }
    @Override public void setPersistentVrThread(int p0) { throw DefHit.deny("ActivityTaskManagerService.setPersistentVrThread", "android.permission.RESTRICTED_VR_ACCESS"); }
    @Override public void setRunningRemoteTransitionDelegate(android.os.IBinder p0) { throw DefHit.deny("ActivityTaskManagerService.setRunningRemoteTransitionDelegate", "android.permission.CONTROL_REMOTE_APP_TRANSITION_ANIMATIONS"); }
    @Override public boolean setTaskIsPerceptible(int p0, boolean p1) { throw DefHit.deny("ActivityTaskManagerService.setTaskIsPerceptible", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void setTaskResizeable(int p0, int p1) { /* 本物と同じ答え */ }
    @Override public void setVoiceKeepAwake(android.service.voice.IVoiceInteractionSession p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void setVrThread(int p0) { throw new java.lang.UnsupportedOperationException("VR mode not supported on this device!"); }
    @Override public boolean simulateTouchDisplay(int p0) { throw DefHit.deny("ActivityTaskManagerService.simulateTouchDisplay", "android.permission.START_TASKS_FROM_RECENTS"); }
    @Override public int startActivityAsCaller(android.app.IApplicationThread p0, java.lang.String p1, android.content.Intent p2, java.lang.String p3, android.os.IBinder p4, java.lang.String p5, int p6, int p7, android.app.ProfilerInfo p8, android.os.Bundle p9, boolean p10, int p11) { throw DefHit.denyMsg("ActivityTaskManagerService.startActivityAsCaller", "Must be called from an activity that is declared in the android package"); }
    @Override public int startActivityFromGameSession(android.app.IApplicationThread p0, java.lang.String p1, java.lang.String p2, int p3, int p4, android.content.Intent p5, int p6, int p7) { throw DefHit.deny("ActivityTaskManagerService.startActivityFromGameSession", "android.permission.MANAGE_GAME_ACTIVITY"); }
    @Override public int startActivityFromRecents(int p0, android.os.Bundle p1) { throw DefHit.deny("ActivityTaskManagerService.startActivityFromRecents", "android.permission.START_TASKS_FROM_RECENTS"); }
    @Override public int startAssistantActivity(java.lang.String p0, java.lang.String p1, int p2, int p3, android.content.Intent p4, java.lang.String p5, android.os.Bundle p6, int p7) { throw DefHit.deny("ActivityTaskManagerService.startAssistantActivity", "android.permission.BIND_VOICE_INTERACTION"); }
    @Override public android.window.BackNavigationInfo startBackNavigation(android.os.RemoteCallback p0, android.window.BackAnimationAdapter p1) { throw DefHit.deny("ActivityTaskManagerService.startBackNavigation", "android.permission.START_TASKS_FROM_RECENTS"); }
    @Override public boolean startNextMatchingActivity(android.os.IBinder p0, android.content.Intent p1, android.os.Bundle p2) { /* 本物と同じ答え */ return false; }
    @Override public boolean startPredictiveBackAnimation() { throw DefHit.deny("ActivityTaskManagerService.startPredictiveBackAnimation", "android.permission.START_TASKS_FROM_RECENTS"); }
    @Override public void startSystemLockTaskMode(int p0) { throw DefHit.deny("ActivityTaskManagerService.startSystemLockTaskMode", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public int startVoiceActivity(java.lang.String p0, java.lang.String p1, int p2, int p3, android.content.Intent p4, java.lang.String p5, android.service.voice.IVoiceInteractionSession p6, com.android.internal.app.IVoiceInteractor p7, int p8, android.app.ProfilerInfo p9, android.os.Bundle p10, int p11) { throw DefHit.deny("ActivityTaskManagerService.startVoiceActivity", "android.permission.BIND_VOICE_INTERACTION"); }
    @Override public void stopAppSwitches() { throw DefHit.deny("ActivityTaskManagerService.stopAppSwitches", "android.permission.STOP_APP_SWITCHES"); }
    @Override public void stopSystemLockTaskMode() { throw DefHit.deny("ActivityTaskManagerService.stopSystemLockTaskMode", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void suppressResizeConfigChanges(boolean p0) { throw DefHit.deny("ActivityTaskManagerService.suppressResizeConfigChanges", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public void unhandledBack() { throw DefHit.deny("ActivityTaskManagerService.unhandledBack", "android.permission.FORCE_BACK"); }
    @Override public void unregisterBackgroundActivityStartCallback(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void unregisterTaskStackListener(android.app.ITaskStackListener p0) { throw DefHit.deny("ActivityTaskManagerService.unregisterTaskStackListener", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public boolean updateConfiguration(android.content.res.Configuration p0) { throw DefHit.deny("ActivityTaskManagerService.updateConfiguration", "android.permission.CHANGE_CONFIGURATION"); }
    @Override public void updateLockTaskFeatures(int p0, int p1) { throw DefHit.deny("ActivityTaskManagerService.updateLockTaskFeatures", "android.permission.UPDATE_LOCK_TASK_PACKAGES"); }
    @Override public void updateLockTaskPackages(int p0, java.lang.String[] p1) { throw DefHit.deny("ActivityTaskManagerService.updateLockTaskPackages", "android.permission.UPDATE_LOCK_TASK_PACKAGES"); }
}
