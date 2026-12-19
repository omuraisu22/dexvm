package com.example.egltest;
import android.app.Activity; import android.os.Bundle; import android.util.Log; import android.opengl.*; import android.graphics.SurfaceTexture; import android.view.Surface;
import java.util.regex.*;
public class MainActivity extends Activity {
  static void t(String n, Runnable r){ try { r.run(); Log.i("T", n + " OK"); } catch (Throwable e) { Log.e("T", n + " FAIL " + e); } }
  @Override protected void onCreate(Bundle s){
    super.onCreate(s);
    t("regex-sb", () -> { Matcher m = Pattern.compile("\\{\\$(\\w+)\\}").matcher("a{$x}b{$y}c"); StringBuffer sb = new StringBuffer();
      while (m.find()) m.appendReplacement(sb, m.group(1).toUpperCase()); m.appendTail(sb); if (!sb.toString().equals("aXbYc")) throw new RuntimeException(sb.toString()); });
    t("egl", () -> {
      EGLDisplay d = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY); if (d == null || d.equals(EGL14.EGL_NO_DISPLAY)) throw new RuntimeException("display");
      int[] v = new int[2]; if (!EGL14.eglInitialize(d, v, 0, v, 1)) throw new RuntimeException("init");
      EGLConfig[] cfg = new EGLConfig[1]; int[] n = new int[1];
      if (!EGL14.eglChooseConfig(d, new int[]{EGL14.EGL_NONE}, 0, cfg, 0, 1, n, 0) || n[0] != 1 || cfg[0] == null) throw new RuntimeException("config");
      EGLContext c = EGL14.eglCreateContext(d, cfg[0], EGL14.EGL_NO_CONTEXT, new int[]{EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE}, 0); if (c == null) throw new RuntimeException("ctx");
      EGLSurface sf = EGL14.eglCreatePbufferSurface(d, cfg[0], new int[]{EGL14.EGL_WIDTH, 1, EGL14.EGL_HEIGHT, 1, EGL14.EGL_NONE}, 0);
      if (sf == null || !EGL14.eglMakeCurrent(d, sf, sf, c)) throw new RuntimeException("current");
      int[] tex = new int[1]; GLES20.glGenTextures(1, tex, 0); if (GLES20.glGetError() != 0) throw new RuntimeException("gl");
      SurfaceTexture st = new SurfaceTexture(tex[0]); Surface su = new Surface(st); su.release(); st.release();
      float[] a = new float[16], b = new float[16], r = new float[16]; Matrix.setIdentityM(a, 0); Matrix.translateM(a, 0, 1, 2, 3); Matrix.setIdentityM(b, 0); Matrix.scaleM(b, 0, 2, 2, 2);
      Matrix.multiplyMM(r, 0, a, 0, b, 0); if (r[0] != 2 || r[12] != 1 || r[13] != 2) throw new RuntimeException("matrix " + r[0] + " " + r[12]);
    });
  }
}
