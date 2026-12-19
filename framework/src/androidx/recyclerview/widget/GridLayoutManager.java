package androidx.recyclerview.widget;

import android.content.Context;
import android.util.AttributeSet;

/** DexVM 版: 何列かに並べる（ページの CSS の grid で） */
public class GridLayoutManager extends LinearLayoutManager {
    public static final int DEFAULT_SPAN_COUNT = -1;
    int span;
    SpanSizeLookup lookup = new DefaultSpanSizeLookup();
    public GridLayoutManager(Context c, int span) { super(c); this.span = span; }
    public GridLayoutManager(Context c, int span, int orientation, boolean reverse) { super(c, orientation, reverse); this.span = span; }
    public GridLayoutManager(Context c, AttributeSet a, int s, int t) { super(c); span = 2; }
    @Override void apply() { if (rv != null) dexvm.Host.cls(rv, "rv-g" + Math.max(1, Math.min(span, 8))); }
    public void setSpanCount(int n) { span = n; apply(); }
    public int getSpanCount() { return span; }
    public void setSpanSizeLookup(SpanSizeLookup l) { lookup = l; }
    public SpanSizeLookup getSpanSizeLookup() { return lookup; }
    public static abstract class SpanSizeLookup {
        public abstract int getSpanSize(int position);
        public int getSpanIndex(int position, int spanCount) { return position % spanCount; }
        public int getSpanGroupIndex(int position, int spanCount) { return position / spanCount; }
        public void setSpanIndexCacheEnabled(boolean b) {}
        public void setSpanGroupIndexCacheEnabled(boolean b) {}
        public void invalidateSpanIndexCache() {}
    }
    public static final class DefaultSpanSizeLookup extends SpanSizeLookup {
        public int getSpanSize(int position) { return 1; }
    }
}
