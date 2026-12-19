package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（DisplayManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class DisplayManagerServiceDefaults extends android.hardware.display.IDisplayManager.Stub {
    protected DisplayManagerServiceDefaults() { super(); }
    protected DisplayManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void connectWifiDisplay(java.lang.String p0) { throw DefHit.deny("DisplayManagerService.connectWifiDisplay", "android.permission.CONFIGURE_WIFI_DISPLAY"); }
    @Override public void disableConnectedDisplay(int p0) { throw DefHit.deny("DisplayManagerService.disableConnectedDisplay", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void disconnectWifiDisplay() { /* 本物と同じ答え */ }
    @Override public void enableConnectedDisplay(int p0) { throw DefHit.deny("DisplayManagerService.enableConnectedDisplay", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void forgetWifiDisplay(java.lang.String p0) { throw DefHit.deny("DisplayManagerService.forgetWifiDisplay", "android.permission.CONFIGURE_WIFI_DISPLAY"); }
    @Override public android.content.pm.ParceledListSlice getAmbientBrightnessStats() { throw DefHit.deny("DisplayManagerService.getAmbientBrightnessStats", "android.permission.ACCESS_AMBIENT_LIGHT_STATS"); }
    @Override public android.hardware.display.BrightnessConfiguration getBrightnessConfigurationForDisplay(java.lang.String p0, int p1) { throw DefHit.deny("DisplayManagerService.getBrightnessConfigurationForDisplay", "android.permission.CONFIGURE_DISPLAY_BRIGHTNESS"); }
    @Override public android.hardware.display.BrightnessConfiguration getBrightnessConfigurationForUser(int p0) { throw DefHit.deny("DisplayManagerService.getBrightnessConfigurationForUser", "android.permission.CONFIGURE_DISPLAY_BRIGHTNESS"); }
    @Override public android.content.pm.ParceledListSlice getBrightnessEvents(java.lang.String p0) { throw DefHit.deny("DisplayManagerService.getBrightnessEvents", "android.permission.BRIGHTNESS_SLIDER_USAGE"); }
    @Override public android.hardware.display.BrightnessInfo getBrightnessInfo(int p0) { throw DefHit.deny("DisplayManagerService.getBrightnessInfo", "android.permission.CONTROL_DISPLAY_BRIGHTNESS"); }
    @Override public int getConnectionPreference(java.lang.String p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public android.hardware.display.BrightnessConfiguration getDefaultBrightnessConfiguration() { throw DefHit.deny("DisplayManagerService.getDefaultBrightnessConfiguration", "android.permission.CONFIGURE_DISPLAY_BRIGHTNESS"); }
    @Override public android.hardware.graphics.common.DisplayDecorationSupport getDisplayDecorationSupport(int p0) { /* 本物と同じ答え */ return null; }
    @Override public android.hardware.display.DisplayTopology getDisplayTopology() { /* 本物と同じ答え */ return null; }
    @Override public float[] getDozeBrightnessSensorValueToBrightness(int p0) { throw DefHit.deny("DisplayManagerService.getDozeBrightnessSensorValueToBrightness", "android.permission.CONTROL_DISPLAY_BRIGHTNESS"); }
    @Override public int getUserPreferredHdrMode(int p0) { throw DefHit.deny("DisplayManagerService.getUserPreferredHdrMode", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void overrideHdrTypes(int p0, int[] p1) { /* 本物と同じ答え */ }
    @Override public void pauseWifiDisplay() { throw DefHit.deny("DisplayManagerService.pauseWifiDisplay", "android.permission.CONFIGURE_WIFI_DISPLAY"); }
    @Override public void releaseVirtualDisplay(android.hardware.display.IVirtualDisplayCallback p0) { /* 本物と同じ答え */ }
    @Override public void renameWifiDisplay(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("DisplayManagerService.renameWifiDisplay", "android.permission.CONFIGURE_WIFI_DISPLAY"); }
    @Override public void requestColorMode(int p0, int p1) { throw DefHit.deny("DisplayManagerService.requestColorMode", "android.permission.CONFIGURE_DISPLAY_COLOR_MODE"); }
    @Override public void requestDisplayModes(android.os.IBinder p0, int p1, int[] p2) { throw DefHit.deny("DisplayManagerService.requestDisplayModes", "android.permission.RESTRICT_DISPLAY_MODES"); }
    @Override public void resetUserPreferredDisplayMode(int p0) { throw DefHit.deny("DisplayManagerService.resetUserPreferredDisplayMode", "android.permission.MODIFY_USER_PREFERRED_DISPLAY_MODE"); }
    @Override public void resizeVirtualDisplay(android.hardware.display.IVirtualDisplayCallback p0, int p1, int p2, int p3) { /* 本物と同じ答え */ }
    @Override public void resumeWifiDisplay() { throw DefHit.deny("DisplayManagerService.resumeWifiDisplay", "android.permission.CONFIGURE_WIFI_DISPLAY"); }
    @Override public void setAreUserDisabledHdrTypesAllowed(boolean p0) { throw DefHit.deny("DisplayManagerService.setAreUserDisabledHdrTypesAllowed", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setBrightness(int p0, float p1) { throw DefHit.deny("DisplayManagerService.setBrightness", "android.permission.CONTROL_DISPLAY_BRIGHTNESS"); }
    @Override public void setBrightnessByUnit(int p0, float p1, int p2) { DefHit.need("DisplayManagerService.setBrightnessByUnit", "android.permission.WRITE_SETTINGS");}
    @Override public void setBrightnessConfigurationForDisplay(android.hardware.display.BrightnessConfiguration p0, java.lang.String p1, int p2, java.lang.String p3) { throw DefHit.deny("DisplayManagerService.setBrightnessConfigurationForDisplay", "android.permission.CONFIGURE_DISPLAY_BRIGHTNESS"); }
    @Override public void setBrightnessConfigurationForUser(android.hardware.display.BrightnessConfiguration p0, int p1, java.lang.String p2) { throw DefHit.deny("DisplayManagerService.setBrightnessConfigurationForUser", "android.permission.CONFIGURE_DISPLAY_BRIGHTNESS"); }
    @Override public void setConnectionPreference(java.lang.String p0, int p1) { throw DefHit.deny("DisplayManagerService.setConnectionPreference", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void setDisplayIdToMirror(android.os.IBinder p0, int p1) { /* 本物と同じ答え */ }
    @Override public void setDisplayTopology(android.hardware.display.DisplayTopology p0) { throw DefHit.deny("DisplayManagerService.setDisplayTopology", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void setHdrConversionMode(android.hardware.display.HdrConversionMode p0) { throw DefHit.deny("DisplayManagerService.setHdrConversionMode", "android.permission.MODIFY_HDR_CONVERSION_MODE"); }
    @Override public void setRefreshRateSwitchingType(int p0) { throw DefHit.deny("DisplayManagerService.setRefreshRateSwitchingType", "android.permission.MODIFY_REFRESH_RATE_SWITCHING_TYPE"); }
    @Override public void setShouldAlwaysRespectAppRequestedMode(boolean p0) { throw DefHit.deny("DisplayManagerService.setShouldAlwaysRespectAppRequestedMode", "android.permission.OVERRIDE_DISPLAY_MODE_REQUESTS"); }
    @Override public void setTemporaryAutoBrightnessAdjustment(float p0) { throw DefHit.deny("DisplayManagerService.setTemporaryAutoBrightnessAdjustment", "android.permission.CONTROL_DISPLAY_BRIGHTNESS"); }
    @Override public void setTemporaryBrightness(int p0, float p1) { throw DefHit.deny("DisplayManagerService.setTemporaryBrightness", "android.permission.CONTROL_DISPLAY_BRIGHTNESS"); }
    @Override public boolean setTemporaryBrightnessMode(int p0, int p1) { throw DefHit.deny("DisplayManagerService.setTemporaryBrightnessMode", "android.permission.CONFIGURE_DISPLAY_BRIGHTNESS"); }
    @Override public void setUserDisabledHdrTypes(int[] p0) { throw DefHit.deny("DisplayManagerService.setUserDisabledHdrTypes", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setUserPreferredDisplayMode(int p0, android.view.Display.Mode p1, boolean p2) { throw DefHit.deny("DisplayManagerService.setUserPreferredDisplayMode", "android.permission.MODIFY_USER_PREFERRED_DISPLAY_MODE"); }
    @Override public void setUserPreferredHdrMode(int p0, int p1) { throw DefHit.deny("DisplayManagerService.setUserPreferredHdrMode", "android.permission.MANAGE_DISPLAYS"); }
    @Override public void setVirtualDisplayRotation(android.hardware.display.IVirtualDisplayCallback p0, int p1) { /* 本物と同じ答え */ }
    @Override public void setVirtualDisplaySurface(android.hardware.display.IVirtualDisplayCallback p0, android.view.Surface p1) { /* 本物と同じ答え */ }
    @Override public void startWifiDisplayScan() { throw DefHit.deny("DisplayManagerService.startWifiDisplayScan", "android.permission.CONFIGURE_WIFI_DISPLAY"); }
    @Override public void stopWifiDisplayScan() { throw DefHit.deny("DisplayManagerService.stopWifiDisplayScan", "android.permission.CONFIGURE_WIFI_DISPLAY"); }
}
