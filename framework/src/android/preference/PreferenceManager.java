package android.preference;

import android.content.Context;
import android.content.SharedPreferences;

public class PreferenceManager {
    public static SharedPreferences getDefaultSharedPreferences(Context ctx) {
        return dexvm.Prefs.get(ctx.getPackageName() + "_preferences");
    }
}
