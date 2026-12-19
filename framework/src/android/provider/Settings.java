package android.provider;

import android.content.ContentResolver;
import android.content.Context;
import android.net.Uri;

/** DexVM 版。端末の設定は持っていないので、どれも「決まりの値」を返す */
public final class Settings {
    public static final String ACTION_SETTINGS = "android.settings.SETTINGS";
    public static final String ACTION_APPLICATION_DETAILS_SETTINGS = "android.settings.APPLICATION_DETAILS_SETTINGS";
    public static final String ACTION_MANAGE_OVERLAY_PERMISSION = "android.settings.action.MANAGE_OVERLAY_PERMISSION";
    public static final String ACTION_APP_NOTIFICATION_SETTINGS = "android.settings.APP_NOTIFICATION_SETTINGS";
    public static final String ACTION_CHANNEL_NOTIFICATION_SETTINGS = "android.settings.CHANNEL_NOTIFICATION_SETTINGS";
    public static final String ACTION_APP_LOCALE_SETTINGS = "android.settings.APP_LOCALE_SETTINGS";
    public static final String ACTION_CAPTIONING_SETTINGS = "android.settings.CAPTIONING_SETTINGS";
    public static final String ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION = "android.settings.MANAGE_APP_ALL_FILES_ACCESS_PERMISSION";
    public static final String ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS = "android.settings.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS";
    public static final String EXTRA_APP_PACKAGE = "android.provider.extra.APP_PACKAGE";
    public static final String EXTRA_CHANNEL_ID = "android.provider.extra.CHANNEL_ID";
    private Settings() {}
    public static boolean canDrawOverlays(Context c) { return false; }

    static class NameValueTable {
        public static Uri getUriFor(Uri base, String name) { return Uri.withAppendedPath(base, name); }
    }
    private static String get(String name) { return null; }

    public static final class System extends NameValueTable {
        public static final Uri CONTENT_URI = Uri.parse("content://settings/system");
        public static final Uri DEFAULT_NOTIFICATION_URI = Uri.parse("content://settings/system/notification_sound");
        public static final Uri DEFAULT_RINGTONE_URI = Uri.parse("content://settings/system/ringtone");
        public static final Uri DEFAULT_ALARM_ALERT_URI = Uri.parse("content://settings/system/alarm_alert");
        public static final String FONT_SCALE = "font_scale";
        public static final String SCREEN_BRIGHTNESS = "screen_brightness";
        public static final String SCREEN_BRIGHTNESS_MODE = "screen_brightness_mode";
        public static final String ACCELEROMETER_ROTATION = "accelerometer_rotation";
        public static final String TIME_12_24 = "time_12_24";
        public static Uri getUriFor(String n) { return getUriFor(CONTENT_URI, n); }
        public static String getString(ContentResolver r, String n) { return get(n); }
        public static int getInt(ContentResolver r, String n, int d) { return n.equals(ACCELEROMETER_ROTATION) ? 1 : d; }
        public static int getInt(ContentResolver r, String n) throws SettingNotFoundException { if (n.equals(ACCELEROMETER_ROTATION)) return 1; throw new SettingNotFoundException(n); }
        public static long getLong(ContentResolver r, String n, long d) { return d; }
        public static float getFloat(ContentResolver r, String n, float d) { return n.equals(FONT_SCALE) ? 1f : d; }
        public static float getFloat(ContentResolver r, String n) throws SettingNotFoundException { if (n.equals(FONT_SCALE)) return 1f; throw new SettingNotFoundException(n); }
        public static boolean putString(ContentResolver r, String n, String v) { return false; }
        public static boolean putInt(ContentResolver r, String n, int v) { return false; }
        public static boolean canWrite(Context c) { return false; }
    }
    public static final class Global extends NameValueTable {
        public static final Uri CONTENT_URI = Uri.parse("content://settings/global");
        public static final String ANIMATOR_DURATION_SCALE = "animator_duration_scale";
        public static final String TRANSITION_ANIMATION_SCALE = "transition_animation_scale";
        public static final String WINDOW_ANIMATION_SCALE = "window_animation_scale";
        public static final String AUTO_TIME = "auto_time";
        public static final String DEVICE_NAME = "device_name";
        public static Uri getUriFor(String n) { return getUriFor(CONTENT_URI, n); }
        public static String getString(ContentResolver r, String n) { return n.equals(DEVICE_NAME) ? "iPad" : get(n); }
        public static int getInt(ContentResolver r, String n, int d) { return d; }
        public static int getInt(ContentResolver r, String n) throws SettingNotFoundException { throw new SettingNotFoundException(n); }
        public static long getLong(ContentResolver r, String n, long d) { return d; }
        public static float getFloat(ContentResolver r, String n, float d) { return n.endsWith("_scale") ? 1f : d; }
        public static float getFloat(ContentResolver r, String n) throws SettingNotFoundException { if (n.endsWith("_scale")) return 1f; throw new SettingNotFoundException(n); }
    }
    public static final class Secure extends NameValueTable {
        public static final Uri CONTENT_URI = Uri.parse("content://settings/secure");
        public static final String ANDROID_ID = "android_id";
        public static final String DEFAULT_INPUT_METHOD = "default_input_method";
        public static final String ACCESSIBILITY_ENABLED = "accessibility_enabled";
        public static Uri getUriFor(String n) { return getUriFor(CONTENT_URI, n); }
        public static String getString(ContentResolver r, String n) { return n.equals(ANDROID_ID) ? "d3c0ffee0000dead" : get(n); }
        public static int getInt(ContentResolver r, String n, int d) { return d; }
        public static int getInt(ContentResolver r, String n) throws SettingNotFoundException { throw new SettingNotFoundException(n); }
        public static long getLong(ContentResolver r, String n, long d) { return d; }
        public static float getFloat(ContentResolver r, String n, float d) { return d; }
    }
    public static class SettingNotFoundException extends Exception {
        public SettingNotFoundException(String m) { super(m); }
    }
}
