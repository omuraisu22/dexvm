package android.database.sqlite;

import android.content.ContentValues;
import android.database.Cursor;
import android.database.DatabaseErrorHandler;
import android.os.CancellationSignal;
import java.io.File;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * DexVM 版。中身は本物の SQLite（dexvm.Sql）。ファイルはメモリだけ（アプリを閉じると消える）。
 * スレッドは 1 本なので、つなぎ（connection）も 1 本だけ
 */
public final class SQLiteDatabase extends SQLiteClosable {
    public static final int CONFLICT_NONE = 0, CONFLICT_ROLLBACK = 1, CONFLICT_ABORT = 2, CONFLICT_FAIL = 3, CONFLICT_IGNORE = 4, CONFLICT_REPLACE = 5;
    public static final int SQLITE_MAX_LIKE_PATTERN_LENGTH = 50000;
    public static final int OPEN_READWRITE = 0, OPEN_READONLY = 1, NO_LOCALIZED_COLLATORS = 0x10, CREATE_IF_NECESSARY = 0x10000000,
        ENABLE_WRITE_AHEAD_LOGGING = 0x20000000, ENABLE_LEGACY_COMPATIBILITY_WAL = 0x80000000;
    public static final int MAX_SQL_CACHE_SIZE = 100;
    public static final String JOURNAL_MODE_WAL = "WAL", JOURNAL_MODE_PERSIST = "PERSIST", JOURNAL_MODE_TRUNCATE = "TRUNCATE",
        JOURNAL_MODE_MEMORY = "MEMORY", JOURNAL_MODE_DELETE = "DELETE", JOURNAL_MODE_OFF = "OFF";
    public static final String SYNC_MODE_EXTRA = "EXTRA", SYNC_MODE_FULL = "FULL", SYNC_MODE_NORMAL = "NORMAL", SYNC_MODE_OFF = "OFF";
    private static final String[] CONFLICT = { "", " OR ROLLBACK ", " OR ABORT ", " OR FAIL ", " OR IGNORE ", " OR REPLACE " };

    private long h;
    private final String path;
    private final int flags;
    private final CursorFactory factory;
    private boolean wal;
    /** 入れ子の取引（transaction）: 段ごとの「成功」の印と知らせ先 */
    private final ArrayList<boolean[]> txOk = new ArrayList<>();
    private final ArrayList<SQLiteTransactionListener> txListeners = new ArrayList<>();
    private boolean txFailed;

    private SQLiteDatabase(String path, int flags, CursorFactory f) {
        this.path = path; this.flags = flags; this.factory = f;
    }
    long handle() {
        if (h == 0) throw new IllegalStateException("attempt to re-open an already-closed object: SQLiteDatabase: " + path);
        return h;
    }
    private void open() {
        String p = path == null || path.equals(":memory:") ? ":memory:" : path;
        int f = (flags & OPEN_READONLY) != 0 ? 1 : 2 | ((flags & CREATE_IF_NECESSARY) != 0 ? 4 : 0);
        if (!p.equals(":memory:")) { File d = new File(p).getParentFile(); if (d != null) d.mkdirs(); }
        h = dexvm.Sql.open(p, f | 0x40 /* SQLITE_OPEN_URI */);
    }

    public interface CursorFactory {
        Cursor newCursor(SQLiteDatabase db, SQLiteCursorDriver driver, String editTable, SQLiteQuery query);
    }
    public interface CustomFunction { void callback(String[] args); }

