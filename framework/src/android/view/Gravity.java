package android.view;
public class Gravity {
    public static final int NO_GRAVITY = 0, AXIS_SPECIFIED = 1, AXIS_PULL_BEFORE = 2, AXIS_PULL_AFTER = 4, AXIS_CLIP = 8,
        AXIS_X_SHIFT = 0, AXIS_Y_SHIFT = 4, TOP = 0x30, BOTTOM = 0x50, LEFT = 3, RIGHT = 5, CENTER_VERTICAL = 0x10, FILL_VERTICAL = 0x70,
        CENTER_HORIZONTAL = 1, FILL_HORIZONTAL = 7, CENTER = 0x11, FILL = 0x77, CLIP_VERTICAL = 0x80, CLIP_HORIZONTAL = 8,
        RELATIVE_LAYOUT_DIRECTION = 0x800000, HORIZONTAL_GRAVITY_MASK = 7, VERTICAL_GRAVITY_MASK = 0x70, DISPLAY_CLIP_VERTICAL = 0x10000000,
        DISPLAY_CLIP_HORIZONTAL = 0x01000000, START = 0x800003, END = 0x800005, RELATIVE_HORIZONTAL_GRAVITY_MASK = 0x800007;
    public static int getAbsoluteGravity(int g, int dir) { return (g & RELATIVE_LAYOUT_DIRECTION) != 0 ? g & ~RELATIVE_LAYOUT_DIRECTION : g; }
    public static boolean isVertical(int g) { return g > 0 && (g & VERTICAL_GRAVITY_MASK) != 0; }
    public static boolean isHorizontal(int g) { return g > 0 && (g & RELATIVE_HORIZONTAL_GRAVITY_MASK) != 0; }
    public static void apply(int g, int w, int h, android.graphics.Rect c, android.graphics.Rect o) { apply(g, w, h, c, 0, 0, o); }
    public static void apply(int g, int w, int h, android.graphics.Rect c, android.graphics.Rect o, int dir) { apply(getAbsoluteGravity(g, dir), w, h, c, 0, 0, o); }
    public static void apply(int g, int w, int h, android.graphics.Rect c, int xa, int ya, android.graphics.Rect o, int dir) { apply(getAbsoluteGravity(g, dir), w, h, c, xa, ya, o); }
    public static void apply(int g, int w, int h, android.graphics.Rect c, int xa, int ya, android.graphics.Rect o) {
        g = getAbsoluteGravity(g, 0);
        switch (g & 7) {
            case 1: o.left = c.left + (c.right - c.left - w) / 2 + xa; o.right = o.left + w; break;
            case 5: o.right = c.right - xa; o.left = o.right - w; break;
            case 7: o.left = c.left + xa; o.right = c.right + xa; break;
            default: o.left = c.left + xa; o.right = o.left + w;
        }
        switch (g & 0x70) {
            case 0x10: o.top = c.top + (c.bottom - c.top - h) / 2 + ya; o.bottom = o.top + h; break;
            case 0x50: o.bottom = c.bottom - ya; o.top = o.bottom - h; break;
            case 0x70: o.top = c.top + ya; o.bottom = c.bottom + ya; break;
            default: o.top = c.top + ya; o.bottom = o.top + h;
        }
    }
    public static void applyDisplay(int g, android.graphics.Rect d, android.graphics.Rect i) {}
    public static String toString(int g) { return "0x" + Integer.toHexString(g); }
}
