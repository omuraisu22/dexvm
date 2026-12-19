package android.database;
public final class CharArrayBuffer {
    public char[] data; public int sizeCopied;
    public CharArrayBuffer(int n) { data = new char[n]; }
    public CharArrayBuffer(char[] b) { data = b; }
}
