package dexvm;

/** 本物の SQLite（Swift の SQLite.swift → C）への入口。番号（long）でデータベース・文を表す */
public final class Sql {
    private Sql() {}
    public static native long open(String path, int flags);
    public static native void close(long db);
    public static native long prepare(long db, String sql);
    public static native void finalize(long st);
    public static native void reset(long st);
    public static native int paramCount(long st);
    public static native void bindNull(long st, int i);
    public static native void bindLong(long st, int i, long v);
    public static native void bindDouble(long st, int i, double v);
    public static native void bindText(long st, int i, String v);
    public static native void bindBlob(long st, int i, byte[] v);
    public static native int step(long db, long st);
    public static native int columnCount(long st);
    public static native String columnName(long st, int i);
    public static native int columnType(long st, int i);
    public static native long columnLong(long st, int i);
    public static native double columnDouble(long st, int i);
    public static native String columnText(long st, int i);
    public static native byte[] columnBlob(long st, int i);
    public static native boolean readOnly(long st);
    public static native int changes(long db);
    public static native long lastInsertRowid(long db);
    public static native boolean inTransaction(long db);
    public static native String version();

    /** 引数を文に入れる（Android と同じ: 番号は 1 から） */
    public static void bindAll(long st, Object[] args) {
        if (args == null) return;
        for (int i = 0; i < args.length; i++) {
            Object o = args[i];
            int k = i + 1;
            if (o == null) bindNull(st, k);
            else if (o instanceof byte[]) bindBlob(st, k, (byte[]) o);
            else if (o instanceof Double || o instanceof Float) bindDouble(st, k, ((Number) o).doubleValue());
            else if (o instanceof Long || o instanceof Integer || o instanceof Short || o instanceof Byte) bindLong(st, k, ((Number) o).longValue());
            else if (o instanceof Boolean) bindLong(st, k, ((Boolean) o) ? 1 : 0);
            else bindText(st, k, o.toString());
        }
    }
}
