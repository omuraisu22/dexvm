package android.database.sqlite;
public abstract class SQLiteClosable implements java.io.Closeable {
    private int refs = 1;
    protected abstract void onAllReferencesReleased();
    @Deprecated protected void onAllReferencesReleasedFromContainer() { onAllReferencesReleased(); }
    public void acquireReference() {
        if (refs <= 0) throw new IllegalStateException("attempt to re-open an already-closed object: " + this);
        refs++;
    }
    public void releaseReference() { if (--refs == 0) onAllReferencesReleased(); }
    @Deprecated public void releaseReferenceFromContainer() { releaseReference(); }
    public void close() { releaseReference(); }
}
