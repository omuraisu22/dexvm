package androidx.recyclerview.widget;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版: 縦か横に並べる（ページの CSS で） */
public class LinearLayoutManager extends RecyclerView.LayoutManager {
    public static final int HORIZONTAL = 0, VERTICAL = 1, INVALID_OFFSET = Integer.MIN_VALUE;
    int orientation = VERTICAL;
    boolean reverse, fromEnd;
    public LinearLayoutManager(Context c) {}
    public LinearLayoutManager(Context c, int orientation, boolean reverse) { this.orientation = orientation; this.reverse = reverse; }
    public LinearLayoutManager(Context c, AttributeSet a, int s, int t) {}
    @Override void apply() { if (rv != null) dexvm.Host.cls(rv, orientation == HORIZONTAL ? "rv-h" : "rv-v"); }
    public void setOrientation(int o) { orientation = o; apply(); }
    public int getOrientation() { return orientation; }
    public void setReverseLayout(boolean b) { reverse = b; }
    public boolean getReverseLayout() { return reverse; }
    public void setStackFromEnd(boolean b) { fromEnd = b; }
    public boolean getStackFromEnd() { return fromEnd; }
    public void setSmoothScrollbarEnabled(boolean b) {}
    public void setInitialPrefetchItemCount(int n) {}
    @Override public boolean canScrollVertically() { return orientation == VERTICAL; }
    @Override public boolean canScrollHorizontally() { return orientation == HORIZONTAL; }
    public int findFirstVisibleItemPosition() { return getItemCount() == 0 ? RecyclerView.NO_POSITION : 0; }
    public int findFirstCompletelyVisibleItemPosition() { return findFirstVisibleItemPosition(); }
    public int findLastVisibleItemPosition() { return getItemCount() - 1; }
    public int findLastCompletelyVisibleItemPosition() { return getItemCount() - 1; }
    public void scrollToPositionWithOffset(int p, int off) { scrollToPosition(p); }
}
