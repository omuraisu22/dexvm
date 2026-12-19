package android.database.sqlite;
public final class SQLiteQuery extends SQLiteProgram {
    SQLiteQuery(SQLiteDatabase db, String sql, android.os.CancellationSignal c) { super(db, sql, null); }
    public String toString() { return "SQLiteQuery: " + getSql(); }
}
