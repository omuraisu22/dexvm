package android.database.sqlite;

public final class SQLiteStatement extends SQLiteProgram {
    SQLiteStatement(SQLiteDatabase db, String sql, Object[] args) { super(db, sql, args); }
    private int run() {
        long st = compile();
        if (st == 0) return 0;
        try {
            int rc;
            while ((rc = dexvm.Sql.step(db.handle(), st)) == 100) {}
            return dexvm.Sql.changes(db.handle());
        } finally { dexvm.Sql.finalize(st); }
    }
    public void execute() { run(); }
    public int executeUpdateDelete() { return run(); }
    public long executeInsert() {
        int n = run();
        return n > 0 ? dexvm.Sql.lastInsertRowid(db.handle()) : -1;
    }
    private long firstRow(boolean asLong, String[] outS) {
        long st = compile();
        if (st == 0) throw new SQLiteDoneException();
        try {
            if (dexvm.Sql.step(db.handle(), st) != 100) throw new SQLiteDoneException();
            if (asLong) return dexvm.Sql.columnLong(st, 0);
            outS[0] = dexvm.Sql.columnText(st, 0);
            return 0;
        } finally { dexvm.Sql.finalize(st); }
    }
    public long simpleQueryForLong() { return firstRow(true, null); }
    public String simpleQueryForString() { String[] o = new String[1]; firstRow(false, o); return o[0]; }
    public android.os.ParcelFileDescriptor simpleQueryForBlobFileDescriptor() { return null; }
    public String toString() { return "SQLiteProgram: " + getSql(); }
}
