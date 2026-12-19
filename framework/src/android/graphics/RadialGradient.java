package android.graphics;

public class RadialGradient extends Shader {
    public RadialGradient(float x, float y, float r, int c0, int c1, TileMode t) { dexvmColor = c0; }
    public RadialGradient(float x, float y, float r, int[] colors, float[] stops, TileMode t) { dexvmColor = colors[0]; }
}
