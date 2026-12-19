package android.util;

public class SparseIntArray implements Cloneable {
    private final SparseArray<Integer> a = new SparseArray<>();
    public SparseIntArray() {}
    public SparseIntArray(int cap) {}
    public int get(int k) { return get(k, 0); }
    public int get(int k, int d) { Integer v = a.get(k); return v == null ? d : v; }
    public void put(int k, int v) { a.put(k, v); }
    public void append(int k, int v) { a.put(k, v); }
    public void delete(int k) { a.delete(k); }
    public void removeAt(int i) { a.removeAt(i); }
    public int size() { return a.size(); }
    public int keyAt(int i) { return a.keyAt(i); }
    public int valueAt(int i) { return a.valueAt(i); }
    public int indexOfKey(int k) { return a.indexOfKey(k); }
    public void clear() { a.clear(); }
}
