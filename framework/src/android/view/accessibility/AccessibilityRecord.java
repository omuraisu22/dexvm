package android.view.accessibility;
public class AccessibilityRecord {
    private final java.util.ArrayList<CharSequence> text = new java.util.ArrayList<>();
    private CharSequence className, desc, before; private boolean checked, enabled = true, password, scrollable, fullScreen;
    private int itemCount = -1, from = -1, to = -1, scrollX, scrollY, maxX, maxY, current = -1, added = -1, removed = -1;
    private android.os.Parcelable data;
    public AccessibilityRecord() {}
    public AccessibilityRecord(AccessibilityRecord r) {}
    public static AccessibilityRecord obtain() { return new AccessibilityRecord(); }
    public static AccessibilityRecord obtain(AccessibilityRecord r) { return new AccessibilityRecord(); }
    public void recycle() {}
    public void setSource(android.view.View v) {}
    public void setSource(android.view.View v, int id) {}
    public AccessibilityNodeInfo getSource() { return null; }
    public int getWindowId() { return -1; }
    public java.util.List<CharSequence> getText() { return text; }
    public CharSequence getClassName() { return className; } public void setClassName(CharSequence c) { className = c; }
    public CharSequence getContentDescription() { return desc; } public void setContentDescription(CharSequence c) { desc = c; }
    public CharSequence getBeforeText() { return before; } public void setBeforeText(CharSequence c) { before = c; }
    public boolean isChecked() { return checked; } public void setChecked(boolean b) { checked = b; }
    public boolean isEnabled() { return enabled; } public void setEnabled(boolean b) { enabled = b; }
    public boolean isPassword() { return password; } public void setPassword(boolean b) { password = b; }
    public boolean isScrollable() { return scrollable; } public void setScrollable(boolean b) { scrollable = b; }
    public boolean isFullScreen() { return fullScreen; } public void setFullScreen(boolean b) { fullScreen = b; }
    public int getItemCount() { return itemCount; } public void setItemCount(int n) { itemCount = n; }
    public int getCurrentItemIndex() { return current; } public void setCurrentItemIndex(int n) { current = n; }
    public int getFromIndex() { return from; } public void setFromIndex(int n) { from = n; }
    public int getToIndex() { return to; } public void setToIndex(int n) { to = n; }
    public int getScrollX() { return scrollX; } public void setScrollX(int n) { scrollX = n; }
    public int getScrollY() { return scrollY; } public void setScrollY(int n) { scrollY = n; }
    public int getScrollDeltaX() { return 0; } public void setScrollDeltaX(int n) {}
    public int getScrollDeltaY() { return 0; } public void setScrollDeltaY(int n) {}
    public int getMaxScrollX() { return maxX; } public void setMaxScrollX(int n) { maxX = n; }
    public int getMaxScrollY() { return maxY; } public void setMaxScrollY(int n) { maxY = n; }
    public int getAddedCount() { return added; } public void setAddedCount(int n) { added = n; }
    public int getRemovedCount() { return removed; } public void setRemovedCount(int n) { removed = n; }
    public android.os.Parcelable getParcelableData() { return data; } public void setParcelableData(android.os.Parcelable p) { data = p; }
}
