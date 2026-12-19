package dexvm.sys;

import android.database.Cursor;
import android.database.MatrixCursor;
import android.os.CancellationSignal;
import android.os.ParcelFileDescriptor;
import android.provider.DocumentsContract.Document;
import android.provider.DocumentsContract.Root;
import android.provider.DocumentsProvider;
import android.webkit.MimeTypeMap;
import java.io.File;
import java.io.FileNotFoundException;

/**
 * 本物の ExternalStorageProvider（com.android.externalstorage.documents）の代わり。
 * 端末の共有ストレージ（/storage/emulated/0）を「ファイルを選ぶ係（SAF）」の形で見せる。文書の番号は本物と同じ "primary:相対パス"。
 */
public class DocsProvider extends DocumentsProvider {
    static final String AUTHORITY = "com.android.externalstorage.documents";
    static final String ROOT_ID = "primary";
    static final File ROOT = new File(StorageManagerService.PATH);
    static final String[] ROOT_COLS = { Root.COLUMN_ROOT_ID, Root.COLUMN_FLAGS, Root.COLUMN_ICON, Root.COLUMN_TITLE,
        Root.COLUMN_DOCUMENT_ID, Root.COLUMN_AVAILABLE_BYTES };
    static final String[] DOC_COLS = { Document.COLUMN_DOCUMENT_ID, Document.COLUMN_MIME_TYPE, Document.COLUMN_DISPLAY_NAME,
        Document.COLUMN_LAST_MODIFIED, Document.COLUMN_FLAGS, Document.COLUMN_SIZE };

    private static DocsProvider instance;
    static synchronized android.app.ContentProviderHolder holder() {
        android.content.pm.ProviderInfo pi = new android.content.pm.ProviderInfo();
        pi.authority = AUTHORITY; pi.name = "com.android.externalstorage.ExternalStorageProvider";
        pi.packageName = "com.android.externalstorage"; pi.exported = true; pi.grantUriPermissions = true;
        pi.readPermission = android.Manifest.permission.MANAGE_DOCUMENTS; pi.writePermission = android.Manifest.permission.MANAGE_DOCUMENTS;
        pi.applicationInfo = new android.content.pm.ApplicationInfo(); pi.applicationInfo.packageName = pi.packageName;
        if (instance == null) {
            DocsProvider p = new DocsProvider();
            p.attachInfo(android.app.ActivityThread.currentApplication(), pi);
            instance = p;
        }
        android.app.ContentProviderHolder h = new android.app.ContentProviderHolder(pi);
        h.provider = instance.getIContentProvider();
        h.noReleaseNeeded = true;
        return h;
    }

    @Override public boolean onCreate() { return true; }

    static File fileFor(String docId) throws FileNotFoundException {
        if (docId == null) throw new FileNotFoundException("null");
        int c = docId.indexOf(':');
        if (c < 0 || !ROOT_ID.equals(docId.substring(0, c))) throw new FileNotFoundException("無い場所: " + docId);
        String rel = docId.substring(c + 1);
        if (rel.contains("..")) throw new FileNotFoundException("無い場所: " + docId);
        return rel.isEmpty() ? ROOT : new File(ROOT, rel);
    }
    static String idFor(File f) {
        String root = ROOT.getPath(), p = f.getPath();
        if (p.equals(root)) return ROOT_ID + ":";
        return ROOT_ID + ":" + p.substring(root.length() + 1);
    }
    static String mimeOf(File f) {
        if (f.isDirectory()) return Document.MIME_TYPE_DIR;
        String n = f.getName();
        int d = n.lastIndexOf('.');
        if (d >= 0) {
            String m = MimeTypeMap.getSingleton().getMimeTypeFromExtension(n.substring(d + 1).toLowerCase());
            if (m != null) return m;
        }
        return "application/octet-stream";
    }
    static void addRow(MatrixCursor c, File f) {
        int flags = Document.FLAG_SUPPORTS_DELETE | Document.FLAG_SUPPORTS_RENAME | Document.FLAG_SUPPORTS_WRITE;
        if (f.isDirectory()) flags |= Document.FLAG_DIR_SUPPORTS_CREATE;
        MatrixCursor.RowBuilder r = c.newRow();
        r.add(Document.COLUMN_DOCUMENT_ID, idFor(f));
        r.add(Document.COLUMN_MIME_TYPE, mimeOf(f));
        r.add(Document.COLUMN_DISPLAY_NAME, f.equals(ROOT) ? "内部ストレージ" : f.getName());
        r.add(Document.COLUMN_LAST_MODIFIED, f.lastModified());
        r.add(Document.COLUMN_FLAGS, flags);
        r.add(Document.COLUMN_SIZE, f.isDirectory() ? null : f.length());
    }

