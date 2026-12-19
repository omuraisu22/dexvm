package android.os;

/** DexVM: ユーザーは 0 番だけ */
public final class UserHandle implements Parcelable {
    private final int id;
    private UserHandle(int id) { this.id = id; }
    public static UserHandle of(int id) { return new UserHandle(id); }
    public static UserHandle getUserHandleForUid(int uid) { return of(0); }
    public int getIdentifier() { return id; }
    public boolean equals(Object o) { return o instanceof UserHandle && ((UserHandle) o).id == id; }
    public int hashCode() { return id; }
    public String toString() { return "UserHandle{" + id + "}"; }
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) { p.writeInt(id); }
}
