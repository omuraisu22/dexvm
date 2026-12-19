package android.view.accessibility;
public abstract class AccessibilityNodeProvider {
    public static final int HOST_VIEW_ID = -1;
    public AccessibilityNodeInfo createAccessibilityNodeInfo(int id) { return null; }
    public boolean performAction(int id, int a, android.os.Bundle b) { return false; }
    public java.util.List<AccessibilityNodeInfo> findAccessibilityNodeInfosByText(String t, int id) { return null; }
    public AccessibilityNodeInfo findFocus(int f) { return null; }
    public void addExtraDataToAccessibilityNodeInfo(int id, AccessibilityNodeInfo i, String k, android.os.Bundle b) {}
}
