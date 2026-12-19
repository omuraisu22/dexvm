package android.util;

/** 下と上のある範囲（両端を含む） */
public final class Range<T extends Comparable<? super T>> {
    private final T lower, upper;
    public Range(T lower, T upper) {
        if (lower == null || upper == null) throw new NullPointerException("lower/upper must not be null");
        if (lower.compareTo(upper) > 0) throw new IllegalArgumentException("lower must be less than or equal to upper");
        this.lower = lower; this.upper = upper;
    }
    public static <T extends Comparable<? super T>> Range<T> create(T lower, T upper) { return new Range<T>(lower, upper); }
    public T getLower() { return lower; }
    public T getUpper() { return upper; }
    public boolean contains(T v) { return v.compareTo(lower) >= 0 && v.compareTo(upper) <= 0; }
    public boolean contains(Range<T> r) { return r.lower.compareTo(lower) >= 0 && r.upper.compareTo(upper) <= 0; }
    public T clamp(T v) { if (v.compareTo(lower) < 0) return lower; if (v.compareTo(upper) > 0) return upper; return v; }
    public Range<T> intersect(Range<T> r) {
        T lo = r.lower.compareTo(lower) > 0 ? r.lower : lower, hi = r.upper.compareTo(upper) < 0 ? r.upper : upper;
        return create(lo, hi);
    }
    public Range<T> intersect(T lo, T hi) { return intersect(create(lo, hi)); }
    public Range<T> extend(Range<T> r) {
        T lo = r.lower.compareTo(lower) < 0 ? r.lower : lower, hi = r.upper.compareTo(upper) > 0 ? r.upper : upper;
        return create(lo, hi);
    }
    public Range<T> extend(T lo, T hi) { return extend(create(lo, hi)); }
    public Range<T> extend(T v) { return extend(create(v, v)); }
    public boolean equals(Object o) { return o instanceof Range && lower.equals(((Range<?>) o).lower) && upper.equals(((Range<?>) o).upper); }
    public int hashCode() { return lower.hashCode() * 31 + upper.hashCode(); }
    public String toString() { return "[" + lower + ", " + upper + "]"; }
}
