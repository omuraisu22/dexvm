package android.content.res;

/** 状態ごとの色 */
public class ColorStateList implements android.os.Parcelable {
    private final int[][] states;
    private final int[] colors;
    public ColorStateList(int[][] states, int[] colors) { this.states = states; this.colors = colors; }
    public static ColorStateList valueOf(int color) { return new ColorStateList(new int[][]{new int[0]}, new int[]{color}); }
    public int getDefaultColor() {
        for (int i = 0; i < states.length; i++) if (android.util.StateSet.isWildCard(states[i])) return colors[i];
        return colors.length > 0 ? colors[0] : 0xffff0000;
    }
    public int getColorForState(int[] state, int def) {
        for (int i = 0; i < states.length; i++) if (android.util.StateSet.stateSetMatches(states[i], state)) return colors[i];
        return def;
    }
    public boolean isStateful() { return states.length > 1 || (states.length == 1 && !android.util.StateSet.isWildCard(states[0])); }
    public boolean isOpaque() { for (int c : colors) if ((c >>> 24) != 255) return false; return true; }
    public ColorStateList withAlpha(int a) {
        int[] c = new int[colors.length];
        for (int i = 0; i < c.length; i++) c[i] = (colors[i] & 0xffffff) | (a << 24);
        return new ColorStateList(states, c);
    }
    public ColorStateList withLStar(float l) { return this; }
    public int[] getColors() { return colors; }
    public int[][] getStates() { return states; }
    public int getChangingConfigurations() { return 0; }
    public static ColorStateList createFromXml(Resources r, org.xmlpull.v1.XmlPullParser p) { return valueOf(0); }
    public static ColorStateList createFromXml(Resources r, org.xmlpull.v1.XmlPullParser p, Resources.Theme t) { return valueOf(0); }
    public String toString() { return "ColorStateList{" + java.util.Arrays.toString(colors) + "}"; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final android.os.Parcelable.Creator<ColorStateList> CREATOR = new android.os.Parcelable.Creator<ColorStateList>() {
        public ColorStateList createFromParcel(android.os.Parcel p) { return valueOf(0); }
        public ColorStateList[] newArray(int n) { return new ColorStateList[n]; }
    };
}
