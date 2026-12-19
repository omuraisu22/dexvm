package android.util;

import java.util.Arrays;

/** long の鍵で並べた表（本物と同じく鍵の小さい順・二分探索） */
public class LongSparseArray<E> implements Cloneable {
    private long[] keys; private Object[] vals; private int n;
    public LongSparseArray() { this(10); }
    public LongSparseArray(int cap) { keys = new long[Math.max(1, cap)]; vals = new Object[Math.max(1, cap)]; }
    private int find(long k) { return Arrays.binarySearch(keys, 0, n, k); }
    public E get(long k) { return get(k, null); }
    @SuppressWarnings("unchecked") public E get(long k, E d) { int i = find(k); return i >= 0 ? (E) vals[i] : d; }
    public void delete(long k) { int i = find(k); if (i >= 0) removeAt(i); }
    public void remove(long k) { delete(k); }
    public void removeAt(int i) { System.arraycopy(keys, i + 1, keys, i, n - i - 1); System.arraycopy(vals, i + 1, vals, i, n - i - 1); n--; vals[n] = null; }
    public void put(long k, E v) {
        int i = find(k);
        if (i >= 0) { vals[i] = v; return; }
        i = ~i;
        if (n == keys.length) { keys = Arrays.copyOf(keys, n * 2); vals = Arrays.copyOf(vals, n * 2); }
        System.arraycopy(keys, i, keys, i + 1, n - i); System.arraycopy(vals, i, vals, i + 1, n - i);
        keys[i] = k; vals[i] = v; n++;
    }
    public void append(long k, E v) { put(k, v); }
    public int size() { return n; }
    public long keyAt(int i) { return keys[i]; }
    @SuppressWarnings("unchecked") public E valueAt(int i) { return (E) vals[i]; }
    public void setValueAt(int i, E v) { vals[i] = v; }
    public int indexOfKey(long k) { return find(k); }
    public int indexOfValue(E v) { for (int i = 0; i < n; i++) if (vals[i] == v) return i; return -1; }
    public boolean containsKey(long k) { return find(k) >= 0; }
    public void clear() { Arrays.fill(vals, 0, n, null); n = 0; }
    @SuppressWarnings("unchecked") @Override public LongSparseArray<E> clone() {
        try { LongSparseArray<E> c = (LongSparseArray<E>) super.clone(); c.keys = keys.clone(); c.vals = vals.clone(); return c; }
        catch (CloneNotSupportedException e) { throw new AssertionError(e); }
    }
    @Override public String toString() {
        StringBuilder b = new StringBuilder("{");
        for (int i = 0; i < n; i++) { if (i > 0) b.append(", "); b.append(keys[i]).append('=').append(vals[i] == this ? "(this Map)" : vals[i]); }
        return b.append('}').toString();
    }
}
