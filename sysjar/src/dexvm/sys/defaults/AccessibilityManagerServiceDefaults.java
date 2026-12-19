package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（AccessibilityManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class AccessibilityManagerServiceDefaults extends android.view.accessibility.IAccessibilityManager.Stub {
    protected AccessibilityManagerServiceDefaults() { super(); }
    protected AccessibilityManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void associateEmbeddedHierarchy(android.os.IBinder p0, android.os.IBinder p1) { /* 本物と同じ答え */ }
    @Override public void attachAccessibilityOverlayToDisplay(int p0, android.view.SurfaceControl p1) { throw DefHit.deny("AccessibilityManagerService.attachAccessibilityOverlayToDisplay", "android.permission.INTERNAL_SYSTEM_WINDOW"); }
    @Override public void disassociateEmbeddedHierarchy(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void enableMagnificationAndZoomIn(int p0) { throw DefHit.deny("AccessibilityManagerService.enableMagnificationAndZoomIn", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public void enableShortcutsForTargets(boolean p0, int p1, java.util.List<java.lang.String> p2, int p3) { throw DefHit.deny("AccessibilityManagerService.enableShortcutsForTargets", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public boolean enableTrustedAccessibilityService(android.content.ComponentName p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public android.os.Bundle getA11yFeatureToTileMap(int p0) { throw DefHit.deny("AccessibilityManagerService.getA11yFeatureToTileMap", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public int getAccessibilityWindowId(android.os.IBinder p0) { throw DefHit.denyMsg("AccessibilityManagerService.getAccessibilityWindowId", "Only SYSTEM can call getAccessibilityWindowId"); }
    @Override public android.view.accessibility.IAccessibilityManager.WindowTransformationSpec getWindowTransformationSpec(int p0) { /* 本物と同じ答え */ return null; }
    @Override public void injectInputEventToInputFilter(android.view.InputEvent p0) { throw DefHit.deny("AccessibilityManagerService.injectInputEventToInputFilter", "android.permission.INJECT_EVENTS"); }
    @Override public boolean isAccessibilityServiceTargetAllowed(android.accessibilityservice.AccessibilityServiceInfo p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public boolean isAccessibilityServiceWarningRequired(android.accessibilityservice.AccessibilityServiceInfo p0) { throw DefHit.deny("AccessibilityManagerService.isAccessibilityServiceWarningRequired", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public boolean isAudioDescriptionByDefaultEnabled() { /* 本物と同じ答え */ return false; }
    @Override public void notifyAccessibilityButtonClicked(int p0, java.lang.String p1) { throw DefHit.deny("AccessibilityManagerService.notifyAccessibilityButtonClicked", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void notifyAccessibilityButtonLongClicked(int p0) { throw DefHit.deny("AccessibilityManagerService.notifyAccessibilityButtonLongClicked", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void notifyAccessibilityButtonVisibilityChanged(boolean p0) { throw DefHit.deny("AccessibilityManagerService.notifyAccessibilityButtonVisibilityChanged", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void notifyQuickSettingsTilesChanged(int p0, java.util.List<android.content.ComponentName> p1) { throw DefHit.deny("AccessibilityManagerService.notifyQuickSettingsTilesChanged", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void performAccessibilityShortcut(int p0, int p1, java.lang.String p2) { throw DefHit.deny("AccessibilityManagerService.performAccessibilityShortcut", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public boolean registerProxyForDisplay(android.accessibilityservice.IAccessibilityServiceClient p0, int p1) { throw DefHit.deny("AccessibilityManagerService.registerProxyForDisplay", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public void registerSystemAction(android.app.RemoteAction p0, int p1) { throw DefHit.deny("AccessibilityManagerService.registerSystemAction", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public void registerUiTestAutomationService(android.os.IBinder p0, android.accessibilityservice.IAccessibilityServiceClient p1, android.accessibilityservice.AccessibilityServiceInfo p2, int p3, int p4) { throw DefHit.deny("AccessibilityManagerService.registerUiTestAutomationService", "android.permission.RETRIEVE_WINDOW_CONTENT"); }
    @Override public void registerUserInitializationCompleteCallback(android.view.accessibility.IUserInitializationCompleteCallback p0) { /* 本物と同じ答え */ }
    @Override public void removeAccessibilityInteractionConnection(android.view.IWindow p0) { /* 本物と同じ答え */ }
    @Override public boolean removeClient(android.view.accessibility.IAccessibilityManagerClient p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public boolean sendFingerprintGesture(int p0) { throw DefHit.denyMsg("AccessibilityManagerService.sendFingerprintGesture", "Only SYSTEM can call sendFingerprintGesture"); }
    @Override public boolean sendRestrictedDialogIntent(android.accessibilityservice.AccessibilityServiceInfo p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public void setAccessibilityWindowAttributes(int p0, int p1, int p2, android.view.accessibility.AccessibilityWindowAttributes p3) { /* 本物と同じ答え */ }
    @Override public void setMagnificationConnection(android.view.accessibility.IMagnificationConnection p0) { throw DefHit.deny("AccessibilityManagerService.setMagnificationConnection", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void setPictureInPictureActionReplacingConnection(android.view.accessibility.IAccessibilityInteractionConnection p0) { throw DefHit.deny("AccessibilityManagerService.setPictureInPictureActionReplacingConnection", "android.permission.MODIFY_ACCESSIBILITY_DATA"); }
    @Override public void setSystemAudioCaptioningEnabled(boolean p0, int p1) { throw DefHit.deny("AccessibilityManagerService.setSystemAudioCaptioningEnabled", "android.permission.SET_SYSTEM_AUDIO_CAPTION"); }
    @Override public void setSystemAudioCaptioningUiEnabled(boolean p0, int p1) { throw DefHit.deny("AccessibilityManagerService.setSystemAudioCaptioningUiEnabled", "android.permission.SET_SYSTEM_AUDIO_CAPTION"); }
    @Override public void setTrustedAccessibilityServiceForTesting(android.content.ComponentName p0) { throw DefHit.deny("AccessibilityManagerService.setTrustedAccessibilityServiceForTesting", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public boolean startFlashNotificationEvent(java.lang.String p0, int p1, java.lang.String p2) { throw DefHit.deny("AccessibilityManagerService.startFlashNotificationEvent", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public boolean startFlashNotificationSequence(java.lang.String p0, int p1, android.os.IBinder p2) { throw DefHit.deny("AccessibilityManagerService.startFlashNotificationSequence", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public boolean stopFlashNotificationSequence(java.lang.String p0) { throw DefHit.deny("AccessibilityManagerService.stopFlashNotificationSequence", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public boolean unregisterProxyForDisplay(int p0) { throw DefHit.deny("AccessibilityManagerService.unregisterProxyForDisplay", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public void unregisterSystemAction(int p0) { throw DefHit.deny("AccessibilityManagerService.unregisterSystemAction", "android.permission.MANAGE_ACCESSIBILITY"); }
    @Override public void unregisterUiTestAutomationService(android.accessibilityservice.IAccessibilityServiceClient p0) { throw new java.lang.IllegalStateException("UiAutomationService not registered!"); }
    @Override public void unregisterUserInitializationCompleteCallback(android.view.accessibility.IUserInitializationCompleteCallback p0) { /* 本物と同じ答え */ }
}
