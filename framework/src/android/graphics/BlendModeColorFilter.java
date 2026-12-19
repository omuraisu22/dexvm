package android.graphics;
public class BlendModeColorFilter extends ColorFilter {
    private final int color; private final BlendMode mode;
    public BlendModeColorFilter(int c, BlendMode m) { color = c; mode = m; }
    public int getColor() { return color; } public BlendMode getMode() { return mode; }
}
