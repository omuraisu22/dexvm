package android.content;

import android.database.ContentObserver;
import android.net.Uri;
import java.io.*;

/** DexVM 版。file: のアドレスだけ開ける。ほかのアプリのデータ（連絡先など）は無い */
public class ContentResolver {
    public static final String SCHEME_CONTENT = "content";
    public static final String SCHEME_FILE = "file";
    public static final String SCHEME_ANDROID_RESOURCE = "android.resource";
    public static final String CURSOR_ITEM_BASE_TYPE = "vnd.android.cursor.item";
    public static final String CURSOR_DIR_BASE_TYPE = "vnd.android.cursor.dir";
    private final Context ctx;
    public ContentResolver(Context c) { ctx = c; }

    private static File file(Uri u) throws FileNotFoundException {
        if (u != null && "file".equals(u.getScheme()) && u.getPath() != null) return new File(u.getPath());
        throw new FileNotFoundException("DexVM: 開けないアドレス " + u);
    }
    public final InputStream openInputStream(Uri u) throws FileNotFoundException { return new FileInputStream(file(u)); }
    public final OutputStream openOutputStream(Uri u) throws FileNotFoundException { return new FileOutputStream(file(u)); }
    public final OutputStream openOutputStream(Uri u, String mode) throws FileNotFoundException { return new FileOutputStream(file(u), mode.contains("a")); }
    public final String getType(Uri u) { return null; }
    public final android.database.Cursor query(Uri u, String[] p, String s, String[] a, String o) { return null; }
    public final android.database.Cursor query(Uri u, String[] p, String s, String[] a, String o, android.os.CancellationSignal c) { return null; }
    public final android.database.Cursor query(Uri u, String[] p, android.os.Bundle q, android.os.CancellationSignal c) { return null; }
    public final Uri insert(Uri u, ContentValues v) { return null; }
    public final int delete(Uri u, String w, String[] a) { return 0; }
    public final int update(Uri u, ContentValues v, String w, String[] a) { return 0; }
    public final void registerContentObserver(Uri u, boolean d, ContentObserver o) {}
    public final void unregisterContentObserver(ContentObserver o) {}
    public void notifyChange(Uri u, ContentObserver o) {}
    public void notifyChange(Uri u, ContentObserver o, boolean s) {}
    public void takePersistableUriPermission(Uri u, int f) {}
    public void releasePersistableUriPermission(Uri u, int f) {}
    public java.util.List<UriPermission> getPersistedUriPermissions() { return new java.util.ArrayList<>(); }
}
