package android.database.sqlite;

import android.content.Context;
import android.database.DatabaseErrorHandler;

/** DexVM 版。本物と同じ流れ（onConfigure → onCreate/onUpgrade/onDowngrade → onOpen） */
public abstract class SQLiteOpenHelper implements AutoCloseable {
    private final Context ctx;
    private final String name;
    private final int version, minVersion;
    private SQLiteDatabase.OpenParams.Builder params;
    private SQLiteDatabase db;
    private boolean initializing;

    public SQLiteOpenHelper(Context c, String name, SQLiteDatabase.CursorFactory f, int version) { this(c, name, f, version, null); }
    public SQLiteOpenHelper(Context c, String name, SQLiteDatabase.CursorFactory f, int version, DatabaseErrorHandler e) { this(c, name, f, version, 0, e); }
    public SQLiteOpenHelper(Context c, String name, int version, SQLiteDatabase.OpenParams p) { this(c, name, version, 0, new SQLiteDatabase.OpenParams.Builder(p)); }
    public SQLiteOpenHelper(Context c, String name, SQLiteDatabase.CursorFactory f, int version, int minVersion, DatabaseErrorHandler e) {
        this(c, name, version, minVersion, new SQLiteDatabase.OpenParams.Builder().setCursorFactory(f).setErrorHandler(e));
    }
    private SQLiteOpenHelper(Context c, String name, int version, int minVersion, SQLiteDatabase.OpenParams.Builder p) {
        if (version < 1) throw new IllegalArgumentException("Version must be >= 1, was " + version);
        ctx = c; this.name = name; this.version = version; this.minVersion = Math.max(0, minVersion); params = p;
        params.addOpenFlags(SQLiteDatabase.CREATE_IF_NECESSARY);
    }
    public String getDatabaseName() { return name; }
    public void setWriteAheadLoggingEnabled(boolean b) {
        synchronized (this) { params.setWriteAheadLoggingEnabled(b); if (db != null && db.isOpen()) { if (b) db.enableWriteAheadLogging(); else db.disableWriteAheadLogging(); } }
    }
    public void setLookasideConfig(int size, int count) { params.setLookasideConfig(size, count); }
    public void setOpenParams(SQLiteDatabase.OpenParams p) { params = new SQLiteDatabase.OpenParams.Builder(p); params.addOpenFlags(SQLiteDatabase.CREATE_IF_NECESSARY); }
    public void setIdleConnectionTimeout(long t) {}
    public SQLiteDatabase getWritableDatabase() { synchronized (this) { return get(true); } }
    public SQLiteDatabase getReadableDatabase() { synchronized (this) { return get(false); } }

    private SQLiteDatabase get(boolean writable) {
        if (db != null && db.isOpen()) return db;
        if (initializing) throw new IllegalStateException("getDatabase called recursively");
        initializing = true;
        SQLiteDatabase d = null;
        try {
            if (name == null) d = SQLiteDatabase.createInMemory(params.build());
            else {
                String path = name.startsWith("/") ? name : ctx.getDatabasePath(name).getPath();
                d = SQLiteDatabase.openDatabase(new java.io.File(path), params.build());
            }
            onConfigure(d);
            int v = d.getVersion();
            if (v != version) {
                if (v > 0 && v < minVersion) {
                    java.io.File f = new java.io.File(d.getPath());
                    onBeforeDelete(d); d.close();
                    SQLiteDatabase.deleteDatabase(f);
                    initializing = false;
                    return get(writable);
                }
                d.beginTransaction();
                try {
                    if (v == 0) onCreate(d);
                    else if (v > version) onDowngrade(d, v, version);
                    else onUpgrade(d, v, version);
                    d.setVersion(version);
                    d.setTransactionSuccessful();
                } finally { d.endTransaction(); }
            }
            onOpen(d);
            db = d;
            return d;
        } finally {
            initializing = false;
            if (d != null && d != db) d.close();
        }
    }
    public synchronized void close() {
        if (initializing) throw new IllegalStateException("Closed during initialization");
        if (db != null && db.isOpen()) { db.close(); db = null; }
    }
    public void onConfigure(SQLiteDatabase db) {}
    public void onBeforeDelete(SQLiteDatabase db) {}
    public abstract void onCreate(SQLiteDatabase db);
    public abstract void onUpgrade(SQLiteDatabase db, int oldV, int newV);
    public void onDowngrade(SQLiteDatabase db, int oldV, int newV) {
        throw new SQLiteException("Can't downgrade database from version " + oldV + " to " + newV);
    }
    public void onOpen(SQLiteDatabase db) {}
}
