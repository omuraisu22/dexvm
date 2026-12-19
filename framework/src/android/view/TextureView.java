package android.view;

import android.content.Context;
import android.graphics.SurfaceTexture;
import android.util.AttributeSet;

public class TextureView extends View {
    public interface SurfaceTextureListener {
        void onSurfaceTextureAvailable(SurfaceTexture s, int w, int h);
        void onSurfaceTextureSizeChanged(SurfaceTexture s, int w, int h);
        boolean onSurfaceTextureDestroyed(SurfaceTexture s);
        void onSurfaceTextureUpdated(SurfaceTexture s);
    }
    private final SurfaceTexture tex = new SurfaceTexture(0);
    private SurfaceTextureListener l;
    private boolean avail;
    public TextureView(Context c) { super(c); tex.dexvmView = this; }
    public TextureView(Context c, AttributeSet a) { super(c, a); tex.dexvmView = this; }
    public TextureView(Context c, AttributeSet a, int s) { super(c, a, s); tex.dexvmView = this; }
    public TextureView(Context c, AttributeSet a, int s, int r) { super(c, a, s); tex.dexvmView = this; }
    public void setSurfaceTextureListener(SurfaceTextureListener x) {
        l = x;
        if (x != null) dexvm.Host.post(() -> { if (l != null && !avail) { avail = true; l.onSurfaceTextureAvailable(tex, getWidth(), getHeight()); } }, 0);
    }
    public SurfaceTextureListener getSurfaceTextureListener() { return l; }
    public SurfaceTexture getSurfaceTexture() { return tex; }
    public boolean isAvailable() { return avail; }
    public void setTransform(android.graphics.Matrix m) {}
    public android.graphics.Matrix getTransform(android.graphics.Matrix m) { return m == null ? new android.graphics.Matrix() : m; }
    public android.graphics.Bitmap getBitmap() { return null; }
    public void setOpaque(boolean b) {}
}
