package dexvm.sys;

import android.content.AttributionSource;
import android.content.ContentProviderNative;
import android.os.Bundle;
import android.provider.Settings;
import java.util.HashMap;

/**
 * 本物の SettingsProvider（com.android.providers.settings）の代わり。Settings.Global/Secure/System の値を持つ。
 * アプリは Settings.NameValueCache から IContentProvider.call("GET_global" など) で読み書きする。
 * 既定値は本物の SettingsProvider の defaults.xml と、エミュレータの初期値に合わせた。
 */
public abstract class SettingsProvider extends ContentProviderNative {
    static final String AUTHORITY = "settings";
    static final HashMap<String, HashMap<String, String>> tables = new HashMap<>();
    static {
        HashMap<String, String> g = table("global"), s = table("secure"), y = table("system");
        g.put("device_provisioned", "1");
        g.put("airplane_mode_on", "0");
        g.put("adb_enabled", "0");
        g.put("development_settings_enabled", "0");
        g.put("auto_time", "1");
        g.put("auto_time_zone", "1");
        g.put("window_animation_scale", "1.0");
        g.put("transition_animation_scale", "1.0");
        g.put("animator_duration_scale", "1.0");
        g.put("stay_on_while_plugged_in", "0");
        g.put("wifi_on", "1");
        g.put("mobile_data", "0");
        g.put("data_roaming", "0");
        g.put("install_non_market_apps", "1");
        g.put("boot_count", "1");
        s.put("user_setup_complete", "1");
        s.put("android_id", "d3c0de5a1b2c3d4e");
        s.put("location_mode", "0");
        s.put("accessibility_enabled", "0");
        s.put("enabled_accessibility_services", "");
        s.put("touch_exploration_enabled", "0");
        s.put("high_text_contrast_enabled", "0");
        s.put("long_press_timeout", "400");
        s.put("multi_press_timeout", "300");
        s.put("show_ime_with_hard_keyboard", "0");
        y.put("font_scale", "1.0");
        y.put("screen_brightness", "102");
        y.put("screen_brightness_mode", "0");
        y.put("screen_off_timeout", "60000");
        y.put("accelerometer_rotation", "1");
        y.put("haptic_feedback_enabled", "1");
        y.put("sound_effects_enabled", "1");
        y.put("show_touches", "0");
        y.put("pointer_location", "0");
        y.put("time_12_24", null);
    }
    static HashMap<String, String> table(String n) {
        HashMap<String, String> t = tables.get(n);
        if (t == null) { t = new HashMap<>(); tables.put(n, t); }
        return t;
    }

    static ContentProviderNative instance;
    static synchronized ContentProviderNative get() {
        if (instance == null) instance = (ContentProviderNative) Sys.make("dexvm.sys.SettingsProvider");
        return instance;
    }

    @Override public String getProviderName() { return AUTHORITY; }

    @Override
    public Bundle call(AttributionSource src, String authority, String method, String arg, Bundle extras) {
        if (method == null) return null;
        int u = method.indexOf('_');
        if (u < 0) return null;
        String op = method.substring(0, u), name = method.substring(u + 1);
        HashMap<String, String> t = table(name);
        Bundle r = new Bundle();
        synchronized (tables) {
            if (op.equals("GET")) {
                r.putString(Settings.NameValueTable.VALUE, t.get(arg));
            } else if (op.equals("PUT")) {
                String v = extras != null ? extras.getString(Settings.NameValueTable.VALUE) : null;
                t.put(arg, v);
            } else if (op.equals("DELETE")) {
                r.putInt("result_rows_deleted", t.remove(arg) != null ? 1 : 0);
            } else if (op.equals("LIST")) {
                java.util.ArrayList<String> l = new java.util.ArrayList<>();
                for (java.util.Map.Entry<String, String> e : t.entrySet()) { l.add(e.getKey()); l.add(e.getValue()); }
                r.putStringArrayList("result_settings_list", l);
            }
        }
        return r;
    }
}
