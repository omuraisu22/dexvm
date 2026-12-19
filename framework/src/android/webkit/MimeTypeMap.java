package android.webkit;

import java.util.HashMap;
import java.util.Locale;

/** ファイルの拡張子と MIME の種類の表 */
public class MimeTypeMap {
    private static final MimeTypeMap I = new MimeTypeMap();
    private static final HashMap<String, String> E2M = new HashMap<>(), M2E = new HashMap<>();
    static {
        String[] t = {"txt", "text/plain", "html", "text/html", "htm", "text/html", "css", "text/css", "js", "application/javascript",
            "json", "application/json", "xml", "text/xml", "csv", "text/csv", "pdf", "application/pdf", "zip", "application/zip",
            "png", "image/png", "jpg", "image/jpeg", "jpeg", "image/jpeg", "gif", "image/gif", "webp", "image/webp", "bmp", "image/bmp", "svg", "image/svg+xml",
            "mp3", "audio/mpeg", "m4a", "audio/mp4", "aac", "audio/aac", "ogg", "audio/ogg", "opus", "audio/ogg", "wav", "audio/x-wav", "flac", "audio/flac", "weba", "audio/webm",
            "mp4", "video/mp4", "webm", "video/webm", "mkv", "video/x-matroska", "3gp", "video/3gpp", "srt", "application/x-subrip", "vtt", "text/vtt", "ttml", "application/ttml+xml",
            "apk", "application/vnd.android.package-archive"};
        for (int i = 0; i < t.length; i += 2) { E2M.put(t[i], t[i + 1]); if (!M2E.containsKey(t[i + 1])) M2E.put(t[i + 1], t[i]); }
    }
    private MimeTypeMap() {}
    public static MimeTypeMap getSingleton() { return I; }
    public static String getFileExtensionFromUrl(String url) {
        if (url == null || url.isEmpty()) return "";
        int f = url.lastIndexOf('#'); if (f > 0) url = url.substring(0, f);
        int q = url.lastIndexOf('?'); if (q > 0) url = url.substring(0, q);
        int s = url.lastIndexOf('/'); String name = s >= 0 ? url.substring(s + 1) : url;
        if (!name.isEmpty() && name.matches("[a-zA-Z_0-9\\.\\-\\(\\)\\%]+")) { int d = name.lastIndexOf('.'); if (d >= 0) return name.substring(d + 1); }
        return "";
    }
    public boolean hasMimeType(String m) { return M2E.containsKey(m); }
    public String getMimeTypeFromExtension(String e) { return e == null ? null : E2M.get(e.toLowerCase(Locale.ROOT)); }
    public boolean hasExtension(String e) { return E2M.containsKey(e); }
    public String getExtensionFromMimeType(String m) { return m == null ? null : M2E.get(m); }
}
