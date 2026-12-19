package android.database;

import android.content.ContentValues;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteProgram;
import android.database.sqlite.SQLiteStatement;
import android.text.TextUtils;

/** AOSP の DatabaseUtils と同じ動き（よく使うもの） */
public class DatabaseUtils {
    public static final int STATEMENT_SELECT = 1;
    public static final int STATEMENT_UPDATE = 2;
    public static final int STATEMENT_ATTACH = 3;
    public static final int STATEMENT_BEGIN = 4;
    public static final int STATEMENT_COMMIT = 5;
    public static final int STATEMENT_ABORT = 6;
    public static final int STATEMENT_PRAGMA = 7;
    public static final int STATEMENT_DDL = 8;
    public static final int STATEMENT_UNPREPARED = 9;
    public static final int STATEMENT_OTHER = 99;

    public DatabaseUtils() {}

    public static void bindObjectToProgram(SQLiteProgram prog, int index, Object value) {
        if (value == null) prog.bindNull(index);
        else if (value instanceof Double || value instanceof Float) prog.bindDouble(index, ((Number) value).doubleValue());
        else if (value instanceof Number) prog.bindLong(index, ((Number) value).longValue());
        else if (value instanceof Boolean) prog.bindLong(index, ((Boolean) value) ? 1 : 0);
        else if (value instanceof byte[]) prog.bindBlob(index, (byte[]) value);
        else prog.bindString(index, value.toString());
    }

    public static int getTypeOfObject(Object obj) {
        if (obj == null) return Cursor.FIELD_TYPE_NULL;
        if (obj instanceof byte[]) return Cursor.FIELD_TYPE_BLOB;
        if (obj instanceof Float || obj instanceof Double) return Cursor.FIELD_TYPE_FLOAT;
        if (obj instanceof Long || obj instanceof Integer || obj instanceof Short || obj instanceof Byte) return Cursor.FIELD_TYPE_INTEGER;
        return Cursor.FIELD_TYPE_STRING;
    }

    public static void appendEscapedSQLString(StringBuilder sb, String sqlString) {
        sb.append('\'');
        int length = sqlString.length();
        for (int i = 0; i < length; i++) {
            char c = sqlString.charAt(i);
            if (c == '\'') sb.append('\'');
            sb.append(c);
        }
        sb.append('\'');
    }

    public static String sqlEscapeString(String value) {
        StringBuilder sb = new StringBuilder();
        appendEscapedSQLString(sb, value);
        return sb.toString();
    }

    public static final void appendValueToSql(StringBuilder sql, Object value) {
        if (value == null) sql.append("NULL");
        else if (value instanceof Boolean) sql.append(((Boolean) value) ? '1' : '0');
        else appendEscapedSQLString(sql, value.toString());
    }

    public static String concatenateWhere(String a, String b) {
        if (TextUtils.isEmpty(a)) return b;
        if (TextUtils.isEmpty(b)) return a;
        return "(" + a + ") AND (" + b + ")";
    }

    public static String[] appendSelectionArgs(String[] originalValues, String[] newValues) {
        if (originalValues == null || originalValues.length == 0) return newValues;
        String[] result = new String[originalValues.length + newValues.length];
        System.arraycopy(originalValues, 0, result, 0, originalValues.length);
        System.arraycopy(newValues, 0, result, originalValues.length, newValues.length);
        return result;
    }

    public static long queryNumEntries(SQLiteDatabase db, String table) {
        return queryNumEntries(db, table, null, null);
    }

    public static long queryNumEntries(SQLiteDatabase db, String table, String selection) {
        return queryNumEntries(db, table, selection, null);
    }

    public static long queryNumEntries(SQLiteDatabase db, String table, String selection, String[] selectionArgs) {
        String s = (!TextUtils.isEmpty(selection)) ? " where " + selection : "";
        return longForQuery(db, "select count(*) from " + table + s, selectionArgs);
    }

    public static boolean queryIsEmpty(SQLiteDatabase db, String table) {
        long isEmpty = longForQuery(db, "select exists(select 1 from " + table + ")", null);
        return isEmpty == 0;
    }

    public static long longForQuery(SQLiteDatabase db, String query, String[] selectionArgs) {
        SQLiteStatement prog = db.compileStatement(query);
        try {
            return longForQuery(prog, selectionArgs);
        } finally {
            prog.close();
        }
    }

