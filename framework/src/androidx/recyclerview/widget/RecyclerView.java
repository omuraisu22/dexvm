package androidx.recyclerview.widget;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Rect;
import android.util.AttributeSet;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import java.util.ArrayList;
import java.util.List;

/**
 * DexVM 版の RecyclerView。行（ViewHolder）を全部作って上から並べる（ページがスクロールする）。
 * 中身が変わったと知らされたら、その行だけ作り直す・足す・消す
 */
public class RecyclerView extends dexvm.ListBase {
    public static final int HORIZONTAL = 0, VERTICAL = 1, NO_POSITION = -1, INVALID_TYPE = -1;
    public static final long NO_ID = -1;
    public static final int SCROLL_STATE_IDLE = 0, SCROLL_STATE_DRAGGING = 1, SCROLL_STATE_SETTLING = 2;
    public static final int TOUCH_SLOP_DEFAULT = 0, TOUCH_SLOP_PAGING = 1;

    Adapter adapter;
    LayoutManager layout;
    final List<ViewHolder> holders = new ArrayList<>();
    final List<ItemDecoration> decorations = new ArrayList<>();
    final List<OnScrollListener> scrollListeners = new ArrayList<>();
    private ItemAnimator animator;
    private RecycledViewPool pool = new RecycledViewPool();
    private final AdapterDataObserver observer = new AdapterDataObserver() {
        @Override public void onChanged() { rebuild(); }
        @Override public void onItemRangeChanged(int start, int n) { for (int i = start; i < start + n && i < holders.size(); i++) bind(holders.get(i), i); }
        @Override public void onItemRangeChanged(int start, int n, Object payload) { onItemRangeChanged(start, n); }
        @Override public void onItemRangeInserted(int start, int n) {
            for (int i = 0; i < n; i++) { ViewHolder h = make(start + i); holders.add(start + i, h); addView(h.itemView, start + i); }
            renumber(); for (int i = start; i < start + n; i++) bind(holders.get(i), i);
        }
        @Override public void onItemRangeRemoved(int start, int n) {
            for (int i = 0; i < n && start < holders.size(); i++) { ViewHolder h = holders.remove(start); removeView(h.itemView); h.pos = NO_POSITION; adapter.onViewRecycled(h); }
            renumber();
        }
        @Override public void onItemRangeMoved(int from, int to, int n) {
            if (n != 1 || from >= holders.size() || to >= holders.size()) { rebuild(); return; }
            ViewHolder h = holders.remove(from); removeView(h.itemView);
            holders.add(to, h); addView(h.itemView, to); renumber();
        }
    };

    public RecyclerView(Context c) { super(c); dexvm.Host.cls(this, "rv"); }
    public RecyclerView(Context c, AttributeSet a) { super(c, a); dexvm.Host.cls(this, "rv"); }
    public RecyclerView(Context c, AttributeSet a, int s) { super(c, a); dexvm.Host.cls(this, "rv"); }

    // MARK: 行を作る・並べる
    ViewHolder make(int pos) {
        int type = adapter.getItemViewType(pos);
        ViewHolder h = adapter.createViewHolder(this, type);
        h.type = type; h.owner = this;
        return h;
    }
    void bind(ViewHolder h, int pos) { h.pos = pos; h.bindingAdapter = adapter; adapter.bindViewHolder(h, pos); }
    void renumber() { for (int i = 0; i < holders.size(); i++) holders.get(i).pos = i; }
    void rebuild() {
        int n = adapter == null ? 0 : adapter.getItemCount();
        List<ViewHolder> old = new ArrayList<>(holders);
        holders.clear();
        removeAllViews();
        for (int i = 0; i < n; i++) {
            ViewHolder h = null;
            int type = adapter.getItemViewType(i);
            for (int j = 0; j < old.size(); j++) if (old.get(j).type == type) { h = old.remove(j); break; }
            if (h == null) h = make(i);
            holders.add(h); addView(h.itemView);
            bind(h, i);
        }
        for (ViewHolder h : old) { h.pos = NO_POSITION; adapter.onViewRecycled(h); }
    }

