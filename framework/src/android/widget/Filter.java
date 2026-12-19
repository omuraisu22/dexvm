package android.widget;
/** 絞り込み。DexVM では次の出来事で同じスレッドで行う */
public abstract class Filter {
    public interface FilterListener { void onFilterComplete(int count); }
    protected static class FilterResults { public Object values; public int count; public FilterResults() {} }
    public Filter() {}
    protected abstract FilterResults performFiltering(CharSequence c);
    protected abstract void publishResults(CharSequence c, FilterResults r);
    public CharSequence convertResultToString(Object o) { return o == null ? "" : o.toString(); }
    public final void filter(CharSequence c) { filter(c, null); }
    public final void filter(final CharSequence c, final FilterListener l) {
        new android.os.Handler(android.os.Looper.getMainLooper()).post(new Runnable() { public void run() {
            FilterResults r = performFiltering(c);
            if (r == null) r = new FilterResults();
            publishResults(c, r);
            if (l != null) l.onFilterComplete(r.count);
        } });
    }
}
