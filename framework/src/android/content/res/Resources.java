package android.content.res;

import android.util.AttributeSet;
import android.util.TypedValue;

/** DexVM: Resources の本体は Swift。ここは Theme（テーマ）のためだけにある */
public class Resources {
    public final AssetManager getAssets() { return AssetManager.get(); }
    public static class NotFoundException extends RuntimeException {
        public NotFoundException() {}
        public NotFoundException(String s) { super(s); }
        public NotFoundException(String s, Exception e) { super(s, e); }
    }

    public CharSequence[] getTextArray(int id) { return null; }
    public android.util.DisplayMetrics getDisplayMetrics() { return null; }   // 型合わせ（実行時は Swift）
    public int getColor(int id) { return 0; }
    public android.graphics.drawable.Drawable getDrawable(int id) { return null; }

    public static Resources getSystem() { return dexvm.Styles.resources(); }

    public final Theme newTheme() { return new Theme(0); }

    /** 中の class（作るときの記述子は (Resources, int)） */
    public final class Theme {
        final Resources res = Resources.this;
        int id;
        public Theme(int id) { this.id = id; }
        int theme() { return id != 0 ? id : dexvm.Host.themeId(); }
        public Resources getResources() { return res; }
        public void applyStyle(int resId, boolean force) { id = resId; }
        public void setTo(Theme other) { id = other.id; }
        public void rebase() {}
        public int getChangingConfigurations() { return 0; }
        public int[] getAttributeResolutionStack(int a, int b, int c) { return new int[0]; }
        public TypedArray obtainStyledAttributes(int[] attrs) { return dexvm.Styles.obtain(res, theme(), null, attrs, 0, 0); }
        public TypedArray obtainStyledAttributes(int resId, int[] attrs) { return dexvm.Styles.obtain(res, theme(), null, attrs, 0, resId); }
        public TypedArray obtainStyledAttributes(AttributeSet set, int[] attrs, int defStyleAttr, int defStyleRes) {
            return dexvm.Styles.obtain(res, theme(), set, attrs, defStyleAttr, defStyleRes);
        }
        public boolean resolveAttribute(int resid, TypedValue outValue, boolean resolveRefs) {
            return dexvm.Styles.resolve(theme(), resid, outValue, resolveRefs);
        }
        public android.graphics.drawable.Drawable getDrawable(int id) { return res.getDrawable(id); }
        public void dump(int p, String t, String pre) {}
        public int getExplicitStyle(AttributeSet set) { return set instanceof dexvm.ResXml ? ((dexvm.ResXml) set).getStyleAttribute() : 0; }
        public String toString() { return "Theme{0x" + Integer.toHexString(theme()) + "}"; }
    }
}
