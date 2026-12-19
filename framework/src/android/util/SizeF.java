package android.util;

public final class SizeF {
    private final float w, h;
    public SizeF(float width, float height) { w = width; h = height; }
    public float getWidth() { return w; }
    public float getHeight() { return h; }
    @Override public boolean equals(Object o) { return o instanceof SizeF && ((SizeF) o).w == w && ((SizeF) o).h == h; }
    @Override public int hashCode() { return Float.floatToIntBits(w) ^ Float.floatToIntBits(h); }
    @Override public String toString() { return w + "x" + h; }
    public static SizeF parseSizeF(String s) {
        int i = s.indexOf('*'); if (i < 0) i = s.indexOf('x');
        if (i < 0) throw new NumberFormatException("Invalid SizeF: \"" + s + "\"");
        return new SizeF(Float.parseFloat(s.substring(0, i)), Float.parseFloat(s.substring(i + 1)));
    }
}
