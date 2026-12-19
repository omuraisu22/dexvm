package dexvm.sys;

import java.io.File;
import java.io.FileInputStream;
import java.util.ArrayList;
import org.xmlpull.v1.XmlPullParser;

/**
 * 本物の PlatformCompat の代わり: /system/etc/compatconfig/*.xml（端末の本物の表）を読み、
 * このアプリで「切ってある」互換の変更の番号を出す（bindApplication の disabledCompatChanges）。
 * 決まりは本物と同じ: disabled="true" は切る、enableSinceTargetSdk=N は targetSdk < N なら切る、
 * enableAfterTargetSdk=N は targetSdk <= N なら切る、loggingOnly は数えない。
 */
final class Compat {
    private Compat() {}

    static long[] disabledChanges(int targetSdk) {
        ArrayList<Long> out = new ArrayList<>();
        File[] files = new File("/system/etc/compatconfig").listFiles();
        if (files != null) {
            for (File f : files) {
                if (!f.getName().endsWith(".xml")) continue;
                try (FileInputStream in = new FileInputStream(f)) {
                    XmlPullParser p = android.util.Xml.newPullParser();
                    p.setInput(in, null);
                    for (int t = p.next(); t != XmlPullParser.END_DOCUMENT; t = p.next()) {
                        if (t != XmlPullParser.START_TAG || !"compat-change".equals(p.getName())) continue;
                        if ("true".equals(p.getAttributeValue(null, "loggingOnly"))) continue;
                        String id = p.getAttributeValue(null, "id");
                        if (id == null) continue;
                        boolean off = "true".equals(p.getAttributeValue(null, "disabled"));
                        String since = p.getAttributeValue(null, "enableSinceTargetSdk");
                        String after = p.getAttributeValue(null, "enableAfterTargetSdk");
                        if (since != null && targetSdk < Integer.parseInt(since)) off = true;
                        if (after != null && targetSdk <= Integer.parseInt(after)) off = true;
                        if (off) out.add(Long.parseLong(id));
                    }
                } catch (Exception e) {
                    Sys.log("互換の表が読めません: " + f + " " + e);
                }
            }
        }
        long[] r = new long[out.size()];
        for (int i = 0; i < r.length; i++) r[i] = out.get(i);
        java.util.Arrays.sort(r);
        return r;
    }
}
