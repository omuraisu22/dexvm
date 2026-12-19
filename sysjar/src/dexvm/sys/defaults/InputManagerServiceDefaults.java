package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（InputManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class InputManagerServiceDefaults extends android.hardware.input.IInputManager.Stub {
    protected InputManagerServiceDefaults() { super(); }
    protected InputManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public int addCustomInputGesture(int p0, android.hardware.input.AidlInputGestureData p1) { throw DefHit.deny("InputManagerService.addCustomInputGesture", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public void addPortAssociation(java.lang.String p0, int p1) { throw DefHit.deny("InputManagerService.addPortAssociation", "android.permission.ASSOCIATE_INPUT_DEVICE_TO_DISPLAY"); }
    @Override public void addUniqueIdAssociationByDescriptor(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("InputManagerService.addUniqueIdAssociationByDescriptor", "android.permission.ASSOCIATE_INPUT_DEVICE_TO_DISPLAY"); }
    @Override public void addUniqueIdAssociationByPort(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("InputManagerService.addUniqueIdAssociationByPort", "android.permission.ASSOCIATE_INPUT_DEVICE_TO_DISPLAY"); }
    @Override public void cancelCurrentTouch() { throw DefHit.deny("InputManagerService.cancelCurrentTouch", "android.permission.MONITOR_INPUT"); }
    @Override public void cancelVibrate(int p0, android.os.IBinder p1) { /* 本物と同じ答え */ }
    @Override public void clearAllControllerAxisRemappings(int p0, android.hardware.input.InputDeviceIdentifier p1) { throw DefHit.deny("InputManagerService.clearAllControllerAxisRemappings", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void clearAllControllerButtonRemappings(int p0, android.hardware.input.InputDeviceIdentifier p1) { throw DefHit.deny("InputManagerService.clearAllControllerButtonRemappings", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void clearAllControllerButtonToAxisRemappings(int p0, android.hardware.input.InputDeviceIdentifier p1) { throw DefHit.deny("InputManagerService.clearAllControllerButtonToAxisRemappings", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void clearAllModifierKeyRemappings() { throw DefHit.deny("InputManagerService.clearAllModifierKeyRemappings", "android.permission.REMAP_MODIFIER_KEYS"); }
    @Override public void closeLightSession(int p0, android.os.IBinder p1) { /* 本物と同じ答え */ }
    @Override public android.hardware.input.IVirtualGamepad createVirtualGamepad(android.os.IBinder p0, android.hardware.input.VirtualGamepadConfig p1) { throw DefHit.deny("InputManagerService.createVirtualGamepad", "android.permission.INJECT_EVENTS"); }
    @Override public android.hardware.input.IVirtualKeyboard createVirtualKeyboard(android.os.IBinder p0, android.hardware.input.VirtualKeyboardConfig p1) { throw DefHit.deny("InputManagerService.createVirtualKeyboard", "android.permission.INJECT_EVENTS"); }
    @Override public android.hardware.input.IVirtualMouse createVirtualMouse(android.os.IBinder p0, android.hardware.input.VirtualMouseConfig p1) { throw DefHit.deny("InputManagerService.createVirtualMouse", "android.permission.INJECT_EVENTS"); }
    @Override public void disableInputDevice(int p0) { throw DefHit.deny("InputManagerService.disableInputDevice", "android.permission.DISABLE_INPUT_DEVICE"); }
    @Override public void disableSensor(int p0, int p1) { /* 本物と同じ答え */ }
    @Override public void enableInputDevice(int p0) { throw DefHit.deny("InputManagerService.enableInputDevice", "android.permission.DISABLE_INPUT_DEVICE"); }
    @Override public boolean enableSensor(int p0, int p1, int p2, int p3) { /* 本物と同じ答え */ return false; }
    @Override public boolean flushSensor(int p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public android.hardware.input.AidlInputGestureData[] getAppLaunchBookmarks() { /* 本物と同じ答え */ return new android.hardware.input.AidlInputGestureData[0]; }
    @Override public java.util.Map getControllerAxisRemappings(int p0, android.hardware.input.InputDeviceIdentifier p1) { throw DefHit.deny("InputManagerService.getControllerAxisRemappings", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public java.util.Map getControllerButtonRemappings(int p0, android.hardware.input.InputDeviceIdentifier p1) { throw DefHit.deny("InputManagerService.getControllerButtonRemappings", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public android.graphics.PointF getCursorPositionInLogicalDisplay(int p0) { throw DefHit.deny("InputManagerService.getCursorPositionInLogicalDisplay", "android.permission.INJECT_EVENTS"); }
    @Override public android.graphics.PointF getCursorPositionInPhysicalDisplay(int p0) { throw DefHit.deny("InputManagerService.getCursorPositionInPhysicalDisplay", "android.permission.INJECT_EVENTS"); }
    @Override public android.hardware.input.AidlInputGestureData[] getCustomInputGestures(int p0, int p1) { /* 本物と同じ答え */ return new android.hardware.input.AidlInputGestureData[0]; }
    @Override public android.hardware.input.HostUsiVersion getHostUsiVersionFromDisplayConfig(int p0) { /* 本物と同じ答え */ return null; }
    @Override public java.lang.String getInputDeviceBluetoothAddress(int p0) { DefHit.need("InputManagerService.getInputDeviceBluetoothAddress", "android.permission.BLUETOOTH"); return null; }
    @Override public android.hardware.input.AidlInputGestureData getInputGesture(int p0, android.hardware.input.AidlInputGestureData.Trigger p1) { throw DefHit.deny("InputManagerService.getInputGesture", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public android.view.KeyCharacterMap getKeyCharacterMap(java.lang.String p0) { /* 本物と同じ答え */ return null; }
    @Override public android.hardware.input.KeyGlyphMap getKeyGlyphMap(int p0) { /* 本物と同じ答え */ return null; }
    @Override public android.hardware.input.KeyboardLayout getKeyboardLayout(java.lang.String p0) { /* 本物と同じ答え */ return null; }
    @Override public android.hardware.input.KeyboardLayoutSelectionResult getKeyboardLayoutForInputDevice(android.hardware.input.InputDeviceIdentifier p0, int p1, android.view.inputmethod.InputMethodInfo p2, android.view.inputmethod.InputMethodSubtype p3) { /* 本物と同じ答え */ return null; }
    @Override public android.hardware.input.KeyboardLayout[] getKeyboardLayoutListForInputDevice(android.hardware.input.InputDeviceIdentifier p0, int p1, android.view.inputmethod.InputMethodInfo p2, android.view.inputmethod.InputMethodSubtype p3) { /* 本物と同じ答え */ return new android.hardware.input.KeyboardLayout[0]; }
    @Override public android.hardware.input.KeyboardLayout[] getKeyboardLayouts() { /* 本物と同じ答え */ return new android.hardware.input.KeyboardLayout[0]; }
    @Override public android.hardware.lights.LightState getLightState(int p0, int p1) { /* 本物と同じ答え */ return null; }
    @Override public java.util.List<android.hardware.lights.Light> getLights(int p0) { /* 本物と同じ答え */ return new java.util.ArrayList<>(); }
    @Override public java.util.Map getModifierKeyRemapping() { throw DefHit.deny("InputManagerService.getModifierKeyRemapping", "android.permission.REMAP_MODIFIER_KEYS"); }
    @Override public android.hardware.input.InputSensorInfo[] getSensorList(int p0) { /* 本物と同じ答え */ return new android.hardware.input.InputSensorInfo[0]; }
    @Override public int[] getVibratorIds(int p0) { /* 本物と同じ答え */ return new int[0]; }
    @Override public boolean injectInputEvent(android.view.InputEvent p0, int p1) { throw DefHit.deny("InputManagerService.injectInputEvent", "android.permission.INJECT_EVENTS"); }
    @Override public boolean injectInputEventToTarget(android.view.InputEvent p0, int p1, int p2) { throw DefHit.deny("InputManagerService.injectInputEventToTarget", "android.permission.INJECT_EVENTS"); }
    @Override public int isMicMuted() { /* 本物と同じ答え */ return (int) 0; }
    @Override public boolean isVibrating(int p0) { /* 本物と同じ答え */ return false; }
    @Override public android.view.InputMonitor monitorGestureInput(android.os.IBinder p0, java.lang.String p1, int p2) { throw DefHit.deny("InputManagerService.monitorGestureInput", "android.permission.MONITOR_INPUT"); }
    @Override public void openLightSession(int p0, java.lang.String p1, android.os.IBinder p2) { /* 本物と同じ答え */ }
    @Override public void pilferPointers(android.os.IBinder p0) { throw DefHit.deny("InputManagerService.pilferPointers", "android.permission.MONITOR_INPUT"); }
    @Override public void registerBatteryListener(int p0, android.hardware.input.IInputDeviceBatteryListener p1) { /* 本物と同じ答え */ }
    @Override public boolean registerKeyEventActivityListener(android.hardware.input.IKeyEventActivityListener p0) { throw DefHit.deny("InputManagerService.registerKeyEventActivityListener", "android.permission.LISTEN_FOR_KEY_ACTIVITY"); }
    @Override public void registerKeyGestureEventListener(android.hardware.input.IKeyGestureEventListener p0) { throw DefHit.deny("InputManagerService.registerKeyGestureEventListener", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public void registerKeyGestureHandler(int[] p0, android.hardware.input.IKeyGestureHandler p1) { throw DefHit.deny("InputManagerService.registerKeyGestureHandler", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public void registerKeyboardBacklightListener(android.hardware.input.IKeyboardBacklightListener p0) { throw DefHit.deny("InputManagerService.registerKeyboardBacklightListener", "android.permission.MONITOR_KEYBOARD_BACKLIGHT"); }
    @Override public boolean registerSensorListener(android.hardware.input.IInputSensorEventListener p0) { /* 本物と同じ答え */ return false; }
    @Override public void registerStickyModifierStateListener(android.hardware.input.IStickyModifierStateListener p0) { throw DefHit.deny("InputManagerService.registerStickyModifierStateListener", "android.permission.MONITOR_STICKY_MODIFIER_STATE"); }
    @Override public void registerTabletModeChangedListener(android.hardware.input.ITabletModeChangedListener p0) { throw DefHit.deny("InputManagerService.registerTabletModeChangedListener", "android.permission.TABLET_MODE"); }
    @Override public boolean registerVibratorStateListener(int p0, android.os.IVibratorStateListener p1) { /* 本物と同じ答え */ return false; }
    @Override public void remapControllerAxis(int p0, android.hardware.input.InputDeviceIdentifier p1, int p2, int p3) { throw DefHit.deny("InputManagerService.remapControllerAxis", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void remapControllerButton(int p0, android.hardware.input.InputDeviceIdentifier p1, int p2, int p3) { throw DefHit.deny("InputManagerService.remapControllerButton", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void remapControllerButtonToAxis(int p0, android.hardware.input.InputDeviceIdentifier p1, int p2, int p3) { throw DefHit.deny("InputManagerService.remapControllerButtonToAxis", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void remapModifierKey(int p0, int p1) { throw DefHit.deny("InputManagerService.remapModifierKey", "android.permission.REMAP_MODIFIER_KEYS"); }
    @Override public void removeAllCustomInputGestures(int p0, int p1) { throw DefHit.deny("InputManagerService.removeAllCustomInputGestures", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public void removeControllerAxisRemapping(int p0, android.hardware.input.InputDeviceIdentifier p1, int p2) { throw DefHit.deny("InputManagerService.removeControllerAxisRemapping", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void removeControllerButtonRemapping(int p0, android.hardware.input.InputDeviceIdentifier p1, int p2) { throw DefHit.deny("InputManagerService.removeControllerButtonRemapping", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public void removeControllerButtonToAxisRemapping(int p0, android.hardware.input.InputDeviceIdentifier p1, int p2) { throw DefHit.deny("InputManagerService.removeControllerButtonToAxisRemapping", "android.permission.CONTROLLER_REMAPPING"); }
    @Override public int removeCustomInputGesture(int p0, android.hardware.input.AidlInputGestureData p1) { throw DefHit.deny("InputManagerService.removeCustomInputGesture", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public void removePortAssociation(java.lang.String p0) { throw DefHit.deny("InputManagerService.removePortAssociation", "android.permission.ASSOCIATE_INPUT_DEVICE_TO_DISPLAY"); }
    @Override public void removeUniqueIdAssociationByDescriptor(java.lang.String p0) { throw DefHit.deny("InputManagerService.removeUniqueIdAssociationByDescriptor", "android.permission.ASSOCIATE_INPUT_DEVICE_TO_DISPLAY"); }
    @Override public void removeUniqueIdAssociationByPort(java.lang.String p0) { throw DefHit.deny("InputManagerService.removeUniqueIdAssociationByPort", "android.permission.ASSOCIATE_INPUT_DEVICE_TO_DISPLAY"); }
    @Override public void requestPointerCapture(android.os.IBinder p0, int p1) { DefHit.nofeat("InputManagerService.requestPointerCapture", "ポインターの捕捉（マウスを窓の中に閉じこめる）");}
    @Override public void resetLockedModifierState() { /* 本物と同じ答え */ }
    @Override public void setKeyboardLayoutForInputDevice(android.hardware.input.InputDeviceIdentifier p0, int p1, android.view.inputmethod.InputMethodInfo p2, android.view.inputmethod.InputMethodSubtype p3, java.lang.String p4) { throw DefHit.deny("InputManagerService.setKeyboardLayoutForInputDevice", "android.permission.SET_KEYBOARD_LAYOUT"); }
    @Override public void setKeyboardLayoutOverrideForInputDevice(android.hardware.input.InputDeviceIdentifier p0, java.lang.String p1) { throw DefHit.deny("InputManagerService.setKeyboardLayoutOverrideForInputDevice", "android.permission.SET_KEYBOARD_LAYOUT"); }
    @Override public void setLightStates(int p0, int[] p1, android.hardware.lights.LightState[] p2, android.os.IBinder p3) { /* 本物と同じ答え */ }
    @Override public void setMouseScalingEnabled(boolean p0, int p1) { throw DefHit.deny("InputManagerService.setMouseScalingEnabled", "android.permission.SET_POINTER_SPEED"); }
    @Override public boolean setPointerIcon(android.view.PointerIcon p0, int p1, int p2, int p3, android.os.IBinder p4) { /* 本物と同じ答え */ return false; }
    @Override public void setTouchCalibrationForInputDevice(java.lang.String p0, int p1, android.hardware.input.TouchCalibration p2) { throw DefHit.deny("InputManagerService.setTouchCalibrationForInputDevice", "android.permission.SET_INPUT_CALIBRATION"); }
    @Override public void tryPointerSpeed(int p0) { throw DefHit.deny("InputManagerService.tryPointerSpeed", "android.permission.SET_POINTER_SPEED"); }
    @Override public void unregisterBatteryListener(int p0, android.hardware.input.IInputDeviceBatteryListener p1) { /* 本物と同じ答え */ }
    @Override public boolean unregisterKeyEventActivityListener(android.hardware.input.IKeyEventActivityListener p0) { throw DefHit.deny("InputManagerService.unregisterKeyEventActivityListener", "android.permission.LISTEN_FOR_KEY_ACTIVITY"); }
    @Override public void unregisterKeyGestureEventListener(android.hardware.input.IKeyGestureEventListener p0) { throw DefHit.deny("InputManagerService.unregisterKeyGestureEventListener", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public void unregisterKeyGestureHandler(android.hardware.input.IKeyGestureHandler p0) { throw DefHit.deny("InputManagerService.unregisterKeyGestureHandler", "android.permission.MANAGE_KEY_GESTURES"); }
    @Override public void unregisterKeyboardBacklightListener(android.hardware.input.IKeyboardBacklightListener p0) { throw DefHit.deny("InputManagerService.unregisterKeyboardBacklightListener", "android.permission.MONITOR_KEYBOARD_BACKLIGHT"); }
    @Override public void unregisterSensorListener(android.hardware.input.IInputSensorEventListener p0) { /* 本物と同じ答え */ }
    @Override public void unregisterStickyModifierStateListener(android.hardware.input.IStickyModifierStateListener p0) { throw DefHit.deny("InputManagerService.unregisterStickyModifierStateListener", "android.permission.MONITOR_STICKY_MODIFIER_STATE"); }
    @Override public boolean unregisterVibratorStateListener(int p0, android.os.IVibratorStateListener p1) { /* 本物と同じ答え */ return false; }
    @Override public void vibrate(int p0, android.os.VibrationEffect p1, android.os.IBinder p2) { /* 本物と同じ答え */ }
    @Override public void vibrateCombined(int p0, android.os.CombinedVibration p1, android.os.IBinder p2) { /* 本物と同じ答え */ }
}
