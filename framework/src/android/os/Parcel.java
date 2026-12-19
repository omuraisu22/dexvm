package android.os;

import android.util.Size;
import android.util.SparseArray;
import android.util.SparseBooleanArray;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.ObjectInputStream;
import java.io.ObjectOutputStream;
import java.io.Serializable;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 本物と同じ使い方の Parcel（荷造り）。中身はバイトの並び（4 バイトずつ、リトルエンディアン）。
 * 書いたものを marshall でバイト列にし、unmarshall で戻して同じ順に読める。
 * writeValue の種類の番号は本物の VAL_* と同じ。Binder・ファイルの記述子は運べない（null になる）
 */
public final class Parcel {
    private static final int VAL_NULL = -1, VAL_STRING = 0, VAL_INTEGER = 1, VAL_MAP = 2, VAL_BUNDLE = 3, VAL_PARCELABLE = 4,
            VAL_SHORT = 5, VAL_LONG = 6, VAL_FLOAT = 7, VAL_DOUBLE = 8, VAL_BOOLEAN = 9, VAL_CHARSEQUENCE = 10, VAL_LIST = 11,
            VAL_SPARSEARRAY = 12, VAL_BYTEARRAY = 13, VAL_STRINGARRAY = 14, VAL_IBINDER = 15, VAL_PARCELABLEARRAY = 16,
            VAL_OBJECTARRAY = 17, VAL_INTARRAY = 18, VAL_LONGARRAY = 19, VAL_BYTE = 20, VAL_SERIALIZABLE = 21,
            VAL_SPARSEBOOLEANARRAY = 22, VAL_BOOLEANARRAY = 23, VAL_CHARSEQUENCEARRAY = 24, VAL_PERSISTABLEBUNDLE = 25,
            VAL_SIZE = 26, VAL_DOUBLEARRAY = 28, VAL_CHAR = 29, VAL_SHORTARRAY = 30, VAL_CHARARRAY = 31, VAL_FLOATARRAY = 32;
    private static final int BUNDLE_MAGIC = 0x4C444E42; // 'B' 'N' 'D' 'L'

    private byte[] buf = new byte[64];
    private int pos, size;

    private Parcel() {}
    public static Parcel obtain() { return new Parcel(); }
    public void recycle() { pos = 0; size = 0; }

    // ---- 大きさ・位置 ----
    public int dataSize() { return size; }
    public int dataAvail() { return size - pos; }
    public int dataPosition() { return pos; }
    public int dataCapacity() { return buf.length; }
    public void setDataSize(int n) { ensure(n); size = n; if (pos > n) pos = n; }
    public void setDataPosition(int p) { if (p < 0 || p > size) throw new IllegalArgumentException("position " + p + " size " + size); pos = p; }
    public void setDataCapacity(int n) { ensure(n); }
    public byte[] marshall() { byte[] b = new byte[size]; System.arraycopy(buf, 0, b, 0, size); return b; }
    public void unmarshall(byte[] data, int off, int len) { ensure(len); System.arraycopy(data, off, buf, 0, len); size = len; pos = 0; }
    public void appendFrom(Parcel p, int off, int len) { ensure(pos + len); System.arraycopy(p.buf, off, buf, pos, len); pos += len; if (pos > size) size = pos; }
    public boolean hasFileDescriptors() { return false; }
    public void writeInterfaceToken(String s) { writeString(s); }
    public void enforceInterface(String s) { readString(); }

    private void ensure(int n) {
        if (n > buf.length) { byte[] b = new byte[Math.max(n, buf.length * 2)]; System.arraycopy(buf, 0, b, 0, size); buf = b; }
    }
    private void grow(int n) { ensure(pos + n); }
    private void moved() { if (pos > size) size = pos; }
    private void need(int n) { if (pos + n > size) throw new BadParcelableException("読む所がありません（位置 " + pos + "、大きさ " + size + "）"); }
    private static int pad(int n) { return (n + 3) & ~3; }