    // MARK: 開く・閉じる
    public static SQLiteDatabase openDatabase(String path, CursorFactory f, int flags) { return openDatabase(path, f, flags, null); }
    public static SQLiteDatabase openDatabase(String path, CursorFactory f, int flags, DatabaseErrorHandler e) {
        SQLiteDatabase db = new SQLiteDatabase(path, flags, f);
        db.open();
        if ((flags & ENABLE_WRITE_AHEAD_LOGGING) != 0) db.wal = true;
        return db;
    }
    public static SQLiteDatabase openDatabase(File path, OpenParams p) {
        return openDatabase(path.getPath(), p.factory, p.flags, p.errorHandler);
    }
    public static SQLiteDatabase openOrCreateDatabase(File f, CursorFactory c) { return openOrCreateDatabase(f.getPath(), c); }
    public static SQLiteDatabase openOrCreateDatabase(String p, CursorFactory c) { return openDatabase(p, c, CREATE_IF_NECESSARY, null); }
    public static SQLiteDatabase openOrCreateDatabase(String p, CursorFactory c, DatabaseErrorHandler e) { return openDatabase(p, c, CREATE_IF_NECESSARY, e); }
    public static SQLiteDatabase create(CursorFactory c) { return openDatabase(":memory:", c, CREATE_IF_NECESSARY); }
    public static SQLiteDatabase createInMemory(OpenParams p) { return openDatabase(":memory:", p.factory, CREATE_IF_NECESSARY | p.flags, p.errorHandler); }
    public static boolean deleteDatabase(File f) {
        boolean ok = f.delete();
        new File(f.getPath() + "-journal").delete();
        new File(f.getPath() + "-shm").delete();
        new File(f.getPath() + "-wal").delete();
        return ok;
    }
    public static int releaseMemory() { return 0; }
    protected void onAllReferencesReleased() { if (h != 0) { dexvm.Sql.close(h); h = 0; } }
    public boolean isOpen() { return h != 0; }
    public boolean isReadOnly() { return (flags & OPEN_READONLY) != 0; }
    public boolean isInMemoryDatabase() { return path == null || path.equals(":memory:"); }
    public final String getPath() { return path; }
    public void reopenReadWrite() {}
    public boolean needUpgrade(int v) { return v > getVersion(); }
    public String toString() { return "SQLiteDatabase: " + path; }

    // MARK: 取引（transaction）
    public void beginTransaction() { begin(null, true); }
    public void beginTransactionNonExclusive() { begin(null, false); }
    public void beginTransactionReadOnly() { begin(null, false); }
    public void beginTransactionWithListener(SQLiteTransactionListener l) { begin(l, true); }
    public void beginTransactionWithListenerNonExclusive(SQLiteTransactionListener l) { begin(l, false); }
    public void beginTransactionWithListenerReadOnly(SQLiteTransactionListener l) { begin(l, false); }
    private void begin(SQLiteTransactionListener l, boolean exclusive) {
        if (txOk.isEmpty()) { txFailed = false; exec(exclusive ? "BEGIN EXCLUSIVE;" : "BEGIN IMMEDIATE;", null); }
        txOk.add(new boolean[1]);
        txListeners.add(l);
        if (l != null) {
            try { l.onBegin(); } catch (RuntimeException e) { endTransaction(); throw e; }
        }
    }
    public void setTransactionSuccessful() {
        if (txOk.isEmpty()) throw new IllegalStateException("Cannot perform this operation because there is no current transaction.");
        boolean[] t = txOk.get(txOk.size() - 1);
        if (t[0]) throw new IllegalStateException("Cannot perform this operation because the transaction has already been marked successful.");
        t[0] = true;
    }
    public void endTransaction() {
        if (txOk.isEmpty()) throw new IllegalStateException("Cannot perform this operation because there is no current transaction.");
        boolean ok = txOk.remove(txOk.size() - 1)[0];
        SQLiteTransactionListener l = txListeners.remove(txListeners.size() - 1);
        RuntimeException err = null;
        if (l != null) {
            try { if (ok && !txFailed) l.onCommit(); else l.onRollback(); } catch (RuntimeException e) { err = e; ok = false; }
        }
        if (!ok) txFailed = true;
        if (txOk.isEmpty()) {
            if (txFailed) exec("ROLLBACK;", null); else exec("COMMIT;", null);
            txFailed = false;
        }
        if (err != null) throw err;
    }
    public boolean inTransaction() { return !txOk.isEmpty(); }
    public boolean isDbLockedByCurrentThread() { return h != 0; }
    @Deprecated public boolean isDbLockedByOtherThreads() { return false; }
    @Deprecated public boolean yieldIfContended() { return false; }
    public boolean yieldIfContendedSafely() { return false; }
    public boolean yieldIfContendedSafely(long ms) { return false; }

