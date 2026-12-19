package dexvm.sys;

import android.app.ILocaleManager;
import android.os.LocaleList;

/** 本物の LocaleManagerService の代わり。アプリごとの言語は覚えるだけ（端末の言語はそのまま） */
public abstract class LocaleManagerService extends ILocaleManager.Stub {
    private final java.util.HashMap<String, LocaleList> app = new java.util.HashMap<>();
    @Override public LocaleList getApplicationLocales(String pkg, int userId) {
        LocaleList l = app.get(pkg);
        return l != null ? l : LocaleList.getEmptyLocaleList();
    }
    @Override public void setApplicationLocales(String pkg, int userId, LocaleList locales, boolean fromDelegate) { app.put(pkg, locales); }
    @Override public LocaleList getSystemLocales() { return LocaleList.getDefault(); }
    @Override public android.app.LocaleConfig getOverrideLocaleConfig(String pkg, int userId) { return null; }
    @Override public void setOverrideLocaleConfig(String pkg, int userId, android.app.LocaleConfig c) {}
}
