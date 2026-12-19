package dexvm.sys;

import android.app.IUiModeManager;
import android.app.UiModeManager;
import android.content.res.Configuration;

/** 本物の UiModeManagerService の代わり。ふつうの端末（車・テレビではない）。夜のモードはアプリが決めた値を覚え、これから開く画面に使う */
public abstract class UiModeManagerService extends UiModeManagerServiceDefaults {
    @Override public int getCurrentModeType(int userId) { return Configuration.UI_MODE_TYPE_NORMAL; }
    /** 変わらないので知らせることも無い */
    @Override public void addCallback(android.app.IUiModeManagerCallback callback, int userId) {}
    /** コントラストはふつう（0） */
    @Override public float getContrast(int userId) { return 0f; }
    /** 色の反転はしない */
    @Override public int getForceInvertState(int userId) { return UiModeManager.FORCE_INVERT_TYPE_OFF; }
    @Override public int getForceInvertOverrideState(int userId, String pkg) { return 0; }
    @Override public boolean isNightModeLocked() { return false; }
    @Override public boolean isUiModeLocked() { return false; }

    // --- step53: 夜のモード（ダークテーマ）をアプリが変えられる。変えた後に開く画面から暗い色になる（開いている画面はそのまま） ---
    private static volatile int night = UiModeManager.MODE_NIGHT_NO, appNight = -1, customType = UiModeManager.MODE_NIGHT_CUSTOM_TYPE_SCHEDULE;
    private static volatile long customStart = 22 * 3600_000L, customEnd = 6 * 3600_000L;
    private static volatile boolean activated;
    /** 今、夜の色にするか（アプリだけの指定が先） */
    static boolean nightNow() {
        int m = appNight >= 0 ? appNight : night;
        if (m == UiModeManager.MODE_NIGHT_YES) return true;
        if (m == UiModeManager.MODE_NIGHT_CUSTOM) {
            if (customType == UiModeManager.MODE_NIGHT_CUSTOM_TYPE_BEDTIME) return activated;
            long t = (System.currentTimeMillis() + java.util.TimeZone.getDefault().getOffset(System.currentTimeMillis())) % 86400_000L;
            return customStart <= customEnd ? (t >= customStart && t < customEnd) : (t >= customStart || t < customEnd);
        }
        return false;
    }
    @Override public int getNightMode(int userId) { return night; }
    @Override public void setNightMode(int mode) { if (mode >= 0 && mode <= 3) night = mode; }
    @Override public void setApplicationNightMode(int mode) { appNight = mode == UiModeManager.MODE_NIGHT_AUTO ? -1 : mode; }
    @Override public int getNightModeCustomType() { return night == UiModeManager.MODE_NIGHT_CUSTOM ? customType : UiModeManager.MODE_NIGHT_CUSTOM_TYPE_UNKNOWN; }
    @Override public long getCustomNightModeStart() { return customStart; }
    @Override public long getCustomNightModeEnd() { return customEnd; }
    @Override public void setCustomNightModeStart(long t) { customStart = ((t % 86400_000L) + 86400_000L) % 86400_000L; }
    @Override public void setCustomNightModeEnd(long t) { customEnd = ((t % 86400_000L) + 86400_000L) % 86400_000L; }
    @Override public boolean setNightModeActivated(boolean on) { activated = on; return true; }
    @Override public boolean setNightModeActivatedForCustomMode(int type, boolean on) { if (type != customType) return false; activated = on; return true; }
    // 車のモードは無い（車につないだ時の画面は持たない）
    @Override public void enableCarMode(int flags, int priority, String callingPackage) {}
    @Override public void disableCarMode(int flags) {}
    @Override public void disableCarModeByCallingPackage(int flags, String callingPackage) {}
    // --- step56k: 「色を反転させない」アプリの一覧（設定で選ばれた物は無い）
    @Override public java.util.List<String> getAllForceInvertAlwaysDisableApps(int userId) { return new java.util.ArrayList<>(); }
}
