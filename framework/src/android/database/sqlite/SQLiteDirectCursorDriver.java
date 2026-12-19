package android.database.sqlite;

import android.database.Cursor;

public final class SQLiteDirectCursorDriver implements SQLiteCursorDriver {
    private final SQLiteDatabase db; private final String editTable, sql;
    private final android.os.CancellationSignal cancel;
    private SQLiteQuery query;
    public SQLiteDirectCursorDriver(SQLiteDatabase db, String sql, String editTable, android.os.CancellationSignal c) {
        this.db = db; this.editTable = editTable; this.sql = sql; this.cancel = c;
    }
    public Cursor query(SQLiteDatabase.CursorFactory f, String[] args) {
        SQLiteQuery q = new SQLiteQuery(db, sql, cancel);
        q.bindAllArgsAsStrings(args);
        query = q;
        return f == null ? new SQLiteCursor(this, editTable, q) : f.newCursor(db, this, editTable, q);
    }
    public void cursorClosed() {}
    public void setBindArguments(String[] args) { if (query != null) query.bindAllArgsAsStrings(args); }
    public void cursorDeactivated() {}
    public void cursorRequeried(Cursor c) {}
    public String toString() { return "SQLiteDirectCursorDriver: " + sql; }
}
