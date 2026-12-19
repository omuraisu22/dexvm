package dexvm.sys.jni;

/** android.opengl.Matrix の native（4×4、列ごとの並び） */
public final class android_opengl_Matrix {
    public static void multiplyMM(float[] r, int ro, float[] l, int lo, float[] rh, int rho) {
        if (r == null || l == null || rh == null) throw new IllegalArgumentException("null array");
        float[] t = new float[16];
        for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) {
            float s = 0;
            for (int k = 0; k < 4; k++) s += l[lo + k * 4 + i] * rh[rho + j * 4 + k];
            t[j * 4 + i] = s;
        }
        System.arraycopy(t, 0, r, ro, 16);
    }
    public static void multiplyMV(float[] r, int ro, float[] l, int lo, float[] v, int vo) {
        if (r == null || l == null || v == null) throw new IllegalArgumentException("null array");
        float[] t = new float[4];
        for (int i = 0; i < 4; i++) {
            float s = 0;
            for (int k = 0; k < 4; k++) s += l[lo + k * 4 + i] * v[vo + k];
            t[i] = s;
        }
        System.arraycopy(t, 0, r, ro, 4);
    }
}
