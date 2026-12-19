package android.os;
import java.util.HashMap;
import java.util.Set;
public final class PersistableBundle extends BaseBundle implements Parcelable, Cloneable {
    public static final PersistableBundle EMPTY = new PersistableBundle();
    public PersistableBundle() {}
    public PersistableBundle(int n) {}
    public PersistableBundle(PersistableBundle o) { if (o != null) map.putAll(o.map); }
    public void putAll(PersistableBundle b) { map.putAll(b.map); }
    public void putPersistableBundle(String k, PersistableBundle v) { map.put(k, v); }
    public PersistableBundle getPersistableBundle(String k) { return (PersistableBundle) map.get(k); }
    public Object clone() { return new PersistableBundle(this); }
    public PersistableBundle deepCopy() { return new PersistableBundle(this); }
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) { p.writePersistableBundle(this); }
    public static final Parcelable.Creator<PersistableBundle> CREATOR = new Parcelable.Creator<PersistableBundle>() {
        public PersistableBundle createFromParcel(Parcel p) { return p.readPersistableBundle(); }
        public PersistableBundle[] newArray(int n) { return new PersistableBundle[n]; }
    };
}
