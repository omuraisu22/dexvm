package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（WindowManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class WindowManagerServiceDefaults extends android.view.IWindowManager.Stub {
    protected WindowManagerServiceDefaults() { super(); }
    protected WindowManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public android.view.SurfaceControl addShellRoot(int p0, android.view.IWindow p1, int p2) { throw DefHit.deny("WindowManagerService.addShellRoot", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public boolean addToSurfaceSyncGroup(android.os.IBinder p0, boolean p1, android.window.ISurfaceSyncGroupCompletedListener p2, android.window.AddToSurfaceSyncGroupResult p3) { /* 本物と同じ答え */ return false; }
    @Override public void addWindowToken(android.os.IBinder p0, int p1, int p2, android.os.Bundle p3) { throw DefHit.deny("WindowManagerService.addWindowToken", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public android.window.WindowContextInfo attachWindowContextToWindowToken(android.app.IApplicationThread p0, android.os.IBinder p1, android.os.IBinder p2) { /* 本物と同じ答え */ return null; }
    @Override public void captureDisplay(int p0, android.window.ScreenCaptureInternal.CaptureArgs p1, android.window.ScreenCaptureInternal.ScreenCaptureListener p2) { throw DefHit.deny("WindowManagerService.captureDisplay", "android.permission.READ_FRAME_BUFFER"); }
    @Override public void clearForcedDisplayDensityForUser(int p0, int p1) { throw DefHit.deny("WindowManagerService.clearForcedDisplayDensityForUser", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void clearForcedDisplaySize(int p0) { throw DefHit.deny("WindowManagerService.clearForcedDisplaySize", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public boolean clearWindowContentFrameStats(android.os.IBinder p0) { throw DefHit.deny("WindowManagerService.clearWindowContentFrameStats", "android.permission.FRAME_STATS"); }
    @Override public void closeSystemDialogs(java.lang.String p0) { throw DefHit.deny("WindowManagerService.closeSystemDialogs", "android.permission.BROADCAST_CLOSE_SYSTEM_DIALOGS"); }
    @Override public android.view.InputChannel createInputConsumer(android.os.IBinder p0, java.lang.String p1, int p2) { throw DefHit.deny("WindowManagerService.createInputConsumer", "android.permission.INPUT_CONSUMER"); }
    @Override public boolean destroyInputConsumer(android.os.IBinder p0, int p1) { throw DefHit.deny("WindowManagerService.destroyInputConsumer", "android.permission.INPUT_CONSUMER"); }
    @Override public void detachWindowContext(android.os.IBinder p0) { throw DefHit.deny("WindowManagerService.detachWindowContext", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public void disableKeyguard(android.os.IBinder p0, java.lang.String p1, int p2) { DefHit.need("WindowManagerService.disableKeyguard", "android.permission.DISABLE_KEYGUARD");}
    @Override public void dismissKeyguard(com.android.internal.policy.IKeyguardDismissCallback p0, java.lang.CharSequence p1) { throw DefHit.deny("WindowManagerService.dismissKeyguard", "android.permission.CONTROL_KEYGUARD"); }
    @Override public void dispatchScrollToTop(int p0, int p1, int p2) { throw DefHit.deny("WindowManagerService.dispatchScrollToTop", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void endProlongedAnimations() { /* 本物と同じ答え */ }
    @Override public void freezeDisplayRotation(int p0, int p1, java.lang.String p2) { throw DefHit.deny("WindowManagerService.freezeDisplayRotation", "android.permission.SET_ORIENTATION"); }
    @Override public void freezeRotation(int p0, java.lang.String p1) { throw DefHit.deny("WindowManagerService.freezeRotation", "android.permission.SET_ORIENTATION"); }
    @Override public android.graphics.Region getCurrentImeTouchRegion() { throw DefHit.deny("WindowManagerService.getCurrentImeTouchRegion", "android.permission.RESTRICTED_VR_ACCESS"); }
    @Override public int getDisplayEngagementMode(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getDisplayImePolicy(int p0) { throw DefHit.deny("WindowManagerService.getDisplayImePolicy", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public boolean getIgnoreOrientationRequest(int p0) { /* 本物と同じ答え */ return false; }
    @Override public int getRemoveContentMode(int p0) { throw DefHit.deny("WindowManagerService.getRemoveContentMode", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void getStableInsets(int p0, android.graphics.Rect p1) { /* 本物と同じ答え */ }
    @Override public java.lang.String[] getSupportedDisplayHashAlgorithms() { /* 本物と同じ答え */ return new java.lang.String[0]; }
    @Override public android.view.WindowContentFrameStats getWindowContentFrameStats(android.os.IBinder p0) { throw DefHit.deny("WindowManagerService.getWindowContentFrameStats", "android.permission.FRAME_STATS"); }
    @Override public void hideTransientBars(int p0) { throw DefHit.deny("WindowManagerService.hideTransientBars", "android.permission.STATUS_BAR"); }
    @Override public void holdLock(android.os.IBinder p0, int p1) { /* 本物と同じ答え */ }
    @Override public boolean isEligibleForDesktopMode(int p0) { throw DefHit.deny("WindowManagerService.isEligibleForDesktopMode", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public boolean isGlobalKey(int p0) { /* 本物と同じ答え */ return false; }
    @Override public boolean isLayerTracing() { throw DefHit.deny("WindowManagerService.isLayerTracing", "android.permission.DUMP"); }
    @Override public boolean isLetterboxBackgroundMultiColored() { /* 本物と同じ答え */ return false; }
    @Override public boolean isTaskSnapshotSupported() { /* 本物と同じ答え */ return false; }
    @Override public boolean isTransitionTraceEnabled() { /* 本物と同じ答え */ return false; }
    @Override public boolean isViewServerRunning() { /* 本物と同じ答え */ return false; }
    @Override public boolean isWindowToken(android.os.IBinder p0) { /* 本物と同じ答え */ return false; }
    @Override public boolean isWindowTraceEnabled() { /* 本物と同じ答え */ return false; }
    @Override public void lockNow(android.os.Bundle p0) { /* 本物と同じ答え */ }
    @Override public void markSurfaceSyncGroupReady(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public boolean mirrorDisplay(int p0, android.view.SurfaceControl p1) { throw DefHit.deny("WindowManagerService.mirrorDisplay", "android.permission.READ_FRAME_BUFFER"); }
    @Override public android.view.SurfaceControl mirrorWallpaperSurface(int p0) { /* 本物と同じ答え */ return null; }
    @Override public java.util.List<android.content.ComponentName> notifyScreenshotListeners(int p0) { throw DefHit.deny("WindowManagerService.notifyScreenshotListeners", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void onNotificationShadeExpanded(android.os.IBinder p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void overridePendingAppTransitionMultiThumbFuture(android.view.IAppTransitionAnimationSpecsFuture p0, android.os.IRemoteCallback p1, boolean p2, int p3) { /* 本物と同じ答え */ }
    @Override public void overridePendingAppTransitionRemote(android.view.RemoteAnimationAdapter p0, int p1) { /* 本物と同じ答え */ }
    @Override public void reenableKeyguard(android.os.IBinder p0, int p1) { DefHit.need("WindowManagerService.reenableKeyguard", "android.permission.DISABLE_KEYGUARD");}
    @Override public void refreshScreenCaptureDisabled() { throw DefHit.denyMsg("WindowManagerService.refreshScreenCaptureDisabled", "Only system can call refreshScreenCaptureDisabled."); }
    @Override public void registerDecorViewGestureListener(android.view.IDecorViewGestureListener p0, int p1) { throw DefHit.deny("WindowManagerService.registerDecorViewGestureListener", "android.permission.MONITOR_INPUT"); }
    @Override public void registerDisplayEngagementModeCallback(android.window.IDisplayEngagementModeCallback p0) { /* 本物と同じ答え */ }
    @Override public void registerDisplayFoldListener(android.view.IDisplayFoldListener p0) { /* 本物と同じ答え */ }
    @Override public void registerEngagementControlRequestConsumer(android.window.IEngagementControlRequestConsumer p0) { throw DefHit.deny("WindowManagerService.registerEngagementControlRequestConsumer", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void registerPinnedTaskListener(int p0, android.view.IPinnedTaskListener p1) { /* 本物と同じ答え */ }
    @Override public boolean registerScreenRecordingCallback(android.window.IScreenRecordingCallback p0) { /* 本物と同じ答え */ return false; }
    @Override public void registerShortcutKey(long p0, com.android.internal.policy.IShortcutService p1) { throw DefHit.deny("WindowManagerService.registerShortcutKey", "android.permission.REGISTER_WINDOW_MANAGER_LISTENERS"); }
    @Override public void registerSystemGestureExclusionListener(android.view.ISystemGestureExclusionListener p0, int p1) { /* 本物と同じ答え */ }
    @Override public void registerTaskFpsCallback(int p0, android.window.ITaskFpsCallback p1) { throw DefHit.deny("WindowManagerService.registerTaskFpsCallback", "android.permission.ACCESS_FPS_COUNTER"); }
    @Override public boolean registerWallpaperVisibilityListener(android.view.IWallpaperVisibilityListener p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public void removeRotationWatcher(android.view.IRotationWatcher p0) { /* 本物と同じ答え */ }
    @Override public void removeWindowToken(android.os.IBinder p0, int p1) { throw DefHit.deny("WindowManagerService.removeWindowToken", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public boolean replaceContentOnDisplay(int p0, android.view.SurfaceControl p1) { throw DefHit.deny("WindowManagerService.replaceContentOnDisplay", "android.permission.ACCESS_SURFACE_FLINGER"); }
    @Override public void requestAppKeyboardShortcuts(com.android.internal.os.IResultReceiver p0, int p1) { throw DefHit.deny("WindowManagerService.requestAppKeyboardShortcuts", "android.permission.REGISTER_WINDOW_MANAGER_LISTENERS"); }
    @Override public void requestEngagementControlState(android.os.IBinder p0, int p1) { /* 本物と同じ答え */ }
    @Override public void requestImeKeyboardShortcuts(com.android.internal.os.IResultReceiver p0, int p1) { throw DefHit.deny("WindowManagerService.requestImeKeyboardShortcuts", "android.permission.REGISTER_WINDOW_MANAGER_LISTENERS"); }
    @Override public void requestScrollCapture(int p0, android.os.IBinder p1, int p2, android.view.IScrollCaptureResponseListener p3) { throw DefHit.deny("WindowManagerService.requestScrollCapture", "android.permission.READ_FRAME_BUFFER"); }
    @Override public void saveWindowTraceToFile() { /* 本物と同じ答え */ }
    @Override public android.graphics.Bitmap screenshotWallpaper() { throw DefHit.deny("WindowManagerService.screenshotWallpaper", "android.permission.READ_FRAME_BUFFER"); }
    @Override public void setActiveTransactionTracing(boolean p0) { throw DefHit.deny("WindowManagerService.setActiveTransactionTracing", "android.permission.DUMP"); }
    @Override public void setAnimationScale(int p0, float p1) { throw DefHit.deny("WindowManagerService.setAnimationScale", "android.permission.SET_ANIMATION_SCALE"); }
    @Override public void setAnimationScales(float[] p0) { throw DefHit.deny("WindowManagerService.setAnimationScales", "android.permission.SET_ANIMATION_SCALE"); }
    @Override public void setConfigurationChangeSettingsForUser(java.util.List<android.window.ConfigurationChangeSetting> p0, int p1) { throw DefHit.deny("WindowManagerService.setConfigurationChangeSettingsForUser", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setDeviceStateAutoRotateSetting(int p0, boolean p1) { throw DefHit.deny("WindowManagerService.setDeviceStateAutoRotateSetting", "android.permission.SET_ORIENTATION"); }
    @Override public void setDisplayChangeWindowController(android.view.IDisplayChangeWindowController p0) { throw DefHit.deny("WindowManagerService.setDisplayChangeWindowController", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void setDisplayEngagementMode(int p0, int p1) { throw DefHit.deny("WindowManagerService.setDisplayEngagementMode", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void setDisplayHashThrottlingEnabled(boolean p0) { throw DefHit.deny("WindowManagerService.setDisplayHashThrottlingEnabled", "android.permission.READ_FRAME_BUFFER"); }
    @Override public void setDisplayImePolicy(int p0, int p1) { throw DefHit.deny("WindowManagerService.setDisplayImePolicy", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void setDisplayWindowInsetsController(int p0, android.view.IDisplayWindowInsetsController p1) { throw DefHit.deny("WindowManagerService.setDisplayWindowInsetsController", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public void setEventDispatching(boolean p0) { throw DefHit.deny("WindowManagerService.setEventDispatching", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public void setFixedToUserRotation(int p0, int p1) { throw DefHit.deny("WindowManagerService.setFixedToUserRotation", "android.permission.SET_ORIENTATION"); }
    @Override public void setForcedDisplayDensityForUser(int p0, int p1, int p2) { throw DefHit.deny("WindowManagerService.setForcedDisplayDensityForUser", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setForcedDisplayDensityRatio(int p0, float p1, int p2) { throw DefHit.deny("WindowManagerService.setForcedDisplayDensityRatio", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setForcedDisplayScalingMode(int p0, int p1) { throw DefHit.deny("WindowManagerService.setForcedDisplayScalingMode", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setForcedDisplaySize(int p0, int p1, int p2) { throw DefHit.deny("WindowManagerService.setForcedDisplaySize", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setGlobalDragListener(android.window.IGlobalDragListener p0) { throw DefHit.deny("WindowManagerService.setGlobalDragListener", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void setIgnoreOrientationRequest(int p0, boolean p1) { throw DefHit.deny("WindowManagerService.setIgnoreOrientationRequest", "android.permission.SET_ORIENTATION"); }
    @Override public void setLayerTracing(boolean p0) { throw DefHit.deny("WindowManagerService.setLayerTracing", "android.permission.DUMP"); }
    @Override public void setLayerTracingFlags(int p0) { throw DefHit.deny("WindowManagerService.setLayerTracingFlags", "android.permission.DUMP"); }
    @Override public void setNavBarVirtualKeyHapticFeedbackEnabled(boolean p0) { throw DefHit.deny("WindowManagerService.setNavBarVirtualKeyHapticFeedbackEnabled", "android.permission.STATUS_BAR"); }
    @Override public void setRecentsAppBehindSystemBars(boolean p0) { throw DefHit.deny("WindowManagerService.setRecentsAppBehindSystemBars", "android.permission.START_TASKS_FROM_RECENTS"); }
    @Override public void setRecentsVisibility(boolean p0) { throw DefHit.deny("WindowManagerService.setRecentsVisibility", "android.permission.STATUS_BAR"); }
    @Override public void setRemoveContentMode(int p0, int p1) { throw DefHit.deny("WindowManagerService.setRemoveContentMode", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void setRotationAtAngleIfAllowed(int p0, java.lang.String p1) { throw DefHit.deny("WindowManagerService.setRotationAtAngleIfAllowed", "android.permission.SET_ORIENTATION"); }
    @Override public void setShellRootAccessibilityWindow(int p0, int p1, android.view.IWindow p2) { throw DefHit.deny("WindowManagerService.setShellRootAccessibilityWindow", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public void setShouldShowWithInsecureKeyguard(int p0, boolean p1) { throw DefHit.deny("WindowManagerService.setShouldShowWithInsecureKeyguard", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void setStrictModeVisualIndicatorPreference(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void setSwitchingUser(boolean p0) { throw DefHit.deny("WindowManagerService.setSwitchingUser", "android.permission.INTERACT_ACROSS_USERS_FULL"); }
    @Override public void setTaskSnapshotEnabled(boolean p0) { /* 本物と同じ答え */ }
    @Override public void setWindowingMode(int p0, int p1) { throw DefHit.deny("WindowManagerService.setWindowingMode", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public boolean shouldShowWithInsecureKeyguard(int p0) { throw DefHit.deny("WindowManagerService.shouldShowWithInsecureKeyguard", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void showGlobalActions() { throw DefHit.deny("WindowManagerService.showGlobalActions", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void showStrictModeViolation(boolean p0) { /* 本物と同じ答え */ }
    @Override public android.graphics.Bitmap snapshotTaskForRecents(int p0) { throw DefHit.deny("WindowManagerService.snapshotTaskForRecents", "android.permission.READ_FRAME_BUFFER"); }
    @Override public void startTransitionTrace() { /* 本物と同じ答え */ }
    @Override public boolean startViewServer(int p0) { /* 本物と同じ答え */ return false; }
    @Override public void startWindowTrace() { /* 本物と同じ答え */ }
    @Override public void stopTransitionTrace() { /* 本物と同じ答え */ }
    @Override public boolean stopViewServer() { /* 本物と同じ答え */ return false; }
    @Override public void stopWindowTrace() { /* 本物と同じ答え */ }
    @Override public void syncInputTransactions(boolean p0) { /* 本物と同じ答え */ }
    @Override public void thawDisplayRotation(int p0, java.lang.String p1) { throw DefHit.deny("WindowManagerService.thawDisplayRotation", "android.permission.SET_ORIENTATION"); }
    @Override public void thawRotation(java.lang.String p0) { throw DefHit.deny("WindowManagerService.thawRotation", "android.permission.SET_ORIENTATION"); }
    @Override public boolean transferTouchGesture(android.window.InputTransferToken p0, android.window.InputTransferToken p1) { /* 本物と同じ答え */ return false; }
    @Override public void unregisterDecorViewGestureListener(android.view.IDecorViewGestureListener p0, int p1) { throw DefHit.deny("WindowManagerService.unregisterDecorViewGestureListener", "android.permission.MONITOR_INPUT"); }
    @Override public void unregisterDisplayEngagementModeCallback(android.window.IDisplayEngagementModeCallback p0) { /* 本物と同じ答え */ }
    @Override public void unregisterDisplayFoldListener(android.view.IDisplayFoldListener p0) { /* 本物と同じ答え */ }
    @Override public void unregisterDisplayWindowListener(android.view.IDisplayWindowListener p0) { throw DefHit.deny("WindowManagerService.unregisterDisplayWindowListener", "android.permission.MANAGE_ACTIVITY_STACKS"); }
    @Override public void unregisterEngagementControlRequestConsumer(android.window.IEngagementControlRequestConsumer p0) { throw DefHit.deny("WindowManagerService.unregisterEngagementControlRequestConsumer", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void unregisterScreenRecordingCallback(android.window.IScreenRecordingCallback p0) { /* 本物と同じ答え */ }
    @Override public void unregisterSystemGestureExclusionListener(android.view.ISystemGestureExclusionListener p0, int p1) { /* 本物と同じ答え */ }
    @Override public void unregisterTaskFpsCallback(android.window.ITaskFpsCallback p0) { throw DefHit.deny("WindowManagerService.unregisterTaskFpsCallback", "android.permission.ACCESS_FPS_COUNTER"); }
    @Override public void unregisterTrustedPresentationListener(android.window.ITrustedPresentationListener p0, int p1) { /* 本物と同じ答え */ }
    @Override public void unregisterWallpaperVisibilityListener(android.view.IWallpaperVisibilityListener p0, int p1) { /* 本物と同じ答え */ }
    @Override public void updateDisplayWindowAnimatingTypes(int p0, int p1, android.view.inputmethod.ImeTracker.Token p2) { throw DefHit.deny("WindowManagerService.updateDisplayWindowAnimatingTypes", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public void updateDisplayWindowRequestedVisibleTypes(int p0, int p1, int p2, android.view.inputmethod.ImeTracker.Token p3) { throw DefHit.deny("WindowManagerService.updateDisplayWindowRequestedVisibleTypes", "android.permission.MANAGE_APP_TOKENS"); }
    @Override public void updateStaticPrivacyIndicatorBounds(int p0, android.graphics.Rect[] p1) { /* 本物と同じ答え */ }
    @Override public android.view.displayhash.VerifiedDisplayHash verifyDisplayHash(android.view.displayhash.DisplayHash p0) { /* 本物と同じ答え */ return null; }
}
