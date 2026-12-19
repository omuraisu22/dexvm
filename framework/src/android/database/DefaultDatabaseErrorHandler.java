package android.database;
public final class DefaultDatabaseErrorHandler implements DatabaseErrorHandler {
    public DefaultDatabaseErrorHandler() {}
    public void onCorruption(android.database.sqlite.SQLiteDatabase db) { android.util.Log.e("DexVM", "データベースが壊れています: " + db.getPath()); }
}
