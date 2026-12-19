package android.util;

/** 名前のついた値（View.ALPHA など）。ObjectAnimator が使う */
public abstract class Property<T, V> {
    private final String name; private final Class<V> type;
    public Property(Class<V> type, String name) { this.name = name; this.type = type; }
    public boolean isReadOnly() { return false; }
    public void set(T object, V value) { throw new UnsupportedOperationException("Property " + name + " is read-only"); }
    public abstract V get(T object);
    public String getName() { return name; }
    public Class<V> getType() { return type; }
    public static <T, V> Property<T, V> of(Class<T> h, Class<V> t, String name) { return new ReflectProperty<T, V>(t, name); }
    static final class ReflectProperty<T, V> extends Property<T, V> {
        ReflectProperty(Class<V> t, String n) { super(t, n); }
        public V get(T o) { return null; }
    }
}
