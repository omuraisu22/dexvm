package android.database.sqlite;

/** SQL の文と、入れる値（bind）。実行は SQLiteStatement・SQLiteCursor で */
public abstract class SQLiteProgram extends SQLiteClosable {
    final SQLiteDatabase db;
    final String sql;
    Object[] args;
    SQLiteProgram(SQLiteDatabase db, String sql, Object[] bindArgs) {
        this.db = db; this.sql = sql.trim();
        int n = countParams(this.sql);
        args = new Object[Math.max(n, bindArgs == null ? 0 : bindArgs.length)];
        if (bindArgs != null) System.arraycopy(bindArgs, 0, args, 0, bindArgs.length);
    }
    private static int countParams(String s) {
        int n = 0; boolean q = false; char qc = 0;
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (q) { if (c == qc) q = false; continue; }
            if (c == '\'' || c == '"') { q = true; qc = c; }
            else if (c == '?') n++;
        }
        return n;
    }
    public final SQLiteDatabase getDatabase() { return db; }
    final String getSql() { return sql; }
    final Object[] getBindArgs() { return args; }
    public final int getUniqueId() { return -1; }
    private void put(int i, Object v) {
        if (i < 1) throw new IllegalArgumentException("Cannot bind argument at index " + i + " because the index is out of range.");
        if (i > args.length) { Object[] a = new Object[i]; System.arraycopy(args, 0, a, 0, args.length); args = a; }
        args[i - 1] = v;
    }
    public void bindNull(int i) { put(i, null); }
    public void bindLong(int i, long v) { put(i, v); }
    public void bindDouble(int i, double v) { put(i, v); }
    public void bindString(int i, String v) {
        if (v == null) throw new IllegalArgumentException("the bind value at index " + i + " is null");
        put(i, v);
    }
    public void bindBlob(int i, byte[] v) {
        if (v == null) throw new IllegalArgumentException("the bind value at index " + i + " is null");
        put(i, v);
    }
    public void clearBindings() { java.util.Arrays.fill(args, null); }
    public void bindAllArgsAsStrings(String[] a) {
        if (a == null) return;
        for (int i = a.length; i != 0; i--) bindString(i, a[i - 1]);
    }
    protected void onAllReferencesReleased() { clearBindings(); }
    /** 文を作って値を入れる（使い終わったら Sql.finalize） */
    long compile() {
        long st = dexvm.Sql.prepare(db.handle(), sql);
        if (st != 0) dexvm.Sql.bindAll(st, args);
        return st;
    }
}