    // MARK: 決まった書き方
    public void setAdapter(Adapter a) {
        if (adapter != null) { adapter.unregisterAdapterDataObserver(observer); adapter.onDetachedFromRecyclerView(this); }
        for (ViewHolder h : holders) h.pos = NO_POSITION;
        holders.clear(); removeAllViews();
        adapter = a;
        if (a != null) { a.registerAdapterDataObserver(observer); a.onAttachedToRecyclerView(this); }
        rebuild();
    }
    public void swapAdapter(Adapter a, boolean remove) { setAdapter(a); }
    public Adapter getAdapter() { return adapter; }
    public void setLayoutManager(LayoutManager m) {
        layout = m;
        if (m != null) { m.rv = this; m.apply(); }
    }
    public LayoutManager getLayoutManager() { return layout; }
    public void setHasFixedSize(boolean b) {}
    public boolean hasFixedSize() { return false; }
    public void addItemDecoration(ItemDecoration d) { addItemDecoration(d, -1); }
    public void addItemDecoration(ItemDecoration d, int index) {
        decorations.add(d);
        if (d instanceof DividerItemDecoration) dexvm.Host.cls(this, "rv-div");
    }
    public void removeItemDecoration(ItemDecoration d) { decorations.remove(d); }
    public int getItemDecorationCount() { return decorations.size(); }
    public ItemDecoration getItemDecorationAt(int i) { return decorations.get(i); }
    public void invalidateItemDecorations() {}
    public void setItemAnimator(ItemAnimator a) { animator = a; }
    public ItemAnimator getItemAnimator() { return animator; }
    public void setRecycledViewPool(RecycledViewPool p) { pool = p; }
    public RecycledViewPool getRecycledViewPool() { return pool; }
    public void setItemViewCacheSize(int n) {}
    public void addOnScrollListener(OnScrollListener l) { scrollListeners.add(l); }
    public void removeOnScrollListener(OnScrollListener l) { scrollListeners.remove(l); }
    public void clearOnScrollListeners() { scrollListeners.clear(); }
    public void setOnScrollListener(OnScrollListener l) { scrollListeners.clear(); if (l != null) scrollListeners.add(l); }
    public void addOnItemTouchListener(OnItemTouchListener l) {}
    public void removeOnItemTouchListener(OnItemTouchListener l) {}
    public void addOnChildAttachStateChangeListener(OnChildAttachStateChangeListener l) {}
    public void removeOnChildAttachStateChangeListener(OnChildAttachStateChangeListener l) {}
    public void scrollToPosition(int p) { if (p >= 0 && p < holders.size()) dexvm.Host.scrollTo(holders.get(p).itemView); }
    public void smoothScrollToPosition(int p) { scrollToPosition(p); }
    public void scrollBy(int x, int y) {}
    public void smoothScrollBy(int x, int y) {}
    public void stopScroll() {}
    public int getScrollState() { return SCROLL_STATE_IDLE; }
    public boolean isComputingLayout() { return false; }
    public boolean isAnimating() { return false; }
    public boolean hasPendingAdapterUpdates() { return false; }
    public void setClipToPadding(boolean b) {}
    public void setPreserveFocusAfterLayout(boolean b) {}
    public void setScrollingTouchSlop(int s) {}
    public void setEdgeEffectFactory(Object f) {}
    public boolean canScrollVertically(int d) { return true; }
    public boolean canScrollHorizontally(int d) { return layout instanceof LinearLayoutManager && ((LinearLayoutManager) layout).orientation == HORIZONTAL; }

    public ViewHolder getChildViewHolder(View v) { for (ViewHolder h : holders) if (h.itemView == v) return h; return null; }
    public ViewHolder findContainingViewHolder(View v) {
        while (v != null) { ViewHolder h = getChildViewHolder(v); if (h != null) return h; Object p = v.getParent(); v = p instanceof View ? (View) p : null; }
        return null;
    }
    public View findContainingItemView(View v) { ViewHolder h = findContainingViewHolder(v); return h == null ? null : h.itemView; }
    public int getChildAdapterPosition(View v) { ViewHolder h = getChildViewHolder(v); return h == null ? NO_POSITION : h.pos; }
    public int getChildLayoutPosition(View v) { return getChildAdapterPosition(v); }
    public long getChildItemId(View v) { ViewHolder h = getChildViewHolder(v); return h == null ? NO_ID : h.getItemId(); }
    public ViewHolder findViewHolderForAdapterPosition(int p) { return p >= 0 && p < holders.size() ? holders.get(p) : null; }
    public ViewHolder findViewHolderForLayoutPosition(int p) { return findViewHolderForAdapterPosition(p); }
    public ViewHolder findViewHolderForItemId(long id) { for (ViewHolder h : holders) if (h.getItemId() == id) return h; return null; }
    public View findChildViewUnder(float x, float y) { return null; }

