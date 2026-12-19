package dexvm.sys.jni;

/** android.opengl.GLES30 の native。GPU が無いので何もしない（glGetError は 0、作った物の番号は 0）。Runtime の jniForward が 0・null・false を返す */
public final class android_opengl_GLES30 {
    public static void _nativeClassInit() {}
}
