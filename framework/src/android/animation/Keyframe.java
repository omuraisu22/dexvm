package android.animation;

public abstract class Keyframe implements Cloneable {
    float fraction; boolean hasValue; TimeInterpolator interp;
    public static Keyframe ofFloat(float f, float v) { FloatKeyframe k = new FloatKeyframe(); k.fraction = f; k.value = v; k.hasValue = true; return k; }
    public static Keyframe ofFloat(float f) { FloatKeyframe k = new FloatKeyframe(); k.fraction = f; return k; }
    public static Keyframe ofInt(float f, int v) { IntKeyframe k = new IntKeyframe(); k.fraction = f; k.value = v; k.hasValue = true; return k; }
    public static Keyframe ofInt(float f) { IntKeyframe k = new IntKeyframe(); k.fraction = f; return k; }
    public static Keyframe ofObject(float f, Object v) { ObjectKeyframe k = new ObjectKeyframe(); k.fraction = f; k.value = v; k.hasValue = v != null; return k; }
    public static Keyframe ofObject(float f) { return ofObject(f, null); }
    public boolean hasValue() { return hasValue; }
    public abstract Object getValue();
    public abstract void setValue(Object v);
    public float getFraction() { return fraction; }
    public void setFraction(float f) { fraction = f; }
    public TimeInterpolator getInterpolator() { return interp; }
    public void setInterpolator(TimeInterpolator i) { interp = i; }
    public Class getType() { return Object.class; }
    public Keyframe clone() { try { return (Keyframe) super.clone(); } catch (CloneNotSupportedException e) { throw new AssertionError(); } }
    static class FloatKeyframe extends Keyframe { float value; public Object getValue() { return value; } public void setValue(Object v) { value = ((Number) v).floatValue(); hasValue = true; } public Class getType() { return float.class; } }
    static class IntKeyframe extends Keyframe { int value; public Object getValue() { return value; } public void setValue(Object v) { value = ((Number) v).intValue(); hasValue = true; } public Class getType() { return int.class; } }
    static class ObjectKeyframe extends Keyframe { Object value; public Object getValue() { return value; } public void setValue(Object v) { value = v; hasValue = true; } }
}