    // MARK: 中のクラス
    public static abstract class Adapter<VH extends ViewHolder> {
        public enum StateRestorationPolicy { ALLOW, PREVENT_WHEN_EMPTY, PREVENT }
        private final List<AdapterDataObserver> observers = new ArrayList<>();
        private boolean stableIds;
        private StateRestorationPolicy policy = StateRestorationPolicy.ALLOW;
        public Adapter() {}
        public abstract VH onCreateViewHolder(ViewGroup parent, int viewType);
        public abstract void onBindViewHolder(VH holder, int position);
        public void onBindViewHolder(VH holder, int position, List<Object> payloads) { onBindViewHolder(holder, position); }
        public abstract int getItemCount();
        public int getItemViewType(int position) { return 0; }
        public long getItemId(int position) { return NO_ID; }
        public void setHasStableIds(boolean b) { stableIds = b; }
        public final boolean hasStableIds() { return stableIds; }
        public final VH createViewHolder(ViewGroup parent, int viewType) { VH h = onCreateViewHolder(parent, viewType); h.type = viewType; return h; }
        public final void bindViewHolder(VH holder, int position) {
            holder.pos = position;
            if (stableIds) holder.id = getItemId(position);
            onBindViewHolder(holder, position, new ArrayList<>());
        }
        public void onViewRecycled(VH holder) {}
        public boolean onFailedToRecycleView(VH holder) { return false; }
        public void onViewAttachedToWindow(VH holder) {}
        public void onViewDetachedFromWindow(VH holder) {}
        public void onAttachedToRecyclerView(RecyclerView rv) {}
        public void onDetachedFromRecyclerView(RecyclerView rv) {}
        public final boolean hasObservers() { return !observers.isEmpty(); }
        public void registerAdapterDataObserver(AdapterDataObserver o) { observers.add(o); }
        public void unregisterAdapterDataObserver(AdapterDataObserver o) { observers.remove(o); }
        public void setStateRestorationPolicy(StateRestorationPolicy p) { policy = p; }
        public final StateRestorationPolicy getStateRestorationPolicy() { return policy; }
        public int findRelativeAdapterPositionIn(Adapter<? extends ViewHolder> a, ViewHolder h, int p) { return a == this ? p : NO_POSITION; }
        private List<AdapterDataObserver> obs() { return new ArrayList<>(observers); }
        public final void notifyDataSetChanged() { for (AdapterDataObserver o : obs()) o.onChanged(); }
        public final void notifyItemChanged(int p) { notifyItemRangeChanged(p, 1); }
        public final void notifyItemChanged(int p, Object payload) { notifyItemRangeChanged(p, 1, payload); }
        public final void notifyItemRangeChanged(int s, int n) { for (AdapterDataObserver o : obs()) o.onItemRangeChanged(s, n); }
        public final void notifyItemRangeChanged(int s, int n, Object payload) { for (AdapterDataObserver o : obs()) o.onItemRangeChanged(s, n, payload); }
        public final void notifyItemInserted(int p) { notifyItemRangeInserted(p, 1); }
        public final void notifyItemMoved(int from, int to) { for (AdapterDataObserver o : obs()) o.onItemRangeMoved(from, to, 1); }
        public final void notifyItemRangeInserted(int s, int n) { for (AdapterDataObserver o : obs()) o.onItemRangeInserted(s, n); }
        public final void notifyItemRemoved(int p) { notifyItemRangeRemoved(p, 1); }
        public final void notifyItemRangeRemoved(int s, int n) { for (AdapterDataObserver o : obs()) o.onItemRangeRemoved(s, n); }
    }

    public static abstract class AdapterDataObserver {
        public void onChanged() {}
        public void onItemRangeChanged(int s, int n) {}
        public void onItemRangeChanged(int s, int n, Object payload) { onItemRangeChanged(s, n); }
        public void onItemRangeInserted(int s, int n) {}
        public void onItemRangeRemoved(int s, int n) {}
        public void onItemRangeMoved(int from, int to, int n) {}
        public void onStateRestorationPolicyChanged() {}
    }

    public static abstract class ViewHolder {
        public final View itemView;
        int pos = NO_POSITION, type, oldPos = NO_POSITION;
        long id = NO_ID;
        boolean recyclable = true;
        RecyclerView owner;
        Adapter<? extends ViewHolder> bindingAdapter;
        public ViewHolder(View v) {
            if (v == null) throw new IllegalArgumentException("itemView may not be null");
            itemView = v;
        }
        public final int getAdapterPosition() { return pos; }
        public final int getBindingAdapterPosition() { return pos; }
        public final int getAbsoluteAdapterPosition() { return pos; }
        public final int getLayoutPosition() { return pos; }
        public final int getPosition() { return pos; }
        public final int getOldPosition() { return oldPos; }
        public final long getItemId() { return id; }
        public final int getItemViewType() { return type; }
        public final Adapter<? extends ViewHolder> getBindingAdapter() { return bindingAdapter; }
        public final void setIsRecyclable(boolean b) { recyclable = b; }
        public final boolean isRecyclable() { return recyclable; }
        @Override public String toString() { return "ViewHolder{" + pos + "}"; }
    }

