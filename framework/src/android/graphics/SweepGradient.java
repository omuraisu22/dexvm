package android.graphics;
public class SweepGradient extends Shader {
    public SweepGradient(float cx, float cy, int[] c, float[] p) { if (c != null && c.length > 0) dexvmColor = c[0]; }
    public SweepGradient(float cx, float cy, int a, int b) { dexvmColor = a; }
}
