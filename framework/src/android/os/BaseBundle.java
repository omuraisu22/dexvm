package android.os;

import java.util.HashMap;
import java.util.Set;

/** Bundle と PersistableBundle の共通の入れ物 */
public class BaseBundle {
    final HashMap<String, Object> map = new HashMap<>();
    BaseBundle() {}
    public int size() { return map.size(); }
    public boolean isEmpty() { return map.isEmpty(); }
    public void clear() { map.clear(); }
    public boolean containsKey(String k) { return map.containsKey(k); }
    public Object get(String k) { return map.get(k); }
    public void remove(String k) { map.remove(k); }
    public Set<String> keySet() { return map.keySet(); }
    public void putString(String k, String v) { map.put(k, v); }
    public void putInt(String k, int v) { map.put(k, v); }
    public void putLong(String k, long v) { map.put(k, v); }
    public void putBoolean(String k, boolean v) { map.put(k, v); }
    public void putDouble(String k, double v) { map.put(k, v); }
    public void putIntArray(String k, int[] v) { map.put(k, v); }
    public void putStringArray(String k, String[] v) { map.put(k, v); }
    public String getString(String k) { Object o = map.get(k); return o == null ? null : o.toString(); }
    public String getString(String k, String d) { String s = getString(k); return s == null ? d : s; }
    public int getInt(String k) { return getInt(k, 0); }
    public int getInt(String k, int d) { Object o = map.get(k); return o instanceof Number ? ((Number) o).intValue() : d; }
    public long getLong(String k) { return getLong(k, 0L); }
    public long getLong(String k, long d) { Object o = map.get(k); return o instanceof Number ? ((Number) o).longValue() : d; }
    public boolean getBoolean(String k) { return getBoolean(k, false); }
    public boolean getBoolean(String k, boolean d) { Object o = map.get(k); return o instanceof Boolean ? (Boolean) o : d; }
    public double getDouble(String k) { return getDouble(k, 0.0); }
    public double getDouble(String k, double d) { Object o = map.get(k); return o instanceof Number ? ((Number) o).doubleValue() : d; }
    public int[] getIntArray(String k) { return (int[]) map.get(k); }
    public String[] getStringArray(String k) { return (String[]) map.get(k); }
    public void putLongArray(String k, long[] v) { map.put(k, v); }
    public void putDoubleArray(String k, double[] v) { map.put(k, v); }
    public void putBooleanArray(String k, boolean[] v) { map.put(k, v); }
    public long[] getLongArray(String k) { return (long[]) map.get(k); }
    public double[] getDoubleArray(String k) { return (double[]) map.get(k); }
    public boolean[] getBooleanArray(String k) { return (boolean[]) map.get(k); }
}
