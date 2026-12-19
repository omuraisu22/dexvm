package android.graphics.drawable;

/** 色・角の丸み・枠だけ（CSS にする） */
public class GradientDrawable extends Drawable {
    public static final int RECTANGLE = 0, OVAL = 1, LINE = 2, RING = 3;
    public enum Orientation { TOP_BOTTOM, TR_BL, RIGHT_LEFT, BR_TL, BOTTOM_TOP, BL_TR, LEFT_RIGHT, TL_BR }
    private int shape, color, strokeW, strokeColor;
    private boolean hasColor;
    private float radius;
    private float[] radii;
    private int[] colors;
    private Orientation orientation = Orientation.TOP_BOTTOM;
    private int w = -1, h = -1;

    public GradientDrawable() {}
    public GradientDrawable(Orientation o, int[] colors) { orientation = o; this.colors = colors; }
    public void setShape(int s) { shape = s; }
    public void setColor(int c) { color = c; hasColor = true; colors = null; }
    public void setColors(int[] c) { colors = c; }
    public void setOrientation(Orientation o) { orientation = o; }
    public void setCornerRadius(float r) { radius = r; radii = null; }
    public void setCornerRadii(float[] r) { radii = r; }
    public void setStroke(int width, int c) { strokeW = width; strokeColor = c; }
    public void setSize(int width, int height) { w = width; h = height; }
    @Override public int getIntrinsicWidth() { return w; }
    @Override public int getIntrinsicHeight() { return h; }

    private static String css(int c) {
        return "rgba(" + ((c >> 16) & 255) + "," + ((c >> 8) & 255) + "," + (c & 255) + "," + (((c >>> 24) & 255) / 255f) + ")";
    }
    @Override public String dexvmSpec() {
        StringBuilder b = new StringBuilder("c:");
        if (colors != null && colors.length > 0) {
            int[] deg = {180, 225, 270, 315, 0, 45, 90, 135};
            b.append("background:linear-gradient(").append(deg[orientation.ordinal()]).append("deg");
            for (int c : colors) b.append(',').append(css(c));
            b.append(");");
        } else if (hasColor) b.append("background:").append(css(color)).append(';');
        if (strokeW > 0) b.append("border:").append(strokeW / 2f).append("px solid ").append(css(strokeColor)).append(';');
        if (shape == OVAL) b.append("border-radius:50%;");
        else if (radii != null && radii.length >= 8)
            b.append("border-radius:").append(radii[0] / 2).append("px ").append(radii[2] / 2).append("px ").append(radii[4] / 2).append("px ").append(radii[6] / 2).append("px;");
        else if (radius > 0) b.append("border-radius:").append(radius / 2).append("px;");
        b.append("background-clip:padding-box");
        return b.toString();
    }
}
