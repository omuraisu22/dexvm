package androidx.recyclerview.widget;

import android.content.Context;
import android.util.AttributeSet;

public class StaggeredGridLayoutManager extends RecyclerView.LayoutManager {
    public static final int HORIZONTAL = 0, VERTICAL = 1, GAP_HANDLING_NONE = 0, GAP_HANDLING_MOVE_ITEMS_BETWEEN_SPANS = 2;
    int span, orientation;
    public StaggeredGridLayoutManager(int span, int orientation) { this.span = span; this.orientation = orientation; }
    public StaggeredGridLayoutManager(Context c, AttributeSet a, int s, int t) { span = 2; }
    @Override void apply() { if (rv != null) dexvm.Host.cls(rv, "rv-g" + Math.max(1, Math.min(span, 8))); }
    public void setSpanCount(int n) { span = n; apply(); }
    public int getSpanCount() { return span; }
    public void setGapStrategy(int g) {}
    public void setOrientation(int o) { orientation = o; }
}
