package android.database.sqlite;

import android.database.Cursor;

/** DexVM 版（よく使う所だけ） */
public class SQLiteQueryBuilder {
    private String tables = "";
    private boolean distinct;
    private StringBuilder where;
    private java.util.Map<String, String> projection;
    public SQLiteQueryBuilder() {}
    public void setDistinct(boolean d) { distinct = d; }
    public boolean isDistinct() { return distinct; }
    public String getTables() { return tables; }
    public void setTables(String t) { tables = t; }
    public void appendWhere(CharSequence s) { if (where == null) where = new StringBuilder(); where.append(s); }
    public void appendWhereEscapeString(String s) { if (where == null) where = new StringBuilder(); where.append('\'').append(s.replace("'", "''")).append('\''); }
    public void setProjectionMap(java.util.Map<String, String> m) { projection = m; }
    public java.util.Map<String, String> getProjectionMap() { return projection; }
    public void setStrict(boolean b) {}
    public void setCursorFactory(SQLiteDatabase.CursorFactory f) {}
    public static String buildQueryString(boolean distinct, String tables, String[] cols, String where, String group, String having, String order, String limit) {
        if ((group == null || group.isEmpty()) && having != null && !having.isEmpty()) throw new IllegalArgumentException("HAVING clauses are only permitted when using a groupBy clause");
        StringBuilder q = new StringBuilder(120).append("SELECT ");
        if (distinct) q.append("DISTINCT ");
        if (cols != null && cols.length != 0) { for (int i = 0; i < cols.length; i++) { if (i > 0) q.append(", "); q.append(cols[i]); } q.append(' '); }
        else q.append("* ");
        q.append("FROM ").append(tables);
        if (where != null && !where.isEmpty()) q.append(" WHERE ").append(where);
        if (group != null && !group.isEmpty()) q.append(" GROUP BY ").append(group);
        if (having != null && !having.isEmpty()) q.append(" HAVING ").append(having);
        if (order != null && !order.isEmpty()) q.append(" ORDER BY ").append(order);
        if (limit != null && !limit.isEmpty()) q.append(" LIMIT ").append(limit);
        return q.toString();
    }
    public static void appendColumns(StringBuilder s, String[] cols) { for (int i = 0; i < cols.length; i++) { if (i > 0) s.append(", "); s.append(cols[i]); } s.append(' '); }
    public String buildQuery(String[] cols, String sel, String group, String having, String order, String limit) {
        String w = where == null || where.length() == 0 ? sel : sel == null || sel.isEmpty() ? where.toString() : "(" + where + ") AND (" + sel + ")";
        return buildQueryString(distinct, tables, cols, w, group, having, order, limit);
    }
    public Cursor query(SQLiteDatabase db, String[] cols, String sel, String[] args, String group, String having, String order) { return query(db, cols, sel, args, group, having, order, null); }
    public Cursor query(SQLiteDatabase db, String[] cols, String sel, String[] args, String group, String having, String order, String limit) {
        return db.rawQuery(buildQuery(cols, sel, group, having, order, limit), args);
    }
    public Cursor query(SQLiteDatabase db, String[] cols, String sel, String[] args, String group, String having, String order, String limit, android.os.CancellationSignal c) {
        return db.rawQuery(buildQuery(cols, sel, group, having, order, limit), args, c);
    }
}