    // MARK: 設定
    public int getVersion() { return (int) longForQuery("PRAGMA user_version;", null); }
    public void setVersion(int v) { execSQL("PRAGMA user_version = " + v); }
    public long getMaximumSize() { return longForQuery("PRAGMA max_page_count;", null) * getPageSize(); }
    public long setMaximumSize(long n) {
        long ps = getPageSize(), pages = n / ps; if (n % ps != 0) pages++;
        return longForQuery("PRAGMA max_page_count = " + pages, null) * ps;
    }
    public long getPageSize() { return longForQuery("PRAGMA page_size;", null); }
    public void setPageSize(long n) { execSQL("PRAGMA page_size = " + n); }
    public void setLocale(Locale l) {}
    public void setMaxSqlCacheSize(int n) {}
    public void setForeignKeyConstraintsEnabled(boolean b) { execSQL("PRAGMA foreign_keys = " + (b ? 1 : 0)); }
    public boolean enableWriteAheadLogging() { wal = true; return true; }
    public void disableWriteAheadLogging() { wal = false; }
    public boolean isWriteAheadLoggingEnabled() { return wal; }
    public void setLockingEnabled(boolean b) {}
    public void setCustomScalarFunction(String n, java.util.function.UnaryOperator<String> f) {}
    public void setCustomAggregateFunction(String n, java.util.function.BinaryOperator<String> f) {}
    public void execPerConnectionSQL(String sql, Object[] args) { execSQL(sql, args == null ? new Object[0] : args); }
    public Map<String, String> getSyncedTables() { return new java.util.HashMap<>(); }
    public List<android.util.Pair<String, String>> getAttachedDbs() {
        List<android.util.Pair<String, String>> r = new ArrayList<>();
        Cursor c = rawQuery("PRAGMA database_list;", null);
        try { while (c.moveToNext()) r.add(new android.util.Pair<>(c.getString(1), c.getString(2))); } finally { c.close(); }
        return r;
    }
    public boolean isDatabaseIntegrityOk() {
        String s = stringForQuery("PRAGMA integrity_check;");
        return "ok".equalsIgnoreCase(s);
    }

    // MARK: 実行
    private void exec(String sql, Object[] args) {
        long st = dexvm.Sql.prepare(handle(), sql);
        if (st == 0) return;
        try {
            dexvm.Sql.bindAll(st, args);
            while (dexvm.Sql.step(h, st) == 100) {}
        } finally { dexvm.Sql.finalize(st); }
    }
    private static boolean isTxSql(String sql) {
        String s = sql.trim().toUpperCase(Locale.ROOT);
        return s.startsWith("BEGIN") || s.startsWith("COMMIT") || s.startsWith("END") || s.startsWith("ROLLBACK");
    }
    public void execSQL(String sql) { execSQL(sql, null); }
    public void execSQL(String sql, Object[] args) {
        // 本物と同じく、WAL を頼む PRAGMA は（ファイルがメモリなので）何もしない
        String u = sql.trim().toUpperCase(Locale.ROOT);
        if (u.startsWith("PRAGMA") && u.contains("JOURNAL_MODE") && u.contains("WAL")) return;
        if (isTxSql(sql) && !txOk.isEmpty()) {
            if (u.startsWith("BEGIN")) { beginTransaction(); return; }
            if (u.startsWith("COMMIT") || u.startsWith("END")) { setTransactionSuccessful(); endTransaction(); return; }
            if (u.startsWith("ROLLBACK")) { endTransaction(); return; }
        }
        exec(sql, args);
    }
    public void validateSql(String sql, CancellationSignal c) {
        long st = dexvm.Sql.prepare(handle(), sql);
        if (st != 0) dexvm.Sql.finalize(st);
    }
    public SQLiteStatement compileStatement(String sql) { handle(); return new SQLiteStatement(this, sql, null); }
    private long longForQuery(String sql, String[] args) {
        SQLiteStatement s = compileStatement(sql);
        s.bindAllArgsAsStrings(args);
        return s.simpleQueryForLong();
    }
    private String stringForQuery(String sql) { return compileStatement(sql).simpleQueryForString(); }

