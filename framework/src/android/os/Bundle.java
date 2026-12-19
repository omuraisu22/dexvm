package android.os;

import java.io.Serializable;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Set;

/** DexVM の自前 Bundle（名前 → 値 の入れ物） */
public class Bundle extends BaseBundle implements Cloneable, Parcelable {
    /** DexVM 用（同じパッケージの外から中身を触る） */
    public HashMap<String, Object> map() { return map; }

    public Bundle() {}
    public Bundle(Bundle b) { if (b != null) map.putAll(b.map); }
    public Bundle(int n) {}
    public Bundle(ClassLoader l) {}
    public Bundle(PersistableBundle b) { if (b != null) map.putAll(b.map); }

    public void putAll(Bundle b) { if (b != null) map.putAll(b.map); }

    public void putCharSequence(String k, CharSequence v) { map.put(k, v); }
    public void putFloat(String k, float v) { map.put(k, v); }
    public void putSerializable(String k, Serializable v) { map.put(k, v); }
    public void putBundle(String k, Bundle v) { map.put(k, v); }
    public void putStringArrayList(String k, ArrayList<String> v) { map.put(k, v); }
    public void putIntegerArrayList(String k, ArrayList<Integer> v) { map.put(k, v); }

    public CharSequence getCharSequence(String k) { return (CharSequence) map.get(k); }
    public float getFloat(String k) { return getFloat(k, 0f); }
    public float getFloat(String k, float d) { Object o = map.get(k); return o instanceof Number ? ((Number) o).floatValue() : d; }
    public Serializable getSerializable(String k) { return (Serializable) map.get(k); }
    public Bundle getBundle(String k) { return (Bundle) map.get(k); }
    @SuppressWarnings("unchecked")
    public ArrayList<String> getStringArrayList(String k) { return (ArrayList<String>) map.get(k); }
    @SuppressWarnings("unchecked")
    public ArrayList<Integer> getIntegerArrayList(String k) { return (ArrayList<Integer>) map.get(k); }

    public void putParcelable(String k, Parcelable v) { map.put(k, v); }
    public void putParcelableArray(String k, Parcelable[] v) { map.put(k, v); }
    public void putParcelableArrayList(String k, ArrayList<? extends Parcelable> v) { map.put(k, v); }
    public void putSparseParcelableArray(String k, android.util.SparseArray<? extends Parcelable> v) { map.put(k, v); }
    public void putByteArray(String k, byte[] v) { map.put(k, v); }
    public void putFloatArray(String k, float[] v) { map.put(k, v); }
    public void putCharArray(String k, char[] v) { map.put(k, v); }
    public void putCharSequenceArrayList(String k, ArrayList<CharSequence> v) { map.put(k, v); }
    public void putByte(String k, byte v) { map.put(k, v); }
    public void putChar(String k, char v) { map.put(k, v); }
    public void putShort(String k, short v) { map.put(k, v); }
    public void putBinder(String k, IBinder v) { map.put(k, v); }
    public void setClassLoader(ClassLoader l) {}
    public ClassLoader getClassLoader() { return null; }
    @SuppressWarnings("unchecked") public <T extends Parcelable> T getParcelable(String k) { return (T) map.get(k); }
    @SuppressWarnings("unchecked") public <T> T getParcelable(String k, Class<T> c) { return (T) map.get(k); }
    public Parcelable[] getParcelableArray(String k) { return (Parcelable[]) map.get(k); }
    @SuppressWarnings("unchecked") public <T extends Parcelable> ArrayList<T> getParcelableArrayList(String k) { return (ArrayList<T>) map.get(k); }
    @SuppressWarnings("unchecked") public <T> ArrayList<T> getParcelableArrayList(String k, Class<? extends T> c) { return (ArrayList<T>) map.get(k); }
    @SuppressWarnings("unchecked") public <T extends Parcelable> android.util.SparseArray<T> getSparseParcelableArray(String k) { return (android.util.SparseArray<T>) map.get(k); }
    @SuppressWarnings("unchecked") public <T extends java.io.Serializable> T getSerializable(String k, Class<T> c) { return (T) map.get(k); }
    public byte[] getByteArray(String k) { return (byte[]) map.get(k); }
    public float[] getFloatArray(String k) { return (float[]) map.get(k); }
    public char[] getCharArray(String k) { return (char[]) map.get(k); }
    @SuppressWarnings("unchecked") public ArrayList<CharSequence> getCharSequenceArrayList(String k) { return (ArrayList<CharSequence>) map.get(k); }
    public CharSequence getCharSequence(String k, CharSequence d) { CharSequence s = getCharSequence(k); return s == null ? d : s; }
    public byte getByte(String k) { Object o = map.get(k); return o instanceof Byte ? (Byte) o : 0; }
    public char getChar(String k) { Object o = map.get(k); return o instanceof Character ? (Character) o : 0; }
    public short getShort(String k) { Object o = map.get(k); return o instanceof Short ? (Short) o : 0; }
    public IBinder getBinder(String k) { return (IBinder) map.get(k); }
    public Object clone() { return new Bundle(this); }
    public Bundle deepCopy() { return new Bundle(this); }
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) { p.writeBundle(this); }
    public void readFromParcel(Parcel p) { map.clear(); Bundle b = p.readBundle(); if (b != null) map.putAll(b.map); }
    public static final Parcelable.Creator<Bundle> CREATOR = new Parcelable.Creator<Bundle>() {
        public Bundle createFromParcel(Parcel p) { return p.readBundle(); }
        public Bundle[] newArray(int n) { return new Bundle[n]; }
    };
    public static final Bundle EMPTY = new Bundle();

    @Override public String toString() { return "Bundle" + map; }
}
