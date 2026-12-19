package dexvm.sys;

import android.content.pm.ApplicationInfo;
import android.content.pm.PackageParser;
import android.content.pm.pkg.FrameworkPackageUserState;
import android.content.res.Configuration;
import android.os.LocaleList;

/** 動かすアプリと、端末の設定 */
final class Apps {
    private Apps() {}
    private static PackageParser.Package sPkg;
    /** 動かすアプリの APK のマニフェスト（本物の PackageParser で読む） */
    static synchronized PackageParser.Package pkg() {
        if (sPkg == null) {
            try {
                sPkg = new PackageParser().parsePackage(new java.io.File(Sys.app("apk")), 0);
            } catch (PackageParser.PackageParserException e) {
                throw new RuntimeException("APK のマニフェストが読めません", e);
            }
        }
        return sPkg;
    }
    static ApplicationInfo applicationInfo() {
        ApplicationInfo ai = PackageParser.generateApplicationInfo(pkg(), 0, FrameworkPackageUserState.DEFAULT, 0);
        if (ai == null) ai = new ApplicationInfo();
        String pkg = Sys.app("package");
        ai.packageName = pkg;
        ai.processName = pkg;
        ai.sourceDir = ai.publicSourceDir = Sys.app("apk");
        ai.dataDir = ai.credentialProtectedDataDir = "/data/user/0/" + pkg;
        ai.deviceProtectedDataDir = "/data/user_de/0/" + pkg;
        String apk = Sys.app("apk");
        String code = apk.substring(0, Math.max(1, apk.lastIndexOf('/')));
        ai.setCodePath(code);
        ai.setBaseCodePath(apk);
        ai.setResourcePath(code);
        ai.setBaseResourcePath(apk);
        ai.nativeLibraryRootDir = code + "/lib";
        ai.nativeLibraryDir = code + "/lib/arm64";
        ai.primaryCpuAbi = "arm64-v8a";
        ai.compileSdkVersion = 37;
        ai.uid = android.os.Process.myUid();
        ai.flags |= ApplicationInfo.FLAG_INSTALLED;
        ai.enabled = true;
        return ai;
    }
    static Configuration configuration() {
        Configuration c = new Configuration();
        c.setToDefaults();
        c.setLocales(LocaleList.forLanguageTags("ja-JP"));
        // 画面の大きさ: ページが決める（Sys.app("screen") = "幅dpx高さdp@dpi"）。無ければ 411x891@320
        int wdp = 411, hdp = 891, dpi = 320;
        String scr = Sys.app("screen");
        if (scr != null) {
            try {
                int x = scr.indexOf('x'), at = scr.indexOf('@');
                wdp = Integer.parseInt(scr.substring(0, x)); hdp = Integer.parseInt(scr.substring(x + 1, at)); dpi = Integer.parseInt(scr.substring(at + 1));
            } catch (RuntimeException e) { android.util.Log.w("DexVM", "screen が読めません: " + scr); }
        }
        c.densityDpi = dpi;
        c.screenWidthDp = wdp; c.screenHeightDp = hdp; c.smallestScreenWidthDp = Math.min(wdp, hdp);
        c.orientation = Configuration.ORIENTATION_PORTRAIT;
        c.screenLayout = Configuration.SCREENLAYOUT_SIZE_NORMAL | Configuration.SCREENLAYOUT_LONG_YES | Configuration.SCREENLAYOUT_LAYOUTDIR_LTR;
        c.uiMode = Configuration.UI_MODE_TYPE_NORMAL | (UiModeManagerService.nightNow() ? Configuration.UI_MODE_NIGHT_YES : Configuration.UI_MODE_NIGHT_NO);
        c.touchscreen = Configuration.TOUCHSCREEN_FINGER;
        c.keyboard = Configuration.KEYBOARD_NOKEYS;
        c.keyboardHidden = Configuration.KEYBOARDHIDDEN_YES;
        c.navigation = Configuration.NAVIGATION_NONAV;
        // 窓の決まり（本物の WindowManager は Activity の窓の大きさ＝画面全体を入れて渡す）
        // 画面の大きさ（px）は DisplayManagerService.info() と同じ計算（info() はこの関数を使うので、ここで計算する）
        float density = c.densityDpi / 160f;
        android.graphics.Rect r = new android.graphics.Rect(0, 0, Math.round(c.screenWidthDp * density), Math.round(c.screenHeightDp * density));
        c.windowConfiguration.setBounds(r);
        c.windowConfiguration.setAppBounds(r);
        c.windowConfiguration.setMaxBounds(r);
        c.windowConfiguration.setWindowingMode(android.app.WindowConfiguration.WINDOWING_MODE_FULLSCREEN);
        c.windowConfiguration.setActivityType(android.app.WindowConfiguration.ACTIVITY_TYPE_STANDARD);
        c.windowConfiguration.setRotation(0);
        c.windowConfiguration.setDisplayRotation(0);
        return c;
    }

    /** マニフェストの MAIN + LAUNCHER の Activity（無ければ最初の Activity） */
    static android.content.pm.ActivityInfo launcherActivity() {
        PackageParser.Package p = pkg();
        PackageParser.Activity pick = null;
        for (PackageParser.Activity a : p.activities) {
            for (PackageParser.ActivityIntentInfo f : a.intents) {
                if (f.hasAction(android.content.Intent.ACTION_MAIN) && f.hasCategory(android.content.Intent.CATEGORY_LAUNCHER)) { pick = a; break; }
            }
            if (pick != null) break;
        }
        if (pick == null && !p.activities.isEmpty()) pick = p.activities.get(0);
        if (pick == null) return null;
        android.content.pm.ActivityInfo ai = PackageParser.generateActivityInfo(pick, 0, FrameworkPackageUserState.DEFAULT, 0);
        if (ai != null) ai.applicationInfo = applicationInfo();
        return ai;
    }

    /** "パッケージ/クラス" の Activity（このアプリのマニフェストにあるものだけ。無ければ null） */
    static android.content.pm.ActivityInfo activity(String comp) {
        int k = comp.indexOf('/');
        if (k <= 0) return null;
        PackageParser.Package p = pkg();
        if (!comp.substring(0, k).equals(p.packageName)) return null;
        String cls = comp.substring(k + 1);
        if (cls.startsWith(".")) cls = p.packageName + cls;
        for (PackageParser.Activity a : p.activities) {
            if (!cls.equals(a.className)) continue;
            android.content.pm.ActivityInfo ai = PackageParser.generateActivityInfo(a, 0, FrameworkPackageUserState.DEFAULT, 0);
            if (ai != null) ai.applicationInfo = applicationInfo();
            return ai;
        }
        return null;
    }
}
