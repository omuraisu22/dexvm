package android.view.accessibility;

import java.util.ArrayList;
import java.util.List;

/** DexVM 版。読み上げなどは無いので、入れた値を覚えるだけ */
public class AccessibilityNodeInfo implements android.os.Parcelable {
    public static final int ACTION_FOCUS = 1,
        ACTION_CLEAR_FOCUS = 2,
        ACTION_SELECT = 4,
        ACTION_CLEAR_SELECTION = 8,
        ACTION_CLICK = 16,
        ACTION_LONG_CLICK = 32,
        ACTION_ACCESSIBILITY_FOCUS = 64,
        ACTION_CLEAR_ACCESSIBILITY_FOCUS = 128,
        ACTION_NEXT_AT_MOVEMENT_GRANULARITY = 256,
        ACTION_PREVIOUS_AT_MOVEMENT_GRANULARITY = 512,
        ACTION_NEXT_HTML_ELEMENT = 1024,
        ACTION_PREVIOUS_HTML_ELEMENT = 2048,
        ACTION_SCROLL_FORWARD = 4096,
        ACTION_SCROLL_BACKWARD = 8192,
        ACTION_COPY = 16384,
        ACTION_PASTE = 32768,
        ACTION_CUT = 65536,
        ACTION_SET_SELECTION = 131072,
        ACTION_EXPAND = 262144,
        ACTION_COLLAPSE = 524288,
        ACTION_DISMISS = 1048576,
        ACTION_SET_TEXT = 2097152;
    public static final int FOCUS_INPUT = 1, FOCUS_ACCESSIBILITY = 2, MOVEMENT_GRANULARITY_CHARACTER = 1, MOVEMENT_GRANULARITY_WORD = 2,
        MOVEMENT_GRANULARITY_LINE = 4, MOVEMENT_GRANULARITY_PARAGRAPH = 8, MOVEMENT_GRANULARITY_PAGE = 16;
    public static final String ACTION_ARGUMENT_SELECTION_START_INT = "ACTION_ARGUMENT_SELECTION_START_INT", ACTION_ARGUMENT_SELECTION_END_INT = "ACTION_ARGUMENT_SELECTION_END_INT",
        ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE = "ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE", ACTION_ARGUMENT_ROW_INT = "android.view.accessibility.action.ARGUMENT_ROW_INT",
        ACTION_ARGUMENT_COLUMN_INT = "android.view.accessibility.action.ARGUMENT_COLUMN_INT", ACTION_ARGUMENT_PROGRESS_VALUE = "android.view.accessibility.action.ARGUMENT_PROGRESS_VALUE",
        ACTION_ARGUMENT_MOVEMENT_GRANULARITY_INT = "ACTION_ARGUMENT_MOVEMENT_GRANULARITY_INT", ACTION_ARGUMENT_EXTEND_SELECTION_BOOLEAN = "ACTION_ARGUMENT_EXTEND_SELECTION_BOOLEAN",
        ACTION_ARGUMENT_HTML_ELEMENT_STRING = "ACTION_ARGUMENT_HTML_ELEMENT_STRING", EXTRA_DATA_RENDERING_INFO_KEY = "android.view.accessibility.extra.DATA_RENDERING_INFO_KEY";
    private final ArrayList<AccessibilityAction> actions = new ArrayList<>();
    private CharSequence text, className, desc, pkg, hint, error, pane, state, tooltip, uniqueId, container;
    private boolean checkable, checked, focusable, focused, selected, clickable, longClickable, enabled = true, password, scrollable,
        visible = true, accFocused, editable, heading, dismissable, multiLine, contentInvalid, contextClickable, importantForA11y = true, screenReaderFocusable, showingHint, canOpenPopup;
    private int inputType, maxLen = -1, liveRegion, movement, drawingOrder, selStart = -1, selEnd = -1;
    private final android.graphics.Rect bp = new android.graphics.Rect(), bs = new android.graphics.Rect();
    private CollectionInfo ci; private CollectionItemInfo cii; private RangeInfo ri;
    private final android.os.Bundle extras = new android.os.Bundle();
    public AccessibilityNodeInfo() {}
    public AccessibilityNodeInfo(android.view.View v) {}
    public AccessibilityNodeInfo(android.view.View v, int id) {}
    public AccessibilityNodeInfo(AccessibilityNodeInfo o) {}
    public static AccessibilityNodeInfo obtain() { return new AccessibilityNodeInfo(); }
    public static AccessibilityNodeInfo obtain(android.view.View v) { return new AccessibilityNodeInfo(); }
    public static AccessibilityNodeInfo obtain(android.view.View v, int id) { return new AccessibilityNodeInfo(); }
    public static AccessibilityNodeInfo obtain(AccessibilityNodeInfo o) { return new AccessibilityNodeInfo(); }
    public void recycle() {}
    public void setSource(android.view.View v) {}
    public void setSource(android.view.View v, int id) {}
    public void setParent(android.view.View v) {}
    public void setParent(android.view.View v, int id) {}
    public AccessibilityNodeInfo getParent() { return null; }
    public void addChild(android.view.View v) {}
    public void addChild(android.view.View v, int id) {}
    public boolean removeChild(android.view.View v) { return false; }
    public boolean removeChild(android.view.View v, int id) { return false; }
    public int getChildCount() { return 0; }
    public AccessibilityNodeInfo getChild(int i) { return null; }
    public void setLabelFor(android.view.View v) {}
    public void setLabelFor(android.view.View v, int id) {}
    public void setLabeledBy(android.view.View v) {}
    public void setLabeledBy(android.view.View v, int id) {}
    public void setTraversalBefore(android.view.View v) {}
    public void setTraversalBefore(android.view.View v, int id) {}
    public void setTraversalAfter(android.view.View v) {}
    public void setTraversalAfter(android.view.View v, int id) {}
    public int getWindowId() { return -1; }
    public boolean refresh() { return false; }
    public int getActions() { int a = 0; for (AccessibilityAction x : actions) if (x.getId() < 0x01000000) a |= x.getId(); return a; }
    public void addAction(int a) { for (int b = 1; b != 0 && b <= a; b <<= 1) if ((a & b) != 0) actions.add(new AccessibilityAction(b, null)); }
    public void addAction(AccessibilityAction a) { actions.add(a); }
    public boolean removeAction(AccessibilityAction a) { return actions.remove(a); }
    public void removeAction(int a) {}
    public List<AccessibilityAction> getActionList() { return actions; }
    public boolean performAction(int a) { return false; }
    public boolean performAction(int a, android.os.Bundle b) { return false; }
    public List<AccessibilityNodeInfo> findAccessibilityNodeInfosByText(String t) { return new ArrayList<>(); }
    public List<AccessibilityNodeInfo> findAccessibilityNodeInfosByViewId(String t) { return new ArrayList<>(); }
    public AccessibilityNodeInfo findFocus(int f) { return null; }
    public AccessibilityNodeInfo focusSearch(int d) { return null; }
    public void getBoundsInParent(android.graphics.Rect r) { r.set(bp); }
    public void setBoundsInParent(android.graphics.Rect r) { bp.set(r); }
    public void getBoundsInScreen(android.graphics.Rect r) { r.set(bs); }
    public void setBoundsInScreen(android.graphics.Rect r) { bs.set(r); }
    public void getBoundsInWindow(android.graphics.Rect r) { r.set(bs); }
    public void setBoundsInWindow(android.graphics.Rect r) { bs.set(r); }
    public CharSequence getText() { return text; } public void setText(CharSequence t) { text = t; }
    public CharSequence getClassName() { return className; } public void setClassName(CharSequence t) { className = t; }
    public CharSequence getContentDescription() { return desc; } public void setContentDescription(CharSequence t) { desc = t; }
    public CharSequence getPackageName() { return pkg; } public void setPackageName(CharSequence t) { pkg = t; }
    public CharSequence getHintText() { return hint; } public void setHintText(CharSequence t) { hint = t; }
    public CharSequence getError() { return error; } public void setError(CharSequence t) { error = t; }
    public CharSequence getPaneTitle() { return pane; } public void setPaneTitle(CharSequence t) { pane = t; }
    public CharSequence getStateDescription() { return state; } public void setStateDescription(CharSequence t) { state = t; }
    public CharSequence getTooltipText() { return tooltip; } public void setTooltipText(CharSequence t) { tooltip = t; }
    public String getUniqueId() { return uniqueId == null ? null : uniqueId.toString(); } public void setUniqueId(String t) { uniqueId = t; }
    public CharSequence getContainerTitle() { return container; } public void setContainerTitle(CharSequence t) { container = t; }
    public String getViewIdResourceName() { return null; } public void setViewIdResourceName(String s) {}
    public boolean isCheckable() { return checkable; } public void setCheckable(boolean b) { checkable = b; }
    public boolean isChecked() { return checked; } public void setChecked(boolean b) { checked = b; }
    public boolean isFocusable() { return focusable; } public void setFocusable(boolean b) { focusable = b; }
    public boolean isFocused() { return focused; } public void setFocused(boolean b) { focused = b; }
    public boolean isSelected() { return selected; } public void setSelected(boolean b) { selected = b; }
    public boolean isClickable() { return clickable; } public void setClickable(boolean b) { clickable = b; }
    public boolean isLongClickable() { return longClickable; } public void setLongClickable(boolean b) { longClickable = b; }
    public boolean isEnabled() { return enabled; } public void setEnabled(boolean b) { enabled = b; }
    public boolean isPassword() { return password; } public void setPassword(boolean b) { password = b; }
    public boolean isScrollable() { return scrollable; } public void setScrollable(boolean b) { scrollable = b; }
    public boolean isVisibleToUser() { return visible; } public void setVisibleToUser(boolean b) { visible = b; }
    public boolean isAccessibilityFocused() { return accFocused; } public void setAccessibilityFocused(boolean b) { accFocused = b; }
    public boolean isEditable() { return editable; } public void setEditable(boolean b) { editable = b; }
    public boolean isHeading() { return heading; } public void setHeading(boolean b) { heading = b; }
    public boolean isDismissable() { return dismissable; } public void setDismissable(boolean b) { dismissable = b; }
    public boolean isMultiLine() { return multiLine; } public void setMultiLine(boolean b) { multiLine = b; }
    public boolean isContentInvalid() { return contentInvalid; } public void setContentInvalid(boolean b) { contentInvalid = b; }
    public boolean isContextClickable() { return contextClickable; } public void setContextClickable(boolean b) { contextClickable = b; }
    public boolean isImportantForAccessibility() { return importantForA11y; } public void setImportantForAccessibility(boolean b) { importantForA11y = b; }
    public boolean isScreenReaderFocusable() { return screenReaderFocusable; } public void setScreenReaderFocusable(boolean b) { screenReaderFocusable = b; }
    public boolean isShowingHintText() { return showingHint; } public void setShowingHintText(boolean b) { showingHint = b; }
    public boolean canOpenPopup() { return canOpenPopup; } public void setCanOpenPopup(boolean b) { canOpenPopup = b; }
    public boolean isTextEntryKey() { return false; } public void setTextEntryKey(boolean b) {}
    public boolean isTextSelectable() { return false; } public void setTextSelectable(boolean b) {}
    public boolean isGranularScrollingSupported() { return false; } public void setGranularScrollingSupported(boolean b) {}
    public void setRequestInitialAccessibilityFocus(boolean b) {}
    public void setMinDurationBetweenContentChanges(java.time.Duration d) {}
    public int getInputType() { return inputType; } public void setInputType(int t) { inputType = t; }
    public int getMaxTextLength() { return maxLen; } public void setMaxTextLength(int t) { maxLen = t; }
    public int getLiveRegion() { return liveRegion; } public void setLiveRegion(int t) { liveRegion = t; }
    public int getMovementGranularities() { return movement; } public void setMovementGranularities(int t) { movement = t; }
    public int getDrawingOrder() { return drawingOrder; } public void setDrawingOrder(int t) { drawingOrder = t; }
    public int getTextSelectionStart() { return selStart; } public int getTextSelectionEnd() { return selEnd; }
    public void setTextSelection(int s, int e) { selStart = s; selEnd = e; }
    public CollectionInfo getCollectionInfo() { return ci; } public void setCollectionInfo(CollectionInfo c) { ci = c; }
    public CollectionItemInfo getCollectionItemInfo() { return cii; } public void setCollectionItemInfo(CollectionItemInfo c) { cii = c; }
    public RangeInfo getRangeInfo() { return ri; } public void setRangeInfo(RangeInfo r) { ri = r; }
    public android.os.Bundle getExtras() { return extras; }
    public List<String> getAvailableExtraData() { return new ArrayList<>(); }
    public void setAvailableExtraData(List<String> l) {}
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}

    public static final class AccessibilityAction implements android.os.Parcelable {
        public static final AccessibilityAction ACTION_SHOW_ON_SCREEN = new AccessibilityAction(16908342, null);
        public static final AccessibilityAction ACTION_SCROLL_TO_POSITION = new AccessibilityAction(16908343, null);
        public static final AccessibilityAction ACTION_SCROLL_UP = new AccessibilityAction(16908344, null);
        public static final AccessibilityAction ACTION_SCROLL_LEFT = new AccessibilityAction(16908345, null);
        public static final AccessibilityAction ACTION_SCROLL_DOWN = new AccessibilityAction(16908346, null);
        public static final AccessibilityAction ACTION_SCROLL_RIGHT = new AccessibilityAction(16908347, null);
        public static final AccessibilityAction ACTION_CONTEXT_CLICK = new AccessibilityAction(16908348, null);
        public static final AccessibilityAction ACTION_SET_PROGRESS = new AccessibilityAction(16908349, null);
        public static final AccessibilityAction ACTION_MOVE_WINDOW = new AccessibilityAction(16908354, null);
        public static final AccessibilityAction ACTION_SHOW_TOOLTIP = new AccessibilityAction(16908356, null);
        public static final AccessibilityAction ACTION_HIDE_TOOLTIP = new AccessibilityAction(16908357, null);
        public static final AccessibilityAction ACTION_PAGE_UP = new AccessibilityAction(16908358, null);
        public static final AccessibilityAction ACTION_PAGE_DOWN = new AccessibilityAction(16908359, null);
        public static final AccessibilityAction ACTION_PAGE_LEFT = new AccessibilityAction(16908360, null);
        public static final AccessibilityAction ACTION_PAGE_RIGHT = new AccessibilityAction(16908361, null);
        public static final AccessibilityAction ACTION_PRESS_AND_HOLD = new AccessibilityAction(16908362, null);
        public static final AccessibilityAction ACTION_IME_ENTER = new AccessibilityAction(16908372, null);
        public static final AccessibilityAction ACTION_DRAG_START = new AccessibilityAction(16908374, null);
        public static final AccessibilityAction ACTION_DRAG_DROP = new AccessibilityAction(16908375, null);
        public static final AccessibilityAction ACTION_DRAG_CANCEL = new AccessibilityAction(16908376, null);
        public static final AccessibilityAction ACTION_SHOW_TEXT_SUGGESTIONS = new AccessibilityAction(16908377, null);
        public static final AccessibilityAction ACTION_SCROLL_IN_DIRECTION = new AccessibilityAction(16908378, null);
        public static final AccessibilityAction ACTION_FOCUS = new AccessibilityAction(1, null);
        public static final AccessibilityAction ACTION_CLEAR_FOCUS = new AccessibilityAction(2, null);
        public static final AccessibilityAction ACTION_SELECT = new AccessibilityAction(4, null);
        public static final AccessibilityAction ACTION_CLEAR_SELECTION = new AccessibilityAction(8, null);
        public static final AccessibilityAction ACTION_CLICK = new AccessibilityAction(16, null);
        public static final AccessibilityAction ACTION_LONG_CLICK = new AccessibilityAction(32, null);
        public static final AccessibilityAction ACTION_ACCESSIBILITY_FOCUS = new AccessibilityAction(64, null);
        public static final AccessibilityAction ACTION_CLEAR_ACCESSIBILITY_FOCUS = new AccessibilityAction(128, null);
        public static final AccessibilityAction ACTION_NEXT_AT_MOVEMENT_GRANULARITY = new AccessibilityAction(256, null);
        public static final AccessibilityAction ACTION_PREVIOUS_AT_MOVEMENT_GRANULARITY = new AccessibilityAction(512, null);
        public static final AccessibilityAction ACTION_NEXT_HTML_ELEMENT = new AccessibilityAction(1024, null);
        public static final AccessibilityAction ACTION_PREVIOUS_HTML_ELEMENT = new AccessibilityAction(2048, null);
        public static final AccessibilityAction ACTION_SCROLL_FORWARD = new AccessibilityAction(4096, null);
        public static final AccessibilityAction ACTION_SCROLL_BACKWARD = new AccessibilityAction(8192, null);
        public static final AccessibilityAction ACTION_COPY = new AccessibilityAction(16384, null);
        public static final AccessibilityAction ACTION_PASTE = new AccessibilityAction(32768, null);
        public static final AccessibilityAction ACTION_CUT = new AccessibilityAction(65536, null);
        public static final AccessibilityAction ACTION_SET_SELECTION = new AccessibilityAction(131072, null);
        public static final AccessibilityAction ACTION_EXPAND = new AccessibilityAction(262144, null);
        public static final AccessibilityAction ACTION_COLLAPSE = new AccessibilityAction(524288, null);
        public static final AccessibilityAction ACTION_DISMISS = new AccessibilityAction(1048576, null);
        public static final AccessibilityAction ACTION_SET_TEXT = new AccessibilityAction(2097152, null);
        private final int id; private final CharSequence label;
        public AccessibilityAction(int id, CharSequence label) { this.id = id; this.label = label; }
        public int getId() { return id; }
        public CharSequence getLabel() { return label; }
        public int describeContents() { return 0; }
        public void writeToParcel(android.os.Parcel p, int f) {}
        public boolean equals(Object o) { return o instanceof AccessibilityAction && ((AccessibilityAction) o).id == id; }
        public int hashCode() { return id; }
    }
    public static final class CollectionInfo {
        public static final int SELECTION_MODE_NONE = 0, SELECTION_MODE_SINGLE = 1, SELECTION_MODE_MULTIPLE = 2, UNDEFINED = -1;
        private final int rows, cols, mode; private final boolean hier;
        public CollectionInfo(int r, int c, boolean h) { this(r, c, h, 0); }
        public CollectionInfo(int r, int c, boolean h, int m) { rows = r; cols = c; hier = h; mode = m; }
        public static CollectionInfo obtain(int r, int c, boolean h) { return new CollectionInfo(r, c, h); }
        public static CollectionInfo obtain(int r, int c, boolean h, int m) { return new CollectionInfo(r, c, h, m); }
        public int getRowCount() { return rows; } public int getColumnCount() { return cols; } public boolean isHierarchical() { return hier; } public int getSelectionMode() { return mode; }
        public int getItemCount() { return -1; } public int getImportantForAccessibilityItemCount() { return -1; }
    }
    public static final class CollectionItemInfo {
        private final int ri, rs, ci, cs; private final boolean heading, selected;
        public CollectionItemInfo(int ri, int rs, int ci, int cs, boolean h) { this(ri, rs, ci, cs, h, false); }
        public CollectionItemInfo(int ri, int rs, int ci, int cs, boolean h, boolean s) { this.ri = ri; this.rs = rs; this.ci = ci; this.cs = cs; heading = h; selected = s; }
        public static CollectionItemInfo obtain(int ri, int rs, int ci, int cs, boolean h) { return new CollectionItemInfo(ri, rs, ci, cs, h); }
        public static CollectionItemInfo obtain(int ri, int rs, int ci, int cs, boolean h, boolean s) { return new CollectionItemInfo(ri, rs, ci, cs, h, s); }
        public int getRowIndex() { return ri; } public int getRowSpan() { return rs; } public int getColumnIndex() { return ci; } public int getColumnSpan() { return cs; }
        public boolean isHeading() { return heading; } public boolean isSelected() { return selected; }
        public String getRowTitle() { return null; } public String getColumnTitle() { return null; }
    }
    public static final class RangeInfo {
        public static final int RANGE_TYPE_INT = 0, RANGE_TYPE_FLOAT = 1, RANGE_TYPE_PERCENT = 2;
        private final int type; private final float min, max, cur;
        public RangeInfo(int t, float a, float b, float c) { type = t; min = a; max = b; cur = c; }
        public static RangeInfo obtain(int t, float a, float b, float c) { return new RangeInfo(t, a, b, c); }
        public int getType() { return type; } public float getMin() { return min; } public float getMax() { return max; } public float getCurrent() { return cur; }
    }
}
