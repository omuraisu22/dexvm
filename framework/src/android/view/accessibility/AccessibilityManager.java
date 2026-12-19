package android.view.accessibility;
public final class AccessibilityManager {
    public static final int FLAG_CONTENT_ICONS = 1, FLAG_CONTENT_TEXT = 2, FLAG_CONTENT_CONTROLS = 4;
    public interface AccessibilityStateChangeListener { void onAccessibilityStateChanged(boolean on); }
    public interface TouchExplorationStateChangeListener { void onTouchExplorationStateChanged(boolean on); }
    public interface AccessibilityServicesStateChangeListener { void onAccessibilityServicesStateChanged(AccessibilityManager m); }
    public boolean isEnabled() { return false; }
    public boolean isTouchExplorationEnabled() { return false; }
    public void sendAccessibilityEvent(AccessibilityEvent e) {}
    public void interrupt() {}
    public java.util.List<Object> getInstalledAccessibilityServiceList() { return new java.util.ArrayList<>(); }
    public java.util.List<Object> getEnabledAccessibilityServiceList(int f) { return new java.util.ArrayList<>(); }
    public boolean addAccessibilityStateChangeListener(AccessibilityStateChangeListener l) { return true; }
    public void addAccessibilityStateChangeListener(AccessibilityStateChangeListener l, android.os.Handler h) {}
    public boolean removeAccessibilityStateChangeListener(AccessibilityStateChangeListener l) { return true; }
    public boolean addTouchExplorationStateChangeListener(TouchExplorationStateChangeListener l) { return true; }
    public void addTouchExplorationStateChangeListener(TouchExplorationStateChangeListener l, android.os.Handler h) {}
    public boolean removeTouchExplorationStateChangeListener(TouchExplorationStateChangeListener l) { return true; }
    public int getRecommendedTimeoutMillis(int ms, int flags) { return ms; }
    public boolean isAudioDescriptionRequested() { return false; }
}
