package android.util;

/** 数 → もの の表（数の小さい順） */
public class SparseArray<E> implements Cloneable {
    int[] keys; Object[] vals; int n;
    public SparseArray() { this(10); }
    public SparseArray(int cap) { keys = new int[Math.max(cap, 4)]; vals = new Object[keys.length]; }
    int find(int k) { int lo = 0, hi = n - 1; while (lo <= hi) { int m = (lo + hi) >>> 1; if (keys[m] < k) lo = m + 1; else if (keys[m] > k) hi = m - 1; else return m; } return ~lo; }
    @SuppressWarnings("unchecked") public E get(int k) { return get(k, null); }
    @SuppressWarnings("unchecked") public E get(int k, E d) { int i = find(k); return i >= 0 ? (E) vals[i] : d; }
    public void put(int k, E v) {
        int i = find(k);
        if (i >= 0) { vals[i] = v; return; }
        i = ~i;
        if (n == keys.length) { keys = java.util.Arrays.copyOf(keys, n * 2); vals = java.util.Arrays.copyOf(vals, n * 2); }
        System.arraycopy(keys, i, keys, i + 1, n - i); System.arraycopy(vals, i, vals, i + 1, n - i);
        keys[i] = k; vals[i] = v; n++;
    }
    public void append(int k, E v) { put(k, v); }
    public void set(int k, E v) { put(k, v); }
    public void delete(int k) { int i = find(k); if (i >= 0) removeAt(i); }
    public void remove(int k) { delete(k); }
    public boolean contains(int k) { return find(k) >= 0; }
    public void removeAt(int i) { System.arraycopy(keys, i + 1, keys, i, n - i - 1); System.arraycopy(vals, i + 1, vals, i, n - i - 1); n--; vals[n] = null; }
    public void removeAtRange(int i, int c) { for (int j = 0; j < c && i < n; j++) removeAt(i); }
    public int size() { return n; }
    public int keyAt(int i) { return keys[i]; }
    @SuppressWarnings("unchecked") public E valueAt(int i) { return (E) vals[i]; }
    public void setValueAt(int i, E v) { vals[i] = v; }
    public int indexOfKey(int k) { int i = find(k); return i >= 0 ? i : -1; }
    public int indexOfValue(E v) { for (int i = 0; i < n; i++) if (vals[i] == v) return i; return -1; }
    public void clear() { for (int i = 0; i < n; i++) vals[i] = null; n = 0; }
    @SuppressWarnings("unchecked") public SparseArray<E> clone() { SparseArray<E> c = new SparseArray<>(keys.length); System.arraycopy(keys, 0, c.keys, 0, n); System.arraycopy(vals, 0, c.vals, 0, n); c.n = n; return c; }
    public String toString() { StringBuilder b = new StringBuilder("{"); for (int i = 0; i < n; i++) { if (i > 0) b.append(", "); b.append(keys[i]).append('=').append(vals[i]); } return b.append('}').toString(); }
}
