package android.content;

import java.util.*;

/** 名前と値の組（データベースに入れるもの） */
public final class ContentValues implements android.os.Parcelable {
    private final HashMap<String, Object> m;
    public ContentValues() { m = new HashMap<>(); }
    public ContentValues(int n) { m = new HashMap<>(n); }
    public ContentValues(ContentValues o) { m = new HashMap<>(o.m); }
    public void put(String k, String v) { m.put(k, v); }
    public void put(String k, Byte v) { m.put(k, v); }
    public void put(String k, Short v) { m.put(k, v); }
    public void put(String k, Integer v) { m.put(k, v); }
    public void put(String k, Long v) { m.put(k, v); }
    public void put(String k, Float v) { m.put(k, v); }
    public void put(String k, Double v) { m.put(k, v); }
    public void put(String k, Boolean v) { m.put(k, v); }
    public void put(String k, byte[] v) { m.put(k, v); }
    public void putNull(String k) { m.put(k, null); }
    public void putAll(ContentValues o) { m.putAll(o.m); }
    public int size() { return m.size(); }
    public boolean isEmpty() { return m.isEmpty(); }
    public void remove(String k) { m.remove(k); }
    public void clear() { m.clear(); }
    public boolean containsKey(String k) { return m.containsKey(k); }
    public Object get(String k) { return m.get(k); }
    public String getAsString(String k) { Object v = m.get(k); return v == null ? null : v.toString(); }
    private Number num(String k) { Object v = m.get(k); if (v instanceof Number) return (Number) v; if (v instanceof Boolean) return ((Boolean) v) ? 1 : 0; if (v != null) try { return Double.valueOf(v.toString()); } catch (NumberFormatException e) {} return null; }
    public Long getAsLong(String k) { Number n = num(k); return n == null ? null : n.longValue(); }
    public Integer getAsInteger(String k) { Number n = num(k); return n == null ? null : n.intValue(); }
    public Short getAsShort(String k) { Number n = num(k); return n == null ? null : n.shortValue(); }
    public Byte getAsByte(String k) { Number n = num(k); return n == null ? null : n.byteValue(); }
    public Double getAsDouble(String k) { Number n = num(k); return n == null ? null : n.doubleValue(); }
    public Float getAsFloat(String k) { Number n = num(k); return n == null ? null : n.floatValue(); }
    public Boolean getAsBoolean(String k) { Object v = m.get(k); if (v instanceof Boolean) return (Boolean) v; if (v instanceof Number) return ((Number) v).intValue() != 0; if (v instanceof String) return Boolean.valueOf((String) v); return null; }
    public byte[] getAsByteArray(String k) { Object v = m.get(k); return v instanceof byte[] ? (byte[]) v : null; }
    public Set<Map.Entry<String, Object>> valueSet() { return m.entrySet(); }
    public Set<String> keySet() { return m.keySet(); }
    public boolean equals(Object o) { return o instanceof ContentValues && ((ContentValues) o).m.equals(m); }
    public int hashCode() { return m.hashCode(); }
    public String toString() { return m.toString(); }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