    // MARK: 問い合わせ
    public Cursor rawQuery(String sql, String[] args) { return rawQueryWithFactory(null, sql, args, null, null); }
    public Cursor rawQuery(String sql, String[] args, CancellationSignal c) { return rawQueryWithFactory(null, sql, args, null, c); }
    public Cursor rawQueryWithFactory(CursorFactory f, String sql, String[] args, String editTable) { return rawQueryWithFactory(f, sql, args, editTable, null); }
    public Cursor rawQueryWithFactory(CursorFactory f, String sql, String[] args, String editTable, CancellationSignal c) {
        handle();
        SQLiteDirectCursorDriver d = new SQLiteDirectCursorDriver(this, sql, editTable, c);
        return d.query(f != null ? f : factory, args);
    }
    public Cursor query(boolean distinct, String table, String[] cols, String sel, String[] args, String group, String having, String order, String limit) {
        return queryWithFactory(null, distinct, table, cols, sel, args, group, having, order, limit, null);
    }
    public Cursor query(boolean distinct, String table, String[] cols, String sel, String[] args, String group, String having, String order, String limit, CancellationSignal c) {
        return queryWithFactory(null, distinct, table, cols, sel, args, group, having, order, limit, c);
    }
    public Cursor queryWithFactory(CursorFactory f, boolean distinct, String table, String[] cols, String sel, String[] args, String group, String having, String order, String limit) {
        return queryWithFactory(f, distinct, table, cols, sel, args, group, having, order, limit, null);
    }
    public Cursor queryWithFactory(CursorFactory f, boolean distinct, String table, String[] cols, String sel, String[] args, String group, String having, String order, String limit, CancellationSignal c) {
        String sql = SQLiteQueryBuilder.buildQueryString(distinct, table, cols, sel, group, having, order, limit);
        return rawQueryWithFactory(f, sql, args, table, c);
    }
    public Cursor query(String table, String[] cols, String sel, String[] args, String group, String having, String order) {
        return query(false, table, cols, sel, args, group, having, order, null);
    }
    public Cursor query(String table, String[] cols, String sel, String[] args, String group, String having, String order, String limit) {
        return query(false, table, cols, sel, args, group, having, order, limit);
    }

    // MARK: 書きこみ
    public long insert(String table, String nullHack, ContentValues v) {
        try { return insertWithOnConflict(table, nullHack, v, CONFLICT_NONE); } catch (android.database.SQLException e) { android.util.Log.e("SQLiteDatabase", "Error inserting " + v, e); return -1; }
    }
    public long insertOrThrow(String table, String nullHack, ContentValues v) { return insertWithOnConflict(table, nullHack, v, CONFLICT_NONE); }
    public long replace(String table, String nullHack, ContentValues v) {
        try { return insertWithOnConflict(table, nullHack, v, CONFLICT_REPLACE); } catch (android.database.SQLException e) { return -1; }
    }
    public long replaceOrThrow(String table, String nullHack, ContentValues v) { return insertWithOnConflict(table, nullHack, v, CONFLICT_REPLACE); }
    public long insertWithOnConflict(String table, String nullHack, ContentValues v, int conflict) {
        StringBuilder sql = new StringBuilder("INSERT").append(CONFLICT[conflict]).append(" INTO ").append(table).append('(');
        Object[] args = null;
        int n = v != null ? v.size() : 0;
        if (n > 0) {
            args = new Object[n];
            int i = 0;
            for (String k : v.keySet()) { sql.append(i > 0 ? "," : "").append(k); args[i++] = v.get(k); }
            sql.append(") VALUES (");
            for (i = 0; i < n; i++) sql.append(i > 0 ? ",?" : "?");
        } else {
            sql.append(nullHack).append(") VALUES (NULL");
        }
        sql.append(')');
        SQLiteStatement s = new SQLiteStatement(this, sql.toString(), args);
        return s.executeInsert();
    }
    public int update(String table, ContentValues v, String where, String[] whereArgs) { return updateWithOnConflict(table, v, where, whereArgs, CONFLICT_NONE); }
    public int updateWithOnConflict(String table, ContentValues v, String where, String[] whereArgs, int conflict) {
        if (v == null || v.size() == 0) throw new IllegalArgumentException("Empty values");
        StringBuilder sql = new StringBuilder("UPDATE").append(CONFLICT[conflict]).append(' ').append(table).append(" SET ");
        int n = v.size(), wn = whereArgs == null ? 0 : whereArgs.length;
        Object[] args = new Object[n + wn];
        int i = 0;
        for (String k : v.keySet()) { sql.append(i > 0 ? "," : "").append(k).append("=?"); args[i++] = v.get(k); }
        for (int k = 0; k < wn; k++) args[n + k] = whereArgs[k];
        if (where != null && !where.isEmpty()) sql.append(" WHERE ").append(where);
        return new SQLiteStatement(this, sql.toString(), args).executeUpdateDelete();
    }
    public int delete(String table, String where, String[] whereArgs) {
        String sql = "DELETE FROM " + table + (where != null && !where.isEmpty() ? " WHERE " + where : "");
        return new SQLiteStatement(this, sql, whereArgs).executeUpdateDelete();
    }

