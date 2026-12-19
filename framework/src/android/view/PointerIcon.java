package android.view;
public final class PointerIcon implements android.os.Parcelable {
    public static final int TYPE_NULL = 0, TYPE_ARROW = 1000, TYPE_CONTEXT_MENU = 1001, TYPE_HAND = 1002, TYPE_HELP = 1003, TYPE_WAIT = 1004,
        TYPE_CELL = 1006, TYPE_CROSSHAIR = 1007, TYPE_TEXT = 1008, TYPE_VERTICAL_TEXT = 1009, TYPE_ALIAS = 1010, TYPE_COPY = 1011, TYPE_NO_DROP = 1012,
        TYPE_ALL_SCROLL = 1013, TYPE_HORIZONTAL_DOUBLE_ARROW = 1014, TYPE_VERTICAL_DOUBLE_ARROW = 1015, TYPE_GRAB = 1020, TYPE_GRABBING = 1021;
    private final int type;
    private PointerIcon(int t) { type = t; }
    public static PointerIcon getSystemIcon(android.content.Context c, int t) { return new PointerIcon(t); }
    public static PointerIcon create(android.graphics.Bitmap b, float x, float y) { return new PointerIcon(-1); }
    public static PointerIcon load(android.content.res.Resources r, int id) { return new PointerIcon(-1); }
    public int getType() { return type; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
