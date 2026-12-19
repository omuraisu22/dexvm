package android.widget;

import android.content.Context;
import android.util.AttributeSet;

public abstract class AbsListView extends AdapterView<ListAdapter> {
    public interface OnScrollListener {
        int SCROLL_STATE_IDLE = 0;
        void onScrollStateChanged(AbsListView view, int scrollState);
        void onScroll(AbsListView view, int firstVisibleItem, int visibleItemCount, int totalItemCount);
    }
    public AbsListView(Context c) { super(c); }
    public AbsListView(Context c, AttributeSet a) { super(c, a); }
    @Override public void setAdapter(ListAdapter a) { super.setAdapter(a); }
    @Override public ListAdapter getAdapter() { return super.getAdapter(); }
    public void setOnScrollListener(OnScrollListener l) {}
    public void setChoiceMode(int m) {}
    public void setFastScrollEnabled(boolean b) {}
    public void smoothScrollToPosition(int p) {}
    public void setTextFilterEnabled(boolean b) {}
}
