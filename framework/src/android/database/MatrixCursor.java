package android.database;
import java.util.ArrayList;
public class MatrixCursor extends AbstractCursor {
    private final String[] cols;
    private final ArrayList<Object[]> rows = new ArrayList<>();
    public MatrixCursor(String[] cols) { this.cols = cols; }
    public MatrixCursor(String[] cols, int n) { this.cols = cols; }
    public void addRow(Object[] v) { rows.add(v.clone()); }
    public void addRow(Iterable<?> v) { ArrayList<Object> l = new ArrayList<>(); for (Object o : v) l.add(o); rows.add(l.toArray()); }
    public RowBuilder newRow() { Object[] r = new Object[cols.length]; rows.add(r); return new RowBuilder(r); }
    public class RowBuilder {
        private final Object[] r; private int i;
        RowBuilder(Object[] r) { this.r = r; }
        public RowBuilder add(Object v) { r[i++] = v; return this; }
        public RowBuilder add(String c, Object v) { for (int k = 0; k < cols.length; k++) if (cols[k].equals(c)) r[k] = v; return this; }
    }
    private Object get(int c) { checkPosition(); return rows.get(mPos)[c]; }
    public int getCount() { return rows.size(); }
    public String[] getColumnNames() { return cols; }
    public String getString(int c) { Object o = get(c); return o == null ? null : o.toString(); }
    public short getShort(int c) { Object o = get(c); return o instanceof Number ? ((Number) o).shortValue() : o == null ? 0 : Short.parseShort(o.toString()); }
    public int getInt(int c) { Object o = get(c); return o instanceof Number ? ((Number) o).intValue() : o == null ? 0 : Integer.parseInt(o.toString()); }
    public long getLong(int c) { Object o = get(c); return o instanceof Number ? ((Number) o).longValue() : o == null ? 0 : Long.parseLong(o.toString()); }
    public float getFloat(int c) { Object o = get(c); return o instanceof Number ? ((Number) o).floatValue() : o == null ? 0 : Float.parseFloat(o.toString()); }
    public double getDouble(int c) { Object o = get(c); return o instanceof Number ? ((Number) o).doubleValue() : o == null ? 0 : Double.parseDouble(o.toString()); }
    public byte[] getBlob(int c) { return (byte[]) get(c); }
    public boolean isNull(int c) { return get(c) == null; }
    public int getType(int c) { Object o = get(c); return o == null ? FIELD_TYPE_NULL : o instanceof byte[] ? FIELD_TYPE_BLOB : (o instanceof Float || o instanceof Double) ? FIELD_TYPE_FLOAT : o instanceof Number ? FIELD_TYPE_INTEGER : FIELD_TYPE_STRING; }
}
