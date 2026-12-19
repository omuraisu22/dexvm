package android.content.res;

import android.os.LocaleList;
import java.util.Locale;

/** DexVM 版。画面の向き・大きさ・言語など */
public class Configuration implements Comparable<Configuration>, android.os.Parcelable {
    public static final int ORIENTATION_UNDEFINED = 0, ORIENTATION_PORTRAIT = 1, ORIENTATION_LANDSCAPE = 2;
    public static final int UI_MODE_TYPE_MASK = 0x0f, UI_MODE_TYPE_NORMAL = 1, UI_MODE_TYPE_TELEVISION = 4, UI_MODE_TYPE_CAR = 3, UI_MODE_TYPE_WATCH = 6, UI_MODE_TYPE_UNDEFINED = 0;
    public static final int UI_MODE_NIGHT_MASK = 0x30, UI_MODE_NIGHT_UNDEFINED = 0, UI_MODE_NIGHT_NO = 0x10, UI_MODE_NIGHT_YES = 0x20;
    public static final int SCREENLAYOUT_SIZE_MASK = 0x0f, SCREENLAYOUT_SIZE_SMALL = 1, SCREENLAYOUT_SIZE_NORMAL = 2, SCREENLAYOUT_SIZE_LARGE = 3, SCREENLAYOUT_SIZE_XLARGE = 4;
    public static final int SCREENLAYOUT_LONG_MASK = 0x30, SCREENLAYOUT_LONG_NO = 0x10, SCREENLAYOUT_LONG_YES = 0x20;
    public static final int SCREENLAYOUT_LAYOUTDIR_MASK = 0xc0, SCREENLAYOUT_LAYOUTDIR_LTR = 0x40, SCREENLAYOUT_LAYOUTDIR_RTL = 0x80;
    public static final int SCREENLAYOUT_ROUND_MASK = 0x300, SCREENLAYOUT_ROUND_NO = 0x100;
    public static final int KEYBOARD_NOKEYS = 1, KEYBOARD_QWERTY = 2, KEYBOARDHIDDEN_NO = 1, KEYBOARDHIDDEN_YES = 2, HARDKEYBOARDHIDDEN_NO = 1, HARDKEYBOARDHIDDEN_YES = 2;
    public static final int NAVIGATION_NONAV = 1, NAVIGATIONHIDDEN_NO = 1, NAVIGATIONHIDDEN_YES = 2, TOUCHSCREEN_FINGER = 3;
    public static final int SCREEN_WIDTH_DP_UNDEFINED = 0, SCREEN_HEIGHT_DP_UNDEFINED = 0, SMALLEST_SCREEN_WIDTH_DP_UNDEFINED = 0, DENSITY_DPI_UNDEFINED = 0;
    public static final int COLOR_MODE_WIDE_COLOR_GAMUT_MASK = 3, COLOR_MODE_HDR_MASK = 0xc;
    public int orientation = 1, screenWidthDp = 540, screenHeightDp = 960, smallestScreenWidthDp = 540;
    public int densityDpi = 320, uiMode = 0x11, screenLayout = 0x112, colorMode = 0, mcc = 0, mnc = 0;
    public int keyboard = 1, keyboardHidden = 1, hardKeyboardHidden = 2, navigation = 1, navigationHidden = 2, touchscreen = 3;
    public float fontScale = 1f;
    public int fontWeightAdjustment = 0;
    public Locale locale = Locale.JAPAN;
    private LocaleList locales;
    public Configuration() {}
    public Configuration(Configuration o) { setTo(o); }
    public void setTo(Configuration o) {
        orientation = o.orientation; screenWidthDp = o.screenWidthDp; screenHeightDp = o.screenHeightDp;
        smallestScreenWidthDp = o.smallestScreenWidthDp; densityDpi = o.densityDpi; uiMode = o.uiMode; fontScale = o.fontScale; locale = o.locale;
        screenLayout = o.screenLayout; colorMode = o.colorMode; mcc = o.mcc; mnc = o.mnc; keyboard = o.keyboard; keyboardHidden = o.keyboardHidden;
        hardKeyboardHidden = o.hardKeyboardHidden; navigation = o.navigation; navigationHidden = o.navigationHidden; touchscreen = o.touchscreen;
        fontWeightAdjustment = o.fontWeightAdjustment; locales = o.locales;
    }
    public void setToDefaults() { setTo(new Configuration()); }
    public void unset() { setToDefaults(); }
    public LocaleList getLocales() { return locales != null ? locales : new LocaleList(locale); }
    public void setLocales(LocaleList l) { locales = l; if (l != null && l.size() > 0) locale = l.get(0); }
    public void setLocale(Locale l) { locale = l; locales = null; }
    public int getLayoutDirection() { return 0; }
    public void setLayoutDirection(Locale l) {}
    public boolean isLayoutSizeAtLeast(int size) { return (screenLayout & SCREENLAYOUT_SIZE_MASK) >= size; }
    public boolean isScreenRound() { return false; }
    public boolean isScreenWideColorGamut() { return false; }
    public boolean isScreenHdr() { return false; }
    public boolean isNightModeActive() { return (uiMode & UI_MODE_NIGHT_MASK) == UI_MODE_NIGHT_YES; }
    public int getGrammaticalGender() { return 0; }
    public int diff(Configuration o) {
        int d = 0;
        if (o == null) return 0xffffffff;
        if (orientation != o.orientation) d |= 0x80;
        if (uiMode != o.uiMode) d |= 0x200;
        if (screenWidthDp != o.screenWidthDp || screenHeightDp != o.screenHeightDp) d |= 0x400;
        if (smallestScreenWidthDp != o.smallestScreenWidthDp) d |= 0x800;
        if (densityDpi != o.densityDpi) d |= 0x1000;
        if (fontScale != o.fontScale) d |= 0x40000000;
        if (!getLocales().equals(o.getLocales())) d |= 0x4;
        if (screenLayout != o.screenLayout) d |= 0x100;
        return d;
    }
    public int updateFrom(Configuration o) { int d = diff(o); setTo(o); return d; }
    public static boolean needNewResources(int changes, int interest) { return (changes & (interest | 0x40000000)) != 0; }
    public int compareTo(Configuration o) { return diff(o) == 0 ? 0 : 1; }
    public boolean equals(Configuration o) { return o != null && diff(o) == 0; }
    public boolean equals(Object o) { return o instanceof Configuration && equals((Configuration) o); }
    public int hashCode() { return orientation * 31 + uiMode * 17 + screenWidthDp * 7 + screenHeightDp + densityDpi; }
    public String toString() { return "{" + fontScale + " " + getLocales() + " w" + screenWidthDp + "dp h" + screenHeightDp + "dp " + densityDpi + "dpi}"; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public void readFromParcel(android.os.Parcel p) {}
    public static final android.os.Parcelable.Creator<Configuration> CREATOR = new android.os.Parcelable.Creator<Configuration>() {
        public Configuration createFromParcel(android.os.Parcel p) { return new Configuration(); }
        public Configuration[] newArray(int n) { return new Configuration[n]; }
    };
}
