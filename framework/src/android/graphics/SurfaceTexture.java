package android.graphics;

public class SurfaceTexture {
    public interface OnFrameAvailableListener { void onFrameAvailable(SurfaceTexture s); }
    public android.view.View dexvmView;
    public SurfaceTexture(int tex) {}
    public SurfaceTexture(boolean singleBuffer) {}
    public SurfaceTexture(int tex, boolean singleBuffer) {}
    public void setOnFrameAvailableListener(OnFrameAvailableListener l) {}
    public void setOnFrameAvailableListener(OnFrameAvailableListener l, android.os.Handler h) {}
    public void setDefaultBufferSize(int w, int h) {}
    public void updateTexImage() {}
    public void getTransformMatrix(float[] m) { if (m != null && m.length >= 16) { for (int i = 0; i < 16; i++) m[i] = (i % 5 == 0) ? 1 : 0; } }
    public long getTimestamp() { return 0; }
    public void attachToGLContext(int t) {}
    public void detachFromGLContext() {}
    public void release() {}
    public boolean isReleased() { return false; }
}
