package dexvm.sys.jni;

/**
 * android.opengl.GLES20 の native（DexVM には OpenGL ES が無い）。
 * ExoPlayer などが仮の Surface を作る時に呼ぶ分だけ: テクスチャの番号は 1 から順に配り、エラーは無し。
 */
public final class android_opengl_GLES20 {
    private static int next = 1;
    public static synchronized void glGenTextures(int n, int[] out, int off) {
        for (int i = 0; i < n; i++) out[off + i] = next++;
    }
    public static void glDeleteTextures(int n, int[] ids, int off) {}
    public static int glGetError() { return 0; }   // GL_NO_ERROR
}
