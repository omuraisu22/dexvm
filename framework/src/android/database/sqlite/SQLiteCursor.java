package android.database.sqlite;

import android.database.AbstractCursor;
import java.util.ArrayList;

/** 問い合わせの結果。作ったときに全部の行を読んでおく（DexVM はスレッドが 1 本なので、そのほうが簡単で安全） */
public class SQLiteCursor extends AbstractCursor {
    private final SQLiteCursorDriver driver;
    private final SQLiteQuery query;
    private final String editTable;
    private String[] cols;
    private ArrayList<Object[]> rows;

    public SQLiteCursor(SQLiteCursorDriver driver, String editTable, SQLiteQuery query) {
        this.driver = driver; this.editTable = editTable; this.query = query;
        fill();
    }
    @Deprecated public SQLiteCursor(SQLiteDatabase db, SQLiteCursorDriver driver, String editTable, SQLiteQuery query) { this(driver, editTable, query); }

    private void fill() {
        rows = new ArrayList<>();
        long st = query.compile();
        if (st == 0) { cols = new String[0]; return; }
        try {
            int n = dexvm.Sql.columnCount(st);
            cols = new String[n];
            for (int i = 0; i < n; i++) cols[i] = dexvm.Sql.columnName(st, i);
            long db = query.db.handle();
            while (dexvm.Sql.step(db, st) == 100) {
                Object[] r = new Object[n];
                for (int i = 0; i < n; i++) {
                    switch (dexvm.Sql.columnType(st, i)) {
                        case 1: r[i] = dexvm.Sql.columnLong(st, i); break;
                        case 2: r[i] = dexvm.Sql.columnDouble(st, i); break;
                        case 3: r[i] = dexvm.Sql.columnText(st, i); break;
                        case 4: r[i] = dexvm.Sql.columnBlob(st, i); break;
                        default: r[i] = null;
                    }
                }
                rows.add(r);
            }
        } finally { dexvm.Sql.finalize(st); }
    }
    public SQLiteDatabase getDatabase() { return query.getDatabase(); }
    public int getCount() { return rows.size(); }
    public String[] getColumnNames() { return cols; }
    public int getColumnIndex(String n) {
        for (int i = 0; i < cols.length; i++) if (cols[i].equalsIgnoreCase(n)) return i;
        return super.getColumnIndex(n);
    }
    private Object v(int i) {
        if (mPos < 0 || mPos >= rows.size()) throw new android.database.CursorIndexOutOfBoundsException("Index " + mPos + " requested, with a size of " + rows.size());
        return rows.get(mPos)[i];
    }
    public String getString(int i) { Object o = v(i); return o == null ? null : o instanceof byte[] ? new String((byte[]) o) : o instanceof Double ? numStr((Double) o) : o.toString(); }
    private static String numStr(double d) { return d == Math.rint(d) && Math.abs(d) < 1e15 ? Double.toString(d) : Double.toString(d); }
    public long getLong(int i) {
        Object o = v(i);
        if (o == null) return 0;
        if (o instanceof Number) return ((Number) o).longValue();
        if (o instanceof String) { try { return Long.parseLong(((String) o).trim()); } catch (NumberFormatException e) { try { return (long) Double.parseDouble(((String) o).trim()); } catch (NumberFormatException e2) { return 0; } } }
        return 0;
    }
    public double getDouble(int i) {
        Object o = v(i);
        if (o == null) return 0;
        if (o instanceof Number) return ((Number) o).doubleValue();
        if (o instanceof String) { try { return Double.parseDouble(((String) o).trim()); } catch (NumberFormatException e) { return 0; } }
        return 0;
    }
    public int getInt(int i) { return (int) getLong(i); }
    public short getShort(int i) { return (short) getLong(i); }
    public float getFloat(int i) { return (float) getDouble(i); }
    public boolean isNull(int i) { return v(i) == null; }
    public byte[] getBlob(int i) { Object o = v(i); return o == null ? null : o instanceof byte[] ? (byte[]) o : o.toString().getBytes(); }
    public int getType(int i) {
        Object o = v(i);
        if (o == null) return FIELD_TYPE_NULL;
        if (o instanceof Long) return FIELD_TYPE_INTEGER;
        if (o instanceof Double) return FIELD_TYPE_FLOAT;
        if (o instanceof byte[]) return FIELD_TYPE_BLOB;
        return FIELD_TYPE_STRING;
    }
    public boolean requery() { if (isClosed()) return false; fill(); mPos = -1; return true; }
    public void close() { super.close(); driver.cursorClosed(); }
    public void setSelectionArguments(String[] a) { driver.setBindArguments(a); }
    public void setWindow(Object w) {}
    public void setFillWindowForwardOnly(boolean b) {}
}
