package android.util;

/**
 * DexVM 版。
 * 注意: TYPE_DIMENSION・TYPE_FRACTION の data は、本物の「complex」ではなく、px（分数は割合）の float の中身（Float.floatToIntBits）。
 * complexToDimension などもこの決まりで読む（DexVM の Resources がこの形で入れる）
 */
public class TypedValue {
    public static final int COMPLEX_UNIT_PX = 0, COMPLEX_UNIT_DIP = 1, COMPLEX_UNIT_SP = 2, COMPLEX_UNIT_PT = 3,
        COMPLEX_UNIT_IN = 4, COMPLEX_UNIT_MM = 5, COMPLEX_UNIT_SHIFT = 0, COMPLEX_UNIT_MASK = 0xf,
        COMPLEX_UNIT_FRACTION = 0, COMPLEX_UNIT_FRACTION_PARENT = 1,
        COMPLEX_RADIX_SHIFT = 4, COMPLEX_RADIX_MASK = 3, COMPLEX_RADIX_23p0 = 0, COMPLEX_RADIX_16p7 = 1, COMPLEX_RADIX_8p15 = 2, COMPLEX_RADIX_0p23 = 3,
        COMPLEX_MANTISSA_SHIFT = 8, COMPLEX_MANTISSA_MASK = 0xffffff;
    public static final int TYPE_NULL = 0, TYPE_REFERENCE = 1, TYPE_ATTRIBUTE = 2, TYPE_STRING = 3, TYPE_FLOAT = 4, TYPE_DIMENSION = 5,
        TYPE_FRACTION = 6, TYPE_FIRST_INT = 16, TYPE_INT_DEC = 16, TYPE_INT_HEX = 17, TYPE_INT_BOOLEAN = 18,
        TYPE_FIRST_COLOR_INT = 28, TYPE_INT_COLOR_ARGB8 = 28, TYPE_INT_COLOR_RGB8 = 29, TYPE_INT_COLOR_ARGB4 = 30, TYPE_INT_COLOR_RGB4 = 31,
        TYPE_LAST_COLOR_INT = 31, TYPE_LAST_INT = 31;
    public static final int DATA_NULL_UNDEFINED = 0, DATA_NULL_EMPTY = 1, DENSITY_DEFAULT = 0, DENSITY_NONE = 0xffff;
    public int type, data, resourceId, density, assetCookie, changingConfigurations, sourceResourceId;
    public CharSequence string;
    public TypedValue() {}

    public static float applyDimension(int unit, float value, DisplayMetrics m) {
        switch (unit) {
            case COMPLEX_UNIT_PX: return value;
            case COMPLEX_UNIT_DIP: return value * m.density;
            case COMPLEX_UNIT_SP: return value * m.scaledDensity;
            case COMPLEX_UNIT_PT: return value * m.xdpi / 72f;
            case COMPLEX_UNIT_IN: return value * m.xdpi;
            case COMPLEX_UNIT_MM: return value * m.xdpi / 25.4f;
        }
        return 0;
    }
    public static float deriveDimension(int unit, float px, DisplayMetrics m) {
        float one = applyDimension(unit, 1, m);
        return one == 0 ? 0 : px / one;
    }
    public static float convertPixelsToDimension(int unit, float px, DisplayMetrics m) { return deriveDimension(unit, px, m); }
    public static float convertDimensionToPixels(int unit, float v, DisplayMetrics m) { return applyDimension(unit, v, m); }
    /** 本物の complex の数を読む（アプリが自分で作った complex のため） */
    public static float complexToFloat(int complex) {
        float[] radix = { 1.0f / (1 << 0), 1.0f / (1 << 7), 1.0f / (1 << 15), 1.0f / (1 << 23) };
        return (complex & (COMPLEX_MANTISSA_MASK << COMPLEX_MANTISSA_SHIFT)) * radix[(complex >> COMPLEX_RADIX_SHIFT) & COMPLEX_RADIX_MASK];
    }
    public static float complexToDimension(int data, DisplayMetrics m) { return Float.intBitsToFloat(data); }
    public static int complexToDimensionPixelOffset(int data, DisplayMetrics m) { return (int) Float.intBitsToFloat(data); }
    public static int complexToDimensionPixelSize(int data, DisplayMetrics m) {
        float f = Float.intBitsToFloat(data);
        int r = (int) (f >= 0 ? f + 0.5f : f - 0.5f);
        if (r != 0) return r;
        return f == 0 ? 0 : f > 0 ? 1 : -1;
    }
    public static float complexToFraction(int data, float base, float pbase) { return Float.intBitsToFloat(data) * base; }
    public int getComplexUnit() { return type == TYPE_DIMENSION ? COMPLEX_UNIT_PX : 0; }
    public final float getFloat() { return Float.intBitsToFloat(data); }
    public float getDimension(DisplayMetrics m) { return Float.intBitsToFloat(data); }
    public float getFraction(float base, float pbase) { return Float.intBitsToFloat(data) * base; }
    public boolean isColorType() { return type >= TYPE_FIRST_COLOR_INT && type <= TYPE_LAST_COLOR_INT; }
    public final CharSequence coerceToString() {
        if (type == TYPE_STRING) return string;
        return coerceToString(type, data);
    }
    public static final String coerceToString(int type, int data) {
        switch (type) {
            case TYPE_NULL: return null;
            case TYPE_REFERENCE: return "@" + data;
            case TYPE_ATTRIBUTE: return "?" + data;
            case TYPE_FLOAT: return Float.toString(Float.intBitsToFloat(data));
            case TYPE_DIMENSION: return Float.toString(Float.intBitsToFloat(data)) + "px";
            case TYPE_FRACTION: return Float.toString(Float.intBitsToFloat(data) * 100) + "%";
            case TYPE_INT_HEX: return "0x" + Integer.toHexString(data);
            case TYPE_INT_BOOLEAN: return data != 0 ? "true" : "false";
        }
        if (type >= TYPE_FIRST_COLOR_INT && type <= TYPE_LAST_COLOR_INT) return "#" + Integer.toHexString(data);
        if (type >= TYPE_FIRST_INT && type <= TYPE_LAST_INT) return Integer.toString(data);
        return null;
    }
    public void setTo(TypedValue o) {
        type = o.type; string = o.string; data = o.data; assetCookie = o.assetCookie; resourceId = o.resourceId;
        density = o.density; changingConfigurations = o.changingConfigurations; sourceResourceId = o.sourceResourceId;
    }
    public String toString() { return "TypedValue{t=0x" + Integer.toHexString(type) + "/d=0x" + Integer.toHexString(data) + (string != null ? " \"" + string + "\"" : "") + "}"; }
}
