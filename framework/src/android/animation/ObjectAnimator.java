package android.animation;

import android.util.Property;

/** 物（View など）の値を動かす。値は setXxx で入れる */
public final class ObjectAnimator extends ValueAnimator {
    private Object target;
    public ObjectAnimator() {}
    public static ObjectAnimator ofFloat(Object t, String n, float... v) { ObjectAnimator a = new ObjectAnimator(); a.target = t; a.setValues(PropertyValuesHolder.ofFloat(n, v)); return a; }
    public static <T> ObjectAnimator ofFloat(T t, Property<T, Float> p, float... v) { ObjectAnimator a = new ObjectAnimator(); a.target = t; a.setValues(PropertyValuesHolder.ofFloat(p, v)); return a; }
    public static ObjectAnimator ofInt(Object t, String n, int... v) { ObjectAnimator a = new ObjectAnimator(); a.target = t; a.setValues(PropertyValuesHolder.ofInt(n, v)); return a; }
    public static <T> ObjectAnimator ofInt(T t, Property<T, Integer> p, int... v) { ObjectAnimator a = new ObjectAnimator(); a.target = t; a.setValues(PropertyValuesHolder.ofInt(p, v)); return a; }
    public static ObjectAnimator ofArgb(Object t, String n, int... v) { ObjectAnimator a = ofInt(t, n, v); a.setEvaluator(ArgbEvaluator.getInstance()); return a; }
    public static <T> ObjectAnimator ofArgb(T t, Property<T, Integer> p, int... v) { ObjectAnimator a = ofInt(t, p, v); a.setEvaluator(ArgbEvaluator.getInstance()); return a; }
    public static ObjectAnimator ofObject(Object t, String n, TypeEvaluator e, Object... v) { ObjectAnimator a = new ObjectAnimator(); a.target = t; a.setValues(PropertyValuesHolder.ofObject(n, e, v)); return a; }
    public static <T, V> ObjectAnimator ofObject(T t, Property<T, V> p, TypeEvaluator<V> e, V... v) { ObjectAnimator a = new ObjectAnimator(); a.target = t; a.setValues(PropertyValuesHolder.ofObject(p, e, v)); return a; }
    public static ObjectAnimator ofPropertyValuesHolder(Object t, PropertyValuesHolder... v) { ObjectAnimator a = new ObjectAnimator(); a.target = t; a.setValues(v); return a; }
    public static ObjectAnimator ofFloat(Object t, String x, String y, android.graphics.Path p) { ObjectAnimator a = new ObjectAnimator(); a.target = t; return a; }
    public void setPropertyName(String n) { if (values != null && values.length > 0) values[0].setPropertyName(n); else setValues(PropertyValuesHolder.ofFloat(n)); }
    public void setProperty(Property p) { if (values != null && values.length > 0) values[0].setProperty(p); }
    public String getPropertyName() { return values != null && values.length > 0 ? values[0].getPropertyName() : null; }
    public Object getTarget() { return target; }
    public void setTarget(Object t) { if (t != target) { if (isStarted()) cancel(); target = t; } }
    public void setAutoCancel(boolean c) {}
    public ObjectAnimator setDuration(long d) { super.setDuration(d); return this; }
    /** はじめの値が 1 つだけなら、いまの値（getXxx）から動かす */
    void initValues() {
        if (values == null || target == null) return;
        for (PropertyValuesHolder v : values) {
            if (v.values == null || v.values.length != 1) continue;
            Object cur = null;
            try {
                if (v.property != null) cur = v.property.get(target);
                else if (v.name != null && !v.name.isEmpty()) cur = target.getClass().getMethod("get" + Character.toUpperCase(v.name.charAt(0)) + v.name.substring(1)).invoke(target);
            } catch (Throwable t) {}
            if (cur != null) v.values = new Object[] { cur, v.values[0] };
        }
    }
    void applyTo(PropertyValuesHolder v, float f) { v.apply(target, f); }
    public ObjectAnimator clone() { return (ObjectAnimator) super.clone(); }
    public String toString() { return "ObjectAnimator@" + Integer.toHexString(hashCode()) + ", target " + target; }
}
