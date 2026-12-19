package android.graphics;

/** 色の空間（名前を覚えるだけ。絵はいつも sRGB として扱う） */
public abstract class ColorSpace {
    public enum Named { SRGB, LINEAR_SRGB, EXTENDED_SRGB, LINEAR_EXTENDED_SRGB, BT709, BT2020, DCI_P3, DISPLAY_P3, NTSC_1953, SMPTE_C,
        ADOBE_RGB, PRO_PHOTO_RGB, ACES, ACESCG, CIE_XYZ, CIE_LAB, BT2020_HLG, BT2020_PQ, OK_LAB }
    public enum Model { RGB, XYZ, LAB, CMYK; public int getComponentCount() { return this == CMYK ? 4 : 3; } }
    private final String name; private final int id;
    private static final ColorSpace[] named = new ColorSpace[Named.values().length];
    ColorSpace(String name, int id) { this.name = name; this.id = id; }
    public String getName() { return name; }
    public int getId() { return id; }
    public Model getModel() { return Model.RGB; }
    public int getComponentCount() { return 3; }
    public boolean isSrgb() { return id == 0; }
    public boolean isWideGamut() { return false; }
    public float getMinValue(int c) { return 0; }
    public float getMaxValue(int c) { return 1; }
    public static ColorSpace get(Named n) {
        int i = n.ordinal();
        if (named[i] == null) named[i] = new Rgb(n.name(), i);
        return named[i];
    }
    @Override public String toString() { return name; }

    public static class Rgb extends ColorSpace {
        public static class TransferParameters {
            public final double a, b, c, d, e, f, g;
            public TransferParameters(double a, double b, double c, double d, double g) { this(a, b, c, d, 0, 0, g); }
            public TransferParameters(double a, double b, double c, double d, double e, double f, double g) {
                this.a = a; this.b = b; this.c = c; this.d = d; this.e = e; this.f = f; this.g = g;
            }
        }
        private float[] transform = {1, 0, 0, 0, 1, 0, 0, 0, 1};
        Rgb(String name, int id) { super(name, id); }
        public Rgb(String name, float[] toXYZ, TransferParameters p) { super(name, -1); if (toXYZ != null && toXYZ.length == 9) transform = toXYZ.clone(); }
        public Rgb(String name, float[] primaries, float[] whitePoint, TransferParameters p) { super(name, -1); }
        public Rgb(String name, float[] primaries, float[] whitePoint, java.util.function.DoubleUnaryOperator oetf,
                   java.util.function.DoubleUnaryOperator eotf, float min, float max) { super(name, -1); }
        public float[] getTransform() { return transform.clone(); }
        public float[] getTransform(float[] out) { System.arraycopy(transform, 0, out, 0, 9); return out; }
        public TransferParameters getTransferParameters() { return null; }
    }
}
