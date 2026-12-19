package dexvm;

import android.content.SharedPreferences;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

/** SharedPreferences の中身。変えたら Host.save で文字にして保存する */
public final class Prefs implements SharedPreferences {
    private static final HashMap<String, Prefs> all = new HashMap<>();

    public static SharedPreferences get(String name) {
        Prefs p = all.get(name);
        if (p == null) { p = new Prefs(name); all.put(name, p); }
        return p;
    }

    private final String name;
    private final HashMap<String, Object> map = new HashMap<>();
    private final ArrayList<OnSharedPreferenceChangeListener> listeners = new ArrayList<>();

    private Prefs(String name) {
        this.name = name;
        String s = Host.load("prefs/" + name);
        if (s != null) decode(s);
    }

    // 1 行 = 種類 TAB 名前 TAB 値（\ と改行とタブは \ で書き換える）
    private static String esc(String s) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '\\') b.append("\\\\"); else if (c == '\n') b.append("\\n"); else if (c == '\t') b.append("\\t");
            else if (c == '\u0001') b.append("\\1"); else b.append(c);
        }
        return b.toString();
    }
    private static String unesc(String s) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '\\' && i + 1 < s.length()) {
                char d = s.charAt(++i);
                b.append(d == 'n' ? '\n' : d == 't' ? '\t' : d == '1' ? '\u0001' : d);
            } else b.append(c);
        }
        return b.toString();
    }
    private void decode(String s) {
        for (String line : s.split("\n")) {
            String[] f = line.split("\t", -1);
            if (f.length != 3) continue;
            String k = unesc(f[1]), v = f[2];
            try {
                switch (f[0]) {
                    case "s": map.put(k, unesc(v)); break;
                    case "i": map.put(k, Integer.parseInt(v)); break;
                    case "l": map.put(k, Long.parseLong(v)); break;
                    case "f": map.put(k, Float.parseFloat(v)); break;
                    case "b": map.put(k, "true".equals(v)); break;
                    case "S": {
                        HashSet<String> set = new HashSet<>();
                        if (!v.isEmpty()) for (String x : v.split("\u0001", -1)) set.add(unesc(x));
                        map.put(k, set);
                        break;
                    }
                }
            } catch (RuntimeException e) { /* 壊れた行は読み飛ばす */ }
        }
    }
    private String encode() {
        StringBuilder b = new StringBuilder();
        for (Map.Entry<String, Object> e : map.entrySet()) {
            Object v = e.getValue();
            String t, s;
            if (v instanceof String) { t = "s"; s = esc((String) v); }
            else if (v instanceof Integer) { t = "i"; s = v.toString(); }
            else if (v instanceof Long) { t = "l"; s = v.toString(); }
            else if (v instanceof Float) { t = "f"; s = v.toString(); }
            else if (v instanceof Boolean) { t = "b"; s = v.toString(); }
            else if (v instanceof Set) {
                t = "S";
                StringBuilder sb = new StringBuilder();
                for (Object x : (Set<?>) v) { if (sb.length() > 0) sb.append('\u0001'); sb.append(esc(String.valueOf(x))); }
                s = sb.toString();
            } else continue;
            b.append(t).append('\t').append(esc(e.getKey())).append('\t').append(s).append('\n');
        }
        return b.toString();
    }

    @Override public Map<String, ?> getAll() { return new HashMap<>(map); }
    @Override public String getString(String k, String d) { Object o = map.get(k); return o instanceof String ? (String) o : d; }
    @SuppressWarnings("unchecked")
    @Override public Set<String> getStringSet(String k, Set<String> d) { Object o = map.get(k); return o instanceof Set ? new HashSet<>((Set<String>) o) : d; }
    @Override public int getInt(String k, int d) { Object o = map.get(k); return o instanceof Integer ? (Integer) o : d; }
    @Override public long getLong(String k, long d) { Object o = map.get(k); return o instanceof Long ? (Long) o : d; }
    @Override public float getFloat(String k, float d) { Object o = map.get(k); return o instanceof Float ? (Float) o : d; }
    @Override public boolean getBoolean(String k, boolean d) { Object o = map.get(k); return o instanceof Boolean ? (Boolean) o : d; }
    @Override public boolean contains(String k) { return map.containsKey(k); }
    @Override public void registerOnSharedPreferenceChangeListener(OnSharedPreferenceChangeListener l) { listeners.add(l); }
    @Override public void unregisterOnSharedPreferenceChangeListener(OnSharedPreferenceChangeListener l) { listeners.remove(l); }

    @Override public Editor edit() { return new Ed(); }

    private final class Ed implements Editor {
        private final HashMap<String, Object> put = new HashMap<>();
        private final HashSet<String> del = new HashSet<>();
        private boolean clear;

        public Editor putString(String k, String v) { if (v == null) return remove(k); put.put(k, v); del.remove(k); return this; }
        public Editor putStringSet(String k, Set<String> v) { if (v == null) return remove(k); put.put(k, new HashSet<>(v)); del.remove(k); return this; }
        public Editor putInt(String k, int v) { put.put(k, v); del.remove(k); return this; }
        public Editor putLong(String k, long v) { put.put(k, v); del.remove(k); return this; }
        public Editor putFloat(String k, float v) { put.put(k, v); del.remove(k); return this; }
        public Editor putBoolean(String k, boolean v) { put.put(k, v); del.remove(k); return this; }
        public Editor remove(String k) { put.remove(k); del.add(k); return this; }
        public Editor clear() { clear = true; return this; }
        public void apply() { commit(); }
        public boolean commit() {
            ArrayList<String> changed = new ArrayList<>();
            if (clear) { changed.addAll(map.keySet()); map.clear(); }
            for (String k : del) if (map.remove(k) != null) changed.add(k);
            for (Map.Entry<String, Object> e : put.entrySet()) { map.put(e.getKey(), e.getValue()); changed.add(e.getKey()); }
            Host.save("prefs/" + name, encode());
            for (String k : changed) for (OnSharedPreferenceChangeListener l : new ArrayList<>(listeners)) l.onSharedPreferenceChanged(Prefs.this, k);
            return true;
        }
    }
}
