package android.util;

public final class ArraySet<E> extends java.util.LinkedHashSet<E> {
    public ArraySet() {}
    public ArraySet(int cap) {}
    @SuppressWarnings("unchecked") public E valueAt(int i) { return (E) toArray()[i]; }
    public E removeAt(int i) { E e = valueAt(i); remove(e); return e; }
}
