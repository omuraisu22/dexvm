package android.os;
public class ParcelFileDescriptor implements java.io.Closeable, Parcelable {
    public static final int MODE_READ_ONLY = 0x10000000, MODE_WRITE_ONLY = 0x20000000, MODE_READ_WRITE = 0x30000000, MODE_CREATE = 0x08000000, MODE_TRUNCATE = 0x04000000, MODE_APPEND = 0x02000000;
    private final java.io.File f;
    private ParcelFileDescriptor(java.io.File f) { this.f = f; }
    public static ParcelFileDescriptor open(java.io.File f, int mode) throws java.io.FileNotFoundException {
        if ((mode & MODE_CREATE) == 0 && !f.exists()) throw new java.io.FileNotFoundException(f.getPath());
        return new ParcelFileDescriptor(f);
    }
    public static int parseMode(String m) { return m.contains("w") ? MODE_READ_WRITE | MODE_CREATE | (m.contains("t") ? MODE_TRUNCATE : 0) : MODE_READ_ONLY; }
    public java.io.File dexvmFile() { return f; }
    public long getStatSize() { return f.length(); }
    public java.io.FileDescriptor getFileDescriptor() { return new java.io.FileDescriptor(); }
    public int getFd() { return -1; }
    public int detachFd() { return -1; }
    public void close() {}
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int fl) {}
    public static class AutoCloseInputStream extends java.io.FileInputStream {
        public AutoCloseInputStream(ParcelFileDescriptor p) throws java.io.FileNotFoundException { super(p.f); }
    }
    public static class AutoCloseOutputStream extends java.io.FileOutputStream {
        public AutoCloseOutputStream(ParcelFileDescriptor p) throws java.io.FileNotFoundException { super(p.f); }
    }
}