    public static long longForQuery(SQLiteStatement prog, String[] selectionArgs) {
        prog.bindAllArgsAsStrings(selectionArgs);
        return prog.simpleQueryForLong();
    }

    public static String stringForQuery(SQLiteDatabase db, String query, String[] selectionArgs) {
        SQLiteStatement prog = db.compileStatement(query);
        try {
            return stringForQuery(prog, selectionArgs);
        } finally {
            prog.close();
        }
    }

    public static String stringForQuery(SQLiteStatement prog, String[] selectionArgs) {
        prog.bindAllArgsAsStrings(selectionArgs);
        return prog.simpleQueryForString();
    }

    public static void cursorStringToContentValues(Cursor cursor, String field, ContentValues values) {
        values.put(field, cursor.getString(cursor.getColumnIndexOrThrow(field)));
    }

    public static void cursorLongToContentValues(Cursor cursor, String field, ContentValues values) {
        int colIndex = cursor.getColumnIndexOrThrow(field);
        if (!cursor.isNull(colIndex)) values.put(field, Long.valueOf(cursor.getLong(colIndex)));
        else values.put(field, (Long) null);
    }

    public static void cursorRowToContentValues(Cursor cursor, ContentValues values) {
        String[] columns = cursor.getColumnNames();
        int length = columns.length;
        for (int i = 0; i < length; i++) {
            if (cursor.getType(i) == Cursor.FIELD_TYPE_BLOB) values.put(columns[i], cursor.getBlob(i));
            else values.put(columns[i], cursor.getString(i));
        }
    }

    public static int getSqlStatementType(String sql) {
        sql = sql.trim();
        if (sql.length() < 3) return STATEMENT_OTHER;
        String prefixSql = sql.substring(0, 3).toUpperCase(java.util.Locale.ROOT);
        if (prefixSql.equals("SEL")) return STATEMENT_SELECT;
        if (prefixSql.equals("INS") || prefixSql.equals("UPD") || prefixSql.equals("REP") || prefixSql.equals("DEL")) return STATEMENT_UPDATE;
        if (prefixSql.equals("ATT")) return STATEMENT_ATTACH;
        if (prefixSql.equals("COM")) return STATEMENT_COMMIT;
        if (prefixSql.equals("END")) return STATEMENT_COMMIT;
        if (prefixSql.equals("ROL")) return STATEMENT_ABORT;
        if (prefixSql.equals("BEG")) return STATEMENT_BEGIN;
        if (prefixSql.equals("PRA")) return STATEMENT_PRAGMA;
        if (prefixSql.equals("CRE") || prefixSql.equals("DRO") || prefixSql.equals("ALT")) return STATEMENT_DDL;
        if (prefixSql.equals("ANA") || prefixSql.equals("DET")) return STATEMENT_UNPREPARED;
        return STATEMENT_OTHER;
    }

    public static void dumpCursor(Cursor cursor) {
        if (cursor == null) return;
        StringBuilder sb = new StringBuilder();
        dumpCursor(cursor, sb);
        System.out.print(sb);
    }

    public static void dumpCursor(Cursor cursor, StringBuilder sb) {
        sb.append(">>>>> Dumping cursor ").append(cursor).append('\n');
        if (cursor != null) {
            int startPos = cursor.getPosition();
            cursor.moveToPosition(-1);
            while (cursor.moveToNext()) dumpCurrentRow(cursor, sb);
            cursor.moveToPosition(startPos);
        }
        sb.append("<<<<<\n");
    }

    public static String dumpCursorToString(Cursor cursor) {
        StringBuilder sb = new StringBuilder();
        dumpCursor(cursor, sb);
        return sb.toString();
    }

    public static void dumpCurrentRow(Cursor cursor, StringBuilder sb) {
        String[] cols = cursor.getColumnNames();
        sb.append(cursor.getPosition()).append(" {\n");
        for (int i = 0; i < cols.length; i++) {
            String value;
            try {
                value = cursor.getString(i);
            } catch (SQLiteExceptionHolder e) {
                value = "<unprintable>";
            } catch (RuntimeException e) {
                value = "<unprintable>";
            }
            sb.append("   ").append(cols[i]).append('=').append(value).append('\n');
        }
        sb.append("}\n");
    }

    private static final class SQLiteExceptionHolder extends RuntimeException {}
}
