package android.graphics;
public class ColorMatrix {
    private final float[] a = new float[20];
    public ColorMatrix() { reset(); }
    public ColorMatrix(float[] s) { set(s); }
    public ColorMatrix(ColorMatrix s) { set(s.a); }
    public void reset() { java.util.Arrays.fill(a, 0); a[0] = a[6] = a[12] = a[18] = 1; }
    public void set(float[] s) { System.arraycopy(s, 0, a, 0, 20); }
    public void set(ColorMatrix s) { set(s.a); }
    public float[] getArray() { return a; }
    public void setSaturation(float s) { reset(); }
    public void setScale(float r, float g, float b, float al) { reset(); a[0] = r; a[6] = g; a[12] = b; a[18] = al; }
    public void postConcat(ColorMatrix m) {}
    public void preConcat(ColorMatrix m) {}
    public void setConcat(ColorMatrix a, ColorMatrix b) {}
}