    // ---- 数 ----
    public void writeInt(int v) {
        grow(4); buf[pos] = (byte) v; buf[pos + 1] = (byte) (v >> 8); buf[pos + 2] = (byte) (v >> 16); buf[pos + 3] = (byte) (v >> 24);
        pos += 4; moved();
    }
    public int readInt() {
        if (pos + 4 > size) { pos = size; return 0; }   // 本物と同じく、終わりの先は 0
        int v = (buf[pos] & 0xff) | (buf[pos + 1] & 0xff) << 8 | (buf[pos + 2] & 0xff) << 16 | (buf[pos + 3] & 0xff) << 24;
        pos += 4; return v;
    }
    public void writeLong(long v) { writeInt((int) v); writeInt((int) (v >>> 32)); }
    public long readLong() { long lo = readInt() & 0xffffffffL; long hi = readInt(); return hi << 32 | lo; }
    public void writeFloat(float v) { writeInt(Float.floatToRawIntBits(v)); }
    public float readFloat() { return Float.intBitsToFloat(readInt()); }
    public void writeDouble(double v) { writeLong(Double.doubleToRawLongBits(v)); }
    public double readDouble() { return Double.longBitsToDouble(readLong()); }
    public void writeByte(byte v) { writeInt(v); }
    public byte readByte() { return (byte) readInt(); }
    public void writeBoolean(boolean v) { writeInt(v ? 1 : 0); }
    public boolean readBoolean() { return readInt() != 0; }
    public void writeChar(char c) { writeInt(c); }
    public char readChar() { return (char) readInt(); }

    // ---- 文字 ----
    public void writeString(String s) {
        if (s == null) { writeInt(-1); return; }
        int n = s.length();
        writeInt(n);
        int bytes = pad((n + 1) * 2);
        grow(bytes);
        for (int i = 0; i < n; i++) { char c = s.charAt(i); buf[pos + i * 2] = (byte) c; buf[pos + i * 2 + 1] = (byte) (c >> 8); }
        for (int i = n * 2; i < bytes; i++) buf[pos + i] = 0;
        pos += bytes; moved();
    }
    public String readString() {
        int n = readInt();
        if (n < 0) return null;
        int bytes = pad((n + 1) * 2);
        need(bytes);
        char[] cs = new char[n];
        for (int i = 0; i < n; i++) cs[i] = (char) ((buf[pos + i * 2] & 0xff) | (buf[pos + i * 2 + 1] & 0xff) << 8);
        pos += bytes;
        return new String(cs);
    }
    public void writeString8(String s) { writeString(s); }
    public void writeString16(String s) { writeString(s); }
    public String readString8() { return readString(); }
    public String readString16() { return readString(); }
    public void writeCharSequence(CharSequence s) { writeString(s == null ? null : s.toString()); }
    public CharSequence readCharSequence() { return readString(); }

