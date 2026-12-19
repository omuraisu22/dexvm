package android.text;

import java.lang.reflect.Array;
import java.util.ArrayList;

/** DexVM 用: 文字の飾り（span）の入れ物。SpannableString・SpannableStringBuilder が使う */
final class SpanSet {
    static final class S { Object what; int start, end, flags; S(Object w, int s, int e, int f) { what = w; start = s; end = e; flags = f; } }
    final ArrayList<S> list = new ArrayList<>();
    S find(Object o) { for (S s : list) if (s.what == o) return s; return null; }
    void set(Object what, int start, int end, int flags) {
        S s = find(what);
        if (s != null) { s.start = start; s.end = end; s.flags = flags; } else list.add(new S(what, start, end, flags));
    }
    void remove(Object what) { S s = find(what); if (s != null) list.remove(s); }
    @SuppressWarnings("unchecked")
    <T> T[] get(int start, int end, Class<T> type) {
        ArrayList<Object> out = new ArrayList<>();
        for (S s : list) {
            if (type != null && !type.isInstance(s.what)) continue;
            if (s.start > end || s.end < start) continue;
            if (s.start != s.end && start != end && (s.start == end || s.end == start)) continue;
            out.add(s.what);
        }
        T[] a = (T[]) Array.newInstance(type == null ? Object.class : type, out.size());
        for (int i = 0; i < a.length; i++) a[i] = (T) out.get(i);
        return a;
    }
    int start(Object o) { S s = find(o); return s == null ? -1 : s.start; }
    int end(Object o) { S s = find(o); return s == null ? -1 : s.end; }
    int flags(Object o) { S s = find(o); return s == null ? 0 : s.flags; }
    int next(int start, int limit, Class type) {
        int r = limit;
        for (S s : list) {
            if (type != null && !type.isInstance(s.what)) continue;
            if (s.start > start && s.start < r) r = s.start;
            if (s.end > start && s.end < r) r = s.end;
        }
        return r;
    }
    void copyFrom(CharSequence src, int start, int end, int offset) {
        if (!(src instanceof Spanned)) return;
        Spanned sp = (Spanned) src;
        for (Object o : sp.getSpans(start, end, Object.class)) {
            int s = Math.max(start, sp.getSpanStart(o)), e = Math.min(end, sp.getSpanEnd(o));
            if (s > e) continue;
            set(o, s - start + offset, e - start + offset, sp.getSpanFlags(o));
        }
    }
    /** [st, en) を len 文字に置きかえたときに、場所をずらす */
    void replaced(int st, int en, int len) {
        int d = len - (en - st);
        for (int i = list.size() - 1; i >= 0; i--) {
            S s = list.get(i);
            if (s.start >= en) s.start += d; else if (s.start > st) s.start = Math.min(s.start, st + len);
            if (s.end >= en) s.end += d; else if (s.end > st) s.end = st + len;
            if (s.end < s.start) s.end = s.start;
        }
    }
}
