package android.view;

public interface SurfaceHolder {
    int SURFACE_TYPE_NORMAL = 0, SURFACE_TYPE_HARDWARE = 1, SURFACE_TYPE_GPU = 2, SURFACE_TYPE_PUSH_BUFFERS = 3;
    interface Callback {
        void surfaceCreated(SurfaceHolder h);
        void surfaceChanged(SurfaceHolder h, int format, int w, int hgt);
        void surfaceDestroyed(SurfaceHolder h);
    }
    interface Callback2 extends Callback { void surfaceRedrawNeeded(SurfaceHolder h); }
    void addCallback(Callback c);
    void removeCallback(Callback c);
    boolean isCreating();
    void setType(int t);
    void setFixedSize(int w, int h);
    void setSizeFromLayout();
    void setFormat(int f);
    void setKeepScreenOn(boolean on);
    android.graphics.Canvas lockCanvas();
    android.graphics.Canvas lockCanvas(android.graphics.Rect r);
    void unlockCanvasAndPost(android.graphics.Canvas c);
    android.graphics.Rect getSurfaceFrame();
    Surface getSurface();
}
