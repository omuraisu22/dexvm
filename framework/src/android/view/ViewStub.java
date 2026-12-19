package android.view;

import android.content.Context;
import android.util.AttributeSet;
import java.lang.ref.WeakReference;

/** あとで中身のレイアウトに入れかわる、見えない部品 */
public final class ViewStub extends View {
    public interface OnInflateListener { void onInflate(ViewStub stub, View inflated); }
    private static final String NS = "http://schemas.android.com/apk/res/android";
    private int layout, inflatedId = -1;
    private WeakReference<View> inflated;
    private LayoutInflater inflater;
    private OnInflateListener listener;
    public ViewStub(Context c) { super(c); init(); }
    public ViewStub(Context c, int layout) { super(c); this.layout = layout; init(); }
    public ViewStub(Context c, AttributeSet a) { this(c, a, 0); }
    public ViewStub(Context c, AttributeSet a, int s) { this(c, a, s, 0); }
    public ViewStub(Context c, AttributeSet a, int s, int r) {
        super(c, a);
        if (a != null) {
            layout = a.getAttributeResourceValue(NS, "layout", 0);
            inflatedId = a.getAttributeResourceValue(NS, "inflatedId", -1);
        }
        init();
    }
    private void init() { super.setVisibility(GONE); }
    public int getInflatedId() { return inflatedId; }
    public void setInflatedId(int id) { inflatedId = id; }
    public int getLayoutResource() { return layout; }
    public void setLayoutResource(int r) { layout = r; }
    public void setLayoutInflater(LayoutInflater i) { inflater = i; }
    public LayoutInflater getLayoutInflater() { return inflater; }
    public void setOnInflateListener(OnInflateListener l) { listener = l; }
    @Override public void setVisibility(int v) {
        if (inflated != null) {
            View x = inflated.get();
            if (x != null) x.setVisibility(v); else throw new IllegalStateException("setVisibility called on un-referenced view");
        } else {
            super.setVisibility(v);
            if (v == VISIBLE || v == INVISIBLE) inflate();
        }
    }
    public View inflate() {
        ViewParent vp = getParent();
        if (!(vp instanceof ViewGroup)) throw new IllegalStateException("ViewStub must have a non-null ViewGroup viewParent");
        if (layout == 0) throw new IllegalArgumentException("ViewStub must have a valid layoutResource");
        ViewGroup parent = (ViewGroup) vp;
        LayoutInflater li = inflater != null ? inflater : LayoutInflater.from(getContext());
        View v = li.inflate(layout, parent, false);
        if (inflatedId != -1) v.setId(inflatedId);
        int idx = parent.indexOfChild(this);
        ViewGroup.LayoutParams lp = getLayoutParams();
        parent.removeViewInLayout(this);
        if (lp != null) parent.addView(v, idx, lp); else parent.addView(v, idx);
        inflated = new WeakReference<>(v);
        if (listener != null) listener.onInflate(this, v);
        return v;
    }
}
