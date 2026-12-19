package android.widget;

import android.content.Context;
import android.database.DataSetObserver;
import android.util.AttributeSet;
import android.view.View;

/** 一覧の部品の土台。adapter の getView で作った部品を、上から順に並べる */
public abstract class AdapterView<T extends Adapter> extends dexvm.ListBase {
    public interface OnItemClickListener { void onItemClick(AdapterView<?> parent, View view, int position, long id); }
    public interface OnItemLongClickListener { boolean onItemLongClick(AdapterView<?> parent, View view, int position, long id); }
    public interface OnItemSelectedListener {
        void onItemSelected(AdapterView<?> parent, View view, int position, long id);
        void onNothingSelected(AdapterView<?> parent);
    }
    public static final int INVALID_POSITION = -1;
    public static final long INVALID_ROW_ID = Long.MIN_VALUE;

    private OnItemClickListener click;
    private OnItemLongClickListener longClick;
    private OnItemSelectedListener selected;
    private View emptyView;
    T adapter;
    private final DataSetObserver observer = new DataSetObserver() {
        @Override public void onChanged() { refresh(); }
        @Override public void onInvalidated() { refresh(); }
    };

    public AdapterView(Context c) { super(c); }
    public AdapterView(Context c, AttributeSet a) { super(c, a); }

    public T getAdapter() { return adapter; }
    public void setAdapter(T a) {
        if (adapter != null) adapter.unregisterDataSetObserver(observer);
        adapter = a;
        if (a != null) a.registerDataSetObserver(observer);
        refresh();
    }
    public int getCount() { return adapter == null ? 0 : adapter.getCount(); }
    public Object getItemAtPosition(int p) { return adapter == null || p < 0 ? null : adapter.getItem(p); }
    public long getItemIdAtPosition(int p) { return adapter == null || p < 0 ? INVALID_ROW_ID : adapter.getItemId(p); }
    public void setOnItemClickListener(OnItemClickListener l) { click = l; }
    public OnItemClickListener getOnItemClickListener() { return click; }
    public void setOnItemLongClickListener(OnItemLongClickListener l) { longClick = l; }
    public void setOnItemSelectedListener(OnItemSelectedListener l) { selected = l; }
    public final OnItemSelectedListener getOnItemSelectedListener() { return selected; }
    public final OnItemLongClickListener getOnItemLongClickListener() { return longClick; }
    public void setEmptyView(View v) { emptyView = v; refreshEmpty(); }
    public View getEmptyView() { return emptyView; }
    public int getSelectedItemPosition() { return INVALID_POSITION; }
    public Object getSelectedItem() { return null; }
    public View getSelectedView() { return null; }
    public void setSelection(int position) {}
    public int getPositionForView(View v) {
        for (int i = 0; i < getChildCount(); i++) if (getChildAt(i) == v) return i;
        return INVALID_POSITION;
    }
    public int getFirstVisiblePosition() { return 0; }
    public int getLastVisiblePosition() { return getChildCount() - 1; }

    public boolean performItemClick(View view, int position, long id) {
        if (click == null) return false;
        click.onItemClick(this, view, position, id);
        return true;
    }

    private void refreshEmpty() {
        if (emptyView != null) {
            boolean empty = adapter == null || adapter.isEmpty();
            emptyView.setVisibility(empty ? View.VISIBLE : View.GONE);
            setVisibility(empty ? View.GONE : View.VISIBLE);
        }
    }

    /** 中身を作り直す（行の部品を全部作って並べる） */
    void refresh() {
        removeAllViews();
        if (adapter != null) {
            int n = adapter.getCount();
            for (int i = 0; i < n; i++) {
                final int pos = i;
                final View v = adapter.getView(i, null, this);
                if (v == null) continue;
                v.setOnClickListener(x -> performItemClick(v, pos, adapter.getItemId(pos)));
                v.setOnLongClickListener(x -> longClick != null && longClick.onItemLongClick(this, v, pos, adapter.getItemId(pos)));
                addView(v);
            }
        }
        refreshEmpty();
    }
}