    public static abstract class LayoutManager {
        RecyclerView rv;
        public LayoutManager() {}
        void apply() {}
        public RecyclerView.LayoutParams generateDefaultLayoutParams() { return new RecyclerView.LayoutParams(-1, -2); }
        public int getChildCount() { return rv == null ? 0 : rv.getChildCount(); }
        public View getChildAt(int i) { return rv == null ? null : rv.getChildAt(i); }
        public int getItemCount() { return rv == null || rv.adapter == null ? 0 : rv.adapter.getItemCount(); }
        public View findViewByPosition(int p) { ViewHolder h = rv == null ? null : rv.findViewHolderForAdapterPosition(p); return h == null ? null : h.itemView; }
        public int getPosition(View v) { return rv == null ? NO_POSITION : rv.getChildAdapterPosition(v); }
        public void scrollToPosition(int p) { if (rv != null) rv.scrollToPosition(p); }
        public void smoothScrollToPosition(RecyclerView r, State s, int p) { scrollToPosition(p); }
        public boolean canScrollVertically() { return true; }
        public boolean canScrollHorizontally() { return false; }
        public void setAutoMeasureEnabled(boolean b) {}
        public boolean isAutoMeasureEnabled() { return true; }
        public void setItemPrefetchEnabled(boolean b) {}
        public void setMeasurementCacheEnabled(boolean b) {}
        public void requestLayout() {}
        public boolean supportsPredictiveItemAnimations() { return false; }
        public void onLayoutChildren(Recycler r, State s) {}
        public int getWidth() { return rv == null ? 0 : rv.getWidth(); }
        public int getHeight() { return rv == null ? 0 : rv.getHeight(); }
    }

    public static class LayoutParams extends ViewGroup.MarginLayoutParams {
        public LayoutParams(int w, int h) { super(w, h); }
        public LayoutParams(ViewGroup.LayoutParams lp) { super(lp.width, lp.height); }
        public int getViewAdapterPosition() { return NO_POSITION; }
        public int getViewLayoutPosition() { return NO_POSITION; }
    }

    public static class State {
        public int getItemCount() { return 0; }
        public boolean isPreLayout() { return false; }
        public boolean willRunPredictiveAnimations() { return false; }
    }

    public final class Recycler {
        public View getViewForPosition(int p) { ViewHolder h = findViewHolderForAdapterPosition(p); return h == null ? null : h.itemView; }
    }

    public static class RecycledViewPool {
        public void setMaxRecycledViews(int type, int max) {}
        public void clear() {}
    }

    public static abstract class ItemDecoration {
        public void onDraw(Canvas c, RecyclerView parent, State s) {}
        public void onDrawOver(Canvas c, RecyclerView parent, State s) {}
        public void getItemOffsets(Rect out, View v, RecyclerView parent, State s) { out.set(0, 0, 0, 0); }
    }

    public static abstract class OnScrollListener {
        public void onScrollStateChanged(RecyclerView rv, int state) {}
        public void onScrolled(RecyclerView rv, int dx, int dy) {}
    }

    public interface OnItemTouchListener {
        boolean onInterceptTouchEvent(RecyclerView rv, MotionEvent e);
        void onTouchEvent(RecyclerView rv, MotionEvent e);
        void onRequestDisallowInterceptTouchEvent(boolean b);
    }
    public static class SimpleOnItemTouchListener implements OnItemTouchListener {
        public boolean onInterceptTouchEvent(RecyclerView rv, MotionEvent e) { return false; }
        public void onTouchEvent(RecyclerView rv, MotionEvent e) {}
        public void onRequestDisallowInterceptTouchEvent(boolean b) {}
    }
    public interface OnChildAttachStateChangeListener {
        void onChildViewAttachedToWindow(View v);
        void onChildViewDetachedFromWindow(View v);
    }
    public interface RecyclerListener { void onViewRecycled(ViewHolder h); }
    public void setRecyclerListener(RecyclerListener l) {}
    public void addRecyclerListener(RecyclerListener l) {}

    public static abstract class ItemAnimator {
        public long getAddDuration() { return 0; }
        public long getRemoveDuration() { return 0; }
        public long getMoveDuration() { return 0; }
        public long getChangeDuration() { return 0; }
        public void setAddDuration(long d) {}
        public void setRemoveDuration(long d) {}
        public void setMoveDuration(long d) {}
        public void setChangeDuration(long d) {}
        public boolean isRunning() { return false; }
        public void endAnimations() {}
    }
}
