package android.util;

/** DexVM 版: 中身は LinkedHashMap（並びは入れた順） */
public final class ArrayMap<K, V> extends java.util.LinkedHashMap<K, V> {
    public ArrayMap() {}
    public ArrayMap(int cap) {}
    @SuppressWarnings("unchecked") public K keyAt(int i) { return (K) keySet().toArray()[i]; }
    @SuppressWarnings("unchecked") public V valueAt(int i) { return (V) values().toArray()[i]; }
    public V removeAt(int i) { return remove(keyAt(i)); }
    public int indexOfKey(Object k) { int i = 0; for (K x : keySet()) { if (java.util.Objects.equals(x, k)) return i; i++; } return -1; }
}
