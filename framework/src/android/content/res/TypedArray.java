package android.content.res;

import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.Drawable;
import android.util.TypedValue;

/** obtainStyledAttributes の結果。値は dexvm.Styles が入れる（型は Res_value と同じ番号） */
public class TypedArray implements AutoCloseable {
    final Resources res;
    public final int[] type, data, resId, unit;
    public final String[] str;

    public TypedArray(Resources res, int n) {
        this.res = res;
        type = new int[n]; data = new int[n]; resId = new int[n]; unit = new int[n]; str = new String[n];
    }

    public int length() { return type.length; }
    public int getIndexCount() { int c = 0; for (int t : type) if (t != 0) c++; return c; }
    public int getIndex(int at) { int c = 0; for (int i = 0; i < type.length; i++) if (type[i] != 0 && c++ == at) return i; return -1; }
    public Resources getResources() { return res; }
    public boolean hasValue(int i) { return i >= 0 && i < type.length && type[i] != 0; }
    public boolean hasValueOrEmpty(int i) { return hasValue(i); }
    public int getType(int i) { return type[i]; }
    public void recycle() {}
    public void close() {}
    public int getChangingConfigurations() { return 0; }
    public String getPositionDescription() { return "<dexvm>"; }

    /** 寸法を px に（1dp = 2px） */
    static float px(float v, int unit) {
        switch (unit) {
            case 0: return v;
            case 1: case 2: return v * 2f;
            case 3: return v * 320f / 72f;
            case 4: return v * 320f;
            case 5: return v * 320f / 25.4f;
        }
        return v * 2f;
    }

    public CharSequence getText(int i) { return getString(i); }
    public String getString(int i) {
        if (!hasValue(i)) return null;
        switch (type[i]) {
            case 3: return str[i];
            case 0x12: return data[i] != 0 ? "true" : "false";
            case 4: return Float.toString(Float.intBitsToFloat(data[i]));
            case 5: return Float.intBitsToFloat(data[i]) + (unit[i] == 1 ? "dip" : unit[i] == 2 ? "sp" : "px");
            case 0x1c: case 0x1d: case 0x1e: case 0x1f: return "#" + Integer.toHexString(data[i]);
            case 1: return null;
            default: return Integer.toString(data[i]);
        }
    }
    public String getNonResourceString(int i) { return hasValue(i) && type[i] == 3 && resId[i] == 0 ? str[i] : null; }
    public CharSequence[] getTextArray(int i) { return hasValue(i) && resId[i] != 0 ? res.getTextArray(resId[i]) : null; }

    public boolean getBoolean(int i, boolean def) {
        if (!hasValue(i)) return def;
        if (type[i] >= 0x10 && type[i] <= 0x1f) return data[i] != 0;
        if (type[i] == 3) return "true".equalsIgnoreCase(str[i]);
        return def;
    }
    public int getInt(int i, int def) {
        if (!hasValue(i)) return def;
        if (type[i] >= 0x10 && type[i] <= 0x1f) return data[i];
        if (type[i] == 3) { try { return Integer.decode(str[i]); } catch (NumberFormatException e) { return def; } }
        if (type[i] == 4) return (int) Float.intBitsToFloat(data[i]);
        return def;
    }
    public int getInteger(int i, int def) { return getInt(i, def); }
    public float getFloat(int i, float def) {
        if (!hasValue(i)) return def;
        if (type[i] == 4) return Float.intBitsToFloat(data[i]);
        if (type[i] == 5) return Float.intBitsToFloat(data[i]);
        if (type[i] >= 0x10 && type[i] <= 0x1f) return data[i];
        if (type[i] == 3) { try { return Float.parseFloat(str[i]); } catch (NumberFormatException e) { return def; } }
        return def;
    }
    public float getFraction(int i, int base, int pbase, float def) {
        if (!hasValue(i) || type[i] != 6) return def;
        return Float.intBitsToFloat(data[i]) * base;
    }
    public int getColor(int i, int def) {
        if (!hasValue(i)) return def;
        int t = type[i];
        if (t >= 0x10 && t <= 0x1f) return data[i];
        if (t == 3 && str[i] != null && str[i].startsWith("#")) { try { return android.graphics.Color.parseColor(str[i]); } catch (Exception e) { return def; } }
        if (resId[i] != 0) { try { return res.getColor(resId[i]); } catch (Exception e) { return def; } }
        return def;
    }
    public ColorStateList getColorStateList(int i) {
        if (!hasValue(i)) return null;
        int c = getColor(i, 0x00000000);
        return ColorStateList.valueOf(c);
    }
    public float getDimension(int i, float def) {
        if (!hasValue(i)) return def;
        if (type[i] == 5) return px(Float.intBitsToFloat(data[i]), unit[i]);
        if (type[i] >= 0x10 && type[i] <= 0x1f) return data[i];
        return def;
    }
    public int getDimensionPixelOffset(int i, int def) { return hasValue(i) && (type[i] == 5 || type[i] >= 0x10) ? (int) getDimension(i, def) : def; }
    public int getDimensionPixelSize(int i, int def) {
        if (!hasValue(i) || !(type[i] == 5 || (type[i] >= 0x10 && type[i] <= 0x1f))) return def;
        float f = getDimension(i, def);
        int r = (int) (f >= 0 ? f + 0.5f : f - 0.5f);
        return r == 0 && f != 0 ? (f > 0 ? 1 : -1) : r;
    }
    public int getLayoutDimension(int i, String name) {
        if (!hasValue(i)) throw new UnsupportedOperationException(name);
        return getLayoutDimension(i, 0);
    }
    public int getLayoutDimension(int i, int def) {
        if (!hasValue(i)) return def;
        if (type[i] >= 0x10 && type[i] <= 0x1f) return data[i];
        if (type[i] == 5) return getDimensionPixelSize(i, def);
        return def;
    }
    public int getResourceId(int i, int def) {
        if (!hasValue(i)) return def;
        if (resId[i] != 0) return resId[i];
        if (type[i] == 1) return data[i];
        return def;
    }
    public int getSourceResourceId(int i, int def) { return def; }
    public Drawable getDrawable(int i) {
        if (!hasValue(i)) return null;
        if (type[i] >= 0x1c && type[i] <= 0x1f) return new ColorDrawable(data[i]);
        int id = getResourceId(i, 0);
        if (id != 0) { try { return res.getDrawable(id); } catch (Exception e) { return null; } }
        return null;
    }
    public Drawable getDrawableForDensity(int i, int d) { return getDrawable(i); }
    public android.graphics.Typeface getFont(int i) { return null; }
    public boolean getValue(int i, TypedValue out) {
        if (!hasValue(i)) return false;
        out.type = type[i]; out.data = data[i]; out.resourceId = resId[i]; out.string = str[i];
        if (type[i] == 5) out.data = Float.floatToIntBits(px(Float.intBitsToFloat(data[i]), unit[i]));
        return true;
    }
    public TypedValue peekValue(int i) { TypedValue v = new TypedValue(); return getValue(i, v) ? v : null; }
    public String toString() { return "TypedArray[" + type.length + "]"; }
}
