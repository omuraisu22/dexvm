package android.animation;

import android.util.Property;

/** 1 つの値（名前つき）の「はじめ〜おわり」 */
public class PropertyValuesHolder implements Cloneable {
    String name; Property property; Object[] values; TypeEvaluator evaluator; int kind; // 0 float 1 int 2 object
    Object animated;
    private PropertyValuesHolder(String n) { name = n; }
    private PropertyValuesHolder(Property p) { property = p; if (p != null) name = p.getName(); }
    public static PropertyValuesHolder ofFloat(String n, float... v) { PropertyValuesHolder h = new PropertyValuesHolder(n); h.setFloatValues(v); return h; }
    public static PropertyValuesHolder ofFloat(Property<?, Float> p, float... v) { PropertyValuesHolder h = new PropertyValuesHolder(p); h.setFloatValues(v); return h; }
    public static PropertyValuesHolder ofInt(String n, int... v) { PropertyValuesHolder h = new PropertyValuesHolder(n); h.setIntValues(v); return h; }
    public static PropertyValuesHolder ofInt(Property<?, Integer> p, int... v) { PropertyValuesHolder h = new PropertyValuesHolder(p); h.setIntValues(v); return h; }
    public static PropertyValuesHolder ofObject(String n, TypeEvaluator e, Object... v) { PropertyValuesHolder h = new PropertyValuesHolder(n); h.setObjectValues(v); h.evaluator = e; return h; }
    public static <V> PropertyValuesHolder ofObject(Property p, TypeEvaluator<V> e, V... v) { PropertyValuesHolder h = new PropertyValuesHolder(p); h.setObjectValues(v); h.evaluator = e; return h; }
    public static PropertyValuesHolder ofKeyframe(String n, Keyframe... k) { PropertyValuesHolder h = new PropertyValuesHolder(n); h.keys(k); return h; }
    public static PropertyValuesHolder ofKeyframe(Property p, Keyframe... k) { PropertyValuesHolder h = new PropertyValuesHolder(p); h.keys(k); return h; }
    private void keys(Keyframe[] k) {
        values = new Object[k.length];
        for (int i = 0; i < k.length; i++) values[i] = k[i].getValue();
        kind = k.length > 0 && k[0] instanceof Keyframe.FloatKeyframe ? 0 : k.length > 0 && k[0] instanceof Keyframe.IntKeyframe ? 1 : 2;
    }
    public void setFloatValues(float... v) { values = new Object[v.length]; for (int i = 0; i < v.length; i++) values[i] = v[i]; kind = 0; }
    public void setIntValues(int... v) { values = new Object[v.length]; for (int i = 0; i < v.length; i++) values[i] = v[i]; kind = 1; }
    public void setObjectValues(Object... v) { values = v.clone(); kind = 2; }
    public void setKeyframes(Keyframe... k) { keys(k); }
    public void setEvaluator(TypeEvaluator e) { evaluator = e; }
    public void setPropertyName(String n) { name = n; }
    public String getPropertyName() { return name; }
    public void setProperty(Property p) { property = p; }
    Object valueAt(float f) {
        if (values == null || values.length == 0) return null;
        if (values.length == 1) return values[0];
        float pos = f * (values.length - 1);
        int i = Math.min((int) pos, values.length - 2);
        float local = pos - i;
        Object a = values[i], b = values[i + 1];
        if (evaluator != null) return evaluator.evaluate(local, a, b);
        if (a == null || b == null) return local < 1 ? a : b;
        if (kind == 0) { float s = ((Number) a).floatValue(); return s + local * (((Number) b).floatValue() - s); }
        if (kind == 1) { int s = ((Number) a).intValue(); return (int) (s + local * (((Number) b).intValue() - s)); }
        return local < 1 ? a : b;
    }
    void apply(Object target, float f) {
        animated = valueAt(f);
        if (target == null || animated == null) return;
        try {
            if (property != null) { property.set(target, animated); return; }
            if (name == null || name.isEmpty()) return;
            String m = "set" + Character.toUpperCase(name.charAt(0)) + name.substring(1);
            Class<?> c = target.getClass();
            if (kind == 0) { try { c.getMethod(m, float.class).invoke(target, ((Number) animated).floatValue()); return; } catch (NoSuchMethodException e) {} }
            if (kind == 1) { try { c.getMethod(m, int.class).invoke(target, ((Number) animated).intValue()); return; } catch (NoSuchMethodException e) {} }
            for (java.lang.reflect.Method x : c.getMethods()) if (x.getName().equals(m) && x.getParameterTypes().length == 1) { x.invoke(target, animated); return; }
        } catch (Throwable t) { android.util.Log.w("DexVM", "動きの値を入れられません: " + name + " " + t); }
    }
    public PropertyValuesHolder clone() { try { PropertyValuesHolder h = (PropertyValuesHolder) super.clone(); if (values != null) h.values = values.clone(); return h; } catch (CloneNotSupportedException e) { throw new AssertionError(); } }
    public String toString() { return name + ": " + java.util.Arrays.toString(values); }
}
