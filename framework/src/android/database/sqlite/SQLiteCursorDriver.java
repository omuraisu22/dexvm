package android.database.sqlite;
public interface SQLiteCursorDriver {
    android.database.Cursor query(SQLiteDatabase.CursorFactory f, String[] bindArgs);
    void cursorDeactivated();
    void cursorRequeried(android.database.Cursor c);
    void cursorClosed();
    void setBindArguments(String[] bindArgs);
}
