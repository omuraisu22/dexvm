package android.view;
public abstract class AbsSavedState implements android.os.Parcelable {
    public static final AbsSavedState EMPTY_STATE = new AbsSavedState() {};
    private final android.os.Parcelable superState;
    private AbsSavedState() { superState = null; }
    protected AbsSavedState(android.os.Parcelable s) {
        if (s == null) throw new IllegalArgumentException("superState must not be null");
        superState = s != EMPTY_STATE ? s : null;
    }
    protected AbsSavedState(android.os.Parcel p) { this(p, null); }
    protected AbsSavedState(android.os.Parcel p, ClassLoader l) { superState = EMPTY_STATE; }
    public final android.os.Parcelable getSuperState() { return superState; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
