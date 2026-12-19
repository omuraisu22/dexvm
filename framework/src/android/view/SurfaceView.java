package android.view;

import android.content.Context;
import android.util.AttributeSet;
import java.util.ArrayList;

/** 動画を出す View。MediaCodec が変換した絵を、ページではこの View の中の canvas に描く（media.js） */
public class SurfaceView extends View {
    private final Surface surface = new Surface(this);
    private final ArrayList<SurfaceHolder.Callback> cbs = new ArrayList<>();
    private boolean created;
    private final SurfaceHolder holder = new SurfaceHolder() {
        public void addCallback(Callback c) {
            if (c == null || cbs.contains(c)) return;
            cbs.add(c);
            if (created) { c.surfaceCreated(this); c.surfaceChanged(this, 1, getWidth(), getHeight()); }
            else dexvm.Host.post(() -> create(), 0);
        }
        public void removeCallback(Callback c) { cbs.remove(c); }
        public boolean isCreating() { return false; }
        public void setType(int t) {}
        public void setFixedSize(int w, int h) {}
        public void setSizeFromLayout() {}
        public void setFormat(int f) {}
        public void setKeepScreenOn(boolean on) {}
        public android.graphics.Canvas lockCanvas() { return new android.graphics.Canvas(); }
        public android.graphics.Canvas lockCanvas(android.graphics.Rect r) { return new android.graphics.Canvas(); }
        public void unlockCanvasAndPost(android.graphics.Canvas c) {}
        public android.graphics.Rect getSurfaceFrame() { return new android.graphics.Rect(0, 0, getWidth(), getHeight()); }
        public Surface getSurface() { return surface; }
    };
    private void create() {
        if (created) return;
        created = true;
        for (SurfaceHolder.Callback c : new ArrayList<>(cbs)) { c.surfaceCreated(holder); c.surfaceChanged(holder, 1, getWidth(), getHeight()); }
    }
    public SurfaceView(Context c) { super(c); }
    public SurfaceView(Context c, AttributeSet a) { super(c, a); }
    public SurfaceView(Context c, AttributeSet a, int s) { super(c, a, s); }
    public SurfaceView(Context c, AttributeSet a, int s, int r) { super(c, a, s); }
    public SurfaceHolder getHolder() { return holder; }
    public void setZOrderOnTop(boolean b) {}
    public void setZOrderMediaOverlay(boolean b) {}
    public void setSecure(boolean b) {}
}
