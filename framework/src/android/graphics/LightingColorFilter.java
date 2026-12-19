package android.graphics;
public class LightingColorFilter extends ColorFilter {
    private final int mul, add;
    public LightingColorFilter(int m, int a) { mul = m; add = a; }
    public int getColorMultiply() { return mul; } public int getColorAdd() { return add; }
}