    @Override public Cursor queryRoots(String[] projection) {
        MatrixCursor c = new MatrixCursor(projection != null ? projection : ROOT_COLS);
        MatrixCursor.RowBuilder r = c.newRow();
        r.add(Root.COLUMN_ROOT_ID, ROOT_ID);
        r.add(Root.COLUMN_FLAGS, Root.FLAG_LOCAL_ONLY | Root.FLAG_SUPPORTS_CREATE | Root.FLAG_SUPPORTS_IS_CHILD);
        r.add(Root.COLUMN_TITLE, "内部ストレージ");
        r.add(Root.COLUMN_DOCUMENT_ID, ROOT_ID + ":");
        r.add(Root.COLUMN_AVAILABLE_BYTES, 8L << 30);
        return c;
    }
    @Override public Cursor queryDocument(String docId, String[] projection) throws FileNotFoundException {
        File f = fileFor(docId);
        if (!f.exists()) throw new FileNotFoundException("無い: " + docId);
        MatrixCursor c = new MatrixCursor(projection != null ? projection : DOC_COLS);
        addRow(c, f);
        return c;
    }
    @Override public Cursor queryChildDocuments(String parentId, String[] projection, String sortOrder) throws FileNotFoundException {
        File d = fileFor(parentId);
        MatrixCursor c = new MatrixCursor(projection != null ? projection : DOC_COLS);
        File[] l = d.listFiles();
        if (l != null) for (File f : l) addRow(c, f);
        return c;
    }
    @Override public boolean isChildDocument(String parentId, String docId) {
        try {
            String p = fileFor(parentId).getPath(), d = fileFor(docId).getPath();
            return d.equals(p) || d.startsWith(p.endsWith("/") ? p : p + "/");
        } catch (FileNotFoundException e) { return false; }
    }
    /** 同じ名前があれば「名前 (1).拡張子」にする（本物の FileUtils.buildUniqueFile と同じ） */
    static File unique(File dir, String name) {
        File f = new File(dir, name);
        if (!f.exists()) return f;
        int d = name.lastIndexOf('.');
        String base = d > 0 ? name.substring(0, d) : name, ext = d > 0 ? name.substring(d) : "";
        for (int i = 1; ; i++) {
            f = new File(dir, base + " (" + i + ")" + ext);
            if (!f.exists()) return f;
        }
    }
    @Override public String createDocument(String parentId, String mimeType, String displayName) throws FileNotFoundException {
        File dir = fileFor(parentId);
        dir.mkdirs();
        String name = displayName == null || displayName.isEmpty() ? "無題" : displayName.replace('/', '_');
        File f = unique(dir, name);
        try {
            boolean ok = Document.MIME_TYPE_DIR.equals(mimeType) ? f.mkdir() : f.createNewFile();
            if (!ok) throw new FileNotFoundException("作れません: " + f);
        } catch (java.io.IOException e) { throw new FileNotFoundException("作れません: " + f + ": " + e); }
        Sys.log("ファイルを作りました（保存先）: " + f);
        return idFor(f);
    }
    @Override public ParcelFileDescriptor openDocument(String docId, String mode, CancellationSignal signal) throws FileNotFoundException {
        File f = fileFor(docId);
        return ParcelFileDescriptor.open(f, ParcelFileDescriptor.parseMode(mode));
    }
    @Override public void deleteDocument(String docId) throws FileNotFoundException {
        File f = fileFor(docId);
        if (!delete(f)) throw new FileNotFoundException("消せません: " + f);
    }
    static boolean delete(File f) {
        File[] l = f.listFiles();
        if (l != null) for (File c : l) delete(c);
        return f.delete();
    }
    @Override public String renameDocument(String docId, String displayName) throws FileNotFoundException {
        File f = fileFor(docId);
        File t = unique(f.getParentFile(), displayName.replace('/', '_'));
        if (!f.renameTo(t)) throw new FileNotFoundException("名前を変えられません: " + f);
        return idFor(t);
    }
    @Override public String getDocumentType(String docId) throws FileNotFoundException { return mimeOf(fileFor(docId)); }
}
