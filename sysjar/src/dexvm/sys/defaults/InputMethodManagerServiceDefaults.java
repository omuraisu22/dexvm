package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（InputMethodManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class InputMethodManagerServiceDefaults extends com.android.internal.view.IInputMethodManager.Stub {
    protected InputMethodManagerServiceDefaults() { super(); }
    protected InputMethodManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addVirtualStylusIdForTestSession(com.android.internal.inputmethod.IInputMethodClient p0) { throw DefHit.deny("InputMethodManagerService.addVirtualStylusIdForTestSession", "android.permission.TEST_INPUT_METHOD"); }
    @Override public boolean disableInputMethodForTesting(java.lang.String p0, int p1) { throw DefHit.deny("InputMethodManagerService.disableInputMethodForTesting", "android.permission.TEST_INPUT_METHOD"); }
    @Override public boolean enableInputMethodForTesting(java.lang.String p0, int p1) { throw DefHit.deny("InputMethodManagerService.enableInputMethodForTesting", "android.permission.TEST_INPUT_METHOD"); }
    @Override public void hideInputMethodPickerFromSystem(int p0) { throw DefHit.deny("InputMethodManagerService.hideInputMethodPickerFromSystem", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void hideSoftInputFromServerForTest() { throw DefHit.deny("InputMethodManagerService.hideSoftInputFromServerForTest", "android.permission.TEST_INPUT_METHOD"); }
    @Override public boolean isInputMethodPickerShownForTest(int p0) { throw DefHit.deny("InputMethodManagerService.isInputMethodPickerShownForTest", "android.permission.TEST_INPUT_METHOD"); }
    @Override public void onImeSwitchButtonClickFromSystem(int p0) { throw DefHit.deny("InputMethodManagerService.onImeSwitchButtonClickFromSystem", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void registerImeSwitcherMenu(com.android.internal.inputmethod.IImeSwitcherMenu p0) { throw DefHit.deny("InputMethodManagerService.registerImeSwitcherMenu", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void resetInputMethodsForTesting(int p0) { throw DefHit.deny("InputMethodManagerService.resetInputMethodsForTesting", "android.permission.TEST_INPUT_METHOD"); }
    @Override public void setAllowedImesByPolicyForTest(com.android.internal.inputmethod.IInputMethodClient p0, java.util.List<java.lang.String> p1) { throw DefHit.deny("InputMethodManagerService.setAllowedImesByPolicyForTest", "android.permission.TEST_INPUT_METHOD"); }
    @Override public boolean setInputMethodForTesting(java.lang.String p0, int p1) { throw DefHit.deny("InputMethodManagerService.setInputMethodForTesting", "android.permission.TEST_INPUT_METHOD"); }
    @Override public void setPreventImeStartupBypassedAppsForTest(java.util.List<java.lang.String> p0) { throw DefHit.deny("InputMethodManagerService.setPreventImeStartupBypassedAppsForTest", "android.permission.TEST_INPUT_METHOD"); }
    @Override public void setStylusWindowIdleTimeoutForTest(com.android.internal.inputmethod.IInputMethodClient p0, long p1) { throw DefHit.deny("InputMethodManagerService.setStylusWindowIdleTimeoutForTest", "android.permission.TEST_INPUT_METHOD"); }
    @Override public boolean shouldShowImeSwitcherButtonForTest() { throw DefHit.deny("InputMethodManagerService.shouldShowImeSwitcherButtonForTest", "android.permission.TEST_INPUT_METHOD"); }
    @Override public void showInputMethodPickerFromSystem(int p0, int p1, int p2) { throw DefHit.deny("InputMethodManagerService.showInputMethodPickerFromSystem", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void startImeTrace() { throw DefHit.deny("InputMethodManagerService.startImeTrace", "android.permission.CONTROL_UI_TRACING"); }
    @Override public void stopImeTrace() { throw DefHit.deny("InputMethodManagerService.stopImeTrace", "android.permission.CONTROL_UI_TRACING"); }
    @Override public void toggleInputMethodPickerFromSystem(int p0, int p1, int p2) { throw DefHit.deny("InputMethodManagerService.toggleInputMethodPickerFromSystem", "android.permission.WRITE_SECURE_SETTINGS"); }
}
