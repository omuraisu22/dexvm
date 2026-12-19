package android.util;

/** int の鍵 → long の値 */
public class SparseLongArray implements Cloneable {
    private final SparseArray<Long> a = new SparseArray<>();
    public SparseLongArray() {}
    public SparseLongArray(int cap) {}
    public long get(int k) { return get(k, 0); }
    public long get(int k, long d) { Long v = a.get(k); return v == null ? d : v; }
    public void put(int k, long v) { a.put(k, v); }
    public void append(int k, long v) { a.put(k, v); }
    public void delete(int k) { a.delete(k); }
    public void removeAt(int i) { a.removeAt(i); }
    public int size() { return a.size(); }
    public int keyAt(int i) { return a.keyAt(i); }
    public long valueAt(int i) { return a.valueAt(i); }
    public int indexOfKey(int k) { return a.indexOfKey(k); }
    public void clear() { a.clear(); }
}
