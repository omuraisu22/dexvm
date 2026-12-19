package android.content.res;

/** DexVM 版（作られることは無い） */
public class AssetFileDescriptor implements java.io.Closeable {
    public long getLength() { return -1; }
    public long getStartOffset() { return 0; }
    public long getDeclaredLength() { return -1; }
    public java.io.FileDescriptor getFileDescriptor() { return null; }
    public android.os.ParcelFileDescriptor getParcelFileDescriptor() { return null; }
    public java.io.FileInputStream createInputStream() throws java.io.IOException { throw new java.io.IOException("AssetFileDescriptor"); }
    public void close() {}
}
