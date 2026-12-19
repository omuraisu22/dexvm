package dexvm;

import android.content.ComponentName;
import android.content.ContentProvider;
import android.content.Context;
import android.content.pm.ProviderInfo;
import android.os.Bundle;
import java.util.HashMap;

/** マニフェストの ContentProvider を作って onCreate を呼ぶ（Application.onCreate の前） */
public final class Providers {
    private static final HashMap<String, ContentProvider> byAuthority = new HashMap<>();
    private Providers() {}

    public static void installAll(Context app) {
        for (String name : Host.manifestNames("provider")) {
            try {
                Class<?> k = Class.forName(name, true, app.getClassLoader());
                ContentProvider p = (ContentProvider) k.newInstance();
                ProviderInfo info = app.getPackageManager().getProviderInfo(new ComponentName(app.getPackageName(), name), 128);
                p.attachInfo(app, info);
                if (info.authority != null) for (String a : info.authority.split(";")) byAuthority.put(a, p);
            } catch (Throwable e) {
                android.util.Log.w("DexVM", "ContentProvider を作れません: " + name + " " + e);
            }
        }
    }

    public static ContentProvider forAuthority(String a) { return byAuthority.get(a); }

    public static Bundle meta(String tag, String name) {
        String[] kv = Host.manifestMeta(tag, name);
        if (kv == null || kv.length == 0) return null;
        Bundle b = new Bundle();
        for (int i = 0; i + 1 < kv.length; i += 2) {
            String v = kv[i + 1];
            char t = v.isEmpty() ? 's' : v.charAt(0);
            String x = v.isEmpty() ? "" : v.substring(1);
            if (t == 'i') b.putInt(kv[i], Integer.parseInt(x));
            else if (t == 'b') b.putBoolean(kv[i], Boolean.parseBoolean(x));
            else b.putString(kv[i], x);
        }
        return b;
    }
}