    public static final class OpenParams {
        final int flags; final CursorFactory factory; final DatabaseErrorHandler errorHandler;
        final int lookasideSlotSize, lookasideSlotCount; final long idleTimeout; final String journalMode, syncMode;
        OpenParams(Builder b) {
            flags = b.flags; factory = b.factory; errorHandler = b.errorHandler; lookasideSlotSize = b.lss; lookasideSlotCount = b.lsc;
            idleTimeout = b.idle; journalMode = b.journal; syncMode = b.sync;
        }
        public int getOpenFlags() { return flags; }
        public CursorFactory getCursorFactory() { return factory; }
        public DatabaseErrorHandler getErrorHandler() { return errorHandler; }
        public int getLookasideSlotSize() { return lookasideSlotSize; }
        public int getLookasideSlotCount() { return lookasideSlotCount; }
        public long getIdleConnectionTimeout() { return idleTimeout; }
        public String getJournalMode() { return journalMode; }
        public String getSynchronousMode() { return syncMode; }
        public static final class Builder {
            int flags, lss = -1, lsc = -1; long idle = -1; CursorFactory factory; DatabaseErrorHandler errorHandler; String journal, sync;
            public Builder() {}
            public Builder(OpenParams p) { flags = p.flags; factory = p.factory; errorHandler = p.errorHandler; lss = p.lookasideSlotSize; lsc = p.lookasideSlotCount; idle = p.idleTimeout; journal = p.journalMode; sync = p.syncMode; }
            public Builder setLookasideConfig(int size, int count) { lss = size; lsc = count; return this; }
            public boolean isWriteAheadLoggingEnabled() { return (flags & ENABLE_WRITE_AHEAD_LOGGING) != 0; }
            public Builder setOpenFlags(int f) { flags = f; return this; }
            public Builder addOpenFlags(int f) { flags |= f; return this; }
            public Builder removeOpenFlags(int f) { flags &= ~f; return this; }
            public void setWriteAheadLoggingEnabled(boolean b) { if (b) flags |= ENABLE_WRITE_AHEAD_LOGGING; else flags &= ~ENABLE_WRITE_AHEAD_LOGGING; }
            public Builder setCursorFactory(CursorFactory f) { factory = f; return this; }
            public Builder setErrorHandler(DatabaseErrorHandler e) { errorHandler = e; return this; }
            public Builder setIdleConnectionTimeout(long t) { idle = t; return this; }
            public Builder setJournalMode(String m) { journal = m; return this; }
            public Builder setSynchronousMode(String m) { sync = m; return this; }
            public OpenParams build() { return new OpenParams(this); }
        }
    }
}
