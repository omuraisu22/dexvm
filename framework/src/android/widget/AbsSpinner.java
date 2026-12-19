package android.widget;

import android.content.Context;
import android.util.AttributeSet;
import android.view.View;

/**
 * 選んだ 1 つだけを見せる一覧（Spinner・Gallery の土台）。本物と同じく、選んだ位置を覚え、
 * 変わったら次の番に OnItemSelectedListener へ知らせる（adapter を入れたときは 0 番を選ぶ）
 */
public abstract class AbsSpinner extends AdapterView<SpinnerAdapter> {
    int selected = INVALID_POSITION;
    private int notified = INVALID_POSITION;
    private boolean notifyPosted;
    private CharSequence[] entries;

    public AbsSpinner(Context c) { super(c); }
    public AbsSpinner(Context c, AttributeSet a) { this(c, a, 0); }
    public AbsSpinner(Context c, AttributeSet a, int s) { this(c, a, s, 0); }
    public AbsSpinner(Context c, AttributeSet a, int s, int r) { super(c, a); }

    @Override public void setAdapter(SpinnerAdapter a) {
        selected = a == null || a.getCount() == 0 ? INVALID_POSITION : 0;
        notified = INVALID_POSITION;
        super.setAdapter(a);
        postNotify();
    }
    @Override public int getSelectedItemPosition() { return selected; }
    public long getSelectedItemId() { return getItemIdAtPosition(selected); }
    @Override public Object getSelectedItem() { return getItemAtPosition(selected); }
    @Override public View getSelectedView() { return getChildCount() > 0 ? getChildAt(0) : null; }
    @Override public void setSelection(int position) { setSelection(position, false); }
    public void setSelection(int position, boolean animate) {
        if (adapter == null || position < 0 || position >= adapter.getCount()) return;
        if (position == selected) return;
        selected = position;
        refresh();
        postNotify();
    }
    @Override public int getCount() { return adapter == null ? 0 : adapter.getCount(); }
    @Override public int getPositionForView(View v) { return v != null && getChildCount() > 0 && getChildAt(0) == v ? selected : INVALID_POSITION; }

    private void postNotify() {
        if (notifyPosted) return;
        notifyPosted = true;
        post(() -> { notifyPosted = false; fireSelected(); });
    }
    private void fireSelected() {
        if (selected == notified) return;
        notified = selected;
        OnItemSelectedListener l = getOnItemSelectedListener();
        if (l == null) return;
        if (selected == INVALID_POSITION) l.onNothingSelected(this);
        else l.onItemSelected(this, getSelectedView(), selected, getSelectedItemId());
    }

    /** 選んだ位置の部品だけを中に置く */
    @Override void refresh() {
        removeAllViews();
        if (adapter != null && adapter.getCount() > 0) {
            if (selected < 0 || selected >= adapter.getCount()) selected = 0;
            View v = adapter.getView(selected, null, this);
            if (v != null) addView(v);
        } else selected = INVALID_POSITION;
    }
}
