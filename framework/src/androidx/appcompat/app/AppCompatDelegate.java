package androidx.appcompat.app;

/** DexVM 版。夜のテーマなどの切りかえは覚えるだけ */
public class AppCompatDelegate {
    public static final int MODE_NIGHT_FOLLOW_SYSTEM = -1, MODE_NIGHT_UNSPECIFIED = -100, MODE_NIGHT_AUTO_BATTERY = 3,
        MODE_NIGHT_NO = 1, MODE_NIGHT_YES = 2, MODE_NIGHT_AUTO = 0, MODE_NIGHT_AUTO_TIME = 0;
    public static final int FEATURE_SUPPORT_ACTION_BAR = 108, FEATURE_SUPPORT_ACTION_BAR_OVERLAY = 109, FEATURE_ACTION_MODE_OVERLAY = 10;
    static final AppCompatDelegate INSTANCE = new AppCompatDelegate();
    private static int nightMode = MODE_NIGHT_FOLLOW_SYSTEM;
    public static void setDefaultNightMode(int m) { nightMode = m; }
    public static int getDefaultNightMode() { return nightMode; }
    public static void setCompatVectorFromResourcesEnabled(boolean b) {}
    public static boolean isCompatVectorFromResourcesEnabled() { return true; }
    public static void setApplicationLocales(androidx.core.os.LocaleListCompat l) {}
    public static androidx.core.os.LocaleListCompat getApplicationLocales() { return androidx.core.os.LocaleListCompat.forLanguageTags(""); }
    public int getLocalNightMode() { return nightMode; }
    public void setLocalNightMode(int m) {}
    public boolean applyDayNight() { return false; }
}
