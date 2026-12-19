package android.database;
public abstract class AbstractCursor implements Cursor {
    protected int mPos = -1;
    protected boolean mClosed;
    private android.net.Uri uri;
    private android.os.Bundle extras = android.os.Bundle.EMPTY;
    private final DataSetObservable dso = new DataSetObservable();
    public abstract int getCount();
    public abstract String[] getColumnNames();
    public abstract String getString(int i);
    public abstract short getShort(int i);
    public abstract int getInt(int i);
    public abstract long getLong(int i);
    public abstract float getFloat(int i);
    public abstract double getDouble(int i);
    public abstract boolean isNull(int i);
    public int getType(int i) { return FIELD_TYPE_STRING; }
    public byte[] getBlob(int i) { throw new UnsupportedOperationException("getBlob is not supported"); }
    public final int getPosition() { return mPos; }
    public final boolean moveToPosition(int p) {
        int n = getCount();
        if (p >= n) { mPos = n; return false; }
        if (p < 0) { mPos = -1; return false; }
        if (p == mPos) return true;
        boolean ok = onMove(mPos, p);
        mPos = ok ? p : -1;
        return ok;
    }
    public boolean onMove(int a, int b) { return true; }
    public final boolean move(int o) { return moveToPosition(mPos + o); }
    public final boolean moveToFirst() { return moveToPosition(0); }
    public final boolean moveToLast() { return moveToPosition(getCount() - 1); }
    public final boolean moveToNext() { return moveToPosition(mPos + 1); }
    public final boolean moveToPrevious() { return moveToPosition(mPos - 1); }
    public final boolean isFirst() { return mPos == 0 && getCount() != 0; }
    public final boolean isLast() { int n = getCount(); return mPos == n - 1 && n != 0; }
    public final boolean isBeforeFirst() { return getCount() == 0 || mPos == -1; }
    public final boolean isAfterLast() { return getCount() == 0 || mPos == getCount(); }
    public int getColumnIndex(String n) {
        int dot = n.lastIndexOf('.');
        if (dot != -1) n = n.substring(dot + 1);
        String[] c = getColumnNames();
        for (int i = 0; i < c.length; i++) if (c[i].equalsIgnoreCase(n)) return i;
        return -1;
    }
    public int getColumnIndexOrThrow(String n) { int i = getColumnIndex(n); if (i < 0) throw new IllegalArgumentException("column '" + n + "' does not exist"); return i; }
    public String getColumnName(int i) { return getColumnNames()[i]; }
    public int getColumnCount() { return getColumnNames().length; }
    public void copyStringToBuffer(int i, CharArrayBuffer b) { String s = getString(i); if (s != null) { b.data = s.toCharArray(); b.sizeCopied = s.length(); } else b.sizeCopied = 0; }
    public void deactivate() {}
    public boolean requery() { return true; }
    public void close() { mClosed = true; dso.notifyInvalidated(); }
    public boolean isClosed() { return mClosed; }
    public void registerContentObserver(ContentObserver o) {}
    public void unregisterContentObserver(ContentObserver o) {}
    public void registerDataSetObserver(DataSetObserver o) { dso.registerObserver(o); }
    public void unregisterDataSetObserver(DataSetObserver o) { dso.unregisterObserver(o); }
    public void setNotificationUri(android.content.ContentResolver r, android.net.Uri u) { uri = u; }
    public android.net.Uri getNotificationUri() { return uri; }
    public boolean getWantsAllOnMoveCalls() { return false; }
    public void setExtras(android.os.Bundle b) { extras = b == null ? android.os.Bundle.EMPTY : b; }
    public android.os.Bundle getExtras() { return extras; }
    public android.os.Bundle respond(android.os.Bundle b) { return android.os.Bundle.EMPTY; }
    protected void checkPosition() { if (mPos == -1 || mPos == getCount()) throw new CursorIndexOutOfBoundsException(mPos, getCount()); }
}