    // ---- 並び ----
    public void writeByteArray(byte[] b) { writeByteArray(b, 0, b == null ? 0 : b.length); }
    public void writeByteArray(byte[] b, int off, int len) {
        if (b == null) { writeInt(-1); return; }
        writeInt(len);
        int bytes = pad(len);
        grow(bytes);
        System.arraycopy(b, off, buf, pos, len);
        for (int i = len; i < bytes; i++) buf[pos + i] = 0;
        pos += bytes; moved();
    }
    public void writeBlob(byte[] b) { writeByteArray(b); }
    public void writeBlob(byte[] b, int off, int len) { writeByteArray(b, off, len); }
    public byte[] createByteArray() {
        int n = readInt();
        if (n < 0) return null;
        need(pad(n));
        byte[] b = new byte[n];
        System.arraycopy(buf, pos, b, 0, n);
        pos += pad(n);
        return b;
    }
    public byte[] readBlob() { return createByteArray(); }
    public void readByteArray(byte[] out) { byte[] b = createByteArray(); if (b == null || b.length != out.length) throw new RuntimeException("bad array lengths"); System.arraycopy(b, 0, out, 0, b.length); }
    public void writeIntArray(int[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (int v : a) writeInt(v); }
    public int[] createIntArray() { int n = readInt(); if (n < 0) return null; int[] a = new int[n]; for (int i = 0; i < n; i++) a[i] = readInt(); return a; }
    public void readIntArray(int[] out) { int[] a = createIntArray(); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public void writeLongArray(long[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (long v : a) writeLong(v); }
    public long[] createLongArray() { int n = readInt(); if (n < 0) return null; long[] a = new long[n]; for (int i = 0; i < n; i++) a[i] = readLong(); return a; }
    public void readLongArray(long[] out) { long[] a = createLongArray(); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public void writeFloatArray(float[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (float v : a) writeFloat(v); }
    public float[] createFloatArray() { int n = readInt(); if (n < 0) return null; float[] a = new float[n]; for (int i = 0; i < n; i++) a[i] = readFloat(); return a; }
    public void readFloatArray(float[] out) { float[] a = createFloatArray(); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public void writeDoubleArray(double[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (double v : a) writeDouble(v); }
    public double[] createDoubleArray() { int n = readInt(); if (n < 0) return null; double[] a = new double[n]; for (int i = 0; i < n; i++) a[i] = readDouble(); return a; }
    public void readDoubleArray(double[] out) { double[] a = createDoubleArray(); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public void writeBooleanArray(boolean[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (boolean v : a) writeInt(v ? 1 : 0); }
    public boolean[] createBooleanArray() { int n = readInt(); if (n < 0) return null; boolean[] a = new boolean[n]; for (int i = 0; i < n; i++) a[i] = readInt() != 0; return a; }
    public void readBooleanArray(boolean[] out) { boolean[] a = createBooleanArray(); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public void writeCharArray(char[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (char v : a) writeInt(v); }
    public char[] createCharArray() { int n = readInt(); if (n < 0) return null; char[] a = new char[n]; for (int i = 0; i < n; i++) a[i] = (char) readInt(); return a; }
    public void readCharArray(char[] out) { char[] a = createCharArray(); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public void writeStringArray(String[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (String v : a) writeString(v); }
    public String[] createStringArray() { int n = readInt(); if (n < 0) return null; String[] a = new String[n]; for (int i = 0; i < n; i++) a[i] = readString(); return a; }
    public void readStringArray(String[] out) { String[] a = createStringArray(); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public void writeStringList(List<String> l) { if (l == null) { writeInt(-1); return; } writeInt(l.size()); for (String s : l) writeString(s); }
    public ArrayList<String> createStringArrayList() { int n = readInt(); if (n < 0) return null; ArrayList<String> l = new ArrayList<>(n); for (int i = 0; i < n; i++) l.add(readString()); return l; }
    public void readStringList(List<String> l) { l.clear(); ArrayList<String> a = createStringArrayList(); if (a != null) l.addAll(a); }
    public void writeCharSequenceArray(CharSequence[] a) { if (a == null) { writeInt(-1); return; } writeInt(a.length); for (CharSequence v : a) writeCharSequence(v); }
    public CharSequence[] readCharSequenceArray() { int n = readInt(); if (n < 0) return null; CharSequence[] a = new CharSequence[n]; for (int i = 0; i < n; i++) a[i] = readCharSequence(); return a; }

    // ---- Binder・例外（DexVM では運ばない） ----
    public void writeStrongBinder(IBinder b) { writeInt(0); }
    public IBinder readStrongBinder() { readInt(); return null; }
    public void writeStrongInterface(IInterface i) { writeInt(0); }
    public void writeNoException() { writeInt(0); }
    public void readException() { int c = readInt(); if (c != 0) { String m = readString(); throw new RuntimeException(m); } }
    public void writeException(Exception e) { writeInt(-1); writeString(e.getMessage()); }
    public void writeFileDescriptor(java.io.FileDescriptor fd) { writeInt(-1); }
    public ParcelFileDescriptor readFileDescriptor() { readInt(); return null; }

    // ---- Bundle ----
    public void writeBundle(Bundle b) { writeMapBody(b == null ? null : b.map); }
    public Bundle readBundle() { return readBundle(null); }
    public Bundle readBundle(ClassLoader l) {
        int n = readInt();
        if (n < 0) return null;
        Bundle b = new Bundle();
        readMapBody(n, b.map, l);
        return b;
    }
    public void writePersistableBundle(PersistableBundle b) { writeMapBody(b == null ? null : b.map); }
    public PersistableBundle readPersistableBundle() { return readPersistableBundle(null); }
    public PersistableBundle readPersistableBundle(ClassLoader l) {
        int n = readInt();
        if (n < 0) return null;
        PersistableBundle b = new PersistableBundle();
        readMapBody(n, b.map, l);
        return b;
    }
    private void writeMapBody(Map<String, Object> m) {
        if (m == null) { writeInt(-1); return; }
        writeInt(m.size());
        writeInt(BUNDLE_MAGIC);
        for (Map.Entry<String, Object> e : m.entrySet()) { writeString(e.getKey()); writeValue(e.getValue()); }
    }
    private void readMapBody(int n, Map<String, Object> m, ClassLoader l) {
        if (readInt() != BUNDLE_MAGIC) throw new BadParcelableException("Bundle の印が違います");
        for (int i = 0; i < n; i++) { String k = readString(); m.put(k, readValue(l)); }
    }

    // ---- Parcelable ----
    public void writeParcelable(Parcelable p, int flags) {
        if (p == null) { writeString(null); return; }
        if ((Object) p instanceof android.graphics.Bitmap) { writeBitmapRef(p); return; }
        writeParcelableCreator(p);
        p.writeToParcel(this, flags);
    }
    public void writeParcelableCreator(Parcelable p) { writeString(p.getClass().getName()); }
    public final <T extends Parcelable> T readParcelable(ClassLoader l) {
        Parcelable.Creator<?> c = readParcelableCreator(l);
        if (c == null) return null;
        return readCreator(c, l);
    }
    public <T> T readParcelable(ClassLoader l, Class<T> clazz) { return clazz.cast(readParcelable(l)); }
    @SuppressWarnings("unchecked")
    private <T> T readCreator(Parcelable.Creator<?> c, ClassLoader l) {
        if (c instanceof Parcelable.ClassLoaderCreator) return (T) ((Parcelable.ClassLoaderCreator<?>) c).createFromParcel(this, l);
        return (T) c.createFromParcel(this);
    }
    /*
     * Bitmap: 本物は画素を共有メモリ（ashmem）で渡す。DexVM はプロセスが 1 つなので、同じ Bitmap を番号で渡す
     */
    private static final java.util.ArrayList<Object> sharedBitmaps = new java.util.ArrayList<>();
    private static final String BITMAP = "android.graphics.Bitmap";
    private void writeBitmapRef(Object b) {
        writeString(BITMAP);
        int i;
        synchronized (sharedBitmaps) {
            i = -1;
            for (int k = 0; k < sharedBitmaps.size(); k++) if (sharedBitmaps.get(k) == b) { i = k; break; }
            if (i < 0) { sharedBitmaps.add(b); i = sharedBitmaps.size() - 1; }
        }
        writeInt(i);
    }
    private static final Parcelable.Creator<Object> BITMAP_CREATOR = new Parcelable.Creator<Object>() {
        public Object createFromParcel(Parcel p) { int i = p.readInt(); synchronized (sharedBitmaps) { return i >= 0 && i < sharedBitmaps.size() ? sharedBitmaps.get(i) : null; } }
        public Object[] newArray(int n) { return new Object[n]; }
    };
    public Parcelable.Creator<?> readParcelableCreator(ClassLoader l) {
        String name = readString();
        if (name == null) return null;
        if (name.equals(BITMAP)) return BITMAP_CREATOR;
        try {
            Class<?> k = l != null ? Class.forName(name, false, l) : Class.forName(name);
            java.lang.reflect.Field f = k.getField("CREATOR");
            Object c = f.get(null);
            if (!(c instanceof Parcelable.Creator)) throw new BadParcelableException("Parcelable protocol requires a Parcelable.Creator object called CREATOR on class " + name);
            return (Parcelable.Creator<?>) c;
        } catch (ClassNotFoundException e) {
            throw new BadParcelableException("ClassNotFoundException when unmarshalling: " + name);
        } catch (NoSuchFieldException e) {
            throw new BadParcelableException("Parcelable protocol requires a Parcelable.Creator object called CREATOR on class " + name);
        } catch (IllegalAccessException e) {
            throw new BadParcelableException("IllegalAccessException when unmarshalling: " + name);
        }
    }
    public void writeParcelableArray(Parcelable[] a, int flags) {
        if (a == null) { writeInt(-1); return; }
        writeInt(a.length);
        for (Parcelable p : a) writeParcelable(p, flags);
    }
    public Parcelable[] readParcelableArray(ClassLoader l) {
        int n = readInt();
        if (n < 0) return null;
        Parcelable[] a = new Parcelable[n];
        for (int i = 0; i < n; i++) a[i] = readParcelable(l);
        return a;
    }
    @SuppressWarnings("unchecked")
    public <T> T[] readParcelableArray(ClassLoader l, Class<T> clazz) {
        Parcelable[] a = readParcelableArray(l);
        if (a == null) return null;
        T[] r = (T[]) java.lang.reflect.Array.newInstance(clazz, a.length);
        for (int i = 0; i < a.length; i++) r[i] = clazz.cast(a[i]);
        return r;
    }
    public <T extends Parcelable> void writeTypedObject(T p, int flags) { if (p == null) writeInt(0); else { writeInt(1); p.writeToParcel(this, flags); } }
    public <T> T readTypedObject(Parcelable.Creator<T> c) { return readInt() != 0 ? c.createFromParcel(this) : null; }
    public <T extends Parcelable> void writeTypedList(List<T> l) { writeTypedList(l, 0); }
    public <T extends Parcelable> void writeTypedList(List<T> l, int flags) {
        if (l == null) { writeInt(-1); return; }
        writeInt(l.size());
        for (T p : l) writeTypedObject(p, flags);
    }
    public <T> ArrayList<T> createTypedArrayList(Parcelable.Creator<T> c) {
        int n = readInt();
        if (n < 0) return null;
        ArrayList<T> l = new ArrayList<>(n);
        for (int i = 0; i < n; i++) l.add(readTypedObject(c));
        return l;
    }
    public <T> void readTypedList(List<T> l, Parcelable.Creator<T> c) { l.clear(); ArrayList<T> a = createTypedArrayList(c); if (a != null) l.addAll(a); }
    public <T extends Parcelable> void writeTypedArray(T[] a, int flags) {
        if (a == null) { writeInt(-1); return; }
        writeInt(a.length);
        for (T p : a) writeTypedObject(p, flags);
    }
    public <T> T[] createTypedArray(Parcelable.Creator<T> c) {
        int n = readInt();
        if (n < 0) return null;
        T[] a = c.newArray(n);
        for (int i = 0; i < n; i++) a[i] = readTypedObject(c);
        return a;
    }
    public <T> void readTypedArray(T[] out, Parcelable.Creator<T> c) { T[] a = createTypedArray(c); System.arraycopy(a, 0, out, 0, Math.min(a.length, out.length)); }
    public <T extends Parcelable> void writeParcelableList(List<T> l, int flags) {
        if (l == null) { writeInt(-1); return; }
        writeInt(l.size());
        for (T p : l) writeParcelable(p, flags);
    }
    @SuppressWarnings("unchecked")
    public <T extends Parcelable> List<T> readParcelableList(List<T> l, ClassLoader cl) {
        int n = readInt();
        l.clear();
        for (int i = 0; i < n; i++) l.add((T) readParcelable(cl));
        return l;
    }

    // ---- Serializable（本物と同じく、クラスの名前と ObjectOutputStream の中身） ----
    public void writeSerializable(Serializable s) {
        if (s == null) { writeString(null); return; }
        writeString(s.getClass().getName());
        try {
            ByteArrayOutputStream bo = new ByteArrayOutputStream();
            ObjectOutputStream oo = new ObjectOutputStream(bo);
            oo.writeObject(s); oo.close();
            writeByteArray(bo.toByteArray());
        } catch (java.io.IOException e) {
            throw new RuntimeException("Parcelable encountered IOException writing serializable object (name = " + s.getClass().getName() + ")", e);
        }
    }
    public Serializable readSerializable() { return readSerializable(null); }
    private Serializable readSerializable(final ClassLoader l) {
        String name = readString();
        if (name == null) return null;
        byte[] b = createByteArray();
        try {
            ObjectInputStream oi = new ObjectInputStream(new ByteArrayInputStream(b)) {
                @Override protected Class<?> resolveClass(java.io.ObjectStreamClass d) throws java.io.IOException, ClassNotFoundException {
                    if (l != null) { Class<?> c = Class.forName(d.getName(), false, l); if (c != null) return c; }
                    return super.resolveClass(d);
                }
            };
            return (Serializable) oi.readObject();
        } catch (java.io.IOException e) {
            throw new RuntimeException("Parcelable encountered IOException reading a Serializable object (name = " + name + ")", e);
        } catch (ClassNotFoundException e) {
            throw new RuntimeException("Parcelable encountered ClassNotFoundException reading a Serializable object (name = " + name + ")", e);
        }
    }
    @SuppressWarnings("unchecked")
    public <T> T readSerializable(ClassLoader l, Class<T> clazz) { return (T) readSerializable(l); }

    // ---- 何でも（writeValue / readValue） ----
    public void writeValue(Object v) {
        if (v == null) writeInt(VAL_NULL);
        else if (v instanceof String) { writeInt(VAL_STRING); writeString((String) v); }
        else if (v instanceof Integer) { writeInt(VAL_INTEGER); writeInt((Integer) v); }
        else if (v instanceof Map) { writeInt(VAL_MAP); writeMap((Map) v); }
        else if (v instanceof Bundle) { writeInt(VAL_BUNDLE); writeBundle((Bundle) v); }
        else if (v instanceof PersistableBundle) { writeInt(VAL_PERSISTABLEBUNDLE); writePersistableBundle((PersistableBundle) v); }
        else if (v instanceof android.graphics.Bitmap) { writeInt(VAL_PARCELABLE); writeBitmapRef(v); }
        else if (v instanceof Parcelable) { writeInt(VAL_PARCELABLE); writeParcelable((Parcelable) v, 0); }
        else if (v instanceof Short) { writeInt(VAL_SHORT); writeInt((Short) v); }
        else if (v instanceof Long) { writeInt(VAL_LONG); writeLong((Long) v); }
        else if (v instanceof Float) { writeInt(VAL_FLOAT); writeFloat((Float) v); }
        else if (v instanceof Double) { writeInt(VAL_DOUBLE); writeDouble((Double) v); }
        else if (v instanceof Boolean) { writeInt(VAL_BOOLEAN); writeInt((Boolean) v ? 1 : 0); }
        else if (v instanceof CharSequence) { writeInt(VAL_CHARSEQUENCE); writeCharSequence((CharSequence) v); }
        else if (v instanceof List) { writeInt(VAL_LIST); writeList((List) v); }
        else if (v instanceof SparseArray) { writeInt(VAL_SPARSEARRAY); writeSparseArray((SparseArray) v); }
        else if (v instanceof boolean[]) { writeInt(VAL_BOOLEANARRAY); writeBooleanArray((boolean[]) v); }
        else if (v instanceof byte[]) { writeInt(VAL_BYTEARRAY); writeByteArray((byte[]) v); }
        else if (v instanceof String[]) { writeInt(VAL_STRINGARRAY); writeStringArray((String[]) v); }
        else if (v instanceof CharSequence[]) { writeInt(VAL_CHARSEQUENCEARRAY); writeCharSequenceArray((CharSequence[]) v); }
        else if (v instanceof IBinder) { writeInt(VAL_IBINDER); writeStrongBinder((IBinder) v); }
        else if (v instanceof Parcelable[]) { writeInt(VAL_PARCELABLEARRAY); writeParcelableArray((Parcelable[]) v, 0); }
        else if (v instanceof int[]) { writeInt(VAL_INTARRAY); writeIntArray((int[]) v); }
        else if (v instanceof long[]) { writeInt(VAL_LONGARRAY); writeLongArray((long[]) v); }
        else if (v instanceof Byte) { writeInt(VAL_BYTE); writeInt((Byte) v); }
        else if (v instanceof Size) { writeInt(VAL_SIZE); writeInt(((Size) v).getWidth()); writeInt(((Size) v).getHeight()); }
        else if (v instanceof double[]) { writeInt(VAL_DOUBLEARRAY); writeDoubleArray((double[]) v); }
        else if (v instanceof Character) { writeInt(VAL_CHAR); writeInt((Character) v); }
        else if (v instanceof short[]) { short[] a = (short[]) v; writeInt(VAL_SHORTARRAY); writeInt(a.length); for (short s : a) writeInt(s); }
        else if (v instanceof char[]) { writeInt(VAL_CHARARRAY); writeCharArray((char[]) v); }
        else if (v instanceof float[]) { writeInt(VAL_FLOATARRAY); writeFloatArray((float[]) v); }
        else if (v instanceof SparseBooleanArray) { writeInt(VAL_SPARSEBOOLEANARRAY); writeSparseBooleanArray((SparseBooleanArray) v); }
        else if (v instanceof Object[] && v.getClass().getComponentType() == Object.class) { writeInt(VAL_OBJECTARRAY); writeArray((Object[]) v); }
        else if (v instanceof Serializable) { writeInt(VAL_SERIALIZABLE); writeSerializable((Serializable) v); }
        else throw new RuntimeException("Parcel: unable to marshal value " + v);
    }
    public Object readValue(ClassLoader l) {
        int t = readInt();
        switch (t) {
            case VAL_NULL: return null;
            case VAL_STRING: return readString();
            case VAL_INTEGER: return readInt();
            case VAL_MAP: return readHashMap(l);
            case VAL_BUNDLE: return readBundle(l);
            case VAL_PERSISTABLEBUNDLE: return readPersistableBundle(l);
            case VAL_PARCELABLE: return readParcelable(l);
            case VAL_SHORT: return (short) readInt();
            case VAL_LONG: return readLong();
            case VAL_FLOAT: return readFloat();
            case VAL_DOUBLE: return readDouble();
            case VAL_BOOLEAN: return readInt() == 1;
            case VAL_CHARSEQUENCE: return readCharSequence();
            case VAL_LIST: return readArrayList(l);
            case VAL_SPARSEARRAY: return readSparseArray(l);
            case VAL_BOOLEANARRAY: return createBooleanArray();
            case VAL_BYTEARRAY: return createByteArray();
            case VAL_STRINGARRAY: return createStringArray();
            case VAL_CHARSEQUENCEARRAY: return readCharSequenceArray();
            case VAL_IBINDER: return readStrongBinder();
            case VAL_PARCELABLEARRAY: return readParcelableArray(l);
            case VAL_OBJECTARRAY: return readArray(l);
            case VAL_INTARRAY: return createIntArray();
            case VAL_LONGARRAY: return createLongArray();
            case VAL_BYTE: return readByte();
            case VAL_SERIALIZABLE: return readSerializable(l);
            case VAL_SPARSEBOOLEANARRAY: return readSparseBooleanArray();
            case VAL_SIZE: { int w = readInt(); return new Size(w, readInt()); }
            case VAL_DOUBLEARRAY: return createDoubleArray();
            case VAL_CHAR: return (char) readInt();
            case VAL_SHORTARRAY: { int n = readInt(); if (n < 0) return null; short[] a = new short[n]; for (int i = 0; i < n; i++) a[i] = (short) readInt(); return a; }
            case VAL_CHARARRAY: return createCharArray();
            case VAL_FLOATARRAY: return createFloatArray();
            default: throw new BadParcelableException("Parcel " + this + ": Unmarshalling unknown type code " + t + " at offset " + (pos - 4));
        }
    }
    @SuppressWarnings("unchecked")
    public <T> T readValue(ClassLoader l, Class<T> clazz, Class<?>... more) { return (T) readValue(l); }

    @SuppressWarnings({"rawtypes", "unchecked"})
    public void writeMap(Map m) {
        if (m == null) { writeInt(-1); return; }
        writeInt(m.size());
        for (Object o : m.entrySet()) { Map.Entry e = (Map.Entry) o; writeValue(e.getKey()); writeValue(e.getValue()); }
    }
    @SuppressWarnings({"rawtypes", "unchecked"})
    public void readMap(Map out, ClassLoader l) {
        int n = readInt();
        for (int i = 0; i < n; i++) { Object k = readValue(l); out.put(k, readValue(l)); }
    }
    @SuppressWarnings({"rawtypes", "unchecked"})
    public HashMap readHashMap(ClassLoader l) {
        int n = readInt();
        if (n < 0) return null;
        HashMap m = new HashMap(n);
        for (int i = 0; i < n; i++) { Object k = readValue(l); m.put(k, readValue(l)); }
        return m;
    }
    @SuppressWarnings("rawtypes")
    public void writeList(List l) {
        if (l == null) { writeInt(-1); return; }
        writeInt(l.size());
        for (Object o : l) writeValue(o);
    }
    @SuppressWarnings({"rawtypes", "unchecked"})
    public void readList(List out, ClassLoader l) { int n = readInt(); for (int i = 0; i < n; i++) out.add(readValue(l)); }
    @SuppressWarnings({"rawtypes", "unchecked"})
    public ArrayList readArrayList(ClassLoader l) {
        int n = readInt();
        if (n < 0) return null;
        ArrayList a = new ArrayList(n);
        for (int i = 0; i < n; i++) a.add(readValue(l));
        return a;
    }
    public void writeArray(Object[] a) {
        if (a == null) { writeInt(-1); return; }
        writeInt(a.length);
        for (Object o : a) writeValue(o);
    }
    public Object[] readArray(ClassLoader l) {
        int n = readInt();
        if (n < 0) return null;
        Object[] a = new Object[n];
        for (int i = 0; i < n; i++) a[i] = readValue(l);
        return a;
    }
    @SuppressWarnings({"rawtypes", "unchecked"})
    public void writeSparseArray(SparseArray a) {
        if (a == null) { writeInt(-1); return; }
        int n = a.size();
        writeInt(n);
        for (int i = 0; i < n; i++) { writeInt(a.keyAt(i)); writeValue(a.valueAt(i)); }
    }
    @SuppressWarnings({"rawtypes", "unchecked"})
    public SparseArray readSparseArray(ClassLoader l) {
        int n = readInt();
        if (n < 0) return null;
        SparseArray a = new SparseArray(n);
        for (int i = 0; i < n; i++) { int k = readInt(); a.append(k, readValue(l)); }
        return a;
    }
    public void writeSparseBooleanArray(SparseBooleanArray a) {
        if (a == null) { writeInt(-1); return; }
        int n = a.size();
        writeInt(n);
        for (int i = 0; i < n; i++) { writeInt(a.keyAt(i)); writeInt(a.valueAt(i) ? 1 : 0); }
    }
    public SparseBooleanArray readSparseBooleanArray() {
        int n = readInt();
        if (n < 0) return null;
        SparseBooleanArray a = new SparseBooleanArray(n);
        for (int i = 0; i < n; i++) { int k = readInt(); a.append(k, readInt() != 0); }
        return a;
    }
    public void writeSize(Size s) { writeInt(s.getWidth()); writeInt(s.getHeight()); }
    public Size readSize() { int w = readInt(); return new Size(w, readInt()); }

    @Override public String toString() { return "Parcel(" + size + " bytes)"; }
}
