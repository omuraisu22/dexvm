package android.util;

public class SparseBooleanArray implements Cloneable {
    private final SparseArray<Boolean> a = new SparseArray<>();
    public SparseBooleanArray() {}
    public SparseBooleanArray(int cap) {}
    public boolean get(int k) { return get(k, false); }
    public boolean get(int k, boolean d) { Boolean v = a.get(k); return v == null ? d : v; }
    public void put(int k, boolean v) { a.put(k, v); }
    public void append(int k, boolean v) { a.put(k, v); }
    public void delete(int k) { a.delete(k); }
    public int size() { return a.size(); }
    public int keyAt(int i) { return a.keyAt(i); }
    public boolean valueAt(int i) { return a.valueAt(i); }
    public int indexOfKey(int k) { return a.indexOfKey(k); }
    public void clear() { a.clear(); }
}
