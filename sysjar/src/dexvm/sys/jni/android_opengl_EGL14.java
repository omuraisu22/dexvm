package dexvm.sys.jni;

import android.opengl.EGL14;
import android.opengl.EGLConfig;
import android.opengl.EGLContext;
import android.opengl.EGLDisplay;
import android.opengl.EGLSurface;

/**
 * android.opengl.EGL14 の native（本物は libEGL）。DexVM には GPU が無いので、絵は描かない。
 * ・EGL の物（表示・設定・文脈・画面外の面）は作れたことにする（動画の再生の下ごしらえなどが止まらないように）
 * ・窓に描く面（eglCreateWindowSurface）は作れない（EGL_NO_SURFACE）。GL で窓に描くアプリは描けないと分かる
 * ここに無いメソッドは 0・null・false を返す（Runtime の jniForward）
 */
public final class android_opengl_EGL14 {
    private static Object make(String cls, long h) {
        try {
            java.lang.reflect.Constructor<?> c = Class.forName(cls).getDeclaredConstructor(long.class);
            c.setAccessible(true);
            return c.newInstance(h);
        } catch (Throwable t) { return null; }
    }
    private static long next = 1;
    private static synchronized long id() { return ++next; }

    public static void _nativeClassInit() {
        EGL14.EGL_NO_CONTEXT = (EGLContext) make("android.opengl.EGLContext", 0);
        EGL14.EGL_NO_DISPLAY = (EGLDisplay) make("android.opengl.EGLDisplay", 0);
        EGL14.EGL_NO_SURFACE = (EGLSurface) make("android.opengl.EGLSurface", 0);
    }
    public static int eglGetError() { return EGL14.EGL_SUCCESS; }
    public static EGLDisplay eglGetDisplay(int id) { return (EGLDisplay) make("android.opengl.EGLDisplay", 1); }
    public static EGLDisplay eglGetDisplay(long id) { return (EGLDisplay) make("android.opengl.EGLDisplay", 1); }
    public static boolean eglInitialize(EGLDisplay d, int[] major, int majorOff, int[] minor, int minorOff) {
        if (major != null && majorOff >= 0 && majorOff < major.length) major[majorOff] = 1;
        if (minor != null && minorOff >= 0 && minorOff < minor.length) minor[minorOff] = 4;
        return true;
    }
    public static boolean eglTerminate(EGLDisplay d) { return true; }
    public static String eglQueryString(EGLDisplay d, int name) {
        if (name == EGL14.EGL_VENDOR) return "DexVM";
        if (name == EGL14.EGL_VERSION) return "1.4 DexVM";
        if (name == EGL14.EGL_CLIENT_APIS) return "OpenGL_ES";
        return "";   // EGL_EXTENSIONS: 何も無い
    }
    private static boolean configs(EGLConfig[] configs, int off, int size, int[] num, int numOff) {
        int n = 0;
        if (configs != null && size > 0 && off >= 0 && off < configs.length) { configs[off] = (EGLConfig) make("android.opengl.EGLConfig", 1); n = 1; }
        if (num != null && numOff >= 0 && numOff < num.length) num[numOff] = configs == null ? 1 : n;
        return true;
    }
    public static boolean eglGetConfigs(EGLDisplay d, EGLConfig[] configs, int off, int size, int[] num, int numOff) { return configs(configs, off, size, num, numOff); }
    public static boolean eglChooseConfig(EGLDisplay d, int[] attrib, int attribOff, EGLConfig[] configs, int off, int size, int[] num, int numOff) { return configs(configs, off, size, num, numOff); }
    public static boolean eglGetConfigAttrib(EGLDisplay d, EGLConfig c, int attr, int[] v, int off) {
        if (v != null && off >= 0 && off < v.length) v[off] = (attr == EGL14.EGL_RED_SIZE || attr == EGL14.EGL_GREEN_SIZE || attr == EGL14.EGL_BLUE_SIZE || attr == EGL14.EGL_ALPHA_SIZE) ? 8 : 0;
        return true;
    }
    public static EGLSurface _eglCreateWindowSurface(EGLDisplay d, EGLConfig c, Object win, int[] attrib, int off) { return EGL14.EGL_NO_SURFACE; }
    public static EGLSurface _eglCreateWindowSurfaceTexture(EGLDisplay d, EGLConfig c, Object win, int[] attrib, int off) { return EGL14.EGL_NO_SURFACE; }
    public static EGLSurface eglCreatePbufferSurface(EGLDisplay d, EGLConfig c, int[] attrib, int off) { return (EGLSurface) make("android.opengl.EGLSurface", id()); }
    public static EGLSurface eglCreatePbufferFromClientBuffer(EGLDisplay d, int type, int buffer, EGLConfig c, int[] attrib, int off) { return EGL14.EGL_NO_SURFACE; }
    public static EGLSurface eglCreatePbufferFromClientBuffer(EGLDisplay d, int type, long buffer, EGLConfig c, int[] attrib, int off) { return EGL14.EGL_NO_SURFACE; }
    public static EGLSurface eglCreatePixmapSurface(EGLDisplay d, EGLConfig c, int pixmap, int[] attrib, int off) { return EGL14.EGL_NO_SURFACE; }
    public static boolean eglDestroySurface(EGLDisplay d, EGLSurface s) { return true; }
    public static boolean eglQuerySurface(EGLDisplay d, EGLSurface s, int attr, int[] v, int off) { if (v != null && off >= 0 && off < v.length) v[off] = 1; return true; }
    public static boolean eglBindAPI(int api) { return true; }
    public static int eglQueryAPI() { return EGL14.EGL_OPENGL_ES_API; }
    public static boolean eglWaitClient() { return true; }
    public static boolean eglReleaseThread() { return true; }
    public static boolean eglSurfaceAttrib(EGLDisplay d, EGLSurface s, int attr, int v) { return true; }
    public static boolean eglBindTexImage(EGLDisplay d, EGLSurface s, int buffer) { return true; }
    public static boolean eglReleaseTexImage(EGLDisplay d, EGLSurface s, int buffer) { return true; }
    public static boolean eglSwapInterval(EGLDisplay d, int interval) { return true; }
    public static EGLContext eglCreateContext(EGLDisplay d, EGLConfig c, EGLContext share, int[] attrib, int off) { return (EGLContext) make("android.opengl.EGLContext", id()); }
    public static boolean eglDestroyContext(EGLDisplay d, EGLContext c) { return true; }
    private static EGLContext cur; private static EGLSurface curDraw, curRead; private static EGLDisplay curDisplay;
    public static boolean eglMakeCurrent(EGLDisplay d, EGLSurface draw, EGLSurface read, EGLContext c) { curDisplay = d; curDraw = draw; curRead = read; cur = c; return true; }
    public static EGLContext eglGetCurrentContext() { return cur != null ? cur : EGL14.EGL_NO_CONTEXT; }
    public static EGLSurface eglGetCurrentSurface(int which) { EGLSurface s = which == EGL14.EGL_READ ? curRead : curDraw; return s != null ? s : EGL14.EGL_NO_SURFACE; }
    public static EGLDisplay eglGetCurrentDisplay() { return curDisplay != null ? curDisplay : EGL14.EGL_NO_DISPLAY; }
    public static boolean eglQueryContext(EGLDisplay d, EGLContext c, int attr, int[] v, int off) { if (v != null && off >= 0 && off < v.length) v[off] = attr == EGL14.EGL_CONTEXT_CLIENT_VERSION ? 2 : 0; return true; }
    public static boolean eglWaitGL() { return true; }
    public static boolean eglWaitNative(int engine) { return true; }
    public static boolean eglSwapBuffers(EGLDisplay d, EGLSurface s) { return true; }
    public static boolean eglCopyBuffers(EGLDisplay d, EGLSurface s, int target) { return true; }
}
