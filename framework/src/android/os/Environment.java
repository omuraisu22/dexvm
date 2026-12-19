package android.os;

import java.io.File;

/** DexVM: 外部ストレージもアプリの置き場の中（メモリの中のファイル） */
public class Environment {
    public static final String MEDIA_MOUNTED = "mounted";
    public static final String MEDIA_UNMOUNTED = "unmounted";
    public static final String MEDIA_REMOVED = "removed";
    public static String DIRECTORY_MUSIC = "Music", DIRECTORY_PODCASTS = "Podcasts", DIRECTORY_RINGTONES = "Ringtones",
        DIRECTORY_ALARMS = "Alarms", DIRECTORY_NOTIFICATIONS = "Notifications", DIRECTORY_PICTURES = "Pictures",
        DIRECTORY_MOVIES = "Movies", DIRECTORY_DOWNLOADS = "Download", DIRECTORY_DCIM = "DCIM", DIRECTORY_DOCUMENTS = "Documents",
        DIRECTORY_SCREENSHOTS = "Screenshots", DIRECTORY_AUDIOBOOKS = "Audiobooks", DIRECTORY_RECORDINGS = "Recordings";

    private static File dir(String p) { File f = new File(p); f.mkdirs(); return f; }
    public static File getExternalStorageDirectory() { return dir("/storage/emulated/0"); }
    public static File getExternalStoragePublicDirectory(String type) { return dir("/storage/emulated/0/" + type); }
    public static File getDataDirectory() { return dir("/data"); }
    public static File getRootDirectory() { return dir("/system"); }
    public static File getDownloadCacheDirectory() { return dir("/data/cache"); }
    public static File getStorageDirectory() { return dir("/storage"); }
    public static String getExternalStorageState() { return MEDIA_MOUNTED; }
    public static String getExternalStorageState(File f) { return MEDIA_MOUNTED; }
    public static boolean isExternalStorageEmulated() { return true; }
    public static boolean isExternalStorageEmulated(File f) { return true; }
    public static boolean isExternalStorageRemovable() { return false; }
    public static boolean isExternalStorageRemovable(File f) { return false; }
    public static boolean isExternalStorageManager() { return true; }
    public static boolean isExternalStorageLegacy() { return false; }
}
