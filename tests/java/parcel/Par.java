import android.os.Bundle;
import android.os.Parcel;
import android.os.Parcelable;
import java.util.*;

/** Parcel の試験: Bundle をバイト列にして戻す */
public class Par {
    static class Pt implements Parcelable {
        int x, y; String n;
        Pt(int x, int y, String n) { this.x = x; this.y = y; this.n = n; }
        public int describeContents() { return 0; }
        public void writeToParcel(Parcel p, int f) { p.writeInt(x); p.writeInt(y); p.writeString(n); }
        public static final Creator<Pt> CREATOR = new Creator<Pt>() {
            public Pt createFromParcel(Parcel p) { return new Pt(p.readInt(), p.readInt(), p.readString()); }
            public Pt[] newArray(int n) { return new Pt[n]; }
        };
        @Override public String toString() { return "Pt(" + x + "," + y + "," + n + ")"; }
    }
    public static void main(String[] a) {
        Bundle b = new Bundle();
        b.putString("s", "日本語abc"); b.putInt("i", -5); b.putLong("l", 1L << 50); b.putBoolean("z", true);
        b.putDouble("d", 2.25); b.putFloat("f", 1.5f); b.putIntArray("ia", new int[]{1, 2}); b.putStringArray("sa", new String[]{"x", null});
        b.putByteArray("ba", new byte[]{1, 2, 3, 4, 5});
        Bundle in = new Bundle(); in.putString("k", "v"); b.putBundle("in", in);
        b.putParcelable("pt", new Pt(3, 4, "p"));
        ArrayList<Pt> pts = new ArrayList<>(); pts.add(new Pt(1, 1, null)); b.putParcelableArrayList("pts", pts);
        b.putSerializable("ser", new ArrayList<>(Arrays.asList(7, 8)));
        b.putStringArrayList("sl", new ArrayList<>(Arrays.asList("a", "b")));
        Parcel p = Parcel.obtain();
        p.writeBundle(b);
        byte[] bytes = p.marshall();
        p.recycle();
        System.out.println("bytes " + bytes.length);
        Parcel q = Parcel.obtain();
        q.unmarshall(bytes, 0, bytes.length);
        q.setDataPosition(0);
        Bundle r = q.readBundle(Par.class.getClassLoader());
        TreeMap<String, String> out = new TreeMap<>();
        for (String k : r.keySet()) {
            Object v = r.get(k);
            String s = v instanceof int[] ? Arrays.toString((int[]) v) : v instanceof String[] ? Arrays.toString((String[]) v) : v instanceof byte[] ? Arrays.toString((byte[]) v) : String.valueOf(v);
            out.put(k, s);
        }
        System.out.println(out);
    }
}
