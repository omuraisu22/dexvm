package dexvm;

import android.content.res.Resources;
import android.content.res.TypedArray;
import android.util.AttributeSet;

/** obtainStyledAttributes: XML の属性 → style 属性 → defStyleAttr（テーマの中の style）→ defStyleRes → テーマ の順に探す */
public final class Styles {
    private Styles() {}

    public static TypedArray obtain(Resources res, int theme, AttributeSet set, int[] attrs, int defStyleAttr, int defStyleRes) {
        int prev = Host.setResolveTheme(theme);
        try { return obtain0(res, theme, set, attrs, defStyleAttr, defStyleRes); } finally { Host.setResolveTheme(prev); }
    }
    static TypedArray obtain0(Resources res, int theme, AttributeSet set, int[] attrs, int defStyleAttr, int defStyleRes) {
        int n = attrs == null ? 0 : attrs.length;
        TypedArray ta = new TypedArray(res, n);
        int[] out = new int[5];
        ResXml x = set instanceof ResXml ? (ResXml) set : null;
        int styleAttr = x != null ? x.getStyleAttribute() : 0;
        int defStyle = 0;
        if (defStyleAttr != 0) {
            Host.resolveAttr(theme, defStyleAttr, out);
            if (out[4] != 0) defStyle = out[2] != 0 ? out[2] : (out[0] == 1 ? out[1] : 0);
        }
        for (int i = 0; i < n; i++) {
            int a = attrs[i];
            boolean found = false;
            if (x != null) {
                int k = x.indexOfRes(a);
                if (k >= 0) {
                    int t = x.typeAt(k);
                    if (t == 2) { found = put(ta, i, Host.resolveAttr(theme, x.dataAt(k), out), out); }
                    else if (t == 1) {
                        String s = Host.resValue(x.dataAt(k), out);
                        found = put(ta, i, s, out);
                        if (!found) { ta.type[i] = 1; ta.data[i] = x.dataAt(k); ta.resId[i] = x.dataAt(k); found = true; }
                    } else if (t != 0) {
                        ta.type[i] = t; ta.data[i] = x.dataAt(k); ta.resId[i] = x.resAt(k); ta.unit[i] = x.unitAt(k);
                        if (t == 3) ta.str[i] = x.getAttributeValue(k);
                        found = true;
                    }
                }
            }
            if (!found && styleAttr != 0) found = put(ta, i, Host.resolveAttr(styleAttr, a, out), out);
            if (!found && defStyle != 0) found = put(ta, i, Host.resolveAttr(defStyle, a, out), out);
            if (!found && defStyleRes != 0) found = put(ta, i, Host.resolveAttr(defStyleRes, a, out), out);
            if (!found) put(ta, i, Host.resolveAttr(theme, a, out), out);
        }
        return ta;
    }

    static boolean put(TypedArray ta, int i, String s, int[] out) {
        if (out[4] == 0) return false;
        ta.type[i] = out[0]; ta.data[i] = out[1]; ta.resId[i] = out[2]; ta.unit[i] = out[3]; ta.str[i] = s;
        return true;
    }

    /** Theme.resolveAttribute */
    public static boolean resolve(int theme, int attr, android.util.TypedValue v, boolean resolveRefs) {
        int[] out = new int[5];
        String s = Host.resolveAttr(theme, attr, out);
        if (out[4] == 0) return false;
        v.type = out[0]; v.data = out[1]; v.resourceId = out[2]; v.string = s;
        if (out[0] == 5) v.data = Float.floatToIntBits(TypedArrayPx.px(Float.intBitsToFloat(out[1]), out[3]));
        if (!resolveRefs && out[2] != 0) { v.type = 1; v.data = out[2]; }
        return true;
    }

    public static native Resources resources();

    /** TypedArray.px を外から使う */
    static final class TypedArrayPx {
        static float px(float v, int unit) {
            switch (unit) { case 0: return v; case 3: return v * 320f / 72f; case 4: return v * 320f; case 5: return v * 320f / 25.4f; default: return v * 2f; }
        }
    }
}
